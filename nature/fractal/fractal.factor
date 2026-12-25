! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays assocs combinators grouping kernel
       locals math math.constants math.functions nature.random
       nature.vec sequences strings ;
IN: nature.fractal

! Chapter 8, Fractals: recursion, the Cantor set, the Koch
! curve and snowflake, recursive trees (deterministic and
! seeded-stochastic), and L-systems. Everything produces
! segment sets; the viewer only draws them.

TUPLE: segment a b ;
: <segment> ( a b -- s ) segment boa ;

! A circle as { center radius }, for the recursion example.
: <circle> ( center radius -- c ) 2array ;

<PRIVATE

! Rotate a vector by theta radians.
:: (rotate) ( v theta -- w )
    v x>> theta cos * v y>> theta sin * -
    v x>> theta sin * v y>> theta cos * + <vec> ;

PRIVATE>

! Recursive circles: one circle, then two half-size circles
! to its left and right, depth times. Count is 2^(depth+1)-1.
:: recursive-circles ( center radius depth -- circles )
    depth 0 = [ center radius <circle> 1array ] [
        center radius 0.0 <vec> v- radius 2.0 /
        depth 1 - recursive-circles
        center radius 0.0 <vec> v+ radius 2.0 /
        depth 1 - recursive-circles
        append center radius <circle> prefix
    ] if ;

! Cantor set at one depth: 2^depth segments on the row y,
! starting at x, each of length len / 3^depth.
:: cantor-row ( x y len depth -- segments )
    depth 0 = [
        x y <vec> x len + y <vec> <segment> 1array
    ] [
        x y len 3.0 / depth 1 - cantor-row
        x len 2.0 * 3.0 / + y len 3.0 / depth 1 - cantor-row
        append
    ] if ;

<PRIVATE

! The four sub-segments of one Koch step, as endpoint pairs:
! a -- p -- peak -- q -- b, peak above the middle third.
:: (koch-points) ( seg -- points )
    seg a>> :> a
    seg b>> :> b
    b a v- 3.0 v/ :> third
    a third v+ :> p
    a third 2.0 v* v+ :> q
    p third pi 3.0 / neg (rotate) v+ :> peak
    a p 2array peak suffix q suffix b suffix ;

:: (koch-step) ( seg depth -- segments )
    depth 0 = [ seg 1array ] [
        seg (koch-points) 2 clump
        [ first2 <segment> depth 1 - (koch-step) ] map concat
    ] if ;

PRIVATE>

! Koch curve over one segment: 4^depth segments.
:: koch-curve ( seg depth -- segments ) seg depth (koch-step) ;

! Koch snowflake: Koch curves on the three sides of a
! triangle around center. Count is 3 * 4^depth.
:: koch-snowflake ( center radius depth -- segments )
    3 <iota> [ pi 2.0 * 3.0 / * pi 2.0 / neg + ] map :> angles
    angles [ radius swap polar center swap v+ ] map :> corners
    corners corners first suffix 2 clump
    [ first2 <segment> depth koch-curve ] map concat ;

! Deterministic recursive tree: a branch, then two branches
! at +/- spread, scaled by ratio. Count is 2^(depth+1)-1.
:: tree ( pos angle len depth spread ratio -- segments )
    pos len angle polar v+ :> tip
    depth 0 = [ pos tip <segment> 1array ] [
        tip angle spread - len ratio * depth 1 - spread ratio
        tree
        tip angle spread + len ratio * depth 1 - spread ratio
        tree
        append pos tip <segment> prefix
    ] if ;

<PRIVATE

! Stochastic tree: spread and ratio jittered per branch by
! the seeded generator, threaded through the recursion.
:: (stochastic-tree) ( pos angle len depth state
                       -- state' segments )
    pos len angle polar v+ :> tip
    depth 0 = [ state pos tip <segment> 1array ] [
        state 0.25 0.55 rand-range :> ( s1 spread-l )
        s1 0.25 0.55 rand-range :> ( s2 spread-r )
        s2 0.62 0.8 rand-range :> ( s3 ratio-l )
        s3 0.62 0.8 rand-range :> ( s4 ratio-r )
        tip angle spread-l - len ratio-l * depth 1 - s4
        (stochastic-tree) :> ( s5 left )
        tip angle spread-r + len ratio-r * depth 1 - s5
        (stochastic-tree) :> ( s6 right )
        s6 left right append pos tip <segment> prefix
    ] if ;

PRIVATE>

! Seeded stochastic tree; same seed, same tree.
:: stochastic-tree ( pos angle len depth seed -- segments )
    pos angle len depth seed (stochastic-tree) nip ;

! --- L-systems ---
! Rules are an assoc from character to replacement string.
! Characters without a rule pass through unchanged.

:: l-expand-once ( axiom rules -- next )
    axiom >array
    [ dup rules at dup [ nip ] [ drop 1string ] if ]
    map concat ;

:: l-expand ( axiom rules generations -- result )
    generations 0 = [ axiom ] [
        axiom rules l-expand-once rules generations 1 -
        l-expand
    ] if ;

<PRIVATE

! Turtle state threaded through interpretation: position,
! heading, and a stack of saved (position, heading) pairs.
TUPLE: turtle pos angle stack segments ;
:: <turtle> ( pos angle -- t ) pos angle { } { } turtle boa ;

:: (turtle-forward) ( t step -- t' )
    t pos>> step t angle>> polar v+ :> tip
    t clone tip >>pos
    t segments>> t pos>> tip <segment> suffix >>segments ;

:: (turtle-turn) ( t delta -- t' )
    t clone t angle>> delta + >>angle ;

:: (turtle-push) ( t -- t' )
    t clone t stack>> t pos>> t angle>> 2array suffix >>stack ;

:: (turtle-pop) ( t -- t' )
    t stack>> last first2 :> ( pos angle )
    t clone pos >>pos angle >>angle
    t stack>> but-last >>stack ;

:: (turtle-char) ( t ch step turn -- t' )
    ch {
        { CHAR: F [ t step (turtle-forward) ] }
        { CHAR: f [ t clone t pos>> step t angle>> polar v+
                     >>pos ] }
        { CHAR: + [ t turn (turtle-turn) ] }
        { CHAR: - [ t turn neg (turtle-turn) ] }
        { CHAR: [ [ t (turtle-push) ] }
        { CHAR: ] [ t (turtle-pop) ] }
        [ drop t ]
    } case ;

PRIVATE>

! Interpret an L-system string as turtle graphics: F draws,
! f moves, + and - turn by turn radians, [ ] push and pop.
:: l-segments ( axiom pos angle step turn -- segments )
    axiom >array pos angle <turtle>
    [ step turn (turtle-char) ] reduce
    segments>> ;
