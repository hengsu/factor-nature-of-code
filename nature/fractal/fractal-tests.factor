USING: accessors kernel math math.constants nature.fractal
       nature.vec sequences tools.test ;
IN: nature.fractal.tests

<PRIVATE

: (unit-segment) ( -- seg )
    0.0 0.0 <vec> 90.0 0.0 <vec> <segment> ;

! The book's plant: X -> F+[[X]-X]-F[-FX]+X, F -> FF.
: (plant-rules) ( -- rules )
    { { CHAR: X "F+[[X]-X]-F[-FX]+X" } { CHAR: F "FF" } } ;

PRIVATE>

! Recursive circles: 2^(depth+1)-1 circles.
{ 1 } [ 0.0 0.0 <vec> 10.0 0 recursive-circles length ]
unit-test
{ 7 } [ 0.0 0.0 <vec> 10.0 2 recursive-circles length ]
unit-test
{ 255 } [ 0.0 0.0 <vec> 10.0 7 recursive-circles length ]
unit-test

! Cantor set: 2^depth segments, each len / 3^depth long.
{ 1 } [ 0.0 0.0 90.0 0 cantor-row length ] unit-test
{ 8 } [ 0.0 0.0 90.0 3 cantor-row length ] unit-test
{ 128 } [ 0.0 0.0 90.0 7 cantor-row length ] unit-test
{ 10.0 }
[ 0.0 0.0 90.0 2 cantor-row first dup a>> swap b>> vdist ]
unit-test

! Koch curve: 4^depth segments, endpoints preserved.
{ 1 } [ (unit-segment) 0 koch-curve length ] unit-test
{ 4 } [ (unit-segment) 1 koch-curve length ] unit-test
{ 64 } [ (unit-segment) 3 koch-curve length ] unit-test
{ 256 } [ (unit-segment) 4 koch-curve length ] unit-test
{ 0.0 } [ (unit-segment) 2 koch-curve first a>> x>> ]
unit-test
{ 90.0 } [ (unit-segment) 2 koch-curve last b>> x>> ]
unit-test

! Koch snowflake: 3 * 4^depth segments.
{ 3 } [ 0.0 0.0 <vec> 10.0 0 koch-snowflake length ]
unit-test
{ 192 } [ 0.0 0.0 <vec> 10.0 3 koch-snowflake length ]
unit-test

! Deterministic tree: 2^(depth+1)-1 branches.
{ 1 }
[ 0.0 0.0 <vec> pi neg 2.0 / 10.0 0 0.4 0.7 tree length ]
unit-test
{ 127 }
[ 0.0 0.0 <vec> pi neg 2.0 / 10.0 6 0.4 0.7 tree length ]
unit-test

! Stochastic tree: same branch count, same seed same tree,
! different seed different tree.
{ 127 }
[ 0.0 0.0 <vec> pi neg 2.0 / 10.0 6 42 stochastic-tree
  length ] unit-test
{ t }
[ 0.0 0.0 <vec> pi neg 2.0 / 10.0 5 42 stochastic-tree
  last b>> x>>
  0.0 0.0 <vec> pi neg 2.0 / 10.0 5 42 stochastic-tree
  last b>> x>> = ] unit-test
{ f }
[ 0.0 0.0 <vec> pi neg 2.0 / 10.0 5 42 stochastic-tree
  last b>> x>>
  0.0 0.0 <vec> pi neg 2.0 / 10.0 5 7 stochastic-tree
  last b>> x>> = ] unit-test

! L-system expansion: characters without rules pass through.
{ "FF" } [ "F" (plant-rules) 1 l-expand ] unit-test
{ "F+[[X]-X]-F[-FX]+X" } [ "X" (plant-rules) 1 l-expand ]
unit-test
{ 18 } [ "X" (plant-rules) 1 l-expand length ] unit-test
{ 89 } [ "X" (plant-rules) 2 l-expand length ] unit-test
{ 379 } [ "X" (plant-rules) 3 l-expand length ] unit-test

! Turtle interpretation: F draws, brackets restore state.
{ 3 }
[ "F[+F]F" 0.0 0.0 <vec> 0.0 10.0 pi 2.0 / l-segments
  length ] unit-test
{ 18 }
[ "X" (plant-rules) 2 l-expand 0.0 0.0 <vec>
  pi neg 2.0 / 4.0 0.44 l-segments length ] unit-test
