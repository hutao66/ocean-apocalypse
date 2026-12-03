import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Scene, Vector3, Quaternion } from 'three';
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

const X = new Vector3(1, 0, 0);
const Y = new Vector3(0, 1, 0);
const Z = new Vector3(0, 0, 1);
const TAU = Math.PI * 2;
const CHASSIS = [0.005, 0.693, 0.419];

class Assembly {
  constructor(id, populate) {
    this.scene = new Scene();
    this.scene.name = id;
    this.root = group(this.scene, 'Sections');
    populate(this);
  }

  section(name, populate) {
    const model = new Shop();
    populate(model);
    model.finish(group(this.root, name));
  }
}

function wheel(shop, radius, count, color = 'amber', crank = false) {
  shop.torus(color, radius, 0.013, [0, 0, 0], X);
  shop.cylinder('iron', radius * 0.25, radius * 0.26, 0.055, [0, 0, 0], X, 18);
  for (let index = 0; index < count; index++) {
    const angle = index * TAU / count;
    const ray = [0, Math.cos(angle) * radius, Math.sin(angle) * radius];
    shop.pipe('steel', 0.010, [0, 0, 0], ray);
  }
  if (crank) {
    shop.pipe('steel', 0.013, [0, radius * 0.85, 0], [-0.111, radius * 0.85, 0]);
    shop.cylinder('rubber', 0.022, 0.022, 0.065, [-0.096, radius * 0.85, 0], X);
  }
}

function gear(shop, radius, count, color, input = false) {
  shop.cylinder(color, radius * 0.86, radius * 0.86, 0.047, [0, 0, 0], X, 28);
  shop.cylinder('iron', radius * 0.35, radius * 0.35, 0.058, [0, 0, 0], X);
  for (let index = 0; index < count; index++) {
    const angle = index * TAU / count;
    const at = [0, Math.cos(angle) * radius * 0.94, Math.sin(angle) * radius * 0.94];
    shop.box(color, [0.047, 0.023, 0.021], at, 0.003, new Quaternion().setFromAxisAngle(X, angle));
  }
  if (input) {
    shop.pipe('steel', 0.014, [0.026, 0, 0], [0.066, 0, 0.061]);
    shop.pipe('rubber', 0.015, [0.066, 0, 0.061], [0.110, 0, 0.061]);
  }
}

function hull(asset) {
  asset.section('Hull', (s) => {
    s.box('iron', [1.99, 0.100, 1.47], [0, 0.246, 0], 0.014);
    s.box('frame', [1.95, 0.035, 1.43], [0, 0.306, 0], 0.010);
    s.plates('steel', [0, 0.340, 0.047], 1.78, 0.263, 16, 'frame');
    s.box('amber', [0.21, 0.025, 0.31], [0.87, 0.340, -0.012]);
    for (const side of [-1, 1]) {
      const rail = side * 0.753;
      for (const x of [-0.87, -0.30, 0.30, 0.87]) {
        s.pipe('steel', 0.021, [x, 0.303, rail], [x, 0.691, rail]);
        s.cylinder('iron', 0.029, 0.034, 0.033, [x, 0.316, rail]);
        s.bolt([x + 0.052, 0.323, rail * 0.95], 0.012);
      }
      for (const y of [0.50, 0.689]) s.pipe('steel', 0.019, [-0.89, y, rail], [0.89, y, rail]);
    }
  });
  asset.section('Pontoons', (s) => {
    for (const side of [-1, 1]) {
      const z = side * 0.565;
      s.cylinder('frame', 0.211, 0.211, 1.54, [0, 0.007, z], X, 32);
      s.cylinder('frame', 0.078, 0.211, 0.254, [0.894, 0.007, z], X, 28);
      s.cylinder('frame', 0.211, 0.078, 0.254, [-0.894, 0.007, z], X, 28);
      s.box('rust', [1.52, 0.044, 0.303], [0, -0.138, z]);
      s.box('pale', [0.53, 0.036, 0.029], [-0.36, 0.112, z + side * 0.179]);
      s.box('amber', [0.18, 0.034, 0.030], [0.465, 0.111, z + side * 0.179]);
      for (const x of [-0.55, 0.55]) {
        s.torus('iron', 0.213, 0.019, [x, 0.007, z], X);
        s.box('iron', [0.18, 0.178, 0.31], [x, 0.161, z]);
        s.box('steel', [0.215, 0.040, 0.31], [x, 0.233, z]);
        s.bolt([x, 0.257, z], 0.022);
      }
      for (const x of [-0.65, 0.06, 0.65]) s.pipe('rubber', 0.048, [x, -0.07, side * 0.803], [x, 0.215, side * 0.803]);
    }
  });
  asset.section('DeckFeet', (s) => {
    for (const z of [-0.565, 0.565]) for (const x of [-0.56, 0.56]) {
      s.box('steel', [0.24, 0.042, 0.26], [x, 0.036, z]);
      s.box('iron', [0.12, 0.16, 0.15], [x, 0.13, z]);
      for (const side of [-1, 1]) s.bolt([x + side * 0.084, 0.068, z + 0.074], 0.015);
    }
  });
}

function mountIntake(s) {
  s.cylinder('blue', 0.115, 0.136, 0.395, [0, 0.526, 0], Y, 28);
  s.cylinder('pale', 0.104, 0.127, 0.058, [0, 0.741, 0], Y, 28);
  s.cylinder('steel', 0.141, 0.141, 0.032, [0, 0.362, 0]);
  s.pipe('iron', 0.051, [0, -0.19, 0], [0, 0.355, 0]);
  s.tube('copper', 0.028, [[0, 0.551, -0.066], [0, 0.551, -0.165], [0.219, 0.551, -0.165]]);
  for (let bolt = 0; bolt < 6; bolt++) {
    const angle = bolt * TAU / 6;
    s.bolt([Math.cos(angle) * 0.086, 0.776, Math.sin(angle) * 0.086], 0.012);
  }
}

function intakeTip(s, type) {
  const shape = {
    intake: [0.084, 0.086, 0.16, 'steel', 3], intake_screen: [0.121, 0.127, 0.16, 'steel', 5],
    intake_wide: [0.113, 0.17, 0.18, 'blue', 2], intake_polymer: [0.080, 0.097, 0.13, 'teal', 2],
  }[type];
  const [top, bottom, height, metal, rings] = shape;
  s.cylinder(metal, top, bottom, height, [0, -0.229, 0], Y, 28);
  for (let index = 0; index < rings; index++) {
    const fraction = (index + 1) / (rings + 1);
    s.torus('iron', bottom + (top - bottom) * fraction, 0.006, [0, -0.229 + height * (fraction - 0.5), 0], Y);
  }
}

function membrane(s, type) {
  const profile = {
    filter: [[0.506, 0.734], [-0.525, -0.307], 0.083, 'teal'],
    filter_cartridge: [[0.60], [-0.423], 0.126, 'blue'],
    filter_parallel: [[0.613], [-0.523, -0.265], 0.103, 'teal'],
    filter_pressure: [[0.490, 0.711, 0.923], [-0.463], 0.084, 'frame'],
  }[type];
  const [levels, banks, radius, paint] = profile;
  for (const x of [-0.535, 0.535]) {
    for (const z of [-0.644, -0.205]) {
      s.box('pale', [0.057, 0.60, 0.064], [x, 0.653, z]);
      s.box('steel', [0.111, 0.046, 0.11], [x, 0.36, z]);
      s.bolt([x, 0.391, z], 0.014);
    }
    s.pipe('steel', 0.022, [x, 0.46, -0.64], [x, 0.46, -0.21]);
  }
  for (const level of levels) {
    for (const z of banks) {
      s.cylinder(paint, radius, radius, 1.024, [0, level, z], X, 30);
      for (const side of [-1, 1]) {
        s.cylinder('pale', radius + 0.012, radius + 0.012, 0.049, [side * 0.497, level, z], X, 28);
        s.torus('steel', radius + 0.001, 0.006, [side * 0.428, level, z], X);
        s.cylinder('copper', radius * 0.36, radius * 0.41, 0.069, [side * 0.563, level, z], X);
      }
      s.pipe('copper', 0.022, [0.58, level, z], [0.652, level, z]);
      s.pipe('blue', 0.028, [0.652, level, z], [0.652, level, -0.20]);
    }
  }
  s.tube('blue', 0.031, [[0.652, levels.at(-1), -0.20], [0.652, 0.382, -0.20], [0.652, 0.382, 0], [0.876, 0.382, 0]]);
}

function gauge(s, radius = 0.041) {
  s.cylinder('iron', radius, radius, 0.020, [0, 0, 0], Z);
  s.cylinder('pale', radius * 0.84, radius * 0.84, 0.010, [0, 0, 0.013], Z);
  for (const angle of [-1.10, -0.55, 0, 0.55, 1.10]) {
    const x = Math.sin(angle);
    const y = Math.cos(angle);
    s.pipe('iron', 0.0012, [x * radius * 0.64, y * radius * 0.64, 0.019], [x * radius * 0.75, y * radius * 0.75, 0.019]);
  }
}

function needle(s, radius = 0.041) {
  s.box('rust', [0.004, radius * 0.71, 0.004], [0, radius * 0.28, 0], 0.001);
}

function pump(asset) {
  asset.section('Skid', (s) => {
    s.box('iron', [0.87, 0.064, 0.47], [0.31, 0.358, 0.426]);
    s.tube('copper', 0.032, [[0.074, 0.468, 0.490], [0.074, 0.468, 0.616], [-0.631, 0.468, 0.616], [-0.631, 0.468, -0.142]]);
  });
  asset.section('PistonCase', (s) => {
    s.cylinder('teal', 0.075, 0.081, 0.16, [0.076, 0.437, CHASSIS[2]]);
    s.cylinder('iron', 0.084, 0.087, 0.034, [0.076, 0.509, CHASSIS[2]]);
    s.torus('steel', 0.082, 0.005, [0.076, 0.520, CHASSIS[2]], Y);
  });
  asset.section('Crank', (s) => {
    wheel(s, 0.133, 5);
    s.pipe('steel', 0.020, [0.006, 0.075, 0], [0.085, 0.075, 0]);
    s.cylinder('copper', 0.026, 0.026, 0.025, [0.074, 0.075, 0], X);
  });
  asset.section('Piston', (s) => s.cylinder('steel', 0.028, 0.030, 0.11, [0, 0, 0]));
  asset.section('ConnectingRod', (s) => s.cylinder('steel', 0.010, 0.010, 1.0, [0, 0, 0], Y, 14));
  asset.section('Gauge', gauge);
  asset.section('Needle', needle);
  asset.section('Controls', (s) => {
    s.box('pale', [0.340, 0.451, 0.341], [0, 0.595, 0], 0.014);
    s.box('steel', [0.315, 0.407, 0.038], [0, 0.602, 0.178]);
    s.box('iron', [0.150, 0.106, 0.027], [0.01, 0.667, 0.204]);
    s.box('blue', [0.116, 0.065, 0.014], [0.01, 0.668, 0.221]);
    s.box('rubber', [0.023, 0.117, 0.035], [0.111, 0.565, 0.208]);
    for (let index = 0; index < 4; index++) s.box('iron', [0.145, 0.011, 0.010], [-0.015, 0.496 + index * 0.024, 0.204], 0.002);
    for (const x of [-0.135, 0.135]) s.bolt([x, 0.770, 0.207], 0.010, Z);
  });
  asset.section('StatusLamp', (s) => s.cylinder('lamp', 0.035, 0.038, 0.023, [-0.094, 0.835, -0.070], Y, 18));
}

function directDrive(asset) {
  asset.section('Housing', (s) => {
    s.box('iron', [0.68, 0.064, 0.40], [-0.45, 0.359, 0.426]);
    s.box('steel', [0.41, 0.106, 0.28], [-0.401, 0.43, 0.419]);
    s.cylinder('blue', 0.111, 0.128, 0.455, [-0.39, CHASSIS[1], CHASSIS[2]], X, 28);
    for (let fin = 0; fin < 7; fin++) s.torus('blue', 0.125, 0.010, [-0.579 + fin * 0.053, CHASSIS[1], CHASSIS[2]], X);
    s.pipe('steel', 0.043, [-0.163, CHASSIS[1], CHASSIS[2]], [-0.043, CHASSIS[1], CHASSIS[2]]);
  });
  asset.section('Handwheel', (s) => wheel(s, 0.140, 5, 'amber', true));
}

function reduction(asset) {
  asset.section('Housing', (s) => {
    s.box('iron', [0.64, 0.066, 0.41], [-0.438, 0.36, 0.516]);
    s.box('blue', [0.080, 0.400, 0.402], [-0.425, 0.609, 0.515]);
    for (const z of [0.329, 0.702]) {
      s.tube('steel', 0.018, [[-0.40, 0.40, z], [-0.40, 0.80, z], [-0.264, 0.80, z]]);
      s.bolt([-0.405, 0.827, z], 0.014);
    }
    s.pipe('steel', 0.037, [-0.354, CHASSIS[1], CHASSIS[2]], [-0.04, CHASSIS[1], CHASSIS[2]]);
  });
  asset.section('OutputGear', (s) => gear(s, 0.122, 16, 'amber'));
  asset.section('InputGear', (s) => gear(s, 0.074, 10, 'steel', true));
}

function outletBase(asset) {
  asset.section('Body', (s) => {
    s.tube('blue', 0.023, [[0.662, 0.445, -0.31], [0.735, 0.445, -0.31], [0.735, 0.445, -0.42]]);
    s.cylinder('copper', 0.039, 0.046, 0.084, [0.735, 0.47, -0.31], Y, 18);
    s.tube('copper', 0.034, [[-0.81, 0.443, -0.50], [-0.81, 0.443, -0.71], [-0.81, -0.045, -0.71]]);
  });
  asset.section('Valve', (s) => {
    s.pipe('amber', 0.013, [-0.057, 0, 0], [0.057, 0, 0]);
    s.cylinder('iron', 0.025, 0.030, 0.019, [0, 0.006, 0]);
  });
}

function docking(asset) {
  asset.section('Body', (s) => {
    s.box('iron', [0.22, 0.137, 0.365], [0.025, 0, 0]);
    s.pipe('blue', 0.056, [-0.039, 0, 0], [0.165, 0, 0]);
    for (const z of [-0.137, 0.137]) s.bolt([0.018, 0.082, z], 0.014);
  });
  asset.section('Coupling', (s) => {
    s.pipe('steel', 0.044, [-0.028, 0, 0], [0.122, 0, 0]);
    s.cylinder('amber', 0.069, 0.069, 0.041, [0.099, 0, 0], X, 18);
    s.torus('rubber', 0.047, 0.006, [0.122, 0, 0], X);
  });
  for (const [name, side] of [['PortClamp', -1], ['StarboardClamp', 1]]) {
    asset.section(name, (s) => {
      s.cylinder('amber', 0.042, 0.046, 0.079, [0, 0, 0], Y, 18);
      s.pipe('amber', 0.028, [0, 0, 0], [0.233, 0.013, 0]);
      s.pipe('steel', 0.023, [0.233, 0.013, 0], [0.252, 0.013, -side * 0.056]);
      s.box('rubber', [0.043, 0.082, 0.083], [0.239, -0.004, -side * 0.058], 0.007);
    });
  }
}

function alternatePump(asset, id) {
  const count = { pump_rotary: 1, pump_twin: 2, pump_triplex: 3 }[id];
  asset.section('Body', (s) => {
    s.box('steel', [0.13 + count * 0.12, 0.070, 0.195], [0.23 + 0.070 * (count - 1), 0.413, 0.365]);
    for (let index = 0; index < count; index++) {
      const x = 0.23 + 0.14 * index;
      s.cylinder(id === 'pump_triplex' ? 'frame' : 'blue', 0.061, 0.073, 0.174, [x, 0.526, 0.365], Y, 24);
      s.torus('steel', 0.062, 0.008, [x, 0.586, 0.365], Y);
      s.pipe('copper', 0.017, [x, 0.52, 0.305], [x, 0.52, 0.219]);
    }
  });
  if (id === 'pump_rotary') {
    asset.section('Rotor', (s) => wheel(s, 0.078, 4));
  } else {
    asset.section('Piston', (s) => {
      s.cylinder('steel', 0.021, 0.022, 0.157, [0, 0, 0], Y, 18);
      s.cylinder('copper', 0.029, 0.026, 0.023, [0, 0.076, 0], Y, 18);
    });
  }
}

function outletVariant(s, id) {
  const count = { outlet_drain: 2, outlet_nonreturn: 1, outlet_manifold: 4 }[id];
  s.pipe('copper', 0.023, [-0.81, 0.531, -0.41], [-0.70 + count * 0.060, 0.531, -0.41]);
  for (let index = 0; index < count; index++) {
    const x = -0.77 + index * 0.075;
    s.pipe('steel', 0.016, [x, 0.531, -0.41], [x, 0.531, -0.502]);
    s.cylinder('copper', 0.020, 0.023, 0.021, [x, 0.531, -0.507], Z);
  }
  if (id === 'outlet_nonreturn') s.box('amber', [0.10, 0.08, 0.077], [-0.68, 0.532, -0.41]);
}

function connectionVariant(s, id) {
  const material = id === 'connection_rigid' ? 'steel' : 'blue';
  s.pipe(material, 0.060, [0.753, 0.392, 0], [0.904, 0.392, 0]);
  const count = id === 'connection_reinforced' ? 5 : 2;
  for (let index = 0; index < count; index++) {
    const x = 0.759 + index * 0.140 / (count - 1);
    s.torus(id === 'connection_quick' ? 'amber' : 'steel', 0.061, 0.009, [x, 0.392, 0], X);
  }
}

function brace(s, id) {
  for (const side of [-1, 1]) {
    const z = side * 0.579;
    const rotation = new Quaternion().setFromAxisAngle(Y, id === 'brace_cross' ? side * 0.26 : 0);
    s.box(id === 'brace_rubber' ? 'rubber' : 'amber', [1.35, 0.036, 0.071], [0.036, 0.345, z], 0.006, rotation);
    for (const x of [-0.50, 0.60]) s.bolt([x, 0.378, id === 'brace_cross' ? z + side * x * 0.25 : z], 0.014);
  }
}

function instrument(s, id) {
  s.box('iron', [0.257, 0.151, 0.065], [0.4, 0.96, -0.22]);
  if (id === 'instrument_level') {
    s.box('glass', [0.123, 0.090, 0.010], [0.391, 0.958, -0.181]);
    s.box('amber', [0.022, 0.047, 0.011], [0.462, 0.971, -0.181]);
  } else {
    const positions = id === 'instrument_gauge' ? [0.374] : [0.34, 0.451];
    for (const x of positions) {
      s.cylinder('pale', 0.037, 0.037, 0.011, [x, 0.964, -0.177], Z);
      s.torus('steel', 0.038, 0.0045, [x, 0.964, -0.168], Z);
      s.pipe('rust', 0.003, [x, 0.964, -0.166], [x + 0.012, 0.988, -0.166]);
    }
  }
}

const modelers = {
  hull, intake_body: (a) => a.section('Body', mountIntake), pump, drive: directDrive,
  drive_reduction: reduction, outlet: outletBase, connection_set: docking,
};
const source = await readFile(resolve(dirname(fileURLToPath(import.meta.url)), '../../../Data/CreationBench/station_parts.gd'), 'utf8');
for (const [, id, socket] of source.matchAll(/^\s*"([a-z_]+)": \{"name":[^\n]+"socket": "([a-z_]+)",/gm)) {
  if (modelers[id]) continue;
  modelers[id] = (a) => {
    switch (socket) {
      case 'intake': return a.section('Body', (s) => intakeTip(s, id));
      case 'pump': return alternatePump(a, id);
      case 'filter': return a.section('Body', (s) => membrane(s, id));
      case 'outlet': return a.section('Body', (s) => outletVariant(s, id));
      case 'connection_set': return a.section('Body', (s) => connectionVariant(s, id));
      case 'instrument': return a.section('Body', (s) => instrument(s, id));
      case 'brace': return a.section('Body', (s) => brace(s, id));
      case 'drive':
        if (id === 'drive_flywheel') return a.section('Rotor', (s) => wheel(s, 0.163, 5));
        return a.section('Body', (s) => {
          for (const y of [0.68, 0.77]) s.pipe('rubber', 0.017, [-0.389, y, 0.37], [-0.389, y, 0.69]);
          for (const z of [0.385, 0.67]) s.torus('steel', 0.044, 0.012, [-0.389, 0.725, z], X);
        });
      default: throw new Error(`Unknown station socket: ${socket}`);
    }
  };
}

const project = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const staged = join(project, 'Tools', 'Geometry', 'intermediate', 'equipment', 'desalination');
const installed = join(project, 'Assets', 'Equipment', 'Three', 'desalination');
const install = process.argv.includes('--install');
const exporter = new GLTFExporter();
await mkdir(staged, { recursive: true });
if (install) await mkdir(installed, { recursive: true });
for (const [id, build] of Object.entries(modelers)) {
  const { scene, root } = new Assembly(id, build);
  if (!root.children.length) throw new Error(`Empty mesh assembly for ${id}`);
  const name = `${id}.glb`;
  await writeFile(join(staged, name), Buffer.from(await exporter.parseAsync(scene, { binary: true })));
  if (install) await copyFile(join(staged, name), join(installed, name));
}
console.log(`Generated ${Object.keys(modelers).length} desalination mesh assemblies.`);
