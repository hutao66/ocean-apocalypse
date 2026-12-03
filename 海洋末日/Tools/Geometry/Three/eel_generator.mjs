import { copyFile, mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  CylinderGeometry, Group, Mesh, MeshStandardMaterial, Object3D, Quaternion,
  Scene, TorusGeometry, Vector3,
} from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';

// Three's exporter reads binary buffers through the browser FileReader API.
globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((buffer) => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const palette = {
  'Oxidized Marine Enamel': [0x477778, 0.28, 0.68],
  'Painted Cast Iron': [0x39464a, 0.38, 0.72],
  'Brushed Steel': [0x748287, 0.52, 0.56],
  'Tarnished Copper': [0xa98964, 0.48, 0.60],
  'Ceramic Insulator': [0xc7beb0, 0.06, 0.55],
  'Circuit Amber': [0xc49143, 0.18, 0.67],
  'Gasket Rubber': [0x343d3c, 0.05, 0.81],
  'Tank Liner': [0x718a85, 0.20, 0.68],
};
const materials = new Map(Object.entries(palette).map(([name, [color, metalness, roughness]]) =>
  [name, new MeshStandardMaterial({ name, color, metalness, roughness })]));
const enamel = 'Oxidized Marine Enamel';
const iron = 'Painted Cast Iron';
const steel = 'Brushed Steel';
const copper = 'Tarnished Copper';
const ceramic = 'Ceramic Insulator';
const amber = 'Circuit Amber';
const rubber = 'Gasket Rubber';
const liner = 'Tank Liner';
const up = new Vector3(0, 1, 0);

class Assembly {
  groups = new Map();

  add(material, geometry, position) {
    const slice = geometry.index ? geometry.toNonIndexed() : geometry;
    slice.translate(...position);
    slice.deleteAttribute('uv');
    const list = this.groups.get(material) ?? [];
    list.push(slice);
    this.groups.set(material, list);
  }

  box(material, dimensions, position, bevel = 0.010) {
    this.add(material, new RoundedBoxGeometry(...dimensions, 1, bevel), position);
  }

  cylinder(material, top, bottom, height, position, axis = up, segments = 24) {
    const geometry = new CylinderGeometry(top, bottom, height, segments);
    geometry.applyQuaternion(new Quaternion().setFromUnitVectors(up, axis));
    this.add(material, geometry, position);
  }

  pipe(material, radius, from, to, segments = 14) {
    const start = new Vector3(...from);
    const end = new Vector3(...to);
    const axis = end.clone().sub(start);
    const height = axis.length();
    this.cylinder(material, radius, radius, height, start.lerp(end, 0.5).toArray(), axis.normalize(), segments);
  }

  torus(material, major, minor, position, normal) {
    const geometry = new TorusGeometry(major, minor, 8, 32);
    geometry.applyQuaternion(new Quaternion().setFromUnitVectors(new Vector3(0, 0, 1), normal));
    this.add(material, geometry, position);
  }

  bolt(position) {
    this.cylinder(steel, 0.015, 0.018, 0.012, position, up, 6);
  }

  finish(parent) {
    for (const [name, parts] of this.groups) {
      const geometry = mergeVertices(mergeGeometries(parts));
      const mesh = new Mesh(geometry, materials.get(name));
      mesh.name = name;
      parent.add(mesh);
    }
  }
}

function anchor(parent, name, position) {
  const marker = new Object3D();
  marker.name = name;
  marker.position.set(...position);
  parent.add(marker);
}

const scene = new Scene();
scene.name = 'Electric Eel Generator';
const structure = new Group();
structure.name = 'GeneratorHousing';
scene.add(structure);
const fixed = new Assembly();

fixed.box(iron, [1.80, 0.090, 1.70], [0, 0.078, 0]);
for (const x of [-0.76, 0.76]) {
  for (const z of [-0.62, 0.62]) {
    fixed.box(steel, [0.18, 0.071, 0.19], [x, 0.036, z]);
    fixed.bolt([x, 0.140, z]);
  }
  fixed.box(steel, [0.066, 0.039, 1.54], [x, 0.139, 0], 0.006);
}
for (const z of [-0.61, 0.61]) {
  fixed.box(enamel, [1.41, 0.047, 0.075], [-0.17, 0.155, z]);
}

const tankX = -0.20;
const tankHalfWidth = 0.63;
const tankHalfDepth = 0.59;
const tankTop = 0.70;
const tankBottom = 0.235;
fixed.box(enamel, [1.32, 0.122, 1.22], [tankX, 0.208, 0], 0.056);
fixed.box(liner, [1.22, 0.021, 1.15], [tankX, 0.274, 0], 0.046);
for (const side of [-1, 1]) {
  const x = tankX + side * tankHalfWidth;
  const z = side * tankHalfDepth;
  fixed.box(enamel, [1.27, 0.15, 0.065], [tankX, 0.29, z], 0.030);
  fixed.box(enamel, [0.071, 0.15, 1.19], [x, 0.29, 0], 0.031);
  if (side < 0) fixed.box(enamel, [1.22, 0.28, 0.069], [tankX, 0.47, z], 0.031);
  fixed.box(steel, [0.089, 0.087, 0.098], [x, 0.30, z], 0.018);
  fixed.bolt([x, 0.359, z]);
  const electrodeX = x - side * 0.058;
  fixed.pipe(copper, 0.019, [electrodeX, 0.279, -0.43], [electrodeX, 0.679, -0.43]);
  fixed.cylinder(ceramic, 0.031, 0.039, 0.084, [electrodeX, 0.627, -0.43], up, 18);
  for (const y of [0.597, 0.632, 0.667]) {
    fixed.cylinder(ceramic, 0.044, 0.044, 0.012, [electrodeX, y, -0.43], up, 18);
  }
  fixed.cylinder(copper, 0.026, 0.026, 0.026, [electrodeX, 0.689, -0.43], up, 18);
}
for (const x of [-0.59, -0.395, -0.20, -0.005, 0.191]) {
  fixed.cylinder(ceramic, 0.037, 0.045, 0.059, [x, 0.685, -0.491], up, 16);
  fixed.pipe(copper, 0.014, [x, 0.704, -0.487], [x, 0.727, -0.585]);
}
fixed.box(steel, [1.08, 0.032, 0.092], [tankX, 0.724, -0.557]);
fixed.box(amber, [0.15, 0.016, 0.035], [-0.57, 0.748, -0.557], 0.004);
fixed.box(amber, [0.15, 0.016, 0.035], [0.17, 0.748, -0.557], 0.004);
for (const x of [-0.66, -0.27, 0.12]) {
  fixed.cylinder(liner, 0.095, 0.104, 0.019, [x, 0.288, -0.22], up, 14);
  fixed.cylinder(ceramic, 0.028, 0.031, 0.035, [x, 0.30, -0.22], up, 12);
}

const regulatorX = 0.67;
fixed.box(iron, [0.36, 0.092, 0.56], [regulatorX, 0.169, 0]);
fixed.box(enamel, [0.34, 0.469, 0.51], [regulatorX, 0.412, 0]);
fixed.box(steel, [0.328, 0.026, 0.48], [regulatorX, 0.662, 0]);
fixed.box(iron, [0.277, 0.384, 0.031], [regulatorX, 0.410, 0.265], 0.009);
for (const x of [0.568, 0.772]) {
  fixed.box(steel, [0.022, 0.335, 0.015], [x, 0.413, 0.285], 0.003);
}
for (let index = 0; index < 5; index += 1) {
  fixed.box(steel, [0.152, 0.012, 0.017], [regulatorX, 0.265 + index * 0.023, 0.285], 0.002);
}
const back = new Vector3(0, 0, 1);
fixed.cylinder(iron, 0.096, 0.096, 0.030, [regulatorX, 0.507, 0.291], back);
fixed.torus(steel, 0.079, 0.011, [regulatorX, 0.507, 0.312], back);
fixed.cylinder(ceramic, 0.071, 0.071, 0.009, [regulatorX, 0.507, 0.313], back);
for (const angle of [-0.84, -0.42, 0, 0.42, 0.84]) {
  const u = Math.sin(angle);
  const v = Math.cos(angle);
  fixed.pipe(iron, 0.0034, [regulatorX + u * 0.057, 0.507 + v * 0.057, 0.320],
    [regulatorX + u * 0.066, 0.507 + v * 0.066, 0.320], 6);
}

const relayY = 0.76;
fixed.box(iron, [0.277, 0.064, 0.38], [regulatorX, 0.699, 0]);
fixed.cylinder(steel, 0.075, 0.075, 0.26, [regulatorX, relayY, 0], back);
fixed.torus(iron, 0.088, 0.011, [regulatorX, relayY, 0.118], back);
for (const z of [-0.06, 0.0, 0.06]) {
  fixed.torus(iron, 0.076, 0.005, [regulatorX, relayY, z], back);
}
fixed.pipe(rubber, 0.018, [0.372, 0.69, -0.43], [0.560, 0.69, -0.43]);
fixed.pipe(rubber, 0.018, [0.560, 0.69, -0.43], [0.560, 0.57, -0.25]);
fixed.cylinder(copper, 0.031, 0.031, 0.031, [0.560, 0.57, -0.25], back, 18);
fixed.pipe(copper, 0.024, [-0.78, 0.321, -0.56], [-0.78, 0.321, -0.706]);
fixed.cylinder(steel, 0.038, 0.038, 0.028, [-0.78, 0.321, -0.702], back, 18);
fixed.finish(structure);

const rotor = new Group();
rotor.name = 'GeneratorRotor';
rotor.position.set(regulatorX, relayY, 0.147);
structure.add(rotor);
const moving = new Assembly();
moving.cylinder(copper, 0.026, 0.026, 0.045, [0, 0, 0], back, 18);
moving.torus(iron, 0.073, 0.008, [0, 0, 0], back);
for (let blade = 0; blade < 6; blade += 1) {
  const angle = blade * Math.PI / 3;
  moving.pipe(steel, 0.007, [Math.cos(angle) * 0.022, Math.sin(angle) * 0.022, 0],
    [Math.cos(angle + 0.24) * 0.067, Math.sin(angle + 0.24) * 0.067, 0], 8);
}
moving.finish(rotor);

anchor(structure, 'TankGlassCenter', [tankX, (tankTop + tankBottom) / 2, 0]);
anchor(structure, 'TankGlassCorner', [tankX + tankHalfWidth, tankTop, tankHalfDepth]);
anchor(structure, 'WaterSurfaceCenter', [tankX, 0.545, 0]);
anchor(structure, 'EelSwimCenter', [tankX, 0.395, 0]);
anchor(structure, 'VoltmeterPivot', [regulatorX, 0.507, 0.324]);
anchor(structure, 'StatusLamp', [regulatorX, 0.886, -0.089]);

const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const staged = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'eel_generator.glb');
const destination = join(project, 'Assets', 'Equipment', 'eel_generator.glb');
const result = await new GLTFExporter().parseAsync(scene, { binary: true });
await mkdir(dirname(staged), { recursive: true });
await writeFile(staged, Buffer.from(result));
if (process.argv.includes('--install')) {
  await copyFile(staged, destination);
}
console.log(`Built ${staged} (${result.byteLength} bytes)`);
