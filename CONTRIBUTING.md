# Contributing

Issues and pull requests are welcome in English or Spanish.

## Development

```bash
bash -n install.sh skills/*/scripts/*.sh tests/*.sh
shellcheck -S warning install.sh skills/*/scripts/*.sh tests/*.sh
tests/hooks-and-audit.sh
skills/shipshape/scripts/audit.sh .
```

Test `install.sh` against throwaway directories, never your real ones:

```bash
CLAUDE_SKILLS_DIR=$(mktemp -d) XDG_CONFIG_HOME=$(mktemp -d) ./install.sh
```

## How a rule gets in

The skills grow out of real mistakes, not out of generic best-practice lists. Every
change follows the same five steps, and each step ends with a check:

| Step | What happens | Check before moving on |
|---|---|---|
| 1. Capture | Write down the mistake as it happened: what failed, how it showed up, what it cost. | It's written down. |
| 2. Classify | Decide which skill it belongs to (or whether it needs a new one), and whether it should be a **rule** or an **automatic check**. | Prefer the check: a script that fails catches the mistake every time, while a rule only works if someone remembers it. |
| 3. Filter | Keep it only if at least one is true: the agent wouldn't do it by default; it's a decision of the author, not a universal truth; it comes from a real mistake; a script can check it. | If none is true, drop it. It would only add text. |
| 4. Write | The rule goes in `SKILL.md` (short) or `references/` (details, loaded on demand). The check goes in `scripts/` or CI. | The check is tested in CI: it fails on a bad case and passes on a good one. |
| 5. Ship | `CHANGELOG.md` under `[Unreleased]`, both READMEs if anything visible changed, `audit.sh .` clean. | CI is green. |

Captures (step 1) usually name real repos, paths or hosts, so they **never** go in this
repo. Keep them in `~/.config/shipshape/mistakes/` (private, outside every repo). Only the
generalized rule or check from step 4 gets published.

Optionally, check that a rule changes the agent's behavior by running the same task with
and without the skill (for example with Claude Code's `skill-creator` evals). Rules that
don't change anything are noise.

## Adding a skill

- `skills/<name>/SKILL.md` with `name: <name>` (must match the folder) and a `description`
  that says **when** it should load, specific enough not to load for everything.
- Instructions in Spanish, like the existing skills. Details go in `references/`, and
  scripts go in `scripts/` with `shellcheck` clean.
- Add it to the *What's inside* table in both READMEs.

## Commits

English, imperative, Conventional Commits (`feat:`, `fix:`, `docs:`, `ci:`). No AI
co-author trailers.
