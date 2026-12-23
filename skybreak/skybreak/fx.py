"""Light-weight effects drawn straight on the GPU: particles, trails, rope, blob shadow."""
import math
import random
from collections import deque
import gpu
from gpu_extras.batch import batch_for_shader


class Batch:
    """Coloured triangles collected in Python and drawn in one call."""
    def __init__(self):
        self.p, self.c = [], []

    def tri(self, a, b, c, ca, cb=None, cc=None):
        self.p += (a, b, c)
        self.c += (ca, cb or ca, cc or ca)

    def quad(self, a, b, c, d, ca, cb=None, cc=None, cd=None):
        cb, cc, cd = cb or ca, cc or ca, cd or ca
        self.p += (a, b, c, a, c, d)
        self.c += (ca, cb, cc, ca, cc, cd)

    def draw(self):
        if self.p:
            sh = gpu.shader.from_builtin('SMOOTH_COLOR')
            batch_for_shader(sh, 'TRIS', {'pos': self.p, 'color': self.c}).draw(sh)


class Effects:
    def __init__(self):
        self.parts = []
        self.trail = deque(maxlen=34)
        self.rope = None
        self.shadow = None
        self.lines = 0.0

    def clear(self):
        self.parts.clear()
        self.trail.clear()
        self.rope = self.shadow = None

    def burst(self, pos, n, col, speed=3.0, up=2.0, size=.09, life=.5, grav=9.0, vel=(0, 0, 0), spread=.25):
        for _ in range(n):
            a, r = random.uniform(0, math.tau), random.uniform(.2, 1) * speed
            self.parts.append([pos[0] + random.uniform(-spread, spread), pos[1] + random.uniform(-spread, spread), pos[2],
                               vel[0] + r * math.cos(a), vel[1] + r * math.sin(a), vel[2] + random.uniform(.2, 1) * up,
                               life * random.uniform(.6, 1), life, size * random.uniform(.6, 1.4), col, grav])
        if len(self.parts) > 260:
            del self.parts[:len(self.parts) - 260]

    def update(self, dt):
        keep = []
        for p in self.parts:
            p[6] -= dt
            if p[6] > 0:
                p[5] -= p[10] * dt
                p[0] += p[3] * dt
                p[1] += p[4] * dt
                p[2] += p[5] * dt
                keep.append(p)
        self.parts = keep

    def draw(self, right, up, eye):
        """POST_VIEW callback body. right/up are the camera's axes."""
        gpu.state.depth_test_set('LESS_EQUAL')
        gpu.state.depth_mask_set(False)
        gpu.state.face_culling_set('NONE')
        if self.shadow:
            gpu.state.blend_set('ALPHA')
            b = Batch()
            x, y, z, r, a = self.shadow
            q = [(x + r * math.cos(k * math.tau / 14), y + r * math.sin(k * math.tau / 14), z) for k in range(14)]
            for k in range(14):
                b.tri((x, y, z), q[k], q[(k + 1) % 14], (0, 0, 0, a), (0, 0, 0, 0), (0, 0, 0, 0))
            b.draw()
        gpu.state.blend_set('ADDITIVE')
        b = Batch()
        rx, ry, rz = right
        ux, uy, uz = up
        for p in self.parts:
            k = p[6] / p[7]
            s = p[8] * (.4 + .6 * k)
            c = (*p[9], k)
            x, y, z = p[0], p[1], p[2]
            b.quad((x - (rx + ux) * s, y - (ry + uy) * s, z - (rz + uz) * s), (x + (rx - ux) * s, y + (ry - uy) * s, z + (rz - uz) * s),
                   (x + (rx + ux) * s, y + (ry + uy) * s, z + (rz + uz) * s), (x - (rx - ux) * s, y - (ry - uy) * s, z - (rz - uz) * s), c)
        t = list(self.trail)
        n = len(t)
        for k in range(1, n):
            (p0, c0, w0), (p1, c1, w1) = t[k - 1], t[k]
            # fades in from the tail and out again just behind the runner, so it never covers the body
            a0, a1 = (k - 1) / n * min(1, (n - k) / 7), k / n * min(1, (n - 1 - k) / 7)
            d = [p1[i] - p0[i] for i in range(3)]
            e = [eye[i] - p1[i] for i in range(3)]
            s = (d[1] * e[2] - d[2] * e[1], d[2] * e[0] - d[0] * e[2], d[0] * e[1] - d[1] * e[0])
            L = math.sqrt(s[0] ** 2 + s[1] ** 2 + s[2] ** 2)
            if L < 1e-5 or w1 <= 0:
                continue
            f, g = w0 * a0 / L, w1 * a1 / L
            b.quad(tuple(p0[i] - s[i] * f for i in range(3)), tuple(p0[i] + s[i] * f for i in range(3)),
                   tuple(p1[i] + s[i] * g for i in range(3)), tuple(p1[i] - s[i] * g for i in range(3)),
                   (*c0, .55 * a0), (*c0, .55 * a0), (*c1, .55 * a1), (*c1, .55 * a1))
        if self.rope:
            a, z, col = self.rope
            for w, al in ((.09, .35), (.03, 1.0)):
                b.quad(tuple(a[i] - right[i] * w for i in range(3)), tuple(a[i] + right[i] * w for i in range(3)),
                       tuple(z[i] + right[i] * w for i in range(3)), tuple(z[i] - right[i] * w for i in range(3)), (*col, al))
        b.draw()
        gpu.state.depth_mask_set(True)
        gpu.state.depth_test_set('NONE')
        gpu.state.blend_set('NONE')
