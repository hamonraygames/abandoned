"""blender -b -P blender/characters.py  ->  models/man.glb, models/dog.glb
Rigged. Both face -Y. Limbs are modelled from ellipses, then fused into smooth skins."""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).parent))
from lib import ROOT, Builder, export, linear  # noqa: E402

FPS = 24
TAU = math.tau
parts = []      # finished objects, joined into the body at the end
loose = []      # pieces waiting to be fused by sculpt()


# --- shapes ------------------------------------------------------------------
def paint(obj, colour_at):
    """colour_at(vertex index, point) -> rgb, written as vertex colours."""
    data = obj.data
    attr = data.color_attributes.get("Col") or data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    colours = [linear(colour_at(v.index, v.co)) for v in data.vertices]
    for loop in data.loops:
        attr.data[loop.index].color = colours[loop.vertex_index]


def weigh(obj, weights):
    groups = {}
    for v, per_bone in zip(obj.data.vertices, weights):
        for bone, w in per_bone.items():
            if w > 0.001:
                groups.setdefault(bone, obj.vertex_groups.new(name=bone)).add([v.index], w, "REPLACE")


def clean(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def piece(builder, colour, weights, fused):
    """colour: rgb or f(point). weights: bone name or f(point) -> {bone: weight}."""
    for obj in builder.finish():
        clean(obj)
        colour_of = colour if callable(colour) else (lambda p, c=colour: c)
        weight_of = weights if callable(weights) else (lambda p, b=weights: {b: 1.0})
        if fused:
            loose.append((obj, colour_of, weight_of))
        else:
            paint(obj, lambda i, p: colour_of(p))
            weigh(obj, [weight_of(v.co) for v in obj.data.vertices])
            parts.append(obj)


def loft(rings, colour, weights, axis="z", sides=20, fused=True):
    """A skin over ellipses. rings: (centre, radius_x, radius_other)."""
    steps = 5
    rings = [(Vector(a[0]).lerp(Vector(c[0]), k / steps), a[1] + (c[1] - a[1]) * k / steps,
              a[2] + (c[2] - a[2]) * k / steps) for a, c in zip(rings, rings[1:]) for k in range(steps)] + [
        (Vector(rings[-1][0]), rings[-1][1], rings[-1][2])]
    verts = []
    for centre, rx, ry in rings:
        for s in range(sides):
            a = s * TAU / sides
            second = Vector((0, ry * math.sin(a), 0)) if axis == "z" else Vector((0, 0, ry * math.sin(a)))
            verts.append(centre + Vector((rx * math.cos(a), 0, 0)) + second)
    faces = [(i * sides + s, i * sides + (s + 1) % sides, (i + 1) * sides + (s + 1) % sides, (i + 1) * sides + s)
             for i in range(len(rings) - 1) for s in range(sides)]
    faces += [tuple(range(sides - 1, -1, -1)), tuple(range(len(verts) - sides, len(verts)))]
    b = Builder()
    b.add("paint", verts, faces, [[(0, 0)] * len(f) for f in faces])
    piece(b, colour, weights, fused)


def ball(at, rx, ry, rz, colour, bone, sides=16, fused=False):
    x, y, z = at
    rings = [((x, y, z + rz * math.sin(a)), rx * math.cos(a), ry * math.cos(a))
             for a in [math.radians(d) for d in (-86, -62, -32, 0, 32, 62, 86)]]
    loft(rings, colour, bone, sides=sides, fused=fused)


def sculpt(voxel, soften=3):
    """Fuse the waiting pieces into one seamless skin, keeping their colours and bones."""
    objects = [obj for obj, _, _ in loose]
    points = [(v.co.copy(), colour, weight) for obj, colour, weight in loose for v in obj.data.vertices]
    tree = KDTree(len(points))
    for i, (co, _, _) in enumerate(points):
        tree.insert(co, i)
    tree.balance()

    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    skin = objects[0]
    for kind, settings in (("REMESH", {"mode": "VOXEL", "voxel_size": voxel}),
                           ("SMOOTH", {"factor": 0.6, "iterations": 6}),
                           ("DECIMATE", {"ratio": 0.3})):
        modifier = skin.modifiers.new(kind, kind)
        for key, value in settings.items():
            setattr(modifier, key, value)
        bpy.ops.object.modifier_apply(modifier=modifier.name)

    nearest = [points[tree.find(v.co)[1]] for v in skin.data.vertices]
    paint(skin, lambda i, p: nearest[i][1](p))
    weights = [dict(nearest[i][2](v.co)) for i, v in enumerate(skin.data.vertices)]
    near = [[] for _ in weights]
    for a, c in (e.vertices for e in skin.data.edges):
        near[a].append(c)
        near[c].append(a)
    for _ in range(soften):  # so joints bend instead of creasing
        smoothed = []
        for i, mine in enumerate(weights):
            total = {bone: w * 0.5 for bone, w in mine.items()}
            for j in near[i]:
                for bone, w in weights[j].items():
                    total[bone] = total.get(bone, 0) + w * 0.5 / len(near[i])
            smoothed.append(total)
        weights = smoothed
    skin.vertex_groups.clear()
    weigh(skin, weights)
    parts.append(skin)
    loose.clear()


def blend(low, high, joint, soft=0.05):
    """Weights across a joint at height `joint`."""
    def weights(co):
        t = max(0.0, min(1.0, (co.z - joint + soft) / (2 * soft)))
        return {low: 1 - t, high: t}
    return weights


# --- rig and animation -------------------------------------------------------
def rig(bones):
    data = bpy.data.armatures.new("rig")
    arm = bpy.data.objects.new("rig", data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in bones:
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = head, tail
        if parent:
            bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = parts[0]
    body.name = "body"
    for polygon in body.data.polygons:
        polygon.use_smooth = True
    body.parent = arm
    body.modifiers.new("rig", "ARMATURE").object = arm
    parts.clear()
    return arm


def animate(arm, name, seconds, pose):
    """pose(phase 0..1) -> {bone: (rot_x, rot_y, rot_z), bone + ":move": offset} in rest-pose world axes."""
    arm.animation_data_create()
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    frames = round(seconds * FPS)
    for frame in range(frames + 1):
        values = pose((frame / frames) % 1.0)
        for bone in arm.pose.bones:
            rest = bone.bone.matrix_local.to_quaternion()
            angles = values.get(bone.name, (0, 0, 0))
            turn = (Quaternion((0, 0, 1), angles[2]) @ Quaternion((0, 1, 0), angles[1])
                    @ Quaternion((1, 0, 0), angles[0]))
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = rest.inverted() @ turn @ rest
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if bone.name in ("hips", "body"):
                bone.location = rest.inverted() @ Vector(values.get(bone.name + ":move", (0, 0, 0)))
                bone.keyframe_insert("location", frame=frame)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    arm.animation_data.action = None
    for bone in arm.pose.bones:
        bone.rotation_quaternion = Quaternion()
        bone.location = (0, 0, 0)


def keys(p, *points):
    """Eased value between (time, value) points."""
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if p <= t1:
            u = max(0.0, (p - t0) / (t1 - t0))
            return v0 + (v1 - v0) * u * u * (3 - 2 * u)
    return points[-1][1]


# Legs move in the (y, z) plane. An angle of 0 points down, positive points backwards.
def angle(a, c):
    return math.atan2(c[0] - a[0], a[1] - c[1])


def reach(hip, knee, ankle, hip_now, target, bend):
    """Two-bone IK. Returns how far to turn the upper and lower leg from rest so the
    ankle lands on `target`. bend: -1 knee forwards, +1 knee backwards."""
    a, c = math.dist(hip, knee), math.dist(knee, ankle)
    d = max(abs(a - c) + 1e-4, min(a + c - 1e-4, math.dist(hip_now, target)))
    upper = angle(hip_now, target) + bend * math.acos((a * a + d * d - c * c) / (2 * a * d))
    joint = (hip_now[0] + a * math.sin(upper), hip_now[1] - a * math.cos(upper))
    turn_upper = upper - angle(hip, knee)
    return turn_upper, angle(joint, target) - angle(knee, ankle) - turn_upper


def foot_path(phase, stance, stride, lift):
    """Where a foot is, relative to rest: planted and sliding back, then swinging forward."""
    half = stance * stride / 2
    if phase < stance:
        return -half + 2 * half * phase / stance, 0.0
    u = (phase - stance) / (1 - stance)
    return half - 2 * half * u * u * (3 - 2 * u), lift * math.sin(math.pi * u)


# --- painted skins -------------------------------------------------------------
def sheet_material(name):
    """A character sheet as a material, its grey backdrop replaced by the paint beside it."""
    source = bpy.data.images.load(str(ROOT / "ref" / name))
    w, h = source.size
    pixels = np.empty(w * h * 4, np.float32)
    source.pixels.foreach_get(pixels)
    pixels = pixels.reshape(h, w, 4)
    rgb, grey = pixels[..., :3], pixels[h - 5, 5, :3]
    flat = rgb.max(axis=2) - rgb.min(axis=2) < 0.03
    like = (np.abs(rgb - grey).sum(axis=2) < 0.1) | (flat & (rgb.max(axis=2) > 0.3) & (rgb.max(axis=2) < grey.max() + 0.03))

    def spread(mask):
        grown = mask.copy()
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            grown |= np.roll(mask, step, axis)
        return grown

    backdrop = np.zeros_like(like)
    backdrop[0, :] = backdrop[-1, :] = True
    backdrop[:, 0] = backdrop[:, -1] = True
    while True:
        grown = backdrop | (spread(backdrop) & like)
        if grown.sum() == backdrop.sum():
            break
        backdrop = grown
    for _ in range(3):  # also drop the dark outline
        backdrop = spread(backdrop)
    known = ~backdrop
    out = pixels.copy()
    for _ in range(40):
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            take = ~known & np.roll(known, step, axis)
            out[take] = np.roll(out, step, axis)[take]
            known |= take
    image = bpy.data.images.new(name + "-skin", w, h, alpha=True)
    image.pixels.foreach_set(out.ravel())
    image.pack()

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 1.0
    picture = mat.node_tree.nodes.new("ShaderNodeTexImage")
    picture.image = image
    mat.node_tree.links.new(picture.outputs["Color"], shader.inputs["Base Color"])
    return mat


def wear_blended(obj, mat, uv_of):
    """uv_of(point, normal) -> (front or back spot on the sheet, side spot). The first goes
    in UV, the second in UV2, and character.gdshader mixes them so there is no seam."""
    data = obj.data
    data.materials.clear()
    data.materials.append(mat)
    if "UVMap" not in data.uv_layers:
        data.uv_layers.new(name="UVMap")
    data.uv_layers.new(name="UV2")
    first, second = data.uv_layers["UVMap"], data.uv_layers["UV2"]
    colour = data.color_attributes["Col"]      # looked up after adding UVs, which moves it
    spots = []
    for v in data.vertices:
        facing, beside = uv_of(v.co, v.normal)
        turned = math.degrees(math.atan2(abs(v.normal.x), abs(v.normal.y)))
        spots.append((facing, beside, max(0.0, min(1.0, (turned - 40) / 22))))
    for loop in data.loops:
        facing, beside, mix = spots[loop.vertex_index]
        first.data[loop.index].uv = facing
        second.data[loop.index].uv = beside
        colour.data[loop.index].color = (mix, mix, mix, 1)


# --- the man -----------------------------------------------------------------
# Traced from ref/man.jpeg enlarged 3x. M is metres per enlarged pixel; Y counts down
# the sheet, `side` X is measured in the left-facing view.
M = 1.8 / 2017
HIP, KNEE, ANKLE = (0.0, 0.86), (-0.015, 0.49), (0.015, 0.12)
MAN_STRIDE = 1.05     # keep in step with main.gd
WHITE = (255, 255, 255)

# coat: Y, half width, front side X, back side X
COAT = [(465, 80, 235, 420), (550, 218, 195, 480), (650, 250, 175, 515), (800, 212, 165, 515),
        (950, 205, 150, 505), (1100, 232, 140, 505), (1300, 252, 112, 535), (1440, 262, 105, 548)]
# head with its hair, then the hair hanging behind: Y, half width, front side X, back side X
HEAD = [(160, 40, 250, 340), (185, 85, 200, 395), (230, 108, 175, 415), (300, 112, 172, 425),
        (355, 100, 168, 428), (400, 88, 178, 400), (440, 66, 188, 350), (468, 34, 215, 290)]
HAIR = [(260, 100, 290, 430), (350, 112, 300, 442), (420, 105, 310, 435), (470, 70, 335, 405)]
NECK = [(400, 55, 230, 345), (480, 60, 232, 370), (540, 70, 235, 385)]
# arm: Y, distance out from the middle, side X, half width, half depth
ARM = [(610, 160, 385, 18, 28), (650, 196, 395, 52, 66), (710, 232, 402, 64, 80), (900, 290, 420, 60, 70),
       (1060, 332, 378, 58, 64), (1155, 354, 350, 66, 70), (1180, 358, 345, 40, 44), (1250, 372, 328, 48, 56),
       (1300, 374, 320, 40, 52), (1345, 366, 316, 20, 30)]
# leg: Y, half width, half depth, centre forwards (pixels)
LEG = [(1230, 62, 70, 0), (1450, 92, 100, 0), (1650, 84, 95, 0), (1780, 88, 98, 0), (1850, 64, 72, 0),
       (1980, 62, 72, 0), (2040, 68, 90, 20), (2100, 80, 125, 50), (2145, 82, 150, 62), (2172, 74, 142, 62)]


def man_uv(kind, s):
    def uv(X, Y):
        return (X / 3 / 1344, 1 - Y / 3 / 756)

    def uv_of(p, n):
        Y = 2175 - p.z / M
        # the drawn legs stand wider apart than the model's
        out = s * float(np.interp(Y, [1450, 1700, 1850, 2170], [112, 128, 155, 198]) - 130) if kind == "leg" else 0.0
        facing = uv(535 + p.x / M + out if n.y < 0 else 1524 - p.x / M - out, Y)
        if kind == "coat":      # the arm covers the side view, so borrow cloth from the back
            return facing, uv(1420 + 0.5 * p.y / M, Y)    # left of the back slit
        if kind == "leg":
            return facing, uv(2230 + float(np.interp(Y, [1450, 1700, 1850, 2170], [375, 385, 415, 406])) + p.y / M, Y)
        return facing, uv(2575 + p.y / M, Y)
    return uv_of


def slices(rows):
    return [((0, ((a + c) / 2 - 345) * M, (2175 - Y) * M), wide * M, (c - a) / 2 * M) for Y, wide, a, c in rows]


def man():
    sheet = sheet_material("man.jpeg")

    def finish(kind, s=0, voxel=0.012):
        if loose:
            sculpt(voxel)
        wear_blended(parts[-1], sheet, man_uv(kind, s))

    for side, s in (("L", 1), ("R", -1)):
        def leg_w(co, side=side):
            if co.z < 0.21:
                t = max(0.0, min(1.0, (co.z - 0.12) / 0.08))
                return {f"foot.{side}": 1 - t, f"shin.{side}": t}
            return blend(f"shin.{side}", f"thigh.{side}", KNEE[1], 0.08)(co)

        loft([((130 * M * s, -forward * M, max(0.01, (2175 - Y) * M)), rx * M, ry * M) for Y, rx, ry, forward in LEG],
             WHITE, leg_w)
        finish("leg", s)

        def arm_w(co, side=side):
            if co.z > 1.36:
                return blend(f"arm.{side}", "chest", 1.42, 0.06)(co)
            return blend(f"fore.{side}", f"arm.{side}", 1.14, 0.07)(co)

        loft([((out * M * s, (x - 345) * M, (2175 - Y) * M), rx * M, ry * M) for Y, out, x, rx, ry in ARM], WHITE, arm_w)
        finish("arm", s, 0.01)

    def coat_w(co):
        if co.z > 0.86:
            return blend("hips", "chest", 1.08, 0.12)(co)
        t = min(0.45, (0.86 - co.z) * 2.25)     # the skirt of the coat follows the legs
        left = max(0.0, min(1.0, 0.5 + co.x / 0.16))
        return {"hips": 1 - t, "thigh.L": t * left, "thigh.R": t * (1 - left)}

    loft(slices(COAT), WHITE, coat_w)
    finish("coat")

    loft(slices(HEAD), WHITE, "head")
    loft(slices(HAIR), WHITE, "head")
    loft(slices(NECK), WHITE, "head")
    ball((0, 0.078, (2175 - 305) * M), 0.026, 0.034, 0.048, WHITE, "head", fused=True)      # tied-back hair
    finish("head", voxel=0.008)

    loft([((0.205, 0.12, z), rx, ry) for z, rx, ry in
          ((0.795, 0.03, 0.07), (0.82, 0.055, 0.095), (0.98, 0.055, 0.095), (1.04, 0.038, 0.08))],
         WHITE, "hips", sides=10, fused=False)                                              # satchel
    finish("bag")

    bones = [("root", (0, 0, 0), (0, 0, 0.2), None), ("hips", (0, 0, 0.86), (0, 0, 1.06), "root"),
             ("chest", (0, 0, 1.06), (0, 0, 1.47), "hips"), ("head", (0, 0, 1.52), (0, 0, 1.8), "chest")]
    for side, s in (("L", 1), ("R", -1)):
        x = 130 * M * s
        shoulder, elbow, hand = (0.19 * s, 0.045, 1.37), (0.259 * s, 0.067, 1.14), (0.333 * s, -0.018, 0.82)
        bones += [(f"thigh.{side}", (x, *HIP), (x, *KNEE), "hips"),
                  (f"shin.{side}", (x, *KNEE), (x, *ANKLE), f"thigh.{side}"),
                  (f"foot.{side}", (x, *ANKLE), (x, -0.17, 0.04), f"shin.{side}"),
                  (f"arm.{side}", shoulder, elbow, "chest"), (f"fore.{side}", elbow, hand, f"arm.{side}")]
    arm = rig(bones)

    def walk(p):
        sink = -0.055 + 0.022 * math.cos(2 * TAU * (p - 0.3))
        swing = math.cos(TAU * p)           # +1 while the left foot is forward
        out = {"hips:move": (0, 0, sink), "chest": (0.07, 0, 0.07 * swing), "head": (-0.05, 0, -0.05 * swing)}
        for side, s, q in (("L", 1, p), ("R", -1, (p + 0.5) % 1)):
            dy, dz = foot_path(q, 0.58, MAN_STRIDE, 0.1)
            thigh, shin = reach(HIP, KNEE, ANKLE, (HIP[0], HIP[1] + sink), (ANKLE[0] + dy, ANKLE[1] + dz), -1)
            toe = 0.45 * math.sin(math.pi * (q - 0.58) / 0.42) if q > 0.58 else 0.0
            out[f"thigh.{side}"] = (thigh, 0, 0)
            out[f"shin.{side}"] = (shin, 0, 0)
            out[f"foot.{side}"] = (toe - thigh - shin, 0, 0)
            out[f"arm.{side}"] = (0.3 * math.cos(TAU * q), -0.01 * s, 0)  # opposite to the leg
            out[f"fore.{side}"] = (-0.18 + 0.12 * math.cos(TAU * q), 0, 0)
        return out

    def idle(p):
        breath = math.sin(TAU * p * 2)
        out = {"chest": (0.014 * breath, 0, 0), "head": (-0.01 * breath, 0, 0.14 * math.sin(TAU * p)),
               "hips:move": (0, 0, 0.003 * breath - 0.004)}
        for side, s in (("L", 1), ("R", -1)):
            out[f"arm.{side}"] = (0.015 * breath, (0.02 + 0.012 * breath) * s, 0)
            out[f"fore.{side}"] = (-0.08, 0, 0)
        return out

    def holding(pose):     # the left hand held out with the lighter
        return lambda p: {**pose(p), "arm.L": (-0.75, 0.02, 0), "fore.L": (-1.1, 0, 0)}

    def hugging(pose):     # both arms under an armful of wood
        arms = {"arm.L": (-0.5, 0, 0), "arm.R": (-0.5, 0, 0), "fore.L": (-1.15, 0, 0), "fore.R": (-1.15, 0, 0)}
        return lambda p: {**pose(p), **arms}

    def reach_out(p):      # to push a door with the right hand
        e = keys(p, (0, 0), (0.35, 1), (0.7, 1), (1, 0))
        return {"arm.R": (-1.35 * e, 0, 0), "fore.R": (-0.2 * e, 0, 0), "chest": (0.14 * e, 0, 0.2 * e)}

    def pickup(p):
        e = keys(p, (0, 0), (0.45, 1), (0.6, 1), (1, 0))
        sink, back = -0.45 * e, 0.1 * e
        thigh, shin = reach(HIP, KNEE, ANKLE, (HIP[0] + back, HIP[1] + sink), ANKLE, -1)
        out = {"hips:move": (0, back, sink), "chest": (0.85 * e, 0, 0), "head": (-0.35 * e, 0, 0),
               "arm.R": (-1.1 * e, 0, 0), "fore.R": (-0.15 * e, 0, 0), "arm.L": (-0.5 * e, 0, 0)}
        for side in ("L", "R"):
            out.update({f"thigh.{side}": (thigh, 0, 0), f"shin.{side}": (shin, 0, 0), f"foot.{side}": (-thigh - shin, 0, 0)})
        return out

    def throw(p):          # let go at 0.55
        return {"arm.R": (keys(p, (0, 0), (0.4, 1.4), (0.62, -1.9), (1, 0)), 0, 0),
                "fore.R": (keys(p, (0, -0.1), (0.4, -1.5), (0.62, -0.1), (1, -0.1)), 0, 0),
                "chest": (keys(p, (0, 0), (0.4, -0.12), (0.65, 0.3), (1, 0)), 0, keys(p, (0, 0), (0.4, -0.5), (0.65, 0.4), (1, 0)))}

    def take_out(p):       # dip into the satchel, then hold it out
        look = keys(p, (0, 0), (0.3, 1), (0.6, 1), (0.95, 0))
        return {"arm.L": (keys(p, (0, 0), (0.35, 0.35), (0.55, 0.35), (0.92, -0.75)), 0.02, 0),
                "fore.L": (keys(p, (0, -0.08), (0.35, -0.7), (0.55, -0.7), (0.92, -1.1)), 0, 0),
                "head": (0.3 * look, 0, 0.35 * look), "chest": (0.1 * look, 0, -0.12 * look)}

    def seated(e):         # 0 standing, 1 sitting on something knee high
        back, sink = 0.36 * e, -0.3 * e
        thigh, shin = reach(HIP, KNEE, ANKLE, (HIP[0] + back, HIP[1] + sink), ANKLE, -1)
        out = {"hips:move": (0, back, sink), "chest": (0.1 * e, 0, 0),
               "arm.L": (-0.35 * e, 0, 0), "arm.R": (-0.35 * e, 0, 0), "fore.L": (-0.5 * e, 0, 0), "fore.R": (-0.5 * e, 0, 0)}
        for side in ("L", "R"):
            out.update({f"thigh.{side}": (thigh, 0, 0), f"shin.{side}": (shin, 0, 0), f"foot.{side}": (-thigh - shin, 0, 0)})
        return out

    def sit_down(p):
        out = seated(keys(p, (0, 0), (1, 1)))
        out["chest"] = (0.1 * p + 0.45 * math.sin(math.pi * p), 0, 0)   # leans out to lower himself
        return out

    def sit(p):
        return seated(1.0)

    def sleep(p):          # only breathing
        return {"chest": (0.03 * math.sin(TAU * p), 0, 0), "head": (0, 0, 0.3)}

    animate(arm, "walk", 1.0, walk)
    animate(arm, "idle", 5.0, idle)
    animate(arm, "sleep", 4.0, sleep)
    animate(arm, "sit", 4.0, sit)
    animate(arm, "sit_down", 1.0, sit_down)
    animate(arm, "walk_light", 1.0, holding(walk))
    animate(arm, "idle_light", 5.0, holding(idle))
    animate(arm, "walk_wood", 1.0, hugging(walk))
    animate(arm, "idle_wood", 5.0, hugging(idle))
    animate(arm, "reach", 0.9, reach_out)
    animate(arm, "pickup", 1.1, pickup)
    animate(arm, "throw", 0.8, throw)
    animate(arm, "take_out", 1.2, take_out)


# --- the dog -----------------------------------------------------------------
# Traced from the left-facing side view of ref/dog.png. SIDE pixels are that view
# enlarged 3x: sheet pixel = (630 + X / 3, 230 + Y / 3).
K = 0.95 / 1170            # metres per side pixel
WHITE_FUR = (255, 255, 255)


def side(x, y):
    """Side-view pixel -> (y, z) in metres."""
    return ((x - 820) * K, (1205 - y) * K)


#         hip/shoulder     knee/elbow       hock/wrist       paw            bend
FRONT = (side(590, 520), side(668, 720), side(575, 1075), side(530, 1170), 1)
HIND = (side(1210, 480), side(1140, 740), side(1340, 940), side(1270, 1160), -1)
DOG_WALK, DOG_RUN = 0.52, 0.8      # keep in step with main.gd

# head, neck and body in one piece: X, top, bottom, half width (metres)
TRUNK = [(70, 228, 268, 0.02), (92, 214, 296, 0.034), (150, 188, 312, 0.042), (205, 158, 312, 0.06),
         (242, 88, 306, 0.104), (300, 44, 300, 0.122), (370, 62, 322, 0.104), (440, 140, 450, 0.09),
         (500, 212, 570, 0.098), (560, 265, 690, 0.132), (640, 305, 742, 0.142), (720, 325, 744, 0.136),
         (820, 342, 722, 0.12), (920, 346, 690, 0.106), (1020, 330, 646, 0.11), (1100, 316, 646, 0.128),
         (1200, 326, 660, 0.13), (1290, 366, 650, 0.104), (1352, 440, 610, 0.045)]
# legs: Y, front edge X, back edge X, half width
FORE = [(560, 540, 690, 0.04), (700, 535, 678, 0.044), (800, 550, 662, 0.036), (900, 562, 645, 0.031),
        (1060, 560, 628, 0.03), (1110, 535, 618, 0.033), (1160, 485, 605, 0.043), (1196, 480, 590, 0.04)]
HAUNCH = [(450, 1090, 1330, 0.045), (600, 1062, 1322, 0.058), (700, 1100, 1328, 0.056), (800, 1180, 1335, 0.044),
          (900, 1250, 1362, 0.032), (950, 1290, 1394, 0.03), (1050, 1278, 1348, 0.028), (1120, 1258, 1358, 0.032),
          (1165, 1202, 1352, 0.043), (1198, 1205, 1338, 0.04)]
TAIL = [(1290, 380, 500, 0.042), (1365, 450, 630, 0.058), (1425, 590, 790, 0.068), (1475, 690, 880, 0.07),
        (1535, 800, 940, 0.05), (1574, 905, 955, 0.012)]
EAR = [(66, 315, 372, 0.01), (84, 296, 398, 0.02), (115, 285, 416, 0.026), (155, 284, 414, 0.028),
       (195, 292, 374, 0.022), (222, 294, 340, 0.015), (236, 302, 320, 0.006)]


def sheet_uv(p, view):
    """Where on the sheet a point of the dog is drawn."""
    y = 230 + (1205 - p.z / K) / 3
    if view == "front":
        x = 188 + p.x / (3 * K)
        if p.z > 0.66 and p.y < -0.3:
            y = 249 + (y - 243) * 1.2
    elif view == "back":
        x = 471 - p.x / (3 * K)
    else:
        x = 630 + (p.y / K + 820) / 3
    return (x / 1774, 1 - y / 887)


def dog_uv(p, n):
    return sheet_uv(p, "front" if n.y < 0 else "back"), sheet_uv(p, "side")


def dog():
    def trunk_w(co):
        if co.y < -0.4 or (co.y < -0.33 and co.z > 0.72):
            return {"head": 1.0}
        if co.y < -0.24 and co.z > 0.56:
            return {"neck": 1.0}
        return {"body": 1.0}

    loft([((0, side(x, 0)[0], side(x, (top + bottom) / 2)[1]), wide, (bottom - top) / 2 * K)
          for x, top, bottom, wide in TRUNK], WHITE_FUR, trunk_w, axis="y")

    for end, rows, joints in (("f", FORE, FRONT), ("b", HAUNCH, HIND)):
        for name, s in ((end + "L", 1), (end + "R", -1)):
            x = (0.088 if end == "f" else 0.082) * s
            hip, knee, hock = joints[0], joints[1], joints[2]

            def leg_w(co, name=name, hip=hip, knee=knee, hock=hock):
                if co.z > knee[1]:
                    t = min(0.9, (co.z - knee[1]) / (hip[1] - knee[1]))
                    return {f"{name}.up": 1 - t, "body": t}
                if co.z < hock[1] + 0.03:
                    return blend(f"{name}.paw", f"{name}.low", hock[1], 0.035)(co)
                return blend(f"{name}.low", f"{name}.up", knee[1], 0.05)(co)

            loft([((x, side((a + c) / 2, y)[0], side(0, y)[1]), wide, (c - a) / 2 * K)
                  for y, a, c, wide in rows], WHITE_FUR, leg_w)
    sculpt(0.01, soften=6)

    def tail_w(co):
        t = max(0.0, min(1.0, (co.y - 0.46) / 0.1))
        return {"tail1": 1 - t, "tail2": t}
    loft([((0, side(x, 0)[0], side(x, (top + bottom) / 2)[1]), wide, (bottom - top) / 2 * K)
          for x, top, bottom, wide in TAIL], WHITE_FUR, tail_w, axis="y")
    sculpt(0.009)

    for s in (-1, 1):
        loft([((s * (0.104 + 0.022 * math.sin(math.pi * (y - 66) / 220)), side((a + c) / 2, y)[0], side(0, y)[1]),
               wide, (c - a) / 2 * K) for y, a, c, wide in EAR], WHITE_FUR, "head", sides=12, fused=False)

    fur = sheet_material("dog.png")
    for obj in parts:
        wear_blended(obj, fur, dog_uv)

    neck, skull, nose = side(500, 420), side(340, 215), side(80, 240)
    chest, rump = side(560, 450), side(1200, 450)
    root, mid, end = side(1325, 465), side(1440, 700), side(1570, 930)
    bones = [("root", (0, 0, 0), (0, 0, 0.15), None), ("body", (0, *rump), (0, *chest), "root"),
             ("neck", (0, *neck), (0, *skull), "body"), ("head", (0, *skull), (0, *nose), "neck"),
             ("tail1", (0, *root), (0, *mid), "body"), ("tail2", (0, *mid), (0, *end), "tail1")]
    for end_name, (hip, knee, hock, paw, _) in (("f", FRONT), ("b", HIND)):
        for name, s in ((end_name + "L", 1), (end_name + "R", -1)):
            x = (0.088 if end_name == "f" else 0.082) * s
            bones += [(f"{name}.up", (x, *hip), (x, *knee), "body"), (f"{name}.low", (x, *knee), (x, *hock), f"{name}.up"),
                      (f"{name}.paw", (x, *hock), (x, *paw), f"{name}.low")]
    arm = rig(bones)

    def legs(out, p, offsets, stance, stride, lift, sink):
        for name, offset in offsets:
            hip, knee, hock, paw, bend = FRONT if name[0] == "f" else HIND
            q = (p + offset) % 1
            dy, dz = foot_path(q, stance, stride, lift)
            # the last segment folds up behind the leg while it swings
            fold = 0.0
            if q > stance:
                fold = (0.9 if name[0] == "f" else 0.45) * math.sin(math.pi * (q - stance) / (1 - stance))
            length, rest = math.dist(hock, paw), angle(hock, paw)
            ground_at = (paw[0] + dy, paw[1] + dz)
            target = (ground_at[0] - length * math.sin(rest + fold), ground_at[1] + length * math.cos(rest + fold))
            up, low = reach(hip, knee, hock, (hip[0], hip[1] + sink), target, bend)
            out[f"{name}.up"] = (up, 0, 0)
            out[f"{name}.low"] = (low, 0, 0)
            out[f"{name}.paw"] = (fold - up - low, 0, 0)
        return out

    def walk(p):
        sink = -0.022 + 0.007 * math.cos(2 * TAU * p)
        out = {"body:move": (0, 0, sink), "neck": (0.05 * math.cos(2 * TAU * p), 0, 0),
               "head": (-0.03 * math.cos(2 * TAU * p), 0, 0), "tail1": (0.2, 0, 0.16 * math.sin(TAU * p)),
               "tail2": (0, 0, 0.16 * math.sin(TAU * p - 1))}
        return legs(out, p, (("bL", 0.0), ("fL", 0.75), ("bR", 0.5), ("fR", 0.25)), 0.64, DOG_WALK, 0.07, sink)

    def run(p):  # a trot: diagonal pairs together
        sink = -0.035 + 0.022 * abs(math.sin(TAU * p))
        out = {"body:move": (0, 0, sink), "neck": (0.2 + 0.04 * math.cos(2 * TAU * p), 0, 0),
               "head": (-0.14, 0, 0), "tail1": (0.7 + 0.07 * math.sin(2 * TAU * p), 0, 0), "tail2": (0.3, 0, 0)}
        return legs(out, p, (("bL", 0.0), ("fR", 0.0), ("bR", 0.5), ("fL", 0.5)), 0.45, DOG_RUN, 0.11, sink)

    def turn(p):  # stepping round on the spot
        out = {"body:move": (0, 0, -0.015), "tail1": (0.2, 0, 0)}
        return legs(out, p, (("bL", 0.0), ("fL", 0.75), ("bR", 0.5), ("fR", 0.25)), 0.6, 0.05, 0.09, -0.015)

    def idle(p):
        look = math.sin(TAU * p)
        wag = math.sin(TAU * p * 9) * max(0.0, math.sin(TAU * p + 1))
        return {"body:move": (0, 0, 0.004 * math.sin(TAU * p * 3) - 0.004),
                "neck": (0.04 * math.sin(TAU * p * 2), 0, 0.14 * look), "head": (0, 0.05 * look, 0.14 * look),
                "tail1": (0, 0, 0.3 * wag), "tail2": (0, 0, 0.25 * wag)}

    animate(arm, "walk", 1.0, walk)
    def planted(out, sink):
        return legs(out, 0.0, (("bL", 0.0), ("fL", 0.0), ("bR", 0.0), ("fR", 0.0)), 1.0, 0.0, 0.0, sink)

    def growl(p):          # head low, tail stiff, trembling
        tremble = math.sin(TAU * p * 22)
        out = {"body:move": (0.003 * tremble, 0, -0.055), "neck": (0.5 + 0.012 * tremble, 0, 0),
               "head": (-0.32, 0, 0), "tail1": (0.75, 0, 0.03 * tremble), "tail2": (-0.15, 0, 0)}
        return planted(out, -0.055)

    def bark(p):
        e = keys(p, (0, 0), (0.25, 1), (0.5, 0.7), (1, 0))
        lift = 0.03 * e - 0.04
        out = {"body:move": (0, -0.05 * e, lift), "neck": (0.35 - 0.5 * e, 0, 0), "head": (-0.15 - 0.35 * e, 0, 0),
               "tail1": (0.8, 0, 0), "tail2": (0.1 * e, 0, 0)}
        return planted(out, lift)

    animate(arm, "run", 1.0, run)
    animate(arm, "idle", 6.0, idle)
    animate(arm, "growl", 2.0, growl)
    animate(arm, "turn", 0.8, turn)
    animate(arm, "bark", 0.45, bark)


for build in (man, dog):
    random.seed(2)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    export(build.__name__, export_animation_mode="NLA_TRACKS")
