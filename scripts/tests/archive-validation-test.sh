#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERIFIER="$REPO_ROOT/scripts/verify-release-archive.sh"
RELEASE_SCRIPT="$REPO_ROOT/scripts/release.sh"
TEST_ROOT="$(mktemp -d /private/tmp/seedkeep-archive-validation.XXXXXX)"
trap 'rm -rf "$TEST_ROOT"' EXIT

# The verifier compares against the files committed at HEAD, so the fixtures carry those.
CLIMATE_DIR="$TEST_ROOT/committed-climate"
mkdir -p "$CLIMATE_DIR"
for climate_file in zip_climate.csv SOURCES.md; do
    git -C "$REPO_ROOT" show "HEAD:Seedkeep/Resources/Climate/$climate_file" > "$CLIMATE_DIR/$climate_file"
done

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

make_fixture() {
    local name="$1"
    local version="${2:-1.0.0}"
    local build="${3:-53}"
    local bundle_id="${4:-app.seedkeep.ios}"
    local team="${5:-K7CBQW6MPG}"
    local container="${6:-iCloud.app.seedkeep}"
    local domain="${7:-applinks:seedkeep.app}"
    local time_sensitive="${8:-true}"
    local services="${9:-CloudKit}"
    local apns="${10:-}"
    local environment="${11:-Production}"
    local sign_in="${12:-}"
    local weatherkit="${13:-true}"
    local archive="$TEST_ROOT/$name.xcarchive"
    local app="$archive/Products/Applications/Seedkeep.app"

    mkdir -p "$app"
    cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Seedkeep</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$build</string>
<key>CFBundleIdentifier</key><string>$bundle_id</string>
<key>ITSAppUsesNonExemptEncryption</key><false/>
</dict></plist>
PLIST
    printf 'clean release executable\n' > "$app/Seedkeep"
    printf 'privacy manifest\n' > "$app/PrivacyInfo.xcprivacy"
    cp "$CLIMATE_DIR/zip_climate.csv" "$CLIMATE_DIR/SOURCES.md" "$app/"
    cat > "$app/fixture-entitlements" <<ENTITLEMENTS
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.developer.team-identifier</key><string>$team</string>
<key>com.apple.developer.icloud-container-identifiers</key><array><string>$container</string></array>
<key>com.apple.developer.associated-domains</key><array><string>$domain</string></array>
<key>com.apple.developer.usernotifications.time-sensitive</key><$time_sensitive/>
<key>com.apple.developer.icloud-services</key><array><string>$services</string></array>
<key>com.apple.developer.icloud-container-environment</key><string>$environment</string>
$(if [[ -n "$sign_in" ]]; then printf '<key>com.apple.developer.applesignin</key><array><string>%s</string></array>\n' "$sign_in"; fi)
<key>com.apple.developer.weatherkit</key><$weatherkit/>
$(if [[ -n "$apns" ]]; then printf '<key>aps-environment</key><string>%s</string>\n' "$apns"; fi)
</dict></plist>
ENTITLEMENTS
    printf '%s\n' "$archive"
}

# A Mac archive: the bundle keeps its Info.plist, executable and resources under Contents/, and
# the sandbox entitlement is required. SANDBOX sets that entitlement; ICON=no leaves out AppIcon.icns.
make_mac_fixture() {
    local name="$1"
    local sandbox="${2:-true}"
    local icon="${3:-yes}"
    local archive="$TEST_ROOT/$name.xcarchive"
    local app="$archive/Products/Applications/Seedkeep.app"

    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Seedkeep</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>53</string>
<key>CFBundleIdentifier</key><string>app.seedkeep.ios</string>
<key>ITSAppUsesNonExemptEncryption</key><false/>
<key>LSApplicationCategoryType</key><string>public.app-category.lifestyle</string>
</dict></plist>
PLIST
    printf 'clean release executable\n' > "$app/Contents/MacOS/Seedkeep"
    printf 'privacy manifest\n' > "$app/Contents/Resources/PrivacyInfo.xcprivacy"
    cp "$CLIMATE_DIR/zip_climate.csv" "$CLIMATE_DIR/SOURCES.md" "$app/Contents/Resources/"
    if [[ "$icon" == yes ]]; then
        printf 'icon\n' > "$app/Contents/Resources/AppIcon.icns"
    fi
    cat > "$app/fixture-entitlements" <<ENTITLEMENTS
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.app-sandbox</key><$sandbox/>
<key>com.apple.developer.team-identifier</key><string>K7CBQW6MPG</string>
<key>com.apple.developer.icloud-container-identifiers</key><array><string>iCloud.app.seedkeep</string></array>
<key>com.apple.developer.associated-domains</key><array><string>applinks:seedkeep.app</string></array>
<key>com.apple.developer.usernotifications.time-sensitive</key><true/>
<key>com.apple.developer.icloud-services</key><array><string>CloudKit</string></array>
<key>com.apple.developer.icloud-container-environment</key><string>Production</string>
<key>com.apple.developer.weatherkit</key><true/>
</dict></plist>
ENTITLEMENTS
    printf '%s\n' "$archive"
}

mkdir -p "$TEST_ROOT/bin"

cat > "$TEST_ROOT/bin/codesign" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
app="${@: -1}"
printf '%s\n' "$*" >> "${CODESIGN_CALL_LOG:-/dev/null}"
if [[ "$1" == "--verify" ]]; then
    [[ "${CODESIGN_VERIFY_FAIL:-}" != "1" ]] || exit 1
    exit 0
fi
if [[ "$1" == "-dv" ]]; then
    printf 'TeamIdentifier=%s\n' "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.team-identifier' "$app/fixture-entitlements")"
    exit 0
fi
cat "$app/fixture-entitlements"
STUB
chmod +x "$TEST_ROOT/bin/codesign"

valid_archive="$(make_fixture valid)"
if ! PATH="$TEST_ROOT/bin:$PATH" bash "$VERIFIER" "$valid_archive" 1.0.0 53 >/dev/null 2>&1; then
    fail 'fully valid archive was rejected'
fi

verify_failure_calls="$TEST_ROOT/verify-failure-calls.log"
: > "$verify_failure_calls"
if CODESIGN_VERIFY_FAIL=1 CODESIGN_CALL_LOG="$verify_failure_calls" PATH="$TEST_ROOT/bin:$PATH" bash "$VERIFIER" "$valid_archive" 1.0.0 53 >/dev/null 2>&1; then
    fail 'archive with an invalid nested signature was accepted'
fi
grep -q -- '--verify --deep --strict' "$verify_failure_calls" || fail 'archive signature was not verified with nested strict verification'
if grep -Eq -- '(^| )(-d|-dv)( |$)' "$verify_failure_calls"; then
    fail 'entitlement or identity inspection ran after signature verification failed'
fi

assert_rejected() {
    local label="$1"
    local archive="$2"
    if PATH="$TEST_ROOT/bin:$PATH" bash "$VERIFIER" "$archive" 1.0.0 53 >/dev/null 2>&1; then
        fail "$label archive was accepted"
    fi
}

# Runs the verifier with 1.0.0 53 and an optional platform; fails if it rejects the archive.
assert_accepted() {
    local label="$1"
    local archive="$2"
    local platform_args=()
    [[ $# -ge 3 ]] && platform_args=("$3")
    local output
    if ! output="$(PATH="$TEST_ROOT/bin:$PATH" bash "$VERIFIER" "$archive" 1.0.0 53 ${platform_args[@]+"${platform_args[@]}"} 2>&1)"; then
        fail "$label archive was rejected: $output"
    fi
}

# Fails unless the verifier rejects the archive and says why.
assert_rejected_with() {
    local label="$1"
    local archive="$2"
    local expected="$3"
    local platform_args=()
    [[ $# -ge 4 ]] && platform_args=("$4")
    local output
    if output="$(PATH="$TEST_ROOT/bin:$PATH" bash "$VERIFIER" "$archive" 1.0.0 53 ${platform_args[@]+"${platform_args[@]}"} 2>&1)"; then
        fail "$label archive was accepted"
    fi
    [[ "$output" == *"$expected"* ]] || fail "$label was rejected for the wrong reason: $output"
}

assert_accepted 'valid iOS archive with an explicit ios platform' "$valid_archive" ios

mac_archive="$(make_mac_fixture mac-valid)"
assert_accepted 'valid Mac' "$mac_archive" macos
assert_rejected_with 'Mac archive checked as iOS' "$mac_archive" 'archived app has no Info.plist' ios
assert_rejected_with 'Mac archive without the sandbox' "$(make_mac_fixture mac-no-sandbox false)" 'App Sandbox entitlement' macos
assert_rejected_with 'Mac archive without an icon' "$(make_mac_fixture mac-no-icon true no)" 'archived Mac app has no app icon' macos

mac_no_manifest="$(make_mac_fixture mac-no-manifest)"
rm "$mac_no_manifest/Products/Applications/Seedkeep.app/Contents/Resources/PrivacyInfo.xcprivacy"
assert_rejected_with 'Mac archive without a privacy manifest' "$mac_no_manifest" 'archived app has no privacy manifest' macos

mac_bad_category="$(make_mac_fixture mac-bad-category)"
plutil -replace LSApplicationCategoryType -string public.app-category.productivity "$mac_bad_category/Products/Applications/Seedkeep.app/Contents/Info.plist"
assert_rejected_with 'Mac archive in the wrong category' "$mac_bad_category" 'app category mismatch' macos

mac_no_executable="$(make_mac_fixture mac-no-executable)"
rm "$mac_no_executable/Products/Applications/Seedkeep.app/Contents/MacOS/Seedkeep"
assert_rejected_with 'Mac archive without an executable' "$mac_no_executable" 'archived app executable is missing' macos

mac_marked="$(make_mac_fixture mac-marked)"
printf 'payload FixtureSampleGarden payload\n' >> "$mac_marked/Products/Applications/Seedkeep.app/Contents/MacOS/Seedkeep"
assert_rejected_with 'Mac archive with sample-garden code' "$mac_marked" 'DEBUG-only sample-garden code' macos

# The verifier must trust the committed blob, not the working tree. In a scratch repository
# whose working-tree table differs from HEAD, an archive carrying the HEAD bytes passes and one
# carrying the working-tree bytes fails.
scratch_repo="$TEST_ROOT/scratch-repo"
mkdir -p "$scratch_repo/scripts" "$scratch_repo/Seedkeep/Resources/Climate"
cp "$VERIFIER" "$scratch_repo/scripts/verify-release-archive.sh"
cp "$CLIMATE_DIR/zip_climate.csv" "$CLIMATE_DIR/SOURCES.md" "$scratch_repo/Seedkeep/Resources/Climate/"
git -C "$scratch_repo" init -q
git -C "$scratch_repo" add .
git -C "$scratch_repo" -c user.name=fixture -c user.email=fixture@example.invalid commit -qm fixture
printf '99999,0,0,7a\n' >> "$scratch_repo/Seedkeep/Resources/Climate/zip_climate.csv"
head_bytes="$(make_fixture head-bytes)"
if ! PATH="$TEST_ROOT/bin:$PATH" bash "$scratch_repo/scripts/verify-release-archive.sh" "$head_bytes" 1.0.0 53 >/dev/null 2>&1; then
    fail 'archive with the committed climate table was rejected while the working tree differed'
fi
worktree_bytes="$(make_fixture worktree-bytes)"
cp "$scratch_repo/Seedkeep/Resources/Climate/zip_climate.csv" "$worktree_bytes/Products/Applications/Seedkeep.app/zip_climate.csv"
if PATH="$TEST_ROOT/bin:$PATH" bash "$scratch_repo/scripts/verify-release-archive.sh" "$worktree_bytes" 1.0.0 53 >/dev/null 2>&1; then
    fail 'archive with an uncommitted climate table was accepted'
fi

stale_climate="$(make_fixture stale-climate)"
printf '99999,0,0,7a\n' >> "$stale_climate/Products/Applications/Seedkeep.app/zip_climate.csv"
assert_rejected_with 'iOS archive with a stale climate table' "$stale_climate" 'archived zip_climate.csv differs from the committed file'

no_climate="$(make_fixture no-climate)"
rm "$no_climate/Products/Applications/Seedkeep.app/zip_climate.csv"
assert_rejected_with 'iOS archive without the climate table' "$no_climate" 'archived app has no zip_climate.csv'

stale_sources="$(make_fixture stale-sources)"
printf 'extra line\n' >> "$stale_sources/Products/Applications/Seedkeep.app/SOURCES.md"
assert_rejected_with 'iOS archive with a stale climate sources note' "$stale_sources" 'archived SOURCES.md differs from the committed file'

mac_no_sources="$(make_mac_fixture mac-no-sources)"
rm "$mac_no_sources/Products/Applications/Seedkeep.app/Contents/Resources/SOURCES.md"
assert_rejected_with 'Mac archive without the climate sources note' "$mac_no_sources" 'archived app has no SOURCES.md' macos

no_manifest="$(make_fixture no-manifest)"
rm "$no_manifest/Products/Applications/Seedkeep.app/PrivacyInfo.xcprivacy"
assert_rejected_with 'iOS archive without a privacy manifest' "$no_manifest" 'archived app has no privacy manifest'

no_encryption_key="$(make_fixture no-encryption-key)"
plutil -remove ITSAppUsesNonExemptEncryption "$no_encryption_key/Products/Applications/Seedkeep.app/Info.plist"
assert_rejected_with 'iOS archive without the encryption key' "$no_encryption_key" 'archived app is missing the export-compliance declaration'

encryption_true="$(make_fixture encryption-true)"
plutil -replace ITSAppUsesNonExemptEncryption -bool true "$encryption_true/Products/Applications/Seedkeep.app/Info.plist"
assert_rejected_with 'iOS archive declaring non-exempt encryption' "$encryption_true" 'archived app is missing the export-compliance declaration'

encryption_string="$(make_fixture encryption-string)"
plutil -replace ITSAppUsesNonExemptEncryption -string false "$encryption_string/Products/Applications/Seedkeep.app/Info.plist"
assert_rejected_with 'iOS archive declaring encryption as a string' "$encryption_string" 'archived app is missing the export-compliance declaration'

assert_rejected_with 'unknown platform' "$valid_archive" 'platform must be ios or macos' tvos
assert_rejected_with 'empty platform' "$valid_archive" 'platform must be ios or macos' ''

assert_rejected 'version mismatch' "$(make_fixture bad-version 0.9.0)"
assert_rejected 'build mismatch' "$(make_fixture bad-build 1.0.0 52)"
assert_rejected 'bundle identifier mismatch' "$(make_fixture bad-bundle 1.0.0 53 com.example.other)"
assert_rejected 'team mismatch' "$(make_fixture bad-team 1.0.0 53 app.seedkeep.ios BADTEAM1234)"
assert_rejected 'container mismatch' "$(make_fixture bad-container 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.other)"
assert_rejected 'associated domain mismatch' "$(make_fixture bad-domain 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:other.app)"
assert_rejected 'time-sensitive mismatch' "$(make_fixture bad-time 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app false)"
assert_rejected 'CloudKit service mismatch' "$(make_fixture bad-services 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app true iCloudServices)"
assert_rejected 'APNs entitlement' "$(make_fixture bad-apns 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app true CloudKit aps-environment)"
assert_rejected 'CloudKit environment mismatch' "$(make_fixture bad-environment 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app true CloudKit '' Development)"
assert_rejected 'Sign in with Apple entitlement' "$(make_fixture bad-signin 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app true CloudKit '' Production Default)"
assert_rejected 'WeatherKit capability mismatch' "$(make_fixture bad-weatherkit 1.0.0 53 app.seedkeep.ios K7CBQW6MPG iCloud.app.seedkeep applinks:seedkeep.app true CloudKit '' Production '' false)"

# Sample-garden markers are DEBUG-only and must never reach a Release archive.
marked_executable="$(make_fixture marked-executable)"
printf 'payload SeedkeepFixture payload\n' >> "$marked_executable/Products/Applications/Seedkeep.app/Seedkeep"
assert_rejected 'sample-garden marker in executable' "$marked_executable"

marked_dylib="$(make_fixture marked-dylib)"
mkdir -p "$marked_dylib/Products/Applications/Seedkeep.app/Frameworks"
printf 'payload app.seedkeep.fixture\n' > "$marked_dylib/Products/Applications/Seedkeep.app/Frameworks/Seedkeep.debug.dylib"
assert_rejected 'sample-garden marker in debug dylib' "$marked_dylib"

missing_executable="$(make_fixture missing-executable)"
rm -f "$missing_executable/Products/Applications/Seedkeep.app/Seedkeep"
assert_rejected 'missing executable' "$missing_executable"

mkdir -p "$TEST_ROOT/missing.xcarchive/Products/Applications"
assert_rejected 'missing-app' "$TEST_ROOT/missing.xcarchive"
mkdir -p "$TEST_ROOT/multiple.xcarchive/Products/Applications/Seedkeep.app"
mkdir -p "$TEST_ROOT/multiple.xcarchive/Products/Applications/Other.app"
assert_rejected 'multiple-app' "$TEST_ROOT/multiple.xcarchive"

release_root="$TEST_ROOT/release"
mkdir -p "$release_root/scripts" "$release_root/Seedkeep"
cp "$RELEASE_SCRIPT" "$release_root/scripts/release.sh"
cp "$REPO_ROOT/scripts/verify-release-archive.sh" "$release_root/scripts/verify-release-archive.sh"
cp "$REPO_ROOT/scripts/resolve-xcode-developer-dir.sh" "$release_root/scripts/resolve-xcode-developer-dir.sh"
cp "$REPO_ROOT/scripts/test-gate.sh" "$release_root/scripts/test-gate.sh"
cp "$REPO_ROOT/Seedkeep/ExportOptions.plist" "$release_root/Seedkeep/ExportOptions.plist"
sed -i '' "s|/tmp/Seedkeep-build|$TEST_ROOT/Seedkeep-build|g" "$release_root/scripts/release.sh"
cat > "$release_root/project.yml" <<'YAML'
settings:
  MARKETING_VERSION: "1.0.0"
  CURRENT_PROJECT_VERSION: "52"
YAML
mkdir -p "$release_root/Seedkeep/Core/Changelog"
printf 'build: 53\n' > "$release_root/Seedkeep/Core/Changelog/ChangelogData.swift"

call_log="$TEST_ROOT/release-calls.log"
for command in security git xcodegen xcodebuild; do
    cat > "$TEST_ROOT/bin/$command" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$(basename "$0") $*" >> "${ARCHIVE_GATE_CALL_LOG:?}"
case "$(basename "$0")" in
    security) printf 'fixture\n' ;;
    git) exit 0 ;;
    xcodegen) exit 0 ;;
    xcodebuild)
        if [[ "$*" == *" archive" ]]; then
            mkdir -p "$ARCHIVE_GATE_ARCHIVE/Products/Applications/Seedkeep.app"
            : > "$ARCHIVE_GATE_ARCHIVE/Products/Applications/Seedkeep.app/Info.plist"
            printf 'Archive Succeeded\n'
        elif [[ "$*" == *"-exportArchive" ]]; then
            printf 'export reached\n' >> "$ARCHIVE_GATE_EXPORT_MARKER"
            exit 99
        fi
        ;;
esac
STUB
    chmod +x "$TEST_ROOT/bin/$command"
done

mkdir -p "$release_root/Seedkeep"
printf 'not-a-plist\n' > "$release_root/Seedkeep/ExportOptions.plist"
archive_gate_archive="$TEST_ROOT/Seedkeep-build53.xcarchive"
export_marker="$TEST_ROOT/export-reached"
touch "$TEST_ROOT/key.p8"
if release_output="$(PATH="$TEST_ROOT/bin:/usr/bin:/bin" \
    ARCHIVE_GATE_CALL_LOG="$call_log" \
    ARCHIVE_GATE_ARCHIVE="$archive_gate_archive" \
    ARCHIVE_GATE_EXPORT_MARKER="$export_marker" \
    HOME="$TEST_ROOT" \
    DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
    IOS_RELEASE_KEY_ID=fixture IOS_RELEASE_ISSUER_ID=fixture IOS_RELEASE_KEY_PATH="$TEST_ROOT/key.p8" \
    bash "$release_root/scripts/release.sh" --skip-tests --skip-changelog --build 2>&1)"; then
    fail 'release script accepted a malformed archived app'
fi
if [[ "$release_output" != *'archive verification failed'* ]]; then
    fail "release script did not fail at archive verification: $release_output"
fi
grep -q 'xcodebuild .* archive' "$call_log" || fail 'release script did not reach archive creation'
if [[ -e "$export_marker" ]]; then
    fail 'release script reached export after archive verification failure'
fi

printf 'PASS: signed archive validation rejects required mismatches and gates export\n'
