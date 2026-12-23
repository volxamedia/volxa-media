"""The jump calculator: every jump against the real movement numbers and unlocked moves."""
import math
try:
    from . import physics as P, builder as B
except ImportError:
    import physics as P
    import builder as B

NEEDS = {'dash': 'dash', 'wall': 'wallrun', 'shaft': 'walljump', 'swing': 'grapple',
         'slam': 'slam', 'bounce': None, 'single': None, 'double': None,
         'climb': None, 'bars': None}
MARGIN = 0.92       # never ask for more than 92 % of the theoretical maximum


def check(j, n):
    """(ok, used fraction, reason) for one jump on level n."""
    need = NEEDS[j['moves']]
    if need and n < P.UNLOCK[need]:
        return False, 9.0, need + ' is not unlocked yet'
    m, d, dz = j['moves'], j['dist'], j['dz']
    if m in ('single', 'double', 'dash'):
        up = max(dz, 0) / B.rise(m)
        r = B.reach(dz, m)
        used = max(up, d / r if r > 0 else 9.0)
    elif m == 'wall':
        used = d / (P.WALL_MIN * P.WALL_MAX_T * 0.78)
    elif m == 'shaft':
        # height won per wall-to-wall jump must be positive with room to spare
        t = (j['dist'] - 2 * P.RADIUS) / P.WALLJUMP_OUT
        gain = P.WALLJUMP_V * t - 0.5 * P.G * t * t
        used = 0.5 if gain > 1.2 else 9.0
    elif m == 'swing':
        used = max(d / 28.0, (j['dz'] + 1) / 8.0)
    elif m == 'slam':
        used = max(dz, 0) / (j['max_rise'] + P.DJUMP_V ** 2 / (2 * P.G) * 0.8)
    else:
        used = d / j['max']
    return used <= MARGIN + 1e-9, used, 'uses %.0f%% of the maximum' % (used * 100)
