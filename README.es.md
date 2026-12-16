# shipshape

[English](README.md) · **Español**

[![ci](https://github.com/ZeroCode0c/shipshape/actions/workflows/ci.yml/badge.svg)](https://github.com/ZeroCode0c/shipshape/actions/workflows/ci.yml)
![Claude Code skill](https://img.shields.io/badge/Claude%20Code-skill-blueviolet)
![no dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)
[![MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**Una skill de Claude Code que deja un repo listo para hacerse público siempre de la misma
manera — sin revelar quién eres y sin que la IA firme tu trabajo.**

![audit.sh detectando una firma de coautoría de la IA, un nombre real en LICENSE y una IP privada antes de publicar](docs/img/audit-fail.png)

- **Tu privacidad, por defecto.** Tu nombre real y tus datos personales nunca se publican
  salvo que lo pidas. Commits, LICENSE y documentación llevan tu alias público. Tu
  identidad y los términos a proteger viven en un archivo privado fuera de cualquier repo,
  nunca en este.
- **La IA es una herramienta, no una coautora.** Nada de `Co-Authored-By: Claude`, ni
  líneas "Generated with", ni la IA como autora o committer. Estas reglas mandan sobre las
  costumbres de atribución del propio agente.
- **Una sola lista para todos los repos.** README en inglés + español con selector de
  idioma, badges, capturas, MIT, Keep a Changelog, CI, releases, CONTRIBUTING, SECURITY,
  plantillas de issues, `.editorconfig`, un `Makefile`.
- **Multilingüe desde el primer día.** Catálogos de mensajes JSON, pregunta del idioma en
  el primer arranque, un comando `lang` y un test que mantiene completos los catálogos.
- **Una auditoría antes de publicar.** `audit.sh` revisa identidad, firmas de la IA,
  términos privados (archivos, historial y metadatos de commits), secretos, binarios,
  archivos grandes, rutas de tu home, IPs privadas, archivos estándar y ramas de respaldo.
  No dice "listo" mientras algo esté mal.
- **Tests que buscan errores.** La skill complementaria `testing` escribe propiedades,
  pruebas de estado con modelo y objetivos de fuzzing en lugar de solo los ejemplos que ya
  se te ocurrieron, guarda cada contraejemplo como test de regresión y mantiene el CI
  determinista (Go y Python).

## Cómo se ve

<table>
<tr>
<td width="50%"><img src="docs/img/audit-fail.png" alt="Auditoría con dos problemas bloqueantes"/></td>
<td width="50%"><img src="docs/img/audit-ok.png" alt="Auditoría de un repo limpio: listo para publicar"/></td>
</tr>
<tr>
<td><b>No está listo.</b> Una firma de coautoría de la IA y un nombre real bloquean; las IPs
privadas, un LICENSE sin el alias y las ramas de respaldo son avisos.</td>
<td><b>Listo.</b> Un repo limpio, firmado con el alias.</td>
</tr>
</table>

<sub>Capturas del <code>audit.sh</code> real sobre repos de demostración inventados; se
regeneran con <code>python3 docs/screenshots.py</code> (necesita Chromium).</sub>

## Inicio rápido

### Opción A: que la instale tu IA (Claude Code u otro agente)

Dile a tu agente: *"Instala la skill shipshape siguiendo la sección For AI agents de
https://github.com/ZeroCode0c/shipshape"*.

### Opción B: a mano

```bash
git clone https://github.com/ZeroCode0c/shipshape ~/WS/concepts/shipshape
~/WS/concepts/shipshape/install.sh
```

Después rellena tus archivos privados (o deja que la skill te lo pregunte la primera vez):

```
~/.config/shipshape/identity        name=<tu alias público>
                                    email=<email público, p. ej. el noreply de GitHub>
~/.config/shipshape/private-terms   un término por línea que nunca debe publicarse
```

Tu dirección noreply de GitHub: `gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"'`.

## Para agentes de IA (instalación)

Las instrucciones exactas para agentes están en la sección
[For AI agents](README.md#for-ai-agents-installation) del README en inglés: clonar en
`~/WS/concepts/shipshape`, ejecutar `install.sh` (idempotente: enlaza
en `~/.claude/skills/` todas las skills de `skills/`, o solo las indicadas, p. ej.
`install.sh testing`, y crea `~/.config/shipshape/` con archivos privados vacíos, modo 600), pedir al usuario su alias, su email público y los términos a proteger, y
comprobar `audit.sh --help`.

## Uso

Una vez instalada, Claude Code carga la skill cuando pides publicar un repo, hacerlo
público, preparar una release, añadir README/CI/licencia, traducir un proyecto o hacer
commits en tus repos. También puedes invocarla directamente con `/shipshape`. La skill
`testing` se carga cuando escribes o revisas tests, arreglas un bug o trabajas en código
con estado, parsers o validadores (`/testing`).

La auditoría funciona también sola:

```bash
~/.claude/skills/shipshape/scripts/audit.sh [repo]       # rama actual
~/.claude/skills/shipshape/scripts/audit.sh [repo] --all # todas las ramas locales
```

Código de salida `0` = listo, `1` = problemas bloqueantes, `2` = error de uso.
`FORCE_COLOR=1` mantiene los colores cuando la salida no es una terminal.

| Variable | Uso |
|---|---|
| `SHIPSHAPE_CONFIG_DIR` | Dónde están `identity` y `private-terms` (por defecto `~/.config/shipshape`) |
| `SHIPSHAPE_ALIAS_NAME`, `SHIPSHAPE_ALIAS_EMAIL` | Sustituyen el archivo de identidad en una ejecución |
| `CLAUDE_SKILLS_DIR` | Dónde enlaza `install.sh` las skills (por defecto `~/.claude/skills`) |

## Qué contiene

| Skill | Se carga al | Contenido |
|---|---|---|
| [`shipshape`](skills/shipshape/SKILL.md) | publicar, preparar releases, README/CI/licencia, traducir, hacer commits | reglas y flujo de publicación, `audit.sh` |
| [`testing`](skills/testing/SKILL.md) | escribir o revisar tests, arreglar bugs, código con estado, parsers | oráculos, propiedades, pruebas de estado, fuzzing, mutación; referencias de [Go](skills/testing/references/go.md) y [Python](skills/testing/references/python.md) |

Dentro de `shipshape`:

- [`skills/shipshape/SKILL.md`](skills/shipshape/SKILL.md): las reglas y el flujo de
  publicación.
- [`references/readme.md`](skills/shipshape/references/readme.md): plantillas de README,
  CHANGELOG, CI, SECURITY y CONTRIBUTING.
- [`references/i18n.md`](skills/shipshape/references/i18n.md): el sistema de traducciones.
- [`scripts/audit.sh`](skills/shipshape/scripts/audit.sh): la auditoría previa a publicar
  (bash + git, sin dependencias).

## Idiomas

El README está en inglés y español, y las instrucciones de la skill están en español
(Claude lee ambos). `audit.sh` solo imprime en inglés: es una comprobación breve para
desarrollo, pensada para que la lea tanto el agente como las personas.

## Desarrollo

```bash
bash -n install.sh skills/*/scripts/*.sh
shellcheck -S warning install.sh skills/*/scripts/*.sh
skills/shipshape/scripts/audit.sh .        # el repo debe pasar su propia auditoría
python3 docs/screenshots.py                # regenera docs/img/*.png
```

El CI ejecuta todo eso, además de comprobar que el `name` de cada skill coincide con su
carpeta, que los enlaces a `references/` de cada `SKILL.md` existen, que la auditoría
detecta una firma de coautoría de la IA y que `install.sh` es idempotente. Cómo entran
reglas nuevas: [CONTRIBUTING.md](CONTRIBUTING.md).

## Licencia

[MIT](LICENSE)
