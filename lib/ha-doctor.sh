# Report hook installation and core.hooksPath overrides. POSIX sh.

ha_rstrip_slash() {
	_ha_rs=$1
	while [ -n "$_ha_rs" ]; do
		case $_ha_rs in
			*/)
				_ha_rs=${_ha_rs%/}
				;;
			*)
				break
				;;
		esac
	done
	printf '%s\n' "$_ha_rs"
}

# Fill HA_CFG_HOOKSPATH and HA_CFG_HOOKSPATH_SCOPE from git config.
# Scope is local, global, system, or empty when unset.
ha_read_hookspath() {
	HA_CFG_HOOKSPATH=
	HA_CFG_HOOKSPATH_SCOPE=
	_ha_local=$(git config --local --get core.hooksPath 2>/dev/null) || _ha_local=
	_ha_global=$(git config --global --get core.hooksPath 2>/dev/null) || _ha_global=
	_ha_system=$(git config --system --get core.hooksPath 2>/dev/null) || _ha_system=
	_ha_effective=$(git config --get core.hooksPath 2>/dev/null) || _ha_effective=
	if [ -n "$_ha_local" ]; then
		HA_CFG_HOOKSPATH=$_ha_local
		HA_CFG_HOOKSPATH_SCOPE=local
	elif [ -n "$_ha_global" ]; then
		HA_CFG_HOOKSPATH=$_ha_global
		HA_CFG_HOOKSPATH_SCOPE=global
	elif [ -n "$_ha_system" ]; then
		HA_CFG_HOOKSPATH=$_ha_system
		HA_CFG_HOOKSPATH_SCOPE=system
	elif [ -n "$_ha_effective" ]; then
		HA_CFG_HOOKSPATH=$_ha_effective
		HA_CFG_HOOKSPATH_SCOPE=unknown
	fi
}

ha_hooks_dir_is_ours() {
	_ha_dir=$(ha_shell_path "$1")
	[ -n "$_ha_dir" ] || return 1
	if [ -f "$_ha_dir/prepare-commit-msg" ] && grep -q 'human-author hook' "$_ha_dir/prepare-commit-msg" 2>/dev/null; then
		return 0
	fi
	if [ -f "$_ha_dir/commit-msg" ] && grep -q 'human-author hook' "$_ha_dir/commit-msg" 2>/dev/null; then
		return 0
	fi
	return 1
}

# Directory Git will run hooks from in the current repository.
ha_effective_hooks_dir() {
	git rev-parse --git-path hooks 2>/dev/null
}

ha_default_repo_hooks_dir() {
	_ha_common=$(git rev-parse --git-common-dir 2>/dev/null) || return 1
	printf '%s\n' "$_ha_common/hooks"
}

# True when a global or system core.hooksPath makes Git ignore this
# repository's hooks, and no local core.hooksPath overrides that.
ha_repo_hookspath_overridden() {
	ha_in_repo || return 1
	ha_read_hookspath
	case $HA_CFG_HOOKSPATH_SCOPE in
		global|system) return 0 ;;
		*) return 1 ;;
	esac
}

ha_warn_repo_hookspath_override() {
	ha_repo_hookspath_overridden || return 0
	_ha_repo_hooks=$(ha_default_repo_hooks_dir) || _ha_repo_hooks=".git/hooks"
	printf 'install.sh: warning: %s core.hooksPath is set to %s\n' \
		"$HA_CFG_HOOKSPATH_SCOPE" "$HA_CFG_HOOKSPATH" >&2
	printf 'Git will run hooks from that directory and ignore the repository hooks in %s.\n' \
		"$_ha_repo_hooks" >&2
	printf 'A --repo install is therefore bypassed until this is fixed.\n' >&2
	if ha_hooks_dir_is_ours "$HA_CFG_HOOKSPATH"; then
		printf 'That hooks path already runs human-author, so commits in this repository are still checked by the global install.\n' >&2
	fi
	printf 'Fix, either:\n' >&2
	printf '  sh install.sh --global\n' >&2
	printf '    Sets core.hooksPath to the human-author hooks and chains the existing directory.\n' >&2
	printf '  git config --local core.hooksPath %s\n' "$_ha_repo_hooks" >&2
	printf '    Makes this repository use its own hooks. Global hooks will not run here unless they are chained.\n' >&2
	printf 'Then check with: human-author doctor\n' >&2
}

# Print a status report. Returns 1 when Git will not run human-author hooks
# for the current repository, or when a repo install is bypassed by a
# foreign global or system core.hooksPath.
ha_doctor() {
	_ha_rc=0
	printf 'human-author %s\n' "$HA_VERSION"

	ha_read_hookspath
	if [ -n "$HA_CFG_HOOKSPATH" ]; then
		printf 'core.hooksPath: %s (%s)\n' "$HA_CFG_HOOKSPATH" "$HA_CFG_HOOKSPATH_SCOPE"
	else
		printf 'core.hooksPath: unset\n'
	fi

	if ! ha_in_repo; then
		printf 'repository: not inside a git repository\n'
		if [ -n "$HA_CFG_HOOKSPATH" ] && ha_hooks_dir_is_ours "$HA_CFG_HOOKSPATH"; then
			printf 'status: global or system hooks path runs human-author\n'
			return 0
		fi
		printf 'status: run doctor inside a repository to see whether commits are protected\n'
		return 1
	fi

	_ha_top=$(git rev-parse --show-toplevel 2>/dev/null) || _ha_top=
	printf 'repository: %s\n' "$_ha_top"

	_ha_installed=$(git config --local --get human-author.installed 2>/dev/null) || _ha_installed=
	if [ -z "$_ha_installed" ]; then
		_ha_installed=$(git config --global --get human-author.installed 2>/dev/null) || _ha_installed=
	fi
	if [ -n "$_ha_installed" ]; then
		printf 'install: %s\n' "$_ha_installed"
	else
		printf 'install: none recorded\n'
	fi

	_ha_repo_hooks=$(ha_default_repo_hooks_dir) || _ha_repo_hooks=
	_ha_effective=$(ha_effective_hooks_dir) || _ha_effective=
	printf 'repository hooks: %s\n' "$_ha_repo_hooks"
	printf 'hooks git will run: %s\n' "$_ha_effective"

	_ha_repo_ours=0
	_ha_effective_ours=0
	if ha_hooks_dir_is_ours "$_ha_repo_hooks"; then
		_ha_repo_ours=1
		printf 'repository hooks installed: yes\n'
	else
		printf 'repository hooks installed: no\n'
	fi
	if ha_hooks_dir_is_ours "$_ha_effective"; then
		_ha_effective_ours=1
		printf 'active hooks are human-author: yes\n'
	else
		printf 'active hooks are human-author: no\n'
	fi

	if ha_repo_hookspath_overridden; then
		printf 'override: %s core.hooksPath bypasses repository hooks\n' "$HA_CFG_HOOKSPATH_SCOPE"
		if [ "$_ha_repo_ours" -eq 1 ] && [ "$_ha_effective_ours" -eq 0 ]; then
			printf 'status: repo install is bypassed\n'
			printf 'Git will not run the hooks installed in %s.\n' "$_ha_repo_hooks"
			printf 'Fix, either:\n'
			printf '  sh install.sh --global\n'
			printf '  git config --local core.hooksPath %s\n' "$_ha_repo_hooks"
			_ha_rc=1
		elif [ "$_ha_effective_ours" -eq 1 ]; then
			printf 'status: protected by the %s human-author hooks\n' "$HA_CFG_HOOKSPATH_SCOPE"
			if [ "$_ha_repo_ours" -eq 1 ]; then
				printf 'Repository hooks are installed but Git runs the %s hooks path instead.\n' \
					"$HA_CFG_HOOKSPATH_SCOPE"
			fi
		else
			printf 'status: unprotected; %s core.hooksPath does not run human-author\n' \
				"$HA_CFG_HOOKSPATH_SCOPE"
			printf 'Fix, either:\n'
			printf '  sh install.sh --global\n'
			printf '  git config --local core.hooksPath %s\n' "$_ha_repo_hooks"
			printf '  sh install.sh --repo\n'
			_ha_rc=1
		fi
	elif [ "$_ha_effective_ours" -eq 1 ]; then
		printf 'status: protected\n'
	else
		printf 'status: unprotected; Git is not running human-author hooks\n'
		printf 'Fix: sh install.sh --repo\n'
		_ha_rc=1
	fi

	return $_ha_rc
}
