! Copyright (C) 2026 HengSu Kim.
! See https://factorcode.org/license.txt for BSD license.
USING: accessors formatting io io.encodings.utf8 io.files kernel
       math nature.sim nature.vec sequences ;
IN: nature.export

! Projection out of the model: frames as a JS global for the Canvas
! viewer. The viewer never computes physics; it only draws.

CONSTANT: frame-count 600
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

:: (frame-json) ( world -- s )
    "{\"t\":" world frame>> target-at (vec-json)
    ",\"p\":[" world particles>> [ (particle-json) ] map "," join
    "],\"b\":[" world boids>> [ (boid-json) ] map "," join "]}"
    append append append append append append ;

PRIVATE>

:: export-frames ( path -- )
    path utf8 [
        "window.NATURE_META={width:960,height:540,fps:60};"
        print
        "window.NATURE_FRAMES=[" write
        frame-count seed simulate [ (frame-json) ] map "," join write
        "];" print
    ] with-file-writer ;
