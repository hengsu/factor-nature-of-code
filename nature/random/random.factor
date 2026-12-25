! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors combinators kernel locals math math.constants
       math.functions math.order nature.vec sequences ;
IN: nature.random

! Chapter 0, Randomness: seeded randomness, Gaussian distribution,
! Perlin (gradient) noise, and random walkers. Deterministic by
! design: the same seed always produces the same world.

<PRIVATE

! Linear congruential generator (same constants as nature.sim).
: (lcg-next) ( state -- state' )
    1103515245 * 12345 + 2147483648 mod ;

! Integer hash of a lattice point, for noise gradients.
:: (hash2) ( ix iy seed -- n )
    ix 374761393 * iy 668265263 * + seed 1442695041 * +
    2147483648 mod abs ;

! Fade curve 6t^5 - 15t^4 + 10t^3, zero slope at both ends.
:: (fade) ( t -- u )
    t t * t * :> t3
    t3 t * :> t4
    t4 t * 6.0 * t4 15.0 * - t3 10.0 * + ;

:: (lerp) ( a b t -- x ) a b a - t * + ;

! Gradient at a lattice point: a unit vector at a hashed angle.
:: (gradient) ( ix iy seed -- v )
    ix iy seed (hash2) 2147483648.0 / 2pi * :> angle
    1.0 angle polar ;

PRIVATE>

! Next uniform value in [0, 1) and the advanced state.
:: rand01 ( state -- state' x )
    state (lcg-next) :> s
    s s 2147483648.0 / ;

! Next uniform value in [lo, hi).
:: rand-range ( state lo hi -- state' x )
    state rand01 :> ( s u )
    s lo hi lo - u * + ;

! Standard normal value by the Box-Muller transform:
! z = sqrt(-2 ln u1) cos(2 pi u2).
:: rand-gaussian ( state -- state' z )
    state rand01 :> ( s1 u1 )
    s1 rand01 :> ( s2 u2 )
    s2 -2.0 u1 0.0000001 max log * sqrt
    2pi u2 * cos * ;

! 1D gradient noise at x, roughly in [-1, 1], smooth everywhere.
:: noise1 ( x seed -- n )
    x floor :> ix
    x ix - :> t
    ix >integer 0 seed (gradient) x>> t * :> g0
    ix 1.0 + >integer 0 seed (gradient) x>> t 1.0 - * :> g1
    g0 g1 t (fade) (lerp) 2.0 * ;

! 2D gradient noise at (x, y), roughly in [-1, 1].
:: noise2 ( x y seed -- n )
    x floor :> ix
    y floor :> iy
    x ix - :> tx
    y iy - :> ty
    ix >integer iy >integer seed (gradient)
    tx ty <vec> vdot :> g00
    ix 1.0 + >integer iy >integer seed (gradient)
    tx 1.0 - ty <vec> vdot :> g10
    ix >integer iy 1.0 + >integer seed (gradient)
    tx ty 1.0 - <vec> vdot :> g01
    ix 1.0 + >integer iy 1.0 + >integer seed (gradient)
    tx 1.0 - ty 1.0 - <vec> vdot :> g11
    g00 g10 tx (fade) (lerp) :> top
    g01 g11 tx (fade) (lerp) :> bottom
    top bottom ty (fade) (lerp) 1.41421356 * ;

! A walker: position plus the noise coordinates it samples.
! kind is "uniform", "gaussian", or "perlin".
TUPLE: walker pos kind noise-x noise-y ;
: <walker> ( pos kind noise-x noise-y -- w ) walker boa ;

:: initial-walker ( pos kind -- w ) pos kind 0.0 100.0 <walker> ;

<PRIVATE

:: (uniform-step) ( w state -- state' w' )
    state -3.0 3.0 rand-range :> ( s1 dx )
    s1 -3.0 3.0 rand-range :> ( s2 dy )
    s2 w clone w pos>> dx dy <vec> v+ >>pos ;

:: (gaussian-step) ( w state -- state' w' )
    state rand-gaussian :> ( s1 zx )
    s1 rand-gaussian :> ( s2 zy )
    s2 w clone w pos>> zx 2.2 * zy 2.2 * <vec> v+ >>pos ;

! Perlin walker: velocity from noise, so the path curves smoothly.
:: (perlin-step) ( w state seed -- state' w' )
    w noise-x>> 0.008 + :> nx
    w noise-y>> 0.008 + :> ny
    nx seed noise1 3.2 * ny seed noise1 3.2 * <vec> :> vel
    state w clone vel w pos>> v+ >>pos nx >>noise-x ny >>noise-y ;

PRIVATE>

! Advance a walker one step; the seed feeds the Perlin walker.
:: step-walker ( w state seed -- state' w' )
    w kind>> {
        { "uniform" [ w state (uniform-step) ] }
        { "gaussian" [ w state (gaussian-step) ] }
        { "perlin" [ w state seed (perlin-step) ] }
    } case ;
