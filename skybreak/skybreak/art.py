"""Everything you see in a level: palettes, materials, skies, platforms, machines, props."""
import math
import random
import bpy
from mathutils import Vector, Matrix
from . import physics as P

COLL = 'SKYBREAK_Level'

# body, top, trim glow, accent glow, hazard glow, sky (low, mid, high), fog, sun colour, sun power, pattern
PALETTES = {
    'neon': dict(body=(.045, .04, .10), top=(.10, .09, .22), trim=(0, .85, 1), accent=(1, .08, .55),
                 hazard=(1, .12, .05), sky=((.55, .08, .45), (.10, .03, .22), (.01, .01, .05)),
                 fog=(.20, .05, .26), sun=(.6, .6, 1), power=2.2, stars=1, pat='panel'),
    'subway': dict(body=(.16, .15, .13), top=(.36, .34, .28), trim=(1, .72, .05), accent=(.1, .9, .5),
                   hazard=(1, .10, .05), sky=((.10, .09, .06), (.05, .05, .045), (.02, .02, .02)),
                   fog=(.09, .08, .055), sun=(1, .9, .7), power=2.6, stars=0, pat='tile'),
    'crystal': dict(body=(.22, .08, .30), top=(.44, .20, .50), trim=(.75, .55, 1), accent=(.2, 1, .95),
                    hazard=(1, .15, .3), sky=((.95, .48, .42), (.50, .22, .56), (.12, .08, .36)),
                    fog=(.50, .24, .46), sun=(1, .8, .75), power=2.3, stars=0, pat='crystal'),
    'storm': dict(body=(.12, .13, .14), top=(.26, .28, .30), trim=(1, .45, .05), accent=(.3, .7, 1),
                  hazard=(1, .05, .03), sky=((.24, .29, .31), (.10, .13, .16), (.03, .04, .06)),
                  fog=(.15, .18, .20), sun=(.75, .85, 1), power=2.6, stars=0, pat='metal'),
    'jungle': dict(body=(.20, .19, .12), top=(.16, .38, .10), trim=(.95, .85, .25), accent=(.2, 1, .55),
                   hazard=(1, .25, .05), sky=((.85, .74, .36), (.22, .54, .44), (.05, .26, .38)),
                   fog=(.30, .48, .30), sun=(1, .95, .7), power=2.6, stars=0, pat='moss'),
    'coaster': dict(body=(.62, .10, .22), top=(.66, .54, .40), trim=(1, .85, .1), accent=(.1, .75, 1),
                    hazard=(1, .05, .1), sky=((.95, .62, .42), (.28, .55, .85), (.06, .24, .68)),
                    fog=(.42, .56, .74), sun=(1, .95, .85), power=2.3, stars=0, pat='candy'),
    'volcano': dict(body=(.07, .045, .045), top=(.16, .10, .09), trim=(1, .32, .02), accent=(1, .75, .1),
                    hazard=(1, .10, .0), sky=((1, .22, .02), (.28, .04, .03), (.03, .01, .02)),
                    fog=(.40, .08, .02), sun=(1, .55, .35), power=2.8, stars=0, pat='magma'),
    'mansion': dict(body=(.10, .05, .09), top=(.28, .10, .14), trim=(.55, 1, .45), accent=(.75, .35, 1),
                    hazard=(1, .2, .5), sky=((.18, .30, .26), (.08, .07, .17), (.02, .01, .05)),
                    fog=(.08, .10, .14), sun=(.65, .8, .9), power=2.4, stars=1, pat='wood'),
    'clock': dict(body=(.20, .12, .05), top=(.50, .33, .14), trim=(1, .80, .35), accent=(.25, .9, 1),
                  hazard=(1, .12, .08), sky=((.20, .34, .40), (.05, .11, .19), (.01, .02, .05)),
                  fog=(.08, .15, .20), sun=(1, .85, .6), power=3.0, stars=1, pat='brass'),
    'glitch': dict(body=(.02, .02, .03), top=(.06, .06, .09), trim=(.1, 1, .35), accent=(1, .05, .85),
                   hazard=(1, .05, .1), sky=((.0, .22, .20), (.08, .0, .12), (.0, .0, .01)),
                   fog=(.03, .05, .08), sun=(.8, 1, .95), power=2.4, stars=1, pat='glitch'),
}
SHORTCUT = (1.0, 0.45, 0.0)
SLOTS = ['body', 'top', 'trim', 'accent', 'hazard', 'short', 'dark', 'window', 'prop', 'prop2', 'glass', 'phase', 'stripe']
S = {k: i for i, k in enumerate(SLOTS)}


def eevee_id():
    ids = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    return 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in ids else 'BLENDER_EEVEE'


# --------------------------------------------------------------------- materials --
class Nodes:
    """Tiny helper so node setups read like expressions."""
    def __init__(self, tree):
        self.t, self.n, self.l = tree, tree.nodes, tree.links
        self.n.clear()

    def new(self, kind, inputs=None, **props):
        n = self.n.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        for k, v in (inputs or {}).items():
            s = n.inputs[k]
            if isinstance(v, bpy.types.NodeSocket):
                self.l.new(v, s)
            else:
                s.default_value = v
        return n

    def math(self, op, a, b=0.0, c=0.0, clamp=False):
        return self.new('ShaderNodeMath', {0: a, 1: b, 2: c}, operation=op, use_clamp=clamp).outputs[0]

    def mix(self, f, a, b):
        n = self.new('ShaderNodeMixRGB', {0: f, 1: a, 2: b})
        return n.outputs[0]


def rgba(c, k=1.0):
    return (c[0] * k, c[1] * k, c[2] * k, 1.0)


def set_blend(m):
    try:
        m.surface_render_method = 'BLENDED'
    except AttributeError:
        pass
    try:
        m.blend_method = 'BLEND'
        m.shadow_method = 'NONE'
    except AttributeError:
        pass
    m.use_backface_culling = False


def material(name, base=(.5, .5, .5), emit=None, power=0.0, rough=.6, metal=0.0, fog=None, pat=None,
             pal=None, alpha=1.0, objcolor=False, fog_far=230.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = rgba(emit if emit and power else base)
    N = Nodes(m.node_tree)
    out = N.new('ShaderNodeOutputMaterial')
    col, glow = rgba(base), None
    if pat:
        col, glow = _pattern(N, pat, base, pal)
    if emit and power:
        c = N.new('ShaderNodeObjectInfo').outputs['Color'] if objcolor else rgba(emit)
        sh = N.new('ShaderNodeEmission', {'Color': c, 'Strength': power}).outputs[0]
        if alpha < 1:
            tr = N.new('ShaderNodeBsdfTransparent').outputs[0]
            sh = N.new('ShaderNodeMixShader', {0: alpha, 1: tr, 2: sh}).outputs[0]
            set_blend(m)
    else:
        b = N.new('ShaderNodeBsdfPrincipled', {'Base Color': col, 'Roughness': rough, 'Metallic': metal})
        sh = b.outputs[0]
        if glow:
            e = N.new('ShaderNodeEmission', {'Color': glow[0], 'Strength': glow[1]}).outputs[0]
            sh = N.new('ShaderNodeAddShader', {0: sh, 1: e}).outputs[0]
    if fog and alpha >= 1:
        # cheap aerial perspective: fade to the sky colour with view distance
        d = N.new('ShaderNodeCameraData').outputs['View Distance']
        f = N.math('MULTIPLY', N.math('SUBTRACT', d, 25.0), 1.0 / fog_far)
        f = N.math('MULTIPLY', N.math('POWER', N.math('MAXIMUM', f, 0.0), 0.8), 0.95)
        f = N.math('MINIMUM', f, 0.93 if not power else 0.55)
        e = N.new('ShaderNodeEmission', {'Color': rgba(fog), 'Strength': 1.0}).outputs[0]
        sh = N.new('ShaderNodeMixShader', {0: f, 1: sh, 2: e}).outputs[0]
    N.l.new(sh, out.inputs[0])
    return m


def _pattern(N, pat, base, pal):
    """World-specific surface: returns (colour, optional (glow colour, strength))."""
    pos = N.new('ShaderNodeNewGeometry').outputs['Position']
    lo, hi = rgba(base, .55), rgba(base, 1.35)
    noise = N.new('ShaderNodeTexNoise', {'Vector': pos, 'Scale': .7, 'Detail': 3.0}).outputs[0]
    if pat in ('panel', 'tile', 'candy', 'wood'):
        scale, w, h = {'panel': (1.0, 2.0, 2.0), 'tile': (1.0, .8, .4), 'candy': (1.0, 1.4, 1.4),
                       'wood': (1.0, 3.2, .45)}[pat]
        # project along the dominant axis so bricks never smear
        rot = N.new('ShaderNodeMapping', {'Vector': pos, 'Rotation': (0.0 if pat != 'tile' else 1.5708, 0, 0)})
        b = N.new('ShaderNodeTexBrick', {'Vector': rot.outputs[0], 'Color1': lo, 'Color2': hi,
                                         'Mortar': rgba(base, .2), 'Scale': scale, 'Mortar Size': .02,
                                         'Brick Width': w, 'Row Height': h},
                  offset=.5 if pat != 'candy' else 0.0)
        return N.mix(N.math('MULTIPLY', noise, .35), b.outputs[0], lo), None
    if pat in ('crystal', 'magma', 'moss'):
        v = N.new('ShaderNodeTexVoronoi', {'Vector': pos, 'Scale': {'crystal': .45, 'magma': .5, 'moss': .9}[pat]},
                  feature='DISTANCE_TO_EDGE' if pat == 'magma' else 'F1')
        d = v.outputs['Distance']
        if pat == 'magma':
            crack = N.math('LESS_THAN', d, .035)
            return N.mix(noise, lo, hi), (rgba((1, .25, .02)), N.math('MULTIPLY', crack, 5.0))
        return N.mix(N.math('MULTIPLY', d, 1.1, clamp=True), hi, lo), None
    if pat in ('metal', 'brass'):
        w = N.new('ShaderNodeTexWave', {'Vector': pos, 'Scale': 1.1, 'Distortion': 0.4}).outputs[0]
        n2 = N.new('ShaderNodeTexNoise', {'Vector': pos, 'Scale': 3.0, 'Detail': 4.0}).outputs[0]
        rust = (.30, .13, .05) if pat == 'metal' else (.10, .25, .20)
        c = N.mix(N.math('MULTIPLY', w, .3), hi, lo)
        return N.mix(N.math('GREATER_THAN', n2, .60), c, rgba(rust)), None
    # glitch: cells of dead pixels, a few of them lit
    snap = N.new('ShaderNodeVectorMath', {0: pos, 1: (.55, .55, .55)}, operation='SNAP').outputs[0]
    r = N.new('ShaderNodeTexWhiteNoise', {'Vector': snap}, noise_dimensions='3D')
    lit = N.math('GREATER_THAN', r.outputs[0], .93)
    return N.mix(r.outputs[0], lo, hi), (N.mix(noise, rgba(pal['trim']), rgba(pal['accent'])), N.math('MULTIPLY', lit, 2.5))


def world_materials(style):
    """The slot list every level mesh uses (same order as SLOTS)."""
    p = PALETTES[style]
    f = p['fog']
    n = 'SB_' + style + '_'
    metal = .7 if p['pat'] in ('metal', 'brass') else 0.0
    dark = tuple(c * .5 for c in p['body'])
    return [
        material(n + 'body', p['body'], fog=f, pat=p['pat'], pal=p, metal=metal, rough=.65),
        material(n + 'top', p['top'], fog=f, rough=.45, metal=metal * .5),
        material(n + 'trim', emit=p['trim'], power=3.5, fog=f),
        material(n + 'accent', emit=p['accent'], power=4.0, fog=f),
        material(n + 'hazard', emit=p['hazard'], power=2.4, fog=f),
        material(n + 'short', emit=SHORTCUT, power=4.5, fog=f),
        material(n + 'dark', dark, fog=f, rough=.8),
        window_material(n + 'window', p),
        material(n + 'prop', tuple(c * .8 + .02 for c in p['body']), fog=f, pat=p['pat'], pal=p, rough=.8, fog_far=170),
        material(n + 'prop2', p['top'], fog=f, rough=.7, fog_far=170),
        material(n + 'glass', emit=p['accent'], power=1.2, alpha=.28),
        material(n + 'phase', emit=(.70, .30, 1), power=1.3, alpha=.38),
        material(n + 'stripe', emit=tuple(.5 * a + .5 * b for a, b in zip(p['trim'], (1, 1, 1))), power=2.6, fog=f),
    ]


def window_material(name, p):
    """Building facades with randomly lit windows."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    N = Nodes(m.node_tree)
    out = N.new('ShaderNodeOutputMaterial')
    geo = N.new('ShaderNodeNewGeometry')
    xyz = N.new('ShaderNodeSeparateXYZ', {0: geo.outputs['Position']})
    u = N.math('ADD', xyz.outputs[0], xyz.outputs[1])
    cu, cz = N.math('DIVIDE', u, 1.9), N.math('DIVIDE', xyz.outputs[2], 2.6)
    cell = N.new('ShaderNodeCombineXYZ', {0: N.math('FLOOR', cu), 1: N.math('FLOOR', cz)}).outputs[0]
    r = N.new('ShaderNodeTexWhiteNoise', {'Vector': cell}, noise_dimensions='3D')
    on = N.math('GREATER_THAN', r.outputs[0], .62)
    fu, fz = N.math('FRACT', cu), N.math('FRACT', cz)
    inside = N.math('MULTIPLY', N.math('GREATER_THAN', fu, .28), N.math('GREATER_THAN', fz, .38))
    lit = N.math('MULTIPLY', on, inside)
    col = N.mix(N.math('GREATER_THAN', r.outputs[0], .85), rgba(p['trim']), rgba(p['accent']))
    b = N.new('ShaderNodeBsdfPrincipled', {'Base Color': rgba(p['body'], .8), 'Roughness': .5}).outputs[0]
    e = N.new('ShaderNodeEmission', {'Color': col, 'Strength': N.math('MULTIPLY', lit, 1.6)}).outputs[0]
    sh = N.new('ShaderNodeAddShader', {0: b, 1: e}).outputs[0]
    d = N.new('ShaderNodeCameraData').outputs['View Distance']
    f = N.math('MINIMUM', N.math('MAXIMUM', N.math('MULTIPLY', N.math('SUBTRACT', d, 25.0), .0045), 0.0), .82)
    fe = N.new('ShaderNodeEmission', {'Color': rgba(p['fog']), 'Strength': 1.0}).outputs[0]
    N.l.new(N.new('ShaderNodeMixShader', {0: f, 1: sh, 2: fe}).outputs[0], out.inputs[0])
    return m


def build_sky(style):
    p = PALETTES[style]
    w = bpy.data.worlds.get('SKYBREAK_Sky') or bpy.data.worlds.new('SKYBREAK_Sky')
    w.use_nodes = True
    N = Nodes(w.node_tree)
    out = N.new('ShaderNodeOutputWorld')
    co = N.new('ShaderNodeTexCoord').outputs['Generated']
    z = N.new('ShaderNodeSeparateXYZ', {0: co}).outputs[2]
    n = N.new('ShaderNodeTexNoise', {'Vector': co, 'Scale': 3.2, 'Detail': 4.0}).outputs[0]
    h = N.math('ADD', z, N.math('MULTIPLY', N.math('SUBTRACT', n, .5), .22))
    ramp = N.new('ShaderNodeValToRGB', {0: N.math('ADD', N.math('MULTIPLY', h, .5), .5)})
    e = ramp.color_ramp.elements
    low, mid, high = p['sky']
    e[0].position, e[0].color = .40, rgba(p['fog'])
    e[1].position, e[1].color = .98, rgba(high)
    a = e.new(.51)
    a.color = rgba(low)
    a = e.new(.68)
    a.color = rgba(mid)
    col = ramp.outputs[0]
    if p['stars']:
        v = N.new('ShaderNodeTexVoronoi', {'Vector': co, 'Scale': 90.0})
        s = N.math('MULTIPLY', N.math('LESS_THAN', v.outputs['Distance'], .07), N.math('GREATER_THAN', z, .08))
        col = N.mix(s, col, rgba((1, 1, 1), 1.5))
    # the camera sees the full sky; surfaces get a softer, brighter fill
    lp = N.new('ShaderNodeLightPath').outputs['Is Camera Ray']
    bg1 = N.new('ShaderNodeBackground', {'Color': col, 'Strength': 1.0}).outputs[0]
    fill = tuple(.35 * c + .65 * (sum(low) / 3 + .10) for c in low)
    k = min(1.0, .36 / max(sum(fill) / 3, .01))        # bright skies must not bleach the platforms
    bg2 = N.new('ShaderNodeBackground', {'Color': rgba(fill, k), 'Strength': .9}).outputs[0]
    N.l.new(N.new('ShaderNodeMixShader', {0: lp, 1: bg2, 2: bg1}).outputs[0], out.inputs[0])
    return w


# ------------------------------------------------------------------- mesh builder --
class MB:
    """Collects polygons with material slots, then becomes one mesh."""
    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def add(self, verts, faces, mat):
        k = len(self.v)
        self.v.extend(verts)
        self.f.extend([tuple(i + k for i in f) for f in faces])
        self.m.extend([mat] * len(faces))

    CUBE = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]

    def box(self, c, h, mat, yaw=0.0, top=None, sl=0.0, taper=1.0):
        co, si = math.cos(yaw), math.sin(yaw)
        vs = []
        for z in (-1, 1):
            k = taper if z > 0 else 1.0
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                lx, ly = x * h[0] * k, y * h[1] * k
                vs.append((c[0] + lx * co - ly * si, c[1] + lx * si + ly * co, c[2] + z * h[2] + sl * lx))
        base = len(self.f)
        self.add(vs, self.CUBE, S[mat])
        if top:
            self.m[base + 1] = S[top]

    def cyl(self, c, r, h, mat, n=10, r2=None, axis='z', yaw=0.0, cap=True, top=None):
        """Cylinder or cone centred on c."""
        r2 = r if r2 is None else r2
        vs = []
        for z, rr in ((-h, r), (h, r2)):
            for i in range(n):
                a = P.TAU * i / n
                x, y = rr * math.cos(a), rr * math.sin(a)
                q = (x, y, z) if axis == 'z' else (z, x, y) if axis == 'x' else (x, z, y)
                co, si = math.cos(yaw), math.sin(yaw)
                vs.append((c[0] + q[0] * co - q[1] * si, c[1] + q[0] * si + q[1] * co, c[2] + q[2]))
        fs = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        self.add(vs, fs, S[mat])
        if cap:
            self.add([vs[i] for i in range(n)], [tuple(reversed(range(n)))], S[mat])
            self.add([vs[i + n] for i in range(n)], [tuple(range(n))], S[top or mat])

    def ball(self, c, r, mat, n=8, m=5, squash=1.0):
        vs = [(c[0], c[1], c[2] - r * squash)]
        for j in range(1, m):
            a = math.pi * j / m - math.pi / 2
            for i in range(n):
                b = P.TAU * i / n
                vs.append((c[0] + r * math.cos(a) * math.cos(b), c[1] + r * math.cos(a) * math.sin(b),
                           c[2] + r * squash * math.sin(a)))
        vs.append((c[0], c[1], c[2] + r * squash))
        fs = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
        for j in range(m - 2):
            a, b = 1 + j * n, 1 + (j + 1) * n
            fs += [(a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n)]
        k, e = 1 + (m - 2) * n, len(vs) - 1
        fs += [(k + i, k + (i + 1) % n, e) for i in range(n)]
        self.add(vs, fs, S[mat])

    def tube(self, pts, r, mat, n=6, closed=False):
        """Sweep a circle along a polyline."""
        vs, N = [], len(pts)
        for k, p in enumerate(pts):
            a = Vector(pts[(k - 1) % N] if closed else pts[max(0, k - 1)])
            b = Vector(pts[(k + 1) % N] if closed else pts[min(N - 1, k + 1)])
            d = (b - a).normalized()
            up = Vector((0, 0, 1)) if abs(d.z) < .95 else Vector((1, 0, 0))
            s = d.cross(up).normalized()
            u = s.cross(d)
            for i in range(n):
                t = P.TAU * i / n
                q = Vector(p) + s * (r * math.cos(t)) + u * (r * math.sin(t))
                vs.append(tuple(q))
        fs = []
        for k in range(N if closed else N - 1):
            a, b = k * n, ((k + 1) % N) * n
            fs += [(a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n)]
        self.add(vs, fs, S[mat])

    def ring(self, c, R, r, mat, yaw=0.0, n=20, flat=False, tilt=0.0):
        """Torus: upright facing yaw, or flat on the ground."""
        pts = []
        for i in range(n):
            a = P.TAU * i / n
            if flat:
                pts.append((c[0] + R * math.cos(a), c[1] + R * math.sin(a), c[2]))
            else:
                l, z = R * math.cos(a), R * math.sin(a)
                f = z * math.sin(tilt)
                z *= math.cos(tilt)
                pts.append((c[0] - l * math.sin(yaw) + f * math.cos(yaw),
                            c[1] + l * math.cos(yaw) + f * math.sin(yaw), c[2] + z))
        self.tube(pts, r, mat, 6, True)

    def gear(self, c, R, h, mat, trim, teeth=12, yaw=0.0, upright=False, hole=True):
        vs, n = [], teeth * 4
        for z in (-h, h):
            for i in range(n):
                a = P.TAU * i / n
                rr = R * (1.0 if i % 4 in (1, 2) else .84)
                x, y = rr * math.cos(a), rr * math.sin(a)
                q = (x, y, z) if not upright else (z * math.cos(yaw) - x * math.sin(yaw),
                                                  z * math.sin(yaw) + x * math.cos(yaw), y)
                vs.append((c[0] + q[0], c[1] + q[1], c[2] + q[2]))
        fs = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        self.add(vs, fs, S[trim])
        self.add(vs[:n], [tuple(reversed(range(n)))], S[mat])
        self.add(vs[n:], [tuple(range(n))], S[mat])

    def mesh(self, name, mats, smooth=False):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        for m in mats:
            me.materials.append(m)
        me.polygons.foreach_set('material_index', self.m)
        if smooth:
            me.polygons.foreach_set('use_smooth', [True] * len(self.f))
        me.update()
        return me


# ------------------------------------------------------------------------- level --
def collection(name=COLL):
    c = bpy.data.collections.get(name)
    if not c:
        c = bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def clear_level():
    c = bpy.data.collections.get(COLL)
    if not c:
        return
    data = []
    for o in list(c.objects):
        if o.data:
            data.append(o.data)
        bpy.data.objects.remove(o, do_unlink=True)
    for d in set(data):
        if d.users == 0:
            if isinstance(d, bpy.types.Mesh):
                bpy.data.meshes.remove(d)
            elif isinstance(d, bpy.types.Light):
                bpy.data.lights.remove(d)


def _platform(m, b, body='body', top='top', trim='trim', edge=.07):
    """Slab with a lit rim around the edge you can stand on."""
    c, h = (b.x, b.y, b.z), (b.hx, b.hy, b.hz)
    m.box(c, h, body, b.yaw, top, b.sl)
    under = b.role == 'ceil'
    z = -b.hz if under else b.hz
    if under:
        m.m[-6] = S[top]
    for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        lx, ly = sx * b.hx, sy * b.hy
        hx, hy = (edge, b.hy + edge) if sx else (b.hx + edge, edge)
        x, y = b.x + lx * b.c - ly * b.s, b.y + lx * b.s + ly * b.c
        m.box((x, y, b.z + z - .09 * (1 if not under else -1) + b.sl * lx), (hx, hy, .06), trim, b.yaw, sl=b.sl)


def _local(b, f, l, u):
    return (b.x + f * b.c - l * b.s, b.y + f * b.s + l * b.c, b.z + u)


def draw_static(m, b, style):
    r = b.role
    if r in ('start', 'finish', 'corner', 'cliff', 'ramp', 'solid', 'pad', 'beam', 'ceil', 'disc', 'cp', 'belt'):
        _platform(m, b, trim='accent' if r in ('start', 'finish', 'cp') else 'trim')
        if r == 'belt':
            d = 1 if b.belt > 0 else -1
            for k in range(-int(b.hx // 1.5), int(b.hx // 1.5) + 1):
                for s in (-1, 1):
                    p = _local(b, k * 1.5, s * b.hy * .32, b.hz + .015)
                    m.box(p, (.10, b.hy * .34, .02), 'accent', b.yaw + s * d * .6)
        if r not in ('pad', 'beam', 'ramp', 'ceil', 'cliff') and b.hx > 2:
            _struts(m, b, style)
    elif r == 'cutpad':
        _platform(m, b, trim='short')
    elif r == 'gemledge':
        _platform(m, b, body='dark', top='dark', trim='dark')
    elif r == 'climb':
        _platform(m, b)
        # holds on the front face, in a pattern that depends on where it stands
        rows = int(2 * b.hz / .62)
        for i in range(rows):
            for j in range(-2, 3):
                h = math.sin(i * 12.9 + j * 78.2 + b.x * 3.1 + b.y * 1.7) * 43758.5
                h -= math.floor(h)
                if h > .62:
                    continue
                y = max(.25 - b.hy, min(b.hy - .25, j * b.hy * .4 + (h - .3) * .9))
                z = b.hz - .45 - i * .62
                m.box(_local(b, -b.hx - .06, y, z), (.10, .10 + .14 * h, .07), 'accent' if h < .2 else 'trim', b.yaw)
        for s in (-1, 1):
            m.box(_local(b, -b.hx - .02, s * (b.hy - .06), -.1), (.05, .05, b.hz - .1), 'stripe', b.yaw)
    elif r in ('wall', 'train'):
        m.box((b.x, b.y, b.z), (b.hx, b.hy, b.hz), 'body' if r == 'wall' else 'prop2', b.yaw, 'top')
        for u in (-.35, .05, .45):
            m.box(_local(b, 0, 0, u * b.hz), (b.hx * .98, b.hy + .035, .07), 'stripe', b.yaw)
        for f in range(-int(b.hx // 2), int(b.hx // 2) + 1):
            m.box(_local(b, f * 2.0, 0, -.15 * b.hz), (.35, b.hy + .03, .05), 'accent', b.yaw)
        if r == 'train':
            for u in (.25,):
                m.box(_local(b, 0, 0, u * b.hz), (b.hx * .96, b.hy + .02, .55), 'window', b.yaw)
    elif r in ('bar', 'vault', 'hub'):
        m.box((b.x, b.y, b.z), (b.hx, b.hy, b.hz), 'dark', b.yaw, 'top')
        z = -b.hz + .12 if r == 'bar' else b.hz - .1
        m.box(_local(b, 0, 0, z), (b.hx + .04, b.hy + .02, .09), 'accent' if r != 'bar' else 'trim', b.yaw)
    elif r == 'laser':
        n = max(1, int(b.hz / .32))
        for i in range(n):
            z = -b.hz + (i + .5) * 2 * b.hz / n
            m.box(_local(b, 0, 0, z), (.05, b.hy, .05), 'hazard', b.yaw)
        for s in (-1, 1):
            m.box(_local(b, 0, s * (b.hy + .15), 0), (.18, .15, b.hz + .15), 'dark', b.yaw)
    elif r in ('bounce', 'drum'):
        c = (b.x, b.y, b.z)
        m.cyl((c[0], c[1], c[2] - .1), b.hx * 1.05, b.hz, 'dark', 16)
        m.cyl((c[0], c[1], c[2] + .05), b.hx * .92, b.hz, 'body', 16, top='accent')
        m.cyl((c[0], c[1], c[2] + .08), b.hx * .55, b.hz, 'dark', 16, top='trim')
        m.ring((c[0], c[1], c[2] + b.hz - .05), b.hx * 1.0, .09, 'accent', flat=True, n=20)
        if r == 'drum':
            m.ring((c[0], c[1], c[2] + b.hz + .02), b.hx * .3, .07, 'hazard', flat=True, n=14)
    elif r == 'net':
        for k in range(-int(b.hx // 2), int(b.hx // 2) + 1):
            m.box(_local(b, k * 2.0, 0, b.hz), (.04, b.hy, .03), 'accent', b.yaw)
        for k in range(-int(b.hy // 2), int(b.hy // 2) + 1):
            m.box(_local(b, 0, k * 2.0, b.hz), (b.hx, .04, .03), 'accent', b.yaw)
    elif r == 'flip':
        up = 1 if b.z > 0 else 1
        m.box((b.x, b.y, b.z), (b.hx, b.hy, b.hz), 'dark', b.yaw)
        for k in (-1, 0, 1):
            m.box(_local(b, k * .9, 0, 0), (.22, b.hy * .85, b.hz + .03 * up), 'phase' if k else 'accent', b.yaw)
        for s in (-1, 1):
            m.box(_local(b, 0, s * b.hy, 0), (b.hx, .08, b.hz + .08), 'accent', b.yaw)
    elif r == 'phase':
        m.box((b.x, b.y, b.z), (b.hx * .5, b.hy, b.hz), 'phase', b.yaw)
        for s in (-1, 1):
            m.box(_local(b, 0, s * b.hy, 0), (b.hx, .14, b.hz), 'accent', b.yaw)
        m.box(_local(b, 0, 0, b.hz), (b.hx, b.hy, .12), 'accent', b.yaw)
    else:
        _platform(m, b)


def _struts(m, b, style):
    """Something under each platform so it does not just float."""
    z = -b.hz
    if style in ('neon', 'storm', 'subway'):
        m.box(_local(b, 0, 0, z - 1.3), (b.hx * .8, b.hy * .7, 1.3), 'window' if style == 'neon' else 'prop', b.yaw)
    elif style == 'crystal':
        m.cyl(_local(b, 0, 0, z - 1.8), .1, 1.8, 'prop', 6, r2=min(b.hx, b.hy) * .9)
    elif style in ('jungle', 'volcano'):
        m.cyl(_local(b, 0, 0, z - 1.5), min(b.hx, b.hy) * .35, 1.5, 'prop', 7, r2=min(b.hx, b.hy) * .95)
    elif style == 'coaster':
        for s in (-1, 1):
            m.box(_local(b, s * b.hx * .7, 0, z - 7), (.12, .12, 7), 'prop2', b.yaw)
    elif style == 'mansion':
        m.box(_local(b, 0, 0, z - .6), (b.hx * .9, b.hy * .8, .6), 'prop', b.yaw, taper=1.1)
    elif style == 'clock':
        m.gear(_local(b, 0, 0, z - .4), min(b.hx, b.hy) * .95, .22, 'prop', 'prop2', 10)
    else:
        for k in range(3):
            q = (k + 1) * .8
            m.box(_local(b, (k - 1) * b.hx * .5, (k % 2 - .5) * b.hy, z - q), (.45, .45, .35), 'prop', b.yaw)


def draw_mover(b, style):
    """Mesh for one moving box, in its own local frame."""
    m = MB()
    L = P.Box(b.kind, 0, 0, 0, b.hx, b.hy, b.hz, role=b.role)
    r = b.role
    if r in ('mover', 'blink', 'crumble'):
        _platform(m, L, 'body' if r != 'blink' else 'dark', 'top',
                  {'mover': 'accent', 'blink': 'phase', 'crumble': 'hazard'}[r])
        if r == 'crumble':
            for k in range(3):
                m.box(((k - 1) * b.hx * .55, (k % 2 - .5) * b.hy * .7, b.hz + .01), (b.hx * .3, .04, .012), 'dark', k * 1.1)
    elif r == 'gear':
        m.gear((0, 0, 0), b.hx * 1.24, b.hz, 'top', 'trim', 14)
        m.cyl((0, 0, .02), b.hx * .3, b.hz, 'dark', 10)
        for k in range(4):
            a = k * math.pi / 4
            m.box((0, 0, .01), (b.hx, .09, b.hz), 'accent', a)
    elif r == 'arm':
        m.box((0, 0, 0), (b.hx, b.hy, b.hz), 'hazard')
        for k in range(-4, 5):
            m.box((k * b.hx / 4.5, 0, 0), (.1, b.hy + .04, b.hz + .04), 'dark')
    elif r == 'crusher':
        m.box((0, 0, .35), (b.hx, b.hy, b.hz), 'body', top='top')
        m.box((0, 0, -b.hz + .12), (b.hx + .05, b.hy + .05, .14), 'hazard')
        m.cyl((0, 0, b.hz + 4), .4, 4, 'prop2', 8)
    elif r == 'xtrain':
        m.box((0, 0, 0), (b.hx, b.hy, b.hz), 'prop2', top='dark')
        m.box((0, 0, .45), (b.hx + .03, b.hy * .92, .4), 'window')
        for s in (-1, 1):
            for x in (-.7, .7):
                m.ball((x, s * b.hy, -.6), .25, 'hazard')
        m.box((0, 0, -b.hz + .25), (b.hx + .05, b.hy, .1), 'hazard')
    elif r == 'blade':
        m.cyl((0, 0, 0), 1.0, .08, 'hazard', 16, axis='x')
        m.cyl((0, 0, 0), .8, .12, 'prop2', 16, axis='x')
        m.box((0, 0, 3.9), (.06, .06, 3.2), 'dark')
    elif r == 'jet':
        for k in range(3):
            m.cyl((0, (k - 1) * b.hy * .62, 0), b.hy * .32, b.hz, 'hazard' if k % 2 else 'accent', 8, r2=.12, cap=False)
    elif r in ('laser', 'gate'):
        n = 9 if r == 'laser' else 13
        for i in range(n):
            z = -b.hz + (i + .5) * 2 * b.hz / n
            m.box((0, 0, z), (.05, b.hy, .045), 'hazard' if r == 'laser' else 'accent')
        if r == 'gate':
            m.box((0, 0, 0), (.03, b.hy, b.hz), 'glass')
    else:
        _platform(m, L)
    return m


class LevelView:
    """Blender objects for the loaded level, plus the per-frame updates."""

    def __init__(self, lv, style, low=False):
        self.lv, self.style = lv, style
        self.pal = PALETTES[style]
        self.mats = world_materials(style)
        self.col = collection()
        clear_level()
        scene = bpy.context.scene
        scene.world = build_sky(style)
        m = MB()
        self.movers = []
        cache = {}
        gears = set()
        for b in lv.boxes:
            if b.motion or b.collapse:
                if b.role == 'gear':        # two crossed boxes make one gear
                    if (round(b.x, 2), round(b.y, 2)) in gears:
                        continue
                    gears.add((round(b.x, 2), round(b.y, 2)))
                key = (b.role, round(b.hx, 3), round(b.hy, 3), round(b.hz, 3))
                if key not in cache:
                    cache[key] = draw_mover(b, style).mesh('SB_mover', self.mats)
                o = self.obj('mover', cache[key])
                x, y, z, c, s = b.pose(0.0)
                o.location = (x, y, z)
                o.rotation_euler[2] = math.atan2(s, c)
                self.movers.append([b, o, 1.0, True])
                self._posts(m, b)
            else:
                draw_static(m, b, style)
        for r in lv.rails:
            self._rail(m, r)
        for a in lv.anchors:
            m.ring(a, .75, .13, 'accent', n=16, yaw=0.0)
            m.ring(a, .75, .13, 'accent', n=16, yaw=1.571)
            m.ball(a, .28, 'trim')
            m.box((a[0], a[1], a[2] + 8), (.05, .05, 7.2), 'dark')
        self.static = self.obj('course', m.mesh('SB_course', self.mats))
        p = MB()
        Props(p, lv, style).build(.45 if low else 1.0)
        if p.f:
            self.props = self.obj('props', p.mesh('SB_props', self.mats))
        self._beacons()
        self._lights()
        self._chaser()

    def obj(self, name, data):
        o = bpy.data.objects.new('SB_' + name, data)
        self.col.objects.link(o)
        return o

    def _posts(self, m, b):
        if b.role in ('laser', 'gate'):
            for s in (-1, 1):
                m.box(_local(b, 0, s * (b.hy + .2), 0), (.22, .18, b.hz + .15), 'dark', b.yaw, top='hazard')
        elif b.role == 'jet':
            for k in range(3):
                m.cyl(_local(b, 0, (k - 1) * b.hy * .62, -b.hz + .06), b.hy * .3, .08, 'dark', 10, top='hazard')
        elif b.role == 'crusher':
            m.box(_local(b, 0, 0, -b.hz - .035), (b.hx, b.hy, .03), 'hazard', b.yaw)
            m.box(_local(b, 0, 0, -b.hz - .02), (b.hx - .12, b.hy - .12, .035), 'dark', b.yaw)
        elif b.role == 'xtrain':
            for f in (-.8, .8):
                m.box(_local(b, f, 0, -b.hz - .12), (.07, 23, .06), 'prop2', b.yaw)
            for s in (-1, 1):
                m.box(_local(b, -1.9, s * (self.lv.W / 2 + .2), .3), (.1, .1, 1.9), 'dark', b.yaw, top='hazard')
        elif b.role == 'blade':
            m.box((b.x, b.y, b.z + .1), (.3, .6, .3), 'dark', b.yaw)
        elif b.role == 'mover' and b.motion[0] == 'orbit' and b.motion[3] == 0:
            for s in (-1, 1):
                m.ring(_local(b, 0, s * (b.hy + .3), -.2), b.motion[1], .1, 'trim', yaw=b.yaw + math.pi / 2, n=28)

    def _bars(self, m, r):
        """Monkey bars: glowing rungs between two beams, hung from above."""
        n = len(r.pts)
        cols = [[], []]
        for i, q in enumerate(r.pts):
            a, b = r.pts[max(0, i - 1)], r.pts[min(n - 1, i + 1)]
            yaw = math.atan2(b[1] - a[1], b[0] - a[0])
            sx, sy = -math.sin(yaw), math.cos(yaw)
            m.box((q[0], q[1], q[2] + .03), (.055, .74, .055), 'accent', yaw)
            for k, s in enumerate((-1, 1)):
                cols[k].append((q[0] + sx * .78 * s, q[1] + sy * .78 * s, q[2] + .03))
                if i in (0, n // 2, n - 1):
                    m.box((q[0] + sx * .78 * s, q[1] + sy * .78 * s, q[2] + 5), (.04, .04, 5), 'dark', yaw)
        for c in cols:
            m.tube(c, .09, 'trim', 6)

    def _rail(self, m, r):
        if r.hang:
            self._bars(m, r)
            return
        pts = r.pts
        side = []
        for i, q in enumerate(pts):
            a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
            h = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
            side.append((-(b[1] - a[1]) / h * .22, (b[0] - a[0]) / h * .22))
        cut = r.seg >= 1000
        for s in (-1, 1):
            m.tube([(q[0] + d[0] * s, q[1] + d[1] * s, q[2] - .1) for q, d in zip(pts, side)], .07,
                   'short' if cut else 'trim', 6)
        m.tube([(q[0], q[1], q[2] - .5) for q in pts], .12, 'prop2', 5)
        for i in range(0, len(pts), 2):
            q, d = pts[i], side[i]
            m.box((q[0], q[1], q[2] - .28), (.06, .24, .16), 'dark', math.atan2(-d[0], d[1]))
            if i % 6 == 0:
                m.box((q[0], q[1], q[2] - 9.5), (.10, .10, 9), 'prop2')

    def _beacons(self):
        """Checkpoint arches, finish portal and the hidden collectible."""
        self.cp_mat = material('SB_checkpoint', emit=(1, 1, 1), power=5.0, objcolor=True)
        mats = [self.cp_mat] * len(SLOTS)
        self.cps = []
        W = self.lv.W + 1.5
        for k, c in enumerate(self.lv.cps):
            if k == 0:
                self.cps.append(None)
                continue
            m = MB()
            for s in (-1, 1):
                m.box((0, s * (W / 2 + .1), 2.0), (.14, .14, 2.0), 'trim')
                m.box((0, s * (W / 2 - .5), 4.25), (.12, .75, .12), 'trim')
            m.ring((0, 0, .06), 1.5, .06, 'trim', flat=True)
            m.box((0, 0, 4.5), (.12, W / 2 - 1.0, .12), 'trim')
            o = self.obj('checkpoint', m.mesh('SB_cp', mats))
            o.location = c['pos']
            o.rotation_euler[2] = c['yaw']
            o.color = (1, .55, .05, 1)
            self.cps.append(o)
        f = self.lv.finish
        m = MB()
        m.ring((0, 0, 3.0), 2.9, .22, 'accent', n=28)
        m.ring((0, 0, 3.0), 2.4, .10, 'trim', n=28)
        self.portal = self.obj('finish', m.mesh('SB_finish', self.mats))
        self.portal.location, self.portal.rotation_euler[2] = f, self.lv.finish_yaw
        m = MB()
        for k in range(8):
            a = k * math.pi / 4
            m.box((0, 2.05 * math.cos(a), 2.05 * math.sin(a)), (.05, .28, .28), 'accent' if k % 2 else 'trim')
        self.portal2 = self.obj('finish_spin', m.mesh('SB_finish2', self.mats))
        self.portal2.location, self.portal2.rotation_euler = (f[0], f[1], f[2] + 3.0), (0, 0, self.lv.finish_yaw)
        m = MB()
        m.ball((0, 0, 0), .42, 'trim', 6, 3, 1.35)
        gm = material('SB_gem', emit=(1, .9, .3), power=6.0)
        self.gem = self.obj('shard', m.mesh('SB_gem', [gm] * len(SLOTS)))
        self.gem.location = self.lv.gem or (0, 0, -999)
        self.gem_on = True

    def _lights(self):
        l = bpy.data.lights.new('SB_sun', 'SUN')
        l.color, l.energy, l.angle = self.pal['sun'], self.pal['power'], .05
        o = self.obj('sun', l)
        o.rotation_euler = (.75, .25, .6 + self.lv.n * .7)
        self.sun = o
        for k, v in (('shadow_cascade_max_distance', 90.0), ('shadow_cascade_count', 2)):
            if hasattr(l, k):
                setattr(l, k, v)
        l = bpy.data.lights.new('SB_glow', 'POINT')
        l.color, l.energy, l.shadow_soft_size = self.pal['trim'], 16.0, .6
        if hasattr(l, 'use_shadow'):
            l.use_shadow = False
        self.glow = self.obj('glow', l)

    def _chaser(self):
        self.chase_obj = None
        ch = self.lv.chase
        if not ch:
            return
        m = MB()
        k = ch['kind']
        rnd = random.Random(self.lv.n)
        if k == 'lava':
            xs, ys = [p[0] for p in self.lv.path], [p[1] for p in self.lv.path]
            c = ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)
            h = (max(xs) - min(xs)) / 2 + 160, (max(ys) - min(ys)) / 2 + 160
            m.add([(-h[0], -h[1], 0), (h[0], -h[1], 0), (h[0], h[1], 0), (-h[0], h[1], 0)], [(0, 1, 2, 3)], S['hazard'])
            mat = lava_material()
            o = self.obj('lava', m.mesh('SB_lava', [mat] * len(SLOTS)))
            o.location = (c[0], c[1], -60)
        elif k == 'boulder':
            m.ball((0, 0, 3.4), 3.4, 'prop', 10, 7)
            for i in range(7):
                a = i * .9
                m.box((2.9 * math.cos(a), 1.6 * math.sin(a * 2), 3.4 + 2.9 * math.sin(a)), (.5, .5, .5), 'hazard', a)
            o = self.obj('chaser', m.mesh('SB_chaser', self.mats))
        elif k in ('train', 'coaster'):
            for i in range(4):
                m.box((-3 - i * 6.6, 0, 2.2), (3.0, 1.9, 1.7), 'prop2', top='dark')
                m.box((-3 - i * 6.6, 0, 2.7), (2.8, 1.95, .5), 'window')
            m.box((.15, 0, 2.0), (.3, 1.7, 1.2), 'hazard')
            for s in (-1, 1):
                m.ball((.4, s * 1.2, 1.4), .45, 'accent')
            o = self.obj('chaser', m.mesh('SB_chaser', self.mats))
        elif k == 'drone':
            for i in range(5):
                y, z = (i - 2) * 2.4, 4 + abs(i - 2) * .8
                m.ball((-abs(i - 2), y, z), .7, 'dark', 8, 5, .6)
                m.ball((.55 - abs(i - 2), y, z - .1), .24, 'hazard')
                m.cyl((-abs(i - 2) + .4, y, z / 2 - .3), 1.3, z / 2, 'glass', 8, r2=.12, cap=False)
            o = self.obj('chaser', m.mesh('SB_chaser', self.mats))
        else:               # storm, quake, shadow, time, glitch: a rolling wall of debris
            for i in range(70):
                q = (rnd.uniform(-9, 0), rnd.uniform(-11, 11), rnd.uniform(-7, 13))
                e = rnd.uniform(.3, 1.6)
                m.box(q, (e, e * rnd.uniform(.4, 1.6), e), rnd.choice(('dark', 'prop', 'body', 'hazard', 'accent')
                                                                     if k != 'shadow' else ('dark', 'dark', 'dark', 'phase')),
                      rnd.uniform(0, 3))
            m.add([(0, -13, -8), (0, 13, -8), (0, 13, 14), (0, -13, 14)], [(0, 1, 2, 3)], S['glass'])
            o = self.obj('chaser', m.mesh('SB_chaser', self.mats))
        self.chase_obj = o

    # -- per frame --
    def update(self, world, t, pos, cp, eye=(0, 0, -999)):
        ht = world.ht
        px, py = pos[0], pos[1]
        for rec in self.movers:
            b, o, sc, near = rec
            now = abs(b.x - px) < 95 and abs(b.y - py) < 95
            if not now and not near:
                continue
            rec[3] = now
            m = b.motion
            want = 1.0 if world.solid_now(b) else 0.0
            if m:
                k = m[0]
                if k in ('blink', 'pulse', 'loop'):
                    u = (ht / m[2 if k == 'loop' else 1] + m[3 if k == 'loop' else 2]) % 1.0
                    if k == 'blink' and want and m[3] - u < .14:
                        want = .86 + .10 * math.sin(t * 40)      # flicker before it goes
                if k not in ('blink', 'pulse'):
                    x, y, z, c, s = b.pose(ht)
                    o.location = (x, y, z)
                    if k == 'spin':
                        o.rotation_euler[2] = math.atan2(s, c)
                    elif k == 'pend':
                        o.rotation_euler[0] = m[4] * math.sin(P.TAU * (ht / m[2] + m[3]))
                    elif k == 'loop':
                        want = 1.0 if want else 0.0
                if b.role == 'jet' and want:
                    o.scale = (1 + .12 * math.sin(t * 31), 1 + .12 * math.sin(t * 27), .94 + .06 * math.sin(t * 43))
                    rec[2] = 1.0
                    continue
            if b.collapse and b.i in world.touched and want:
                a = ht - world.touched[b.i]
                o.location = (b.x + .05 * math.sin(t * 60), b.y, b.z - .10 * a)
            elif b.collapse:
                o.location = (b.x, b.y, b.z)
            if abs(want - sc) > .004:
                sc += (want - sc) * (.55 if want < sc else .35)
                if abs(want - sc) < .02:
                    sc = want
                rec[2] = sc
                q = max(.001, sc)
                o.scale = (q, q, q)
        for k, o in enumerate(self.cps):
            if o and abs(o.location.x - px) < 80:
                o.color = (.1, 1, .45, 1) if k <= cp else (1, .55, .05, 1)
                # step aside for the camera, or the crossbar would fill the whole screen
                a = o.rotation_euler[2]
                ex, ey = eye[0] - o.location.x, eye[1] - o.location.y
                o.scale = (.001,) * 3 if abs(ex * math.cos(a) + ey * math.sin(a)) < 1.3 and \
                    abs(ey) + abs(ex) < 14 and abs(eye[2] - o.location.z) < 9 else (1, 1, 1)
        self.portal2.rotation_euler = (0, 0, self.lv.finish_yaw)
        self.portal2.rotation_euler = (Matrix.Rotation(self.lv.finish_yaw, 3, 'Z') @
                                       Matrix.Rotation(t * 1.4, 3, 'X')).to_euler()
        self.gem.rotation_euler = (0, 0, t * 2.0)
        if self.lv.gem:
            self.gem.location.z = self.lv.gem[2] + .15 * math.sin(t * 2.4) if self.gem_on else -999
        self.glow.location = (pos[0], pos[1], pos[2] - .5)
        ch = self.lv.chase
        if ch and self.chase_obj:
            o = self.chase_obj
            if ch['kind'] == 'lava':
                o.location.z = world.lava_z()
            else:
                s = world.chase_s()
                (x, y, z), i = world.path_at(max(0, s))
                (x2, y2, z2), _ = world.path_at(max(0, s) + 4)
                yaw = math.atan2(y2 - y, x2 - x)
                back = min(0.0, s)
                o.location = (x + back * math.cos(yaw), y + back * math.sin(yaw), z)
                k = ch['kind']
                if k == 'boulder':
                    o.location = (o.location.x - 3.4 * math.cos(yaw), o.location.y - 3.4 * math.sin(yaw), z)
                    r = Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Translation((0, 0, 3.4)) @ \
                        Matrix.Rotation(s / 3.4, 4, 'Y') @ Matrix.Translation((0, 0, -3.4))
                    o.matrix_world = Matrix.Translation(o.location) @ r
                else:
                    d = yaw - o.rotation_euler[2]
                    d = (d + math.pi) % P.TAU - math.pi
                    o.rotation_euler[2] += d * .12
                    if k in ('storm', 'quake', 'shadow', 'time', 'glitch'):
                        o.rotation_euler[0] = .10 * math.sin(t * 5)
                        o.location.z += .5 * math.sin(t * 7)


def lava_material():
    m = bpy.data.materials.get('SB_lava') or bpy.data.materials.new('SB_lava')
    m.use_nodes = True
    N = Nodes(m.node_tree)
    out = N.new('ShaderNodeOutputMaterial')
    pos = N.new('ShaderNodeNewGeometry').outputs['Position']
    v = N.new('ShaderNodeTexVoronoi', {'Vector': pos, 'Scale': .16}, feature='DISTANCE_TO_EDGE').outputs['Distance']
    n = N.new('ShaderNodeTexNoise', {'Vector': pos, 'Scale': .12, 'Detail': 3.0}).outputs[0]
    k = N.math('MULTIPLY', N.math('ADD', v, N.math('SUBTRACT', n, .5)), 4.0, clamp=True)
    r = N.new('ShaderNodeValToRGB', {0: k})
    r.color_ramp.elements[0].color = (1, .55, .08, 1)
    r.color_ramp.elements[1].color = (.12, .01, 0, 1)
    a = r.color_ramp.elements.new(.35)
    a.color = (1, .10, .0, 1)
    N.l.new(N.new('ShaderNodeEmission', {'Color': r.outputs[0], 'Strength': 2.6}).outputs[0], out.inputs[0])
    return m


# ------------------------------------------------------------------------- props --
class Props:
    """Scenery scattered beside the course, never on it."""

    def __init__(self, m, lv, style):
        self.m, self.lv, self.style = m, lv, style
        self.r = random.Random(lv.n * 97 + 5)
        self.pts = [p for p in lv.path] + [(b.x, b.y, b.z) for b in lv.boxes if b.hx > 3]
        self.zmin = min(p[2] for p in lv.path)

    def spots(self, count, lo, hi, room=0.0):
        """Random places lo..hi metres from the course with nothing of it nearby."""
        path, out = self.lv.path, []
        for _ in range(count * 3):
            if len(out) >= count:
                break
            i = self.r.randrange(len(path))
            a, d = self.r.uniform(0, P.TAU), self.r.uniform(lo, hi)
            x, y = path[i][0] + d * math.cos(a), path[i][1] + d * math.sin(a)
            if all((x - q[0]) ** 2 + (y - q[1]) ** 2 > (lo + room) ** 2 for q in self.pts):
                out.append((x, y, path[i][2]))
        return out

    def build(self, k):
        getattr(self, self.style)(k)

    def neon(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(80 * k), 17, 95):
            h, w = r.uniform(12, 46), r.uniform(4, 8)
            top = z + r.uniform(-14, 22)
            m.box((x, y, top - h), (w, r.uniform(4, 8), h), 'window', 0, 'dark')
            if r.random() < .5:
                m.box((x, y, top + 3), (.12, .12, 3), 'dark')
                m.ball((x, y, top + 6), .3, 'hazard')
            if r.random() < .45:
                m.box((x + w + .1, y, top - r.uniform(4, 9)), (.12, 3.2, r.uniform(1.4, 3)), r.choice(('accent', 'trim')))
        self.m.ring((self.lv.path[-1][0], self.lv.path[-1][1] + 170, self.zmin + 90), 26, 1.2, 'accent', yaw=1.57, n=48)

    def subway(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(75 * k), 12, 55):
            m.cyl((x, y, z - 5), 1.1, 24, 'prop', 8)
            m.box((x, y, z + 3), (1.3, 1.3, .25), 'trim')
            if r.random() < .4:
                m.box((x, y, z + 6.5), (2.6, .15, .8), r.choice(('accent', 'trim')), r.uniform(0, 3))
        for x, y, z in self.spots(int(26 * k), 20, 60):
            a = r.choice((0, 1.5708))
            for q in range(3):
                cx, cy = x + q * 8.4 * math.cos(a), y + q * 8.4 * math.sin(a)
                m.box((cx, cy, z - 4), (4, 1.6, 1.8), 'prop2', a, 'dark')
                m.box((cx, cy, z - 3.5), (3.7, 1.65, .5), 'window', a)
        for x, y, z in self.spots(int(50 * k), 10, 60):
            m.box((x, y, z + 21), (7, .25, .12), 'stripe', r.choice((0, 1.5708)))
            m.box((x, y, z + 21.6), (9, 2, .4), 'dark', r.choice((0, 1.5708)))

    def crystal(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(45 * k), 22, 95):
            h = r.uniform(12, 40)
            w = r.uniform(6, 15)
            m.cyl((x, y, z + r.uniform(-16, 12) - h), w * 1.4, h, 'prop', 7, r2=w)
        for x, y, z in self.spots(int(75 * k), 11, 60):
            for _ in range(r.randint(2, 4)):
                h, w = r.uniform(2, 9), r.uniform(.5, 1.5)
                q = (x + r.uniform(-2, 2), y + r.uniform(-2, 2), z - 9 + h)
                m.cyl(q, w, h, r.choice(('prop2', 'prop')), 6)
                m.cyl((q[0], q[1], q[2] + h + w), w, w, r.choice(('accent', 'trim')), 6, r2=.02)

    def storm(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(42 * k), 18, 90):
            h = r.uniform(14, 34)
            m.cyl((x, y, z + r.uniform(-10, 14) - h), r.uniform(2, 4), h, 'prop', 12, r2=1.8, top='hazard')
            m.ring((x, y, z), 3.2, .25, 'trim', flat=True)
        for x, y, z in self.spots(int(50 * k), 15, 70):
            a = r.choice((0, 1.5708))
            m.box((x, y, z - 12), (r.uniform(5, 9), r.uniform(4, 7), r.uniform(6, 13)), 'window', a, 'dark')
            m.cyl((x, y, z + 2), .5, r.uniform(8, 14), 'prop2', 8, axis='x', yaw=a)
        for x, y, z in self.spots(int(14 * k), 20, 60):
            m.gear((x, y, z + 4), r.uniform(4, 7), .5, 'prop', 'prop2', 14, r.uniform(0, 3), True)

    def jungle(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(90 * k), 12, 75):
            h = r.uniform(8, 17)
            t = z + r.uniform(-6, 9)
            m.cyl((x, y, t - h), .9, h, 'dark', 7, r2=.5)
            for _ in range(3):
                w = r.uniform(2.6, 5)
                m.ball((x + r.uniform(-2, 2), y + r.uniform(-2, 2), t + r.uniform(-1.5, 2)), w, 'prop2', 7, 5, .6)
        for x, y, z in self.spots(int(24 * k), 13, 50):
            for s in (-1, 1):
                m.cyl((x + s * 2.4, y, z - 4), .8, 9, 'prop', 8)
            m.box((x, y, z + 5.6), (3.8, 1.2, .7), 'prop')
            m.ball((x, y, z + 6.8), .4, 'accent')
        for x, y, z in self.spots(int(5 * k) + 1, 40, 90, 6):
            for q in range(5):
                m.box((x, y, z - 14 + q * 5), (17 - q * 3, 17 - q * 3, 2.5), 'prop', top='prop2')

    def coaster(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(9 * k) + 2, 26, 80, 5):
            R, a = r.uniform(9, 14), r.uniform(0, 3)
            m.ring((x, y, z + 3), R, .3, 'trim', a, 30)
            m.ring((x, y, z + 3), R * .82, .15, 'accent', a, 30)
            for q in range(10):
                t = q * P.TAU / 10
                l = R * math.cos(t)
                m.box((x - l * math.sin(a), y + l * math.cos(a), z + 3 + R * math.sin(t) - 1),
                      (.9, .9, .7), r.choice(('body', 'accent', 'trim', 'top')), a)
            for s in (-1, 1):
                m.box((x + s * math.cos(a), y + s * math.sin(a), z - 10), (.3, .3, 13), 'prop2')
        for x, y, z in self.spots(int(26 * k), 14, 65):
            m.cyl((x, y, z - 12), 5, 4, 'prop', 10)
            m.cyl((x, y, z - 5), 6, 3, 'top', 10, r2=.1)
            m.ball((x, y, z - 1.8), .4, 'accent')
        for x, y, z in self.spots(int(36 * k), 14, 70):
            q = z + r.uniform(2, 18)
            m.ball((x, y, q), 1.4, r.choice(('body', 'accent', 'trim')), 8, 6, 1.2)
            m.box((x, y, q - 3), (.04, .04, 1.6), 'dark')
        for x, y, z in self.spots(int(6 * k) + 1, 30, 80, 6):
            pts = [(x + 26 * math.cos(t * .28), y + 14 * math.sin(t * .28), z + 4 + 9 * math.sin(t * .8)) for t in range(23)]
            m.tube(pts, .35, 'accent', 5)

    def volcano(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(34 * k), 24, 100):
            h, w = r.uniform(10, 30), r.uniform(7, 16)
            m.cyl((x, y, z + r.uniform(-14, 8) - h), w * 1.7, h, 'prop', 8, r2=w * .4, top='hazard')
        for x, y, z in self.spots(int(80 * k), 11, 60):
            for _ in range(2):
                h = r.uniform(3, 10)
                m.cyl((x + r.uniform(-2, 2), y + r.uniform(-2, 2), z - 9 + h * .6), r.uniform(.8, 1.7), h, 'prop', 6)
        if not self.lv.chase:
            xs, ys = [p[0] for p in self.lv.path], [p[1] for p in self.lv.path]
            z = self.zmin - 26
            m.add([(min(xs) - 180, min(ys) - 180, z), (max(xs) + 180, min(ys) - 180, z),
                   (max(xs) + 180, max(ys) + 180, z), (min(xs) - 180, max(ys) + 180, z)], [(0, 1, 2, 3)], S['hazard'])

    def mansion(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(34 * k), 20, 85):
            w, d, h = r.uniform(4, 7), r.uniform(4, 7), r.uniform(5, 10)
            s = r.choice((1, -1))                 # half of the houses hang upside down
            q = z + r.uniform(-8, 14)
            a = r.uniform(0, 3)
            m.box((x, y, q), (w, d, h), 'window', a)
            m.box((x, y, q + s * (h + 2.2)), (w * 1.15 if s > 0 else .3, d * 1.15 if s > 0 else .3, 2.2), 'prop', a,
                  taper=.02 if s > 0 else 50 * w / 13)
        for x, y, z in self.spots(int(60 * k), 11, 50):
            q = z + r.uniform(-4, 12)
            if r.random() < .5:
                m.cyl((x, y, q), .16, .7, 'top', 6)
                m.ball((x, y, q + .95), .2, 'trim', 6, 4, 1.5)
            else:
                a = r.uniform(0, 3)
                m.box((x, y, q), (.1, 1.2, 1.6), 'prop2', a)
                m.box((x, y, q), (.13, .95, 1.35), r.choice(('accent', 'dark', 'dark')), a)
        for x, y, z in self.spots(int(14 * k), 14, 45):
            m.ring((x, y, z + 14), 1.8, .12, 'trim', flat=True)
            m.box((x, y, z + 18), (.05, .05, 4), 'dark')

    def clock(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(44 * k), 18, 85):
            m.gear((x, y, z + r.uniform(-16, 18)), r.uniform(4, 12), .7, 'prop', 'prop2', r.randint(12, 20),
                   r.uniform(0, 3), r.random() < .75)
        for x, y, z in self.spots(int(9 * k) + 2, 24, 80):
            a, R, q = r.uniform(0, 3), r.uniform(6, 10), z + r.uniform(0, 10)
            m.cyl((x, y, q), R, .4, 'top', 28, axis='x', yaw=a)
            m.ring((x, y, q), R, .35, 'trim', a, 32)
            for h in range(12):
                t = h * P.TAU / 12
                l = R * .82 * math.cos(t)
                m.box((x - l * math.sin(a), y + l * math.cos(a), q + R * .82 * math.sin(t)), (.55, .2, .2), 'accent', a)
            m.box((x, y, q + R * .3), (.6, .16, R * .3), 'dark', a)
        for x, y, z in self.spots(int(24 * k), 13, 50):
            m.box((x, y, z + 6), (.08, .08, 12), 'prop2')
            m.cyl((x, y, z - 6), 1.5, .2, 'trim', 16, axis='x', yaw=r.uniform(0, 3))

    def glitch(self, k):
        m, r = self.m, self.r
        for x, y, z in self.spots(int(130 * k), 11, 70):
            q = z + r.uniform(-16, 20)
            e = r.uniform(.5, 3.4)
            m.box((x, y, q), (e, e, e * r.choice((1, 1, 4))), r.choice(('prop', 'body', 'dark')))
            if r.random() < .4:
                m.box((x + e * .4, y, q + e * .5), (e, e, .06), r.choice(('trim', 'accent')))
        for x, y, z in self.spots(int(16 * k), 26, 80):
            for q in range(6):
                m.box((x, y, z - 10 + q * 4), (7, .05, .05), 'trim')
                m.box((x - 7 + q * 2.8, y, z), (.05, .05, 10), 'trim')
        for x, y, z in self.spots(int(20 * k), 14, 60):       # broken bits of the earlier worlds
            q = z + r.uniform(-6, 12)
            c = r.randrange(4)
            if c == 0:
                m.gear((x, y, q), 3, .4, 'prop2', 'accent', 12, r.uniform(0, 3), True)
            elif c == 1:
                m.cyl((x, y, q), 1.2, 4, 'accent', 6, r2=.02)
            elif c == 2:
                m.ring((x, y, q), 4, .2, 'trim', r.uniform(0, 3))
            else:
                m.box((x, y, q), (3, 3, 6), 'window')
