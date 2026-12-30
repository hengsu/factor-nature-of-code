! Cellular automata (chapter 7), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: rows and grids are arrays of 0/1.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.functions
       sequences ;
IN: nature.script.cellular

! ---- parameters (edit me) ----
: ca-rule ( -- n ) 30 ;
: ca-width ( -- n ) 96 ;
: ca-history ( -- n ) 40 ;
: life-width ( -- n ) 48 ;
: life-height ( -- n ) 27 ;
: life-density ( -- x ) 0.22 ;
: seed-value ( -- n ) 42 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;

! Elementary CA: one live cell in the middle to start.
:: initial-ca-row ( -- row )
    ca-width <iota> [ ca-width 2 /i = [ 1 ] [ 0 ] if ] map ;

! Factor's mod keeps the dividend's sign, so shift first.
:: wrap-index ( i n -- j ) i n + n mod ;

:: ca-cell ( row i -- cell )
    i 1 - ca-width wrap-index row nth 4 *
    i row nth 2 * +
    i 1 + ca-width wrap-index row nth + :> idx
    ca-rule 2 idx ^ >integer /i 2 mod ;

:: step-ca-row ( row -- row' )
    ca-width <iota> [| i | row i ca-cell ] map ;

! Game of Life on a torus (edges wrap around).
:: random-life-grid ( rng -- grid )
    life-height <iota> [ drop
        life-width <iota> [ drop
            rng rand-next life-density < [ 1 ] [ 0 ] if
        ] map
    ] map ;

:: life-at ( grid x y -- cell )
    x life-width wrap-index y life-height wrap-index grid nth nth ;

! Horizontal triple sums per row; a cell's neighbor count is the
! triple sums of the rows above, at, and below, minus itself.
! This keeps a 48x27 step inside one frame in the interpreter.
:: row-triples ( row -- triples )
    life-width <iota> [| x |
        x 1 - life-width wrap-index row nth
        x row nth +
        x 1 + life-width wrap-index row nth +
    ] map ;

:: step-life-grid ( grid -- grid' )
    grid [ row-triples ] map :> triples
    life-height <iota> [| y |
        life-width <iota> [| x |
            x y 1 - life-height wrap-index triples nth nth
            x y triples nth nth +
            x y 1 + life-height wrap-index triples nth nth +
            grid x y life-at - :> n
            grid x y life-at 1 = [
                n 2 = n 3 = or [ 1 ] [ 0 ] if
            ] [
                n 3 = [ 1 ] [ 0 ] if
            ] if
        ] map
    ] map ;

! State is { history life generation }; history keeps the last
! ca-history elementary rows for drawing. The Space calls
! step-cellular once per frame (or every few frames).
:: initial-cellular ( seed -- state )
    initial-ca-row 1array
    seed make-rng random-life-grid
    0 3array ;

:: step-cellular ( state -- state' )
    state first last step-ca-row :> row
    state first row suffix
    dup length ca-history > [ rest ] when
    state second step-life-grid
    state third 1 + 3array ;
