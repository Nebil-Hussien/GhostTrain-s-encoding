#!/usr/bin/env python3
"""dist.py env.lp  ->  dist(T,C,D,N). facts for ghost-head-pruned.lp (run from the repo root).
N = fewest head moves from state (cell C, direction D) to the target cell of train T."""
import re, sys, collections, clingo
env = open(sys.argv[1]).read()
ctl = clingo.Control(['--warn=none'])
ctl.add('base', [], '#include "encodings/aux/aux.lp".\n#include "encodings/translations/subnodes.lp".\n' + env +
        '\ntrans(C,D,C2,D2) :- edge((X,Y,D),(X2,Y2,D2)), C=(X,Y), C2=(X2,Y2).\n#show trans/4.')
ctl.ground([('base', [])])
rev = collections.defaultdict(list); states = set()
def cell(s): return (s.arguments[0].number, s.arguments[1].number)
def on_model(m):
    for a in m.symbols(shown=True):
        c, d, c2, d2 = cell(a.arguments[0]), str(a.arguments[1]), cell(a.arguments[2]), str(a.arguments[3])
        rev[(c2, d2)].append((c, d)); states.add((c, d)); states.add((c2, d2))
ctl.solve(on_model=on_model)
for t, x, y in re.findall(r'end\((\d+),\((\d+),(\d+)\),', env):
    tgt = (int(x), int(y)); dist = {s: 0 for s in states if s[0] == tgt}; q = collections.deque(dist)
    while q:
        s = q.popleft()
        for p in rev[s]:
            if p not in dist: dist[p] = dist[s] + 1; q.append(p)
    for (c, d), n in sorted(dist.items()): print(f'dist({t},({c[0]},{c[1]}),{d},{n}).')
