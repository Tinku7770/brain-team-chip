// Records what the JavaScript demo does, so the chip can be compared with it step by step.
const fs = require('fs'), path = require('path'), { create, INIT } = require('./team.js');
const X = [...Array(16)].map((_, n) => [0, 1, 2, 3].map(i => n >> i & 1));
let seed = 42; const rnd = n => (seed = (seed * 1103515245 + 12345) & 0x7fffffff, Math.floor(seed / 0x80000000 * n));
const look = (t, k) => ({ x: k, y: +t.guess(X[k]), votes: t.votes(X[k]).reduce((m, v, i) => m | (v ? 1 << i : 0), 0) });
function run(name, n, rule, limit) {
  const t = create(n, 5, INIT), steps = []; let c = 0;
  while (c < limit) {
    // rule: teach only on mistakes. null: press WRONG at random (stresses saturation).
    const pick = rule ? X.map((x, k) => k).filter(k => t.guess(X[k]) !== !!rule(X[k])) : [...X.keys()];
    if (!pick.length) break;
    const k = pick[rnd(pick.length)], before = look(t, k); t.wrong(X[k]); c++;
    steps.push({ before, after: look(t, k) });
  }
  const final = X.map((_, k) => look(t, k));
  const learned = rule ? X.every(x => t.guess(x) === !!rule(x)) : null;
  console.log(name, 'cells', n, 'corrections', c, 'learned', learned);
  return { name, n, learned, rule: rule ? X.map(x => +!!rule(x)) : null, steps, final };
}
const odd = x => (x[0] + x[1] + x[2] + x[3]) & 1, xor = x => x[0] ^ x[1];
// one cell, taught in an order found by search that clips weights at both +15 and -16
const CLIP = [12,3,15,11,14,13,15,13,9,14,7,6,15,14,15,9,7,11,14,11,15,11,15,11,15,9,15,11,14,11,15,11,15,7,15,11,14,11,15,7,3,11,6,12,15,7,13,7,15,11,15,7,9,7,15,11,15,11,15,7,9,7,3,15,3,15,12,15,4,7,13,3,0,11,4,15,7,3,7,11,7,13,7,11,4,15,7,3,13,3,7,15,4,0,15,7,3,13,3,7,15,7,0,15,7,3,13,3,7,15,4,0,15,11,15,11,15,15,7,11,7,11,3,11,7,15,0,7,11,13,0,11,3,13,3,11,7,11,3,11,7,15,7,15,8,7,11,3,13,3,11,7,15,7,15,8,7,11,3,0,13,8,8,4,4,12,7,3,12,15,3,11];
function limits() {
  const t = create(1, 5, INIT), steps = []; let top = 0, bottom = 0;
  for (const k of CLIP) {
    const old = [...t.cells[0]], before = look(t, k); t.wrong(X[k]); steps.push({ before, after: look(t, k) });
    old.forEach((w, i) => { if (i === 4 || X[k][i]) { if (w === 15 && !before.y) top++; if (w === -16 && before.y) bottom++; } });
  }
  console.log('limits: corrections', CLIP.length, 'clipped at top', top, 'at bottom', bottom);
  if (!top || !bottom) throw new Error('limits not reached');
  return { name: 'limits', n: 1, learned: null, rule: null, steps, final: X.map((_, q) => look(t, q)) };
}
const out = [run('xor', 5, xor, 200), run('xor', 3, xor, 200), run('xor', 1, xor, 30), (seed = 1050, run('odd', 5, odd, 600)), run('random', 5, null, 60), run('random', 3, null, 40), limits()];
fs.writeFileSync(path.join(__dirname, 'vectors.json'), JSON.stringify(out));
