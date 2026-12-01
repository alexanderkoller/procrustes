"""Compare a ragged (base) and a flush-bottom PDF of the same document.
Usage: analyze.py base.pdf flush.pdf NAME  -> one JSON line."""
import sys, json, re, collections, pymupdf

def items(path):
    d = pymupdf.open(path); pages = []
    for p in d:
        W, H = p.rect.width, p.rect.height
        lines = []
        for b in p.get_text("dict")["blocks"]:
            for l in b.get("lines", []):
                for s in l["spans"]:
                    t = s["text"].strip()
                    if not t: continue
                    lines.append(dict(x=s["bbox"][0], y=s["origin"][1], y0=s["bbox"][1], y1=s["bbox"][3], size=s["size"], font=s["font"], text=t))
        draws = []
        for dr in p.get_drawings():
            r = dr["rect"]
            draws.append(dict(x=r.x0, x1=r.x1, y0=r.y0, y=r.y1, w=r.width, h=r.height))
        pages.append(dict(W=W, H=H, lines=lines, draws=draws))
    return pages

def norm(t): return re.sub(r"\d+", "#", t)

def chrome(pages):
    # Running headers and footers: the same text (up to numbers) at the same
    # height on many pages, or text in another font than the body's at the
    # same height on many pages (e.g. a running title that changes).
    n = len(pages); c = collections.Counter(); d = collections.Counter(); f = collections.Counter()
    body = collections.Counter((l["font"], round(l["size"], 1)) for p in pages for l in p["lines"] if re.match(r"P\d+\.", l["text"]))
    bodyfont = body.most_common(1)[0][0] if body else None
    for p in pages:
        c.update({(round(l["y"]), norm(l["text"])) for l in p["lines"]})
        f.update({(round(l["y"]), l["font"], round(l["size"], 1)) for l in p["lines"] if (l["font"], round(l["size"], 1)) != bodyfont})
        d.update({(round(x["y0"]), round(x["y"]), round(x["x"]), round(x["x1"])) for x in p["draws"]})
    lim = max(2, 0.3 * n)
    text = {k for k, v in c.items() if v >= lim}
    # (only outside the body's vertical range: in a header or footer band)
    ys = [l["y"] for p in pages for l in p["lines"] if (l["font"], round(l["size"], 1)) == bodyfont]
    lo, hi = (min(ys), max(ys)) if ys else (0, 1e9)
    other = {k for k, v in f.items() if v >= lim and (k[0] > hi + 1 or k[0] < lo - 1)}
    return (text, other), {k for k, v in d.items() if v >= lim}

TWO = False
def columns(pages, ch):
    (tc, oc), dc = ch; out = []
    for pi, p in enumerate(pages):
        W = p["W"]; cols = collections.defaultdict(lambda: dict(lines=[], draws=[]))
        side = (lambda x: 0 if x < W / 2 - 2 else 1) if TWO else (lambda x: 0)
        for l in p["lines"]:
            if (round(l["y"]), norm(l["text"])) in tc or (round(l["y"]), l["font"], round(l["size"], 1)) in oc: continue
            cols[side(l["x"])]["lines"].append(l)
        for x in p["draws"]:
            if (round(x["y0"]), round(x["y"]), round(x["x"]), round(x["x1"])) in dc: continue
            cols[side(x["x"])]["draws"].append(x)
        out.append(dict(cols))
    return out

def two_columns(pages):
    body = [l for p in pages for l in p["lines"] if re.match(r"P\d+\.", l["text"])]
    W = pages[0]["W"]
    right = [l for l in body if l["x"] > W / 2]
    return len(body) > 0 and len(right) >= 0.2 * len(body)

def line_texts(col):
    by = collections.defaultdict(list)
    for l in col["lines"]: by[round(l["y"], 0)].append(l)
    return [" ".join(x["text"] for x in sorted(v, key=lambda x: x["x"])) for k, v in sorted(by.items())]

BODY = 10
def footnote_sep(col, colwidth):
    # a short horizontal rule with only smaller text below it
    for x in sorted(col["draws"], key=lambda x: x["y"]):
        if x["h"] < 1.5 and 10 < x["w"] < 1.25 * colwidth:
            below = [l for l in col["lines"] if l["y0"] > x["y"] - 1]
            if below and all(l["size"] < BODY - 0.5 for l in below): return x["y"]
    return None

def bottom(col, sep):
    ys = [l["y"] for l in col["lines"] if sep is None or l["y"] < sep - 1]
    ys += [x["y"] for x in col["draws"] if (sep is None or x["y"] < sep - 1) and x["h"] > 0.2 or (x["h"] <= 1.5 and x["w"] > 30 and (sep is None or x["y"] < sep - 3))]
    return max(ys) if ys else None

def element_ends(path, W):
    # Where procrustes's frames after lists, equations, ... are: the exact end
    # of such an element (its frame reaches below the last baseline).
    import json
    out = {}
    try: probes = json.load(open(path))
    except Exception: return out
    for p in probes:
        x = float(p["x"].rstrip("pt")); y = float(p["y"].rstrip("pt"))
        k = (p["page"] - 1, 0 if not TWO or x < W / 2 - 2 else 1)
        out.setdefault(k, []).append(y)
    return out

def region_bottoms(path, W):
    # Typst's own bottom of the region of each column (probes placed at the
    # bottom of the region by the test texts), by (page, column).
    import json
    rb = {}
    try: probes = json.load(open(path))
    except Exception: return rb
    for p in probes:
        x = float(p["x"].rstrip("pt")); y = float(p["y"].rstrip("pt"))
        k = (p["page"] - 1, 0 if not TWO or x < W / 2 - 2 else 1)
        rb[k] = max(rb.get(k, 0), y)
    return rb

def main(base, flush, name, breaks="", probes=""):
    global TWO
    B, F = items(base), items(flush)
    TWO = two_columns(F)
    global BODY
    BODY = collections.Counter(round(l["size"], 1) for p in F for l in p["lines"] if re.match(r"P\d+\.", l["text"])).most_common(1)[0][0]
    breakpages = {int(x) for x in breaks.split(",") if x.isdigit()}
    res = dict(name=name, pages=(len(B), len(F)))
    # (Running headers and footers: what looks like one in either PDF. Lines
    # that come to the same height on many pages, e.g. captions of figures
    # at the top or line numbers, look like a running header in one PDF but
    # not in the other.)
    (tB, oB), dB = chrome(B)
    (tF, oF), dF = chrome(F)
    ch = ((tB | tF, oB | oF), dB | dF)
    cB, cF = columns(B, ch), columns(F, ch)
    # 1. breaks preserved: same lines in every column. (Without leaving out
    # running headers: they are the same in both PDFs, while a line that
    # comes to the height of a running header in one PDF would be left out
    # there only.)
    nochrome = ((set(), set()), set())
    xB, xF = columns(B, nochrome), columns(F, nochrome)
    diff = []
    for pi in range(min(len(xB), len(xF))):
        for c in set(xB[pi]) | set(xF[pi]):
            # (The characters of the text in the body's size in the column: a
            # PDF may split a word into several text runs, differently in the
            # two PDFs. Footnotes and captions are left out: where they are
            # depends on the stretch, e.g. a bottom float above the footnotes
            # moves down with the column above it.)
            ws = lambda col: collections.Counter(ch for l in col["lines"] if round(l["size"], 1) == BODY for ch in l["text"] if not ch.isspace())
            a = ws(xB[pi].get(c, dict(lines=[], draws=[]))); b = ws(xF[pi].get(c, dict(lines=[], draws=[])))
            if a != b: diff.append(f"{pi+1}.{c}")
    res["break_diff"] = diff[:8]; res["n_break_diff"] = len(diff)
    # 2. flushness of completed columns in the flush PDF
    W = F[0]["W"]; ncol = max(len(c) for c in cF)
    colw = W / 2 if ncol > 1 else W
    info = []
    # the body: from the first to the last generated paragraph (P1., P2., ...)
    ptok = [(pi, c, int(re.match(r"P(\d+)\.", l["text"]).group(1))) for pi, cols in enumerate(cF) for c in cols for l in cols[c]["lines"] if re.match(r"P\d+\.", l["text"])]
    first = min((pi, c) for pi, c, k in ptok if k == min(x[2] for x in ptok))
    last = max((pi, c) for pi, c, k in ptok if k == max(x[2] for x in ptok))
    for pi, cols in enumerate(cF):
        for c in sorted(cols):
            if (pi, c) < first or (pi, c) >= last: continue
            # the last column before an explicit page break stays ragged
            # (Typst puts the marker of a page break on the page before or after it.)
            if (pi + 1 in breakpages or pi + 2 in breakpages) and c == max(cols): continue
            col = cols[c]
            seps = [x for x in (footnote_sep(cols[cc], colw * 0.8) for cc in cols) if x is not None]
            sep = footnote_sep(col, colw * 0.8)
            if sep is None and seps:
                # a footnote area across the page (e.g. in IEEE templates)
                below = [l for l in col["lines"] if l["y0"] > min(seps) - 1]
                if not below or all(l["size"] < BODY - 0.5 for l in below): sep = min(seps)
            bt = bottom(col, sep)
            if bt is None: continue
            nxt = cols.get(c + 1) or (cF[pi + 1].get(0) if pi + 1 < len(cF) else None)
            bcol = cB[pi].get(c) if pi < len(cB) else None
            bsep = footnote_sep(bcol, colw * 0.8) if bcol else None
            bbt = bottom(bcol, bsep) if bcol else None
            starts = sorted(l["y"] for l in col["lines"] if re.match(r"P\d+\.", l["text"]))
            top = min(l["y"] for l in col["lines"]) if col["lines"] else 0
            npts = len([y for y in starts if y > top + 1])
            lt = line_texts(col); nt = line_texts(nxt) if nxt else []
            # (A column that ends in an equation or a table row: the bottom
            # of its frame lies below the last baseline.)
            lastl = max((l for l in col["lines"] if sep is None or l["y"] < sep - 1), key=lambda l: l["y"], default=None)
            tol = 6 if lastl is not None and round(lastl["size"], 1) != BODY or (lastl is not None and re.fullmatch(r"[\d\s().]+|.*\d+", lastl["text"])) else 2
            info.append(dict(col=f"{pi+1}.{c}", bottom=round(bt, 1), sep=round(sep, 1) if sep else None, tol=tol,
                             moved=round(bt - bbt, 1) if bbt else None, npts=npts,
                             last=lt[-1][:30] if lt else "", next=nt[0][:30] if nt else ""))
    plain = [i["bottom"] for i in info if i["sep"] is None]
    target = collections.Counter(round(b) for b in plain).most_common(1)[0][0] if plain else None
    gaps = [i["sep"] - i["bottom"] for i in info if i["sep"]]
    mingap = min(gaps) if gaps else None
    short = []
    for i in info:
        if i["sep"] is None:
            if target is not None and i["bottom"] < target - i["tol"]: short.append((i["col"], round(i["bottom"] - target, 1), i["last"], i["next"], i["moved"], i["npts"]))
        else:
            g = i["sep"] - i["bottom"]
            if g > mingap + i["tol"]: short.append((i["col"], round(mingap - g, 1), i["last"], i["next"], i["moved"], i["npts"], "fn"))
    # how far procrustes moved the bottom of each completed column (its stretch)
    res["stretch"] = [i["moved"] for i in info if i["moved"] is not None]
    # Against Typst's region bottom: the end of the content (lines and
    # drawings above the region bottom; footnotes and bottom floats lie
    # below it) should be at the region bottom, up to a constant offset (the
    # descent of the last line, if the template counts it).
    rb = region_bottoms(probes, W) if probes else {}
    ee = element_ends(probes.replace("probes", "ends"), W) if probes else {}
    exact = []
    for i in info:
        pg, c = (int(x) for x in i["col"].split("."))
        k = (pg - 1, c)
        col = cF[pg - 1].get(c, dict(lines=[], draws=[]))
        if k not in rb:
            # (No probe and no body text: an empty page, e.g. the blank page
            # before a chapter that starts on a recto page.)
            if not any(round(l["size"], 1) == BODY for l in col["lines"]): continue
            exact.append((i["col"], None, i["last"], i["next"])); continue
        # (Math reaches below its baseline: an equation's frame ends at the
        # bottom of its lowest glyph.)
        ys = [max(l["y"], l["y1"]) if "Math" in l["font"] else l["y"] for l in col["lines"] if l["y"] <= rb[k] + 1]
        ys += [x["y"] for x in col["draws"] if x["y"] <= rb[k] + 1]
        ys += [y for y in ee.get(k, []) if y <= rb[k] + 1]
        cb = max(ys) if ys else None
        # (A floating figure at the bottom of the column, below the region:
        # the column may end higher, with the stretch above the figure, as
        # LaTeX's \textfloatsep. Marked "float".)
        below = any(x["h"] > 2 and x["y0"] > rb[k] + 1 for x in col["draws"])
        exact.append((i["col"], round(rb[k] - cb, 1) if cb is not None else None, i["last"], i["next"], i["moved"], i["npts"]) + (("float",) if below else ()))
    offs = collections.Counter(round(e[1]) for e in exact if e[1] is not None)
    base_off = offs.most_common(1)[0][0] if offs else 0
    res["region_offset"] = base_off
    res["short2"] = [e for e in exact if (e[1] is None or e[1] > base_off + 1.5) and "float" not in e]
    res["above_float"] = [e for e in exact if e[1] is not None and e[1] > base_off + 1.5 and "float" in e]
    res["n_short2"] = len(res["short2"])
    res.update(two=TWO, target=target, completed=len(info), short=short, n_short=len(short))
    # same check on the base PDF, for comparison
    print(json.dumps(res))
if __name__ == "__main__":
    main(*sys.argv[1:6])
