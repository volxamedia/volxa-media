"""All sound is synthesised here with numpy: effects and one music loop per world."""
import math
try:
    import numpy as np
except ImportError:          # some minimal builds ship without numpy: play silently
    np = None

SR = 22050

# tempo, root (MIDI), scale, chord roots (scale steps), lead wave, swing, drum pattern
SONGS = [
    (124, 45, (0, 2, 3, 5, 7, 8, 10), (0, 5, 2, 6), 'saw', 'x...x...x...x...', 'arp8'),
    (132, 40, (0, 2, 3, 5, 7, 9, 10), (0, 0, 3, 4), 'square', 'x..x..x.x..x..x.', 'riff'),
    (104, 50, (0, 2, 4, 6, 7, 9, 11), (0, 4, 5, 1), 'bell', 'x.....x...x.....', 'arp16'),
    (128, 38, (0, 1, 3, 5, 7, 8, 10), (0, 1, 0, 5), 'saw', 'x...x...x.x.x...', 'riff'),
    (112, 43, (0, 2, 3, 5, 7, 9, 10), (0, 3, 6, 4), 'pluck', 'x..x..x...x.x...', 'arp16'),
    (138, 48, (0, 2, 4, 5, 7, 9, 11), (0, 4, 5, 3), 'square', 'x...x...x...x...', 'arp8'),
    (140, 41, (0, 1, 4, 5, 7, 8, 10), (0, 1, 0, 6), 'saw', 'x..xx..xx..xx.x.', 'riff'),
    (96, 45, (0, 2, 3, 5, 7, 8, 11), (0, 5, 3, 4), 'bell', 'x.......x..x....', 'arp8'),
    (120, 47, (0, 2, 3, 5, 7, 8, 10), (0, 2, 5, 6), 'pluck', 'x...x..x..x.x...', 'tick'),
    (150, 42, (0, 1, 3, 4, 6, 8, 10), (0, 3, 1, 5), 'square', 'x.x...x.xx...x..', 'glitch'),
]


def _t(d):
    return np.arange(int(d * SR)) / SR


def _env(n, a=.004, r=None):
    e = np.ones(n)
    k = max(1, int(a * SR))
    e[:k] = np.linspace(0, 1, k)[:n]
    r = n - k if r is None else min(n - k, int(r * SR))
    if r > 0:
        e[-r:] *= np.linspace(1, 0, r) ** 2
    return e


def _wave(kind, f, d, bright=1.0):
    t = _t(d)
    p = f * t
    if kind == 'sine':
        return np.sin(math.tau * p)
    if kind == 'bell':
        return (np.sin(math.tau * p) + .5 * np.sin(math.tau * p * 2.76) * np.exp(-t * 6) +
                .3 * np.sin(math.tau * p * 5.4) * np.exp(-t * 11)) * np.exp(-t * 3)
    if kind == 'pluck':
        return sum(np.sin(math.tau * p * k) / k * np.exp(-t * (3 + 3 * k)) for k in range(1, 7))
    top = min(12, int(9000 * bright / f))
    if kind == 'square':
        return sum(np.sin(math.tau * p * k) / k for k in range(1, max(2, top), 2)) * .8
    return sum(np.sin(math.tau * p * k) / k for k in range(1, max(2, top))) * .6


def _noise(n, seed=1):
    return np.random.default_rng(seed).uniform(-1, 1, n)


def _low(x, k):
    """Moving-average low pass (k samples)."""
    return np.convolve(x, np.ones(k) / k, 'same') if k > 1 else x


def _sweep(f0, f1, d, kind='sine', curve=1.0):
    u = np.linspace(0, 1, int(d * SR)) ** curve
    ph = np.cumsum(f0 * (f1 / f0) ** u) / SR
    w = np.sin(math.tau * ph)
    return np.sign(w) * .5 if kind == 'square' else 2 * (ph % 1) - 1 if kind == 'saw' else w


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def _whoosh(d, k0, k1, seed):
    n = int(d * SR)
    x = _noise(n, seed)
    a, b = _low(x, k0), _low(x, k1)
    u = np.linspace(0, 1, n)
    return (a * (1 - u) + b * u) * np.sin(np.pi * u) * 2.4


def effects():
    """name -> float32 mono array."""
    s = {}

    def put(name, x, g=.5):
        s[name] = (x * g / max(1e-6, np.abs(x).max())).astype(np.float32)

    def fade(x, a=.003, r=None):
        return x * _env(len(x), a, r)
    put('step0', fade(_low(_noise(int(.05 * SR), 3), 9)), .16)
    put('step1', fade(_low(_noise(int(.05 * SR), 4), 12)), .16)
    put('jump', fade(_sweep(240, 560, .16) + .3 * _whoosh(.16, 4, 9, 5)), .34)
    put('djump', fade(_sweep(380, 960, .18) + .4 * _sweep(760, 1900, .18)), .34)
    put('land', fade(_sweep(170, 60, .13) + .5 * _low(_noise(int(.13 * SR), 6), 14)), .42)
    put('badland', fade(_sweep(220, 50, .32, 'saw') + .8 * _low(_noise(int(.32 * SR), 7), 10)), .42)
    put('slide', _whoosh(.42, 3, 16, 8), .30)
    put('vault', fade(_whoosh(.2, 8, 3, 9) + .5 * _sweep(300, 500, .2)), .34)
    put('wallrun', fade(_whoosh(.3, 14, 5, 10) + .3 * _sweep(200, 420, .3)), .32)
    put('walljump', fade(_sweep(260, 760, .17) + .5 * _low(_noise(int(.17 * SR), 11), 6)), .38)
    put('dash', fade(_whoosh(.3, 2, 14, 12) + .6 * _sweep(1100, 160, .3)), .46)
    t = _t(.28)
    put('grapple', fade(_sweep(300, 1500, .28) * .5 + np.sin(math.tau * 1980 * t) * np.exp(-t * 18)), .36)
    put('release', fade(_whoosh(.34, 12, 2, 13) + .4 * _sweep(420, 900, .34)), .38)
    t = _t(.4)
    put('rail', fade(sum(np.sin(math.tau * f * t) * np.exp(-t * d) for f, d in ((1210, 9), (1873, 12), (2790, 16), (640, 7)))
                     + .4 * _noise(len(t), 14) * np.exp(-t * 14)), .34)
    n = int(.6 * SR)
    g = np.linspace(0, 1, n)
    x = _low(_noise(n, 15), 3) * (.7 + .3 * np.sin(math.tau * 31 * _t(.6)[:n])) + .3 * np.sin(math.tau * 640 * _t(.6)[:n])
    k = int(.05 * SR)
    x[:k] = x[:k] * g[:k] / g[k] + x[-k:] * (1 - g[:k] / g[k])
    put('grind_loop', x[:-k], .15)
    put('slam', fade(_sweep(900, 90, .3, 'saw', .6)), .36)
    put('slamhit', fade(_sweep(150, 34, .5) * 1.4 + _low(_noise(int(.5 * SR), 16), 12) * np.exp(-_t(.5) * 9)), .7)
    put('bounce', fade(_sweep(150, 720, .3, curve=.5) + .3 * _sweep(300, 1440, .3, curve=.5)), .46)
    a, b = _sweep(880, 220, .22), _sweep(220, 1320, .22)
    put('flip', fade(np.concatenate([a, b])), .36)
    put('slow', fade(_sweep(900, 110, .7) + .5 * _sweep(1350, 165, .7)), .4)
    put('slowend', fade(_sweep(110, 900, .3)), .22)
    put('checkpoint', _seq([(76, .09), (81, .09), (88, .30)], 'bell'), .42)
    put('gem', _seq([(84, .07), (88, .07), (91, .07), (96, .4)], 'bell'), .46)
    put('trick', fade(_whoosh(.16, 9, 3, 17)), .24)
    put('clean', _seq([(79, .06), (86, .18)], 'square'), .24)
    put('flow', _seq([(64, .07), (71, .07), (76, .07), (83, .07), (88, .45)], 'saw'), .40)
    put('die', fade(_sweep(520, 45, .34, 'square') + .6 * _noise(int(.34 * SR), 18)), .34)
    put('respawn', fade(_sweep(200, 800, .2) + .5 * _sweep(300, 1200, .2)), .24)
    put('bonk', fade(_sweep(130, 60, .14) + .6 * _low(_noise(int(.14 * SR), 19), 8)), .40)
    put('crack', fade(_noise(int(.22 * SR), 20) * (_noise(int(.22 * SR), 21) > .6) + .4 * _sweep(120, 60, .22)), .30)
    put('nograpple', fade(_sweep(180, 140, .08, 'square')), .14)
    put('finish', _seq([(72, .11), (76, .11), (79, .11), (84, .22), (79, .11), (84, .11), (88, .7)], 'square'), .40)
    put('medal', _seq([(76, .1), (83, .1), (88, .1), (95, .6)], 'bell'), .42)
    put('ui', fade(_sweep(700, 900, .05)), .18)
    put('ok', _seq([(76, .05), (83, .12)], 'square'), .22)
    return s


def _seq(notes, kind):
    out = []
    for n, d in notes:
        w = _wave(kind, midi(n), d)
        out.append(w * _env(len(w), .003))
    return np.concatenate(out)


def music(world):
    """An 8-bar loop: drums, bass, chords and a lead, written from the SONGS row."""
    bpm, root, scale, prog, lead, kick, style = SONGS[world]
    rng = np.random.default_rng(100 + world)
    step = 60.0 / bpm / 4
    sn = int(round(step * SR))
    bars = 8
    n = sn * 16 * bars
    L, R = np.zeros(n + SR), np.zeros(n + SR)

    def add(x, at, gl, gr=None):
        L[at:at + len(x)] += x * gl
        R[at:at + len(x)] += x * (gl if gr is None else gr)

    def deg(k, o=0):
        return root + 12 * (k // 7 + o) + scale[k % 7]
    kd = _sweep(150, 42, .22, curve=.45) * _env(int(.22 * SR), .001)
    sd = _low(_noise(int(.16 * SR), 1), 2) * _env(int(.16 * SR), .001) + .5 * _sweep(260, 150, .16) * _env(int(.16 * SR), .001)
    hh = np.diff(_noise(int(.04 * SR) + 1, 2)) * _env(int(.04 * SR), .001)
    ho = np.diff(_noise(int(.13 * SR) + 1, 3)) * _env(int(.13 * SR), .001)
    tick = np.sin(math.tau * 2600 * _t(.02)) * _env(int(.02 * SR), .001)
    melody = [int(v) for v in rng.integers(0, 8, 16)]
    rest = rng.random(16) < .35
    for bar in range(bars):
        r = prog[bar % 4]
        base = bar * 16 * sn
        full = bar >= 2
        # pads
        d = step * 16
        for j, k in enumerate((r, r + 2, r + 4)):
            w = _wave('saw', midi(deg(k, 1)), d, .28) + _wave('saw', midi(deg(k, 1)) * 1.006, d, .28)
            w *= _env(len(w), .12, .25)
            add(w, base, .050 * (1 + .3 * (j - 1)), .050 * (1 - .3 * (j - 1)))
        for i in range(16):
            at = base + i * sn
            if kick[i] == 'x':
                add(kd, at, .62)
            if i in (4, 12) and full:
                add(sd, at, .26)
            if style == 'glitch' and full and rng.random() < .25:
                q = sd[:int(len(sd) * .25)]
                for z in range(3):
                    add(q, at + z * sn // 3, .16, .08)
            if i % 2 == 0 or (full and rng.random() < .3):
                add(ho if i % 8 == 6 else hh, at, .07, .10)
            if style == 'tick' and i % 4 in (0, 2):
                add(tick, at, .16 if i % 8 else .05, .05 if i % 8 else .16)
            # bass follows the kick and fills in between
            if kick[i] == 'x' or i % 4 == 2:
                o = 12 if i % 8 == 6 else 0
                b = _wave('saw', midi(deg(r, 0) + o - 12 * (root > 46)), step * 1.7, .16)
                add(b * _env(len(b), .004, .08), at, .27)
            # lead
            if style in ('arp16', 'arp8', 'tick'):
                if i % (1 if style == 'arp16' else 2) == 0:
                    k = r + (0, 2, 4, 7, 9, 7, 4, 2)[(i // (1 if style == 'arp16' else 2)) % 8]
                    w = _wave(lead, midi(deg(k, 2)), step * 1.8, .5)
                    g = .10 if full else .06
                    p = .5 + .4 * math.sin(i * .8)
                    add(w * _env(len(w), .003), at, g * (1 - p) * 1.6, g * p * 1.6)
            if bar >= (4 if style != 'riff' and style != 'glitch' else 1) and not rest[i]:
                k = melody[(i + (bar % 2) * 3) % 16]
                if i % 2 == 0 or style in ('riff', 'glitch') and i % 3 == 0:
                    w = _wave(lead, midi(deg(k + (r if k % 2 else 0), 2)), step * 2.4, .6)
                    add(w * _env(len(w), .004), at, .085, .085)
    # wrap the tail so the loop is seamless, then a small echo and a soft limiter
    for c in (L, R):
        c[:SR] += c[n:n + SR]
    L, R = L[:n], R[:n]
    e = sn * 3
    L, R = L + .22 * np.roll(R, e), R + .22 * np.roll(L, e)
    out = np.tanh(np.stack([L, R], 1) * 1.15)
    return (out * .62 / np.abs(out).max()).astype(np.float32)


class Audio:
    """Playback through Blender's own audio engine. Every failure degrades to silence."""

    def __init__(self, sfx=.8, mus=.6):
        self.ok = False
        self.sfx, self.mus = sfx, mus
        self.song = self.loop = None
        self.world = -1
        self.cache = {}
        self.live = []
        if np is None:
            return
        try:
            import aud
            self.aud = aud
            self.dev = aud.Device()
            self.snd = {k: aud.Sound.buffer(v.reshape(-1, 1).copy(), SR) for k, v in effects().items()}
            self.ok = True
        except Exception as e:
            print('SKYBREAK: no audio (%s)' % e)

    def play(self, name, vol=1.0, pitch=1.0):
        if not self.ok or self.sfx <= 0 or name not in self.snd:
            return
        try:
            h = self.dev.play(self.snd[name])
            h.volume = vol * self.sfx
            h.pitch = pitch
            self.live = [q for q in self.live[-24:] if q.status] + [h]
        except Exception:
            pass

    def play_music(self, world):
        if not self.ok or world == self.world:
            return
        self.stop_music()
        try:
            if world not in self.cache:
                self.cache.clear()          # one loop in memory at a time
                self.cache[world] = self.aud.Sound.buffer(np.ascontiguousarray(music(world)), SR)
            self.song = self.dev.play(self.cache[world].loop(-1))
            self.song.volume = self.mus * .55
            self.world = world
        except Exception as e:
            print('SKYBREAK: music failed (%s)' % e)

    def tune(self, pitch=1.0, duck=1.0):
        """Bend the music for time slow, duck it for menus."""
        if self.song:
            try:
                self.song.pitch = pitch
                self.song.volume = self.mus * .55 * duck
            except Exception:
                pass

    def grind(self, on, speed=12.0):
        if not self.ok:
            return
        try:
            if on and not self.loop:
                self.loop = self.dev.play(self.snd['grind_loop'].loop(-1))
            if on:
                self.loop.volume = self.sfx * .8
                self.loop.pitch = .7 + speed / 30
            elif self.loop:
                self.loop.stop()
                self.loop = None
        except Exception:
            self.loop = None

    def stop_music(self):
        try:
            if self.song:
                self.song.stop()
        except Exception:
            pass
        self.song, self.world = None, -1

    def close(self):
        if self.ok:
            try:
                self.grind(False)
                self.stop_music()
                self.dev.stopAll()
            except Exception:
                pass
        self.ok = False
