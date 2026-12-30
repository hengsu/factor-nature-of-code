! Fractals (chapter 8), editable subset script.
! Runs both in the Space (js/factor.js subset interpreter) and in
! real Factor 0.102. No tuples: a segment is { x1 y1 x2 y2 }.
! Generation words return segment arrays for drawing; edit the
! parameter words below and press Run in the Space.
USING: arrays combinators kernel locals math math.constants
       math.functions sequences sequences.generalizations ;
IN: nature.script.fractal

! ---- parameters (edit me) ----
: koch-depth ( -- n ) 4 ;
: tree-depth ( -- n ) 8 ;
: branch-angle ( -- x ) 0.45 ;
: branch-shrink ( -- x ) 0.72 ;
: lsystem-generations ( -- n ) 4 ;
: lsystem-angle ( -- x ) 0.42 ;
: lsystem-step ( -- x ) 7.0 ;

! ---- Koch curve: each segment becomes four ----
DEFER: koch-subdivide
:: koch-subdivide ( seg depth -- segments )
    depth 0 = [ seg 1array ] [
        seg first seg third seg first - 3.0 / + >float :> ax
        seg second seg fourth seg second - 3.0 / + >float :> ay
        seg first seg third seg first - 2.0 * 3.0 / + >float :> bx
        seg second seg fourth seg second - 2.0 * 3.0 / + >float :> by
        bx ax - :> dx
        by ay - :> dy
        ax dx pi 3.0 / cos * + dy pi 3.0 / sin * + >float :> px
        ay dx pi 3.0 / sin * - dy pi 3.0 / cos * + >float :> py
        seg first seg second ax ay 4 narray depth 1 - koch-subdivide
        ax ay px py 4 narray depth 1 - koch-subdivide append
        px py bx by 4 narray depth 1 - koch-subdivide append
        bx by seg third seg fourth 4 narray depth 1 - koch-subdivide append
    ] if ;

:: koch-segments-at ( depth -- segments )
    { 300.0 180.0 660.0 180.0 } depth koch-subdivide ;

:: koch-segments ( -- segments ) koch-depth koch-segments-at ;

! ---- recursive tree ----
DEFER: tree-branch
:: tree-branch ( x y angle len depth -- segments )
    x len angle cos * + :> x2
    y len angle sin * + :> y2
    x y x2 y2 4 narray 1array
    depth 0 > [
        x2 y2 angle branch-angle - len branch-shrink *
        depth 1 - tree-branch append
        x2 y2 angle branch-angle + len branch-shrink *
        depth 1 - tree-branch append
    ] when ;

:: tree-segments-at ( depth -- segments )
    480.0 520.0 pi 2.0 / neg 150.0 depth tree-branch ;

:: tree-segments ( -- segments ) tree-depth tree-segments-at ;

! ---- L-system: F -> F[+F]F[-F]F, turtle interpretation ----
:: lsystem-rule ( sym -- symbols )
    sym "F" = [ { "F" "[" "+" "F" "]" "F" "[" "-" "F" "]" "F" } ]
    [ sym 1array ] if ;

:: expand-once ( symbols -- symbols' )
    symbols [ lsystem-rule ] map concat ;

:: lsystem-symbols ( generations -- symbols )
    { "F" } generations [ expand-once ] times ;

! Turtle state is { x y angle stack segments }.
:: turtle-step ( state sym -- state' )
    state first :> x
    state second :> y
    state third :> angle
    state 3 swap nth :> saved
    state 4 swap nth :> segments
    sym "F" = [
        x lsystem-step angle cos * + :> x2
        y lsystem-step angle sin * + :> y2
        x2 y2 angle saved
        segments x y x2 y2 4 narray suffix 5 narray
    ] [
        sym "+" = [
            x y angle lsystem-angle + saved segments 5 narray
        ] [
            sym "-" = [
                x y angle lsystem-angle - saved segments 5 narray
            ] [
                sym "[" = [
                    x y angle
                    saved x y angle 3array suffix segments 5 narray
                ] [
                    saved last :> top
                    top first top second top third
                    saved dup length 1 - head segments 5 narray
                ] if
            ] if
        ] if
    ] if ;

:: lsystem-segments-at ( generations -- segments )
    generations lsystem-symbols
    480.0 520.0 pi 2.0 / neg { } { } 5 narray
    [ turtle-step ] reduce 4 swap nth ;

:: lsystem-segments ( -- segments )
    lsystem-generations lsystem-segments-at ;

! All three panels at the current parameters: { koch tree lsys }.
:: fractal-all ( -- panels )
    koch-segments tree-segments lsystem-segments 3array ;
