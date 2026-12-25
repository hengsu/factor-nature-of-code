USING: accessors arrays kernel math nature.neural sequences
       tools.test ;
IN: nature.neural.tests

! Activations.
{ 0.5 } [ 0.0 sigmoid ] unit-test
{ t } [ 2.0 sigmoid 0.5 > ] unit-test
{ t } [ -2.0 sigmoid 0.5 < ] unit-test
{ 1.0 } [ 0.0 sign-activation ] unit-test
{ -1.0 } [ -0.1 sign-activation ] unit-test

! Line labels: above y = 0.5x + 0.1 is +1, below is -1.
{ 1.0 } [ 0.0 0.5 line-label ] unit-test
{ -1.0 } [ 0.0 -0.5 line-label ] unit-test
{ 120 } [ 120 42 line-points length ] unit-test
{ t }
[ 120 42 line-points
  [ dup x>> swap y>> line-label ] map
  120 42 line-points [ label>> ] map = ] unit-test

! One training step moves weights toward the target:
! a wrong guess on a +1 point increases both weights.
{ t }
[ { -1.0 -1.0 } 0.0 <perceptron>
  1.0 1.0 1.0 <labeled-point> 0.1 perceptron-train
  drop weights>> first -1.0 > ] unit-test
{ 2.0 }
[ { -1.0 -1.0 } 0.0 <perceptron>
  1.0 1.0 1.0 <labeled-point> 0.1 perceptron-train nip ]
unit-test
{ 0.0 }
[ { 1.0 1.0 } 0.0 <perceptron>
  1.0 1.0 1.0 <labeled-point> 0.1 perceptron-train nip ]
unit-test

! Perceptron converges on the separable line data and the
! error count falls over training.
{ 0 } [ 40 42 perceptron-demo nip last wrong>> ] unit-test
{ t }
[ 40 42 perceptron-demo nip dup first wrong>>
  swap last wrong>> > ] unit-test
{ 41 } [ 40 42 perceptron-demo nip length ] unit-test
{ t }
[ 12 42 perceptron-demo nip [ wrong>> ] map
  12 42 perceptron-demo nip [ wrong>> ] map = ] unit-test

! MLP shapes and forward pass range.
{ 8 } [ 8 42 initial-mlp hidden-weights>> length ] unit-test
{ 3 } [ 8 42 initial-mlp hidden-weights>> first length ] unit-test
{ 9 } [ 8 42 initial-mlp output-weights>> length ] unit-test
{ t }
[ 8 42 initial-mlp 1.0 1.0 mlp-predict dup 0.0 > swap 1.0 < and ]
unit-test
{ 24 } [ 8 42 initial-mlp mlp-grid length ] unit-test
{ 24 } [ 8 42 initial-mlp mlp-grid first length ] unit-test

! Backpropagation learns XOR with the fixed seed: accuracy
! reaches 1 and loss falls well below its start.
{ 1.0 } [ 30 2 42 mlp-demo last accuracy>> ] unit-test
{ t }
[ 30 2 42 mlp-demo dup first loss>> swap last loss>> > ]
unit-test
{ t } [ 30 2 42 mlp-demo last loss>> 0.05 < ] unit-test
{ 31 } [ 30 2 42 mlp-demo length ] unit-test
{ t }
[ 10 2 42 mlp-demo [ loss>> ] map
  10 2 42 mlp-demo [ loss>> ] map = ] unit-test
{ t }
[ 10 2 42 mlp-demo last grid>>
  10 2 42 mlp-demo last grid>> = ] unit-test
