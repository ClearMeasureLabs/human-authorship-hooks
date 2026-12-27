#!/bin/sh
# Prove the pre-commit hooks strip an AI trailer and refuse an AI identity.
# POSIX sh. Installs pre-commit into a temporary virtualenv.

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

ha_python() {
	if command -v python3 >/dev/null 2>&1; then
		printf 'python3\n'
	elif command -v python >/dev/null 2>&1; then
		printf 'python\n'
	else
		return 1
	fi
}

ha_native_path() {
	if command -v cygpath >/dev/null 2>&1; then
		cygpath -m "$1"
	else
		printf '%s\n' "$1"
	fi
}

PY=$(ha_python) || {
	printf 'tests/pre-commit.sh: python is required\n' >&2
	exit 1
}

WORKDIR=$(mktemp -d 2>/dev/null || mktemp -d -t ha-precommit)
cleanup() {
	rm -rf "$WORKDIR"
}
trap cleanup EXIT

# Isolate git config so a global core.hooksPath cannot block pre-commit install.
HOME="$WORKDIR/home"
GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
GIT_CONFIG_NOSYSTEM=1
PRE_COMMIT_HOME="$WORKDIR/pre-commit-cache"
export HOME GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM PRE_COMMIT_HOME
mkdir -p "$HOME"
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR

# Install into a temp directory. A virtualenv is unnecessary, and some
# Linux images ship Python without ensurepip.
PYDEPS="$WORKDIR/pydeps"
"$PY" -m pip install --disable-pip-version-check -q --target "$PYDEPS" pre-commit
PYTHONPATH="$PYDEPS${PYTHONPATH:+:$PYTHONPATH}"
export PYTHONPATH
PRE_COMMIT_BIN="$WORKDIR/pre-commit"
cat > "$PRE_COMMIT_BIN" <<EOF
#!/bin/sh
exec "$PY" -m pre_commit "\$@"
EOF
chmod +x "$PRE_COMMIT_BIN"

REPO_URL=$(ha_native_path "$ROOT")
REPO_REV=$(git -C "$ROOT" rev-parse HEAD)
CONSUMER="$WORKDIR/consumer"
mkdir -p "$CONSUMER"
cd "$CONSUMER"
git init -q
git config user.name "Test Human"
git config user.email "human@example.com"
git config commit.gpgsign false
git config core.autocrlf false

cat > .pre-commit-config.yaml <<EOF
default_install_hook_types:
  - commit-msg
  - prepare-commit-msg
repos:
  - repo: $REPO_URL
    rev: $REPO_REV
    hooks:
      - id: human-author-commit-msg
      - id: human-author-prepare-commit-msg
EOF

"$PRE_COMMIT_BIN" install --hook-type commit-msg --hook-type prepare-commit-msg >/dev/null

if doctor_out=$("$ROOT/bin/human-author" doctor 2>&1); then
	case $doctor_out in
		*"status: protected (installed via pre-commit)"*)
			pass "doctor detects hooks installed by pre-commit"
			;;
		*)
			fail "doctor detects hooks installed by pre-commit" "$doctor_out"
			;;
	esac
else
	fail "doctor detects hooks installed by pre-commit" "$doctor_out"
fi

echo a > file.txt
git add file.txt
git commit -q -m "$(printf 'Strip trailer\n\nCo-authored-by: Claude <noreply@anthropic.com>\n\nCo-authored-by: Copilot <copilot@github.com>\n')"
msg=$(git log -1 --format=%B)
case $msg in
	*noreply@anthropic.com*|*copilot@github.com*)
		fail "pre-commit strips Claude and Copilot trailers" "$msg"
		;;
	*)
		pass "pre-commit strips Claude and Copilot trailers"
		;;
esac
case $msg in
	*"Strip trailer"*)
		pass "pre-commit keeps the human subject"
		;;
	*)
		fail "pre-commit keeps the human subject" "$msg"
		;;
esac

echo b > file2.txt
git add file2.txt
if GIT_AUTHOR_NAME="Cursor Agent" GIT_AUTHOR_EMAIL="cursoragent@cursor.com" \
	git commit -q -m "AI author" >"$WORKDIR/identity.out" 2>"$WORKDIR/identity.err"; then
	fail "pre-commit refuses AI author identity" "commit succeeded"
else
	pass "pre-commit refuses AI author identity"
	if grep -q "refusing commit" "$WORKDIR/identity.err"; then
		pass "pre-commit identity refusal explains the rejection"
	else
		fail "pre-commit identity refusal explains the rejection" "$(cat "$WORKDIR/identity.err")"
	fi
fi
if git log -1 --format=%s | grep -q "AI author"; then
	fail "pre-commit leaves no AI-authored commit" "commit was recorded"
else
	pass "pre-commit leaves no AI-authored commit"
fi

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
	exit 1
fi
exit 0
