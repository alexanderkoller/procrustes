"""Turn a template's example main.typ into wrap-base.typ and wrap-flush.typ:
the template's preamble up to (and including) its show rule, then body.typ;
wrap-flush.typ also applies procrustes with generic glue."""
import re, sys, pathlib
FLUSH = '''#import "@preview/procrustes:0.1.0": flush-bottom, glue
#show: flush-bottom.with(
  paragraphs: glue(0pt, plus: 1pt),
  headings: level => (above: glue(0pt, plus: calc.max(1, 5 - level) * 1pt), below: glue(0pt, plus: 1pt)),
)
'''
def main(d):
    d = pathlib.Path(d)
    src = (d / "main.typ") if (d / "main.typ").exists() else (d / "journal.typ")
    lines = src.read_text().split("\n")
    text = "\n".join(lines)
    m = None
    for mm in re.finditer(r"^#show:\s*(.*)$", text, re.M):
        if "with(" in mm.group(1) or "it =>" in mm.group(1) or ".template(" in mm.group(1):
            m = mm; break
    if m is None:
        # no template call (e.g. the plain "templates"): the whole file is the preamble
        (d / "wrap-base.typ").write_text(text + '\n#include "body.typ"\n')
        (d / "wrap-flush.typ").write_text(text + "\n" + FLUSH + '\n#include "body.typ"\n')
        return
    # match parentheses from the show rule on
    i = m.start(); depth = 0; j = i; started = False; inbr = 0
    while j < len(text):
        ch = text[j]
        if ch in "([": depth += 1; started = True
        elif ch in ")]": depth -= 1
        if started and depth == 0 and ch in ")]":
            # a trailing content block `[...]` directly after?
            if j + 1 < len(text) and text[j + 1] in "([":
                j += 1; continue
            break
        j += 1
    end = text.index("\n", j) if "\n" in text[j:] else len(text)
    pre = text[:end + 1]
    # keep following single-line #show/#set/#import/#let statements
    rest = text[end + 1:].split("\n")
    for line in rest:
        s = line.strip()
        if s == "" or s.startswith("//"): continue
        if re.match(r"#(show|set|import)\b", s) and s.count("(") == s.count(")") and s.count("[") == s.count("]"):
            pre += line + "\n"; continue
        break
    (d / "wrap-base.typ").write_text(pre + '\n#include "body.typ"\n')
    (d / "wrap-flush.typ").write_text(pre + "\n" + FLUSH + '\n#include "body.typ"\n')
for d in sys.argv[1:]:
    try: main(d); print("ok", d)
    except Exception as e: print("FAIL", d, e)
