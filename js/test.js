// Tests for the subset interpreter and the editable scripts.
// Run: node js/test.js
// Also cross-checks the scripts against real Factor 0.102
// (FACTOR_BIN env, default ~/workspace/tools/factor/factor);
// skipped with a note if the binary is absent.
'use strict';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const FactorJS = require('./factor.js');

const root = path.join(__dirname, '..');
let passed = 0;
function check(name, fn) {
  fn();
  passed++;
  console.log('ok -', name);
}
function run1(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  return i.stack[i.stack.length - 1];
}
function loadScript(name) {
  const i = FactorJS.createInterpreter();
  i.run(fs.readFileSync(path.join(__dirname, 'scripts', name), 'utf8'));
  return i;
}
const near = (a, b, tol) => Math.abs(a - b) <= tol;

// ---- interpreter basics ----
check('arithmetic and rationals', () => {
  assert.strictEqual(run1('3 4 +'), 7);
  assert.strictEqual(FactorJS.formatValue(run1('1 3 / 1 6 / +')), '1/2');
  assert.ok(near(run1('2.0 sqrt'), Math.SQRT2, 1e-15));
  assert.ok(near(run1('pi 2.0 / sin'), 1, 1e-15));
  assert.ok(near(run1('1.0 1.0 atan2'), Math.PI / 4, 1e-15));
});
check('locals, :> and lambda locals', () => {
  assert.strictEqual(run1(':: sq2 ( x -- y ) x sq :> s s s + ; 3 sq2'), 18);
  assert.strictEqual(run1('{ 1 2 3 } [| x | x 10 * ] map sum'), 60);
  assert.strictEqual(run1(':: divmod2 ( a b -- q r ) a b /i :> q a b mod :> r q r ; 17 5 divmod2 +'), 5);
});
check('sequences and combinators', () => {
  assert.strictEqual(run1('10 <iota> [ even? ] filter sum'), 20);
  assert.strictEqual(run1('{ 3 1 2 } sort first'), 1);
  assert.strictEqual(run1('{ 1 2 3 } 2 head sum'), 3);
  assert.strictEqual(run1('0 [ dup 5 = ] [ 1 + ] until'), 5);
});
check('seeded random prims are deterministic', () => {
  const a = run1('42 seed-random random-float');
  const b = run1('42 seed-random random-float');
  assert.strictEqual(a, b);
  assert.ok(a >= 0 && a < 1);
});
check('unknown word error names the word', () => {
  assert.throws(() => run1('frobnicate'), /no word named: frobnicate/);
});
check('CONSTANT: definition', () => {
  assert.strictEqual(run1('CONSTANT: answer 42 ;\nanswer'), 42);
});
check('sort-by key', () => {
  assert.deepStrictEqual(run1('{ { 1 30 } { 2 10 } { 3 20 } } [ second ] sort-by [ first ] map'),
    [2, 3, 1]);
});

// ---- scripts in the interpreter ----
function flockSum(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-boids');
  let boids = i.stack.pop();
  for (let f = 0; f < 60; f++) {
    i.stack.push(boids, f);
    i.run('step-boids');
    boids = i.stack.pop();
  }
  assert.strictEqual(boids.length, 48);
  assert.ok(boids.every((b) => b.every((v) => typeof v === 'number' && Number.isFinite(v))));
  return [boids.reduce((s, b) => s + b[0], 0), boids.reduce((s, b) => s + b[1], 0)];
}
function particleSum(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-state');
  let state = i.stack.pop();
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-particles');
    state = i.stack.pop();
  }
  const ps = state[0];
  assert.ok(ps.every((p) => p.every((v) => typeof v === 'number' && Number.isFinite(v))));
  return [ps.length, ps.reduce((s, p) => s + p[0], 0), ps.reduce((s, p) => s + p[1], 0)];
}
function oscillationValues() {
  const i = loadScript('oscillation.factor');
  i.run('initial-pendulum');
  let state = i.stack.pop();
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-pendulum');
    state = i.stack.pop();
  }
  i.run('30 wave-points');
  const wave = i.stack.pop();
  return [state[0], state[1], wave.reduce((s, p) => s + p[1], 0)];
}

const flockSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'flocking.factor'), 'utf8');
const particleSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'particles.factor'), 'utf8');
let flockJS, particleJS, oscJS;
check('flocking script: 60 steps, finite, deterministic', () => {
  flockJS = flockSum(flockSrc);
  assert.deepStrictEqual(flockSum(flockSrc), flockJS);
});
check('flocking parameter change changes result', () => {
  const edited = flockSrc.replace(': cohesion-weight ( -- x ) 0.6 ;',
    ': cohesion-weight ( -- x ) 2.4 ;');
  assert.notStrictEqual(edited, flockSrc);
  const changed = flockSum(edited);
  assert.ok(!near(changed[0], flockJS[0], 1e-6) || !near(changed[1], flockJS[1], 1e-6),
    'cohesion edit should move the flock');
});
check('particles script: 60 steps, finite, deterministic', () => {
  particleJS = particleSum(particleSrc);
  assert.deepStrictEqual(particleSum(particleSrc), particleJS);
});
check('particles parameter change changes result', () => {
  const edited = particleSrc.replace(': gravity ( -- x ) 0.045 ;',
    ': gravity ( -- x ) 0.2 ;');
  assert.notStrictEqual(edited, particleSrc);
  const changed = particleSum(edited);
  assert.ok(changed[2] > particleJS[2], 'stronger gravity pulls particles down');
});
check('oscillation script: pendulum and wave', () => {
  oscJS = oscillationValues();
  assert.ok(oscJS.every(Number.isFinite));
});

function randomnessSum(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-randomness');
  let state = i.stack.pop();
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-randomness');
    state = i.stack.pop();
  }
  const ws = state[0];
  assert.strictEqual(ws.length, 24);
  assert.ok(ws.every((w) => w.every((v) => typeof v === 'number' && Number.isFinite(v))));
  assert.deepStrictEqual([...new Set(ws.map((w) => w[2]))].sort(), [0, 1, 2]);
  return [ws.reduce((s, w) => s + w[0], 0), ws.reduce((s, w) => s + w[1], 0)];
}
function cellularValues(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-cellular');
  let state = i.stack.pop();
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-cellular');
    state = i.stack.pop();
  }
  assert.strictEqual(state[0].length, 40);
  assert.strictEqual(state[1].length, 27);
  assert.ok(state[1].every((row) => row.length === 48));
  return [state[0][state[0].length - 1].reduce((a, b) => a + b, 0),
    state[1].flat().reduce((a, b) => a + b, 0)];
}
function fractalValues(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('fractal-all');
  const panels = i.stack.pop();
  assert.ok(panels.flat(2).every((v) => typeof v === 'number' && Number.isFinite(v)));
  return panels.flatMap((segs) => [segs.length,
    segs.reduce((s, g) => s + g[0], 0), segs.reduce((s, g) => s + g[1], 0)]);
}

const randomnessSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'randomness.factor'), 'utf8');
const cellularSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'cellular.factor'), 'utf8');
const fractalSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'fractal.factor'), 'utf8');
let randomnessJS, cellularJS, fractalJS;
check('randomness script: 60 steps, finite, deterministic', () => {
  randomnessJS = randomnessSum(randomnessSrc);
  assert.deepStrictEqual(randomnessSum(randomnessSrc), randomnessJS);
});
check('randomness parameter change changes result', () => {
  const edited = randomnessSrc.replace(': step-size ( -- x ) 3.0 ;',
    ': step-size ( -- x ) 9.0 ;');
  assert.notStrictEqual(edited, randomnessSrc);
  const changed = randomnessSum(edited);
  assert.ok(!near(changed[0], randomnessJS[0], 1e-6) || !near(changed[1], randomnessJS[1], 1e-6));
});
check('cellular script: 60 steps, shapes, deterministic', () => {
  cellularJS = cellularValues(cellularSrc);
  assert.deepStrictEqual(cellularValues(cellularSrc), cellularJS);
  assert.ok(cellularJS[0] > 0 && cellularJS[1] > 0);
});
check('cellular parameter change changes result', () => {
  const edited = cellularSrc.replace(': ca-rule ( -- n ) 30 ;',
    ': ca-rule ( -- n ) 90 ;');
  assert.notStrictEqual(edited, cellularSrc);
  assert.notDeepStrictEqual(cellularValues(edited), cellularJS);
});
check('fractal script: segment counts and finite', () => {
  fractalJS = fractalValues(fractalSrc);
  assert.deepStrictEqual([fractalJS[0], fractalJS[3], fractalJS[6]], [256, 511, 625]);
});
check('fractal parameter change changes result', () => {
  const edited = fractalSrc.replace(': branch-angle ( -- x ) 0.45 ;',
    ': branch-angle ( -- x ) 0.9 ;');
  assert.notStrictEqual(edited, fractalSrc);
  const changed = fractalValues(edited);
  assert.ok(!near(changed[5], fractalJS[5], 1e-6), 'wider branches move the tree');
  const deeper = fractalSrc.replace(': koch-depth ( -- n ) 4 ;',
    ': koch-depth ( -- n ) 5 ;');
  assert.strictEqual(fractalValues(deeper)[0], 1024);
});
function verletValues(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-verlet');
  let state = i.stack.pop();
  const pinnedBefore = state[0].map((b) => b[0].filter((p) => p[4] === 1)
    .map((p) => [p[0], p[1]]));
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-verlet');
    state = i.stack.pop();
  }
  assert.deepStrictEqual(state[0].map((b) => b[0].length), [96, 17, 15]);
  assert.deepStrictEqual(state[0].map((b) => b[1].length), [172, 16, 42]);
  assert.ok(state[0].every((b) => b[0].every((p) =>
    p.every((v) => typeof v === 'number' && Number.isFinite(v)) &&
    p[0] >= 5 && p[0] <= 955 && p[1] >= 5 && p[1] <= 535)));
  assert.deepStrictEqual(state[0].map((b) => b[0].filter((p) => p[4] === 1)
    .map((p) => [p[0], p[1]])), pinnedBefore);
  return state[0].flatMap((b) => [b[0].length,
    b[0].reduce((s, p) => s + p[0], 0), b[0].reduce((s, p) => s + p[1], 0)]);
}
function neuralValues(source) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-neural');
  let state = i.stack.pop();
  const call = (word) => { i.stack.push(state); i.run(word); return i.stack.pop(); };
  const wrong0 = call('perceptron-wrong');
  const loss0 = call('mlp-loss');
  for (let f = 0; f < 60; f++) {
    i.stack.push(state);
    i.run('step-neural');
    state = i.stack.pop();
  }
  const grid = call('mlp-grid');
  assert.strictEqual(state[0].length, 120);
  assert.strictEqual(grid.length, 24);
  assert.ok(grid.every((row) => row.length === 24 &&
    row.every((v) => Number.isInteger(v) && v >= 0 && v <= 100)));
  return { wrong0, loss0, wrong: call('perceptron-wrong'),
    loss: call('mlp-loss'), accuracy: call('mlp-accuracy'),
    gridSum: grid.flat().reduce((a, b) => a + b, 0),
    hidden: state[2][0].length };
}

const verletSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'verlet.factor'), 'utf8');
const neuralSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'neural.factor'), 'utf8');
let verletJS, neuralJS;
check('verlet script: 60 steps, pinned fixed, deterministic', () => {
  verletJS = verletValues(verletSrc);
  assert.deepStrictEqual(verletValues(verletSrc), verletJS);
});
check('verlet parameter changes change result', () => {
  const gravity = verletSrc.replace(': gravity ( -- x ) 0.35 ;',
    ': gravity ( -- x ) 0.9 ;');
  assert.notStrictEqual(gravity, verletSrc);
  assert.ok(verletValues(gravity)[2] > verletJS[2],
    'stronger gravity pulls the cloth down');
  const wind = verletSrc.replace(': wind ( -- x ) 0.06 ;',
    ': wind ( -- x ) 0.3 ;');
  assert.notStrictEqual(wind, verletSrc);
  assert.ok(!near(verletValues(wind)[1], verletJS[1], 1e-6),
    'stronger wind moves the cloth sideways');
  const iterations = verletSrc.replace(': constraint-iterations ( -- n ) 3 ;',
    ': constraint-iterations ( -- n ) 10 ;');
  assert.notStrictEqual(iterations, verletSrc);
  assert.ok(!near(verletValues(iterations)[8], verletJS[8], 1e-6),
    'more relaxation stiffens the bridge');
  const smaller = verletSrc.replace(': cloth-width ( -- n ) 12 ;',
    ': cloth-width ( -- n ) 8 ;');
  assert.notStrictEqual(smaller, verletSrc);
  const i = FactorJS.createInterpreter();
  i.run(smaller);
  i.run('42 initial-verlet');
  assert.strictEqual(i.stack.pop()[0][0][0].length, 64);
});
check('neural script: 60 epochs learn, deterministic', () => {
  neuralJS = neuralValues(neuralSrc);
  assert.deepStrictEqual(neuralValues(neuralSrc), neuralJS);
  assert.ok(neuralJS.wrong0 > 0 && neuralJS.wrong === 0,
    `perceptron wrong ${neuralJS.wrong0} -> ${neuralJS.wrong}`);
  assert.ok(neuralJS.loss < neuralJS.loss0 && neuralJS.accuracy === 1,
    `mlp loss ${neuralJS.loss0} -> ${neuralJS.loss}`);
});
check('neural parameter changes change result', () => {
  const slower = neuralSrc.replace(': learning-rate ( -- x ) 0.1 ;',
    ': learning-rate ( -- x ) 0.01 ;');
  assert.notStrictEqual(slower, neuralSrc);
  assert.ok(neuralValues(slower).loss > neuralJS.loss,
    'smaller learning rate learns XOR more slowly');
  const narrower = neuralSrc.replace(': hidden-count ( -- n ) 8 ;',
    ': hidden-count ( -- n ) 3 ;');
  assert.notStrictEqual(narrower, neuralSrc);
  const changed = neuralValues(narrower);
  assert.strictEqual(changed.hidden, 3);
  assert.ok(!near(changed.loss, neuralJS.loss, 1e-9));
});
function evolutionValues(source, generations = 10) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-evolution');
  let state = i.stack.pop();
  const best0 = state[3][1];
  const bests = [best0];
  for (let g = 0; g < generations; g++) {
    i.stack.push(state);
    i.run('step-evolution');
    state = i.stack.pop();
    bests.push(state[3][1]);
  }
  assert.strictEqual(state[2], generations);
  assert.strictEqual(state[0].length, state[3][0].length);
  assert.ok(state[3][0].every((path) => path.every((p) =>
    p.every((v) => typeof v === 'number' && Number.isFinite(v)))));
  assert.ok(bests.every((b, k) => k === 0 || b >= bests[k - 1]),
    'elitism: best fitness non-decreasing');
  return { best0, best: state[3][1], average: state[3][2],
    completed: state[3][3], population: state[0].length,
    pathPoints: state[3][0][0].length,
    pathSum: state[3][0].flat(2).reduce((a, b) => a + b, 0) };
}
function neuroValues(source, generations = 10) {
  const i = FactorJS.createInterpreter();
  i.run(source);
  i.run('42 initial-neuroevolution');
  let state = i.stack.pop();
  const best0 = state[4][1];
  const bests = [best0];
  for (let g = 0; g < generations; g++) {
    i.stack.push(state);
    i.run('step-neuroevolution');
    state = i.stack.pop();
    bests.push(state[4][1]);
  }
  assert.strictEqual(state[2], generations);
  assert.strictEqual(state[0].length, state[4][0].length);
  assert.ok(state[0].every((ind) => ind[0].length === 49));
  assert.ok(state[4][0].every((path) => path.every((y) =>
    typeof y === 'number' && Number.isFinite(y) && (y === -50 || (y > 0 && y < 420)))));
  assert.ok(bests.every((b, k) => k === 0 || b >= bests[k - 1]),
    'elitism: best fitness non-decreasing');
  return { best0, best: state[4][1], average: state[4][2],
    pipes: state[4][3], population: state[0].length,
    pathPoints: state[4][0][0].length,
    pathSum: state[4][0].flat().reduce((a, b) => a + b, 0) };
}

const evolutionSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'evolution.factor'), 'utf8');
const neuroSrc = fs.readFileSync(path.join(__dirname, 'scripts', 'neuroevolution.factor'), 'utf8');
let evolutionJS, neuroJS;
check('evolution script: 10 generations improve, deterministic', () => {
  evolutionJS = evolutionValues(evolutionSrc);
  assert.deepStrictEqual(evolutionValues(evolutionSrc), evolutionJS);
  assert.strictEqual(evolutionJS.population, 40);
  assert.strictEqual(evolutionJS.pathPoints, 81);
  assert.ok(evolutionJS.best > evolutionJS.best0,
    `best fitness ${evolutionJS.best0} -> ${evolutionJS.best}`);
});
check('evolution parameter changes change result', () => {
  const mutated = evolutionSrc.replace(': mutation-rate ( -- x ) 0.01 ;',
    ': mutation-rate ( -- x ) 0.2 ;');
  assert.notStrictEqual(mutated, evolutionSrc);
  assert.ok(!near(evolutionValues(mutated).pathSum, evolutionJS.pathSum, 1e-6),
    'higher mutation rate changes the trajectories');
  const smaller = evolutionSrc.replace(': population-count ( -- n ) 40 ;',
    ': population-count ( -- n ) 12 ;');
  assert.notStrictEqual(smaller, evolutionSrc);
  assert.strictEqual(evolutionValues(smaller, 2).population, 12);
  const shorter = evolutionSrc.replace(': lifespan ( -- n ) 160 ;',
    ': lifespan ( -- n ) 80 ;');
  assert.notStrictEqual(shorter, evolutionSrc);
  assert.strictEqual(evolutionValues(shorter, 2).pathPoints, 41);
});
check('neuroevolution script: 10 generations improve, deterministic', () => {
  neuroJS = neuroValues(neuroSrc);
  assert.deepStrictEqual(neuroValues(neuroSrc), neuroJS);
  assert.strictEqual(neuroJS.population, 24);
  assert.strictEqual(neuroJS.pathPoints, 151);
  assert.ok(neuroJS.best > neuroJS.best0 && neuroJS.pipes >= 2,
    `best fitness ${neuroJS.best0} -> ${neuroJS.best}, pipes ${neuroJS.pipes}`);
});
check('neuroevolution parameter changes change result', () => {
  const mutated = neuroSrc.replace(': mutation-sigma ( -- x ) 0.2 ;',
    ': mutation-sigma ( -- x ) 1.0 ;');
  assert.notStrictEqual(mutated, neuroSrc);
  assert.ok(!near(neuroValues(mutated).pathSum, neuroJS.pathSum, 1e-6),
    'larger mutation sigma changes the trajectories');
  const noMutation = neuroSrc.replace(': mutation-rate ( -- x ) 0.04 ;',
    ': mutation-rate ( -- x ) 0.0 ;');
  assert.notStrictEqual(noMutation, neuroSrc);
  assert.ok(!near(neuroValues(noMutation).pathSum, neuroJS.pathSum, 1e-6),
    'zero mutation rate changes the trajectories');
  const smaller = neuroSrc.replace(': population-count ( -- n ) 24 ;',
    ': population-count ( -- n ) 10 ;');
  assert.notStrictEqual(smaller, neuroSrc);
  assert.strictEqual(neuroValues(smaller, 2).population, 10);
});
check('evolution/neuroevolution generation performance', () => {
  const measure = (src, init, step) => {
    const i = FactorJS.createInterpreter();
    i.run(src);
    i.run(init);
    let state = i.stack.pop();
    const times = [];
    for (let g = 0; g < 10; g++) {
      const t0 = process.hrtime.bigint();
      i.stack.push(state); i.run(step); state = i.stack.pop();
      times.push(Number(process.hrtime.bigint() - t0) / 1e6);
    }
    return { avg: times.reduce((a, b) => a + b) / times.length,
      max: Math.max(...times) };
  };
  const evo = measure(evolutionSrc, '42 initial-evolution', 'step-evolution');
  const neuro = measure(neuroSrc, '42 initial-neuroevolution', 'step-neuroevolution');
  console.log(`   ms/generation evolution avg ${evo.avg.toFixed(0)} max ${evo.max.toFixed(0)}, neuroevolution avg ${neuro.avg.toFixed(0)} max ${neuro.max.toFixed(0)}`);
  assert.ok(evo.max < 500 && neuro.max < 500,
    'one generation computes on demand, not per frame');
});
check('verlet/neural step performance under 16ms', () => {
  const measure = (src, init, step, n) => {
    const i = FactorJS.createInterpreter();
    i.run(src);
    i.run(init);
    let state = i.stack.pop();
    for (let f = 0; f < 10; f++) { // warm up
      i.stack.push(state); i.run(step); state = i.stack.pop();
    }
    const t0 = process.hrtime.bigint();
    for (let f = 0; f < n; f++) {
      i.stack.push(state); i.run(step); state = i.stack.pop();
    }
    return { ms: Number(process.hrtime.bigint() - t0) / 1e6 / n, i, state };
  };
  const verletMs = measure(verletSrc, '42 initial-verlet', 'step-verlet', 300).ms;
  const neural = measure(neuralSrc, '42 initial-neural', 'step-neural', 200);
  const t0 = process.hrtime.bigint();
  for (let k = 0; k < 20; k++) {
    neural.i.stack.push(neural.state); neural.i.run('mlp-grid'); neural.i.stack.pop();
  }
  const gridMs = Number(process.hrtime.bigint() - t0) / 1e6 / 20;
  console.log(`   ms/step verlet ${verletMs.toFixed(2)}, neural epoch ${neural.ms.toFixed(2)}, mlp grid ${gridMs.toFixed(2)}`);
  assert.ok(verletMs < 16 && neural.ms < 16 && gridMs < 16);
});
check('step performance under 16ms at default scale', () => {
  const measure = (src, init, step, n) => {
    const i = FactorJS.createInterpreter();
    i.run(src);
    i.run(init);
    let state = i.stack.pop();
    const t0 = process.hrtime.bigint();
    for (let f = 0; f < n; f++) {
      i.stack.push(state);
      i.run(step);
      state = i.stack.pop();
    }
    return Number(process.hrtime.bigint() - t0) / 1e6 / n;
  };
  const randMs = measure(randomnessSrc, '42 initial-randomness', 'step-randomness', 300);
  const cellMs = measure(cellularSrc, '42 initial-cellular', 'step-cellular', 120);
  const i = FactorJS.createInterpreter();
  i.run(fractalSrc);
  const t0 = process.hrtime.bigint();
  for (let k = 0; k < 20; k++) { i.run('fractal-all'); i.stack.pop(); }
  const fractalMs = Number(process.hrtime.bigint() - t0) / 1e6 / 20;
  console.log(`   ms/step randomness ${randMs.toFixed(2)}, cellular ${cellMs.toFixed(2)}, fractal gen ${fractalMs.toFixed(2)}`);
  assert.ok(randMs < 16 && cellMs < 16 && fractalMs < 16);
});

// ---- cross-check against real Factor ----
const factorBin = process.env.FACTOR_BIN ||
  path.join(os.homedir(), 'workspace/tools/factor/factor');
function runFactor(script, vocab, expr) {
  const input = [
    'USING: io.files prettyprint sequences kernel math ;',
    `"js/scripts/${script}" run-file`,
    `USING: ${vocab} ;`,
    '"RESULT" print',
    expr,
    '',
  ].join('\n');
  const out = execFileSync(factorBin, ['-run=listener'], {
    input, cwd: root, encoding: 'utf8', timeout: 120000,
  });
  const tail = out.slice(out.lastIndexOf('RESULT'));
  const nums = tail.match(/-?\d+\.\d+(?:[eE]-?\d+)?|-?\d+/g).map(Number);
  return nums;
}
if (fs.existsSync(factorBin)) {
  check('real Factor agrees: flocking (tol 1e-6)', () => {
    const nums = runFactor('flocking.factor', 'nature.script.flocking',
      '60 <iota> 42 initial-boids [ step-boids ] reduce ' +
      'dup [ first ] map sum . [ second ] map sum .');
    assert.strictEqual(nums.length, 2, JSON.stringify(nums));
    assert.ok(near(nums[0], flockJS[0], 1e-6), `${nums[0]} vs ${flockJS[0]}`);
    assert.ok(near(nums[1], flockJS[1], 1e-6), `${nums[1]} vs ${flockJS[1]}`);
    console.log('   flock sum JS', flockJS, 'Factor', nums);
  });
  check('real Factor agrees: particles (tol 1e-6)', () => {
    const nums = runFactor('particles.factor', 'nature.script.particles',
      '42 initial-state 60 [ step-particles ] times ' +
      'dup first length . dup first [ first ] map sum . first [ second ] map sum .');
    assert.strictEqual(nums.length, 3, JSON.stringify(nums));
    assert.strictEqual(nums[0], particleJS[0]);
    assert.ok(near(nums[1], particleJS[1], 1e-6), `${nums[1]} vs ${particleJS[1]}`);
    assert.ok(near(nums[2], particleJS[2], 1e-6), `${nums[2]} vs ${particleJS[2]}`);
    console.log('   particle JS', particleJS, 'Factor', nums);
  });
  check('real Factor agrees: oscillation (tol 1e-9)', () => {
    const nums = runFactor('oscillation.factor', 'nature.script.oscillation',
      'initial-pendulum 60 [ step-pendulum ] times first2 swap . . ' +
      '30 wave-points [ second ] map sum .');
    assert.strictEqual(nums.length, 3, JSON.stringify(nums));
    nums.forEach((n, i) => assert.ok(near(n, oscJS[i], 1e-9), `${n} vs ${oscJS[i]}`));
    console.log('   oscillation JS', oscJS, 'Factor', nums);
  });
  check('real Factor agrees: randomness (tol 1e-6)', () => {
    const nums = runFactor('randomness.factor', 'nature.script.randomness',
      '42 initial-randomness 60 [ step-randomness ] times first ' +
      'dup [ first ] map sum . [ second ] map sum .');
    assert.strictEqual(nums.length, 2, JSON.stringify(nums));
    nums.forEach((n, i) => assert.ok(near(n, randomnessJS[i], 1e-6), `${n} vs ${randomnessJS[i]}`));
    console.log('   randomness JS', randomnessJS, 'Factor', nums);
  });
  check('real Factor agrees: cellular', () => {
    const nums = runFactor('cellular.factor', 'nature.script.cellular',
      '42 initial-cellular 60 [ step-cellular ] times ' +
      'dup first last sum . second [ sum ] map sum .');
    assert.deepStrictEqual(nums, cellularJS);
    console.log('   cellular JS', cellularJS, 'Factor', nums);
  });
  check('real Factor agrees: fractal (tol 1e-6)', () => {
    const nums = runFactor('fractal.factor', 'nature.script.fractal',
      'fractal-all [ dup length . dup [ first ] map sum . [ second ] map sum . ] each');
    assert.strictEqual(nums.length, 9, JSON.stringify(nums));
    nums.forEach((n, i) => assert.ok(near(n, fractalJS[i], 1e-6), `${n} vs ${fractalJS[i]}`));
    console.log('   fractal JS', fractalJS, 'Factor', nums);
  });
  check('real Factor agrees: verlet (tol 1e-6)', () => {
    const nums = runFactor('verlet.factor', 'nature.script.verlet',
      '42 initial-verlet 60 [ step-verlet ] times first ' +
      '[ first dup length . dup [ first ] map sum . [ second ] map sum . ] each');
    assert.strictEqual(nums.length, 9, JSON.stringify(nums));
    nums.forEach((n, i) => assert.ok(near(n, verletJS[i], 1e-6), `${n} vs ${verletJS[i]}`));
    console.log('   verlet JS', verletJS, 'Factor', nums);
  });
  check('real Factor agrees: neural (tol 1e-9)', () => {
    const nums = runFactor('neural.factor', 'nature.script.neural',
      '42 initial-neural 60 [ step-neural ] times ' +
      'dup perceptron-wrong . dup mlp-loss . dup mlp-accuracy . ' +
      'mlp-grid [ sum ] map sum .');
    assert.strictEqual(nums.length, 4, JSON.stringify(nums));
    assert.strictEqual(nums[0], neuralJS.wrong);
    assert.ok(near(nums[1], neuralJS.loss, 1e-9), `${nums[1]} vs ${neuralJS.loss}`);
    assert.strictEqual(nums[2], neuralJS.accuracy);
    assert.strictEqual(nums[3], neuralJS.gridSum);
    console.log('   neural JS', neuralJS, 'Factor', nums);
  });
  check('real Factor agrees: evolution (tol 1e-6)', () => {
    const nums = runFactor('evolution.factor', 'nature.script.evolution',
      '42 initial-evolution 10 [ step-evolution ] times fourth ' +
      'dup second . dup third . fourth .');
    assert.strictEqual(nums.length, 3, JSON.stringify(nums));
    assert.ok(near(nums[0], evolutionJS.best, 1e-6), `${nums[0]} vs ${evolutionJS.best}`);
    assert.ok(near(nums[1], evolutionJS.average, 1e-6), `${nums[1]} vs ${evolutionJS.average}`);
    assert.strictEqual(nums[2], evolutionJS.completed);
    console.log('   evolution JS', evolutionJS, 'Factor', nums);
  });
  check('real Factor agrees: neuroevolution (tol 1e-6)', () => {
    const nums = runFactor('neuroevolution.factor', 'nature.script.neuroevolution',
      '42 initial-neuroevolution 10 [ step-neuroevolution ] times ' +
      '4 swap nth dup second . dup third . fourth .');
    assert.strictEqual(nums.length, 3, JSON.stringify(nums));
    assert.ok(near(nums[0], neuroJS.best, 1e-6), `${nums[0]} vs ${neuroJS.best}`);
    assert.ok(near(nums[1], neuroJS.average, 1e-6), `${nums[1]} vs ${neuroJS.average}`);
    assert.strictEqual(nums[2], neuroJS.pipes);
    console.log('   neuroevolution JS', neuroJS, 'Factor', nums);
  });
} else {
  console.log('skip - real Factor binary not found at', factorBin);
}

console.log(`\n${passed} checks passed`);
