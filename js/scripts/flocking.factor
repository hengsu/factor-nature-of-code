! Flocking (chapter 5), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a boid is { x y vx vy }.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions sequences ;
IN: nature.script.flocking

! ---- parameters (edit me) ----
: cohesion-weight ( -- x ) 0.6 ;
: separation-weight ( -- x ) 1.6 ;
: alignment-weight ( -- x ) 0.8 ;
: seek-weight ( -- x ) 0.9 ;
: neighbor-radius ( -- x ) 70.0 ;
: separation-radius ( -- x ) 30.0 ;
: max-speed ( -- x ) 3.2 ;
: max-force ( -- x ) 0.06 ;
: world-width ( -- x ) 960.0 ;
: world-height ( -- x ) 540.0 ;
: boid-count ( -- n ) 48 ;
: seed-value ( -- n ) 42 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
! 1664525 * state stays below 2^53, so JavaScript doubles and
! Factor integers compute the identical sequence.
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;

! ---- small vector helpers on scalars ----
:: vlen ( x y -- len ) x sq y sq + sqrt ;
:: limit2 ( x y max -- x' y' )
    x y vlen :> len
    len max > [ x max * len / y max * len / ] [ x y ] if ;
:: steer ( dx dy vx vy -- fx fy )
    dx dy vlen 0.0 = [ 0.0 0.0 ] [
        dx dy vlen :> len
        dx max-speed * len / vx -
        dy max-speed * len / vy - max-force limit2
    ] if ;

:: random-boid ( rng -- boid )
    rng 0.0 world-width rand-range
    rng 0.0 world-height rand-range
    rng 0.0 2pi rand-range :> angle
    rng 1.5 2.8 rand-range :> speed
    speed angle cos * speed angle sin * 4array ;

:: initial-boids ( seed -- boids )
    seed make-rng :> rng
    boid-count <iota> [ drop rng random-boid ] map ;

! The point the flock seeks: a slow ellipse around the centre.
:: target-at ( frame -- x y )
    frame 0.008 * :> t
    480.0 300.0 t cos * + 240.0 150.0 t sin * + ;

:: dist2 ( a b -- d2 )
    a first b first - sq a second b second - sq + ;

:: neighbors ( self idx boids radius -- seq )
    boids [| o j |
        j idx = not
        self o dist2 radius sq < and
        [ o ] [ f ] if
    ] map-index [ ] filter ;

:: avg-first ( seq -- x )
    seq empty? [ 0.0 ] [ seq [ first ] map sum seq length / >float ] if ;
:: avg-second ( seq -- y )
    seq empty? [ 0.0 ] [ seq [ second ] map sum seq length / >float ] if ;
:: avg-third ( seq -- x )
    seq empty? [ 0.0 ] [ seq [ third ] map sum seq length / >float ] if ;
:: avg-fourth ( seq -- y )
    seq empty? [ 0.0 ] [ seq [ fourth ] map sum seq length / >float ] if ;

! Sum of (self - other) / |self - other|^2 over close boids.
:: separation-sum ( self close -- x y )
    close { 0.0 0.0 } [| acc o |
        self o dist2 :> d2
        d2 0.0 = [ acc ] [
            acc first self first o first - d2 / +
            acc second self second o second - d2 / + 2array
        ] if
    ] reduce first2 ;

:: boid-accel ( self idx boids frame -- ax ay )
    self idx boids neighbor-radius neighbors :> near
    self idx boids separation-radius neighbors :> close
    self close separation-sum
    self third self fourth steer
    separation-weight * swap separation-weight * swap :> ( sep-x sep-y )
    near avg-third near avg-fourth
    self third self fourth steer
    alignment-weight * swap alignment-weight * swap :> ( ali-x ali-y )
    near avg-first self first - near avg-second self second -
    self third self fourth steer
    cohesion-weight * swap cohesion-weight * swap :> ( coh-x coh-y )
    frame target-at :> ( tx ty )
    tx self first - ty self second -
    self third self fourth steer
    seek-weight * swap seek-weight * swap :> ( seek-x seek-y )
    sep-x ali-x + coh-x + seek-x +
    sep-y ali-y + coh-y + seek-y + ;

:: wrap1 ( n max -- n' )
    n 0.0 < [ n max + ] [ n max > [ n max - ] [ n ] if ] if ;

:: step-boid ( self idx boids frame -- boid' )
    self idx boids frame boid-accel :> ( ax ay )
    self third ax + self fourth ay + max-speed limit2 :> ( vx vy )
    self first vx + world-width wrap1
    self second vy + world-height wrap1
    vx vy 4array ;

! One simulation step: the Space calls this every frame.
:: step-boids ( boids frame -- boids' )
    boids [| b i | b i boids frame step-boid ] map-index ;
