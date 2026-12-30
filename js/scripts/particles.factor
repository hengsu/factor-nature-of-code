! Particles under forces (chapters 2 and 4), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a particle is { x y vx vy life }.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions sequences sequences.generalizations ;
IN: nature.script.particles

! ---- parameters (edit me) ----
: gravity ( -- x ) 0.045 ;
: wind-strength ( -- x ) 0.012 ;
: emit-count ( -- n ) 4 ;
: seed-value ( -- n ) 42 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;

:: random-particle ( rng -- particle )
    rng -0.35 0.35 rand-range :> spread
    rng 3.0 6.0 rand-range :> speed
    rng 80.0 140.0 rand-range :> life
    480.0 505.0
    speed pi 2.0 / neg spread + cos *
    speed pi 2.0 / neg spread + sin *
    life 5 narray ;

! Wind sways slowly; gravity pulls down (chapter 2).
:: particle-force ( frame -- fx fy )
    frame 45.0 / sin wind-strength * gravity ;

:: step-particle ( p frame -- p' )
    frame particle-force :> ( fx fy )
    p third fx + :> vx
    p fourth fy + :> vy
    p first vx + p second vy + vx vy
    p 4 swap nth 1.0 - 5 narray ;

! State is { particles rng frame }; the Space keeps it between
! frames and calls step-particles once per frame.
:: initial-state ( seed -- state )
    { } seed make-rng 0 3array ;

:: step-particles ( state -- state' )
    state second :> rng
    state third :> frame
    emit-count <iota> [ drop rng random-particle ] map :> fresh
    state first fresh append
    [ frame step-particle ] map
    [ 4 swap nth 0.0 > ] filter
    rng frame 1 + 3array ;
