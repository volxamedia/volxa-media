"""SKYBREAK physics: a fixed 60 Hz character controller with capsule-vs-box collision.

Pure Python on purpose (no bpy): the game, the jump calculator and the test bot all
run exactly this code, so "the bot finished the level" means the level is finishable.

Conventions: metres, Z up. A box's local X runs along the course, local Y is lateral.
Vertical player values are stored in the player's own "up" frame (``g`` = +1 or -1),
which makes ceiling running the same code as floor running.
"""
import math

DT = 1.0 / 60.0
TAU = math.tau

# ---- movement numbers (the jump calculator reads these too) ------------------
G = 28.0
JUMP_V = 11.0
DJUMP_V = 10.0
WALK, SPRINT = 7.0, 11.0
MOM_SPEED, FLOW_SPEED = 3.0, 2.5     # extra top speed at full momentum / in FLOW STATE
GROUND_ACC, GROUND_FRIC, AIR_ACC = 75.0, 50.0, 32.0
COYOTE, BUFFER = 0.12, 0.15
RADIUS, HALF, HALF_SLIDE = 0.4, 0.9, 0.45
STEP = 0.45                          # ledge magnetism: feet this far below a lip still land
CLIMB = 1.2                          # vault / mantle height
CLIMB_T = 0.16
SLIDE_BOOST, SLIDE_T = 2.5, 0.85
SLIDEJUMP_V, SLIDEJUMP_BOOST = 10.5, 2.0
WALL_T, WALL_G, WALL_G2, WALL_MIN = 1.4, 6.0, 18.0, 10.5
WALL_MAX_T = 2.3
WALLRUN_JUMP_V, WALLRUN_OUT = 10.5, 5.5
WALLJUMP_V, WALLJUMP_OUT, WALLSLIDE_V = 11.5, 8.0, 5.0
DASH_V, DASH_T = 28.0, 0.15
GRAPPLE_RANGE, GRAPPLE_MIN = 21.0, 4.0
RAIL_MIN, RAIL_MAX, RAIL_SNAP = 12.0, 24.0, 0.95
RAIL_JUMP_V, RAIL_LEAN = 10.0, 6.5
SLAM_V = 34.0
HANG = 1.22                          # from the hands on a monkey bar down to the hips
BARS_V, BARS_MAX, BARS_SNAP = 9.0, 15.0, 1.0
BARS_JUMP_V, FLING_V, FLING_BOOST = 9.5, 7.0, 1.5
SCALE_V, SCALE_RUN, SCALE_SIDE = 6.5, 11.0, 4.5     # wall climbing: steady, first steps, sideways
LEAP_V = 9.0                         # a leap up the wall
FLIP_CD = 0.35
SLOW_T, SLOW_CD, SLOW_K = 2.0, 6.0, 0.3
RESPAWN_T = 0.35
MAX_SPEED = 32.0

UNLOCK = {'wallrun': 11, 'walljump': 21, 'dash': 31, 'grapple': 41, 'rail': 51,
          'slam': 61, 'flip': 71, 'slow': 81, 'phase': 91}

TRICKS = {1: ('FRONT FLIP', 100, 0.55), 2: ('BACKFLIP', 110, 0.58),
          3: ('SPIN 360', 80, 0.45), 4: ('CORKSCREW', 150, 0.68)}


def clamp(v, a, b):
    return a if v < a else b if v > b else v


def bounce_height(fall, drum):
    """Rebound height of a ground slam: the farther you fall, the higher you go."""
    return min(22.0, 4.0 + 1.15 * fall) if drum else min(10.0, 2.5 + 0.6 * fall)


class Box:
    """A solid or trigger box. ``sl`` shears it into a ramp along local X."""
    __slots__ = ('i', 'kind', 'x', 'y', 'z', 'hx', 'hy', 'hz', 'yaw', 'c', 's', 'sl', 'role',
                 'motion', 'belt', 'power', 'seg', 'collapse', 'run', 'ext')

    def __init__(self, kind, x, y, z, hx, hy, hz, yaw=0.0, sl=0.0, role=None, motion=None,
                 belt=0.0, power=0.0, seg=-1, collapse=False):
        self.i = -1
        self.kind = kind            # solid wall climb kill bounce drum flip phase
        self.x, self.y, self.z, self.hx, self.hy, self.hz = x, y, z, hx, hy, hz
        self.yaw, self.c, self.s, self.sl = yaw, math.cos(yaw), math.sin(yaw), sl
        self.role = role or kind
        self.motion, self.belt, self.power, self.seg = motion, belt, power, seg
        self.collapse = collapse
        self.run = kind == 'wall'
        self.ext = self._extent()

    def _extent(self):
        m = self.motion
        if not m:
            return 0.0
        k = m[0]
        if k == 'sin':
            return max(abs(m[1]), abs(m[2])) + 0.1
        if k == 'orbit':
            return m[1] + 0.1
        if k == 'loop':
            return m[1] + 0.1
        if k == 'pend':
            return m[1] + 0.1
        return 0.0

    def pose(self, t):
        """(x, y, z, cos, sin) at hazard time t. A pure function, so it is testable."""
        m = self.motion
        if not m:
            return self.x, self.y, self.z, self.c, self.s
        k = m[0]
        if k == 'sin':       # ('sin', forward, lateral, up, period, phase)
            a = math.sin(TAU * (t / m[4] + m[5]))
            f, l = m[1] * a, m[2] * a
            return (self.x + f * self.c - l * self.s, self.y + f * self.s + l * self.c,
                    self.z + m[3] * a, self.c, self.s)
        if k == 'spin':      # ('spin', rad/s, phase)
            a = self.yaw + m[1] * t + m[2]
            return self.x, self.y, self.z, math.cos(a), math.sin(a)
        if k == 'orbit':     # ('orbit', radius, period, phase)
            a = TAU * (t / m[2] + m[3])
            f = m[1] * math.cos(a)
            return (self.x + f * self.c, self.y + f * self.s, self.z + m[1] * math.sin(a),
                    self.c, self.s)
        if k == 'crush':     # ('crush', lift, period, phase): slams down, waits, rises
            u = (t / m[2] + m[3]) % 1.0
            if u < 0.50:
                h = 1.0
            elif u < 0.58:
                h = 1.0 - ((u - 0.50) / 0.08) ** 2
            elif u < 0.72:
                h = 0.0
            else:
                h = (u - 0.72) / 0.28
            return self.x, self.y, self.z + m[1] * h, self.c, self.s
        if k == 'loop':      # ('loop', half travel, period, phase): crosses, then is away
            l = m[1] * (2.0 * min(1.0, ((t / m[2] + m[3]) % 1.0) * 2.0) - 1.0)
            return self.x - l * self.s, self.y + l * self.c, self.z, self.c, self.s
        if k == 'pend':      # ('pend', length, period, phase, max angle), x/y/z = pivot
            a = m[4] * math.sin(TAU * (t / m[2] + m[3]))
            l = m[1] * math.sin(a)
            return (self.x - l * self.s, self.y + l * self.c, self.z - m[1] * math.cos(a),
                    self.c, self.s)
        return self.x, self.y, self.z, self.c, self.s     # pulse / blink do not move

    def active(self, t):
        m = self.motion     # ('pulse'|'blink', period, phase, duty)
        if m and m[0] in ('pulse', 'blink'):
            return (t / m[1] + m[2]) % 1.0 < m[3]
        if m and m[0] == 'loop':
            return (t / m[2] + m[3]) % 1.0 < 0.5
        return True


class Rail:
    """A line to grind along, or with ``hang`` a row of monkey bars to swing under."""

    def __init__(self, pts, seg=-1, hang=False):
        self.pts, self.seg, self.hang = pts, seg, hang
        self.cum = [0.0]
        for a, b in zip(pts, pts[1:]):
            self.cum.append(self.cum[-1] + math.dist(a, b))
        self.length = self.cum[-1]
        self.lo = [min(p[k] for p in pts) - 2 for k in range(3)]
        self.hi = [max(p[k] for p in pts) + 2 for k in range(3)]

    def at(self, s):
        """Point and unit tangent at arc length s."""
        s = clamp(s, 0.0, self.length)
        lo, hi = 0, len(self.cum) - 2
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if self.cum[mid] <= s:
                lo = mid
            else:
                hi = mid - 1
        a, b = self.pts[lo], self.pts[lo + 1]
        L = self.cum[lo + 1] - self.cum[lo] or 1.0
        u = (s - self.cum[lo]) / L
        d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L, (b[2] - a[2]) / L)
        return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u), d

    def nearest(self, x, y, z):
        lo, hi = self.lo, self.hi
        if not (lo[0] < x < hi[0] and lo[1] < y < hi[1] and lo[2] < z < hi[2]):
            return None
        best = None
        for k, (a, b) in enumerate(zip(self.pts, self.pts[1:])):
            dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
            L2 = dx * dx + dy * dy + dz * dz or 1.0
            u = clamp(((x - a[0]) * dx + (y - a[1]) * dy + (z - a[2]) * dz) / L2, 0.0, 1.0)
            ex, ey, ez = x - a[0] - dx * u, y - a[1] - dy * u, z - a[2] - dz * u
            d = ex * ex + ey * ey + ez * ez
            if best is None or d < best[0]:
                best = (d, self.cum[k] + u * (self.cum[k + 1] - self.cum[k]))
        return math.sqrt(best[0]), best[1]


class World:
    """Collision world for one level. All mutable state lives here or in Player."""
    CELL = 8.0

    def __init__(self, level):
        self.level = level
        self.n = level.n
        self.boxes, self.rails, self.anchors = level.boxes, level.rails, level.anchors
        self.path, self.cps = level.path, level.cps
        self.finish = level.finish
        self.grid = {}
        for i, b in enumerate(self.boxes):
            b.i = i
            rad = b.ext + 1.0
            if b.motion and b.motion[0] == 'spin':
                ex = ey = math.hypot(b.hx, b.hy) + rad
            else:
                ex = abs(b.c) * b.hx + abs(b.s) * b.hy + rad
                ey = abs(b.s) * b.hx + abs(b.c) * b.hy + rad
            for gx in range(int((b.x - ex) // 8), int((b.x + ex) // 8) + 1):
                for gy in range(int((b.y - ey) // 8), int((b.y + ey) // 8) + 1):
                    self.grid.setdefault((gx, gy), []).append(b)
        self.ps = [0.0]
        for a, b in zip(self.path, self.path[1:]):
            self.ps.append(self.ps[-1] + math.dist(a, b))
        self.length = self.ps[-1]
        self.lavaz = []
        lo = 1e9
        for p in reversed(self.path):
            lo = min(lo, p[2])
            self.lavaz.append(lo - 2.6)
        self.lavaz.reverse()
        self.ht = 0.0           # hazard clock (slowed by F)
        self.touched = {}       # collapse pads: id -> hazard time first touched
        self.chase_t = -1.0     # chase clock, starts when the player first moves
        self.chase_s0 = 0.0
        self.gem_taken = False

    def near(self, x, y):
        return self.grid.get((int(x // 8), int(y // 8)), ())

    def solid_now(self, b):
        if b.motion and not b.active(self.ht):
            return False
        if b.collapse:
            t = self.touched.get(b.i)
            if t is not None:
                d = self.ht - t
                if d > 3.6:
                    del self.touched[b.i]
                elif d > 0.75:
                    return False
        return True

    def chase_s(self):
        c = self.level.chase
        if not c or self.chase_t < 0:
            return self.chase_s0 - 1e6 if not c else self.chase_s0 - c['lead']
        return self.chase_s0 - c['lead'] + c['v'] * self.chase_t

    def path_at(self, s):
        s = clamp(s, 0.0, self.length)
        ps = self.ps
        lo, hi = 0, len(ps) - 2
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if ps[mid] <= s:
                lo = mid
            else:
                hi = mid - 1
        a, b = self.path[lo], self.path[lo + 1]
        u = (s - ps[lo]) / ((ps[lo + 1] - ps[lo]) or 1.0)
        return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u), lo

    def lava_z(self):
        s = self.chase_s()
        if s <= 0:
            return self.lavaz[0] - 3.0 + min(0.0, s * 0.15)
        p, i = self.path_at(s)
        a, b = self.lavaz[i], self.lavaz[min(i + 1, len(self.lavaz) - 1)]
        u = (s - self.ps[i]) / ((self.ps[i + 1] - self.ps[i]) or 1.0)
        return a + (b - a) * clamp(u, 0.0, 1.0)

    def free(self, x, y, z, H, r=RADIUS * 0.9):
        """True when an upright capsule fits here."""
        for b in self.near(x, y):
            if b.kind == 'kill' or not self.solid_now(b):
                continue
            cx, cy, cz, c, s = b.pose(self.ht)
            dx, dy = x - cx, y - cy
            lx, ly = dx * c + dy * s, -dx * s + dy * c
            if abs(lx) >= b.hx + r or abs(ly) >= b.hy + r:
                continue
            cz += b.sl * clamp(lx, -b.hx, b.hx)
            if abs(z - cz) < b.hz + H - 0.02:
                return False
        return True

    def raycast(self, o, d, far, pad=0.25):
        """Distance along unit ray d to the nearest solid, inflated by pad (camera)."""
        best = far
        seen = set()
        for k in range(int(far / 2) + 2):
            q = min(k * 2.0, far)
            for b in self.near(o[0] + d[0] * q, o[1] + d[1] * q):
                if b.i in seen:
                    continue
                seen.add(b.i)
                if b.kind == 'kill' or b.role == 'net' or not self.solid_now(b):
                    continue
                cx, cy, cz, c, s = b.pose(self.ht)
                px, py, pz = o[0] - cx, o[1] - cy, o[2] - cz
                lo = (px * c + py * s, -px * s + py * c, 0.0)
                ld = (d[0] * c + d[1] * s, -d[0] * s + d[1] * c, 0.0)
                # undo the ramp shear so every box is an AABB in local space
                oz, dz = pz - b.sl * lo[0], d[2] - b.sl * ld[0]
                t0, t1 = 0.0, best
                for p, v, h in ((lo[0], ld[0], b.hx), (lo[1], ld[1], b.hy), (oz, dz, b.hz)):
                    h += pad
                    if abs(v) < 1e-9:
                        if abs(p) > h:
                            t0 = 1e9
                            break
                        continue
                    a, e = (-h - p) / v, (h - p) / v
                    if a > e:
                        a, e = e, a
                    t0, t1 = max(t0, a), min(t1, e)
                if t0 < t1 and t0 < best:
                    best = t0
        return best


class Inp:
    """One frame of input. wx/wy is a world-space unit direction (or zero)."""
    __slots__ = ('wx', 'wy', 'sprint', 'jump', 'held', 'slide', 'slide_held', 'dash',
                 'grap', 'slow', 'trick', 'ax', 'ay', 'az')

    def __init__(self):
        self.clear()

    def clear(self):
        self.wx = self.wy = 0.0
        self.sprint = True
        self.jump = self.held = self.slide = self.slide_held = self.dash = False
        self.grap = self.slow = False
        self.trick = 0
        self.ax, self.ay, self.az = 0.0, 0.0, 0.0


class Player:
    def __init__(self, world):
        self.w = world
        n = world.n
        self.can = {k: n >= v for k, v in UNLOCK.items()}
        self.events = []
        self.cp = 0
        self.gem = False
        self.deaths = 0
        self.time = 0.0
        self.finished = False
        self.best_combo = 0
        self.score = 0
        self.spawn()

    # -- cloning (for the bot's search) --
    def snapshot(self):
        d = dict(self.__dict__)
        d['events'] = []
        d['hist'] = list(self.hist)
        w = self.w
        return d, (w.ht, dict(w.touched), w.chase_t, w.chase_s0)

    def restore(self, snap):
        d, (ht, touched, ct, cs) = snap
        self.__dict__.update(d)
        self.events = []
        self.hist = list(d['hist'])
        w = self.w
        w.ht, w.touched, w.chase_t, w.chase_s0 = ht, dict(touched), ct, cs

    def spawn(self):
        c = self.w.cps[self.cp]
        self.x, self.y, self.z = c['pos'][0], c['pos'][1], c['pos'][2] + HALF + 0.02
        self.yaw = c['yaw']
        self.g = 1
        self.H = HALF
        self.vx = self.vy = self.vu = 0.0
        self.state = 'air'
        self.ground = None
        self.coy = self.buf = 0.0
        self.jumped = False
        self.djump = self.dashes = 1
        self.dash_t = self.dash_cd = 0.0
        self.ddx = self.ddy = 0.0
        self.pre_dash = 0.0
        self.slide_t = 0.0
        self.sliding = False
        self.slide_cd = 0.0
        self.wn = None
        self.wall = None
        self.wall_t = 0.0
        self.wall_coy = 0.0
        self.last_wall = -1
        self.last_wall_t = 0.0
        self.climb = None
        self.anchor = None
        self.rope = self.rope0 = 0.0
        self.grap_was = True
        self.rail = None
        self.rail_s = self.rail_v = 0.0
        self.rail_cd = 0.0
        self.rail_last = None
        self.scale_v = 0.0
        self.slam_z = 0.0
        self.apex = self.z
        self.flip_cd = 0.0
        self.slow_t = 0.0
        self.slow_cd = 0.0
        self.mom = 0.0
        self.trick = 0
        self.trick_t = 0.0
        self.pending = []
        self.hist = []
        self.combo = 0
        self.combo_t = 0.0
        self.flow = 0.0         # 0..1 meter
        self.flow_t = 0.0       # seconds of FLOW STATE left
        self.stumble = 0.0
        self.dead = 0.0
        self.air_t = 0.0
        self.prog = 0
        self.prog_s = 0.0
        self.tick = 0
        self.cx = self.cy = 0.0  # carry velocity of what we stand on
        self._find_progress(True)
        self.w.touched.clear()
        self.w.chase_t = -1.0
        self.w.chase_s0 = self.prog_s

    # -- small helpers --
    @property
    def speed(self):
        return math.hypot(self.vx, self.vy)

    @property
    def pace(self):
        """Speed for the dial: climbing counts, and going over a ledge does not read as a stop."""
        if self.state == 'climb':
            return math.hypot(self.climb[3], self.climb[4])
        return max(self.speed, abs(self.vu)) if self.state == 'scale' else self.speed

    @property
    def feet(self):
        return self.z - self.g * self.H

    def ev(self, name, val=0.0):
        self.events.append((name, val, self.x, self.y, self.z - self.g * self.H))

    def top_speed(self, sprint):
        return ((SPRINT if sprint else WALK) + self.mom * MOM_SPEED
                + (FLOW_SPEED if self.flow_t > 0 else 0.0))

    def chain(self, amount=0.12):
        self.mom = min(1.0, self.mom + amount)
        self.combo_t = max(self.combo_t, 2.2)
        self.add_flow(amount * 0.35)

    def add_flow(self, a):
        if self.flow_t > 0:
            self.flow_t = min(8.0, self.flow_t + a * 3)
            return
        self.flow += a
        if self.flow >= 1.0:
            self.flow = 0.0
            self.flow_t = 7.0
            self.ev('flow')

    def fumble(self, k=0.4):
        self.mom *= k
        self.flow *= 0.5
        if self.combo:
            self.ev('combo_lost', self.combo)
        self.combo = 0

    def die(self, why='fall'):
        if self.dead <= 0 and not self.finished:
            self.dead = RESPAWN_T
            self.deaths += 1
            self.fumble(0.0)
            self.ev('die')
            self.why = why

    def refresh(self):
        self.djump = 1
        self.dashes = 1

    def set_height(self, H):
        """Change capsule height keeping the feet planted."""
        self.z += self.g * (H - self.H)
        self.H = H

    # ------------------------------------------------------------------ step --
    def step(self, inp):
        w = self.w
        if self.finished:
            self.tick += 1
            return
        self.time += DT
        self.tick += 1
        if self.dead > 0:
            self.dead -= DT
            w.ht += DT
            if self.dead <= 0:
                self.spawn()
                self.ev('respawn')
            return
        prev_ht = w.ht
        w.ht += DT * (SLOW_K if self.slow_t > 0 else 1.0)
        moving = inp.wx or inp.wy
        if w.level.chase and w.chase_t < 0 and (moving or inp.jump):
            w.chase_t = 0.0
        elif w.chase_t >= 0:
            w.chase_t += DT * (SLOW_K if self.slow_t > 0 else 1.0)

        for k in ('coy', 'buf', 'dash_cd', 'slide_cd', 'wall_coy', 'last_wall_t', 'rail_cd',
                  'flip_cd', 'slow_t', 'slow_cd', 'stumble'):
            v = getattr(self, k)
            if v > 0:
                setattr(self, k, v - DT)
        if self.flow_t > 0:
            self.flow_t -= DT
        else:
            self.flow = max(0.0, self.flow - 0.03 * DT)
        if self.combo_t > 0:
            self.combo_t -= DT
            if self.combo_t <= 0 and self.combo:
                self.combo = 0
        if inp.jump:
            self.buf = BUFFER
        if inp.slow and self.can['slow'] and self.slow_cd <= 0:
            self.slow_t, self.slow_cd = SLOW_T, SLOW_T + SLOW_CD
            self.ev('slow')
        sp = self.speed
        self.mom = max(0.0, self.mom - (0.05 if sp > 8 else 0.9) * DT)

        self._start_trick(inp)
        # a tap is a press, so only a new press may grab an anchor
        if inp.grap and not self.grap_was and self.can['grapple']:
            self._try_grapple(inp)
        self.grap_was = inp.grap

        st = self.state
        if st == 'climb':
            self._climb()
        elif st == 'rail':
            self._grind(inp)
        elif st == 'bars':
            self._bars(inp)
        elif st == 'scale':
            self._scale(inp)
        else:
            if inp.dash and self.can['dash'] and self.dashes > 0 and self.dash_cd <= 0:
                self._start_dash(inp)
            if self.state == 'dash':
                self._dash()
            elif st == 'ground':
                self._ground(inp, prev_ht)
            elif st == 'wall':
                self._wallrun(inp)
            elif st == 'swing':
                self._swing(inp)
            elif st == 'slam':
                self.vu = -SLAM_V
                self.vx *= 0.97
                self.vy *= 0.97
            else:
                self._air(inp)
            if self.state != 'climb':
                self._move(inp)
        if self.state not in ('ground', 'rail', 'bars', 'scale'):
            self.air_t += DT
            h = self.g * self.z
            if h > self.apex:
                self.apex = h
        if self.dead <= 0:
            self._triggers()

    # ------------------------------------------------------------- per state --
    def _accelerate(self, inp, top, acc):
        vx, vy = self.vx, self.vy
        sp = math.hypot(vx, vy)
        if inp.wx or inp.wy:
            want = max(top, sp - 3.0 * DT) if vx * inp.wx + vy * inp.wy > 0 else top
            tx, ty = inp.wx * want, inp.wy * want
            dx, dy = tx - vx, ty - vy
            d = math.hypot(dx, dy)
            m = acc * DT
            if d <= m:
                self.vx, self.vy = tx, ty
            else:
                self.vx, self.vy = vx + dx / d * m, vy + dy / d * m
            return True
        return False

    def _ground(self, inp, prev_ht):
        b = self.ground
        w = self.w
        # ride whatever we are standing on
        self.cx = self.cy = 0.0
        if b is not None:
            if b.motion:
                x0, y0, z0, c0, s0 = b.pose(prev_ht)
                x1, y1, z1, c1, s1 = b.pose(w.ht)
                dx, dy = self.x - x0, self.y - y0
                lx, ly = dx * c0 + dy * s0, -dx * s0 + dy * c0
                nx, ny = x1 + lx * c1 - ly * s1, y1 + lx * s1 + ly * c1
                self.cx, self.cy = (nx - self.x) / DT, (ny - self.y) / DT
                self.x, self.y = nx, ny
                self.z += z1 - z0
            elif b.belt:
                self.cx, self.cy = b.c * b.belt, b.s * b.belt
                self.x += self.cx * DT
                self.y += self.cy * DT
            if b.collapse and b.i not in w.touched:
                w.touched[b.i] = w.ht
                self.ev('crack')
        top = self.top_speed(inp.sprint)
        if self.stumble > 0:
            top *= 0.55
        want_slide = inp.slide or (inp.slide_held and self.sliding)
        if want_slide and not self.sliding and self.speed > 4:
            self.sliding = True
            self.slide_t = SLIDE_T
            self.set_height(HALF_SLIDE)
            if self.slide_cd <= 0:
                sp = self.speed
                k = min(top + SLIDE_BOOST, sp + SLIDE_BOOST) / sp
                if k > 1:
                    self.vx *= k
                    self.vy *= k
                self.chain(0.10)
            self.slide_cd = 1.0
            self.ev('slide')
        if self.sliding:
            self.slide_t -= DT
            slope = 0.0
            if b is not None and b.sl:
                slope = -b.sl * (self.vx * b.c + self.vy * b.s) / max(1.0, self.speed)
            sp = self.speed
            f = (1.5 if self.slide_t > 0 else 14.0) - slope * G
            k = clamp((sp - f * DT) / sp, 0.0, 1.1) if sp > 0.1 else 0.0
            self.vx *= k
            self.vy *= k
            if inp.wx or inp.wy:          # gentle steering
                sp = self.speed
                self.vx += inp.wx * 14 * DT
                self.vy += inp.wy * 14 * DT
                s2 = self.speed or 1.0
                self.vx *= sp / s2
                self.vy *= sp / s2
            done = not inp.slide_held or self.speed < 3.5
            if done or self.slide_t < -0.6:
                if w.free(self.x, self.y, self.z + self.g * (HALF - HALF_SLIDE), HALF - 0.02):
                    self._unslide()
                elif self.speed < 6:      # never get stuck under a low ceiling
                    if inp.wx or inp.wy:
                        self.vx, self.vy = inp.wx * 6, inp.wy * 6
        elif not self._accelerate(inp, top, GROUND_ACC):
            sp = self.speed
            k = max(0.0, sp - GROUND_FRIC * DT) / sp if sp > 0.01 else 0.0
            self.vx *= k
            self.vy *= k
        self.vu = -1.0
        if self.buf > 0:
            self._jump()

    def _unslide(self):
        if self.sliding:
            self.sliding = False
            self.set_height(HALF)

    def _jump(self):
        self.buf = self.coy = 0.0
        if self.sliding:
            if not self.w.free(self.x, self.y, self.z + self.g * (HALF - HALF_SLIDE), HALF - 0.02):
                return
            sp = self.speed or 1.0
            k = min(MAX_SPEED, sp + SLIDEJUMP_BOOST) / sp
            self.vx *= k
            self.vy *= k
            self.vu = SLIDEJUMP_V
            self._unslide()
            self.chain(0.15)
            self.ev('slidejump')
        else:
            self.vu = JUMP_V
            self.ev('jump')
        self.vx += self.cx
        self.vy += self.cy
        self._leave_ground()
        self.jumped = True

    def _leave_ground(self):
        self.state = 'air'
        self.ground = None
        self.air_t = 0.0
        self.apex = self.g * self.z
        self.jumped = False

    def _air(self, inp):
        if self.buf > 0:
            if self.coy > 0:
                self._jump()
            elif self.wall_coy > 0 and self.wn and self._wall_jump(inp):
                pass
            elif self.djump > 0:
                self.djump -= 1
                self.buf = 0.0
                self.vu = DJUMP_V
                if inp.wx or inp.wy:     # a double jump can redirect momentum
                    sp = max(self.speed, 6.0)
                    self.vx = self.vx * 0.35 + inp.wx * sp * 0.65
                    self.vy = self.vy * 0.35 + inp.wy * sp * 0.65
                self.chain(0.05)
                self.jumped = True
                self.ev('djump')
        if inp.slide and self.can['slam'] and self.air_t > 0.12 and self.state == 'air':
            self.state = 'slam'
            self.slam_z = self.g * self.z
            self.vu = -SLAM_V
            self.vx *= 0.6
            self.vy *= 0.6
            self.ev('slam')
            return
        if self.jumped and not inp.held and self.vu > 4.0:
            self.vu -= 40.0 * DT         # short hop when Space is released early
        self.vu -= G * DT
        if self.vu < -38:
            self.vu = -38.0
        if not self._accelerate(inp, self.top_speed(inp.sprint), AIR_ACC):
            sp = self.speed
            if sp > 0.01:
                k = max(0.0, sp - 9.0 * DT) / sp
                self.vx *= k
                self.vy *= k
        wind = self.w.level.wind
        if wind:
            a = wind * math.sin(self.w.ht * 0.9)
            c = self.w.level.wind_dir
            self.vx += c[0] * a * DT
            self.vy += c[1] * a * DT

    # -- walls --
    def _probe_wall(self, reach):
        """Closest wall-run surface within reach: (box, nx, ny, distance, top above feet)."""
        best = None
        for b in self.w.near(self.x, self.y):
            if not b.run or not self.w.solid_now(b):
                continue
            cx, cy, cz, c, s = b.pose(self.w.ht)
            dx, dy = self.x - cx, self.y - cy
            lx, ly = dx * c + dy * s, -dx * s + dy * c
            qx, qy = clamp(lx, -b.hx, b.hx), clamp(ly, -b.hy, b.hy)
            ex, ey = lx - qx, ly - qy
            d = math.hypot(ex, ey)
            lz = self.g * (self.z - cz)
            if d > reach or d < 1e-6 or lz - self.H > b.hz - 0.3 or lz + self.H < -b.hz + 0.3:
                continue
            if best is None or d < best[3]:
                nx, ny = ex / d, ey / d
                best = (b, nx * c - ny * s, nx * s + ny * c, d, b.hz - (lz - self.H))
        return best

    def _try_wall(self, inp):
        """Called while airborne: start a wall run, or slide down the wall."""
        hit = self._probe_wall(RADIUS + 0.12)
        if not hit:
            return
        b, nx, ny, d, top = hit
        self.wn = (nx, ny)
        into = -(inp.wx * nx + inp.wy * ny)
        if self.can['walljump']:
            self.wall_coy = COYOTE
        if not self.can['wallrun']:
            return
        tx, ty = -ny, nx
        along = self.vx * tx + self.vy * ty
        if along < 0:
            tx, ty, along = -tx, -ty, -along
        again = b.i == self.last_wall and self.last_wall_t > 0
        if along > 5.0 and self.vu > -14 and into > -0.5 and not again and top > 0.8:
            self.state = 'wall'
            self.wall = b
            self.wall_t = 0.0
            self.vu = clamp(self.vu, 1.0, 5.0)
            self.refresh()
            self.trick = 0
            self._bank()
            self.chain(0.15)
            self.ev('wallrun')
        elif self.can['walljump'] and into > 0.3:
            if self.dashes == 0 or self.djump == 0:
                self.refresh()
            if self.vu < -WALLSLIDE_V:
                self.vu = -WALLSLIDE_V

    def _wallrun(self, inp):
        self.wall_t += DT
        hit = self._probe_wall(RADIUS + 0.35)
        if not hit or self.wall_t > WALL_MAX_T:
            self._leave_wall()
            return
        b, nx, ny, d, top = hit
        self.wn = (nx, ny)
        tx, ty = -ny, nx
        along = self.vx * tx + self.vy * ty
        if along < 0:
            tx, ty, along = -tx, -ty, -along
        away = inp.wx * nx + inp.wy * ny
        fwd = inp.wx * tx + inp.wy * ty
        if self.buf > 0:
            self.buf = 0.0
            along = min(along + 0.5, MAX_SPEED)
            self.vx = tx * along + nx * WALLRUN_OUT
            self.vy = ty * along + ny * WALLRUN_OUT
            if b.belt:
                self.vx += b.c * b.belt * 0.5
                self.vy += b.s * b.belt * 0.5
            self.vu = WALLRUN_JUMP_V
            self._leave_wall(False)
            self.jumped = True
            self.chain(0.15)
            self.ev('walljump')
            return
        if fwd < -0.5 or away > 0.8:
            self._leave_wall()
            return
        want = max(WALL_MIN, self.top_speed(True))
        along += clamp(want - along, -4 * DT, 40 * DT)
        self.vx = tx * along - nx * 1.5
        self.vy = ty * along - ny * 1.5
        if b.belt:
            self.x += b.c * b.belt * DT
            self.y += b.s * b.belt * DT
        self.vu -= (WALL_G if self.wall_t < WALL_T else WALL_G2) * DT

    def _leave_wall(self, coyote=True):
        self.last_wall = self.wall.i if self.wall else -1
        self.last_wall_t = 0.45
        self.wall = None
        self.state = 'air'
        self.air_t = 0.0
        self.apex = self.g * self.z
        if coyote:
            self.wall_coy = COYOTE

    def _wall_jump(self, inp):
        nx, ny = self.wn
        if not self.can['walljump'] and self.last_wall_t <= 0:
            return False
        self.buf = self.wall_coy = 0.0
        out = WALLJUMP_OUT if self.can['walljump'] else WALLRUN_OUT
        vn = self.vx * nx + self.vy * ny
        self.vx += nx * (out - vn)
        self.vy += ny * (out - vn)
        self.vu = WALLJUMP_V if self.can['walljump'] else WALLRUN_JUMP_V
        self.refresh()
        self.jumped = True
        self.chain(0.12)
        self.ev('walljump')
        return True

    # -- dash --
    def _start_dash(self, inp):
        dx, dy = inp.wx, inp.wy
        if not dx and not dy:
            dx, dy = math.cos(self.yaw), math.sin(self.yaw)
        if self.sliding:
            if not self.w.free(self.x, self.y, self.z + self.g * (HALF - HALF_SLIDE), HALF - 0.02):
                return
            self._unslide()
        self.dashes -= 1
        self.dash_cd = 0.45
        self.dash_t = DASH_T
        self.ddx, self.ddy = dx, dy
        self.pre_dash = self.speed
        self.state = 'dash'
        self.ground = None
        self.wall = None
        self.jumped = False
        self.chain(0.12)
        self.ev('dash')

    def _dash(self):
        self.dash_t -= DT
        self.vx, self.vy, self.vu = self.ddx * DASH_V, self.ddy * DASH_V, 0.0
        if self.dash_t <= 0:
            v = min(MAX_SPEED, max(self.pre_dash + 1.5, 13.0))
            self.vx, self.vy = self.ddx * v, self.ddy * v
            self.state = 'air'
            self.air_t = 0.13

    # -- grapple --
    def best_anchor(self, ax, ay, az=0.0):
        best = None
        for i, a in enumerate(self.w.anchors):
            dx, dy, dz = a[0] - self.x, a[1] - self.y, a[2] - self.z
            d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d > GRAPPLE_RANGE or d < 1.5 or dz * self.g < -1.0:
                continue
            h = math.hypot(dx, dy) or 1.0
            f = (dx * ax + dy * ay) / h if (ax or ay) else 1.0
            if f < 0.15 and h > 3.0:
                continue
            score = d - f * 8
            if best is None or score < best[0]:
                best = (score, i)
        return None if best is None else best[1]

    def _try_grapple(self, inp):
        if self.state == 'climb':
            return
        ax, ay = (inp.ax, inp.ay) if (inp.ax or inp.ay) else (math.cos(self.yaw), math.sin(self.yaw))
        i = self.best_anchor(ax, ay)
        if i is None:
            self.ev('nograpple')
            return
        if self.sliding:
            self._unslide()
        a = self.w.anchors[i]
        self.anchor = i
        self.rope0 = self.rope = max(GRAPPLE_MIN, math.dist(a, (self.x, self.y, self.z)))
        self.state = 'swing'
        self.ground = None
        self.wall = None
        self.rail = None
        self.trick = 0
        self.refresh()
        self.chain(0.18)
        self.ev('grapple')

    def _swing(self, inp):
        a = self.w.anchors[self.anchor]
        jump = self.buf > 0
        if not inp.grap or jump:
            self.buf = 0.0
            self.state = 'air'
            self.anchor = None
            self.air_t = 0.0
            self.apex = self.g * self.z
            k = 1.12
            self.vx *= k
            self.vy *= k
            self.vu = max(self.vu * 1.05, 0.0) + 4.5
            self.jumped = False
            self.refresh()
            self.chain(0.12)
            self.ev('release')
            return
        if self.rope > max(GRAPPLE_MIN, self.rope0 * 0.72):
            self.rope -= 7.0 * DT
        self.vu -= G * 0.85 * DT
        if inp.wx or inp.wy:
            self.vx += inp.wx * 13 * DT
            self.vy += inp.wy * 13 * DT
        dx, dy, dz = self.x - a[0], self.y - a[1], self.z - a[2]
        d = math.sqrt(dx * dx + dy * dy + dz * dz) or 1.0
        if d > self.rope:
            nx, ny, nz = dx / d, dy / d, dz / d
            vz = self.vu * self.g
            vr = self.vx * nx + self.vy * ny + vz * nz
            pull = min(self.rope - d, 0.0) * 8.0     # ease onto the rope, no snap
            corr = max(0.0, vr) - max(pull, -9.0)
            if vr > pull:
                self.vx -= nx * corr
                self.vy -= ny * corr
                self.vu -= nz * corr * self.g
        sp = math.sqrt(self.vx ** 2 + self.vy ** 2 + self.vu ** 2)
        if sp > MAX_SPEED * 0.8:
            k = MAX_SPEED * 0.8 / sp
            self.vx *= k
            self.vy *= k
            self.vu *= k

    # -- rails --
    def _try_rail(self):
        if not self.can['rail'] or self.vu > 6.0:
            return
        f = self.feet
        for k, r in enumerate(self.w.rails):
            if r.hang or k == self.rail_last and self.rail_cd > 0:
                continue
            hit = r.nearest(self.x, self.y, f)
            if hit and hit[0] < RAIL_SNAP and hit[1] < r.length - 0.6:
                p, d = r.at(hit[1])
                h = math.hypot(d[0], d[1]) or 1.0
                v = (self.vx * d[0] + self.vy * d[1]) / h
                if v < -2:           # rails run one way
                    continue
                if self.sliding:
                    self._unslide()
                self._bank()
                self.rail = k
                self.rail_s = hit[1]
                self.rail_v = clamp(v, RAIL_MIN, RAIL_MAX)
                self.state = 'rail'
                self.ground = None
                self.refresh()
                self.chain(0.15)
                self.ev('rail')
                return

    def _grind(self, inp):
        r = self.w.rails[self.rail]
        p, d = r.at(self.rail_s)
        self.rail_v += (-d[2] * G * 0.55 + (3.0 if (inp.wx * d[0] + inp.wy * d[1]) > 0.3 else -1.0)) * DT
        self.rail_v = clamp(self.rail_v, RAIL_MIN, RAIL_MAX if d[2] < 0 else max(RAIL_MIN, min(self.rail_v, RAIL_MAX)))
        self.rail_s += self.rail_v * DT
        p, d = r.at(self.rail_s)
        h = math.hypot(d[0], d[1]) or 1.0
        fx, fy = d[0] / h, d[1] / h
        self.x, self.y = p[0], p[1]
        self.z = p[2] + self.g * self.H
        self.vx, self.vy, self.vu = d[0] * self.rail_v, d[1] * self.rail_v, d[2] * self.rail_v * self.g
        off = self.rail_s >= r.length - 0.05
        if self.buf > 0 or off:
            self.state = 'air'
            self.rail_last, self.rail_cd = self.rail, 0.5
            self.rail = None
            self.air_t = 0.0
            self.apex = self.g * self.z
            if off and self.buf <= 0:
                self.vu = max(self.vu, 0.0) + 6.0
                self.ev('railoff')
            else:
                self.buf = 0.0
                lean = -inp.wx * fy + inp.wy * fx
                if abs(lean) > 0.25:
                    k = RAIL_LEAN * (1 if lean > 0 else -1)
                    self.vx += -fy * k
                    self.vy += fx * k
                self.vu = max(0.0, self.vu) * 0.4 + RAIL_JUMP_V
                self.jumped = True
                self.chain(0.08)
                self.ev('jump')
        for b in self.w.near(self.x, self.y):
            if b.kind == 'kill' and self._touch_kill(b):
                self.die('hazard')
                return

    # -- monkey bars --
    def _try_bars(self):
        """Catch a row of bars with both hands, at any speed and from either side."""
        if self.vu > 5.5 or self.g < 0:
            return
        for k, r in enumerate(self.w.rails):
            if not r.hang or k == self.rail_last and self.rail_cd > 0:
                continue
            hit = r.nearest(self.x, self.y, self.z + HANG)
            if hit and hit[0] < BARS_SNAP and 0.05 < hit[1] < r.length - 0.6:
                p, d = r.at(hit[1])
                if self.sliding:
                    self._unslide()
                self._bank()
                self.rail = k
                self.rail_s = hit[1]
                self.rail_v = clamp(self.vx * d[0] + self.vy * d[1], -BARS_MAX, BARS_MAX)
                self.state = 'bars'
                self.ground = None
                self.refresh()
                self.chain(0.18)
                self.ev('bars')
                return

    def _bars(self, inp):
        """Swing hand over hand. Letting go at the end flings you on."""
        r = self.w.rails[self.rail]
        p, d = r.at(self.rail_s)
        want = (inp.wx * d[0] + inp.wy * d[1]) * (BARS_V + 1.5 * self.mom)
        k = 5.0 if abs(self.rail_v) > abs(want) and self.rail_v * want > 0 else 30.0
        self.rail_v += clamp(want - self.rail_v, -k * DT, k * DT)
        self.rail_v = clamp(self.rail_v - d[2] * G * 0.25 * DT, -BARS_MAX, BARS_MAX)
        self.rail_s += self.rail_v * DT
        off = self.rail_s >= r.length - 0.05 and self.rail_v > 0
        if self.rail_s <= 0.05 and self.rail_v < 0:      # the near end is a stop, not a drop
            self.rail_s, self.rail_v = 0.05, 0.0
        p, d = r.at(self.rail_s)
        self.x, self.y, self.z = p[0], p[1], p[2] - HANG
        self.vx, self.vy, self.vu = d[0] * self.rail_v, d[1] * self.rail_v, 0.0
        if off or self.buf > 0 or inp.slide:
            self.state = 'air'
            self.rail_last, self.rail_cd = self.rail, 0.5
            self.rail = None
            self.air_t = 0.0
            self.apex = self.z
            self.jumped = False
            sp = self.speed
            if inp.slide and self.buf <= 0 and not off:
                self.ev('barsdrop')
            else:
                if sp > 1:
                    b = min(sp + FLING_BOOST, MAX_SPEED) / sp
                    self.vx *= b
                    self.vy *= b
                self.vu = BARS_JUMP_V if self.buf > 0 else FLING_V
                self.buf = 0.0
                self.chain(0.12)
                self.ev('fling')
        for b in self.w.near(self.x, self.y):
            if b.kind == 'kill' and self._touch_kill(b):
                self.die('hazard')
                return

    # -- wall climbing --
    def _try_scale(self, inp, nx, ny, top, b):
        """Run up a wall with holds on it, then keep climbing."""
        if b.kind != 'climb' or top <= CLIMB or -(inp.wx * nx + inp.wy * ny) < 0.35 or self.vu < -30:
            return False
        if self.sliding:
            self._unslide()
        self._bank()
        self.trick = 0
        self.scale_v = max(SCALE_RUN if self.state == 'ground' else SCALE_V + 2.0, self.vu)
        self.state = 'scale'
        self.ground = None
        self.wall = b
        self.wn = (nx, ny)
        self.vx = self.vy = self.vu = 0.0
        self.refresh()
        self.chain(0.15)
        self.ev('scale')
        return True

    def _scale(self, inp):
        b = self.wall
        nx, ny = self.wn
        up = -(inp.wx * nx + inp.wy * ny)
        side = -inp.wx * ny + inp.wy * nx
        if self.buf > 0:
            self.buf = 0.0
            if up > -0.3 and abs(side) < 0.75:   # leap for a higher hold
                self.scale_v = max(self.scale_v, 0.0) * 0.3 + LEAP_V
                self.chain(0.05)
                self.ev('leap')
            else:                                # or kick off
                self.vx, self.vy = nx * WALLJUMP_OUT - ny * side * 6, ny * WALLJUMP_OUT + nx * side * 6
                self.vu = WALLJUMP_V
                self._leave_wall(False)
                self.jumped = True
                self.chain(0.12)
                self.ev('walljump')
                return
        elif inp.slide:
            self.vx, self.vy, self.vu = nx * 3, ny * 3, 0.0
            self._leave_wall(False)
            return
        want = up * SCALE_V if abs(up) > 0.3 else 0.0
        self.scale_v += clamp(want - self.scale_v, -16 * DT, 45 * DT)
        self.vx, self.vy, self.vu = -ny * side * SCALE_SIDE, nx * side * SCALE_SIDE, self.scale_v
        self.x += self.vx * DT
        self.y += self.vy * DT
        self.z += self.vu * DT * self.g
        # stay on the face
        cx, cy, cz, c, s = b.pose(self.w.ht)
        dx, dy = self.x - cx, self.y - cy
        lx, ly = dx * c + dy * s, -dx * s + dy * c
        mx, my = nx * c + ny * s, -nx * s + ny * c
        if abs(mx) > 0.5:
            lx = (b.hx + RADIUS) * (1 if mx > 0 else -1)
            ly = clamp(ly, -b.hy, b.hy)
        else:
            ly = (b.hy + RADIUS) * (1 if my > 0 else -1)
            lx = clamp(lx, -b.hx, b.hx)
        self.x, self.y = cx + lx * c - ly * s, cy + lx * s + ly * c
        lz = self.g * (self.z - cz)
        top = b.hz - (lz - self.H)
        for k in self.w.near(self.x, self.y):
            if k.kind == 'kill' and self._touch_kill(k):
                self.die('hazard')
                return
        if top < CLIMB - 0.25 and self.scale_v > 0:
            # over the lip at a run
            z = self.z + self.g * (top + 0.05)
            t = (self.x - nx * (RADIUS + 0.75), self.y - ny * (RADIUS + 0.75), z)
            if self.w.free(t[0], t[1], z, self.H - 0.03):
                self.climb = [0.0, (self.x, self.y, self.z), t, -nx * 10.0, -ny * 10.0]
                self.state = 'climb'
                self.wall = None
                self.chain(0.12)
                self.ev('mantle')
            else:
                self.scale_v = 0.0
        elif lz + self.H < -b.hz + 0.2:
            self._leave_wall(False)
        elif self.scale_v < 0:
            q = self.w.raycast((self.x + nx * 0.1, self.y + ny * 0.1, self.z), (0.0, 0.0, -float(self.g)), 1.2, 0.0)
            if q < self.H + 0.05:
                self._leave_wall(False)

    # -- vault / mantle --
    def _climb(self):
        c = self.climb
        c[0] += DT / CLIMB_T
        u = min(1.0, c[0])
        a, b = c[1], c[2]
        up = min(1.0, u * 1.5)
        self.x = a[0] + (b[0] - a[0]) * u
        self.y = a[1] + (b[1] - a[1]) * u
        self.z = a[2] + (b[2] - a[2]) * up
        for k in self.w.near(self.x, self.y):
            if k.kind == 'kill' and self._touch_kill(k):
                self.die('hazard')
                return
        if u >= 1.0:
            self.vx, self.vy, self.vu = c[3], c[4], 0.0
            self.climb = None
            self.state = 'air'
            self.coy = COYOTE
            self.air_t = 0.0
            self.apex = self.g * self.z

    def _try_climb(self, inp, nx, ny, top, b, vin):
        """Run into something waist high and go over it without losing speed."""
        if not (STEP * 0.5 < top <= CLIMB) or b.kind == 'phase':
            return False
        if -(inp.wx * nx + inp.wy * ny) < 0.35 or self.vu > 7.0:
            return False
        tx, ty = self.x - nx * (RADIUS + 0.55), self.y - ny * (RADIUS + 0.55)
        tz = self.z + self.g * (top + 0.05)
        H = self.H
        if self.sliding:
            return False
        if not self.w.free(tx, ty, tz, H - 0.03) or not self.w.free(self.x, self.y, tz, H - 0.03, 0.2):
            return False
        sp = max(math.hypot(*vin), 6.0)
        fx, fy = (vin[0] / sp, vin[1] / sp) if math.hypot(*vin) > 3 else (-nx, -ny)
        was_ground = self.state == 'ground'
        if was_ground:
            sp = min(sp + 0.8, MAX_SPEED)
            self.chain(0.12)
        self.climb = [0.0, (self.x, self.y, self.z), (tx, ty, tz), fx * sp, fy * sp]
        self.state = 'climb'
        self.ground = None
        self.refresh()
        self.ev('vault' if was_ground else 'mantle')
        return True

    # ------------------------------------------------------ move and collide --
    def _move(self, inp):
        was = self.state
        dist = math.sqrt(self.vx ** 2 + self.vy ** 2 + self.vu ** 2) * DT
        n = 1 + int(dist / 0.3)
        h = DT / n
        support = None
        for _ in range(n):
            vin = (self.vx, self.vy)
            self.x += self.vx * h
            self.y += self.vy * h
            self.z += self.vu * h * self.g
            side = None
            for b in self.w.near(self.x, self.y):
                if not self.w.solid_now(b):
                    continue
                if b.kind == 'kill':
                    if self._touch_kill(b):
                        self.die('hazard')
                        return
                    continue
                hit = self._collide(b)
                if hit == 'floor':
                    support = b
                elif hit:
                    side = hit
            if side:
                nx, ny, top, impact, b = side
                if self.state in ('ground', 'air', 'dash') and self._try_scale(inp, nx, ny, top, b):
                    return
                if self.state in ('ground', 'air', 'wall', 'dash') and self._try_climb(inp, nx, ny, top, b, vin):
                    return
                if impact > 7.5 and self.state == 'ground':
                    self.fumble(0.3)
                    self.ev('bonk')
                if self.state == 'dash' and impact > 10:
                    self.dash_t = min(self.dash_t, 0.02)
                    self.pre_dash = 0.0
            if support is not None:
                break
        if support is not None:
            self._land(support, was)
            if self.dead > 0:
                return
        elif self.state == 'ground':
            # follow slopes and small steps down, otherwise walk off the edge
            if not self._stick():
                self.vx += self.cx
                self.vy += self.cy
                keep = self.sliding
                if keep and self.w.free(self.x, self.y, self.z + self.g * (HALF - HALF_SLIDE), HALF - 0.02):
                    self._unslide()
                self._leave_ground()
                self.vu = 0.0
                self.coy = COYOTE
        if self.state == 'air':
            self._try_wall(inp)
        if self.state in ('air', 'dash'):
            self._try_rail()
        if self.state in ('air', 'dash'):
            self._try_bars()
        if self.sliding and self.state == 'air':
            if self.w.free(self.x, self.y, self.z + self.g * (HALF - HALF_SLIDE), HALF - 0.02):
                self._unslide()

    def _stick(self):
        z0 = self.z
        self.z -= self.g * 0.42
        for b in self.w.near(self.x, self.y):
            if b.kind != 'kill' and self.w.solid_now(b) and self._collide(b, True) == 'floor':
                self._ground_on(b)
                return True
        self.z = z0
        return False

    def _touch_kill(self, b):
        if not self.w.solid_now(b):
            return False
        cx, cy, cz, c, s = b.pose(self.w.ht)
        dx, dy = self.x - cx, self.y - cy
        lx, ly = dx * c + dy * s, -dx * s + dy * c
        ex, ey = max(0.0, abs(lx) - b.hx), max(0.0, abs(ly) - b.hy)
        # hazards are a little kinder than they look
        return ex * ex + ey * ey < (RADIUS * 0.6) ** 2 and abs(self.z - cz) < b.hz + self.H - 0.12

    def _collide(self, b, floor_only=False):
        """Capsule vs (yawed, optionally sheared) box. Returns None, 'floor' or a side hit."""
        cx, cy, cz, c, s = b.pose(self.w.ht) if b.motion else (b.x, b.y, b.z, b.c, b.s)
        dx, dy = self.x - cx, self.y - cy
        lx, ly = dx * c + dy * s, -dx * s + dy * c
        hx, hy, hz = b.hx, b.hy, b.hz
        r = RADIUS
        if abs(lx) >= hx + r or abs(ly) >= hy + r:
            return None
        if b.kind == 'phase' and self.can['phase'] and self.state == 'dash':
            return None
        qx, qy = clamp(lx, -hx, hx), clamp(ly, -hy, hy)
        if b.sl:
            cz += b.sl * qx
        g = self.g
        lz = g * (self.z - cz)
        feet, head = lz - self.H, lz + self.H
        if feet >= hz or head <= -hz:
            return None
        ex, ey = lx - qx, ly - qy
        d2 = ex * ex + ey * ey
        if d2 >= r * r:
            return None
        if self.vu <= 0.01 and feet >= hz - STEP and b.kind != 'phase':
            self.z = cz + g * (hz + self.H)
            return 'floor'
        if floor_only:
            return None
        over = head + hz                      # how far the head is inside from below
        if self.vu > 0 and over < 0.45 and d2 < (r * 0.8) ** 2:
            self.z -= g * over
            self.vu = 0.0
            return None
        # rounded ends: the capsule is narrower near its caps
        depth = min(over, hz - feet)
        if depth < r:
            re2 = r * r - (r - depth) ** 2
            if d2 >= re2:
                return None
            r = math.sqrt(re2)
        if d2 > 1e-10:
            d = math.sqrt(d2)
            nx, ny, push = ex / d, ey / d, r - d
        else:
            px, py = hx - abs(lx), hy - abs(ly)
            if px < py:
                nx, ny, push = (1.0 if lx > 0 else -1.0), 0.0, px + r
            else:
                nx, ny, push = 0.0, (1.0 if ly > 0 else -1.0), py + r
        wx, wy = nx * c - ny * s, nx * s + ny * c
        self.x += wx * push
        self.y += wy * push
        vn = self.vx * wx + self.vy * wy
        if vn < 0:
            self.vx -= vn * wx
            self.vy -= vn * wy
        return wx, wy, hz - feet, -vn, b

    def _ground_on(self, b):
        self.ground = b
        self.state = 'ground'
        self.vu = -1.0
        self.wall = None

    def _land(self, b, was):
        fall = self.apex - self.g * self.z
        if b.kind in ('bounce', 'drum'):
            slam = was == 'slam'
            height = b.power
            if slam:
                height = max(height, bounce_height(self.slam_z - self.g * self.z, b.kind == 'drum'))
            self._bank()
            self._leave_ground()
            self.vu = math.sqrt(2 * G * height)
            self.refresh()
            self.chain(0.12)
            self.ev('bounce', height)
            return
        if b.kind == 'flip' and self.flip_cd <= 0:
            self._bank()
            if self.sliding:
                self._unslide()
            self.g = -self.g
            self.flip_cd = FLIP_CD
            self._leave_ground()
            self.vu = -6.0
            self.air_t = 0.0
            self.refresh()
            self.chain(0.15)
            self.ev('flip')
            return
        if was == 'slam':
            height = bounce_height(self.slam_z - self.g * self.z, False)
            self._leave_ground()
            self.vu = math.sqrt(2 * G * height)
            self.refresh()
            self.chain(0.08)
            self.ev('slamhit', height)
            return
        fresh = was != 'ground'
        if was == 'dash':
            if self.dash_t > 0:              # keep dashing along the floor
                self.vu = 0.0
                return
        self._ground_on(b)
        self.refresh()
        self.last_wall = -1
        if fresh:
            self.cx = self.cy = 0.0
            clean = self._bank()
            if clean is False:
                self.stumble = 0.45
                self.vx *= 0.5
                self.vy *= 0.5
                self.fumble(0.3)
                self.ev('badland')
            else:
                self.ev('land', max(0.0, fall))
            if b.collapse and b.i not in self.w.touched:
                self.w.touched[b.i] = self.w.ht
                self.ev('crack')

    # -------------------------------------------------------------- tricks --
    def _start_trick(self, inp):
        if self.trick:
            self.trick_t += DT
            if self.trick_t >= TRICKS[self.trick][2]:
                self.pending.append(self.trick)
                self.trick = 0
                self.ev('trick')
        if inp.trick and not self.trick and self.state == 'air' and self.air_t > 0.05:
            self.trick = inp.trick
            self.trick_t = 0.0
            self.ev('trickstart', inp.trick)

    def _bank(self):
        """Score finished tricks on touchdown. False means the landing was botched."""
        if self.trick:
            done = self.trick_t / TRICKS[self.trick][2]
            if done < 0.8:
                self.trick = 0
                self.pending = []
                return False
            self.pending.append(self.trick)
            self.trick = 0
        if not self.pending:
            return None
        for t in self.pending:
            rep = self.hist[-5:].count(t)
            gain = TRICKS[t][1] * 0.5 ** rep
            self.combo += 1
            self.combo_t = 5.0
            self.score += int(gain * (1 + 0.25 * (self.combo - 1)))
            self.best_combo = max(self.best_combo, self.combo)
            self.hist.append(t)
            del self.hist[:-8]
            self.mom = min(1.0, self.mom + 0.25 * 0.5 ** rep)
            self.add_flow(0.28 * 0.5 ** rep + 0.02 * self.combo)
            sp = self.speed
            if sp > 1:
                k = (sp + 1.5 * 0.5 ** rep) / sp
                if sp * k < 20:
                    self.vx *= k
                    self.vy *= k
        self.pending = []
        self.ev('clean', self.combo)
        return True

    # ------------------------------------------------------------ triggers --
    def _find_progress(self, full=False):
        path = self.w.path
        a = 0 if full else max(0, self.prog - 3)
        b = len(path) - 1 if full else min(len(path) - 1, self.prog + 14)
        best = None
        for i in range(a, b):
            p, q = path[i], path[i + 1]
            dx, dy, dz = q[0] - p[0], q[1] - p[1], q[2] - p[2]
            L2 = dx * dx + dy * dy + dz * dz or 1.0
            u = clamp(((self.x - p[0]) * dx + (self.y - p[1]) * dy + (self.z - p[2]) * dz) / L2, 0.0, 1.0)
            d = (self.x - p[0] - dx * u) ** 2 + (self.y - p[1] - dy * u) ** 2 + ((self.z - p[2] - dz * u) * 0.6) ** 2
            if best is None or d < best[0] - 1e-6:
                best = (d, i, self.w.ps[i] + u * (self.w.ps[i + 1] - self.w.ps[i]))
        self.prog, self.prog_s = best[1], best[2]

    def _triggers(self):
        w = self.w
        if self.tick % 4 == 0:
            self._find_progress()
        i = self.prog
        zs = [p[2] for p in w.path[max(0, i - 2):i + 6]]
        if self.z < min(zs) - 13 or self.z > max(zs) + 32:
            self.die('fall')
            return
        lv = w.level
        if lv.chase:
            if lv.chase['kind'] == 'lava':
                if self.z - HALF < w.lava_z():
                    self.die('lava')
                    return
            elif w.chase_s() > self.prog_s:
                self.die('caught')
                return
        for k in range(self.cp + 1, len(w.cps)):
            c = w.cps[k]['pos']
            if abs(self.x - c[0]) < 4.5 and abs(self.y - c[1]) < 4.5 and \
                    math.hypot(self.x - c[0], self.y - c[1]) < w.cps[k]['r'] and -1 < self.z - c[2] < 6:
                self.cp = k
                self.ev('checkpoint', k)
                break
        gp = lv.gem
        if not self.gem and gp and (self.x - gp[0]) ** 2 + (self.y - gp[1]) ** 2 + (self.z - gp[2]) ** 2 < 2.4:
            self.gem = True
            self.ev('gem')
        f = w.finish
        if math.hypot(self.x - f[0], self.y - f[1]) < 3.6 and -1 < self.z - f[2] < 7:
            self.finished = True
            self.ev('finish')
