#!/usr/bin/env bash
# shipshape audit — checks a git repo against the shipshape conventions before
# it is published or pushed.
#
#   audit.sh [REPO_DIR] [--all]     (default: current directory, current branch)
#
# --all audits every local branch instead of just the current one (what a
# `git push --all` would publish).
#
# Exit code: 0 = ready, 1 = blocking problems (FAIL), 2 = usage error.
# WARN lines are things to review, not blockers.
#
# Privacy by default: nothing about the author is hardcoded here. Both inputs
# live in private files outside every repo (never commit them):
#   ~/.config/shipshape/identity       name=<public alias>  email=<public email>
#   ~/.config/shipshape/private-terms  one term per line that must never be
#                                      published (real name, personal email…)
# (or $SHIPSHAPE_CONFIG_DIR / $SHIPSHAPE_ALIAS_NAME / $SHIPSHAPE_ALIAS_EMAIL).

set -uo pipefail

CONFIG_DIR="${SHIPSHAPE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/shipshape}"
TERMS_FILE="$CONFIG_DIR/private-terms"
identity_value() { [ -r "$CONFIG_DIR/identity" ] && sed -n "s/^$1=//p" "$CONFIG_DIR/identity" | head -1; }
ALIAS_NAME="${SHIPSHAPE_ALIAS_NAME:-$(identity_value name)}"
ALIAS_EMAIL="${SHIPSHAPE_ALIAS_EMAIL:-$(identity_value email)}"

repo="."
range_all=0
for a in "$@"; do
	case "$a" in
	--all) range_all=1 ;;
	-h | --help)
		sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*) repo="$a" ;;
	esac
done

cd "$repo" 2>/dev/null || { echo "not a directory: $repo" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository: $repo" >&2; exit 2; }

if [ -t 1 ] || [ -n "${FORCE_COLOR:-}" ]; then R=$'\e[31m' Y=$'\e[33m' G=$'\e[32m' B=$'\e[1m' N=$'\e[0m'; else R='' Y='' G='' B='' N=''; fi
fails=0 warns=0
fail() { printf '%sFAIL%s %s\n' "$R" "$N" "$*"; fails=$((fails + 1)); }
warn() { printf '%sWARN%s %s\n' "$Y" "$N" "$*"; warns=$((warns + 1)); }
ok() { printf '%s ok %s %s\n' "$G" "$N" "$*"; }

if [ "$range_all" = 1 ]; then revs=(--branches); scope="all local branches"; else revs=(HEAD); scope="$(git branch --show-current 2>/dev/null || echo HEAD)"; fi
has_commits=1
git rev-parse --verify -q HEAD >/dev/null || has_commits=0

printf '%sshipshape audit%s — %s (%s)\n\n' "$B" "$N" "$(basename "$(git rev-parse --show-toplevel)")" "$scope"

# ── 1. Identity: alias only ──────────────────────────────────────────────────
name=$(git config user.name || true)
email=$(git config user.email || true)
if [ -z "$ALIAS_NAME" ] || [ -z "$ALIAS_EMAIL" ]; then
	warn "no public identity configured in $CONFIG_DIR/identity (name=… / email=…): alias check skipped"
elif [ "$name" = "$ALIAS_NAME" ] && [ "$email" = "$ALIAS_EMAIL" ]; then
	ok "git identity is the alias ($name)"
else
	warn "git identity is '$name <$email>'; set: git config user.name $ALIAS_NAME && git config user.email $ALIAS_EMAIL"
fi

if [ "$has_commits" = 1 ] && [ -n "$ALIAS_NAME" ]; then
	others=$(git log "${revs[@]}" --format='%an <%ae>%n%cn <%ce>' | sort -u | grep -vxF "$ALIAS_NAME <$ALIAS_EMAIL>" || true)
	if [ -n "$others" ]; then
		warn "commits by other identities (fine if they are aliases too):"
		printf '%s\n' "$others" | sed 's/^/       /'
	else
		ok "every commit is by $ALIAS_NAME"
	fi
fi

# ── 2. Claude must never appear as a contributor ─────────────────────────────
if [ "$has_commits" = 1 ]; then
	ai=$(git log "${revs[@]}" --format='%h %an <%ae> | %cn <%ce>%n%(trailers:key=Co-authored-by,valueonly)' |
		grep -iE 'claude|anthropic' || true)
	ai_msg=$(git log "${revs[@]}" --format='%h %B' | grep -iE 'generated with .*claude|co-authored-by:.*(claude|anthropic)|noreply@anthropic\.com' || true)
	if [ -n "$ai$ai_msg" ]; then
		fail "Claude appears as author/co-author in the history (rewrite those commits before pushing):"
		printf '%s\n%s\n' "$ai" "$ai_msg" | sed '/^$/d' | sort -u | sed 's/^/       /'
	else
		ok "no Claude/Anthropic author, co-author or 'Generated with' line in commits"
	fi
fi

# ── 3. Private terms (real name, personal email…) ────────────────────────────
terms=()
if [ -r "$TERMS_FILE" ]; then
	while IFS= read -r t; do
		t="${t%%#*}"
		t="$(printf '%s' "$t" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
		[ -z "$t" ] && continue
		# Literal text: escape ERE metacharacters (an email's dots), and let
		# "First Last" match any run of whitespace between the words.
		t="$(printf '%s' "$t" | sed -e 's/[][\\.*^$+?(){}|/]/\\&/g' -e 's/[[:space:]]\{1,\}/[[:space:]]+/g')"
		terms+=("$t")
	done <"$TERMS_FILE"
fi
if [ "${#terms[@]}" = 0 ]; then
	warn "no private terms in $TERMS_FILE: real-name check skipped"
else
	pattern=$(printf '%s|' "${terms[@]}"); pattern="${pattern%|}"
	# -w: whole words only, so "readProtocolsOnce" inside a Go binary doesn't
	# count as a name.
	in_files=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IliwE -- "$pattern" 2>/dev/null || true)
	in_hist=""
	if [ "$has_commits" = 1 ]; then
		in_hist=$(git log "${revs[@]}" --format='%h' -p --text -E -i -G"\\b($pattern)\\b" 2>/dev/null | grep -E '^[0-9a-f]{7,}$' | head -5 || true)
		in_meta=$(git log "${revs[@]}" --format='%h %an %ae %cn %ce %B' | grep -iwE -- "$pattern" | cut -c1-80 | head -5 || true)
	fi
	if [ -n "$in_files$in_hist${in_meta:-}" ]; then
		fail "a private term appears in the repo (${#terms[@]} terms checked):"
		[ -n "$in_files" ] && printf '       file: %s\n' $in_files
		[ -n "$in_hist" ] && printf '       commit (content): %s\n' $in_hist
		[ -n "${in_meta:-}" ] && printf '       commit (metadata): %s\n' "$in_meta"
	else
		ok "no private term in files, history or commit metadata (${#terms[@]} terms)"
	fi
fi

# ── 4. Secrets ───────────────────────────────────────────────────────────────
secret_re='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{50,}|gho_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9]{32,}|AIza[0-9A-Za-z_-]{35}'
sec_files=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IlE -- "$secret_re" 2>/dev/null || true)
sec_hist=""
[ "$has_commits" = 1 ] && sec_hist=$(git log "${revs[@]}" --format='%h' -p --text -E -G"$secret_re" 2>/dev/null | grep -E '^[0-9a-f]{7,}$' | head -5 || true)
env_files=$(git ls-files -co --exclude-standard | grep -E '(^|/)(\.env(\..*)?|id_[a-z0-9]+|.*\.pem|.*\.key|credentials\.json|.*token.*)$' | grep -vE '\.example$|\.sample$' || true)
if [ -n "$sec_files$sec_hist" ]; then
	fail "something that looks like a secret is in the repo:"
	[ -n "$sec_files" ] && printf '       file: %s\n' $sec_files
	[ -n "$sec_hist" ] && printf '       commit: %s\n' $sec_hist
else
	ok "no private keys or API tokens found"
fi
[ -n "$env_files" ] && warn "files that usually hold secrets are tracked: $(echo $env_files)"

# ── 5. Binaries and big files ────────────────────────────────────────────────
big=""
while IFS= read -r f; do
	[ -f "$f" ] || continue
	s=$(stat -c %s "$f" 2>/dev/null || echo 0)
	[ "$s" -gt 1048576 ] && big+="$f ($((s / 1024)) KB) "
done < <(git ls-files -co --exclude-standard)
[ -n "$big" ] && warn "files over 1 MB: $big"
if [ "$has_commits" = 1 ]; then
	hist_big=$(git rev-list --objects "${revs[@]}" | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' |
		awk '$1=="blob" && $2>1048576 {printf "%s (%d KB) ", $3, $2/1024}')
	[ -n "$hist_big" ] && warn "blobs over 1 MB in history (a squashed fresh history removes them): $hist_big"
fi
exe=$(git ls-files -co --exclude-standard | while IFS= read -r f; do
	[ -f "$f" ] && head -c 4 "$f" 2>/dev/null | grep -q $'^\x7fELF' && printf '%s ' "$f"
done)
[ -n "$exe" ] && fail "compiled binaries are tracked (build them in CI/releases instead): $exe"

# ── 6. Personal machine leftovers ────────────────────────────────────────────
user_home="$HOME"
leak=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IlF -- "$user_home/" 2>/dev/null || true)
[ -n "$leak" ] && warn "absolute paths to your home ($user_home) in: $(echo $leak)"
ips=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IoE -- '\b(10|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}(\.[0-9]{1,3})?\b' 2>/dev/null |
	grep -vE ':(192\.168\.1\.(1|10|100)|10\.0\.0\.(1|5))$' | sort -u | head -5 || true)
[ -n "$ips" ] && warn "private IP addresses (check they are examples, not your network): $(echo $ips)"

# ── 7. Standard files ────────────────────────────────────────────────────────
missing=()
for f in README.md README.es.md LICENSE CHANGELOG.md .gitignore; do
	[ -e "$f" ] || missing+=("$f")
done
compgen -G ".github/workflows/*.yml" >/dev/null || missing+=(".github/workflows/*.yml")
if [ "${#missing[@]}" = 0 ]; then ok "standard files present"; else warn "missing: ${missing[*]}"; fi
if [ -e LICENSE ] && [ -n "$ALIAS_NAME" ] && ! grep -qF "$ALIAS_NAME" LICENSE; then warn "LICENSE copyright is not '$ALIAS_NAME'"; fi
if [ -e README.md ] && ! grep -qE '^\*\*English\*\* · \[Español\]\(README\.es\.md\)' README.md; then
	warn "README.md lacks the language switcher line: **English** · [Español](README.es.md)"
fi
if [ -e README.es.md ] && ! grep -qE '^\[English\]\(README\.md\) · \*\*Español\*\*' README.es.md; then
	warn "README.es.md lacks the language switcher line: [English](README.md) · **Español**"
fi

# ── 8. Branches that should stay local ───────────────────────────────────────
backups=$(git branch --format='%(refname:short)' | grep -iE '^(backup|bak|old|wip)[/_-]' || true)
[ -n "$backups" ] && warn "local branches that must not be pushed: $(echo $backups) — push only main (never --all/--mirror)"

echo
if [ "$fails" -gt 0 ]; then
	printf '%s%d blocking problem(s)%s, %d warning(s). Not ready to publish.\n' "$R" "$fails" "$N" "$warns"
	exit 1
fi
printf '%sReady to publish%s (%d warning(s) to review).\n' "$G" "$N" "$warns"
