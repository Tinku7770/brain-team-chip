// Brain team: N small neurons vote; on a mistake, the least-sure wrong voters are corrected (Madaline-style).
(function (root) {
  function create(cells, bits, init) {
    const max = 2 ** (bits - 1) - 1, min = -(2 ** (bits - 1)), clamp = v => Math.max(min, Math.min(max, v));
    const t = { cells: [],
      sums: x => t.cells.map(c => c[4] + x.reduce((s, xi, i) => s + (xi ? c[i] : 0), 0)),
      votes: x => t.sums(x).map(s => s > 0),
      guess: x => t.votes(x).filter(Boolean).length * 2 > cells,
      wrong(x) {
        const g = t.guess(x), d = g ? -1 : 1, s = t.sums(x);
        const bad = s.map((v, i) => i).filter(i => (s[i] > 0) === g).sort((a, b) => Math.abs(s[a]) - Math.abs(s[b]) || a - b);
        const need = bad.length - (cells - 1) / 2, who = bad.slice(0, need);
        for (const i of who) t.cells[i] = t.cells[i].map((w, k) => k === 4 || x[k] ? clamp(w + d) : w);
        return who; },
      reset() { t.cells = init.slice(0, cells).map(c => [...c]); } };
    t.reset(); return t;
  }
  // fixed power-on values, so every chip starts the same
  const INIT = [[1,-1,2,-2,0],[-1,2,-2,1,1],[2,1,-1,-1,-1],[-2,1,1,2,0],[1,-2,-1,1,1]];
  const api = { create, INIT };
  if (typeof module !== 'undefined') module.exports = api; else root.Team = api;
})(this);
