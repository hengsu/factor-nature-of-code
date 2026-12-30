# Design: executing edited Factor code inside the Space

Goal: in the Space「Nature of Code in Factor」, editing the Factor
code and pressing Run executes it on the spot and animates the
result — no copy-out / recompute / paste-back round trip.

## How it embeds

- The Space bundles `js/factor.js` (no dependencies; exposes
  `window.FactorJS.createInterpreter()`) and the text of
  `js/scripts/*.factor` as the initial editor contents for the
  chapters that have scripts (randomness ch.0, flocking ch.5,
  particles ch.2/4, oscillation ch.3, verlet ch.6, cellular
  ch.7, fractal ch.8, evolution ch.9, neural ch.10,
  neuroevolution ch.11) — every chapter now has one.
- Each script exposes a small contract the Space drives:
  - flocking: `initial-boids ( seed -- boids )`,
    `step-boids ( boids frame -- boids' )`, boid = `{ x y vx vy }`.
  - particles: `initial-state ( seed -- state )`,
    `step-particles ( state -- state' )`,
    state = `{ particles rng frame }`, particle = `{ x y vx vy life }`.
  - oscillation: `initial-pendulum`, `step-pendulum`,
    `pendulum-bob`, `wave-points ( frame -- points )`.
  - randomness: `initial-randomness ( seed -- state )`,
    `step-randomness ( state -- state' )`,
    state = `{ walkers rng frame }`, walker = `{ x y kind tx ty }`
    (kind 0 uniform, 1 gaussian, 2 value-noise).
  - cellular: `initial-cellular ( seed -- state )`,
    `step-cellular ( state -- state' )`,
    state = `{ history life generation }` (elementary-CA rows
    kept for drawing, Life grid 48x27, toroidal).
  - fractal: no step; `fractal-all ( -- { koch tree lsys } )`
    returns segment arrays `{ x1 y1 x2 y2 }` at the current
    parameters, regenerated on Run.
  - verlet: `initial-verlet ( seed -- state )`,
    `step-verlet ( state -- state' )`,
    state = `{ bodies frame }`, body =
    `{ particles links gravity-scale wind }`, particle =
    `{ x y prev-x prev-y pinned inv-mass }` (mutated in place),
    link = `{ a b rest stiffness }`. Cloth, bridge, and soft
    blob; no circle collision (the cluster body is not ported).
  - evolution: `initial-evolution ( seed -- state )`,
    `step-evolution ( state -- state' )` (breed + evaluate one
    generation), state = `{ population rng generation record }`,
    individual = `{ genes fitness }` (genes are steering forces
    `{ fx fy }`), record = `{ paths best average completed }`
    with one sampled path per rocket. Generation pattern, not
    per-frame: the Space animates the record's paths (arena
    640x420, obstacle and target as in `nature.evolution`),
    and calls `step-evolution` on demand (Run / next-generation
    button, or automatically when the animation ends) while
    showing generation / best / average / completed.
  - neuroevolution: `initial-neuroevolution ( seed -- state )`,
    `step-neuroevolution ( state -- state' )` (one generation),
    state = `{ population rng generation gaps record }`,
    individual = `{ genes fitness }` (genes are the flat
    4-hidden-1 MLP weights), record =
    `{ paths best average pipes }` with one height path per
    bird (-50 after death, sampled every four steps) and the
    fixed pipe gap centres in `gaps` for drawing the pipes.
    Same generation pattern as evolution.
  - neural: `initial-neural ( seed -- state )`,
    `step-neural ( state -- state' )` (one epoch),
    state = `{ points perceptron mlp epoch }`, point =
    `{ x y label }`; drawing helpers `perceptron-wrong`,
    `mlp-loss`, `mlp-accuracy`, and `mlp-grid ( state -- grid )`
    (24x24 values 0..100, call every few epochs).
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
  plain arrays; randomness/flocking/particles/oscillation/verlet/cellular/fractal/neural are done.
- Performance: the interpreter is a tree-walking stack machine.
  Flocking is 48 boids × 48 neighbor checks per frame, measured
  ≈8 ms/step in Node (600 steps ≈ 4.9 s) — inside a 60 fps frame
  budget, but without much headroom on slower devices.
  Measured for the
  newer scripts in Node: randomness ≈0.2 ms/step, cellular
  ≈8 ms/step (48x27 Life + 96-wide CA), fractal generation
  ≈6 ms for all three panels, verlet ≈5 ms/step (cloth 12x8 +
  bridge + blob, 3 constraint iterations), neural ≈1 ms/epoch
  plus ≈8 ms for the 24x24 decision grid. The generation
  chapters are computed on demand, not per frame: evolution
  (40 rockets x 160 steps) ≈63 ms/generation, neuroevolution
  (24 birds x 600 steps of brain evaluation) ≈170 ms average,
  ≈250 ms worst in the first ten generations in Node; both
  grow as individuals survive longer, so the Space should
  show a busy state or compute the next generation while the
  current one animates.
- Numeric agreement with real Factor 0.102 is verified in
  `js/test.js`: same seed, 60 steps, sums agree to ~1e-11
  (tolerance asserted: 1e-6, 1e-9 oscillation; cellular counts
  agree exactly).
  The scripts carry their own LCG whose arithmetic stays below
  2^53, so both runtimes produce the identical random sequence.
- Integer-valued float literals behave as integers (see README);
  scripts guard drawing-facing divisions with `>float`.

## Path to other chapters

Write one script per chapter against the same contract
(initial word + step word + plain-array state), adding primitives
to `factor.js` only when a script needs them and real Factor has
the word with the same stack effect (`sort-by` was added for
fitness ordering in ch.9/11). All chapters are done; the two
generation chapters (evolution ch.9, neuroevolution ch.11) use
the generation pattern above instead of a per-frame step. Not
ported: the ch.9 string-evolution demo and the ch.11 steering
demo. Each new script gets a cross-check case in `js/test.js`
before the Space offers it as editable.
