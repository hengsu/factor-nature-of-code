! Evolutionary computing (chapter 9), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a gene is a steering force
! { fx fy }, an individual is { genes fitness }, and the state is
! { population rng generation record }. The record is
! { paths best average completed } for the current population:
! one path (sampled { x y } points) per rocket, best and average
! fitness, and how many reached the target. The Space animates
! the record's paths, then calls step-evolution on demand (Run /
! next-generation button) to breed and evaluate one generation.
! Edit the parameter words below and press Run in the Space.
USING: arrays assocs combinators kernel locals math math.constants
       math.functions math.order sequences sequences.generalizations sorting ;
IN: nature.script.evolution

! ---- parameters (edit me) ----
: population-count ( -- n ) 40 ;
: mutation-rate ( -- x ) 0.01 ;    ! per-force replacement chance
: lifespan ( -- n ) 160 ;          ! steps each rocket flies
: elite-count ( -- n ) 2 ;
: max-speed ( -- x ) 4.5 ;
: max-force ( -- x ) 0.4 ;
: arena-width ( -- x ) 640.0 ;
: arena-height ( -- x ) 420.0 ;

! ---- arena (same layout as nature.evolution) ----
: start-x ( -- x ) 320.0 ;
: start-y ( -- x ) 392.0 ;
: target-x ( -- x ) 320.0 ;
: target-y ( -- x ) 48.0 ;
: obstacle-x ( -- x ) 140.0 ;
: obstacle-y ( -- x ) 206.0 ;
: obstacle-w ( -- x ) 360.0 ;
: obstacle-h ( -- x ) 20.0 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;

! A random steering force: uniform direction, fixed magnitude.
:: random-force ( rng -- force )
    rng 0.0 2pi rand-range :> angle
    max-force angle cos * max-force angle sin * 2array ;

:: random-genes ( rng -- genes )
    lifespan <iota> [ drop rng random-force ] map ;

! ---- one rocket flight ----
! Flight state, mutated in place:
! { x y vx vy crashed completed finish min-dist }
:: target-dist ( x y -- d )
    x target-x - sq y target-y - sq + sqrt ;

:: in-obstacle? ( x y -- ? )
    x obstacle-x >= x obstacle-x obstacle-w + <= and
    y obstacle-y >= and y obstacle-y obstacle-h + <= and ;

:: outside? ( x y -- ? )
    x 8.0 < x arena-width 8.0 - > or
    y 8.0 < or y arena-height 8.0 - > or ;

:: limit-speed ( vx vy -- vx' vy' )
    vx sq vy sq + sqrt :> speed
    speed max-speed > [
        vx max-speed * speed / vy max-speed * speed /
    ] [ vx vy ] if ;

:: step-rocket ( flight genes step -- )
    4 flight nth 1 = 5 flight nth 1 = or [ ] [
        flight third step genes nth first +
        flight fourth step genes nth second +
        limit-speed :> ( vx vy )
        vx 2 flight set-nth vy 3 flight set-nth
        flight first vx + :> x
        flight second vy + :> y
        x 0 flight set-nth y 1 flight set-nth
        x y target-dist :> dist
        dist 7 flight nth min 7 flight set-nth
        x y in-obstacle? x y outside? or
        [ 1 4 flight set-nth ] when
        dist 16.0 < [
            1 5 flight set-nth step 6 flight set-nth
        ] when
    ] if ;

! Fitness rewards closeness most, finishing early next;
! crashing divides the score by ten.
:: rocket-fitness ( flight -- x )
    1000.0 1.0 7 flight nth + / >float :> base
    5 flight nth 1 = [
        base lifespan 6 flight nth - 10.0 * +
    ] [
        4 flight nth 1 = [ base 10.0 / >float ] [ base ] if
    ] if ;

! Fly one rocket for lifespan steps. Result is
! { path fitness completed } with the path sampled every
! two steps (lifespan/2 + 1 points).
:: simulate-rocket ( genes -- result )
    start-x start-y 0.0 0.0 0 0 0
    start-x start-y target-dist 8 narray :> flight
    start-x start-y 2array 1array 1array :> path-holder
    lifespan <iota> [| step |
        flight genes step step-rocket
        step 2 mod 1 = [
            0 path-holder nth
            flight first flight second 2array suffix
            0 path-holder set-nth
        ] when
    ] each
    0 path-holder nth flight rocket-fitness
    5 flight nth 3array ;

! ---- population evaluation ----
:: evaluate-population ( population -- population' record )
    population [ first simulate-rocket ] map :> results
    population results [| ind result |
        ind first result second 2array
    ] 2map :> evaluated
    evaluated [ second ] map :> fitnesses
    results [ first ] map
    fitnesses 0.0 [ max ] reduce
    fitnesses sum fitnesses length / >float
    results [ third ] map sum
    4array :> record
    evaluated record ;

! ---- breeding ----
:: roulette-select ( population rng -- individual )
    population [ second ] map sum :> total
    rng rand-next total * :> threshold
    population f threshold 2array [| acc ind |
        acc first [ acc ] [
            acc second ind second - :> left
            left 0.0 <= [ ind left 2array ] [ f left 2array ] if
        ] if
    ] reduce first :> chosen
    chosen [ ] [ population last ] if* ;

:: crossover ( genes-a genes-b rng -- genes )
    genes-a genes-b zip [| pair |
        rng rand-next 0.5 < [ pair first ] [ pair second ] if
    ] map ;

:: mutate-genes ( genes rng -- genes' )
    genes [| gene |
        rng rand-next mutation-rate <
        [ rng random-force ] [ gene ] if
    ] map ;

:: breed-child ( population rng -- individual )
    population rng roulette-select first
    population rng roulette-select first
    rng crossover rng mutate-genes 0.0 2array ;

:: sorted-by-fitness ( population -- sorted )
    population [ second ] sort-by reverse ;

:: next-population ( population rng -- population' )
    population sorted-by-fitness elite-count head :> elites
    population-count elite-count - <iota>
    [ drop population rng breed-child ] map
    elites swap append ;

! ---- state ----
:: initial-evolution ( seed -- state )
    seed make-rng :> rng
    population-count <iota>
    [ drop rng random-genes 0.0 2array ] map
    evaluate-population :> ( population record )
    population rng 0 record 4array ;

! Breed and evaluate one generation. This is the expensive
! word (population-count x lifespan rocket steps plus
! breeding); the Space calls it on demand, not per frame,
! and animates the returned record's paths meanwhile.
:: step-evolution ( state -- state' )
    state first state second next-population
    evaluate-population :> ( population record )
    population state second state third 1 + record 4array ;
