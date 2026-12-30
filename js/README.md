# js/ — Factor subset interpreter for in-Space execution

`factor.js` is a small Factor subset interpreter in JavaScript
(adapted from the author's factor-js experiment), extended so the
Space can execute edited simulation code in place instead of only
replaying precomputed frames. `scripts/*.factor` are editable
simulation scripts written in the subset; they also run unchanged
in real Factor 0.102, and `test.js` cross-checks the numbers.

Run the tests:

    node js/test.js

## Supported subset

- Definitions: `: name ( effect ) body ;`, `:: name ( effect ) body ;`
  with lexical locals, `:> name` and `:> ( a b )` bindings inside
  `::`, `[| a b | body ]` lambda locals, `CONSTANT: name value ;`
  (scalar value), `DEFER: name`, `SYMBOL: name` (pushes its name).
  `USING: ... ;`, `USE:`, `IN:`, `MAIN:`, `<PRIVATE`/`PRIVATE>` are
  accepted and ignored — there is one flat dictionary.
- Literals: integers, rationals (`1/3`, exact, BigInt), floats,
  strings, `t`/`f`, array literals `{ ... }` (values only),
  quotations `[ ... ]`.
- Stack: `dup drop swap over nip tuck rot -rot 2dup 2drop 2swap
  pick clear depth`.
- Arithmetic: `+ - * / /i mod min max neg abs 1+ 1- sq < <= > >=
  = /= zero? even? odd? >float >integer round truncate ceiling
  floor sgn clamp between?` and floating math `sin cos tan asin
  acos atan atan2 sqrt exp log sinh cosh tanh ^ pi 2pi e`.
- Logic: `and or not`.
- Sequences (arrays): `length first second third fourth first2
  first3 first4 rest last butlast nth set-nth head tail append
  reverse concat empty? member? suffix 1array 2array 3array 4array
  narray <array> <iota> sum product zip clone >array sort sort-by unclip
  unclip-last`.
- Combinators: `call dip 2dip keep bi bi@ 2bi tri bi* cleave if if*
  when unless cond curry compose times map map-index 2map filter
  each each-index count any? all? reduce replicate while until`.
- Types: `number? rational? integer? float? string? array?
  quotation? boolean?`.
- Output: `. print .s nl number>string` (captured, not printed).
- Seeded random (Space-only, **not** in real Factor):
  `seed-random ( n -- )`, `random-float ( -- x )`. Scripts that
  must agree with real Factor carry their own LCG instead (see
  `scripts/flocking.factor`).

## Not supported

Tuples and accessors (`TUPLE:`, `slot>>`, `>>slot`, `boa`),
hashtables, generics/methods (`GENERIC:`, `M:`), namespaces and
variables (`get`/`set`/`with-variable`), `let`, macros, parsing
words, FFI, threads, and most of the standard library. The full
`nature.*` vocabularies use tuples, so they do **not** run here;
the `scripts/` versions re-express the same models with plain
arrays (`{ x y vx vy }` instead of a boid tuple).

Known numeric divergence: an integer-valued float literal such as
`960.0` is indistinguishable from the integer `960` in JavaScript,
so `1.0 2.0 /` yields the exact rational `1/2` here where real
Factor yields the float `0.5`. Scripts use `>float` after divisions
whose result feeds drawing, so canvas-facing values are plain
numbers. Also, `mod` here always returns a non-negative result
for a positive divisor, where real Factor keeps the dividend's
sign; scripts that wrap indices shift by the modulus first so
both agree. Unknown words throw `no word named: <word>`, which
the Space shows as the error message.
