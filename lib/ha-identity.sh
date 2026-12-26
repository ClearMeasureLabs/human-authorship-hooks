# Author/committer identity checks. POSIX sh.
#
# Git hooks cannot rewrite GIT_AUTHOR_* or GIT_COMMITTER_* for the commit
# that is being created. The reliable action is to refuse the commit and
# tell the user how to record a human identity. See README "Author identity".

ha_current_author_name() {
	if [ -n "${GIT_AUTHOR_NAME-}" ]; then
		printf '%s\n' "$GIT_AUTHOR_NAME"
		return 0
	fi
	git var GIT_AUTHOR_IDENT 2>/dev/null | sed 's/ <.*//'
}

ha_current_author_email() {
	if [ -n "${GIT_AUTHOR_EMAIL-}" ]; then
		printf '%s\n' "$GIT_AUTHOR_EMAIL"
		return 0
	fi
	git var GIT_AUTHOR_IDENT 2>/dev/null | sed -n 's/.*<\([^>]*\)>.*/\1/p'
}

ha_current_committer_name() {
	if [ -n "${GIT_COMMITTER_NAME-}" ]; then
		printf '%s\n' "$GIT_COMMITTER_NAME"
		return 0
	fi
	git var GIT_COMMITTER_IDENT 2>/dev/null | sed 's/ <.*//'
}

ha_current_committer_email() {
	if [ -n "${GIT_COMMITTER_EMAIL-}" ]; then
		printf '%s\n' "$GIT_COMMITTER_EMAIL"
		return 0
	fi
	git var GIT_COMMITTER_IDENT 2>/dev/null | sed -n 's/.*<\([^>]*\)>.*/\1/p'
}

ha_identity_action() {
	ha_cfg_get identityAction refuse
}

# Print a report of AI author/committer identity for the in-progress commit.
# Returns 0 if clean, 1 if an AI identity was found.
ha_check_current_identity() {
	_ha_an=$(ha_current_author_name)
	_ha_ae=$(ha_current_author_email)
	_ha_cn=$(ha_current_committer_name)
	_ha_ce=$(ha_current_committer_email)
	_ha_bad=0

	if ha_identity_is_ai "$_ha_an" "$_ha_ae"; then
		printf 'human-author: author identity looks like an AI tool, not a person:\n' >&2
		printf '  Author: %s <%s>\n' "$_ha_an" "$_ha_ae" >&2
		_ha_bad=1
	fi
	if ha_identity_is_ai "$_ha_cn" "$_ha_ce"; then
		printf 'human-author: committer identity looks like an AI tool, not a person:\n' >&2
		printf '  Committer: %s <%s>\n' "$_ha_cn" "$_ha_ce" >&2
		_ha_bad=1
	fi
	if [ "$_ha_bad" -eq 0 ]; then
		return 0
	fi

	printf '\n' >&2
	printf 'Git hooks cannot rewrite author or committer fields on the commit\n' >&2
	printf 'being created. Set a human identity and retry:\n' >&2
	printf '\n' >&2
	printf '  git config user.name "Your Name"\n' >&2
	printf '  git config user.email "you@example.com"\n' >&2
	printf '\n' >&2
	printf 'If a tool tagged the name, turn that attribution off. For aider:\n' >&2
	printf '  --no-attribute-author --no-attribute-committer\n' >&2
	printf '  --git-commit-verify   (so commit-msg hooks also run)\n' >&2
	printf '\n' >&2
	printf 'Cloud agents that commit on a server never run local hooks.\n' >&2
	printf 'Use human-author check in CI for those commits.\n' >&2
	printf '\n' >&2
	printf 'To warn instead of refusing:\n' >&2
	printf '  git config human-author.identityAction warn\n' >&2
	return 1
}

# Apply identityAction. Returns 0 to continue, 1 to abort the commit.
ha_enforce_identity() {
	_ha_action=$(ha_identity_action)
	case $_ha_action in
		off|ignore|false)
			return 0
			;;
		warn)
			ha_check_current_identity || true
			return 0
			;;
		refuse|*)
			if ha_check_current_identity; then
				return 0
			fi
			printf 'human-author: refusing commit.\n' >&2
			return 1
			;;
	esac
}
