% Bridge: repo Flatland facts -> ghost.lp interface
trans(C,D,C2,D2) :- edge((X,Y,D),(X2,Y2,D2)), C=(X,Y), C2=(X2,Y2).
train(T)   :- start(T,_,_,_).
start(T,C,D) :- start(T,C,_,D).
ready(T,E)   :- start(T,_,E,_).
target(T,C)  :- end(T,C,_).
len(T,L) :- length(T,L).                % optional input length/2
len(T,1) :- train(T), not length(T,_).  % default: standard Flatland
