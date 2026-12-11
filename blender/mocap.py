"""Carries the motion of Quaternius' CC0 animation libraries (ref/anim/) over to the man."""
import bpy
from mathutils import Quaternion, Vector

from lib import ROOT

# our bone: theirs, as named in the first and the second library
SPINE = {"hips": ("DEF-hips", "pelvis"), "chest": ("DEF-spine.003", "spine_03"), "head": ("DEF-head", "Head")}
# limbs also have their rest direction lined up, as their arms rest sideways
LIMBS = {f"{ours}.{side}": (f"DEF-{first}.{side}", f"{second}_{side.lower()}") for side in "LR" for ours, first, second in
         (("thigh", "thigh", "thigh"), ("shin", "shin", "calf"), ("foot", "foot", "foot"),
          ("arm", "upper_arm", "upperarm"), ("fore", "forearm", "lowerarm"))}


def load(name):
    """Returns their skeleton, and everything imported with it, to be removed afterwards."""
    before = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "ref" / "anim" / f"{name}.glb"))
    objects = [o for o in bpy.data.objects if o not in before[0]]
    actions = {a.name.split("|")[-1]: a for a in bpy.data.actions if a not in before[1]}
    source = next(o for o in objects if o.type == "ARMATURE")
    for track in list(source.animation_data.nla_tracks):
        source.animation_data.nla_tracks.remove(track)
    return source, objects, actions


def sample(arm, source, action, at):
    """Their pose at frame `at`, as rotations for our bones plus how far the hips moved."""
    data = source.animation_data
    data.action = action
    if data.action_slot is None:
        data.action_slot = action.slots[0]
    bpy.context.scene.frame_set(int(at), subframe=at - int(at))
    which = 0 if SPINE["hips"][0] in source.pose.bones else 1
    pose = {}
    for ours, names in {**SPINE, **LIMBS}.items():
        bone = source.pose.bones[names[which]]
        turned = bone.matrix.to_quaternion() @ bone.bone.matrix_local.to_quaternion().inverted()
        if ours in LIMBS:
            mine, other = arm.data.bones[ours], bone.bone
            turned = turned @ (mine.tail_local - mine.head_local).rotation_difference(other.tail_local - other.head_local)
        pose[ours] = turned @ arm.data.bones[ours].matrix_local.to_quaternion()
    hips = source.pose.bones[SPINE["hips"][which]]
    moved = hips.matrix.translation - hips.bone.matrix_local.translation
    pose["move"] = moved * (arm.data.bones["hips"].head_local.z / hips.bone.head_local.z)
    return pose


def bake(arm, name, poses):
    arm.animation_data_create()
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    for frame, pose in enumerate(poses):
        world = {}
        for bone in arm.pose.bones:          # parents come before children
            rest = bone.bone.matrix_local.to_quaternion()
            carried = rest
            if bone.parent:
                carried = world[bone.parent.name] @ bone.parent.bone.matrix_local.to_quaternion().inverted() @ rest
            world[bone.name] = pose.get(bone.name, carried)
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = carried.inverted() @ world[bone.name]
            bone.keyframe_insert("rotation_quaternion", frame=frame)
            if bone.name == "hips":
                bone.location = rest.inverted() @ pose["move"]
                bone.keyframe_insert("location", frame=frame)
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    arm.animation_data.action = None
    for bone in arm.pose.bones:
        bone.rotation_quaternion = Quaternion()
        bone.location = (0, 0, 0)


def borrow(arm, wanted, fps):
    """wanted: {our name: (library, their clip, options)}. Options:
    part=(from, to) as fractions, reverse, still (one frozen moment),
    hold=(library, clip, bones): keep these bones as they are there, riding on the chest."""
    libraries = {name: load(name) for name in ("library1", "library2")}

    def span(library, theirs):
        action = libraries[library][2][theirs]
        return action, *action.frame_range

    for name, (library, theirs, options) in wanted.items():
        source = libraries[library][0]
        action, first, last = span(library, theirs)
        part = options.get("part", (0.0, 1.0))
        start, end = (first + (last - first) * k for k in part)
        seconds = (end - start) / bpy.context.scene.render.fps
        if "still" in options:
            start = end = first + (last - first) * options["still"]
            seconds = 1.0
        frames = max(1, round(seconds * fps))
        poses = []
        for i in range(frames + 1):
            t = 1 - i / frames if options.get("reverse") else i / frames
            poses.append(sample(arm, source, action, start + (end - start) * t))
        if "hold" in options:
            other, held_clip, bones = options["hold"]
            held_action, held_from, _ = span(other, held_clip)
            held = sample(arm, libraries[other][0], held_action, held_from)
            for pose in poses:
                lean = pose["chest"] @ held["chest"].inverted()
                for bone in bones:
                    pose[bone] = lean @ held[bone]
        bake(arm, name, poses)

    for _, objects, actions in libraries.values():
        for obj in objects:
            bpy.data.objects.remove(obj)
        for action in actions.values():
            bpy.data.actions.remove(action)
