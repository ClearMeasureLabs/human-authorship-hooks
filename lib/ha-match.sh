# AI identity matching for human-author. POSIX sh.
#
# Match emails and bot accounts first. Do not treat a bare first name
# such as Claude or Devin as an AI identity.

# Attribution mailboxes used by AI coding tools.
# Staff addresses such as jane@anthropic.com are not listed.
HA_AI_EMAIL_RE='^(noreply@anthropic\.com|claude@anthropic\.com|cursoragent@cursor\.com|noreply@cursor\.com|copilot@github\.com|noreply@openai\.com|codex@openai\.com|junie@jetbrains\.com|aider@aider\.chat|noreply@aider\.chat|noreply@windsurf\.com|noreply@continue\.dev|openhands@all-hands\.dev|noreply@codebuff\.com|noreply@freebuff\.com|devin@cognition\.ai|gemini@google\.com|jules@google\.com|noreply@sourcegraph\.com|cline@cline\.ai|codex@users\.noreply\.github\.com|vibe@mistral\.ai)$'

# GitHub noreply bot / app addresses used by AI agents and Copilot Autofix.
HA_AI_GH_EMAIL_RE='^([0-9]+\+)?(copilot|copilot-swe-agent|claude|anthropic-claude|anthropic-code-agent|claude-code-action|cursor|openai-codex|chatgpt-codex-connector|codex|gemini-code-assist|google-labs-jules|amazon-q-developer|devin-ai-integration|cline|continue|sourcegraph-cody|jetbrains-ai|coderabbitai|codiumai-pr-agent-pro|github-copilot|github-advanced-security|github-code-quality)(\[bot\])?@users\.noreply\.github\.com$'

# Qualified product names and bot account names. Bare first names such as
# "claude" and "devin" are intentionally absent.
HA_AI_NAME_RE='^(claude code|claude opus.*|claude sonnet.*|claude haiku.*|claude [0-9].*|anthropic-code-agent(\[bot\])?|anthropic|copilot|github copilot|copilot app|copilot autofix.*|copilot-swe-agent(\[bot\])?|cursor|cursor agent|grok build|codex|openai codex|chatgpt|chatgpt codex.*|chatgpt-codex-connector(\[bot\])?|junie|jetbrains ai|aider|aider \(.*\)|gemini|gemini code assist.*|gemini-code-assist(\[bot\])?|jules|google jules|google-labs-jules(\[bot\])?|windsurf|codeium|amazon q|amazon q developer|amazon-q-developer.*|devin ai|devin-ai-integration(\[bot\])?|mistral vibe|cline|continue|continue\.dev|cody|sourcegraph cody|amp|openhands|codebuff|freebuff|coderabbit|coderabbitai|sweep|tabnine|codewhisperer|github copilot chat)$'

# Author/committer names that are agent accounts. Bare first names are omitted;
# those identities match only when the email is an attribution mailbox.
HA_AI_IDENTITY_NAME_RE='^(cursor|cursor agent|copilot|copilot app|copilot-swe-agent\[bot\]|copilot-swe-agent|claude code|claude\[bot\]|anthropic-code-agent\[bot\]|anthropic-code-agent|codex|openai codex|junie|devin ai|jules|google-labs-jules\[bot\]|gemini|gemini code assist|gemini-code-assist\[bot\]|windsurf|amazon q|amazon q developer|github copilot|grok build|mistral vibe)$'

HA_AI_TOOL_TOKEN_RE='claude|anthropic|copilot|cursor|codex|openai|junie|jetbrains|aider|gemini|jules|windsurf|codeium|amazon q|devin|cline|continue|cody|sourcegraph|openhands|codebuff|freebuff|chatgpt|grok|mistral'

HA_AI_BOT_TOKEN_RE='copilot|claude|cursor|codex|gemini|devin|junie|aider|amazon-q|cline|continue|cody|jetbrains|coderabbit|openai|jules|anthropic|mistral|grok'

ha_email_is_ai() {
	_ha_email=$(ha_lower "$(ha_trim "$1")")
	[ -n "$_ha_email" ] || return 1
	if printf '%s\n' "$_ha_email" | grep -Eq "$HA_AI_EMAIL_RE"; then
		return 0
	fi
	if printf '%s\n' "$_ha_email" | grep -Eq "$HA_AI_GH_EMAIL_RE"; then
		return 0
	fi
	if printf '%s\n' "$_ha_email" | grep -Eq '^[0-9]+\+(copilot|claude|cursor|codex|gemini|devin|junie|aider)(\[bot\])?@users\.noreply\.github\.com$'; then
		return 0
	fi
	case $_ha_email in
		*@aider.chat) return 0 ;;
	esac
	return 1
}

ha_name_is_bot_account() {
	_ha_name=$(ha_lower "$(ha_trim "$1")")
	case $_ha_name in
		*'[bot]'*)
			printf '%s\n' "$_ha_name" | grep -Eq "$HA_AI_BOT_TOKEN_RE|github-advanced-security|github-code-quality"
			return $?
			;;
	esac
	return 1
}

ha_name_is_ai_product() {
	_ha_name=$(ha_lower "$(ha_trim "$1")")
	[ -n "$_ha_name" ] || return 1
	if printf '%s\n' "$_ha_name" | grep -Eq "$HA_AI_NAME_RE"; then
		return 0
	fi
	ha_name_is_bot_account "$_ha_name"
}

ha_name_has_aider_tag() {
	_ha_name=$(ha_lower "$(ha_trim "$1")")
	case $_ha_name in
		*'(aider)') return 0 ;;
		*) return 1 ;;
	esac
}

ha_config_list_matches() {
	_ha_ckey=$1
	_ha_text=$2
	ha_in_repo || return 1
	_ha_hit=$(git config --get-all "human-author.$_ha_ckey" 2>/dev/null | while IFS= read -r _ha_pat || [ -n "$_ha_pat" ]; do
		[ -n "$_ha_pat" ] || continue
		if printf '%s\n' "$_ha_text" | grep -Eiq -- "$_ha_pat"; then
			printf 'yes\n'
			break
		fi
	done)
	[ "$_ha_hit" = "yes" ]
}

ha_split_ident() {
	_ha_val=$(ha_trim "$(ha_strip_cr "$1")")
	HA_SPLIT_NAME=
	HA_SPLIT_EMAIL=
	case $_ha_val in
		*\<*\>*)
			HA_SPLIT_EMAIL=$(printf '%s\n' "$_ha_val" | sed -n 's/.*<\([^>]*\)>.*/\1/p')
			HA_SPLIT_NAME=$(printf '%s\n' "$_ha_val" | sed 's/[[:space:]]*<[^>]*>[[:space:]]*$//')
			;;
		*@*)
			HA_SPLIT_EMAIL=$_ha_val
			;;
		*)
			HA_SPLIT_NAME=$_ha_val
			;;
	esac
	HA_SPLIT_NAME=$(ha_trim "$HA_SPLIT_NAME")
	HA_SPLIT_EMAIL=$(ha_trim "$HA_SPLIT_EMAIL")
}

ha_coauthor_is_ai() {
	ha_split_ident "$1"
	_ha_name=$HA_SPLIT_NAME
	_ha_email=$HA_SPLIT_EMAIL
	_ha_val=$(ha_trim "$1")

	if [ -n "$_ha_email" ] && ha_config_list_matches allowEmail "$_ha_email"; then
		return 1
	fi
	if [ -n "$_ha_name" ] && ha_config_list_matches allowName "$_ha_name"; then
		return 1
	fi

	if ha_config_list_matches deny "$_ha_val"; then
		return 0
	fi
	if [ -n "$_ha_email" ] && ha_config_list_matches denyEmail "$_ha_email"; then
		return 0
	fi
	if [ -n "$_ha_name" ] && ha_config_list_matches denyName "$_ha_name"; then
		return 0
	fi

	if [ -n "$_ha_email" ] && ha_email_is_ai "$_ha_email"; then
		return 0
	fi
	if [ -n "$_ha_name" ] && ha_name_is_ai_product "$_ha_name"; then
		return 0
	fi
	if [ -n "$_ha_name" ] && ha_name_has_aider_tag "$_ha_name"; then
		return 0
	fi
	return 1
}

ha_identity_is_ai() {
	_ha_iname=$1
	_ha_iemail=$2
	if [ -n "$_ha_iemail" ] && ha_config_list_matches allowEmail "$_ha_iemail"; then
		return 1
	fi
	if [ -n "$_ha_iname" ] && ha_config_list_matches allowName "$_ha_iname"; then
		return 1
	fi
	if ha_config_list_matches denyName "$_ha_iname"; then
		return 0
	fi
	if [ -n "$_ha_iemail" ] && ha_config_list_matches denyEmail "$_ha_iemail"; then
		return 0
	fi
	if ha_name_has_aider_tag "$_ha_iname"; then
		return 0
	fi
	if [ -n "$_ha_iemail" ] && ha_email_is_ai "$_ha_iemail"; then
		return 0
	fi
	_ha_ln=$(ha_lower "$(ha_trim "$_ha_iname")")
	if [ -n "$_ha_ln" ] && printf '%s\n' "$_ha_ln" | grep -Eq "$HA_AI_IDENTITY_NAME_RE"; then
		return 0
	fi
	if [ -n "$_ha_iname" ] && ha_name_is_bot_account "$_ha_iname"; then
		return 0
	fi
	return 1
}

ha_tool_label() {
	_ha_src=$(ha_lower "$1")
	case $_ha_src in
		*claude*|*anthropic*) printf '%s\n' "Claude" ;;
		*copilot*|*github-advanced-security*|*github-code-quality*) printf '%s\n' "Copilot" ;;
		*cursor*|*grok*) printf '%s\n' "Cursor" ;;
		*codex*|*openai*|*chatgpt*) printf '%s\n' "Codex" ;;
		*junie*|*jetbrains*) printf '%s\n' "Junie" ;;
		*aider*) printf '%s\n' "aider" ;;
		*gemini*|*jules*) printf '%s\n' "Gemini" ;;
		*windsurf*|*codeium*) printf '%s\n' "Windsurf" ;;
		*amazon*q*) printf '%s\n' "Amazon-Q" ;;
		*devin*|*cognition*) printf '%s\n' "Devin" ;;
		*mistral*|*vibe@*) printf '%s\n' "Mistral" ;;
		*cline*) printf '%s\n' "Cline" ;;
		*continue*) printf '%s\n' "Continue" ;;
		*) printf '%s\n' "AI tool" ;;
	esac
}
