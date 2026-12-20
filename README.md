# shipshape

**English** · [Español](README.es.md)

[![ci](https://github.com/ZeroCode0c/shipshape/actions/workflows/ci.yml/badge.svg)](https://github.com/ZeroCode0c/shipshape/actions/workflows/ci.yml)
![Claude Code skill](https://img.shields.io/badge/Claude%20Code-skill-blueviolet)
![no dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
[![MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**A Claude Code skill that gets a repo ready to go public the same way every time —
without leaking who you are, and without the AI signing your work.**

![audit.sh catching an AI co-author trailer, a real name in LICENSE and a private IP before publishing](docs/img/audit-fail.png)

- **Your privacy by default.** Your real name and personal data never get published unless
  you ask for it. Commits, LICENSE and docs carry your public alias. Your identity and the
  terms to protect live in a private file outside every repo, never in this one.
- **The AI is a tool, not a co-author.** No `Co-Authored-By: Claude`, no "Generated with"
  lines, no AI author or committer. These rules override the agent's own attribution
  defaults.
- **One checklist for every repo.** README in English + Spanish with a language switcher,
  badges, screenshots, MIT, Keep a Changelog, CI, releases, CONTRIBUTING, SECURITY,
  issue templates, `.editorconfig`, a `Makefile`.
- **Multilingual from day one.** JSON message catalogs, a first-run language question, a
  `lang` command, and a test that keeps every catalog complete.
- **Stopped before the commit, not cleaned up after the push.** Git hooks strip Claude's
  co-author trailers from every commit message, refuse commits that carry a private term
  and refuse pushes that fail the audit. Rewriting a published history never fully erases
  it, so this is cheaper than the cure.
- **A pre-publish audit.** `audit.sh` checks identity, AI trailers, private terms (text
  files, image/PDF metadata, history, commit metadata and tags), secrets (plus `gitleaks`
  when installed), binaries, files GitHub would reject, photos with EXIF, home paths,
  private IPs, local AI agent files, editor/OS leftovers, broken README links, untranslated
  sections and backup branches. It refuses to say "ready" while anything is wrong.
- **A post-push check.** `remote.sh` reads what GitHub actually shows: whether the remote
  is your HEAD, which **account** each commit is credited to, description, topics,
  detected license, default branch, leaked backup branches and the last CI run.
- **Tests that hunt for bugs.** The companion `testing` skill writes properties, stateful
  model tests and fuzz targets instead of only the examples you already thought of, keeps
  every counterexample as a regression test and keeps CI deterministic (Go and Python).

## What it looks like

<table>
<tr>
<td width="50%"><img src="docs/img/audit-fail.png" alt="Audit with two blocking problems"/></td>
<td width="50%"><img src="docs/img/audit-ok.png" alt="Audit of a clean repo: ready to publish"/></td>
</tr>
<tr>
<td><b>Not ready.</b> An AI co-author trailer and a real name are blocking; private IPs,
a non-alias LICENSE and backup branches are warnings.</td>
<td><b>Ready.</b> A clean repo, signed with the alias.</td>
</tr>
</table>

<sub>Screenshots of the real <code>audit.sh</code> on made-up demo repos; regenerate them
with <code>python3 docs/screenshots.py</code> (needs Chromium).</sub>

## Quick start

### Option A: as a Claude Code plugin

In Claude Code:

```
/plugin marketplace add ZeroCode0c/shipshape
/plugin install shipshape@shipshape
```

On Claude Code 2.1.275 or later it's one step:
`/plugin install shipshape --marketplace ZeroCode0c/shipshape`. Both skills
(`shipshape` and `testing`) come with it, and `/plugin update shipshape` keeps them
current. Your private config still lives in `~/.config/shipshape/`: the skill asks for
your alias and private terms the first time and creates it. The plugin keeps the scripts
in Claude Code's plugin folder, so Claude runs them for you; if you want
`~/.claude/skills/shipshape/scripts/…` at hand for the commands below, use option C.

### Option B: let your AI install it (Claude Code or another agent)

Tell your agent: *"Install the shipshape skill following the For AI agents section of
https://github.com/ZeroCode0c/shipshape"*.

### Option C: by hand

```bash
git clone https://github.com/ZeroCode0c/shipshape ~/WS/concepts/shipshape
~/WS/concepts/shipshape/install.sh
```

Then fill in your private files (or let the skill ask you the first time):

```
~/.config/shipshape/identity        name=<your public alias>
                                    email=<public email, e.g. your GitHub noreply>
~/.config/shipshape/private-terms   one term per line that must never be published
```

Your GitHub noreply address: `gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"'`.

## For AI agents (installation)

If the user asks you to install shipshape, follow these exact steps:

1. If `~/WS/concepts/shipshape/install.sh` doesn't exist, clone:
   `gh repo clone ZeroCode0c/shipshape ~/WS/concepts/shipshape`.
2. Run `~/WS/concepts/shipshape/install.sh`. It's idempotent: it links every skill in
   `skills/` into `~/.claude/skills/` (or only the ones named, e.g. `install.sh testing`)
   and creates `~/.config/shipshape/` with empty private files (mode 600). It installs
   nothing else.
3. Ask the user for their public alias, public email and the terms to protect, and write
   them into those files. Never copy them anywhere else.
4. Check: `~/.claude/skills/shipshape/scripts/audit.sh --help` prints the help.
5. If `install.sh` printed the attribution tip, offer the user to add
   `"attribution": {"commit": "", "pr": ""}` to `~/.claude/settings.json`. Don't change
   it without their yes.

Don't install to another path unless the user asks.

## Usage

Once installed, Claude Code loads the skill whenever you ask to publish a repo, make it
public, prepare a release, add a README/CI/license, translate a project, or commit in your
repos. You can also invoke it directly with `/shipshape`. The `testing` skill loads when
you write or review tests, fix a bug, or work on stateful code, parsers or validators
(`/testing`).

The audit also works on its own:

```bash
~/.claude/skills/shipshape/scripts/audit.sh [repo]       # current branch
~/.claude/skills/shipshape/scripts/audit.sh [repo] --all # every local branch
```

Exit code `0` = ready, `1` = blocking problems, `2` = usage error. `FORCE_COLOR=1` keeps
colors when the output isn't a terminal. Annotated tags are always checked, and if
[gitleaks](https://github.com/gitleaks/gitleaks) is installed it runs as a second secret
scanner.

A warning you've checked and accept goes in `.shipshape-allow` at the repo root, so it
stops showing up and the real ones stay visible. One item per line, as the warning prints
it (a path, `file:ip`) or a shell glob, with the reason:

```
docs/screenshots.py:192.168.7.20   # made-up IP in the demo screenshot
tests/*:192.168.50.*               # the test network
```

The audit counts the skipped items. A FAIL can't be allowed.

It runs with Linux and macOS tools alike (GNU or BSD, bash 3.2+); CI tests both.

After pushing, check what GitHub shows (read-only, needs `gh`):

```bash
~/.claude/skills/shipshape/scripts/remote.sh [repo]      # --remote NAME, default origin
```

It catches what the local audit can't: commits credited to another account (GitHub goes
by the commit email, not the name), Claude listed as a contributor, a missing description
or topics, a license GitHub doesn't detect, backup branches that got pushed and a red CI.

The hooks catch the problems before they reach the history or GitHub:

```bash
~/.claude/skills/shipshape/scripts/hooks.sh install [repo]   # commit-msg + pre-push
~/.claude/skills/shipshape/scripts/hooks.sh status [repo]
~/.claude/skills/shipshape/scripts/hooks.sh uninstall [repo]
```

| Hook | What it does |
|---|---|
| `commit-msg` | Removes `Co-Authored-By: Claude`, `noreply@anthropic.com`, "Generated with Claude Code" and session links from the message. Refuses the commit if the message or the author holds a private term, or if Claude is the author. |
| `pre-push` | Refuses to push `backup/…`, `old/…` and `wip/…` branches, and runs `audit.sh --rev` on every ref being pushed: any FAIL blocks the push. |

It never replaces a hook that isn't its own (unless `--force`); `--no-verify` skips the
hooks once. To stop Claude Code from adding its attribution in the first place, add
`"attribution": {"commit": "", "pr": ""}` to `~/.claude/settings.json` (`install.sh` tells
you when it's missing).

| Variable | Use |
|---|---|
| `SHIPSHAPE_CONFIG_DIR` | Where `identity` and `private-terms` live (default `~/.config/shipshape`) |
| `SHIPSHAPE_ALIAS_NAME`, `SHIPSHAPE_ALIAS_EMAIL` | Override the identity file for one run |
| `CLAUDE_SKILLS_DIR` | Where `install.sh` links the skills (default `~/.claude/skills`) |

## What's inside

| Skill | Loads when | Contents |
|---|---|---|
| [`shipshape`](skills/shipshape/SKILL.md) | publishing, releases, README/CI/license, translating, committing | publishing rules and workflow, `audit.sh`, `hooks.sh`, `remote.sh` |
| [`testing`](skills/testing/SKILL.md) | writing or reviewing tests, fixing bugs, stateful code, parsers | test oracles, properties, stateful tests, fuzzing, mutation; [Go](skills/testing/references/go.md) and [Python](skills/testing/references/python.md) references |

Inside `shipshape`:

- [`skills/shipshape/SKILL.md`](skills/shipshape/SKILL.md): the rules and the publishing
  workflow.
- [`references/readme.md`](skills/shipshape/references/readme.md): README, CHANGELOG, CI,
  SECURITY and CONTRIBUTING templates.
- [`references/i18n.md`](skills/shipshape/references/i18n.md): the translation system.
- [`scripts/audit.sh`](skills/shipshape/scripts/audit.sh): the pre-publish audit (bash +
  git, no dependencies).
- [`scripts/hooks.sh`](skills/shipshape/scripts/hooks.sh): the `commit-msg` and
  `pre-push` hooks.
- [`scripts/remote.sh`](skills/shipshape/scripts/remote.sh): the post-push check of
  what GitHub shows.

## Languages

The README comes in English and Spanish, and the skill's own instructions are in Spanish
(Claude reads both). `audit.sh` prints English only: it's a short developer check meant to
be read by the agent as much as by people.

## Development

```bash
bash -n install.sh skills/*/scripts/*.sh tests/*.sh
shellcheck -S warning install.sh skills/*/scripts/*.sh tests/*.sh
tests/hooks-and-audit.sh
skills/shipshape/scripts/audit.sh .        # the repo must pass its own audit
python3 docs/screenshots.py                # regenerate docs/img/*.png
```

CI runs all of that, plus checks that every skill's `name` matches its folder, that the
`references/` links in each `SKILL.md` resolve, that the audit catches an AI co-author
trailer, an AI-signed tag and a tracked local agent file, that the hooks strip the trailer
and block private terms and backup branches, that the audit flags image metadata, EXIF,
editor leftovers, broken README links, missing translated sections and files over 100 MB, and that `install.sh` is idempotent. How new rules get in:
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
