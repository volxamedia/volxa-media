"""Every model in the game. Run build.py to turn these into meshes."""
from kit import *

MODELS = {}
R = math.radians


def model(tint=False):
    """tint=True: painted pale so the game can recolour it."""
    def wrap(fn):
        MODELS[fn.__name__] = fn
        return fn
    return wrap


# ------------------------------------------------------------------ BRAINS

def brain(s, at, size, tris, dark=rgb(214, 70, 135), light=rgb(255, 172, 205)):
    def fold(d):
        q = d * 1.9
        warp = Vector((noise.noise(q), noise.noise(q + Vector((9, 0, 0))), noise.noise(q + Vector((0, 9, 0)))))
        ridge = abs(math.sin((noise.noise(d * 1.6 + warp * 0.75) * 2.0 + d.z * 0.5) * 7.5)) ** 0.55
        split = math.exp(-((d.x / 0.085) ** 2)) * (1 if d.z > -0.25 else 0)
        return ridge * (1 - split), split

    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        ridge, split = fold(d)
        v.co = d * (0.86 + 0.16 * ridge - 0.2 * split)
        if v.co.z < -0.45:
            v.co.z = -0.45 + (v.co.z + 0.45) * 0.35
    mesh = bpy.data.meshes.new("b")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("b", mesh)
    bpy.context.scene.collection.objects.link(obj)
    cut = obj.modifiers.new("d", "DECIMATE")
    cut.ratio = tris / 81920
    done = evaluate(obj)
    bpy.data.objects.remove(obj)
    out = bmesh.new()
    out.from_mesh(done)

    def paint(p, _):
        t = min(1, max(0, (p.length - 0.84) / 0.13)) if p.z > -0.44 else 0.4
        return mix(dark, light, t)
    s.add(out, light, at=at, size=size, sharp=None, paint=paint, ao=0.6)


def face(s, y, z, big=1.0, look=(0, 0), happy=True):
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.62 * big, y, z), (0.5 * big, 0.3 * big, 0.62 * big), 14, ao=0.3)
        s.ball(INK, (side * 0.56 * big + look[0], y - 0.22 * big, z + 0.02 + look[1]), (0.27 * big, 0.14 * big, 0.36 * big), 12, ao=0)
        s.ball(WHITE, (side * 0.56 * big + look[0] - 0.1 * big, y - 0.35 * big, z + 0.17 * big + look[1]), 0.09 * big, 8, ao=0)
        s.ball(HOT, (side * 1.14 * big, y + 0.12 * big, z - 0.55 * big), (0.24 * big, 0.12 * big, 0.15 * big), 8, ao=0)
    if happy:
        # Open grin with a tongue.
        outline = [(math.cos(a) * 0.46 * big, math.sin(a) * 0.46 * big) for a in np.linspace(math.pi, math.tau, 11)]
        s.plate(rgb(120, 20, 60), outline, 0.3 * big, (0, y - 0.06, z - 0.62 * big), ao=0.2)
        s.ball(rgb(255, 110, 130), (0, y - 0.18 * big, z - 0.92 * big), (0.26 * big, 0.1 * big, 0.13 * big), 10, ao=0)


def limbs(s, glove=WHITE, shoe=rgb(70, 160, 250), wave=True):
    skin = rgb(235, 105, 160)
    for side in (-1, 1):
        s.tube(skin, [(side * 0.62, 0, 1.45), (side * 0.66, 0.05, 0.95), (side * 0.7, 0, 0.45)], 0.19)
        s.ball(shoe, (side * 0.74, -0.16, 0.3), (0.42, 0.62, 0.32), 12)
        s.ball(WHITE, (side * 0.74, -0.16, 0.13), (0.47, 0.67, 0.15), 12)
        if wave and side == 1:
            path, hand = [(1.6, 0, 2.5), (2.25, -0.1, 2.75), (2.45, -0.2, 3.5)], (2.5, -0.22, 3.85)
        else:
            path, hand = [(side * 1.6, 0, 2.4), (side * 2.2, -0.15, 1.95), (side * 2.05, -0.5, 1.5)], (side * 2.0, -0.6, 1.3)
        s.tube(skin, path, 0.17)
        s.ball(glove, hand, 0.36, 10)
        for finger in (-1, 0, 1):
            up = 1 if hand[2] > 3 else -1
            s.ball(glove, (hand[0] + finger * 0.22, hand[1] - 0.05, hand[2] + up * 0.32), (0.13, 0.14, 0.2), 8)
        s.ball(glove, (hand[0] - side * 0.36, hand[1] - 0.1, hand[2]), (0.2, 0.14, 0.13), 8)


@model()
def Brainy(s):
    brain(s, (0, 0, 2.75), (1.95, 1.7, 1.62), 2300)
    face(s, -1.55, 2.75)
    limbs(s)


@model()
def Sneaky(s):  # the Fake Brain: Brainy in a very bad disguise
    brain(s, (0, 0, 2.75), (1.95, 1.7, 1.62), 1900)
    face(s, -1.55, 2.8, look=(0.14, 0), happy=False)
    limbs(s, glove=INK, shoe=INK, wave=False)
    for side in (-1, 1):
        s.ring(INK, 0.62, 0.11, (side * 0.7, -1.98, 2.82), 18, 6, rot=(90, 0, 0), ao=0)
        s.blob(rgb(90, 50, 40), [(side * 0.3, -1.95, 2.02, 0.3, 0.16, 0.2), (side * 0.62, -1.92, 1.98, 0.28, 0.15, 0.15), (side * 0.9, -1.85, 2.08, 0.16, 0.12, 0.12)], 0.06, 150)
    s.tube(INK, [(-0.12, -2.02, 2.9), (0.12, -2.02, 2.9)], 0.09, 6)
    s.ball(rgb(255, 180, 130), (0, -2.08, 2.45), (0.3, 0.36, 0.42), 12)
    s.rod(rgb(75, 65, 95), 1.75, 0.22, (0, 0, 4.12), 24, 0.08)
    s.rod(rgb(75, 65, 95), 1.12, 1.05, (0, 0, 4.25), 20, 0.25, r2=1.0)
    s.rod(HOT, 1.16, 0.32, (0, 0, 4.32), 20, 0.05)


@model()
def Fan(s):  # tiny audience member; the game tints it
    skin, dark = rgb(255, 235, 245), rgb(222, 178, 205)
    brain(s, (0, 0, 1.3), (1.3, 1.15, 1.1), 420, dark, skin)
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.42, -0.98, 1.35), (0.34, 0.2, 0.42), 9, ao=0)
        s.ball(INK, (side * 0.38, -1.14, 1.36), (0.17, 0.09, 0.22), 8, ao=0)
        s.tube(dark, [(side * 1.05, 0, 1.3), (side * 1.5, -0.1, 1.9), (side * 1.45, -0.15, 2.5)], 0.14, 6)
        s.ball(skin, (side * 1.45, -0.15, 2.62), 0.24, 8)
    outline = [(math.cos(a) * 0.26, math.sin(a) * 0.26) for a in np.linspace(math.pi, math.tau, 7)]
    s.plate(rgb(120, 20, 60), outline, 0.2, (0, -1.02, 0.95), ao=0)


@model()
def LinkedBrains(s):  # lobby centrepiece
    s.lathe(rgb(115, 80, 215), [(8.2, 0), (8.2, 1.2), (7.4, 1.8)], seg=28, top=rgb(150, 110, 245))
    s.lathe(GOLD, [(7.0, 1.7), (7.0, 2.6), (6.3, 3.1), (3.0, 3.3), (0, 3.3)], seg=28, top=YELLOW)
    for i in range(12):
        a = i / 12 * math.tau
        s.ball(WHITE if i % 2 else CYAN, (math.cos(a) * 7.7, math.sin(a) * 7.7, 1.55), 0.42, 8, ao=0.2)
    for side in (-1, 1):
        s.lathe(rgb(150, 110, 245), [(1.5, 3.1), (0.8, 3.8), (0.65, 5.2), (1.4, 6.0)], (side * 3.9, 0, 0), 14, top=PURPLE)
        brain(s, (side * 3.9, 0, 8.4), (3.1, 2.8, 2.7), 2400)
        face_shape = Shape("f")
        face(face_shape, -2.55, 8.3, 1.5, look=(-side * 0.16, 0))
        for piece in face_shape.pieces:
            piece.transform(Matrix.Translation((side * 3.9, 0, 0)))
            s.pieces.append(piece)
    s.tube(CYAN, arc(0, 9.4, 3.3, 145, 35, 14), 0.34, 8, ao=0)
    for x, z in ((-1.7, 12.2), (0, 12.75), (1.7, 12.2)):
        s.ball(WHITE, (x, 0, z), 0.55, 10, ao=0)


# ------------------------------------------------------------------ LOGO

@model()
def Logo(s):
    font = bpy.data.fonts.load(str(HERE / "FredokaOne.ttf"))
    for word, z, color, top in (("SAME", 6.1, HOT, rgb(255, 150, 190)), ("BRAIN", 0, GOLD, rgb(255, 232, 110))):
        for grow, depth, y, c, t in ((0.0, 1.1, 0, color, top), (0.42, 0.9, 0.55, INK, rgb(80, 50, 140))):
            curve = bpy.data.curves.new("t", "FONT")
            curve.body, curve.font, curve.align_x, curve.size = word, font, "CENTER", 7.6
            curve.space_character = 1.09
            curve.extrude, curve.offset, curve.resolution_u = depth, grow, 2
            curve.bevel_depth, curve.bevel_resolution = (0.16 if grow == 0 else 0), 0
            obj = bpy.data.objects.new("t", curve)
            bpy.context.scene.collection.objects.link(obj)
            bm = bmesh.new()
            bm.from_mesh(evaluate(obj))
            bpy.data.objects.remove(obj)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
            bmesh.ops.triangulate(bm, faces=bm.faces)
            bm.transform(Matrix.Rotation(R(90), 4, "X"))
            s.add(bm, c, t, at=(0, y, z), sharp=40, ao=0.5)


# ------------------------------------------------------------------ ISLANDS AND NATURE

@model()
def Island(s):  # radius 10, top at z = 0; stretched to size by the game
    def wave(a, z):
        return 1 + 0.035 * math.sin(a * 5 + z) + 0.03 * math.sin(a * 9 + 1.3 + z * 0.7) + 0.02 * math.sin(a * 17)
    rock, deep = rgb(190, 135, 130), rgb(105, 75, 140)
    outline = [(0, -10.5), (1.6, -9.6), (2.4, -8.3), (4.6, -7.2), (5.2, -5.9), (7.3, -5), (7.6, -3.8), (9.1, -3.0), (9.0, -1.8), (9.75, -0.9)]
    s.lathe(deep, outline, seg=44, wave=lambda a, z: wave(a, z) * (1 + (0.34 * noise.noise(Vector((math.cos(a) * 2.6, math.sin(a) * 2.6, z * 0.35))) + 0.14 * noise.noise(Vector((math.cos(a) * 7, math.sin(a) * 7, z)))) * min(1, -z / 2.2)), top=rock, sharp=18)
    # Grass lip that drips over the edge.
    bm = bmesh.new()
    seg = 88
    rings = []
    for r, z, drip in ((9.0, 0, 0), (9.75, -0.05, 0), (10.08, -0.3, 0.1), (10.05, -0.75, 1), (9.72, -0.8, 1)):
        ring = []
        for i in range(seg):
            a = i / seg * math.tau
            d = drip * (0.45 + 0.75 * abs(math.sin(a * 11 + math.sin(a * 3) * 2)) ** 1.5)
            ring.append(bm.verts.new((math.cos(a) * r * wave(a, 0), math.sin(a) * r * wave(a, 0), z - d)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            bm.faces.new((a[i], b[i], b[(i + 1) % seg], a[(i + 1) % seg]))
    s.add(bm, rgb(70, 170, 95), rgb(140, 228, 110), sharp=None)
    s.lathe(rgb(140, 228, 110), [(9.0, 0), (0, 0.001)], seg=88, wave=wave)
    rng = random.Random(5)
    for i in range(9):
        a, r = rng.uniform(0, math.tau), rng.uniform(2, 7)
        z = -8.2 + r * 0.75
        s.rod(rgb(130, 95, 150), 0.0, 1.0, (math.cos(a) * r, math.sin(a) * r, z - 1.6), 7, r2=0.75, size=(1, 1, 2.6), sharp=20, top=rock)


def crown(s, balls, dark, light, tris, voxel=0.35):
    zs = [b[2] for b in balls]
    lo, hi = min(zs) - 2, max(zs) + 2.5

    def paint(p, _):
        return mix(dark, light, min(1, max(0, (p.z - lo) / (hi - lo) + 0.18 * noise.noise(p * 0.8))))
    s.blob(light, balls, voxel, tris, 3, 0.35, paint=paint)


@model(tint=True)
def TreePuff(s):
    bark = rgb(120, 75, 70)
    s.tube(bark, [(0, 0, -0.4), (0.15, 0, 2.5), (-0.1, 0.1, 5), (0.1, 0, 7)], lambda t: 1.15 - 0.55 * t, 9, top=rgb(185, 120, 85))
    s.tube(bark, [(0, 0, 4), (1.4, -0.3, 5.4), (2.2, -0.4, 6.6)], 0.35, 7, top=rgb(185, 120, 85))
    for a in (20, 140, 260):
        s.tube(bark, [(0, 0, 0.9), (math.cos(R(a)) * 1.2, math.sin(R(a)) * 1.2, 0.2), (math.cos(R(a)) * 2, math.sin(R(a)) * 2, -0.3)], lambda t: 0.5 - 0.3 * t, 6)
    crown(s, [(0, 0, 10, 3.9), (3, 0.4, 8.4, 2.5), (-2.9, -0.5, 8.7, 2.7), (0.5, -2.5, 8.6, 2.4), (-0.4, 2.7, 9, 2.5), (0.6, 0.2, 12.9, 2.5)],
          rgb(150, 165, 175), WHITE, 900)


@model()
def Swirl(s):  # lollipop tree
    s.rod(rgb(255, 235, 245), 0.42, 9, seg=10, top=WHITE)
    a, b = rgb(255, 95, 150), rgb(255, 245, 250)

    def paint(p, _):
        ang = math.atan2(p.z, p.x)
        r = math.hypot(p.x, p.z)
        t = math.sin(ang * 3 + r * 5.2)
        return mix(a, b, min(1, max(0, t * 3 + 0.5)))
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=18, radius=1)
    bm.transform(Matrix.Rotation(R(90), 4, "X"))
    s.add(bm, a, at=(0, 0, 11), size=(3.7, 0.95, 3.7), sharp=None, paint=paint, ao=0.3)
    s.ring(b, 3.65, 0.42, (0, 0, 11), 28, 7, rot=(90, 0, 0))
    for side in (-1, 1):
        s.ball(HOT, (side * 0.95, -0.35, 7.0), (0.95, 0.4, 0.62), 10, rot=(0, side * -18, 0))
    s.ball(rgb(255, 60, 120), (0, -0.4, 7.0), 0.42, 8)


@model()
def Mushroom(s):  # bouncy!
    s.lathe(rgb(235, 205, 190), [(1.9, -0.2), (1.45, 0.6), (1.2, 2.0), (1.5, 3.2)], seg=16, top=CREAM, sharp=None)
    dots = [(0, 90), (0, 38), (72, 42), (144, 36), (216, 42), (288, 38), (36, 12), (108, 14), (180, 10), (252, 14), (324, 12)]
    s.lathe(rgb(215, 45, 85), [(1.4, 3.05), (3.6, 2.7), (4.25, 3.1), (4.1, 4.2), (3.2, 5.4), (1.7, 6.2), (0, 6.45)], seg=26, top=rgb(255, 95, 120), sharp=None)
    for az, el in dots:
        d = Vector((math.cos(R(az)) * math.cos(R(el)), math.sin(R(az)) * math.cos(R(el)), math.sin(R(el))))
        p = Vector((d.x * 3.95, d.y * 3.95, 3.3 + d.z * 3.02))
        q = d.to_track_quat("Z", "Y").to_euler()
        s.ball(WHITE, p, (0.8, 0.8, 0.28), 10, rot=[math.degrees(x) for x in q], ao=0.2)
    s.ring(CREAM, 1.75, 0.28, (0, 0, 2.6), 16, 6)
    for side in (-1, 1):
        s.ball(INK, (side * 0.5, -1.25, 1.75), (0.17, 0.1, 0.27), 8, ao=0)
        s.ball(PINK, (side * 0.86, -1.2, 1.4), (0.18, 0.08, 0.11), 7, ao=0)
    s.tube(INK, arc(0, 1.55, 0.28, 200, 340, 5, -1.36), 0.06, 5, ao=0)


@model()
def Flowers(s):
    rng = random.Random(2)
    for i, c in enumerate((HOT, YELLOW, WHITE, PURPLE, ORANGE)):
        a = i / 5 * math.tau
        x, y, h = math.cos(a) * 1.25, math.sin(a) * 1.1, 1.5 + rng.random() * 0.9
        s.tube(LEAF, [(x * 0.7, y * 0.7, -0.1), (x * 0.9, y * 0.9, h * 0.6), (x, y, h)], 0.09, 5)
        for p in range(5):
            q = p / 5 * math.tau
            s.ball(c, (x + math.cos(q) * 0.33, y + math.sin(q) * 0.33, h + 0.05), (0.27, 0.27, 0.12), 7, ao=0.3)
        s.ball(YELLOW if c is not YELLOW else ORANGE, (x, y, h + 0.12), 0.2, 7, ao=0.2)
    for i in range(9):
        a = i / 9 * math.tau + 0.3
        s.tube(LEAF, [(math.cos(a) * 0.5, math.sin(a) * 0.5, -0.1), (math.cos(a) * 1.0, math.sin(a) * 1.0, 0.7), (math.cos(a) * 1.6, math.sin(a) * 1.6, 0.85)], lambda t: 0.17 * (1 - t * 0.85), 5, top=GREEN)


@model(tint=True)
def Bush(s):
    crown(s, [(0, 0, 0.9, 1.7), (1.6, 0.2, 0.6, 1.25), (-1.6, -0.1, 0.65, 1.3), (0.3, -1.0, 0.5, 1.2)], rgb(140, 155, 165), WHITE, 340, 0.22)
    for i in range(7):
        a = i * 2.4
        s.ball(HOT if i % 2 else YELLOW, (math.cos(a) * 1.35, math.sin(a) * 1.1 - 0.2, 1.4 + 0.5 * math.sin(i * 3)), 0.24, 7, ao=0)


@model()
def Rocks(s):
    s.ico(rgb(130, 105, 160), (0, 0, 0.8), (2.1, 1.7, 1.6), 2, 0.5, 1, top=rgb(200, 180, 220), flat=True)
    s.ico(rgb(130, 105, 160), (2.0, -0.6, 0.4), (1.1, 1.0, 0.9), 2, 0.5, 2, top=rgb(200, 180, 220), flat=True)
    s.ico(rgb(130, 105, 160), (-1.7, -0.9, 0.35), (0.9, 0.9, 0.7), 1, 0.4, 3, top=rgb(200, 180, 220), flat=True)
    s.blob(GREEN, [(0, 0, 2.05, 1.0, 0.85, 0.35), (0.7, -0.3, 1.8, 0.6, 0.5, 0.35)], 0.13, 140)


@model()
def Cloud(s):
    light = WHITE

    def paint(p, _):
        return mix(rgb(190, 200, 245), light, min(1, max(0, (p.z + 3.5) / 5)))
    s.blob(light, [(0, 0, 0, 6, 4.5, 4.2), (6, 0.6, -0.8, 4.4, 3.6, 3), (-6, -0.4, -0.6, 4.8, 3.8, 3.3), (2.6, -1, 2.6, 3.7, 3.2, 3), (-2.6, 0.8, 2.2, 3.5, 3, 2.8), (10, 0, -1.6, 2.5, 2.2, 1.7), (-10.3, 0, -1.5, 2.6, 2.2, 1.8)], 0.55, 850, paint=paint)


@model()
def Balloon(s):
    stripes = [HOT, YELLOW, CYAN, WHITE]
    outline = [(0.9, 4.6), (2.2, 6.2), (4.2, 8.6), (5.4, 11.4), (5.3, 14), (4.1, 16.3), (2.1, 17.8), (0, 18.3)]

    def paint(p, f):
        a = math.atan2(f.calc_center_median().y, f.calc_center_median().x)
        return stripes[int((a / math.tau * 16) % 16) // 2 % 4]
    s.lathe(HOT, outline, seg=32, sharp=None, paint=paint, wave=lambda a, z: 1 + 0.025 * abs(math.sin(a * 8)))
    s.ring(INK, 1.0, 0.18, (0, 0, 4.6), 16, 6)
    s.lathe(rgb(165, 100, 60), [(0, 0), (1.25, 0), (1.6, 2.1), (1.3, 2.1), (1.1, 0.4), (0, 0.4)], seg=14, top=rgb(225, 160, 95), sharp=30)
    s.ring(rgb(120, 70, 50), 1.5, 0.2, (0, 0, 2.1), 14, 6)
    for i in range(4):
        a = R(45 + i * 90)
        s.tube(INK, [(math.cos(a) * 1.4, math.sin(a) * 1.4, 2.1), (math.cos(a) * 0.95, math.sin(a) * 0.95, 4.6)], 0.07, 5)
    brain(s, (0, 0, 2.6), (0.95, 0.85, 0.8), 360)
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.32, -0.74, 2.7), (0.24, 0.14, 0.3), 8, ao=0)
        s.ball(INK, (side * 0.29, -0.85, 2.7), (0.12, 0.07, 0.16), 7, ao=0)


# ------------------------------------------------------------------ LOBBY FURNITURE

@model(tint=True)
def Portal(s):
    pale, white = rgb(235, 235, 245), WHITE
    s.lathe(rgb(150, 145, 175), [(7.6, 0), (7.6, 0.7), (6.9, 1.2), (0, 1.25)], seg=28, top=white)
    n = 18
    for i in range(n):
        a = i / n * math.tau + 0.17
        s.box(pale if i % 2 else rgb(175, 165, 195), (math.cos(a) * 6.3, 0, 8 + math.sin(a) * 6.3), (2.05, 2.1, 1.9), 0.4, rot=(0, -math.degrees(a) + 90, 0), top=white if i % 2 else rgb(200, 190, 215))
    s.ring(white, 5.1, 0.34, (0, 0, 8), 30, 7, rot=(90, 0, 0), ao=0.2)
    for side in (-1, 1):
        s.lathe(rgb(150, 145, 175), [(1.5, 1), (1.1, 1.8), (0.9, 4), (1.4, 4.8), (0, 5.4)], (side * 7.4, 0, 0), 12, top=white, sharp=30)
        s.ball(YELLOW, (side * 7.4, 0, 5.8), 0.85, 10, ao=0.1)
    brain(s, (0, -0.1, 15.4), (1.9, 1.5, 1.5), 700)
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.6, -1.35, 15.5), (0.45, 0.26, 0.55), 10, ao=0)
        s.ball(INK, (side * 0.54, -1.56, 15.5), (0.23, 0.12, 0.3), 9, ao=0)


@model()
def BoardFrame(s):  # opening is 22 wide, 25 tall, centred 16 up
    s.box(PURPLE, (0, 0.55, 16), (25, 1.2, 28), 0.5, top=rgb(170, 125, 250))
    for x in (-12, 12):
        s.rod(GOLD, 1.25, 31, (x, 0, 0), 12, 0.3, top=YELLOW)
        s.ball(HOT, (x, 0, 31.6), 1.7, 12)
        for z in range(3, 30, 4):
            s.ball(WHITE if z % 8 == 3 else CYAN, (x, -1.2, z), 0.45, 8, ao=0)
    for z in (2.6, 29.4):
        s.tube(YELLOW, [(-12, -0.2, z), (12, -0.2, z)], 0.85, 10)
    # Trophy on top.
    s.lathe(GOLD, [(1.9, 30), (1.6, 30.7), (0.5, 31.4), (0.5, 32.3), (2.4, 33.8), (2.9, 36.2), (2.5, 36.2), (2.0, 34.4), (0, 33.4)], seg=18, top=rgb(255, 235, 130), sharp=30)
    for side in (-1, 1):
        s.tube(GOLD, [(side * x, 0, z) for x, z in ((2.4, 33.8), (3.7, 33.9), (4.1, 35), (3.5, 35.9), (2.8, 35.8))], 0.28, 6)


@model()
def Speaker(s):
    s.box(rgb(60, 45, 105), (0, 0, 4), (5, 4, 8), 0.5, top=rgb(105, 75, 175))
    for z, r, c in ((2.7, 1.75, HOT), (6.1, 1.15, CYAN)):
        s.ring(c, r, 0.28, (0, -2.0, z), 20, 6, rot=(90, 0, 0), ao=0.2)
        s.lathe(INK, [(r, 0), (r * 0.45, -0.55), (0, -0.55)], (0, -2.05, z), 20, rot=(90, 0, 0), ao=0.4)
        s.ball(c, (0, -1.75, z), (r * 0.36, 0.45, r * 0.36), 10)
    for side in (-1, 1):
        s.ball(YELLOW, (side * 1.9, -2.0, 7.3), 0.22, 7, ao=0)


@model()
def Lamp(s):
    s.lathe(rgb(110, 75, 205), [(1.1, 0), (0.9, 0.7), (0.35, 1.1), (0.3, 8.4), (0.7, 8.8)], seg=12, top=rgb(160, 115, 250), sharp=35)
    s.ball(rgb(255, 245, 190), (0, 0, 10), (1.35, 1.35, 1.45), 14, top=WHITE, ao=0)
    s.lathe(rgb(110, 75, 205), [(1.45, 10.9), (0.9, 11.6), (0.2, 11.9), (0, 12.5)], seg=12, top=HOT)


@model()
def Cannon(s):  # fires players across the lobby
    s.lathe(RED, [(3.0, 0), (3.0, 0.8), (2.4, 1.3), (0, 1.3)], seg=22, top=rgb(255, 120, 110))
    for side in (-1, 1):
        s.box(YELLOW, (side * 1.9, 0, 2.5), (0.7, 2.6, 3.2), 0.3)
        s.rod(GOLD, 0.7, 0.5, (side * 2.2, 0, 3.4), 12, 0.1, rot=(0, side * 90, 0))
    tilt = (38, 0, 0)
    body = [(0, -2.4), (1.5, -2.1), (1.95, -0.8), (1.75, 1.5), (1.6, 4.0), (2.0, 4.3), (2.0, 5.0), (1.55, 5.0), (1.4, 1.0), (0, 0.8)]
    s.lathe(rgb(60, 95, 210), body, (0, 0, 3.5), 20, rot=tilt, top=rgb(110, 190, 255), sharp=35)
    for t in (0.2, 2.6):
        d = Vector((0, -math.sin(R(38)), math.cos(R(38)))) * t
        s.ring(WHITE, 1.88 - t * 0.05, 0.2, (0, d.y, 3.5 + d.z), 20, 6, rot=tilt)


@model()
def Arch(s):  # obby entrance
    path = [(-6, 0, 0), (-6.2, 0, 4), (-5.6, 0, 8)] + arc(0, 8, 5.2, 170, 10, 10) + [(5.6, 0, 8), (6.2, 0, 4), (6, 0, 0)]
    cols = [HOT, WHITE]

    def paint(p, f):
        c = f.calc_center_median()
        return cols[int((c.z * 0.5 + c.x * 0.35 + 40)) % 2]
    dense = []
    for a, b in zip(path, path[1:]):
        dense += [tuple(Vector(a).lerp(Vector(b), t / 3)) for t in range(3)]
    s.tube(HOT, dense + [path[-1]], 0.95, 10, paint=paint)
    for x in (-6, 6):
        s.rod(PURPLE, 1.7, 1.0, (x, 0, 0), 14, 0.3)
    star(s, (0, -0.4, 14.4), 2.0)


def star(s, at, size, color=GOLD, top=rgb(255, 238, 120), points=5, depth=0.8):
    outline = []
    for i in range(points * 2):
        a = R(90) + i / (points * 2) * math.tau
        r = size * (1 if i % 2 == 0 else 0.52)
        outline.append((math.cos(a) * r, math.sin(a) * r))
    s.plate(color, outline, depth, at, 0.16, top=top, ao=0.3)


@model()
def Star(s):
    star(s, (0, 0, 0), 1.5)
    for side in (-1, 1):
        s.ball(INK, (side * 0.32, -0.42, 0.12), (0.12, 0.08, 0.2), 7, ao=0)


@model()
def Coin(s):
    s.rod(GOLD, 1.3, 0.4, (0, 0.2, 0), 26, 0.1, rot=(90, 0, 0), top=YELLOW, ao=0.2)
    s.ring(rgb(255, 235, 130), 1.1, 0.14, (0, 0, 0), 26, 6, rot=(90, 0, 0), size=(1, 1, 2), ao=0)
    brain(s, (0, 0, 0), (0.75, 0.36, 0.62), 420, rgb(235, 150, 20), rgb(255, 232, 110))


# ------------------------------------------------------------------ SHOW STAGE

@model(tint=True)
def StageFrame(s):  # opening 46 x 22, centred 19 up, front at y = 0
    pale = rgb(235, 235, 245)
    folds = 7
    for side in (-1, 1):
        bm = bmesh.new()
        cols, rows = folds * 6, 8
        grid = []
        for j in range(rows + 1):
            z = 2 + j / rows * 32
            pinch = 1 - 0.42 * math.exp(-((z - 11) / 5) ** 2)
            row = []
            for i in range(cols + 1):
                t = i / cols
                x = 24.5 + 9.5 * (1 - (1 - t) * pinch)
                row.append(bm.verts.new((side * x, -0.9 * math.sin(t * folds * math.tau) * (0.6 + 0.4 * (1 - j / rows)), z)))
            grid.append(row)
        for j in range(rows):
            for i in range(cols):
                quad = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
                bm.faces.new(quad if side == 1 else quad[::-1])
        s.add(bm, rgb(200, 185, 205), WHITE, sharp=None)
        s.tube(GOLD, [(side * x, y, 11) for x, y in ((28, -1.2), (31, -1.6), (34, -1.2), (34.3, 0.6))], 0.45, 7)
        s.ball(YELLOW, (side * 28, -1.4, 10), (0.7, 0.7, 1.1), 9)
        s.rod(GOLD, 1.3, 37, (side * 24.4, 0.4, 0), 12, 0.3, top=YELLOW)
        s.ball(HOT, (side * 24.4, 0.4, 38), 2.1, 12)
    # Scalloped valance.
    for i in range(9):
        x = -26.7 + i * 6.7
        s.ball(pale, (x, -0.5, 33.5), (3.7, 1.2, 3.6), 14, top=WHITE)
    s.box(GOLD, (0, 0, 36), (70, 2.4, 2.6), 0.6, top=YELLOW)
    for i in range(17):
        s.ball(WHITE if i % 2 else CYAN, (-32 + i * 4, -1.4, 36), 0.62, 8, ao=0)
    for i in range(13):
        x = -24 + i * 4
        s.ball(YELLOW if i % 2 else WHITE, (x, -0.5, 6.7), 0.5, 7, ao=0)


@model()
def Throne(s):  # seat top at 4.8, sitter faces -Y
    s.lathe(PURPLE, [(8.6, 0), (8.6, 0.9), (8.0, 1.4)], seg=30, top=rgb(170, 125, 250))
    s.lathe(GOLD, [(7.0, 1.3), (7.0, 2.2), (6.4, 2.7), (0, 2.75)], seg=30, top=YELLOW)
    s.lathe(rgb(215, 45, 85), [(5.6, 2.7), (5.4, 3.0), (0, 3.05)], seg=26, top=rgb(255, 95, 120))
    s.box(GOLD, (0, 0, 3.7), (6.4, 5.2, 1.6), 0.4, top=YELLOW)
    s.box(HOT, (0, -0.1, 4.5), (4.7, 4.5, 0.9), 0.4, top=rgb(255, 130, 175))
    back = [(-3.1, 0), (3.1, 0), (3.5, 5), (3.3, 8), (2.2, 9.4), (0, 10.2), (-2.2, 9.4), (-3.3, 8), (-3.5, 5)]
    s.plate(GOLD, back, 1.4, (0, 2.6, 4), 0.35, top=YELLOW)
    s.plate(HOT, [(x * 0.78, 0.9 + z * 0.8) for x, z in back], 0.5, (0, 1.85, 4), 0.2, top=rgb(255, 130, 175))
    for x, z in ((-1.2, 7), (1.2, 7), (0, 8.6), (-1.2, 10.2), (1.2, 10.2), (0, 5.6), (0, 11.4)):
        s.ball(YELLOW, (x, 1.55, z), 0.28, 8, ao=0)
    for side in (-1, 1):
        s.box(GOLD, (side * 3.1, -0.2, 6.6), (1.2, 4.6, 0.9), 0.4, top=YELLOW)
        s.tube(GOLD, [(side * 3.1, -2, 4), (side * 3.3, -2.2, 5.4), (side * 3.1, -2.1, 6.6)], 0.5, 8)
        s.ball(CYAN, (side * 3.1, -2.6, 6.7), 0.75, 10, ao=0.2)
        s.tube(GOLD, [(side * 3.2, 2.6, 4), (side * 3.9, 2.6, 8), (side * 3.6, 2.6, 13)], 0.55, 8, top=YELLOW)
        s.ball(HOT, (side * 3.6, 2.6, 13.9), 0.95, 12)
    crown_shape = [(1.9, 0), (2.1, 1.1)]
    s.lathe(GOLD, crown_shape + [(1.8, 1.1), (1.6, 0)], (0, 2.4, 14.1), 20, top=YELLOW, sharp=30)
    for i in range(6):
        a = i / 6 * math.tau
        s.rod(YELLOW, 0.62, 1.5, (math.cos(a) * 1.9, 2.4 + math.sin(a) * 1.9, 15), 8, r2=0.05)
        s.ball(CYAN if i % 2 else HOT, (math.cos(a) * 1.9, 2.4 + math.sin(a) * 1.9, 16.6), 0.33, 8, ao=0)


def _dais(s, low, high, trim, carpet):  # the round step under every throne
    s.lathe(low, [(8.6, 0), (8.6, 0.9), (8.0, 1.4)], seg=30, top=high)
    s.lathe(trim, [(7.0, 1.3), (7.0, 2.2), (6.4, 2.7), (0, 2.75)], seg=30, top=mix(trim, WHITE, 0.35))
    s.lathe(carpet, [(5.6, 2.7), (5.4, 3.0), (0, 3.05)], seg=26, top=mix(carpet, WHITE, 0.25))


@model()
def Crown(s):
    s.lathe(GOLD, [(5.0, 0), (5.3, 0.3), (5.3, 2.4), (5.0, 2.7), (4.5, 2.7), (4.5, 0)], seg=32, top=YELLOW, sharp=30)
    s.lathe(rgb(200, 40, 85), [(4.4, 0.4), (4.7, 3.2), (3.6, 5.4), (0, 6.4)], seg=20, top=rgb(255, 95, 130))
    for i in range(8):
        a = i / 8 * math.tau - math.pi / 2
        c, d = math.cos(a), math.sin(a)
        tall = 5.4 if i % 2 == 0 else 3.9
        s.rod(GOLD, 1.75, tall, (c * 4.6, d * 4.6, 2.2), 4, r2=0.12, top=rgb(255, 238, 120), rot=(0, 0, math.degrees(a)), size=(0.45, 1, 1))
        s.ball(CYAN if i % 2 else HOT, (c * 4.65, d * 4.65, 2.4 + tall), 0.72, 10, ao=0)
        s.ball(HOT if i % 2 else CYAN, (c * 5.35, d * 5.35, 1.35), (0.62, 0.62, 0.75), 10, ao=0.1)


@model()
def ThroneDuck(s):
    _dais(s, rgb(60, 150, 240), rgb(130, 210, 255), WHITE, CYAN)
    yellow, light = rgb(250, 190, 40), rgb(255, 235, 110)
    s.blob(yellow, [(0, 0.4, 4.0, 4.3, 4.6, 1.5), (0, 3.4, 6.2, 3.3, 1.7, 3.6), (0, 3.3, 11.2, 3.0, 2.7, 2.7), (0, 4.6, 5.0, 2.0, 2.4, 1.6), (0, 6.2, 6.0, 0.9, 1.2, 0.9)], 0.35, 1100, top=light)
    s.box(rgb(255, 145, 50), (0, -0.4, 4.6), (4.6, 4.4, 0.7), 0.3, top=rgb(255, 185, 90))
    for side in (-1, 1):
        s.ball(yellow, (side * 3.7, 0.2, 5.6), (0.9, 2.7, 1.5), 14, top=light)
        s.ball(WHITE, (side * 1.15, 0.85, 12.0), (0.72, 0.4, 0.95), 12, ao=0)
        s.ball(INK, (side * 1.05, 0.5, 12.0), (0.36, 0.2, 0.5), 9, ao=0)
        s.ball(PINK, (side * 1.95, 1.15, 10.9), (0.5, 0.25, 0.32), 8, ao=0)
    s.ball(ORANGE, (0, 0.2, 10.75), (1.5, 1.3, 0.42), 14, top=rgb(255, 175, 80), ao=0.2)
    s.ball(rgb(235, 110, 40), (0, 0.4, 10.3), (1.1, 1.0, 0.32), 12, ao=0.2)


@model()
def ThroneCandy(s):
    _dais(s, HOT, PINK, WHITE, CYAN)
    s.box(PINK, (0, 0, 3.7), (6.4, 5.2, 1.6), 0.5, top=rgb(255, 205, 225))
    s.box(CYAN, (0, -0.1, 4.5), (4.7, 4.5, 0.9), 0.4, top=WHITE)

    def spiral(p, _):
        r = math.hypot(p.x, p.y)
        return HOT if (math.atan2(p.y, p.x) / math.tau * 6 + r * 1.1) % 2 < 1 else WHITE
    s.box(PINK, (0, 2.7, 6.6), (5.2, 1.0, 5.0), 0.4, top=rgb(255, 205, 225))
    rim = [(r, 0.55) for r in np.linspace(3.5, 0.3, 9)] + [(0, 0.55)]
    s.lathe(HOT, [(0, -0.55), (3.5, -0.55), (3.75, 0)] + rim, (0, 2.4, 11.2), 36, rot=(90, 0, 0), paint=spiral, sharp=40)
    for side in (-1, 1):
        for i in range(7):
            s.rod(HOT if i % 2 else WHITE, 0.55, 0.95, (side * 3.3, 2.6, 3 + i * 0.95), 12, ao=0.4)
        s.ball(YELLOW, (side * 3.3, 2.6, 10.2), 0.95, 12, top=WHITE)
        s.box(HOT, (side * 3.1, -0.2, 6.3), (1.1, 4.4, 1.0), 0.45, top=PINK)
        s.ball((GREEN, YELLOW)[side > 0], (side * 3.1, -2.5, 6.5), 0.85, 12, top=WHITE)
        s.ball((YELLOW, CYAN)[side > 0], (side * 5.2, -4.0, 3.3), (1.0, 1.0, 0.8), 12, top=WHITE)


@model()
def ThroneIce(s):
    deep, pale = rgb(60, 130, 230), rgb(215, 248, 255)
    _dais(s, rgb(110, 170, 240), WHITE, pale, rgb(120, 200, 255))
    s.box(rgb(110, 190, 250), (0, 0, 3.7), (6.4, 5.2, 1.6), 0.3, seg=1, top=pale, flat=True)
    s.box(WHITE, (0, -0.1, 4.5), (4.7, 4.5, 0.9), 0.4)
    for x, h, w in ((0, 13.5, 1.9), (-2.0, 10.8, 1.5), (2.0, 11.4, 1.5), (-3.6, 7.6, 1.15), (3.6, 7.0, 1.15), (-4.9, 4.4, 0.8), (4.9, 4.8, 0.8)):
        s.lathe(deep, [(w * 0.8, 0), (w, h * 0.72), (0, h)], (x, 2.9 + abs(x) * 0.1, 2.6), 6, top=pale, sharp=5, flat=True, rot=(0, x * 2.2, 15 * x))
    for side in (-1, 1):
        s.box(rgb(120, 200, 255), (side * 3.1, -0.2, 6.0), (1.1, 4.4, 1.0), 0.3, seg=1, top=WHITE, flat=True)
        s.ball(WHITE, (side * 4.7, -3.7, 3.4), (1.5, 1.2, 0.8), 12, top=WHITE)
        for k in range(3):
            s.lathe(deep, [(0.55 - k * 0.1, 0), (0.5, 1.4 + k * 0.6), (0, 2.2 + k * 0.7)], (side * (5.4 + k * 0.5), -1.6 + k * 1.3, 2.4), 6, top=pale, sharp=5, flat=True, rot=(0, side * 14, 0))


@model()
def ThroneRocket(s):
    _dais(s, PURPLE, rgb(170, 125, 250), rgb(190, 200, 225), rgb(70, 70, 120))
    s.box(rgb(200, 210, 230), (0, 0, 3.7), (6.2, 5.2, 1.6), 0.5, top=WHITE)
    s.box(BLUE, (0, -0.1, 4.5), (4.7, 4.5, 0.9), 0.4, top=CYAN)
    s.lathe(rgb(215, 222, 240), [(2.3, 0), (3.1, 2.5), (3.2, 5.6), (2.6, 8.4)], (0, 3.4, 3.4), 24, top=WHITE)
    s.lathe(RED, [(2.72, 0), (2.6, 0.5), (1.6, 2.7), (0, 4.0)], (0, 3.4, 11.7), 24, top=rgb(255, 125, 110))
    s.ball(YELLOW, (0, 3.4, 15.8), 0.55, 10, ao=0)
    s.ring(GOLD, 1.15, 0.28, (0, 0.45, 9.4), 20, 8, rot=(90, 0, 0))
    s.ball(CYAN, (0, 0.55, 9.4), (1.1, 0.3, 1.1), 14, top=WHITE, ao=0)
    for side in (-1, 1):
        s.plate(RED, [(0, 0), (2.6, -1.3), (2.9, 1.2), (0, 5.0)] if side > 0 else [(0, 5.0), (-2.9, 1.2), (-2.6, -1.3), (0, 0)], 0.6, (side * 2.7, 3.4, 4.4), 0.12, top=rgb(255, 125, 110))
        s.box(RED, (side * 3.1, -0.2, 6.0), (1.1, 4.4, 0.9), 0.4, top=rgb(255, 125, 110))
        s.ball((GREEN, YELLOW)[side > 0], (side * 3.1, -1.9, 6.6), 0.45, 9, ao=0)
        s.blob(ORANGE, [(side * 4.6, 3.0, 2.9, 1.0, 1.0, 0.9), (side * 5.3, 2.4, 2.6, 0.9, 0.9, 0.7), (side * 4.9, 3.9, 2.5, 0.8, 0.8, 0.7)], 0.3, 150, top=YELLOW, ao=0.1)


@model()
def ThroneCactus(s):
    _dais(s, rgb(215, 150, 90), rgb(250, 210, 140), rgb(235, 185, 110), rgb(255, 145, 90))
    green, light = rgb(40, 140, 80), rgb(120, 215, 110)
    ribs = lambda a, z: 1 + 0.07 * math.cos(a * 10)
    s.box(rgb(205, 110, 65), (0, 0, 3.7), (6.2, 5.2, 1.6), 0.5, top=rgb(245, 165, 100))
    s.box(HOT, (0, -0.1, 4.5), (4.7, 4.5, 0.9), 0.4, top=PINK)
    s.lathe(green, [(2.3, 0), (2.9, 2), (3.0, 7), (2.4, 9.6), (1.2, 10.9), (0, 11.2)], (0, 3.4, 2.9), 40, top=light, wave=ribs, sharp=50)
    for side in (-1, 1):
        s.tube(green, [(side * x, 3.2, z) for x, z in ((2.4, 6.6), (3.9, 6.6), (4.8, 7.2), (5.0, 8.4), (5.0, 10.2 + side * 0.7))], 0.95, 12, top=light)
        s.ball(PINK, (side * 5.0, 3.2, 11.4 + side * 0.7), (0.7, 0.7, 0.45), 9, top=WHITE)
        s.box(green, (side * 3.1, -0.2, 6.0), (1.1, 4.4, 1.0), 0.5, top=light)
        s.ball(WHITE, (side * 1.0, 0.5, 10.6), (0.68, 0.34, 0.85), 12, ao=0)
        s.ball(INK, (side * 0.9, 0.2, 10.6), (0.34, 0.18, 0.46), 9, ao=0)
        s.ball(PINK, (side * 1.75, 0.65, 9.6), (0.42, 0.2, 0.28), 8, ao=0)
    s.tube(INK, [(-0.6, 0.35, 9.5), (-0.3, 0.25, 9.2), (0.3, 0.25, 9.2), (0.6, 0.35, 9.5)], 0.13, 6, ao=0)
    for i in range(7):
        a = i / 7 * math.tau
        s.ball(HOT, (math.cos(a) * 1.0, 3.4 + math.sin(a) * 1.0, 14.3), (0.75, 0.75, 0.35), 8, top=PINK)
    s.ball(YELLOW, (0, 3.4, 14.6), 0.62, 10, ao=0)


def _podium(s, height, color, top):
    s.box(color, (0, 0, (height - 0.3) / 2), (8, 8, height - 0.3), 0.2, top=top)
    s.box(WHITE, (0, 0, height - 0.35), (8.5, 8.5, 0.7), 0.3)
    star(s, (0, -4.2, height * 0.5), min(2.6, height * 0.44), WHITE, WHITE, 5, 0.5)


@model()
def Podium1(s):
    _podium(s, 7, GOLD, YELLOW)


@model()
def Podium2(s):
    _podium(s, 5, rgb(165, 175, 215), rgb(225, 232, 250))


@model()
def Podium3(s):
    _podium(s, 3.5, rgb(205, 115, 65), rgb(245, 170, 115))


@model()
def Trophy(s):
    s.lathe(PURPLE, [(1.7, 0), (1.7, 0.8), (1.3, 1.1)], seg=18, top=rgb(170, 125, 250))
    s.lathe(GOLD, [(1.2, 1.0), (0.45, 1.6), (0.4, 2.3), (1.7, 3.3), (2.2, 5.3), (1.85, 5.3), (1.4, 3.7), (0, 3)], seg=20, top=rgb(255, 238, 130), sharp=30)
    for side in (-1, 1):
        s.tube(GOLD, [(side * x, 0, z) for x, z in ((1.7, 3.3), (2.8, 3.4), (3.2, 4.3), (2.8, 5.1), (2.1, 5.0))], 0.22, 7)
    brain(s, (0, 0, 5.6), (1.7, 1.5, 1.35), 900)
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.52, -1.32, 5.9), (0.38, 0.22, 0.46), 10, ao=0)
        s.ball(INK, (side * 0.47, -1.5, 5.9), (0.19, 0.1, 0.25), 8, ao=0)


@model()
def Slimey(s):  # lives in the slime pit
    dark, light = rgb(60, 185, 70), rgb(165, 250, 95)

    def paint(p, _):
        return mix(dark, light, min(1, max(0, p.z / 9)))
    s.blob(light, [(0, 0, 1.2, 7, 6.4, 2.6), (0, 0, 4.6, 4.8, 4.3, 4.6), (0, 0, 8, 3.2, 2.9, 2.8), (-5.4, -1.6, 1.4, 2.4, 2.2, 1.9), (5.6, -1.2, 1.2, 2.2, 2, 1.7), (0.6, 0, 10.8, 0.9, 0.9, 1.3)], 0.4, 1000, paint=paint)
    for x, z, r in ((-1.7, 7.4, 1.45), (1.8, 7.7, 1.25), (0.1, 9.9, 0.85)):
        s.ball(WHITE, (x, -3.0 + (z > 9) * 1.0, z), (r, r * 0.7, r), 14, ao=0.2)
        s.ball(INK, (x, -3.0 + (z > 9) * 1.0 - r * 0.55, z), (r * 0.48, r * 0.28, r * 0.55), 10, ao=0)
        s.ball(WHITE, (x - r * 0.16, -3.0 + (z > 9) * 1.0 - r * 0.8, z + r * 0.24), r * 0.15, 7, ao=0)
    outline = [(math.cos(a) * 2.3, math.sin(a) * 1.7) for a in np.linspace(math.pi, math.tau, 13)]
    s.plate(rgb(35, 90, 45), outline, 1.4, (0, -4.0, 5.5), ao=0.1)
    s.ball(rgb(255, 110, 150), (0, -4.6, 4.25), (1.1, 0.4, 0.45), 10, ao=0)
    for x in (-1.2, 0.9):
        s.box(WHITE, (x, -4.65, 5.2), (0.6, 0.3, 0.65), 0.12, ao=0)
    for side in (-1, 1):
        s.tube(dark, [(side * 4.2, -1, 3.6), (side * 6.8, -2, 5), (side * 7.4, -2.6, 7.6)], lambda t: 1.0 - 0.25 * t, 9, top=light)
        for f in (-1, 0, 1):
            s.ball(light, (side * 7.5 + f * 0.75, -2.7, 8.5), (0.42, 0.42, 0.8), 8)


# ------------------------------------------------------------------ ROUND ICONS

@model()
def Scales(s):
    s.lathe(PURPLE, [(2.0, 0), (2.0, 0.5), (0.6, 1.1), (0.32, 1.6), (0.3, 5)], seg=18, top=rgb(170, 125, 250), sharp=30)
    s.ball(GOLD, (0, 0, 5.2), 0.55, 10)
    s.tube(GOLD, [(-2.9, 0, 4.4), (0, 0, 5.2), (2.9, 0, 6.0)], 0.24, 8, top=YELLOW)
    for x, z, big in ((-2.9, 4.4, 1), (2.9, 6.0, 0)):
        for a in (30, 150, 270):
            s.tube(INK, [(x, 0, z), (x + math.cos(R(a)) * 1.25, math.sin(R(a)) * 1.25, z - 2.0)], 0.05, 4, ao=0)
        s.lathe(GOLD, [(0, -0.6), (0.9, -0.45), (1.4, 0), (1.25, 0.05), (0, -0.3)], (x, 0, z - 2.0), 16, top=YELLOW, sharp=30)
        if big:
            brain(s, (x, 0, z - 1.35), (1.05, 0.95, 0.85), 500)
        else:
            s.ball(CYAN, (x, 0, z - 1.8), 0.5, 10)


@model()
def Palette(s):
    outline = [(math.cos(a) * (2.6 + 0.25 * math.sin(a * 3)), math.sin(a) * (2.0 + 0.2 * math.cos(a * 2))) for a in np.linspace(0, math.tau, 26)[:-1]]
    s.plate(rgb(200, 135, 85), outline, 0.5, (0, 0, 2.3), 0.12, top=rgb(240, 185, 125))
    for i, c in enumerate((RED, ORANGE, YELLOW, GREEN, BLUE, PURPLE)):
        a = R(165 - i * 42)
        s.ball(c, (math.cos(a) * 1.75, -0.3, 2.3 + math.sin(a) * 1.3), (0.44, 0.24, 0.42), 10, ao=0.2)
    s.ball(INK, (-1.0, -0.26, 1.35), (0.42, 0.06, 0.34), 12, ao=0)
    s.tube(WOOD, [(0.2, -0.8, 0.2), (1.9, -0.7, 3.4)], 0.16, 7, top=rgb(240, 185, 125))
    s.tube(GOLD, [(1.9, -0.7, 3.4), (2.15, -0.7, 3.9)], 0.24, 8)
    s.tube(HOT, [(2.15, -0.7, 3.9), (2.4, -0.7, 4.35), (2.6, -0.7, 4.9)], lambda t: 0.34 * (1 - 0.8 * t * t), 8)


@model()
def Bolt(s):
    outline = [(-0.2, 0), (1.9, 3.2), (0.55, 3.2), (1.5, 6), (-1.4, 6), (-2.0, 2.5), (-0.6, 2.5)]
    s.plate(ORANGE, outline, 1.1, (0, 0, 0), 0.2, top=YELLOW, ao=0.2)
    for side in (-1, 1):
        s.ball(WHITE, (side * 0.48 - 0.1, -0.6, 3.75), (0.36, 0.16, 0.46), 10, ao=0)
        s.ball(INK, (side * 0.44 - 0.1, -0.72, 3.75), (0.18, 0.08, 0.25), 8, ao=0)
    s.tube(INK, arc(-0.1, 3.1, 0.3, 200, 340, 6, -0.62), 0.07, 5, ao=0)


# ------------------------------------------------------------------ ARENA 1: CANDY KINGDOM

@model()
def Cupcake(s):
    s.lathe(rgb(80, 170, 240), [(3.0, 0), (4.1, 4.4), (0, 4.4)], seg=40, wave=lambda a, z: 1 + 0.045 * math.copysign(1, math.sin(a * 20)) * 0.9, top=CYAN, sharp=25)
    for z, r, h in ((4.5, 4.4, 1.5), (6.2, 3.5, 1.4), (7.7, 2.5, 1.25), (9.0, 1.4, 1.1)):
        s.ring(rgb(255, 120, 175), r * 0.62, r * 0.42, (0, 0, z), 24, 9, size=(1, 1, h / (r * 0.42) * 0.62), top=rgb(255, 205, 225))
    s.ball(RED, (0, 0, 11), 1.15, 14, top=rgb(255, 120, 120))
    s.tube(LEAF, [(0, 0, 12), (0.3, 0, 12.9), (1.0, 0, 13.5)], 0.12, 5)
    rng = random.Random(4)
    for i in range(26):
        a, t = rng.uniform(0, math.tau), rng.random()
        r, z = 4.3 - t * 3.0, 5.2 + t * 4
        c = (YELLOW, CYAN, WHITE, PURPLE, GREEN)[i % 5]
        s.ball(c, (math.cos(a) * r, math.sin(a) * r, z), (0.13, 0.13, 0.4), 6, rot=(rng.uniform(40, 90), 0, math.degrees(a) + 90), ao=0)
    for side in (-1, 1):
        s.ball(INK, (side * 1.0, -3.72, 2.7), (0.3, 0.16, 0.45), 9, ao=0)
        s.ball(PINK, (side * 1.8, -3.5, 2.0), (0.4, 0.16, 0.25), 8, ao=0)
    s.tube(INK, arc(0, 2.35, 0.5, 200, 340, 7, -3.75), 0.1, 5, ao=0)


@model()
def Donut(s):  # stands upright
    s.ring(rgb(215, 145, 80), 3.6, 1.75, (0, 0, 5.3), 32, 12, rot=(90, 0, 0), top=rgb(245, 190, 120))

    def drip(a):
        return 1 + 0.06 * math.sin(a * 9)
    pts = [(math.cos(i / 40 * math.tau) * 3.6, math.sin(i / 40 * math.tau) * 3.6, 0) for i in range(40)]
    s.tube(rgb(255, 125, 180), pts, 1.78, 10, True, at=(0, -0.42, 5.3), rot=(90, 0, 0), size=(1, 1, 0.8), top=rgb(255, 190, 215))
    rng = random.Random(9)
    for i in range(34):
        a, b = rng.uniform(0, math.tau), rng.uniform(-0.75, 0.75)
        r = 3.6 + math.sin(b) * 1.78
        y = -0.42 - math.cos(b) * 1.42
        s.ball((YELLOW, CYAN, WHITE, PURPLE, GREEN)[i % 5], (math.cos(a) * r, y, 5.3 + math.sin(a) * r), (0.13, 0.13, 0.42), 6, rot=(0, rng.uniform(0, 180), 0), ao=0)


# ------------------------------------------------------------------ ARENA 2: DEEP SEA

@model()
def Octopus(s):
    dark, light = rgb(200, 60, 130), rgb(255, 130, 165)
    s.ball(dark, (0, 0, 7.4), (3.8, 3.5, 4.3), 20, top=light, bend=lambda v: (v.x * (1 + 0.14 * v.z), v.y * (1 + 0.14 * v.z), v.z))
    for i in range(8):
        a = i / 8 * math.tau + 0.39
        c, d = math.cos(a), math.sin(a)
        lift = 0.6 + 1.2 * (i % 2)
        s.tube(dark, [(c * r, d * r, z) for r, z in ((1.8, 4.6), (3.4, 2.6), (5.0, 0.9), (6.7, 0.8), (7.7, 1.2 + lift), (7.2, 2.3 + lift))], lambda t: 1.05 - 0.75 * t, 8, top=light)
        for r, z in ((4.6, 1.75), (6.0, 1.45)):
            s.ball(rgb(255, 200, 215), (c * r, d * r, z), (0.36, 0.36, 0.2), 7, ao=0)
    face(s, -3.2, 7.0, 1.65)
    for x, y, z in ((-1.6, -1.0, 11.1), (1.2, -1.4, 11.0), (0.2, 0.6, 11.6)):
        s.ball(rgb(255, 185, 200), (x, y, z), (0.6, 0.6, 0.35), 9, ao=0)


@model()
def Coral(s):
    rng = random.Random(6)
    for c, t, x, y, h in ((RED, rgb(255, 150, 120), 0, 0, 9), (PURPLE, rgb(200, 150, 255), 3.4, 1, 6), (ORANGE, YELLOW, -3.2, 0.6, 6.6)):
        def branch(p, d, length, r, depth):
            q = p + d * length
            s.tube(c, [p, p.lerp(q, 0.5) + Vector((rng.uniform(-0.2, 0.2), 0, 0)), q], lambda k: r * (1 - 0.3 * k), 7, top=t)
            if depth:
                for side in (-1, 1):
                    e = (d + Vector((side * rng.uniform(0.5, 0.8), rng.uniform(-0.5, 0.5), 0.15))).normalized()
                    branch(q, e, length * 0.72, r * 0.72, depth - 1)
        branch(Vector((x, y, -0.3)), Vector((0, 0, 1)), h * 0.38, h * 0.085, 2)
    s.ico(rgb(120, 115, 190), (0, 0, 0.1), (5.2, 3.0, 1.2), 2, 0.4, 4, top=rgb(190, 190, 240), flat=True)
    s.ball(CREAM, (1.6, -2.3, 1.1), (0.9, 0.5, 0.8), 10, top=rgb(255, 190, 200))


@model()
def Fish(s):
    def paint(p, _):
        band = math.sin(p.x * 5.2)
        return WHITE if band > 0.55 else mix(rgb(255, 120, 30), rgb(255, 190, 60), (p.z + 1) / 2)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=30, v_segments=16, radius=1)
    s.add(bm, ORANGE, size=(3.2, 1.5, 2.3), sharp=None, paint=paint, ao=0.3)
    s.plate(ORANGE, [(2.7, 0), (4.9, 2.1), (4.4, 0), (4.9, -2.1)], 0.5, bevel=0.12, top=YELLOW)
    s.plate(ORANGE, [(-1.2, 1.9), (0.2, 3.5), (1.6, 3.0), (1.9, 1.5)], 0.4, bevel=0.1, top=YELLOW)
    for side in (-1, 1):
        s.ball(WHITE, (-1.9, side * 1.05, 0.6), (0.72, 0.4, 0.8), 12, ao=0)
        s.ball(INK, (-2.1, side * 1.36, 0.62), (0.38, 0.16, 0.46), 9, ao=0)
        s.ball(YELLOW, (0.5, side * 1.6, -0.5), (0.9, 0.2, 0.6), 9, rot=(side * 25, 0, 0))
    s.ball(HOT, (-3.1, 0, -0.35), (0.35, 0.6, 0.35), 9, ao=0)


# ------------------------------------------------------------------ ARENA 3: BREAKFAST PLANET

@model()
def Pancakes(s):
    s.lathe(rgb(120, 190, 250), [(5.0, 0), (6.6, 0.7), (6.7, 1.0), (4.8, 0.7), (0, 0.7)], seg=30, top=WHITE, sharp=30)
    rng = random.Random(8)
    for i in range(5):
        x, y = rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35)
        z = 1.3 + i * 1.12
        s.lathe(rgb(200, 120, 55), [(0, -0.55), (4.2, -0.5), (4.75, 0), (4.3, 0.48), (0, 0.55)], (x, y, z), 26, sharp=None, paint=lambda p, f: rgb(250, 205, 125) if abs(p.z) < 0.2 else rgb(215, 135, 60))
    s.blob(rgb(150, 70, 20), [(0, 0, 6.5, 3.6, 3.4, 0.4), (-3.2, -3.2, 5.6, 0.7, 0.7, 1.4), (0.8, -4.5, 5.0, 0.7, 0.6, 1.9), (4.0, -2.2, 5.5, 0.7, 0.7, 1.3), (-1.4, -3.6, 6.2, 0.8, 1.2, 0.5), (3, -1.6, 6.3, 1.3, 1, 0.5), (0.7, -3.4, 6.2, 0.7, 1.4, 0.5), (-2.2, -2.2, 6.4, 1.4, 1.4, 0.4)], 0.2, 700, top=rgb(225, 125, 40), ao=0.3)
    s.box(rgb(255, 225, 90), (0.2, 0.2, 7.4), (2.1, 2.1, 1.2), 0.25, rot=(0, 0, 22), top=rgb(255, 250, 190))


@model()
def Toast(s):
    outline = [(-3, 0), (3, 0), (3.1, 4.3)] + [(2.0 + math.cos(R(a)) * 1.6, 5.4 + math.sin(R(a)) * 1.5) for a in range(-30, 121, 30)] + [(-2.0 + math.cos(R(a)) * 1.6, 5.4 + math.sin(R(a)) * 1.5) for a in range(60, 211, 30)] + [(-3.1, 4.3)]
    s.plate(rgb(190, 115, 55), outline, 1.5, (0, 0, 0.9), 0.3, top=rgb(220, 145, 75))
    s.plate(rgb(250, 215, 145), [(x * 0.84, 0.45 + z * 0.86) for x, z in outline], 0.4, (0, -0.72, 0.9), 0.1, top=rgb(255, 232, 175), ao=0.3)
    for side in (-1, 1):
        s.ball(INK, (side * 1.05, -1.0, 4.4), (0.32, 0.16, 0.5), 10, ao=0)
        s.ball(WHITE, (side * 1.05 - 0.1, -1.13, 4.6), 0.11, 6, ao=0)
        s.ball(PINK, (side * 1.95, -0.96, 3.5), (0.45, 0.12, 0.28), 8, ao=0)
        s.tube(rgb(190, 115, 55), [(side * 1.3, 0, 1.1), (side * 1.4, 0, 0.2)], 0.3, 7)
        s.ball(RED, (side * 1.45, -0.3, 0.1), (0.6, 0.85, 0.4), 10)
        s.tube(rgb(190, 115, 55), [(side * 3.0, 0, 3.6), (side * 4.0, -0.2, 4.4), (side * 4.1, -0.4, 5.6)], 0.26, 7)
        s.ball(WHITE, (side * 4.1, -0.4, 5.9), 0.48, 9)
    s.tube(INK, arc(0, 3.7, 0.65, 200, 340, 8, -1.0), 0.12, 6, ao=0)
    s.blob(rgb(225, 35, 70), [(-0.6, -0.9, 6.0, 1.0, 0.25, 0.6), (0.7, -0.9, 6.15, 0.9, 0.25, 0.5), (1.0, -0.9, 5.6, 0.35, 0.2, 0.6)], 0.11, 200, ao=0)


@model()
def Egg(s):  # a fried egg to hop over
    s.blob(WHITE, [(0, 0, 0.1, 4.6, 4.0, 0.55), (3.4, 1.4, 0, 2.6, 2.2, 0.45), (-3.2, -1.8, 0, 2.8, 2.2, 0.45), (-2.6, 2.6, 0, 2.2, 2.0, 0.42), (2.2, -2.8, 0, 2.4, 1.9, 0.42)], 0.2, 500, top=WHITE, ao=0.3)
    s.ball(ORANGE, (0, 0, 0.6), (2.2, 2.2, 1.25), 18, top=rgb(255, 225, 80), ao=0.2)
    s.ball(WHITE, (-0.75, -0.7, 1.55), (0.5, 0.35, 0.16), 8, ao=0)


# ------------------------------------------------------------------ ARENA 4: DINO JUNGLE

@model()
def Dino(s):
    dark, light = rgb(50, 160, 130), rgb(120, 230, 150)

    def paint(p, _):
        if p.y < -0.5 and abs(p.x) < 1.5 and p.z < 6.4:
            return rgb(255, 240, 180)
        return mix(dark, light, min(1, max(0, p.z / 11)))
    s.blob(light, [(0, 0, 4.2, 2.8, 2.7, 3.2), (0, -0.3, 7.6, 1.7, 1.7, 2.2), (0, -1.0, 10, 2.4, 2.4, 2.1), (0, -2.8, 9.5, 1.8, 1.7, 1.3), (0, 2.4, 2.8, 1.8, 2.2, 1.7), (0, 4.6, 2.0, 1.1, 2.0, 1.0), (0, 6.6, 2.1, 0.6, 1.4, 0.6), (-1.8, -0.4, 1.6, 1.25, 1.5, 1.7), (1.8, -0.4, 1.6, 1.25, 1.5, 1.7), (-1.8, -1.4, 0.6, 1.1, 1.5, 0.6), (1.8, -1.4, 0.6, 1.1, 1.5, 0.6)], 0.27, 1500, paint=paint)
    for y, z, r in ((-0.9, 12.3, 0.9), (0.9, 11.4, 1.1), (1.7, 9.4, 1.15), (2.2, 7.0, 1.25), (3.2, 5.0, 1.15), (4.8, 3.4, 0.95), (6.3, 2.9, 0.7)):
        s.rod(ORANGE, r, r * 1.5, (0, y, z - 0.5), 4, r2=0.02, size=(0.4, 1, 1), rot=(-25 if y > 0 else 0, 0, 0), top=YELLOW, sharp=20)
    for side in (-1, 1):
        s.ball(WHITE, (side * 1.35, -2.4, 11.2), (0.75, 0.6, 0.9), 12, ao=0)
        s.ball(INK, (side * 1.38, -2.9, 11.2), (0.36, 0.2, 0.5), 9, ao=0)
        s.ball(dark, (side * 0.55, -4.3, 9.9), 0.17, 6, ao=0)
        s.tube(light, [(side * 1.5, -0.9, 7.0), (side * 2.3, -2.0, 6.5), (side * 2.1, -2.8, 6.9)], 0.42, 8)
        s.box(WHITE, (side * 0.6, -4.1, 8.75), (0.5, 0.35, 0.55), 0.1, ao=0)
    s.tube(rgb(30, 100, 85), [(math.sin(R(a)) * 1.75, -2.85 - math.cos(R(a)) * 1.72, 9.0 + abs(a) * 0.006) for a in range(-70, 71, 14)], 0.11, 5, ao=0)


@model()
def Palm(s):
    s.tube(rgb(150, 95, 65), [(0, 0, -0.4), (0.8, 0, 4), (1.2, 0, 8), (0.8, 0, 12)], lambda t: 0.95 - 0.35 * t, 9, top=rgb(220, 160, 105))
    for i in range(6):
        z = 1 + i * 2
        x = 0.8 * math.sin(min(1, z / 8) * 1.5) + 0.35
        s.ring(rgb(125, 75, 55), 0.88 - i * 0.05, 0.13, (x - 0.1 * (z < 3), 0, z), 10, 5)
    for i in range(7):
        a = i / 7 * math.tau
        c, d = math.cos(a), math.sin(a)
        bm = bmesh.new()
        rows = []
        for j in range(7):
            t = j / 6
            r = t * 6.2
            z = 12.3 + 2.4 * math.sin(t * 2.5) - t * t * 3.2
            w = 1.35 * math.sin(math.pi * min(1, t * 0.9 + 0.08)) ** 0.7
            jag = 1 if j % 2 else 0.72
            rows.append([bm.verts.new((0.8 + c * r - d * w * jag * k, d * r + c * w * jag * k, z - abs(k) * 0.45 * w)) for k in (-1, 0, 1)])
        for p, q in zip(rows, rows[1:]):
            for k in (0, 1):
                bm.faces.new((p[k], q[k], q[k + 1], p[k + 1]))
        solid = bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.22)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        s.add(bm, rgb(40, 150, 85), rgb(130, 230, 110), sharp=40)
    for a in (40, 160, 280):
        s.ball(rgb(120, 70, 45), (0.8 + math.cos(R(a)) * 0.9, math.sin(R(a)) * 0.9, 11.7), 0.72, 10, top=rgb(190, 125, 80))


@model()
def Volcano(s):
    rock, light = rgb(95, 60, 90), rgb(170, 115, 125)
    s.lathe(rock, [(10, 0), (7.6, 3), (5.6, 6.5), (4.1, 9.6), (3.5, 10.4), (2.7, 10.2), (2.4, 9.2), (0, 9.2)], seg=22, top=light, sharp=20, wave=lambda a, z: 1 + 0.07 * math.sin(a * 5 + z) + 0.04 * math.sin(a * 11))
    s.blob(ORANGE, [(0, 0, 9.9, 2.7, 2.7, 0.9), (-1.2, -3.4, 9.6, 1.0, 1.2, 0.8), (-1.6, -4.4, 8, 0.9, 1.0, 1.3), (-1.9, -5.4, 6, 0.9, 1.0, 1.5), (-2.0, -6.6, 4, 1.0, 1.1, 1.3), (3.2, -1.6, 9.6, 1.1, 1.0, 0.8), (4.4, -2.2, 7.8, 0.8, 0.8, 1.5), (3.6, 1.2, 9.6, 1.0, 1.0, 0.7)], 0.33, 600, top=rgb(255, 225, 70), ao=0.1)
    for x, z, r in ((0, 11.6, 0.8), (1.4, 13.2, 0.55), (-1.1, 13.8, 0.45)):
        s.ball(ORANGE, (x, 0, z), r, 10, top=YELLOW, ao=0)
    for side in (-1, 1):
        s.ball(WHITE, (side * 1.5 + 0.6, -6.6, 4.4 + 1.0), (0.9, 0.6, 1.1), 12, ao=0)
        s.ball(INK, (side * 1.4 + 0.6, -7.1, 5.4), (0.42, 0.25, 0.58), 9, ao=0)
