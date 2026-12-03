import { copyFile, mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Quaternion, Scene, Vector3 } from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { Shop, group, skid } from './life_support_geometry.mjs';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((result) => {
      this.result = result;
      this.onloadend?.();
    });
  }
};

const scene = new Scene();
scene.name = 'crew_canteen';
const assembly = group(scene, 'Assembly');
const shop = new Shop();
const up = new Vector3(0, 1, 0);
const roofPitch = new Quaternion().setFromAxisAngle(new Vector3(1, 0, 0), 0.11);
skid(shop, 1.79, 1.70);
shop.box('iron', [1.74, 0.07, 1.64], [0, 0.161, 0], 0.014);
shop.plates('wood', [0, 0.218, 0], 1.62, 1.56, 10, 'pale');
for (const x of [-0.745, 0.745]) {
  for (const z of [-0.63, 0.59]) {
    shop.box('frame', [0.065, 1.19, 0.065], [x, 0.832, z], 0.008);
    shop.box('steel', [0.101, 0.028, 0.101], [x, 0.249, z], 0.005);
    shop.bolt([x + 0.026, 0.271, z + 0.026], 0.010);
  }
}
shop.box('iron', [1.65, 0.065, 0.06], [0, 1.39, -0.63]);
shop.box('iron', [1.65, 0.065, 0.06], [0, 1.25, 0.62]);
for (let rib = 0; rib < 9; rib++) {
  const x = (rib - 4) * 0.181;
  shop.box(rib % 3 === 0 ? 'blue' : 'frame', [0.179, 0.032, 1.42], [x, 1.365, 0], 0.005, roofPitch);
  shop.box('steel', [0.012, 0.028, 1.42], [x - 0.082, 1.379, 0], 0.003, roofPitch);
}
shop.box('iron', [1.61, 0.047, 0.045], [0, 1.281, 0.705]);
shop.box('pale', [1.45, 0.45, 0.044], [0, 0.45, -0.606]);
shop.box('glass', [1.43, 0.42, 0.028], [0, 0.947, -0.606]);
for (const x of [-0.72, -0.244, 0.244, 0.72]) {
  shop.box('steel', [0.04, 0.48, 0.045], [x, 0.945, -0.596]);
}
shop.box('steel', [1.46, 0.043, 0.055], [0, 0.726, -0.606]);

shop.box('blue', [0.45, 0.58, 0.92], [-0.448, 0.535, -0.015], 0.014);
shop.box('pale', [0.47, 0.057, 0.97], [-0.448, 0.845, -0.015]);
shop.box('iron', [0.039, 0.37, 0.80], [-0.215, 0.544, -0.015]);
for (const z of [-0.31, -0.083, 0.148, 0.37]) {
  shop.box('steel', [0.182, 0.020, 0.158], [-0.40, 0.883, z], 0.008);
  shop.cylinder('pale', 0.057, 0.061, 0.026, [-0.40, 0.907, z], up, 18);
  shop.cylinder(z > 0 ? 'amber' : 'green', 0.040, 0.049, 0.019, [-0.40, 0.927, z], up, 19);
}
shop.box('iron', [0.32, 0.27, 0.13], [-0.42, 1.16, -0.532]);
shop.box('pale', [0.274, 0.187, 0.021], [-0.42, 1.163, -0.454]);
for (const y of [1.11, 1.15, 1.19, 1.23]) {
  shop.box('frame', [0.207, 0.007, 0.014], [-0.42, y, -0.441], 0.002);
}

for (const z of [-0.36, 0.34]) {
  shop.box('wood', [0.62, 0.044, 0.33], [0.392, 0.688, z]);
  shop.box('iron', [0.094, 0.449, 0.103], [0.392, 0.447, z]);
  shop.box('steel', [0.181, 0.038, 0.175], [0.392, 0.242, z]);
  for (const x of [0.137, 0.635]) {
    shop.box('wood', [0.087, 0.036, 0.31], [x, 0.46, z]);
    shop.box('iron', [0.049, 0.195, 0.048], [x, 0.345, z]);
  }
  shop.cylinder('steel', 0.033, 0.035, 0.052, [0.43, 0.735, z], up, 14);
}
shop.box('amber', [0.46, 0.139, 0.023], [0.25, 1.355, 0.705], 0.004);
shop.torus('iron', 0.036, 0.004, [0.25, 1.354, 0.721]);
shop.pipe('iron', 0.005, [0.215, 1.366, 0.721], [0.285, 1.366, 0.721], 7);
shop.finish(assembly);

const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const staged = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'crew_canteen.glb');
const installed = join(project, 'Assets', 'Equipment', 'Three', 'starter', 'crew_canteen.glb');
await mkdir(dirname(staged), { recursive: true });
const data = Buffer.from(await new GLTFExporter().parseAsync(scene, { binary: true }));
await writeFile(staged, data);
if (process.argv.includes('--install')) {
  await mkdir(dirname(installed), { recursive: true });
  await copyFile(staged, installed);
}
console.log(`Crew canteen generated (${data.byteLength} bytes).`);
