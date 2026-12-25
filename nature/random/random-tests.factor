USING: accessors kernel locals math nature.random nature.vec
       sequences tools.test ;
IN: nature.random.tests

<PRIVATE

:: (uniforms-ok?) ( n state -- ? )
    n 0 = [ t ] [
        state rand01 :> ( s x )
        x 0.0 >= x 1.0 < and
        [ n 1 - s (uniforms-ok?) ] [ f ] if
    ] if ;

:: (range-ok?) ( n state -- ? )
    n 0 = [ t ] [
        state -3.0 3.0 rand-range :> ( s x )
        x -3.0 >= x 3.0 < and
        [ n 1 - s (range-ok?) ] [ f ] if
    ] if ;

:: (gaussians) ( n state acc -- seq )
    n 0 = [ acc ] [
        state rand-gaussian :> ( s z )
        n 1 - s acc z suffix (gaussians)
    ] if ;

: (mean) ( seq -- x ) dup sum swap length / ;

: (variance) ( seq -- x ) [ sq ] map (mean) ;

PRIVATE>

! Determinism: same seed, same first value.
{ t } [ 42 rand01 nip 42 rand01 nip = ] unit-test

! Uniform values stay in [0, 1); rand-range respects its bounds.
{ t } [ 1000 42 (uniforms-ok?) ] unit-test
{ t } [ 500 7 (range-ok?) ] unit-test

! Gaussian sample: mean near 0, variance near 1 (seed fixed).
{ t } [ 4000 42 { } (gaussians) (mean) abs 0.08 < ] unit-test
{ t } [
    4000 42 { } (gaussians) (variance) dup 0.85 > swap 1.15 < and
] unit-test

! Noise is bounded and continuous.
{ t } [ 200 <iota> [ 0.37 * 42 noise1 abs 1.2 < ] all? ] unit-test
{ t } [
    200 <iota> [ 0.31 * dup 0.29 * 42 noise2 abs 1.2 < ] all?
] unit-test
{ t } [ 3.25 42 noise1 3.251 42 noise1 - abs 0.01 < ] unit-test
{ t } [
    3.25 4.5 42 noise2 3.251 4.5 42 noise2 - abs 0.01 <
] unit-test

! Walkers move, and the Perlin walker ignores the rng state.
{ t } [
    240.0 270.0 <vec> "uniform" initial-walker 42 42 step-walker
    nip pos>> 240.0 270.0 <vec> vdist 0.0 >
] unit-test
{ t } [
    240.0 270.0 <vec> "perlin" initial-walker 42 42 step-walker
    nip pos>> x>>
    240.0 270.0 <vec> "perlin" initial-walker 99 42 step-walker
    nip pos>> x>> =
] unit-test
