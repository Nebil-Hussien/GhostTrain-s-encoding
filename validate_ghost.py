#!/usr/bin/env python3
"""Independent validator. usage: validate_ghost.py env.lp [lengths.lp] plan.out   (run from repo root)
Rebuilds each body from head positions + length; shares no occupancy logic with ghost.lp.
Transitions come from the repo's physics (aux/subnodes) via clingo."""
import re, sys, clingo
args = sys.argv[1:]; plan = open(args[-1]).read(); files = args[:-1]
env = open(files[0]).read()
len_txt = open(files[1]).read() if len(files) > 1 else ''
L = {int(z): int(l) for z, l in re.findall(r'length\((\d+),(\d+)\)', len_txt)}
ready = {int(z): int(e) for z, e in re.findall(r'start\((\d+),\(\d+,\d+\),(\d+),\w\)', env)}
starts = {int(z): ((int(x), int(y)), d) for z, x, y, d in re.findall(r'start\((\d+),\((\d+),(\d+)\),\d+,(\w)\)', env)}
targets = {int(z): (int(x), int(y)) for z, x, y in re.findall(r'end\((\d+),\((\d+),(\d+)\),', env)}
ctl = clingo.Control(['--warn=none']); ctl.add('base', [], '\n'.join(
    f'#include "{p}".' for p in ['encodings/aux/aux.lp', 'encodings/translations/subnodes.lp']))
ctl.add('base', [], env + '\ntrans(C,D,C2,D2) :- edge((X,Y,D),(X2,Y2,D2)), C=(X,Y), C2=(X2,Y2).\n#show trans/4.')
ctl.ground([('base', [])]); trans = set()
ctl.solve(on_model=lambda m: trans.update(
    (tuple(a.arguments[0].arguments[i].number for i in (0, 1)), str(a.arguments[1]),
     tuple(a.arguments[2].arguments[i].number for i in (0, 1)), str(a.arguments[3])) for a in m.symbols(shown=True)))
hd = {}
for z, x, y, d, s in re.findall(r'hd\((\d+),\((\d+),(\d+)\),(\w),(\d+)\)', plan):
    hd.setdefault(int(z), {})[int(s)] = ((int(x), int(y)), d)
err = []
bodies = {}
for z, tr in sorted(hd.items()):
    ss = sorted(tr); l = L.get(z, 1)
    if ss[0] != ready[z]: err.append(f'train {z}: first seen at {ss[0]}, ready at {ready[z]}')
    if tr[ss[0]] != starts[z]: err.append(f'train {z}: wrong start state')
    if ss != list(range(ss[0], ss[-1] + 1)): err.append(f'train {z}: gap in time')
    if tr[ss[-1]][0] != targets[z]: err.append(f'train {z}: ends at {tr[ss[-1]][0]}, not target')
    path = []                                    # distinct states entered, waits ignored
    for s in ss:
        if not path or path[-1] != tr[s]:
            if path:
                (c, d), (c2, d2) = path[-1], tr[s]
                if (c, d, c2, d2) not in trans: err.append(f'train {z}: illegal move {c}{d}->{c2}{d2} at t={s}')
            path.append(tr[s])
        k = len(path) - 1
        body = [p[0] for p in path[max(0, k - l + 1):k + 1]]
        if len(set(body)) < len(body): err.append(f'train {z}: self-collision at t={s}')
        bodies.setdefault(s, {})[z] = set(body)
for s in sorted(bodies):
    zs = sorted(bodies[s])
    for i in range(len(zs)):
        for j in range(i + 1, len(zs)):
            both = bodies[s][zs[i]] & bodies[s][zs[j]]
            if both: err.append(f't={s}: trains {zs[i]},{zs[j]} share {sorted(both)}')
            hi = tr_i = hd[zs[i]]; hj = hd[zs[j]]
            if s + 1 in hi and s + 1 in hj and hi[s][0] == hj[s + 1][0] and hi[s + 1][0] == hj[s][0] and hi[s][0] != hi[s + 1][0]:
                err.append(f't={s}: trains {zs[i]},{zs[j]} swap heads')
cost = sum(max(t) for t in hd.values()); mk = max(max(t) for t in hd.values())
print('VALID' if not err else 'INVALID', '| sum of costs', cost, '| makespan', mk)
for e in err[:5]: print('  first violations:' if e == err[0] else '  ', e)
