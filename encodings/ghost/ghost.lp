% ghost.lp -- head + ghost wagons + tail (Topic #3 concept), core model
% Use together with ONE head file (ghost-head.lp or ghost-head-pruned.lp); ghost-display.lp is optional.
% Only the head decides. Body = the L most recent distinct cells the head entered.
% Input: train/1, start(T,C,D), ready(T,E), target(T,C), len(T,L), trans(C,D,C2,D2)
#const h = 34.
time(0..h).

% ---- head: the only decisions --------------------------------------
head(T,0,C,D) :- start(T,C,D).                     % move index 0 = spawn cell
{ go(T,S) } :- train(T), ready(T,E), time(S), S >= E, S < h, not arrived(T,S).
mv(T,0,0) :- train(T).                             % moves made by time S
mv(T,S+1,K+1) :- mv(T,S,K), go(T,S).
mv(T,S+1,K)   :- mv(T,S,K), not go(T,S), time(S+1).
% (the choice of the next head state lives in ghost-head.lp or ghost-head-pruned.lp)
hcell(T,J,C) :- head(T,J,C,_).

% ---- arrival: head reaches target; train still occupies THAT step, gone after
arrived(T,S)   :- mv(T,S,K), head(T,K,C,_), target(T,C).
arrived(T,S+1) :- arrived(T,S), time(S+1).
gone(T,S)      :- arrived(T,S-1).
:- train(T), not arrived(T,h).

% ---- derived body: head, ghost wagons, tail --------------------------
on(T,S) :- ready(T,E), time(S), S >= E, not gone(T,S).
occ(T,C,S)   :- on(T,S), mv(T,S,K), len(T,L), hcell(T,J,C), J >= K-L+1, J <= K.
tail(T,C,S)  :- on(T,S), mv(T,S,K), len(T,L), hcell(T,K-L+1,C).
hd(T,C,D,S)  :- on(T,S), mv(T,S,K), head(T,K,C,D).

% ---- constraints -----------------------------------------------------
:- occ(T1,C,S), occ(T2,C,S), T1 < T2.                         % no shared cell
:- on(T,S), mv(T,S,K), len(T,L), hcell(T,J1,C), hcell(T,J2,C),% no self-collision
   J1 < J2, J1 >= K-L+1, J2 <= K.
hpos(T,C,S) :- hd(T,C,_,S).                                   % head swap (needed for L=1)
:- hpos(T1,C1,S), hpos(T1,C2,S+1), hpos(T2,C2,S), hpos(T2,C1,S+1), T1 < T2, C1 != C2.

#minimize { 1,T,S : train(T), time(S), not arrived(T,S) }.
#show hd/4. #show occ/3. #show tail/3.
