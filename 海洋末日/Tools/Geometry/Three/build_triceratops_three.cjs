const fs = require("node:fs");
const path = require("node:path");

const THREE = require("three");
const { BufferGeometry, Float32BufferAttribute, Color, Vector3, CatmullRomCurve3, SphereGeometry, Box3 } = THREE;
const options = process.argv.slice(2);
const inspection = options.includes("--inspection");
const detail = inspection ? 1 : 0.36;
const output = options.find((option) => !option.startsWith("--")) || path.join(__dirname, "..", "intermediate",
  ...(inspection ? ["inspection", "triceratops.json"] : ["triceratops_three.json"]));
const V = (x, y, z) => new Vector3(x, y, z);
const axes = { coordinate_system: "+X forward; +Y up; +Z anatomical right; right-handed", length_m: 8.6 };
const materials = {
  hide: "#74774b",
  throat: "#ad9a72",
  frill: "#a56c4b",
  keratin: "#cfae7f",
  beak: "#5a4635",
  nail: "#615044",
  shadow: "#342b21",
  eye: "#d5ac54",
  pupil: "#211b15",
};
const parts = [];
const joints = [];
const sockets = {};
const equipment = [];
const jointIndex = new Map();

function joint(name, parent, head, tail) {
  jointIndex.set(name, joints.length);
  joints.push({ name, parent, head, tail });
}

function noise(x, y, z) {
  const value = Math.sin(x * 29.26 + y * 47.31 - z * 36.78) * 19783.178;
  return value - Math.floor(value);
}

function record(name, material, bone, geometry, pigment, weighting) {
  const position = geometry.getAttribute("position");
  const colors = [];
  const indices = Array.from(geometry.getIndex().array);
  const skin_indices = [];
  const skin_weights = [];
  const tint = new Color(materials[material]);
  for (let index = 0; index < position.count; index += 1) {
    const point = V(position.getX(index), position.getY(index), position.getZ(index));
    const color = pigment ? pigment(point, tint.clone()) : tint.clone();
    color.multiplyScalar(0.95 + 0.10 * noise(point.x, point.y, point.z));
    colors.push(color.r, color.g, color.b);
    const weights = weighting ? weighting(point) : [bone, bone, 0];
    skin_indices.push(jointIndex.get(weights[0]), jointIndex.get(weights[1]));
    skin_weights.push(1 - weights[2], weights[2]);
  }
  geometry.setAttribute("color", new Float32BufferAttribute(colors, 3));
  geometry.computeVertexNormals();
  parts.push({ name, bone, material, positions: Array.from(position.array), indices, colors, skin_indices, skin_weights });
}

function hide(point, tint) {
  const scale = 0.92 + 0.075 * Math.sin(point.x * 6.8 + point.z * 9.4) * Math.sin(point.y * 7.3 - point.x * 3.9);
  const under = 1 - THREE.MathUtils.smoothstep(point.y, 0.53, 1.35);
  return tint.lerp(new Color(materials.throat), under * 0.37).multiplyScalar(scale);
}

function hornPigment(point, tint, progress) {
  const grooves = 0.94 + 0.055 * Math.sin(progress * 75 + point.z * 27);
  return tint.lerp(new Color("#886950"), (1 - progress) * 0.40).multiplyScalar(grooves);
}

function ellipsoid(name, material, bone, center, radii, pigment) {
  const geo = new SphereGeometry(1, Math.ceil(38 * detail), Math.ceil(25 * detail));
  geo.scale(...radii);
  geo.translate(...center);
  record(name, material, bone, geo, pigment);
}

// A smooth centerline carries elliptical cross sections without the bulges of separate spheres.
function loft(name, material, bone, profiles, rings, sides, hint, pigment, weighting, grain = 0) {
  rings = Math.max(5, Math.ceil(rings * detail));
  sides = Math.max(6, Math.ceil(sides * detail));
  const spine = new CatmullRomCurve3(profiles.map((row) => V(...row.slice(0, 3))));
  const widths = new CatmullRomCurve3(profiles.map((row, i) => V(row[3], row[4], i)));
  const positions = [];
  const indices = [];
  for (let ring = 0; ring < rings; ring += 1) {
    const t = ring / (rings - 1);
    const center = spine.getPoint(t);
    const along = spine.getTangent(t);
    const across = hint.clone().cross(along).normalize();
    const upright = along.clone().cross(across).normalize();
    const radii = widths.getPoint(t);
    for (let side = 0; side < sides; side += 1) {
      const angle = (side / sides) * Math.PI * 2;
      const roughness = 1 + grain * (0.58 * Math.sin(angle * 9 + t * 33) * Math.sin(t * 125) + 0.42 * Math.sin(angle * 17 - t * 106));
      const point = center.clone()
        .addScaledVector(across, Math.cos(angle) * Math.max(0.003, radii.x) * roughness)
        .addScaledVector(upright, Math.sin(angle) * Math.max(0.003, radii.y) * roughness);
      positions.push(...point.toArray());
      if (ring < rings - 1) {
        const start = ring * sides + side;
        const next = ring * sides + (side + 1) % sides;
        indices.push(start, next, start + sides, next, next + sides, start + sides);
      }
    }
  }
  for (const ring of [0, rings - 1]) {
    const centerIndex = positions.length / 3;
    positions.push(...spine.getPoint(ring / (rings - 1)).toArray());
    for (let side = 0; side < sides; side += 1) {
      const first = ring * sides + side;
      const next = ring * sides + (side + 1) % sides;
      indices.push(...(ring === 0 ? [centerIndex, next, first] : [centerIndex, first, next]));
    }
  }
  const geometry = new BufferGeometry();
  geometry.setAttribute("position", new Float32BufferAttribute(positions, 3));
  geometry.setIndex(indices);
  record(name, material, bone, geometry, pigment, weighting);
}

function blend(first, second, amount) {
  return [first, second, THREE.MathUtils.clamp(amount, 0, 1)];
}

function makeRig() {
  joint("Root", null, [-0.25, 0.96, 0], [0.05, 1.20, 0]);
  joint("Spine", "Root", [-0.48, 1.18, 0], [0.67, 1.18, 0]);
  joint("Neck", "Spine", [0.67, 1.18, 0], [1.30, 1.19, 0]);
  joint("Head", "Neck", [1.30, 1.19, 0], [2.16, 0.93, 0]);
  joint("Jaw", "Head", [1.66, 1.00, 0], [2.33, 0.72, 0]);
  joint("TailBase", "Root", [-0.57, 1.19, 0], [-1.30, 0.97, 0]);
  joint("TailMid", "TailBase", [-1.30, 0.97, 0], [-1.92, 0.76, 0.04]);
  joint("TailTip", "TailMid", [-1.92, 0.76, 0.04], [-2.53, 0.66, 0.14]);
  sockets.head = [1.42, 1.81, 0];
  sockets.back = [-0.13, 1.81, 0];
  sockets.right = [0.16, 1.27, 0.63];
  sockets.left = [0.16, 1.27, -0.63];
  sockets.tail = [-2.09, 0.76, 0.07];
}

function body() {
  const profiles = [
    [-2.57, 0.665, 0.14, 0.014, 0.012],
    [-2.35, 0.69, 0.10, 0.079, 0.068],
    [-2.05, 0.74, 0.06, 0.129, 0.109],
    [-1.77, 0.79, 0.04, 0.191, 0.174],
    [-1.42, 0.90, 0.015, 0.277, 0.231],
    [-1.12, 1.00, 0, 0.388, 0.331],
    [-0.85, 1.10, 0, 0.560, 0.482],
    [-0.48, 1.16, 0, 0.66, 0.58],
    [-0.02, 1.155, 0, 0.706, 0.636],
    [0.39, 1.15, 0, 0.678, 0.603],
    [0.70, 1.15, 0, 0.583, 0.518],
    [0.92, 1.155, 0, 0.448, 0.435],
    [1.20, 1.14, 0, 0.356, 0.345],
    [1.41, 1.10, 0, 0.321, 0.320],
    [1.52, 1.08, 0, 0.20, 0.24],
  ];
  function weight(point) {
    if (point.x < -1.86) return blend("TailTip", "TailMid", THREE.MathUtils.smoothstep(point.x, -2.23, -1.86));
    if (point.x < -1.21) return blend("TailMid", "TailBase", THREE.MathUtils.smoothstep(point.x, -1.86, -1.21));
    if (point.x < -0.49) return blend("TailBase", "Spine", THREE.MathUtils.smoothstep(point.x, -1.21, -0.49));
    if (point.x > 0.61) return blend("Spine", "Neck", THREE.MathUtils.smoothstep(point.x, 0.61, 1.30));
    return blend("Spine", "Spine", 0);
  }
  loft("BarrelTorsoAndTaperedTail", "hide", "Spine", profiles, 135, 68, V(0, 1, 0), hide, weight, 0.006);
  for (const side of [-1, 1]) {
    const label = side === 1 ? "Right" : "Left";
    for (let index = 0; index < 5; index += 1) {
      const x = 0.56 + index * 0.095;
      const z = side * (0.45 - index * 0.034);
      loft(`${label}NeckFold${index}`, "hide", "Neck", [
        [x - 0.08, 0.88, z * 0.89, 0.014, 0.010],
        [x, 1.05, z + side * 0.03, 0.034, 0.022],
        [x + 0.10, 1.30, z, 0.012, 0.012],
      ], 15, 12, V(1, 0, 0), hide, (point) => blend("Spine", "Neck", THREE.MathUtils.smoothstep(point.x, 0.61, 1.15)));
    }
  }
}

function frill() {
  const positions = [];
  const indices = [];
  const segments = Math.ceil(76 * detail);
  const rings = Math.ceil(23 * detail);
  const center = V(1.39, 1.40, 0);
  function point(radial, angle, front) {
    const lateral = Math.cos(angle);
    const upper = Math.sin(angle);
    const scallop = 1 + 0.024 * Math.cos(angle * 12);
    const height = upper > 0 ? 0.70 : 0.59;
    const notch = 0.057 * Math.max(0, upper) ** 28 * radial ** 3;
    const y = center.y + height * upper * radial * scallop - notch;
    const z = lateral * (0.87 + 0.10 * upper) * radial * scallop;
    const x = center.x - 0.20 * (y - 1.40) - 0.20 * radial * radial + 0.14 * lateral * lateral * radial;
    const crest = 0.013 * Math.max(0, Math.cos(8 * angle + 3 * radial)) ** 5 * Math.sin(radial * Math.PI);
    return V(x + (front ? 0.058 : -0.038) * (1 - 0.64 * radial) + crest, y, z);
  }
  for (let face = 0; face < 2; face += 1) {
    const start = positions.length / 3;
    const centerIndex = start;
    positions.push(...point(0, 0, face === 0).toArray());
    for (let ring = 1; ring <= rings; ring += 1) {
      for (let i = 0; i < segments; i += 1) {
        positions.push(...point(ring / rings, (i / segments) * Math.PI * 2, face === 0).toArray());
        const current = start + 1 + (ring - 1) * segments + i;
        const next = start + 1 + (ring - 1) * segments + (i + 1) % segments;
        const triangle = ring === 1 ? [centerIndex, next, current] : [current - segments, next - segments, current, next - segments, next, current];
        if (face === 1) {
          for (let index = 0; index < triangle.length; index += 3) {
            [triangle[index + 1], triangle[index + 2]] = [triangle[index + 2], triangle[index + 1]];
          }
        }
        indices.push(...triangle);
      }
    }
  }
  const faceSize = 1 + rings * segments;
  for (let i = 0; i < segments; i += 1) {
    const current = 1 + (rings - 1) * segments + i;
    const next = 1 + (rings - 1) * segments + (i + 1) % segments;
    indices.push(current, next, current + faceSize, next, next + faceSize, current + faceSize);
  }
  const geo = new BufferGeometry();
  geo.setAttribute("position", new Float32BufferAttribute(positions, 3));
  geo.setIndex(indices);
  record("SolidScallopedFrill", "frill", "Head", geo, (p, tint) => {
    const r = Math.hypot(p.z / 0.87, (p.y - 1.40) / 0.70);
    const angle = Math.atan2((p.y - 1.4) * 1.12, p.z);
    const radialMottle = 0.88 + 0.075 * Math.sin(angle * 12 + r * 13) + 0.066 * Math.sin(angle * 21 - r * 7);
    tint.lerp(new Color("#6b754d"), (1 - THREE.MathUtils.smoothstep(r, 0.28, 0.83)) * 0.7);
    return tint.lerp(new Color("#c2976d"), THREE.MathUtils.smoothstep(r, 0.83, 1.03) * 0.53).multiplyScalar(radialMottle);
  });
  for (let i = 0; i < 17; i += 1) {
    const angle = Math.PI * (i / 16) * 1.38 - Math.PI * 0.19;
    const edge = point(0.986, angle, true);
    const tip = point(1.067, angle, true);
    tip.x += 0.03;
    loft(`FrillOssicle${i}`, "keratin", "Head", [
      [...edge.toArray(), 0.055, 0.031], [...edge.clone().lerp(tip, 0.6).toArray(), 0.038, 0.022],
      [...tip.toArray(), 0.009, 0.008],
    ], 13, 16, V(1, 0, 0), (p, tint) => tint.lerp(new Color("#966947"), 0.53));
  }
  for (const side of [-1, 1]) {
    const label = side === 1 ? "Right" : "Left";
    const angle = side === 1 ? 0.76 : Math.PI - 0.76;
    const profile = [0.23, 0.46, 0.70, 0.94].map((radius, i) => {
      const at = point(radius, angle + i * 0.028, true);
      at.x += 0.010 + Math.sin(radius * Math.PI) * 0.007;
      const width = i === 3 ? 0.004 : 0.016 - 0.002 * i;
      return [...at.toArray(), width, width * 0.67];
    });
    loft(label + "FrillVascularRelief", "frill", "Head", profile, 24, 16, V(1, 0, 0),
      (_point, tint) => tint.lerp(new Color("#a67757"), 0.46));
  }
}

function head() {
  loft("SlopingSkullAndCheeks", "hide", "Head", [
    [1.21, 1.115, 0, 0.235, 0.293], [1.44, 1.135, 0, 0.414, 0.418],
    [1.67, 1.080, 0, 0.402, 0.351], [1.86, 1.025, 0, 0.321, 0.289],
    [2.07, 0.947, 0, 0.230, 0.202], [2.27, 0.864, 0, 0.151, 0.128], [2.39, 0.81, 0, 0.071, 0.065],
  ], 79, 50, V(0, 1, 0), hide, null, 0.006);
  loft("LowerJaw", "throat", "Jaw", [
    [1.54, 0.98, 0, 0.181, 0.104], [1.76, 0.802, 0, 0.291, 0.143],
    [1.96, 0.760, 0, 0.208, 0.105], [2.17, 0.725, 0, 0.161, 0.075],
    [2.43, 0.722, 0, 0.028, 0.029],
  ], 54, 40, V(0, 1, 0), hide, null, 0.013);
  loft("HookedUpperBeak", "beak", "Head", [
    [2.13, 0.90, 0, 0.18, 0.117], [2.29, 0.87, 0, 0.151, 0.108],
    [2.42, 0.814, 0, 0.098, 0.081], [2.51, 0.744, 0, 0.021, 0.028],
  ], 34, 34, V(0, 1, 0), (p, tint) => tint.lerp(new Color("#a88964"), Math.max(p.x - 2.15, 0) * 1.55));
  loft("LowerBeakSheath", "beak", "Jaw", [
    [2.12, 0.751, 0, 0.13, 0.077], [2.28, 0.712, 0, 0.121, 0.065],
    [2.43, 0.733, 0, 0.018, 0.020],
  ], 25, 28, V(0, 1, 0));
  for (const side of [-1, 1]) {
    const label = side === 1 ? "Right" : "Left";
    ellipsoid(`${label}TemporalBrow`, "hide", "Head", [1.67, 1.267, side * 0.33], [0.167, 0.129, 0.148], hide);
    ellipsoid(`${label}Orbit`, "beak", "Head", [1.70, 1.153, side * 0.391], [0.105, 0.073, 0.042]);
    ellipsoid(`${label}Iris`, "eye", "Head", [1.726, 1.153, side * 0.427], [0.057, 0.047, 0.024]);
    ellipsoid(`${label}Pupil`, "pupil", "Head", [1.746, 1.154, side * 0.448], [0.024, 0.029, 0.008]);
    ellipsoid(`${label}Nostril`, "shadow", "Head", [2.114, 0.977, side * 0.224], [0.051, 0.021, 0.012]);
    loft(`${label}MouthLine`, "shadow", "Head", [
      [1.72, 0.865, side * 0.314, 0.013, 0.012],
      [1.91, 0.849, side * 0.254, 0.011, 0.012],
      [2.10, 0.794, side * 0.187, 0.010, 0.011],
      [2.29, 0.763, side * 0.109, 0.005, 0.005],
    ], 22, 12, V(0, 1, 0));
    loft(`${label}SupraorbitalHorn`, "keratin", "Head", [
      [1.69, 1.31, side * 0.307, 0.159, 0.161],
      [1.82, 1.50, side * 0.356, 0.140, 0.133],
      [2.04, 1.65, side * 0.405, 0.095, 0.087],
      [2.26, 1.71, side * 0.445, 0.054, 0.049],
      [2.47, 1.79, side * 0.470, 0.007, 0.008],
    ], 62, 35, V(0, 0, 1), (p, tint) => hornPigment(p, tint, Math.min(1, (p.x - 1.63) / 0.84)), null, 0.018);
  }
  loft("ShortNasalHorn", "keratin", "Head", [
    [2.06, 1.085, 0, 0.132, 0.133], [2.12, 1.225, 0, 0.113, 0.117],
    [2.17, 1.373, 0, 0.065, 0.062], [2.19, 1.472, 0, 0.008, 0.010],
  ], 36, 30, V(1, 0, 0), (p, tint) => hornPigment(p, tint, Math.min(1, (p.y - 1.04) / 0.44)), null, 0.015);
}

function leg(label, side, front) {
  const branch = front ? "Front" : "Hind";
  const upper = branch + label + "Upper";
  const lower = branch + label + "Lower";
  const foot = branch + label + "Foot";
  const offset = side * 0.048;
  const root = front ? [0.62 + offset, 1.28, side * 0.48] : [-0.62 + offset, 1.34, side * 0.47];
  const knee = front ? [0.52 + offset, 0.73, side * 0.621] : [-0.41 + offset, 0.77, side * 0.526];
  const ankle = front ? [0.70 + offset, 0.23, side * 0.593] : [-0.68 + offset, 0.31, side * 0.572];
  const toes = [ankle[0] + 0.19, 0.10, ankle[2]];
  joint(upper, "Spine", root, knee);
  joint(lower, upper, knee, ankle);
  joint(foot, lower, ankle, toes);
  const radii = front ? [0.245, 0.294] : [0.278, 0.328];
  const sections = [
    [root[0] - (front ? 0.08 : -0.07), root[1] + 0.19, root[2] * 0.44, 0.095, 0.110],
    [root[0] - 0.04, root[1] + 0.07, root[2] * 0.69, radii[0] * 0.78, radii[1] * 0.85],
    [root[0] - 0.05, root[1] - 0.19, root[2] * 0.93, radii[0], radii[1] * 0.95],
    [knee[0], knee[1] + 0.16, knee[2] * 0.95, radii[0] * 0.73, radii[1] * 0.71],
    [...knee, radii[0] * 0.62, radii[1] * 0.53],
    [ankle[0] + (front ? -0.07 : 0.10), 0.47, ankle[2], radii[0] * 0.51, radii[1] * 0.45],
    [...ankle, radii[0] * 0.52, radii[1] * 0.40],
    [ankle[0] + 0.026, 0.095, ankle[2], radii[0] * 0.65, radii[1] * 0.58],
    [ankle[0] + 0.032, 0.022, ankle[2], radii[0] * 0.50, radii[1] * 0.44],
  ];
  loft(`${branch}${label}LoadBearingLimb`, "hide", upper, sections, 63, 38, V(1, 0, 0), hide, (point) => {
    if (point.y >= knee[1]) return blend(upper, "Spine", THREE.MathUtils.smoothstep(point.y, knee[1] + 0.27, root[1] + 0.24) * 0.64);
    if (point.y > ankle[1] + 0.05) return blend(lower, upper, THREE.MathUtils.smoothstep(point.y, knee[1] - 0.22, knee[1]));
    return blend(foot, lower, THREE.MathUtils.smoothstep(point.y, 0.11, ankle[1] + 0.05));
  }, 0.005);
  const digits = front ? 5 : 4;
  for (let digit = 0; digit < digits; digit += 1) {
    const delta = digit - (digits - 1) / 2;
    const width = front ? 0.060 : 0.074;
    const sweep = delta * width;
    const reach = 0.245 - 0.045 * Math.abs(delta);
    ellipsoid(`${branch}${label}Toe${digit + 1}`, "hide", foot, [ankle[0] + reach * 0.66, 0.081, ankle[2] + sweep], [0.105, 0.074, width * 0.73], hide);
    if (!front || digit < 3) {
      ellipsoid(`${branch}${label}Ungual${digit + 1}`, "nail", foot, [ankle[0] + reach, 0.05, ankle[2] + sweep * 1.04], [0.060, 0.046, width * 0.53]);
    }
  }
}

function scaleToMeters() {
  const bounds = new Box3();
  for (const part of parts) {
    for (let i = 0; i < part.positions.length; i += 3) {
      bounds.expandByPoint(V(...part.positions.slice(i, i + 3)));
    }
  }
  const scale = axes.length_m / (bounds.max.x - bounds.min.x);
  const center = (bounds.max.x + bounds.min.x) * 0.5;
  const transform = (point) => [(point[0] - center) * scale, (point[1] - bounds.min.y) * scale, point[2] * scale];
  const compact = (values) => values.map((number) => Number(number.toFixed(6)));
  for (const part of parts) {
    for (let i = 0; i < part.positions.length; i += 3) {
      const point = compact(transform(part.positions.slice(i, i + 3)));
      part.positions[i] = point[0];
      part.positions[i + 1] = point[1];
      part.positions[i + 2] = point[2];
    }
    part.colors = compact(part.colors);
    part.skin_weights = compact(part.skin_weights);
  }
  for (const node of joints) {
    node.head = compact(transform(node.head));
    node.tail = compact(transform(node.tail));
  }
  for (const name of Object.keys(sockets)) sockets[name] = compact(transform(sockets[name]));
}

makeRig();
body();
frill();
head();
for (const side of [-1, 1]) {
  const label = side === 1 ? "Right" : "Left";
  leg(label, side, true);
  leg(label, side, false);
}
scaleToMeters();
for (const [name, size, color, socket, jointName, offset] of [
  ["WearableHarness", [0.51, 0.22, 0.78], "#744c31", "back", "Spine", [-0.12, 0.03, 0]],
  ["WearableHousing", [0.28, 0.17, 0.37], "#486666", "back", "Spine", [-0.23, 0.20, 0]],
  ["WearableBuckles", [0.20, 0.10, 0.15], "#ba8755", "left", "Spine", [0, 0.13, -0.05]],
  ["WearableBeacon", [0.15, 0.22, 0.11], "#bc7742", "back", "Spine", [-0.39, 0.39, 0]],
]) {
  materials[name] = color;
  const shape = new SphereGeometry(1, Math.ceil(32 * detail), Math.ceil(20 * detail));
  shape.scale(...size);
  shape.translate(...sockets[socket].map((axis, index) => axis + offset[index]));
  record(name, name, jointName, shape);
  parts.at(-1).attachment = true;
  equipment.push({ object: name, socket });
}
const materialColors = Object.fromEntries(Object.entries(materials).map(([name, hex]) => [name, new Color(hex).toArray()]));
fs.mkdirSync(path.dirname(output), { recursive: true });
fs.writeFileSync(output, JSON.stringify({
  ...axes, species: "triceratops", common_name: "三角龙", generator: `Three.js r${THREE.REVISION}`,
  joints, sockets, equipment, material_color_space: "linear-srgb", materials: materialColors, parts,
}));
const vertices = parts.reduce((sum, part) => sum + part.positions.length / 3, 0);
const triangles = parts.reduce((sum, part) => sum + part.indices.length / 3, 0);
console.log(`Exported ${parts.length} Three.js meshes, ${vertices} vertices, ${triangles} triangles, ${joints.length} joints to ${output}`);
