# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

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
