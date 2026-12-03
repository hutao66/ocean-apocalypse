import { copyFile, mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  BufferGeometry, DoubleSide, Float32BufferAttribute, Mesh, MeshStandardMaterial, Scene, Vector3,
} from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { Shop, group } from './life_support_geometry.mjs';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((result) => {
      this.result = result;
      this.onloadend?.();
    });
  }
};

const up = new Vector3(0, 1, 0);

function windFlag(shop, parent) {
  shop.box('iron', [0.30, 0.060, 0.31], [-0.23, 0.032, 0], 0.009);
  shop.cylinder('steel', 0.020, 0.037, 1.12, [-0.23, 0.61, 0], up, 18);
  shop.cylinder('copper', 0.037, 0.037, 0.028, [-0.23, 1.185, 0], up, 18);
  shop.cylinder('iron', 0.053, 0.061, 0.121, [-0.23, 0.11, 0], up, 18);
  for (const z of [-0.116, 0.116]) for (const x of [-0.337, -0.13]) {
    shop.bolt([x, 0.068, z], 0.012);
  }
  shop.pipe('copper', 0.007, [-0.21, 0.34, 0.006], [-0.21, 1.148, 0.006], 9);
  const bands = [0xd4bb8e, 0xa35343, 0xd4bb8e];
  const point = (u, v) => [-0.209 + u * 0.594, 1.128 - 0.029 * u - v * (0.29 - 0.12 * u), 0.034 + u * 0.060 * Math.sin(u * 7.0) + v * 0.007];
  const pennant = group(parent, 'SignalCanvas');
  for (const [band, color] of bands.entries()) {
    const positions = [];
    const top = band / bands.length;
    const end = (band + 1) / bands.length;
    for (let section = 0; section < 10; section += 1) {
      const near = section / 10;
      const far = (section + 1) / 10;
      const vertices = [point(near, top), point(near, end), point(far, end),
        point(near, top), point(far, end), point(far, top)];
      for (const vertex of vertices) positions.push(...vertex);
    }
    const canvas = new BufferGeometry();
    canvas.setAttribute('position', new Float32BufferAttribute(positions, 3));
    canvas.computeVertexNormals();
    const fabric = new MeshStandardMaterial({ color, side: DoubleSide, roughness: 0.94 });
    pennant.add(new Mesh(canvas, fabric));
  }
}

function deckBench(shop) {
  for (const x of [-0.32, 0.32]) {
    shop.box('iron', [0.102, 0.032, 0.456], [x, 0.026, 0], 0.006);
    shop.tube('steel', 0.024, [[x, 0.041, -0.19], [x, 0.338, -0.14], [x, 0.36, 0.15], [x, 0.036, 0.19]]);
    shop.pipe('frame', 0.019, [x, 0.29, -0.125], [x, 0.60, -0.198]);
    for (const z of [-0.18, 0.18]) shop.bolt([x, 0.054, z], 0.012);
  }
  for (const [index, z] of [-0.131, -0.046, 0.039, 0.124].entries()) {
    shop.box(index % 2 === 0 ? 'wood' : 'pale', [0.88, 0.044, 0.074], [0, 0.36, z], 0.009);
    for (const x of [-0.321, 0.321]) shop.bolt([x, 0.385, z], 0.008);
  }
  for (const [index, y] of [0.464, 0.540, 0.616].entries()) {
    shop.box(index === 1 ? 'pale' : 'wood', [0.87, 0.061, 0.040], [0, y, -0.197], 0.006);
  }
}

function channelLight(shop, parent) {
  shop.box('iron', [0.33, 0.046, 0.29], [0, 0.024, 0], 0.008);
  for (const x of [-0.123, 0.123]) for (const z of [-0.093, 0.093]) shop.bolt([x, 0.053, z], 0.011);
  shop.cylinder('frame', 0.062, 0.090, 0.45, [0, 0.254, 0], up, 18);
  shop.cylinder('steel', 0.084, 0.085, 0.055, [0, 0.48, 0], up, 20);
  shop.cylinder('glass', 0.102, 0.104, 0.146, [0, 0.603, 0], up, 26);
  shop.cylinder('iron', 0.115, 0.119, 0.039, [0, 0.518, 0], up, 26);
  shop.cylinder('frame', 0.072, 0.134, 0.058, [0, 0.700, 0], up, 26);
  for (let index = 0; index < 5; index += 1) {
    const angle = index * Math.PI * 2 / 5;
    const x = Math.cos(angle) * 0.112;
    const z = Math.sin(angle) * 0.112;
    shop.pipe('steel', 0.010, [x, 0.523, z], [x * 0.91, 0.686, z * 0.91], 9);
  }
  shop.torus('copper', 0.086, 0.006, [0, 0.626, 0], up);
  const paint = new Shop();
  paint.cylinder('amber', 0.047, 0.052, 0.112, [0, 0, 0], up, 22);
  const housing = group(parent, 'NavigationLantern', [0, 0.602, 0]);
  paint.finish(housing);
  const lens = housing.children[0];
  lens.material = lens.material.clone();
  lens.material.emissive.setHex(0xe6a04b);
  lens.material.emissiveIntensity = 0.95;
}

const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const staged = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'decor');
const installed = join(project, 'Assets', 'Equipment', 'Three', 'decor');
const install = process.argv.includes('--install');
const exporter = new GLTFExporter();
await mkdir(staged, { recursive: true });
if (install) await mkdir(installed, { recursive: true });
for (const [id, build] of Object.entries({ wind_flag: windFlag, deck_bench: deckBench, channel_light: channelLight })) {
  const scene = new Scene();
  scene.name = id;
  const model = group(scene, 'Decoration');
  const shop = new Shop();
  build(shop, model);
  shop.finish(model);
  const filename = `${id}.glb`;
  const data = Buffer.from(await exporter.parseAsync(scene, { binary: true }));
  await writeFile(join(staged, filename), data);
  if (install) await copyFile(join(staged, filename), join(installed, filename));
  console.log(`${filename} ${data.byteLength} bytes`);
}
