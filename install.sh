#!/bin/sh
# Install human-authorship-hooks. POSIX sh. The command name is human-author.
# Never deletes an existing hook: user hooks are moved aside and chained.

set -e

HA_SRC=$(CDPATH= cd "$(dirname "$0")" && pwd)
HA_MODE=repo
HA_PREFIX=

usage() {
	cat <<'EOF'
Usage: sh install.sh [--repo | --global] [--prefix DIR]

  --repo     Install into the current repository (default).
  --global   Install for the current user via core.hooksPath.
  --prefix   Global install directory (default: $HOME/.human-author).

Existing hooks are backed up as <hook>.human-author-orig and chained.
A previous core.hooksPath is remembered and chained, not discarded.

A --repo install warns when a global or system core.hooksPath would
make Git ignore the repository hooks. Use --global to chain that path.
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
			printf 'install.sh: unknown argument: %s\n' "$1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

ha_git_path() {
	# Git for Windows accepts POSIX paths from Git Bash, but core.hooksPath
	# is more reliable as a mixed path when cygpath is available.
	if command -v cygpath >/dev/null 2>&1; then
		cygpath -m "$1"
	else
		printf '%s\n' "$1"
	fi
}

ha_copy_runtime() {
	_ha_dest=$1
	mkdir -p "$_ha_dest/lib" "$_ha_dest/bin" "$_ha_dest/hooks"
	cp "$HA_SRC/lib/"*.sh "$_ha_dest/lib/"
	cp "$HA_SRC/bin/human-author" "$_ha_dest/bin/human-author"
	cp "$HA_SRC/hooks/prepare-commit-msg" "$_ha_dest/hooks/prepare-commit-msg"
	cp "$HA_SRC/hooks/commit-msg" "$_ha_dest/hooks/commit-msg"
	cp "$HA_SRC/hooks/pre-push" "$_ha_dest/hooks/pre-push"
	cp "$HA_SRC/install.sh" "$_ha_dest/install.sh"
	cp "$HA_SRC/uninstall.sh" "$_ha_dest/uninstall.sh"
	chmod +x "$_ha_dest/bin/human-author" "$_ha_dest/hooks/"* "$_ha_dest/install.sh" "$_ha_dest/uninstall.sh" 2>/dev/null || true
}

ha_is_ours() {
	[ -f "$1" ] && grep -q 'human-author hook' "$1" 2>/dev/null
}

# Install one hook into directory $1. Backs up a foreign hook.
ha_install_hook() {
	_ha_dir=$1
	_ha_name=$2
	_ha_src=$3
	mkdir -p "$_ha_dir"
	_ha_dst="$_ha_dir/$_ha_name"
	_ha_orig="$_ha_dir/${_ha_name}.human-author-orig"
	if [ -f "$_ha_dst" ] && ! ha_is_ours "$_ha_dst"; then
		if [ -f "$_ha_orig" ]; then
			_ha_bak="$_ha_orig.bak.$(date +%Y%m%d%H%M%S)"
			mv "$_ha_dst" "$_ha_bak"
			printf 'Backed up existing %s to %s (previous backup kept)\n' "$_ha_name" "$_ha_bak"
		else
			mv "$_ha_dst" "$_ha_orig"
			printf 'Backed up existing %s to %s\n' "$_ha_name" "$_ha_orig"
		fi
	fi
	cp "$_ha_src" "$_ha_dst"
	chmod +x "$_ha_dst" 2>/dev/null || true
}

install_repo() {
	git rev-parse --git-dir >/dev/null 2>&1 || {
		printf 'install.sh: --repo must be run inside a git repository\n' >&2
		exit 1
	}
	_ha_common=$(git rev-parse --git-common-dir)
	_ha_runtime="$_ha_common/human-author"
	ha_copy_runtime "$_ha_runtime"

	_ha_hooks=$(git config --local --get core.hooksPath 2>/dev/null) || _ha_hooks=
	if [ -z "$_ha_hooks" ]; then
		_ha_hooks="$_ha_common/hooks"
	fi

	ha_install_hook "$_ha_hooks" prepare-commit-msg "$_ha_runtime/hooks/prepare-commit-msg"
	ha_install_hook "$_ha_hooks" commit-msg "$_ha_runtime/hooks/commit-msg"
	ha_install_hook "$_ha_hooks" pre-push "$_ha_runtime/hooks/pre-push"

	git config --local human-author.installed repo
	printf 'Installed human-author hooks in %s\n' "$_ha_hooks"
	printf 'Runtime files are in %s\n' "$_ha_runtime"

	# Git prefers core.hooksPath over .git/hooks. A global or system value
	# silently skips a repo install unless we say so.
	. "$HA_SRC/lib/ha-config.sh"
	. "$HA_SRC/lib/ha-doctor.sh"
	ha_warn_repo_hookspath_override
}

install_global() {
	if [ -z "$HA_PREFIX" ]; then
		HA_PREFIX=$HOME/.human-author
	fi
	ha_copy_runtime "$HA_PREFIX"

	_ha_prev=$(git config --global --get core.hooksPath 2>/dev/null) || _ha_prev=
	_ha_new=$(ha_git_path "$HA_PREFIX/hooks")
	if [ -n "$_ha_prev" ] && [ "$_ha_prev" != "$_ha_new" ]; then
		# Do not treat our own previous install as a foreign hooks path.
		case $_ha_prev in
			*"/.human-author/hooks"|*"/.human-author/hooks/") ;;
			*)
				git config --global human-author.previousHooksPath "$_ha_prev"
				printf 'Remembered previous core.hooksPath: %s\n' "$_ha_prev"
				;;
		esac
	fi
	git config --global core.hooksPath "$_ha_new"
	git config --global human-author.installed global
	printf 'Installed human-author globally in %s\n' "$HA_PREFIX"
	printf 'git config --global core.hooksPath=%s\n' "$_ha_new"
	printf 'Repository hooks under .git/hooks are still chained.\n'
}

case $HA_MODE in
	repo) install_repo ;;
	global) install_global ;;
esac
