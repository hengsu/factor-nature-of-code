! Neuroevolution (chapter 11), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: an individual is { genes fitness }
! where genes are the flat weights of a 4-hidden-1 MLP brain, and
! the state is { population rng generation gaps record }. The
! record is { paths best average pipes } for the current
! population: one path (bird heights sampled every four steps,
! -50 after death) per bird, best and average fitness, and the
! most pipes any bird passed. The pipe layout (gaps) is fixed
! for all generations, so elitism makes best fitness
! non-decreasing. The Space animates the record's paths against
! the pipes, then calls step-neuroevolution on demand to breed
! and evaluate one generation.
! Edit the parameter words below and press Run in the Space.
USING: arrays assocs combinators kernel locals math math.constants
       math.functions math.order sequences
       sequences.generalizations sorting ;
IN: nature.script.neuroevolution

! ---- parameters (edit me) ----
: population-count ( -- n ) 24 ;
: mutation-rate ( -- x ) 0.04 ;    ! per-weight mutation chance
: mutation-sigma ( -- x ) 0.2 ;    ! gaussian noise size
: flight-steps ( -- n ) 600 ;      ! steps each bird flies
: hidden-count ( -- n ) 8 ;        ! brain hidden units
: elite-count ( -- n ) 2 ;

! ---- arena (same layout as nature.neuroevolution) ----
: arena-width ( -- x ) 640.0 ;
: arena-height ( -- x ) 420.0 ;
: bird-x ( -- x ) 120.0 ;
: bird-radius ( -- x ) 12.0 ;
: gravity ( -- x ) 0.45 ;
: flap-velocity ( -- x ) -7.5 ;
: max-fall ( -- x ) 10.0 ;
: pipe-speed ( -- x ) 3.0 ;
: pipe-width ( -- x ) 70.0 ;
: pipe-gap ( -- x ) 120.0 ;
: pipe-spacing ( -- x ) 300.0 ;
: pipe-first-x ( -- x ) 640.0 ;
: pipe-bonus ( -- x ) 100.0 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;
! Standard normal by Box-Muller.
:: rand-gaussian ( rng -- z )
    1.0 rng rand-next - :> u1
    rng rand-next :> u2
    -2.0 u1 log * sqrt 2pi u2 * cos * ;

! ---- brain: flat MLP weights, tanh hidden, sigmoid output ----
! Gene layout: hidden-count rows of 5 (4 inputs + bias), then
! hidden-count + 1 output weights.
: gene-count ( -- n ) hidden-count 5 * hidden-count 1 + + ;

:: sigmoid ( x -- y ) 1.0 1.0 e x neg ^ + / >float ;

:: dot-at ( genes offset inputs -- x )
    inputs [| input j |
        input offset j + genes nth *
    ] map-index sum offset 4 + genes nth + ;

:: brain-output ( genes inputs -- y )
    hidden-count <iota> [| j |
        genes j 5 * inputs dot-at tanh
    ] map :> hidden
    hidden [| h j |
        h hidden-count 5 * j + genes nth *
    ] map-index sum
    hidden-count 5 * hidden-count + genes nth +
    sigmoid ;

:: random-genes ( rng -- genes )
    gene-count <iota> [ drop rng -1.0 1.0 rand-range ] map ;

! ---- pipes ----
:: make-gaps ( rng -- gaps )
    flight-steps 100 /i 4 + <iota>
    [ drop rng 110.0 310.0 rand-range ] map ;

:: pipe-x ( i step -- x )
    pipe-first-x i pipe-spacing * + step pipe-speed * - ;

! Index of the next pipe not yet cleared at a step. Pipes are
! spaced evenly, so this is arithmetic, not a search.
:: next-pipe ( step -- i )
    step pipe-speed * pipe-first-x pipe-width + bird-x
    bird-radius - - - pipe-spacing / ceiling >integer
    0 max ;

:: pipes-passed ( step -- n )
    step next-pipe :> i
    i 0 > i 1 - step pipe-x pipe-width + bird-x < and
    [ i ] [ i 1 - 0 max ] if ;

:: bird-collides? ( y i step gap -- ? )
    y bird-radius < y arena-height bird-radius - > or
    i step pipe-x bird-x bird-radius + <
    i step pipe-x pipe-width + bird-x bird-radius - > and
    y bird-radius - gap pipe-gap 2.0 / - <
    y bird-radius + gap pipe-gap 2.0 / + > or and
    or ;

:: bird-inputs ( y vel step gaps -- inputs )
    step next-pipe :> i
    y arena-height / >float
    vel max-fall / >float
    i gaps nth y - arena-height / >float
    i step pipe-x bird-x - arena-width / >float
    4array ;

! ---- one bird flight ----
! Flight state, mutated in place: { y vel alive death }
:: step-bird ( flight genes step gaps -- )
    2 flight nth 1 = [
        flight first :> y
        flight second :> vel
        genes y vel step gaps bird-inputs brain-output 0.5 >
        vel gravity + max-fall min swap
        [ drop flap-velocity ] when :> vel'
        y vel' + :> y'
        y' 0 flight set-nth vel' 1 flight set-nth
        step next-pipe :> i
        y' i step i gaps nth bird-collides? [
            0 2 flight set-nth step 1 + 3 flight set-nth
        ] when
    ] when ;

! Fly one bird for flight-steps steps. Result is
! { path fitness pipes } with heights sampled every four
! steps (flight-steps/4 + 1 values, -50 after death).
! Fitness: survival steps + pipe-bonus per pipe passed.
:: simulate-bird ( genes gaps -- result )
    arena-height 2.0 / >float 0.0 1 0 4array :> flight
    flight first 1array 1array :> path-holder
    flight-steps <iota> [| step |
        flight genes step gaps step-bird
        step 4 mod 3 = [
            0 path-holder nth
            2 flight nth 1 = [ flight first ] [ -50.0 ] if
            suffix 0 path-holder set-nth
        ] when
    ] each
    2 flight nth 1 = [ flight-steps ] [ 3 flight nth ] if
    :> survived
    survived pipes-passed :> pipes
    0 path-holder nth
    survived pipes pipe-bonus * + >float
    pipes 3array ;

! ---- population evaluation ----
:: evaluate-population ( population gaps -- population' record )
    population [ first gaps simulate-bird ] map :> results
    population results [| ind result |
        ind first result second 2array
    ] 2map :> evaluated
    evaluated [ second ] map :> fitnesses
    results [ first ] map
    fitnesses 0.0 [ max ] reduce
    fitnesses sum fitnesses length / >float
    results [ third ] map 0 [ max ] reduce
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

! Mutation adds gaussian noise, clamped to [-3, 3], so
! children resemble parents instead of restarting.
:: mutate-genes ( genes rng -- genes' )
    genes [| gene |
        rng rand-next mutation-rate < [
            gene rng rand-gaussian mutation-sigma * +
            -3.0 max 3.0 min
        ] [ gene ] if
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
:: initial-neuroevolution ( seed -- state )
    seed make-rng :> rng
    rng make-gaps :> gaps
    population-count <iota>
    [ drop rng random-genes 0.0 2array ] map
    gaps evaluate-population :> ( population record )
    population rng 0 gaps record 5 narray ;

! Breed and evaluate one generation. This is the expensive
! word (population-count x flight-steps brain evaluations
! plus breeding); the Space calls it on demand, not per
! frame, and animates the returned record's paths meanwhile.
:: step-neuroevolution ( state -- state' )
    state first state second next-population
    state fourth evaluate-population :> ( population record )
    population state second state third 1 +
    state fourth record 5 narray ;
