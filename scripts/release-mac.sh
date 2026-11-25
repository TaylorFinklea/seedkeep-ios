#!/usr/bin/env bash
#
# release-mac.sh — archive, verify and upload the Mac build of Seedkeep to TestFlight.
#
# Usage:
#   ./scripts/release-mac.sh               # archive, verify, export and upload
#   ./scripts/release-mac.sh --dry-run     # archive, verify and export a signed .pkg locally; no upload
#   ./scripts/release-mac.sh --check-auth  # validate ASC auth and the Xcode toolchain, then stop
#
# The Mac build ships the same version and build number as the iOS build. release.sh owns the bump:
# run it first, then this script on the commit it made. This script reads MARKETING_VERSION and
# CURRENT_PROJECT_VERSION from project.yml as they are; it never bumps, never commits, and does
# not run the test gate (release.sh already ran it on the same commit).
#
# App Store Connect credentials resolve exactly as in release.sh (IOS_RELEASE_* env overrides, then
# the Keychain services IOS_RELEASE_KEY_ID and IOS_RELEASE_ISSUER_ID); see that script's header.
# Export with --dry-run uses scripts/ExportOptions-mac-export.plist (destination export); an
# upload uses Seedkeep/ExportOptions.plist, the same file release.sh uses.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'
step() { echo -e "\n${GREEN}▸ $1${NC}"; }
fail() { echo -e "${RED}✘ $1${NC}"; exit 1; }

# ---------- flags ----------
DRY_RUN=false
CHECK_AUTH=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=true; shift ;;
        --check-auth) CHECK_AUTH=true; shift ;;
        *) fail "Unknown flag: $1. Use --dry-run or --check-auth." ;;
    esac
done

# ---------- App Store Connect API key ----------
keychain_value() {
    security find-generic-password -a "$USER" -s "$1" -w 2>/dev/null || true
}

ENV_KEY_ID="${IOS_RELEASE_KEY_ID:-${ASC_API_KEY_ID:-}}"
ENV_ISSUER_ID="${IOS_RELEASE_ISSUER_ID:-${ASC_API_ISSUER_ID:-}}"
ASC_KEY_ID="${ENV_KEY_ID:-$(keychain_value IOS_RELEASE_KEY_ID)}"
ASC_ISSUER="${ENV_ISSUER_ID:-$(keychain_value IOS_RELEASE_ISSUER_ID)}"

if [[ -z "$ASC_KEY_ID" || -z "$ASC_ISSUER" ]]; then
    fail "Missing App Store Connect credentials. Set IOS_RELEASE_KEY_ID and IOS_RELEASE_ISSUER_ID, or store them in Keychain services IOS_RELEASE_KEY_ID and IOS_RELEASE_ISSUER_ID."
fi

DEFAULT_KEY_PATH="$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8"
ASC_KEY_PATH="${IOS_RELEASE_KEY_PATH:-${ASC_API_KEY_PATH:-$DEFAULT_KEY_PATH}}"

# ---------- Xcode toolchain ----------
DEVELOPER_DIR="$(bash "$REPO_ROOT/scripts/resolve-xcode-developer-dir.sh" "${DEVELOPER_DIR:-}")"
export DEVELOPER_DIR

[[ -f "$ASC_KEY_PATH" ]] || fail "ASC API key file is missing. Set IOS_RELEASE_KEY_PATH (or ASC_API_KEY_PATH) to an existing .p8 file; the default uses AuthKey_<resolved-key-id>.p8 in Apple's standard private_keys directory."

if [[ "$CHECK_AUTH" == "true" ]]; then
    echo "[release-mac] App Store Connect credentials and Xcode toolchain are configured"
    exit 0
fi

# ---------- dirty tree check ----------
if ! git diff --quiet || ! git diff --cached --quiet; then
    fail "Working tree is dirty. Commit or stash changes before releasing."
fi
if ! working_tree_status="$(git status --porcelain --untracked-files=all)"; then
    fail "Could not inspect working tree. Refusing to release."
fi
if [[ -n "$working_tree_status" ]]; then
    fail "Working tree is dirty. Commit or stash changes before releasing."
fi

# ---------- version (read only) ----------
PROJECT_YML="$REPO_ROOT/project.yml"
BUILD=$(awk '/^[[:space:]]*CURRENT_PROJECT_VERSION:/ {gsub(/"/, "", $2); print $2; exit}' "$PROJECT_YML")
[[ -n "$BUILD" ]] || fail "Could not read CURRENT_PROJECT_VERSION from project.yml"
VERSION=$(awk '/^[[:space:]]*MARKETING_VERSION:/ {gsub(/"/, "", $2); print $2; exit}' "$PROJECT_YML")
[[ -n "$VERSION" ]] || fail "Could not read MARKETING_VERSION from project.yml"

if [[ "$DRY_RUN" == "true" ]]; then
    MODE="dry-run"
    EXPORT_OPTIONS="$REPO_ROOT/scripts/ExportOptions-mac-export.plist"
else
    MODE="upload"
    EXPORT_OPTIONS="$REPO_ROOT/Seedkeep/ExportOptions.plist"
fi
echo "[release-mac] source $(git rev-parse HEAD) version $VERSION build $BUILD mode $MODE"

# ---------- regenerate Xcode project ----------
step "Regenerating Xcode project"
xcodegen generate >/dev/null

# ---------- archive ----------
ARCHIVE_PATH="/tmp/Seedkeep-mac-build${BUILD}.xcarchive"
EXPORT_PATH="/tmp/Seedkeep-mac-build${BUILD}-export"
EXPORT_LOG="/tmp/seedkeep-mac-export.log"
PROJECT="$REPO_ROOT/Seedkeep.xcodeproj"
SCHEME="Seedkeep"

# A stale archive or export from an earlier run must never pass for this one.
rm -rf "$ARCHIVE_PATH" "$EXPORT_PATH"

# Shows at most the first N matching lines but reads all input, so xcodebuild never loses its pipe.
summarize() {
    awk -v limit="$1" '/Archive Succeeded|Export Succeeded|EXPORT SUCCEEDED|error:|\*\*/ && shown < limit { print; shown++ }'
}

step "Archiving Release for generic macOS"
# Auth keys let -allowProvisioningUpdates create the Mac profile without a signed-in Xcode account.
archive_status=0
xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -archivePath "$ARCHIVE_PATH" \
    -destination 'generic/platform=macOS' \
    -allowProvisioningUpdates \
    -authenticationKeyPath "$ASC_KEY_PATH" \
    -authenticationKeyID "$ASC_KEY_ID" \
    -authenticationKeyIssuerID "$ASC_ISSUER" \
    archive 2>&1 | summarize 5 || archive_status=$?

[[ "$archive_status" -eq 0 ]] || fail "Archive failed — xcodebuild exited $archive_status"
[[ -d "$ARCHIVE_PATH" ]] || fail "Archive failed — $ARCHIVE_PATH not created"

step "Verifying archived Mac app identity and entitlements"
"$REPO_ROOT/scripts/verify-release-archive.sh" "$ARCHIVE_PATH" "$VERSION" "$BUILD" macos

# ---------- export (and upload unless --dry-run) ----------
if [[ "$DRY_RUN" == "true" ]]; then
    step "Exporting a signed package (dry run, no upload)"
else
    step "Exporting and uploading to TestFlight"
fi
rm -rf "$EXPORT_PATH"
: > "$EXPORT_LOG"
export_status=0
xcodebuild \
    -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportPath "$EXPORT_PATH" \
    -exportOptionsPlist "$EXPORT_OPTIONS" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "$ASC_KEY_PATH" \
    -authenticationKeyID "$ASC_KEY_ID" \
    -authenticationKeyIssuerID "$ASC_ISSUER" 2>&1 | tee "$EXPORT_LOG" | summarize 10 || export_status=$?

if [[ "$export_status" -ne 0 ]] || ! grep -q "EXPORT SUCCEEDED" "$EXPORT_LOG"; then
    fail "Export failed — see $EXPORT_LOG"
fi

if [[ "$DRY_RUN" == "true" ]]; then
    echo -e "\n${GREEN}✔ Seedkeep $VERSION (build $BUILD) for Mac exported to $EXPORT_PATH; nothing was uploaded${NC}"
else
    echo -e "\n${GREEN}✔ Seedkeep $VERSION (build $BUILD) for Mac uploaded to TestFlight${NC}"
    echo "  Check App Store Connect for processing status."
fi
