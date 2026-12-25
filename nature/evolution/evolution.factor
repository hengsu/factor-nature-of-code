! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors kernel locals math math.constants math.functions math.order
       nature.random nature.vec sequences sorting strings ;
IN: nature.evolution

! Chapter 9, Evolutionary Computing: a small genetic algorithm
! core (selection, crossover, mutation, elitism) plus two
! demos from the book: evolving a target string and smart
! rockets whose DNA is a sequence of steering forces.
! Interactive selection is not included: fitness is always a
! formula, never a viewer's click. Deterministic by seed.

TUPLE: individual genes fitness ;
: <individual> ( genes fitness -- ind ) individual boa ;

DEFER: roulette-select
DEFER: crossover
DEFER: mutate-genes

<PRIVATE

:: (make-genes) ( n state quot acc -- state' genes ) recursive
    n 0 = [ state acc ] [
        state quot call( object -- object object ) :> ( s gene )
        n 1 - s quot acc gene suffix (make-genes)
    ] if ; inline

:: (make-population) ( n gene-count state gene-quot fitness-quot
                       acc -- state' pop ) recursive
    n 0 = [ state acc ] [
        gene-count state gene-quot { } (make-genes)
        :> ( s genes )
        n 1 - gene-count s gene-quot fitness-quot
        acc genes genes fitness-quot call( object -- float ) <individual> suffix
        (make-population)
    ] if ; inline

:: (roulette-walk) ( pop threshold -- ind )
    pop first :> ind
    threshold ind fitness>> <= [ ind ] [
        pop rest threshold ind fitness>> - (roulette-walk)
    ] if ;

:: (tournament-walk) ( pop k state best -- state' ind )
    k 0 = [ state best ] [
        state rand01 :> ( s u )
        u pop length * floor >integer pop nth :> candidate
        pop k 1 - s
        candidate fitness>> best fitness>> >
        [ candidate ] [ best ] if
        (tournament-walk)
    ] if ;

:: (crossover-at) ( a b index state acc -- state' genes )
    index a length = [ state acc ] [
        state rand01 :> ( s u )
        a b index 1 + s
        acc u 0.5 < [ index a nth ] [ index b nth ] if suffix
        (crossover-at)
    ] if ;

:: (mutate-at) ( genes index rate state quot acc
                 -- state' genes' ) recursive
    index genes length = [ state acc ] [
        state rand01 :> ( s1 u )
        u rate < [
            index genes nth s1 quot call( object object -- object object ) :> ( s2 gene )
            genes index 1 + rate s2 quot acc gene suffix
            (mutate-at)
        ] [
            genes index 1 + rate s1 quot
            acc index genes nth suffix (mutate-at)
        ] if
    ] if ; inline

:: (breed) ( pop fitness-quot mutate-quot rate state
             -- state' child )
    pop state roulette-select :> ( s1 parent-a )
    pop s1 roulette-select :> ( s2 parent-b )
    parent-a genes>> parent-b genes>> s2 crossover
    :> ( s3 genes )
    genes rate s3 mutate-quot mutate-genes :> ( s4 genes' )
    s4 genes' genes' fitness-quot call( object -- float ) <individual> ; inline

:: (fill-generation) ( pop fitness-quot mutate-quot rate n
                       state acc -- state' pop' ) recursive
    n 0 = [ state acc ] [
        pop fitness-quot mutate-quot rate state (breed)
        :> ( s child )
        pop fitness-quot mutate-quot rate n 1 - s
        acc child suffix (fill-generation)
    ] if ; inline

PRIVATE>

! n random individuals; gene-quot is ( state -- state' gene )
! and fitness-quot is ( genes -- fitness ).
:: make-population ( n gene-count state gene-quot fitness-quot
                     -- state' pop ) recursive
    n gene-count state gene-quot fitness-quot { }
    (make-population) ; inline

! Population sorted by fitness, best first.
: sorted-population ( pop -- pop' )
    [ fitness>> ] sort-by reverse ;

: best-individual ( pop -- ind ) sorted-population first ;

:: average-fitness ( pop -- x )
    pop [ fitness>> ] map sum pop length / ;

! Roulette-wheel selection: probability proportional to
! fitness. A population with no fitness selects uniformly.
:: roulette-select ( pop state -- state' ind )
    pop [ fitness>> ] map sum :> total
    state rand01 :> ( s u )
    total 0.0 <= [
        s u pop length * floor >integer pop nth
    ] [
        s pop u total * (roulette-walk)
    ] if ;

! Tournament selection: best of k sampled with replacement.
:: tournament-select ( pop k state -- state' ind )
    pop k state pop first (tournament-walk) ;

! Uniform crossover: each gene from either parent.
:: crossover ( a b state -- state' genes )
    a b 0 state { } (crossover-at) ;

! Per-gene mutation with the given rate; mutate-quot is
! ( gene state -- state' gene' ).
:: mutate-genes ( genes rate state quot -- state' genes' ) recursive
    genes 0 rate state quot { } (mutate-at) ; inline

! One generation: the elite-count best individuals survive
! unchanged, the rest are bred by roulette selection,
! crossover, and mutation. Best fitness never decreases.
:: next-generation ( pop fitness-quot mutate-quot rate
                     elite-count state -- state' pop' ) recursive
    pop sorted-population elite-count head :> elites
    pop fitness-quot mutate-quot rate
    pop length elite-count - state elites (fill-generation) ;
    inline

! --- evolving a target string (the Shakespeare demo) ---

CONSTANT: alphabet "abcdefghijklmnopqrstuvwxyz "

:: random-char ( state -- state' ch )
    state rand01 :> ( s u )
    s u alphabet length * floor >integer alphabet nth ;

! Fitness: fraction of matching characters, squared so
! near-misses are rewarded much more than distant ones.
:: string-fitness ( genes target -- x )
    genes length <iota>
    [ dup genes nth swap target nth = ] count
    genes length / >float dup * ;

TUPLE: string-record best fitness average ;
: <string-record> ( best fitness average -- r )
    string-record boa ;

:: (string-record-of) ( pop -- r )
    pop best-individual :> best
    best genes>> >string best fitness>>
    pop average-fitness <string-record> ;

:: (string-history) ( generations pop state acc -- records )
    generations 0 = [ acc ] [
        pop (string-record-of) :> record
        pop [ "to be or not to be" string-fitness ]
        [ nip random-char ] 0.01 2 state next-generation
        :> ( s pop' )
        generations 1 - pop' s acc record suffix
        (string-history)
    ] if ;

! Best string and fitness per generation, elitism included,
! so the best fitness is non-decreasing.
:: evolve-string ( generations pop-size seed -- records )
    pop-size 18 seed [ random-char ]
    [ "to be or not to be" string-fitness ]
    make-population :> ( state pop )
    generations pop state { } (string-history) ;

! --- smart rockets ---

CONSTANT: rocket-start-x 320.0
CONSTANT: rocket-start-y 392.0
CONSTANT: rocket-target-x 320.0
CONSTANT: rocket-target-y 48.0
CONSTANT: obstacle-x 140.0
CONSTANT: obstacle-y 206.0
CONSTANT: obstacle-w 360.0
CONSTANT: obstacle-h 20.0
CONSTANT: rocket-max-speed 4.5
CONSTANT: rocket-max-force 0.4

: rocket-start ( -- v ) rocket-start-x rocket-start-y <vec> ;
: rocket-target ( -- v ) rocket-target-x rocket-target-y <vec> ;

! A random steering force: uniform direction, fixed
! magnitude rocket-max-force, as in the book.
:: random-force ( state -- state' v )
    state 0.0 2pi rand-range :> ( s angle )
    s rocket-max-force angle polar ;

:: mutate-force ( gene state -- state' gene' )
    state random-force ;

TUPLE: rocket pos vel crashed? completed? finish-step
       min-dist ;
: <rocket> ( pos vel crashed? completed? finish-step
              min-dist -- r ) rocket boa ;

: initial-rocket ( -- r )
    rocket-start vzero f f 0
    rocket-start rocket-target vdist <rocket> ;

:: (in-obstacle?) ( pos -- ? )
    pos x>> obstacle-x >=
    pos x>> obstacle-x obstacle-w + <= and
    pos y>> obstacle-y >= and
    pos y>> obstacle-y obstacle-h + <= and ;

:: (outside?) ( pos -- ? )
    pos x>> 8.0 < pos x>> 632.0 > or
    pos y>> 8.0 < or pos y>> 412.0 > or ;

! One step under DNA force number step. Crashed and
! completed rockets stop where they are.
:: step-rocket ( rocket genes step -- rocket' )
    rocket crashed?>> rocket completed?>> or [ rocket ] [
        rocket vel>> step genes nth v+
        rocket-max-speed vlimit :> vel
        rocket pos>> vel v+ :> pos
        pos rocket-target vdist :> dist
        rocket clone vel >>vel pos >>pos
        dist rocket min-dist>> min >>min-dist
        pos (in-obstacle?) pos (outside?) or
        [ t >>crashed? ] when
        dist 16.0 < [
            t >>completed? step >>finish-step
        ] when
    ] if ;

TUPLE: rocket-result path fitness completed? crashed?
       min-dist finish-step ;
: <rocket-result> ( path fitness completed? crashed?
                     min-dist finish-step -- r )
    rocket-result boa ;

<PRIVATE

! Fitness rewards closeness most, finishing early next;
! crashing divides the score by ten.
:: (rocket-fitness) ( rocket lifespan -- x )
    1.0 1.0 rocket min-dist>> + / 1000.0 * :> base
    rocket completed?>> [
        base lifespan rocket finish-step>> - 10.0 * +
    ] [
        rocket crashed?>> [ base 10.0 / ] [ base ] if
    ] if ;

:: (fly) ( rocket genes step lifespan path -- result )
    step lifespan = [
        path rocket pos>> suffix :> full-path
        full-path rocket lifespan (rocket-fitness)
        rocket completed?>> rocket crashed?>>
        rocket min-dist>> rocket finish-step>>
        <rocket-result>
    ] [
        rocket genes step step-rocket :> rocket'
        rocket' genes step 1 + lifespan
        step 4 mod 0 =
        [ path rocket pos>> suffix ] [ path ] if
        (fly)
    ] if ;

PRIVATE>

! Fly one rocket for lifespan steps; path is sampled every
! four steps, lifespan/4 + 1 points.
:: simulate-rocket ( genes lifespan -- result )
    initial-rocket genes 0 lifespan { } (fly) ;

:: rocket-fitness ( genes lifespan -- x )
    genes lifespan simulate-rocket fitness>> ;

TUPLE: rocket-generation paths best average completed ;
: <rocket-generation> ( paths best average completed -- g )
    rocket-generation boa ;

:: (rocket-generation-of) ( pop lifespan -- g )
    pop [ genes>> lifespan simulate-rocket ] map :> results
    results [ path>> ] map
    pop best-individual fitness>>
    pop average-fitness
    results [ completed?>> ] count
    <rocket-generation> ;

:: (rocket-history) ( generations pop lifespan state acc
                      -- history )
    generations 0 = [ acc ] [
        pop lifespan (rocket-generation-of) :> record
        pop [ lifespan rocket-fitness ]
        [ mutate-force ] 0.01 2 state next-generation
        :> ( s pop' )
        generations 1 - pop' lifespan s
        acc record suffix (rocket-history)
    ] if ;

! Generations of smart rockets: paths, best and average
! fitness, and how many reached the target.
:: evolve-rockets ( generations pop-size lifespan seed
                    -- history )
    pop-size lifespan seed [ random-force ]
    [ lifespan rocket-fitness ]
    make-population :> ( state pop )
    generations pop lifespan state { } (rocket-history) ;
