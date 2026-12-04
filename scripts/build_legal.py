#!/usr/bin/env python3
"""Собирает docs/legal/*.md в один статический HTML (docs/legal/index.html).

Плейсхолдеры вида {{NAME}} берутся из docs/legal/legal.json.
Отсутствующие значения подставляются как "[не заполнено: NAME]" и перечисляются в stderr.
"""
from __future__ import annotations

import html
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEGAL = ROOT / "docs" / "legal"
DOCS = [
    ("oferta", "Публичная оферта"),
    ("rules", "Правила использования"),
    ("privacy", "Политика обработки персональных данных"),
]
FIELDS = [
    "LEGAL_NAME", "LEGAL_EMAIL", "BRAND", "DATE", "VERSION",
]
# Поля ниже необязательны: если в legal.json пусто, строка просто выпадает из текста,
# а не мозолит "[не заполнено]" (минимальный набор реквизитов = форма/ИНН/e-mail).
OPTIONAL = {"ADDRESS", "OGRN", "INN", "LEGAL_FORM", "SUPPORT_CONTACT"}
# --publish: публичная сборка, где любой незаполненный реквизит просто исчезает
# из текста (без маркеров "[не заполнено]"), чтобы страницу можно было показывать.
PUBLISH = "--publish" in sys.argv
PLACEHOLDER = re.compile(r"\{\{([A-Z_]+)\}\}")


def inline(text: str) -> str:
    out = html.escape(text, quote=False)
    out = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", out)
    out = re.sub(r"(?<!\*)\*([^*]+)\*(?!\*)", r"<em>\1</em>", out)
    out = re.sub(r"`([^`]+)`", r"<code>\1</code>", out)
    out = re.sub(r"\[(.+?)\]\((https?://[^)\s]+)\)", r'<a href="\2">\1</a>', out)
    return out


def render(md: str) -> str:
    blocks: list[str] = []
    para: list[str] = []
    bullets: list[str] = []

    def flush_para() -> None:
        if para:
            blocks.append("<p>" + inline(" ".join(para)) + "</p>")
            para.clear()

    def flush_bullets() -> None:
        if bullets:
            items = "".join(f"<li>{inline(b)}</li>" for b in bullets)
            blocks.append(f"<ul>{items}</ul>")
            bullets.clear()

    for raw in md.splitlines():
        line = raw.rstrip()
        if not line.strip():
            flush_para()
            flush_bullets()
            continue
        if line.startswith("# "):
            flush_para(); flush_bullets()
            blocks.append("<h1>" + inline(line[2:].strip()) + "</h1>")
        elif line.startswith("## "):
            flush_para(); flush_bullets()
            blocks.append("<h2>" + inline(line[3:].strip()) + "</h2>")
        elif line.startswith("### "):
            flush_para(); flush_bullets()
            blocks.append("<h3>" + inline(line[4:].strip()) + "</h3>")
        elif line.lstrip().startswith(("- ", "* ")):
            flush_para()
            bullets.append(line.lstrip()[2:].strip())
        else:
            flush_bullets()
            para.append(line.strip())
    flush_para(); flush_bullets()
    return "\n".join(blocks)


CSS = """
:root { color-scheme: dark; }
* { box-sizing: border-box; }
body { margin: 0; background: #0d1117; color: #e6edf3;
  font: 16px/1.65 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; }
.wrap { max-width: 900px; margin: 0 auto; padding: 28px 20px 80px; }
header.top { border-bottom: 1px solid #21262d; padding-bottom: 18px; margin-bottom: 24px; }
header.top .brand { font-size: 22px; font-weight: 700; letter-spacing: .2px; }
header.top .brand span { color: #2f81f7; }
header.top .meta { color: #8b949e; font-size: 13px; margin-top: 6px; }
nav.tabs { display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 22px; }
nav.tabs a { padding: 9px 14px; border: 1px solid #21262d; border-radius: 9px; color: #c9d1d9;
  text-decoration: none; font-size: 14px; background: #0b1017; }
nav.tabs a:hover { border-color: #2f81f7; color: #fff; }
section.doc { margin-bottom: 56px; scroll-margin-top: 20px; }
section.doc > h1 { font-size: 22px; margin: 0 0 6px; }
h2 { font-size: 17px; margin: 26px 0 8px; color: #fff; }
h3 { font-size: 15px; margin: 20px 0 6px; color: #fff; }
p { margin: 0 0 10px; color: #c9d1d9; }
ul { margin: 0 0 12px; padding-left: 22px; color: #c9d1d9; }
li { margin-bottom: 4px; }
strong { color: #fff; }
a { color: #58a6ff; }
code { background: #161b22; border: 1px solid #21262d; border-radius: 5px; padding: 1px 5px; font-size: 13px; }
footer { border-top: 1px solid #21262d; padding-top: 16px; color: #8b949e; font-size: 13px; }
"""


def main() -> int:
    cfg_path = LEGAL / "legal.json"
    cfg = json.loads(cfg_path.read_text(encoding="utf-8")) if cfg_path.exists() else {}
    missing = [f for f in FIELDS if not cfg.get(f)]

    def sub(text: str) -> str:
        # пустая организационная форма не должна утаскивать за собой название:
        # "ИП Иванов (индивидуальный предприниматель)" -> "ИП Иванов"
        if not cfg.get("LEGAL_FORM"):
            text = re.sub(r"\s*\(\{\{LEGAL_FORM\}\}\)", "", text)
        out_lines = []
        for line in text.splitlines():
            missing = [m.group(1) for m in PLACEHOLDER.finditer(line) if not cfg.get(m.group(1))]
            if any(name in OPTIONAL for name in missing) or (PUBLISH and missing):
                continue  # строка целиком про незаполненный (необязательный) реквизит
            out_lines.append(PLACEHOLDER.sub(
                lambda m: cfg.get(m.group(1)) or f"[не заполнено: {m.group(1)}]", line))
        return "\n".join(out_lines)

    brand = cfg.get("BRAND") or "Сервис"
    brand_html = html.escape(brand)
    nav = "".join(
        f'<a href="#{anchor}">{html.escape(title)}</a>' for anchor, title in DOCS
    )
    parts = []
    for anchor, title in DOCS:
        path = LEGAL / f"{anchor}.md"
        if not path.exists():
            print(f"нет файла {path}", file=sys.stderr)
            continue
        parts.append(f'<section class="doc" id="{anchor}">{render(sub(path.read_text(encoding="utf-8")))}</section>')

    meta = f"Редакция от {cfg.get('DATE', '[не заполнено: DATE]')} · версия {cfg.get('VERSION', '[не заполнено: VERSION]')}"
    page = f"""<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{brand_html} — документы</title>
<style>{CSS}</style>
</head>
<body>
<div class="wrap">
<header class="top">
  <div class="brand">{brand_html} <span>· документы</span></div>
  <div class="meta">{html.escape(meta)}</div>
</header>
<nav class="tabs">{nav}</nav>
{chr(10).join(parts)}
<footer>{html.escape(', '.join(x for x in (cfg.get('LEGAL_NAME'), cfg.get('LEGAL_EMAIL')) if x) or brand)} · редакция от {html.escape(cfg.get('DATE',''))}</footer>
</div>
</body>
</html>
"""
    out = LEGAL / "index.html"
    out.write_text(page, encoding="utf-8")
    print(f"готово: {out} ({len(page)} байт)")
    if missing:
        print("незаполненные поля: " + ", ".join(missing), file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
