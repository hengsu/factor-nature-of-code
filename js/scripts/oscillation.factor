! Oscillation (chapter 3), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: pendulum state is { angle vel },
! a wave point is { x y }.
! Edit the parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions sequences ;
IN: nature.script.oscillation

! ---- parameters (edit me) ----
: pendulum-length ( -- x ) 220.0 ;
: pendulum-gravity ( -- x ) 0.4 ;
: pendulum-damping ( -- x ) 0.995 ;
: wave-amplitude ( -- x ) 60.0 ;
: wave-period ( -- x ) 240.0 ;
: wave-speed ( -- x ) 0.05 ;

:: initial-pendulum ( -- state ) 0.9 0.0 2array ;

! Angular acceleration = -(g / L) sin(angle), with damping.
:: step-pendulum ( state -- state' )
    state first :> angle
    state second
    pendulum-gravity pendulum-length / angle sin * -
    pendulum-damping * :> vel
    angle vel + vel 2array ;

! Bob position for drawing: pivot at (240, 80).
:: pendulum-bob ( state -- x y )
    240.0 pendulum-length state first sin * +
    80.0 pendulum-length state first cos * + ;

! One row of wave points across the width, phase by frame.
:: wave-points ( frame -- points )
    97 <iota> [| i |
        i 10.0 * :> x
        x 2pi * wave-period / frame wave-speed * - sin
        wave-amplitude * 400.0 + :> y
        x y 2array
    ] map ;

:: oscillator-x ( frame -- x )
    720.0 120.0 frame 0.03 * cos * + ;
