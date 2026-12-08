#!/usr/bin/env bash
# tools/run_evidence.sh -- collects every result needed for the progress report into ./evidence/
# Run from the encodings repo root with the toolkit environment active (flaspland + clingo on PATH).
#   bash tools/run_evidence.sh            # everything except the slow part
#   bash tools/run_evidence.sh corridor   # one section: env regress lengths corridor bug ground toolkit sixtrain fixes
#   SLOW=1 bash tools/run_evidence.sh sixtrain   # adds the h=70 run (about 30 s)
set -u
OUT=evidence; mkdir -p "$OUT"
CL="python3 -m clingo"
VAL="python3 tools/validate_ghost.py"
EX=example/example-env.lp
TOOLKIT_DIR="${TOOLKIT_DIR:-$HOME/projects/GhostTrain-s}"
export MPLBACKEND=Agg SDL_VIDEODRIVER=dummy

# smallest horizon h (from $LO, default 4) for which the instance is satisfiable
minh() { local s=$1; shift; for h in $(seq "${LO:-4}" 60); do
  if $CL "$s" "$@" -c h=$h --quiet=1 --opt-mode=ignore 2>/dev/null | grep -q '^SATISFIABLE'; then echo "$h"; return; fi
done; echo ">60"; }
lenfile() { printf 'length(0,%s). length(1,%s).\n' "$1" "$2" > "$OUT/len_tmp.lp"; }
mk_corridor() { mkdir -p instances
  { echo "train(0). train(1)."; echo "start(0,(0,3),1,e). end(0,(0,9),40)."; echo "start(1,(0,2),1,e). end(1,(0,8),40)."
    for c in $(seq 0 9); do echo "cell((0,$c),1025)."; done; } > instances/corridor.lp
  { echo "train(0). train(1)."; echo "start(0,(0,0),1,e). end(0,(0,5),40)."; echo "start(1,(0,9),1,w). end(1,(0,0),40)."
    for c in $(seq 0 9); do echo "cell((0,$c),1025)."; done; } > instances/headon.lp; }

sec_env() { { echo "date: $(date -I)"; python3 --version; echo "clingo: $($CL --version 2>&1 | head -1)"
  echo "flaspland: $(flaspland --help 2>&1 | head -1)"
  echo "encodings repo: commit $(git rev-parse --short HEAD 2>/dev/null) on branch $(git branch --show-current 2>/dev/null)"
  echo "toolkit repo: commit $(git -C "$TOOLKIT_DIR" rev-parse --short HEAD 2>/dev/null) on branch $(git -C "$TOOLKIT_DIR" branch --show-current 2>/dev/null)"
} | tee $OUT/00_environment.txt; }

sec_regress() { { echo "== L=1 regression: minimum feasible horizon on $EX"
  echo "original repo encoding (setting-sub.lp): $(LO=20 minh setting-sub.lp $EX)"
  echo "ghost encoding, no length facts:         $(LO=20 minh setting-ghost.lp $EX)"
} | tee $OUT/01_regression.txt; }

sec_lengths() { { echo "== ghost encoding on $EX, optimised and validated"
  for L in "1 1" "3 3" "6 2"; do set -- $L; lenfile $1 $2
    $CL setting-ghost.lp $EX $OUT/len_tmp.lp -c h=34 --quiet=1 > $OUT/plan_tmp.out 2>&1
    echo "lengths ($1,$2): cost $(grep -E '^Optimization :' $OUT/plan_tmp.out | sed -n 1p | sed 's/Optimization : //') | validator: $($VAL $EX $OUT/len_tmp.lp $OUT/plan_tmp.out | head -1)"
  done; } | tee $OUT/02_example_lengths.txt; }

sec_corridor() { mk_corridor; { echo "== one-track corridor, leader starts col 3, follower col 2: minimum horizon per lengths"
  for L in "1 1" "2 1" "1 2" "3 3" "5 5"; do set -- $L; lenfile $1 $2
    echo "leader/follower $1/$2 -> minimum horizon $(LO=4 minh setting-ghost.lp instances/corridor.lp $OUT/len_tmp.lp)"; done
  echo; echo "== plan for lengths 3/3 at h=9: head column and occupied columns per step"
  lenfile 3 3; $CL setting-ghost.lp instances/corridor.lp $OUT/len_tmp.lp -c h=9 --quiet=1 --opt-mode=ignore > $OUT/plan_tmp.out 2>&1
  python3 - "$OUT/plan_tmp.out" <<'PY'
import re, sys
o = open(sys.argv[1]).read(); hd = {}; occ = {}
for z, y, t in re.findall(r'hd\((\d),\(0,(\d+)\),\w,(\d+)\)', o): hd.setdefault(int(z), {})[int(t)] = int(y)
for z, y, t in re.findall(r'occ\((\d),\(0,(\d+)\),(\d+)\)', o): occ.setdefault((int(z), int(t)), set()).add(int(y))
print('t | leader head, body | follower head, body')
for t in range(1, max(max(v) for v in hd.values()) + 1):
    print(t, '|', hd[0].get(t, 'gone'), sorted(occ.get((0, t), [])), '|', hd[1].get(t, 'not yet'), sorted(occ.get((1, t), [])))
PY
  echo "validator on that plan: $($VAL instances/corridor.lp $OUT/len_tmp.lp $OUT/plan_tmp.out | sed -n 1p)"
  echo; echo "== validator is not vacuous: plan made for lengths 1/1, judged with 1/1 and with 3/3"
  lenfile 1 1; cp $OUT/len_tmp.lp $OUT/l1.lp; lenfile 3 3; cp $OUT/len_tmp.lp $OUT/l3.lp
  $CL setting-ghost.lp instances/corridor.lp $OUT/l1.lp -c h=12 --quiet=1 > $OUT/p1.out 2>&1
  echo "judged with lengths 1/1: $($VAL instances/corridor.lp $OUT/l1.lp $OUT/p1.out | sed -n 1p)"
  echo "judged with lengths 3/3:"; $VAL instances/corridor.lp $OUT/l3.lp $OUT/p1.out | sed -n 1,3p
} | tee $OUT/03_corridor.txt; }

sec_bug() { mk_corridor
  sed -E 's/^gone\(T,S\)[[:space:]]+:- arrived\(T,S-1\)\./gone(T,S) :- arrived(T,S)./' encodings/ghost/ghost.lp > $OUT/ghost-sketch-arrival.lp
  cat > $OUT/setting-sketch.lp <<'EOF'
#include "encodings/aux/aux.lp".
#include "encodings/translations/subnodes.lp".
#include "encodings/ghost/ghost-flatland.lp".
#include "evidence/ghost-sketch-arrival.lp".
#include "encodings/ghost/ghost-head.lp".
EOF
  { echo "== head-on corridor (train 0: col 0 to col 5, train 1: col 9 to col 0)"
    echo "rule in the sketch: $(grep -E '^gone' $OUT/ghost-sketch-arrival.lp)"; echo "rule in my version: $(grep -E '^gone' encodings/ghost/ghost.lp | tr -s ' ')"
    for L in "1 1" "2 2"; do set -- $L; lenfile $1 $2
      echo "lengths $1/$2: minimum horizon with the sketch's arrival rule = $(LO=8 minh $OUT/setting-sketch.lp instances/headon.lp $OUT/len_tmp.lp); with the corrected rule = $(LO=8 minh setting-ghost.lp instances/headon.lp $OUT/len_tmp.lp)"; done
    lenfile 1 1; $CL $OUT/setting-sketch.lp instances/headon.lp $OUT/len_tmp.lp -c h=10 --quiet=1 --opt-mode=ignore 2>&1 | grep -oE 'hd\([01],\(0,[0-9]+\),[a-z],[4-7]\)' | sort -t, -k1,1 -k4,4n | tr '\n' ' '
    echo; echo "(train 0 is on col 4 at t=5 and gone at t=6; train 1 goes col 5 -> col 4 at the same step: they swapped through each other)"
  } | tee $OUT/04_arrival_rule_bug.txt; }

stats_line() { awk -v tag="$1" '/^Rules/{r=$3} /^Atoms/{a=$3} /^Optimization :/{c=$3} /^UNSAT/{u=1} /^Time/{t=$3; match($0,/Solving: [0-9.]+s/); s=substr($0,RSTART+9,RLENGTH-9)} END{print tag" | rules "r" | atoms "a" | cost "(u?"UNSAT":c)" | total "t" | solving "s}'; }
sec_ground() {
  { cat setting-ghost.lp; echo '#include "encodings/ghost/ghost-display.lp".'; } > $OUT/setting-display.lp
  { echo "== ground program size vs horizon, $EX (2 trains, no lengths), with the display rule ghost/3 (first version)"
  for h in 22 34 50; do $CL $OUT/setting-display.lp $EX -c h=$h --stats --quiet=1 --opt-mode=ignore 2>&1 | stats_line "h=$h"; done
  echo; echo "== what the ground lines at h=34 are made of (lines per head predicate, with ghost/3)"
  $CL $OUT/setting-display.lp $EX -c h=34 --text 2>/dev/null > $OUT/ground.txt; echo "total lines: $(wc -l < $OUT/ground.txt)"
  sed -E 's/^[{0-9 ]*([a-z_]+)\(.*/\1/; s/^:-.*/:- (constraint)/; s/^#.*/#directive/' $OUT/ground.txt | grep -E '^[a-z_:#(]' | grep -v '#directive' | sort | uniq -c | sort -rn | head -6
  echo; echo "== same runs, optimised: with the display rule vs the core model (ghost/3 moved to ghost-display.lp)"
  for h in 34 50; do $CL $OUT/setting-display.lp $EX -c h=$h --stats --quiet=1 2>&1 | stats_line "with ghost/3    h=$h"
                     $CL setting-ghost.lp $EX -c h=$h --stats --quiet=1 2>&1 | stats_line "without ghost/3 h=$h"; done
  } | tee $OUT/05_grounding.txt; }

sec_toolkit() { mkdir -p $OUT/tk; ( cd $OUT/tk && rm -rf envs config.toml output && flaspland init > /dev/null 2>&1
  flaspland build 3 --agents 3 --cities 3 --seed 42 --train-length-range 2 4 > build.log 2>&1 )
  F=$OUT/tk/envs/lp/env_001--3_3.lp
  { echo "== flaspland build 3 --agents 3 --cities 3 --seed 42 --train-length-range 2 4"; cat $OUT/tk/build.log | tail -3
  echo; echo "facts written for env_001 (note the length lines):"; grep -E '^(train|start|length|end)' $F
  echo; echo "== ghost encoding on that environment, h=40"
  $CL setting-ghost.lp $F -c h=40 --stats --quiet=1 > $OUT/plan_tmp.out 2>&1; grep -E '^(OPTIMUM|SATIS|UNSAT)|^Optimization :' $OUT/plan_tmp.out | head -2
  echo "validator: $($VAL $F $F $OUT/plan_tmp.out | sed -n 1p)"
  echo; echo "== same environment with the length lines removed"
  grep -v '^length' $F > $OUT/nolen.lp; $CL setting-ghost.lp $OUT/nolen.lp -c h=40 --stats --quiet=1 2>&1 | grep -E '^Optimization :'
  echo; echo "== end to end through the toolkit (flaspland solve)"
  flaspland solve $OUT/tk/envs/pkl/env_001--3_3.pkl main.lp -- -c h=40 2>&1 | grep -E "using model|OPTIMUM|results saved|^Optimization :" | head -4
  echo; echo "== toolkit unit tests ($TOOLKIT_DIR)"; ( cd "$TOOLKIT_DIR" && python3 -m unittest tests.test_train_length 2>&1 | tail -4 )
  } | tee $OUT/06_toolkit.txt; }

sec_sixtrain() { mkdir -p $OUT/tk6; ( cd $OUT/tk6 && rm -rf envs config.toml && flaspland init > /dev/null 2>&1
  flaspland build 1 --agents 6 --cities 3 --seed 7 --train-length-range 4 10 > build.log 2>&1 )
  F=$OUT/tk6/envs/lp/env_001--6_3.lp; grep -v '^length' $F > $OUT/nolen6.lp
  { echo "== six trains, lengths drawn from 4..10 (seed 7)"; echo "$(grep -o 'length([0-9],[0-9]*)' $F | tr '\n' ' ')"
  echo "all lengths 1, h=50: $(timeout 250 $CL setting-ghost.lp $OUT/nolen6.lp -c h=50 --quiet=1 2>&1 | grep -E '^(UNSAT|Optimization :)' | head -1)"
  echo "real lengths,   h=50: $(timeout 250 $CL setting-ghost.lp $F -c h=50 --quiet=1 2>&1 | grep -E '^(UNSAT|Optimization :)' | head -1)"
  if [ "${SLOW:-0}" = 1 ]; then echo "real lengths, h=70 (any feasible plan, takes ~2 minutes):"
    timeout 280 $CL setting-ghost.lp $F -c h=70 --quiet=1 --opt-mode=ignore > $OUT/plan6.out 2>&1; grep -E '^(SATIS|UNSAT)' $OUT/plan6.out; $VAL $F $F $OUT/plan6.out | sed -n 1p; fi
  } | tee $OUT/07_six_trains.txt; }

sec_fixes() { F3=$OUT/tk/envs/lp/env_001--3_3.lp; F6=$OUT/tk6/envs/lp/env_001--6_3.lp
  [ -f $F3 ] && [ -f $F6 ] || { echo "run the toolkit and sixtrain sections first"; return; }
  python3 tools/dist.py $EX > $OUT/dist_ex.lp; python3 tools/dist.py $F3 > $OUT/dist3.lp; python3 tools/dist.py $F6 > $OUT/dist6.lp
  { echo "== reachability pruning: plain head vs pruned head (ghost/3 left out of both)"
  for c in "example env, 2 trains|$EX|$OUT/dist_ex.lp|34" "env_001, 3 trains with lengths|$F3|$OUT/dist3.lp|40" "six trains with lengths|$F6|$OUT/dist6.lp|50"; do
    IFS='|' read -r name env dist h <<< "$c"
    $CL setting-ghost.lp $env -c h=$h --stats --quiet=1 2>&1 | stats_line "$name, plain,  h=$h"
    $CL setting-ghost-pruned.lp $env $dist -c h=$h --stats --quiet=1 2>&1 | stats_line "$name, pruned, h=$h"; done
  echo; echo "== automatic horizon (tools/solve_auto.py), six trains"
  S=$(date +%s); python3 tools/solve_auto.py $F6 --no-opt -o $OUT/auto6.out 2>&1 | grep -E 'lower|smallest'; echo "real lengths 4..10: found in $(( $(date +%s)-S )) s, validator: $($VAL $F6 $F6 $OUT/auto6.out | sed -n 1p)"
  python3 tools/solve_auto.py $OUT/nolen6.lp --no-opt -o /dev/null 2>&1 | grep -E 'smallest' | sed 's/^/all lengths 1: /'
  S=$(date +%s); python3 tools/solve_auto.py $F6 -o $OUT/auto6opt.out 2>&1 | grep -E 'optimised'; echo "optimised at the smallest horizon in $(( $(date +%s)-S )) s, validator: $($VAL $F6 $F6 $OUT/auto6opt.out | sed -n 1p)"
  if [ "${SLOW:-0}" = 1 ]; then echo; echo "== first feasible plan at h=70, six trains: display rule + plain head vs core + pruned head"
    for v in "$OUT/setting-display.lp|$F6|plain head with ghost/3" "setting-ghost-pruned.lp|$F6 $OUT/dist6.lp|pruned head, no ghost/3"; do IFS='|' read -r st envs name <<< "$v"
      S=$(date +%s); timeout 250 $CL $st $envs -c h=70 --quiet=1 --opt-mode=ignore 2>&1 | grep -E '^(SATIS|UNSAT)' | tr '\n' ' '; echo "$name: $(( $(date +%s)-S )) s"; done; fi
  } | tee $OUT/08_fixes.txt; }

case "${1:-all}" in
  env) sec_env;; regress) sec_regress;; lengths) sec_lengths;; corridor) sec_corridor;; bug) sec_bug;;
  ground) sec_ground;; toolkit) sec_toolkit;; sixtrain) sec_sixtrain;; fixes) sec_fixes;;
  all) sec_env; sec_regress; sec_lengths; sec_corridor; sec_bug; sec_ground; sec_toolkit; sec_sixtrain; sec_fixes
       cat $OUT/0*.txt > $OUT/ALL_RESULTS.txt; echo; echo "All results are in $OUT/ALL_RESULTS.txt";;
  *) echo "unknown section: $1"; exit 1;;
esac
