import json, re, collections, sys
R=[json.loads(l) for l in open(sys.argv[1])]
cat=collections.Counter(); ex=collections.defaultdict(list)
for r in R:
    for s in r.get('short',[]):
        col, d, last, nxt, moved, npts = s[:6]; fn = len(s) > 6
        if re.match(r"^(•|–|-|\d+\.\s|[a-z]\.)", nxt) and not re.match(r"^\d+\.\s+[A-Z]", nxt): k="list item"
        elif re.match(r"^(def|\s*return)", nxt): k="code"
        elif nxt.startswith("P") and re.match(r"P\d+\.", nxt): k="new paragraph"
        elif re.match(r"^(Figure|Table|Fig\.)", nxt): k="figure/table"
        elif re.match(r"^(\d+(\.\d+)*\.?\s+|[A-Z]+\.?\s+)?[A-Z][a-z]", nxt) or re.match(r"^[IVX]+\.", nxt): k="heading or term"
        else: k="continuation"
        if fn: k += " +fn"
        k = ('no-gaps ' if npts == 0 else ('unstretched ' if (moved or 0) < 0.5 else 'partial ')) + k
        cat[k]+=1; ex[k].append((r['name'], col, d, moved, npts, last[:20], nxt[:25]))
for k,v in cat.most_common(): print(v, k); [print("    ", e) for e in ex[k][:5]]
