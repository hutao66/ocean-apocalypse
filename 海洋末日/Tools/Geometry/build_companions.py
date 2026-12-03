"""Build native Blender geometry and export the companion GLBs and manifest."""

import argparse
import json
import math
import struct
import sys
from math import cos, pi, sin
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from companion_anatomy import CUSTOM_ANATOMY
from companion_species import SPECIES


ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Assets" / "Companions"
MIN_FACES = 100_000


def rgb(value):
    values = [int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return np.array([v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values])


def material(name, color, metallic=0.0, roughness=0.55, vertex_color=False):
    surface = bpy.data.materials.new(name)
    surface.use_nodes = True
    shader = next(node for node in surface.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if vertex_color:
        attribute = surface.node_tree.nodes.new("ShaderNodeVertexColor")
        attribute.layer_name = "Pigment"
        surface.node_tree.links.new(attribute.outputs["Color"], shader.inputs["Base Color"])
    return surface


def catmull(points, resolution):
    offset = np.linspace(0, len(points) - 1, resolution)
    index = np.minimum(offset.astype(int), len(points) - 2)
    fraction = (offset - index)[:, None]
    a, b, c, d = (points[np.clip(index + n, 0, len(points) - 1)] for n in (-1, 0, 1, 2))
    return 0.5 * ((2 * b) + (-a + c) * fraction + (2*a - 5*b + 4*c - d) * fraction**2 + (-a + 3*b - 3*c + d) * fraction**3)


def profile(points):
    return [(x, 0, height, width, depth) for x, height, width, depth in points]


def empty(name, position=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = position
    return obj


def mesh_object(name, coordinates, faces, mat, parent, color=None, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(coordinates.tolist() if isinstance(coordinates, np.ndarray) else coordinates, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    mesh.materials.append(mat)
    if smooth:
        mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), dtype=bool))
    if color is not None:
        attribute = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
        attribute.data.foreach_set("color", color.astype(np.float32).ravel())
        mesh.color_attributes.active_color = attribute
    return obj


class Sculpt:
    def __init__(self, creature):
        self.species = creature
        self.tags = set(creature.features)
        self.seed = sum((i + 1) * ord(c) for i, c in enumerate(creature.id))
        self.coat = rgb(creature.color)
        self.mark = rgb(creature.accent)
        self.root = empty("Companion")
        self.skin = material("Skin", self.coat, roughness=0.44 if creature.group.startswith("marine") else 0.64, vertex_color=True)
        self.horn = material("Horn and claw", rgb("b29a79"), roughness=0.48)
        self.mouth = material("Mouth seam", rgb("382727"), roughness=0.66)
        self.eye = material("Eye", rgb("b99357"), roughness=0.19)
        self.pupil = material("Pupil", rgb("101820"), roughness=0.24)
        self.belly = material("Ventral markings", self.coat * 0.28 + self.mark * 0.72, roughness=0.61)
        self.feather = material("Feather keratin", self.mark * 0.55 + self.coat * 0.45, roughness=0.69)
        self.feather_tip = material("Flight feathers", rgb("dccdb8") if "white_wings" in self.tags else self.coat * 0.59, roughness=0.73)

    def tube(self, name, profile, mat=None, rings=22, sides=20, primary=False, texture=True):
        sections = catmull(np.asarray(profile, dtype=np.float32), rings)
        centers = sections[:, :3]
        widths = np.maximum(sections[:, 3], 0.0008)
        depths = np.maximum(sections[:, 4], 0.0008)
        tangent = np.gradient(centers, axis=0)
        tangent /= np.linalg.norm(tangent, axis=1)[:, None]
        reference = np.repeat([[0.0, 1.0, 0.0]], rings, axis=0)
        if abs(float(tangent[len(tangent) // 2, 1])) > 0.7:
            reference[:] = (1.0, 0.0, 0.0)
        upper = np.cross(tangent, reference)
        upper /= np.maximum(np.linalg.norm(upper, axis=1)[:, None], 1e-5)
        lateral = np.cross(upper, tangent)
        angles = np.linspace(0.0, 2 * pi, sides, endpoint=False)[None, :, None]
        y = np.linspace(0, 1, rings)[:, None]
        theta = angles[..., 0]
        coarse = np.sin(y * 54.0 + self.seed) * np.cos(theta * 11.0 + y * 14.0)
        dense = np.sin(y * 280.0 + np.cos(theta * 74.0) * 1.4) * np.cos(theta * 93.0 - y * 17.0)
        is_smooth_diver = self.species.shape in {"cetacean", "marine_reptile", "fish"}
        fine_detail = 0.0012 if is_smooth_diver else 0.0048
        shape_detail = 0.004 if is_smooth_diver else 0.013
        organic = 1 + ((coarse * shape_detail + dense * fine_detail) if primary else coarse * 0.009) if texture else np.ones_like(coarse)
        contour = (np.cos(angles) * widths[:, None, None] * lateral[:, None, :] + np.sin(angles) * depths[:, None, None] * upper[:, None, :])
        positions = centers[:, None, :] + contour * organic[..., None]
        faces = [(row * sides + col, row * sides + (col + 1) % sides, (row + 1) * sides + (col + 1) % sides, (row + 1) * sides + col) for row in range(rings - 1) for col in range(sides)]
        faces += [tuple(range(sides - 1, -1, -1)), tuple(range((rings - 1) * sides, rings * sides))]
        colors = None
        if mat is None:
            underside = np.clip((-np.sin(theta) - 0.12) * 1.08, 0.0, 1.0)
            if "countershade" in self.tags:
                underside = np.clip((-np.sin(theta) - 0.16) * 1.46, 0, .92)
            shade = .09 + .13 * coarse + dense * .045
            if "neck_stripes" in self.tags:
                shade += .22 * np.maximum(0, np.sin(y * 83 + theta * .75 + coarse)) ** 3
            if "scars" in self.tags:
                shade += .32 * np.maximum(0, np.sin(theta * 8.0 + y * 134.0 + coarse * 1.8)) ** 14
            if "mottled" in self.tags or "flecked" in self.tags:
                shade += .25 * np.maximum(0, np.sin(y * 175.0 + np.cos(theta * 19.0)) * np.sin(theta * 23 + y * 155)) ** 2
            shade = np.clip(shade + underside * .62, 0, .86)[..., None]
            pigment = self.coat[None, None, :] * (1 - shade) + self.mark[None, None, :] * shade
            colors = np.concatenate((pigment, np.ones((*shade.shape[:2], 1))), axis=2).reshape((-1, 4))
        return mesh_object(name, positions.reshape((-1, 3)), faces, mat or self.skin, self.root, colors)

    def core(self, profile):
        return self.tube("Body", profile, rings=231, sides=440, primary=True)

    def oval(self, name, center, radius, mat=None):
        x, y, z = center
        a, b, c = radius
        return self.tube(name, [(x + a * cos(theta), y, z, b * sin(theta), c * sin(theta)) for theta in np.linspace(pi, 0.0, 9)], mat)

    def limb(self, name, start, joint, end, radius, fingers=3, talon=0.11):
        a, b, c = (Vector(p) for p in (start, joint, end))
        self.tube(name, [(*a, radius, radius * 1.18), (*a.lerp(b, .53), radius * .86, radius * .88), (*b, radius * .56, radius * .56), (*c, radius * .36, radius * .44)], rings=31, sides=24)
        self.oval(name + "Pad", (c.x + radius * .36, c.y, c.z), (radius * .84, radius * .67, radius * .43))
        for toe in range(fingers):
            spread = (toe - (fingers - 1) / 2) * radius * .58
            tip = c + Vector((radius * 1.3, spread, -radius * .23))
            base = c + Vector((radius * .15, spread * .54, 0))
            self.tube(name + "Digit", [(*base, radius * .19, radius * .21), (*tip, radius * .14, radius * .12), (*(tip + Vector((talon, spread * .13, -.02))), .003, .003)], self.horn, rings=12, sides=11)

    def face(self, head, length, width, height, beaked=False, aquatic=False):
        x, z = head
        for side in (-1, 1):
            eye_pos = (x - length * 0.22, side * width * .92, z + height * .18)
            scale = min(.11, width * .22)
            self.oval("EyeRidge", eye_pos, (scale * 1.44, scale * .82, scale * 1.11))
            eyeball = (eye_pos[0] + scale * .08, eye_pos[1] + side * scale * .46, eye_pos[2])
            self.oval("Iris", eyeball, (scale * .76, scale * .52, scale * .72), self.eye)
            self.oval("Pupil", (eyeball[0] + scale * .13, eyeball[1] + side * scale * .29, eyeball[2]), (scale * .36, scale * .35, scale * .52), self.pupil)
            tip = x + length * .92
            self.tube("MouthLine", [(x - length * .4, side * width * .92, z-height * .17, .009, .013), (x + length * .32, side * width * .77, z-height * .29, .009, .012), (tip, side * width * .08, z-height*.27, .002, .003)], self.mouth, rings=16, sides=7)
        if beaked:
            self.tube("Beak", [(x + length*.27, 0, z-height*.14, width*.79, height*.47), (x + length*.71, 0, z-height*.16, width*.50, height*.30), (x + length*1.01, 0, z-height*.34, .004, .007)], self.horn)
        elif not aquatic:
            self.oval("Nostril", (x + length * .65, width*.55, z+height*.10), (length*.075, .025, .023), self.mouth)

    def horn_curve(self, name, base, end, width, mat=None, bend=.18):
        start, tip = Vector(base), Vector(end)
        middle = start.lerp(tip, .60) + Vector((bend, 0, bend * .40))
        self.tube(name, [(*start, width, width * .94), (*middle, width * .58, width * .56), (*tip, .004, .004)], mat or self.horn, rings=20, sides=16)

    def blade(self, name, base, ring, mat=None, resolution=8):
        # A curved, lens-shaped closed surface, for webbing, dorsal fins and plates.
        base = Vector(base)
        perimeter = [Vector(point) for point in ring]
        center = sum(perimeter, Vector()) / len(perimeter)
        normal = (perimeter[1] - perimeter[0]).cross(perimeter[2] - perimeter[0]).normalized()
        radius = max((center - point).length for point in perimeter)
        rings = [center + normal * radius * .035]
        for layer in range(1, resolution + 1):
            fraction = layer / resolution
            rings.extend(center.lerp(point, fraction) + normal * radius * .09 * sin(fraction * pi) + (base - center) * .03 for point in perimeter)
        vertices = [tuple(point) for point in rings] + [tuple(center - normal * radius * .07)]
        n = len(perimeter)
        faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
        for row in range(resolution - 1):
            for i in range(n):
                a = 1 + row*n+i
                b = 1 + row*n + (i+1) % n
                faces.append((a, a+n, b+n, b))
        faces.extend((len(vertices)-1, len(vertices)-2-(n-1-(i+1)%n), len(vertices)-2-(n-1-i)) for i in range(n))
        return mesh_object(name, vertices, faces, mat or self.feather, self.root)

    def feathers(self, name, start, end, spread, side=1, count=12):
        start, end = Vector(start), Vector(end)
        for index in range(count):
            phase = index / max(count - 1, 1)
            base = start.lerp(end, phase)
            trail = base + Vector((-spread * (0.35 + .40*phase), side * spread * (.42 + .24*sin(pi*phase)), -spread * (.23 + .18*phase)))
            width = spread * .075
            self.blade(name, base, [base, base.lerp(trail, .43) + Vector((width, 0, width)), trail, base.lerp(trail, .57) - Vector((width, 0, width))], self.feather_tip if index % 4 > 1 else self.feather, resolution=3)


def biped(sculpt):
    tags = sculpt.tags
    form = sculpt.species.shape
    bird = form == "birdlike"
    lightly_built = form == "raptor" or "slender" in tags
    robust = "stocky" in tags or "massive_head" in tags
    body_w = .40 if robust else (.22 if lightly_built else .33)
    hip = 1.22 if "long_legs" in tags else (1.12 if lightly_built else 1.27)
    if "slender" in tags:
        body_w *= .72
    if "heavy_tail" in tags:
        hip -= .30
    tall = .73 if "tall_neck" in tags else (.35 if bird else 0.)
    skull = .75 if "massive_head" in tags else (.68 if "long_snout" in tags else (.26 if lightly_built or bird else .47))
    face_w = (.31 if robust else .21) if not bird else .15
    face_h = (.38 if robust else .22) if not bird else (.24 if "deep_beak" in tags else .14)
    face_x = .91 + (.21 if "long_snout" in tags else 0.)
    face_z = hip + .39 + tall
    tail_x = -2.55 if lightly_built else -2.17
    tail_z = hip + (.01 if "heavy_tail" in tags else .13)
    sculpt.core(profile([(tail_x, tail_z, .004, .004), (-1.68, hip+.13, body_w*.28, body_w*.42), (-.91, hip+.06, body_w*.64, body_w*.58), (-.44, hip, body_w*.99, body_w*1.10), (.02, hip-.025, body_w, body_w*1.16), (.47, hip+.012, body_w*.70, body_w*.90), (.68, hip+.19+tall*.43, body_w*.38, body_w*.48), (face_x-skull*.45, face_z-.025, face_w*.88, face_h*.75), (face_x, face_z, face_w, face_h), (face_x+skull*.61, face_z-.019, face_w*.58, face_h*.51), (face_x+skull, face_z-face_h*.25, .003, .011)]))
    sculpt.face((face_x, face_z), skull, face_w, face_h, bird)
    for side in (-1, 1):
        shift = .12 * side
        sculpt.limb("HindLeg", (-.31, side*body_w*.70, hip), (.05+shift, side*(body_w+.10), hip*.48), (-.04+shift, side*(body_w+.14), .07), body_w*.54, talon=.12 if "sickle" in tags else .05)
        arm_length = .22 if "short_arms" in tags else (.69 if "long_claws" in tags else .36)
        sculpt.limb("Forelimb", (.40, side*body_w*.66, hip+.06), (.39, side*body_w, hip-arm_length*.54), (.58+arm_length*.21, side*(body_w+.06), hip-arm_length), body_w*.23, fingers=2 if "short_arms" in tags else 3, talon=.20 if "long_claws" in tags else .045)
        if "feathers" in tags:
            sculpt.feathers("ArmWing", (.48, side*body_w*.70, hip+.095), (-.19, side*(body_w+.16), hip-.31), .68 if "four_wings" in tags else .35, side)
            if "four_wings" in tags:
                sculpt.feathers("HindWing", (-.32, side*body_w, hip-.17), (-.10, side*(body_w+.17), .39), .49, side)
            sculpt.feathers("TailFan", (-1.02, side*.04, hip+.13), (tail_x+.08, side*.038, tail_z), .28 if "four_wings" in tags else .15, side)
        if "brow_crests" in tags or "brow_horns" in tags:
            sculpt.horn_curve("Brow", (face_x-skull*.3, side*face_w*.8, face_z+face_h*.65), (face_x-skull*.57, side*face_w, face_z+face_h+.19), face_w*.29, bend=.025)
        if "double_crest" in tags:
            x = face_x-skull*.14
            y = side*face_w*.46
            sculpt.blade("CranialCrest", (x, y, face_z), [(x-.28,y,face_z+.08),(x-.18,y,face_z+.31),(x+.07,y,face_z+.39),(x+.41,y,face_z+.12)])
    if "crest" in tags or "head_plume" in tags:
        sculpt.horn_curve("Crown", (face_x,0,face_z+face_h*.62), (face_x-.29,0,face_z+face_h+.29), face_w*.38, sculpt.feather, bend=.01)
    if "sail" in tags:
        for i in range(13):
            x = -.90 + i*.125
            height = .14 + sin(pi*i/13)**.72 * .83
            sculpt.blade("RaisedDorsalSail", (x, 0, hip+.28), [(x-.15,0,hip+.22),(x-.09,0,hip+.25+height),(x+.04,0,hip+.25+height*.91),(x+.14,0,hip+.18)], sculpt.feather)
    return (face_x, 0, face_z+face_h*.88), (-.25, 0, hip+body_w*1.1), (-.03, body_w, hip*.91), (tail_x+.20, 0, tail_z)


def quadruped(sculpt):
    tags = sculpt.tags
    form = sculpt.species.shape
    horned = form == "ceratopsian"
    sauropod = form == "sauropod"
    low = form == "low_quadruped"
    body_w = .58 if low or "stocky" in tags else .46
    hip = .83 if low else 1.07
    body_h = .52 if low else .55
    shoulder = hip + (.33 if "front_tall" in tags else .03)
    face_x = 1.57 if horned else 1.87
    face_z = shoulder+.14 if horned else (shoulder+.45 if not low else shoulder-.17)
    tail_x = -2.42 if low else -2.12
    if sauropod:
        face_x = 2.85 if "low_neck" in tags else (2.25 if "short_neck" in tags else 1.82)
        face_z = 1.48 if "low_neck" in tags else (2.04 if "short_neck" in tags else 3.20)
        tail_x = -3.78 if "whip_tail" in tags else -2.53
    skull = (.39 if horned else .30) if not sauropod else .25
    face_w = .30 if horned else .23
    face_h = .30 if horned else .19
    if "small_frill" in tags:
        face_w *= .72
        face_h *= .84
    neck_x = .99 if not sauropod else 1.34
    sculpt.core(profile([(tail_x,hip*.72,.004,.004),(-1.76,hip*.84,.16,.16),(-1.05,hip+.04,.28,.24),(-.63,hip,body_w*.84,body_h*.84),(-.1,hip,body_w,body_h),(+.57,shoulder,body_w*.85,body_h*.87),(neck_x,shoulder+.08,body_w*.49,body_h*.48),((neck_x+face_x)*.5,(shoulder+face_z)*.51,face_w*.71,face_h*.72),(face_x-skull*.23,face_z,face_w,face_h),(face_x+skull*.62,face_z-.013,face_w*.62,face_h*.57),(face_x+skull,face_z-face_h*.21,.004,.013)]))
    sculpt.face((face_x,face_z),skull,face_w,face_h,horned or form=="hadrosaur")
    for side in (-1, 1):
        offset = .1 * side
        sculpt.limb("RearLeg", (-.46,side*body_w*.75,hip+.05),(-.60+offset,side*body_w*.89,hip*.51),(-.48+offset,side*body_w*.98,.074), body_w*(.51 if sauropod else .42), fingers=3, talon=.028)
        sculpt.limb("ForeLeg", (.58,side*body_w*.72,shoulder),(.73-offset,side*body_w*.95,shoulder*.58),(.62-offset,side*body_w*.97,.065), body_w*(.50 if sauropod else .38), fingers=3, talon=.026)
    if horned:
        scale = .48 if "small_frill" in tags else (.85 if "stocky" in tags else 1.12)
        center = Vector((face_x-skull*.78,0,face_z+.05))
        ring = [center+Vector((-.16*max(0.,sin(t)), face_w*1.80*cos(t)*scale, .55*sin(t)*scale)) for t in np.linspace(0,2*pi,20,endpoint=False)]
        sculpt.blade("Frill",center,ring,sculpt.feather,resolution=11)
        if "long_horns" in tags:
            for side in (-1,1):
                sculpt.horn_curve("BrowHorn",(face_x-.09,side*face_w*.76,face_z+.18),(face_x+.69,side*face_w*.99,face_z+.53),.112)
        if "crown_frill" in tags:
            for angle in np.linspace(.43,2.74,7):
                base = center+Vector((-.06,face_w*1.58*cos(angle),.49*sin(angle)))
                sculpt.horn_curve("FrillSpike",base,base+Vector((-.34,.41*cos(angle),.35*sin(angle))),.064,bend=-.06)
        if "nasal_horn" in tags or "long_horns" in tags:
            sculpt.horn_curve("NoseHorn",(face_x+.28,0,face_z+.08),(face_x+.43,0,face_z+(.59 if "nasal_horn" in tags else .25)),.08)
        if "tail_quills" in tags:
            for i in range(13):
                x = -.93 - i*.068
                sculpt.horn_curve("TailQuill",(x,0,hip+.13),(x-.19,0,hip+.40-i*.012),.018,sculpt.feather,bend=-.01)
    if "tubular_crest" in tags:
        sculpt.horn_curve("CrestTube",(face_x,0,face_z+face_h*.69),(face_x-.89,0,face_z+.57),.137,sculpt.feather,bend=-.08)
    if "plates" in tags:
        for i in range(12):
            x = -1.76+i*.241
            y = .14 * (-1)**i
            baseline = hip + .18 + .21 * sin(pi * i/12)
            height = .15 + .61*sin(pi*(i+1)/13)**1.19
            sculpt.blade("DorsalPlate",(x,y,baseline),[(x-.18,y,baseline-.08),(x-.20,y,baseline+.40*height),(x-.12,y,baseline+height),(x+.065,y,baseline+height*.82),(x+.19,y,baseline+.22*height),(x+.16,y,baseline-.08)])
    if "tail_spikes" in tags:
        for side in (-1,1):
            for i in range(2):
                x = -2.05+i*.22
                sculpt.horn_curve("TailSpike",(x,0,hip*.80),(x-.18,side*(.47+i*.09),hip+.13),.067)
    if "tail_club" in tags:
        sculpt.oval("TailClub",(tail_x+.10,0,hip*.73),(.29,.28,.16),sculpt.feather)
    if "armor" in tags:
        for row in range(9):
            x = -1.14+row*.22
            for side in (-1,0,1):
                y = side*body_w*(.72 if row > 1 else .53)
                sculpt.oval("Osteoderm",(x,y,hip+body_h*(.79 if side else .97)),(.148,.127,.094),sculpt.feather)
    return (face_x,0,face_z+face_h*.90), (-.26,0,hip+body_h*1.05), (.06,body_w,hip*.87), (tail_x+.18,0,hip*.73)


def swimmer(sculpt):
    tags = sculpt.tags
    form = sculpt.species.shape
    z = .70
    hull = .43 if form == "cetacean" else .28
    if "inflated" in tags:
        hull = .62
    face_x = 1.04 if "inflated" in tags else 1.38
    face_w = hull * (.64 if "bottlenose" in tags else .92)
    face_h = hull * (.87 if "block_head" in tags else .58)
    snout = .24 if "melon" in tags else (.70 if "long_snout" in tags or "bottlenose" in tags else .42)
    tail = -2.37 if "eel" in tags else -2.02
    if "long_neck" in tags:
        face_x += .70
        z += .11
        face_w = .15
        face_h = .13
    if "block_head" in tags:
        snout = .71
        face_x = 1.26
    half = .14 if "eel" in tags else hull
    tail_w = .22 if "eel" in tags else .10
    face_taper = .85 if "block_head" in tags else .55
    sculpt.core(profile([(tail,z+.03,.008,.008),(-1.68,z,tail_w,tail_w*.94),(-1.10,z+.04,half*.63,half*.73),(-.51,z+.04,half*.88,half),(.15,z,half,half*.93),(.68,z,half*.90,half*.85),(face_x-snout*.59,z,face_w*.88,face_h*.84),(face_x,z,face_w,face_h),(face_x+snout*.77,z-.019,face_w*face_taper,face_h*face_taper),(face_x+snout,z-.028,.025,.025)]))
    sculpt.face((face_x,z),snout,face_w,face_h,False,True)
    if "eel" in tags or "shark" in tags:
        sculpt.blade("VerticalTail",(tail+.28,0,z),[(tail+.25,0,z+.23),(tail-.34,0,z+.57),(tail-.16,0,z+.09),(tail-.28,0,z-.36),(tail+.35,0,z-.16)])
    else:
        for side in (-1,1):
            sculpt.blade("Fluke",(tail+.17,0,z),[(tail+.20,0,z),(tail-.02,side*.39,z+.015),(tail-.39,side*.73,z+.08),(tail-.31,side*.34,z-.012),(tail-.39,0,z-.01)])
    if "dorsal" in tags or "shark" in tags or "dorsal_knuckles" in tags:
        tall = .18 if "dorsal_knuckles" in tags else .56
        sculpt.blade("Dorsal",(0,0,z+half*.80),[(.27,0,z+half*.72),(.02,0,z+half+tall*.91),(-.27,0,z+half+tall),(-.18,0,z+half*.95),(-.43,0,z+half*.65)])
    if "dorsal_knuckles" in tags:
        for i in range(5):
            sculpt.oval("DorsalKnuckle",(-.49-i*.20,0,z+half*(.70-i*.08)),(.095,.064,.065),sculpt.feather)
    if "eel" in tags:
        for i in range(19):
            x = -1.9+i*.116
            sculpt.blade("AnalRibbon",(x,0,z-.12),[(x-.10,0,z-.09),(x-.14,0,z-.25),(x+.035,0,z-.26),(x+.13,0,z-.10)],sculpt.feather)
    else:
        spread = 1.08 if "long_flippers" in tags else (.79 if "big_flippers" in tags else .49)
        for side in (-1,1):
            for base_x in ([.33,-.62] if "big_flippers" in tags else [.32]):
                sculpt.blade("Flipper",(base_x,side*half*.80,z-.13),[(base_x+.14,side*half*.73,z-.12),(base_x-.21,side*(half+spread*.61),z-.22),(base_x-.71,side*(half+spread),z-.34),(base_x-.51,side*(half+spread*.42),z-.31),(base_x-.26,side*half*.76,z-.19)],sculpt.belly if "long_flippers" in tags else sculpt.feather,resolution=11)
    if "pleats" in tags:
        for side in (-1,1):
            for line in range(7):
                y = .025 + line * .048
                sculpt.tube("VentralPleat",[(face_x+.15,side*y*.69,z-face_h*.61,.013,.009),(.62,side*y,z-half*.87,.009,.009),(-.14,side*y*.92,z-half*.91,.003,.004)],sculpt.belly,rings=19,sides=7)
    if "tubercles" in tags or "barnacles" in tags:
        for side in (-1,1):
            for i in range(7):
                x = face_x + (i-3)*.093
                sculpt.oval("SkinNodule",(x,side*face_w*(.67+i*.021),z+face_h*(.69-.057*i)),(.038,.027,.034),sculpt.belly)
    return (face_x,0,z+face_h*.94), (-.26,0,z+half*.94), (.06,half,z), (tail+.20,0,z)


def flyers(sculpt):
    tags = sculpt.tags
    tall = "tall_neck" in tags
    x = 1.05 if tall else .76
    z = 1.85 if tall else .89
    neck = .80 if tall else .35
    snout = .80 if sculpt.species.shape == "pterosaur" else .30
    sculpt.core(profile([(-.95,.58,.01,.016),(-.68,.59,.23,.21),(-.23,.52,.39,.34),(.28,.61,.33,.30),(.53,.68+neck*.50,.16,.13),(x-.12,z-.03,.14,.13),(x,z,.16,.16),(x+snout*.37,z-.02,.075,.08),(x+snout,z-.10,.003,.006)]))
    sculpt.face((x,z),snout,.16,.16,True)
    for side in (-1,1):
        sculpt.limb("PerchLeg",(-.22,side*.25,.51),(-.33,side*.28,.28),(-.12,side*.30,.07),.07,talon=.035)
        if sculpt.species.shape == "pterosaur":
            outer = 1.61 if tall else 1.97
            sculpt.tube("WingSpar",[(.28,side*.25,.65,.105,.070),(.43,side*.79,.58,.052,.063),(.12,side*1.13,.52,.032,.031),(-.45,side*outer,.33,.005,.008)],rings=28,sides=22)
            sculpt.blade("WingMembrane",(.14,side*.42,.55),[(.29,side*.22,.64),(.46,side*.77,.57),(.12,side*1.14,.51),(-.45,side*outer,.33),(-.50,side*1.22,.38),(-.86,side*.44,.49),(-.55,side*.24,.52)],sculpt.feather,resolution=13)
        else:
            sculpt.oval("FoldedWing",(-.22,side*.32,.58),(.56,.13,.20),sculpt.belly)
            sculpt.feathers("WingCoverts",(-.08,side*.39,.65),(-.64,side*.33,.54),.19,side,count=9)
    if "long_crest" in tags or "pointed_crest" in tags:
        sculpt.blade("CranialCrest",(x-.1,0,z+.1),[(x+.06,0,z+.10),(x-.03,0,z+.29),(x-(.82 if "long_crest" in tags else .38),0,z+.49),(x-.26,0,z+.12)])
    if "pouch" in tags:
        sculpt.oval("GularPouch",(x+.23,0,z-.14),(.35,.13,.15),sculpt.horn)
    return (x,0,z+.16),(-.28,0,.83),(.12,.37,.59),(-.74,0,.55)


def pinniped(sculpt):
    tags = sculpt.tags
    otter = "paws" in tags
    z = .82 if otter else .72
    head_z = z+.15 if otter else z+.65
    sculpt.core(profile([(-1.88,z*.73,.008,.008),(-1.28,z*.85,.18,.18),(-.68,z,.34,.33),(.12,z,.39,.43),(.67,z+.10,.30,.34),(.96,head_z-.17,.22,.19),(1.20,head_z,.28,.25),(1.53,head_z-.07,.16,.13),(1.62,head_z-.08,.015,.021)]))
    sculpt.face((1.26,head_z),.37,.28,.25)
    for side in (-1,1):
        ear_x = 1.05
        sculpt.oval("Ear",(ear_x,side*.24,head_z+.14),(.072,.042,.11 if otter else .056),sculpt.belly)
        for i in range(8):
            origin = (1.47,side*.13,head_z-.052-i*.009)
            sculpt.horn_curve("Vibrissa",origin,(1.57+i*.006,side*(.34+i*.014),head_z-.091-i*.015),.005,sculpt.horn,bend=.03)
        for x in [.40,-1.18]:
            if otter:
                sculpt.limb("WebbedPaw",(x,side*.25,z),(x-.23,side*.43,z-.16),(x-.37,side*.51,z-.23),.12,talon=.017)
            else:
                sculpt.blade("Flipper",(x,side*.33,z-.07),[(x+.14,side*.26,z-.05),(x-.14,side*.59,z-.15),(x-.53,side*.79,z-.46),(x-.37,side*.49,z-.41),(x-.28,side*.31,z-.22)])
    return (1.19,0,head_z+.24),(-.28,0,z+.42),(.06,.38,z),(-1.58,0,z*.79)


def invertebrate(sculpt):
    tags = sculpt.tags
    if "urchin" in tags:
        sculpt.core(profile([(-.86,.67,.004,.004),(-.62,.67,.54,.37),(0,.67,.80,.56),(.62,.67,.54,.37),(.86,.67,.004,.004)]))
        for i in range(116):
            cosine = .96 - 1.63 * i / 116
            theta = 2.399963*i
            base = Vector((.76*cos(theta)*math.sqrt(1-cosine*cosine),.76*sin(theta)*math.sqrt(1-cosine*cosine),.67+.51*cosine))
            axis = Vector((base.x,base.y,base.z-.60)).normalized()
            sculpt.horn_curve("Spine",base,base+axis*.31,.021,sculpt.feather,bend=.01)
        return (.56,0,.87),(0,0,1.24),(0,.75,.65),(-.76,0,.65)
    if "conch" in tags:
        sculpt.core(profile([(-1.16,.48,.008,.009),(-.82,.49,.34,.36),(-.28,.61,.63,.59),(.26,.66,.65,.68),(.79,.44,.37,.35),(1.23,.37,.11,.10),(1.41,.38,.009,.011)]))
        for row in range(18):
            phase = row/17
            angle = phase*4.7*pi
            front = (.41-.87*phase,.53*cos(angle)*(1-.70*phase),.66+.53*sin(angle)*(1-.69*phase))
            sculpt.oval("ShellRidge",front,(.24*(1-.70*phase),.23*(1-.77*phase),.23*(1-.77*phase)),sculpt.horn)
        for side in (-1,1):
            sculpt.horn_curve("Feelers",(.96,side*.10,.40),(1.46,side*.29,.91),.026,sculpt.pupil,bend=.04)
        return (1.02,0,.49),(-.21,0,1.26),(0,.55,.61),(-.94,0,.48)
    sculpt.core(profile([(-1.28,.39,.009,.009),(-1.02,.43,.19,.11),(-.72,.53,.30,.20),(-.13,.62,.36,.27),(.51,.67,.32,.29),(.92,.70,.25,.21),(1.11,.65,.014,.014)]))
    for row in range(8):
        sculpt.oval("ShellSegment",(-.97+row*.237,0,.49+row*.027),(.163,.26+row*.011,.18+row*.010),sculpt.feather)
    for side in (-1,1):
        for row in range(5):
            x = -.67+row*.26
            sculpt.limb("WalkingLeg",(x,side*.23,.53),(x-.06,side*.44,.38),(x-.08,side*.51,.13),.027,fingers=1,talon=.02)
        sculpt.horn_curve("Antenna",(.90,side*.21,.71),(1.64,side*.45,.90),.027,sculpt.horn,bend=.05)
        sculpt.oval("StalkEye",(.78,side*.24,.94),(.115,.082,.083),sculpt.pupil)
        sculpt.oval("ForeClaw",(.84,side*.38,.46),(.40,.15,.16),sculpt.horn)
    return (.80,0,.96),(-.18,0,.91),(0,.34,.57),(-1.15,0,.44)


def gear_box(name, parent, location, size, surface):
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    obj = bpy.context.object
    obj.name = name
    obj.parent = parent
    obj.location = location
    obj.scale = size
    obj.data.materials.append(surface)
    return obj


def build_gear(parent, radio, size):
    radius = max(.075, size)
    band_skin = material("Harness webbing", rgb("3f766d"), roughness=.81)
    amber = material("Enamel casing", rgb("c78947"), metallic=.35, roughness=.31)
    metal = material("Fasteners", rgb("77868d"), metallic=.72, roughness=.35)
    lamp = material("Beacon lens", rgb("9ad9cb"), roughness=.16)
    vertices, faces = [], []
    for index in range(64):
        angle = index * 2*pi/64
        for x, thickness in [(-.09, 1.0), (.09, 1.0), (.09, .89), (-.09, .89)]:
            vertices.append((x*radius, radius*cos(angle)*thickness, radius*sin(angle)*thickness*.94-radius*.54))
    for index in range(64):
        next_index = (index+1)%64
        for corner in range(4):
            face = (index*4+corner, next_index*4+corner, next_index*4+(corner+1)%4, index*4+(corner+1)%4)
            faces.append(face[::-1])
    mesh_object("WearableHarness", vertices, faces, band_skin, parent)
    gear_box("WearableHousing", parent, (0,radius*.27,radius*.45), (radius*.58,radius*.39,radius*.19), amber)
    gear_box("WearableBuckles", parent, (0,radius*.91,-radius*.37), (radius*.27,radius*.13,radius*.28), metal)
    beacon = empty("WearableBeacon", (0,0,radius*.012), radio)
    gear_box("BeaconBody", beacon, (0,0,radius*.13), (radius*.42,radius*.30,radius*.24), amber)
    gear_box("BeaconLens", beacon, (radius*.235,0,radius*.13), (radius*.04,radius*.24,radius*.16), lamp)
    gear_box("BeaconAntenna", beacon, (-radius*.11,0,radius*.34), (radius*.055,radius*.055,radius*.29), metal)


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for container in (bpy.data.meshes, bpy.data.materials):
        for block in list(container):
            if block.users == 0:
                container.remove(block)


def counts(objects):
    faces = triangles = 0
    for obj in objects:
        faces += len(obj.data.polygons)
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
    return faces, triangles


def exported_triangles(path):
    with path.open("rb") as glb:
        magic, version, _ = struct.unpack("<III", glb.read(12))
        size, kind = struct.unpack("<II", glb.read(8))
        if magic != 0x46546C67 or version != 2 or kind != 0x4E4F534A:
            raise ValueError(f"Invalid GLB header in {path}")
        document = json.loads(glb.read(size))
    triangles = 0
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("Unexpected primitive mode")
            triangles += document["accessors"][primitive["indices"]]["count"] // 3
    return triangles


def export_species(species):
    reset_scene()
    sculpt = Sculpt(species)
    shapes = {"raptor": biped, "theropod": biped, "birdlike": biped,
              "ceratopsian": quadruped, "low_quadruped": quadruped, "sauropod": quadruped, "hadrosaur": quadruped,
              "cetacean": swimmer, "marine_reptile": swimmer, "fish": swimmer,
              "bird": flyers, "pterosaur": flyers, "pinniped": pinniped, "shell": invertebrate}
    front, dorsal, lateral, rear = CUSTOM_ANATOMY.get(species.id, shapes[species.shape])(sculpt)
    anatomy = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    source_faces, anatomy_triangles = counts(anatomy)
    if source_faces < MIN_FACES:
        raise ValueError(f"{species.id} has only {source_faces} source faces")
    head = empty("SocketHead", front, sculpt.root)
    back = empty("SocketBack", dorsal, sculpt.root)
    empty("SocketRight", lateral, sculpt.root)
    empty("SocketLeft", (lateral[0], -lateral[1], lateral[2]), sculpt.root)
    empty("SocketTail", rear, sculpt.root)
    build_gear(back, head, lateral[1])
    bpy.context.view_layer.update()
    lowest = min((obj.matrix_world @ Vector(corner)).z for obj in anatomy for corner in obj.bound_box)
    leftmost = min((obj.matrix_world @ Vector(corner)).x for obj in anatomy for corner in obj.bound_box)
    rightmost = max((obj.matrix_world @ Vector(corner)).x for obj in anatomy for corner in obj.bound_box)
    scale = species.length / (rightmost - leftmost)
    sculpt.root.scale = (scale,)*3
    sculpt.root.location = (-(leftmost+rightmost)*.5*scale, 0, -lowest*scale)
    total_faces, total_triangles = counts(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    filepath = OUTPUT / (species.id + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(filepath), export_format="GLB", export_vertex_color="ACTIVE", export_materials="EXPORT", export_yup=True)
    from_glb = exported_triangles(filepath)
    if from_glb != total_triangles:
        raise ValueError(f"{species.id}: exported {from_glb}, expected {total_triangles}")
    return {
        "id": species.id, "name": species.name, "scientific": species.scientific, "group": species.group,
        "path": f"res://Assets/Companions/{species.id}.glb", "source_faces": source_faces,
        "anatomy_triangles": anatomy_triangles, "total_source_faces": total_faces,
        "rendered_triangles": from_glb, "length_m": species.length, "size_bytes": filepath.stat().st_size,
        "attachments": {side.lower(): "Socket"+side for side in ("Head", "Back", "Left", "Right", "Tail")},
        "wearables": ["WearableHarness", "WearableHousing", "WearableBuckles", "WearableBeacon"],
        "anatomy_revision": 2 if species.id in CUSTOM_ANATOMY else 1,
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*")
    parser.add_argument("--resume", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    OUTPUT.mkdir(parents=True, exist_ok=True)
    manifest = OUTPUT / "manifest.json"
    existing = {}
    if (args.only or args.resume) and manifest.exists():
        existing = {row["id"]: row for row in json.loads(manifest.read_text(encoding="utf-8"))["species"]}
    valid_ids = {model.id for model in SPECIES}
    if args.only and any(key not in valid_ids for key in args.only):
        parser.error("Unknown companion ID")
    for species in SPECIES:
        if args.only and species.id not in args.only:
            continue
        if args.resume and species.id in existing and (OUTPUT / (species.id + ".glb")).is_file():
            continue
        row = export_species(species)
        existing[species.id] = row
        payload = {"version": 1, "species": [existing[item.id] for item in SPECIES if item.id in existing]}
        temp = manifest.with_suffix(".json.tmp")
        temp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        temp.replace(manifest)
        print(f"COMPANION {row['id']}: {row['source_faces']} source faces, {row['rendered_triangles']} GLB triangles, {row['size_bytes']} bytes", flush=True)


if __name__ == "__main__":
    main()

