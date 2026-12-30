! Physics libraries (chapter 6), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a particle is
! { x y prev-x prev-y pinned inv-mass }, a link is
! { a b rest stiffness }, a body is
! { particles links gravity-scale wind }, and the state is
! { bodies frame }. Particles are mutated in place (set-nth),
! which keeps one step inside a frame in the interpreter;
! re-running the script rebuilds the initial state.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions math.order sequences
       sequences.generalizations ;
IN: nature.script.verlet

! ---- parameters (edit me) ----
: cloth-width ( -- n ) 12 ;        ! columns of cloth particles
: cloth-height ( -- n ) 8 ;        ! rows of cloth particles
: cloth-spacing ( -- x ) 28.0 ;
: gravity ( -- x ) 0.35 ;
: wind ( -- x ) 0.06 ;             ! sideways force on the cloth
: constraint-iterations ( -- n ) 3 ;
: damping ( -- x ) 0.99 ;
: world-width ( -- x ) 960.0 ;
: world-height ( -- x ) 540.0 ;

! ---- particles and links ----
:: make-particle ( x y pinned inv-mass -- p )
    x y x y pinned inv-mass 6 narray ;

:: particle-dist ( a b -- d )
    a first b first - sq a second b second - sq + sqrt ;

! A link whose rest length is the initial distance, so every
! body starts exactly at rest.
:: make-link ( particles a b stiffness -- link )
    a b a particles nth b particles nth particle-dist
    stiffness 4array ;

! ---- demo bodies ----
:: cloth-particles ( -- particles )
    cloth-height <iota> [| row |
        cloth-width <iota> [| col |
            60.0 col cloth-spacing * +
            50.0 row cloth-spacing * +
            row 0 = [ 1 0.0 ] [ 0 1.0 ] if
            make-particle
        ] map
    ] map concat ;

:: grid-index ( row col -- i ) row cloth-width * col + ;

:: cloth-links ( particles -- links )
    cloth-height <iota> [| row |
        cloth-width <iota> [| col |
            col 1 + cloth-width < [
                particles row col grid-index
                row col 1 + grid-index 1.0 make-link
            ] [ f ] if
            row 1 + cloth-height < [
                particles row col grid-index
                row 1 + col grid-index 1.0 make-link
            ] [ f ] if
            2array
        ] map
    ] map concat concat [ ] filter ;

: cloth-body ( -- body )
    cloth-particles dup cloth-links 1.0 wind 4array ;

! Bridge: a chain pinned at both ends; the heavy middle
! particle (small inverse mass) makes it sag.
:: bridge-particles ( -- particles )
    17 <iota> [| i |
        540.0 i 22.0 * + 150.0
        i 0 = i 16 = or [ 1 0.0 ] [
            0 i 8 = [ 0.25 ] [ 1.0 ] if
        ] if
        make-particle
    ] map ;

:: bridge-links ( particles -- links )
    16 <iota> [| i | particles i i 1 + 1.0 make-link ] map ;

: bridge-body ( -- body )
    bridge-particles dup bridge-links 1.0 0.0 4array ;

! Soft blob: ring plus spokes to a centre particle and
! skip-one chords. Index 0 is the centre.
: blob-count ( -- n ) 14 ;
: blob-radius ( -- x ) 62.0 ;

:: blob-particles ( -- particles )
    210.0 330.0 0 1.0 make-particle 1array
    blob-count <iota> [| i |
        i 2pi * blob-count / >float :> angle
        210.0 blob-radius angle cos * +
        330.0 blob-radius angle sin * +
        0 1.0 make-particle
    ] map append ;

:: blob-links ( particles -- links )
    blob-count <iota> [| i |
        particles i 1 + i 1 + blob-count mod 1 + 1.0 make-link
        particles 0 i 1 + 1.0 make-link
        particles i 1 + i 2 + blob-count mod 1 + 0.7 make-link
        3array
    ] map concat ;

: blob-body ( -- body )
    blob-particles dup blob-links 1.0 0.0 4array ;

! State for the Space: { bodies frame }. The seed is accepted
! for a uniform interface; these bodies are deterministic
! without random input.
:: initial-verlet ( seed -- state )
    seed drop
    cloth-body bridge-body blob-body 3array 0 2array ;

! ---- one step: integrate, relax constraints, clamp ----
:: integrate-particle ( p fx fy -- )
    p 4 swap nth 0 = [
        p first :> x  p second :> y
        x x p third - damping * + fx + 0 p set-nth
        y y p fourth - damping * + fy + 1 p set-nth
        x 2 p set-nth
        y 3 p set-nth
    ] when ;

:: move-particle ( p dx dy -- )
    p first dx + 0 p set-nth
    p second dy + 1 p set-nth ;

! Pull a linked pair toward its rest length, splitting the
! correction by inverse mass (pinned particles have 0).
:: relax-link ( particles link -- )
    link first particles nth :> a
    link second particles nth :> b
    a 5 swap nth b 5 swap nth + :> inv-sum
    inv-sum 0.0 > [
        b first a first - :> dx
        b second a second - :> dy
        dx sq dy sq + sqrt :> dist
        dist 0.0001 > [
            dist link third - link fourth * dist / :> scale
            a dx scale * a 5 swap nth inv-sum / * 
              dy scale * a 5 swap nth inv-sum / * move-particle
            b dx scale * b 5 swap nth inv-sum / * neg
              dy scale * b 5 swap nth inv-sum / * neg move-particle
        ] when
    ] when ;

:: clamp-particle ( p -- )
    p first 5.0 max world-width 5.0 - min 0 p set-nth
    p second 5.0 max world-height 5.0 - min 1 p set-nth ;

:: step-body ( body frame -- )
    body fourth frame 0.05 * sin * :> fx
    gravity body third * :> fy
    body first [ fx fy integrate-particle ] each
    constraint-iterations [
        body second [ body first swap relax-link ] each
    ] times
    body first [ clamp-particle ] each ;

! One simulation step: the Space calls this every frame.
:: step-verlet ( state -- state' )
    state first [ state second step-body ] each
    state second 1 + 1 state set-nth
    state ;
