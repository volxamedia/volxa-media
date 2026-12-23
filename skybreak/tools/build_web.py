"""Builds the phone / console / browser version from the same source as the Blender game.

    python tools/build_web.py            sim.js and levels.json   (plain Python)
    python tools/build_web.py --assets   also the runner model and all sound (needs bpy, numpy, ffmpeg)

web/game.js, web/index.html and web/sw.js are written by hand; everything else in web/ comes from here.
"""
import ast
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, 'skybreak'), os.path.join(ROOT, 'tools')]
sys.dont_write_bytecode = True
import levels                                       # noqa: E402
import physics as P                                 # noqa: E402
from py2js import JS, RUNTIME                       # noqa: E402

WEB = os.path.join(ROOT, 'web')


def tree(name):
    with open(os.path.join(ROOT, 'skybreak', name + '.py')) as f:
        return ast.parse(f.read()).body


def pick(name, want):
    got = {}
    for n in tree(name):
        k = getattr(n, 'name', None) or (isinstance(n, ast.Assign) and getattr(n.targets[0], 'id', None))
        if k in want:
            got[k] = n
    missing = [w for w in want if w not in got]
    assert not missing, missing
    return [got[w] for w in want]


# the few methods that talk to Blender, rewritten for the browser
SHIM = r'''
const material = name => name;
const lava_material = () => 'SB_lava';
MB.prototype.mesh = function (name, mats) { return { v: this.v, f: this.f, m: this.m, mat: Array.isArray(mats) ? mats[0] : null }; };
MB.prototype.tube = function (pts, r, mat, n = 6, closed = false) {
  const N = pts.length, vs = [], fs = [];
  const norm = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  for (let k = 0; k < N; k++) {
    const a = pts[closed ? (k - 1 + N) % N : Math.max(0, k - 1)], b = pts[closed ? (k + 1) % N : Math.min(N - 1, k + 1)];
    const d = norm([b[0] - a[0], b[1] - a[1], b[2] - a[2]]);
    const s = norm(cross(d, Math.abs(d[2]) < .95 ? [0, 0, 1] : [1, 0, 0])), u = cross(s, d);
    for (let i = 0; i < n; i++) {
      const c = r * Math.cos(2 * Math.PI * i / n), e = r * Math.sin(2 * Math.PI * i / n);
      vs.push([0, 1, 2].map(j => pts[k][j] + s[j] * c + u[j] * e));
    }
  }
  for (let k = 0; k < (closed ? N : N - 1); k++) {
    const a = k * n, b = (k + 1) % N * n;
    for (let i = 0; i < n; i++) fs.push([a + i, a + (i + 1) % n, b + (i + 1) % n, b + i]);
  }
  this.add(vs, fs, S[mat]);
};
LevelView.prototype.obj = function (name, mesh) {
  const o = { name, mesh, location: [0, 0, 0], rotation_euler: [0, 0, 0], scale: 1, color: null };
  this.objects.push(o);
  return o;
};
'''


def sim():
    js = JS()
    js.sigs['material'] = ['name', 'base', 'emit', 'power', 'rough', 'metal', 'fog', 'pat', 'pal', 'alpha', 'objcolor']
    phys = [n for n in tree('physics') if isinstance(n, (ast.Assign, ast.ClassDef, ast.FunctionDef))]
    js.module(phys, {'Player': ('snapshot', 'restore')})
    js.module(pick('art', ['PALETTES', 'SHORTCUT', 'SLOTS']))
    js.put(0, 'const S = Object.fromEntries(SLOTS.map((k, i) => [k, i]));')
    js.module(pick('art', ['MB', '_platform', '_local', 'draw_static', '_struts', 'draw_mover', 'LevelView', 'Props']),
              {'MB': ('tube', 'mesh'), 'LevelView': ('__init__', 'obj', '_lights', 'update')})
    js.module(pick('character', ['JACKETS', 'TRAILS', 'SCARF', '_sym', 'run_pose', 'idle_pose', 'POSES', 'wallrun_pose', 'scale_pose', 'bars_pose', 'STYLE', 'scarf_pose']))
    js.module(pick('game', ['JACKET_NEED', 'TRAIL_NEED']))
    names = [n.name for n in phys if hasattr(n, 'name')] + \
            [t.id for n in phys if isinstance(n, ast.Assign) for t in ast.walk(n.targets[0]) if isinstance(t, ast.Name)] + \
        ['PALETTES', 'SLOTS', 'S', 'MB', 'draw_static', 'draw_mover', 'LevelView', 'Props', 'JACKETS', 'TRAILS', 'POSES', 'run_pose',
         'idle_pose', 'wallrun_pose', 'scale_pose', 'bars_pose', 'STYLE', 'scarf_pose', 'JACKET_NEED', 'TRAIL_NEED', '$mod', '$Random', '$dist']
    return RUNTIME + '\n'.join(js.out) + SHIM + '\nexport { %s };\n' % ', '.join(names)


# ------------------------------------------------------------------------- levels --
def q(v):
    """Round for size. Python's checks run on the rounded level too (see test_web.py)."""
    if isinstance(v, float):
        v = round(v, 5)
        return int(v) if v == int(v) else v
    if isinstance(v, (tuple, list)):
        return [q(x) for x in v]
    if isinstance(v, dict):
        return {k: q(x) for k, x in v.items()}
    return v


FIELDS = ('kind', 'x', 'y', 'z', 'hx', 'hy', 'hz', 'yaw', 'sl', 'role', 'motion', 'belt', 'power', 'seg', 'collapse')


def pack(n):
    lv = levels.make(n)
    return q(dict(n=n, name=lv.name, gimmick=lv.gimmick, world=lv.world, times=lv.times, W=lv.W, wind=lv.wind, wind_dir=lv.wind_dir,
                  chase=lv.chase, finish=lv.finish, finish_yaw=lv.finish_yaw, gem=lv.gem, path=lv.path,
                  cps=[dict(pos=c['pos'], yaw=c['yaw'], r=c['r']) for c in lv.cps], anchors=lv.anchors,
                  rails=[dict(pts=r.pts, seg=r.seg, hang=r.hang) for r in lv.rails],
                  boxes=[[getattr(b, f) for f in FIELDS] for b in lv.boxes]))


def unpack(d, lv):
    """Put the rounded geometry back into a level object, for checking."""
    for b, row in zip(lv.boxes, d['boxes']):         # in place: the bot's legs point at these objects
        b.__init__(*row)
    lv.rails = [P.Rail([tuple(p) for p in r['pts']], r['seg'], r['hang']) for r in d['rails']]
    lv.anchors, lv.path, lv.finish, lv.gem = d['anchors'], d['path'], d['finish'], d['gem']
    lv.cps = [dict(a, pos=tuple(b['pos']), yaw=b['yaw'], r=b['r']) for a, b in zip(lv.cps, d['cps'])]
    lv.wind, lv.wind_dir, lv.chase = d['wind'], d['wind_dir'], d['chase']
    return lv


# ------------------------------------------------------------------------- assets --
def runner():
    import bpy
    sys.path.insert(0, ROOT)
    from skybreak import character as C
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = C.build()
    ob = next(c for c in rig.children if c.type == 'MESH')
    names = [b[0] for b in C.BONES]
    idx = {g.index: names.index(g.name) for g in ob.vertex_groups}
    me = ob.data
    v = []
    for a in me.vertices:
        w = sorted(((g.weight, idx[g.group]) for g in a.groups), reverse=True)[:2]
        w += [(0.0, 0)] * (2 - len(w))
        k = w[0][0] + w[1][0]
        v.append([round(c, 4) for c in a.co] + [round(c, 3) for c in a.normal] + [w[0][1], w[1][1], round(w[1][0] / k, 3)])
    me.calc_loop_triangles()
    return dict(bones=[[b[0], b[1], names.index(b[3]) if b[3] else -1] for b in C.BONES], v=v,
                f=[list(t.vertices) + [t.material_index] for t in me.loop_triangles])


def sound():
    """One file with every effect, one loop per world. Loops carry a little of their own tail in
    front and head behind, so decoder padding can never be heard at the seam."""
    import numpy as np
    from skybreak import audio as A
    os.makedirs(os.path.join(WEB, 'sound'), exist_ok=True)
    pad = int(.15 * A.SR)

    def mp3(x, name, rate):
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(A.SR), '-ac', str(x.shape[1]), '-i', '-', '-map_metadata', '-1',
                        '-b:a', rate, os.path.join(WEB, 'sound', name)], input=x.astype('<f4').tobytes(), check=True)
    at, parts, table = 0, [], {}
    for k, s in A.effects().items():
        s = np.asarray(s, np.float32).reshape(-1, 1)
        if k == 'grind_loop':
            s = np.concatenate([s[-pad:], s, s[:pad]])
        table[k] = [round(at / A.SR + (.15 if k == 'grind_loop' else 0), 4), round((len(s) - (2 * pad if k == 'grind_loop' else 0)) / A.SR, 4)]
        parts += [s, np.zeros((pad, 1), np.float32)]
        at += len(s) + pad
    mp3(np.concatenate(parts), 'fx.mp3', '96k')
    lens = []
    for w in range(10):
        m = A.music(w)
        lens.append(round(len(m) / A.SR, 5))
        mp3(np.concatenate([m[-pad:], m, m[:pad]]), 'world%d.mp3' % (w + 1), '96k')
    return dict(fx=table, music=lens, pad=.15)


def write(name, text):
    with open(os.path.join(WEB, name), 'w') as f:
        f.write(text)
    print('%-12s %5d KB' % (name, len(text) // 1024))


if __name__ == '__main__':
    os.makedirs(WEB, exist_ok=True)
    write('sim.js', sim())
    data = dict(worlds=[list(w) for w in levels.WORLDS], levels=[pack(n) for n in range(1, 101)])
    write('levels.json', json.dumps(data, separators=(',', ':')))
    if '--assets' in sys.argv:
        write('runner.json', json.dumps(runner(), separators=(',', ':')))
        write('sound.json', json.dumps(sound(), separators=(',', ':')))
