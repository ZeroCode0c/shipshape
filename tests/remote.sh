#!/usr/bin/env bash
# Checks remote.sh against a fake `gh` that serves canned GitHub answers, so
# every case runs offline: each must fail on the bad answer and pass on the
# good one.
#   tests/remote.sh            (needs jq, which the fake gh uses for --jq)
set -uo pipefail

R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../skills/shipshape/scripts" && pwd)/remote.sh"
command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export SHIPSHAPE_CONFIG_DIR="$tmp/cfg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
mkdir -p "$SHIPSHAPE_CONFIG_DIR" "$tmp/bin" "$tmp/fx"
printf 'name=demo\nemail=demo@example.com\n' >"$SHIPSHAPE_CONFIG_DIR/identity"
printf 'Jane Realname\n' >"$SHIPSHAPE_CONFIG_DIR/private-terms"

# The fake gh: answers the calls remote.sh makes from the JSON files in
# $FAKE_GH, applying --jq with the real jq (gh prints raw strings, like jq -r).
cat >"$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
fx="$FAKE_GH" filter="." what=""
if [ "$1" = api ]; then
	case "$2" in
	repos/*/commits/*) what=head ;;
	repos/*/commits\?*) what=commits ;;
	repos/*/contributors) what=contributors ;;
	repos/*/branches\?*) what=branches ;;
	repos/*/*) what=repo ;;
	esac
elif [ "$1 $2" = "run list" ]; then
	what=runs
fi
[ -n "$what" ] || { echo "fake gh: unexpected call: $*" >&2; exit 3; }
while [ $# -gt 0 ]; do [ "$1" = --jq ] && filter="$2"; shift; done
# Like the real gh on a 404: the error body on stdout, a message on stderr.
[ -f "$fx/$what.json" ] || { echo '{"message":"Not Found","status":"404"}'; echo "HTTP 404: Not Found" >&2; exit 1; }
jq -r "$filter" "$fx/$what.json"
EOF
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" FAKE_GH="$tmp/fx"

failed=0 count=0
pass() { echo "ok   $*"; count=$((count + 1)); }
bad() { echo "FAIL $*"; failed=1; count=$((count + 1)); }

cd "$tmp" && git init -q -b main repo && cd repo || exit 1
git config user.name demo && git config user.email demo@example.com
git remote add origin https://github.com/demo/demo.git
echo a >a && git add a && git commit -qm "feat: one"
head_sha=$(git rev-parse HEAD)

# fixtures [key=value…]: a clean repo, with the named answers changed.
fixtures() {
	local desc="A demo tool that does one thing well." topics='["cli","demo"]' license=MIT
	local remote_sha="$head_sha" login=demo contributors='["demo"]' branches='["main"]'
	local conclusion=success status=completed kv
	for kv in "$@"; do
		case "$kv" in
		desc=*) desc="${kv#desc=}" ;; topics=*) topics="${kv#topics=}" ;;
		license=*) license="${kv#license=}" ;; remote_sha=*) remote_sha="${kv#remote_sha=}" ;;
		login=*) login="${kv#login=}" ;; contributors=*) contributors="${kv#contributors=}" ;;
		branches=*) branches="${kv#branches=}" ;; conclusion=*) conclusion="${kv#conclusion=}" ;;
		status=*) status="${kv#status=}" ;;
		esac
	done
	jq -n --arg d "$desc" --argjson t "$topics" --arg l "$license" \
		'{visibility: "public", default_branch: "main", description: $d, license: {spdx_id: $l}, topics: $t, fork: false}' >"$FAKE_GH/repo.json"
	jq -n --arg s "$remote_sha" '{sha: $s}' >"$FAKE_GH/head.json"
	jq -n --arg l "$login" '[{author: {login: $l}, commit: {author: {email: "demo@example.com"}}}]' >"$FAKE_GH/commits.json"
	jq -n --argjson c "$contributors" '[$c[] | {login: .}]' >"$FAKE_GH/contributors.json"
	jq -n --argjson b "$branches" '[$b[] | {name: .}]' >"$FAKE_GH/branches.json"
	jq -n --arg c "$conclusion" --arg st "$status" --arg s "$head_sha" '[{status: $st, conclusion: $c, headSha: $s}]' >"$FAKE_GH/runs.json"
}

# run_case <name> <expected exit> <grep for in output, or ""> [fixture overrides…]
run_case() {
	local name="$1" want="$2" needle="$3" out rc
	shift 3
	fixtures "$@"
	out=$("$R" . 2>&1)
	rc=$?
	if [ "$rc" != "$want" ]; then bad "$name (exit $rc, want $want)"; printf '%s\n' "$out" | sed 's/^/     /'; return; fi
	if [ -n "$needle" ] && ! printf '%s\n' "$out" | grep -qF -- "$needle"; then
		bad "$name (no '$needle')"; printf '%s\n' "$out" | sed 's/^/     /'; return
	fi
	pass "$name"
}

fixtures
out=$("$R" . 2>&1)
rc=$?
if [ "$rc" = 0 ] && ! printf '%s\n' "$out" | grep -q '^WARN' && printf '%s\n' "$out" | grep -qF 'license: MIT'; then
	pass "clean repo: exit 0, no warnings"
else
	bad "clean repo (exit $rc)"; printf '%s\n' "$out" | sed 's/^/     /'
fi

run_case "empty topics warn" 0 "WARN no topics" 'topics=[]'
# Regression: with tab-separated fields an empty one collapsed and shifted the rest.
run_case "empty topics keep the license field" 0 " ok  license: MIT" 'topics=[]'
run_case "empty topics keep the description" 0 "description: A demo tool" 'topics=[]'
run_case "empty description warns" 0 "WARN no description" 'desc='
run_case "description over 350 characters warns" 0 "GitHub cuts it at 350" "desc=$(printf 'x%.0s' $(seq 351))"
run_case "private term in the description fails" 1 "private term appears in the description" 'desc=Made by Jane Realname'
run_case "no detected license warns" 0 "GitHub detects no license" 'license=NOASSERTION'
run_case "commit credited to another account warns" 0 "credits commits to other accounts" 'login=someone-else'
run_case "commit credited to Claude fails" 1 "GitHub credits Claude" 'login=claude'
run_case "Claude as a contributor fails" 1 "Claude is listed as a contributor" 'contributors=["demo","claude"]'
run_case "backup branch on GitHub fails" 1 "local-only branches are on GitHub: backup/pre-public" 'branches=["main","backup/pre-public"]'
run_case "failed last CI fails" 1 "last CI run on main: failure" 'conclusion=failure'
run_case "running CI warns" 0 "CI still running" 'status=in_progress' 'conclusion='
run_case "remote HEAD differs from local warns" 0 "but your HEAD is ${head_sha:0:7}" "remote_sha=$(printf '1%.0s' $(seq 40))"

fixtures && rm "$FAKE_GH/head.json"
out=$("$R" . 2>&1)
if printf '%s\n' "$out" | grep -qF "branch main isn't on GitHub yet" && ! printf '%s\n' "$out" | grep -qF 'Not Found'; then
	pass "branch not on GitHub: no 404 body taken for a SHA"
else
	bad "branch not on GitHub"; printf '%s\n' "$out" | sed 's/^/     /'
fi
fixtures && echo '[]' >"$FAKE_GH/runs.json"
out=$("$R" . 2>&1)
if printf '%s\n' "$out" | grep -qF 'no CI runs on main' && ! printf '%s\n' "$out" | grep -qF 'null'; then
	pass "no CI runs warns, without 'null'"
else
	bad "no CI runs"; printf '%s\n' "$out" | sed 's/^/     /'
fi

git remote set-url origin https://gitlab.com/demo/demo.git
fixtures
"$R" . >/dev/null 2>&1
rc=$?
[ "$rc" = 2 ] && pass "non-GitHub remote is a usage error" || bad "non-GitHub remote (exit $rc, want 2)"
git remote set-url origin git@github.com:demo/demo.git
run_case "SSH remote URL is understood" 0 "demo/demo"

echo "$count cases"
exit "$failed"
