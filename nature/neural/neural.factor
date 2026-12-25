! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays kernel locals math math.constants
       math.functions math.order nature.random sequences ;
IN: nature.neural

! Chapter 10, Neural Networks: a perceptron learning a line
! classification, and a small multilayer perceptron trained by
! backpropagation on XOR. The book's ml5.js pretrained models
! and camera input are out of scope: no external model, no
! camera, only networks trained here. Deterministic by seed.

CONSTANT: line-slope 0.5
CONSTANT: line-intercept 0.1
CONSTANT: perceptron-points 120
CONSTANT: perceptron-lr 0.001
CONSTANT: mlp-hidden 8
CONSTANT: mlp-lr 0.1
CONSTANT: mlp-passes 5
CONSTANT: grid-size 24
CONSTANT: grid-range 1.2

TUPLE: labeled-point x y label ;
: <labeled-point> ( x y label -- p ) labeled-point boa ;

TUPLE: perceptron weights bias ;
: <perceptron> ( weights bias -- p ) perceptron boa ;

TUPLE: perceptron-record epoch weights bias wrong ;
: <perceptron-record> ( epoch weights bias wrong -- r )
    perceptron-record boa ;

TUPLE: mlp hidden-weights output-weights ;
: <mlp> ( hidden-weights output-weights -- m ) mlp boa ;

TUPLE: mlp-record epoch loss accuracy grid ;
: <mlp-record> ( epoch loss accuracy grid -- r ) mlp-record boa ;

! Logistic sigmoid: 1 / (1 + e^-x).
:: sigmoid ( x -- y ) 1.0 1.0 e x neg ^ + / ;

! Book's sign activation: 1 at or above zero, -1 below.
: sign-activation ( x -- y ) 0.0 >= 1.0 -1.0 ? ;

<PRIVATE

:: (dot) ( a b -- x ) a b [ * ] 2map sum ;

:: (random-weights) ( n state scale acc -- state' weights )
    n 0 = [ state acc ] [
        state scale neg scale rand-range :> ( s w )
        n 1 - s scale acc w suffix (random-weights)
    ] if ;

PRIVATE>

! --- perceptron ---

! True label of a point: above the line y = slope*x + intercept.
:: line-label ( x y -- label )
    y line-slope x * line-intercept + > 1.0 -1.0 ? ;

<PRIVATE

:: (make-points) ( n state acc -- state' points )
    n 0 = [ state acc ] [
        state -1.0 1.0 rand-range :> ( s1 x )
        s1 -1.0 1.0 rand-range :> ( s2 y )
        n 1 - s2 acc x y x y line-label <labeled-point> suffix
        (make-points)
    ] if ;

PRIVATE>

! Seeded points in [-1, 1]^2 labeled by the line.
:: line-points ( n seed -- points )
    n seed { } (make-points) nip ;

! Seeded initial perceptron, weights and bias in [-1, 1).
:: initial-perceptron ( seed -- p )
    2 seed 1.0 { } (random-weights) :> ( s weights )
    s -1.0 1.0 rand-range nip weights swap <perceptron> ;

! Weighted sum plus bias.
:: perceptron-sum ( p x y -- sum )
    p weights>> x y 2array (dot) p bias>> + ;

:: perceptron-guess ( p point -- guess )
    p point x>> point y>> perceptron-sum sign-activation ;

! One training step: error = target - guess;
! w += lr * error * x, bias += lr * error.
:: perceptron-train ( p point lr -- p' error )
    point label>> p point perceptron-guess - :> error
    p weights>> point x>> point y>> 2array
    [ lr error * * + ] 2map
    p bias>> lr error * + <perceptron> error ;

:: perceptron-wrong ( p points -- n )
    points [ p swap perceptron-guess ] map
    points [ label>> ] map [ = not ] 2map
    [ ] count ;

:: train-perceptron-epoch ( p points lr -- p' )
    points p [ lr perceptron-train drop ] reduce ;

<PRIVATE

:: (perceptron-record-of) ( epoch p points -- r )
    epoch p weights>> p bias>> p points perceptron-wrong
    <perceptron-record> ;

:: (perceptron-history) ( epoch epochs p points acc -- records )
    epoch epochs >= [ acc ] [
        p points perceptron-lr train-perceptron-epoch :> p'
        epoch 1 + epochs p' points
        acc epoch 1 + p' points (perceptron-record-of) suffix
        (perceptron-history)
    ] if ;

PRIVATE>

! Demo data and per-epoch records (epoch 0 is untrained).
:: perceptron-demo ( epochs seed -- points records )
    perceptron-points seed line-points :> points
    seed initial-perceptron :> p
    points
    0 epochs p points
    { } 0 p points (perceptron-record-of) suffix
    (perceptron-history) ;

! --- multilayer perceptron on XOR ---

! XOR samples { x y target }, inputs in {-1, 1}.
: xor-data ( -- data )
    { { -1.0 -1.0 0.0 } { -1.0 1.0 1.0 }
      { 1.0 -1.0 1.0 } { 1.0 1.0 0.0 } } ;

<PRIVATE

:: (hidden-rows) ( n state acc -- state' rows )
    n 0 = [ state acc ] [
        3 state 1.0 { } (random-weights) :> ( s row )
        n 1 - s acc row suffix (hidden-rows)
    ] if ;

PRIVATE>

! Seeded 2-hidden-1 network, weights in [-1, 1).
:: initial-mlp ( hidden seed -- m )
    hidden seed { } (hidden-rows) :> ( s rows )
    hidden 1 + s 1.0 { } (random-weights) nip
    rows swap <mlp> ;

<PRIVATE

:: (hidden-activations) ( m x y -- hidden )
    m hidden-weights>>
    [ x y 1.0 3array (dot) tanh ] map ;

PRIVATE>

! Forward pass: tanh hidden layer, sigmoid output.
:: mlp-forward ( m x y -- hidden out )
    m x y (hidden-activations) :> hidden
    m output-weights>> dup length 1 - head :> w2
    m output-weights>> last :> bias
    hidden w2 (dot) bias + sigmoid :> out
    hidden out ;

:: mlp-predict ( m x y -- out ) m x y mlp-forward nip ;

<PRIVATE

:: (sample-loss) ( m sample -- loss )
    m sample first sample second mlp-predict
    sample third - dup * ;

:: (sample-correct?) ( m sample -- ? )
    m sample first sample second mlp-predict 0.5 >=
    sample third 0.5 >= = ;

PRIVATE>

! Mean squared error over the XOR samples.
:: mlp-loss ( m -- loss )
    xor-data [ m swap (sample-loss) ] map sum 4.0 / ;

! Fraction of XOR samples classified correctly.
:: mlp-accuracy ( m -- acc )
    xor-data [ m swap (sample-correct?) ] map [ ] count 4.0 / ;

<PRIVATE

! Backpropagation for one sample. delta-out carries the
! sigmoid derivative; hidden deltas carry (1 - h^2).
:: (mlp-train-sample) ( m sample lr -- m' )
    m sample first sample second mlp-forward :> ( hidden out )
    out sample third - out 1.0 out - * * :> delta
    m output-weights>> dup length 1 - head :> w2
    m output-weights>> last :> bias
    w2 hidden [ lr delta * * - ] 2map :> w2'
    bias lr delta * - :> bias'
    m hidden-weights>> hidden w2
    [| row h w |
        delta w * 1.0 h dup * - * :> d
        row sample first sample second 1.0 3array
        [ lr d * * - ] 2map
    ] 3map :> rows'
    rows' w2' bias' suffix <mlp> ;

:: (mlp-train-passes) ( m passes lr -- m' )
    passes 0 = [ m ] [
        xor-data m [ lr (mlp-train-sample) ] reduce
        passes 1 - lr (mlp-train-passes)
    ] if ;

PRIVATE>

! One epoch: mlp-passes sweeps over the four XOR samples.
:: mlp-train-epoch ( m lr -- m' ) m mlp-passes lr (mlp-train-passes) ;

<PRIVATE

:: (grid-cell) ( m gx gy -- v )
    m gx grid-size 1 - / 2.0 * 1.0 - grid-range *
    1.0 gy grid-size 1 - / 2.0 * - grid-range *
    mlp-predict 100.0 * round >integer ;

:: (grid-row) ( m gy -- row )
    grid-size <iota> [ m swap gy (grid-cell) ] map ;

PRIVATE>

! Decision-boundary grid, rows top (y = +range) to bottom,
! values 0..100 (output probability times 100).
:: mlp-grid ( m -- grid )
    grid-size <iota> [ m swap (grid-row) ] map ;

<PRIVATE

:: (mlp-record-of) ( epoch m -- r )
    epoch m mlp-loss m mlp-accuracy m mlp-grid <mlp-record> ;

:: (mlp-history) ( epoch snapshots per m acc -- records )
    epoch snapshots > [ acc ] [
        per <iota> m [ drop mlp-lr mlp-train-epoch ] reduce :> m'
        epoch 1 + snapshots per m'
        acc epoch per * m' (mlp-record-of) suffix
        (mlp-history)
    ] if ;

PRIVATE>

! Snapshots of training: record 0 untrained, then one record
! every `per` epochs, `snapshots` records in all after it.
:: mlp-demo ( snapshots per seed -- records )
    mlp-hidden seed initial-mlp :> m
    1 snapshots per m
    { } 0 m (mlp-record-of) suffix (mlp-history) ;
