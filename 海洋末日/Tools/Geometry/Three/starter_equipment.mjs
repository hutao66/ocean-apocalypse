import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { CylinderGeometry, Group, Mesh, MeshStandardMaterial, Object3D, Scene, TorusGeometry, Vector3, Quaternion } from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((buffer) => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const output = resolve(dirname(fileURLToPath(import.meta.url)), '../../../Assets/Equipment/Three/starter');
const colors = {
  enamel: [0x477778, 0.28, 0.68], steel: [0x7e8c8e, 0.54, 0.49], iron: [0x39464a, 0.40, 0.69],
  pale: [0xb5c3b4, 0.18, 0.60], copper: [0xa98964, 0.58, 0.54], amber: [0xcb994d, 0.26, 0.60],
  terra: [0x985b42, 0.28, 0.63], wood: [0x9b805d, 0.02, 0.79], rubber: [0x242e2e, 0.06, 0.79],
  soil: [0x503729, 0.02, 0.94], rope: [0x9a8965, 0.03, 0.79],
};
const palette = Object.fromEntries(Object.entries(colors).map(([name, [color, metalness, roughness]]) =>
  [name, new MeshStandardMaterial({ name, color, metalness, roughness })]));
const up = new Vector3(0, 1, 0);
const front = new Vector3(0, 0, 1);
const right = new Vector3(1, 0, 0);
const vector = (p) => new Vector3(...p);
const TAU = Math.PI * 2;

class Workshop {
  constructor() {
    this.scene = new Scene();
    this.root = this.pivot(this.scene, 'Assembly');
    this.layers = new Map();
  }
  pivot(parent, name, at = [0, 0, 0]) {
    const group = new Group();
    group.name = name;
    group.position.set(...at);
    parent.add(group);
    return group;
  }
  port(name, at) {
    const marker = new Object3D();
    marker.name = name;
    marker.position.set(...at);
    this.root.add(marker);
  }
  piece(parent, material, geometry, position) {
    const part = geometry.index ? geometry.toNonIndexed() : geometry;
    part.translate(...position);
    part.deleteAttribute('uv');
    if (!this.layers.has(parent)) this.layers.set(parent, new Map());
    const list = this.layers.get(parent).get(material) ?? [];
    list.push(part);
    this.layers.get(parent).set(material, list);
  }
  box(parent, material, size, position, bevel = 0.009) {
    this.piece(parent, material, new RoundedBoxGeometry(...size, 2, bevel), position);
  }
  cylinder(parent, material, radius, height, position, axis = up, segments = 28, top = radius) {
    const geometry = new CylinderGeometry(top, radius, height, segments, 1);
    geometry.applyQuaternion(new Quaternion().setFromUnitVectors(up, axis));
    this.piece(parent, material, geometry, position);
  }
  pipe(parent, material, radius, a, b, segments = 16) {
    const from = vector(a);
    const to = vector(b);
    const direction = to.clone().sub(from);
    const length = direction.length();
    this.cylinder(parent, material, radius, length, from.lerp(to, 0.5).toArray(), direction.normalize(), segments);
  }
  ring(parent, material, major, minor, position, axis = up) {
    const shape = new TorusGeometry(major, minor, 10, 40);
    shape.applyQuaternion(new Quaternion().setFromUnitVectors(front, axis));
    this.piece(parent, material, shape, position);
  }
  bolt(parent, at, radius = 0.014, axis = up) {
    this.cylinder(parent, 'steel', radius, 0.014, at, axis, 6);
  }
  wheel(parent, radius, axis = up) {
    this.ring(parent, 'amber', radius, 0.011, [0, 0, 0], axis);
    this.cylinder(parent, 'copper', radius * 0.24, 0.026, [0, 0, 0], axis, 15);
    const across = axis.clone().cross(new Vector3(0, 0, 1)).normalize();
    const normal = across.clone().cross(axis).normalize();
    for (let n = 0; n < 5; n += 1) {
      const phase = n * TAU / 5;
      const point = across.clone().multiplyScalar(Math.cos(phase) * radius).addScaledVector(normal, Math.sin(phase) * radius);
      this.pipe(parent, 'steel', 0.008, [0, 0, 0], point.toArray(), 10);
    }
  }
  flange(parent, point, axis = up, radius = 0.065) {
    this.cylinder(parent, 'iron', radius, 0.030, point, axis);
    this.ring(parent, 'copper', radius * 0.86, 0.006, point, axis);
  }
  skid(width, depth, height = 0.085) {
    const root = this.root;
    this.box(root, 'iron', [width, height, depth], [0, height * 0.5, 0], 0.016);
    for (const sign of [-1, 1]) {
      this.box(root, 'steel', [width * 0.94, 0.027, 0.05], [0, height, sign * depth * 0.42]);
      for (const x of [-0.40, 0.40]) this.bolt(root, [x * width, height + 0.018, sign * depth * 0.42]);
    }
  }
  async export(id) {
    for (const [parent, byMaterial] of this.layers) {
      for (const [material, pieces] of byMaterial) {
        const mesh = new Mesh(mergeGeometries(pieces), palette[material]);
        mesh.name = material;
        parent.add(mesh);
      }
    }
    const data = await new GLTFExporter().parseAsync(this.scene, { binary: true });
    await writeFile(resolve(output, id + '.glb'), Buffer.from(data));
  }
}

function pump(w) {
  const r = w.root;
  w.skid(0.76, 0.65);
  w.cylinder(r, 'enamel', 0.23, 0.46, [0, 0.39, 0], up, 44, 0.18);
  for (const y of [0.18, 0.58, 0.62]) {
    w.cylinder(r, y > 0.60 ? 'pale' : 'iron', 0.226 - (y > 0.60 ? 0.025 : 0), 0.031, [0, y, 0], up, 44);
    for (let n = 0; n < 8; n += 1) {
      const a = n * TAU / 8;
      w.bolt(r, [0.179 * Math.cos(a), y + 0.022, 0.179 * Math.sin(a)]);
    }
  }
  w.box(r, 'pale', [0.21, 0.09, 0.018], [0, 0.46, 0.203]);
  w.box(r, 'terra', [0.096, 0.011, 0.006], [0, 0.46, 0.215]);
  const raw = [-0.39, 0.12, 0];
  const pressure = [0, 0.10, 0.36];
  w.pipe(r, 'steel', 0.064, [-0.15, 0.40, 0], [-0.39, 0.40, 0]);
  w.pipe(r, 'copper', 0.055, [-0.39, 0.40, 0], raw);
  w.pipe(r, 'copper', 0.048, [0, 0.27, 0.163], [0, 0.27, 0.36]);
  w.pipe(r, 'copper', 0.046, [0, 0.27, 0.36], pressure);
  w.flange(r, raw, up);
  w.flange(r, pressure, up);
  w.port('RawInlet', raw);
  w.port('PressureOutlet', pressure);
  const wheel = w.pivot(r, 'Crank', [0.26, 0.41, 0]);
  w.wheel(wheel, 0.204, right);
  w.pipe(wheel, 'iron', 0.027, [0, 0.153, 0], [0.18, 0.153, 0]);
  const rod = w.pivot(r, 'Pushrod');
  w.cylinder(rod, 'steel', 0.014, 1, [0, 0, 0], up, 16);
  w.port('MotorMount', [0.43, 0.41, 0]);
}

function motor(w) {
  const r = w.root;
  w.box(r, 'iron', [0.29, 0.06, 0.24], [0.10, -0.17, 0]);
  w.cylinder(r, 'enamel', 0.125, 0.24, [0.06, 0, 0], right, 36);
  for (let n = 0; n < 14; n += 1) {
    const a = n * TAU / 14;
    w.pipe(r, 'steel', 0.008, [-0.046, Math.cos(a) * 0.121, Math.sin(a) * 0.121], [0.17, Math.cos(a) * 0.121, Math.sin(a) * 0.121]);
  }
  w.box(r, 'pale', [0.14, 0.065, 0.11], [0.055, 0.147, 0]);
  const rotor = w.pivot(r, 'Rotor', [0.19, 0, 0]);
  w.wheel(rotor, 0.067, right);
}

function filter(w) {
  const r = w.root;
  w.skid(0.88, 0.68);
  for (const z of [-0.16, 0.09]) {
    for (const y of [0.232, 0.414]) {
      w.pipe(r, 'enamel', 0.058, [-0.32, y, z], [0.32, y, z], 30);
      for (const x of [-0.267, 0.269]) {
        w.flange(r, [x, y, z], right, 0.072);
        w.cylinder(r, 'pale', 0.042, 0.044, [x * 1.22, y, z], right, 24);
      }
    }
  }
  for (const side of [-1, 1]) {
    w.box(r, 'iron', [0.10, 0.53, 0.55], [side * 0.38, 0.34, 0], 0.016);
    w.box(r, 'pale', [0.073, 0.44, 0.46], [side * 0.407, 0.357, 0], 0.015);
    for (const z of [-0.20, 0.20]) w.bolt(r, [side * 0.38, 0.622, z]);
  }
  const inlet = [0.29, 0.19, 0.387];
  const fresh = [-0.24, 0.29, -0.375];
  const brine = [0.48, 0.31, -0.11];
  w.pipe(r, 'copper', 0.031, [-0.31, 0.19, 0.205], [0.29, 0.19, 0.205]);
  w.pipe(r, 'copper', 0.035, [0.29, 0.19, 0.205], inlet);
  w.pipe(r, 'steel', 0.038, [-0.24, 0.42, -0.225], [-0.24, 0.42, -0.375]);
  w.pipe(r, 'copper', 0.035, [-0.24, 0.42, -0.375], fresh);
  w.pipe(r, 'copper', 0.032, [0.24, 0.31, -0.11], brine);
  w.port('PressureInlet', inlet);
  w.port('FreshOutlet', fresh);
  w.port('BrineOutlet', brine);
  w.box(r, 'enamel', [0.30, 0.13, 0.085], [0, 0.561, 0.15]);
  for (const x of [-0.082, 0.082]) w.cylinder(r, 'amber', 0.035, 0.018, [x, 0.56, 0.203], front, 20);
}

function reservoir(w, fresh) {
  const r = w.root;
  w.skid(fresh ? 0.79 : 0.61, fresh ? 0.72 : 0.64);
  const radius = fresh ? 0.372 : 0.256;
  const floor = fresh ? 0.184 : 0.113;
  const ceiling = fresh ? 0.836 : 0.503;
  for (const y of [floor, ceiling]) {
    w.cylinder(r, fresh ? 'enamel' : 'copper', radius, 0.042, [0, y, 0], up, 54);
    w.ring(r, 'steel', radius - 0.006, 0.007, [0, y + 0.022, 0]);
  }
  w.cylinder(r, 'steel', radius * 0.85, 0.06, [0, ceiling + 0.051, 0], up, 44, radius * 0.72);
  w.cylinder(r, 'pale', radius * 0.38, 0.04, [0, ceiling + 0.096, 0], up, 36);
  for (let n = 0; n < 6; n += 1) {
    const a = (n + 0.5) * TAU / 6;
    const x = Math.cos(a) * (radius - 0.010);
    const z = Math.sin(a) * (radius - 0.010);
    w.pipe(r, 'steel', 0.014, [x, floor, z], [x, ceiling, z]);
    w.bolt(r, [x, ceiling + 0.026, z]);
  }
  const ends = fresh ? {
    FreshInlet: [[0.295, 0.22, -0.15], [0.423, 0.22, -0.15], [0.423, 0.095, -0.15]],
    TransferInlet: [[0.283, 0.155, 0.195], [0.468, 0.155, 0.195]],
    IrrigationOutlet: [[0.15, 0.37, -0.28], [0.15, 0.37, -0.46], [0.15, 0.52, -0.46]],
  } : { BrineInlet: [[-0.20, 0.31, -0.11], [-0.35, 0.31, -0.11]] };
  for (const [name, points] of Object.entries(ends)) {
    for (let n = 1; n < points.length; n += 1) w.pipe(r, 'copper', 0.035, points[n - 1], points[n]);
    w.port(name, points.at(-1));
  }
  if (fresh) {
    w.box(r, 'iron', [0.042, 0.58, 0.02], [0, 0.51, 0.359]);
    for (let i = 0; i <= 10; i += 1) {
      w.box(r, 'pale', [i % 2 ? 0.025 : 0.045, 0.006, 0.006], [0.016, 0.25 + i * 0.052, 0.371]);
    }
  }
}

function source(w) {
  const r = w.root;
  w.skid(0.77, 0.77);
  w.cylinder(r, 'enamel', 0.321, 0.42, [0, 0.286, 0], up, 44, 0.350);
  for (const y of [0.144, 0.28, 0.436, 0.491]) {
    w.ring(r, y > 0.39 ? 'terra' : 'steel', 0.333 + (y > 0.39 ? 0.015 : -0.012), 0.014, [0, y, 0]);
  }
  w.cylinder(r, 'steel', 0.345, 0.038, [0, 0.494, 0], up, 44);
  w.cylinder(r, 'copper', 0.077, 0.048, [0.115, 0.532, 0.076], up, 18);
  w.box(r, 'pale', [0.21, 0.10, 0.018], [0, 0.333, 0.344]);
  w.box(r, 'terra', [0.116, 0.016, 0.008], [0, 0.333, 0.356]);
  w.pipe(r, 'copper', 0.047, [0, 0.215, 0.30], [0, 0.215, 0.414]);
  w.pipe(r, 'copper', 0.047, [0, 0.215, 0.414], [0, 0.132, 0.414]);
  w.pipe(r, 'steel', 0.037, [-0.28, 0.12, 0], [-0.435, 0.12, 0]);
  w.port('RawOutlet', [0, 0.132, 0.414]);
  w.port('SeaFeed', [-0.435, 0.12, 0]);
}

function intake(w) {
  const r = w.root;
  w.skid(0.24, 0.24, 0.037);
  w.pipe(r, 'copper', 0.053, [0, -0.51, 0], [0, 0.14, 0], 22);
  w.flange(r, [0, 0.083, 0], up, 0.084);
  w.pipe(r, 'steel', 0.042, [0, 0.12, 0], [0.16, 0.12, 0]);
  w.port('DeckOutlet', [0.16, 0.12, 0]);
  const stem = w.pivot(r, 'ValveWheel', [0, 0.186, 0]);
  w.wheel(stem, 0.080);
  w.cylinder(r, 'iron', 0.088, 0.035, [0, -0.56, 0]);
  w.cylinder(r, 'steel', 0.097, 0.024, [0, -0.43, 0]);
  for (let i = 0; i < 15; i += 1) {
    const a = i * TAU / 15;
    w.pipe(r, 'steel', 0.009, [Math.cos(a) * 0.082, -0.56, Math.sin(a) * 0.082],
      [Math.cos(a) * 0.094, -0.43, Math.sin(a) * 0.094], 10);
  }
}

function net(w) {
  const r = w.root;
  const lift = w.pivot(r, 'NetLift');
  const belly = (x, z) => -0.21 * Math.sin(z / 0.70 * Math.PI) * (1 - Math.abs(x / 0.45) * 0.6);
  for (const sign of [-1, 1]) {
    const x = sign * 0.45;
    w.pipe(r, 'enamel', 0.097, [x, -0.024, -0.41], [x, -0.024, 0.42], 32);
    for (const z of [-0.27, 0.20]) {
      w.pipe(r, 'iron', 0.101, [x, -0.024, z - 0.026], [x, -0.024, z + 0.026], 32);
    }
    w.box(r, 'steel', [0.14, 0.13, 0.12], [sign * 0.36, 0.06, -0.32]);
    w.pipe(lift, 'steel', 0.025, [sign * 0.36, 0, 0], [sign * 0.36, 0, 0.70]);
  }
  for (let i = 0; i <= 14; i += 1) {
    const z = 0.05 * i;
    for (let j = 0; j <= 12; j += 1) {
      const x = -0.36 + j * 0.06;
      if (j < 12) w.pipe(lift, 'rope', 0.0038, [x, belly(x, z), z], [x + 0.06, belly(x + 0.06, z), z], 6);
      if (i < 14) w.pipe(lift, 'rope', 0.0038, [x, belly(x, z), z], [x, belly(x, z + 0.05), z + 0.05], 6);
    }
  }
  for (const z of [0, 0.70]) w.pipe(lift, 'steel', 0.027, [-0.36, 0, z], [0.36, 0, z]);
  w.pivot(lift, 'GrabPoint', [0, -0.16, 0.36]);
}

function crane(w) {
  const r = w.root;
  w.skid(0.78, 0.79, 0.15);
  w.cylinder(r, 'steel', 0.286, 0.11, [0, 0.20, 0], up, 44, 0.27);
  const yaw = w.pivot(r, 'BoomYaw', [0, 0.26, 0]);
  w.cylinder(yaw, 'amber', 0.20, 0.69, [0, 0.39, 0], up, 36, 0.119);
  for (const y of [0.17, 0.67]) w.ring(yaw, 'iron', y > 0.5 ? 0.134 : 0.188, 0.015, [0, y, 0]);
  for (const side of [-1, 1]) w.box(yaw, 'steel', [0.061, 0.21, 0.19], [side * 0.13, 0.765, 0]);
  const pitch = w.pivot(yaw, 'BoomPitch', [0, 0.82, 0]);
  w.box(pitch, 'amber', [0.229, 0.185, 0.88], [0, 0.08, 0.30], 0.021);
  for (let i = 0; i < 4; i += 1) {
    w.box(pitch, 'rubber', [0.012, 0.083, 0.038], [0.119, 0.081, 0.45 + 0.067 * i]);
  }
  const extension = w.pivot(pitch, 'Extensions');
  for (let index = 0; index < 4; index += 1) {
    const section = w.pivot(extension, 'Stage' + index);
    const diameter = 0.147 - index * 0.022;
    w.box(section, index % 2 ? 'steel' : 'amber', [diameter, diameter, 1], [0, 0.08, 0]);
  }
  const head = w.pivot(pitch, 'Head');
  w.box(head, 'steel', [0.14, 0.13, 0.13], [0, 0, 0]);
  const hook = w.pivot(pitch, 'Hook');
  const wire = w.pivot(hook, 'Wire');
  w.cylinder(wire, 'iron', 0.007, 1.0, [0, 0, 0], up, 12);
  w.cylinder(hook, 'copper', 0.037, 0.063, [0, -0.018, 0], up, 20);
  w.ring(hook, 'steel', 0.041, 0.012, [0, -0.086, 0], right);
  w.pivot(hook, 'GrabPoint', [0, -0.10, 0]);
}

function bench(w) {
  const r = w.root;
  for (const x of [-0.32, 0.32]) {
    for (const z of [-0.24, 0.24]) {
      w.pipe(r, 'steel', 0.028, [x, 0, z], [x, 0.55, z]);
      w.bolt(r, [x, 0.59, z]);
    }
    w.pipe(r, 'iron', 0.017, [x, 0.11, -0.24], [x, 0.32, 0.24]);
  }
  w.box(r, 'wood', [0.87, 0.078, 0.65], [0, 0.557, 0], 0.015);
  w.box(r, 'enamel', [0.44, 0.012, 0.33], [-0.06, 0.604, 0.022]);
  w.box(r, 'iron', [0.15, 0.10, 0.13], [0.29, 0.63, -0.12]);
  w.pipe(r, 'copper', 0.014, [0.29, 0.63, -0.12], [0.29, 0.63, 0.018]);
  for (let i = 0; i < 5; i += 1) w.box(r, 'pale', [0.013, 0.003, 0.024], [-0.22 + i * 0.06, 0.613, 0.18]);
}

function bed(w) {
  const r = w.root;
  w.skid(0.71, 0.34, 0.065);
  w.box(r, 'soil', [0.61, 0.045, 0.27], [0, 0.145, 0]);
  for (const side of [-1, 1]) {
    w.box(r, 'wood', [0.72, 0.13, 0.041], [0, 0.10, side * 0.15]);
    w.box(r, 'steel', [0.039, 0.135, 0.33], [side * 0.335, 0.10, 0]);
    for (const x of [-0.32, 0.32]) w.bolt(r, [x, 0.172, side * 0.145]);
  }
  for (let x = -0.25; x < 0.25; x += 0.085) w.box(r, 'soil', [0.054, 0.014, 0.256], [x, 0.173, 0], 0.004);
}

function floats(w) {
  const r = w.root;
  for (const side of [-1, 1]) {
    const z = side * 0.36;
    w.pipe(r, 'enamel', 0.14, [-0.42, -0.015, z], [0.42, -0.015, z], 36);
    for (const x of [-0.32, 0.32]) {
      w.cylinder(r, 'iron', 0.144, 0.045, [x, -0.015, z], right, 36);
      w.box(r, 'copper', [0.087, 0.079, 0.16], [x, 0.125, z]);
    }
  }
  w.box(r, 'iron', [0.91, 0.07, 0.93], [0, 0.257, 0]);
  for (const side of [-1, 1]) w.box(r, 'steel', [0.87, 0.03, 0.052], [0, 0.30, side * 0.42]);
}

await mkdir(output, { recursive: true });
for (const [id, generate] of Object.entries({
  pump, motor, filter, source, sea_intake: intake, net, crane, creation_bench: bench, starter_bed: bed, floats,
  tank: (w) => reservoir(w, true), brine_tank: (w) => reservoir(w, false),
})) {
  const equipment = new Workshop();
  generate(equipment);
  await equipment.export(id);
}
