#!/usr/bin/env bash
# shipshape hooks — catch Claude attribution and private terms before they
# reach the history or the remote, instead of rewriting history afterwards.
#
#   hooks.sh install [REPO_DIR] [--force]   add commit-msg and pre-push hooks
#   hooks.sh uninstall [REPO_DIR]           remove them (only shipshape's own)
#   hooks.sh status [REPO_DIR]              show what is installed
#
# commit-msg  strips Co-Authored-By: Claude, noreply@anthropic.com and
#             "Generated with Claude Code" lines from the message, and refuses
#             the commit if a private term is in the message or Claude is the
#             author.
# pre-push    refuses to push backup/old/wip branches, and runs audit.sh on
#             every ref being pushed: any FAIL blocks the push.
#
# An existing hook that isn't shipshape's is never overwritten without
# --force. Skip the hooks once with `git commit --no-verify` or
# `git push --no-verify`.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"
MARK="# shipshape hook"

usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; }

hooks_dir() {
	cd "$1" 2>/dev/null || { echo "not a directory: $1" >&2; exit 2; }
	git rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository: $1" >&2; exit 2; }
	local d
	d=$(git rev-parse --git-path hooks)
	mkdir -p "$d" && cd "$d" && pwd
}

install_hooks() {
	local repo="." force=0 d h
	for a in "$@"; do case "$a" in --force) force=1 ;; *) repo="$a" ;; esac; done
	d=$(hooks_dir "$repo") || exit 2
	for h in commit-msg pre-push; do
		if [ -e "$d/$h" ] && ! grep -qF "$MARK" "$d/$h" && [ "$force" = 0 ]; then
			echo "✗ $d/$h exists and isn't shipshape's (use --force to replace it)" >&2
			exit 1
		fi
	done
	for h in commit-msg pre-push; do
		# The hook calls this script by the path it was run from (e.g. the
		# ~/.claude/skills symlink), so it keeps working when the skill updates.
		# If that path goes away (a plugin update changes the versioned cache
		# folder), the hook looks for the skill where install.sh or the plugin
		# put it.
		cat >"$d/$h" <<EOF
#!/bin/sh
$MARK — installed by hooks.sh; remove with: hooks.sh uninstall
s="$here/hooks.sh"
if [ ! -x "\$s" ]; then
	c="\${CLAUDE_CONFIG_DIR:-\$HOME/.claude}"
	for f in "\$c/skills/shipshape/scripts/hooks.sh" \$(ls -td "\$c"/plugins/cache/*/shipshape/*/skills/shipshape/scripts/hooks.sh 2>/dev/null); do
		if [ -x "\$f" ]; then s="\$f"; break; fi
	done
fi
if [ -x "\$s" ]; then exec "\$s" run-$h "\$@"; fi
echo "shipshape: hooks.sh not found, $h check skipped (reinstall: hooks.sh install)" >&2
EOF
		chmod +x "$d/$h"
		echo "✓ $d/$h"
	done
}

uninstall_hooks() {
	local d h
	d=$(hooks_dir "${1:-.}") || exit 2
	for h in commit-msg pre-push; do
		if [ -e "$d/$h" ] && grep -qF "$MARK" "$d/$h"; then rm -f "$d/$h" && echo "✓ removed $d/$h"; fi
	done
}

status_hooks() {
	local d h
	d=$(hooks_dir "${1:-.}") || exit 2
	for h in commit-msg pre-push; do
		if [ ! -e "$d/$h" ]; then echo "$h: not installed"
		elif grep -qF "$MARK" "$d/$h"; then echo "$h: shipshape"
		else echo "$h: another hook (not shipshape's)"; fi
	done
}

# commit-msg <message file>
run_commit_msg() {
	local f="$1" tmp author
	tmp=$(mktemp) || exit 1
	# Drop the attribution lines, then the blank lines they leave at the end.
	grep -viE -- "$AI_LINE_RE" "$f" |
		awk '{ l[NR] = $0 } END { n = NR; while (n > 0 && l[n] ~ /^[[:space:]]*$/) n--; for (i = 1; i <= n; i++) print l[i] }' >"$tmp"
	if ! cmp -s "$f" "$tmp"; then
		cat "$tmp" >"$f"
		echo "shipshape: removed Claude attribution from the commit message" >&2
	fi
	rm -f "$tmp"
	author=$(git var GIT_AUTHOR_IDENT 2>/dev/null | sed 's/>.*/>/')
	if printf '%s' "$author" | grep -qiE 'claude|anthropic'; then
		echo "shipshape: commit refused: the author is '$author' (set the alias: git config user.name/user.email)" >&2
		exit 1
	fi
	load_private_terms
	if [ -n "$PRIVATE_RE" ] && grep -v '^#' "$f" | grep -qiwE -- "$PRIVATE_RE"; then
		echo "shipshape: commit refused: the message contains a private term (see $TERMS_FILE)" >&2
		exit 1
	fi
	if [ -n "$PRIVATE_RE" ] && printf '%s' "$author" | grep -qiwE -- "$PRIVATE_RE"; then
		echo "shipshape: commit refused: the author identity contains a private term; set the alias with git config user.name/user.email" >&2
		exit 1
	fi
	exit 0
}

# pre-push <remote> <url>, refs on stdin: <local ref> <local sha> <remote ref> <remote sha>
run_pre_push() {
	local lref lsha rref _ out rc=0 zero
	zero=$(git hash-object --stdin </dev/null | tr '0-9a-f' '0')
	while read -r lref lsha rref _; do
		[ "$lsha" = "$zero" ] && continue # deleting a remote ref
		if printf '%s' "${rref#refs/heads/}" | grep -qiE -- "$LOCAL_BRANCH_RE"; then
			echo "shipshape: push refused: '${rref#refs/heads/}' is a local-only branch (backup/old/wip)" >&2
			rc=1
			continue
		fi
		case "$rref" in refs/tags/*) lsha="$lsha^{}" ;; esac
		git rev-parse --verify -q "$lsha^{commit}" >/dev/null || continue
		if ! out=$("$here/audit.sh" . --rev "$lsha" 2>&1); then
			echo "shipshape: push refused: audit of $lref found blocking problems" >&2
			printf '%s\n' "$out" | grep -E 'FAIL|^       ' >&2
			rc=1
		fi
	done
	[ "$rc" = 0 ] || echo "shipshape: fix them (or push with --no-verify if you are sure)" >&2
	exit "$rc"
}

cmd="${1:-}"
[ $# -gt 0 ] && shift
case "$cmd" in
install) install_hooks "$@" ;;
uninstall) uninstall_hooks "$@" ;;
status) status_hooks "$@" ;;
run-commit-msg) run_commit_msg "$@" ;;
run-pre-push) run_pre_push "$@" ;;
-h | --help | help) usage ;;
*) usage >&2; exit 2 ;;
esac
