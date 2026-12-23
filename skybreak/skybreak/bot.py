"""A bot that finishes levels through the real physics, using only player inputs.

Each leg of a route is attempted with a list of timing variations (when to go, when to
double jump ...). The first one that survives is kept; dead ends backtrack a few legs.
"""
import math
try:
    from . import physics as P
except ImportError:
    import physics as P

G, DT = P.G, P.DT


def pt(q, w):
    """Resolve a route point; points on moving boxes are stored in the box's frame."""
    if len(q) < 4 or q[3] is None:
        return q[0], q[1], q[2]
    x, y, z, c, s = q[3].pose(w.ht)
    if q[3].motion[0] == 'spin':
        c, s = q[3].c, q[3].s
    return x + q[0] * c - q[1] * s, y + q[0] * s + q[1] * c, z + q[2]


class Bot:
    def __init__(self, pl, rec=None):
        self.p = pl
        self.i = P.Inp()
        self.t = 0
        self.rec = rec

    def step(self):
        p, i = self.p, self.i
        p.events.clear()
        if self.rec is not None:            # raw inputs, so the run can be replayed exactly
            self.rec.append(tuple(getattr(i, k) for k in P.Inp.__slots__))
        p.step(i)
        i.jump = i.slide = i.dash = i.slow = False
        i.held = True
        self.t += 1
        return p.dead <= 0

    def toward(self, x, y, on=1.0):
        dx, dy = x - self.p.x, y - self.p.y
        d = math.hypot(dx, dy)
        if d < 0.05 or not on:
            self.i.wx = self.i.wy = 0.0
        else:
            self.i.wx, self.i.wy = dx / d * on, dy / d * on
        return d

    def wait(self, hold, secs):
        """Stand near a point, adjusting like a player would."""
        for _ in range(int(secs / DT)):
            x, y, z = pt(hold, self.p.w)
            d = math.hypot(x - self.p.x, y - self.p.y)
            self.i.sprint = d > 3
            self.toward(x, y, 1.0 if d > (0.25 if self.p.speed < 1 else self.p.speed ** 2 / 90 + 0.2) else 0)
            if not self.step():
                return False
        self.i.sprint = True
        return True

    def run_to(self, q, limit=8.0, near=0.5, land_ok=False):
        """Run until the point is reached or passed."""
        x, y, z = pt(q, self.p.w)
        d0 = (x - self.p.x, y - self.p.y)
        L = math.hypot(*d0)
        if L < near:
            return True
        ux, uy = d0[0] / L, d0[1] / L
        for _ in range(int(limit / DT)):
            x, y, z = pt(q, self.p.w)
            left = (x - self.p.x) * ux + (y - self.p.y) * uy
            if left <= 0.05 or self.p.finished:
                return True
            # correct drift across the line before following it
            off = -(x - self.p.x) * uy + (y - self.p.y) * ux
            aim = max(1.5, min(left, abs(off) * 2 + 1.5))
            self.toward(self.p.x + ux * aim - uy * off, self.p.y + uy * aim + ux * off)
            if not self.step():
                return False
        return False

    def eta(self, z):
        p = self.p
        h = p.g * (p.feet - z)
        q = p.vu * p.vu + 2 * G * h
        return None if q < 0 else (p.vu + math.sqrt(q)) / G

    def steer(self, land, reverse=True):
        """Air control: arrive at the landing point exactly when the feet do."""
        x, y, z = land[:3]
        p = self.p
        dx, dy = x - p.x, y - p.y
        d = math.hypot(dx, dy) or 1e-6
        T = self.eta(z)
        T = max(T or 0.12, 0.05)
        need = d / T
        ux, uy = dx / d, dy / d
        v = p.vx * ux + p.vy * uy
        side = -p.vx * uy + p.vy * ux
        if v > need + 1.2:
            a = -1.0 if reverse and v > need + 2.5 else 0.0
        else:
            a = 1.0
        s = max(-1.0, min(1.0, -side * 0.6))
        wx, wy = ux * a - uy * s, uy * a + ux * s
        n = math.hypot(wx, wy)
        self.i.wx, self.i.wy = (wx / n, wy / n) if n > 0.2 else (0.0, 0.0)
        return need, v, T

    def landed(self, q, tol):
        p = self.p
        if p.state != 'ground':
            return False
        x, y, z = pt(q, p.w)
        if len(q) > 3 and q[3] is not None:
            return p.ground is q[3] or abs(p.feet - z) < 0.8 and math.hypot(x - p.x, y - p.y) < max(tol)
        return abs(p.feet - z) < 0.7 and math.hypot(x - p.x, y - p.y) < max(tol) * 0.75 + 0.6

    def fly(self, land, tol, dj=-1.0, dash=True, limit=5.0, gate=None):
        """Everything after takeoff: steer, double jump and dash only when needed."""
        p = self.p
        used_gate = gate is None
        for k in range(int(limit / DT)):
            x, y, z = pt(land, p.w)
            if self.landed(land, tol):
                return True
            if k > 3 and p.state == 'ground':
                return False
            if p.state in ('climb',):
                self.i.wx, self.i.wy = self.i.wx, self.i.wy
            elif p.state == 'air':
                need, v, T = self.steer((x, y, z))
                short = self.eta(z) is None or need > max(v, P.SPRINT * 0.95) + 0.3
                if not used_gate:
                    gx, gy, _ = pt(gate, p.w)
                    self.toward(x, y)
                    if p.djump and p.vu < dj and p.vu < -1:
                        self.i.jump = True
                    if math.hypot(gx - p.x, gy - p.y) < 1.1 or (gx - p.x) * p.vx + (gy - p.y) * p.vy < 0:
                        if p.dashes:
                            self.i.dash = True
                        used_gate = True
                elif short and p.djump and p.vu < dj:
                    self.i.jump = True
                elif short and dash and p.can['dash'] and p.dashes and not p.djump and p.vu < dj:
                    self.toward(x, y)
                    self.i.dash = True
            elif p.state == 'wall':
                self.steer((x, y, z))
            if any(e[0] in ('bounce', 'slamhit') for e in p.events) or p.g * (p.feet - z) < -6:
                return False
            if not self.step():
                return False
        return False


def attempt(pl, leg, prm, rec=None):
    seg, kind, a, kw = leg
    b = Bot(pl, rec)
    p, w, inp = pl, pl.w, b.i
    delay = prm.get('delay', 0.0)
    if kw.get('hold') is not None and delay > 0:
        if not b.wait(kw['hold'], 0.5 + delay):
            return False
    elif delay > 0:
        here = (p.x, p.y, p.feet, None)
        if p.ground is not None and p.ground.motion and p.ground.motion[0] in ('sin', 'orbit'):
            here = (0.0, 0.0, 0.0, p.ground)
        elif prm.get('home'):
            here = prm['home']
        if not b.wait(here, delay):
            return False
    if prm.get('slow'):
        inp.slow = True

    if kind == 'run':
        if not b.run_to(a[0], near=0.6):
            return False
        # settle if we are still coming down from something
        for _ in range(90):
            if p.state == 'ground' or kw.get('finish') and p.finished:
                return True
            if not b.step():
                return False
        return False

    if kind == 'slide':
        if not b.run_to(a[0], near=0.1):
            return False
        x, y, z = pt(a[1], w)
        inp.slide = True
        for _ in range(150):
            inp.slide_held = True
            d = b.toward(x, y)
            if p.sliding and d < 0.5 or (x - p.x) * p.vx + (y - p.y) * p.vy < 0 and d < 3:
                break
            if not p.sliding and p.state == 'ground':
                inp.slide = True
            if not b.step():
                return False
        else:
            return False
        inp.slide_held = False
        for _ in range(4):
            if not b.step():
                return False
        return not p.sliding

    if kind == 'over':
        if not b.run_to(a[0], near=0.1):
            return False
        x, y, z = pt(a[1], w)
        inp.jump = True
        for k in range(120):
            b.toward(x, y)
            inp.held = k < prm.get('hop', 8)
            d = math.hypot(x - p.x, y - p.y)
            if (d < 1.0 or (x - p.x) * p.vx + (y - p.y) * p.vy < 0) and p.state == 'ground' and k > 10:
                return True
            if d < 1.0 or (x - p.x) * p.vx + (y - p.y) * p.vy < 0:
                inp.wx = inp.wy = 0
            if not b.step():
                return False
        return False

    if kind == 'jump':
        take, land = a
        early = prm.get('early', 0.0)
        x, y, z = pt(land, w)
        for k in range(400):
            tx, ty, tz = pt(take, w)
            x, y, z = pt(land, w)
            ux, uy = x - tx, y - ty
            L = math.hypot(ux, uy) or 1.0
            ux, uy = ux / L, uy / L
            left = (tx - p.x) * ux + (ty - p.y) * uy
            if left <= 0.1 + early:
                break
            off = -(tx - p.x) * uy + (ty - p.y) * ux
            b.toward(p.x + ux * max(1.0, min(left, 3)) - uy * off, p.y + uy * max(1.0, min(left, 3)) + ux * off)
            if not b.step():
                return False
            if k > 5 and p.state == 'air' and p.coy <= 0:
                break
        else:
            return False
        b.toward(x, y)
        inp.jump = True
        if not b.step():
            return False
        ok = b.fly(land, kw.get('tol', (4, 4)), prm.get('dj', -1.0), gate=kw.get('gate'))
        return ok

    if kind == 'wall':
        take, spots, land = a
        if not b.run_to(take, near=0.1):
            return False
        inp.jump = True
        b.toward(*spots[0][0][:2])
        if not b.step():
            return False
        k = 0
        for _ in range(900):
            if p.state == 'ground':
                return b.landed(land, kw['tol'])
            if k < len(spots):
                (ex, ey, ez), (qx, qy, qz), (nx, ny) = spots[k]
                fx, fy = qx - ex, qy - ey
                L = math.hypot(fx, fy)
                fx, fy = fx / L, fy / L
                if p.state == 'wall':
                    inp.wx, inp.wy = fx * 0.95 - nx * 0.3, fy * 0.95 - ny * 0.3
                    past = (qx - p.x) * fx + (qy - p.y) * fy
                    if past < prm.get('off', 0.0) or p.wall_t > 2.0:
                        inp.jump = True
                        inp.wx, inp.wy = fx * 0.8 + nx * 0.6, fy * 0.8 + ny * 0.6
                        k += 1
                else:
                    dx = -(p.x - ex) * nx - (p.y - ey) * ny     # lateral distance to the wall
                    m = min(1.0, max(0.25, dx * -0.35))
                    vx = fx + -nx * m
                    vy = fy + -ny * m
                    n = math.hypot(vx, vy)
                    inp.wx, inp.wy = vx / n, vy / n
                    if p.vu < -7 and p.djump and p.feet < ez - 1.2:
                        inp.jump = True
                if p.feet < ez - 7:
                    return False
            else:
                need, v, T = b.steer(pt(land, w))
                if (b.eta(land[2]) is None or need > max(v, 10.5) + 0.3) and p.vu < -2:
                    if p.djump:
                        inp.jump = True
                    elif p.dashes and p.can['dash']:
                        b.toward(land[0], land[1])
                        inp.dash = True
                if p.feet < land[2] - 6:
                    return False
            if not b.step():
                return False
            if any(e[0] == 'bounce' for e in p.events):
                return False
        return False

    if kind == 'flow':
        return _flow(b, a, kw, prm)

    if kind == 'shaft':
        base, (nx, ny), top, land = a
        if not b.run_to(base, near=0.5):
            return False
        side = 1 if prm.get('left', True) else -1
        out = (land[0] - base[0], land[1] - base[1])
        L = math.hypot(*out)
        out = (out[0] / L, out[1] / L)
        b.wait(base, 0.35)
        inp.jump = True
        cool = 0
        for _ in range(900):
            if b.landed(land, kw['tol']):
                return True
            cool -= 1
            fwd = (base[0] - p.x) * out[0] + (base[1] - p.y) * out[1]
            if p.feet > top + 0.15 or p.state == 'climb':
                b.toward(land[0], land[1])
                if p.feet < top + 0.6 and p.vu < 1 and p.djump and p.state == 'air':
                    inp.jump = True
            else:
                wx, wy = nx * side + out[0] * fwd * 0.3, ny * side + out[1] * fwd * 0.3
                n = math.hypot(wx, wy)
                inp.wx, inp.wy = wx / n, wy / n
                if p.state in ('air', 'wall') and p.wall_coy > 0 and p.wn and cool <= 0 and \
                        p.wn[0] * nx * side + p.wn[1] * ny * side < -0.5:
                    inp.jump = True
                    side = -side
                    cool = 8
                    inp.wx, inp.wy = nx * side, ny * side
                elif p.state == 'ground' and _ > 40:
                    inp.jump = True
            if not b.step():
                return False
        return False

    if kind == 'swing':
        take, ids, land = a
        if not b.run_to(take, near=0.1):
            return False
        inp.jump = True
        if not b.step():
            return False
        k = 0
        for _ in range(900):
            if p.state == 'ground':
                return b.landed(land, kw['tol'])
            if k < len(ids):
                A = w.anchors[ids[k]]
                b.toward(land[0], land[1])
                if p.state == 'swing':
                    if p.anchor != ids[k]:
                        return False
                    inp.grap = True
                    ux, uy = land[0] - A[0], land[1] - A[1]
                    L = math.hypot(ux, uy) or 1.0
                    past = ((p.x - A[0]) * ux + (p.y - A[1]) * uy) / L
                    if past > prm.get('rel', 4.5) and p.vu > 0 or past > 1 and p.vu > prm.get('relv', 7):
                        inp.grap = False
                        k += 1
                else:
                    dx, dy = A[0] - p.x, A[1] - p.y
                    inp.ax, inp.ay = _unit(dx, dy)
                    ready = math.dist(A, (p.x, p.y, p.z)) < P.GRAPPLE_RANGE - 0.5
                    inp.grap = ready and p.vu < prm.get('grab', 2.0) and p.best_anchor(inp.ax, inp.ay) == ids[k]
            else:
                inp.grap = False
                need, v, T = b.steer(pt(land, w))
                if (b.eta(land[2]) is None or need > max(v, 10.5) + 0.3) and p.vu < -2 and p.state == 'air':
                    if p.djump:
                        inp.jump = True
                    elif p.dashes and p.can['dash']:
                        b.toward(land[0], land[1])
                        inp.dash = True
            if p.feet < min(land[2], take[2]) - 9:
                return False
            if not b.step():
                return False
        return False

    if kind == 'rail':
        take, ids, land = a
        if not b.run_to(take, near=0.1):
            return False
        inp.jump = True
        r0 = w.rails[ids[0][0]]
        b.toward(*r0.at(1.5)[0][:2])
        if not b.step():
            return False
        k, on = 0, False
        for _ in range(1500):
            if p.state == 'ground':
                return b.landed(land, kw['tol'])
            if p.state == 'rail':
                if p.rail != ids[k][0]:
                    return False
                on = True
                q, d = w.rails[p.rail].at(p.rail_s + 0.5)
                inp.wx, inp.wy = _unit(d[0], d[1])
                leave = ids[k][1]
                if leave is not None and p.rail_s >= leave - prm.get('early', 0.0):
                    nr = w.rails[ids[k + 1][0]].at(2.0)[0]
                    b.toward(nr[0], nr[1])
                    c = -inp.wx * d[1] + inp.wy * d[0]
                    fx, fy = _unit(d[0], d[1])
                    s = 1 if (nr[0] - p.x) * -fy + (nr[1] - p.y) * fx > 0 else -1
                    inp.wx, inp.wy = _unit(fx * 0.8 - fy * s * 0.6, fy * 0.8 + fx * s * 0.6)
                    inp.jump = True
                    k += 1
                    on = False
            elif not on:
                r = w.rails[ids[k][0]]
                hit = min(((math.hypot(q[0] - p.x, q[1] - p.y), i) for i, q in enumerate(r.pts)))[1]
                T = b.eta(r.pts[hit][2]) or 0.3
                best = min(r.pts[:-1], key=lambda q: abs(math.hypot(q[0] - p.x, q[1] - p.y) - max(p.speed, 8) * T))
                if (r.pts[0][0] - p.x) ** 2 + (r.pts[0][1] - p.y) ** 2 > 0 and hit < 2 and \
                        math.hypot(best[0] - p.x, best[1] - p.y) < 2.0:
                    best = r.at(2.6)[0]
                need, v, T = b.steer(best, False)
                if p.feet < best[2] - 1 and p.djump and p.vu < -3 or need > 13 and p.vu < -3 and p.djump:
                    inp.jump = True
            else:
                need, v, T = b.steer(pt(land, w))
                if (b.eta(land[2]) is None or need > max(v, 10.5) + 0.3) and p.vu < -2 and p.djump:
                    inp.jump = True
            if p.feet < min(land[2], take[2]) - 14:
                return False
            if not b.step():
                return False
        return False

    if kind == 'slam':
        take, drum, land = a
        if not b.run_to(take, near=0.1):
            return False
        inp.jump = True
        b.toward(drum[0], drum[1])
        if not b.step():
            return False
        hit = False
        for _ in range(500):
            if p.state == 'ground':
                return hit and b.landed(land, kw['tol'])
            if not hit:
                need, v, T = b.steer(drum)
                if p.state == 'air':
                    d = math.hypot(drum[0] - p.x, drum[1] - p.y)
                    if d < 1.0 + prm.get('early', 0.0) and p.vu < 4:
                        inp.slide = True
                    elif p.vu < 1 and d > 2 and p.vu < prm.get('dj', -99) and p.djump:
                        inp.jump = True
                if any(e[0] == 'bounce' for e in p.events):
                    hit = True
            if hit:
                need, v, T = b.steer(pt(land, w))
                if (b.eta(land[2]) is None or need > max(v, 10.5) + 0.3) and p.vu < -1:
                    if p.djump:
                        inp.jump = True
                    elif p.dashes and p.can['dash']:
                        b.toward(land[0], land[1])
                        inp.dash = True
            if p.feet < drum[2] - 3:
                return False
            if not b.step():
                return False
        return False

    if kind == 'bounce':
        take, pads, land = a
        if not b.run_to(take, near=0.1):
            return False
        inp.jump = True
        b.toward(pads[0][0], pads[0][1])
        if not b.step():
            return False
        k = 0
        for _ in range(1200):
            if p.state == 'ground':
                return k >= len(pads) and b.landed(land, kw['tol'])
            if any(e[0] == 'bounce' for e in p.events):
                k += 1
                p.events.clear()
            q = pads[k] if k < len(pads) else pt(land, w)
            need, v, T = b.steer(q[:3])
            if p.state == 'air' and (b.eta(q[2]) is None or need > max(v, 10.5) + 0.4) and p.vu < -3:
                if p.djump:
                    inp.jump = True
                elif p.dashes and p.can['dash']:
                    b.toward(q[0], q[1])
                    inp.dash = True
            if p.feet < min(q[2], take[2]) - 6:
                return False
            if not b.step():
                return False
        return False

    if kind == 'flip':
        pad, land = a
        gg = kw['g']
        for k in range(300):
            b.toward(land[0], land[1])
            if p.g == gg and p.state == 'ground' and abs(p.feet - land[2]) < 0.7:
                return True
            if p.g == gg:
                b.steer(land[:3])
            if not b.step():
                return False
        return False

    if kind == 'phase':
        if not b.run_to(a[0], near=0.1):
            return False
        x, y, z = a[1][:3]
        for k in range(120):
            b.toward(x, y)
            if p.dash_cd <= 0 and p.dashes and k < 60 and p.state == 'ground' and \
                    math.hypot(x - p.x, y - p.y) > 2.8:
                inp.dash = True
            if p.state == 'ground' and math.hypot(x - p.x, y - p.y) < 1.4 or \
                    (x - p.x) * p.vx + (y - p.y) * p.vy < 0 and k > 5 and p.state == 'ground':
                return math.hypot(x - p.x, y - p.y) < 5
            if not b.step():
                return False
        return False

    if kind == 'hopwait':
        mid, end = a
        hop = prm.get('hop', 99)
        n = 0
        for q in (mid, end):
            x, y = q[0], q[1]
            for k in range(200):
                d = b.toward(x, y)
                if d < 0.7:
                    break
                n += 1
                if n == hop or n == prm.get('hop2', 999):
                    inp.jump = True
                if not b.step():
                    return False
            else:
                return False
        for _ in range(60):
            if p.state == 'ground':
                return True
            inp.wx = inp.wy = 0
            if not b.step():
                return False
        return False

    if kind == 'ride':
        take, boxes, land = a
        bx = boxes[prm.get('which', 0)]
        inp.jump = True
        started = False
        for k in range(60):
            x, y, z, _, _ = bx.pose(w.ht + (b.eta(bx.pose(w.ht)[2] + bx.hz) or 0.4) if p.state == 'air' else w.ht)
            b.steer((x, y, z + bx.hz)) if p.state == 'air' else b.toward(x, y)
            if p.state == 'ground' and p.ground is bx:
                started = True
                break
            if p.vu < -4 and p.djump and p.feet < z + bx.hz + 0.5:
                inp.jump = True
            if k > 10 and p.state == 'ground' and p.ground is not bx:
                return False
            if not b.step():
                return False
        if not started:
            return False
        for k in range(900):
            x, y, z, c, s = bx.pose(w.ht)
            f = (x - bx.x) * c + (y - bx.y) * s
            d = math.hypot(x - p.x, y - p.y)
            inp.sprint = False
            b.toward(x, y, 1.0 if d > 0.5 else 0.0)
            if p.state != 'ground':
                return False
            if f > bx.motion[1] * 0.72 and z > bx.z - 1.5:
                break
            if not b.step():
                return False
        inp.sprint = True
        b.toward(land[0], land[1])
        inp.jump = True
        if not b.step():
            return False
        return b.fly(land, kw['tol'])
    raise ValueError(kind)


def _flow(b, a, kw, prm):
    """Ride a whole line of walls, bars and climbs, handing over from one to the next."""
    take, spots, land = a
    p, w, inp = b.p, b.p.w, b.i
    if not b.run_to(take, near=0.1):
        return False
    if not kw.get('run'):
        inp.jump = True
        first = spots[0]
        q = w.rails[first[1]].at(1.5)[0] if first[0] == 'B' else first[1]
        b.toward(q[0], q[1])
        if not b.step():
            return False
    k, on, gone = 0, False, 0
    for _ in range(2400):
        last = k >= len(spots)
        if last and p.state == 'ground':
            if b.landed(land, kw['tol']):
                return True
            b.toward(land[0], land[1])
            gone += 1
            if gone > 90:
                return False
        elif last:
            need, v, T = b.steer(pt(land, w))
            if (b.eta(land[2]) is None or need > max(v, 10.5) + 0.3) and p.vu < -2 and p.djump and p.state == 'air':
                inp.jump = True
        elif spots[k][0] == 'B':
            r = w.rails[spots[k][1]]
            if p.state == 'bars' and p.rail == spots[k][1]:
                on = True
                q, d = r.at(p.rail_s + 0.5)
                inp.wx, inp.wy = _unit(d[0], d[1])
            elif on:
                k, on = k + 1, False
                continue
            elif p.state == 'ground':
                b.toward(*r.at(1.0)[0][:2])       # crossing the top of a climb: jump at the edge
                q = r.at(0.0)[0]
                if math.hypot(q[0] - p.x, q[1] - p.y) < 2.2:
                    inp.jump = True
            else:
                q, d = r.at(1.6 + prm.get('deep', 0.0))
                need, v, T = b.steer((q[0], q[1], q[2] - P.HANG - P.HALF))
                if p.vu < -1 and p.feet < q[2] - 3.2 and p.djump:
                    inp.jump = True
        elif spots[k][0] == 'W':
            _, (ex, ey, ez), (qx, qy, qz), (nx, ny) = spots[k]
            fx, fy = _unit(qx - ex, qy - ey)
            if p.state == 'wall':
                on = True
                inp.wx, inp.wy = fx * 0.95 - nx * 0.3, fy * 0.95 - ny * 0.3
                if (qx - p.x) * fx + (qy - p.y) * fy < prm.get('off', 0.0) or p.wall_t > 2.0:
                    inp.jump = True
                    inp.wx, inp.wy = fx * 0.8 + nx * 0.6, fy * 0.8 + ny * 0.6
                    k, on = k + 1, False
            elif on:
                return False
            elif p.state == 'ground':
                b.toward(ex, ey)
                if (ex - p.x) * fx + (ey - p.y) * fy < 4.2:
                    inp.jump = True
            else:
                m = min(1.0, max(0.25, (-(p.x - ex) * nx - (p.y - ey) * ny) * -0.35))
                m = max(m, prm.get('in', 0.6))
                inp.wx, inp.wy = _unit(fx - nx * m, fy - ny * m)
                if p.vu < -7 and p.djump and p.feet < ez - 1.2:
                    inp.jump = True
        else:
            _, q, (fx, fy), top = spots[k]
            if p.state == 'ground' and p.feet > top - 0.3:
                k += 1
                continue
            off = -(p.x - q[0]) * fy + (p.y - q[1]) * fx
            s = max(-0.5, min(0.5, -off * 0.6)) if p.state != 'scale' else 0.0
            inp.wx, inp.wy = _unit(fx - fy * s, fy + fx * s)
            if p.state == 'air' and p.vu < -4 and p.feet < q[2] - 0.5 and p.djump:
                inp.jump = True
        low = min(land[2], take[2]) - 9
        if p.feet < low or any(e[0] == 'bounce' for e in p.events):
            return False
        if not b.step():
            return False
    return False


def _unit(x, y):
    d = math.hypot(x, y) or 1.0
    return x / d, y / d


def variations(leg, lv):
    seg, kind, a, kw = leg
    dj = [-1.0, -5.0, 1.0, -8.0]
    if kind == 'jump':
        V = [dict(dj=v) for v in (dj if kw.get('moves') != 'single' else [-1.0, -5.0])]
        V += [dict(dj=v, delay=0.3) for v in dj] + [dict(dj=-1.0, early=e) for e in (0.4, 0.8, 1.2)]
        if kw.get('timed'):
            V += [dict(dj=v, delay=0.12 * i) for i in range(1, 46) for v in (-1.0,)]
            V += [dict(dj=v, delay=0.25 * i) for i in range(1, 24) for v in (-5.0, 1.0)]
        return V
    if kind == 'run':
        V = [{}, dict(delay=0.1)]
        if kw.get('timed'):
            s = kw.get('slow', False)
            V = [] if s else [{}]
            V += [dict(delay=0.1 * i + 0.01, slow=s) for i in range(0, 60)]
            if lv.n >= 81 and not s:
                V += [dict(delay=0.2 * i + 0.01, slow=True) for i in range(0, 30)]
        return V
    if kind == 'hopwait':
        return [dict(hop=h) for h in (99, 5, 15, 25)] + \
               [dict(delay=0.15 * i, hop=h) for i in range(1, 26) for h in (99, 1, 8, 16, 24, 32)]
    if kind == 'over':
        return [dict(hop=h) for h in (8, 14, 4, 40)] + [dict(hop=8, delay=0.2), dict(hop=30, delay=.4)]
    if kind == 'swing':
        return [dict(rel=r, relv=v, grab=g, delay=d) for d in (0, 0.3) for r in (4.5, 6.0, 3.0, 7.5)
                for v in (7, 9, 5, 12) for g in (2.0, 6.0, -2.0)]
    if kind == 'wall':
        return [dict(off=o, delay=d) for d in (0, 0.3) for o in (0.0, 1.0, -1.0, 2.0, 3.0)]
    if kind == 'flow':
        return [dict(off=o, deep=q, delay=d) for d in (0, 0.3) for o in (0.0, 1.0, -0.8, 2.0) for q in (0.0, 1.2)] + \
            [{'off': 0.5, 'in': i} for i in (0.3, 0.9)]
    if kind == 'shaft':
        return [dict(left=l, delay=d) for d in (0, 0.2) for l in (True, False)]
    if kind == 'rail':
        return [dict(early=e, delay=d) for d in (0, 0.3) for e in (0.0, 1.0, 2.0, 3.0, -0.8)]
    if kind == 'slam':
        return [dict(early=e, dj=j, delay=d) for d in (0, 0.3) for e in (0.0, 0.8, 1.5) for j in (-99, 0.0)]
    if kind == 'ride':
        return [dict(which=w, delay=0.25 * i) for i in range(0, 44) for w in range(4)]
    return [{}, dict(delay=0.2), dict(delay=0.4)]


def route(lv, risky=()):
    """Legs of the safe route, or with the given shortcuts swapped in."""
    legs, i = [], 0
    cuts = {c['leg0']: c for k, c in enumerate(lv.cuts) if risky == 'all' or k in risky}
    while i < len(lv.legs):
        if i in cuts:
            legs += cuts[i]['legs']
            i = cuts[i]['leg1']
            if i >= len(lv.legs):
                break
        legs.append(lv.legs[i])
        i += 1
    return legs


def solve(lv, legs, start_cp=0, max_back=60, depth=6, rec=None):
    """Play the legs in order. Returns a report dict."""
    w = P.World(lv)
    pl = P.Player(w)
    pl.cp = start_cp
    pl.spawn()
    for _ in range(12):
        pl.step(P.Inp())
    times, back, i = [], 0, 0
    stack = [None] * len(legs)
    snaps = [None] * (len(legs) + 1)
    snaps[0] = pl.snapshot()
    deepest = 0
    done = []
    while i < len(legs):
        if stack[i] is None:
            stack[i] = iter(variations(legs[i], lv))
        ok = False
        for prm in stack[i]:
            pl.restore(snaps[i])
            r = [] if rec is not None else None
            if attempt(pl, legs[i], prm, r):
                ok = True
                break
        if ok:
            snaps[i + 1] = pl.snapshot()
            done[i:] = [(pl.time, prm, r)]
            i += 1
            deepest = max(deepest, i)
            if i < len(legs):
                stack[i] = None
        else:
            back += 1
            if back > max_back or i == 0 or deepest - i >= depth:
                L = legs[deepest]
                return dict(ok=False, seg=L[0], kind=L[1], leg=deepest, times=[d[0] for d in done],
                            time=pl.time, why=getattr(pl, 'why', ''), pl=pl)
            stack[i] = None
            i -= 1
    if rec is not None:
        for d in done:
            rec += d[2]
    return dict(ok=True, times=[d[0] for d in done], time=pl.time, pl=pl, legs=legs)
