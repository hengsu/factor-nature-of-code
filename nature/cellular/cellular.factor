! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: arrays combinators kernel locals math math.bitwise
       math.parser nature.random sequences strings ;
IN: nature.cellular

! Chapter 7, Cellular Automata: elementary (Wolfram) automata and
! the Game of Life. A row is an array of 0/1 cells; a grid is an
! array of rows. Both wrap around (toroidal), so patterns that
! leave one edge re-enter at the opposite edge. Deterministic:
! the same seed always produces the same world.

<PRIVATE

! Cell at x, wrapping around the row ends.
:: (cell) ( row x -- c )
    x row length rem row nth ;

! Neighbourhood pattern 4*left + 2*center + right, in 0..7.
:: (pattern) ( row x -- p )
    row x 1 - (cell) 4 *
    row x (cell) 2 * +
    row x 1 + (cell) + ;

! Grid cell at (x, y), wrapping on both axes.
:: (grid-cell) ( grid x y -- c )
    y grid length rem grid nth :> row
    row x (cell) ;

! The eight neighbour offsets.
: (offsets) ( -- seq )
    { { -1 -1 } { 0 -1 } { 1 -1 } { -1 0 }
      { 1 0 } { -1 1 } { 0 1 } { 1 1 } } ;

:: (offset-cell) ( grid x y offset -- c )
    grid x offset first + y offset second + (grid-cell) ;

PRIVATE>

! Output bit of a Wolfram rule for neighbourhood pattern 0..7:
! bit `pattern` of the rule number.
:: rule-bit ( rule pattern -- c )
    rule pattern bit? 1 0 ? ;

! One elementary generation under a Wolfram rule (toroidal row).
:: step-row ( row rule -- row' )
    row length <iota>
    [ row swap (pattern) rule swap rule-bit ] map ;

! A row of zeros with a single live cell in the middle.
:: single-seed-row ( width -- row )
    width <iota> [ width 2 /i = 1 0 ? ] map ;

<PRIVATE

:: (history) ( row rule n acc -- rows )
    n 0 = [ acc ] [
        row rule step-row :> row'
        row' rule n 1 - acc row' suffix (history)
    ] if ;

PRIVATE>

! n generations including the initial row.
:: elementary-history ( row rule n -- rows )
    row rule n 1 - row 1array (history) ;

! Live neighbours of (x, y) in a toroidal Life grid.
:: life-neighbors ( grid x y -- n )
    (offsets) [| offset | grid x y offset (offset-cell) ] map sum ;

! Life rule: born with 3 neighbours, survives with 2 or 3.
:: life-next-cell ( alive neighbors -- c )
    neighbors 3 = alive 1 = neighbors 2 = and or 1 0 ? ;

DEFER: step-life

<PRIVATE

:: (life-row) ( grid y -- row )
    grid first length <iota> [| x |
        grid x y (grid-cell)
        grid x y life-neighbors life-next-cell
    ] map ;

:: (life-history) ( grid n acc -- grids )
    n 0 = [ acc ] [
        grid step-life :> grid'
        grid' n 1 - acc grid' suffix (life-history)
    ] if ;

! One noisy cell: flip with probability p, else keep.
:: (noisy-cell) ( c state p -- state' c' )
    state rand01 :> ( s u )
    s u p < [ 1 c - ] [ c ] if ;

:: (noisy-row) ( row state p acc -- state' row' )
    row empty? [ state acc ] [
        row first state p (noisy-cell) :> ( s c )
        row rest s p acc c suffix (noisy-row)
    ] if ;

:: (noisy-grid) ( grid state p acc -- state' grid' )
    grid empty? [ state acc ] [
        grid first state p { } (noisy-row) :> ( s row )
        grid rest s p acc row suffix (noisy-grid)
    ] if ;

! Random row: each cell live with probability density.
:: (random-row) ( width density state acc -- state' row )
    width 0 = [ state acc ] [
        state rand01 :> ( s u )
        width 1 - density s
        acc u density < 1 0 ? suffix (random-row)
    ] if ;

:: (random-grid) ( width height density state acc -- grid )
    height 0 = [ acc ] [
        width density state { } (random-row) :> ( s row )
        width height 1 - density s acc row suffix (random-grid)
    ] if ;

PRIVATE>

! One Game of Life generation (toroidal grid).
:: step-life ( grid -- grid' )
    grid length <iota> [ grid swap (life-row) ] map ;

! n generations including the initial grid.
:: life-history ( grid n -- grids )
    grid n 1 - grid 1array (life-history) ;

! Probabilistic variation: a Life step, then each cell flips
! with probability p. Returns the advanced RNG state too.
:: step-life-noisy ( grid state p -- state' grid' )
    grid step-life state p { } (noisy-grid) ;

! Seeded random Life soup of the given density.
:: random-life ( width height density seed -- grid )
    width height density seed { } (random-grid) ;

! Number of live cells.
: population ( grid -- n ) [ sum ] map sum ;

<PRIVATE

! Value 0..15 of the four cells starting at x (zero-padded).
:: (nibble) ( row x -- n )
    4 <iota> [| i |
        x i + row length <
        [ x i + row nth 3 i - 2^ * ] [ 0 ] if
    ] map sum ;

PRIVATE>

! Compact export form: a row as hex digits, four cells per digit,
! most significant cell first. Width need not divide by four.
:: row>hex ( row -- s )
    row length 3 + 4 /i <iota>
    [ 4 * row swap (nibble) >hex 1 CHAR: 0 pad-head ] map
    concat ;
