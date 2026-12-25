! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors kernel math math.functions ;
IN: nature.vec

! A 2D vector. The Nature of Code chapter 1, in Factor.
TUPLE: vec { x initial: 0.0 } { y initial: 0.0 } ;
: <vec> ( x y -- v ) vec boa ;

: vzero ( -- v ) 0.0 0.0 <vec> ;

:: v+ ( a b -- c ) a x>> b x>> + a y>> b y>> + <vec> ;

:: v- ( a b -- c ) a x>> b x>> - a y>> b y>> - <vec> ;

:: v* ( v n -- w ) v x>> n * v y>> n * <vec> ;

:: v/ ( v n -- w ) v x>> n / v y>> n / <vec> ;

:: vdot ( a b -- n ) a x>> b x>> * a y>> b y>> * + ;

: vmag2 ( v -- n ) dup vdot ;

: vmag ( v -- n ) vmag2 sqrt ;

:: vdist ( a b -- n ) a b v- vmag ;

! Unit vector in the same direction; the zero vector stays zero.
:: vnorm ( v -- w )
    v vmag :> m
    m 0.0 = [ v ] [ v m v/ ] if ;

! Cap the magnitude at n, keeping the direction.
:: vlimit ( v n -- w )
    v vmag :> m
    m n > [ v vnorm n v* ] [ v ] if ;

! Vector of length n at angle theta (radians).
:: polar ( n theta -- v ) n theta cos * n theta sin * <vec> ;
