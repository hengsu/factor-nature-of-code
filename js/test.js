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
} else {
  console.log('skip - real Factor binary not found at', factorBin);
}

console.log(`\n${passed} checks passed`);
