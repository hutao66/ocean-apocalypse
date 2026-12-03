import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import * as Three from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((buffer) => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const palette = {
  enamel: [0x477778, 0.23, 0.70], frame: [0x39464a, 0.32, 0.74],
  steel: [0x748287, 0.50, 0.56], copper: [0xa98964, 0.52, 0.58],
  ceramic: [0xc7beb0, 0.04, 0.65], amber: [0xc49143, 0.22, 0.64],
  blue: [0x527f91, 0.26, 0.67], green: [0x69876b, 0.24, 0.68],
  indicator: [0x6d7262, 0.05, 0.55],
  red: [0x984b3a, 0.26, 0.67], rubber: [0x343d3c, 0.06, 0.83],
  wood: [0xa58c6e, 0.02, 0.83], glass: [0x71b4b8, 0.03, 0.28, 0.30],
  clean_water: [0x3a828d, 0.04, 0.25, 0.79], oil: [0xc59857, 0.05, 0.32, 0.77],
  slurry: [0x74644e, 0.04, 0.77], salt: [0xe5e2c2, 0.03, 0.80],
};
const materials = Object.fromEntries(Object.entries(palette).map(([name, [color, metalness, roughness, opacity]]) => [
  name, new Three.MeshStandardMaterial({ name, color, metalness, roughness, opacity: opacity ?? 1, transparent: opacity !== undefined }),
]));
const X = [1, 0, 0];
const Y = [0, 1, 0];
const Z = [0, 0, 1];
const up = new Three.Vector3(...Y);
const zAxis = new Three.Vector3(...Z);
const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const stage = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'industrial');
const installed = join(project, 'Assets', 'Equipment', 'Three', 'industrial');

class Parts {
  constructor(group) {
    this.group = group;
    this.lots = new Map();
  }

  add(material, shape, at, rotation = null) {
    const geometry = shape.index ? shape.toNonIndexed() : shape;
    geometry.deleteAttribute('uv');
    if (rotation) geometry.applyQuaternion(rotation);
    geometry.translate(...at);
    if (!this.lots.has(material)) this.lots.set(material, []);
    this.lots.get(material).push(geometry);
  }

  box(material, size, at, bevel = 0.011) {
    this.add(material, new RoundedBoxGeometry(...size, 1, bevel), at);
  }

  barrel(material, radius, length, at, axis = Y, tips = [radius, radius], segments = 20) {
    const orientation = new Three.Quaternion().setFromUnitVectors(up, new Three.Vector3(...axis));
    this.add(material, new Three.CylinderGeometry(tips[0], tips[1], length, segments), at, orientation);
  }

  ring(material, radius, tube, at, axis = Y, segments = 24) {
    const orientation = new Three.Quaternion().setFromUnitVectors(zAxis, new Three.Vector3(...axis));
    this.add(material, new Three.TorusGeometry(radius, tube, 6, segments), at, orientation);
  }

  pipe(material, radius, from, to) {
    const source = new Three.Vector3(...from);
    const end = new Three.Vector3(...to);
    const distance = end.clone().sub(source);
    this.barrel(material, radius, distance.length(), source.lerp(end, 0.5).toArray(), distance.normalize().toArray(), [radius, radius], 10);
  }

  route(material, radius, points) {
    points.slice(1).forEach((to, index) => this.pipe(material, radius, points[index], to));
  }

  bolt(at, axis = Y) {
    this.barrel('steel', 0.014, 0.013, at, axis, [0.013, 0.016], 6);
  }

  finish() {
    for (const [material, shapes] of this.lots) {
      const mesh = new Three.Mesh(mergeVertices(mergeGeometries(shapes)), materials[material]);
      mesh.name = material;
      this.group.add(mesh);
    }
  }
}

function group(parent, name, pos) {
  const result = new Three.Group();
  result.name = name;
  result.position.set(...pos);
  parent.add(result);
  return result;
}

class Machine {
  constructor(id, cells, paint) {
    this.id = id;
    this.paint = paint;
    this.scene = new Three.Scene();
    this.scene.name = id;
    this.housing = group(this.scene, 'Housing', [0, 0, 0]);
    this.parts = new Parts(this.housing);
    this.groups = [this.parts];
    this.motion = [];
    this.x = cells[0] * 0.415;
    this.z = cells[1] * 0.402;
    this.skid();
  }

  move(name, at, kind, axis, amount) {
    const node = group(this.housing, name, at);
    const parts = new Parts(node);
    this.groups.push(parts);
    this.motion.push({ node: name, kind, axis, amount });
    return parts;
  }

  skid() {
    const { x, z, parts } = this;
    parts.box('frame', [2 * x, 0.075, 2 * z], [0, 0.085, 0]);
    for (const side of [-1, 1]) {
      parts.box('steel', [2 * x - 0.035, 0.038, 0.053], [0, 0.137, side * (z - 0.04)]);
      for (const end of [-1, 1]) {
        const corner = [end * (x - 0.055), side * (z - 0.062)];
        parts.box('rubber', [0.112, 0.056, 0.112], [corner[0], 0.031, corner[1]]);
        parts.bolt([corner[0], 0.164, corner[1]]);
      }
    }
  }

  control(at, dial = true) {
    const [x, y, z] = at;
    const p = this.parts;
    p.box(this.paint, [0.210, 0.162, 0.100], [x, y, z]);
    p.box('frame', [0.170, 0.110, 0.018], [x, y, z + 0.055], 0.006);
    if (dial) {
      p.barrel('steel', 0.040, 0.016, [x - 0.035, y, z + 0.069], Z);
      p.barrel('ceramic', 0.034, 0.006, [x - 0.035, y, z + 0.080], Z);
      const needle = this.move('GaugeNeedle', [x - 0.035, y, z + 0.085], 'needle', Z, 0.48);
      needle.group.rotation.z = -0.62;
      needle.box('frame', [0.006, 0.030, 0.004], [0, 0.011, 0], 0.001);
    } else {
      p.box('glass', [0.073, 0.039, 0.006], [x - 0.039, y + 0.012, z + 0.070], 0.002);
    }
    for (const hue of ['green', 'red']) {
      p.barrel(hue, 0.011, 0.009, [x + 0.044, y + (hue === 'green' ? 0.021 : -0.020), z + 0.075], Z, undefined, 10);
    }
    p.barrel('frame', 0.025, 0.020, [x + 0.064, y + 0.087, z - 0.004], Y, undefined, 14);
    const lamp = new Parts(group(this.housing, 'StatusLamp', [x + 0.064, y + 0.109, z - 0.004]));
    lamp.barrel('indicator', 0.0195, 0.027, [0, 0, 0], Y, [0.015, 0.0195], 16);
    this.groups.push(lamp);
  }

  bracket(x, z, span, height, deck = 'steel') {
    const [w, d] = span;
    for (const side of [-1, 1]) {
      for (const end of [-1, 1]) {
        const foot = [x + side * w * 0.39, z + end * d * 0.37];
        this.parts.box(this.paint, [0.060, height, 0.058], [foot[0], 0.124 + height * 0.5, foot[1]], 0.007);
        this.parts.bolt([foot[0], 0.135 + height, foot[1]]);
      }
    }
    this.parts.box(deck, [w, 0.065, d], [x, 0.145 + height, z]);
  }

  finish() {
    this.groups.forEach((parts) => parts.finish());
    return this.scene;
  }
}

function vessel(machine, x, z, r, top, material = machine.paint, fill = null) {
  const p = machine.parts;
  const center = (top + 0.19) * 0.5;
  const span = top - 0.19;
  p.barrel('frame', r * 0.89, 0.051, [x, 0.166, z]);
  p.barrel(material, r, span, [x, center, z]);
  for (const y of [0.23, top - 0.04]) {
    p.ring('steel', r, 0.013, [x, y, z]);
    for (let index = 0; index < 6; index++) {
      const angle = index * Math.PI / 3;
      p.bolt([x + Math.cos(angle) * r * 0.90, y + 0.018, z + Math.sin(angle) * r * 0.90]);
    }
  }
  p.barrel('steel', r * 0.88, 0.064, [x, top + 0.017, z], Y, [r * 0.71, r * 0.94]);
  if (fill) {
    p.barrel('frame', 0.042, span * 0.76, [x, center, z + r * 0.92]);
    p.barrel(fill, 0.031, span * 0.56, [x, center - span * 0.08, z + r * 1.02]);
    p.barrel('glass', 0.038, span * 0.71, [x, center, z + r * 1.02]);
  }
}

function fan(parts, radius, axis, blades = 5) {
  const rotation = new Three.Quaternion().setFromUnitVectors(zAxis, new Three.Vector3(...axis));
  const radial = (angle, distance) => new Three.Vector3(Math.cos(angle) * distance, Math.sin(angle) * distance, 0).applyQuaternion(rotation).toArray();
  parts.barrel('copper', radius * 0.23, 0.038, [0, 0, 0], axis);
  for (let blade = 0; blade < blades; blade++) {
    const angle = Math.PI * 2 * blade / blades;
    parts.pipe('steel', radius * 0.091, radial(angle, radius * 0.18), radial(angle + 0.33, radius * 0.88));
  }
}

function drive(machine, at, radius, name = 'DriveRotor') {
  const [x, y, z] = at;
  machine.parts.barrel('frame', radius * 1.12, 0.20, [x, y, z], Z);
  for (let band = 0; band < 4; band++) {
    machine.parts.ring('steel', radius * 0.98, 0.007, [x, y, z - 0.063 + 0.040 * band], Z);
  }
  const rotor = machine.move(name, [x, y, z + 0.112], 'spin', Z, 0.9);
  fan(rotor, radius, Z);
}

function filterTrain(machine, profile) {
  const [count, staggered, liquid] = profile;
  const { x, z, parts: p } = machine;
  const rs = Math.min(0.15, x * 0.69 / Math.max(1, count - 0.55), z * 0.28);
  const span = Math.max(x * 0.79, 2 * rs);
  for (let index = 0; index < count; index++) {
    const px = (index - (count - 1) * 0.5) * span * 1.56 / count - x * 0.10;
    const dz = -z * 0.16 + (staggered ? (index % 2) * 0.17 : 0);
    vessel(machine, px, dz, rs, 0.52 + (staggered ? index * 0.10 : 0), index === 0 ? machine.paint : 'steel', liquid);
    p.route('copper', 0.016, [[px, 0.245, dz], [px, 0.245, z * 0.62], [x * 0.73, 0.245, z * 0.62]]);
  }
  drive(machine, [x * 0.59, 0.32, -z * 0.45], 0.070);
  machine.control([x * 0.66, 0.39, z * 0.60]);
}

function membraneSkid(machine) {
  const { x, z, parts } = machine;
  const length = x * 1.24;
  const rear = -z * 0.33;
  for (const side of [-1, 1]) {
    parts.box(machine.paint, [0.081, 0.50, z * 1.37], [side * x * 0.69, 0.40, 0]);
  }
  for (const height of [0.33, 0.56]) {
    parts.barrel('steel', 0.106, length, [0, height, rear], X);
    for (const side of [-1, 1]) {
      const end = side * length * 0.5;
      parts.ring('frame', 0.107, 0.014, [end, height, rear], X);
      parts.barrel('ceramic', 0.073, 0.052, [end, height, rear], X);
      parts.route('copper', 0.016, [[end, height, rear], [end, height, z * 0.31], [end - side * 0.15, height, z * 0.31]]);
    }
    for (const clip of [-0.29, 0.29]) {
      parts.ring(machine.paint, 0.108, 0.008, [clip, height, rear], X);
    }
  }
  drive(machine, [-x * 0.16, 0.26, z * 0.33], 0.074, 'MembranePump');
  machine.control([x * 0.43, 0.45, z * 0.55]);
}

function compressor(machine) {
  const { x, z, parts } = machine;
  const reservoirRadius = z * 0.29;
  const cylinderX = [-x * 0.48, -x * 0.12];
  for (const [index, pos] of cylinderX.entries()) {
    parts.barrel(machine.paint, 0.099, 0.19, [pos, 0.34, 0]);
    for (const y of [0.31, 0.37, 0.43]) {
      parts.ring('steel', 0.10, 0.008, [pos, y, 0]);
    }
    parts.barrel('ceramic', 0.093, 0.043, [pos, 0.46, 0]);
    const piston = machine.move(`CompressorPiston${index + 1}`, [pos, 0.52 + index * 0.025, 0], 'slide', Y, 0.075 - index * 0.02);
    piston.barrel('steel', 0.032, 0.128, [0, 0, 0]);
    piston.barrel('copper', 0.058, 0.031, [0, 0.064, 0]);
  }
  const reservoir = x * 0.49;
  parts.barrel(machine.paint, reservoirRadius, z * 1.30, [reservoir, 0.31, -z * 0.10], Z);
  parts.barrel('steel', reservoirRadius * 0.89, 0.053, [reservoir, 0.31, z * 0.56], Z, [reservoirRadius * 0.60, reservoirRadius * 0.89]);
  parts.ring('steel', reservoirRadius, 0.011, [reservoir, 0.31, -z * 0.54], Z);
  parts.route('copper', 0.019, [[cylinderX[0], 0.29, -0.08], [cylinderX[0], 0.29, -z * 0.68],
    [reservoir, 0.29, -z * 0.68], [reservoir, 0.29, -z * 0.58]]);
  drive(machine, [-x * 0.31, 0.26, z * 0.30], 0.090, 'CompressorFlywheel');
  machine.control([x * 0.56, 0.54, z * 0.50]);
}

function steamTurbine(machine) {
  const { x, z, parts } = machine;
  const center = [0, 0.49, -z * 0.16];
  const casing = x * 0.34;
  parts.barrel(machine.paint, casing, x * 1.43, center, X, [casing * 0.69, casing]);
  for (const [position, radius] of [[-x * 0.57, casing * 0.99], [0, casing * 0.88], [x * 0.45, casing * 0.72]]) {
    parts.ring('steel', radius, 0.013, [position, center[1], center[2]], X);
  }
  const spindle = machine.move('TurbineWheel', [-x * 0.77, center[1], center[2]], 'spin', X, 1.4);
  spindle.ring('copper', casing * 0.75, 0.016, [0, 0, 0], X);
  fan(spindle, casing * 0.73, X, 8);
  parts.route('copper', 0.039, [[-x * 0.34, 0.66, center[2]], [-x * 0.34, 0.83, center[2]],
    [-x * 0.34, 0.83, -z * 0.55], [-x * 0.34, 0.27, -z * 0.55]]);
  parts.route('steel', 0.029, [[x * 0.24, 0.34, center[2]], [x * 0.24, 0.22, center[2]],
    [x * 0.24, 0.22, z * 0.59], [x * 0.51, 0.22, z * 0.59]]);
  parts.box('frame', [x * 1.49, 0.082, z * 0.68], [0, 0.25, center[2]]);
  machine.control([x * 0.59, 0.46, z * 0.59]);
}

function tower(machine, profile) {
  const [stages, height, fill] = profile;
  const { x, z, parts: p } = machine;
  for (let index = 0; index < stages; index++) {
    const at = stages === 1 ? -0.24 : -0.54 + index * 1.05 / (stages - 1);
    const px = x * at;
    const top = height - index * 0.13;
    const radius = Math.min(x * (stages === 1 ? 0.44 : 0.27), z * 0.39);
    vessel(machine, px, -z * 0.18, radius, top, index % 2 ? 'steel' : machine.paint, fill);
    p.route('copper', 0.024, [[px, top + 0.047, -z * 0.18], [px, top + 0.11, -z * 0.18], [px, top + 0.11, -z * 0.60], [px, 0.24, -z * 0.60]]);
  }
  drive(machine, [-x * 0.60, 0.31, z * 0.42], 0.091, 'IntakeFan');
  machine.control([x * 0.71, 0.41, z * 0.61]);
}

function jacket(machine, profile) {
  const [height, fill, jacketBands] = profile;
  const { x, z, parts: p } = machine;
  const radius = Math.min(x * 0.45, z * 0.53);
  const pos = -x * 0.26;
  vessel(machine, pos, 0, radius, height, machine.paint, fill);
  for (let index = 0; index < jacketBands; index++) {
    p.ring('copper', radius + 0.008, 0.010, [pos, 0.26 + (height - 0.28) * (index + 1) / (jacketBands + 1), 0]);
  }
  p.barrel('frame', radius * 0.43, 0.074, [pos, height + 0.09, 0]);
  const mix = machine.move('Agitator', [pos, height + 0.139, 0], 'spin', Y, 0.40);
  mix.ring('steel', radius * 0.49, 0.010, [0, 0, 0]);
  mix.pipe('copper', 0.012, [-radius * 0.48, 0, 0], [radius * 0.48, 0, 0]);
  p.route('copper', 0.018, [[pos + radius, 0.25, 0], [x * 0.61, 0.25, 0], [x * 0.61, 0.25, -z * 0.45], [x * 0.61, 0.44, -z * 0.45]]);
  machine.control([x * 0.64, 0.42, z * 0.60]);
}

function wetTable(machine, profile) {
  const [channels, liquid, shakeHeight] = profile;
  const { x, z, parts: p } = machine;
  machine.bracket(-x * 0.06, 0, [x * 1.64, z * 1.44], 0.27, 'frame');
  const tray = machine.move('WashTray', [-x * 0.06, 0.46, 0], 'slide', X, shakeHeight);
  tray.box(liquid, [x * 1.54, 0.028, z * 1.22], [0, 0, 0]);
  for (const sign of [-1, 1]) {
    tray.box('steel', [x * 1.63, 0.078, 0.03], [0, 0.034, sign * z * 0.63]);
    tray.box('steel', [0.032, 0.078, z * 1.28], [sign * x * 0.81, 0.034, 0]);
  }
  for (let channel = 1; channel <= channels; channel++) {
    const pos = (channel / (channels + 1) - 0.5) * x * 1.46;
    tray.box('ceramic', [0.028, 0.027, z * 1.16], [pos, 0.022, 0]);
  }
  p.route('copper', 0.021, [[-x * 0.68, 0.22, -z * 0.64], [-x * 0.68, 0.61, -z * 0.64], [-x * 0.50, 0.61, -z * 0.40]]);
  machine.control([x * 0.63, 0.56, z * 0.66]);
}

function rollers(machine, profile) {
  const [count, radius, kind] = profile;
  const { x, z, parts: p } = machine;
  const length = x * 1.34;
  const y = 0.46;
  machine.bracket(0, 0, [x * 1.72, z * 1.43], 0.19, 'steel');
  for (const side of [-1, 1]) {
    p.box(machine.paint, [0.095, radius * 2.4, z * 1.32], [side * x * 0.71, y + radius * 0.31, 0]);
  }
  for (let index = 0; index < count; index++) {
    const dz = (index - (count - 1) * 0.5) * Math.min(z * 0.60, radius * 1.86);
    const roll = machine.move(`Roller${index + 1}`, [0, y + (kind === 'crusher' ? index * 0.030 : 0), dz], 'spin', X, (index % 2 ? -0.61 : 0.61));
    roll.barrel('steel', radius, length, [0, 0, 0], X);
    for (let band = 0; band < (kind === 'crusher' ? 6 : 3); band++) {
      roll.ring(kind === 'crusher' ? 'frame' : 'copper', radius, 0.006, [length * (band + 1) / 7 - length * 0.43, 0, 0], X);
    }
  }
  if (kind === 'crusher') {
    p.barrel(machine.paint, x * 0.31, 0.23, [-x * 0.14, 0.69, -z * 0.35], Y, [x * 0.39, x * 0.19], 5);
  } else {
    p.box(kind === 'wood' ? 'wood' : 'ceramic', [x * 0.77, 0.026, z * 0.32], [0, y - 0.02, z * 0.48]);
  }
  machine.control([x * 0.66, 0.64, z * 0.59]);
}

function rotaryDrum(machine, profile) {
  const [radius, guard, speed] = profile;
  const { x, z, parts: p } = machine;
  const span = x * 1.22;
  const height = radius + 0.28;
  const drum = machine.move('ProcessDrum', [-x * 0.09, height, -z * 0.04], 'spin', X, speed);
  if (!guard) drum.barrel(machine.paint, radius * 0.87, span, [0, 0, 0], X);
  for (const side of [-1, 1]) {
    p.box(machine.paint, [0.092, height - 0.104, 0.13], [-x * 0.09 + side * span * 0.52, height * 0.51 + 0.07, -z * 0.04]);
    drum.ring('steel', radius, 0.015, [side * span * 0.44, 0, 0], X);
    drum.barrel('copper', 0.042, 0.07, [side * span * 0.51, 0, 0], X);
  }
  for (let index = 0; index < 10; index++) {
    const t = index * Math.PI / 5;
    drum.pipe(guard ? 'steel' : 'frame', 0.015, [-span * 0.45, Math.cos(t) * radius, Math.sin(t) * radius], [span * 0.45, Math.cos(t) * radius, Math.sin(t) * radius]);
  }
  p.box('ceramic', [x * 0.99, 0.047, z * 0.40], [0, 0.20, z * 0.47]);
  machine.control([x * 0.64, 0.40, z * 0.56]);
}

function press(machine, profile) {
  const [heads, height, form] = profile;
  const { x, z, parts: p } = machine;
  machine.bracket(0, 0, [x * 1.70, z * 1.42], 0.20, 'steel');
  for (const side of [-1, 1]) {
    p.box(machine.paint, [0.086, height - 0.31, z * 0.49], [side * x * 0.66, (0.31 + height) * 0.5, -z * 0.20]);
  }
  p.box(machine.paint, [x * 1.49, 0.100, z * 0.66], [0, height, -z * 0.21]);
  const low = 0.43;
  for (let index = 0; index < heads; index++) {
    const at = (index - (heads - 1) * 0.5) * x * 0.68;
    const tool = machine.move(`PressRam${index + 1}`, [at, height - 0.13, -z * 0.14], 'slide', [0, -1, 0], 0.10);
    tool.barrel('steel', 0.039, height - low - 0.18, [0, -(height - low - 0.18) * 0.41, 0]);
    const plane = [0, low + 0.015, -z * 0.14];
    if (form === 'round') {
      p.barrel('frame', x * 0.28, 0.045, [at, plane[1], plane[2]]);
      tool.barrel('steel', x * 0.22, 0.036, [0, -(height - low) * 0.44, 0]);
    } else {
      p.box(form === 'wood' ? 'wood' : 'frame', [x * 0.62, 0.042, z * 0.46], [at, plane[1], plane[2]]);
      tool.box('steel', [x * 0.55, 0.035, z * 0.45], [0, -(height - low) * 0.44, 0]);
    }
  }
  p.box('ceramic', [x * 0.68, 0.036, z * 0.37], [-x * 0.09, 0.397, z * 0.43]);
  machine.control([x * 0.62, height - 0.03, z * 0.38]);
}

function furnace(machine, profile) {
  const [vents, height, conveyor] = profile;
  const { x, z, parts: p } = machine;
  const depth = z * 1.02;
  const span = x * (conveyor ? 1.17 : 1.50);
  p.box(machine.paint, [span, height, depth], [-x * 0.11, 0.17 + height * 0.5, -z * 0.17]);
  p.box('steel', [span, 0.046, depth], [-x * 0.11, 0.20 + height, -z * 0.17]);
  const front = z * 0.36;
  p.box('frame', [span * 0.74, height * 0.60, 0.024], [-x * 0.11, 0.25 + height * 0.46, front]);
  p.box('ceramic', [span * 0.59, height * 0.45, 0.030], [-x * 0.11, 0.25 + height * 0.46, front + 0.017]);
  p.box('rubber', [span * 0.48, height * 0.34, 0.034], [-x * 0.11, 0.25 + height * 0.46, front + 0.031]);
  const drawer = machine.move('FurnaceShuttle', [-x * 0.11, 0.27 + height * 0.29, front + 0.045], 'slide', Z, 0.15);
  drawer.box('steel', [span * 0.45, 0.024, z * 0.54], [0, 0, 0]);
  drawer.box('copper', [span * 0.36, 0.022, 0.025], [0, 0.014, z * 0.28]);
  for (let vent = 0; vent < vents; vent++) {
    const px = (vent + 1) * span / (vents + 1) - span * 0.53 - x * 0.10;
    p.barrel('steel', 0.048, 0.17, [px, 0.30 + height, -z * 0.45]);
    p.ring('copper', 0.050, 0.008, [px, 0.37 + height, -z * 0.45]);
  }
  if (conveyor) {
    for (let row = 0; row < 5; row++) {
      p.barrel('steel', 0.026, z * 0.84, [x * 0.42 + 0.058 * row, 0.36, z * 0.19], Z);
    }
  }
  machine.control([x * 0.67, height * 0.71, z * 0.56]);
}

function analyzer(machine, profile) {
  const [sampleCount, monitor, dust] = profile;
  const { x, z, parts: p } = machine;
  machine.bracket(0, 0, [x * 1.67, z * 1.50], 0.35, 'steel');
  const center = -x * 0.28;
  p.box(machine.paint, [x * 0.56, 0.25, z * 0.54], [center, 0.65, -z * 0.33]);
  const r = Math.min(x * 0.36, z * 0.40);
  const slide = machine.move('SampleCarousel', [center, 0.52, z * 0.12], 'spin', Y, 0.32);
  slide.barrel('frame', r, 0.035, [0, 0, 0]);
  for (let index = 0; index < sampleCount; index++) {
    const angle = index * Math.PI * 2 / sampleCount;
    const at = [Math.sin(angle) * r * 0.68, 0.043, Math.cos(angle) * r * 0.68];
    slide.barrel(dust ? 'slurry' : 'glass', Math.min(0.034, r * 0.30), 0.064, at);
    slide.barrel('ceramic', Math.min(0.034, r * 0.30), 0.011, [at[0], 0.078, at[2]]);
  }
  p.barrel('steel', 0.043, 0.096, [center, 0.708, -z * 0.042], Z);
  p.ring('copper', 0.033, 0.009, [center, 0.708, z * 0.075], Z);
  if (monitor) {
    p.box('frame', [x * 0.60, 0.25, 0.070], [x * 0.43, 0.72, -z * 0.28]);
    p.box('glass', [x * 0.47, 0.142, 0.019], [x * 0.43, 0.747, -z * 0.28 + 0.044]);
  }
  machine.control([x * 0.59, 0.61, z * 0.61], false);
}

function winder(machine, profile) {
  const [reels, material, guard] = profile;
  const { x, z, parts: p } = machine;
  machine.bracket(0, 0, [x * 1.72, z * 1.40], 0.22, 'steel');
  const radius = Math.min(x * 0.30, z * 0.41);
  for (const side of [-1, 1]) {
    p.box(machine.paint, [0.062, 0.31, z * 0.76], [side * x * 0.70, 0.51, -z * 0.12]);
  }
  const width = x * 1.18 / reels;
  for (let index = 0; index < reels; index++) {
    const at = x * -0.58 + width * (index + 0.5);
    const reel = machine.move(`Spool${index + 1}`, [at, 0.56, -z * 0.17], 'spin', X, index % 2 ? -0.47 : 0.47);
    reel.barrel('frame', radius * 0.49, width, [0, 0, 0], X);
    for (const side of [-1, 1]) {
      reel.barrel('steel', radius, 0.030, [side * width * 0.42, 0, 0], X);
    }
    for (let coil = 0; coil < 7; coil++) {
      reel.ring(material, radius * 0.67, 0.008, [width * (coil / 8 - 0.38), 0, 0], X);
    }
  }
  if (guard) p.box('glass', [x * 1.15, 0.16, 0.02], [0, 0.58, z * 0.30]);
  machine.control([x * 0.63, 0.58, z * 0.62], false);
}

function rack(machine, profile) {
  const [rows, bins, product] = profile;
  const { x, z, parts: p } = machine;
  const height = 0.38 + rows * 0.19;
  const span = x * 1.50;
  for (const side of [-1, 1]) {
    p.box(machine.paint, [0.048, height, z * 1.43], [side * span * 0.5, height * 0.5 + 0.12, -z * 0.10]);
  }
  for (let row = 0; row < rows; row++) {
    const y = 0.23 + 0.204 * row;
    p.box('steel', [span, 0.038, z * 1.40], [0, y, -z * 0.10]);
    for (let bin = 0; bin < bins; bin++) {
      const px = (bin - (bins - 1) * 0.5) * span / bins;
      if (product === 'glass') {
        p.barrel('glass', Math.min(0.05, span / bins * 0.38), 0.111, [px, y + 0.073, 0]);
        p.barrel('ceramic', Math.min(0.05, span / bins * 0.38), 0.022, [px, y + 0.137, 0]);
      } else {
        p.box(product, [span * 0.80 / bins, 0.119, z * 0.82], [px, y + 0.077, -z * 0.08]);
        p.box('ceramic', [span * 0.39 / bins, 0.026, 0.010], [px, y + 0.09, z * 0.34], 0.003);
      }
    }
  }
  const drawer = machine.move('InspectionDrawer', [0, 0.39 + 0.204 * (rows - 1), z * 0.38], 'slide', Z, 0.12);
  drawer.box('frame', [span * 0.86, 0.028, z * 0.33], [0, 0, 0]);
  drawer.box('copper', [span * 0.29, 0.020, 0.035], [0, 0.022, z * 0.16]);
  machine.control([x * 0.64, height + 0.08, z * 0.54], false);
}

function transmission(machine, profile) {
  const [radius, modules, manual] = profile;
  const { x, z, parts: p } = machine;
  const y = radius + 0.22;
  const width = x * 1.21;
  p.box(machine.paint, [width, 0.13, z * 1.28], [0, 0.21, 0]);
  for (let index = 0; index < modules; index++) {
    const px = (index + 0.5) * width / modules - width * 0.53;
    p.barrel(index % 2 ? 'steel' : machine.paint, radius * 0.89, width / modules * 0.72, [px, y, -z * 0.16], X);
    p.ring('steel', radius * 0.90, 0.011, [px - width / modules * 0.25, y, -z * 0.16], X);
  }
  const disk = machine.move(manual ? 'HandWheel' : 'Flywheel', [-width * 0.55, y, -z * 0.16], 'spin', X, manual ? 0.45 : 0.79);
  disk.ring(manual ? 'copper' : 'steel', radius, 0.014, [0, 0, 0], X);
  fan(disk, radius, X, manual ? 4 : 6);
  if (manual) disk.pipe('wood', 0.015, [-0.01, radius * 0.77, 0], [-0.12, radius * 0.77, 0]);
  p.route('copper', 0.019, [[x * 0.38, y, 0], [x * 0.38, y, z * 0.50], [x * 0.38, 0.23, z * 0.50]]);
  machine.control([x * 0.70, y + 0.05, z * 0.56]);
}

function finBank(machine, profile) {
  const [rows, volume, liquid] = profile;
  const { x, z, parts: p } = machine;
  const h = Math.min(0.76, 0.32 + rows * 0.064);
  p.box(machine.paint, [x * 1.56, h, z * 0.46], [0, h * 0.5 + 0.15, -z * 0.21]);
  for (let row = 0; row < rows; row++) {
    const y = (row + 0.5) * (h - 0.060) / rows + 0.17;
    p.box('steel', [x * 1.48, 0.028, z * 0.36], [0, y, z * 0.082]);
  }
  for (const side of [-1, 1]) {
    p.route('copper', 0.021, [[side * x * 0.68, 0.21, z * 0.21], [side * x * 0.68, h + 0.10, z * 0.21], [side * x * 0.42, h + 0.10, z * 0.21]]);
  }
  const r = Math.min(x * 0.29, z * 0.28);
  if (volume) {
    vessel(machine, -x * 0.39, z * 0.39, r * 0.61, 0.49, 'steel', liquid);
  }
  const fanZ = z * 0.34;
  p.ring('frame', r, 0.020, [x * 0.34, 0.42, fanZ], Z);
  const rotor = machine.move('CoolingFan', [x * 0.34, 0.42, fanZ + 0.008], 'spin', Z, 1.2);
  fan(rotor, r * 0.90, Z);
  machine.control([x * 0.56, h + 0.22, z * 0.46]);
}

function assembly(machine, profile) {
  const [stations, hardware, operation] = profile;
  const { x, z, parts: p } = machine;
  machine.bracket(0, 0, [x * 1.77, z * 1.52], 0.28, hardware === 'wood' ? 'wood' : 'steel');
  for (let station = 0; station < stations; station++) {
    const px = (station - (stations - 1) * 0.5) * x * 1.31 / stations;
    p.box('frame', [x * 1.14 / stations, 0.040, z * 0.52], [px, 0.471, z * 0.16]);
    if (operation === 'coupling') {
      const radius = Math.min(0.088, x * 0.44 / stations);
      p.barrel(hardware, radius, 0.145, [px, 0.54, z * 0.14], Z);
      p.ring('copper', radius, 0.008, [px, 0.54, z * 0.14 + 0.075], Z);
    } else {
      p.box(hardware, [x * 0.91 / stations, 0.057, z * 0.40], [px, 0.512, z * 0.15]);
    }
  }
  p.box(machine.paint, [x * 1.58, 0.22, 0.09], [0, 0.55, -z * 0.56]);
  const clamp = machine.move('FixtureClamp', [-x * 0.42, 0.57, z * 0.16], 'swing', X, operation === 'coupling' ? 0.53 : 0.32);
  clamp.pipe('copper', 0.014, [0, 0, 0], [0, 0.12, -0.095]);
  clamp.pipe('rubber', 0.024, [0, 0.12, -0.095], [0, 0.17, -0.139]);
  machine.control([x * 0.58, 0.61, z * 0.61], false);
}

function reactor(machine) {
  const { x, z, parts: p } = machine;
  const body = [-x * 0.25, 0.66, -z * 0.07];
  p.box(machine.paint, [x * 1.12, 0.92, z * 1.42], body);
  p.box('steel', [x * 1.03, 0.066, z * 1.32], [body[0], 1.146, body[2]]);
  p.box('frame', [x * 0.76, 0.68, 0.045], [body[0], 0.63, z * 0.66]);
  p.box('amber', [x * 0.64, 0.050, 0.022], [body[0], 0.91, z * 0.70]);
  for (const side of [-1, 1]) {
    p.box('steel', [0.061, 0.65, 0.064], [body[0] + side * x * 0.35, 0.64, z * 0.72]);
    for (const y of [0.35, 0.57, 0.79, 0.94]) p.bolt([body[0] + side * x * 0.35, y, z * 0.77], Z);
  }
  const coolantX = x * 0.60;
  vessel(machine, coolantX, -z * 0.36, z * 0.23, 0.84, 'steel', 'clean_water');
  p.route('copper', 0.029, [[coolantX, 0.89, -z * 0.36], [coolantX, 0.99, -z * 0.36], [x * 0.28, 0.99, -z * 0.36]]);
  p.route('copper', 0.024, [[coolantX, 0.23, -z * 0.36], [coolantX, 0.23, z * 0.44], [x * 0.18, 0.23, z * 0.44]]);
  drive(machine, [coolantX, 0.44, z * 0.32], 0.118, 'CoolantImpeller');
  machine.control([x * 0.57, 0.69, z * 0.58]);
}

const blueprints = [
  [membraneSkid, 'blue', { membrane_lab: [] }],
  [compressor, 'enamel', { gas_compressor: [] }],
  [steamTurbine, 'enamel', { steam_turbine: [] }],
  [filterTrain, 'blue', {
    oil_clarifier: [2, true, 'oil'],
    cascade_separator: [3, true, 'clean_water'], potable_polisher: [3, false, 'clean_water'],
    mill_tailings: [2, true, 'slurry'], sample_pump: [1, false, 'clean_water'],
    filter_cartridge_assembly: [2, false, 'salt'], wash_cartridge_refill: [1, false, 'slurry'],
    shell_filtration_pack: [3, false, 'salt'],
  }],
  [tower, 'enamel', {
    air_separator: [3, 1.21, null], scrubber: [2, 1.04, 'clean_water'],
    vacuum_distiller: [2, 0.89, 'clean_water'],
    carbonation_head: [1, 0.76, 'clean_water'], gas_reclaimer: [2, 0.80, null],
    carbon_recovery_cells: [3, 0.88, null], electric_boiler: [1, 0.85, 'clean_water'],
    waste_heat_boiler: [2, 1.06, 'clean_water'], flash_evaporator: [1, 0.95, 'clean_water'],
    reflux_condenser: [2, 0.90, 'clean_water'],
  }],
  [jacket, 'green', {
    fermentation_vat: [0.76, 'slurry', 4], fiber_binder_kettle: [0.65, 'oil', 3],
    chemical_extractor: [0.93, 'clean_water', 2], brine_evaporator: [0.58, 'clean_water', 3],
    solution_mixer: [0.56, 'clean_water', 1], solution_crystallizer: [0.68, 'clean_water', 5],
    salt_crystallizer: [0.64, 'salt', 4], thermal_storage: [0.86, 'oil', 3],
    heat_medium_repacker: [0.56, 'salt', 2], feed_mixer: [0.69, 'slurry', 1],
  }],
  [wetTable, 'blue', {
    wash_reclaimer: [5, 'slurry', 0.030], ore_washing_pit: [3, 'slurry', 0.046],
    salvage_wash: [0, 'clean_water', 0.025], manual_sorter: [4, 'steel', 0.060],
    ore_assay_cradle: [6, 'slurry', 0.037], oxidation_cell: [2, 'clean_water', 0.022],
  }],
  [rollers, 'enamel', {
    organic_mill: [2, 0.094, 'crusher'], glass_crusher: [2, 0.071, 'crusher'],
    rock_mill: [3, 0.116, 'crusher'], obsidian_cutter: [3, 0.062, 'crusher'],
    ceramic_granulator: [2, 0.081, 'crusher'], wood_flake_mill: [2, 0.088, 'crusher'],
    saw_bench: [1, 0.108, 'wood'], canvas_finisher: [3, 0.075, 'flat'],
    metal_cutter: [2, 0.061, 'flat'], wire_draw_bench: [3, 0.051, 'flat'],
    pipe_rolling_bench: [3, 0.073, 'flat'], steel_angle_bender: [1, 0.074, 'flat'],
  }],
  [rotaryDrum, 'green', {
    sorting_drum: [0.16, true, 0.45], ice_melt_drum: [0.23, false, 0.31],
    bearing_grinder: [0.14, false, 0.83], condenser_parts_lathe: [0.115, true, 0.94],
  }],
  [press, 'enamel', {
    biopolymer_press: [1, 0.86, 'flat'], gypsum_casting_table: [2, 0.72, 'round'],
    sealed_lab_glass: [2, 0.77, 'round'], sample_vial_mold: [2, 0.80, 'round'],
    abrasive_media_press: [1, 0.87, 'round'], generator_bus_press: [1, 0.85, 'flat'],
    terminal_block_press: [2, 0.82, 'flat'], radiator_fin_press: [1, 0.90, 'flat'],
    ice_container_station: [2, 0.78, 'flat'], spring_load_press: [1, 0.95, 'round'],
    grating_press: [3, 0.78, 'flat'], hinge_press: [2, 0.72, 'flat'],
    coupler_press: [1, 0.91, 'round'], sheet_polymer_press: [1, 0.79, 'flat'],
    shock_pad_press: [2, 0.83, 'flat'], snap_latch_bench: [3, 0.74, 'flat'],
    float_shell_molder: [1, 0.98, 'round'], anchor_chain_bench: [2, 0.87, 'round'],
    polymer_recovery_bench: [1, 0.82, 'round'],
  }],
  [furnace, 'enamel', {
    iron_reduction_furnace: [3, 0.80, true], glass_kiln: [1, 0.79, false],
    alloy_bench: [1, 0.64, false], gypsum_dryer: [4, 0.61, false],
    seed_dryer: [2, 0.55, false], ice_maker: [3, 0.51, false],
  }],
  [analyzer, 'blue', {
    isotope_analyzer: [8, true, false], spectrum_sorter: [5, true, true],
    spectrum_assay: [12, true, true], element_reader: [4, false, false],
    optics_polisher: [3, false, false], sensor_assembly: [6, false, false],
  }],
  [winder, 'enamel', {
    coil_winder: [2, 'copper', false], shielded_cable_winder: [2, 'rubber', true],
    fiber_twister: [3, 'wood', false], hose_weaver: [3, 'rubber', true], belt_winder: [1, 'rubber', false],
    dynamic_drive_rig: [2, 'steel', true],
  }],
  [rack, 'frame', {
    sealed_module_rack: [3, 2, 'amber'], induction_parts_rack: [2, 3, 'ceramic'],
    stainless_rack: [2, 2, 'wood'], sample_rack: [3, 4, 'glass'],
    rations_packer: [2, 3, 'wood'], fertilizer_crate_bench: [1, 3, 'green'],
  }],
  [transmission, 'enamel', {
    hand_power_bench: [0.23, 1, true], hand_dynamo: [0.18, 2, true],
    motor_transmission: [0.15, 3, false],
    bearing_and_shaft: [0.118, 3, false], flywheel_balance: [0.248, 2, false],
    gear_reduction_assembly: [0.188, 2, false],
  }],
  [finBank, 'blue', {
    heat_exchanger: [6, false, null], steam_bypass_bank: [7, false, null],
    reactor_coolant_loop: [5, true, 'clean_water'], reactor_heat_takeoff: [8, true, 'oil'],
    radiator_stack: [4, false, null],
  }],
  [assembly, 'enamel', {
    fuse_link_assembly: [3, 'glass', 'coupling'], control_switch_assembly: [2, 'ceramic', 'flat'],
    stored_cell_assembler: [4, 'blue', 'flat'], float_assembly: [2, 'blue', 'coupling'],
    automation_parts: [4, 'green', 'flat'], battery_service: [3, 'amber', 'flat'],
    pressure_seal_bench: [2, 'rubber', 'flat'], elbow_valve_shop: [2, 'steel', 'coupling'],
    nonreturn_insert: [2, 'copper', 'coupling'], insulated_coupler_latch: [3, 'steel', 'coupling'],
    ceramic_nozzle_bench: [3, 'ceramic', 'coupling'],
  }],
  [reactor, 'enamel', { sealed_nuclear: [] }],
];

const profiles = new Map();
for (const [geometry, paint, entries] of blueprints) {
  for (const [id, profile] of Object.entries(entries)) {
    if (profiles.has(id)) throw new Error(`Duplicate profile: ${id}`);
    profiles.set(id, { geometry, paint, profile });
  }
}

const catalogueText = await readFile(join(project, 'Data', 'Construction', 'equipment_catalog.gd'), 'utf8');
const catalogue = new Map();
const included = new Set(['chemistry', 'energy', 'logistics']);
for (const [, category, recordList] of catalogueText.matchAll(/^\s*"([a-z]+)":\s*"""\r?\n([\s\S]*?)"""/gm)) {
  for (const entry of recordList.trim().split(/\r?\n/)) {
    const [id, label, dimensions] = entry.split('|');
    if (included.has(category) || id === 'polymer_recovery_bench') {
      catalogue.set(id, { label, footprint: dimensions.split('x').map(Number), category });
    }
  }
}
const missing = [...catalogue.keys()].filter((id) => !profiles.has(id));
const extra = [...profiles.keys()].filter((id) => !catalogue.has(id));
if (missing.length || extra.length) throw new Error(`Catalogue profile coverage mismatch. Missing: ${missing}. Extra: ${extra}.`);

function validate(machine, bounds, footprint) {
  const maximum = [footprint[0] * 0.5, 1.58, footprint[1] * 0.5];
  if (bounds.min.x < -maximum[0] || bounds.max.x > maximum[0]
    || bounds.min.z < -maximum[2] || bounds.max.z > maximum[2]
    || bounds.min.y < 0 || bounds.max.y > maximum[1]) {
    throw new Error(`${machine.id}: mesh exceeds the available installation envelope (${bounds.min.toArray()} – ${bounds.max.toArray()})`);
  }
}

const deliver = process.argv.includes('--install');
const exporter = new GLTFExporter();
const manifest = {};
await mkdir(stage, { recursive: true });
if (deliver) await mkdir(installed, { recursive: true });
for (const [id, record] of catalogue) {
  const { footprint } = record;
  const { geometry, paint, profile } = profiles.get(id);
  const machine = new Machine(id, footprint, paint);
  geometry(machine, profile);
  const scene = machine.finish();
  const bounds = new Three.Box3().setFromObject(scene);
  validate(machine, bounds, footprint);
  const data = await exporter.parseAsync(scene, { binary: true });
  await writeFile(join(stage, `${id}.glb`), Buffer.from(data));
  if (deliver) await copyFile(join(stage, `${id}.glb`), join(installed, `${id}.glb`));
  manifest[id] = {
    asset: `res://Assets/Equipment/Three/industrial/${id}.glb`,
    footprint,
    groups: [record.category, geometry.name],
    motion: machine.motion,
    lamp: 'StatusLamp',
  };
}
const serialized = JSON.stringify(manifest, null, 2) + '\n';
await writeFile(join(stage, 'industrial_manifest.json'), serialized, 'utf8');
if (deliver) await writeFile(join(dirname(installed), 'industrial_manifest.json'), serialized, 'utf8');
console.log(`Generated ${catalogue.size} industrial models. ${[...included].map((category) =>
  `${category}: ${[...catalogue.values()].filter((item) => item.category === category).length}`).join(', ')}.`);
