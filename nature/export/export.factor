! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays formatting io io.encodings.utf8 io.files
       io.pathnames kernel locals math math.order math.parser
       nature.oscillation
       nature.cellular nature.random nature.sim nature.vec
       nature.verlet sequences ;
IN: nature.export

! Projection out of the model: four scenes of frames as JS globals
! for the Canvas viewer. The viewer never computes physics; it
! only draws. Scenes: flock (ch. 1, 2, 4, 5), random (ch. 0),
! oscillation (ch. 3), verlet (ch. 6), cellular (ch. 7).

CONSTANT: frame-count 600
CONSTANT: random-frame-count 360
CONSTANT: oscillation-frame-count 480
CONSTANT: verlet-frame-count 480
CONSTANT: cellular-frame-count 540
CONSTANT: elementary-width 160
CONSTANT: elementary-generations 180
CONSTANT: life-width 80
CONSTANT: life-height 90
CONSTANT: life-generations 270
CONSTANT: seed 42

<PRIVATE

: (num) ( n -- s ) "%.0f" sprintf ;

: (vel) ( n -- s ) "%.1f" sprintf ;

:: (vec-json) ( v -- s )
    "[" v x>> (num) "," v y>> (num) "]" append append append append ;

:: (particle-json) ( p -- s )
    "[" p pos>> x>> (num) "," p pos>> y>> (num) ","
    p life>> p max-life>> / "%.2f" sprintf "]"
    append append append append append append ;

:: (boid-json) ( b -- s )
    "[" b pos>> x>> (num) "," b pos>> y>> (num) ","
    b vel>> x>> (vel) "," b vel>> y>> (vel) "]"
    append append append append append append append append ;

:: (flock-frame-json) ( world -- s )
    "{\"t\":" world frame>> target-at (vec-json)
    ",\"p\":[" world particles>> [ (particle-json) ] map "," join
    "],\"b\":[" world boids>> [ (boid-json) ] map "," join "]}"
    append append append append append append ;

! --- randomness scene (chapter 0) ---

:: (clamp-walker) ( w -- w' )
    w clone
    w pos>> x>> 16.0 max 944.0 min
    w pos>> y>> 16.0 max 524.0 min <vec> >>pos ;

:: (step-walkers) ( walkers state -- state' walkers' )
    walkers first state seed step-walker :> ( s1 w1 )
    walkers second s1 seed step-walker :> ( s2 w2 )
    walkers third s2 seed step-walker :> ( s3 w3 )
    s3 w1 (clamp-walker) w2 (clamp-walker) w3 (clamp-walker)
    3array ;

! Six Gaussian dots per frame: x ~ N(720, 55), y uniform.
:: (gaussian-dots) ( n state acc -- state' dots )
    n 0 = [ state acc ] [
        state rand-gaussian :> ( s1 z )
        s1 70.0 470.0 rand-range :> ( s2 y )
        n 1 - s2 acc 720.0 z 55.0 * + y <vec> suffix
        (gaussian-dots)
    ] if ;

:: (random-frame-json) ( walkers dots -- s )
    "{\"w\":[" walkers [ pos>> (vec-json) ] map "," join
    "],\"g\":[" dots [ (vec-json) ] map "," join "]}"
    append append append append ;

:: (random-frames) ( n walkers state acc -- frames )
    n 0 = [ acc ] [
        walkers state (step-walkers) :> ( s1 walkers' )
        6 s1 { } (gaussian-dots) :> ( s2 dots )
        n 1 - walkers' s2
        acc walkers' dots (random-frame-json) suffix
        (random-frames)
    ] if ;

: (initial-walkers) ( -- walkers )
    160.0 270.0 <vec> "uniform" initial-walker
    480.0 270.0 <vec> "gaussian" initial-walker
    800.0 270.0 <vec> "perlin" initial-walker 3array ;

! Static Perlin field, 48x27 cells, values 0..255.
:: (noise-cell) ( ix iy -- n )
    ix 0.16 * iy 0.16 * seed noise2 0.5 * 0.5 + 255.0 *
    0.0 max 255.0 min >integer ;

:: (noise-row) ( iy -- s )
    "[" 48 <iota> [ iy (noise-cell) number>string ] map "," join
    "]" append append ;

: (noise-grid-json) ( -- s )
    "[" 27 <iota> [ (noise-row) ] map "," join "]"
    append append ;

! --- oscillation scene (chapter 3) ---

: (initial-oscillators) ( -- seq )
    240.0 130.0 <vec> 170.0 70.0 <vec>
    0.0 0.0 <vec> 0.021 0.013 <vec> <oscillator>
    720.0 130.0 <vec> 170.0 70.0 <vec>
    1.0 0.0 <vec> 0.017 0.026 <vec> <oscillator>
    480.0 130.0 <vec> 90.0 90.0 <vec>
    0.0 1.57 <vec> 0.019 0.019 <vec> <oscillator> 3array ;

: (initial-pendulum) ( -- p )
    240.0 300.0 <vec> 190.0 0.75 0.0 <pendulum> ;

: (initial-spring) ( -- s )
    720.0 300.0 <vec> 720.0 430.0 <vec>
    720.0 515.0 <vec> vzero <spring> ;

:: (oscillation-frame-json) ( frame oscillators pendulum spring -- s )
    "{\"o\":[" oscillators [ oscillator-pos (vec-json) ] map
    "," join "],\"wave\":["
    49 <iota> [ 20.0 * frame wave-y (num) ] map "," join
    "],\"pend\":" pendulum pendulum-bob (vec-json)
    ",\"spring\":" spring pos>> (vec-json) "}"
    append append append append append append append append ;

:: (oscillation-frames) ( n frame oscillators pendulum spring acc
                           -- frames )
    n 0 = [ acc ] [
        oscillators [ step-oscillator ] map :> oscillators'
        pendulum step-pendulum :> pendulum'
        spring step-spring :> spring'
        n 1 - frame 1 + oscillators' pendulum' spring'
        acc frame oscillators' pendulum' spring'
        (oscillation-frame-json) suffix
        (oscillation-frames)
    ] if ;

! --- verlet scene (chapter 6) ---
! Links are static: exported once. Frames carry positions only,
! one array per body, in demo-bodies order.

:: (link-json) ( c -- s )
    "[" c a>> number>string "," c b>> number>string "]"
    append append append append ;

:: (body-links-json) ( b -- s )
    "[" b constraints>> [ (link-json) ] map "," join "]"
    append append ;

: (verlet-links-json) ( -- s )
    "[" seed demo-bodies [ (body-links-json) ] map "," join "]"
    append append ;

:: (body-frame-json) ( b -- s )
    "[" b particles>> [ pos>> (vec-json) ] map "," join "]"
    append append ;

:: (verlet-frame-json) ( bodies -- s )
    "[" bodies [ (body-frame-json) ] map "," join "]"
    append append ;

:: (verlet-frames) ( n frame bodies acc -- frames )
    n 0 = [ acc ] [
        bodies [ frame step-body ] map :> bodies'
        n 1 - frame 1 + bodies'
        acc bodies' (verlet-frame-json) suffix
        (verlet-frames)
    ] if ;

! --- cellular scene (chapter 7) ---
! Histories are static data, hex-encoded rows (four cells per
! digit). Frames only say which rule / generation to show:
! each rule plays for 180 frames, Life advances every 2 frames.

: (elementary-rules) ( -- seq ) { 30 90 110 } ;

:: (elementary-history-json) ( rule -- s )
    "[\"" elementary-width single-seed-row rule
    elementary-generations elementary-history
    [ row>hex ] map "\",\"" join "\"]"
    append append ;

:: (life-generation-json) ( grid -- s )
    "[\"" grid [ row>hex ] map "\",\"" join "\"]"
    append append ;

: (cellular-json) ( -- s )
    "{\"rules\":[30,90,110],\"elementary\":["
    (elementary-rules) [ (elementary-history-json) ] map "," join
    "],\"life\":["
    life-width life-height 0.18 seed random-life
    life-generations life-history
    [ (life-generation-json) ] map "," join
    "]}" append append append append ;

:: (cellular-frame-json) ( frame -- s )
    "{\"r\":" frame elementary-generations /i number>string
    ",\"g\":" frame elementary-generations mod number>string
    ",\"l\":" frame 2 /i number>string "}"
    append append append append append append ;

PRIVATE>

! Frame data is split per scene (flock in two halves) so no
! single generated file grows past a few MB; the viewer loads
! them in order and each file adds its scene to NATURE_SCENES.

:: (write-js) ( dir name quot -- )
    dir name append-path utf8 quot with-file-writer ; inline

:: export-frames ( dir -- )
    dir "frames-meta.js" [
        "window.NATURE_META={width:960,height:540,fps:60};"
        print
        "window.NATURE_NOISE=" write (noise-grid-json) write
        ";" print
        "window.NATURE_VERLET_LINKS=" write
        (verlet-links-json) write ";" print
        "window.NATURE_SCENES={};" print
    ] (write-js)
    frame-count seed simulate [ (flock-frame-json) ] map
    :> flock
    dir "frames-flock-1.js" [
        "window.NATURE_SCENES.flock=[" write
        flock 300 head "," join write "];" print
    ] (write-js)
    dir "frames-flock-2.js" [
        "window.NATURE_SCENES.flock=" write
        "window.NATURE_SCENES.flock.concat([" write
        flock 300 tail "," join write "]);" print
    ] (write-js)
    dir "frames-random.js" [
        "window.NATURE_SCENES.random=[" write
        random-frame-count (initial-walkers) seed { }
        (random-frames) "," join write "];" print
    ] (write-js)
    dir "frames-oscillation.js" [
        "window.NATURE_SCENES.oscillation=[" write
        oscillation-frame-count 0 (initial-oscillators)
        (initial-pendulum) (initial-spring) { }
        (oscillation-frames) "," join write "];" print
    ] (write-js)
    dir "frames-verlet.js" [
        "window.NATURE_SCENES.verlet=[" write
        verlet-frame-count 0 seed demo-bodies { }
        (verlet-frames) "," join write "];" print
    ] (write-js)
    dir "frames-cellular.js" [
        "window.NATURE_CELLULAR=" write (cellular-json) write
        ";" print
        "window.NATURE_SCENES.cellular=[" write
        cellular-frame-count <iota>
        [ (cellular-frame-json) ] map "," join write "];" print
    ] (write-js) ;
