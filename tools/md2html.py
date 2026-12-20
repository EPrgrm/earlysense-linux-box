#!/usr/bin/env python3
"""Tiny Markdown -> HTML converter for the unit's guides (headings, lists, tables, code blocks, bold, inline code).
Usage: md2html.py IN.md OUT.html"""
import html
import re
import sys


def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
    s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<em>\1</em>", s)
    s = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', s)
    return s


def join_list_continuations(md):
    """Glue indented continuation lines onto their list item so that **bold** may span a line break."""
    merged, in_code = [], False
    for line in md.splitlines():
        if line.startswith("```"):
            in_code = not in_code
        item = re.match(r"^\s*([-*]|\d+\.) ", merged[-1]) if merged else None
        if (not in_code and merged and line.startswith("  ") and line.strip() and not line.startswith("```")
                and merged[-1].strip() and (item or merged[-1].startswith("  "))):
            merged[-1] = merged[-1].rstrip() + " " + line.strip()
        else:
            merged.append(line)
    return "\n".join(merged)


def convert(md):
    md = join_list_continuations(md)
    out, lines, i = [], md.splitlines(), 0
    para, in_list = [], None

    def flush_para():
        if para:
            out.append("<p>%s</p>" % inline(" ".join(para)))
            para.clear()

    def close_list():
        nonlocal in_list
        if in_list:
            out.append("</li></%s>" % in_list)
            in_list = None

    while i < len(lines):
        line = lines[i]
        if line.startswith("```"):
            flush_para(); close_list()
            i += 1
            code = []
            while i < len(lines) and not lines[i].startswith("```"):
                code.append(lines[i]); i += 1
            out.append("<pre><code>%s</code></pre>" % html.escape("\n".join(code)))
        elif re.match(r"^#{1,4} ", line):
            flush_para(); close_list()
            n = len(line.split(" ")[0])
            out.append("<h%d>%s</h%d>" % (n, inline(line[n + 1:]), n))
        elif line.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[i + 1]):
            flush_para(); close_list()
            head = [c.strip() for c in line.strip("|").split("|")]
            out.append("<table><thead><tr>%s</tr></thead><tbody>" % "".join("<th>%s</th>" % inline(c) for c in head))
            i += 2
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip("|").split("|")]
                out.append("<tr>%s</tr>" % "".join("<td>%s</td>" % inline(c) for c in cells))
                i += 1
            out.append("</tbody></table>")
            continue
        elif re.match(r"^(\s*)([-*]|\d+\.) ", line):
            flush_para()
            kind = "ol" if re.match(r"^\s*\d+\.", line) else "ul"
            text = re.sub(r"^\s*([-*]|\d+\.) ", "", line)
            if in_list != kind:
                close_list()
                out.append("<%s>" % kind)
                in_list = kind
            else:
                out.append("</li>")
            out.append("<li>" + inline(text))
        elif line.startswith("  ") and in_list and line.strip():
            out.append(" " + inline(line.strip()))     # continuation of a list item
        elif not line.strip():
            flush_para()
            if in_list and not (i + 1 < len(lines) and (lines[i + 1].startswith("  ") or re.match(r"^\s*([-*]|\d+\.) ", lines[i + 1]))):
                close_list()
        else:
            close_list()
            para.append(line.strip())
        i += 1
    flush_para(); close_list()
    return "\n".join(out)


CSS = """body{font:15px/1.5 'DejaVu Sans',sans-serif;max-width:46em;margin:1em auto;padding:0 12px;color:#1b2430;background:#fff}
h1,h2,h3{line-height:1.2}h2{border-bottom:1px solid #ccd;padding-bottom:.2em;margin-top:1.6em}
code{background:#eef1f5;padding:1px 4px;border-radius:3px;font-size:92%}
pre{background:#10151c;color:#e8eef5;padding:10px;border-radius:6px;overflow-x:auto}pre code{background:none;color:inherit}
table{border-collapse:collapse;margin:.8em 0;width:100%}th,td{border:1px solid #ccd;padding:4px 8px;text-align:left;vertical-align:top}
th{background:#eef1f5}a{color:#1a56c4}"""

if __name__ == "__main__":
    src = open(sys.argv[1], encoding="utf-8").read()
    title = (re.search(r"^# (.+)$", src, re.M) or [None, "Guide"])[1]
    page = "<!doctype html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width'>" \
           "<title>%s</title><style>%s</style></head><body>\n%s\n</body></html>" % (html.escape(title), CSS, convert(src))
    open(sys.argv[2], "w", encoding="utf-8").write(page)
    print("wrote", sys.argv[2], len(page), "bytes")
