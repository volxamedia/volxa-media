#!/usr/bin/env python3
"""Makes the Roblox levels harder than the Blender ones, and proves each can still be finished.

Platforms get narrower, machines and chasers faster, and more floors crumble once stepped on. Jump distances
are left alone, so nothing becomes impossible or unfair. The bot must finish every level; where it cannot,
that level is eased off a step and tried again. Writes roblox/levels_hard.json.
"""
import copy
import json
import math
import os
import sys
import zlib
from multiprocessing import Pool
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'skybreak')]
import build_web as B                                    # noqa: E402
import bot, levels, physics as P                         # noqa: E402

OUT = os.path.join(HERE, '..', 'roblox', 'levels_hard.json')
#        width, machine speed, chaser speed, crumbling share
STEPS = [(.66, 1.25, 1.12, 1.0), (.72, 1.18, 1.10, .8), (.78, 1.12, 1.07, .6), (.84, 1.08, 1.05, .4), (.90, 1.05, 1.03, .2), (.95, 1.03, 1.0, .0)]
NARROW = ('solid', 'pad', 'mover', 'crumble', 'blink')
PERIOD = {'sin': 4, 'orbit': 2, 'crush': 2, 'loop': 2, 'pend': 2, 'pulse': 1, 'blink': 1}


def harden(d, step):
    width, fast, chase, crumble = STEPS[step]
    d = copy.deepcopy(d)
    u = min(1, d['n'] / 60)                              # the first levels stay gentle, then it ramps up
    width, fast, chase = 1 - (1 - width) * (.35 + .65 * u), 1 + (fast - 1) * (.4 + .6 * u), chase
    for b in d['boxes']:
        role, m = b[9], b[10]
        if role in NARROW and b[5] > 1.0:
            b[5] = round(max(1.0, b[5] * width), 5)
        if m and m[0] in PERIOD:
            m[PERIOD[m[0]]] = round(m[PERIOD[m[0]]] / fast, 5)
        elif m and m[0] == 'spin':
            m[1] = round(m[1] * fast, 5)
        if role in ('solid', 'pad') and not m and b[4] <= 4.6 and d['n'] > 8:
            top = b[3] + b[6]
            busy = any(o is not b and math.hypot(o[1] - b[1], o[2] - b[2]) < b[4] + min(o[4], 3) and abs(o[3] - o[6] - top) < 1.5
                       and o[9] not in ('wall', 'train') for o in d['boxes'])
            dice = zlib.crc32(('%d %.2f %.2f' % (d['n'], b[1], b[2])).encode()) % 1000 / 1000
            if not busy and dice < crumble * (.12 + .38 * u):
                b[9], b[14] = 'crumble', True
    if d['chase']:
        d['chase']['v'] = round(d['chase']['v'] * chase, 4)
        d['chase']['lead'] = round(d['chase']['lead'] * .88, 3)
    return d


def solve(d):
    lv = B.unpack(d, levels.make(d['n']))
    rec = []
    r = bot.solve(lv, bot.route(lv), rec=rec)
    p = r['pl']
    cuts = all(bot.solve(lv, bot.route(lv, (c,)))['ok'] for c in range(len(lv.cuts)))       # every risky shortcut still works
    return cuts and r['ok'] and p.finished and p.deaths == 0, dict(
        n=d['n'], ok=r['ok'] and p.finished, rec=rec, keys=P.Inp.__slots__, cp=p.cp, time=p.time, end=(p.x, p.y, p.z), style=levels.WORLDS[lv.world][2])


def make(d):
    for step in range(len(STEPS)):
        h = harden(d, step)
        try:
            ok, r = solve(h)
        except Exception as e:                           # noqa: BLE001 - a route that no longer exists counts as lost
            ok, r = False, e
        if ok and r['time'] < d['times'][2]:             # silver or better, so every medal stays in reach
            return step, h
    return None, d


if __name__ == '__main__':
    src = json.load(open(os.path.join(B.WEB, 'levels.json')))
    with Pool() as pool:
        got = list(pool.imap(make, src['levels'], 1))
    src['levels'] = [g[1] for g in got]
    json.dump(src, open(OUT, 'w'), separators=(',', ':'))
    print('step per level:', ' '.join('-' if g[0] is None else str(g[0]) for g in got))
    n = sum(b[9] == 'crumble' for d in src['levels'] for b in d['boxes'])
    print('%d crumbling floors, %d levels unchanged' % (n, sum(g[0] is None for g in got)))
