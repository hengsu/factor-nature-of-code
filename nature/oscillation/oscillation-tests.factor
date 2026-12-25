USING: accessors kernel locals math nature.oscillation nature.vec
       sequences tools.test ;
IN: nature.oscillation.tests

<PRIVATE

: (pendulum) ( -- p )
    480.0 40.0 <vec> 220.0 0.7 0.0 <pendulum> ;

: (spring) ( -- s )
    760.0 40.0 <vec> 760.0 300.0 <vec>
    760.0 430.0 <vec> vzero <spring> ;

PRIVATE>

! Oscillator stays within its amplitude box.
{ t } [
    480.0 270.0 <vec> 200.0 120.0 <vec>
    0.0 0.0 <vec> 0.021 0.017 <vec> <oscillator>
    300 [ step-oscillator ] times oscillator-pos
    dup x>> 280.0 >= swap y>> dup 150.0 >= swap 390.0 <= and and
] unit-test

! Wave height is bounded by its amplitude.
{ t } [
    200 <iota> [ 4.8 * 37 wave-y abs 46.0 <= ] all?
] unit-test

! Pendulum swings through the bottom: angle changes sign,
! and damping keeps the swing from growing.
{ t } [
    (pendulum) 60 [ step-pendulum ] times angle>> 0.0 <
] unit-test

{ t } [
    (pendulum) 600 [ step-pendulum ] times angle>> abs 0.7 <
] unit-test

! Bob stays one length from the anchor.
{ t } [
    (pendulum) 123 [ step-pendulum ] times
    dup pendulum-bob swap anchor>> vdist 220.0 - abs 0.001 <
] unit-test

! Spring oscillates across its rest position and settles.
{ t } [
    (spring) 40 [ step-spring ] times pos>> y>> 300.0 <
] unit-test

{ t } [
    (spring) 2000 [ step-spring ] times pos>> y>> 300.0 - abs 1.0 <
] unit-test
