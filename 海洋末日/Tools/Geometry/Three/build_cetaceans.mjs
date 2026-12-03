import { mkdir, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { BoxGeometry, BufferGeometry, CatmullRomCurve3, Color, Float32BufferAttribute, SphereGeometry, Vector3 } from "three";

const options = process.argv.slice(2);
const inspection = options.includes("--inspection");
const detail = inspection ? 2.65 : 1;
const output = options.find((option) => !option.startsWith("--"))
  || resolve(dirname(fileURLToPath(import.meta.url)), inspection ? "../intermediate/inspection" : "../intermediate");
const V = (x, y, z) => new Vector3(x, y, z);
const clamp = (x) => Math.max(0, Math.min(1, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const compact = (array) => array.map((value) => Number(value.toFixed(6)));
const swatches = {
  skin: "#657e87", shadow: "#263b45", ivory: "#c5d5cc", eye: "#182226", rim: "#465e64",
  harness: "#4b766d", case: "#ad7946", hardware: "#899b98", receiver: "#91c7b8",
};
const materials = Object.fromEntries(Object.entries(swatches).map(([key, hex]) => [key, new Color(hex).toArray()]));

const dolphin = {
  id: "bottlenose_dolphin", name: "宽吻海豚", scientific: "Tursiops truncatus", length: 3.0, period: 2.3,
  body: [
    [-1.35, -0.026, 0.032, 0.050], [-1.15, -0.004, 0.055, 0.084], [-0.93, 0.02, 0.090, 0.132],
    [-0.65, 0.044, 0.157, 0.207], [-0.35, 0.046, 0.200, 0.267], [-0.035, 0.032, 0.217, 0.274],
    [0.25, 0.025, 0.215, 0.259], [0.48, 0.024, 0.196, 0.224], [0.67, 0.038, 0.171, 0.187],
    [0.82, 0.063, 0.146, 0.165], [0.900, 0.068, 0.112, 0.116], [0.954, 0.019, 0.089, 0.069],
    [1.07, 0.012, 0.072, 0.042], [1.23, -0.003, 0.054, 0.026], [1.31, -0.005, 0.018, 0.013],
  ],
  dorsal: [[-0.09, 0.225, 0, 0.047, 0.22], [-0.16, 0.37, 0, 0.036, 0.155], [-0.245, 0.49, 0, 0.021, 0.088], [-0.352, 0.548, 0, 0.009, 0.037], [-0.41, 0.564, 0, 0.001, 0.003]],
  fin: [[0.45, -0.08, 0.151, 0.035, 0.122], [0.36, -0.145, 0.263, 0.028, 0.105], [0.20, -0.213, 0.358, 0.020, 0.077], [0.035, -0.247, 0.40, 0.011, 0.044], [-0.092, -0.25, 0.405, 0.003, 0.009]],
  fluke: [[-1.30, -0.024, 0, 0.030, 0.098], [-1.32, -0.034, 0.116, 0.021, 0.121], [-1.397, -0.040, 0.24, 0.012, 0.093], [-1.46, -0.036, 0.337, 0.006, 0.048], [-1.501, -0.022, 0.366, 0.002, 0.006]],
  eye: [0.811, 0.002, 0.151], jaw: [[0.74, -0.059, 0.153], [0.865, -0.063, 0.114], [0.988, -0.029, 0.084], [1.134, -0.020, 0.066], [1.28, -0.013, 0.023]],
  nose: [0.772, 0.202, 0], fit: [0.40, 0.024, 0.227, 0.254], rear: [-0.28, -0.80, -1.205], head: 0.60,
};

const whale = {
  id: "humpback_whale", name: "座头鲸", scientific: "Megaptera novaeangliae", length: 14.3, period: 4.5,
  body: [
    [-1.34, -0.033, 0.042, 0.054], [-1.16, -0.014, 0.067, 0.095], [-0.95, 0.001, 0.107, 0.131],
    [-0.71, 0.025, 0.154, 0.174], [-0.45, 0.030, 0.207, 0.234], [-0.18, 0.033, 0.270, 0.282],
    [0.105, 0.026, 0.297, 0.320], [0.39, 0.020, 0.291, 0.323], [0.66, 0.020, 0.271, 0.303],
    [0.87, 0.022, 0.229, 0.251], [1.045, 0.042, 0.190, 0.199], [1.188, 0.041, 0.128, 0.138],
    [1.277, 0.039, 0.078, 0.079], [1.332, 0.046, 0.018, 0.025],
  ],
  dorsal: [[-0.50, 0.190, 0, 0.072, 0.231], [-0.56, 0.257, 0, 0.041, 0.136], [-0.627, 0.302, 0, 0.021, 0.072], [-0.690, 0.320, 0, 0.010, 0.035], [-0.74, 0.336, 0, 0.001, 0.003]],
  fin: [[0.61, -0.13, 0.209, 0.050, 0.158], [0.54, -0.21, 0.357, 0.045, 0.163], [0.39, -0.318, 0.535, 0.035, 0.155], [0.21, -0.415, 0.715, 0.024, 0.133], [0.004, -0.523, 0.874, 0.014, 0.080], [-0.175, -0.56, 0.960, 0.004, 0.009]],
  fluke: [[-1.255, -0.025, 0, 0.041, 0.120], [-1.30, -0.035, 0.135, 0.036, 0.167], [-1.38, -0.041, 0.300, 0.024, 0.178], [-1.459, -0.048, 0.448, 0.013, 0.134], [-1.505, -0.040, 0.542, 0.006, 0.091], [-1.573, -0.019, 0.578, 0.003, 0.009]],
  eye: [0.847, -0.052, 0.229], jaw: [[0.71, -0.076, 0.258], [0.85, -0.083, 0.237], [1.00, -0.074, 0.201], [1.14, -0.046, 0.152], [1.252, -0.025, 0.102], [1.324, 0.010, 0.021]],
  nose: [0.926, 0.259, 0], fit: [0.26, 0.026, 0.298, 0.318], rear: [-0.37, -0.86, -1.255], head: 0.58,
};

function author(spec) {
  const isWhale = spec === whale;
  const parts = [];
  const joints = [];
  const jointIndices = new Map();
  const sideSign = [-1, 1];

  function bone(name, parent, head, tail) {
    jointIndices.set(name, joints.length);
    joints.push({ name, parent, head, tail });
  }

  bone("Root", null, [0, 0, 0], [0, 0.25, 0]);
  bone("Spine", "Root", [-0.24, 0.02, 0], [0.34, 0.02, 0]);
  bone("Neck", "Spine", [0.34, 0.02, 0], [spec.head, 0.04, 0]);
  bone("Head", "Neck", [spec.head, 0.04, 0], [1.23, 0.03, 0]);
  bone("TailBase", "Spine", [spec.rear[0], 0.03, 0], [spec.rear[1], 0.01, 0]);
  bone("TailMid", "TailBase", [spec.rear[1], 0.01, 0], [spec.rear[2], -0.024, 0]);
  bone("Flukes", "TailMid", [spec.rear[2], -0.024, 0], [-1.52, -0.034, 0]);
  for (const sign of sideSign) {
    const side = sign < 0 ? "Left" : "Right";
    const start = spec.fin[0].slice(0, 3);
    const end = spec.fin.at(-1).slice(0, 3);
    start[2] *= sign;
    end[2] *= sign;
    bone("Flipper" + side, "Spine", start, end);
  }

  function finish(name, geometry, material, boneName, pigment, weight = () => [boneName, boneName, 0], attachment = false) {
    const position = geometry.getAttribute("position");
    const part = { name, bone: boneName, material, positions: [], indices: Array.from(geometry.index.array), colors: [], skin_indices: [], skin_weights: [] };
    if (attachment) part.attachment = true;
    for (let index = 0; index < position.count; index += 1) {
      const point = V(position.getX(index), position.getY(index), position.getZ(index));
      const [first, second, fraction] = weight(point);
      part.positions.push(...point.toArray());
      part.colors.push(...(pigment ? pigment(point) : materials[material]));
      part.skin_indices.push(jointIndices.get(first), jointIndices.get(second));
      part.skin_weights.push(1 - fraction, fraction);
    }
    parts.push(part);
  }

  function crossSections(name, path, up, rings, sides, material, boneName, pigment, weight, ridge) {
    const spine = new CatmullRomCurve3(path.map(([x, y, z]) => V(x, y, z)), false, "catmullrom", 0.43);
    const radii = new CatmullRomCurve3(path.map((point, index) => V(point[3], point[4], index)), false, "catmullrom", 0.42);
    const points = [];
    const indices = [];
    rings = Math.ceil(rings * detail);
    sides = Math.ceil(sides * detail);
    for (let ring = 0; ring < rings; ring += 1) {
      const t = ring / (rings - 1);
      const center = spine.getPoint(t);
      const tangent = spine.getTangent(t);
      const first = up.clone().cross(tangent).normalize();
      const second = tangent.clone().cross(first).normalize();
      const profile = radii.getPoint(t);
      for (let side = 0; side < sides; side += 1) {
        const angle = side / sides * Math.PI * 2;
        const point = center.clone().addScaledVector(first, Math.cos(angle) * Math.max(0.001, profile.x))
          .addScaledVector(second, Math.sin(angle) * Math.max(0.001, profile.y));
        if (ridge) ridge(point, angle, t);
        points.push(...point.toArray());
        if (ring === rings - 1) continue;
        const a = ring * sides + side;
        const b = ring * sides + (side + 1) % sides;
        indices.push(a, b, a + sides, b, b + sides, a + sides);
      }
    }
    for (const ring of [0, rings - 1]) {
      const center = points.length / 3;
      points.push(...spine.getPoint(ring / (rings - 1)).toArray());
      for (let side = 0; side < sides; side += 1) {
        const a = ring * sides + side;
        const b = ring * sides + (side + 1) % sides;
        indices.push(...(ring === 0 ? [center, b, a] : [center, a, b]));
      }
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(points, 3));
    geometry.setIndex(indices);
    geometry.computeVertexNormals();
    finish(name, geometry, material, boneName, pigment, weight);
  }

  function sphere(name, center, scale, material, boneName, pigment, segments = 14, rows = 9) {
    const geometry = new SphereGeometry(1, Math.ceil(segments * detail), Math.ceil(rows * detail));
    geometry.scale(...scale);
    geometry.translate(...center);
    finish(name, geometry, material, boneName, pigment);
  }

  function bodyColor(point) {
    const cloud = 0.50 + 0.5 * Math.sin(point.x * 8.2 + point.z * 24) * Math.sin(point.y * 14 - point.x * 13.4);
    const flank = smooth(-0.095 + 0.019 * Math.sin(point.x * 7), 0.12, point.y);
    const belly = isWhale ? "#afb9af" : "#b8bec0";
    const upper = isWhale ? "#435560" : "#658493";
    const dorsal = isWhale ? "#263943" : "#3e6577";
    const pigment = new Color(belly).lerp(new Color(upper), flank)
      .lerp(new Color(dorsal), smooth(0.05, 0.28, point.y) * 0.86).multiplyScalar(0.91 + cloud * 0.10);
    if (!isWhale) {
      const sideStripe = Math.exp(-((point.y + 0.072 + 0.018 * Math.sin(point.x * 5)) ** 2) / 0.0025);
      const fade = smooth(-1.08, -0.41, point.x) * (1 - smooth(0.72, 0.98, point.x));
      pigment.lerp(new Color("#8ca2a5"), sideStripe * fade * 0.49);
    }
    return pigment.toArray();
  }

  function bodyWeight(point) {
    const x = point.x;
    const [rear, mid, tail] = spec.rear;
    if (x < mid) return ["TailMid", "Flukes", 1 - smooth(tail, mid, x)];
    if (x < rear) return ["TailBase", "TailMid", 1 - smooth(mid, rear, x)];
    if (x < 0.05) return ["Spine", "TailBase", 1 - smooth(rear, 0.05, x)];
    if (x > spec.head) return ["Neck", "Head", smooth(spec.head, 0.82, x)];
    if (x > 0.29) return ["Spine", "Neck", smooth(0.29, spec.head, x)];
    return ["Spine", "Spine", 0];
  }

  const bodyPath = spec.body.map(([x, y, width, height]) => [x, y, 0, width, height]);
  crossSections("Body", bodyPath, V(0, 1, 0), 82, isWhale ? 56 : 49, "skin", "Spine", bodyColor, bodyWeight,
    isWhale ? (point, angle) => {
      if (point.y >= -0.04) return;
      const envelope = smooth(-0.24, 0.42, point.x) * (1 - smooth(0.88, 1.29, point.x));
      const folds = Math.max(0, Math.cos(angle * (inspection ? 23 : 16) + point.x * 1.3)) ** 3;
      const throat = smooth(0.08, 0.66, -Math.sin(angle));
      const depth = folds * 0.015 * envelope * throat * (1 - smooth(-0.09, -0.04, point.y));
      point.z += depth * Math.cos(angle);
      point.y -= depth * Math.sin(angle);
    } : undefined);
  crossSections("DorsalFin", spec.dorsal, V(1, 0, 0), 27, 22, "skin", "Spine", bodyColor);
  for (const sign of sideSign) {
    const side = sign < 0 ? "Left" : "Right";
    const flipped = (points) => points.map(([x, y, z, width, height]) => [x, y, z * sign, width, height]);
    crossSections(side + "Flipper", flipped(spec.fin).map(([x, y, z, height, chord]) => [x, y, z, chord, height]), V(0, 1, 0), 31, 23, "skin", "Flipper" + side,
      (point) => {
        const onWhite = isWhale ? smooth(0.25, 0.57, Math.abs(point.z) + 0.11 * Math.sin(point.x * 15 + point.y * 25)) : 0.0;
        return new Color(isWhale ? "#405561" : "#527081").lerp(new Color("#cad0c5"), onWhite * 0.94).toArray();
      },
      (point) => ["Spine", "Flipper" + side, smooth(Math.abs(spec.fin[0][2]), Math.abs(spec.fin[1][2]), Math.abs(point.z))],
      isWhale ? (point, angle, t) => {
        const leadingEdge = Math.max(0, Math.cos(angle) * sign) ** 7;
        point.x += leadingEdge * smooth(0.10, 0.20, t) * (1 - smooth(0.86, 1, t))
          * (0.014 + (inspection ? 0.018 : 0.012) * Math.cos(t * 45));
      } : undefined);
    crossSections(side + "TailFluke", flipped(spec.fluke).map(([x, y, z, height, chord]) => [x, y, z, chord, height]), V(0, 1, 0), 27, 22, "skin", "Flukes",
      (point) => {
        const patch = isWhale ? (1 - smooth(-0.07, -0.035, point.y)) * smooth(0.055, 0.21, Math.abs(point.z)) * (1 - smooth(0.40, 0.56, Math.abs(point.z))) : 0;
        return new Color(isWhale ? "#3b505a" : "#4c6c7a").lerp(new Color("#b8c2b9"), patch).toArray();
      });
    const [x, y, z] = spec.eye;
    const radius = isWhale ? 0.022 : 0.031;
    sphere(side + "EyeRim", [x, y, sign * z], [radius * 1.26, radius * 0.83, radius * 0.59], "rim", "Head", undefined, 15, 8);
    sphere(side + "Eye", [x + 0.004, y + 0.001, sign * (z + radius * 0.32)], [radius * 0.78, radius * 0.62, radius * 0.36], "eye", "Head", undefined, 14, 8);
    crossSections(side + "UpperEyelid", [[x - radius, y + radius * 0.22, sign * z, 0.002, 0.002],
      [x, y + radius * 0.73, sign * (z + radius * 0.35), radius * 0.20, radius * 0.13],
      [x + radius, y + radius * 0.22, sign * (z + radius * 0.20), 0.002, 0.002]], V(0, 1, 0), 13, 8, "skin", "Head", bodyColor);
    const jaw = spec.jaw.map(([a, b, c], n) => [a, b, c * sign, 0.0022 + n * 0.00010, 0.0026 + n * 0.00009]);
    crossSections(side + "MouthLine", jaw, V(0, 1, 0), 25, 9, "shadow", "Head", undefined, bodyWeight);
  }
  const [nx, ny] = spec.nose;
  for (const z of isWhale ? [-0.025, 0.025] : [0]) {
    sphere("Blowhole" + (z < 0 ? "Left" : (z > 0 ? "Right" : "")), [nx, ny, z], [isWhale ? 0.050 : 0.042, 0.007, isWhale ? 0.020 : 0.033],
      "shadow", "Head", undefined, 11, 7);
  }
  if (isWhale) {
    const tubercles = [[0.93, 0.243, 0.063], [1.034, 0.237, 0.084], [1.124, 0.206, 0.088], [1.208, 0.165, 0.073], [1.271, 0.114, 0.051]];
    for (const sign of sideSign) {
      for (let index = 0; index < tubercles.length; index += 1) {
        const [x, y, z] = tubercles[index];
        const radius = 0.035 - index * 0.003;
        sphere("RostrumTubercles" + (sign < 0 ? "Left" : "Right") + index,
          [x, y, z * sign], [radius, radius * 0.60, radius * 0.84], "skin", "Head", bodyColor, 9, 7);
      }
    }
  }

  const [harnessX, harnessY, harnessWidth, harnessHeight] = spec.fit;
  const sockets = {
    head: [spec.head + 0.14, spec.nose[1] * 0.67, 0.13], back: [harnessX, harnessY + harnessHeight, 0],
    left: [harnessX, harnessY + 0.07, -harnessWidth], right: [harnessX, harnessY + 0.07, harnessWidth],
    tail: [spec.rear[1] - 0.04, 0.075, 0],
  };
  const equipment = [];
  function device(name, geometry, material, socket, boneName = "Spine") {
    finish(name, geometry, material, boneName, undefined, undefined, true);
    equipment.push({ object: name, socket });
  }
  const beltVertices = [];
  const beltIndices = [];
  const bandWidth = isWhale ? 0.059 : 0.055;
  for (let ring = 0; ring < 44; ring += 1) {
    const phi = ring / 44 * Math.PI * 2;
    for (const [x, thick] of [[-bandWidth, 0], [bandWidth, 0], [bandWidth, 0.009], [-bandWidth, 0.009]]) {
      beltVertices.push(harnessX + x, harnessY + (harnessHeight + thick) * Math.sin(phi), (harnessWidth + thick) * Math.cos(phi));
    }
    const next = (ring + 1) % 44;
    for (let edge = 0; edge < 4; edge += 1) {
      const a = ring * 4 + edge;
      const b = ring * 4 + (edge + 1) % 4;
      const c = next * 4 + edge;
      const d = next * 4 + (edge + 1) % 4;
      beltIndices.push(a, b, c, b, d, c);
    }
  }
  const band = new BufferGeometry();
  band.setAttribute("position", new Float32BufferAttribute(beltVertices, 3));
  band.setIndex(beltIndices);
  device("WearableHarness", band, "harness", "back");

  function boxDevice(name, socket, material, at, dimensions, boneName) {
    const box = new BoxGeometry(...dimensions);
    box.translate(...at);
    device(name, box, material, socket, boneName);
  }
  boxDevice("WearableHousing", "back", "case", [harnessX, harnessY + harnessHeight + 0.018, 0], isWhale ? [0.19, 0.055, 0.13] : [0.17, 0.061, 0.115]);
  boxDevice("WearableBuckles", "right", "hardware", [harnessX, harnessY + 0.062, harnessWidth * 0.96], [0.083, 0.040, 0.031]);
  const beaconPosition = [harnessX - 0.029, harnessY + harnessHeight + 0.068, -0.049];
  boxDevice("WearableBeacon", "back", "receiver", beaconPosition, [0.064, 0.045, 0.067]);

  const bodyParts = parts.filter((part) => !part.attachment);
  const bounds = bodyParts.reduce(([min, max], part) => {
    for (let i = 0; i < part.positions.length; i += 3) {
      min = Math.min(min, part.positions[i]);
      max = Math.max(max, part.positions[i]);
    }
    return [min, max];
  }, [Infinity, -Infinity]);
  const factor = spec.length / (bounds[1] - bounds[0]);
  const center = (bounds[0] + bounds[1]) * 0.5;
  const meters = ([x, y, z]) => compact([(x - center) * factor, y * factor, z * factor]);
  for (const part of parts) {
    for (let i = 0; i < part.positions.length; i += 3) {
      const position = meters(part.positions.slice(i, i + 3));
      for (let axis = 0; axis < 3; axis += 1) part.positions[i + axis] = position[axis];
    }
    part.colors = compact(part.colors);
    part.skin_weights = compact(part.skin_weights);
  }
  for (const joint of joints) {
    joint.head = meters(joint.head);
    joint.tail = meters(joint.tail);
  }
  for (const key of Object.keys(sockets)) sockets[key] = meters(sockets[key]);
  return {
    species: spec.id, common_name: spec.name, scientific: spec.scientific, length_m: spec.length,
    coordinate_system: "+X forward; +Y up; +Z anatomical right; right-handed",
    material_color_space: "linear-srgb", generator: "Three.js", locomotion: "cetacean", stroke_period: spec.period,
    materials, joints, sockets, equipment, parts,
  };
}

await mkdir(output, { recursive: true });
for (const spec of [dolphin, whale]) {
  const data = author(spec);
  const triangles = data.parts.reduce((sum, part) => sum + part.indices.length / 3, 0);
  const anatomyTriangles = data.parts.filter((part) => !part.attachment)
    .reduce((sum, part) => sum + part.indices.length / 3, 0);
  if (inspection && anatomyTriangles < 100000) throw new Error(spec.id + " is below the inspection triangle target");
  if (!inspection && triangles > 24000) throw new Error(spec.id + " exceeds triangle budget");
  await writeFile(join(output, spec.id + ".json"), JSON.stringify(data));
  console.log(`${spec.id}: ${triangles} triangles, ${data.joints.length} joints`);
}
