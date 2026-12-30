! Neural networks (chapter 10), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a labeled point is { x y label },
! the perceptron is { wx wy bias }, the MLP is
! { hidden-rows output-weights } with each hidden row
! { wx wy bias }, and the state is { points perceptron mlp epoch }.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions math.order sequences ;
IN: nature.script.neural

! ---- parameters (edit me) ----
: learning-rate ( -- x ) 0.1 ;     ! MLP backpropagation rate
: perceptron-rate ( -- x ) 0.001 ;
: hidden-count ( -- n ) 8 ;        ! MLP hidden units
: point-count ( -- n ) 120 ;
: line-slope ( -- x ) 0.5 ;
: line-intercept ( -- x ) 0.1 ;
: mlp-passes ( -- n ) 5 ;          ! XOR sweeps per epoch
: grid-size ( -- n ) 24 ;          ! decision grid is grid-size^2
: grid-range ( -- x ) 1.2 ;

! ---- seeded random: own LCG so both runtimes agree exactly ----
:: make-rng ( seed -- rng ) seed 1array ;
:: rand-next ( rng -- x )
    0 rng nth 1664525 * 1013904223 + 4294967296 mod
    dup 0 rng set-nth 4294967296.0 / >float ;
:: rand-range ( rng lo hi -- x )
    hi lo - rng rand-next * lo + ;

:: dot ( a b -- x ) a b [ * ] 2map sum ;
:: sigmoid ( x -- y ) 1.0 1.0 e x neg ^ + / >float ;
: sign-activation ( x -- y ) 0.0 >= [ 1.0 ] [ -1.0 ] if ;

! ---- perceptron: learn the line y = slope*x + intercept ----
:: line-label ( x y -- label )
    y line-slope x * line-intercept + > [ 1.0 ] [ -1.0 ] if ;

:: random-point ( rng -- point )
    rng -1.0 1.0 rand-range :> x
    rng -1.0 1.0 rand-range :> y
    x y x y line-label 3array ;

:: random-weights ( rng n -- weights )
    n <iota> [ drop rng -1.0 1.0 rand-range ] map ;

:: perceptron-guess ( p x y -- guess )
    p first x * p second y * + p third + sign-activation ;

:: perceptron-wrong ( state -- n )
    state first [| point |
        state second point first point second perceptron-guess
        point third = not
    ] count ;

:: train-point ( p point -- p' )
    point third p point first point second perceptron-guess -
    :> error
    p first perceptron-rate error * point first * +
    p second perceptron-rate error * point second * +
    p third perceptron-rate error * + 3array ;

:: train-perceptron-epoch ( p points -- p' )
    points p [ train-point ] reduce ;

! ---- MLP on XOR: tanh hidden layer, sigmoid output ----
: xor-data ( -- data )
    { { -1.0 -1.0 0.0 } { -1.0 1.0 1.0 }
      { 1.0 -1.0 1.0 } { 1.0 1.0 0.0 } } ;

:: initial-mlp ( rng -- mlp )
    hidden-count <iota> [ drop rng 3 random-weights ] map
    rng hidden-count 1 + random-weights 2array ;

:: hidden-activations ( mlp x y -- hidden )
    mlp first [ x y 1.0 3array dot tanh ] map ;

:: mlp-forward ( mlp x y -- hidden out )
    mlp x y hidden-activations :> hidden
    hidden mlp second dup length 1 - head dot
    mlp second last + sigmoid :> out
    hidden out ;

:: mlp-predict ( mlp x y -- out ) mlp x y mlp-forward nip ;

:: mlp-loss ( state -- loss )
    xor-data [| sample |
        state third sample first sample second mlp-predict
        sample third - sq
    ] map sum 4.0 / >float ;

:: mlp-accuracy ( state -- acc )
    xor-data [| sample |
        state third sample first sample second mlp-predict 0.5 >=
        sample third 0.5 >= =
    ] count 4.0 / >float ;

! Backpropagation for one XOR sample. delta carries the
! sigmoid derivative; hidden deltas carry (1 - h^2). The
! output weights are updated after the hidden rows so both
! use the same forward pass.
:: train-sample ( mlp sample -- mlp' )
    mlp sample first sample second mlp-forward :> ( hidden out )
    out sample third - out 1.0 out - * * :> delta
    mlp second dup length 1 - head :> w2
    mlp first [| row j |
        delta j w2 nth * 1.0 j hidden nth sq - * :> d
        row sample first sample second 1.0 3array
        [ learning-rate d * * - ] 2map
    ] map-index :> rows'
    w2 hidden [ learning-rate delta * * - ] 2map
    mlp second last learning-rate delta * - suffix
    rows' swap 2array ;

:: train-mlp-epoch ( mlp -- mlp' )
    mlp-passes <iota> mlp [ drop
        xor-data swap [ train-sample ] reduce
    ] reduce ;

! Decision-boundary grid for drawing: rows top (y = +range) to
! bottom, values 0..100 (output probability times 100). This
! is grid-size^2 forward passes, so the Space may call it
! every few epochs rather than every frame.
:: grid-cell ( mlp gx gy -- v )
    mlp
    gx grid-size 1 - / >float 2.0 * 1.0 - grid-range *
    1.0 gy grid-size 1 - / >float 2.0 * - grid-range *
    mlp-predict 100.0 * round >integer ;

:: mlp-grid ( state -- grid )
    grid-size <iota> [| gy |
        grid-size <iota> [| gx | state third gx gy grid-cell ] map
    ] map ;

! ---- state ----
:: initial-neural ( seed -- state )
    seed make-rng :> rng
    point-count <iota> [ drop rng random-point ] map
    rng 3 random-weights
    rng initial-mlp
    0 4array ;

! One epoch: perceptron over all points, MLP over XOR.
! The Space calls this every frame (or every few frames).
:: step-neural ( state -- state' )
    state first
    state second state first train-perceptron-epoch
    state third train-mlp-epoch
    state fourth 1 + 4array ;
