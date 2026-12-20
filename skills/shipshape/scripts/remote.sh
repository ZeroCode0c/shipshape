#!/usr/bin/env bash
# shipshape remote — checks what GitHub actually shows after a push, which the
# local audit can't see.
#
#   remote.sh [REPO_DIR] [--remote NAME]     (default: current directory, origin)
#
# Checks that the remote branch is the commit you have locally, that GitHub
# attributes every commit to the alias's account (it goes by the commit email,
# not the name: an email linked to another account credits that account), the
# description (set, under 350 characters), the topics, the license GitHub
# detects, the visibility, the default branch, branches that should have stayed
# local, and the last CI run.
#
# Needs gh, logged in. Read-only: it never changes the repo or GitHub.
# Exit code: 0 = fine, 1 = blocking problems (FAIL), 2 = usage error.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"

repo="." remote="origin"
while [ $# -gt 0 ]; do
	case "$1" in
	--remote) [ $# -ge 2 ] || { echo "--remote needs a name" >&2; exit 2; }; remote="$2"; shift ;;
	-h | --help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	-*) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
	*) repo="$1" ;;
	esac
	shift
done

cd "$repo" 2>/dev/null || { echo "not a directory: $repo" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository: $repo" >&2; exit 2; }
command -v gh >/dev/null || { echo "gh is required (https://cli.github.com)" >&2; exit 2; }
url=$(git remote get-url "$remote" 2>/dev/null) || { echo "no remote named $remote" >&2; exit 2; }
gh_re='^(https://([^@/]*@)?github\.com/|git@github\.com:|ssh://git@github\.com/)'
printf '%s' "$url" | grep -qE "$gh_re" || { echo "not a GitHub remote: $url" >&2; exit 2; }
slug=$(printf '%s' "$url" | sed -E "s#$gh_re##; s#\\.git\$##; s#/\$##")
case "$slug" in */*) ;; *) echo "not a GitHub remote: $url" >&2; exit 2 ;; esac

if [ -t 1 ] || [ -n "${FORCE_COLOR:-}" ]; then R=$'\e[31m' Y=$'\e[33m' G=$'\e[32m' B=$'\e[1m' N=$'\e[0m'; else R='' Y='' G='' B='' N=''; fi
fails=0 warns=0
fail() { printf '%sFAIL%s %s\n' "$R" "$N" "$*"; fails=$((fails + 1)); }
warn() { printf '%sWARN%s %s\n' "$Y" "$N" "$*"; warns=$((warns + 1)); }
ok() { printf '%s ok %s %s\n' "$G" "$N" "$*"; }

# Fields joined by \x1f: unlike a tab, it isn't whitespace, so `read` keeps empty fields.
info=$(gh api "repos/$slug" --jq '[.visibility, .default_branch, (.description // ""), (.license.spdx_id // ""), (.topics | join(" ")), (.fork | tostring)] | join("\u001f")' 2>&1) ||
	{ echo "can't read $slug on GitHub: $info" >&2; exit 2; }
IFS=$'\x1f' read -r visibility default desc license topics fork <<<"$info"
printf '%sshipshape remote%s — %s (%s)\n\n' "$B" "$N" "$slug" "$visibility"

# ── Local and remote agree ───────────────────────────────────────────────────
branch=$(git branch --show-current)
# On a 404, gh prints the error body on stdout: keep only a real SHA.
remote_sha=$(gh api "repos/$slug/commits/$branch" --jq .sha 2>/dev/null | grep -E '^[0-9a-f]{40}$' || true)
local_sha=$(git rev-parse HEAD)
if [ -z "$remote_sha" ]; then
	warn "branch $branch isn't on GitHub yet"
elif [ "$remote_sha" = "$local_sha" ]; then
	ok "GitHub's $branch is your HEAD (${local_sha:0:7})"
else
	warn "GitHub's $branch is ${remote_sha:0:7} but your HEAD is ${local_sha:0:7} (push, or pull first)"
fi
[ "$default" = main ] && ok "default branch is main" || warn "default branch is '$default', not main"

# ── Who GitHub credits ───────────────────────────────────────────────────────
if [ -n "$remote_sha" ]; then
	logins=$(gh api "repos/$slug/commits?sha=$branch&per_page=100" \
		--jq '.[] | "\(.author.login // "(no account: " + .commit.author.email + ")")"' 2>/dev/null | sort | uniq -c | sed 's/^ *//')
	others=$(printf '%s\n' "$logins" | grep -vE "^[0-9]+ ${ALIAS_NAME:-.}$" | sed '/^$/d' || true)
	if printf '%s' "$logins" | grep -qiE 'claude|anthropic'; then
		fail "GitHub credits Claude for commits: $(echo $logins)"
	elif [ -z "$ALIAS_NAME" ]; then
		warn "no alias in $CONFIG_DIR/identity; GitHub credits: $(echo $logins)"
	elif [ -n "$others" ]; then
		warn "GitHub credits commits to other accounts (an email linked to another account, or none): $(echo $others)"
	else
		ok "GitHub credits every recent commit to $ALIAS_NAME"
	fi
	contributors=$(gh api "repos/$slug/contributors" --jq '.[].login' 2>/dev/null | tr '\n' ' ')
	if printf '%s' "$contributors" | grep -qiE 'claude|anthropic'; then
		fail "Claude is listed as a contributor: $contributors"
	fi
fi

# ── What visitors see ────────────────────────────────────────────────────────
if [ -z "$desc" ]; then warn "no description (gh repo edit $slug --description \"…\")"
elif [ "${#desc}" -gt 350 ]; then warn "description is ${#desc} characters; GitHub cuts it at 350"
else ok "description: $desc"; fi
load_private_terms
if [ -n "$PRIVATE_RE" ] && printf '%s %s' "$desc" "$topics" | grep -qiwE -- "$PRIVATE_RE"; then
	fail "a private term appears in the description or topics"
fi
[ -n "$topics" ] && ok "topics: $topics" || warn "no topics, so nobody finds it (gh repo edit $slug --add-topic …)"
if [ -z "$license" ] || [ "$license" = NOASSERTION ]; then warn "GitHub detects no license (is LICENSE a standard text?)"; else ok "license: $license"; fi
[ "$fork" = true ] && warn "it's a fork: a public fork can't be made private, and it stays linked to its parent"

# ── Branches and CI ──────────────────────────────────────────────────────────
leaked=$(gh api "repos/$slug/branches?per_page=100" --jq '.[].name' 2>/dev/null | grep -iE -- "$LOCAL_BRANCH_RE" || true)
[ -n "$leaked" ] && fail "local-only branches are on GitHub: $(echo $leaked) (delete them: git push $remote --delete <branch>)"
run=$(gh run list --repo "$slug" --branch "$branch" --limit 1 --json status,conclusion,headSha \
	--jq '.[0] // empty | "\(.status) \(.conclusion) \(.headSha)"' 2>/dev/null || true)
if [ -z "$run" ]; then
	warn "no CI runs on $branch"
else
	read -r st concl sha <<<"$run"
	if [ "$st" != completed ]; then warn "CI still running on ${sha:0:7} (gh run watch)"
	elif [ "$concl" = success ]; then ok "last CI run on $branch passed (${sha:0:7})"
	else fail "last CI run on $branch: $concl (${sha:0:7}; gh run view --log-failed)"; fi
fi

echo
if [ "$fails" -gt 0 ]; then
	printf '%s%d blocking problem(s)%s, %d warning(s).\n' "$R" "$fails" "$N" "$warns"
	exit 1
fi
printf '%sLooks right on GitHub%s (%d warning(s) to review).\n' "$G" "$N" "$warns"
