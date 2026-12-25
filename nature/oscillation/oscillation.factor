! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors kernel locals math math.functions nature.vec
       sequences ;
IN: nature.oscillation

! Chapter 3, Oscillation: simple harmonic motion, waves, the
! pendulum, and springs. Pure model; drawing lives in the viewer.

! An oscillator: pos = center + amplitude * sin(angle) per axis.
TUPLE: oscillator center amplitude angle velocity ;
: <oscillator> ( center amplitude angle velocity -- o )
    oscillator boa ;

:: oscillator-pos ( o -- pos )
    o center>> o amplitude>> x>> o angle>> x>> sin *
    o amplitude>> y>> o angle>> y>> sin * <vec> v+ ;

:: step-oscillator ( o -- o' )
    o clone o angle>> o velocity>> v+ >>angle ;

! Wave height at x in frame t: y = a sin(k x - w t).
:: wave-y ( x frame -- y )
    46.0 0.021 x * 0.045 frame * - sin * ;

! Pendulum: angular acceleration = -(g / L) sin(angle), damped.
TUPLE: pendulum anchor length angle ang-vel ;
: <pendulum> ( anchor length angle ang-vel -- p ) pendulum boa ;

CONSTANT: gravity 0.35
CONSTANT: pendulum-damping 0.999

:: step-pendulum ( p -- p' )
    gravity p length>> / p angle>> sin * neg :> accel
    p ang-vel>> accel + pendulum-damping * :> vel
    p clone vel >>ang-vel p angle>> vel + >>angle ;

:: pendulum-bob ( p -- pos )
    p anchor>> p length>> p angle>> sin *
    p length>> p angle>> cos * <vec> v+ ;

! Spring: F = -k (pos - rest-pos), damped (Hooke's law).
TUPLE: spring anchor rest pos vel ;
: <spring> ( anchor rest pos vel -- s ) spring boa ;

CONSTANT: spring-k 0.012
CONSTANT: spring-damping 0.985

:: step-spring ( s -- s' )
    s pos>> s rest>> v- spring-k neg v* :> force
    s vel>> force v+ spring-damping v* :> vel
    s clone vel >>vel s pos>> vel v+ >>pos ;
