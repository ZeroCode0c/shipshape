#!/usr/bin/env bash
# shipshape audit — checks a git repo against the shipshape conventions before
# it is published or pushed.
#
#   audit.sh [REPO_DIR] [--all | --rev REV]   (default: current directory, HEAD)
#
# --all audits every local branch instead of just the current one (what a
# `git push --all` would publish). --rev audits the history of one revision
# (the pre-push hook uses it for each ref being pushed). Annotated tags are
# always checked too, because `git push --tags` publishes them.
# If gitleaks is installed it also runs, as a second secret scanner.
#
# Exit code: 0 = ready, 1 = blocking problems (FAIL), 2 = usage error.
# WARN lines are things to review, not blockers. Items already reviewed go in
# .shipshape-allow at the repo root, one per line (a path, file:ip, or a shell
# glob such as tests/*:192.168.*), with a # comment saying why. FAILs can't be
# allowed.
#
# Privacy by default: nothing about the author is hardcoded here. Both inputs
# live in private files outside every repo (never commit them):
#   ~/.config/shipshape/identity       name=<public alias>  email=<public email>
#   ~/.config/shipshape/private-terms  one term per line that must never be
#                                      published (real name, personal email…)
# (or $SHIPSHAPE_CONFIG_DIR / $SHIPSHAPE_ALIAS_NAME / $SHIPSHAPE_ALIAS_EMAIL).

set -uo pipefail

# shellcheck source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

repo="."
range_all=0 rev=""
while [ $# -gt 0 ]; do
	case "$1" in
	--all) range_all=1 ;;
	--rev)
		[ $# -ge 2 ] || { echo "--rev needs a revision" >&2; exit 2; }
		rev="$2"; shift ;;
	-h | --help)
		sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'
		exit 0
		;;
	-*) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
	*) repo="$1" ;;
	esac
	shift
done

cd "$repo" 2>/dev/null || { echo "not a directory: $repo" >&2; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository: $repo" >&2; exit 2; }

if [ -t 1 ] || [ -n "${FORCE_COLOR:-}" ]; then R=$'\e[31m' Y=$'\e[33m' G=$'\e[32m' B=$'\e[1m' N=$'\e[0m'; else R='' Y='' G='' B='' N=''; fi
fails=0 warns=0
fail() { printf '%sFAIL%s %s\n' "$R" "$N" "$*"; fails=$((fails + 1)); }
warn() { printf '%sWARN%s %s\n' "$Y" "$N" "$*"; warns=$((warns + 1)); }
ok() { printf '%s ok %s %s\n' "$G" "$N" "$*"; }

if [ -n "$rev" ]; then
	git rev-parse --verify -q "$rev^{commit}" >/dev/null || { echo "not a commit: $rev" >&2; exit 2; }
	revs=("$rev"); scope="$rev"
elif [ "$range_all" = 1 ]; then revs=(--branches); scope="all local branches"
else revs=(HEAD); scope="$(git branch --show-current 2>/dev/null || echo HEAD)"; fi
has_commits=1
git rev-parse --verify -q "${rev:-HEAD}" >/dev/null || has_commits=0
# Annotated tags: tagger and message (lightweight tags have neither).
tags=$(git for-each-ref refs/tags --format='%(if)%(taggername)%(then)%(refname:short) | %(taggername) %(taggeremail) | %(contents)%(end)' | sed '/^$/d')

printf '%sshipshape audit%s — %s (%s)\n\n' "$B" "$N" "$(basename "$(git rev-parse --show-toplevel)")" "$scope"

# Reviewed items (.shipshape-allow): dropped from WARN lists, and counted.
allow_list=""
[ -f .shipshape-allow ] && allow_list=$(sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' .shipshape-allow | sed '/^$/d')
allowed_n=0
# drop_allowed "ITEMS": sets KEPT to the whitespace-separated items that no
# .shipshape-allow entry matches.
drop_allowed() {
	local i a hit
	KEPT=""
	set -f # entries are globs to match, not to expand
	for i in $1; do
		hit=0
		while IFS= read -r a; do
			[ -n "$a" ] || continue
			# shellcheck disable=SC2254 # the entry is a glob on purpose
			case "$i" in $a) hit=1; break ;; esac
		done <<<"$allow_list"
		if [ "$hit" = 1 ]; then allowed_n=$((allowed_n + 1)); else KEPT+="${KEPT:+ }$i"; fi
	done
	set +f
}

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
	ai_msg=$(git log "${revs[@]}" --format='%h %B' | grep -iE -- "$AI_LINE_RE" || true)
	if [ -n "$ai$ai_msg" ]; then
		fail "Claude appears as author/co-author in the history (rewrite those commits before pushing):"
		printf '%s\n%s\n' "$ai" "$ai_msg" | sed '/^$/d' | sort -u | sed 's/^/       /'
	else
		ok "no Claude/Anthropic author, co-author or 'Generated with' line in commits"
	fi
fi
ai_tags=$(printf '%s\n' "$tags" | grep -iE -- "$AI_LINE_RE|\| [^|]*(claude|anthropic)[^|]* \|" | cut -d'|' -f1 | sort -u || true)
[ -n "$ai_tags" ] && fail "Claude appears in annotated tags (tagger or message): $(echo $ai_tags) — delete and recreate them"

# ── 3. Private terms (real name, personal email…) ────────────────────────────
load_private_terms
if [ "$TERMS_COUNT" = 0 ]; then
	warn "no private terms in $TERMS_FILE: real-name check skipped"
else
	pattern="$PRIVATE_RE"
	# -w: whole words only, so "readProtocolsOnce" inside a Go binary doesn't
	# count as a name.
	in_files=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IliwE -- "$pattern" 2>/dev/null || true)
	# Binary files too: image EXIF/XMP, PDF and office metadata carry author names.
	# Binary = every file minus the text ones (grep -I lists text files the same
	# way in GNU and BSD grep; empty files count as binary here, harmlessly).
	in_bin=$(comm -23 <(git ls-files -co --exclude-standard | sort) \
		<(git ls-files -z -co --exclude-standard | xargs -0 -r grep -Il -- '' 2>/dev/null | sort) |
		tr '\n' '\0' | xargs -0 -r grep -aliwE -- "$pattern" 2>/dev/null || true)
	in_hist=""
	if [ "$has_commits" = 1 ]; then
		in_hist=$(git log "${revs[@]}" --format='%h' -p --text -E -i -G"\\b($pattern)\\b" 2>/dev/null | grep -E '^[0-9a-f]{7,}$' | head -5 || true)
		in_meta=$(git log "${revs[@]}" --format='%h %an %ae %cn %ce %B' | grep -iwE -- "$pattern" | cut -c1-80 | head -5 || true)
	fi
	in_tags=$(printf '%s\n' "$tags" | grep -iwE -- "$pattern" | cut -d'|' -f1 | sort -u || true)
	if [ -n "$in_files$in_bin$in_hist${in_meta:-}$in_tags" ]; then
		fail "a private term appears in the repo ($TERMS_COUNT terms checked):"
		[ -n "$in_files" ] && printf '       file: %s\n' $in_files
		[ -n "$in_bin" ] && printf '       binary file (metadata?): %s\n' $in_bin
		[ -n "$in_hist" ] && printf '       commit (content): %s\n' $in_hist
		[ -n "${in_meta:-}" ] && printf '       commit (metadata): %s\n' "$in_meta"
		[ -n "$in_tags" ] && printf '       tag: %s\n' $in_tags
	else
		ok "no private term in files, history, commit metadata or tags ($TERMS_COUNT terms)"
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
drop_allowed "$env_files"; env_files="$KEPT"
[ -n "$env_files" ] && warn "files that usually hold secrets are tracked: $(echo $env_files)"
if command -v gitleaks >/dev/null 2>&1; then
	# Exit code 3 = leaks found, so a gitleaks error isn't mistaken for a leak.
	gl_args=(--no-banner --redact --verbose --log-level error --exit-code 3)
	if [ -n "$rev" ]; then gl_args+=(--log-opts "$rev"); elif [ "$range_all" = 1 ]; then gl_args+=(--log-opts --branches); else gl_args+=(--log-opts HEAD); fi
	if [ "$has_commits" = 0 ]; then
		:
	elif gl_out=$(gitleaks git "${gl_args[@]}" . 2>&1); then
		ok "gitleaks found no secrets in the history"
	elif [ $? = 3 ]; then
		fail "gitleaks found secrets (run: gitleaks git -v . for details):"
		printf '%s\n' "$gl_out" | grep -E '^(RuleID|File|Commit):' | head -9 | sed 's/^/       /'
	else
		warn "gitleaks could not run (needs v8.19+): $(printf '%s' "$gl_out" | head -1)"
	fi
fi

# ── 5. Binaries and big files ────────────────────────────────────────────────
big="" huge=""
while IFS= read -r f; do
	[ -f "$f" ] || continue
	s=$(($(wc -c <"$f"))) # wc, not stat: stat's flags differ between GNU and BSD
	[ "$s" -gt 1048576 ] && big+="$f ($((s / 1024)) KB) "
	[ "$s" -gt 104857600 ] && huge+="$f "
done < <(git ls-files -co --exclude-standard)
[ -n "$big" ] && warn "files over 1 MB: $big"
if [ "$has_commits" = 1 ]; then
	hist_blobs=$(git rev-list --objects "${revs[@]}" | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)')
	hist_big=$(printf '%s\n' "$hist_blobs" | awk '$1=="blob" && $2>1048576 {printf "%s (%d KB) ", $3, $2/1024}')
	[ -n "$hist_big" ] && warn "blobs over 1 MB in history (a squashed fresh history removes them): $hist_big"
	huge+=$(printf '%s\n' "$hist_blobs" | awk '$1=="blob" && $2>104857600 {printf "%s (history) ", $3}')
fi
[ -n "$huge" ] && fail "files over 100 MB, which GitHub rejects (use a release asset or Git LFS): $huge"
# ELF (Linux), Mach-O (macOS, thin or universal) and PE (Windows .exe/.dll).
# A function, not inline: bash 3.2 (macOS) can't parse a case inside $(…).
list_executables() {
	local f magic
	git ls-files -co --exclude-standard | while IFS= read -r f; do
		[ -f "$f" ] || continue
		magic=$(head -c 4 "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')
		case "$magic" in
		(7f454c46 | cffaedfe | feedfacf | cefaedfe | feedface) ;;
		(cafebabe) case "$f" in (*.class) continue ;; esac ;; # Java class files share it
		(4d5a*) case "$f" in (*.exe | *.dll | *.EXE | *.DLL) ;; (*) continue ;; esac ;;
		(*) continue ;;
		esac
		printf '%s ' "$f"
	done
}
exe=$(list_executables)
[ -n "$exe" ] && fail "compiled binaries are tracked (build them in CI/releases instead): $exe"

# Photos keep EXIF (camera, date, sometimes GPS); archives hide whatever is inside.
exif=$(git ls-files -co --exclude-standard | grep -iE '\.(jpe?g|tiff?|heic|webp)$' | while IFS= read -r f; do
	[ -f "$f" ] && head -c 65536 "$f" | grep -aq 'Exif' && printf '%s ' "$f"
done)
drop_allowed "$exif"; exif="$KEPT"
[ -n "$exif" ] && warn "images with EXIF metadata (camera, date, maybe GPS; strip it with exiftool -all= or re-export): $exif"
archives=$(git ls-files -co --exclude-standard | grep -iE '\.(zip|tar|tgz|tar\.(gz|xz|bz2|zst)|7z|rar|jar|whl)$' || true)
drop_allowed "$archives"; archives="$KEPT"
[ -n "$archives" ] && warn "archives are tracked (check what is inside, the audit can't): $(echo $archives)"

# ── 6. Personal machine leftovers ────────────────────────────────────────────
user_home="$HOME"
leak=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -alF -- "$user_home/" 2>/dev/null || true)
drop_allowed "$leak"; leak="$KEPT"
[ -n "$leak" ] && warn "absolute paths to your home ($user_home) in: $(echo $leak)"
ips=$(git ls-files -z -co --exclude-standard | xargs -0 -r grep -IoE -- '\b(10|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}(\.[0-9]{1,3})?\b' 2>/dev/null |
	grep -vE ':(192\.168\.1\.(1|10|100)|10\.0\.0\.(1|5))$|^\.shipshape-allow:' | sort -u || true)
drop_allowed "$ips"; ips=$(printf '%s' "$KEPT" | tr ' ' '\n' | head -5)
[ -n "$ips" ] && warn "private IP addresses (check they are examples, not your network): $(echo $ips)"

# ── 7. Agent leftovers ───────────────────────────────────────────────────────
# Local agent settings are personal by design (permissions, paths, hosts).
agent_local=$(git ls-files -co --exclude-standard | grep -E '(^|/)(\.claude/settings\.local\.json|CLAUDE\.local\.md|\.claude/\.credentials\.json)$' || true)
[ -n "$agent_local" ] && fail "local AI agent files are tracked (personal by design; untrack them and add them to .gitignore): $(echo $agent_local)"
agent_dirs=$(git ls-files -co --exclude-standard | grep -oE '^(\.claude|\.cursor|\.codex|\.windsurf|\.aider[^/]*|\.continue|\.gemini)(/|$)' | sed 's,/$,,' | sort -u || true)
drop_allowed "$agent_dirs"; agent_dirs="$KEPT"
[ -n "$agent_dirs" ] && warn "AI agent folders are tracked (fine if they are meant for contributors; check they hold nothing personal): $(echo $agent_dirs)"
# Editor, OS and build leftovers: personal or generated, never source.
junk=$(git ls-files -co --exclude-standard | grep -E '(^|/)(\.DS_Store|Thumbs\.db|desktop\.ini|\.idea/.*|\.vscode/(settings|launch)\.json|[^/]*\.(swp|swo|log)|__pycache__/.*|\.pytest_cache/.*|node_modules/.*|coverage/.*|\.coverage)$' |
	sed -E 's,^((.*/)?(\.idea|__pycache__|\.pytest_cache|node_modules|coverage))/.*,\1/,' | sort -u | head -8 || true)
drop_allowed "$junk"; junk="$KEPT"
[ -n "$junk" ] && warn "editor, OS or build leftovers are tracked (untrack them and add them to .gitignore): $(echo $junk)"

# ── 8. Standard files ────────────────────────────────────────────────────────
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
# Relative links and images in the READMEs must resolve (a README outlives its host).
broken=""
for f in README*.md CONTRIBUTING*.md; do
	[ -f "$f" ] || continue
	while IFS= read -r l; do
		l="${l%%#*}"; l="${l%% *}"
		case "$l" in '' | http:* | https:* | mailto:* | /*) continue ;; esac
		[ -e "$l" ] || broken+="${f}→${l} "
	done < <(grep -oE '\]\([^)]+\)|(src|href)="[^"]+"' "$f" | sed -E 's/^\]\(//; s/\)$//; s/^(src|href)="//; s/"$//')
done
drop_allowed "$broken"; broken="$KEPT"
if [ -n "$broken" ]; then warn "broken relative links in docs: $broken"; elif [ -e README.md ]; then ok "README links resolve"; fi
# Translations mirror the original: same number of sections and tables.
if [ -e README.md ] && [ -e README.es.md ]; then
	h_en=$(grep -cE '^#{1,3} ' README.md) h_es=$(grep -cE '^#{1,3} ' README.es.md)
	[ "$h_en" != "$h_es" ] && warn "README.md has $h_en headings and README.es.md has $h_es: the translation should mirror every section"
fi

# ── 9. Branches that should stay local ───────────────────────────────────────
backups=$(git branch --format='%(refname:short)' | grep -iE -- "$LOCAL_BRANCH_RE" || true)
[ -n "$backups" ] && warn "local branches that must not be pushed: $(echo $backups) — push only main (never --all/--mirror)"

[ "$allowed_n" -gt 0 ] && ok "$allowed_n reviewed item(s) skipped (.shipshape-allow)"

echo
if [ "$fails" -gt 0 ]; then
	printf '%s%d blocking problem(s)%s, %d warning(s). Not ready to publish.\n' "$R" "$fails" "$N" "$warns"
	exit 1
fi
printf '%sReady to publish%s (%d warning(s) to review).\n' "$G" "$N" "$warns"
