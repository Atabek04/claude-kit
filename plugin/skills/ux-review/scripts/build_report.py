#!/usr/bin/env python3
"""
Render a UX-review markdown report into a polished, print-ready PDF (for the OWNER).

Pipeline: report.md (markdown + a tiny review dialect) -> protect code -> resolve
inline markers -> fenced-div blocks (cover / finding / compare / callouts) -> HTML
-> WeasyPrint -> PDF. Fonts + CSS are bundled in this skill.

Usage:
  python build_report.py INPUT.md [-o OUT.pdf]

INPUT.md's directory is the base for relative image paths (so `![](assets/x.png)`
resolves against the report's location — same as the .md the review already writes).

Dialect (everything else is plain markdown — tables, quotes, ---, lists):
  ::: cover                        wrap the summary page (navy verdict + stat row live here)
  ...
  :::
  [VERDICT: one-line bottom-line for the owner]
  [STATS: kept=6 dropped=4 debt=2]
  ::: finding p1 "Short title" | web/app/.../file.tsx:120
  markdown body, a [COMPARE ...] and/or [SHOT ...] ...
  :::
  [COMPARE: before.png | after.png | optional caption]   two framed shots, ДО/ПОСЛЕ pills
  [SHOT: shot.png | optional caption]                    one framed screenshot

Every image is auto-stamped with a short ref badge -- G1.. (gallery), S1.. ([SHOT]),
C1.. ([COMPARE]) -- numbered in source order, so the owner can cite "fix G7" to an
agent instead of re-screenshotting. Keep captions short and self-identifying
(`page - viewport - state`); resolve a ref by counting blocks of that type in this
source file, and append rather than reorder gallery lines across re-renders.
  {dots:3}  or  {dots:3/5}                                 rating dots (filled/total, default /5)
  ::: note|tip|warning [Title]                             callout box
  ...
  :::
"""

import argparse
import html
import os
import re
import sys

SKILL_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_DIR = os.path.join(SKILL_ROOT, "assets", "fonts")
CSS_PATH = os.path.join(SKILL_ROOT, "assets", "report.css")

FONT_FACES = [
    ("PT Sans", "PTSans-Regular.ttf", 400, "normal"),
    ("PT Sans", "PTSans-Bold.ttf", 700, "normal"),
    ("Manrope", "Manrope-Bold.ttf", 800, "normal"),
    ("Manrope", "Manrope-Bold.ttf", 700, "normal"),
    ("JetBrains Mono", "JetBrainsMono-Regular.ttf", 400, "normal"),
]


def font_face_css():
    out = []
    for family, fname, weight, style in FONT_FACES:
        path = os.path.join(FONT_DIR, fname)
        if not os.path.exists(path):
            print(f"  warn: missing font {fname}", file=sys.stderr)
            continue
        url = "file://" + path.replace(os.sep, "/")
        out.append(
            f"@font-face {{ font-family: '{family}'; src: url('{url}'); "
            f"font-weight: {weight}; font-style: {style}; }}"
        )
    return "\n".join(out)


# --------------------------------------------------------------------------
# Inline markers (run on prose chunks, before markdown).
# --------------------------------------------------------------------------

DOTS_RE = re.compile(r"\{dots:\s*(\d+)(?:\s*/\s*(\d+))?\s*\}")
COMPARE_RE = re.compile(r"\[COMPARE:\s*(.+?)\s*\|\s*(.+?)\s*(?:\|\s*(.*?))?\]")
COMPARE_AUTO_RE = re.compile(r"\[COMPARE-AUTO:\s*([A-Za-z0-9_\-]+)\s*(?:\|\s*(.*?))?\]")
SHOT_RE = re.compile(r"\[SHOT:\s*(.+?)\s*(?:\|\s*(.*?))?\]")
VERDICT_RE = re.compile(r"\[VERDICT:\s*(.*?)\]", re.DOTALL)
STATS_RE = re.compile(r"\[STATS:([^\]]*)\]")

_SLUG = None  # set per-build; drives [COMPARE-AUTO] pair resolution

STAT_LABELS = {"kept": "Дефектов", "dropped": "Отброшено", "debt": "В долг",
               "fixed": "Исправлено", "deferred": "Отложено", "blocked": "Заблокировано",
               "total": "Всего", "pages": "Экранов", "shots": "Скриншотов"}

STATUS_PILL = {"fixed": ("Исправлено", "status-fixed"), "skipped": ("Отложено", "status-skip"),
               "deferred": ("Отложено", "status-skip"), "blocked": ("Заблокировано", "status-block"),
               "todo": ("К правке", "status-todo")}


_THUMB_DIR = None  # set per-build; where downscaled gallery thumbs are written

# Every rendered image gets a short, typeable ref badge (G1, S2, C3…) so the owner
# can cite a shot back to an agent by name instead of re-screenshotting it.
_REF_N = {}
REF_PREFIX = {"gallery": "G", "shot": "S", "compare": "C"}


def next_ref(kind):
    p = REF_PREFIX[kind]
    _REF_N[p] = _REF_N.get(p, 0) + 1
    return f"{p}{_REF_N[p]}"


def ref_badge(ref):
    return f"<span class='ref'>{ref}</span>"


def resolve_fs(path, base_dir):
    """Absolute filesystem path for an image ref, or None if not found."""
    p = path.strip()
    if p.startswith("file://"):
        p = p[7:]
    if not os.path.isabs(p):
        cand = os.path.join(base_dir, p)
        if os.path.exists(cand):
            return os.path.abspath(cand)
    return os.path.abspath(p) if os.path.exists(p) else None


def img_url(path, base_dir):
    fs = resolve_fs(path, base_dir)
    if fs:
        return "file://" + fs.replace(os.sep, "/")
    print(f"  warn: image not found: {path}", file=sys.stderr)
    return path.strip()


def thumb_url(path, base_dir, width=600):
    """Physically downscale a gallery image so the PDF stays small. Falls back to full image."""
    fs = resolve_fs(path, base_dir)
    if not fs:
        print(f"  warn: gallery image not found: {path}", file=sys.stderr)
        return path.strip()
    if _THUMB_DIR is None:
        return "file://" + fs.replace(os.sep, "/")
    try:
        from PIL import Image
        os.makedirs(_THUMB_DIR, exist_ok=True)
        out = os.path.join(_THUMB_DIR, "t_" + os.path.basename(os.path.splitext(fs)[0]) + ".png")
        with Image.open(fs) as im:
            if im.width > width:
                h = round(im.height * width / im.width)
                im = im.convert("RGB").resize((width, h), Image.LANCZOS)
            im.save(out)
        return "file://" + os.path.abspath(out).replace(os.sep, "/")
    except Exception as e:  # Pillow missing / unreadable → use original
        print(f"  warn: thumb failed ({e}); using full image", file=sys.stderr)
        return "file://" + fs.replace(os.sep, "/")


def render_gallery(inner, base_dir):
    """Grid of labeled thumbnails. Each non-empty line: `path | caption`.

    Each cell gets an auto ref badge (G1, G2, …) assigned in source order, so the
    owner can say "fix G7" instead of pasting a screenshot back.
    """
    cells = []
    for line in inner.split("\n"):
        line = line.strip()
        if not line:
            continue
        parts = line.split("|", 1)
        path = parts[0].strip()
        cap = parts[1].strip() if len(parts) > 1 else ""
        ref = next_ref("gallery")
        cap_html = f"<figcaption>{ref_badge(ref)}{html.escape(cap)}</figcaption>"
        cells.append(f"<figure><img src='{thumb_url(path, base_dir)}'/>{cap_html}</figure>")
    return f"<div class='gallery'>{''.join(cells)}</div>"


def render_dots(m):
    filled = int(m.group(1))
    total = int(m.group(2)) if m.group(2) else 5
    filled = max(0, min(filled, total))
    on = "●" * filled
    off = "○" * (total - filled)
    return f"<span class='dots'>{on}<span class='off'>{off}</span></span>"


def render_compare(m, base_dir):
    before, after, cap = m.group(1), m.group(2), (m.group(3) or "").strip()
    cap_html = f"<div class='caption'>{ref_badge(next_ref('compare'))}{html.escape(cap)}</div>"
    return (
        "<div class='compare'>"
        f"<figure><span class='pill pill-before'>ДО</span>"
        f"<img src='{img_url(before, base_dir)}'/></figure>"
        f"<figure><span class='pill pill-after'>ПОСЛЕ</span>"
        f"<img src='{img_url(after, base_dir)}'/></figure>"
        "</div>" + cap_html
    )


# pass/fail marks — accept emoji or plain and render as styled ✓/✗ (no emoji in output)
MARKS = {"✅": "<span class='ok'>✓</span>", "✔": "<span class='ok'>✓</span>",
         "❌": "<span class='bad'>✗</span>", "✗": "<span class='bad'>✗</span>"}
MARKS_RE = re.compile("|".join(re.escape(k) for k in MARKS))


def render_shot(m, base_dir):
    path, cap = m.group(1), (m.group(2) or "").strip()
    ref = next_ref("shot")
    cap_html = f"<figcaption>{ref_badge(ref)}{html.escape(cap)}</figcaption>"
    return f"<figure class='shot'><img src='{img_url(path, base_dir)}'/>{cap_html}</figure>"


def render_stats(m):
    pairs = re.findall(r"(\w+)\s*=\s*(\d+)", m.group(1))  # order preserved
    out = "<div class='statrow'>"
    for key, num in pairs:
        cap = STAT_LABELS.get(key, key.upper())
        out += f"<div class='stat'><div class='cap'>{html.escape(cap)}</div><div class='num'>{html.escape(num)}</div></div>"
    return out + "</div>"


def _find_pair_url(fid, which, base_dir):
    """Resolve a before/after pair image by naming convention: <slug>__<fid>__<which>.png."""
    if not _SLUG:
        return None
    for sub in ("", "assets"):
        for ext in IMG_EXTS:
            cand = os.path.join(base_dir, sub, f"{_SLUG}__{fid}__{which}{ext}")
            if os.path.exists(cand):
                return "file://" + os.path.abspath(cand).replace(os.sep, "/")
    return None


IMG_EXTS = (".png", ".jpg", ".jpeg", ".webp")


def render_compare_auto(m, base_dir):
    """[COMPARE-AUTO: <finding-id> | caption] — resolves __before/__after by convention."""
    fid, cap = m.group(1), (m.group(2) or "").strip()
    before = _find_pair_url(fid, "before", base_dir)
    after = _find_pair_url(fid, "after", base_dir)
    ref = next_ref("compare")
    cap_html = f"<div class='caption'>{ref_badge(ref)}{html.escape(cap)}</div>"
    if before and after:
        return (
            "<div class='compare'>"
            f"<figure><span class='pill pill-before'>ДО</span><img src='{before}'/></figure>"
            f"<figure><span class='pill pill-after'>ПОСЛЕ</span><img src='{after}'/></figure>"
            "</div>" + cap_html
        )
    if before:  # not fixed yet — show current state honestly
        return (
            f"<figure class='shot'><span class='pill pill-before'>ТЕКУЩЕЕ</span>"
            f"<img src='{before}'/><figcaption>{ref_badge(ref)}ещё не исправлено"
            f"{(' · ' + html.escape(cap)) if cap else ''}</figcaption></figure>"
        )
    print(f"  warn: no images for COMPARE-AUTO id '{fid}' (expected {_SLUG}__{fid}__before/after)", file=sys.stderr)
    return ""


def render_verdict(m):
    txt = m.group(1).strip()
    return f"<div class='verdict'><span class='label'>Итог</span>{html.escape(txt)}</div>"


def apply_inline(text, base_dir):
    text = STATS_RE.sub(render_stats, text)
    text = VERDICT_RE.sub(render_verdict, text)
    text = COMPARE_AUTO_RE.sub(lambda m: render_compare_auto(m, base_dir), text)
    text = COMPARE_RE.sub(lambda m: render_compare(m, base_dir), text)
    text = SHOT_RE.sub(lambda m: render_shot(m, base_dir), text)
    text = DOTS_RE.sub(render_dots, text)
    text = MARKS_RE.sub(lambda m: MARKS[m.group(0)], text)
    return text


# --------------------------------------------------------------------------
# Fenced divs + code protection (adapted from sql-novella-pdf/build.py).
# --------------------------------------------------------------------------

FENCE_RE = re.compile(r"^```([^\n`]*)\n(.*?)^```[ \t]*$", re.DOTALL | re.MULTILINE)
OPEN_RE = re.compile(r"^:::[ \t]*([A-Za-z\-]+)[ \t]*(.*)$")
CALLOUT_TITLES = {"note": "Заметка", "tip": "Хорошо", "warning": "Важно"}
FINDING_RE = re.compile(r'(p[012])\s+"([^"]+)"(?:\s*\|\s*(.*))?', re.IGNORECASE)


def highlight_code(code, lang):
    from pygments import highlight
    from pygments.formatters import HtmlFormatter
    from pygments.lexers import get_lexer_by_name, guess_lexer
    from pygments.util import ClassNotFound
    try:
        lexer = get_lexer_by_name(lang or "text")
    except ClassNotFound:
        try:
            lexer = guess_lexer(code)
        except ClassNotFound:
            return "<pre class='code'>" + html.escape(code) + "</pre>"
    body = highlight(code, lexer, HtmlFormatter(nowrap=True))
    return f"<div class='codeblock'><pre class='highlight'>{body}</pre></div>"


def convert_markdown(text):
    import markdown
    return markdown.Markdown(extensions=["extra", "sane_lists", "smarty"]).convert(text)


def split_fenced_divs(text):
    lines = text.split("\n")
    out, buf, i = [], [], 0
    while i < len(lines):
        m = OPEN_RE.match(lines[i])
        if m:
            if buf:
                out.append(("text", "\n".join(buf)))
                buf = []
            kind, title = m.group(1).lower(), m.group(2)
            inner, i = [], i + 1
            while i < len(lines) and lines[i].strip() != ":::":
                inner.append(lines[i])
                i += 1
            i += 1
            out.append(("div", (kind, title, "\n".join(inner))))
        else:
            buf.append(lines[i])
            i += 1
    if buf:
        out.append(("text", "\n".join(buf)))
    return out


def render_finding(title_spec, inner_html):
    m = FINDING_RE.match(title_spec.strip())
    if not m:
        return f"<div class='finding'>{inner_html}</div>"
    sev, title, rest = m.group(1).lower(), m.group(2), (m.group(3) or "")
    segs = [s.strip() for s in rest.split("|")]
    meta = segs[0] if segs else ""
    status = segs[1].lower() if len(segs) > 1 else ""
    status_html = ""
    if status in STATUS_PILL:
        label, cls = STATUS_PILL[status]
        status_html = f"<span class='status {cls}'>{label}</span>"
    meta_html = f"<div class='meta'>{convert_markdown(meta).replace('<p>','').replace('</p>','')}</div>" if meta else ""
    head = (
        f"<div class='head'><span class='sev sev-{sev}'>{sev.upper()}</span>"
        f"<p class='title'>{html.escape(title)}</p>{status_html}</div>{meta_html}"
    )
    return f"<div class='finding'>{head}{inner_html}</div>"


def render_region(text, base_dir):
    code_store = []

    def stash_code(m):
        code_store.append(highlight_code(m.group(2), m.group(1).strip()))
        return f"\x00CODE{len(code_store) - 1}\x00"

    text = FENCE_RE.sub(stash_code, text)

    parts = []
    for kind, payload in split_fenced_divs(text):
        if kind == "text":
            parts.append(convert_markdown(apply_inline(payload, base_dir)))
        else:
            dkind, title, inner = payload
            inner_html = render_region(inner, base_dir)
            if dkind == "cover":
                parts.append(f"<section class='cover'>{inner_html}</section>")
            elif dkind == "cols":
                parts.append(f"<div class='cols'>{inner_html}</div>")
            elif dkind == "gallery":
                parts.append(render_gallery(inner, base_dir))
            elif dkind == "finding":
                parts.append(render_finding(title, inner_html))
            elif dkind in CALLOUT_TITLES:
                heading = title.strip() or CALLOUT_TITLES[dkind]
                parts.append(
                    f"<div class='callout callout-{dkind}'>"
                    f"<div class='callout-title'>{html.escape(heading)}</div>"
                    f"<div class='callout-body'>{inner_html}</div></div>"
                )
            else:
                parts.append(inner_html)

    html_out = "\n".join(parts)
    for idx, frag in enumerate(code_store):
        html_out = html_out.replace(f"<p>\x00CODE{idx}\x00</p>", frag).replace(f"\x00CODE{idx}\x00", frag)
    return html_out


def build(in_path, out_path):
    global _THUMB_DIR, _SLUG
    with open(in_path, encoding="utf-8") as fh:
        text = fh.read()
    base_dir = os.path.dirname(os.path.abspath(in_path))
    _REF_N.clear()  # refs are per-document, assigned in source order
    _THUMB_DIR = os.path.splitext(out_path)[0] + "-thumbs"
    # slug drives [COMPARE-AUTO] pair lookup: strip .pdf.md / .md from the input name
    _SLUG = re.sub(r"\.(pdf\.md|md)$", "", os.path.basename(in_path))
    body = render_region(text, base_dir)
    with open(CSS_PATH, encoding="utf-8") as fh:
        css = fh.read()
    doc = (
        f'<!DOCTYPE html><html lang="ru"><head><meta charset="utf-8"><style>\n'
        f"{font_face_css()}\n{css}\n</style></head><body>\n{body}\n</body></html>"
    )
    from weasyprint import HTML
    HTML(string=doc, base_url=base_dir).write_pdf(out_path)
    print(f"built {out_path}")


def main():
    ap = argparse.ArgumentParser(description="Render a UX-review markdown report to PDF.")
    ap.add_argument("input", help="report markdown file")
    ap.add_argument("-o", "--output", help="output PDF (default: <input>.pdf)")
    args = ap.parse_args()
    if args.output:
        out = os.path.abspath(args.output)
    else:  # strip .pdf.md / .md → <slug>.pdf next to the input
        d = os.path.dirname(os.path.abspath(args.input))
        slug = re.sub(r"\.(pdf\.md|md)$", "", os.path.basename(args.input))
        out = os.path.join(d, slug + ".pdf")
    build(args.input, out)


if __name__ == "__main__":
    main()
