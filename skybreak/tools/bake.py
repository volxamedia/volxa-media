#!/usr/bin/env python3
"""Fix, measure and freeze the level table -> skybreak/baked.py

For every level: untangle overlaps, shrink any jump the calculator or the bot cannot make,
place checkpoints by measured time, tune chase speeds, prove the collectible reachable and
set medal times from real runs. Usage: python3 tools/bake.py [level ...]
"""
import itertools, math, os, pprint, sys, time
from multiprocessing import Pool
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'skybreak'))
import levels, builder, bot, calc, physics as P      # noqa: E402


def compile_(n, st, chase=None):
    b = dict(layout=' '.join(st['toks']), fixes=st['fixes'], cps=st['cps'], gem=st.get('gem', 0))
    if chase:
        b['chase_v'] = chase
    return levels.make(n, {n: b})


def turn_groups(toks):
    groups, inside = [], None
    for i, t in enumerate(toks):
        if t[0] == '<':
            inside = []
        elif t == '>':
            groups.append(inside)
            inside = None
        elif t[:2] in ('L:', 'R:'):
            if inside is not None:
                inside.append(i)
            else:
                groups.append([i])
    return groups


def flipped(toks, groups, mask):
    out = list(toks)
    for g, m in zip(groups, mask):
        if m:
            for i in g:
                out[i] = {'L': 'R', 'R': 'L'}[out[i][0]] + out[i][1:]
    return out


def untangle(n, st, log):
    """Mirror corners, then lengthen the course, until no two parts collide."""
    for grow in range(7):
        gs = turn_groups(st['toks'])
        best = None
        for mask in sorted(itertools.product((0, 1), repeat=len(gs)), key=sum):
            t = flipped(st['toks'], gs, mask)
            lv = compile_(n, dict(st, toks=t))
            k = len(builder.overlaps(lv))
            if best is None or k < best[0]:
                best = (k, t, mask, lv)
            if k == 0:
                break
        if best[0] == 0:
            if any(best[2]):
                log.append('mirrored %d corner(s)' % sum(best[2]))
            st['toks'] = best[1]
            return True
        st['toks'] = best[1]
        # stretch the course where that helps most
        a, b = builder.overlaps(best[3])[0]
        s = max(a.seg % 1000, b.seg % 1000)
        T = st['toks']
        turns = [i for i, t in enumerate(T) if t[:2] in ('L:', 'R:')]
        cand = {i for i in turns if i <= s} | {i + 1 for i in turns if i <= s} | {s}
        for c in best[3].cuts:
            cand |= {c['endseg']} | {i for i in turns if c['seg'] + 1 < i < c['endseg']}
        cand -= {c['seg'] + 1 for c in best[3].cuts}
        scored = []
        for i in cand:
            t = dict(st, toks=T[:i] + ['run:9'] + T[i:], cps=[k + (k >= i) for k in st['cps']],
                     fixes={k + (k % 1000 >= i): v for k, v in st['fixes'].items()})
            scored.append((len(builder.overlaps(compile_(n, t))), i, t))
        _, i, t = min(scored, key=lambda q: q[:2])
        st.update(t)
        log.append('added a straight before %s' % st['toks'][i + 1])
    return False


def fix_jumps(n, st, log):
    for _ in range(40):
        lv = compile_(n, st)
        bad = [(j, calc.check(j, n)) for j in lv.jumps]
        bad = [(j, c) for j, c in bad if not c[0]]
        if not bad:
            return lv
        for s in {j['seg'] for j, c in bad}:
            if s < 0:
                raise RuntimeError('unfixable %s' % bad[0][0])
            st['fixes'][s] = round(st['fixes'].get(s, 1.0) * 0.95, 3)
            log.append('calculator shrank %s' % (lv.tokens[s % 1000]))
    raise RuntimeError('jumps cannot be fixed: %s' % bad[:2])


def beat(n, st, risky, log, chase=None):
    """Bot run; shrink whatever it cannot do and try again."""
    for k in range(14):
        lv = compile_(n, st, chase)
        r = bot.solve(lv, bot.route(lv, risky))
        if r['ok']:
            return lv, r
        if chase:
            return lv, r
        s = r['seg']
        st['fixes'][s] = round(st['fixes'].get(s, 1.0) * 0.93, 3)
        log.append('bot failed %s, shrank it' % (lv.tokens + ['finish'])[s % 1000])
    raise RuntimeError('bot cannot pass %s' % (lv.tokens + ['finish'])[s % 1000])


def gem_ok(lv):
    """Step off the course onto the hidden ledge, take the gem, and jump back."""
    if not lv.gem_leg:
        return False
    p, edge, led = lv.gem_leg
    w = P.World(lv)
    for hold in (0, 1):
        pl = P.Player(w)
        pl.x, pl.y, pl.z = p[0], p[1], p[2] + P.HALF + .02
        for _ in range(10):
            pl.step(P.Inp())
        e, l, q = edge + (None,), led + (None,), p + (None,)
        for a, b in ((e, l), (l, q)):
            legs = (0, 'jump', (a, b), dict(moves='double', tol=(2.6, 2.6)))
            snap = pl.snapshot()
            for v in ({}, dict(delay=.3), dict(delay=.4, dj=-5.0)):
                pl.restore(snap)
                if bot.attempt(pl, legs, v):
                    break
            else:
                break
            if b is l:
                for _ in range(20):
                    pl.step(P.Inp())
        else:
            if pl.gem:
                return True
    return False


def bake(n):
    t0 = time.time()
    log = []
    try:
        st = dict(toks=levels.LEVELS[n - 1][2].split(), fixes={}, cps=[])
        opts = levels.LEVELS[n - 1][3]
        for round_ in range(8):
            if not untangle(n, st, log):
                bad = builder.overlaps(compile_(n, st))
                T = st['toks'] + ['finish', 'start']
                raise RuntimeError('overlap %s' % {(T[a.seg % 1000 if a.seg >= 0 else -1], a.role,
                                                    T[b.seg % 1000 if b.seg >= 0 else -1], b.role) for a, b in bad})
            fix_jumps(n, st, log)
            lv, safe = beat(n, st, (), log)
            slow = None                         # every shortcut must actually pay off
            for c in range(len(lv.cuts)):
                lv, r = beat(n, st, (c,), log)
                if safe['time'] - r['time'] < 1.2:
                    slow = lv.cuts[c]
            if slow:
                i = [k for k in range(slow['seg'], slow['endseg']) if st['toks'][k][:2] in ('L:', 'R:')]
                for k in (slow['endseg'], i[-1]):
                    st['toks'].insert(k, 'run:9')
                    st['fixes'] = {s + 1 if s % 1000 >= k else s: v for s, v in st['fixes'].items()}
                log.append('lengthened the detour so the shortcut pays')
                st['cps'] = []
                continue
            if st['cps']:
                break
            # checkpoints: measured, not guessed. 11-13 s of bot time is 15-25 s of play
            lv, safe = beat(n, st, (), log)
            want = 12.5 - 3.0 * (n - 1) / 99
            ends = {}
            for leg, t in zip(safe['legs'], safe['times']):
                ends[leg[0]] = t
            last, cps, cut = 0.0, [], False
            total = safe['time']
            segs = [i for i in range(len(st['toks'])) if i in ends]
            for i in segs:
                tk = st['toks'][i]
                if tk[0] == '<':
                    cut = True
                nxt = [k for k in segs if k > i and st['toks'][k][:2] not in ('L:', 'R:')]
                if tk == '>':
                    cut = False
                if tk[0] == '<' or tk[:2] in ('L:', 'R:') or not nxt:
                    continue
                if cut:         # inside a detour only when it would be too long without one
                    if ends[nxt[0]] - last > want + 1.5 and ends[i] - last > 6 and total - ends[i] > 4:
                        cps.append(i)
                        last = ends[i]
                    continue
                # look ahead: a detour has no checkpoint inside, so save before it
                end = nxt[0]
                if st['toks'][end][0] == '<':
                    end = next(k for k in range(end, len(st['toks'])) if st['toks'][k] == '>')
                if ends.get(end, total) - last > want and total - ends[i] > 4 and ends[i] - last > 3.5:
                    cps.append(i)
                    last = ends[i]
            st['cps'] = cps
        else:
            raise RuntimeError('did not settle')
        n_cp = len(lv.cps)
        lv, risky = beat(n, st, 'all', log)
        lv, safe = beat(n, st, (), log)
        lv = fix_jumps(n, st, log)
        v = None
        if 'chase' in opts:
            kind, pace, lead = opts['chase']
            v = round(pace * lv_len(lv) / safe['time'], 2)
            for _ in range(20):
                lv, r = beat(n, st, (), log, v)
                lv2, r2 = beat(n, st, 'all', log, v)
                if r['ok'] and r2['ok']:
                    safe, risky = r, r2
                    break
                v = round(v * 0.94, 2)
                log.append('slowed the chaser')
            else:
                raise RuntimeError('chase cannot be escaped')
        for k in range(40):
            st['gem'] = k
            if gem_ok(compile_(n, st)):
                break
        else:
            raise RuntimeError('collectible unreachable')
        lv = compile_(n, st, v)
        best = min(risky['time'], safe['time'])
        times = (round(best * 1.04 + .3, 1), round(safe['time'] * 1.18 + .5, 1),
                 round(safe['time'] * 1.5 + 1, 1), round(safe['time'] * 2.1 + 2, 1))
        if n == 100:
            times = (times[0], 180.0, 210.0, 270.0)
        out = dict(layout=' '.join(st['toks']), fixes=st['fixes'], cps=tuple(st['cps']), times=times, gem=st['gem'],
                   bot=(round(safe['time'], 2), round(risky['time'], 2)))
        if v:
            out['chase_v'] = v
        return n, out, log, None, time.time() - t0
    except Exception as e:
        import traceback
        return n, None, log, repr(e) if isinstance(e, RuntimeError) else traceback.format_exc(), time.time() - t0


def lv_len(lv):
    return sum(math.dist(a, b) for a, b in zip(lv.path, lv.path[1:]))


if __name__ == '__main__':
    which = [int(a) for a in sys.argv[1:]] or range(1, 101)
    try:
        from baked import BAKED as old
    except ImportError:
        old = {}
    new = dict(old)
    failed = 0
    fixes = 0
    with Pool(os.cpu_count()) as pool:
        for n, out, log, err, dt in pool.imap(bake, which):
            if err:
                failed += 1
                print('L%-3d FAILED %s | %s' % (n, err[-400:], log[-3:]))
            else:
                new[n] = out
                fixes += len(log)
                if '-v' in os.environ.get('BAKE', ''):
                    print('L%-3d %.1fs %s %s' % (n, dt, out['bot'], log))
    path = os.path.join(HERE, '..', 'skybreak', 'baked.py')
    with open(path, 'w') as f:
        f.write('"""Generated by tools/bake.py: measured checkpoints, fixes and medal times. '
                'Do not edit."""\nBAKED = {\n')
        for n in sorted(new):
            f.write('    %d: %r,\n' % (n, new[n]))
        f.write('}\n')
    print('%d levels baked, %d failed, %d automatic fixes' % (len(new), failed, fixes))
    sys.exit(bool(failed))
