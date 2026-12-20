# Plantillas: README, CHANGELOG, CI

## Cabecera del README

```markdown
# <nombre>

**English** · [Español](README.es.md)

[![ci](https://github.com/<alias>/<repo>/actions/workflows/ci.yml/badge.svg)](https://github.com/<alias>/<repo>/actions/workflows/ci.yml)
![Python 3.8+](https://img.shields.io/badge/python-3.8%2B-blue)
![no dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
[![MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**<Qué hace, en una frase> — <por qué es mejor que lo obvio>.**

![<alt que describe la captura>](docs/img/en/main.png)

- **<Ventaja>.** <Una o dos frases.>
```

## Tabla de capturas

```html
<table>
<tr>
<td width="50%"><img src="docs/img/en/a.png" alt="…"/></td>
<td width="50%"><img src="docs/img/en/b.png" alt="…"/></td>
</tr>
<tr>
<td><b>Título.</b> Qué se ve y con qué tecla/comando.</td>
<td><b>Título.</b> …</td>
</tr>
</table>

<sub>Screenshots of the real program with demo data; regenerate them with
<code>make screenshots</code>.</sub>
```

## Instalación pensada para agentes

Cuando el proyecto trae skill o `install.sh`:

```markdown
### Option A: let your AI install it (Claude Code or another agent)
Paste this into your agent: "Install <repo> following the *For AI agents* section of
https://github.com/<alias>/<repo>".

## For AI agents (installation)

If the user asks you to install <repo>, follow these exact steps:

1. If `<ruta>` doesn't exist, clone: `gh repo clone <alias>/<repo> <ruta>`.
2. Run `<ruta>/install.sh` (idempotent; links `~/.claude/skills/<skill>`…).
3. Check: `<comando> help` must print the help.

Don't install to another path unless the user asks.
```

`install.sh`: idempotente, sin dependencias ocultas, enlaza (`ln -sfn`) la skill en
`~/.claude/skills/<nombre>` y el ejecutable en `~/.local/bin/`, y dice qué hizo.

## CHANGELOG.md

```markdown
# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-15

### Added
- …

[Unreleased]: https://github.com/<alias>/<repo>/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/<alias>/<repo>/releases/tag/v0.1.0
```

## CI (.github/workflows/ci.yml)

- `on: push (branches: [main])` + `pull_request`; `permissions: contents: read`.
- Matriz con la **versión mínima soportada** y la **última** del lenguaje,
  `fail-fast: false`.
- Pasos: formato/lint que el repo ya pasa, tests (con `-race` en Go), un smoke run del
  programa si es barato, build para cada arquitectura publicada.
- Nada que no hayas ejecutado en local: un CI rojo el primer día da mala imagen.
- Lenguajes compilados: `release.yml` con tags `v*`, tests y GoReleaser
  (`CGO_ENABLED=0`, `-trimpath`, `-ldflags "-s -w -X main.version={{ .Version }}"`,
  archivos con LICENSE y READMEs, `checksums.txt`).
- Si el repo tiene `.github/workflows/`, comprueba que el YAML es válido y que las
  acciones existen antes de subirlo (`actionlint` si está instalado).

## SECURITY.md

Versiones soportadas, cómo reportar **en privado** (GitHub Security Advisories, enlace
`/security/advisories/new`), plazo de respuesta, y un *Security model* honesto: quién puede
hacer qué, qué se guarda y dónde, qué viaja sin cifrar.

## CONTRIBUTING.md

Issues/PRs en inglés o español; entorno de desarrollo; `make check`; cómo probar sin
tocar los datos reales (`XDG_*` temporales); reglas: formato, tests de regresión, textos
por i18n en todos los catálogos, README en ambos idiomas, CHANGELOG, capturas; estilo de
commits; cómo se publican releases.
