"""Modelling helpers: chunky low-poly shapes, painted vertex colours and baked ambient occlusion.

Everything is modelled in studs with Z up and the front facing -Y (Blender's normal front view).
"""
import bpy, bmesh, math, random
import numpy as np
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree


def rgb(r, g, b):
    return np.array([r, g, b], float) / 255


def mix(a, b, t):
    return a + (b - a) * t


WHITE, INK = rgb(255, 255, 255), rgb(45, 28, 75)
PINK, HOT, YELLOW, GOLD = rgb(255, 150, 190), rgb(245, 70, 130), rgb(255, 214, 70), rgb(255, 190, 40)
GREEN, LEAF, BLUE, CYAN = rgb(110, 215, 95), rgb(60, 175, 90), rgb(70, 160, 250), rgb(110, 235, 240)
PURPLE, RED, ORANGE = rgb(140, 95, 235), rgb(240, 65, 75), rgb(255, 145, 50)
WOOD, ROCK, CREAM = rgb(165, 105, 70), rgb(150, 125, 165), rgb(255, 240, 210)


class Shape:
    """A group of coloured pieces that becomes one mesh."""

    def __init__(self, name):
        self.name, self.pieces = name, []

    # -- adding pieces
    def add(self, bm, color, top=None, at=(0, 0, 0), rot=(0, 0, 0), size=(1, 1, 1), sharp=35, paint=None, flat=False, ao=1.0):
        """color/top make a bottom-to-top gradient; paint(local position, face index) overrides them."""
        lo = min(v.co.z for v in bm.verts)
        hi = max(v.co.z for v in bm.verts)
        bm.faces.ensure_lookup_table()
        layer = bm.loops.layers.float_color.new("Col")
        top = color if top is None else top
        for face in bm.faces:
            face.smooth = not flat
            for loop in face.loops:
                if paint:
                    c = paint(loop.vert.co, face)
                else:
                    c = mix(color, top, (loop.vert.co.z - lo) / max(1e-6, hi - lo))
                loop[layer] = (c[0], c[1], c[2], ao)
        matrix = Matrix.LocRotScale(Vector(at), Euler([math.radians(a) for a in rot]), Vector(size if hasattr(size, "__len__") else (size,) * 3))
        bm.transform(matrix)
        if matrix.determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.set_sharp_from_angle(angle=math.radians(180 if sharp is None else sharp))
        self.pieces.append(mesh)
        return self

    def ball(self, color, at=(0, 0, 0), size=1, seg=12, bend=None, **k):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(4, seg * 2 // 3), radius=1)
        if bend:
            for v in bm.verts:
                v.co = Vector(bend(v.co))
        return self.add(bm, color, at=at, size=size, sharp=None, **k)

    def ico(self, color, at=(0, 0, 0), size=1, sub=2, rough=0, seed=0, **k):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
        for v in bm.verts:
            v.co *= 1 + rough * noise.noise(v.co * 1.7 + Vector((seed * 7.3, seed, 0)))
        return self.add(bm, color, at=at, size=size, **k)

    def box(self, color, at=(0, 0, 0), size=1, bevel=0.12, seg=2, **k):
        size = np.array(size if hasattr(size, "__len__") else (size,) * 3, float)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            v.co = Vector(np.array(v.co) * size)
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, size.min() * 0.49), segments=seg, affect="EDGES", profile=0.5)
        return self.add(bm, color, at=at, **k)

    def lathe(self, color, outline, at=(0, 0, 0), seg=16, wave=None, **k):
        """Spin a list of (radius, height) points around Z. wave(angle, height) scales the radius."""
        bm = bmesh.new()
        rings = []
        for r, z in outline:
            if r <= 1e-5:
                rings.append([bm.verts.new((0, 0, z))])
            else:
                ring = []
                for i in range(seg):
                    a = i / seg * math.tau
                    q = r * (wave(a, z) if wave else 1)
                    ring.append(bm.verts.new((math.cos(a) * q, math.sin(a) * q, z)))
                rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    bm.faces.new((a[0], b[j], b[i]))
                elif len(b) == 1:
                    bm.faces.new((a[i], a[j], b[0]))
                else:
                    bm.faces.new((a[i], a[j], b[j], b[i]))
        for ring, flip in ((rings[0], True), (rings[-1], False)):
            if len(ring) > 1:
                bm.faces.new(ring[::-1] if flip else ring)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, color, at=at, **k)

    def rod(self, color, r, h, at=(0, 0, 0), seg=12, bevel=0.0, r2=None, **k):
        """Upright cylinder or cone standing on `at`."""
        r2 = r if r2 is None else r2
        b = min(bevel, h * 0.45)
        points = [(r - b, 0), (r, b), (r2, h - b), (max(0, r2 - b), h)] if b else [(r, 0), (r2, h)]
        return self.lathe(color, points, at=at, seg=seg, **k)

    def tube(self, color, path, radius, seg=8, closed=False, **k):
        """A rounded tube through 3D points. radius is a number or a function of 0..1."""
        pts = [Vector(p) for p in path]
        n = len(pts)
        get = radius if callable(radius) else (lambda t: radius)
        bm = bmesh.new()
        rings = []
        side = None
        for i, p in enumerate(pts):
            ahead = pts[(i + 1) % n] if closed or i < n - 1 else p
            behind = pts[i - 1] if closed or i > 0 else p
            d = (ahead - behind).normalized()
            if side is None:
                side = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
            side = (side - d * side.dot(d)).normalized()
            up = d.cross(side)
            r = get(i / max(1, n - 1))
            rings.append([bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * r) for a in (j / seg * math.tau for j in range(seg))])
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for a, b in pairs:
            for j in range(seg):
                bm.faces.new((a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]))
        if not closed:
            for ring, p, i in ((rings[0], pts[0], 0), (rings[-1], pts[-1], 1)):
                d = (pts[0] - pts[1]).normalized() if i == 0 else (pts[-1] - pts[-2]).normalized()
                tip = bm.verts.new(p + d * get(i) * 0.7)
                for j in range(seg):
                    bm.faces.new((ring[j], ring[(j + 1) % seg], tip))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.add(bm, color, sharp=60, **k)

    def ring(self, color, r, thick, at=(0, 0, 0), seg=24, tseg=8, **k):
        """A doughnut lying flat."""
        path = [(math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, 0) for i in range(seg)]
        return self.tube(color, path, thick, seg=tseg, closed=True, at=at, **k)

    def plate(self, color, outline, thick, at=(0, 0, 0), bevel=0.0, **k):
        """Extrude a 2D outline (x, z) towards the viewer: badges, bolts, signs."""
        bm = bmesh.new()
        face = bm.faces.new([bm.verts.new((x, thick / 2, z)) for x, z in outline])
        out = bmesh.ops.extrude_face_region(bm, geom=[face])
        for v in out["geom"]:
            if isinstance(v, bmesh.types.BMVert):
                v.co.y -= thick
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel:
            rims = [e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6 and len(e.link_faces) == 2]
            bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=2, affect="EDGES", profile=0.5)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        return self.add(bm, color, at=at, **k)

    def blob(self, color, balls, voxel, tris, smooth=4, rough=0, paint=None, **k):
        """Melt overlapping balls into one soft shape. balls = (x, y, z, r) or (x, y, z, rx, ry, rz)."""
        bm = bmesh.new()
        for b in balls:
            size = b[3:] if len(b) == 6 else (b[3],) * 3
            bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1, matrix=Matrix.LocRotScale(Vector(b[:3]), None, Vector(size)))
        return self.sculpt(color, bm, voxel, tris, smooth, rough, paint, **k)

    def sculpt(self, color, bm, voxel, tris, smooth=4, rough=0, paint=None, **k):
        mesh = bpy.data.meshes.new("tmp")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new("tmp", mesh)
        bpy.context.scene.collection.objects.link(obj)
        remesh = obj.modifiers.new("r", "REMESH")
        remesh.mode, remesh.voxel_size = "VOXEL", voxel
        soft = obj.modifiers.new("s", "SMOOTH")
        soft.iterations, soft.factor = smooth, 0.5
        baked = evaluate(obj)
        count = sum(len(p.vertices) - 2 for p in baked.polygons)
        obj.modifiers.clear()
        obj.data = baked
        cut = obj.modifiers.new("d", "DECIMATE")
        cut.ratio = min(1, tris / count)
        final = evaluate(obj)
        out = bmesh.new()
        out.from_mesh(final)
        bpy.data.objects.remove(obj)
        if rough:
            for v in out.verts:
                v.co += v.normal * rough * noise.noise(v.co * 0.9)
        out.normal_update()
        return self.add(out, color, sharp=None, paint=paint, **k)

    # -- finishing
    def finish(self, ao=0.55, reach=0.3):
        bm = bmesh.new()
        layer = bm.loops.layers.float_color.new("Col")
        for piece in self.pieces:
            bm.from_mesh(piece)
        bm.to_mesh(whole := bpy.data.meshes.new(self.name))
        bm.free()
        # Joining drops nothing: sharp edges and colours travel with each piece.
        tri = bmesh.new()
        tri.from_mesh(whole)
        bmesh.ops.triangulate(tri, faces=tri.faces)
        tri.to_mesh(whole)
        tri.free()
        self.mesh = whole
        n = len(whole.loops)
        pos = np.empty(len(whole.vertices) * 3)
        whole.vertices.foreach_get("co", pos)
        pos = pos.reshape(-1, 3)
        index = np.empty(n, int)
        whole.loops.foreach_get("vertex_index", index)
        normal = np.array([c.vector[:] for c in whole.corner_normals])
        color = np.empty(n * 4)
        whole.color_attributes["Col"].data.foreach_get("color", color)
        color = color.reshape(-1, 4)
        corner = pos[index]
        lo, hi = pos.min(0), pos.max(0)
        far = float(np.linalg.norm(hi - lo)) * reach
        # Ambient occlusion: how much sky each corner can see.
        tree = BVHTree.FromPolygons([Vector(p) for p in pos], [p.vertices[:] for p in whole.polygons])
        rng = random.Random(3)
        rays = []
        while len(rays) < 28:
            v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            if 0.1 < v.length < 1:
                rays.append(v.normalized())
        cache = {}
        shade = np.empty(n)
        for i in range(n):
            key = tuple(np.round(np.r_[corner[i], normal[i]], 3))
            if key not in cache:
                nv = Vector(normal[i])
                start = Vector(corner[i]) + nv * far * 0.012
                blocked = 0.0
                for ray in rays:
                    d = (ray + nv * 1.02).normalized()
                    hit = tree.ray_cast(start, d, far)
                    if hit[0] is not None:
                        blocked += 1 - 0.6 * hit[3] / far
                cache[key] = 1 - ao * blocked / len(rays)
            shade[i] = cache[key]
        amount = color[:, 3]
        shade = 1 - (1 - shade) * amount
        # Shadows lean purple instead of grey, which keeps the cartoon look.
        tint = np.array([0.62, 0.45, 0.85])
        final = np.clip(color[:, :3] * (tint * (1 - shade)[:, None] + shade[:, None]), 0, 1)
        self.corners = (corner, normal, final)
        self.lo, self.hi = lo, hi
        # Blender and glTF store linear colour; the game's own data keeps the sRGB numbers above.
        linear = np.where(final <= 0.04045, final / 12.92, ((final + 0.055) / 1.055) ** 2.4)
        whole.color_attributes["Col"].data.foreach_set("color", np.c_[linear, np.ones(n)].ravel())
        return self


def evaluate(obj):
    graph = bpy.context.evaluated_depsgraph_get()
    graph.update()
    return bpy.data.meshes.new_from_object(obj.evaluated_get(graph))


def arc(cx, cz, r, a0, a1, n, y=0):
    return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, y, cz + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]
