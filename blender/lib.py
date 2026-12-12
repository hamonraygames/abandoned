"""Shared by the model scripts: camera maths, textures, and a mesh builder."""
import math
import random
from contextlib import contextmanager
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parent.parent

# --- camera (must match main.gd) ---------------------------------------------
WIDTH, HEIGHT = 1670, 941
PITCH, FOV, DISTANCE = math.radians(32), math.radians(24), 26.3
FOCAL = HEIGHT / 2 / math.tan(FOV / 2)
EYE = Vector((0, -DISTANCE * math.cos(PITCH), DISTANCE * math.sin(PITCH)))
FORWARD = Vector((0, math.cos(PITCH), -math.sin(PITCH)))
UP = Vector((0, math.sin(PITCH), math.cos(PITCH)))


def ray(px, py):
    return FORWARD * FOCAL + Vector((px - WIDTH / 2, 0, 0)) - UP * (py - HEIGHT / 2)


def ground(px, py):
    """Point on the ground seen at this pixel of the reference painting."""
    d = ray(px, py)
    return EYE - d * (EYE.z / d.z)


def on_plane(px, py, y):
    """Point at depth `y` (an upright plane) seen at this pixel."""
    d = ray(px, py)
    return EYE + d * ((y - EYE.y) / d.y)


def height(foot, top_py):
    """How tall something standing at `foot` must be to reach pixel row `top_py`."""
    px = pixel(foot)[0]
    return on_plane(px, top_py, foot.y).z - foot.z


def pixel(point):
    v = point - EYE
    depth = v.dot(FORWARD)
    return (WIDTH / 2 + FOCAL * v.x / depth, HEIGHT / 2 - FOCAL * v.dot(UP) / depth)


# --- textures ----------------------------------------------------------------
# sheet, left, top, right, bottom
CROPS = {
    "stone": ("well", 502, 300, 588, 332),
    "shingle": ("well", 420, 82, 515, 146),
    "wood": ("fence", 170, 226, 385, 264),
    "post": ("fence", 94, 182, 146, 330),
    "bark": ("pine", 250, 720, 286, 800),
    "needles": ("pine", 80, 585, 215, 700),
}


def _crop(name):
    sheet, x0, y0, x1, y1 = CROPS[name]
    source = bpy.data.images.load(str(ROOT / "ref" / f"{sheet}.png"), check_existing=True)
    w, h = source.size
    pixels = np.empty(w * h * 4, np.float32)
    source.pixels.foreach_get(pixels)
    pixels = pixels.reshape(h, w, 4)
    crop = pixels[h - y1:h - y0, x0:x1].copy()
    if name == "needles":  # cut away the grey sheet
        crop[..., 3] = np.linalg.norm(crop[..., :3] - pixels[h - 5, 5, :3], axis=2) > 0.07
    else:  # the sheets are more purple than the painting
        grey = crop[..., :3] @ np.array([0.3, 0.6, 0.1], np.float32)
        crop[..., :3] = crop[..., :3] * 0.6 + grey[..., None] * np.array([0.41, 0.40, 0.39], np.float32)
    return crop


def _leaf_sprig(size=48):
    """A bunch of small leaves in greys; the vertex colour tints it."""
    rng = np.random.default_rng(4)
    img = np.zeros((size, size, 4), np.float32)
    y, x = np.mgrid[0:size, 0:size]
    for _ in range(34):
        r, a = rng.uniform(0, size * 0.36), rng.uniform(0, math.tau)
        cx, cy, turn = size / 2 + r * math.cos(a), size / 2 + r * math.sin(a), rng.uniform(0, math.tau)
        u = (x - cx) * math.cos(turn) + (y - cy) * math.sin(turn)
        v = -(x - cx) * math.sin(turn) + (y - cy) * math.cos(turn)
        leaf = (u / 5.5) ** 2 + (v / 3.0) ** 2 < 1
        tone = rng.choice([0.62, 0.8, 1.0])
        img[leaf] = (tone, tone, tone, 1)
        img[leaf & (v > 0.8)] = (tone * 0.75, tone * 0.75, tone * 0.75, 1)
    return img


def _grass_tuft(size=32):
    rng = np.random.default_rng(9)
    img = np.zeros((size, size, 4), np.float32)
    for _ in range(13):
        x, lean = rng.uniform(5, size - 5), rng.uniform(-0.45, 0.45)
        tall, tone = int(rng.uniform(12, size - 2)), rng.uniform(0.65, 1.0)
        for row in range(tall):
            col = int(x + lean * row)
            wide = 2 if row < tall * 0.6 else 1
            if 0 <= col < size - 1:
                shade = tone * (0.6 + 0.4 * row / tall)
                img[row, col:col + wide] = (shade, shade, shade, 1)
    return img


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 1.0
    painted = {"leaf": _leaf_sprig, "grass": _grass_tuft}
    if name in CROPS or name in painted:
        data = painted[name]() if name in painted else _crop(name)
        image = bpy.data.images.new(name, data.shape[1], data.shape[0], alpha=True)
        image.pixels.foreach_set(data.astype(np.float32).ravel())
        image.pack()
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        links.new(tex.outputs["Color"], shader.inputs["Base Color"])
        if name in ("leaf", "grass", "needles"):
            links.new(tex.outputs["Alpha"], shader.inputs["Alpha"])
    return mat


def linear(rgb):
    return [(c / 255) ** 2.2 for c in rgb] + [1.0]


def shade(rgb, amount=0.12):
    k = 1 + random.uniform(-amount, amount)
    return [min(255, c * k) for c in rgb]


# --- geometry ----------------------------------------------------------------
BOX_FACES = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
WHITE = (255, 255, 255)


class Builder:
    """Collects faces per material, then makes one mesh object for each."""

    def __init__(self):
        self.parts = {}
        self.frame = Matrix.Identity(4)

    @contextmanager
    def at(self, at=(0, 0, 0), yaw=0.0, scale=1.0, pitch=0.0, roll=0.0):
        before = self.frame
        self.frame = (before @ Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, "Z")
                      @ Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(roll, 4, "Y")
                      @ Matrix.Scale(scale, 4))
        yield
        self.frame = before

    def add(self, mat, verts, faces, uvs, colour=WHITE):
        part = self.parts.setdefault(mat, ([], [], [], []))
        start = len(part[0])
        part[0].extend(self.frame @ Vector(v) for v in verts)
        col = linear(colour)
        for face, uv in zip(faces, uvs):
            part[1].append([start + i for i in face])
            part[2].extend(uv)
            part[3].extend([col] * len(face))

    def box(self, mat, size, at=(0, 0, 0), colour=WHITE, jitter=0.012, yaw=0.0, pitch=0.0, roll=0.0):
        x, y, z = (s / 2 for s in size)
        corners = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
                   (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
        verts = [Vector(c) + Vector([random.uniform(-jitter, jitter) for _ in range(3)]) for c in corners]
        uvs = []
        for face in BOX_FACES:
            points = [Vector(corners[i]) for i in face]
            spread = [max(p[a] for p in points) - min(p[a] for p in points) for a in range(3)]
            u, v = sorted(sorted(range(3), key=lambda a: spread[a])[1:])
            if mat == "wood" and spread[v] > spread[u]:  # grain runs along the long side
                u, v = v, u
            uvs.append([((p[u] / max(spread[u], 1e-4)) + 0.5, (p[v] / max(spread[v], 1e-4)) + 0.5) for p in points])
        with self.at(at, yaw, 1.0, pitch, roll):
            self.add(mat, verts, BOX_FACES, uvs, colour)

    def tube(self, mat, points, radii, colour=WHITE, sides=8, rough=0.0, caps=(True, True), cap_colour=None):
        points = [Vector(p) for p in points]
        verts, faces, uvs = [], [], []
        for i, (p, r) in enumerate(zip(points, radii)):
            axis = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
            side = axis.orthogonal().normalized() if i == 0 else (side - axis * side.dot(axis)).normalized()
            other = axis.cross(side)
            for s in range(sides):
                a = s * math.tau / sides
                k = r * (1 + random.uniform(-rough, rough))
                verts.append(p + side * math.cos(a) * k + other * math.sin(a) * k)
        for i in range(len(points) - 1):
            for s in range(sides):
                t = (s + 1) % sides
                faces.append((i * sides + s, i * sides + t, (i + 1) * sides + t, (i + 1) * sides + s))
                u0, u1 = s / sides * 2, (s + 1) / sides * 2
                uvs.append([(u0, i), (u1, i), (u1, i + 1), (u0, i + 1)])
        self.add(mat, verts, faces, uvs, colour)
        for cap, on in ((range(sides - 1, -1, -1), caps[0]), (range(len(verts) - sides, len(verts)), caps[1])):
            if on:
                ring = [verts[i] for i in cap]
                self.add(mat, ring, [tuple(range(sides))],
                         [[(0.5 + 0.5 * math.cos(k * math.tau / sides), 0.5 + 0.5 * math.sin(k * math.tau / sides))
                           for k in range(sides)]], cap_colour or colour)

    def card(self, mat, centre, right, up, colour=WHITE):
        c, r, u = Vector(centre), Vector(right) / 2, Vector(up) / 2
        self.add(mat, [c - r - u, c + r - u, c + r + u, c - r + u], [(0, 1, 2, 3)],
                 [[(0, 0), (1, 0), (1, 1), (0, 1)]], colour)

    def rock(self, at, size, colour=WHITE, mat="stone"):
        sides, rings = 7, 4
        verts, faces, uvs = [], [], []
        for j in range(rings + 1):
            lat = -math.pi / 2 + math.pi * j / rings
            for i in range(sides):
                lon = i * math.tau / sides + j * 0.4
                k = random.uniform(0.75, 1.15)
                verts.append((math.cos(lat) * math.cos(lon) * size[0] / 2 * k,
                              math.cos(lat) * math.sin(lon) * size[1] / 2 * k,
                              math.sin(lat) * size[2] / 2 * k))
        for j in range(rings):
            for i in range(sides):
                t = (i + 1) % sides
                faces.append((j * sides + i, j * sides + t, (j + 1) * sides + t, (j + 1) * sides + i))
                uvs.append([(0.1, 0.1), (0.9, 0.1), (0.9, 0.9), (0.1, 0.9)])
        with self.at(at, random.uniform(0, math.tau)):
            self.add(mat, verts, faces, uvs, colour)

    def finish(self, prefix=""):
        objects = []
        for name, (verts, faces, uvs, colours) in self.parts.items():
            data = bpy.data.meshes.new(prefix + name)
            data.from_pydata(verts, [], faces)
            data.uv_layers.new().data.foreach_set("uv", [c for uv in uvs for c in uv])
            attr = data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
            attr.data.foreach_set("color", [c for col in colours for c in col])
            data.materials.append(material(name))
            obj = bpy.data.objects.new(prefix + name, data)
            bpy.context.collection.objects.link(obj)
            objects.append(obj)
        return objects


def export(name, **options):
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "models" / f"{name}.glb"),
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, **options)
    print("BUILT", name)
