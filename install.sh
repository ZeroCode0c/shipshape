#!/usr/bin/env bash
# Links the shipshape skill into Claude Code (~/.claude/skills/shipshape) and
# creates the private config directory. Idempotent; installs nothing else.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
config="${XDG_CONFIG_HOME:-$HOME/.config}/shipshape"

mkdir -p "$skills"
ln -sfn "$here/skills/shipshape" "$skills/shipshape"
echo "✓ skill:  $skills/shipshape -> $here/skills/shipshape"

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

"$here/skills/shipshape/scripts/audit.sh" --help >/dev/null && echo "✓ audit:  $skills/shipshape/scripts/audit.sh"
