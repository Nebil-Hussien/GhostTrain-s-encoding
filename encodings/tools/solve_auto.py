#!/usr/bin/env python3
"""solve_auto.py env.lp [lengths.lp] [--slack N] [--no-opt] [--max-h N] [-o plan.out]   (run from the repo root)

Finds the horizon h by itself, so nobody has to guess it:
  1. lower bound   LB = max over trains of (earliest departure + fewest moves to the target)
  2. smallest feasible h: try LB, LB+1, LB+3, LB+7, ... then bisect (feasibility only grows with h, because
     a plan that fits in h also fits in h+1), each time with reachability pruning (ghost-head-pruned.lp)
  3. optimise the sum of arrival times at h + slack
Why slack: the smallest h gives the smallest MAKESPAN, but the plan with the smallest SUM OF COSTS can need
a longer makespan. --slack 0 (default) optimises among the shortest plans; raise it to look further.
Output (stdout or -o file) is clingo-like, so tools/validate_ghost.py can read it."""
import argparse, collections, re, sys, time
import clingo

SETTING = 'setting-ghost-pruned.lp'

def physics(env):
    ctl = clingo.Control(['--warn=none'])
    ctl.add('base', [], '#include "encodings/aux/aux.lp".\n#include "encodings/translations/subnodes.lp".\n' + env +
            '\ntrans(C,D,C2,D2) :- edge((X,Y,D),(X2,Y2,D2)), C=(X,Y), C2=(X2,Y2).\n#show trans/4.')
    ctl.ground([('base', [])])
    rev, states = collections.defaultdict(list), set()
    cell = lambda s: (s.arguments[0].number, s.arguments[1].number)
    def on_model(m):
        for a in m.symbols(shown=True):
            c, d, c2, d2 = cell(a.arguments[0]), str(a.arguments[1]), cell(a.arguments[2]), str(a.arguments[3])
            rev[(c2, d2)].append((c, d)); states.update([(c, d), (c2, d2)])
    ctl.solve(on_model=on_model)
    return rev, states

def distances(env):
    rev, states = physics(env)
    out, dist_of = [], {}
    for t, x, y in re.findall(r'end\((\d+),\((\d+),(\d+)\),', env):
        tgt = (int(x), int(y)); dist = {s: 0 for s in states if s[0] == tgt}; q = collections.deque(dist)
        while q:
            s = q.popleft()
            for p in rev[s]:
                if p not in dist: dist[p] = dist[s] + 1; q.append(p)
        dist_of[int(t)] = dist
        out += [f'dist({t},({c[0]},{c[1]}),{d},{n}).' for (c, d), n in sorted(dist.items())]
    return dist_of, '\n'.join(out)

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('files', nargs='+', help='environment .lp and optional lengths .lp')
    ap.add_argument('--slack', type=int, default=0); ap.add_argument('--no-opt', action='store_true')
    ap.add_argument('--max-h', type=int, default=200); ap.add_argument('-o', '--output')
    a = ap.parse_args()
    text = '\n'.join(open(f).read() for f in a.files)
    dist_of, dist_facts = distances(text)
    lb = 0
    for t, (x, y), e, d in [(int(t), (int(x), int(y)), int(e), d) for t, x, y, e, d in
                            re.findall(r'start\((\d+),\((\d+),(\d+)\),(\d+),(\w)\)', text)]:
        n = dist_of.get(t, {}).get(((x, y), d))
        if n is None: sys.exit(f'train {t} cannot reach its target from its start state')
        lb = max(lb, e + n)
    log = lambda m: print(m, file=sys.stderr, flush=True)

    def solve(h, optimise):
        t0 = time.time()
        ctl = clingo.Control(['--warn=none', '-c', f'h={h}', '--opt-mode=' + ('opt' if optimise else 'ignore')])
        ctl.load(SETTING); ctl.add('base', [], text + '\n' + dist_facts); ctl.ground([('base', [])])
        best = {}
        def on_model(m): best.update(cost=list(m.cost), atoms=[str(s) for s in m.symbols(shown=True)])
        res = ctl.solve(on_model=on_model); sat = res.satisfiable
        if sat: best['opt'] = bool(optimise and res.exhausted)
        log(f'  h={h:<4} {"SAT  " if sat else "UNSAT"} {time.time()-t0:6.1f}s' + (f'  cost {best["cost"]}' if sat and optimise else ''))
        return sat, best

    log(f'lower bound on the horizon: {lb}')
    lo, h, step = lb - 1, lb, 1
    while True:                                   # gallop up to the first feasible horizon
        if h > a.max_h: sys.exit(f'no plan up to h={a.max_h}')
        sat, best = solve(h, False)
        if sat: hi = h; break
        lo, h, step = h, h + step, step * 2
    while hi - lo > 1:                            # bisect: lo infeasible, hi feasible
        mid = (lo + hi) // 2
        sat, found = solve(mid, False)
        if sat: hi, best = mid, found
        else: lo = mid
    log(f'smallest feasible horizon: {hi}')
    if not a.no_opt:
        sat, best = solve(hi + a.slack, True)
        log(f'optimised at h={hi + a.slack}: cost {best["cost"]}' + ('' if best.get('opt') else ' (not proven optimal)'))
    out = f'Answer: 1\n{" ".join(best["atoms"])}\nHorizon: {hi}\nOptimization: {" ".join(map(str, best["cost"]))}\n'
    (open(a.output, 'w').write(out) if a.output else print(out))

if __name__ == '__main__':
    main()
