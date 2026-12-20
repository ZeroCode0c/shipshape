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
expect_no() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$d"; else pass "$d"; fi; }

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

expect_ok "hooks uninstall" "$S/hooks.sh" uninstall .
echo '#!/bin/sh' >.git/hooks/pre-push
expect_no "hooks install refuses to replace a foreign hook" "$S/hooks.sh" install .
[ ! -e .git/hooks/commit-msg ] && pass "nothing installed after a refusal" || bad "commit-msg installed after a refusal"

exit "$failed"
