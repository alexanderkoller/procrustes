import json, sys, collections
R=[json.loads(l) for l in open(sys.argv[1]) if l.strip()]
err=[r for r in R if 'error' in r]
for r in err: print("ERR", r['name'], r['error'][:120])
ok=[r for r in R if 'error' not in r]
by=collections.defaultdict(lambda: collections.Counter())
for r in ok:
    t=r['name'].rsplit('-',2)[0]; p=r['name'].rsplit('-',2)[1]
    c=by[t]; c['docs']+=1; c['completed']+=r['completed']; c['short']+=r['n_short']; c['short2']+=r.get('n_short2',0); c['breakdiff']+= (r['n_break_diff']>0); c['warn']+= bool(r['warn']); c['zerodiff']+= bool(r.get('zero', ''))
    c['pagesdiff']+= r['pages'][0]!=r['pages'][1]
print(f"{'template':22s} docs cols short short(exact) brkdiff-docs warn-docs zero-diff-docs")
tot=collections.Counter()
for t,c in sorted(by.items()):
    print(f"{t:22s} {c['docs']:4d} {c['completed']:4d} {c['short']:5d} {c['short2']:5d} {c['breakdiff']:5d} {c['warn']:5d} {c['zerodiff']:5d}"); tot+=c
print('TOTAL', dict(tot))
byp=collections.Counter(); byps=collections.Counter()
for r in ok:
    p=r['name'].rsplit('-',2)[1]; byp[p]+=r['completed']; byps[p]+=r['n_short']
print({p:(byps[p],byp[p]) for p in byp})

# how much the completed columns were stretched
bins = [(-1e9, 0.5, "none (<0.5pt)"), (0.5, 3, "0.5-3pt"), (3, 6, "3-6pt"), (6, 10, "6-10pt"), (10, 20, "10-20pt"), (20, 50, "20-50pt"), (50, 1e9, ">50pt")]
allst = [x for r in ok for x in r.get("stretch", [])]
print("stretch per completed column:", {name: sum(lo <= x < hi for x in allst) for lo, hi, name in bins})
for r in ok:
    if r.get('zero'): print("ZERO-DIFF", r['name'], r['zero'])
