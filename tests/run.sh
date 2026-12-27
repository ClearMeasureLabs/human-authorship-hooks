#!/bin/sh
# Automated tests for human-authorship-hooks. POSIX sh. No test framework required.

ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
HA="$ROOT/bin/human-author"
PASS=0
FAIL=0
FAILED_NAMES=

# Keep the suite independent of the caller's git config, including a
# global core.hooksPath that would bypass repository hooks.
HA_TEST_ROOT=$(mktemp -d 2>/dev/null || mktemp -d -t human-author-test)
mkdir -p "$HA_TEST_ROOT/home" "$HA_TEST_ROOT/tmp"
HOME=$HA_TEST_ROOT/home
TMPDIR=$HA_TEST_ROOT/tmp
GIT_CONFIG_GLOBAL=$HOME/.gitconfig
GIT_CONFIG_NOSYSTEM=1
XDG_CONFIG_HOME=$HOME/.config
export HOME TMPDIR GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM XDG_CONFIG_HOME
unset GIT_CONFIG GIT_CONFIG_PARAMETERS GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR
git config --global user.name "Test Human"
git config --global user.email "human@example.com"
git config --global commit.gpgsign false
git config --global init.defaultBranch master
trap 'rm -rf "$HA_TEST_ROOT"' EXIT

pass() {
	PASS=$((PASS + 1))
	printf 'ok %s\n' "$1"
}

fail() {
	FAIL=$((FAIL + 1))
	FAILED_NAMES="$FAILED_NAMES
  $1"
	printf 'not ok %s\n' "$1"
	if [ -n "${2-}" ]; then
		printf '  %s\n' "$2"
	fi
}

assert_eq() {
	_name=$1
	_expected=$2
	_actual=$3
	if [ "$_expected" = "$_actual" ]; then
		pass "$_name"
	else
		fail "$_name" "expected [$_expected] got [$_actual]"
	fi
}

assert_contains() {
	_name=$1
	_hay=$2
	_needle=$3
	case $_hay in
		*"$_needle"*) pass "$_name" ;;
		*) fail "$_name" "missing [$_needle] in [$_hay]" ;;
	esac
}

assert_not_contains() {
	_name=$1
	_hay=$2
	_needle=$3
	case $_hay in
		*"$_needle"*) fail "$_name" "unexpected [$_needle] in [$_hay]" ;;
		*) pass "$_name" ;;
	esac
}

clean_msg() {
	_in=$1
	_tmp=$(mktemp)
	cp "$_in" "$_tmp"
	"$HA" print-message "$_tmp"
	rm -f "$_tmp"
}

# Write stdin to a temp file and return the cleaned message.
clean_text() {
	_tmp=$(mktemp)
	cat > "$_tmp"
	"$HA" print-message "$_tmp"
	rm -f "$_tmp"
}

new_repo() {
	_dir=$(mktemp -d)
	(
		cd "$_dir" || exit 1
		git init -q
		git config user.name "Test Human"
		git config user.email "human@example.com"
		git config commit.gpgsign false
		git config core.autocrlf false
	)
	printf '%s\n' "$_dir"
}

# ---------------------------------------------------------------------------
# Message fixtures
# ---------------------------------------------------------------------------

test_fixture_files() {
	out=$(clean_msg "$ROOT/tests/fixtures/claude.txt")
	assert_not_contains "fixture claude trailer stripped" "$out" "noreply@anthropic.com"
	assert_not_contains "fixture claude session stripped" "$out" "Claude-Session"
	out=$(clean_msg "$ROOT/tests/fixtures/copilot.txt")
	assert_not_contains "fixture copilot trailer stripped" "$out" "Copilot"
	out=$(clean_msg "$ROOT/tests/fixtures/cursor.txt")
	assert_not_contains "fixture cursor trailer stripped" "$out" "cursoragent"
	out=$(clean_msg "$ROOT/tests/fixtures/human-coauthor.txt")
	assert_contains "fixture human coauthor kept" "$out" "Jan Kotas"
	out=$(clean_msg "$ROOT/tests/fixtures/prose.txt")
	assert_contains "fixture prose kept" "$out" "mention Copilot and Claude"
	out=$(clean_msg "$ROOT/tests/fixtures/codex.txt")
	assert_not_contains "fixture codex trailer stripped" "$out" "noreply@openai.com"
	out=$(clean_msg "$ROOT/tests/fixtures/junie.txt")
	assert_not_contains "fixture junie trailer stripped" "$out" "junie@jetbrains.com"
	out=$(clean_msg "$ROOT/tests/fixtures/aider.txt")
	assert_not_contains "fixture aider trailer stripped" "$out" "aider@aider.chat"
	assert_eq "fixture aider prefix stripped" "fix the build" "$out"
	out=$(clean_msg "$ROOT/tests/fixtures/copilot-cloud.txt")
	assert_not_contains "fixture copilot cloud trailer stripped" "$out" "copilot-swe-agent"
	assert_contains "fixture copilot cloud human kept" "$out" "human@example.com"
	assert_not_contains "fixture agent logs stripped" "$out" "Agent-Logs-Url"
	out=$(clean_msg "$ROOT/tests/fixtures/claude-footer.txt")
	assert_not_contains "fixture claude footer stripped" "$out" "Generated with"
	assert_contains "fixture claude footer body kept" "$out" "Body stays."
}

test_claude_trailer() {
	out=$(clean_text <<'EOF'
Fix crash

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
EOF
)
	assert_not_contains "claude trailer stripped" "$out" "Co-Authored-By"
	assert_contains "claude subject kept" "$out" "Fix crash"
}

test_claude_session_and_footer() {
	out=$(clean_text <<'EOF'
Add login

Body stays.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_123
EOF
)
	assert_contains "claude body kept" "$out" "Body stays."
	assert_not_contains "claude footer stripped" "$out" "Generated with"
	assert_not_contains "claude session stripped" "$out" "Claude-Session"
	assert_not_contains "claude coauthor stripped" "$out" "noreply@anthropic.com"
}

test_copilot_cli() {
	out=$(clean_text <<'EOF'
Tidy tests

Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>
EOF
)
	assert_not_contains "copilot cli trailer stripped" "$out" "223556219+Copilot"
}

test_copilot_app_and_autofix() {
	out=$(clean_text <<'EOF'
Autofix

Co-authored-by: Copilot App <175728472+Copilot@users.noreply.github.com>
Co-authored-by: Copilot Autofix powered by AI <175728472+Copilot@users.noreply.github.com>
EOF
)
	assert_not_contains "copilot app stripped" "$out" "Copilot App"
	assert_not_contains "copilot autofix stripped" "$out" "Autofix powered"
}

test_copilot_swe_agent_trailer() {
	out=$(clean_text <<'EOF'
Cloud change

Co-authored-by: copilot-swe-agent[bot] <198982749+Copilot@users.noreply.github.com>
Co-authored-by: human@example.com
Agent-Logs-Url: https://github.com/org/repo/agents/sessions/abc123
EOF
)
	assert_not_contains "swe agent trailer stripped" "$out" "copilot-swe-agent"
	assert_not_contains "agent logs stripped by default" "$out" "Agent-Logs-Url"
	assert_contains "human email coauthor kept" "$out" "Co-authored-by: human@example.com"
}

test_copilot_vscode() {
	out=$(clean_text <<'EOF'
Editor assist

Co-authored-by: Copilot <copilot@github.com>
EOF
)
	assert_not_contains "copilot vscode trailer stripped" "$out" "copilot@github.com"
}

test_cursor() {
	out=$(clean_text <<'EOF'
Cursor change

Co-authored-by: Cursor <cursoragent@cursor.com>
Made-with: Cursor
EOF
)
	assert_not_contains "cursor coauthor stripped" "$out" "cursoragent@cursor.com"
	assert_not_contains "made-with cursor stripped" "$out" "Made-with"
}

test_cursor_agent_name() {
	out=$(clean_text <<'EOF'
Cloud cursor

Co-authored-by: Cursor Agent <cursoragent@cursor.com>
EOF
)
	assert_not_contains "cursor agent trailer stripped" "$out" "Cursor Agent"
}

test_codex() {
	out=$(clean_text <<'EOF'
Codex change

Co-authored-by: Codex <noreply@openai.com>
EOF
)
	assert_not_contains "codex trailer stripped" "$out" "noreply@openai.com"
}

test_junie() {
	out=$(clean_text <<'EOF'
Junie change

Co-authored-by: Junie <junie@jetbrains.com>
EOF
)
	assert_not_contains "junie trailer stripped" "$out" "junie@jetbrains.com"
}

test_claude_github_account() {
	out=$(clean_text <<'EOF'
Claude account

Co-authored-by: Claude <242468646+Claude@users.noreply.github.com>
EOF
)
	assert_not_contains "claude github account stripped" "$out" "242468646+Claude"
}

test_aider_trailer() {
	out=$(clean_text <<'EOF'
Aider change

Co-authored-by: aider (gpt-4o) <aider@aider.chat>
EOF
)
	assert_not_contains "aider trailer stripped" "$out" "aider@aider.chat"
}

test_aider_prefix() {
	out=$(clean_text <<'EOF'
aider: fix the build
EOF
)
	assert_eq "aider subject prefix stripped" "fix the build" "$out"
}

test_devin_gemini_windsurf_q() {
	out=$(clean_text <<'EOF'
Several tools

Co-authored-by: Devin <devin@cognition.ai>
Co-authored-by: Gemini <gemini@google.com>
Co-authored-by: Windsurf <noreply@windsurf.com>
Co-authored-by: Amazon Q Developer <amazon-q@example.invalid>
EOF
)
	assert_not_contains "devin stripped" "$out" "Devin"
	assert_not_contains "gemini stripped" "$out" "gemini@google.com"
	assert_not_contains "windsurf stripped" "$out" "Windsurf"
	assert_not_contains "amazon q name stripped" "$out" "Amazon Q"
}

test_case_insensitive_key() {
	out=$(clean_text <<'EOF'
Case

CO-AUTHORED-BY: Claude <noreply@anthropic.com>
co-authored-by: Codex <noreply@openai.com>
EOF
)
	assert_not_contains "uppercase trailer key stripped" "$out" "anthropic.com"
	assert_not_contains "lowercase trailer key stripped" "$out" "openai.com"
}

test_human_coauthor_kept() {
	out=$(clean_text <<'EOF'
Shared fix

Co-authored-by: Jan Kotas <jkotas@microsoft.com>
Signed-off-by: Test Human <human@example.com>
EOF
)
	assert_contains "human coauthor kept" "$out" "Jan Kotas <jkotas@microsoft.com>"
	assert_contains "signed-off-by kept" "$out" "Signed-off-by: Test Human"
}

test_human_named_claude_kept() {
	out=$(clean_text <<'EOF'
Pair

Co-authored-by: Claude Dupont <claude.dupont@example.com>
EOF
)
	assert_contains "human named Claude kept" "$out" "Claude Dupont"
}

test_dependabot_kept() {
	out=$(clean_text <<'EOF'
Bump dep

Co-authored-by: dependabot[bot] <49699333+dependabot[bot]@users.noreply.github.com>
EOF
)
	assert_contains "dependabot coauthor kept" "$out" "dependabot[bot]"
}

test_staff_email_kept() {
	out=$(clean_text <<'EOF'
Vendor employee

Co-authored-by: Jane Smith <jane@anthropic.com>
EOF
)
	assert_contains "vendor staff coauthor kept" "$out" "jane@anthropic.com"
}

test_prose_mention_kept() {
	out=$(clean_text <<'EOF'
Document assistant usage

The notes mention Copilot and Claude in prose.
Generated reports are unrelated.
Made with care by the team.
EOF
)
	assert_contains "prose copilot kept" "$out" "mention Copilot and Claude"
	assert_contains "prose generated kept" "$out" "Generated reports are unrelated."
	assert_contains "prose made with kept" "$out" "Made with care by the team."
}

test_crlf() {
	_tmp=$(mktemp)
	printf 'CRLF subject\r\n\r\nCo-authored-by: Codex <noreply@openai.com>\r\nSigned-off-by: Ann <ann@example.com>\r\n' > "$_tmp"
	out=$("$HA" print-message "$_tmp")
	rm -f "$_tmp"
	assert_not_contains "crlf ai trailer stripped" "$out" "Codex"
	assert_contains "crlf human trailer kept" "$out" "Signed-off-by: Ann"
	assert_contains "crlf subject kept" "$out" "CRLF subject"
}

test_multiple_trailers() {
	out=$(clean_text <<'EOF'
Many trailers

Co-authored-by: Claude <noreply@anthropic.com>
Co-authored-by: Jan Kotas <jkotas@microsoft.com>
Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>
Co-authored-by: Cursor <cursoragent@cursor.com>
Reviewed-by: Pat Reviewer <pat@example.com>
EOF
)
	assert_contains "multi human coauthor kept" "$out" "Jan Kotas"
	assert_contains "multi reviewed-by kept" "$out" "Reviewed-by: Pat Reviewer"
	assert_not_contains "multi claude stripped" "$out" "noreply@anthropic.com"
	assert_not_contains "multi copilot stripped" "$out" "223556219"
	assert_not_contains "multi cursor stripped" "$out" "cursoragent"
}

test_folded_trailer() {
	out=$(clean_text <<'EOF'
Folded

Co-authored-by: Claude
  <noreply@anthropic.com>
Signed-off-by: Ann <ann@example.com>
EOF
)
	assert_not_contains "folded ai trailer stripped" "$out" "noreply@anthropic.com"
	assert_contains "folded human trailer kept" "$out" "Signed-off-by: Ann"
}

test_trailer_not_in_title() {
	out=$(clean_text <<'EOF'
Co-authored-by: Claude <noreply@anthropic.com>
EOF
)
	# A one-paragraph message has no trailer block. Leave the subject alone
	# rather than rewriting a title that happens to look like a trailer.
	assert_contains "title-only trailer-like subject kept" "$out" "Co-authored-by: Claude"
}

test_mixed_last_paragraph() {
	out=$(clean_text <<'EOF'
Mixed

This paragraph mentions Copilot.
Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>
EOF
)
	assert_contains "mixed prose kept" "$out" "This paragraph mentions Copilot."
	assert_not_contains "mixed trailing trailer stripped" "$out" "223556219+Copilot"
}

test_comments_preserved() {
	out=$(clean_text <<'EOF'
Editor commit

Co-authored-by: Junie <junie@jetbrains.com>

# Please enter the commit message for your changes.
# Changes:
#	modified:   file.txt
EOF
)
	assert_not_contains "commented message ai stripped" "$out" "Junie"
	assert_contains "git comment preserved" "$out" "Please enter the commit message"
}

test_metadata_can_be_kept() {
	repo=$(new_repo)
	out=$(
		cd "$repo" || exit 1
		git config human-author.stripMetadata false
		clean_text <<'EOF'
Keep session

Claude-Session: https://claude.ai/code/session_123
Co-authored-by: Claude <noreply@anthropic.com>
EOF
	)
	assert_contains "metadata kept when configured" "$out" "Claude-Session"
	assert_not_contains "coauthor still stripped when metadata kept" "$out" "noreply@anthropic.com"
	rm -rf "$repo"
}

test_assisted_by() {
	repo=$(new_repo)
	out=$(
		cd "$repo" || exit 1
		git config human-author.assistedBy true
		clean_text <<'EOF'
Disclose

Co-authored-by: Claude <noreply@anthropic.com>
EOF
	)
	assert_contains "assisted-by added" "$out" "Assisted-by: Claude"
	assert_not_contains "assisted-by replaces coauthor" "$out" "Co-authored-by: Claude"
	rm -rf "$repo"
}

test_deny_and_allow() {
	repo=$(new_repo)
	out=$(
		cd "$repo" || exit 1
		git config --add human-author.denyEmail 'bot@example\.corp'
		git config --add human-author.allowName 'Claude Dupont'
		clean_text <<'EOF'
Config

Co-authored-by: Internal Bot <bot@example.corp>
Co-authored-by: Claude Dupont <claude.dupont@example.com>
EOF
	)
	assert_not_contains "custom deny email stripped" "$out" "bot@example.corp"
	assert_contains "allow name kept" "$out" "Claude Dupont"
	rm -rf "$repo"
}

# ---------------------------------------------------------------------------
# End-to-end git commits
# ---------------------------------------------------------------------------

test_e2e_normal_commit() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	git commit -q -m "$(printf 'Normal\n\nCo-authored-by: Cursor <cursoragent@cursor.com>\n')"
	msg=$(git log -1 --format=%B)
	assert_not_contains "e2e normal commit strips cursor" "$msg" "cursoragent"
	assert_contains "e2e normal commit keeps subject" "$msg" "Normal"
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_no_verify() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	git commit -q --no-verify -m "$(printf 'Skip verify\n\nCo-authored-by: Junie <junie@jetbrains.com>\n')"
	msg=$(git log -1 --format=%B)
	assert_not_contains "e2e no-verify still strips junie" "$msg" "Junie"
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_amend() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	git commit -q -m "First"
	git commit -q --amend -m "$(printf 'Amended\n\nCo-authored-by: Codex <noreply@openai.com>\n')"
	msg=$(git log -1 --format=%B)
	assert_contains "e2e amend subject" "$msg" "Amended"
	assert_not_contains "e2e amend strips codex" "$msg" "noreply@openai.com"
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_merge() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	git commit -q -m "Base"
	git checkout -q -b topic
	echo b > topic.txt
	git add topic.txt
	git commit -q -m "Topic"
	git checkout -q -
	git merge -q --no-ff -m "$(printf 'Merge topic\n\nCo-authored-by: Claude <noreply@anthropic.com>\n')" topic
	msg=$(git log -1 --format=%B)
	assert_contains "e2e merge subject" "$msg" "Merge topic"
	assert_not_contains "e2e merge strips claude" "$msg" "noreply@anthropic.com"
	parents=$(git rev-list --parents -n 1 HEAD | wc -w | tr -d ' ')
	assert_eq "e2e merge has two parents" "3" "$parents"
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_editor() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	cat > "$repo/editor.sh" <<'EOF'
#!/bin/sh
printf 'Editor subject\n\nCo-authored-by: Copilot <copilot@github.com>\n' > "$1"
EOF
	chmod +x "$repo/editor.sh"
	GIT_EDITOR="$repo/editor.sh" git commit -q
	msg=$(git log -1 --format=%B)
	assert_contains "e2e editor subject" "$msg" "Editor subject"
	assert_not_contains "e2e editor strips copilot" "$msg" "copilot@github.com"
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_aider_identity_refused() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	if GIT_AUTHOR_NAME="Test Human (aider)" GIT_COMMITTER_NAME="Test Human (aider)" \
		git commit -q --no-verify -m "aider commit" 2>"$repo/err"; then
		fail "e2e aider identity refused" "commit succeeded"
	else
		pass "e2e aider identity refused"
		err=$(cat "$repo/err")
		assert_contains "e2e aider refusal explains hooks" "$err" "cannot rewrite author"
	fi
	if git rev-parse --verify HEAD >/dev/null 2>&1; then
		fail "e2e aider left no commit" "HEAD exists"
	else
		pass "e2e aider left no commit"
	fi
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_identity_warn() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	git config human-author.identityAction warn
	echo a > file.txt
	git add file.txt
	if GIT_AUTHOR_NAME="Cursor Agent" GIT_AUTHOR_EMAIL="cursoragent@cursor.com" \
		git commit -q -m "warn only" 2>"$repo/err"; then
		pass "e2e identity warn allows commit"
	else
		fail "e2e identity warn allows commit" "$(cat "$repo/err")"
	fi
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_hook_chaining() {
	repo=$(new_repo)
	cd "$repo" || return
	cat > .git/hooks/commit-msg <<'EOF'
#!/bin/sh
echo chained >> "$(git rev-parse --git-dir)/chain-marker"
EOF
	chmod +x .git/hooks/commit-msg
	sh "$ROOT/install.sh" --repo >/dev/null
	echo a > file.txt
	git add file.txt
	git commit -q -m "$(printf 'Chain\n\nCo-authored-by: Codex <noreply@openai.com>\n')"
	if [ -f .git/chain-marker ]; then
		pass "e2e existing commit-msg hook chained"
	else
		fail "e2e existing commit-msg hook chained" "marker missing"
	fi
	msg=$(git log -1 --format=%B)
	assert_not_contains "e2e chained commit still strips codex" "$msg" "noreply@openai.com"
	if [ -f .git/hooks/commit-msg.human-author-orig ]; then
		pass "e2e original hook backed up"
	else
		fail "e2e original hook backed up" "backup missing"
	fi
	sh "$ROOT/uninstall.sh" --repo >/dev/null
	if [ -f .git/hooks/commit-msg ] && grep -q chain-marker .git/hooks/commit-msg; then
		pass "e2e uninstall restores original hook"
	else
		fail "e2e uninstall restores original hook" "original hook not restored"
	fi
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_check_mode() {
	repo=$(new_repo)
	cd "$repo" || return
	echo a > file.txt
	git add file.txt
	git commit -q -m "$(printf 'Dirty\n\nCo-authored-by: Claude <noreply@anthropic.com>\n')"
	if "$HA" check HEAD >/dev/null 2>&1; then
		fail "check fails on ai trailer" "check succeeded"
	else
		pass "check fails on ai trailer"
	fi
	git commit -q --amend -m "Clean subject"
	if "$HA" check HEAD >/dev/null; then
		pass "check passes on clean commit"
	else
		fail "check passes on clean commit" "check failed"
	fi
	echo b > file.txt
	git add file.txt
	GIT_AUTHOR_NAME="Cursor Agent" GIT_AUTHOR_EMAIL="cursoragent@cursor.com" \
		git commit -q -m "Agent author"
	if "$HA" check HEAD >/dev/null 2>&1; then
		fail "check fails on ai author identity" "check succeeded"
	else
		pass "check fails on ai author identity"
	fi
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_global_install() {
	repo=$(new_repo)
	home=$(mktemp -d)
	prefix="$home/.human-author"
	msg=
	hooks_left=no
	# Isolate HOME and global git config in a subshell so later tests
	# still see the real environment.
	msg=$(
		export GIT_CONFIG_GLOBAL="$home/gitconfig"
		export HOME="$home"
		git config --global user.name "Test Human"
		git config --global user.email "human@example.com"
		sh "$ROOT/install.sh" --global --prefix "$prefix" >/dev/null
		cd "$repo" || exit 1
		echo a > file.txt
		git add file.txt
		git commit -q -m "$(printf 'Global\n\nCo-authored-by: Cursor <cursoragent@cursor.com>\n')"
		git log -1 --format=%B
		sh "$ROOT/uninstall.sh" --global --prefix "$prefix" >/dev/null
		if git config --global --get core.hooksPath >/dev/null 2>&1; then
			printf '\nHOOKS_LEFT\n'
		fi
	)
	assert_not_contains "global install strips cursor" "$msg" "cursoragent"
	assert_not_contains "global uninstall unsets hooksPath" "$msg" "HOOKS_LEFT"
	rm -rf "$repo" "$home"
}

test_e2e_global_chains_repo_hook() {
	repo=$(new_repo)
	home=$(mktemp -d)
	prefix="$home/.human-author"
	marker=$(
		export GIT_CONFIG_GLOBAL="$home/gitconfig"
		export HOME="$home"
		git config --global user.name "Test Human"
		git config --global user.email "human@example.com"
		sh "$ROOT/install.sh" --global --prefix "$prefix" >/dev/null
		cd "$repo" || exit 1
		mkdir -p .git/hooks
		cat > .git/hooks/commit-msg <<'EOF'
#!/bin/sh
echo repo-hook >> "$(git rev-parse --git-dir)/repo-hook-ran"
EOF
		chmod +x .git/hooks/commit-msg
		echo a > file.txt
		git add file.txt
		git commit -q -m "$(printf 'Global chain\n\nCo-authored-by: Claude <noreply@anthropic.com>\n')"
		if [ -f .git/repo-hook-ran ]; then
			printf 'RAN\n'
		else
			printf 'MISSING\n'
		fi
		git log -1 --format=%B
	)
	assert_contains "global install chains repo commit-msg" "$marker" "RAN"
	assert_not_contains "global chain still strips claude" "$marker" "noreply@anthropic.com"
	rm -rf "$repo" "$home"
}

test_disabled() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	git config human-author.enabled false
	echo a > file.txt
	git add file.txt
	git commit -q -m "$(printf 'Disabled\n\nCo-authored-by: Claude <noreply@anthropic.com>\n')"
	msg=$(git log -1 --format=%B)
	assert_contains "disabled leaves trailer" "$msg" "noreply@anthropic.com"
	cd "$ROOT" || return
	rm -rf "$repo"
}

write_precommit_wrapper() {
	_pc_stage=$1
	cat > ".git/hooks/$_pc_stage" <<EOF
#!/usr/bin/env bash
# File generated by pre-commit: https://pre-commit.com
ARGS=(hook-impl --config=.pre-commit-config.yaml --hook-type=$_pc_stage)
exec pre-commit "\${ARGS[@]}" "\$@"
EOF
	chmod +x ".git/hooks/$_pc_stage"
}

write_precommit_config() {
	cat > .pre-commit-config.yaml <<'EOF'
default_install_hook_types:
  - commit-msg
  - prepare-commit-msg

repos:
  - repo: https://github.com/ClearMeasureLabs/human-authorship-hooks
    rev: v0.1.0
    hooks:
      - id: human-author-commit-msg
      - id: human-author-prepare-commit-msg
EOF
}

test_doctor_precommit_install() {
	repo=$(new_repo)
	cd "$repo" || return
	write_precommit_config
	write_precommit_wrapper commit-msg
	write_precommit_wrapper prepare-commit-msg
	if out=$("$HA" doctor 2>&1); then
		pass "doctor succeeds with pre-commit install"
	else
		fail "doctor succeeds with pre-commit install" "$out"
	fi
	assert_contains "doctor reports protected via pre-commit" "$out" "status: protected (installed via pre-commit)"
	assert_contains "doctor reports repo hooks via pre-commit" "$out" "repository hooks installed: yes (installed via pre-commit)"
	assert_contains "doctor reports active hooks via pre-commit" "$out" "active hooks are human-author: yes (installed via pre-commit)"

	mkdir subdir
	out=$(cd subdir && "$HA" status 2>&1) || true
	assert_contains "status detects pre-commit from a subdirectory" "$out" "status: protected (installed via pre-commit)"

	# A wrapper without the generated-file comment is recognized by its command.
	rm -f .git/hooks/commit-msg .git/hooks/prepare-commit-msg
	cat > .git/hooks/prepare-commit-msg <<'EOF'
#!/bin/sh
exec pre-commit hook-impl --config=.pre-commit-config.yaml --hook-type=prepare-commit-msg "$@"
EOF
	chmod +x .git/hooks/prepare-commit-msg
	out=$("$HA" doctor 2>&1) || true
	assert_contains "doctor detects pre-commit hook-impl command" "$out" "status: protected (installed via pre-commit)"

	# A global hooks path that does not run human-author bypasses these hooks.
	foreign=$(mktemp -d)
	out=$(
		GIT_CONFIG_GLOBAL="$foreign/gitconfig"
		export GIT_CONFIG_GLOBAL
		git config --global core.hooksPath "$(ha_test_git_path "$foreign")"
		"$HA" doctor 2>&1 || true
	)
	assert_contains "doctor reports pre-commit install bypassed" "$out" "status: repo install is bypassed"

	cd "$ROOT" || return
	rm -rf "$repo" "$foreign"
}

assert_doctor_unprotected() {
	if out=$("$HA" doctor 2>&1); then
		fail "$1" "$out"
	else
		assert_contains "$1" "$out" "status: unprotected"
	fi
}

test_doctor_precommit_without_our_hooks() {
	repo=$(new_repo)
	cd "$repo" || return
	write_precommit_wrapper commit-msg
	write_precommit_wrapper prepare-commit-msg
	assert_doctor_unprotected "doctor reports unprotected without pre-commit config"

	cat > .pre-commit-config.yaml <<'EOF'
# Human authorship hooks: https://github.com/ClearMeasureLabs/human-authorship-hooks
#   - id: human-author-commit-msg
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.0.0
    hooks:
      - id: trailing-whitespace
EOF
	assert_doctor_unprotected "doctor reports unprotected for unrelated pre-commit hooks"

	cat > .pre-commit-config.yaml <<'EOF'
repos:
  - repo: https://github.com/ClearMeasureLabs/human-authorship-hooks
    rev: v0.1.0
    hooks: []
  - repo: local
    hooks:
      - id: human-author-commit-msg
EOF
	assert_doctor_unprotected "doctor requires our hook id under our pre-commit repo"

	# Only the other stage is configured.
	rm -f .git/hooks/prepare-commit-msg
	cat > .pre-commit-config.yaml <<'EOF'
repos:
  - repo: https://github.com/ClearMeasureLabs/human-authorship-hooks
    rev: v0.1.0
    hooks:
      - id: human-author-prepare-commit-msg
EOF
	assert_doctor_unprotected "doctor requires a wrapper for the configured hook stage"

	cd "$ROOT" || return
	rm -rf "$repo"
}

test_doctor_after_repo_install() {
	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	if out=$("$HA" doctor 2>&1); then
		pass "doctor succeeds after repo install"
	else
		fail "doctor succeeds after repo install" "$out"
	fi
	assert_contains "doctor reports protected" "$out" "status: protected"
	assert_contains "doctor reports repo hooks installed" "$out" "repository hooks installed: yes"
	assert_not_contains "doctor does not report direct install as pre-commit" "$out" "installed via pre-commit"
	if status_out=$("$HA" status 2>&1); then
		pass "status succeeds after repo install"
	else
		fail "status succeeds after repo install" "$status_out"
	fi
	cd "$ROOT" || return
	rm -rf "$repo"
}

# Git for Windows reads core.hooksPath itself. A Git Bash path such as
# /tmp/hooks is not the directory native Git will run. Store a mixed
# Windows path when cygpath is available.
ha_test_git_path() {
	if command -v cygpath >/dev/null 2>&1; then
		cygpath -m "$1"
	else
		printf '%s\n' "$1"
	fi
}

test_hook_shebangs() {
	# pre-commit on Windows resolves a bare /bin/sh shebang as an absolute
	# path and fails with "Executable `/bin/sh` not found". /usr/bin/env sh
	# is resolved on PATH, and Git still runs the hook on Linux, macOS,
	# and Git for Windows.
	for hook in hooks/prepare-commit-msg hooks/commit-msg hooks/pre-push; do
		first=$(sed -n '1p' "$ROOT/$hook")
		assert_eq "hook shebang is env sh: $hook" "#!/usr/bin/env sh" "$first"
		case $first in
			'#!/bin/sh')
				fail "hook shebang is not bare /bin/sh: $hook" "$first"
				;;
			*)
				pass "hook shebang is not bare /bin/sh: $hook"
				;;
		esac
	done

	repo=$(new_repo)
	cd "$repo" || return
	sh "$ROOT/install.sh" --repo >/dev/null
	for hook in prepare-commit-msg commit-msg pre-push; do
		first=$(sed -n '1p' ".git/hooks/$hook")
		assert_eq "installed hook shebang is env sh: $hook" "#!/usr/bin/env sh" "$first"
	done
	cd "$ROOT" || return
	rm -rf "$repo"
}

test_e2e_global_hookspath_override() {
	repo=$(new_repo)
	hooks=$(mktemp -d)
	cfg=$(mktemp)
	hooks_git=$(ha_test_git_path "$hooks")
	cat > "$hooks/commit-msg" <<'EOF'
#!/bin/sh
echo foreign-global >> "$(git rev-parse --git-dir)/foreign-hook-ran"
EOF
	chmod +x "$hooks/commit-msg"
	cat > "$cfg" <<EOF
[user]
	name = Test Human
	email = human@example.com
[commit]
	gpgsign = false
EOF
	git config --file "$cfg" core.hooksPath "$hooks_git"
	out=$(
		export GIT_CONFIG_GLOBAL="$cfg"
		cd "$repo" || exit 1
		sh "$ROOT/install.sh" --repo 2>&1
		printf '\n---DOCTOR---\n'
		"$HA" doctor 2>&1 || true
		echo a > file.txt
		git add file.txt
		git commit -q -m "$(printf 'Override\n\nCo-authored-by: Junie <junie@jetbrains.com>\n')"
		git log -1 --format=%B
		if [ -f "$(git rev-parse --git-dir)/foreign-hook-ran" ]; then
			printf '\nFOREIGN_HOOK_RAN\n'
		fi
	)
	assert_contains "repo install warns about global hooksPath" "$out" "core.hooksPath is set to"
	assert_contains "repo install warning names global scope" "$out" "global core.hooksPath"
	assert_contains "repo install warning offers global install" "$out" "sh install.sh --global"
	assert_contains "doctor reports repo install bypassed" "$out" "status: repo install is bypassed"
	assert_contains "global hooksPath leaves junie trailer" "$out" "junie@jetbrains.com"
	assert_contains "global commit-msg ran instead of repo hooks" "$out" "FOREIGN_HOOK_RAN"

	# The documented global install chains the previous hooks path.
	fixed=$(
		export GIT_CONFIG_GLOBAL="$cfg"
		prefix="$repo/global-home/.human-author"
		mkdir -p "$repo/global-home"
		export HOME="$repo/global-home"
		sh "$ROOT/install.sh" --global --prefix "$prefix" >/dev/null
		cd "$repo" || exit 1
		rm -f "$(git rev-parse --git-dir)/foreign-hook-ran"
		echo b > file2.txt
		git add file2.txt
		git commit -q -m "$(printf 'Chained\n\nCo-authored-by: Junie <junie@jetbrains.com>\n')"
		git log -1 --format=%B
		if [ -f "$(git rev-parse --git-dir)/foreign-hook-ran" ]; then
			printf '\nFOREIGN_HOOK_RAN\n'
		fi
		"$HA" doctor || true
	)
	assert_not_contains "global install after override strips junie" "$fixed" "junie@jetbrains.com"
	assert_contains "global install chains the previous Windows or POSIX hooks path" "$fixed" "FOREIGN_HOOK_RAN"
	assert_contains "doctor reports protected after global install" "$fixed" "status: protected"
	rm -rf "$repo" "$hooks" "$cfg"
}

. "$ROOT/tests/audit.sh"

# Run
test_audit_authors
test_audit_coauthors
test_audit_notes
test_audit_negatives
test_fixture_files
test_claude_trailer
test_claude_session_and_footer
test_copilot_cli
test_copilot_app_and_autofix
test_copilot_swe_agent_trailer
test_copilot_vscode
test_cursor
test_cursor_agent_name
test_codex
test_junie
test_claude_github_account
test_aider_trailer
test_aider_prefix
test_devin_gemini_windsurf_q
test_case_insensitive_key
test_human_coauthor_kept
test_human_named_claude_kept
test_dependabot_kept
test_staff_email_kept
test_prose_mention_kept
test_crlf
test_multiple_trailers
test_folded_trailer
test_trailer_not_in_title
test_mixed_last_paragraph
test_comments_preserved
test_metadata_can_be_kept
test_assisted_by
test_deny_and_allow
test_e2e_normal_commit
test_e2e_no_verify
test_e2e_amend
test_e2e_merge
test_e2e_editor
test_e2e_aider_identity_refused
test_e2e_identity_warn
test_e2e_hook_chaining
test_e2e_check_mode
test_e2e_global_install
test_e2e_global_chains_repo_hook
test_disabled
test_doctor_after_repo_install
test_doctor_precommit_install
test_doctor_precommit_without_our_hooks
test_hook_shebangs
test_e2e_global_hookspath_override

printf '\n%s passed, %s failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
	printf 'Failed:%s\n' "$FAILED_NAMES"
	exit 1
fi
exit 0
