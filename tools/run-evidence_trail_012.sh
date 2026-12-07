#!/usr/bin/env bash
set -u
OUT=evidence; mkdir -p "$OUT"
CL="python3 -m clingo"
VAL="python3 tools/validate_ghost.py"
EX=example/example-env.lp
TOOLKIT_DIR="${TOOLKIT_DIR:-$HOME/GhostTrain-s/flatland-toolkit}"
export MPLBACKEND=Agg SDL_VIDEODRIVER=dummy

#TODO: add a check that the toolkit is installed and in PATH, and that the validator is present
#tMake sure the toolkit is installed on th above path, and the vailidator is present in the tools directory. If not, exit with an error message.

#This section is for running the evidence trail for the ghost encoding, including regression tests, length tests, corridor tests, and toolkit tests. 
#It generates output files in the evidence directory.
minh() { local s=$1; shift; for h in $(seq "${LO:-4}" 60); do
  if $CL "$s" "$@" -c h=$h --quiet=1 --opt-mode=ignore 2>/dev/null | grep -q '^SATISFIABLE'; then echo "$h"; return; fi
done; echo ">60"; }
lenfile() { printf 'length(0,%s). length(1,%s).\n' "$1" "$2" > "$OUT/len_tmp.lp"; }
mk_corridor() { mkdir -p instances
  { echo "train(0). train(1)."; echo "start(0,(0,3),1,e). end(0,(0,9),40)."; echo "start(1,(0,2),1,e). end(1,(0,8),40)."
    for c in $(seq 0 9); do echo "cell((0,$c),1025)."; done; } > instances/corridor.lp
  { echo "train(0). train(1)."; echo "start(0,(0,0),1,e). end(0,(0,5),40)."; echo "start(1,(0,9),1,w). end(1,(0,0),40)."
    for c in $(seq 0 9); do echo "cell((0,$c),1025)."; done; } > instances/headon.lp; }
#This 
sec_env() { { echo "date: $(date -I)"; python3 --version; echo "clingo: $($CL --version 2>&1 | head -1)"
  echo "flaspland: $(flaspland --help 2>&1 | head -1)"
  echo "encodings repo: commit $(git rev-parse --short HEAD 2>/dev/null) on branch $(git branch --show-current 2>/dev/null)"
  echo "toolkit repo: commit $(git -C "$TOOLKIT_DIR" rev-parse --short HEAD 2>/dev/null) on branch $(git -C "$TOOLKIT_DIR" branch --show-current 2>/dev/null)"
} | tee $OUT/00_environment.txt; }

sec_regress() { { echo "== L=1 regression: minimum feasible horizon on $EX"
  echo "setting-sub.lp: $(LO=20 minh setting-sub.lp $EX)"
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

#validator version trial-- delete if validation doesn't work with the above
# PY
#   echo "validator: $($VAL instances/corridor.lp $OUT/len_tmp.lp $OUT/plan_tmp.out | sed -n 1p)"
#   echo; echo "== validator is not vacuous: plan made for lengths 1/1, judged with 1/1 and with 3/3"
#   lenfile 1 1; cp $OUT/len_tmp.lp $OUT/l1.lp; lenfile 3 3; cp $OUT/len_tmp.lp $OUT/l3.lp
#   $CL setting-ghost.lp instances/corridor.lp $OUT/l1.lp -c h=12 --quiet=1 > $OUT/p1.out 2>&1
#   echo "judged with lengths 1/1: $($VAL instances/corridor.lp $OUT/l1.lp $OUT/p1.out | sed -n 1p)"
#   echo "judged with lengths 3/3:"; $VAL instances/corridor.lp $OUT/l3.lp $OUT/p1.out | sed -n 1,3p
# } | tee $OUT/03_corridor.txt; }

PY
#This section is for running the evidence trail for the ghost encoding, including regression tests, 
#length tests, corridor tests, and toolkit tests.
  echo "validator: $($VAL instances/corridor.lp $OUT/len_tmp.lp $OUT/plan_tmp.out | sed -n 1p)"
  echo; echo "== validator is not vacuous: plan made for lengths 1/1, judged with 1/1 and with 3/3"
  lenfile 1 1; cp $OUT/len_tmp.lp $OUT/l1.lp; lenfile 3 3; cp $OUT/len_tmp.lp $OUT/l3.lp
  $CL setting-ghost.lp instances/corridor.lp $OUT/l1.lp -c h=12 --quiet=1 > $OUT/p1.out 2>&1
  echo "judged with lengths 1/1: $($VAL instances/corridor.lp $OUT/l1.lp $OUT/p1.out | sed -n 1p)"
  echo "judged with lengths 3/3:"; $VAL instances/corridor.lp $OUT/l3.lp $OUT/p1.out | sed -n 1,3p
} | tee $OUT/03_corridor.txt; }
#checking the arrival rule in ghost.lp is correct: it should be S-1 not S as head is gone is considered to be at the next step after arrival, not the same step. The validator is not vacuous because it will reject a plan made for lengths 1/1 when judged with lengths 3/3.
sec_bug() { mk_corridor
  sed -E 's/^gone\(T,S\)[[:space:]]+:- arrived\(T,S-1\)\./gone(T,S) :- arrived(T,S)./' encodings/ghost/ghost.lp > $OUT/ghost-sketch-arrival.lp
  cat > $OUT/setting-sketch.lp <<'EOF'
#include "encodings/aux/aux.lp".
#include "encodings/translations/subnodes.lp".
#include "encodings/ghost/ghost-flatland.lp".
#include "evidence/ghost-sketch-arrival.lp".
EOF
  { echo "== head-on corridor (train 0: col 0 to col 5, train 1: col 9 to col 0)"
    echo "rule in the sketch: $(grep -E '^gone' $OUT/ghost-sketch-arrival.lp)"; echo "rule in my version: $(grep -E '^gone' encodings/ghost/ghost.lp | tr -s ' ')"
    for L in "1 1" "2 2"; do set -- $L; lenfile $1 $2
      echo "lengths $1/$2: minimum horizon with the sketch's arrival rule = $(LO=8 minh $OUT/setting-sketch.lp instances/headon.lp $OUT/len_tmp.lp); with the corrected rule = $(LO=8 minh setting-ghost.lp instances/headon.lp $OUT/len_tmp.lp)"; done
    lenfile 1 1; $CL $OUT/setting-sketch.lp instances/headon.lp $OUT/len_tmp.lp -c h=10 --quiet=1 --opt-mode=ignore 2>&1 | grep -oE 'hd\([01],\(0,[0-9]+\),[a-z],[4-7]\)' | sort -t, -k1,1 -k4,4n | tr '\n' ' '
    echo; echo "(train 0 is on col 4 at t=5 and gone at t=6; train 1 goes col 5 -> col 4 at the same step: they swapped through each other)"
  } | tee $OUT/04_arrival_rule_bug.txt; }

stats_line() { awk -v tag="$1" '/^Rules/{r=$3} /^Atoms/{a=$3} /^Optimization :/{c=$3} /^Time/{t=$3; match($0,/Solving: [0-9.]+s/); s=substr($0,RSTART+9,RLENGTH-9)} END{print tag" | rules "r" | atoms "a" | cost "c" | total "t" | solving "s}'; }
sec_ground() {
  grep -v '^ghost(T,C,S)' encodings/ghost/ghost.lp | sed 's/ #show ghost\/3\.//' > $OUT/ghost-noghost.lp
  sed 's#encodings/ghost/ghost.lp#evidence/ghost-noghost.lp#' setting-ghost.lp > $OUT/setting-noghost.lp
  { echo "== ground program size vs horizon, $EX (2 trains, no lengths), --opt-mode=ignore"
  for h in 22 34 50; do $CL setting-ghost.lp $EX -c h=$h --stats --quiet=1 --opt-mode=ignore 2>&1 | stats_line "h=$h"; done
  echo; echo "== what the 148k ground lines at h=34 are made of (lines per head predicate)"
  $CL setting-ghost.lp $EX -c h=34 --text 2>/dev/null > $OUT/ground.txt; echo "total lines: $(wc -l < $OUT/ground.txt)"
  sed -E 's/^[{0-9 ]*([a-z_]+)\(.*/\1/; s/^:-.*/:- (constraint)/; s/^#.*/#directive/' $OUT/ground.txt | grep -E '^[a-z_:#(]' | grep -v '#directive' | sort | uniq -c | sort -rn | head -6
  echo; echo "== same runs, optimised, with and without the display-only ghost/3 rule"
  for h in 34 50; do $CL setting-ghost.lp $EX -c h=$h --stats --quiet=1 2>&1 | stats_line "with ghost/3    h=$h"
                     $CL $OUT/setting-noghost.lp $EX -c h=$h --stats --quiet=1 2>&1 | stats_line "without ghost/3 h=$h"; done
  } | tee $OUT/05_grounding.txt; }

#This section runs a test with the flatland toolkit, building a small environment with 3 trains and 3 cities, and checking 
#that the ghost encoding can solve it and validate the plan. It also runs the toolkit unit tests that is already there.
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
#this section runs a test with six trains, lengths drawn from 4..10, seed 7 
#it compares the results with all lengths set to 1 and real lengths, and also runs a longer test with (horizon)h=70 if SLOW is set to 1.

sec_sixtrain() { mkdir -p $OUT/tk6; ( cd $OUT/tk6 && rm -rf envs config.toml && flaspland init > /dev/null 2>&1
  flaspland build 1 --agents 6 --cities 3 --seed 7 --train-length-range 4 10 > build.log 2>&1 )
  F=$OUT/tk6/envs/lp/env_001--6_3.lp; grep -v '^length' $F > $OUT/nolen6.lp
  { echo "== six trains, lengths drawn from 4..10 (seed 7)"; echo "$(grep -o 'length([0-9],[0-9]*)' $F | tr '\n' ' ')"
  echo "all lengths 1, h=50: $(timeout 250 $CL setting-ghost.lp $OUT/nolen6.lp -c h=50 --quiet=1 2>&1 | grep -E '^(UNSAT|Optimization :)' | head -1)"
  echo "real lengths,   h=50: $(timeout 250 $CL setting-ghost.lp $F -c h=50 --quiet=1 2>&1 | grep -E '^(UNSAT|Optimization :)' | head -1)"
  if [ "${SLOW:-0}" = 1 ]; then echo "real lengths, h=70 (any feasible plan, takes ~2 minutes):"
    timeout 280 $CL setting-ghost.lp $F -c h=70 --quiet=1 --opt-mode=ignore > $OUT/plan6.out 2>&1; grep -E '^(SATIS|UNSAT)' $OUT/plan6.out; $VAL $F $F $OUT/plan6.out | sed -n 1p; fi
  } | tee $OUT/07_six_trains.txt; }