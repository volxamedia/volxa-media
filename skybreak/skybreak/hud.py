"""2D drawing (gpu + blf): the in-game HUD and every menu screen."""
import math
import random
import blf
import gpu
from .fx import Batch
from . import physics as P
from . import levels as LV
from .character import JACKETS, TRAILS

CY, PK, WH, DIM = (.1, .9, 1), (1, .15, .55), (1, 1, 1), (.80, .86, .96)
MEDALS = [('DIAMOND', (.55, .95, 1)), ('GOLD', (1, .78, .15)), ('SILVER', (.78, .82, .9)), ('BRONZE', (.85, .48, .22))]
MOVES = [('jump', 'SPACE', 'JUMP', 1), ('slide', 'CTRL', 'SLIDE', 1), ('dash', 'Q', 'DASH', 31), ('grapple', 'E', 'GRAPPLE', 41),
         ('slam', 'CTRL', 'SLAM', 61), ('slow', 'F', 'SLOW', 81), ('phase', 'Q', 'PHASE', 91)]
CONTROLS = [('W A S D', 'Move'), ('MOUSE', 'Look'), ('SPACE', 'Jump, double jump, leap off walls, bars and rails'), ('SHIFT', 'Sprint'),
            ('CTRL', 'Slide, let go of bars and walls, slam in the air'), ('Q', 'Air dash, and phase through glowing walls'),
            ('E (hold)', 'Grapple a ring, let go to launch'), ('F', 'Slow time for 2 seconds'), ('1 2 3 4', 'Front flip, backflip, spin, corkscrew'),
            ('R', 'Restart at checkpoint'), ('P or TAB', 'Pause'), ('ESC', 'Quit SKYBREAK')]


def clock(t):
    return '%d:%05.2f' % (t // 60, t % 60)


def medal(times, t):
    """0 diamond .. 3 bronze, 4 none."""
    return next((i for i, v in enumerate(times) if t <= v), 4)


class UI:
    """Immediate-mode drawing. Buttons register themselves for mouse and keyboard."""

    def __init__(self):
        self.w = self.h = 100
        self.s = 1.0
        self.b = Batch()
        self.texts = []
        self.buttons = []
        self.old_buttons = []
        self.mouse = (0, 0)
        self.focus = 0
        self.keys = False
        self.t = 0.0

    def begin(self, w, h, t):
        self.w, self.h, self.t = w, h, t
        self.s = min(h / 900.0, w / 1400.0)
        self.b = Batch()
        self.texts = []
        self.buttons = []

    def rect(self, x, y, w, h, c, a=1.0, c2=None, a2=None, skew=0.0):
        k = (*c, a)
        k2 = (*(c2 or c), a if a2 is None else a2)
        self.b.quad((x, y), (x + w, y), (x + w + skew, y + h), (x + skew, y + h), k, k2, k2, k)

    def text(self, x, y, s, size, c=WH, a=1.0, align='l', shadow=True):
        self.texts.append((x, y, str(s), size * self.s, (*c, a), align, shadow))

    def width(self, s, size):
        blf.size(0, size * self.s)
        return blf.dimensions(0, s)[0]

    def disc(self, x, y, r, c, a=1.0, n=20, start=0.0, frac=1.0, inner=0.0):
        for i in range(n):
            p, q = start + math.tau * frac * i / n, start + math.tau * frac * (i + 1) / n
            A, B = (x + r * math.sin(p), y + r * math.cos(p)), (x + r * math.sin(q), y + r * math.cos(q))
            if inner:
                k = r * inner
                self.b.quad((x + k * math.sin(p), y + k * math.cos(p)), A, B, (x + k * math.sin(q), y + k * math.cos(q)), (*c, a))
            else:
                self.b.tri((x, y), A, B, (*c, a))

    def button(self, id_, x, y, w, h, label, size=22, col=CY, on=True, sub=None, align='c', fill=None):
        i = len(self.buttons)
        self.buttons.append((id_, x, y, w, h, on))
        hot = on and (self.keys and self.focus == i or not self.keys and x <= self.mouse[0] <= x + w and y <= self.mouse[1] <= y + h)
        if hot:
            self.focus = i
        k = 8 * self.s
        base = fill or (.05, .06, .12)
        self.rect(x, y, w, h, tuple(c * .55 + .05 for c in col) if hot else base, .92 if hot else .74, skew=k)
        self.rect(x, y, (5 if not hot else 9) * self.s, h, col, 1.0 if on else .25, skew=k)
        a = 1.0 if on else .3
        ty = y + h * .5 - size * self.s * .36 + (10 * self.s if sub else 0)
        if align == 'c':
            self.text(x + w / 2 + k / 2, ty, label, size, WH, a, 'c')
        else:
            self.text(x + 26 * self.s, ty, label, size, WH, a)
        if sub:
            self.text(x + (w / 2 + k / 2 if align == 'c' else 26 * self.s), y + h * .5 - 20 * self.s, sub, size * .62, DIM, a, 'c' if align == 'c' else 'l')
        return hot

    def slider(self, id_, x, y, w, label, val, lo, hi, shown):
        """Drawn as two arrow buttons around a bar."""
        h = 44 * self.s
        self.text(x, y + 14 * self.s, label, 20)
        bx = x + 300 * self.s
        self.button((id_, -1), bx, y, 46 * self.s, h, '<', 22)
        self.rect(bx + 64 * self.s, y + 16 * self.s, 220 * self.s, 12 * self.s, (.1, .12, .2), .9)
        k = (val - lo) / (hi - lo)
        self.rect(bx + 64 * self.s, y + 16 * self.s, 220 * self.s * k, 12 * self.s, CY, 1, PK)
        self.button((id_, 1), bx + 302 * self.s, y, 46 * self.s, h, '>', 22)
        self.text(bx + 372 * self.s, y + 14 * self.s, shown, 20, DIM)

    def toggle(self, id_, x, y, label, shown):
        self.text(x, y + 14 * self.s, label, 20)
        self.button((id_, 0), x + 300 * self.s, y, 348 * self.s, 44 * self.s, shown, 18)

    def end(self):
        gpu.state.blend_set('ALPHA')
        gpu.state.depth_test_set('NONE')
        self.b.draw()
        for x, y, s, size, c, align, shadow in self.texts:
            blf.size(0, size)
            if align != 'l':
                w = blf.dimensions(0, s)[0]
                x -= w if align == 'r' else w / 2
            if shadow:
                d = max(1.0, size * .06)
                blf.color(0, 0, 0, 0, c[3] * .75)
                blf.position(0, x + d, y - d, 0)
                blf.draw(0, s)
            blf.color(0, *c)
            blf.position(0, x, y, 0)
            blf.draw(0, s)
        gpu.state.blend_set('NONE')
        self.old_buttons = self.buttons

    def hit(self, x, y):
        return next((b[0] for b in reversed(self.old_buttons) if b[5] and b[1] <= x <= b[1] + b[3] and b[2] <= y <= b[2] + b[4]), None)

    def move_focus(self, dx, dy):
        """Arrow keys: jump to the nearest enabled button in that direction."""
        bs = self.old_buttons
        if not bs:
            return
        self.keys = True
        self.focus = min(self.focus, len(bs) - 1)
        f = bs[self.focus]
        cx, cy = f[1] + f[3] / 2, f[2] + f[4] / 2
        best = None
        for i, b in enumerate(bs):
            if i == self.focus or not b[5]:
                continue
            x, y = b[1] + b[3] / 2 - cx, b[2] + b[4] / 2 - cy
            along, off = x * dx + y * dy, abs(x * dy) + abs(y * dx)
            if along > 4 and (best is None or along + off * 2 < best[0]):
                best = (along + off * 2, i)
        if best:
            self.focus = best[1]

    # ------------------------------------------------------------------ backdrop --
    def title(self, x, y, size, s='SKYBREAK'):
        j = math.sin(self.t * 1.7) * 2 * self.s
        self.text(x - 4 * self.s + j, y + 3 * self.s, s, size, PK, .75, shadow=False)
        self.text(x + 4 * self.s - j, y - 3 * self.s, s, size, CY, .75, shadow=False)
        self.text(x, y, s, size, WH)

    def shade(self, a=.6):
        self.rect(0, 0, self.w, self.h, (.01, .01, .04), a)


# ------------------------------------------------------------------------- HUD --
def draw_hud(u, g):
    s, w, h, p, lv = u.s, u.w, u.h, g.pl, g.lv
    pal = g.view.pal
    # speed lines
    k = max(0.0, min(1.0, (p.pace - 13) / 11)) if not p.dead > 0 else 0
    if p.state == 'dash':
        k = 1.0
    if p.flow_t > 0:
        k = max(k, .45)
    if k > .02:
        rnd = random.Random(int(u.t * 24))
        col = TRAILS[g.save['trail']][1] or _hue(u.t) if p.flow_t > 0 else WH
        for _ in range(int(46 * k)):
            a, r = rnd.uniform(0, math.tau), rnd.uniform(.60, .86)
            c, z = math.cos(a), math.sin(a)
            R, e = max(w, h) * .75, rnd.uniform(.0014, .0045)
            x0, y0 = w / 2 + c * R * r, h / 2 + z * R * r
            u.b.tri((x0, y0), (w / 2 + (c - z * e * 3) * R * 1.2, h / 2 + (z + c * e * 3) * R * 1.2),
                    (w / 2 + (c + z * e * 3) * R * 1.2, h / 2 + (z - c * e * 3) * R * 1.2), (*col, 0), (*col, .32 * k), (*col, .32 * k))
    # screen tints: time slow, damage, chase
    if p.slow_t > 0:
        _vignette(u, (.15, .5, 1), .42 * min(1, p.slow_t * 2))
    if g.flash > 0:
        u.rect(0, 0, w, h, g.flash_col, g.flash * .5)
    if g.lv.chase and g.chase_gap < 26:
        _vignette(u, pal['hazard'], .55 * (1 - max(0, g.chase_gap) / 26) * (.7 + .3 * math.sin(u.t * 11)))
    # time, medal pace, level name
    u.rect(0, h - 128 * s, 330 * s, 128 * s, (.01, .01, .04), .8, a2=.15)
    u.text(26 * s, h - 46 * s, clock(p.time), 34)
    m = medal(lv.times, p.time)
    if m < 4:
        u.disc(196 * s, h - 34 * s, 9 * s, MEDALS[m][1])
        u.text(214 * s, h - 41 * s, clock(lv.times[m]), 18, MEDALS[m][1])
    u.text(26 * s, h - 92 * s, '%d  %s' % (lv.n, lv.name), 17, DIM)
    u.text(26 * s, h - 118 * s, 'CHECKPOINT %d/%d' % (p.cp, len(lv.cps) - 1), 14, DIM)
    got = p.gem or lv.n in g.save['gems']
    u.disc(26 * s + 210 * s, h - 113 * s, 7 * s, (1, .85, .25) if got else (.3, .3, .35), 1, 4)
    # speed and momentum
    cx, cy = w - 120 * s, 104 * s
    u.disc(cx, cy, 74 * s, (.01, .01, .04), .55, 36)
    top = P.SPRINT + P.MOM_SPEED + P.FLOW_SPEED + 6
    f = min(1.0, p.pace / top)
    u.disc(cx, cy, 72 * s, (.2, .22, .32), .8, 36, -2.36, .75, .84)
    u.disc(cx, cy, 72 * s, PK if p.flow_t > 0 else CY, 1, 36, -2.36, .75 * f, .84)
    u.disc(cx, cy, 57 * s, (1, .8, .2), .95, 30, -2.36, .75 * p.mom, .88)
    u.text(cx, cy - 8 * s, '%.0f' % (p.pace * 3.6), 36, WH, 1, 'c')
    u.text(cx, cy - 28 * s, 'KM/H', 12, DIM, 1, 'c')
    # flow meter and combo
    bw = 360 * s
    bx, by = w / 2 - bw / 2, 34 * s
    u.rect(bx, by, bw, 9 * s, (.05, .06, .1), .7, skew=5 * s)
    if p.flow_t > 0:
        c = _hue(u.t)
        u.rect(bx, by, bw * min(1, p.flow_t / 7), 9 * s, c, 1, PK, skew=5 * s)
        u.text(w / 2, by + 20 * s, 'FLOW STATE', 24 + 2 * math.sin(u.t * 9), c, 1, 'c')
    else:
        u.rect(bx, by, bw * p.flow, 9 * s, CY, 1, PK, skew=5 * s)
    if p.combo:
        a = min(1, p.combo_t)
        u.text(w - 40 * s, h * .60, 'x%d' % p.combo, 54, (1, .85, .2), a, 'r')
        u.text(w - 40 * s, h * .60 - 26 * s, 'COMBO   %d' % p.score, 18, WH, a, 'r')
    y = h * .60 - 62 * s
    for tx, col, age in g.popups[-5:]:
        u.text(w - 40 * s, y, tx, 20, col, max(0, 1 - age / 1.6), 'r')
        y -= 27 * s
    # abilities
    x = 28 * s
    for key, label, name, at in MOVES:
        if lv.n < at or key == 'phase':
            continue
        ready, frac = True, 1.0
        if key == 'dash':
            ready = p.dashes > 0
        elif key == 'jump':
            ready = p.djump > 0
        elif key == 'slow':
            ready = p.slow_cd <= 0
            frac = 1 - max(0, p.slow_cd) / (P.SLOW_T + P.SLOW_CD)
        elif key == 'grapple':
            ready = g.target is not None or p.state == 'swing'
        ww = 84 * s
        u.rect(x, 28 * s, ww, 42 * s, (.03, .04, .09), .7, skew=6 * s)
        u.rect(x, 28 * s, ww * frac, 4 * s, CY if ready else (.35, .35, .42), 1)
        u.text(x + ww / 2, 48 * s, label, 14, WH, 1 if ready else .4, 'c')
        u.text(x + ww / 2, 35 * s, name, 10, DIM, 1 if ready else .4, 'c')
        x += ww + 12 * s
    # grapple target
    if g.target is not None and p.state != 'swing':
        q = g.project(lv.anchors[g.target])
        if q:
            r = (20 + 3 * math.sin(u.t * 8)) * s
            u.disc(q[0], q[1], r, (.2, 1, .6), .95, 24, 0, 1, .82)
            u.text(q[0], q[1] - 6 * s, 'E', 16, WH, 1, 'c')
    # hints
    a = min(1, max(0, 9.5 - p.time) * 1.2) if p.deaths == 0 else 0
    if a > 0:
        u.rect(w * .22, h * .80 - 80 * s, w * .28, 130 * s, (.01, .01, .04), 0, a2=.62 * a)
        u.rect(w * .50, h * .80 - 80 * s, w * .28, 130 * s, (.01, .01, .04), .62 * a, a2=0)
        u.text(w / 2, h * .80, lv.name.upper(), 44, WH, a, 'c')
        u.text(w / 2, h * .80 - 32 * s, lv.gimmick, 20, DIM, a, 'c')
        if (lv.n - 1) % 10 < 3:
            u.text(w / 2, h * .80 - 66 * s, LV.WORLDS[lv.world][1], 22, CY, a, 'c')
        if lv.chase and p.time < 8:
            u.text(w / 2, h * .80 - 100 * s, 'DO NOT STOP', 26, pal['hazard'], a * (.6 + .4 * math.sin(u.t * 12)), 'c')
    if g.toast_t > 0:
        u.text(w / 2, h * .70, g.toast, 28, g.toast_col, min(1, g.toast_t * 2), 'c')
    # centre dot
    u.disc(w / 2, h / 2, 2.4 * s, WH, .5, 8)


def _hue(t):
    return tuple(.55 + .45 * math.sin(t * 5 + k * 2.1) for k in range(3))


def _vignette(u, c, a):
    w, h, e = u.w, u.h, min(u.w, u.h) * .30
    k, z = (*c, a), (*c, 0.0)
    u.b.quad((0, 0), (w, 0), (w - e, e), (e, e), k, k, z, z)
    u.b.quad((0, h), (w, h), (w - e, h - e), (e, h - e), k, k, z, z)
    u.b.quad((0, 0), (0, h), (e, h - e), (e, e), k, k, z, z)
    u.b.quad((w, 0), (w, h), (w - e, h - e), (w - e, e), k, k, z, z)


# ------------------------------------------------------------------------ menus --
def draw_menu(u, g):
    s, w, h = u.s, u.w, u.h
    u.rect(0, 0, w * .62, h, (.01, .01, .04), .82, a2=0)
    x = 90 * s
    u.title(x, h - 190 * s, 104)
    u.text(x + 6 * s, h - 232 * s, 'RUN.  FLIP.  FALL UPWARDS.', 20, DIM)
    n = min(100, g.save['last'])
    items = [('continue', 'CONTINUE' if g.save['best'] else 'PLAY', 'Level %d: %s' % (n, LV.LEVELS[n - 1][0])),
             ('levels', 'LEVEL SELECT', '%d of 100 finished' % len(g.save['best'])),
             ('custom', 'RUNNER', '%d shards found' % len(g.save['gems'])),
             ('settings', 'SETTINGS', None), ('controls', 'CONTROLS', None), ('quit', 'QUIT', None)]
    y = h - 330 * s
    for id_, label, sub in items:
        u.button(id_, x, y, 420 * s, 62 * s, label, 24, PK if id_ == 'quit' else CY, True, sub, 'l')
        y -= 76 * s
    tot = [0] * 4
    for k, t in g.save['best'].items():
        m = medal(g.times(int(k)), t)
        if m < 4:
            tot[m] += 1
    for i, (nm, c) in enumerate(MEDALS):
        u.disc(x + 14 * s + i * 86 * s, 44 * s, 10 * s, c)
        u.text(x + 32 * s + i * 86 * s, 37 * s, tot[i], 20)
    u.text(w - 24 * s, 24 * s, 'Enter or click to choose, arrows to move, Esc quits', 14, DIM, 1, 'r')


def draw_levels(u, g):
    s, w, h = u.s, u.w, u.h
    u.shade(.80)
    wd = g.page
    u.title(60 * s, h - 92 * s, 46, 'LEVEL SELECT')
    u.text(w - 60 * s, h - 84 * s, 'WORLD %d' % (wd + 1), 20, DIM, 1, 'r')
    tw = (w - 120 * s) / 10
    for i in range(10):
        open_ = g.unlocked(i * 10 + 1)
        u.button(('world', i), 60 * s + i * tw, h - 160 * s, tw - 10 * s, 42 * s, str(i + 1), 18, PK if i == wd else CY, open_,
                 fill=(.2, .05, .14) if i == wd else None)
    u.text(60 * s, h - 212 * s, LV.WORLDS[wd][0].upper(), 34)
    u.text(60 * s, h - 242 * s, LV.WORLDS[wd][1], 18, CY)
    cw, ch = (w - 120 * s) / 5, 170 * s
    for i in range(10):
        n = wd * 10 + i + 1
        x, y = 60 * s + (i % 5) * cw, h - 440 * s - (i // 5) * (ch + 18 * s)
        ok = g.unlocked(n)
        t = g.save['best'].get(str(n))
        u.button(('level', n), x, y, cw - 22 * s, ch, '', 20, PK if i == 9 else CY, ok)
        a = 1 if ok else .35
        u.text(x + 26 * s, y + ch - 46 * s, n, 32, WH, a)
        nm = LV.LEVELS[n - 1][0]
        u.text(x + 26 * s, y + ch - 78 * s, nm, 17 if len(nm) < 18 else 14, WH, a)
        if t:
            m = medal(g.times(n), t)
            u.text(x + 26 * s, y + 38 * s, clock(t), 18, MEDALS[m][1] if m < 4 else DIM)
            if m < 4:
                u.disc(x + cw - 52 * s, y + ch - 34 * s, 12 * s, MEDALS[m][1])
        else:
            u.text(x + 26 * s, y + 38 * s, 'gold ' + clock(g.times(n)[1]) if ok else 'locked', 15, DIM, a)
        if n in g.save['gems']:
            u.disc(x + cw - 52 * s, y + 42 * s, 9 * s, (1, .85, .25), 1, 4)
    u.button('back', 60 * s, 34 * s, 200 * s, 50 * s, 'BACK', 20, PK)


def draw_settings(u, g):
    s, h = u.s, u.h
    u.shade(.80)
    c = g.save['settings']
    u.title(60 * s, h - 92 * s, 46, 'SETTINGS')
    x, y, d = 120 * s, h - 185 * s, 60 * s
    for k, label, lo, hi, f in (('mouse', 'Mouse sensitivity', .2, 3, '%.1fx'), ('shake', 'Camera shake', 0, 1.5, None),
                                ('tilt', 'Camera tilt', 0, 1.5, None), ('fov', 'Field of view', .8, 1.25, None),
                                ('sfx', 'Effects volume', 0, 1, None), ('music', 'Music volume', 0, 1, None)):
        v = c[k]
        u.slider(k, x, y, 0, label, v, lo, hi, f % v if f else '%d%%' % round(v * 100))
        y -= d
    u.toggle('invert', x, y, 'Invert mouse Y', 'ON' if c['invert'] else 'OFF')
    y -= d
    u.toggle('ghost', x, y, 'Ghost of best run', 'ON' if c['ghost'] else 'OFF')
    y -= d
    u.toggle('quality', x, y, 'Graphics', ('FAST', 'BALANCED', 'FULL (glow, shadows)')[c['quality']])
    y -= d
    u.toggle('all', x, y, 'Unlock every level', 'ON' if c['all'] else 'OFF')
    u.button('back', 60 * s, 34 * s, 200 * s, 50 * s, 'BACK', 20, PK)


def draw_custom(u, g):
    s, w, h = u.s, u.w, u.h
    u.rect(0, 0, w * .62, h, (.01, .01, .04), .85, a2=.1)
    gems = len(g.save['gems'])
    u.title(60 * s, h - 92 * s, 46, 'RUNNER')
    u.text(62 * s, h - 128 * s, 'Hidden shards unlock colours: %d of 100 found' % gems, 18, DIM)
    for title, table, key, y in (('JACKET', JACKETS, 'jacket', h - 200 * s), ('SCARF AND TRAIL', TRAILS, 'trail', h - 460 * s)):
        u.text(62 * s, y, title, 24)
        for i, (nm, c) in enumerate(table):
            need = g.need(key, i)
            x, yy = 60 * s + (i % 4) * 190 * s, y - 84 * s - (i // 4) * 84 * s
            ok = gems >= need
            u.button((key, i), x, yy, 174 * s, 66 * s, nm if ok else '%d shards' % need, 18, c or _hue(u.t), ok,
                     'equipped' if g.save[key] == i else None)
    u.button('back', 60 * s, 34 * s, 200 * s, 50 * s, 'BACK', 20, PK)


def draw_controls(u, g):
    s, h = u.s, u.h
    u.shade(.80)
    u.title(60 * s, h - 92 * s, 46, 'CONTROLS')
    y = h - 175 * s
    for k, v in CONTROLS:
        u.rect(110 * s, y - 9 * s, 190 * s, 36 * s, (.08, .1, .2), .9, skew=6 * s)
        u.text(208 * s, y, k, 18, CY, 1, 'c')
        u.text(335 * s, y, v, 20)
        y -= 48 * s
    u.button('back', 60 * s, 34 * s, 200 * s, 50 * s, 'BACK', 20, PK)


def draw_pause(u, g):
    s, w, h = u.s, u.w, u.h
    u.shade(.62)
    u.text(w / 2, h * .74, 'PAUSED', 60, WH, 1, 'c')
    u.text(w / 2, h * .74 - 34 * s, '%d  %s' % (g.lv.n, g.lv.name), 20, DIM, 1, 'c')
    y = h * .56
    for id_, l in (('resume', 'RESUME'), ('checkpoint', 'RESTART AT CHECKPOINT'), ('retry', 'RESTART LEVEL'),
                   ('settings', 'SETTINGS'), ('levels', 'LEVEL SELECT'), ('menu', 'MAIN MENU')):
        u.button(id_, w / 2 - 210 * s, y, 420 * s, 54 * s, l, 20, PK if id_ == 'menu' else CY)
        y -= 66 * s


def draw_results(u, g):
    s, w, h, r = u.s, u.w, u.h, g.result
    k = min(1.0, r['age'] * 2.2)
    u.rect(0, h * .14, w, h * .72, (.01, .01, .04), .80 * k)
    if r['age'] < .3:
        return
    m = r['medal']
    u.text(w / 2, h * .77, 'LEVEL COMPLETE' if g.lv.n < 100 else 'YOU BROKE THE SKY', 44, WH, k, 'c')
    u.text(w / 2, h * .77 - 32 * s, '%d  %s' % (g.lv.n, g.lv.name), 20, DIM, k, 'c')
    if m < 4:
        nm, c = MEDALS[m]
        q = 58 * s * (1 + .25 * max(0, 1.1 - r['age']))
        u.disc(w / 2 - 250 * s, h * .55, q, c, k, 6 if m == 0 else 32)
        u.disc(w / 2 - 250 * s, h * .55, q * .8, tuple(v * .6 for v in c), k, 6 if m == 0 else 32)
        u.text(w / 2 - 250 * s, h * .55 - 92 * s, nm, 22, c, k, 'c')
    x = w / 2 - 110 * s
    u.text(x, h * .56, clock(r['time']), 58, WH, k)
    if r['new']:
        u.text(x + 270 * s, h * .56 + 12 * s, 'NEW BEST' if r['old'] is None else '%+.2f' % (r['time'] - r['old']), 24, (.3, 1, .5), k)
    elif r['old']:
        u.text(x + 270 * s, h * .56 + 12 * s, 'best ' + clock(r['old']), 20, DIM, k)
    for i, (nm, c) in enumerate(MEDALS):
        u.disc(x + 10 * s + i * 140 * s, h * .56 - 40 * s, 8 * s, c, k)
        u.text(x + 26 * s + i * 140 * s, h * .56 - 47 * s, clock(g.lv.times[i]), 17, c if m <= i else DIM, k)
    u.text(x, h * .56 - 84 * s, 'Falls %d     Best combo x%d     Style %d' % (r['deaths'], r['combo'], r['score']), 18, DIM, k)
    u.text(x, h * .56 - 114 * s, 'Hidden shard found' if r['gem'] else 'Hidden shard: still out there', 18,
           (1, .85, .25) if r['gem'] else DIM, k)
    if r['unlock']:
        u.text(w / 2, h * .56 - 156 * s, r['unlock'], 22, CY, k, 'c')
    y = h * .20
    b = [('retry', 'RETRY'), ('levels', 'LEVELS'), ('menu', 'MENU')]
    if g.lv.n < 100:
        b.insert(0, ('next', 'NEXT LEVEL'))
    for i, (id_, l) in enumerate(b):
        u.button(id_, w / 2 + (i - len(b) / 2) * 236 * s, y, 220 * s, 56 * s, l, 20, PK if id_ == 'menu' else CY)


SCREENS = {'menu': draw_menu, 'levels': draw_levels, 'settings': draw_settings, 'custom': draw_custom,
           'controls': draw_controls, 'pause': draw_pause, 'results': draw_results}
