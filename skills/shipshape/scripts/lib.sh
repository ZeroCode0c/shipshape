# shellcheck shell=bash disable=SC2034  # the variables are used by the scripts that source it
# Shared by audit.sh and hooks.sh: the private config and the patterns built
# from it. Source it; it defines variables and functions and runs nothing else.

CONFIG_DIR="${SHIPSHAPE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/shipshape}"
TERMS_FILE="$CONFIG_DIR/private-terms"
identity_value() { [ -r "$CONFIG_DIR/identity" ] && sed -n "s/^$1=//p" "$CONFIG_DIR/identity" | head -1; }
ALIAS_NAME="${SHIPSHAPE_ALIAS_NAME:-$(identity_value name)}"
ALIAS_EMAIL="${SHIPSHAPE_ALIAS_EMAIL:-$(identity_value email)}"

# Lines that credit Claude in a commit, tag or PR message (case-insensitive ERE).
AI_LINE_RE='co-authored-by:.*(claude|anthropic)|noreply@anthropic\.com|generated (with|by) .*claude|claude\.(ai|com)/(code|claude-code)'

# Branch names that must stay local (backups of rewritten histories, WIP).
LOCAL_BRANCH_RE='^(backup|bak|old|wip)[/_-]'

# load_private_terms: sets PRIVATE_RE to one ERE that matches any private
# term (empty when there are none) and TERMS_COUNT to how many there are.
# Terms are literal text: ERE metacharacters (an email's dots) are escaped,
# and "First Last" matches any whitespace between the words.
load_private_terms() {
	local t out=""
	TERMS_COUNT=0 PRIVATE_RE=""
	[ -r "$TERMS_FILE" ] || return 0
	while IFS= read -r t || [ -n "$t" ]; do
		t="${t%%#*}"
		t="$(printf '%s' "$t" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
		[ -z "$t" ] && continue
		t="$(printf '%s' "$t" | sed -e 's/[][\\.*^$+?(){}|/]/\\&/g' -e 's/[[:space:]]\{1,\}/[[:space:]]+/g')"
		out+="${out:+|}$t"
		TERMS_COUNT=$((TERMS_COUNT + 1))
	done <"$TERMS_FILE"
	PRIVATE_RE="$out"
}
