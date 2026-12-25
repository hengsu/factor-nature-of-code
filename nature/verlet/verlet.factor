! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays combinators kernel locals math
       math.functions math.order nature.random nature.vec sequences ;
IN: nature.verlet

! Chapter 6, Physics Libraries: the Toxiclibs side of the book,
! reimplemented in Factor. Verlet particles (position plus
! previous position; velocity is implicit), distance constraints
! solved by relaxation, pinned points, gravity, bounds, and
! simple circle collision between particles of one body.
! No rigid-body rotation or polygon collision (the Matter.js
! side), and no external library. Pure model; drawing lives in
! the viewer.

CONSTANT: verlet-gravity 0.35
CONSTANT: verlet-damping 0.99
CONSTANT: relax-iterations 10
CONSTANT: bound-width 960.0
CONSTANT: bound-height 540.0

TUPLE: vparticle pos prev pinned? radius ;
:: <vparticle> ( pos pinned? radius -- p )
    pos pos pinned? radius vparticle boa ;

TUPLE: vconstraint a b rest stiffness ;
: <constraint> ( a b rest stiffness -- c ) vconstraint boa ;

! gravity-scale 0 makes a free-floating body (force-directed
! cluster); wind is the amplitude of a sinusoidal sideways force.
TUPLE: vbody particles constraints gravity-scale wind ;
: <body> ( particles constraints gravity-scale wind -- b )
    vbody boa ;

<PRIVATE

! x' = x + (x - x_prev) * damping + force
:: (integrate) ( p f -- p' )
    p pinned?>> [ p ] [
        p pos>> p prev>> v- verlet-damping v* :> vel
        p clone p pos>> >>prev
        p pos>> vel v+ f v+ >>pos
    ] if ;

:: (body-force) ( b frame -- f )
    b wind>> frame 0.05 * sin *
    verlet-gravity b gravity-scale>> * <vec> ;

:: (clamp-axis) ( x low high -- x' ) x low max high min ;

:: (clamp-particle) ( p -- p' )
    p pinned?>> [ p ] [
        p clone
        p pos>> x>> p radius>> bound-width p radius>> -
        (clamp-axis)
        p pos>> y>> p radius>> bound-height p radius>> -
        (clamp-axis) <vec> >>pos
    ] if ;

! Move a particle by delta unless pinned; returns the new array.
:: (move) ( particles i delta -- particles' )
    i particles nth :> p
    p pinned?>> [ particles ] [
        particles clone :> ps
        p clone p pos>> delta v+ >>pos i ps set-nth
        ps
    ] if ;

! One relaxation pass over one constraint: pull the pair toward
! the rest length, splitting the correction by pinned status.
:: (relax-one) ( particles c -- particles' )
    c a>> particles nth :> pa
    c b>> particles nth :> pb
    pb pos>> pa pos>> v- :> delta
    delta vmag :> dist
    dist 0.0001 < [ particles ] [
        delta dist v/ :> dir
        dist c rest>> - c stiffness>> * :> err
        {
            { [ pa pinned?>> pb pinned?>> and ] [ particles ] }
            { [ pa pinned?>> ]
              [ particles c b>> dir err neg v* (move) ] }
            { [ pb pinned?>> ]
              [ particles c a>> dir err v* (move) ] }
            [ particles c a>> dir err 2.0 / v* (move)
              c b>> dir err -2.0 / v* (move) ]
        } cond
    ] if ;

:: (relax) ( particles constraints n -- particles' )
    n 0 = [ particles ] [
        particles constraints
        [ (relax-one) ] each
        constraints n 1 - (relax)
    ] if ;

! Circle collision: overlapping pair pushed apart to touching.
:: (collide-pair) ( particles i j -- particles' )
    i particles nth :> pa
    j particles nth :> pb
    pb pos>> pa pos>> v- :> delta
    delta vmag :> dist
    pa radius>> pb radius>> + :> min-dist
    dist min-dist >= dist 0.0001 < or [ particles ] [
        delta dist v/ :> dir
        min-dist dist - :> overlap
        {
            { [ pa pinned?>> pb pinned?>> and ] [ particles ] }
            { [ pa pinned?>> ]
              [ particles j dir overlap v* (move) ] }
            { [ pb pinned?>> ]
              [ particles i dir overlap neg v* (move) ] }
            [ particles i dir overlap -2.0 / v* (move)
              j dir overlap 2.0 / v* (move) ]
        } cond
    ] if ;

:: (collide-from) ( particles i -- particles' )
    particles length i 1 + - <iota> [ i 1 + + ] map
    particles [| acc j | acc i j (collide-pair) ] reduce ;

:: (collide) ( particles -- particles' )
    particles length <iota> particles
    [ (collide-from) ] reduce ;

PRIVATE>

! One step: integrate, relax constraints, collide, clamp.
:: step-body ( b frame -- b' )
    b frame (body-force) :> f
    b particles>> [ f (integrate) ] map
    b constraints>> relax-iterations (relax)
    (collide) [ (clamp-particle) ] map :> particles'
    b clone particles' >>particles ;

:: simulate-body ( n b -- bodies )
    n 0 <= [ { } ] [
        b 0 step-body :> next
        n 1 - next simulate-body next prefix
    ] if ;

! --- demo bodies (book equivalents) ---

<PRIVATE

:: (grid-index) ( cols row col -- i ) row cols * col + ;

! Cloth: cols x rows grid, top row pinned, structural links.
:: (cloth-particles) ( cols rows origin spacing -- particles )
    rows <iota> [| row |
        cols <iota> [| col |
            origin col spacing * row spacing * <vec> v+
            row 0 = 5.0 <vparticle>
        ] map
    ] map concat ;

:: (cloth-links) ( cols rows spacing -- constraints )
    rows <iota> [| row |
        cols <iota> [| col |
            col 1 + cols <
            [ cols row col (grid-index)
              cols row col 1 + (grid-index)
              spacing 1.0 <constraint> ] [ f ] if
            row 1 + rows <
            [ cols row col (grid-index)
              cols row 1 + col (grid-index)
              spacing 1.0 <constraint> ] [ f ] if
            2array
        ] map
    ] map concat concat [ ] filter ;

PRIVATE>

: cloth-body ( -- body )
    12 8 60.0 50.0 <vec> 28.0 (cloth-particles)
    12 8 28.0 (cloth-links) 1.0 0.06 <body> ;

<PRIVATE

! Bridge: a chain pinned at both ends, with a heavier middle
! (larger radius) so it sags; diagonal stays to two towers.
:: (bridge-particles) ( -- particles )
    17 <iota> [| i |
        540.0 i 22.0 * + 150.0 <vec>
        i 0 = i 16 = or
        i 8 = 16.0 7.0 ? <vparticle>
    ] map ;

: (bridge-links) ( -- constraints )
    16 <iota> [| i | i i 1 + 22.0 1.0 <constraint> ] map ;

PRIVATE>

: bridge-body ( -- body )
    (bridge-particles) (bridge-links) 1.0 0.0 <body> ;

<PRIVATE

! Soft blob: ring of particles with spokes to a center particle
! and skip-one chords for shape retention. Index 0 is center.
:: (blob-particles) ( center radius n -- particles )
    center f 8.0 <vparticle> 1array
    n <iota> [| i |
        radius i n / 6.283185307179586 * polar center v+
        f 9.0 <vparticle>
    ] map append ;

:: (blob-links) ( radius n -- constraints )
    n <iota> [| i |
        i 1 + i 1 + n mod 1 + radius 1.0 <constraint>
        0 i 1 + radius 1.0 <constraint>
        i 1 + i 2 + n mod 1 +
        54.0 0.7 <constraint> 3array
    ] map concat ;

PRIVATE>

: blob-body ( -- body )
    210.0 330.0 <vec> 62.0 14 (blob-particles)
    62.0 14 (blob-links) 1.0 0.0 <body> ;

<PRIVATE

! Force-directed cluster: nodes start at seeded random spots in
! a box, springs link a ring plus chords, circle collision
! (radius 16) supplies repulsion, no gravity.
:: (cluster-particles) ( n state acc -- particles )
    n 0 = [ acc ] [
        state 560.0 880.0 rand-range :> ( s1 x )
        s1 300.0 480.0 rand-range :> ( s2 y )
        n 1 - s2 acc x y <vec> f 16.0 <vparticle> suffix
        (cluster-particles)
    ] if ;

:: (cluster-links) ( n -- constraints )
    n <iota> [| i |
        i i 1 + n mod 90.0 0.08 <constraint>
        i i 5 + n mod 130.0 0.05 <constraint> 2array
    ] map concat ;

PRIVATE>

:: cluster-body ( seed -- body )
    18 seed { } (cluster-particles)
    18 (cluster-links) 0.0 0.0 <body> ;

! The four demo bodies, in viewer order.
:: demo-bodies ( seed -- bodies )
    cloth-body bridge-body blob-body seed cluster-body 4array ;
