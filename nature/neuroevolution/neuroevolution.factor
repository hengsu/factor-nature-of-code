! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays kernel locals math math.functions
       math.order nature.evolution nature.random
       nature.vec sequences ;
QUALIFIED: nature.neural
IN: nature.neuroevolution

! Chapter 11, Neuroevolution: the genetic algorithm of
! chapter 9 evolving the weights of the neural networks of
! chapter 10. Two demos: a Flappy-like bird whose brain
! decides when to flap, and a steering agent whose brain
! senses the target and its own velocity. No NEAT topology
! evolution: the network shape is fixed, only weights
! evolve. Deterministic by seed; the pipe layout is the
! same for every generation, so elitism makes the best
! fitness non-decreasing.

CONSTANT: brain-inputs 4
CONSTANT: brain-hidden 8
CONSTANT: mutation-sigma 0.2
CONSTANT: mutation-rate 0.04
CONSTANT: elite-count 2

! --- brain: genes are the flat weight list of an MLP ---

! Gene count for an inputs-hidden-outputs network:
! hidden*(inputs+1) + outputs*(hidden+1).
:: brain-gene-count ( inputs outputs -- n )
    brain-hidden inputs 1 + * outputs brain-hidden 1 + * + ;

TUPLE: brain hidden-rows output-rows ;
: <brain> ( hidden-rows output-rows -- b ) brain boa ;

<PRIVATE

:: (split-rows) ( genes count width acc -- rows )
    count 0 = [ acc ] [
        genes width tail count 1 - width
        acc genes width head suffix (split-rows)
    ] if ;

:: (dot) ( a b -- x ) a b [ * ] 2map sum ;

PRIVATE>

! Split flat genes into hidden rows and output rows.
:: genes>brain ( genes inputs outputs -- brain )
    genes brain-hidden inputs 1 + { } (split-rows) :> hidden
    genes brain-hidden inputs 1 + * tail
    outputs brain-hidden 1 + { } (split-rows) :> output
    hidden output <brain> ;

! Forward pass: tanh hidden layer (as in chapter 10),
! sigmoid outputs. Inputs are appended with a bias 1.
:: brain-forward ( brain inputs -- outputs )
    brain hidden-rows>>
    [ inputs 1.0 suffix (dot) tanh ] map :> hidden
    brain output-rows>>
    [ hidden 1.0 suffix (dot) nature.neural:sigmoid ] map ;

! One random weight gene in [-1, 1).
:: random-weight ( state -- state' gene )
    state -1.0 1.0 rand-range ;

! Mutation: add Gaussian noise, clamped to [-3, 3], so
! children resemble parents instead of restarting.
:: mutate-weight ( gene state -- state' gene' )
    state rand-gaussian :> ( s z )
    s gene z mutation-sigma * + -3.0 max 3.0 min ;

! --- Flappy-like birds ---

CONSTANT: arena-width 640.0
CONSTANT: arena-height 420.0
CONSTANT: bird-x 120.0
CONSTANT: bird-radius 12.0
CONSTANT: gravity 0.45
CONSTANT: flap-velocity -7.5
CONSTANT: max-fall 10.0
CONSTANT: pipe-speed 3.0
CONSTANT: pipe-width 70.0
CONSTANT: pipe-gap 120.0
CONSTANT: pipe-spacing 300.0
CONSTANT: pipe-first-x 640.0
CONSTANT: pipe-bonus 100.0

! Gap centers for successive pipes, seeded, shared by all
! birds and generations (a fixed environment).
:: (make-gaps) ( n state acc -- gaps )
    n 0 = [ acc ] [
        state 110.0 310.0 rand-range :> ( s gap )
        n 1 - s acc gap suffix (make-gaps)
    ] if ;

:: gap-centers ( n seed -- gaps ) n seed { } (make-gaps) ;

! Left edge of pipe i at a step: pipes march left at
! pipe-speed, spaced pipe-spacing apart.
:: pipe-x ( i step -- x )
    pipe-first-x i pipe-spacing * + step pipe-speed * - ;

! Index of the next pipe the bird has not cleared yet.
:: (next-pipe) ( i step -- i' )
    i step pipe-x pipe-width + bird-x bird-radius - >=
    [ i ] [ i 1 + step (next-pipe) ] if ;

:: next-pipe ( step -- i ) 0 step (next-pipe) ;

! Pipes fully behind the bird at a step.
:: pipes-passed ( step -- n )
    step next-pipe dup 0 > [
        dup 1 - step pipe-x pipe-width + bird-x <
        [ ] [ 1 - ] if
    ] when ;

! Collision with pipe i, or with floor / ceiling.
:: bird-collides? ( y i step gap -- ? )
    y bird-radius < y arena-height bird-radius - > or
    :> out-of-bounds?
    i step pipe-x bird-x bird-radius + <
    i step pipe-x pipe-width + bird-x bird-radius - >
    and :> overlapping?
    y bird-radius - gap pipe-gap 2.0 / - <
    y bird-radius + gap pipe-gap 2.0 / + > or
    :> outside-gap?
    out-of-bounds? overlapping? outside-gap? and or ;

! Brain inputs, normalized: height, velocity, vertical
! distance to the gap center, horizontal distance to pipe.
:: bird-inputs ( y vel step gaps -- inputs )
    step next-pipe :> i
    y arena-height /
    vel max-fall /
    i gaps nth y - arena-height /
    i step pipe-x bird-x - arena-width /
    4array ;

TUPLE: bird-result path fitness pipes survived ;
: <bird-result> ( path fitness pipes survived -- r )
    bird-result boa ;

<PRIVATE

:: (fly-bird) ( brain y vel step steps gaps alive? death
                path -- result )
    step steps = [
        path alive? [ y ] [ -50.0 ] if suffix :> full
        alive? [ steps ] [ death ] if :> survived
        survived pipes-passed :> pipes
        full survived pipes pipe-bonus * +
        pipes survived <bird-result>
    ] [
        alive? [
            brain y vel step gaps bird-inputs brain-forward
            first 0.5 > :> flap?
            vel gravity + max-fall min
            flap? [ drop flap-velocity ] when :> vel'
            y vel' + :> y'
            step next-pipe :> i
            y' i step i gaps nth bird-collides? not :> alive?'
            brain y' vel' step 1 + steps gaps alive?'
            alive?' [ 0 ] [ step 1 + ] if
            step 4 mod 0 =
            [ path alive?' [ y' ] [ -50.0 ] if suffix ]
            [ path ] if
            (fly-bird)
        ] [
            brain y vel steps steps gaps f death
            path steps 4 /i path length -
            <iota> [ drop -50.0 ] map append
            (fly-bird)
        ] if
    ] if ;

PRIVATE>

! Fly one bird for steps steps; path sampled every four
! steps (steps/4 + 1 heights, -50 after death).
! Fitness: survival steps + pipe-bonus per pipe passed.
:: simulate-bird ( genes gaps steps -- result )
    genes brain-inputs 1 genes>brain
    arena-height 2.0 / 0.0 0 steps gaps t 0 { } (fly-bird) ;

:: bird-fitness ( genes gaps steps -- x )
    genes gaps steps simulate-bird fitness>> >float ;

TUPLE: bird-generation paths best average pipes ;
: <bird-generation> ( paths best average pipes -- g )
    bird-generation boa ;

<PRIVATE

:: (bird-generation-of) ( pop gaps steps -- g )
    pop [ genes>> gaps steps simulate-bird ] map :> results
    results [ path>> ] map
    pop best-individual fitness>>
    pop average-fitness
    results [ pipes>> ] map 0 [ max ] reduce
    <bird-generation> ;

:: (bird-history) ( generations pop gaps steps state acc
                   -- history )
    generations 0 = [ acc ] [
        pop gaps steps (bird-generation-of) :> record
        pop [ gaps steps bird-fitness ]
        [ mutate-weight ] mutation-rate elite-count state
        next-generation :> ( s pop' )
        generations 1 - pop' gaps steps s
        acc record suffix (bird-history)
    ] if ;

PRIVATE>

! Generations of birds in a fixed pipe environment.
:: evolve-birds ( generations pop-size steps seed -- history )
    steps 100 /i 4 + seed gap-centers :> gaps
    pop-size brain-inputs 1 brain-gene-count seed
    [ random-weight ] [ gaps steps bird-fitness ]
    make-population :> ( state pop )
    generations pop gaps steps state { } (bird-history) ;

! --- neuroevolutionary steering ---
! Same arena and obstacle as chapter 9's rockets, but the
! DNA is a brain: inputs are target offset and velocity,
! outputs are steering forces. The agent reacts instead
! of replaying a fixed force sequence.

CONSTANT: steering-max-force 0.4

TUPLE: steering-result path fitness completed? min-dist ;
: <steering-result> ( path fitness completed? min-dist -- r )
    steering-result boa ;

<PRIVATE

:: (steering-inputs) ( pos vel -- inputs )
    rocket-target pos v- :> d
    d x>> arena-width / d y>> arena-height /
    vel x>> rocket-max-speed / vel y>> rocket-max-speed /
    4array ;

:: (steering-force) ( brain pos vel -- force )
    brain pos vel (steering-inputs) brain-forward :> out
    out first 0.5 - 2.0 * steering-max-force *
    out second 0.5 - 2.0 * steering-max-force *
    <vec> ;

:: (steer) ( brain pos vel step lifespan crashed? completed?
             min-dist path -- result )
    step lifespan = [
        path pos suffix :> full
        1.0 1.0 min-dist + / 1000.0 *
        completed? [ lifespan step - 10.0 * + ]
        [ crashed? [ 10.0 / ] when ] if :> fitness
        full fitness completed? min-dist <steering-result>
    ] [
        crashed? completed? or [
            brain pos vel lifespan lifespan crashed? completed?
            min-dist path (steer)
        ] [
            vel brain pos vel (steering-force) v+
            rocket-max-speed vlimit :> vel'
            pos vel' v+ :> pos'
            pos' rocket-target vdist :> dist
            brain pos' vel' step 1 + lifespan
            pos' x>> obstacle-x >=
            pos' x>> obstacle-x obstacle-w + <= and
            pos' y>> obstacle-y >= and
            pos' y>> obstacle-y obstacle-h + <= and
            pos' x>> 8.0 < or pos' x>> 632.0 > or
            pos' y>> 8.0 < or pos' y>> 412.0 > or
            dist 16.0 <
            dist min-dist min
            step 4 mod 0 = [ path pos suffix ] [ path ] if
            (steer)
        ] if
    ] if ;

PRIVATE>

! Steer one agent for lifespan steps; path sampled every
! four steps, as in chapter 9.
:: simulate-steering ( genes lifespan -- result )
    genes brain-inputs 2 genes>brain
    rocket-start vzero 0 lifespan f f
    rocket-start rocket-target vdist { } (steer) ;

:: steering-fitness ( genes lifespan -- x )
    genes lifespan simulate-steering fitness>> ;

TUPLE: steering-generation best-path best average completed ;
: <steering-generation> ( best-path best average completed
                          -- g )
    steering-generation boa ;

<PRIVATE

:: (steering-generation-of) ( pop lifespan -- g )
    pop [ genes>> lifespan simulate-steering ] map
    :> results
    pop best-individual genes>> lifespan simulate-steering
    path>>
    pop best-individual fitness>>
    pop average-fitness
    results [ completed?>> ] count
    <steering-generation> ;

:: (steering-history) ( generations pop lifespan state acc
                       -- history )
    generations 0 = [ acc ] [
        pop lifespan (steering-generation-of) :> record
        pop [ lifespan steering-fitness ]
        [ mutate-weight ] mutation-rate elite-count state
        next-generation :> ( s pop' )
        generations 1 - pop' lifespan s
        acc record suffix (steering-history)
    ] if ;

PRIVATE>

! Generations of steering brains.
:: evolve-steering ( generations pop-size lifespan seed
                     -- history )
    pop-size brain-inputs 2 brain-gene-count seed
    [ random-weight ] [ lifespan steering-fitness ]
    make-population :> ( state pop )
    generations pop lifespan state { } (steering-history) ;
