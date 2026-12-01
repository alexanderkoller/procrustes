"""samepdf.py A B: the pages on which two PDFs differ (word positions,
drawings), as a comma-separated list; "pages" if the page counts differ."""
import sys, pymupdf
a, b = pymupdf.open(sys.argv[1]), pymupdf.open(sys.argv[2])
if len(a) != len(b):
    print("pages"); sys.exit()
def sig(p):
    words = [(round(w[0], 1), round(w[3], 1), w[4]) for w in p.get_text("words")]
    draws = [tuple(round(x, 1) for x in d["rect"]) for d in p.get_drawings()]
    return words, draws
print(",".join(str(i + 1) for i in range(len(a)) if sig(a[i]) != sig(b[i])))
