# Scan existing commits for AI attribution. POSIX sh.
# Used by `human-author check`, the pre-push hook, and CI.

# ha_message_has_ai <message-file>
# Returns 0 if the message contains AI attribution that the sanitizer
# would strip. Does not modify the file.
ha_message_has_ai() {
	_ha_msg=$1
	_ha_tmp=$(ha_mktemp_dir)
	_ha_saved_assisted=$(ha_cfg_bool assistedBy false)
	# Compare sanitizer output to input. Assisted-by must stay off so a
	# clean message is not rewritten just to add disclosure.
	if ha_in_repo; then
		_ha_prev_assisted=$(git config --get human-author.assistedBy 2>/dev/null) || _ha_prev_assisted=
	else
		_ha_prev_assisted=
	fi
	# Sanitize a copy. ha_sanitize_file reads config; temporarily the
	# comparison ignores Assisted-by by checking for stripped content only.
	cp "$_ha_msg" "$_ha_tmp/orig"
	# Force assistedBy off for the probe by writing a sanitized copy and
	# seeing whether any AI line disappeared. We detect by running the
	# same classifiers over the original message.
	ha_scan_message_file "$_ha_msg" "$_ha_tmp/report"
	_ha_rc=$?
	rm -rf "$_ha_tmp"
	return $_ha_rc
}

# Write findings for one message to stdout. Returns 1 if any finding.
ha_scan_message_file() {
	_ha_file=$1
	_ha_found=0
	_ha_cc=$(ha_comment_char)
	HA_TMP=$(ha_mktemp_dir)
	ha_load_lines "$_ha_file"

	_ha_title_end=0
	_ha_i=1
	while [ "$_ha_i" -le "$HA_N" ]; do
		_ha_cur=$(ha_line "$_ha_i")
		if ha_is_blank "$_ha_cur"; then
			_ha_title_end=$_ha_i
			break
		fi
		_ha_i=$((_ha_i + 1))
	done

	if [ "$(ha_cfg_bool stripAiderPrefix true)" = "true" ] && [ "$HA_N" -ge 1 ]; then
		_ha_subj=$(ha_line 1)
		case $_ha_subj in
			aider:\ *|Aider:\ *|AIDER:\ *)
				printf '  aider subject prefix: %s\n' "$_ha_subj"
				_ha_found=1
				;;
		esac
	fi

	_ha_start=1
	if [ "$_ha_title_end" -gt 0 ]; then
		_ha_start=$((_ha_title_end + 1))
	else
		_ha_start=$((HA_N + 1))
	fi

	_ha_i=$_ha_start
	while [ "$_ha_i" -le "$HA_N" ]; do
		_ha_cur=$(ha_line "$_ha_i")
		if ha_is_comment_line "$_ha_cc" "$_ha_cur"; then
			_ha_i=$((_ha_i + 1))
			continue
		fi
		if [ "$(ha_cfg_bool stripFooters true)" = "true" ] && ha_is_footer_line "$_ha_cur"; then
			printf '  footer: %s\n' "$_ha_cur"
			_ha_found=1
		elif [ "$(ha_cfg_bool stripFooters true)" = "true" ] && ha_is_note_line "$_ha_cur"; then
			printf '  note: %s\n' "$_ha_cur"
			_ha_found=1
		elif ha_is_trailer_line "$_ha_cur" && ha_trailer_should_strip "$(ha_joined_trailer "$_ha_i")"; then
			printf '  trailer: %s\n' "$_ha_cur"
			_ha_found=1
		fi
		_ha_i=$((_ha_i + 1))
	done

	rm -rf "$HA_TMP"
	[ "$_ha_found" -eq 0 ]
}

# ha_check_commit <sha>
# Returns 1 if the commit has AI attribution or an AI identity.
ha_check_commit() {
	_ha_sha=$1
	_ha_an=$(git log -1 --format='%an' "$_ha_sha")
	_ha_ae=$(git log -1 --format='%ae' "$_ha_sha")
	_ha_cn=$(git log -1 --format='%cn' "$_ha_sha")
	_ha_ce=$(git log -1 --format='%ce' "$_ha_sha")
	_ha_tmp=$(ha_mktemp_dir)
	git log -1 --format='%B' "$_ha_sha" > "$_ha_tmp/msg"
	_ha_bad=0
	_ha_report=

	if ha_identity_is_ai "$_ha_an" "$_ha_ae"; then
		_ha_report="${_ha_report}  author: ${_ha_an} <${_ha_ae}>
"
		_ha_bad=1
	fi
	if ha_identity_is_ai "$_ha_cn" "$_ha_ce"; then
		_ha_report="${_ha_report}  committer: ${_ha_cn} <${_ha_ce}>
"
		_ha_bad=1
	fi

	_ha_msg_report=$(ha_scan_message_file "$_ha_tmp/msg") || _ha_bad=1
	rm -rf "$_ha_tmp"

	if [ "$_ha_bad" -eq 0 ]; then
		return 0
	fi
	printf 'FAIL %s\n' "$_ha_sha"
	if [ -n "$_ha_report" ]; then
		printf '%s' "$_ha_report"
	fi
	if [ -n "$_ha_msg_report" ]; then
		printf '%s\n' "$_ha_msg_report"
	fi
	return 1
}

# ha_check_range [rev-list args...]
# Default range is HEAD.
ha_check_range() {
	if [ "$#" -eq 0 ]; then
		set -- HEAD
	fi
	_ha_failed=0
	_ha_scanned=0
	_ha_list=$(git rev-list "$@") || return 2
	for _ha_sha in $_ha_list; do
		_ha_scanned=$((_ha_scanned + 1))
		if ! ha_check_commit "$_ha_sha"; then
			_ha_failed=$((_ha_failed + 1))
		fi
	done
	if [ "$_ha_failed" -eq 0 ]; then
		printf 'human-author: %s commit(s) scanned, none with AI attribution.\n' "$_ha_scanned"
		return 0
	fi
	printf 'human-author: %s commit(s) scanned, %s with AI attribution.\n' "$_ha_scanned" "$_ha_failed"
	return 1
}

# pre-push helper. Git feeds lines: <local ref> <local sha> <remote ref> <remote sha>
ha_check_pre_push() {
	_ha_failed=0
	_ha_any=0
	while read -r _ha_lref _ha_lsha _ha_rref _ha_rsha || [ -n "$_ha_lref" ]; do
		[ -n "$_ha_lsha" ] || continue
		# Deleting a ref: local sha is zeros.
		case $_ha_lsha in
			0000000000000000000000000000000000000000) continue ;;
		esac
		_ha_any=1
		case $_ha_rsha in
			0000000000000000000000000000000000000000|'')
				_ha_range=$_ha_lsha
				;;
			*)
				_ha_range="$_ha_rsha..$_ha_lsha"
				;;
		esac
		if ! ha_check_range $_ha_range; then
			_ha_failed=1
		fi
	done
	if [ "$_ha_any" -eq 0 ]; then
		return 0
	fi
	[ "$_ha_failed" -eq 0 ]
}
