USING: kernel math nature.cellular sequences tools.test ;
IN: nature.cellular.tests

<PRIVATE

: (blinker) ( -- grid )
    { { 0 0 0 0 0 } { 0 0 1 0 0 } { 0 0 1 0 0 }
      { 0 0 1 0 0 } { 0 0 0 0 0 } } ;

: (block) ( -- grid )
    { { 0 0 0 0 } { 0 1 1 0 } { 0 1 1 0 } { 0 0 0 0 } } ;

: (glider) ( -- grid )
    { { 0 1 0 0 0 0 } { 0 0 1 0 0 0 } { 1 1 1 0 0 0 }
      { 0 0 0 0 0 0 } { 0 0 0 0 0 0 } { 0 0 0 0 0 0 } } ;

PRIVATE>

! Rule bits: rule 30 = 00011110, rule 90 = 01011010.
{ 1 } [ 30 4 rule-bit ] unit-test
{ 0 } [ 30 7 rule-bit ] unit-test
{ 1 } [ 90 3 rule-bit ] unit-test
{ 0 } [ 110 0 rule-bit ] unit-test

! Rule 90 from a single seed: two neighbours light up.
{ { 0 0 1 0 1 0 0 } }
[ { 0 0 0 1 0 0 0 } 90 step-row ] unit-test

! Toroidal row: a seed at the edge wraps to the other side.
{ { 0 1 0 0 0 0 1 } }
[ { 1 0 0 0 0 0 0 } 90 step-row ] unit-test

! History includes the initial row and has the asked length.
{ 180 } [ 161 single-seed-row 30 180 elementary-history length ]
unit-test
{ 1 } [ 161 single-seed-row 110 10 elementary-history first sum ]
unit-test

! Blinker oscillates with period 2.
{ t } [ (blinker) step-life step-life (blinker) = ] unit-test
{ 3 } [ (blinker) step-life population ] unit-test

! Block is a still life.
{ t } [ (block) step-life (block) = ] unit-test

! Glider keeps 5 cells and moves one step diagonally in 4 gens.
{ 5 } [ (glider) 5 life-history last population ] unit-test
{ t } [
    (glider) 5 life-history last
    { { 0 0 0 0 0 0 } { 0 0 1 0 0 0 } { 0 0 0 1 0 0 }
      { 0 1 1 1 0 0 } { 0 0 0 0 0 0 } { 0 0 0 0 0 0 } } =
] unit-test

! Neighbour count wraps around the torus corners.
{ 2 } [ { { 1 0 1 } { 0 0 0 } { 1 0 0 } } 0 0 life-neighbors ]
unit-test

! Seeded soup: deterministic, population within bounds.
{ t } [
    80 90 0.18 42 random-life
    80 90 0.18 42 random-life =
] unit-test
{ t } [
    80 90 0.18 42 random-life 270 life-history
    [ population dup 0 > swap 7200 < and ] all?
] unit-test

! Noisy variation is deterministic for a fixed state.
{ t } [
    20 10 0.2 42 random-life 42 0.01 step-life-noisy nip
    20 10 0.2 42 random-life 42 0.01 step-life-noisy nip =
] unit-test

! Hex export: four cells per digit, zero-padded at the end.
{ "b1" } [ { 1 0 1 1 0 0 0 1 } row>hex ] unit-test
{ "a" } [ { 1 0 1 } row>hex ] unit-test
