USING: accessors math nature.vec tools.test ;
IN: nature.vec.tests

{ 4.0 } [ 1.0 2.0 <vec> 3.0 4.0 <vec> v+ x>> ] unit-test
{ 6.0 } [ 1.0 2.0 <vec> 3.0 4.0 <vec> v+ y>> ] unit-test
{ -2.0 } [ 1.0 2.0 <vec> 3.0 4.0 <vec> v- x>> ] unit-test
{ 11.0 } [ 1.0 2.0 <vec> 3.0 4.0 <vec> vdot ] unit-test
{ 5.0 } [ 3.0 4.0 <vec> vmag ] unit-test
{ 5.0 } [ 0.0 0.0 <vec> 3.0 4.0 <vec> vdist ] unit-test
{ 0.6 } [ 3.0 4.0 <vec> vnorm x>> ] unit-test
{ 0.8 } [ 3.0 4.0 <vec> vnorm y>> ] unit-test
{ 0.0 } [ vzero vnorm vmag ] unit-test
{ 2.5 } [ 3.0 4.0 <vec> 2.5 vlimit vmag ] unit-test
{ 5.0 } [ 3.0 4.0 <vec> 10.0 vlimit vmag ] unit-test
{ 2.0 } [ 1.0 2.0 <vec> 2.0 v* y>> 2.0 / ] unit-test
