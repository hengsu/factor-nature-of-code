! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors kernel math math.constants math.functions namespaces
       nature.vec sequences ;
IN: nature.sim

! Deterministic simulation model: particles under forces (chapters 2, 4)
! and flocking boids (chapter 5). No drawing here; see nature.export.

CONSTANT: world-width 960.0
CONSTANT: world-height 540.0
CONSTANT: boid-count 48
CONSTANT: emit-count 4
CONSTANT: max-speed 3.2
CONSTANT: max-force 0.06
CONSTANT: neighbor-radius 70.0
CONSTANT: separation-radius 30.0

! Parameters a viewer slider can vary. Defaults reproduce the
! original scene exactly; simulate-with-* bind them per run.
SYMBOL: cohesion-weight
SYMBOL: gravity-scale
CONSTANT: default-cohesion-weight 0.6
CONSTANT: default-gravity-scale 1.0

TUPLE: particle pos vel life max-life ;
: <particle> ( pos vel life max-life -- p ) particle boa ;

TUPLE: boid pos vel ;
: <boid> ( pos vel -- b ) boid boa ;

TUPLE: world particles boids rng frame ;
: <world> ( particles boids rng frame -- w ) world boa ;

DEFER: target-at
DEFER: step-world

<PRIVATE

! Linear congruential generator: same seed, same world, every run.
: (lcg-next) ( state -- state' )
    1103515245 * 12345 + 2147483648 mod ;

:: (rand01) ( state -- state' x )
    state (lcg-next) :> s
    s s 2147483648.0 / ;

:: (rand-range) ( state lo hi -- state' x )
    state (rand01) :> ( s u )
    s lo hi lo - u * + ;

:: (random-boid) ( state -- state' b )
    state 0.0 world-width (rand-range) :> ( s1 x )
    s1 0.0 world-height (rand-range) :> ( s2 y )
    s2 0.0 2pi (rand-range) :> ( s3 angle )
    s3 1.5 2.8 (rand-range) :> ( s4 speed )
    s4 x y <vec> speed angle polar <boid> ;

:: (make-boids) ( n state acc -- state' boids )
    n 0 = [ state acc ] [
        state (random-boid) :> ( s b )
        n 1 - s acc b suffix (make-boids)
    ] if ;

:: (random-particle) ( state -- state' p )
    state -0.35 0.35 (rand-range) :> ( s1 spread )
    s1 3.0 6.0 (rand-range) :> ( s2 speed )
    s2 80.0 140.0 (rand-range) :> ( s3 life )
    s3 480.0 505.0 <vec> speed pi 2.0 / neg spread + polar
    life life <particle> ;

:: (emit) ( n state acc -- state' particles )
    n 0 = [ state acc ] [
        state (random-particle) :> ( s p )
        n 1 - s acc p suffix (emit)
    ] if ;

! Wind sways slowly; gravity pulls down. Force accumulation, chapter 2.
:: (particle-force) ( frame -- f )
    frame 45.0 / sin 0.012 *
    0.045 gravity-scale get default-gravity-scale or * <vec> ;

:: (step-particle) ( p frame -- p' )
    p vel>> frame (particle-force) v+ :> vel
    p clone vel >>vel p pos>> vel v+ >>pos
    p life>> 1.0 - >>life ;

: (sum-vec) ( seq -- v ) vzero [ v+ ] reduce ;

:: (avg-vec) ( seq -- v )
    seq empty? [ vzero ] [ seq (sum-vec) seq length v/ ] if ;

! Steering = desired velocity - current velocity, capped (chapter 5).
:: (steer) ( desired vel -- f )
    desired vmag 0.0 = [ vzero ]
    [ desired vnorm max-speed v* vel v- max-force vlimit ] if ;

:: (neighbors) ( self boids radius -- seq )
    boids [| o |
        o self eq? not
        self pos>> o pos>> vdist radius < and
    ] filter ;

:: (separation) ( self close -- v )
    close [| o |
        self pos>> o pos>> v- dup vmag2 :> d2
        d2 0.0 = [ drop vzero ] [ d2 v/ ] if
    ] map (sum-vec) ;

:: (boid-accel) ( self boids frame -- accel )
    self boids neighbor-radius (neighbors) :> near
    self boids separation-radius (neighbors) :> close
    self close (separation) self vel>> (steer) 1.6 v* :> sep
    near [ vel>> ] map (avg-vec) self vel>> (steer) 0.8 v* :> ali
    near [ pos>> ] map (avg-vec) self pos>> v-
    self vel>> (steer)
    cohesion-weight get default-cohesion-weight or v* :> coh
    frame target-at self pos>> v-
    self vel>> (steer) 0.9 v* :> seek
    sep ali v+ coh v+ seek v+ ;

:: (wrap1) ( n max -- n' )
    n 0.0 < [ n max + ]
    [ n max > [ n max - ] [ n ] if ] if ;

:: (wrap-pos) ( pos -- pos' )
    pos x>> world-width (wrap1)
    pos y>> world-height (wrap1) <vec> ;

:: (step-boid) ( self boids frame -- self' )
    self vel>> self boids frame (boid-accel) v+
    max-speed vlimit :> vel
    self clone vel >>vel
    self pos>> vel v+ (wrap-pos) >>pos ;

:: (simulate) ( n world acc -- worlds )
    n 0 = [ acc ] [
        n 1 - world step-world acc world suffix (simulate)
    ] if ;

PRIVATE>

! The point the flock seeks: a slow ellipse around the centre.
:: target-at ( frame -- pos )
    frame 0.008 * :> t
    480.0 300.0 t cos * + 240.0 150.0 t sin * + <vec> ;

:: initial-world ( seed -- world )
    boid-count seed { } (make-boids) :> ( rng boids )
    { } boids rng 0 <world> ;

:: step-world ( world -- world' )
    emit-count world rng>> { } (emit) :> ( rng fresh )
    world particles>> fresh append
    [ world frame>> (step-particle) ] map
    [ life>> 0.0 > ] filter :> particles
    world boids>>
    [ world boids>> world frame>> (step-boid) ] map :> boids
    particles boids rng world frame>> 1 + <world> ;

! n successive worlds starting from the seeded initial world.
:: simulate ( n seed -- worlds )
    n seed initial-world { } (simulate) ;

! Same seed and initial conditions, one parameter changed:
! precomputed variants a viewer slider can switch between.
:: simulate-with-cohesion ( n seed weight -- worlds )
    weight cohesion-weight [ n seed simulate ] with-variable ;

:: simulate-with-gravity ( n seed scale -- worlds )
    scale gravity-scale [ n seed simulate ] with-variable ;
