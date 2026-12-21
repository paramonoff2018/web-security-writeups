#!/usr/bin/env python3
"""Сборка PDF-витрины из PITCH.md: Markdown -> HTML (print CSS) -> PDF (weasyprint).

Запуск:  python3 build_pitch.py
Выход:   ../pitch-alexander.pdf  (и pitch-alexander.html для отладки)
"""
import pathlib
import re
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "PITCH.md"
OUT_HTML = HERE.parent / "pitch-alexander.html"
OUT_PDF = HERE.parent / "pitch-alexander.pdf"

CSS = """
@page {
  size: A4;
  margin: 18mm 16mm 16mm 16mm;
  @bottom-center { content: counter(page) " / " counter(pages); font-size: 9pt; color: #888; }
}
@page :first { margin: 0; }
* { box-sizing: border-box; }
body {
  font-family: "DejaVu Sans", "Lato", sans-serif;
  font-size: 10.5pt; line-height: 1.55; color: #1d1d1f; margin: 0;
}
.cover {
  height: 297mm; padding: 40mm 22mm; display: flex; flex-direction: column;
  justify-content: center; background: #0f172a; color: #fff; page-break-after: always;
}
.cover h3 { font-size: 34pt; margin: 0 0 6mm 0; letter-spacing: -0.5pt; }
.cover .role { font-size: 15pt; color: #7dd3fc; font-weight: 600; margin-bottom: 10mm; }
.cover .quote { font-size: 11.5pt; color: #cbd5e1; font-style: italic; line-height: 1.5;
  border-left: 3px solid #7dd3fc; padding-left: 6mm; margin-bottom: 12mm; }
.cover .contacts { font-size: 10pt; color: #94a3b8; line-height: 1.9; }
.cover .contacts strong { color: #e2e8f0; }
h2 {
  font-size: 16pt; margin: 9mm 0 4mm 0; padding-bottom: 2mm;
  border-bottom: 2px solid #0f172a; color: #0f172a; page-break-after: avoid;
}
h3 { font-size: 12pt; margin: 6mm 0 2mm 0; color: #0f172a; page-break-after: avoid; }
p { margin: 0 0 3mm 0; text-align: justify; }
ul, ol { margin: 0 0 3mm 0; padding-left: 6mm; }
li { margin-bottom: 1.6mm; }
strong { color: #0f172a; }
em { color: #334155; }
code { font-family: "DejaVu Sans Mono", monospace; font-size: 9pt;
  background: #f1f5f9; padding: 0.5mm 1.2mm; border-radius: 2px; color: #0f172a; }
pre { background: #0f172a; color: #e2e8f0; padding: 4mm; border-radius: 3px;
  font-size: 8.5pt; line-height: 1.45; overflow-x: auto; page-break-inside: avoid; }
pre code { background: none; color: inherit; padding: 0; }
hr { border: none; border-top: 1px solid #e2e8f0; margin: 5mm 0; }
.section { page-break-inside: avoid; }
"""


def md_to_html(md: str) -> str:
    """Минимальный конвертер под наш файл (без внешних зависимостей)."""
    lines = md.split("\n")
    out, buf = [], []
    in_code = False
    in_list = None

    def flush_para():
        if buf:
            text = " ".join(x.strip() for x in buf).strip()
            if text:
                out.append(f"<p>{inline(text)}</p>")
            buf.clear()

    def close_list():
        nonlocal in_list
        if in_list:
            out.append(f"</{in_list}>")
            in_list = None

    def inline(s: str) -> str:
        s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
        s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
        s = re.sub(r"(?<!\*)\*([^*]+)\*(?!\*)", r"<em>\1</em>", s)
        return s

    for ln in lines:
        if ln.strip().startswith("```"):
            if in_code:
                out.append("</code></pre>")
                in_code = False
            else:
                flush_para(); close_list()
                out.append("<pre><code>")
                in_code = True
            continue
        if in_code:
            out.append(ln.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))
            continue

        s = ln.rstrip()
        if not s.strip():
            flush_para(); close_list(); continue
        if s.startswith("> "):
            flush_para(); close_list()
            out.append(f"<p><em>{inline(s[2:])}</em></p>")
            continue
        if re.match(r"^#{2,3}\s", s):
            flush_para(); close_list()
            lvl = 2 if s.startswith("## ") else 3
            out.append(f"<h{lvl}>{inline(s.lstrip('#').strip())}</h{lvl}>")
            continue
        if s.startswith("---"):
            flush_para(); close_list(); out.append("<hr>"); continue
        m = re.match(r"^(\d+)\.\s+(.*)$", s)
        if m:
            flush_para()
            if in_list != "ol":
                close_list(); out.append("<ol>"); in_list = "ol"
            out.append(f"<li>{inline(m.group(2))}</li>")
            continue
        if s.startswith("- "):
            flush_para()
            if in_list != "ul":
                close_list(); out.append("<ul>"); in_list = "ul"
            out.append(f"<li>{inline(s[2:])}</li>")
            continue
        buf.append(s)

    flush_para(); close_list()
    return "\n".join(out)


def main() -> int:
    if not SRC.exists():
        print(f"Нет файла {SRC}", file=sys.stderr)
        return 1
    md = SRC.read_text(encoding="utf-8")
    body = md_to_html(md)

    # Обложку выносим отдельным блоком из первой секции
    cover_html = """
    <div class="cover">
      <h3>Александр</h3>
      <div class="role">AppSec / web-API / LLM-security</div>
      <div class="quote">Закрываю уязвимости до релиза — и объясняю, почему они появились.
      Мыслю как аналитик: закономерность → гипотеза → доказательство → фикс.</div>
      <div class="contacts">
        <strong>Telegram:</strong> @Al_x_Pv<br>
        <strong>E-mail:</strong> reclamayan@yandex.ru<br>
        <strong>GitHub:</strong> github.com/paramonoff2018<br>
        <strong>Ники:</strong> OxWhitePwn (red team) · Al_x_Pv (bug bounty)
      </div>
    </div>
    """
    # Убираем из body всё до первого '## Кто я' (это была обложка-заголовок)
    idx = body.find("<h2>Кто я")
    if idx > 0:
        body = body[idx:]

    html = f"""<!DOCTYPE html>
<html lang="ru"><head><meta charset="utf-8">
<title>Александр — AppSec / web-API / LLM-security</title>
<style>{CSS}</style></head>
<body>
{cover_html}
{body}
</body></html>"""

    OUT_HTML.write_text(html, encoding="utf-8")
    print(f"HTML: {OUT_HTML}")

    r = subprocess.run(["weasyprint", str(OUT_HTML), str(OUT_PDF)],
                       capture_output=True, text=True)
    if r.returncode != 0:
        print("weasyprint error:", r.stderr[:2000], file=sys.stderr)
        return r.returncode
    print(f"PDF:  {OUT_PDF}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
