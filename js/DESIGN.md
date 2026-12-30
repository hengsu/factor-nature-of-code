# Design: executing edited Factor code inside the Space

Goal: in the Space「Nature of Code in Factor」, editing the Factor
code and pressing Run executes it on the spot and animates the
result — no copy-out / recompute / paste-back round trip.

## How it embeds

- The Space bundles `js/factor.js` (no dependencies; exposes
  `window.FactorJS.createInterpreter()`) and the text of
  `js/scripts/*.factor` as the initial editor contents for the
  chapters that have scripts (flocking ch.5, particles ch.2/4,
  oscillation ch.3). Other chapters keep the precomputed-frame
  playback until a script is written for them.
- Each script exposes a small contract the Space drives:
  - flocking: `initial-boids ( seed -- boids )`,
    `step-boids ( boids frame -- boids' )`, boid = `{ x y vx vy }`.
  - particles: `initial-state ( seed -- state )`,
    `step-particles ( state -- state' )`,
    state = `{ particles rng frame }`, particle = `{ x y vx vy life }`.
  - oscillation: `initial-pendulum`, `step-pendulum`,
    `pendulum-bob`, `wave-points ( frame -- points )`.
- Run flow: create a fresh interpreter, `run(editorText)`, call the
  initial word, then per animation frame push the state (and frame
  number), `run('step-...')`, pop the new state, and draw it on the
  canvas (boids as oriented triangles from velocity, particles as
  fading dots by life, pendulum/wave as lines). State stays a plain
  JS array of numbers, so drawing needs no conversion layer.
- Parameters are ordinary words at the top of each script
  (`: cohesion-weight ( -- x ) 0.6 ;`), so editing a number and
  pressing Run is the whole interaction; sliders can later rewrite
  those literals in the editor text and re-run automatically.

## Errors

`run()` throws with messages such as `no word named: <word>`,
`data stack underflow`, or a parse error. The Space catches the
throw, shows the message under the editor, and keeps the previous
animation running. That makes unsupported constructs (tuples,
hashtables, generics — see `js/README.md`) fail visibly with the
offending word named, instead of silently doing nothing.

## Limits

- Subset only: the full `nature.*` vocabularies (tuples, accessors)
  do not run. Each chapter needs a `scripts/` re-expression with
  plain arrays; flocking/particles/oscillation are done.
- Performance: the interpreter is a tree-walking stack machine.
  Flocking is 48 boids × 48 neighbor checks per frame, measured
  ≈8 ms/step in Node (600 steps ≈ 4.9 s) — inside a 60 fps frame
  budget, but without much headroom on slower devices;
  cellular automata / neuroevolution populations will need care
  (fewer steps per frame, or precompute generations on Run).
- Numeric agreement with real Factor 0.102 is verified in
  `js/test.js`: same seed, 60 steps, sums agree to ~1e-11
  (tolerance asserted: 1e-6 flocking/particles, 1e-9 oscillation).
  The scripts carry their own LCG whose arithmetic stays below
  2^53, so both runtimes produce the identical random sequence.
- Integer-valued float literals behave as integers (see README);
  scripts guard drawing-facing divisions with `>float`.

## Path to other chapters

Write one script per chapter against the same contract
(initial word + step word + plain-array state), adding primitives
to `factor.js` only when a script needs them and real Factor has
the word with the same stack effect. Suggested order: cellular
(ch.7, grid as array of rows), fractal (ch.8, static segment sets,
no step), verlet (ch.6, points + constraint pairs), evolution
(ch.9, run generations on Run, animate the best), neural /
neuroevolution (ch.10/11, same generation pattern). Each new
script gets a cross-check case in `js/test.js` before the Space
offers it as editable.
