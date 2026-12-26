#!/bin/sh
# Exercise the composite action script against a temporary repository.

set -e

ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
PASS=0
FAIL=0

pass() {
	PASS=$((PASS + 1))
	printf 'ok %s\n' "$1"
}

fail() {
	FAIL=$((FAIL + 1))
	printf 'not ok %s\n' "$1"
	if [ -n "${2-}" ]; then
		printf '  %s\n' "$2"
	fi
}

WORKDIR=$(mktemp -d 2>/dev/null || mktemp -d -t ha-action)
trap 'rm -rf "$WORKDIR"' EXIT

HOME="$WORKDIR/home"
GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
GIT_CONFIG_NOSYSTEM=1
export HOME GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
mkdir -p "$HOME"
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR

REPO="$WORKDIR/repo"
mkdir -p "$REPO"
cd "$REPO"
git init -q
git config user.name "Test Human"
git config user.email "human@example.com"
git config commit.gpgsign false
echo a > file.txt
git add file.txt
git commit -q -m "Clean base"
base=$(git rev-parse HEAD)
echo b > file.txt
git add file.txt
git commit -q -m "$(printf 'Dirty\n\nCo-authored-by: Claude <noreply@anthropic.com>\n')"
head=$(git rev-parse HEAD)

summary="$WORKDIR/summary"
: >"$summary"

if HA_RANGE="$base..$head" HA_MODE=fail GITHUB_STEP_SUMMARY="$summary" \
	sh "$ROOT/action/check.sh" >"$WORKDIR/fail.out" 2>"$WORKDIR/fail.err"; then
	fail "action fail mode rejects AI trailer" "action succeeded"
else
	pass "action fail mode rejects AI trailer"
fi
if grep -q "FAIL $head" "$WORKDIR/fail.out" && grep -q "FAIL $head" "$summary"; then
	pass "action summary lists the offending commit"
else
	fail "action summary lists the offending commit" "$(cat "$WORKDIR/fail.out" "$summary")"
fi

if HA_RANGE="$base..$head" HA_MODE=warn \
	sh "$ROOT/action/check.sh" >"$WORKDIR/warn.out" 2>"$WORKDIR/warn.err"; then
	pass "action warn mode succeeds"
else
	fail "action warn mode succeeds" "$(cat "$WORKDIR/warn.err")"
fi

if HA_RANGE="$base" HA_MODE=fail \
	sh "$ROOT/action/check.sh" >"$WORKDIR/clean.out" 2>"$WORKDIR/clean.err"; then
	pass "action passes a clean commit"
else
	fail "action passes a clean commit" "$(cat "$WORKDIR/clean.out" "$WORKDIR/clean.err")"
fi

# pull_request range uses the event SHAs when range is empty.
if HA_RANGE= HA_MODE=fail GITHUB_EVENT_NAME=pull_request \
	HA_PR_BASE="$base" HA_PR_HEAD="$head" \
	sh "$ROOT/action/check.sh" >"$WORKDIR/pr.out" 2>"$WORKDIR/pr.err"; then
	fail "action pull_request range rejects AI trailer" "action succeeded"
else
	pass "action pull_request range rejects AI trailer"
fi

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
	exit 1
fi
exit 0
