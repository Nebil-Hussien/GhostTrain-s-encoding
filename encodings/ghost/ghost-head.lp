% ghost-head.lp -- the only free choice besides go/2: which allowed transition the head takes.
1 { head(T,K+1,C2,D2) : trans(C,D,C2,D2) } 1 :- go(T,S), mv(T,S,K), head(T,K,C,D).
