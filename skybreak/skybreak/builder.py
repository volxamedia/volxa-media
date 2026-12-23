"""Turns one row of the level table into geometry, a jump list and a tested route.

A layout is a string of segments ("run:12 gap hop:4 R:90 ..."). A turtle walks it,
placing boxes. Every segment also records *legs*: the moves a player makes to cross it.
The jump calculator checks the jumps, and the bot replays the legs in the real physics.

``<kind ... >`` wraps a detour. The safe route follows the detour; the risky shortcut
of that kind is built straight across it, from the corner before to the pad after.
"""
import math
try:
    from . import physics as P
    from .physics import Box, Rail
except ImportError:
    import physics as P
    from physics import Box, Rail

G = P.G


# ---------------------------------------------------------------- jump calculator --
def air_time(v, dz):
    """Seconds until feet come down through dz after leaving the ground at speed v."""
    q = v * v - 2 * G * dz
    return None if q < 0 else (v + math.sqrt(q)) / G


def reach(dz, moves):
    """Edge-to-edge distance the moves cover at plain sprint speed (no momentum).

    moves: 'single', 'double' or 'dash' (double jump plus one air dash).
    """
    if moves == 'single':
        t = air_time(P.JUMP_V, dz)
        return 0.0 if t is None else P.SPRINT * t
    best = 0.0
    for i in range(1, 60):
        t1 = i * 0.02
        h = P.JUMP_V * t1 - 0.5 * G * t1 * t1
        if h < min(dz, 0) - 0.5 or (P.JUMP_V - G * t1) < -13:
            break
        t2 = air_time(P.DJUMP_V, dz - h)
        if t2 is not None:
            best = max(best, P.SPRINT * (t1 + t2))
    if moves == 'dash' and best:
        best += P.DASH_V * P.DASH_T
    return best


def rise(moves):
    r = P.JUMP_V ** 2 / (2 * G)
    return r if moves == 'single' else r + P.DJUMP_V ** 2 / (2 * G)


class Level:
    """Finished geometry for one level (see World in physics.py for the live state)."""


class Builder:
    def __init__(self, n, layout, opts=None, fixes=None, cps=()):
        self.n = n
        self.d = d = (n - 1) / 99.0
        self.opts = opts or {}
        self.fixes = fixes or {}
        self.W = 7.0 - 3.6 * d                      # platform width
        self.PAD = 4.0 - 1.9 * d                    # stepping stone size
        self.k = 0.50 + 0.28 * d                    # share of the theoretical reach used
        self.per = 3.3 - 1.5 * d                    # hazard period
        self.boxes, self.rails, self.anchors = [], [], []
        self.path, self.jumps, self.legs, self.cuts = [], [], [], []
        self.cps, self.deco = [], []
        self.x = self.y = self.z = 0.0
        self.yaw = self.opts.get('yaw', 0.0)
        self.seg = -1
        self.ph = 0.0
        self.net = False
        self.last_pt = None
        self.sides = []          # places where the hidden collectible may go
        self.layout = layout
        self.tokens = layout.split()
        self._build(set(cps))

    # -------- turtle helpers --
    def at(self, f, l=0.0, u=0.0, yaw=None):
        a = self.yaw if yaw is None else yaw
        c, s = math.cos(a), math.sin(a)
        return (self.x + f * c - l * s, self.y + f * s + l * c, self.z + u)

    def go(self, f=0.0, l=0.0, u=0.0):
        self.x, self.y, self.z = self.at(f, l, u)

    def node(self, f=0.0, l=0.0, u=0.0):
        self.path.append(self.at(f, l, u))

    def box(self, kind, f, l, u, hx, hy, hz, **kw):
        """Box centred at local (forward, lateral, up)."""
        x, y, z = self.at(f, l, u)
        b = Box(kind, x, y, z, hx, hy, hz, kw.pop('yaw', self.yaw), seg=self.seg, **kw)
        self.boxes.append(b)
        return b

    def slab(self, f, L, W, u=0.0, l=0.0, kind='solid', th=1.0, **kw):
        """Platform whose top is at local height u, from f to f+L."""
        if kind == 'solid' and not kw and W >= self.W and L >= 5 and self.seg < 1000:
            self.sides.append((self.at(f + L / 2, l, u), self.yaw, W / 2))
        return self.box(kind, f + L / 2, l, u - th / 2, L / 2, W / 2, th / 2, **kw)

    def scale(self):
        return self.fixes.get(self.seg, 1.0)

    def phase(self, step=0.37):
        self.ph = (self.ph + step) % 1.0
        return self.ph

    def leg(self, kind, *a, **kw):
        self.legs.append((self.seg, kind, a, kw))

    def jump(self, moves, dist, dz, **kw):
        self.jumps.append(dict(seg=self.seg, moves=moves, dist=dist, dz=dz, cut=False, **kw))

    def gapdist(self, moves, dz, k=1.0):
        """A gap that needs `moves`, at this level's share of what they can really do."""
        ratio = min(0.86, self.k * k)
        return max(1.6, reach(dz, moves) * ratio * self.scale())

    def hop_to(self, gap, dz, L, W, moves, l0=0.0, l1=0.0, first_f=0.0, b0=None, **kw):
        """Jump from the current edge to a new platform; the turtle ends on its far edge."""
        take = self.at(-0.25, l0) + (b0,)
        b = self.slab(gap, L, W, dz, l1, **kw)
        lat = max(0.0, abs(l1 - l0) - W / 2)
        self.jump(moves, math.hypot(gap, lat), dz)
        tgt = min(L * 0.5, 2.2)
        dyn = b if b.motion else None
        if dyn:
            land = (tgt - L / 2, 0.0, 0.5, b)
        else:
            land = self.at(gap + tgt, l1, dz) + (None,)
        self.leg('jump', take, land, moves=moves, tol=(L, W))
        if self.net:
            self.box('bounce', gap / 2 - 1, (l0 + l1) / 2, min(0, dz) - 3.2, gap / 2 + 4, 6.0, 0.3,
                     power=5.4, role='net')
        self.go(gap + L, 0, dz)
        self.node()
        return b

    # -------- build --
    def _build(self, cps):
        self.seg = -1
        self.start_yaw = self.yaw
        self.slab(-4, 12, self.W + 2, role='start')
        self.cps.append(dict(pos=self.at(0), yaw=self.yaw, r=0, seg=-1))
        self.path.append(self.at(-3))
        self.go(8)
        self.node()
        self.leg('run', self.at(-1.5) + (None,))
        cut = None
        tok = 0
        for i, t in enumerate(self.tokens):
            self.seg = i
            if t.startswith('<'):
                # corner pad: the detour and the shortcut both leave from here
                kind = t[1:]
                R = max(3.2, self.W * 0.55)
                self.slab(0.05, 2 * R, 2 * R, 0.03, role='corner')
                self.go(R, 0, 0.0)
                self.node()
                self.leg('run', self.at(0) + (None,))
                cut = dict(kind=kind, a=(self.x, self.y, self.z), R=R, leg0=len(self.legs),
                           seg=i, yaw=self.yaw)
                self.corner = R
                continue
            if t == '>':
                R = max(3.2, self.W * 0.55)
                self.slab(0.05, 2 * R, 2 * R, 0.03, role='corner')
                self.go(R)
                self.node()
                self.leg('run', self.at(0) + (None,))
                cut['b'] = (self.x, self.y, self.z)
                cut['leg1'] = len(self.legs)
                cut['R2'] = R
                cut['endseg'] = i
                self._shortcut(cut)
                self.cuts.append(cut)
                self.go(R)
                cut = None
                if i in cps:
                    self.checkpoint()
                continue
            name, _, a = t.partition(':')
            args = [float(v) if v.replace('.', '', 1).replace('-', '', 1).isdigit() else v
                    for v in a.split(',') if v]
            if name in ('L', 'R'):
                self.turn(args[0] * (1 if name == 'L' else -1), cut)
                continue
            self.corner = None
            getattr(self, 's_' + name)(*args)
            if i in cps:
                self.checkpoint()
        self.seg = len(self.tokens)
        L = 11
        self.slab(0, L, self.W + 3, role='finish')
        self.finish = self.at(6.5)
        self.finish_yaw = self.yaw
        self.leg('run', self.at(6.5) + (None,), finish=True)
        self.go(L)
        self.node()
        self._gem()

    def checkpoint(self):
        L = 7.0
        self.slab(0, L, self.W + 1.5, role='cp')
        p = self.at(L / 2)
        self.cps.append(dict(pos=p, yaw=self.yaw, r=max(3.6, self.W * 0.7), seg=self.seg))
        self.leg('run', p + (None,), cp=len(self.cps) - 1)
        self.go(L)
        self.node()

    def turn(self, deg, cut):
        """Corner pad. Right after '<' the shortcut's corner pad is reused."""
        if self.corner:
            R = self.corner
            self.corner = None
            self.yaw += math.radians(deg)
            self.go(R)
            self.node()
            return
        R = max(2.6, self.W * 0.5)
        self.slab(0.05, 2 * R, 2 * R, 0.03, role='corner')
        self.go(R)
        self.node()
        self.leg('run', self.at(0) + (None,))
        self.yaw += math.radians(deg)
        self.go(R)
        self.node()

    # ---------------- world 1: running, jumping, sliding, vaulting --
    def s_run(self, L=10.0, k=1.0):
        self.slab(0, L, self.W * k)
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_net(self):
        """From here on, falls land on a trampoline (used when a move is first taught)."""
        self.net = True

    def s_nonet(self):
        self.net = False

    def s_gap(self, k=1.0, L=8.0, dz=0.0):
        self.hop_to(self.gapdist('single', dz, k), dz, L, self.W, 'single')

    def s_dbl(self, k=1.0, L=8.0, dz=0.0):
        self.hop_to(self.gapdist('double', dz, k), dz, L, self.W, 'double')

    def s_dash(self, k=1.0, L=8.0, dz=0.0):
        self.hop_to(self.gapdist('dash', dz, k), dz, L, self.W, 'dash')

    def s_hop(self, n=3, k=1.0, dz=0.0):
        for _ in range(int(n)):
            self.hop_to(self.gapdist('single', dz, k), dz, self.PAD, self.PAD, 'single', role='pad')
        self.hop_to(self.gapdist('single', 0, k), 0, 5, self.W, 'single')

    def s_dhop(self, n=3, k=1.0, dz=0.0):
        for _ in range(int(n)):
            self.hop_to(self.gapdist('double', dz, k), dz, self.PAD, self.PAD, 'double', role='pad')
        self.hop_to(self.gapdist('double', 0, k * 0.8), 0, 5, self.W, 'double')

    def s_zig(self, n=4, k=1.0, lat=3.0, dz=0.0):
        l0 = 0.0
        for i in range(int(n)):
            l1 = lat * (1 if i % 2 == 0 else -1)
            g = self.gapdist('single', dz, k) * 0.8
            self.hop_to(g, dz, self.PAD, self.PAD, 'single', l0, l1, role='pad')
            l0 = l1
        self.hop_to(self.gapdist('single', 0, k) * 0.8, 0, 5, self.W + abs(l0) , 'single', l0, 0.0)

    def s_stair(self, n=3, dz=1.6, L=4.5):
        dz = min(dz, rise('single') * 0.82)
        for _ in range(int(n)):
            self.hop_to(1.6 * self.scale(), dz, L, self.W, 'single', th=1.0 + dz)

    def s_tower(self, n=3, dz=2.9):
        """Ledges that need the double jump."""
        dz = min(dz, rise('double') * 0.80)
        for _ in range(int(n)):
            self.hop_to(2.6 * self.scale(), dz, 5.0, self.W * 0.8, 'double')

    def s_drop(self, h=4.0, L=8.0):
        self.hop_to(self.gapdist('single', -h, 0.7), -h, L, self.W, 'single')

    def s_ramp(self, L=14.0, dz=-4.0):
        self.box('solid', L / 2, 0, dz / 2 - 0.5, L / 2, self.W / 2, 0.5, sl=dz / L, role='ramp')
        self.go(L, 0, dz)
        self.node()
        self.leg('run', self.at(-0.6) + (None,))

    def s_vault(self, n=2, sp=8.0):
        L = n * sp + 4
        self.slab(0, L, self.W)
        for i in range(int(n)):
            self.box('solid', 5 + i * sp, 0, 0.5, 0.45, self.W / 2, 0.5, role='vault')
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_duck(self, n=1, sp=11.0, bar=1.6):
        L = n * sp + 4
        self.slab(0, L, self.W)
        for i in range(int(n)):
            f = 6 + i * sp
            self.box('solid', f, 0, 1.15 + 2.3, bar / 2, self.W / 2 + 0.4, 2.3, role='bar')
            self.leg('slide', self.at(f - bar / 2 - 2.6) + (None,), self.at(f + bar / 2 + 1.0) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_beam(self, L=12.0, w=1.2):
        self.slab(0, L, max(0.7, w * (1.15 - 0.4 * self.d)), role='beam')
        self.go(L)
        self.node()
        self.leg('run', self.at(-0.6) + (None,))

    def s_sj(self, k=1.0, L=8.0):
        """Slide-jump: a low bar right before a long gap."""
        self.slab(0, 9, self.W)
        self.box('solid', 5, 0, 3.45, 0.5, self.W / 2 + 0.4, 2.3, role='bar')
        self.leg('slide', self.at(2.0) + (None,), self.at(6.5) + (None,))
        self.go(9)
        self.node()
        self.s_gap(min(k, 1.5), L)

    def s_move(self, n=2, k=1.0, axis='l', amp=3.0):
        """Moving platforms: l = side to side, f = back and forth, u = up and down."""
        for i in range(int(n)):
            per = self.per * 1.5
            a = amp * self.scale()
            m = {'l': (0, a, 0), 'f': (a * .6, 0, 0), 'u': (0, 0, min(a * .5, 1.6))}[axis]
            g = self.gapdist('double', 0, k) * 0.62
            L = self.PAD + 0.6
            b = self.slab(g, L, L, 0, 0, th=0.6, role='mover',
                          motion=('sin', *m, per, self.phase()))
            pb = self._prev_dyn()
            self.jump('double', g + m[0] + max(0, m[1] - L / 2) * 0.5, m[2])
            take = (L / 2 - 0.3, 0.0, 0.3, pb) if pb else self.at(-0.25) + (None,)
            self.leg('jump', take, (0.0, 0.0, 0.3, b), moves='double', tol=(L, L), timed=True)
            self.dyn = b
            self.go(g + L)
            self.node()
        g = self.gapdist('double', 0, k) * 0.62
        self.slab(g, 6, self.W)
        self.jump('double', g + m[0], m[2])
        self.leg('jump', (L / 2 - 0.3, 0.0, 0.3, b), self.at(g + 2) + (None,), moves='double',
                 tol=(6, self.W), timed=True)
        self.dyn = None
        self.go(g + 6)
        self.node()

    dyn = None

    def _prev_dyn(self):
        b = self.dyn
        return b if b is not None and b.seg == self.seg else None

    # ---------------- climbing, monkey bars and the lines that link them --
    def _holds(self, f, h, L, u=0.0, w=None):
        """A cliff at f whose front face is covered in climbing holds; its top is walkable."""
        w = w or self.W + 1.0
        t = h + 3.0                              # the face reaches below the take-off height
        b = self.box('climb', f + L / 2, 0, u + h - t / 2, L / 2, w / 2, t / 2, role='climb')
        return b, ('C', self.at(f, 0, u) + (None,), self._fwd(), self.z + u + h)

    def _fwd(self):
        return math.cos(self.yaw), math.sin(self.yaw)

    def _hang(self, f, L, u, l=0.0, dz=0.0, bend=0.0, wave=0.0):
        """Monkey bars from f to f + L with the bars u above the take-off."""
        N = max(4, int(L / 1.0))
        pts, x, y, a = [], f, l, 0.0
        for i in range(N + 1):
            v = i / N
            pts.append(self.at(x, y, u + dz * (3 * v * v - 2 * v ** 3) + wave * math.sin(math.pi * v)))
            a = math.radians(bend) * (v + 0.5 / N)
            x += L / N * math.cos(a)
            y += L / N * math.sin(a)
        self.rails.append(Rail(pts, self.seg, True))
        return ('B', len(self.rails) - 1), pts

    def s_climb(self, h=6.0, L=7.0):
        """Run at a wall, up it, and over the top without stopping."""
        h = h * self.scale()
        self.slab(0, 5, self.W)
        b, spot = self._holds(5, h, L)
        self.jump('climb', h, h, max=40.0)
        self.leg('flow', self.at(2.0) + (None,), [spot], self.at(5 + 2.5, 0, h) + (None,), tol=(L, self.W), run=True)
        self.node(4.2)
        self.node(4.6, 0, h)
        self.go(5 + L, 0, h)
        self.node()

    def s_bars(self, L=10.0, bend=0.0, dz=0.0, n=1):
        """Cross a gap hand over hand. With n > 1 you fling from one set to the next."""
        n = int(n)
        L = L * self.scale()
        take, spots = self.at(-0.3) + (None,), []
        f, u = 1.8, 3.7
        for i in range(n):
            s, pts = self._hang(f, L, u, 0.0, dz, bend if i == n - 1 else 0.0)
            spots.append(s)
            for q in pts[1:-1:3]:
                self.path.append((q[0], q[1], q[2] - 2.1))
            self.jump('bars', 1.8 if i == 0 else self._lache(), 0, max=5.2)
            f += L + self._lache()
            u += dz
        pts = self.rails[-1].pts
        a = math.radians(bend)
        if self.net:
            self.box('bounce', L / 2, 0, -3.4, L / 2 + 5, 6, 0.3, power=5.6, role='net')
        x, y, z = pts[-1]
        self.x, self.y, self.z = x, y, z - 3.7 - dz * 0
        self.yaw += a
        self.slab(2.6, 7, self.W)
        self.leg('flow', take, spots, self.at(2.6 + 2.4) + (None,), tol=(7, self.W))
        self.go(9.6)
        self.node()

    def _lache(self):
        """Gap between two sets of bars."""
        return 2.6 + 1.6 * self.d

    def s_flow(self, line='BC', k=1.0, h=6.0, side='L'):
        """One unbroken line without touching the floor. W wall run, B monkey bars, C climb.

        Every letter hands over to the next: off the wall onto the bars, off the bars into a
        wall climb, over the top and running.
        """
        s = 1 if side == 'L' else -1
        k = k * self.scale()
        take, spots = self.at(-0.3) + (None,), []
        f, u, was = 0.0, 0.0, None
        W, B = (8.0 + 2.5 * self.d) * k, (6.0 + 3.0 * self.d) * k
        end = 0
        for i, ch in enumerate(line):
            if ch == 'W':
                f += {None: 2.5, 'W': 1.6, 'B': 2.4}[was]
                y = (2.3 if was is None else 2.0 if was == 'B' else 2.7) * s
                self.box('wall', f + W / 2, y + 0.4 * s, u + 1.8, W / 2, 0.4, 4.2, role='wall')
                spots.append(('W', self.at(f + 1.4, y, u + 1), self.at(f + W - 1.2, y, u + 1), self._n(-s)))
                self.jump('wall', W, 0, max=18.5)
                self.node(f + W / 2, 0, u + .5)
                f += W
                s = -s
            elif ch == 'B':
                f += {None: 1.8, 'W': 1.8, 'B': self._lache()}[was]
                q, pts = self._hang(f, B, u + 3.7, 0.0, 0.0, 0.0, -0.5)
                spots.append(q)
                self.jump('bars', {None: 1.8, 'W': 1.8, 'B': self._lache()}[was], 0, max=5.2)
                self.node(f + B / 2, 0, u + 1.5)
                f += B
            else:
                f += {None: 5.0, 'W': 4.2, 'B': 3.2}[was]
                if was is None:
                    self.slab(0, f, self.W)
                L = 7.0 if i == len(line) - 1 else 5.0
                b, q = self._holds(f, h, L, u)
                spots.append(q)
                self.jump('climb', h, h, max=40.0)
                self.node(f - .6, 0, u + 1)
                self.node(f - .4, 0, u + h)
                f += L
                u += h
                if i < len(line) - 1:
                    self.node(f, 0, u)
                    ch = None
            was = ch
        if line[-1] == 'C':
            land = self.at(f - 7 + 2.5, 0, u) + (None,)
        else:
            g = 2.6 if was == 'B' else 3.0
            f += g + 7
            self.slab(f - 7, 7, self.W, u)
            land = self.at(f - 4.6, 0, u) + (None,)
        self.leg('flow', take, spots, land, tol=(7, self.W), run=line[0] == 'C')
        if self.net:
            self.box('bounce', f / 2 - 3, 0, -3.4, f / 2 - 2, 6, 0.3, power=5.6, role='net')
        self.go(f, 0, u)
        self.node()

    # ---------------- world 2: wall runs and trains --
    def s_wr(self, L=12.0, side='L', role='wall', belt=0.0):
        """A gap crossed along one wall."""
        s = 1 if side == 'L' else -1
        L = L * self.scale()
        y = 2.3 * s
        h = 7.0
        self.box('wall', 2.5 + L / 2, y + 0.4 * s, 1.5, L / 2 + 0.5, 0.4, h / 2, role=role, belt=belt)
        g = L + 6.0
        self.slab(g, 7, self.W)
        self.jump('wall', L, 0, max=18.5)
        self.leg('wall', self.at(-0.3) + (None,),
                 [(self.at(3.6, y, 1), self.at(1.4 + L, y, 1), self._n(-s))],
                 self.at(g + 2.2) + (None,), tol=(7, self.W))
        if self.net:
            self.box('bounce', g / 2, 0, -3.4, g / 2 + 3, 6, 0.3, power=5.6, role='net')
        self.go(g + 7)
        self.node()

    def _n(self, l):
        return (-math.sin(self.yaw) * l, math.cos(self.yaw) * l)

    def s_wz(self, n=2, L=9.0, first='L'):
        """Alternating walls: run one, jump to the other."""
        s = 1 if first == 'L' else -1
        L = L * self.scale()
        f = 2.5
        spots = []
        for i in range(int(n)):
            y = 2.7 * s
            self.box('wall', f + L / 2, y + 0.4 * s, 1.5, L / 2, 0.4, 3.8, role='wall')
            self.jump('wall', L, 0, max=18.5)
            spots.append((self.at(f + 1.4, y, 1), self.at(f + L - 1.3, y, 1), self._n(-s)))
            f += L + 1.6
            s = -s
        g = f + 2.5
        self.slab(g, 7, self.W)
        self.leg('wall', self.at(-0.3) + (None,), spots, self.at(g + 2.2) + (None,), tol=(7, self.W))
        if self.net:
            self.box('bounce', g / 2, 0, -3.4, g / 2 + 3, 6, 0.3, power=5.6, role='net')
        self.go(g + 7)
        self.node()

    def s_train(self, L=14.0, side='L', v=6.0):
        """Wall run along the side of a moving train."""
        self.s_wr(L, side, 'train', v)

    def s_cross(self, n=1, sp=10.0):
        """Trains thunder across the platform."""
        L = n * sp + 4
        self.slab(0, L, self.W)
        for i in range(int(n)):
            f = 6 + i * sp
            self.box('kill', f, 0, 1.75, 1.3, 5.0, 1.6, role='xtrain',
                     motion=('loop', 17.0, self.per * 1.15, self.phase()))
            self.leg('run', self.at(f + 3.0) + (None,), timed=True, hold=self.at(f - 4.0) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    # ---------------- world 3: wall-jump shafts --
    def s_shaft(self, h=7.0, w=4.4):
        """Climb a chimney by jumping wall to wall, then roll out over the top."""
        h = h * self.scale()
        D = 5.0
        self.slab(0, D + 4, w + 2.4)
        f = 4 + D / 2
        self.box('wall', f, w / 2 + 0.6, h / 2 + 1.6, D / 2, 0.6, h / 2 + 1.6, role='wall')
        self.box('wall', f, -w / 2 - 0.6, h / 2 + 1.6, D / 2, 0.6, h / 2 + 1.6, role='wall')
        self.box('solid', 4 + D + 3.5, 0, h / 2, 3.5, w / 2 + 1.2, h / 2 - 0.01, role='cliff')
        self.jump('shaft', w, h, max=5.6)
        self.leg('shaft', self.at(f) + (None,), self._n(1), self.z + h,
                 self.at(4 + D + 2.0, 0, h) + (None,), tol=(7, w + 2))
        self.go(4 + D + 7, 0, h)
        self.node(-7.5, 0, -h)
        self.node(-5)
        self.node()

    # ---------------- world 4: machines --
    def s_crush(self, n=2, sp=7.0):
        L = n * sp + 4
        self.slab(0, L, self.W)
        for i in range(int(n)):
            f = 5 + i * sp
            self.box('kill', f, 0, 1.55, 1.4, self.W / 2, 1.5, role='crusher',
                     motion=('crush', 4.2, self.per, self.phase(0.21)))
            self.leg('run', self.at(f + 2.6) + (None,), timed=True, hold=self.at(f - 2.9) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_las(self, pat='LH', sp=9.0):
        """Laser gates: L jump it, H slide it, B wait for the blink."""
        L = len(pat) * sp + 4
        self.slab(0, L, self.W)
        for i, ch in enumerate(pat):
            f = 6 + i * sp
            w = self.W / 2 + 0.2
            if ch == 'L':
                self.box('kill', f, 0, 0.45, 0.1, w, 0.35, role='laser')
                self.leg('over', self.at(f - 2.6) + (None,), self.at(f + 2.2) + (None,))
            elif ch == 'H':
                self.box('kill', f, 0, 3.2, 0.1, w, 1.95, role='laser')
                self.leg('slide', self.at(f - 3.0) + (None,), self.at(f + 1.2) + (None,))
            else:
                self.box('kill', f, 0, 2.2, 0.1, w, 2.2, role='laser',
                         motion=('pulse', self.per * 0.9, self.phase(), 0.62))
                self.leg('run', self.at(f + 1.6) + (None,), timed=True, hold=self.at(f - 2.6) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_belt(self, L=12.0, v=-5.0, k=0.9):
        """Conveyor, then a jump at the end of it."""
        self.slab(0, L, self.W, belt=v, role='belt')
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.5) + (None,))
        self.s_gap(k if v >= 0 else k * 0.62, 6)

    def s_belts(self, n=3, v=5.0, k=0.9):
        """Stepping stones that drag you sideways or backwards."""
        for i in range(int(n)):
            g = self.gapdist('single', 0, k) * 0.6
            self.hop_to(g, 0, self.PAD + 2.0, self.W * 0.8, 'single', belt=v * (-1) ** i, role='belt')
        self.hop_to(self.gapdist('single', 0, k) * 0.6, 0, 6, self.W, 'single')

    def s_arm(self, n=1, w=1.0):
        """Rotating arm sweeping a round platform: time it or hop it."""
        for _ in range(int(n)):
            S = 11.0
            self.slab(0, S, S, role='disc')
            om = (1.3 + 0.9 * self.d) * w
            self.box('kill', S / 2, 0, 0.55, S / 2 - 0.4, 0.15, 0.2, role='arm',
                     motion=('spin', om, self.phase() * P.TAU))
            self.box('solid', S / 2, 0, 1.0, 0.5, 0.5, 1.0, role='hub')
            self.leg('hopwait', self.at(S * 0.5, 2.6) + (None,), self.at(S + 0.6) + (None,),
                     hold=self.at(-1.0) + (None,))
            self.slab(S, 4, self.W)
            self.go(S + 4)
            self.node()
            self.leg('run', self.at(-1.6) + (None,))

    # ---------------- world 5: jungle --
    def s_swing(self, n=1, k=1.0, dz=0.0, L=7.0):
        """Grapple swing over a gap nothing else can cross."""
        n = int(n)
        g = (17.0 + 4.0 * self.d) * min(1.12, 0.85 + 0.15 * k) * self.scale()
        span = g + (n - 1) * 13.0
        spots = []
        for i in range(n):
            f = g * 0.5 + i * 13.0
            a = self.at(f, 0, 9.5 + dz * i / max(1, n))
            self.anchors.append(a)
            spots.append(len(self.anchors) - 1)
        self.slab(span, L, self.W, dz)
        self.jump('swing', g, dz, max=24.0)
        self.leg('swing', self.at(-0.3) + (None,), spots, self.at(span + 2.6, 0, dz) + (None,),
                 tol=(L, self.W))
        if self.net:
            self.box('bounce', span / 2, 0, -5, span / 2 + 2, 6, 0.3, power=7.5, role='net')
        self.go(span + L, 0, dz)
        self.node()

    def s_col(self, n=4, k=1.0, dz=0.0):
        """Crumbling stones: they fall 0.75 s after you touch them, and grow back."""
        for _ in range(int(n)):
            self.hop_to(self.gapdist('single', dz, k), dz, self.PAD + 0.3, self.PAD + 0.3, 'single',
                        collapse=True, role='crumble')
        self.hop_to(self.gapdist('single', 0, k), 0, 6, self.W, 'single')

    def s_bridge(self, n=8, L=2.6):
        """Rope bridge whose planks collapse behind you."""
        for i in range(int(n)):
            self.slab(i * (L + 0.25), L, self.W * 0.6, collapse=True, role='crumble', th=0.4)
        T = n * (L + 0.25)
        self.go(T)
        self.node()
        self.slab(0, 5, self.W)
        self.go(5)
        self.node()
        self.leg('run', self.at(-1.5) + (None,))

    def s_pend(self, n=3, sp=6.0, w=0.75):
        """Swinging blades over a narrowed path."""
        L = n * sp + 4
        self.slab(0, L, self.W * w, role='beam')
        for i in range(int(n)):
            f = 5 + i * sp
            self.box('kill', f, 0, 8.4, 0.25, 0.95, 0.85, role='blade',
                     motion=('pend', 7.4, self.per * 0.95, self.phase(0.29), 1.05))
            self.leg('run', self.at(f + 1.8) + (None,), timed=True, hold=self.at(f - 2.3) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    # ---------------- world 6: rails --
    def _curve(self, L, bend, dz, bumps=0.0, waves=0):
        """Sample a rail: total bend in degrees, height change, sine bumps."""
        N = max(8, int(L / 1.6))
        pts, x, y = [], 0.0, 0.0
        a = 0.0
        for i in range(N + 1):
            u = i / N
            h = dz * (3 * u * u - 2 * u ** 3) + bumps * math.sin(math.pi * waves * u) * (1 - 0.0 * u)
            pts.append((x, y, h))
            a = math.radians(bend) * (u + 0.5 / N)
            x += L / N * math.cos(a)
            y += L / N * math.sin(a)
        return pts, math.radians(bend)

    def s_rail(self, L=26.0, bend=0.0, dz=0.0, bumps=0.0, waves=2):
        L = L * self.scale()
        pts, a = self._curve(L, bend, dz, bumps, waves)
        f0 = 2.6
        rp = [self.at(f0 + p[0], p[1], p[2] + 0.3) for p in pts]
        self.rails.append(Rail(rp, self.seg))
        rid = len(self.rails) - 1
        self.jump('single', f0, 0.3)
        take = self.at(-0.3) + (None,)
        for q in rp[2:-1:4]:
            self.path.append(q)
        self.go(f0 + pts[-1][0], pts[-1][1], pts[-1][2])
        self.yaw += a
        self.slab(3.2, 8, self.W, -0.4)
        self.leg('rail', take, [(rid, None)], self.at(3.2 + 2.4, 0, -0.4) + (None,), tol=(8, self.W))
        self.go(11.2, 0, -0.4)
        self.node()

    def s_rails(self, n=3, L=14.0, dz=0.0, first='L'):
        """Parallel rails that end: jump sideways from one to the next."""
        L = L * self.scale()
        s = 1 if first == 'L' else -1
        f, l, spots = 2.6, 0.0, []
        take = self.at(-0.3) + (None,)
        for i in range(int(n)):
            u = dz * i
            pts = [self.at(f + L * k / 8, l, u + 0.3) for k in range(9)]
            self.rails.append(Rail(pts, self.seg))
            spots.append((len(self.rails) - 1, None if i == n - 1 else L - 1.6))
            self.path.append(pts[4])
            self.jump('single', 2.6 if i == 0 else 3.2, 0.3 if i == 0 else dz)
            f += L + 2.2
            l += 3.0 * s
            s = -s
        end = f - 2.2 + 3.2
        l_end = 3.0 * (1 if first == 'L' else -1) if n % 2 == 0 else 0.0
        self.slab(end, 8, self.W + abs(l_end) * 2, dz * (n - 1) - 0.4)
        self.leg('rail', take, spots, self.at(end + 2.6, l_end, dz * (n - 1) - 0.4) + (None,),
                 tol=(8, self.W + abs(l_end)))
        self.go(end + 8, 0, dz * (n - 1) - 0.4)
        self.node()

    # ---------------- world 7: bounces and slams --
    def s_slam(self, h=4.0, dp=5.0, L=7.0):
        """Dive onto a drum in the pit; the deeper the fall, the higher the rebound."""
        h = h * self.scale()
        r = 2.4 - 0.5 * self.d
        c = 4.6 + r
        self.box('drum', c, 0, -dp - 0.4, r, r + 0.4, 0.4, power=3.0, role='drum')
        fall = dp + 2.0
        self.jump('slam', c + r, h, max_rise=P.bounce_height(fall, True) - dp)
        g = c + r + 1.6
        self.slab(g, L, self.W, h, th=1.0)
        self.leg('slam', self.at(-0.3) + (None,), self.at(c, 0, -dp) + (None,),
                 self.at(g + 2.2, 0, h) + (None,), tol=(L, self.W))
        if self.net:
            self.box('bounce', g / 2, 0, -dp - 4, g / 2 + 2, 7, 0.3, power=dp + 6, role='net')
        self.node(c, 0, -dp + 1)
        self.go(g + L, 0, h)
        self.node()

    def s_bnc(self, n=3, k=1.0, dz=0.0, pw=5.0):
        """Chain of bounce pads."""
        pts, f, u = [], 0.0, 0.0
        r = max(1.3, self.PAD * 0.55)
        n = int(n)
        v = math.sqrt(2 * G * pw)
        step = max(2 * r + 1.0, P.SPRINT * air_time(v, dz) * min(0.8, 0.42 + 0.3 * self.d) * k * self.scale())
        f = 2.6 + r
        self.jump('single', 2.6, 0)
        for i in range(n):
            self.box('bounce', f, 0, u - 0.3, r, r, 0.3, power=pw, role='bounce')
            pts.append(self.at(f, 0, u) + (None,))
            self.node(f, 0, u)
            if i:
                self.jump('bounce', step - 2 * r, dz, max=P.SPRINT * air_time(v, dz))
            f += step
            u += dz
        e = f - step + r + (step - 2 * r) * 0.85
        self.jump('bounce', e - (f - step + r), dz, max=P.SPRINT * air_time(v, dz))
        self.slab(e, 7, self.W, u)
        self.leg('bounce', self.at(-0.3) + (None,), pts, self.at(e + 2.4, 0, u) + (None,),
                 tol=(7, self.W))
        self.go(e + 7, 0, u)
        self.node()

    def s_jet(self, n=2, sp=7.0):
        """Fire jets that erupt on a beat."""
        L = n * sp + 4
        self.slab(0, L, self.W)
        for i in range(int(n)):
            f = 5 + i * sp
            self.box('kill', f, 0, 2.6, 1.0, self.W / 2 - 0.2, 2.6, role='jet',
                     motion=('pulse', self.per * 1.05, self.phase(0.23), 0.5))
            self.leg('run', self.at(f + 2.4) + (None,), timed=True, hold=self.at(f - 3.0) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    # ---------------- world 8: gravity flips --
    def s_flip(self, n=2, k=1.0, hc=8.0, obs=0):
        """Flip pad up, run the ceiling, flip pad back down."""
        n = int(n)
        F = 6.0
        self.slab(0, F, self.W)
        self.box('flip', F - 1.5, 0, 0.08, 1.5, self.W / 2, 0.1, role='flip')
        self.leg('flip', self.at(F - 1.6) + (None,), self.at(F + 6.4, 0, hc) + (None,), g=-1)
        f = F - 3.0
        L0 = 13.0
        self.box('solid', f + L0 / 2, 0, hc + 0.5, L0 / 2, self.W / 2, 0.5, role='ceil')
        f += L0
        self.node(3)
        self.node(F + 3, 0, hc)
        for i in range(n):
            g = self.gapdist('single', 0, k)
            L = 9.0 if i == n - 1 else 11.0 if obs else max(5.0, self.PAD + 2.5)
            self.box('solid', f + g + L / 2, 0, hc + 0.5, L / 2, self.W / 2, 0.5, role='ceil')
            if obs and i < n - 1 or obs > 1:
                self.box('solid', f + g + L * 0.55, 0, hc - 0.5, 0.4, self.W / 2, 0.5, role='vault')
            self.jump('single', g, 0)
            self.leg('jump', self.at(f - 0.25, 0, hc) + (None,), self.at(f + g + 1.6, 0, hc) + (None,),
                     moves='single', tol=(L, self.W))
            if obs and i < n - 1 or obs > 1:
                self.leg('run', self.at(f + g + L * 0.55 + 1.2, 0, hc) + (None,))
            f += g + L
            self.node(f, 0, hc)
        self.box('flip', f - 1.5, 0, hc - 0.08, 1.5, self.W / 2, 0.1, role='flip')
        self.leg('flip', self.at(f - 1.6, 0, hc) + (None,), self.at(f + 5.5) + (None,), g=1)
        self.slab(f - 3.0, 14, self.W)
        self.go(f + 11)
        self.node(-6)
        self.node()

    # ---------------- world 9: clockwork --
    def s_gear(self, n=2, k=1.0, w=1.0):
        """Spinning gears carry you around while you cross them."""
        for i in range(int(n)):
            R = self.PAD * 0.75 + 1.1
            g = self.gapdist('single', 0, k)
            om = (0.7 + 0.8 * self.d) * w * (-1) ** i
            a = self.phase() * 6.28
            f = g + R
            for extra in (0.0, math.pi / 4):
                self.box('solid', f, 0, -0.4 - extra * 0.012, R, R, 0.4, role='gear',
                         motion=('spin', om, a + extra))
            self.jump('single', g, 0)
            self.leg('jump', self.at(-0.25) + (None,), self.at(f - R * 0.25) + (None,), moves='single',
                     tol=(2 * R, 2 * R), timed=True)
            self.go(g + 2 * R)
            self.node()
        self.hop_to(self.gapdist('single', 0, k), 0, 6, self.W, 'single')

    def s_wheel(self, k=1.0, v=1.0):
        """Ferris-wheel paddles: ride one across."""
        R = 5.0
        L = self.PAD + 0.8
        per = self.per * 3.2 / v
        g = 2.4
        c = g + R + L / 2
        first = None
        for i in range(4):
            b = self.slab(c - L / 2, L, L + 1.0, 0.0, 0, th=0.5, role='mover',
                          motion=('orbit', R, -per, i / 4.0))
            first = first or b
        self.jump('double', g + 1.0, 0.5)
        end = c + R + L / 2 + g
        self.slab(end, 7, self.W)
        self.leg('ride', self.at(-0.3) + (None,), [b for b in self.boxes[-5:-1]],
                 self.at(end + 2.0) + (None,), tol=(7, self.W))
        self.go(end + 7)
        self.node()

    def s_gate(self, n=3, sp=4.5):
        """Time gates: the window is too short unless you slow time."""
        L = n * sp + 9
        self.slab(0, L, self.W)
        per = 4.2
        ph = self.phase()
        for i in range(int(n)):
            f = 6 + i * sp
            self.box('kill', f, 0, 2.6, 0.12, self.W / 2 + 0.2, 2.6, role='gate',
                     motion=('pulse', per, ph, 1.0 - 0.60 / per))
        self.leg('run', self.at(6 + (n - 1) * sp + 1.6) + (None,), timed=True, slow=True,
                 hold=self.at(3.2) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    # ---------------- world 10: glitches --
    def s_blink(self, n=4, k=1.0, dz=0.0, lat=0.0):
        """Platforms vanish and reform on alternating beats."""
        l0 = 0.0
        per = self.per * 1.3
        for i in range(int(n)):
            l1 = lat * (1 if i % 2 == 0 else -1)
            g = self.gapdist('single', dz, k) * (0.85 if lat else 1.0)
            L = self.PAD + 0.8
            b = self.slab(g, L, L, dz, l1, role='blink',
                          motion=('blink', per, (i % 2) * 0.5, 0.68))
            self.jump('single', math.hypot(g, max(0, abs(l1 - l0) - L / 2)), dz)
            self.leg('jump', self.at(-0.25, l0) + (None,), self.at(g + L * 0.5, l1, dz) + (None,),
                     moves='single', tol=(L, L), timed=True)
            l0 = l1
            self.go(g + L, 0, dz)
            self.node()
        g = self.gapdist('single', 0, k) * 0.9
        self.slab(g, 6, self.W + abs(l0))
        self.jump('single', g, 0)
        self.leg('jump', self.at(-0.25, l0) + (None,), self.at(g + 2, l0 * 0.5) + (None,), moves='single',
                 tol=(6, self.W + abs(l0)), timed=True)
        self.go(g + 6)
        self.node()

    def s_phase(self, n=1, sp=11.0):
        """Glowing walls only a phase dash can cross."""
        L = n * sp + 5
        self.slab(0, L, self.W)
        for i in range(int(n)):
            f = 6 + i * sp
            self.box('phase', f, 0, 4.0, 0.45, self.W / 2 + 0.6, 4.0, role='phase')
            self.leg('phase', self.at(f - 1.7) + (None,), self.at(f + 2.4) + (None,))
        self.go(L)
        self.node()
        self.leg('run', self.at(-1.0) + (None,))

    def s_pgap(self, k=1.0, L=8.0):
        """A phase wall hanging in the middle of a dash gap."""
        g = self.gapdist('dash', 0, k)
        self.box('phase', g * 0.55, 0, 2.0, 0.4, self.W / 2 + 2.5, 7.0, role='phase')
        self.slab(g, L, self.W)
        self.jump('dash', g, 0)
        self.leg('jump', self.at(-0.25) + (None,), self.at(g + 2.2) + (None,), moves='dash',
                 tol=(L, self.W), gate=self.at(g * 0.55 - 1.4) + (None,))
        self.go(g + L)
        self.node()

    # ---------------- shortcuts --
    def _shortcut(self, cut):
        """Straight line from corner a to pad b, across the inside of the detour."""
        ax, ay, az = cut['a']
        bx, by, bz = cut['b']
        yaw = math.atan2(by - ay, bx - ax)
        dist = math.hypot(bx - ax, by - ay)
        save = (self.x, self.y, self.z, self.yaw, self.seg, self.legs, self.path, self.net)
        self.x, self.y, self.z, self.yaw = ax, ay, az, yaw
        self.legs, self.path = [], []
        self.net = False
        self.seg = 1000 + cut['seg']
        j0 = len(self.jumps)

        def edge(R, base):                    # distance to the edge of a square pad
            r = yaw - base
            return R / max(abs(math.cos(r)), abs(math.sin(r)))
        e0 = edge(cut['R'], cut['yaw'])
        e1 = edge(cut['R2'], save[3])
        span = dist - e0 - e1
        rise_ = bz - az
        self.go(e0)
        kind = cut['kind']
        cut['span'] = span
        fs = self.scale()
        size = max(1.5, self.PAD * 0.72)
        end = (bx, by, bz, None)
        etol = (2 * cut['R2'], 2 * cut['R2'])
        ratio = min(0.84, (0.62 + 0.2 * self.d)) * fs

        def chain(moves, size, **kw):
            """Stones along the line, spaced as wide as this level allows."""
            n = 0
            while True:
                n += 1
                gap = (span - n * size) / (n + 1)
                dz = rise_ / (n + 1)
                if dz <= rise(moves) * 0.8 and gap <= reach(dz, moves) * ratio:
                    break
                if n > 60:
                    break
            for _ in range(n):
                self.hop_to(gap, dz, size, size, moves, **kw)
            self.jump(moves, gap, dz)
            self.leg('jump', self.at(-0.25) + (None,), end, moves=moves, tol=etol)

        if kind == 'pads':
            chain('single', size, role='cutpad')
        elif kind == 'far':
            chain('double', size + 0.4, role='cutpad')
        elif kind == 'leap':
            chain('dash', size + 0.6, role='cutpad')
        elif kind == 'crumble':
            chain('single', size, role='crumble', collapse=True)
        elif kind == 'beam':
            m = 2.2
            L = span - 2 * m
            self.box('solid', m + L / 2, 0, rise_ / 2 - 0.3, L / 2, 0.4, 0.3, sl=rise_ / L, role='cutpad')
            self.jump('single', m, 0)
            self.leg('jump', self.at(-0.25) + (None,), self.at(m + 1.6, 0, rise_ * 1.6 / L) + (None,),
                     moves='single', tol=(4, 1.2))
            self.leg('run', self.at(m + L - 0.6, 0, rise_) + (None,), sprint=True)
            self.go(m + L, 0, rise_)
            self.leg('jump', self.at(-0.25) + (None,), end, moves='single', tol=etol)
        elif kind == 'wall':
            n = max(1, round(span / 14.0))
            L = (span - 5.0 - (n - 1) * 1.6) / n
            f, s, spots = 2.5, 1, []
            for i in range(n):
                u = rise_ * (i + 0.5) / n
                e = max(0.0, -rise_) / 2          # descending: walls stay tall enough to jump off
                self.box('wall', f + L / 2, 3.1 * s, 1.5 + u + e, L / 2, 0.4, 3.8 + e, role='wall')
                self.jump('wall', L, 0, max=18.5)
                spots.append((self.at(f + 1.4, 2.7 * s, 1), self.at(f + L - 1.3, 2.7 * s, 1), self._n(-s)))
                f += L + 1.6
                s = -s
            self.leg('wall', self.at(-0.3) + (None,), spots, end, tol=etol)
        elif kind == 'swing':
            n = max(1, math.ceil((span - 21) / 13.0) + 1)
            step = (span - 20) / (n - 1) if n > 1 else 0
            spots = []
            for i in range(n):
                f = (10.0 if n > 1 else span / 2) + i * step
                self.anchors.append(self.at(f, 0, 9.5 + rise_ * f / span))
                spots.append(len(self.anchors) - 1)
            self.jump('swing', min(span, 21), rise_, max=24.0)
            self.leg('swing', self.at(-0.3) + (None,), spots, end, tol=etol)
        elif kind == 'rail':
            L = span - 5.0
            pts = [self.at(2.6 + L * i / 14, 0, 0.3 + rise_ * i / 14 - 1.2 * math.sin(math.pi * i / 14))
                   for i in range(15)]
            self.rails.append(Rail(pts, self.seg))
            self.jump('single', 2.6, 0.3)
            self.leg('rail', self.at(-0.3) + (None,), [(len(self.rails) - 1, None)], end, tol=etol)
        elif kind == 'bounce':
            r = 1.1
            pw = 5.0
            n = 0
            while True:
                n += 1
                step = span / (n + 1)
                dz = rise_ / (n + 1)
                t = air_time(math.sqrt(2 * G * pw), dz)
                if t and step - 2 * r <= P.SPRINT * t * 0.62 * fs:
                    break
            pts = []
            for i in range(n):
                f, u = step * (i + 1), dz * (i + 1)
                self.box('bounce', f, 0, u - 0.3, r, r, 0.3, power=pw, role='bounce')
                pts.append(self.at(f, 0, u) + (None,))
                self.jump('bounce', step - 2 * r, dz, max=P.SPRINT * t)
            self.jumps[-n]['moves'] = 'double'
            self.leg('bounce', self.at(-0.3) + (None,), pts, end, tol=etol)
        elif kind == 'blink':
            n = 0
            L = size + 0.6
            while True:
                n += 1
                gap = (span - n * L) / (n + 1)
                dz = rise_ / (n + 1)
                if dz < 1.7 and gap <= reach(dz, 'single') * ratio:
                    break
            for i in range(n):
                b = self.slab(gap, L, L, dz, role='blink',
                              motion=('blink', self.per * 1.3, (i % 2) * 0.5, 0.68))
                self.jump('single', gap, dz)
                self.leg('jump', self.at(-0.25) + (None,), self.at(gap + L / 2, 0, dz) + (None,),
                         moves='single', tol=(L, L), timed=True)
                self.go(gap + L, 0, dz)
            self.jump('single', gap, dz)
            self.leg('jump', self.at(-0.25) + (None,), end, moves='single', tol=etol, timed=True)
        elif kind == 'gears':
            R = size * 0.75 + 0.9
            n = 0
            while True:
                n += 1
                gap = (span - n * 2 * R) / (n + 1)
                dz = rise_ / (n + 1)
                if dz < 1.7 and gap <= reach(dz, 'single') * ratio:
                    break
            for i in range(n):
                self.go(0, 0, dz)
                for extra in (0.0, math.pi / 4):
                    self.box('solid', gap + R, 0, -0.4 - extra * 0.012, R, R, 0.4, role='gear',
                             motion=('spin', (1.2 + self.d) * (-1) ** i, extra))
                self.go(0, 0, -dz)
                self.jump('single', gap, dz)
                self.leg('jump', self.at(-0.25) + (None,), self.at(gap + R, 0, dz) + (None,),
                         moves='single', tol=(2 * R, 2 * R), timed=True)
                self.go(gap + 2 * R, 0, dz)
            self.jump('single', gap, dz)
            self.leg('jump', self.at(-0.25) + (None,), end, moves='single', tol=etol)
        elif kind == 'phase':
            chain('dash', size + 1.0, role='cutpad')
            gap = self.jumps[-1]['dist']
            self.box('phase', gap * 0.5, 0, 2.5, 0.35, 4.0, 6.5, role='phase')
            seg, k, ar, kw = self.legs[-1]
            self.legs[-1] = (seg, k, ar, dict(kw, gate=self.at(gap * 0.5 - 1.4) + (None,)))
        else:
            raise ValueError('unknown shortcut ' + kind)
        for j in self.jumps[j0:]:
            j['cut'] = True
        cut['legs'] = self.legs
        self.x, self.y, self.z, self.yaw, self.seg, self.legs, self.path, self.net = save

    # ---------------- hidden collectible --
    def _gem(self):
        """Tuck a ledge off the side of the course, below the line of sight."""
        self.gem = None
        self.gem_leg = None
        order = [self.sides[(self.n * 7 + i * 3) % len(self.sides)] for i in range(len(self.sides))] \
            if self.sides else []
        skip = self.opts.get('gem', 0)          # bake.py moves on if a spot is unreachable
        for r in range(2):
            for (p, yaw, hw) in order:
                for s in ((1, -1) if self.n % 2 else (-1, 1)):
                    d = hw + 3.6 + 1.2 * r
                    dz = -1.6 if self.n % 3 else 1.0
                    x, y, z = (p[0] - math.sin(yaw) * d * s, p[1] + math.cos(yaw) * d * s, p[2] + dz)
                    if self._clear(x, y, z, 3.2):
                        if skip:
                            skip -= 1
                            continue
                        b = Box('solid', x, y, z - 0.4, 1.3, 1.3, 0.4, yaw, role='gemledge', seg=-2)
                        self.boxes.append(b)
                        self.gem = (x, y, z + 1.0)
                        e = (p[0] - math.sin(yaw) * (hw - .25) * s, p[1] + math.cos(yaw) * (hw - .25) * s, p[2])
                        self.jumps.append(dict(seg=-2, moves='single', dist=d - hw - 1.3, dz=dz, cut=False))
                        self.jumps.append(dict(seg=-2, moves='single', dist=d - hw - 1.3, dz=-dz, cut=False))
                        self.gem_leg = (p, e, (x, y, z))
                        return

    def _clear(self, x, y, z, r):
        for b in self.boxes:
            R = r + b.ext
            dx, dy = x - b.x, y - b.y
            lx, ly = abs(dx * b.c + dy * b.s), abs(-dx * b.s + dy * b.c)
            if b.motion and b.motion[0] == 'spin':
                lx = ly = max(0, math.hypot(dx, dy) - b.hx - b.hy)
            if lx < b.hx + 1.6 + b.ext and ly < b.hy + 1.6 + b.ext and abs(z - b.z) < b.hz + r + 2 + \
                    (4 if b.motion else 0):
                return False
        for ra in self.rails:
            for q in ra.pts:
                if math.dist((x, y, z), q) < r + 1.5:
                    return False
        return True


def build(n, layout, opts=None, fixes=None, cps=()):
    b = Builder(n, layout, opts, fixes, cps)
    lv = Level()
    lv.n = n
    for k in ('boxes', 'rails', 'anchors', 'path', 'jumps', 'legs', 'cuts', 'cps', 'finish',
              'finish_yaw', 'gem', 'gem_leg', 'tokens', 'W', 'PAD', 'k', 'per', 'd'):
        setattr(lv, k, getattr(b, k))
    o = opts or {}
    lv.wind = o.get('wind', 0.0)
    a = o.get('wind_yaw', 1.2)
    lv.wind_dir = (math.cos(a), math.sin(a))
    ch = o.get('chase')
    lv.chase = dict(kind=ch[0], v=ch[1], lead=ch[2]) if ch else None
    return lv


def overlaps(lv):
    """Pairs of boxes from different, non-adjacent parts of the course that intersect."""
    order, k = {}, 0                    # position along the course, corners not counted
    for i, t in enumerate(lv.tokens):
        if t[:2] not in ('L:', 'R:') and t not in ('net', 'nonet'):
            k += 1
        order[i] = k
    order[-1], order[len(lv.tokens)] = 0, k + 1
    inside = {}
    for c in lv.cuts:
        inside[1000 + c['seg']] = (order[c['seg']], order[c['endseg']])
    bad = []
    bs = [b for b in lv.boxes if b.role != 'net' and b.seg != -2]
    for i, a in enumerate(bs):
        ra = math.hypot(a.hx, a.hy) + a.ext
        for b in bs[i + 1:]:
            if a.seg == b.seg:
                continue
            if math.hypot(a.x - b.x, a.y - b.y) > ra + math.hypot(b.hx, b.hy) + b.ext:
                continue
            la, ha = inside.get(a.seg) or (order[a.seg],) * 2
            lb, hb = inside.get(b.seg) or (order[b.seg],) * 2
            if a.seg >= 1000 or b.seg >= 1000:
                # a shortcut may touch the corner pads it joins, nothing else
                if lb <= la <= lb + 1 or hb - 1 <= la <= hb + 1 or la <= lb <= la + 1 or ha - 1 <= lb <= ha + 1:
                    continue
            elif abs(la - lb) <= 1:
                continue
            top = 4.0                   # headroom a runner needs
            if a.z - a.hz - abs(a.sl) * a.hx > b.z + b.hz + abs(b.sl) * b.hx + top or \
                    b.z - b.hz - abs(b.sl) * b.hx > a.z + a.hz + abs(a.sl) * a.hx + top:
                continue
            if _sat(a, b):
                bad.append((a, b))
    return bad


def _sweep(b):
    """How far a moving box travels along its own forward and lateral axes."""
    m = b.motion
    if not m:
        return 0.0, 0.0
    if m[0] == 'sin':
        return abs(m[1]), abs(m[2])
    if m[0] == 'orbit':
        return m[1], 0.0
    if m[0] in ('loop', 'pend'):
        return 0.0, m[1]
    return 0.0, 0.0


def _sat(a, b):
    dx, dy = b.x - a.x, b.y - a.y
    (af, al), (bf, bl) = _sweep(a), _sweep(b)
    for ax, ay in ((a.c, a.s), (-a.s, a.c), (b.c, b.s), (-b.s, b.c)):
        ra = (a.hx + af) * abs(ax * a.c + ay * a.s) + (a.hy + al) * abs(-ax * a.s + ay * a.c)
        rb = (b.hx + bf) * abs(ax * b.c + ay * b.s) + (b.hy + bl) * abs(-ax * b.s + ay * b.c)
        if abs(dx * ax + dy * ay) > ra + rb - 0.02:
            return False
    return True
