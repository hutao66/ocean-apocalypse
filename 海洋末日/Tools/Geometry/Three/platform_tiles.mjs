import { copyFile, mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BoxGeometry, Scene, Vector3 } from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { Shop, group, palette } from './life_support_geometry.mjs';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((result) => {
      this.result = result;
      this.onloadend?.();
    });
  }
};

const along = new Vector3(1, 0, 0);
const lumber = ['wood', 'wood_light', 'wood_dark'];
palette.wood_light = palette.wood.clone();
palette.wood_light.name = 'wood_light';
palette.wood_light.color.setHex(0xb8a383);
palette.wood_dark = palette.wood.clone();
palette.wood_dark.name = 'wood_dark';
palette.wood_dark.color.setHex(0x8d775b);

function plainBox(parts, material, size, center) {
  parts.add(material, new BoxGeometry(...size), center);
}

function pontoons(parts, zOffset, radius, y) {
  for (const side of [-1, 1]) {
    const z = side * zOffset;
    parts.cylinder('frame', radius, radius, 0.90, [0, y, z], along, 14);
    for (const x of [-0.18, 0.18]) {
      parts.cylinder('iron', radius + 0.004, radius + 0.004, 0.048, [x, y, z], along, 14);
    }
  }
}

function plank(parts, left, right, near, far, tone) {
  const center = (left + right) / 2;
  const z = (near + far) / 2;
  parts.box(lumber[tone], [right - left, 0.079, far - near], [center, 0.281, z], 0.006);
  for (const end of [-1, 1]) {
    const bolt = center + end * ((right - left) / 2 - 0.038);
    parts.cylinder('steel', 0.009, 0.012, 0.007, [bolt, 0.322, z], undefined, 6);
  }
}

function woodDeck(parts, widths, colors, joints) {
  pontoons(parts, 0.28, 0.144, -0.035);
  plainBox(parts, 'iron', [0.975, 0.117, 0.969], [0, 0.178, 0]);
  for (const side of [-1, 1]) {
    plainBox(parts, 'steel', [0.975, 0.055, 0.051], [0, 0.173, side * 0.463]);
  }
  let start = -0.486;
  for (const [index, width] of widths.entries()) {
    const joint = joints[index];
    if (joint === undefined) {
      plank(parts, -0.486, 0.486, start + 0.004, start + width - 0.004, colors[index]);
    } else {
      plank(parts, -0.486, joint - 0.004, start + 0.004, start + width - 0.004, colors[index]);
      plank(parts, joint + 0.004, 0.486, start + 0.004, start + width - 0.004, (colors[index] + 1) % lumber.length);
    }
    start += width;
  }
}

function steelDeck(parts) {
  pontoons(parts, 0.26, 0.145, -0.02);
  for (const side of [-1, 1]) {
    parts.box('iron', [0.969, 0.138, 0.083], [0, 0.235, side * 0.441], 0.006);
    parts.box('steel', [0.082, 0.137, 0.851], [side * 0.443, 0.235, 0], 0.006);
    for (const x of [-0.408, 0.408]) {
      parts.cylinder('iron', 0.012, 0.014, 0.007, [x, 0.306, side * 0.440], undefined, 6);
    }
  }
  for (let index = 0; index < 9; index++) {
    plainBox(parts, 'steel', [0.833, 0.043, 0.039], [0, 0.298, (index - 4) * 0.092]);
  }
  for (const x of [-0.30, -0.10, 0.10, 0.30]) {
    plainBox(parts, 'iron', [0.032, 0.039, 0.838], [x, 0.295, 0]);
  }
}

function facilityFloat(parts, assembly) {
  for (const side of [-1, 1]) {
    const z = side * 0.386;
    const waterline = -0.011;
    parts.cylinder('frame', 0.146, 0.146, 0.834, [0, waterline, z], along, 22);
    parts.cylinder('frame', 0.063, 0.146, 0.217, [0.521, waterline, z], along, 22);
    parts.cylinder('frame', 0.146, 0.063, 0.217, [-0.521, waterline, z], along, 22);
    for (const end of [-1, 1]) {
      const x = end * 0.305;
      parts.cylinder('steel', 0.151, 0.151, 0.027, [x, waterline, z], along, 22);
      parts.box('iron', [0.165, 0.114, 0.219], [x, 0.141, z]);
      parts.bolt([x, 0.214, z], 0.014);
    }
    plainBox(parts, 'rust', [0.854, 0.026, 0.173], [0, -0.129, z]);
    parts.pipe('rubber', 0.026, [-0.418, 0.025, z + side * 0.132], [0.418, 0.025, z + side * 0.132], 12);
    const guard = side * 0.463;
    parts.tube('steel', 0.016, [[-0.493, 0.268, guard], [-0.493, 0.483, guard], [-0.10, 0.483, guard], [-0.10, 0.268, guard]]);
  }
  parts.box('iron', [1.079, 0.090, 0.948], [0, 0.188, 0], 0.009);
  parts.box('steel', [1.045, 0.043, 0.919], [0, 0.251, 0], 0.008);
  for (let index = 0; index < 7; index++) {
    plainBox(parts, 'steel', [0.167, 0.021, 0.055], [0.544, 0.271, (index - 3) * 0.091]);
  }
  parts.box('amber', [0.055, 0.043, 0.674], [0.625, 0.269, 0], 0.005);
  parts.box('iron', [0.098, 0.077, 0.167], [0.56, 0.209, 0.361]);
  parts.pipe('copper', 0.034, [0.581, 0.209, 0.361], [0.650, 0.209, 0.361]);
  parts.cylinder('amber', 0.045, 0.045, 0.022, [0.625, 0.209, 0.361], along, 14);
  group(assembly, 'FacilityMount', [0, 0.272, 0]);
  group(assembly, 'ShoreSide', [0.66, 0.289, 0]);
  group(assembly, 'Coupler', [0.65, 0.209, 0.361]);
}

const models = {
  deck_wood_a: (parts) => woodDeck(parts, [0.242, 0.244, 0.242, 0.244], [0, 1, 0, 2], {}),
  deck_wood_b: (parts) => woodDeck(parts, [0.218, 0.276, 0.217, 0.261], [2, 0, 1, 0], { 1: -0.17, 3: 0.22 }),
  deck_wood_c: (parts) => woodDeck(parts, [0.169, 0.197, 0.189, 0.225, 0.192], [0, 2, 0, 1, 0], { 2: 0.06 }),
  deck_grating: steelDeck,
  facility_float: facilityFloat,
};
const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const staging = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'platform');
const runtime = join(project, 'Assets', 'Equipment', 'Three', 'starter');
const install = process.argv.includes('--install');
const exporter = new GLTFExporter();
await mkdir(staging, { recursive: true });
if (install) await mkdir(runtime, { recursive: true });
for (const [id, populate] of Object.entries(models)) {
  const scene = new Scene();
  scene.name = id;
  const assembly = group(scene, 'Assembly');
  const parts = new Shop();
  populate(parts, assembly);
  parts.finish(assembly);
  const filename = `${id}.glb`;
  const data = Buffer.from(await exporter.parseAsync(scene, { binary: true }));
  await writeFile(join(staging, filename), data);
  if (install) await copyFile(join(staging, filename), join(runtime, filename));
  console.log(`${filename} ${data.byteLength} bytes`);
}
