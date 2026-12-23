#!/usr/bin/env python3
"""Proves the Roblox version moves like the Blender one: the bot finishes all 100 levels in Python and
every key press is replayed in the Luau build, which must hit the same checkpoints and finish.
Also respawns at every checkpoint, then plays all 100 runs again in the real client
and server scripts taken from SKYBREAK.rbxl, and tries the menus, keyboard, touch, gamepad and saving,
and the shop: every purchase, coins, boosts and trail effects.
Last, nothing in the scenery may stand in the runner's way, and nothing decorative may glow before level 71. Needs `lune`. Run after tools/build_roblox.py."""
import json
import os
import subprocess
import sys
import tempfile
from multiprocessing import Pool
import test_web as T
T.DATA = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'roblox', 'levels_hard.json')))['levels']

HERE = os.path.dirname(os.path.abspath(__file__))
if __name__ == '__main__':
    with Pool() as pool:
        runs = pool.map(T.run, range(1, 101), 4)
    lost = [r['n'] for r in runs if not r['ok']]
    with tempfile.TemporaryDirectory() as t:
        bad, jobs = [], []
        for k in range(4):
            f = os.path.join(t, 'runs%d.json' % k)
            part = [dict(r, rec=[[False if v is None else v for v in q] for q in r['rec']], keys=list(r['keys'])) for r in runs[k::4]]
            json.dump(part, open(f, 'w'))
            jobs.append(subprocess.Popen(['lune', 'run', os.path.join(HERE, 'replay.luau'), f]))
        bad += [j.wait() for j in jobs]
        jobs = [subprocess.Popen(['lune', 'run', os.path.join(HERE, 'play_roblox.luau'), os.path.join(t, 'runs%d.json' % k)]) for k in range(4)] + \
            [subprocess.Popen(['lune', 'run', os.path.join(HERE, 'menus_roblox.luau'), m]) for m in ('menus', 'input', 'save')] + \
            [subprocess.Popen(['lune', 'run', os.path.join(HERE, 'shop_roblox.luau'), m]) for m in ('buy', 'leave', 'coins', 'move', 'look', 'soon')] + \
            [subprocess.Popen(['lune', 'run', os.path.join(HERE, 'scenery_roblox.luau'), str(k)]) for k in range(1, 5)]
        bad += [j.wait() for j in jobs]
    ok = not lost and not any(bad)
    print('ROBLOX VERSION PASSES' if ok else 'ROBLOX VERSION FAILS %s' % lost)
    sys.exit(not ok)
