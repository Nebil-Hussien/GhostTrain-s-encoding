#!/usr/bin/env bash
# tools/check_regression.sh -- fast pass/fail checks; run after every change to the encodings (about 1 minute).
# Run from the encodings repo root with the toolkit environment active.  Exit code 1 if anything fails.
set -u
CL="python3 -m clingo"; EX=example/example-env.lp; T=$(mktemp -d); FAIL=0
mkdir -p instances
mk() { { echo "train(0). train(1)."; echo "start(0,(0,$1),1,$3). end(0,(0,$2),40)."; echo "start(1,(0,$4),1,$6). end(1,(0,$5),40)."
         for c in $(seq 0 9); do echo "cell((0,$c),1025)."; done; } > "$7"; }
mk 3 9 e 2 8 e instances/corridor.lp; mk 0 5 e 9 0 w instances/headon.lp
len() { printf 'length(0,%s). length(1,%s).\n' "$1" "$2" > "$T/len_$1_$2.lp"; echo "$T/len_$1_$2.lp"; }
auto_h() { python3 tools/solve_auto.py "$@" --no-opt -o "$T/o.out" 2>&1 | sed -n 's/^smallest feasible horizon: //p'; }
auto_cost() { python3 tools/solve_auto.py "$@" -o "$T/o.out" 2>&1 | sed -n 's/^optimised at h=[0-9]*: cost \[\([0-9]*\)\].*/\1/p'; }
check() { if [ "$2" = "$3" ]; then echo "PASS  $1 ($3)"; else echo "FAIL  $1: expected $2, got $3"; FAIL=1; fi; }
sat_at() { $CL "$@" --quiet=1 --opt-mode=ignore 2>/dev/null | grep -q '^SATISFIABLE' && echo SAT || echo UNSAT; }

echo "-- L=1 must equal plain Flatland (original encoding vs ghost)"
check "original encoding feasible at h=22"      SAT   "$(sat_at setting-sub.lp $EX -c h=22)"
check "original encoding infeasible at h=21"    UNSAT "$(sat_at setting-sub.lp $EX -c h=21)"
check "ghost encoding feasible at h=22"         SAT   "$(sat_at setting-ghost.lp $EX -c h=22)"
check "ghost encoding infeasible at h=21"       UNSAT "$(sat_at setting-ghost.lp $EX -c h=21)"
echo "-- plain and pruned head give the same optimum"
check "example env optimum, plain"  44 "$($CL setting-ghost.lp $EX -c h=34 --quiet=1 2>&1 | sed -n 's/^Optimization : //p')"
python3 tools/dist.py $EX > "$T/dist.lp"
check "example env optimum, pruned" 44 "$($CL setting-ghost-pruned.lp $EX $T/dist.lp -c h=34 --quiet=1 2>&1 | sed -n 's/^Optimization : //p')"
echo "-- automatic horizon (pruned) on the corridor: leader/follower lengths"
for c in "1 1 7" "2 1 8" "1 2 7" "3 3 9" "5 5 11"; do set -- $c
  check "corridor lengths $1/$2 minimum horizon" $3 "$(auto_h instances/corridor.lp $(len $1 $2))"; done
echo "-- head-on meeting: trains must not pass through each other"
check "head-on lengths 1/1 minimum horizon" 12 "$(auto_h instances/headon.lp $(len 1 1))"
check "head-on lengths 2/2 minimum horizon" 12 "$(auto_h instances/headon.lp $(len 2 2))"
echo "-- optimum and validator"
check "corridor 3/3 optimum cost" 16 "$(auto_cost instances/corridor.lp $(len 3 3))"
check "validator accepts that plan" VALID "$(python3 tools/validate_ghost.py instances/corridor.lp $(len 3 3) $T/o.out | sed -n 1p | cut -d' ' -f1)"
auto_cost instances/corridor.lp $(len 1 1) > /dev/null
check "validator rejects an L=1 plan judged with L=3" INVALID "$(python3 tools/validate_ghost.py instances/corridor.lp $(len 3 3) $T/o.out | sed -n 1p | cut -d' ' -f1)"
echo; [ $FAIL = 0 ] && echo "ALL CHECKS PASSED" || echo "SOME CHECKS FAILED"; rm -rf "$T"; exit $FAIL
