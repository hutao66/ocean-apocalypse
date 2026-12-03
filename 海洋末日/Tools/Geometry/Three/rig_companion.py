"""Build a deforming Blender armature from an authored Three.js companion mesh."""

import argparse
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def to_blender(position):
    x, y, z = position
    return Vector((x, -z, y))


def build(payload, collection):
    armature = bpy.data.armatures.new("CompanionSkeleton")
    rig = bpy.data.objects.new("CompanionRig", armature)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for spec in payload["joints"]:
        bone = armature.edit_bones.new(spec["name"])
        bone.head = to_blender(spec["head"])
        bone.tail = to_blender(spec["tail"])
        if spec.get("parent"):
            bone.parent = armature.edit_bones[spec["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")

    materials = {}
    for name, color in payload["materials"].items():
        material = bpy.data.materials.new(name)
        material.diffuse_color = (*color[:3], 1)
        material.use_nodes = True
        shader = material.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = material.diffuse_color
        shader.inputs["Roughness"].default_value = 0.72
        colors = material.node_tree.nodes.new("ShaderNodeVertexColor")
        colors.layer_name = "Pigment"
        material.node_tree.links.new(colors.outputs["Color"], shader.inputs["Base Color"])
        materials[name] = material

    totals = [0, 0]
    for part in payload["parts"]:
        positions = [to_blender(vertex) for vertex in triples(part["positions"])]
        indices = list(triples(part["indices"]))
        mesh = bpy.data.meshes.new(part["name"])
        mesh.from_pydata(positions, [], indices)
        mesh.update()
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        model = bpy.data.objects.new(part["name"], mesh)
        collection.objects.link(model)
        model.parent = rig
        model.data.materials.append(materials[part["material"]])
        pigment = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
        mesh.color_attributes.active_color = pigment
        tint = part.get("colors")
        if tint and len(tint) == len(positions) * 3:
            colors = [component for rgb in triples(tint) for component in (*rgb, 1.0)]
        else:
            colors = [*payload["materials"][part["material"]][:3], 1.0] * len(positions)
        pigment.data.foreach_set("color", colors)
        model.select_set(True)
        if not part.get("attachment"):
            bind_weights(model, part, payload["joints"], len(positions))
            totals[0] += len(positions)
            totals[1] += len(indices)
    socket_bones = {"head": "Head", "back": "Spine", "left": "Spine", "right": "Spine", "tail": "TailMid"}
    for name, position in payload.get("sockets", {}).items():
        parent_bone = socket_bones.get(name)
        if parent_bone not in armature.bones:
            continue
        marker = bpy.data.objects.new("Socket" + name.title(), None)
        collection.objects.link(marker)
        marker.parent = rig
        marker.parent_type = "BONE"
        marker.parent_bone = parent_bone
        bpy.context.view_layer.update()
        transform = marker.matrix_world.copy()
        transform.translation = to_blender(position)
        marker.matrix_world = transform
        marker.select_set(True)
    return rig, totals


def add_equipment(payload, collection):
    spec = payload.get("equipment", [])
    if not spec:
        return
    bpy.context.view_layer.update()
    for item in spec:
        parent = bpy.data.objects.get("Socket" + item["socket"].title())
        if parent is None:
            continue
        model = bpy.data.objects.get(item["object"])
        if model is None:
            raise ValueError(f"Missing equipment object {item['object']}")
        old_matrix = model.matrix_world.copy()
        model.parent = parent
        model.parent_type = "OBJECT"
        model.matrix_world = old_matrix


def triples(values):
    if values and isinstance(values[0], list):
        yield from values
        return
    for index in range(0, len(values), 3):
        yield values[index:index + 3]


def bind_weights(model, part, joints, vertex_count):
    modifier = model.modifiers.new("Deformation", "ARMATURE")
    modifier.object = model.parent
    modifier.use_deform_preserve_volume = True
    indices = part.get("skin_indices")
    weights = part.get("skin_weights")
    if isinstance(indices, list) and isinstance(weights, list) and len(indices) == len(weights) == vertex_count * 2:
        groups = {}
        for vertex in range(vertex_count):
            for lane in range(2):
                amount = float(weights[vertex * 2 + lane])
                if amount <= 0.0:
                    continue
                bone = joints[indices[vertex * 2 + lane]]["name"]
                if bone not in groups:
                    groups[bone] = model.vertex_groups.new(name=bone)
                groups[bone].add([vertex], amount, "REPLACE")
    else:
        group = model.vertex_groups.new(name=part["bone"])
        group.add(list(range(vertex_count)), 1.0, "REPLACE")


def animate(rig, payload):
    if payload.get("locomotion") == "cetacean":
        animate_cetacean(rig, payload["stroke_period"])
        return
    if str(payload.get("locomotion", "")).startswith("roster_"):
        animate_roster(rig, payload["locomotion"])
        return
    skeleton = rig.pose.bones
    rig.animation_data_create()
    for bone in skeleton:
        bone.rotation_mode = "XYZ"
    poses = {
        "Survey": [("Neck", 0.14), ("Head", -0.16), ("TailBase", 0.16), ("TailMid", 0.18)],
        "Idle": [("Spine", 0.025), ("Neck", 0.04), ("Head", -0.035), ("TailBase", 0.08), ("TailMid", 0.1)],
    }
    for clip, channels in poses.items():
        for frame, factor in [(1, 0.0), (25, 1.0), (49, 0.0), (73, -0.6), (97, 0.0)]:
            for name, amount in channels:
                bone = skeleton.get(name)
                if bone is None:
                    continue
                bone.rotation_euler.y = amount * factor
                bone.rotation_euler.z = amount * factor * (0.25 if name.startswith("Tail") else 0.7)
                bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=name)
        action = rig.animation_data.action
        if action is None:
            raise ValueError("The mesh does not declare the companion animation joints.")
        action.name = clip
        strip = rig.animation_data.nla_tracks.new()
        strip.name = clip
        strip.strips.new(clip, 1, action)
        rig.animation_data.action = None
    bpy.context.scene.frame_set(1)


def animate_cetacean(rig, stroke_period):
    scene = bpy.context.scene
    scene.render.fps = 24
    rig.animation_data_create()
    skeleton = rig.pose.bones
    for bone in skeleton:
        bone.rotation_mode = "XYZ"
    # X/Z of each bone are perpendicular to its local length. Derive the axis
    # from the rest-space transverse direction so flukes beat vertically.
    channels = (
        ("Spine", (0, 1, 0), 0.035, 0.05),
        ("Neck", (0, 1, 0), -0.038, 0.04),
        ("Head", (0, 1, 0), -0.028, -0.02),
        ("TailBase", (0, 1, 0), 0.14, -0.43),
        ("TailMid", (0, 1, 0), 0.19, -0.94),
        ("Flukes", (0, 1, 0), 0.17, -1.48),
        ("FlipperLeft", (1, 0, 0), 0.13, -0.48),
        ("FlipperRight", (1, 0, 0), -0.13, -0.48),
    )
    for name, power, period in (
        ("Idle", 0.29, stroke_period * 1.50),
        ("Swim", 1.0, stroke_period),
        ("Survey", 0.61, stroke_period * 1.22),
    ):
        frames = round(period * scene.render.fps)
        for tick in range(13):
            phase = math.tau * tick / 12
            frame = 1 + frames * tick / 12
            for bone_name, axis, amplitude, delay in channels:
                pose = skeleton[bone_name]
                axis = pose.bone.matrix_local.to_3x3().inverted() @ Vector(axis)
                beat = math.sin(phase + delay) * amplitude * power
                yaw = math.sin(phase) * 0.28 if name == "Survey" else 0.0
                if bone_name == "Spine":
                    yaw_axis = pose.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, 1))
                    axis_angle = axis * beat + yaw_axis * yaw
                elif bone_name.startswith("Flipper") and name == "Survey":
                    axis_angle = axis * (beat + yaw * 0.36)
                else:
                    axis_angle = axis * beat
                pose.rotation_euler = axis_angle
                pose.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone_name)
        action = rig.animation_data.action
        action.name = name
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        rig.animation_data.action = None
    scene.frame_set(1)


def animate_roster(rig, locomotion):
    scene = bpy.context.scene
    scene.render.fps = 24
    rig.animation_data_create()
    bones = rig.pose.bones
    tracks = {
        "Idle": (0.38, 72),
        "Survey": (0.74, 64),
    }
    if locomotion == "roster_swim":
        tracks["Swim"] = (1.0, 58)
    if locomotion == "roster_flight":
        tracks["Flight"] = (1.0, 50)
    for clip, (strength, duration) in tracks.items():
        for sample in range(13):
            phase = math.tau * sample / 12.0
            frame = 1 + duration * sample / 12.0
            for bone in bones:
                name = bone.name
                if name == "Spine":
                    axis, amplitude, lag = (0, 1, 0), 0.027, 0.0
                elif name in ("Neck", "Head"):
                    axis, amplitude, lag = (0, 1, 0), 0.055 if name == "Neck" else -0.045, 0.67
                elif name in ("TailBase", "TailMid"):
                    axis = (0, 0, 1) if locomotion == "roster_swim" else (0, 1, 0)
                    amplitude = 0.23 if locomotion == "roster_swim" else 0.11
                    lag = -0.50 if name == "TailBase" else -1.02
                elif name.startswith(("Wing", "Flipper")):
                    axis, amplitude, lag = (1, 0, 0), 0.16 if "Flipper" in name else 0.34, -0.16
                    if "Left" in name:
                        amplitude *= -1
                elif name.endswith("Upper") and clip == "Survey":
                    axis, amplitude, lag = (0, 1, 0), 0.075, 0.4 if "Left" in name else math.pi + 0.4
                else:
                    continue
                local = bone.bone.matrix_local.to_3x3().inverted() @ Vector(axis)
                bone.rotation_mode = "XYZ"
                bone.rotation_euler = local * (math.sin(phase + lag) * amplitude * strength)
                bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=name)
        action = rig.animation_data.action
        action.name = clip
        track = rig.animation_data.nla_tracks.new()
        track.name = clip
        track.strips.new(clip, 1, action)
        rig.animation_data.action = None
    scene.frame_set(1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--skip-blend", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    payload = json.loads(args.source.read_text(encoding="utf-8"))
    if not payload["joints"] or not payload["parts"]:
        raise ValueError("The companion mesh must contain geometry and a skeleton.")
    bpy.ops.object.select_all(action="DESELECT")
    collection = bpy.data.collections.new("ThreeAuthoredCompanion")
    bpy.context.scene.collection.children.link(collection)
    rig, (vertices, triangles) = build(payload, collection)
    add_equipment(payload, collection)
    animate(rig, payload)
    args.destination.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(args.destination.with_suffix(".glb")), export_format="GLB",
                             use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS",
                             export_vertex_color="ACTIVE")
    if not args.skip_blend:
        bpy.ops.wm.save_as_mainfile(filepath=str(args.source.with_suffix(".blend")))
    print(f"THREE_RIG {vertices} vertices, {triangles} triangles, {len(payload['joints'])} bones")


if __name__ == "__main__":
    main()
