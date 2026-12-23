"""NOVA, the runner: an original low-poly model, its rig, its animations and pose blending.

Poses are plain data (degrees per bone about the character's right / forward / up axes), so
the same functions bake real Blender Actions into the .blend and drive the live game.
Rest pose: standing, arms down, facing +Y.
"""
import math
import bpy
from mathutils import Quaternion, Vector, Matrix, Euler

NAME = 'SKYBREAK_Runner'
JACKETS = [('Pulse', (1.0, .16, .10)), ('Cobalt', (.05, .25, 1.0)), ('Toxic', (.25, .9, .05)),
           ('Royal', (.45, .08, .9)), ('Gold', (1.0, .62, .05)), ('Ghost', (.85, .9, 1.0)),
           ('Void', (.02, .02, .03)), ('Rose', (1.0, .25, .5))]
TRAILS = [('Cyan', (0, .9, 1)), ('Ember', (1, .35, .05)), ('Lime', (.4, 1, .1)), ('Violet', (.7, .2, 1)),
          ('Sun', (1, .85, .2)), ('Ice', (.8, .95, 1)), ('Blood', (1, .03, .08)), ('Prism', None)]

BONES = [  # name, head, tail, parent
    ('root', (0, 0, .95), (0, 0, 1.03), None),
    ('spine', (0, 0, 1.00), (0, 0, 1.22), 'root'),
    ('chest', (0, 0, 1.22), (0, 0, 1.46), 'spine'),
    ('head', (0, 0, 1.49), (0, .01, 1.80), 'chest'),
]
for _s, _x in (('L', -1), ('R', 1)):
    BONES += [
        ('arm.' + _s, (.20 * _x, 0, 1.42), (.25 * _x, 0, 1.15), 'chest'),
        ('fore.' + _s, (.25 * _x, 0, 1.15), (.27 * _x, .02, .90), 'arm.' + _s),
        ('hand.' + _s, (.27 * _x, .02, .90), (.27 * _x, .04, .80), 'fore.' + _s),
        ('thigh.' + _s, (.10 * _x, 0, .94), (.11 * _x, .01, .52), 'root'),
        ('shin.' + _s, (.11 * _x, .01, .52), (.11 * _x, -.02, .10), 'thigh.' + _s),
        ('foot.' + _s, (.11 * _x, -.02, .10), (.11 * _x, .16, .04), 'shin.' + _s),
    ]
SCARF = 5
for _t, _x in (('a', -.05), ('b', .05)):
    for _k in range(SCARF):
        BONES.append(('scarf_%s%d' % (_t, _k), (_x * (1 + _k * .5), -.10 - .17 * _k, 1.45 - .02 * _k),
                      (_x * (1.5 + _k * .5), -.27 - .17 * _k, 1.43 - .02 * _k),
                      'chest' if _k == 0 else 'scarf_%s%d' % (_t, _k - 1)))
BODY = [b[0] for b in BONES if not b[0].startswith('scarf')]


# --------------------------------------------------------------------------- model --
class _Skin:
    def __init__(self):
        self.v, self.f, self.m, self.w = [], [], [], []

    def loft(self, rings, mat, n=10, caps=True):
        """rings: (centre, radius x, radius y, bone weights, optional axis u, axis v)."""
        k = len(self.v)
        for r in rings:
            c, rx, ry, w = r[:4]
            u, v = (Vector(r[4]), Vector(r[5])) if len(r) > 4 else (Vector((1, 0, 0)), Vector((0, 1, 0)))
            for i in range(n):
                a = math.tau * i / n
                self.v.append(tuple(Vector(c) + u * (rx * math.cos(a)) + v * (ry * math.sin(a))))
                self.w.append(w)
        for j in range(len(rings) - 1):
            a, b = k + j * n, k + (j + 1) * n
            for i in range(n):
                self.f.append((a + i, a + (i + 1) % n, b + (i + 1) % n, b + i))
                self.m.append(mat)
        if caps:
            self.f.append(tuple(k + i for i in reversed(range(n))))
            self.f.append(tuple(k + (len(rings) - 1) * n + i for i in range(n)))
            self.m += [mat, mat]

    def blob(self, c, r, w, mat, n=12, m=8, cut=None):
        rings = []
        for j in range(m + 1):
            a = math.pi * j / m - math.pi / 2
            rr = max(.02, math.cos(a))
            rings.append(((c[0], c[1], c[2] + r[2] * math.sin(a)), r[0] * rr, r[1] * rr, w))
        self.loft(rings, mat, n)


def _materials(jacket=0, trail=0):
    from . import art
    ja, tr = JACKETS[jacket][1], TRAILS[trail][1] or (1, .3, .9)
    return [
        art.material('SB_run_suit', (.035, .04, .06), rough=.55),
        art.material('SB_run_jacket', ja, rough=.45),
        art.material('SB_run_glow', emit=tr, power=5.0),
        art.material('SB_run_skin', (.42, .24, .16), rough=.6),
        art.material('SB_run_white', (.85, .87, .92), rough=.4),
        art.material('SB_run_scarf', emit=tr, power=3.2),
    ]


SUIT, JACKET, GLOW, SKIN, WHITE, SCARFM = range(6)


def build(jacket=0, trail=0):
    """(Re)create the runner. Returns the armature object."""
    old = bpy.data.collections.get(NAME)
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        old = bpy.data.collections.new(NAME)
        bpy.context.scene.collection.children.link(old)
    arm = bpy.data.armatures.new('SB_Rig')
    rig = bpy.data.objects.new('SB_Runner', arm)
    old.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, h, t, p in BONES:
        b = arm.edit_bones.new(name)
        b.head, b.tail = h, t
        if p:
            b.parent = arm.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    arm.display_type = 'STICK'

    s = _Skin()
    one = lambda b: {b: 1.0}                      # noqa: E731
    mix = lambda a, b, k=.5: {a: 1 - k, b: k}     # noqa: E731
    # hips, waist, jacket, collar
    s.loft([((0, 0, .84), .115, .085, one('root')), ((0, 0, .90), .150, .105, one('root')),
            ((0, 0, .98), .148, .100, one('root')), ((0, 0, 1.05), .128, .090, mix('root', 'spine'))], SUIT, 12)
    s.loft([((0, 0, 1.00), .165, .125, mix('root', 'spine', .6)), ((0, 0, 1.06), .150, .115, one('spine')),
            ((0, 0, 1.18), .158, .115, mix('spine', 'chest', .4)), ((0, .005, 1.32), .200, .130, one('chest')),
            ((0, 0, 1.42), .195, .120, one('chest')), ((0, 0, 1.48), .110, .090, one('chest'))], JACKET, 14)
    s.loft([((0, 0, .995), .170, .130, mix('root', 'spine', .6)), ((0, 0, 1.02), .170, .130, mix('root', 'spine', .6))], GLOW, 14)
    # chest chevron and back stripe
    for sx in (-1, 1):
        s.loft([((sx * .085, .118, 1.36), .055, .018, one('chest'), (.8, 0, -.6 * sx), (0, 1, 0)),
                ((sx * .02, .128, 1.29), .055, .018, one('chest'), (.8, 0, -.6 * sx), (0, 1, 0))], GLOW, 6)
    s.loft([((0, -.112, 1.12), .018, .012, one('spine')), ((0, -.128, 1.28), .018, .012, one('chest')),
            ((0, -.118, 1.40), .018, .012, one('chest'))], GLOW, 6)
    # scarf wrap, neck, head, visor, swept hair
    s.loft([((0, 0, 1.445), .125, .110, one('chest')), ((0, 0, 1.475), .140, .125, one('chest')),
            ((0, 0, 1.515), .125, .112, mix('chest', 'head')), ((0, 0, 1.535), .09, .085, one('head'))], SCARFM, 12)
    s.loft([((0, 0, 1.47), .055, .055, one('chest')), ((0, 0, 1.56), .055, .055, one('head'))], SKIN, 8)
    s.blob((0, .01, 1.665), (.108, .122, .135), one('head'), SKIN)
    s.loft([((0, .012, 1.655), .114, .128, one('head')), ((0, .012, 1.675), .119, .134, one('head')),
            ((0, .012, 1.705), .117, .131, one('head')), ((0, .012, 1.72), .110, .124, one('head'))], GLOW, 14)
    s.blob((0, -.022, 1.735), (.122, .128, .095), one('head'), SUIT, 12, 6)
    for i in range(7):
        x = (i - 3) * .032
        h = .10 - abs(i - 3) * .012
        s.loft([((x, .07 - abs(x), 1.775), .024, .040, one('head')),
                ((x * 1.15, -.03, 1.80 + h * .6), .020, .034, one('head')),
                ((x * 1.4, -.17 - h * .5, 1.78 + h * .4), .004, .006, one('head'))], WHITE if i == 3 else SUIT, 6)
    for sd, x in (('L', -1), ('R', 1)):
        A, F, H, T, C, O = ('arm.' + sd, 'fore.' + sd, 'hand.' + sd, 'thigh.' + sd, 'shin.' + sd, 'foot.' + sd)
        s.loft([((.165 * x, 0, 1.435), .050, .060, mix('chest', A)), ((.205 * x, 0, 1.40), .066, .070, one(A)),
                ((.232 * x, 0, 1.28), .055, .060, one(A)), ((.248 * x, 0, 1.17), .048, .052, mix(A, F)),
                ((.256 * x, .008, 1.08), .050, .052, one(F)), ((.266 * x, .018, .945), .042, .044, one(F))], JACKET, 9)
        s.loft([((.264 * x, .017, .96), .046, .048, one(F)), ((.267 * x, .019, .935), .046, .048, one(F))], GLOW, 9)
        s.loft([((.268 * x, .02, .94), .034, .036, one(F)), ((.27 * x, .025, .88), .040, .034, one(H)),
                ((.27 * x, .035, .80), .030, .026, one(H))], SUIT, 8)
        s.loft([((.095 * x, 0, .93), .080, .088, mix('root', T)), ((.105 * x, 0, .84), .083, .092, one(T)),
                ((.110 * x, .005, .68), .070, .078, one(T)), ((.110 * x, .010, .54), .056, .062, mix(T, C, .3)),
                ((.110 * x, .008, .49), .054, .060, mix(T, C, .7)), ((.110 * x, -.005, .36), .056, .062, one(C)),
                ((.110 * x, -.015, .22), .044, .048, one(C)), ((.110 * x, -.02, .13), .042, .046, one(C))], SUIT, 10)
        s.loft([((.110 * x, .055, .56), .036, .016, one(T)), ((.110 * x, .070, .51), .040, .018, mix(T, C)),
                ((.110 * x, .055, .45), .032, .016, one(C))], JACKET, 8)                      # knee pad
        s.loft([((.110 * x, -.035, .15), .052, .058, mix(C, O)), ((.110 * x, -.02, .09), .056, .085, one(O)),
                ((.110 * x, .03, .045), .058, .135, one(O))], WHITE, 10)                       # sneaker
        s.loft([((.110 * x, .03, .046), .062, .142, one(O)), ((.110 * x, .03, .012), .060, .140, one(O))], GLOW, 10)
    # two scarf tails
    for t, x in (('a', -.05), ('b', .05)):
        rings = []
        for k in range(SCARF + 1):
            b = 'scarf_%s%d' % (t, min(k, SCARF - 1))
            w = one(b) if k in (0, SCARF) else mix('scarf_%s%d' % (t, k - 1), b)
            rings.append(((x * (1 + k * .5), -.10 - .17 * k, 1.45 - .02 * k), .050 + .010 * k * (1 if k < 5 else .4),
                          .012, w, (1, 0, 0), (0, 0, 1)))
        s.loft(rings, SCARFM, 8)

    me = bpy.data.meshes.new('SB_Nova')
    me.from_pydata(s.v, [], s.f)
    for m in _materials(jacket, trail):
        me.materials.append(m)
    me.polygons.foreach_set('material_index', s.m)
    me.polygons.foreach_set('use_smooth', [True] * len(s.f))
    me.update()
    ob = bpy.data.objects.new('SB_Nova', me)
    old.objects.link(ob)
    groups = {b[0]: ob.vertex_groups.new(name=b[0]) for b in BONES}
    for i, w in enumerate(s.w):
        for b, k in w.items():
            groups[b].add([i], k, 'REPLACE')
    mod = ob.modifiers.new('Armature', 'ARMATURE')
    mod.object = rig
    ob.parent = rig
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    return rig


def recolor(jacket, trail):
    _materials(jacket, trail)


# --------------------------------------------------------------------------- poses --
def _sym(d):
    """Expand 'arm' to both sides; yaw and roll are mirrored on the left."""
    out = {}
    for k, v in d.items():
        if k in ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot'):
            out[k + '.R'] = v
            out[k + '.L'] = (v[0], -v[1], -v[2])
        else:
            out[k] = v
    return out


def run_pose(ph, sp=1.0):
    """ph in turns; sp 0..1.4 scales the stride."""
    a = ph * math.tau
    s, c = math.sin(a), math.cos(a)
    k = .55 + .45 * sp
    d = {'root': (-10 * k, 0, 7 * s), 'spine': (-5, 0, -8 * s), 'chest': (-3, 0, -10 * s), 'head': (13, 0, 10 * s)}
    for side, sg in (('R', 1), ('L', -1)):
        q, r = s * sg, c * sg
        d['thigh.' + side] = (18 + 52 * k * q, 0, 0)
        d['shin.' + side] = (-(22 + 62 * k * max(0, r) + 14 * max(0, q)), 0, 0)
        d['foot.' + side] = (4 + 22 * -q, 0, 0)
        d['arm.' + side] = (-8 - 58 * k * q, -9 * sg, 0)
        d['fore.' + side] = (88 + 14 * -q, 0, 14 * sg)
    d['_z'] = .035 * k * abs(c)
    return d


def idle_pose(t):
    b = math.sin(t * 2.2)
    return _sym({'root': (0, 0, 0), 'spine': (-2 + b, 0, 0), 'chest': (-2 + 1.5 * b, 0, 0), 'head': (3 - b, 0, 8 * math.sin(t * .7)),
                 'arm': (4, -9 - b, 0), 'fore': (16, 0, 0), 'thigh': (6, -4, 0), 'shin': (-12, 0, 0), 'foot': (6, 0, 0), '_z': -.012})


POSES = {
    'slide': {'root': (52, 0, 14), 'spine': (-14, 0, 0), 'chest': (-12, 0, 0), 'head': (-34, 0, 0),
              'arm.R': (-58, -38, 0), 'fore.R': (22, 0, 0), 'arm.L': (62, 30, 0), 'fore.L': (46, 0, 0),
              'thigh.R': (42, 0, 0), 'shin.R': (-6, 0, 0), 'thigh.L': (62, 0, 0), 'shin.L': (-92, 0, 0),
              'foot.R': (20, 0, 0), 'foot.L': (10, 0, 0), '_z': -.58},
    'jump': {'root': (-8, 0, 0), 'spine': (-6, 0, 0), 'chest': (6, 0, 0), 'head': (8, 0, 0),
             'arm.R': (128, -20, 0), 'fore.R': (40, 0, 0), 'arm.L': (-52, 24, 0), 'fore.L': (62, 0, 0),
             'thigh.R': (-22, 0, 0), 'shin.R': (-34, 0, 0), 'thigh.L': (82, 0, 0), 'shin.L': (-88, 0, 0),
             'foot.R': (-32, 0, 0), 'foot.L': (6, 0, 0)},
    'fall': _sym({'root': (-6, 0, 0), 'spine': (-4, 0, 0), 'chest': (2, 0, 0), 'head': (-8, 0, 0), 'arm': (18, -82, 0),
                  'fore': (28, 0, 0), 'thigh': (34, -7, 0), 'shin': (-50, 0, 0), 'foot': (-12, 0, 0)}),
    'tuck': _sym({'root': (0, 0, 0), 'spine': (-26, 0, 0), 'chest': (-22, 0, 0), 'head': (-24, 0, 0), 'arm': (52, -12, 0),
                  'fore': (72, 0, 0), 'thigh': (112, -5, 0), 'shin': (-122, 0, 0), 'foot': (-14, 0, 0)}),
    'spin': _sym({'root': (0, 0, 0), 'spine': (0, 0, 0), 'chest': (0, 0, 0), 'head': (0, 0, 0), 'arm': (62, 22, 0),
                  'fore': (112, 0, 0), 'thigh': (10, 0, 0), 'shin': (-26, 0, 0), 'foot': (-26, 0, 0)}),
    'cork': {'root': (0, 0, 0), 'spine': (12, 0, 14), 'chest': (10, 0, 16), 'head': (0, 0, 14), 'arm.R': (142, -34, 0),
             'fore.R': (24, 0, 0), 'arm.L': (-42, 62, 0), 'fore.L': (32, 0, 0), 'thigh.R': (-26, -9, 0), 'shin.R': (-46, 0, 0),
             'thigh.L': (52, 12, 0), 'shin.L': (-62, 0, 0), 'foot.R': (-22, 0, 0), 'foot.L': (-12, 0, 0)},
    'grapple': {'root': (12, 0, 0), 'spine': (4, 0, 0), 'chest': (6, 0, -10), 'head': (22, 0, 0), 'arm.R': (172, 6, 0),
                'fore.R': (6, 0, 0), 'arm.L': (46, 46, 0), 'fore.L': (36, 0, 0), 'thigh.R': (36, 0, 0), 'shin.R': (-62, 0, 0),
                'thigh.L': (62, 0, 0), 'shin.L': (-82, 0, 0), 'foot.R': (-22, 0, 0), 'foot.L': (-22, 0, 0)},
    'grind': {'root': (-6, 0, 62), 'spine': (-12, 0, -14), 'chest': (-8, 0, -12), 'head': (6, 0, -34), 'arm.R': (0, -80, 0),
              'fore.R': (22, 0, 0), 'arm.L': (0, 72, 0), 'fore.L': (32, 0, 0), 'thigh.R': (40, -26, 0), 'shin.R': (-66, 0, 0),
              'thigh.L': (48, 24, 0), 'shin.L': (-74, 0, 0), 'foot.R': (22, 0, 0), 'foot.L': (24, 0, 0), '_z': -.20},
    'slam': _sym({'root': (-12, 0, 0), 'spine': (-14, 0, 0), 'chest': (-10, 0, 0), 'head': (-22, 0, 0), 'arm': (158, -12, 0),
                  'fore': (52, 0, 0), 'thigh': (86, -9, 0), 'shin': (-112, 0, 0), 'foot': (22, 0, 0)}),
    'dash': {'root': (-58, 0, 0), 'spine': (-4, 0, 0), 'chest': (0, 0, 0), 'head': (48, 0, 0), 'arm.R': (-68, -14, 0),
             'fore.R': (12, 0, 0), 'arm.L': (-68, 14, 0), 'fore.L': (12, 0, 0), 'thigh.R': (-6, 0, 0), 'shin.R': (-16, 0, 0),
             'thigh.L': (42, 0, 0), 'shin.L': (-58, 0, 0), 'foot.R': (-36, 0, 0), 'foot.L': (-22, 0, 0)},
    'vault': {'root': (-26, 12, 22), 'spine': (-12, 0, 0), 'chest': (-8, 0, 0), 'head': (22, 0, -14), 'arm.R': (56, 0, 0),
              'fore.R': (6, 0, 0), 'arm.L': (72, 62, 0), 'fore.L': (32, 0, 0), 'thigh.R': (72, -42, 0), 'shin.R': (-32, 0, 0),
              'thigh.L': (92, -22, 0), 'shin.L': (-56, 0, 0), 'foot.R': (-12, 0, 0), 'foot.L': (-12, 0, 0)},
    'kong': _sym({'root': (-66, 0, 0), 'spine': (-10, 0, 0), 'chest': (-4, 0, 0), 'head': (52, 0, 0), 'arm': (92, -10, 0),
                  'fore': (6, 0, 0), 'thigh': (104, -20, 0), 'shin': (-112, 0, 0), 'foot': (-16, 0, 0)}),
    'star': _sym({'root': (10, 0, 0), 'spine': (8, 0, 0), 'chest': (10, 0, 0), 'head': (6, 0, 0), 'arm': (40, -96, 0),
                  'fore': (14, 0, 0), 'thigh': (8, -34, 0), 'shin': (-58, 0, 0), 'foot': (-26, 0, 0)}),
    'roll': _sym({'root': (0, 0, 0), 'spine': (-30, 0, 0), 'chest': (-28, 0, 0), 'head': (-34, 0, 0), 'arm': (66, -14, 0),
                  'fore': (84, 0, 0), 'thigh': (122, -6, 0), 'shin': (-130, 0, 0), 'foot': (-10, 0, 0), '_z': -.46}),
    'land': _sym({'root': (-26, 0, 0), 'spine': (-16, 0, 0), 'chest': (-8, 0, 0), 'head': (28, 0, 0), 'arm': (-26, -34, 0),
                  'fore': (42, 0, 0), 'thigh': (86, -9, 0), 'shin': (-108, 0, 0), 'foot': (42, 0, 0), '_z': -.32}),
    'stumble': {'root': (-46, 9, 0), 'spine': (-14, 0, 0), 'chest': (-8, 0, 0), 'head': (22, 0, 0), 'arm.R': (112, -42, 0),
                'fore.R': (22, 0, 0), 'arm.L': (92, 52, 0), 'fore.L': (32, 0, 0), 'thigh.R': (62, 0, 0), 'shin.R': (-42, 0, 0),
                'thigh.L': (-6, 0, 0), 'shin.L': (-62, 0, 0), 'foot.R': (6, 0, 0), 'foot.L': (-20, 0, 0), '_z': -.10},
    'cheer': {'root': (4, 0, 0), 'spine': (6, 0, 0), 'chest': (6, 0, 0), 'head': (14, 0, 0), 'arm.R': (172, -16, 0),
              'fore.R': (12, 0, 0), 'arm.L': (6, 28, 0), 'fore.L': (96, 0, 0), 'thigh.R': (3, -7, 0), 'shin.R': (-6, 0, 0),
              'thigh.L': (3, 7, 0), 'shin.L': (-6, 0, 0), 'foot.R': (3, 0, 0), 'foot.L': (3, 0, 0)},
}


def wallrun_pose(ph, side):
    """side +1: wall on the runner's right."""
    d = run_pose(ph, 1.1)
    d['root'] = (d['root'][0], 0, d['root'][2])
    d['spine'] = (-5, -10 * side, d['spine'][2])
    d['head'] = (12, 14 * side, 0)
    near, far = ('R', 'L') if side > 0 else ('L', 'R')
    d['arm.' + near] = (36, -58 * side, 0)
    d['fore.' + near] = (28, 0, 0)
    d['arm.' + far] = (d['arm.' + far][0] * .6, 46 * side, 0)
    return d


def scale_pose(ph, up=1.0):
    """Climbing a wall: opposite hand and foot reach together."""
    s = math.sin(ph * math.tau) * min(1.0, abs(up) + .12)
    d = {'root': (-2, 7 * s, 9 * s), 'spine': (4, 0, -7 * s), 'chest': (5, 0, -8 * s), 'head': (26, 0, 0)}
    for side, sg in (('R', 1), ('L', -1)):
        q = s * sg
        d['arm.' + side] = (138 + 34 * q, -20 * sg, 0)
        d['fore.' + side] = (44 - 38 * q, 0, 0)
        d['thigh.' + side] = (58 - 42 * q, 24 * -sg, 0)
        d['shin.' + side] = (-78 + 48 * q, 0, 0)
        d['foot.' + side] = (18, 0, 0)
    return d


def bars_pose(ph, sp=1.0):
    """Hand over hand under the monkey bars; the hips swing through on every grab."""
    a = ph * math.tau
    s, c = math.sin(a), math.cos(a)
    k = min(1.0, sp)
    d = {'root': (4, 7 * s * k, 24 * s * k), 'spine': (4, 0, -8 * s * k), 'chest': (6, 0, -10 * s * k), 'head': (18, 0, -8 * s * k)}
    for side, sg in (('R', 1), ('L', -1)):
        d['arm.' + side] = (172 - 26 * s * sg * k, -5 * sg, 0)
        d['fore.' + side] = (6 + 44 * max(0.0, c * sg) * k, 0, 0)
        d['thigh.' + side] = (22 + 26 * math.sin(2 * a) * k + 12 * s * sg * k, -5 * sg, 0)
        d['shin.' + side] = (-46 - 22 * math.cos(2 * a) * k, 0, 0)
        d['foot.' + side] = (-26, 0, 0)
    return d


# free style: every ordinary move picks the next of these, so no two in a row look alike.
# (whole-body turn as in trick_quat or 0, seconds, pose)
STYLE = {
    'vault': [(0, .34, 'kong'), (3, .40, 'vault'), (0, .32, 'vault'), (1, .44, 'tuck')],
    'djump': [(3, .42, 'spin'), (0, .30, 'star'), (4, .56, 'cork')],
    'fling': [(2, .60, 'tuck'), (0, .45, 'star'), (1, .56, 'tuck'), (4, .62, 'cork')],
    'walljump': [(3, .40, 'spin'), (0, .32, 'star')],
    'release': [(1, .56, 'tuck'), (2, .60, 'tuck'), (3, .45, 'spin')],
    'roll': [(1, .46, 'roll')],
}


def scarf_pose(t, drag, lift=0.0, sway=0.0):
    """drag 0..1: hanging to streaming; lift: vertical motion; sway: turning."""
    d = {}
    for s, o in (('a', 0.0), ('b', 1.7)):
        for k in range(SCARF):
            w = math.sin(t * (7 + 6 * drag) - k * 1.05 + o)
            hang = 74 * (1 - drag) if k == 0 else 5 * (1 - drag)
            d['scarf_%s%d' % (s, k)] = (hang + lift * (22 if k == 0 else 7) + w * (5 + 8 * drag), 0,
                                        sway * 11 + math.sin(t * 5.1 - k * .9 + o) * (3 + 8 * drag))
    return d


class Rig:
    """Blends target poses onto the armature. Every bone eases toward its target quaternion."""

    def __init__(self, ob):
        self.ob = ob
        self.rest, self.cur, self.pb = {}, {}, {}
        for b in ob.data.bones:
            q = b.matrix_local.to_quaternion()
            self.rest[b.name] = (q.inverted(), q)
            self.cur[b.name] = Quaternion()
            self.pb[b.name] = ob.pose.bones[b.name]
        self.z = 0.0

    def quat(self, name, e):
        inv, r = self.rest[name]
        q = Euler((math.radians(e[0]), math.radians(e[1]), math.radians(e[2])), 'XYZ').to_quaternion()
        return inv @ q @ r

    def apply(self, pose, dt, rate=16.0, flip=None, snap=False):
        """flip: extra whole-body rotation (tricks) about the hips, applied unblended."""
        k = 1.0 if snap else 1.0 - math.exp(-rate * dt)
        for n, cur in self.cur.items():
            e = pose.get(n)
            if e is None:
                e = (0, 0, 0)
            t = self.quat(n, e)
            r = k if not n.startswith('scarf') else (1.0 if snap else 1.0 - math.exp(-11 * dt))
            q = cur.slerp(t, r)
            self.cur[n] = q
            if n == 'root' and flip is not None:
                inv, rr = self.rest[n]
                q = (inv @ flip @ rr) @ q
            self.pb[n].rotation_quaternion = q
        self.z += (pose.get('_z', 0.0) - self.z) * k
        self.pb['root'].location = self.rest['root'][0] @ Vector((0, 0, self.z))


def trick_quat(trick, u):
    """Whole-body rotation for a trick at progress u (0..1)."""
    e = u * u * (3 - 2 * u)
    a = math.tau * e
    if trick == 1:
        return Quaternion((1, 0, 0), -a), 'tuck'
    if trick == 2:
        return Quaternion((1, 0, 0), a), 'tuck'
    if trick == 3:
        return Quaternion((0, 0, 1), a), 'spin'
    ax = Vector((.35, 1, .25)).normalized()
    return Quaternion(ax, a) @ Quaternion((0, 0, 1), a), 'cork'


CLIPS = {  # name: (frames, function of progress u -> (pose, trick quaternion or None))
    'Run': (24, lambda u: (run_pose(u, 1.0), None)),
    'Idle': (72, lambda u: (idle_pose(u * math.tau / 2.2), None)),
    'Slide': (12, lambda u: (POSES['slide'], None)),
    'Jump': (18, lambda u: (POSES['jump'] if u < .55 else POSES['fall'], None)),
    'Fall': (12, lambda u: (POSES['fall'], None)),
    'WallRun_R': (24, lambda u: (wallrun_pose(u, 1), None)),
    'WallRun_L': (24, lambda u: (wallrun_pose(u, -1), None)),
    'Grapple': (12, lambda u: (POSES['grapple'], None)),
    'Grind': (12, lambda u: (POSES['grind'], None)),
    'Climb': (24, lambda u: (scale_pose(u), None)),
    'MonkeyBars': (24, lambda u: (bars_pose(u), None)),
    'KongVault': (10, lambda u: (POSES['kong'], None)),
    'Roll': (14, lambda u: (POSES['roll'], trick_quat(1, u)[0])),
    'Slam': (12, lambda u: (POSES['slam'], None)),
    'Dash': (10, lambda u: (POSES['dash'], None)),
    'Vault': (12, lambda u: (POSES['vault'], None)),
    'Land': (14, lambda u: (POSES['land'] if u < .5 else idle_pose(0), None)),
    'FrontFlip': (33, lambda u: (POSES['tuck'], trick_quat(1, u)[0])),
    'Backflip': (35, lambda u: (POSES['tuck'], trick_quat(2, u)[0])),
    'Spin': (27, lambda u: (POSES['spin'], trick_quat(3, u)[0])),
    'Corkscrew': (41, lambda u: (POSES['cork'], trick_quat(4, u)[0])),
    'Cheer': (24, lambda u: (POSES['cheer'], None)),
}


def bake_actions(rig):
    """Write every clip as a real Blender Action so the rig can be inspected and reused."""
    r = Rig(rig)
    ad = rig.animation_data_create()
    for name, (n, fn) in CLIPS.items():
        old = bpy.data.actions.get('Nova_' + name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new('Nova_' + name)
        act.use_fake_user = True
        ad.action = act
        r.cur = {k: Quaternion() for k in r.cur}
        r.z = 0
        prev = {}
        for f in range(0, n + 1, 2):
            pose, flip = fn(f / n)
            pose = dict(pose, **scarf_pose(f / 24, .8))
            r.apply(pose, 1 / 12, 14, flip, snap=f == 0)
            for b, pb in r.pb.items():
                q = pb.rotation_quaternion
                if b in prev and prev[b].dot(q) < 0:
                    pb.rotation_quaternion = -q
                prev[b] = pb.rotation_quaternion.copy()
                pb.keyframe_insert('rotation_quaternion', frame=f + 1)
            r.pb['root'].keyframe_insert('location', frame=f + 1)
    ad.action = None
    r.apply(dict(idle_pose(0), **scarf_pose(0, .5)), 1, snap=True)


def ghost_meshes(rig):
    """Four frozen run frames for the ghost (cheap: no second rig to evaluate)."""
    r = Rig(rig)
    ob = next(c for c in rig.children if c.type == 'MESH')
    out = []
    from . import art
    mat = art.material('SB_ghost', emit=(.45, .75, 1), power=1.6, alpha=.32)
    for k in range(6):
        pose = run_pose(k / 4, 1) if k < 4 else POSES['jump' if k == 4 else 'slide']
        r.apply(dict(pose, **scarf_pose(k * .3, .9)), 1, snap=True)
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        me.name = 'SB_ghost%d' % k
        me.use_fake_user = True           # must survive while no level is showing it
        me.materials.clear()
        me.materials.append(mat)
        me.polygons.foreach_set('material_index', [0] * len(me.polygons))
        out.append(me)
    r.apply(dict(idle_pose(0), **scarf_pose(0, .5)), 1, snap=True)
    return out
