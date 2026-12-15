#!/usr/bin/env python3
"""Regenerates the README screenshots (docs/img/*.png).

    python3 docs/screenshots.py

Builds two throw-away demo repos in a temporary directory (made-up author
"Jane Doe" publishing as "jdoe-dev"), runs the real audit.sh on them with a
temporary shipshape config, turns the ANSI output into HTML and photographs it
with headless Chromium. Nothing outside the temporary directory is touched.
"""
import html
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
AUDIT = ROOT / "skills" / "shipshape" / "scripts" / "audit.sh"
COLORS = {"31": "#ff6b6b", "32": "#6bd88a", "33": "#f0c060"}


def git(repo, *args, env=None):
    subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True, env=env)


def demo_repo(base, name, clean):
    repo = base / name
    repo.mkdir()
    git(repo, "init", "-q", "-b", "main")
    git(repo, "config", "user.name", "jdoe-dev")
    git(repo, "config", "user.email", "jdoe-dev@users.noreply.github.com")
    (repo / "README.md").write_text("# demo\n\n**English** · [Español](README.es.md)\n")
    (repo / "README.es.md").write_text("# demo\n\n[English](README.md) · **Español**\n")
    (repo / "LICENSE").write_text("MIT License\n\nCopyright (c) 2026 jdoe-dev\n")
    (repo / "CHANGELOG.md").write_text("# Changelog\n")
    (repo / ".gitignore").write_text(".env\n")
    (repo / ".github" / "workflows").mkdir(parents=True)
    (repo / ".github" / "workflows" / "ci.yml").write_text("name: ci\n")
    msg = ["-m", "demo: first version"]
    if not clean:
        (repo / "LICENSE").write_text("MIT License\n\nCopyright (c) 2026 Jane Doe\n")
        (repo / "deploy.sh").write_text("scp build/app jane@192.168.7.20:/srv/\n")
        msg += ["-m", "Co-Authored-By: Claude <noreply@anthropic.com>"]
    git(repo, "add", "-A")
    git(repo, "commit", "-q", *msg)
    if not clean:
        git(repo, "branch", "backup/pre-public")
    return repo


def ansi_to_html(text):
    out, open_span = [], False
    for part in re.split(r"(\x1b\[[0-9;]*m)", text):
        m = re.fullmatch(r"\x1b\[([0-9;]*)m", part)
        if not m:
            out.append(html.escape(part))
            continue
        if open_span:
            out.append("</span>")
            open_span = False
        code = m.group(1)
        if code in COLORS:
            out.append(f'<span style="color:{COLORS[code]}">')
            open_span = True
        elif code == "1":
            out.append('<span style="font-weight:700">')
            open_span = True
    if open_span:
        out.append("</span>")
    return "".join(out)


def page(prompt, body):
    return f"""<!doctype html><meta charset="utf-8"><style>
body{{margin:0;background:#0d1117;font:15px/1.55 'DejaVu Sans Mono','Menlo','Consolas',monospace;color:#e6edf3}}
.win{{margin:18px;border:1px solid #30363d;border-radius:10px;overflow:hidden;background:#161b22}}
.bar{{height:30px;background:#21262d;display:flex;align-items:center;gap:8px;padding:0 12px}}
.bar i{{width:12px;height:12px;border-radius:50%;display:inline-block}}
pre{{margin:0;padding:16px 18px 18px;white-space:pre-wrap;overflow-wrap:anywhere}}
.p{{color:#6bd88a}}</style>
<div class="win"><div class="bar"><i style="background:#ff5f56"></i><i style="background:#ffbd2e"></i><i style="background:#27c93f"></i></div>
<pre><span class="p">$</span> {html.escape(prompt)}
{body}</pre></div>"""


def shoot(chromium, html_file, png, lines):
    subprocess.run([chromium, "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=2", f"--window-size=1060,{110 + lines * 24}",
                    f"--screenshot={png}", html_file.as_uri()],
                   check=True, capture_output=True, timeout=60)


def main():
    chromium = shutil.which("chromium") or shutil.which("google-chrome") or shutil.which("chromium-browser")
    if not chromium:
        sys.exit("chromium or google-chrome is required")
    out_dir = ROOT / "docs" / "img"
    out_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        cfg = tmp / "config"
        cfg.mkdir()
        (cfg / "identity").write_text("name=jdoe-dev\nemail=jdoe-dev@users.noreply.github.com\n")
        (cfg / "private-terms").write_text("Jane Doe\njane.doe.1990\n")
        env = {**os.environ, "SHIPSHAPE_CONFIG_DIR": str(cfg), "FORCE_COLOR": "1", "HOME": str(tmp)}
        for name, clean in (("audit-fail.png", False), ("audit-ok.png", True)):
            repo = demo_repo(tmp, name.removesuffix(".png"), clean)
            r = subprocess.run([str(AUDIT), str(repo)], capture_output=True, text=True, env=env)
            raw = r.stdout.rstrip("\n")
            html_file = tmp / "shot.html"
            html_file.write_text(page(f"audit.sh {repo.name}", ansi_to_html(raw)), encoding="utf-8")
            shoot(chromium, html_file, out_dir / name, raw.count("\n") + 2)
            print("  ✓", (out_dir / name).relative_to(ROOT))


if __name__ == "__main__":
    main()
