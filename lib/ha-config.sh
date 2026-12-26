# Config and string helpers for human-author. POSIX sh.

HA_VERSION=0.1.4

ha_in_repo() {
	git rev-parse --git-dir >/dev/null 2>&1
}

# ha_cfg_get <key> <default>
ha_cfg_get() {
	_ha_key=$1
	_ha_def=$2
	_ha_val=
	if ha_in_repo; then
		_ha_val=$(git config --get "human-author.$_ha_key" 2>/dev/null) || _ha_val=
	fi
	if [ -z "$_ha_val" ]; then
		printf '%s\n' "$_ha_def"
	else
		printf '%s\n' "$_ha_val"
	fi
}

# ha_cfg_bool <key> <default true|false>
ha_cfg_bool() {
	_ha_key=$1
	_ha_def=$2
	_ha_val=
	if ha_in_repo; then
		_ha_val=$(git config --bool --get "human-author.$_ha_key" 2>/dev/null) || _ha_val=
	fi
	if [ -z "$_ha_val" ]; then
		printf '%s\n' "$_ha_def"
	else
		printf '%s\n' "$_ha_val"
	fi
}

ha_enabled() {
	[ "$(ha_cfg_bool enabled true)" = "true" ]
}

ha_comment_char() {
	_ha_cc=
	if ha_in_repo; then
		_ha_cc=$(git config --get core.commentChar 2>/dev/null) || _ha_cc=
		if [ -z "$_ha_cc" ] || [ "$_ha_cc" = "auto" ]; then
			_ha_cc=$(git config --get core.commentString 2>/dev/null) || _ha_cc=
		fi
	fi
	if [ -z "$_ha_cc" ] || [ "$_ha_cc" = "auto" ]; then
		_ha_cc='#'
	fi
	printf '%s\n' "$_ha_cc" | cut -c 1
}

ha_lower() {
	printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

ha_trim() {
	printf '%s' "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

ha_strip_cr() {
	printf '%s' "$1" | tr -d '\r'
}

# Portable temp dir. Git for Windows, macOS, and Linux all provide mktemp.
ha_mktemp_dir() {
	mktemp -d 2>/dev/null || mktemp -d -t human-author
}

# Path Git for Windows should store in config. Native Git does not treat a
# Git Bash path such as /tmp/hooks as the MSYS directory of that name.
ha_git_path() {
	if command -v cygpath >/dev/null 2>&1; then
		cygpath -m "$1"
	else
		printf '%s\n' "$1"
	fi
}

# Path this shell can open. Converts a Windows hooks path back to a form
# Git Bash can test and execute. Relative paths are left unchanged.
ha_shell_path() {
	_ha_sp=$1
	case $_ha_sp in
		[A-Za-z]:*|\\\\*|//*)
			if command -v cygpath >/dev/null 2>&1; then
				_ha_converted=$(cygpath -u "$_ha_sp" 2>/dev/null) || _ha_converted=
				if [ -n "$_ha_converted" ]; then
					printf '%s\n' "$_ha_converted"
					return 0
				fi
			fi
			;;
	esac
	printf '%s\n' "$_ha_sp"
}
