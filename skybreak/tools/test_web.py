#!/usr/bin/env python3
"""Proves the browser version moves exactly like the Blender one.

The bot finishes all 100 levels in Python, on the very geometry the browser loads. Every key press
is then replayed in the JavaScript build, which must hit the same checkpoints and finish, in the
same place at the same time. Needs Node. Run after tools/build_web.py.
"""
import json
import os
import subprocess
import sys
import tempfile
from multiprocessing import Pool
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'skybreak')]
import build_web as B                                    # noqa: E402
import bot, builder, levels, physics as P                # noqa: E402

DATA = json.load(open(os.path.join(B.WEB, 'levels.json')))['levels']
NODE = r'''
import fs from 'fs';
const S = await import(process.argv[2]);
const lv = JSON.parse(fs.readFileSync(process.argv[3])).levels, runs = JSON.parse(fs.readFileSync(process.argv[4]));
let bad = 0, worst = 0, steps = 0; const t0 = performance.now();
const make = d => ({ ...d, boxes: d.boxes.map(b => new S.Box(...b)), rails: d.rails.map(r => new S.Rail(r.pts, r.seg, r.hang)) });
for (const r of runs) {
  const L = make(lv[r.n - 1]), w = new S.World(L), p = new S.Player(w), i = new S.Inp(), K = r.keys;
  for (let k = 0; k < 12; k++) p.step(i);
  for (const row of r.rec) { K.forEach((k, j) => i[k] = row[j]); p.step(i); steps++; if (p.finished) break; }
  const d = Math.hypot(p.x - r.end[0], p.y - r.end[1], p.z - r.end[2]); worst = Math.max(worst, d);
  if (!p.finished || p.cp !== r.cp || p.deaths || d > .01 || Math.abs(p.time - r.time) > 1e-6)
    { bad++; console.log(`FAIL ${r.n} finished ${p.finished} cp ${p.cp}/${r.cp} deaths ${p.deaths} (${p.why}) off by ${d.toFixed(4)} m`); }
  // fall off at every checkpoint: back on that pad, alive, facing its way, within half a second
  for (let c = 0; c < L.cps.length; c++) {
    p.finished = false; p.cp = c; p.dead = 0; p.die('fall'); i.clear();
    let n = 0; while (p.dead > 0) { p.step(i); n++; }
    for (let k = 0; k < 40; k++) p.step(i);
    if (n > 30 || p.dead > 0 || p.state !== 'ground' || Math.abs(p.yaw - L.cps[c].yaw) > 1e-9) { bad++; console.log(`FAIL ${r.n} checkpoint ${c} ${p.state}`); }
  }
  const b = new S.MB(); for (const x of L.boxes) S.draw_static(b, x, r.style); for (const x of L.boxes) S.draw_mover(x, r.style);
  new S.Props(b, L, r.style).build(1);
  if (!b.v.length || b.v.some(q => !q.every(Number.isFinite)) || b.f.some(f => f.some(k => !(k < b.v.length)))) { bad++; console.log(`FAIL ${r.n} scenery`); }
}
console.log(`${runs.length} levels, ${steps} steps in JavaScript, largest difference ${worst.toExponential(1)} m, ${(performance.now() - t0) / 1000 | 0} s`);
process.exit(bad ? 1 : 0);
'''


def run(n):
    d = DATA[n - 1]
    lv = B.unpack(d, levels.make(n))
    rec, w = [], None
    r = bot.solve(lv, bot.route(lv), rec=rec)
    p = r['pl']
    return dict(n=n, ok=r['ok'] and p.finished, rec=rec, keys=P.Inp.__slots__, cp=p.cp, time=p.time, end=(p.x, p.y, p.z),
                style=levels.WORLDS[lv.world][2])


if __name__ == '__main__':
    with Pool() as pool:
        runs = pool.map(run, range(1, 101), 4)
    lost = [r['n'] for r in runs if not r['ok']]
    print('Python bot on the shipped web levels: %s' % ('all 100 finished' if not lost else 'FAILED %s' % lost))
    codes = []
    with tempfile.TemporaryDirectory() as t:
        open(os.path.join(t, 'r.mjs'), 'w').write(NODE)
        jobs = []
        sim = os.path.join(t, 'sim.mjs')
        open(sim, 'w').write(open(os.path.join(B.WEB, 'sim.js')).read())
        for k in range(4):
            f = os.path.join(t, 'runs%d.json' % k)
            json.dump(runs[k::4], open(f, 'w'))
            jobs.append(subprocess.Popen(['node', os.path.join(t, 'r.mjs'), sim, os.path.join(B.WEB, 'levels.json'), f]))
        codes = [j.wait() for j in jobs]
    ok = not lost and not any(codes)
    print('WEB PHYSICS MATCHES' if ok else 'WEB PHYSICS DIFFERS')
    sys.exit(not ok)
