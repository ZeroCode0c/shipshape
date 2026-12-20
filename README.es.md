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
- **Se para antes del commit, no se limpia después del push.** Unos hooks de git quitan
  las firmas de coautoría de Claude de cada mensaje de commit, rechazan los commits con un
  término privado y los push que no pasan la auditoría. Reescribir un historial publicado
  nunca lo borra del todo, así que prevenir sale más barato que curar.
- **Una auditoría antes de publicar.** `audit.sh` revisa identidad, firmas de la IA,
  términos privados (archivos de texto, metadatos de imágenes y PDF, historial, metadatos
  de commits y tags), secretos (y `gitleaks` si está instalado), binarios, archivos que
  GitHub rechazaría, fotos con EXIF, rutas de tu home, IPs privadas, archivos locales de
  agentes de IA, restos de editor o del sistema, enlaces rotos en los README, secciones
  sin traducir y ramas de respaldo. No dice "listo" mientras algo esté mal.
- **Una comprobación después del push.** `remote.sh` lee lo que GitHub muestra de verdad:
  si el remoto es tu HEAD, a qué **cuenta** se atribuye cada commit, descripción, topics,
  licencia detectada, rama por defecto, ramas de respaldo subidas y el último CI.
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

### Opción A: como plugin de Claude Code

En Claude Code:

```
/plugin marketplace add ZeroCode0c/shipshape
/plugin install shipshape@shipshape
```

En Claude Code 2.1.275 o posterior basta un paso:
`/plugin install shipshape --marketplace ZeroCode0c/shipshape`. Incluye las dos skills
(`shipshape` y `testing`), y `/plugin update shipshape` las mantiene al día. Tu
configuración privada sigue en `~/.config/shipshape/`: la skill te pide el alias y los
términos privados la primera vez y la crea. El plugin guarda los scripts en la carpeta de
plugins de Claude Code, así que Claude los ejecuta por ti; si quieres tener a mano
`~/.claude/skills/shipshape/scripts/…` para los comandos de abajo, usa la opción C.

### Opción B: que la instale tu IA (Claude Code u otro agente)

Dile a tu agente: *"Instala la skill shipshape siguiendo la sección For AI agents de
https://github.com/ZeroCode0c/shipshape"*.

### Opción C: a mano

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
comprobar `audit.sh --help`. Si `install.sh` muestra el aviso de atribución, propón al
usuario añadir `"attribution": {"commit": "", "pr": ""}` a `~/.claude/settings.json`, sin
cambiarlo sin su sí.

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
`FORCE_COLOR=1` mantiene los colores cuando la salida no es una terminal. Los tags
anotados se revisan siempre y, si [gitleaks](https://github.com/gitleaks/gitleaks) está
instalado, se ejecuta como segundo detector de secretos.

Un aviso que ya revisaste y aceptas va en `.shipshape-allow`, en la raíz del repo, para
que deje de salir y los avisos reales se sigan viendo. Un elemento por línea, tal como lo
muestra el aviso (una ruta, `archivo:ip`) o un patrón de shell, con el motivo:

```
docs/screenshots.py:192.168.7.20   # IP inventada de la captura de demo
tests/*:192.168.50.*               # la red de los tests
```

La auditoría cuenta los elementos omitidos. Un FAIL no se puede omitir.

Funciona igual con herramientas de Linux y de macOS (GNU o BSD, bash 3.2+); el CI prueba
ambos.

Después del push, comprueba lo que muestra GitHub (solo lectura, necesita `gh`):

```bash
~/.claude/skills/shipshape/scripts/remote.sh [repo]      # --remote NOMBRE, por defecto origin
```

Detecta lo que la auditoría local no puede ver: commits atribuidos a otra cuenta (GitHub
se guía por el email del commit, no por el nombre), Claude en la lista de contribuidores,
falta de descripción o de topics, una licencia que GitHub no reconoce, ramas de respaldo
subidas y un CI en rojo.

Los hooks detectan los problemas antes de que lleguen al historial o a
GitHub:

```bash
~/.claude/skills/shipshape/scripts/hooks.sh install [repo]   # commit-msg + pre-push
~/.claude/skills/shipshape/scripts/hooks.sh status [repo]
~/.claude/skills/shipshape/scripts/hooks.sh uninstall [repo]
```

| Hook | Qué hace |
|---|---|
| `commit-msg` | Quita del mensaje `Co-Authored-By: Claude`, `noreply@anthropic.com`, "Generated with Claude Code" y los enlaces de sesión. Rechaza el commit si el mensaje o el autor contienen un término privado, o si Claude es el autor. |
| `pre-push` | Rechaza subir ramas `backup/…`, `old/…` y `wip/…`, y ejecuta `audit.sh --rev` sobre cada ref que se sube: cualquier FAIL bloquea el push. |

Nunca sustituye un hook que no sea suyo (salvo con `--force`); `--no-verify` salta los
hooks una vez. Para que Claude Code no añada su atribución desde el principio, añade
`"attribution": {"commit": "", "pr": ""}` a `~/.claude/settings.json` (`install.sh` te
avisa si falta).

| Variable | Uso |
|---|---|
| `SHIPSHAPE_CONFIG_DIR` | Dónde están `identity` y `private-terms` (por defecto `~/.config/shipshape`) |
| `SHIPSHAPE_ALIAS_NAME`, `SHIPSHAPE_ALIAS_EMAIL` | Sustituyen el archivo de identidad en una ejecución |
| `CLAUDE_SKILLS_DIR` | Dónde enlaza `install.sh` las skills (por defecto `~/.claude/skills`) |

## Qué contiene

| Skill | Se carga al | Contenido |
|---|---|---|
| [`shipshape`](skills/shipshape/SKILL.md) | publicar, preparar releases, README/CI/licencia, traducir, hacer commits | reglas y flujo de publicación, `audit.sh`, `hooks.sh`, `remote.sh` |
| [`testing`](skills/testing/SKILL.md) | escribir o revisar tests, arreglar bugs, código con estado, parsers | oráculos, propiedades, pruebas de estado, fuzzing, mutación; referencias de [Go](skills/testing/references/go.md) y [Python](skills/testing/references/python.md) |

Dentro de `shipshape`:

- [`skills/shipshape/SKILL.md`](skills/shipshape/SKILL.md): las reglas y el flujo de
  publicación.
- [`references/readme.md`](skills/shipshape/references/readme.md): plantillas de README,
  CHANGELOG, CI, SECURITY y CONTRIBUTING.
- [`references/i18n.md`](skills/shipshape/references/i18n.md): el sistema de traducciones.
- [`scripts/audit.sh`](skills/shipshape/scripts/audit.sh): la auditoría previa a publicar
  (bash + git, sin dependencias).
- [`scripts/hooks.sh`](skills/shipshape/scripts/hooks.sh): los hooks `commit-msg` y
  `pre-push`.
- [`scripts/remote.sh`](skills/shipshape/scripts/remote.sh): la comprobación, después del
  push, de lo que muestra GitHub.

## Idiomas

El README está en inglés y español, y las instrucciones de la skill están en español
(Claude lee ambos). `audit.sh` solo imprime en inglés: es una comprobación breve para
desarrollo, pensada para que la lea tanto el agente como las personas.

## Desarrollo

```bash
bash -n install.sh skills/*/scripts/*.sh tests/*.sh
shellcheck -S warning install.sh skills/*/scripts/*.sh tests/*.sh
tests/hooks-and-audit.sh
skills/shipshape/scripts/audit.sh .        # el repo debe pasar su propia auditoría
python3 docs/screenshots.py                # regenera docs/img/*.png
```

El CI ejecuta todo eso, además de comprobar que el `name` de cada skill coincide con su
carpeta, que los enlaces a `references/` de cada `SKILL.md` existen, que la auditoría
detecta una firma de coautoría de la IA, un tag firmado por la IA y un archivo local de
agente versionado, que los hooks quitan la firma y bloquean términos privados y ramas de
respaldo, que la auditoría señala metadatos de imágenes, EXIF, restos de editor, enlaces
rotos, secciones sin traducir y archivos de más de 100 MB, y que `install.sh` es idempotente. Cómo entran
reglas nuevas: [CONTRIBUTING.md](CONTRIBUTING.md).

## Licencia

[MIT](LICENSE)
