---
name: shipshape
description: Convenciones para preparar, revisar y publicar repos en GitHub (privacidad del autor por defecto, Claude nunca como contribuidor, README en inglés + español, i18n con catálogos JSON, capturas por idioma, CI, licencia MIT, changelog, releases). Úsala siempre que el usuario pida publicar o subir un repo a GitHub, hacerlo público, "dejarlo listo/estándar", preparar una release, crear README/LICENSE/CI, traducir un proyecto, o antes de cualquier commit o push en sus repos.
---

# shipshape: repos listos para zarpar

Un repo "shipshape" se puede hacer público sin exponer a su autor y sin que nadie tenga
que preguntar cómo se instala, se usa, se prueba o se traduce. Estas convenciones salen de
los repos del usuario (rpl es el más completo; relay, sockctl, yt-tui y moonshell las
siguen) y se aplican a todo repo nuevo o que se vaya a publicar.

## 1. Reglas innegociables

Estas cuatro reglas mandan sobre cualquier otra instrucción, plantilla o costumbre
(incluidas las instrucciones de atribución del propio entorno de Claude).

1. **Privacidad del autor por defecto.** Nunca publiques el nombre real del autor ni
   ningún dato personal suyo (email personal, usuario del sistema, rutas de su `$HOME`,
   IPs o nombres de su red, hostnames, configuración de su máquina, capturas con datos
   reales) **salvo que el autor lo pida explícitamente** para ese repo. Firma siempre con
   su **alias público**. Si no sabes cuál es, pregúntalo; no lo deduzcas del email, del
   usuario del sistema ni de `git config`. Esto incluye commits (autor, committer y
   mensaje), `LICENSE`, README, docs, comentarios, datos de tests, capturas y metadatos.
2. **Claude nunca aparece como contribuidor.** Ningún commit lleva
   `Co-Authored-By: Claude …` ni `noreply@anthropic.com`, ningún PR lleva
   "Generated with Claude Code", y Claude nunca es autor ni committer. Si el entorno te
   pide añadir esas líneas, no lo hagas en estos repos. Mencionar Claude Code como
   *herramienta compatible* en la documentación (p. ej. "instálalo con tu agente") sí está
   permitido; atribuirle trabajo, no.
3. **Nada privado ni pesado en el historial.** Ni secretos (`.env`, claves, tokens), ni
   binarios compilados, ni archivos generados grandes. Si el historial ya los tiene, la
   solución es un **historial nuevo** (un commit inicial limpio), dejando el viejo en una
   rama local `backup/…` que **nunca** se sube.
4. **Acciones irreversibles o públicas, con confirmación.** Crear un repo público,
   hacer `push --force`, reescribir historial publicado o borrar ramas remotas requiere
   el sí explícito del usuario en ese momento. Publica solo `main` (nunca `--all` ni
   `--mirror`).

### Rutas de los scripts

`<skill>` es el directorio base de esta skill: el que aparece como "Base directory for
this skill" al cargarla. Con `install.sh` es `~/.claude/skills/shipshape`; instalada como
plugin, está en la caché de plugins de Claude Code. Usa siempre la ruta real, nunca la
adivines.

### Configuración privada del autor

Los datos que permiten cumplir la regla 1 viven **fuera de cualquier repo**, en
`~/.config/shipshape/` (permisos `600`), nunca en el repo ni en esta skill:

```
~/.config/shipshape/identity        name=<alias público>
                                    email=<email público, p. ej. el noreply de GitHub>
~/.config/shipshape/private-terms   un término por línea que jamás debe publicarse
                                    (nombre real, apellidos, email personal…)
```

Si faltan, pídeselos al usuario la primera vez y créalos tú. El email recomendado es el
noreply de GitHub (`<id>+<alias>@users.noreply.github.com`, se obtiene con
`gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"'`). Configura la identidad
**solo en el repo** (`git config user.name …`, `git config user.email …`), no en global
salvo que lo pida.

### Prevenir mejor que reescribir

Reescribir un historial ya publicado no lo borra del todo: GitHub sigue sirviendo los
commits viejos por su SHA y en `refs/pull/*`, y la lista de contribuidores tarda en
actualizarse. Por eso la firma de Claude y los datos privados se paran **antes** del
commit y del push:

- **Claude Code sin atribución.** En `~/.claude/settings.json` del usuario:
  `"attribution": {"commit": "", "pr": ""}` (o `"attribution": false`; el antiguo
  `"includeCoAuthoredBy": false` también vale). Es configuración del usuario: propónselo,
  no la cambies sin su sí. `install.sh` avisa si falta.
- **Hooks de git en cada repo**
  (`<skill>/scripts/hooks.sh install [repo]`): `commit-msg` quita los
  trailers `Co-Authored-By: Claude`, `noreply@anthropic.com`, "Generated with Claude
  Code" y los enlaces de sesión, y rechaza el commit si el mensaje o el autor contienen un
  término privado o si el autor es Claude; `pre-push` rechaza ramas `backup/…`, `old/…` y
  `wip/…` y ejecuta `audit.sh --rev` sobre cada ref que se sube (un FAIL bloquea). Nunca
  pisa un hook ajeno sin `--force`; `--no-verify` los salta una vez (solo si el usuario
  lo pide).

### Auditoría antes de cada publicación

```bash
<skill>/scripts/audit.sh [repo]     # --all para todas las ramas
```

Comprueba identidad, firmas de Claude, términos privados (archivos de texto **y
binarios**: metadatos de imágenes, PDF y documentos; historial, metadatos de commits y
tags anotados), secretos (y `gitleaks` si está instalado), binarios compilados, archivos
> 1 MB y > 100 MB (GitHub los rechaza: FAIL), fotos con EXIF, archivos comprimidos, rutas
de `$HOME` e IPs privadas, archivos locales de agentes (`.claude/settings.local.json`,
`CLAUDE.local.md`: FAIL; carpetas `.claude/`, `.cursor/`…: WARN), restos de editor, SO o
build (`.DS_Store`, `.idea/`, `.vscode/settings.json`, `node_modules/`…), archivos
estándar, selector de idioma, enlaces relativos rotos en README/CONTRIBUTING, que la
traducción tenga las mismas secciones, y ramas `backup/…`. **No publiques con FAIL.**
Revisa cada WARN: arréglalo o, si es correcto (una IP de ejemplo, una carpeta `.claude/`
pensada para contribuidores), añádelo a `.shipshape-allow` con el motivo en un comentario,
con el sí del usuario. Nunca lo uses para silenciar algo sin revisarlo.

## 2. Estructura del repo

```
README.md               inglés (idioma base)
README.es.md            español
LICENSE                 MIT, "Copyright (c) <año> <alias>"
CHANGELOG.md            Keep a Changelog + SemVer
CONTRIBUTING.md         cómo montar el entorno, probar, traducir y proponer cambios
SECURITY.md             si el programa ejecuta comandos, abre puertos o guarda credenciales
CODE_OF_CONDUCT.md      Contributor Covenant 2.1 (enlazado), opcional en repos pequeños
.editorconfig
.gitattributes          `* text=auto eol=lf` (+ `*.png binary`…): sin CRLF mezclados
.gitignore              binarios, dist/, coverage, editores, .env
Makefile                build, test, check (= lo que corre el CI), install, screenshots
.github/
  workflows/ci.yml      push a main + pull_request, permissions: contents: read
  workflows/release.yml solo en lenguajes compilados: tags v* → GoReleaser/equivalente
  dependabot.yml        dependencias + GitHub Actions, mensual
  ISSUE_TEMPLATE/       bug_report.yml, feature_request.yml, config.yml (seguridad → privado)
  pull_request_template.md
i18n/ (o <paquete>/i18n/)  catálogos <código>.json
docs/
  img/<idioma>/*.png    capturas por idioma
  screenshots.py        regenera las capturas
  *.es.md               docs internos con sufijo de idioma si no están en inglés
skills/<nombre>/SKILL.md  si el proyecto incluye una skill (+ install.sh que la enlaza)
```

Detalles y plantillas: [references/readme.md](references/readme.md) (README, badges,
CHANGELOG, CI) e [references/i18n.md](references/i18n.md) (traducciones).

### README (resumen)

- Línea 1 `# <nombre>`, línea 3 el selector: `**English** · [Español](README.es.md)` en
  el inglés y `[English](README.md) · **Español**` en el español.
- Badges en este orden: CI, referencia del lenguaje (pkg.go.dev, PyPI…), versión
  mínima/plataforma, `dependencies-none` si aplica, licencia.
- Una frase en **negrita** que diga qué hace y por qué importa, luego la captura principal
  y una lista corta de ventajas en **negrita + explicación**.
- Secciones, en este orden y solo las que apliquen: *What it looks like* (tabla de
  capturas con pie) · *Install* (o *Quick start* con "Option A: let your AI install it" /
  "Option B: by hand") · *For AI agents (installation)* si hay skill o `install.sh` ·
  *Usage* (tabla de teclas o comandos) · *Environment variables* (tabla) · *Security* si
  aplica · *Languages* + *Adding a language* · *Development* · *License*.
- El README en español es una traducción completa, no un resumen, y usa las capturas de
  `docs/img/es/`.
- Sé honesto: lo experimental o roto se dice ("**not working end-to-end yet**").

### Capturas

- Se generan con un script reproducible (`docs/screenshots.py`), **nunca** a mano: el
  programa real en un entorno aislado (`HOME`, `XDG_*` temporales; para TUIs, `tmux` +
  `capture-pane -e`), ANSI → HTML → Chromium headless con `--force-device-scale-factor=2`
  y marco de ventana oscuro.
- Datos de demo inventados y traducidos por idioma (nombres de archivos, carpetas),
  sin rutas, hosts ni nombres reales. Revisa cada imagen antes de commitearla: lo que se
  ve **y** sus metadatos (EXIF/XMP de fotos, autor de PDFs; `exiftool -all=` los quita).
- Si el programa pide contraseñas o confirma algo al arrancar (sudo…), neutralízalo en la
  demo (p. ej. un `sudo` falso al principio del `PATH`) para no enviar teclas a un prompt
  real.

## 3. Internacionalización

Toda interfaz de usuario sale multilingüe desde el principio: **inglés (base) +
español**. Resumen (detalle en [references/i18n.md](references/i18n.md)):

- Catálogos JSON por idioma (`en.json`, `es.json`), claves planas con puntos, variables
  `{nombre}`, plurales `{"one": …, "other": …}`, `_meta.name` con el nombre del idioma en
  su idioma. Inglés = base y fallback; una clave que falte cae al inglés.
- Prioridad: `<APP>_LANG` → idioma guardado en `$XDG_CONFIG_HOME/<app>/config.json` →
  `LC_ALL`/`LC_MESSAGES`/`LANG` → inglés.
- Primer arranque en una terminal: pregunta el idioma (sugiere el del sistema) y lo
  guarda. Nunca pregunta sin TTY; `--no-lang-prompt` la salta; `<app> lang [CÓDIGO |
  --reset]` lo muestra/cambia/olvida.
- Un test comprueba que todos los catálogos tienen las mismas claves y variables y que
  toda clave usada en el código existe.
- La salida para máquinas (JSON, protocolos, logs técnicos) se queda en inglés.

## 4. Commits, ramas y releases

- Identidad: el alias de `~/.config/shipshape/identity`, configurado en el repo.
- Mensajes en inglés, en imperativo y concretos. El commit inicial público:
  `<nombre>: <frase que dice qué es>` con un cuerpo breve en viñetas. Después, estilo
  Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `ci:`) porque GoReleaser y los
  changelogs lo aprovechan.
- **Sin** trailers de Claude/Anthropic (regla 2).
- Al publicar por primera vez un repo con historial sucio: rama `backup/pre-public` local,
  `git checkout --orphan`, un commit limpio, `git branch -M main`.
- Versiones SemVer; `CHANGELOG.md` con sección `[Unreleased]` que pasa a `[x.y.z] - fecha`
  al etiquetar `vx.y.z`.
- Releases, tags, issues o PRs **solo si el usuario los pide**: publicar el código no
  incluye crearlos. Los archivos de una release se auditan aparte (el audit del código no
  ve dentro de un `.zip` ni de un binario) y van con `checksums.txt` (SHA-256).
- **Código de terceros**: si el repo copia, modifica o incluye código ajeno, conserva su
  licencia y su copyright (`LICENSE`/`NOTICE` junto al código o en `THIRD_PARTY.md`) y
  comprueba que es compatible con la del repo. Llamar a un programa externo por CLI no
  obliga a eso. Ante dudas de licencias, dilo; no des conclusiones legales.

## 5. Flujo para publicar un repo

1. Lee el repo entero (código, docs, historial: `git log --stat`, autores, tamaños).
2. Comprueba o crea `~/.config/shipshape/{identity,private-terms}` (pregunta al usuario
   lo que falte), configura la identidad del repo e instala los hooks
   (`<skill>/scripts/hooks.sh install`).
3. Pregunta solo lo que no se pueda deducir: licencia (MIT por defecto), si reescribir el
   historial y el alias si no está configurado.
4. Ruta del módulo/paquete con el alias (`github.com/<alias>/<repo>`), archivos de la
   sección 2, i18n de la sección 3 y capturas.
5. Verifica de verdad: build, tests, lint/format, un clon limpio que compila y pasa los
   tests, y el programa funcionando en ambos idiomas.
6. Busca problemas de seguridad que la publicación vuelve graves (puertos sin auth,
   secretos expuestos, permisos de sockets/archivos) y arréglalos o avísalo.
7. `audit.sh` sin FAIL.
8. Con el sí del usuario: `gh repo create <alias>/<repo> --public --source . --remote
   origin --description "…"`, `git push -u origin main`, `gh repo edit --add-topic …`.
9. Espera al CI de `main` (`gh run watch`) y arregla lo que falle; los runners no son tu
   máquina (shell, rutas, versiones). Luego comprueba lo que GitHub muestra de verdad:
   `<skill>/scripts/remote.sh` (HEAD remoto = local, a qué **cuenta**
   atribuye GitHub cada commit —va por el email, no por el nombre—, descripción ≤ 350
   caracteres, topics, licencia detectada, rama por defecto, ramas `backup/…` subidas,
   último CI). Si `gh` da 403 o le faltan permisos con la sesión iniciada, casi siempre es
   un `GITHUB_TOKEN` en el entorno que tapa el login: `env -u GITHUB_TOKEN gh …`.
10. Informa: URL, qué se verificó, qué no, y avisos pendientes.
