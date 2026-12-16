# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- `testing` skill: write tests that hunt for bugs instead of confirming what was
  expected — pick an oracle first (round trip, idempotence, invariants, reference
  implementation, metamorphic relations), stateful model tests, fuzzing, counterexamples
  kept as regression tests, deterministic CI, periodic mutation testing. Go
  (`go test -fuzz`, rapid, gremlins) and Python (Hypothesis, CrossHair, mutmut) references.
- `CONTRIBUTING.md`, with the workflow for turning a real mistake into a rule or a check.

### Changed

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

[Unreleased]: https://github.com/ZeroCode0c/shipshape/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/ZeroCode0c/shipshape/releases/tag/v0.1.0
