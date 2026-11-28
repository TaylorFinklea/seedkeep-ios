#!/usr/bin/env bash
# App Store screenshots for iPhone (6.9-inch, 1320x2868) and iPad (13-inch, 2064x2752), either orientation.
#
# Makes setup and capture repeatable; moving between screens is done by hand (or with the simulator
# tools) between captures. Files land in build/appstore-screenshots/<device>/NN-<name>.png (build/ is
# ignored). Frames, in order: 01-seeds 02-seed-detail 03-garden 04-journal 05-today 06-import.
#
# Usage:
#   scripts/appstore-screenshots.sh setup   <udid> [extra launch args...]  build Debug, install, set the
#                                                  status bar and light mode, launch the sample garden
#   scripts/appstore-screenshots.sh launch  <udid> [extra launch args...]  relaunch only (e.g. frame 06:
#                                                  -SeedkeepCSVImportFixture -SeedkeepCSVImportAliasFixture)
#   scripts/appstore-screenshots.sh capture <udid> <NN-name>               save one frame, alpha removed
#   scripts/appstore-screenshots.sh verify                                 check every saved frame's size
#
# Use only the dedicated screenshot simulators ("Seedkeep Screenshots", "Seedkeep Screenshots iPad"):
# frame 02 opens the photo picker, so its library must hold only images added with `simctl addmedia`.
# Never the owner's-photo or Portview simulators. Mac frames are taken separately (see the release plan).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp=""  # capture's scratch folder; global so the EXIT trap can still see it
OUT_ROOT="$REPO_ROOT/build/appstore-screenshots"
DERIVED_DATA="$REPO_ROOT/build/appstore-screenshots-dd"
APP="$DERIVED_DATA/Build/Products/Debug-iphonesimulator/Seedkeep.app"

fail() {
    echo "[appstore-screenshots] ERROR: $*" >&2
    exit 1
}

usage() {
    fail "usage: scripts/appstore-screenshots.sh setup|launch <udid> [args...] | capture <udid> <NN-name> | verify"
}

# The device folder and the exact pixel size App Store Connect expects. Only the two dedicated screenshot
# simulators pass, by name and type, so no other simulator is ever relaunched or captured.
device_info() {
    local udid="$1" plist type name
    plist="$HOME/Library/Developer/CoreSimulator/Devices/$udid/device.plist"
    type="$(plutil -extract deviceType raw "$plist" 2>/dev/null)" || fail "simulator $udid not found"
    name="$(plutil -extract name raw "$plist" 2>/dev/null)" || fail "simulator $udid has no name"
    case "$name|$type" in
        "Seedkeep Screenshots|"*iPhone-17-Pro-Max*) echo "iphone 1320 2868" ;;
        "Seedkeep Screenshots iPad|"*iPad-Pro-13-inch*) echo "ipad 2064 2752" ;;
        *) fail "simulator $udid is \"$name\" ($type); use \"Seedkeep Screenshots\" (iPhone 17 Pro Max) or \"Seedkeep Screenshots iPad\" (iPad Pro 13-inch)" ;;
    esac
}

bundle_id() {
    /usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist"
}

launch() {
    local udid="$1" id
    shift
    device_info "$udid" >/dev/null
    [[ -d "$APP" ]] || fail "no built app; run setup first"
    id="$(bundle_id)" || fail "cannot read the bundle identifier from $APP"
    # Reapplied on every launch: a simulator reboot clears the status bar override.
    xcrun simctl ui "$udid" appearance light
    xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
        --cellularBars 4 --wifiBars 3
    xcrun simctl terminate "$udid" "$id" >/dev/null 2>&1 || true
    xcrun simctl launch "$udid" "$id" -SeedkeepFixture "$@" >/dev/null
    echo "[appstore-screenshots] launched $id on $udid with -SeedkeepFixture $*"
}

setup() {
    local udid="$1"
    shift
    device_info "$udid" >/dev/null
    xcrun simctl boot "$udid" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$udid" >/dev/null
    cd "$REPO_ROOT"
    command -v xcodegen >/dev/null 2>&1 || fail "xcodegen is required"
    xcodegen generate >/dev/null
    mkdir -p "$DERIVED_DATA"
    echo "[appstore-screenshots] building Debug for the simulator"
    xcodebuild -project Seedkeep.xcodeproj -scheme Seedkeep -configuration Debug \
        -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$DERIVED_DATA" \
        CODE_SIGNING_ALLOWED=NO build >"$DERIVED_DATA.log" 2>&1 \
        || fail "build failed; see $DERIVED_DATA.log"
    xcrun simctl install "$udid" "$APP"
    launch "$udid" "$@"
}

capture() {
    local udid="$1" name="$2" info dir width height file
    [[ "$name" =~ ^0[1-6]-[a-z-]+$ ]] || fail "frame name must look like 01-seeds"
    info="$(device_info "$udid")"
    read -r dir width height <<<"$info"
    mkdir -p "$OUT_ROOT/$dir"
    file="$OUT_ROOT/$dir/$name.png"
    # Beside the output, on the same filesystem, so the final mv is an atomic rename.
    tmp="$(mktemp -d "$OUT_ROOT/$dir/.capture.XXXXXX")"
    trap '/bin/rm -rf "$tmp"' EXIT
    xcrun simctl io "$udid" screenshot --type=png "$tmp/raw.png" >/dev/null
    # Through best-quality JPEG and back drops the alpha channel App Store Connect rejects.
    sips -s format jpeg -s formatOptions best "$tmp/raw.png" --out "$tmp/flat.jpg" >/dev/null
    sips -s format png "$tmp/flat.jpg" --out "$tmp/$name.png" >/dev/null
    # Checked before it replaces anything, so a bad capture never overwrites a good frame.
    check "$tmp/$name.png" "$width" "$height" >/dev/null \
        || fail "capture is not ${width}x${height} (either way round) without alpha; $file left unchanged"
    mv -f "$tmp/$name.png" "$file"
    check "$file" "$width" "$height"
}

check() {
    local file="$1" width="$2" height="$3" w h a
    w="$(sips -g pixelWidth "$file" | awk '/pixelWidth/ {print $2}')"
    h="$(sips -g pixelHeight "$file" | awk '/pixelHeight/ {print $2}')"
    a="$(sips -g hasAlpha "$file" | awk '/hasAlpha/ {print $2}')"
    # Portrait or landscape: App Store Connect takes either orientation of the exact size.
    if [[ ( "$w" == "$width" && "$h" == "$height" || "$w" == "$height" && "$h" == "$width" ) && "$a" == "no" ]]; then
        echo "PASS ${file#"$REPO_ROOT"/} ${w}x${h} hasAlpha=$a"
    else
        echo "FAIL ${file#"$REPO_ROOT"/} ${w}x${h} hasAlpha=$a (expected ${width}x${height} either way round, no alpha)"
        return 1
    fi
}

# Every frame of both sets must be present and pass.
verify() {
    local status=0 spec dir width height frame file
    for spec in "iphone 1320 2868" "ipad 2064 2752"; do
        read -r dir width height <<<"$spec"
        for frame in 01-seeds 02-seed-detail 03-garden 04-journal 05-today 06-import; do
            file="$OUT_ROOT/$dir/$frame.png"
            if [[ -f "$file" ]]; then
                check "$file" "$width" "$height" || status=1
            else
                echo "MISSING ${file#"$REPO_ROOT"/}"
                status=1
            fi
        done
    done
    return "$status"
}

[[ $# -ge 1 ]] || usage
command="$1"
shift
case "$command" in
    setup) [[ $# -ge 1 ]] || usage; setup "$@" ;;
    launch) [[ $# -ge 1 ]] || usage; launch "$@" ;;
    capture) [[ $# -eq 2 ]] || usage; capture "$@" ;;
    verify) [[ $# -eq 0 ]] || usage; verify ;;
    *) usage ;;
esac
