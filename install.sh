#!/usr/bin/env bash
# Links the skills of this repo into Claude Code (~/.claude/skills/<name>) and
# creates shipshape's private config directory. Idempotent; installs nothing else.
#   ./install.sh                 every skill under skills/
#   ./install.sh testing         only the named skills
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
config="${XDG_CONFIG_HOME:-$HOME/.config}/shipshape"

if [ $# -gt 0 ]; then
	names=("$@")
else
	names=()
	for d in "$here"/skills/*/; do names+=("$(basename "$d")"); done
fi

mkdir -p "$skills"
for name in "${names[@]}"; do
	if [ ! -f "$here/skills/$name/SKILL.md" ]; then
		echo "✗ no such skill: $name (see $here/skills/)" >&2
		exit 2
	fi
	ln -sfn "$here/skills/$name" "$skills/$name"
	echo "✓ skill:  $skills/$name -> $here/skills/$name"
done

mkdir -p "$config"
chmod 700 "$config"
for f in identity private-terms; do
	if [ ! -e "$config/$f" ]; then
		case "$f" in
		identity) printf '%s\n' '# Public identity for commits (private file: never commit it).' 'name=' 'email=' >"$config/$f" ;;
		private-terms) printf '%s\n' '# One term per line that must never be published (real name, personal email…).' >"$config/$f" ;;
		esac
		chmod 600 "$config/$f"
		echo "✓ created $config/$f (fill it in, or let the skill ask you)"
	else
		echo "✓ kept    $config/$f"
	fi
done

"$here/skills/shipshape/scripts/audit.sh" --help >/dev/null && echo "✓ audit:  $here/skills/shipshape/scripts/audit.sh"

# Claude Code adds its own attribution to commits and PRs unless told not to.
# That's the user's config, so only point it out.
settings="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
if ! grep -qE '"attribution"|"includeCoAuthoredBy"[[:space:]]*:[[:space:]]*false' "$settings" 2>/dev/null; then
	echo "! tip:    Claude Code still signs commits and PRs. To stop it, add to $settings:"
	echo '          "attribution": {"commit": "", "pr": ""}'
fi
echo "  hooks:  run $skills/shipshape/scripts/hooks.sh install <repo> in each repo"
