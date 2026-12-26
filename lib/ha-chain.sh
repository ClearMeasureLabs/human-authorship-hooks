# Locate the library and chain to pre-existing hooks. POSIX sh.

# Directory of this library, set by the loader.
# HA_LIBDIR must be set before sourcing this file.

ha_hook_is_ours() {
	_ha_hook=$1
	[ -f "$_ha_hook" ] || return 1
	grep -q 'human-author hook' "$_ha_hook" 2>/dev/null
}

# Run one hook file if it exists and is not ours. Extra args are passed through.
# Returns the hook's exit status, or 0 if there is nothing to run.
ha_run_hook_file() {
	_ha_hook=$(ha_shell_path "$1")
	shift
	[ -n "$_ha_hook" ] || return 0
	[ -f "$_ha_hook" ] || return 0
	ha_hook_is_ours "$_ha_hook" && return 0
	# Avoid re-entering the hook that is currently running.
	if [ -n "${HA_SELF_HOOK-}" ]; then
		_ha_self=$(ha_realpath "$_ha_hook")
		_ha_cur=$(ha_realpath "$HA_SELF_HOOK")
		[ "$_ha_self" = "$_ha_cur" ] && return 0
	fi
	if [ -x "$_ha_hook" ]; then
		"$_ha_hook" "$@"
		return $?
	fi
	# Git for Windows may not preserve the executable bit. Run via sh.
	sh "$_ha_hook" "$@"
}

ha_realpath() {
	_ha_p=$1
	if command -v realpath >/dev/null 2>&1; then
		realpath "$_ha_p" 2>/dev/null && return 0
	fi
	# Fallback: directory + basename.
	_ha_d=$(dirname "$_ha_p")
	_ha_b=$(basename "$_ha_p")
	_ha_d=$(CDPATH= cd "$_ha_d" 2>/dev/null && pwd) || {
		printf '%s\n' "$_ha_p"
		return 0
	}
	printf '%s\n' "$_ha_d/$_ha_b"
}

# Repo-local hooks directory, ignoring core.hooksPath.
ha_repo_hooks_dir() {
	_ha_common=$(git rev-parse --git-common-dir 2>/dev/null) || return 1
	printf '%s\n' "$_ha_common/hooks"
}

# Chain order for a hook named $1:
#   1. backup of a replaced hook next to the running hook
#   2. previous global hooksPath, if we replaced one
#   3. the repository's own .git/hooks/<name>, when that is not us
ha_chain_hook() {
	_ha_name=$1
	shift
	_ha_status=0

	if [ -n "${HA_SELF_HOOK-}" ]; then
		_ha_dir=$(dirname "$HA_SELF_HOOK")
		_ha_orig="$_ha_dir/${_ha_name}.human-author-orig"
		if [ -f "$_ha_orig" ]; then
			ha_run_hook_file "$_ha_orig" "$@" || return $?
		fi
	fi

	_ha_prev=
	if ha_in_repo; then
		_ha_prev=$(git config --get human-author.previousHooksPath 2>/dev/null) || _ha_prev=
		if [ -z "$_ha_prev" ]; then
			_ha_prev=$(git config --global --get human-author.previousHooksPath 2>/dev/null) || _ha_prev=
		fi
	fi
	if [ -n "$_ha_prev" ]; then
		ha_run_hook_file "$_ha_prev/$_ha_name" "$@" || return $?
	fi

	_ha_repo_hooks=$(ha_repo_hooks_dir) || _ha_repo_hooks=
	if [ -n "$_ha_repo_hooks" ]; then
		_ha_repo_hook="$_ha_repo_hooks/$_ha_name"
		# Skip if the running hook is that same file.
		_ha_skip=0
		if [ -n "${HA_SELF_HOOK-}" ] && [ -f "$_ha_repo_hook" ]; then
			if [ "$(ha_realpath "$_ha_repo_hook")" = "$(ha_realpath "$HA_SELF_HOOK")" ]; then
				_ha_skip=1
			fi
		fi
		if [ "$_ha_skip" -eq 0 ]; then
			ha_run_hook_file "$_ha_repo_hook" "$@" || return $?
		fi
	fi

	return $_ha_status
}
