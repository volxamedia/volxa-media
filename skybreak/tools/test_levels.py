#!/usr/bin/env python3
"""Proves the shipped levels. No Blender needed: python3 tools/test_levels.py

For all 100 levels: it loads; every jump is inside the real movement limits for the moves
unlocked at that level; the bot finishes the safe route and every shortcut through the real
physics; every checkpoint respawns you standing, facing the right way, and able to go on;
the collectible can be reached and returned from. Then checks across the whole table.
"""
import math, os, sys, time
from multiprocessing import Pool
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', 'skybreak'), HERE]
import levels, builder, bot, calc, physics as P      # noqa: E402
from bake import gem_ok                              # noqa: E402


def test(n):
    bad, info = [], {}
    try:
        lv = levels.make(n)
        info['jumps'] = len(lv.jumps)
        info['tight'] = (lv.W, lv.PAD, -lv.k, lv.per)
        worst = 0
        for j in lv.jumps:
            ok, used, why = calc.check(j, n)
            worst = max(worst, used)
            if not ok:
                bad.append('jump %s: %s' % (j, why))
        info['worst'] = worst
        k = len(builder.overlaps(lv))
        if k:
            bad.append('%d overlapping parts' % k)
        # the safe route touches every checkpoint and finishes
        r = bot.solve(lv, bot.route(lv))
        info['time'] = r['time']
        if not r['ok'] or not r['pl'].finished:
            bad.append('safe route stops at %s' % (lv.tokens + ['finish'])[r['seg'] % 1000])
        elif r['pl'].cp != len(lv.cps) - 1:
            bad.append('missed checkpoint')
        else:
            marks = [0.0] + [t for l, t in zip(r['legs'], r['times']) if 'cp' in l[3]] + [r['time']]
            info['gap'] = max(b - a for a, b in zip(marks, marks[1:]))
        if not lv.cuts:
            bad.append('no shortcut')
        for c in range(len(lv.cuts)):
            q = bot.solve(lv, bot.route(lv, (c,)))
            if not q['ok']:
                bad.append('shortcut fails')
            elif q['time'] > r['time'] - 0.5:
                bad.append('shortcut saves nothing')
        # respawn at each checkpoint and play on to the next
        legs = lv.legs
        starts = [0] + [i + 1 for i, l in enumerate(legs) if 'cp' in l[3]]
        if len(starts) != len(lv.cps):
            bad.append('checkpoint count')
        info['cps'] = len(lv.cps)
        for k, a in enumerate(starts):
            w = P.World(lv)
            pl = P.Player(w)
            pl.cp = k
            pl.die()
            steps = 0
            while pl.dead > 0:
                pl.step(P.Inp())
                steps += 1
            if steps * P.DT > 0.5:
                bad.append('slow respawn')
            for _ in range(60):
                pl.step(P.Inp())
            if pl.state != 'ground' or pl.dead > 0 or pl.deaths > 1:
                bad.append('checkpoint %d: not standing' % k)
            goal = next((bot.pt(l[2][0], w) for l in legs[a:] if l[1] in ('run', 'jump', 'wall', 'slide')), None)
            ahead = w.path_at(pl.prog_s + 6)[0]
            face = (ahead[0] - pl.x) * math.cos(pl.yaw) + (ahead[1] - pl.y) * math.sin(pl.yaw)
            if face <= 0:
                bad.append('checkpoint %d faces backwards' % k)
            b = starts[k + 1] if k + 1 < len(starts) else len(legs)
            q = bot.solve(lv, legs[a:b], start_cp=k)
            if not q['ok'] or (k + 1 < len(starts) and q['pl'].cp != k + 1):
                bad.append('checkpoint %d: cannot continue (%s)' % (k, q.get('kind')))
        if not gem_ok(lv):
            bad.append('collectible')
        t = lv.times
        if not t[0] < t[1] < t[2] < t[3] or r['time'] > t[1] or not (t[0] < 400):
            bad.append('medal times %s' % (t,))
        # idle finish: nothing on the start pad kills you
    except Exception:
        import traceback
        bad.append(traceback.format_exc()[-400:])
    return n, bad, info


if __name__ == '__main__':
    t0 = time.time()
    with Pool(os.cpu_count()) as pool:
        res = pool.map(test, range(1, 101), chunksize=1)
    fails = [(n, b) for n, b, i in res if b]
    I = [i for n, b, i in res]
    T = levels.LEVELS

    def expect(ok, what):
        print(('PASS  ' if ok else 'FAIL  ') + what)
        if not ok:
            fails.append((0, [what]))
    for n, b in fails:
        print('FAIL  L%d %s' % (n, '; '.join(b)))
    expect(len(T) == 100 and len({l[0] for l in T}) == 100 and len({l[1] for l in T}) == 100 and
           len({l[2] for l in T}) == 100, '100 levels with unique names, gimmicks and layouts')
    shapes = [tuple(t.split(':')[0] for t in l[2].split()) for l in T]
    expect(len(set(shapes)) == 100, 'no two levels share a segment sequence, even ignoring sizes')
    expect(all(all(x > y for x, y in zip(a['tight'], b['tight'])) for a, b in zip(I, I[1:])),
           'every level is tighter than the last: platforms, stones, gaps, hazard speed')
    expect(all('chase' in T[k][3] for k in range(9, 100, 10)), 'every 10th level is a chase or escape')
    expect(max(i.get('gap', 99) for i in I) < 17.5, 'longest checkpoint gap %.1f s of flawless bot play, average %.1f'
           % (max(i.get('gap', 99) for i in I), sum(i['time'] for i in I) / sum(i['cps'] for i in I)))
    expect(levels.make(100).times[1] == 180.0, 'level 100 target is three minutes')
    print('%d jumps checked, hardest uses %.0f%% of the limit; %d checkpoints; %.0f min of levels; %.0f s'
          % (sum(i['jumps'] for i in I), 100 * max(i['worst'] for i in I), sum(i['cps'] for i in I),
             sum(i['time'] for i in I) / 60, time.time() - t0))
    print('ALL LEVELS PASS' if not fails else '%d PROBLEMS' % len(fails))
    sys.exit(bool(fails))
