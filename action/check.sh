#!/bin/sh
# Composite-action entry point for human-author check. POSIX sh.

set -e

ha_action_path=${GITHUB_ACTION_PATH:-}
if [ -z "$ha_action_path" ]; then
	ha_action_path=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
fi
if command -v cygpath >/dev/null 2>&1; then
	ha_action_path=$(cygpath -u "$ha_action_path")
fi

HA="$ha_action_path/bin/human-author"
if [ ! -f "$HA" ]; then
	printf 'human-author action: cannot find %s\n' "$HA" >&2
	exit 2
fi

ha_mode=${HA_MODE:-fail}
case $ha_mode in
	fail|warn) ;;
	*)
		printf 'human-author action: mode must be fail or warn, got %s\n' "$ha_mode" >&2
		exit 2
		;;
esac

ha_is_zero() {
	case $1 in
		''|0000000000000000000000000000000000000000) return 0 ;;
		*) return 1 ;;
	esac
}

ha_have_commit() {
	git cat-file -e "$1^{commit}" 2>/dev/null
}

# Print the rev-list range to scan.
ha_resolve_range() {
	if [ -n "${HA_RANGE-}" ]; then
		printf '%s\n' "$HA_RANGE"
		return 0
	fi

	case ${GITHUB_EVENT_NAME:-} in
		pull_request|pull_request_target)
			if [ -z "${HA_PR_BASE-}" ] || [ -z "${HA_PR_HEAD-}" ]; then
				printf 'human-author action: pull request base or head SHA is missing.\n' >&2
				return 2
			fi
			if ! ha_have_commit "$HA_PR_BASE" || ! ha_have_commit "$HA_PR_HEAD"; then
				printf 'human-author action: pull request commits are missing. Check out with fetch-depth: 0.\n' >&2
				return 2
			fi
			printf '%s..%s\n' "$HA_PR_BASE" "$HA_PR_HEAD"
			;;
		push)
			ha_after=${HA_PUSH_AFTER:-${GITHUB_SHA:-HEAD}}
			if ! ha_have_commit "$ha_after"; then
				printf 'human-author action: push head %s is missing. Check out with fetch-depth: 0.\n' "$ha_after" >&2
				return 2
			fi
			if ha_is_zero "${HA_PUSH_BEFORE-}"; then
				# New branch: scan commits reachable from the pushed head.
				printf '%s\n' "$ha_after"
			elif ! ha_have_commit "$HA_PUSH_BEFORE"; then
				printf 'human-author action: push base %s is missing. Check out with fetch-depth: 0.\n' "$HA_PUSH_BEFORE" >&2
				return 2
			else
				printf '%s..%s\n' "$HA_PUSH_BEFORE" "$ha_after"
			fi
			;;
		*)
			printf 'HEAD\n'
			;;
	esac
}

ha_range=$(ha_resolve_range) || exit $?

ha_out=$(mktemp 2>/dev/null || mktemp -t ha-action)
set +e
# Word-split the range so "base..head" and a bare SHA both work.
# shellcheck disable=SC2086
sh "$HA" check $ha_range >"$ha_out" 2>&1
ha_rc=$?
set -e

cat "$ha_out"

if [ -n "${GITHUB_STEP_SUMMARY-}" ]; then
	{
		printf '## human-author check\n\n'
		printf 'Range: `%s`\n\n' "$ha_range"
		if [ "$ha_rc" -eq 0 ]; then
			printf 'No AI attribution found.\n'
		else
			printf 'Commits with AI attribution or an AI identity:\n\n'
			printf '```\n'
			cat "$ha_out"
			printf '```\n'
		fi
	} >>"$GITHUB_STEP_SUMMARY"
fi

rm -f "$ha_out"

if [ "$ha_rc" -eq 0 ]; then
	exit 0
fi

if [ "$ha_mode" = "warn" ]; then
	printf 'human-author action: mode is warn; not failing the job.\n'
	exit 0
fi

printf 'human-author action: failing because commits record AI attribution or an AI identity.\n' >&2
exit 1
