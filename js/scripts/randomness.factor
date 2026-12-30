! Randomness (chapter 0), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a walker is { x y kind tx ty },
! kind 0 = uniform, 1 = gaussian, 2 = perlin-ish value noise.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions math.order sequences
       sequences.generalizations ;
IN: nature.script.randomness

! ---- parameters (edit me) ----
: step-size ( -- x ) 3.0 ;
: walker-count ( -- n ) 24 ;
: gaussian-spread ( -- x ) 1.6 ;
: noise-step ( -- x ) 0.01 ;
: world-width ( -- x ) 960.0 ;
: world-height ( -- x ) 540.0 ;
: seed-value ( -- n ) 42 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;

! Box-Muller: a pair of standard gaussian values.
:: gauss-pair ( rng -- a b )
    rng rand-next 0.000000001 max log -2.0 * sqrt :> r
    rng 0.0 2pi rand-range :> theta
    r theta cos * r theta sin * ;

! Smooth 1D value noise: hashed lattice, smoothstep blend.
:: hash1 ( n -- x )
    n 2654435761 * 4294967296 mod 4294967296.0 / >float ;
:: noise1 ( t -- x )
    t floor :> i
    t i - :> u
    u u * 3.0 2.0 u * - * :> s
    i hash1 1.0 s - * i 1 + hash1 s * + ;

:: random-walker ( rng idx -- walker )
    rng 0.0 world-width rand-range
    rng 0.0 world-height rand-range
    idx 3 mod
    rng 0.0 100.0 rand-range
    rng 0.0 100.0 rand-range
    5 narray ;

! State is { walkers rng frame }; the Space keeps it between
! frames and calls step-randomness once per frame.
:: initial-randomness ( seed -- state )
    seed make-rng :> rng
    walker-count <iota> [| i | rng i random-walker ] map
    rng 0 3array ;

:: walker-step ( w rng -- dx dy )
    w third 0 = [
        rng -1.0 1.0 rand-range step-size *
        rng -1.0 1.0 rand-range step-size *
    ] [
        w third 1 = [
            rng gauss-pair
            gaussian-spread step-size * * swap
            gaussian-spread step-size * * swap
        ] [
            w 3 swap nth noise1 0.5 - 4.0 * step-size *
            w 4 swap nth noise1 0.5 - 4.0 * step-size *
        ] if
    ] if ;

:: step-walker ( w rng -- w' )
    w rng walker-step :> ( dx dy )
    w first dx + 0.0 world-width clamp
    w second dy + 0.0 world-height clamp
    w third
    w 3 swap nth noise-step +
    w 4 swap nth noise-step +
    5 narray ;

:: step-randomness ( state -- state' )
    state second :> rng
    state first [ rng step-walker ] map
    rng state third 1 + 3array ;
