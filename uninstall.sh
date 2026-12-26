#!/bin/sh
# Uninstall human-authorship-hooks. POSIX sh. The command name is human-author.
# Restores backed-up user hooks. Never deletes a hook it did not install.

set -e

HA_MODE=repo
HA_PREFIX=

usage() {
	cat <<'EOF'
Usage: sh uninstall.sh [--repo | --global] [--prefix DIR]

Restores hooks saved as <hook>.human-author-orig.
Does not delete user hooks.
EOF
}

while [ "$#" -gt 0 ]; do
	case $1 in
		--repo) HA_MODE=repo ;;
		--global) HA_MODE=global ;;
		--prefix)
			shift
			HA_PREFIX=$1
			shift
			continue
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			printf 'uninstall.sh: unknown argument: %s\n' "$1" >&2
			exit 2
			;;
	esac
	shift
done

ha_is_ours() {
	[ -f "$1" ] && grep -q 'human-author hook' "$1" 2>/dev/null
}

ha_restore_hook() {
	_ha_dir=$1
	_ha_name=$2
	_ha_dst="$_ha_dir/$_ha_name"
	_ha_orig="$_ha_dir/${_ha_name}.human-author-orig"
	if [ -f "$_ha_dst" ] && ha_is_ours "$_ha_dst"; then
		rm -f "$_ha_dst"
	fi
	if [ -f "$_ha_orig" ]; then
		if [ -f "$_ha_dst" ]; then
			printf 'Leaving %s in place; restore skipped because a hook is already there.\n' "$_ha_dst"
		else
			mv "$_ha_orig" "$_ha_dst"
			printf 'Restored %s\n' "$_ha_dst"
		fi
	fi
}

uninstall_repo() {
	git rev-parse --git-dir >/dev/null 2>&1 || {
		printf 'uninstall.sh: --repo must be run inside a git repository\n' >&2
		exit 1
	}
	_ha_common=$(git rev-parse --git-common-dir)
	_ha_hooks=$(git config --local --get core.hooksPath 2>/dev/null) || _ha_hooks=
	if [ -z "$_ha_hooks" ]; then
		_ha_hooks="$_ha_common/hooks"
	fi
	ha_restore_hook "$_ha_hooks" prepare-commit-msg
	ha_restore_hook "$_ha_hooks" commit-msg
	ha_restore_hook "$_ha_hooks" pre-push
	if [ -d "$_ha_common/human-author" ]; then
		rm -rf "$_ha_common/human-author"
	fi
	git config --local --unset human-author.installed 2>/dev/null || true
	printf 'Removed human-author from this repository.\n'
}

uninstall_global() {
	if [ -z "$HA_PREFIX" ]; then
		HA_PREFIX=$HOME/.human-author
	fi
	_ha_prev=$(git config --global --get human-author.previousHooksPath 2>/dev/null) || _ha_prev=
	_ha_cur=$(git config --global --get core.hooksPath 2>/dev/null) || _ha_cur=
	_ha_ours=$HA_PREFIX/hooks
	if command -v cygpath >/dev/null 2>&1; then
		_ha_ours_git=$(cygpath -m "$_ha_ours")
	else
		_ha_ours_git=$_ha_ours
	fi
	# Unset or restore only when core.hooksPath still points at our install.
	case $_ha_cur in
		"$_ha_ours"|"$_ha_ours_git"|*"/.human-author/hooks")
			if [ -n "$_ha_prev" ]; then
				git config --global core.hooksPath "$_ha_prev"
				printf 'Restored core.hooksPath to %s\n' "$_ha_prev"
			else
				git config --global --unset core.hooksPath 2>/dev/null || true
				printf 'Unset global core.hooksPath\n'
			fi
			;;
	esac
	git config --global --unset human-author.previousHooksPath 2>/dev/null || true
	git config --global --unset human-author.installed 2>/dev/null || true
	if [ -d "$HA_PREFIX" ]; then
		rm -rf "$HA_PREFIX"
	fi
	printf 'Removed global human-author install.\n'
	printf 'Per-repository hooks were not modified.\n'
}

case $HA_MODE in
	repo) uninstall_repo ;;
	global) uninstall_global ;;
esac
