#!/usr/bin/env bash

set -euo pipefail

fail() {
    printf 'archive verification failed: %s\n' "$1" >&2
    exit 1
}

[[ $# -eq 3 || $# -eq 4 ]] || fail 'usage: verify-release-archive.sh ARCHIVE_PATH EXPECTED_VERSION EXPECTED_BUILD [ios|macos]'

archive_path="$1"
expected_version="$2"
expected_build="$3"
platform="${4-ios}"
[[ "$platform" == ios || "$platform" == macos ]] || fail 'platform must be ios or macos'
[[ -n "$expected_version" && -n "$expected_build" ]] || fail 'expected version and build must be non-empty'
[[ -d "$archive_path" ]] || fail 'archive path is not a directory'

applications_path="$archive_path/Products/Applications"
[[ -d "$applications_path" ]] || fail 'archive has no Products/Applications directory'

apps=()
while IFS= read -r app; do
    apps+=("$app")
done < <(find "$applications_path" -mindepth 1 -maxdepth 1 -type d -name '*.app' -print)
[[ ${#apps[@]} -eq 1 ]] || fail "expected exactly one archived app, found ${#apps[@]}"

app_path="${apps[0]}"
# An iOS bundle is flat. A Mac bundle keeps its Info.plist, executable and resources under Contents/.
if [[ "$platform" == macos ]]; then
    info_plist="$app_path/Contents/Info.plist"
    executable_dir="$app_path/Contents/MacOS"
    resources_dir="$app_path/Contents/Resources"
else
    info_plist="$app_path/Info.plist"
    executable_dir="$app_path"
    resources_dir="$app_path"
fi
[[ -f "$info_plist" ]] || fail 'archived app has no Info.plist'
plutil -lint "$info_plist" >/dev/null 2>&1 || fail 'archived app Info.plist is malformed'

plist_value() {
    local key="$1"
    plutil -extract "$key" raw -o - "$info_plist" 2>/dev/null
}

expect_value() {
    local key="$1"
    local expected="$2"
    local label="$3"
    local actual
    actual="$(plist_value "$key")" || fail "missing or malformed $label"
    [[ "$actual" == "$expected" ]] || fail "$label mismatch"
}

expect_value CFBundleShortVersionString "$expected_version" 'archive version'
expect_value CFBundleVersion "$expected_build" 'archive build'
expect_value CFBundleIdentifier app.seedkeep.ios 'bundle identifier'

# App Store Connect rejects an upload without a privacy manifest, and asks the export-compliance
# question by hand for every build that does not declare the encryption key.
[[ -f "$resources_dir/PrivacyInfo.xcprivacy" ]] || fail 'archived app has no privacy manifest'
encryption_type="$(plutil -type ITSAppUsesNonExemptEncryption "$info_plist" 2>/dev/null)" || fail 'archived app is missing the export-compliance declaration'
encryption="$(plist_value ITSAppUsesNonExemptEncryption)" || fail 'archived app is missing the export-compliance declaration'
[[ "$encryption_type" == bool && "$encryption" == false ]] || fail 'archived app is missing the export-compliance declaration'

# The climate table and its sources note must be the files committed at HEAD, the release
# commit, not whatever is in the working tree. This runs before export, so a stale table stops
# the upload.
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
for climate_file in zip_climate.csv SOURCES.md; do
    [[ -f "$resources_dir/$climate_file" ]] || fail "archived app has no $climate_file"
    git -C "$repo_root" show "HEAD:Seedkeep/Resources/Climate/$climate_file" \
        | cmp -s - "$resources_dir/$climate_file" \
        || fail "archived $climate_file differs from the committed file"
done

if [[ "$platform" == macos ]]; then
    [[ -f "$resources_dir/AppIcon.icns" ]] || fail 'archived Mac app has no app icon'
    expect_value LSApplicationCategoryType public.app-category.lifestyle 'app category'
fi

codesign --verify --deep --strict "$app_path" >/dev/null 2>&1 || fail 'archived app signature verification failed'

entitlements_path="$(mktemp "${TMPDIR:-/tmp}/seedkeep-archive-entitlements.XXXXXX")"
cleanup() {
    rm -f "$entitlements_path"
}
trap cleanup EXIT

codesign -d --entitlements :- "$app_path" >"$entitlements_path" 2>/dev/null || fail 'codesign could not read archived app entitlements'
plutil -lint "$entitlements_path" >/dev/null 2>&1 || fail 'archived app entitlements are malformed'

codesign_details="$(codesign -dv "$app_path" 2>&1)" || fail 'codesign could not inspect archived app identity'
team_identifier="$(printf '%s\n' "$codesign_details" | awk -F= '$1 == "TeamIdentifier" { print $2 }')"
[[ "$team_identifier" == K7CBQW6MPG ]] || fail 'TeamIdentifier mismatch'

entitlement_value() {
    local key="$1"
    /usr/libexec/PlistBuddy -c "Print :$key" "$entitlements_path" 2>/dev/null
}

expect_entitlement() {
    local key="$1"
    local expected="$2"
    local label="$3"
    local actual
    actual="$(entitlement_value "$key")" || fail "missing or malformed $label"
    [[ "$actual" == "$expected" ]] || fail "$label mismatch"
}

array_contains() {
    local key="$1"
    local expected="$2"
    local label="$3"
    local index=0
    local value
    while value="$(/usr/libexec/PlistBuddy -c "Print :$key:$index" "$entitlements_path" 2>/dev/null)"; do
        [[ "$value" == "$expected" ]] && return 0
        index=$((index + 1))
    done
    fail "missing or malformed $label"
}

expect_entitlement 'com.apple.developer.team-identifier' K7CBQW6MPG 'TeamIdentifier'
array_contains 'com.apple.developer.icloud-container-identifiers' iCloud.app.seedkeep 'Production iCloud container'
expect_entitlement 'com.apple.developer.icloud-container-environment' Production 'CloudKit container environment'
array_contains 'com.apple.developer.associated-domains' applinks:seedkeep.app 'associated domain'
expect_entitlement 'com.apple.developer.usernotifications.time-sensitive' true 'time-sensitive notification entitlement'
array_contains 'com.apple.developer.icloud-services' CloudKit 'CloudKit service entitlement'
expect_entitlement 'com.apple.developer.weatherkit' true 'WeatherKit capability'
if [[ "$platform" == macos ]]; then
    expect_entitlement 'com.apple.security.app-sandbox' true 'App Sandbox entitlement'
fi

if /usr/libexec/PlistBuddy -c 'Print :aps-environment' "$entitlements_path" >/dev/null 2>&1; then
    fail 'forbidden aps-environment entitlement is present'
fi
# N3: the server is retired, so the app no longer signs in with Apple.
if /usr/libexec/PlistBuddy -c 'Print :com.apple.developer.applesignin' "$entitlements_path" >/dev/null 2>&1; then
    fail 'forbidden Sign in with Apple entitlement is present'
fi

# Sample-garden mode is DEBUG-only (`-SeedkeepFixture`). Nothing from it may survive into an
# archived app: no executable or dylib in the bundle may carry its markers. Fails closed when the
# executable is missing.
executable_name="$(plist_value CFBundleExecutable)" || fail 'missing or malformed CFBundleExecutable'
[[ -n "$executable_name" ]] || fail 'archived app has an empty CFBundleExecutable'
[[ -f "$executable_dir/$executable_name" ]] || fail 'archived app executable is missing'
while IFS= read -r -d '' binary; do
    for marker in SeedkeepFixture app.seedkeep.fixture FixtureSampleGarden; do
        if grep -aq -- "$marker" "$binary"; then
            fail "archived app contains DEBUG-only sample-garden code ($marker)"
        fi
    done
done < <(find "$app_path" -type f \( -name "$executable_name" -o -name '*.dylib' \) -print0)

printf 'PASS: archived %s app matches version %s (%s), Production CloudKit, and required entitlements\n' \
    "$platform" "$expected_version" "$expected_build"
