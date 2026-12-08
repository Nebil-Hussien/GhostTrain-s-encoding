% ghost-head-pruned.lp -- same choice, but a head state is only allowed if the train can still
% reach its target in time. Needs dist(T,C,D,N) = fewest head moves from state (C,D) to the target
% of train T (made by tools/dist.py). Earliest possible arrival = E + K + N must not exceed h.
% Sound: every move costs one time step, so a state that misses h can never lead to arrival.
1 { head(T,K+1,C2,D2) : trans(C,D,C2,D2), dist(T,C2,D2,N), K+1+N+E <= h } 1 :-
    go(T,S), mv(T,S,K), head(T,K,C,D), ready(T,E).
