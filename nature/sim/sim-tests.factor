USING: accessors kernel math nature.sim nature.vec sequences tools.test ;
IN: nature.sim.tests

{ 48 } [ 42 initial-world boids>> length ] unit-test
{ 0 } [ 42 initial-world particles>> length ] unit-test
{ 4 } [ 42 initial-world step-world particles>> length ] unit-test
{ t } [
    42 initial-world step-world particles>>
    [ life>> 0.0 > ] all?
] unit-test
{ t } [
    200 42 simulate last particles>> length 900 <
] unit-test
{ t } [
    120 42 simulate last boids>>
    [ vel>> vmag max-speed 0.001 + <= ] all?
] unit-test
{ t } [
    120 42 simulate last boids>> [ pos>> x>>
        dup 0.0 >= swap world-width <= and ] all?
] unit-test
! Determinism: same seed, same first boid, bit for bit.
{ t } [
    42 initial-world boids>> first pos>> x>>
    42 initial-world boids>> first pos>> x>> =
] unit-test
{ t } [
    30 42 simulate last boids>> first pos>> y>>
    30 42 simulate last boids>> first pos>> y>> =
] unit-test
{ 600 } [ 600 42 simulate length ] unit-test
! Default cohesion weight reproduces the original scene exactly.
{ t } [
    60 42 simulate last boids>> first pos>> x>>
    60 42 default-cohesion-weight simulate-with-cohesion
    last boids>> first pos>> x>> =
] unit-test
! A different cohesion weight changes the flock, same seed.
{ t } [
    60 42 0.2 simulate-with-cohesion last boids>> first pos>> x>>
    60 42 2.4 simulate-with-cohesion last boids>> first pos>> x>> =
    not
] unit-test
! Stronger gravity carries particles lower on average.
{ t } [
    90 42 2.0 simulate-with-gravity last particles>>
    [ pos>> y>> ] map sum
    90 42 0.4 simulate-with-gravity last particles>>
    [ pos>> y>> ] map sum >
] unit-test
