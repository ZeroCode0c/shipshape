#!/usr/bin/env bash
# Checks hooks.sh and the audit's tag / agent-file checks against throwaway
# repos: each case must fail on the bad input and pass on the good one.
#   tests/hooks-and-audit.sh
set -uo pipefail

S="$(cd "$(dirname "${BASH_SOURCE[0]}")/../skills/shipshape/scripts" && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export SHIPSHAPE_CONFIG_DIR="$tmp/cfg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
mkdir -p "$SHIPSHAPE_CONFIG_DIR"
printf 'name=demo\nemail=demo@example.com\n' >"$SHIPSHAPE_CONFIG_DIR/identity"
printf 'Jane Realname\n' >"$SHIPSHAPE_CONFIG_DIR/private-terms"

failed=0
pass() { echo "ok   $*"; }
bad() { echo "FAIL $*"; failed=1; }
expect_ok() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else bad "$d"; fi; }
expect_no() { local d="$1" out; shift; if out=$("$@" 2>&1); then bad "$d"; printf '%s\n' "$out" | sed 's/^/     | /'; else pass "$d"; fi; }

cd "$tmp" && git init -q --bare remote.git && git init -q -b main repo && cd repo || exit 1
git config user.name demo && git config user.email demo@example.com
git remote add origin ../remote.git

expect_ok "hooks install" "$S/hooks.sh" install .
expect_ok "hooks install is idempotent" "$S/hooks.sh" install .
[ "$("$S/hooks.sh" status . | grep -c shipshape)" = 2 ] && pass "hooks status" || bad "hooks status"

# commit-msg
echo a >a && git add a
git commit -qm "feat: one" -m "Body." -m "Co-Authored-By: Claude <noreply@anthropic.com>" \
	-m "🤖 Generated with [Claude Code](https://claude.com/claude-code)" 2>/dev/null
msg=$(git log -1 --format=%B)
[ "$msg" = $'feat: one\n\nBody.' ] && pass "commit-msg strips the attribution" || bad "commit-msg left: $msg"
echo b >b && git add b
expect_no "commit-msg refuses a private term" git commit -qm "fix: thanks Jane  Realname"
expect_no "commit-msg refuses Claude as author" env GIT_AUTHOR_NAME=Claude GIT_AUTHOR_EMAIL=noreply@anthropic.com git commit -qm "fix: two"
expect_ok "commit-msg accepts a clean commit" git commit -qm "fix: two"

# pre-push
expect_ok "pre-push accepts a clean push" git push -q origin main
git branch backup/pre-public
expect_no "pre-push refuses a backup branch" git push -q origin backup/pre-public
git commit -q --no-verify --allow-empty -m "chore: three" -m "Co-Authored-By: Claude <noreply@anthropic.com>"
expect_no "pre-push refuses a Claude co-author" git push -q origin main
git reset -q --hard HEAD~1
git branch -D -q backup/pre-public

# audit: tags and agent files
git tag -a v0.1.0 -m "v0.1.0" -m "Generated with Claude Code"
expect_no "audit catches an AI-signed tag" "$S/audit.sh" .
git tag -d v0.1.0 >/dev/null && git tag -a v0.1.0 -m "v0.1.0"
expect_ok "audit accepts a clean tag" "$S/audit.sh" .
mkdir -p .claude && echo '{}' >.claude/settings.local.json && git add -f .claude/settings.local.json
git commit -qm "chore: settings"
expect_no "audit catches a tracked .claude/settings.local.json" "$S/audit.sh" .
expect_no "audit --rev on a bad revision is a usage error" "$S/audit.sh" . --rev no-such-rev

# audit: general checks on a fresh repo (no hooks, so bad commits get in)
# Capture first: with pipefail, `audit | grep -q` reports audit's status or a SIGPIPE.
audit_out() { "$S/audit.sh" . 2>&1 || true; }
expect_warn() {
	if audit_out | grep -E '^WARN' | grep -F -- "$2" >/dev/null; then pass "$1"; else bad "$1"; audit_out | sed 's/^/     | /'; fi
}
cd "$tmp" && git init -q -b main general && cd general || exit 1
git config user.name demo && git config user.email demo@example.com
mkdir -p .github/workflows && : >.github/workflows/ci.yml && : >.gitignore && : >CHANGELOG.md && echo "Copyright (c) 2026 demo" >LICENSE
printf '# demo\n\n**English** · [Español](README.es.md)\n\n## Usage\n\n## License\n\nSee [the guide](docs/guide.md) and ![shot](docs/img/a.png).\n' >README.md
printf '# demo\n\n[English](README.md) · **Español**\n\n## Uso\n' >README.es.md
git add -A && git commit -qm "docs: readme"
expect_warn "audit warns on a broken README link" "README.md→docs/guide.md"
expect_warn "audit warns when the translation lacks sections" "README.es.md has 2"
mkdir -p docs/img && : >docs/guide.md && printf '\211PNG\r\n\032\n\0\0tEXtAuthor\0Jane Realname\0' >docs/img/a.png
if audit_out | grep -F 'binary file (metadata?): docs/img/a.png' >/dev/null; then pass "audit finds a private term in image metadata"; else bad "audit finds a private term in image metadata"; fi
expect_no "audit fails on image metadata with a private term" "$S/audit.sh" .
rm docs/img/a.png && printf '\211PNG\r\n\032\n' >docs/img/a.png
printf '\377\330\377\341\0\20Exif\0\0MM' >photo.jpg
expect_warn "audit warns on EXIF in a photo" "photo.jpg"
touch .DS_Store && mkdir -p .idea && touch .idea/workspace.xml
expect_warn "audit warns on editor and OS leftovers" ".DS_Store .idea/"
dd if=/dev/zero of=big.bin bs=1048576 count=0 seek=101 2>/dev/null # sparse; truncate is GNU-only
expect_no "audit fails on a file over GitHub's 100 MB limit" "$S/audit.sh" .
rm big.bin photo.jpg .DS_Store && rm -r .idea
printf '\317\372\355\376rest' >tool
expect_no "audit fails on a tracked Mach-O binary" "$S/audit.sh" .
rm tool
printf 'host = "192.168.77.5"\n' >net.py
expect_warn "audit warns on a private IP" "net.py:192.168.77.5"
printf '# reviewed\nn*.py:192.168.*  # demo network in a test\n' >.shipshape-allow
if audit_out | grep -F '1 reviewed item(s) skipped' >/dev/null && ! audit_out | grep -F 'net.py:' >/dev/null; then
	pass ".shipshape-allow drops a reviewed item (glob)"
else bad ".shipshape-allow drops a reviewed item (glob)"; fi
printf 'Jane Realname\n' >credits.txt && echo 'credits.txt' >>.shipshape-allow
expect_no ".shipshape-allow can't silence a FAIL" "$S/audit.sh" .
rm credits.txt net.py .shipshape-allow
printf '\n## Licencia\n' >>README.es.md
expect_ok "audit passes once fixed" "$S/audit.sh" .
left=$(audit_out | grep '^WARN')
[ -z "$left" ] && pass "no warnings left" || bad "warnings left: $left"
cd "$tmp/repo" || exit 1

expect_ok "hooks uninstall" "$S/hooks.sh" uninstall .
echo '#!/bin/sh' >.git/hooks/pre-push
expect_no "hooks install refuses to replace a foreign hook" "$S/hooks.sh" install .
[ ! -e .git/hooks/commit-msg ] && pass "nothing installed after a refusal" || bad "commit-msg installed after a refusal"

exit "$failed"
