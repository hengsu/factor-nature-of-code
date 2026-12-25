USING: accessors arrays kernel locals math nature.vec nature.verlet
       sequences tools.test ;
IN: nature.verlet.tests

<PRIVATE

! Two free particles 100 apart, linked with rest length 50.
: (pair-body) ( -- b )
    400.0 200.0 <vec> f 5.0 <vparticle>
    500.0 200.0 <vec> f 5.0 <vparticle> 2array
    0 1 50.0 1.0 <constraint> 1array 0.0 0.0 <body> ;

:: (pair-distance) ( b -- d )
    b particles>> first pos>>
    b particles>> second pos>> vdist ;

: (steps) ( b n -- b' ) [ 0 step-body ] times ;

PRIVATE>

! Constraint pulls the pair to (near) its rest length.
{ t } [ (pair-body) 30 (steps) (pair-distance) 50.0 - abs 1.0 < ]
unit-test

! A pinned particle never moves, even under gravity.
{ t } [
    cloth-body 120 (steps) particles>> first pos>>
    dup x>> 60.0 = swap y>> 50.0 = and
] unit-test

! Gravity makes a free particle fall.
{ t } [
    480.0 100.0 <vec> f 5.0 <vparticle> 1array { } 1.0 0.0
    <body> 30 (steps) particles>> first pos>> y>> 150.0 >
] unit-test

! Bounds keep particles inside the world.
{ t } [
    blob-body 600 (steps) particles>>
    [ pos>> dup x>> 0.0 >= swap dup y>> 0.0 >=
      swap y>> 540.0 <= and and ] all?
] unit-test

! Overlapping circles are pushed apart to touching.
{ t } [
    400.0 200.0 <vec> f 20.0 <vparticle>
    410.0 200.0 <vec> f 20.0 <vparticle> 2array
    { } 0.0 0.0 <body> 5 (steps) (pair-distance) 39.0 >
] unit-test

! Demo bodies have the expected particle counts.
{ { 96 17 15 18 } }
[ 42 demo-bodies [ particles>> length ] map ] unit-test

! Determinism: same seed, same positions after 120 steps.
{ t } [
    42 cluster-body 120 (steps) particles>> [ pos>> x>> ] map
    42 cluster-body 120 (steps) particles>> [ pos>> x>> ] map =
] unit-test

! Bridge middle sags below its pinned ends.
{ t } [
    bridge-body 300 (steps) particles>> 8 swap nth pos>> y>>
    175.0 >
] unit-test
