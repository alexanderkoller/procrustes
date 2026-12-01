"""Generate a Typst test body. Usage: genbody.py PROFILE SEED > body.typ"""
import random, sys
WORDS = ("analysis model data result method system approach language structure "
 "value feature network graph parse corpus token sentence meaning example table "
 "figure section theory proof claim argument evidence test sample group class "
 "function order rule state set space time point line term case form effect").split()
PROFILES = {
  # weights: par, h1, h2, h3, list, enum, terms, eq, code, quote, table, figure, float, footnote(prob per par)
  "prose":    dict(par=30, h1=1, h2=1, h3=0, footnote=0.0, plen=(60, 160)),
  "headings": dict(par=10, h1=2, h2=3, h3=3, footnote=0.0, plen=(15, 60)),
  "mixed":    dict(par=14, h1=1, h2=2, h3=1, list=2, enum=2, terms=1, eq=3, code=1, quote=1, table=1, figure=1, footnote=0.05, plen=(25, 110)),
  "floats":   dict(par=12, h1=1, h2=2, float=3, figure=1, table=1, footnote=0.0, plen=(30, 120)),
  "footnotes":dict(par=14, h1=1, h2=2, list=1, eq=1, footnote=0.35, plen=(30, 110)),
}
def words(rng, n): return " ".join(rng.choice(WORDS) for _ in range(n))
def main(profile, seed, n=None):
    p = PROFILES[profile]; rng = random.Random(seed)
    kinds = [k for k in ("par h1 h2 h3 list enum terms eq code quote table figure float".split()) if p.get(k)]
    weights = [p[k] for k in kinds]
    out = []; pi = 0; fi = 0
    total = n or rng.randint(2500, 5000)  # words
    count = 0
    out.append(f"= Introduction\n")
    while count < total:
        k = rng.choices(kinds, weights)[0]
        if out and out[-1].startswith("=") and k.startswith("h"): k = "par"
        if k == "par":
            pi += 1; m = rng.randint(*p["plen"]); count += m
            text = f"P{pi}. " + words(rng, m)
            if rng.random() < p.get("footnote", 0):
                ws = text.split(" "); at = rng.randint(1, len(ws) - 1)
                fi += 1; ws[at] += f"#footnote[F{fi}. {words(rng, rng.randint(8, 40))}.]"
                text = " ".join(ws)
            out.append(text + ".\n")
        elif k in ("h1", "h2", "h3"):
            lvl = int(k[1]); out.append("=" * lvl + f" {words(rng, rng.randint(1, 4)).title()}\n")
        elif k in ("list", "enum"):
            mark = "-" if k == "list" else "+"
            out.append("\n".join(f"{mark} {words(rng, rng.randint(4, 30))}" for _ in range(rng.randint(2, 6))) + "\n")
        elif k == "terms":
            out.append("\n".join(f"/ {rng.choice(WORDS).title()}: {words(rng, rng.randint(5, 25))}" for _ in range(rng.randint(2, 4))) + "\n")
        elif k == "eq":
            out.append(rng.choice(["$ x = sum_(i=1)^n a_i b_i $", "$ f(x) = integral_0^1 g(x, t) dif t $", "$ A = mat(1, 2; 3, 4) $", "$ P(y | x) = (exp(w dot x)) / (sum_y' exp(w' dot x)) $"]) + "\n")
        elif k == "code":
            out.append("```python\n" + "\n".join(f"def f{i}(x):\n    return x + {i}" for i in range(rng.randint(1, 4))) + "\n```\n")
        elif k == "quote":
            out.append(f"#quote(block: true)[{words(rng, rng.randint(15, 50))}]\n")
        elif k == "table":
            r = rng.randint(2, 6)
            cells = ", ".join(f"[{rng.choice(WORDS)}], [{rng.randint(1, 99)}]" for _ in range(r))
            out.append(f"#figure(table(columns: 2, {cells}), caption: [{words(rng, rng.randint(4, 15))}])\n")
        elif k == "figure":
            out.append(f"#figure(rect(width: 60%, height: {rng.randint(15, 80)}pt), caption: [{words(rng, rng.randint(4, 20))}])\n")
        elif k == "float":
            out.append(f"#figure(rect(width: 60%, height: {rng.randint(30, 140)}pt), placement: {rng.choice(['auto', 'top', 'bottom'])}, caption: [{words(rng, rng.randint(4, 20))}])\n")
    # After every top-level item, a probe that marks the bottom of the
    # region it is in (a placed element takes no space and does not take
    # part in the spacing). analyze.py compares the end of each column with
    # it.
    probe = '#place(bottom + left, [#metadata("procrustes-test")<region-bottom>])\n'
    return "\n".join(x + "\n" + probe for x in out)
if __name__ == "__main__":
    print(main(sys.argv[1], int(sys.argv[2])))
