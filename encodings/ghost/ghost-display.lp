% ghost-display.lp -- optional: the ghost wagons as atoms, only for display and animation.
% Not needed by the model or the validator; it roughly doubles the ground program, so leave it out of normal runs.
ghost(T,C,S) :- occ(T,C,S), not tail(T,C,S), mv(T,S,K), not hcell(T,K,C).
#show ghost/3.
