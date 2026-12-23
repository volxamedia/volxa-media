#!/usr/bin/env python3
"""Proves the Roblox version moves like the Blender one: the bot finishes all 100 levels in Python and
every key press is replayed in the Luau build, which must hit the same checkpoints and finish.
Also respawns at every checkpoint, then plays all 100 runs again in the real client
and server scripts taken from SKYBREAK.rbxl, and tries the menus, keyboard, touch, gamepad and saving,
and the shop: every purchase, coins, boosts and trail effects.
Then Parkour Tag: the rules, ten matches at once, whole matches in the real client on every device, all ten maps,
the lobby, character levels and moving old saves over.
Then the bot on all ten maps, the season (without an end, with one, and switched off), the TAG shop, resets, and every way into the levels.
Last, nothing in the scenery may stand in the runner's way, and nothing decorative may glow before level 71. Needs `lune`. Run after tools/build_roblox.py."""
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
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
        todo = [('play', os.path.join(t, 'runs%d.json' % k)) for k in range(4)] + \
            [('menus', m) for m in ('menus', 'input', 'save')] + [('shop', m) for m in ('buy', 'leave', 'coins', 'move', 'look', 'soon')] + \
            [('scenery', str(k)) for k in range(1, 5)] + [('tagmaps', str(k)) for k in range(1, 5)] + \
            [('tag', m) for m in ('rules', 'lobbies', 'levels', 'saves')] + [('tagplay', m) for m in ('match', 'lobby', 'maps', 'touch', 'pad')] + \
            [('bot', str(k)) for k in range(1, 5)] + [('more', m) for m in ('season', 'ending', 'off', 'tagshop', 'bot', 'places', 'fit')]

        def one(q):
            r = subprocess.run(['lune', 'run', os.path.join(HERE, q[0] + '_roblox.luau'), q[1]], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            out = r.stdout.strip().split('\n')
            if not out[-1]:                          # stopped without a word: that is no pass
                r.returncode = 1
            print('\n'.join(['== %s %s%s' % (q[0], os.path.basename(q[1]), ' FAILED' if r.returncode else '')] + out[-1 if not r.returncode else -14:]), flush=True)
            return r.returncode
        with ThreadPoolExecutor(os.cpu_count()) as ex:
            bad += list(ex.map(one, todo))
    ok = not lost and not any(bad)
    print('ROBLOX VERSION PASSES' if ok else 'ROBLOX VERSION FAILS %s' % lost)
    sys.exit(not ok)
