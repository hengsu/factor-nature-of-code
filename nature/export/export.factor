! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors arrays formatting grouping io io.directories
       io.encodings.utf8 io.files
       io.pathnames kernel locals math math.constants math.order
       math.parser nature.cellular nature.evolution nature.fractal
       nature.neural nature.neuroevolution nature.oscillation nature.random nature.sim
       nature.vec
       nature.verlet sequences ;
IN: nature.export

! Projection out of the model: four scenes of frames as JS globals
! for the Canvas viewer. The viewer never computes physics; it
! only draws. Scenes: flock (ch. 1, 2, 4, 5), random (ch. 0),
! oscillation (ch. 3), verlet (ch. 6), cellular (ch. 7),
! fractal (ch. 8), evolution (ch. 9), neural (ch. 10),
! neuroevolution (ch. 11).

CONSTANT: frame-count 600
CONSTANT: random-frame-count 360
CONSTANT: oscillation-frame-count 480
CONSTANT: verlet-frame-count 480
CONSTANT: cellular-frame-count 540
CONSTANT: fractal-frame-count 540
CONSTANT: rocket-generations 30
CONSTANT: rocket-population 40
CONSTANT: rocket-lifespan 160
CONSTANT: string-generations 160
CONSTANT: string-population 150
CONSTANT: neural-frame-count 540
CONSTANT: perceptron-epochs 12
CONSTANT: mlp-snapshots 30
CONSTANT: mlp-per-snapshot 2
CONSTANT: elementary-width 160
CONSTANT: elementary-generations 180
CONSTANT: life-width 80
CONSTANT: life-height 90
CONSTANT: life-generations 270
CONSTANT: bird-generations 20
CONSTANT: bird-population 60
CONSTANT: bird-steps 1200
CONSTANT: steering-generations 20
CONSTANT: steering-population 40
CONSTANT: steering-lifespan 160
CONSTANT: seed 42
CONSTANT: variant-flock-frames 300
CONSTANT: variant-particle-frames 180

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

! --- parameter variants for a viewer slider ---
! Same seed and initial conditions; one parameter changes.
! Boids only / particles only, so each file stays small.

:: (variant-boids-frame) ( world -- s )
    "{\"t\":" world frame>> target-at (vec-json)
    ",\"b\":[" world boids>> [ (boid-json) ] map "," join "]}"
    append append append append ;

! Every other particle: half the points, same motion.
:: (variant-particles-frame) ( world -- s )
    "{\"p\":["
    world particles>> 2 group [ first (particle-json) ] map
    "," join "]}" append append ;

! { value label file key }
: (cohesion-variants) ( -- seq )
    {
        { 0.2 "0.2（弱い）" "flock-cohesion-0.2.js"
          "flock-cohesion-0.2" }
        { 0.6 "0.6（既定）" "flock-cohesion-0.6.js"
          "flock-cohesion-0.6" }
        { 1.0 "1.0" "flock-cohesion-1.0.js"
          "flock-cohesion-1.0" }
        { 1.6 "1.6（強い）" "flock-cohesion-1.6.js"
          "flock-cohesion-1.6" }
        { 2.4 "2.4（とても強い）" "flock-cohesion-2.4.js"
          "flock-cohesion-2.4" }
    } ;

: (gravity-variants) ( -- seq )
    {
        { 0.4 "0.4倍（弱い）" "particles-gravity-0.4.js"
          "particles-gravity-0.4" }
        { 1.0 "1.0倍（既定）" "particles-gravity-1.0.js"
          "particles-gravity-1.0" }
        { 2.0 "2.0倍（強い）" "particles-gravity-2.0.js"
          "particles-gravity-2.0" }
    } ;

:: (variant-entry-json) ( spec frames -- s )
    "{\"value\":" spec first "%.1f" sprintf
    ",\"labelJa\":\"" spec second
    "\",\"file\":\"" spec third
    "\",\"key\":\"" spec fourth
    "\",\"frames\":" frames number>string "}"
    append append append append append append append
    append append append ;

:: (variant-group-json) ( id chapter parameter label description
                          fixed specs frames -- s )
    "{\"id\":\"" id "\",\"chapter\":" chapter number>string
    ",\"parameter\":\"" parameter
    "\",\"labelJa\":\"" label
    "\",\"descriptionJa\":\"" description
    "\",\"fixed\":" fixed
    ",\"variants\":["
    specs [ frames (variant-entry-json) ] map "," join "]}"
    append append append append append append append
    append append append append append append append ;

: (manifest-json) ( -- s )
    "{\"version\":1,\"seed\":42,"
    "\"world\":{\"width\":960,\"height\":540,\"fps\":60},"
    "\"global\":\"window.NATURE_VARIANTS\","
    "\"groups\":["
    "flock-cohesion" 5 "cohesion" "凝集の重み"
    "群れが中心へ集まろうとする強さ。分離・整列・追跡は固定。"
    "{\"separation\":1.6,\"alignment\":0.8,\"seek\":0.9}"
    (cohesion-variants) variant-flock-frames
    (variant-group-json)
    ","
    "particles-gravity" 2 "gravityScale" "重力の倍率"
    "粒子にかかる重力の強さ。風は固定。粒子は1つおきに収録。"
    "{\"wind\":true}"
    (gravity-variants) variant-particle-frames
    (variant-group-json)
    "]}"
    append append append append append append append ;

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

! --- fractal scene (chapter 8) ---
! Segment sets per depth are static data; frames carry only
! progress 0..1 and the viewer picks each panel's depth.
! Six panels: circles, Cantor, Koch curve, trees,
! L-system plant, Koch snowflake.

:: (segment-json) ( seg -- s )
    "[" seg a>> x>> (num) "," seg a>> y>> (num) ","
    seg b>> x>> (num) "," seg b>> y>> (num) "]"
    append append append append append append append append ;

:: (segments-json) ( segments -- s )
    "[" segments [ (segment-json) ] map "," join "]"
    append append ;

:: (circle-json) ( c -- s )
    "[" c first x>> (num) "," c first y>> (num) ","
    c second (num) "]"
    append append append append append append ;

:: (circles-stage-json) ( depth -- s )
    "[" 160.0 135.0 <vec> 90.0 depth recursive-circles
    [ (circle-json) ] map "," join "]" append append ;

:: (cantor-stage-json) ( depth -- s )
    "[" depth 1 + <iota>
    [ :> d 350.0 d 28.0 * 45.0 + 260.0 d
      cantor-row (segments-json) ]
    map "," join "]" append append ;

:: (koch-stage-json) ( depth -- s )
    660.0 160.0 <vec> 920.0 160.0 <vec> <segment>
    depth koch-curve (segments-json) ;

:: (tree-stage-json) ( depth -- s )
    "{\"d\":" 85.0 520.0 <vec> pi neg 2.0 / 62.0 depth
    0.34 0.68 tree (segments-json)
    ",\"s\":" 225.0 520.0 <vec> pi neg 2.0 / 52.0 depth
    seed stochastic-tree (segments-json) "}"
    append append append append ;

: (plant-rules) ( -- rules )
    { { CHAR: X "F+[[X]-X]-F[-FX]+X" } { CHAR: F "FF" } } ;

:: (lsystem-stage-json) ( generation -- s )
    "X" (plant-rules) generation l-expand
    480.0 528.0 <vec> pi neg 2.0 / 1.5 0.44 l-segments
    (segments-json) ;

:: (snowflake-stage-json) ( depth -- s )
    800.0 405.0 <vec> 105.0 depth koch-snowflake
    (segments-json) ;

:: (stages-json) ( count quot -- s )
    "[" count <iota> quot map "," join "]" append append ;
    inline

: (fractal-json) ( -- s )
    "{\"circles\":" 8 [ (circles-stage-json) ] (stages-json)
    ",\"cantor\":" 8 [ (cantor-stage-json) ] (stages-json)
    ",\"koch\":" 6 [ (koch-stage-json) ] (stages-json)
    ",\"tree\":" 10 [ (tree-stage-json) ] (stages-json)
    ",\"lsystem\":" 7 [ (lsystem-stage-json) ] (stages-json)
    ",\"snowflake\":" 6 [ (snowflake-stage-json) ] (stages-json)
    "}" append append append append append append
    append append append append append append ;

! Progress rises for 420 frames, then holds full depth.
:: (fractal-frame-json) ( frame -- s )
    frame 420.0 / 1.0 min "%.3f" sprintf ;


! --- evolution scene (chapter 9) ---
! Generation histories are static data: rocket paths per
! generation plus the string evolution records. Frames only
! say which generation and step to show.

:: (path-json) ( path -- s )
    "[" path [ (vec-json) ] map "," join "]" append append ;

:: (rocket-generation-json) ( g -- s )
    "{\"best\":" g best>> "%.2f" sprintf
    ",\"avg\":" g average>> "%.2f" sprintf
    ",\"completed\":" g completed>> number>string
    ",\"paths\":[" g paths>> [ (path-json) ] map "," join
    "]}" append append append append append append append
    append ;

:: (string-record-json) ( r -- s )
    "{\"best\":\"" r best>> "\",\"fitness\":"
    r fitness>> "%.3f" sprintf ",\"avg\":"
    r average>> "%.3f" sprintf "}"
    append append append append append append ;

: (evolution-json) ( -- s )
    "{\"target\":[320,48],\"start\":[320,392],"
    "\"obstacle\":[140,206,360,20],\"generations\":["
    append
    rocket-generations rocket-population rocket-lifespan
    seed evolve-rockets
    [ (rocket-generation-json) ] map "," join append
    "],\"strings\":[" append
    string-generations string-population seed evolve-string
    [ (string-record-json) ] map "," join append
    "]}" append ;

:: (evolution-frame-json) ( frame -- s )
    "{\"g\":" frame 41 /i number>string
    ",\"s\":" frame 41 mod number>string "}"
    append append append append ;

! --- neural scene (chapter 10) ---
! Points and per-epoch perceptron records plus MLP snapshot
! grids are static data; frames only carry progress 0..1.

:: (point-json) ( p -- s )
    "[" p x>> "%.3f" sprintf "," p y>> "%.3f" sprintf ","
    p label>> (num) "]"
    append append append append append append ;

:: (perceptron-record-json) ( r -- s )
    "{\"epoch\":" r epoch>> number>string
    ",\"w\":[" r weights>> [ "%.4f" sprintf ] map "," join
    "],\"bias\":" r bias>> "%.4f" sprintf
    ",\"wrong\":" r wrong>> number>string "}"
    append append append append append append append append ;

:: (grid-row-json) ( row -- s )
    "[" row [ number>string ] map "," join "]"
    append append ;

:: (mlp-record-json) ( r -- s )
    "{\"epoch\":" r epoch>> number>string
    ",\"loss\":" r loss>> "%.4f" sprintf
    ",\"accuracy\":" r accuracy>> "%.2f" sprintf
    ",\"grid\":[" r grid>> [ (grid-row-json) ] map "," join
    "]}" append append append append append append append append ;

:: (neural-json) ( -- s )
    perceptron-epochs seed perceptron-demo :> ( points records )
    "{\"points\":[" points [ (point-json) ] map "," join append
    "],\"perceptron\":[" append
    records [ (perceptron-record-json) ] map "," join append
    "],\"mlp\":[" append
    mlp-snapshots mlp-per-snapshot seed mlp-demo
    [ (mlp-record-json) ] map "," join append
    "]}" append ;

:: (neural-frame-json) ( frame -- s )
    frame neural-frame-count 1 - / "%.3f" sprintf ;

! --- neuroevolution scene (chapter 11) ---
! Bird paths per generation plus the shared pipe gap
! centers, and the steering generations' best paths.
! Frames say which generation and sample step to show.

:: (bird-path-json) ( path -- s )
    "[" path [ (num) ] map "," join "]" append append ;

:: (bird-generation-json) ( g -- s )
    "{\"best\":" g best>> "%.0f" sprintf
    ",\"avg\":" g average>> "%.0f" sprintf
    ",\"pipes\":" g pipes>> number>string
    ",\"paths\":[" g paths>> [ (bird-path-json) ] map "," join
    "]}" append append append append append append append
    append ;

:: (steering-generation-json) ( g -- s )
    "{\"best\":" g best>> "%.2f" sprintf
    ",\"avg\":" g average>> "%.2f" sprintf
    ",\"completed\":" g completed>> number>string
    ",\"path\":" g best-path>> (path-json) "}"
    append append append append append append append
    append ;

: (neuroevolution-json) ( -- s )
    "{\"gaps\":[" bird-steps 100 /i 4 + seed gap-centers
    [ (num) ] map "," join append
    "],\"generations\":[" append
    bird-generations bird-population bird-steps seed
    evolve-birds [ (bird-generation-json) ] map "," join append
    "],\"steering\":[" append
    steering-generations steering-population steering-lifespan
    seed evolve-steering
    [ (steering-generation-json) ] map "," join append
    "]}" append ;

:: (neuroevolution-frame-json) ( frame -- s )
    "{\"g\":" frame bird-steps 4 /i 1 + /i number>string
    ",\"s\":" frame bird-steps 4 /i 1 + mod number>string "}"
    append append append append ;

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
    ] (write-js)
    dir "frames-evolution.js" [
        "window.NATURE_EVOLUTION=" write (evolution-json)
        write ";" print
        "window.NATURE_SCENES.evolution=[" write
        rocket-generations 41 *
        <iota> [ (evolution-frame-json) ] map "," join
        write "];" print
    ] (write-js)
    dir "frames-neural.js" [
        "window.NATURE_NEURAL=" write (neural-json) write
        ";" print
        "window.NATURE_SCENES.neural=[" write
        neural-frame-count <iota>
        [ (neural-frame-json) ] map "," join write "];" print
    ] (write-js)
    dir "frames-neuroevolution.js" [
        "window.NATURE_NEUROEVOLUTION=" write
        (neuroevolution-json) write ";" print
        "window.NATURE_SCENES.neuroevolution=[" write
        bird-generations bird-steps 4 /i 1 + *
        <iota> [ (neuroevolution-frame-json) ] map "," join
        write "];" print
    ] (write-js)
    dir "frames-fractal.js" [
        "window.NATURE_FRACTAL=" write (fractal-json) write
        ";" print
        "window.NATURE_SCENES.fractal=[" write
        fractal-frame-count <iota>
        [ (fractal-frame-json) ] map "," join write "];" print
    ] (write-js) ;

! Parameter variants under dir (viewer/variants): one JS file
! per setting plus manifest.json for the slider. Each file
! registers window.NATURE_VARIANTS[key] = [frames...].
:: export-variants ( dir -- )
    dir make-directories
    (cohesion-variants) [| spec |
        dir spec third [
            "window.NATURE_VARIANTS=window.NATURE_VARIANTS||{};"
            print
            "window.NATURE_VARIANTS[\"" write spec fourth write
            "\"]=[" write
            variant-flock-frames seed spec first
            simulate-with-cohesion
            [ (variant-boids-frame) ] map "," join write
            "];" print
        ] (write-js)
    ] each
    (gravity-variants) [| spec |
        dir spec third [
            "window.NATURE_VARIANTS=window.NATURE_VARIANTS||{};"
            print
            "window.NATURE_VARIANTS[\"" write spec fourth write
            "\"]=[" write
            variant-particle-frames seed spec first
            simulate-with-gravity
            [ (variant-particles-frame) ] map "," join write
            "];" print
        ] (write-js)
    ] each
    dir "manifest.json" [ (manifest-json) print ] (write-js) ;
