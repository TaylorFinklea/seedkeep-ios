#!/usr/bin/env bash

# release-mac.sh: flags, the --check-auth early exit, the clean-tree gate, the verifier gate before
# export, the export plist per mode, and the export-log check. Runs in a throwaway git repo with
# stub xcodebuild, xcodegen, codesign and verifier; nothing touches the real /tmp archive paths.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RELEASE_MAC="$REPO_ROOT/scripts/release-mac.sh"
TEST_ROOT="$(mktemp -d /private/tmp/seedkeep-release-mac.XXXXXX)"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[[ -x "$RELEASE_MAC" ]] || fail 'scripts/release-mac.sh is not executable'
bash -n "$RELEASE_MAC" || fail 'scripts/release-mac.sh has a syntax error'

repo="$TEST_ROOT/repo"
mkdir -p "$repo/scripts" "$repo/Seedkeep" "$TEST_ROOT/bin"
cp "$RELEASE_MAC" "$repo/scripts/release-mac.sh"
cp "$REPO_ROOT/scripts/resolve-xcode-developer-dir.sh" "$repo/scripts/resolve-xcode-developer-dir.sh"
cp "$REPO_ROOT/scripts/ExportOptions-mac-export.plist" "$repo/scripts/ExportOptions-mac-export.plist"
cp "$REPO_ROOT/Seedkeep/ExportOptions.plist" "$repo/Seedkeep/ExportOptions.plist"
sed -i '' \
    -e "s|/tmp/Seedkeep-mac-build|$TEST_ROOT/Seedkeep-mac-build|g" \
    -e "s|/tmp/seedkeep-mac-export.log|$TEST_ROOT/seedkeep-mac-export.log|g" \
    "$repo/scripts/release-mac.sh"
grep -q '"/tmp/' "$repo/scripts/release-mac.sh" && fail 'release-mac.sh still names a /tmp path the test did not redirect'
cat > "$repo/scripts/verify-release-archive.sh" <<'VERIFY'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${RELEASE_MAC_TEST_ROOT:?}/verify.log"
exit "${VERIFY_STUB_EXIT:-0}"
VERIFY
chmod +x "$repo/scripts/release-mac.sh" "$repo/scripts/resolve-xcode-developer-dir.sh" "$repo/scripts/verify-release-archive.sh"
cat > "$repo/project.yml" <<'YAML'
settings:
  MARKETING_VERSION: "1.0.0"
  CURRENT_PROJECT_VERSION: "55"
YAML
git -C "$repo" init -q
git -C "$repo" config user.email fixture@example.com
git -C "$repo" config user.name fixture
git -C "$repo" add .
git -C "$repo" commit -q -m baseline
baseline_head="$(git -C "$repo" rev-parse HEAD)"
baseline_project="$(shasum -a 256 "$repo/project.yml" | awk '{print $1}')"

cat > "$TEST_ROOT/bin/xcodebuild" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
printf 'xcodebuild %s\n' "$*" >> "${RELEASE_MAC_TEST_ROOT:?}/calls.log"
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    [[ "${args[$i]}" == -archivePath ]] && archive="${args[$((i + 1))]}"
done
# ARCHIVE_STUB_MODE: fail = leave an archive folder but exit non-zero; skip = exit 0 and write nothing.
# EXPORT_STUB_MODE: fail = exit non-zero; silent = exit 0 without the success line.
if [[ "${args[${#args[@]}-1]}" == archive ]]; then
    case "${ARCHIVE_STUB_MODE:-}" in
        fail) mkdir -p "$archive"; printf 'error: archive failed\n** ARCHIVE FAILED **\n'; exit 65 ;;
        skip) exit 0 ;;
    esac
    mkdir -p "$archive"
    printf '** ARCHIVE SUCCEEDED **\n'
elif [[ " $* " == *" -exportArchive "* ]]; then
    case "${EXPORT_STUB_MODE:-}" in
        fail) printf 'error: exportArchive failed\n** EXPORT FAILED **\n'; exit 70 ;;
        silent) printf 'export finished with no result\n'; exit 0 ;;
    esac
    printf '** EXPORT SUCCEEDED **\n'
fi
STUB
for command in xcodegen codesign; do
    cat > "$TEST_ROOT/bin/$command" <<'STUB'
#!/usr/bin/env bash
printf '%s %s\n' "$(basename "$0")" "$*" >> "${RELEASE_MAC_TEST_ROOT:?}/calls.log"
STUB
done
chmod +x "$TEST_ROOT/bin/"*
touch "$TEST_ROOT/key.p8"

# Runs the copied script with stub tools and fake credentials. Leaves its output in $output and
# returns its exit status.
run_release_mac() {
    : > "$TEST_ROOT/calls.log"
    : > "$TEST_ROOT/verify.log"
    local status=0
    output="$(PATH="$TEST_ROOT/bin:/usr/bin:/bin" \
        HOME="$TEST_ROOT/home" \
        DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
        IOS_RELEASE_KEY_ID=fixture IOS_RELEASE_ISSUER_ID=fixture IOS_RELEASE_KEY_PATH="$TEST_ROOT/key.p8" \
        RELEASE_MAC_TEST_ROOT="$TEST_ROOT" \
        bash "$repo/scripts/release-mac.sh" "$@" 2>&1)" || status=$?
    return "$status"
}

export_call() {
    grep -- '-exportArchive' "$TEST_ROOT/calls.log" || true
}

# Unknown flag
if run_release_mac --upload-now; then
    fail 'an unknown flag was accepted'
fi
[[ "$output" == *'Unknown flag: --upload-now. Use --dry-run or --check-auth.'* ]] || fail "unknown flag gave the wrong message: $output"

# --check-auth stops before any build tool runs
run_release_mac --check-auth || fail "--check-auth failed: $output"
[[ "$output" == *'[release-mac] App Store Connect credentials and Xcode toolchain are configured'* ]] || fail "--check-auth gave the wrong message: $output"
grep -q '^xcode' "$TEST_ROOT/calls.log" && fail '--check-auth ran xcodebuild or xcodegen'

# An untracked file stops the release before any build tool runs
printf 'untracked\n' > "$repo/Untracked.swift"
if run_release_mac --dry-run; then
    fail 'an untracked file was accepted'
fi
[[ "$output" == *'Working tree is dirty'* ]] || fail "untracked file did not fail at the clean-tree gate: $output"
grep -q '^xcode' "$TEST_ROOT/calls.log" && fail 'an untracked file reached the build tools'
rm "$repo/Untracked.swift"

# A failed verification stops the release before export
if VERIFY_STUB_EXIT=1 run_release_mac; then
    fail 'a failed archive verification was accepted'
fi
grep -q '^xcodebuild .*archive$' "$TEST_ROOT/calls.log" || fail 'the archive step did not run before verification'
[[ -z "$(export_call)" ]] || fail 'export ran after archive verification failed'

# --dry-run archives for macOS, verifies as macos, and exports with the export-only plist
run_release_mac --dry-run || fail "--dry-run failed: $output"
[[ "$output" == *"[release-mac] source $baseline_head version 1.0.0 build 55 mode dry-run"* ]] || fail "--dry-run did not print its source line: $output"
grep -q "^xcodebuild .*-destination generic/platform=macOS .*archive$" "$TEST_ROOT/calls.log" || fail 'the archive was not built for generic macOS'
grep -q "^xcodebuild .*-archivePath $TEST_ROOT/Seedkeep-mac-build55.xcarchive " "$TEST_ROOT/calls.log" || fail 'the archive path does not carry the build number'
grep -qx "$TEST_ROOT/Seedkeep-mac-build55.xcarchive 1.0.0 55 macos" "$TEST_ROOT/verify.log" || fail "the verifier was not called for macOS: $(cat "$TEST_ROOT/verify.log")"
[[ "$(export_call)" == *"-exportOptionsPlist $repo/scripts/ExportOptions-mac-export.plist "* ]] || fail "--dry-run used the wrong export plist: $(export_call)"
grep -q 'EXPORT SUCCEEDED' "$TEST_ROOT/seedkeep-mac-export.log" || fail 'the export log was not written'

# The default mode uploads with the shared export plist
run_release_mac || fail "upload mode failed: $output"
[[ "$output" == *"mode upload"* ]] || fail "upload mode did not say so: $output"
[[ "$(export_call)" == *"-exportOptionsPlist $repo/Seedkeep/ExportOptions.plist "* ]] || fail "upload mode used the wrong export plist: $(export_call)"

# A failed archive stops the release even when it left an archive folder behind
if ARCHIVE_STUB_MODE=fail run_release_mac --dry-run; then
    fail 'a failed archive was accepted'
fi
[[ "$output" == *'Archive failed'* ]] || fail "a failed archive gave the wrong message: $output"
[[ ! -s "$TEST_ROOT/verify.log" ]] || fail 'verification ran after a failed archive'
[[ -z "$(export_call)" ]] || fail 'export ran after a failed archive'

# A stale archive from an earlier run cannot stand in for this run's
mkdir -p "$TEST_ROOT/Seedkeep-mac-build55.xcarchive/Products/Applications/Seedkeep.app"
if ARCHIVE_STUB_MODE=skip run_release_mac --dry-run; then
    fail 'a stale archive was accepted'
fi
[[ "$output" == *'not created'* ]] || fail "a stale archive gave the wrong message: $output"
[[ ! -s "$TEST_ROOT/verify.log" ]] || fail 'a stale archive reached verification'

# A failed export fails, and so does one that exits 0 without EXPORT SUCCEEDED
if EXPORT_STUB_MODE=fail run_release_mac --dry-run; then
    fail 'a failed export was accepted'
fi
[[ "$output" == *'Export failed'* ]] || fail "a failed export gave the wrong message: $output"
if EXPORT_STUB_MODE=silent run_release_mac --dry-run; then
    fail 'an export without EXPORT SUCCEEDED was accepted'
fi
[[ "$output" == *'Export failed'* ]] || fail "an export without EXPORT SUCCEEDED gave the wrong message: $output"
grep -q 'EXPORT SUCCEEDED' "$TEST_ROOT/seedkeep-mac-export.log" && fail 'the export log kept an earlier run'\''s success line'

# It never bumps the build or commits
[[ "$(git -C "$repo" rev-parse HEAD)" == "$baseline_head" ]] || fail 'release-mac.sh made a commit'
[[ "$(shasum -a 256 "$repo/project.yml" | awk '{print $1}')" == "$baseline_project" ]] || fail 'release-mac.sh changed project.yml'

printf 'PASS: release-mac.sh gates on auth, a clean tree and archive verification, and picks the export plist per mode\n'
