"""Every level inside a real Blender, without a window.

    blender -b -P tools/test_blender.py -- [first last]      (or: python with the bpy module)

Builds each level through the same Game class the player uses, replays the bot's full run in it
(physics, animation, camera, effects, ghost), checks that the camera never sits inside a wall,
that only one level is in memory, that finishing saves, and that closing restores everything.
"""
import math
import os
import sys
import tempfile
import time
import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
sys.dont_write_bytecode = True
a = [int(v) for v in sys.argv[sys.argv.index('--') + 1:]] if '--' in sys.argv else []
first, last = (a + [1, 100])[:2] if a else (1, 100)

from skybreak import game, save, levels, physics as P      # noqa: E402
tmp = tempfile.mkdtemp()
save.path = lambda: os.path.join(tmp, 'save.json')


def area3d():
    for w in bpy.context.window_manager.windows:
        for ar in w.screen.areas:
            if ar.type == 'VIEW_3D':
                return w, ar
    raise SystemExit('no 3D viewport in this Blender')


class Ctx:
    pass


def within(w, b, e, pad=-.02):
    if b.kind == 'kill' or b.role == 'net' or b.sl or not w.solid_now(b):
        return False
    x, y, z, c, s = b.pose(w.ht)
    x, y, z = e[0] - x, e[1] - y, e[2] - z
    return abs(z) < b.hz + pad and abs(x * c + y * s) < b.hx + pad and abs(y * c - x * s) < b.hy + pad


def main():
    c = Ctx()
    c.window, area = area3d()
    sp = area.spaces.active
    before = (sp.shading.type, sp.lens, sp.clip_end, sp.overlay.show_overlays, bpy.context.scene.view_settings.view_transform)
    t0 = time.time()
    g = game.Game(c, area)
    g.capture = lambda on: None                  # no mouse without a window
    bad, slowest, steps, meshes, sky = [], 0, 0, set(), set()
    for n in range(first, last + 1):
        t = time.time()
        g.load(n, demo=True)
        load = time.time() - t
        if not g.demo:
            bad.append('%d: bot found no route' % n)
            continue
        g.save['settings']['all'] = True
        run, g.demo = g.demo, None               # same inputs, but as a real run that counts
        g.screen, inside = 'play', 0
        it = iter(run)
        def read():
            v = next(it, None)
            if v is None:
                g.inp.clear()
            else:
                for k, x in zip(P.Inp.__slots__, v):
                    setattr(g.inp, k, x)
        g.read_input = read
        for i in range(len(run) + 60):
            g.fixed_step()
            if g.screen != 'play':
                break
            if i % 6 == 0:
                g.present(.1, 1.0)
                e = tuple(g.eye)
                p = (g.pl.x, g.pl.y, g.pl.z)
                # (while the runner is inside a glowing wall, phasing, the camera is allowed in it too)
                inside += any(within(g.world, b, e) and not (b.kind == 'phase' and within(g.world, b, p, .7))
                              for b in g.world.near(e[0], e[1]))
        steps += i
        if g.screen != 'results':
            bad.append('%d: run did not reach the finish' % n)
        else:
            g.present(.1, 1.0)
            if str(n) not in save.load()['best']:
                bad.append('%d: finish was not saved' % n)
            if not g._ghost_load(n):
                bad.append('%d: no ghost' % n)
        if inside:
            bad.append('%d: camera inside a wall %d times' % (n, inside))
        cols = [k for k in bpy.data.collections if k.name.startswith('SKYBREAK_Level')]
        if len(cols) != 1:
            bad.append('%d: %d levels in memory' % (n, len(cols)))
        if not bpy.context.scene.world or 'SB_sun' not in bpy.data.lights:
            bad.append('%d: no sky or sun' % n)
        slowest = max(slowest, load)
    orphans = len([m for m in bpy.data.meshes if not m.users and m.name.startswith('SB_') and 'ghost' not in m.name])
    if orphans > 3:
        bad.append('%d meshes leaked' % orphans)
    g.close()
    after = (sp.shading.type, sp.lens, sp.clip_end, sp.overlay.show_overlays, bpy.context.scene.view_settings.view_transform)
    if before != after:
        bad.append('viewport not restored: %s %s' % (before, after))
    print('Blender %s levels %d-%d: %s  (%d steps, slowest load %.2fs, %.0fs)' % (
        bpy.app.version_string, first, last, 'PASS' if not bad else 'FAIL', steps, slowest, time.time() - t0))
    for b in bad[:12]:
        print('   ', b)
    return bool(bad)


if __name__ == '__main__':
    code = main()
    sys.stdout.flush()
    os._exit(code)
