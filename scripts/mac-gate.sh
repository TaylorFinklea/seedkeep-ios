#!/usr/bin/env bash
# Run the Xcode test gate on this Mac for a git ref, in a throwaway worktree,
# and optionally report the result to GitHub as a `mac/test-gate` commit status.
#
# Hosted CI is Linux-only (see .github/workflows/ci.yml); this is where the
# macOS/Xcode half of CI runs instead of on billed GitHub macOS runners.
#
# usage: scripts/mac-gate.sh [--post-status] [--quick] [REF]
#   REF            branch, tag or SHA to test (default: HEAD). Fetched from
#                  origin first when it is not a local revision.
#   --quick        only the macOS app tests (~7 min cold) instead of the full gate
#                  (~12 min: SeedkeepKit, SeedkeepCloudKit, iOS simulator, macOS).
#   --post-status  post pending/success/failure for REF's commit with `gh`.

set -euo pipefail

POST_STATUS=false
QUICK=false
REF=HEAD

fail() {
    echo "[mac-gate] ERROR: $*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --post-status) POST_STATUS=true; shift ;;
        --quick) QUICK=true; shift ;;
        -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
        -*) fail "unknown flag: $1" ;;
        *) REF="$1"; shift ;;
    esac
done

[[ "$(uname -s)" == "Darwin" ]] || fail "mac-gate.sh runs on macOS with Xcode"

REPO_ROOT="$(git -C "$(dirname "${BASH_SOURCE[0]}")/.." rev-parse --show-toplevel)"

if ! SHA="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "$REF^{commit}")"; then
    git -C "$REPO_ROOT" fetch --quiet origin "$REF"
    SHA="$(git -C "$REPO_ROOT" rev-parse --verify FETCH_HEAD^{commit})"
fi

CONTEXT="mac/test-gate"
$QUICK && CONTEXT="mac/macos-tests"

post_status() {
    $POST_STATUS || return 0
    local state="$1" description="$2"
    local slug
    slug="$(git -C "$REPO_ROOT" remote get-url origin | sed -E 's#(git@github.com:|https://github.com/)##; s#\.git$##')"
    gh api --silent "repos/$slug/statuses/$SHA" \
        -f state="$state" -f context="$CONTEXT" -f description="$description" ||
        echo "[mac-gate] warning: could not post $state status" >&2
}

WORKTREE="$(mktemp -d "${TMPDIR:-/tmp}/seedkeep-mac-gate.XXXXXX")"
LOG="$WORKTREE.log"
cleanup() {
    git -C "$REPO_ROOT" worktree remove --force "$WORKTREE" >/dev/null 2>&1 || rm -rf "$WORKTREE"
    git -C "$REPO_ROOT" worktree prune
}
trap cleanup EXIT

git -C "$REPO_ROOT" worktree add --quiet --detach "$WORKTREE" "$SHA"
echo "[mac-gate] testing ${SHA:0:12} in $WORKTREE (log: $LOG)"
post_status pending "Running on $(scutil --get ComputerName 2>/dev/null || hostname)"

START=$SECONDS
set +e
(
    cd "$WORKTREE"
    if $QUICK; then
        command -v xcodegen >/dev/null 2>&1 || { echo "xcodegen is required" >&2; exit 1; }
        xcodegen generate >/dev/null
        bash scripts/require-nonzero-tests.sh --require-both-frameworks "macOS app tests" \
            xcodebuild -project Seedkeep.xcodeproj -scheme Seedkeep \
            -destination 'platform=macOS' -parallel-testing-enabled NO \
            CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO test
    else
        ./scripts/test-gate.sh
    fi
) 2>&1 | tee "$LOG"
STATUS="${PIPESTATUS[0]}"
set -e
ELAPSED=$((SECONDS - START))

if [[ "$STATUS" -eq 0 ]]; then
    post_status success "Passed in ${ELAPSED}s"
    echo "[mac-gate] PASS ${SHA:0:12} in ${ELAPSED}s"
else
    post_status failure "Failed after ${ELAPSED}s (exit $STATUS)"
    echo "[mac-gate] FAIL ${SHA:0:12} after ${ELAPSED}s; log kept at $LOG" >&2
fi
exit "$STATUS"
