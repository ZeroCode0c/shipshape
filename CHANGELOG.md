# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.2.0] - 2026-12-19

### Added

- Install as a Claude Code plugin: `/plugin marketplace add ZeroCode0c/shipshape` and
  `/plugin install shipshape@shipshape` (`.claude-plugin/plugin.json` and
  `marketplace.json`). `install.sh` keeps working.
- `.shipshape-allow`: reviewed warning items (a path, `file:ip` or a shell glob, with a
  comment) are skipped and counted, so the real warnings stay visible. FAILs can't be
  allowed.
- macOS support: the scripts run with BSD tools and the system bash 3.2, and CI runs the
  tests on Ubuntu and macOS. The audit also catches Mach-O and PE binaries, not only ELF.
- `tests/remote.sh`: `remote.sh` against a fake `gh`, 19 cases, run by CI.

- `hooks.sh install|uninstall|status [repo]`: git hooks that stop problems before they
  reach the history or the remote, since a rewritten public history is never fully gone.
  `commit-msg` strips Claude co-author trailers, `noreply@anthropic.com`, "Generated with
  Claude Code" and session links, and refuses commits whose message or author holds a
  private term or whose author is Claude. `pre-push` refuses `backup/`, `old/` and `wip/`
  branches and runs the audit on every ref being pushed. Foreign hooks are never replaced
  without `--force`.
- `audit.sh --rev REV` audits the history of one revision.
- The audit checks annotated tags (tagger and message) for Claude attribution and private
  terms, fails on tracked local agent files (`.claude/settings.local.json`,
  `CLAUDE.local.md`), warns on tracked agent folders (`.claude/`, `.cursor/`, `.codex/`…),
  detects Claude Code session links in commit messages, and runs `gitleaks` as a second
  secret scanner when it is installed.
- `remote.sh [repo]`: read-only post-push check of what GitHub shows — remote branch
  equals HEAD, which account each commit is credited to (GitHub goes by the email),
  Claude as a contributor, description (set, ≤ 350 characters), topics, detected license,
  default branch, pushed backup branches, fork status and the last CI run.
- The audit also looks for private terms inside binary files (image EXIF/XMP, PDF and
  office metadata), fails on files over 100 MB (GitHub rejects them, history included),
  and warns on photos with EXIF, tracked archives, editor/OS/build leftovers
  (`.DS_Store`, `.idea/`, `.vscode/settings.json`, `node_modules/`…), broken relative
  links in README/CONTRIBUTING and a translated README with fewer sections.
- Rules: `.gitattributes` in the standard layout, image metadata reviewed with the
  image, releases/tags only when asked and with audited assets and checksums,
  third-party code keeps its license, and the `GITHUB_TOKEN`-hides-`gh`-login pitfall.
- `install.sh` points out when Claude Code is still set to add its attribution
  (`"attribution": {"commit": "", "pr": ""}` in `~/.claude/settings.json`).
- `tests/hooks-and-audit.sh`, run by CI.

- `testing` skill: write tests that hunt for bugs instead of confirming what was
  expected — pick an oracle first (round trip, idempotence, invariants, reference
  implementation, metamorphic relations), stateful model tests, fuzzing, counterexamples
  kept as regression tests, deterministic CI, periodic mutation testing. Go
  (`go test -fuzz`, rapid, gremlins) and Python (Hypothesis, CrossHair, mutmut) references.
- `CONTRIBUTING.md`, with the workflow for turning a real mistake into a rule or a check.

### Changed

- `audit.sh` and `hooks.sh` share their config and patterns through `scripts/lib.sh`.
- SKILL.md refers to its scripts by the skill's own folder, so it works from the plugin
  cache too; installed hooks find the skill again after a plugin update.
- CI is split into a lint job and a test job on Ubuntu and macOS.

### Fixed

- `remote.sh`: a non-GitHub remote with a slash was taken for a GitHub slug, a branch
  missing on GitHub printed the 404 body as its SHA, and no CI runs read "running on
  null".

- The repo is now a collection of skills. `install.sh` links every skill under `skills/`,
  or only the ones named as arguments (`install.sh testing`), and rejects unknown names.
- CI checks every skill: shell scripts, `name` matching the folder, and `references/`
  links in each `SKILL.md`.

## [0.1.0] - 2026-12-15

### Added

- `shipshape` skill for Claude Code: conventions to prepare and publish GitHub repos —
  author privacy by default, Claude never credited as a contributor, README in English
  and Spanish, JSON i18n catalogs, per-language screenshots, CI, MIT, changelog, releases.
- `audit.sh`: pre-publish check for identity, AI co-author trailers, private terms,
  secrets, binaries, big files, home paths, private IPs, standard files and backup
  branches. The author's identity and private terms live outside any repo.
- `install.sh`: links the skill into `~/.claude/skills` and creates the private config.

[Unreleased]: https://github.com/ZeroCode0c/shipshape/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/ZeroCode0c/shipshape/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/ZeroCode0c/shipshape/releases/tag/v0.1.0
