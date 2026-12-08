#include "encodings/aux/aux.lp".
#include "encodings/translations/subnodes.lp".
#include "encodings/ghost/ghost-flatland.lp".
#include "encodings/ghost/ghost.lp".
#include "encodings/ghost/ghost-head.lp".
#include "encodings/actions/drive-to-actions.lp".
drive(Z,C,S) :- hd(Z,C,_,S).
