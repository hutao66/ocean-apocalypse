import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BufferGeometry, DoubleSide, ExtrudeGeometry, Float32BufferAttribute, MeshStandardMaterial, Quaternion, Scene, Shape, SphereGeometry, Vector3 } from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { Shop, group, lamp, palette } from './life_support_geometry.mjs';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((result) => {
      this.result = result;
      this.onloadend?.();
    });
  }
};

const up = new Vector3(0, 1, 0);
const front = new Vector3(0, 0, 1);
const sideways = new Vector3(1, 0, 0);
const roofs = {
  safety: 0xe27539,
  saltBlue: 0x47798c,
  cream: 0xe6d6b1,
  deepGreen: 0x365d56,
  oxblood: 0x713e48,
  terracotta: 0xaa6044,
  mica: 0x2f525b,
};
for (const [name, color] of Object.entries(roofs)) {
  palette[name] = new MeshStandardMaterial({ name, color, metalness: 0.14, roughness: 0.66, side: DoubleSide });
}

function ellipsoid(shop, material, width, height, depth, at, detail = 48) {
  const shape = new SphereGeometry(1, detail, Math.ceil(detail * 0.58)).scale(width / 2, height / 2, depth / 2);
  shop.add(material, shape, at);
}

function trimWindow(shop, x, y, z, width, height, lit = false) {
  shop.box('iron', [width + 0.045, height + 0.045, 0.034], [x, y, z], 0.014);
  shop.box(lit ? 'pale' : 'mica', [width, height, 0.028], [x, y, z + 0.013], 0.005);
  shop.box('glass', [width - 0.006, height - 0.006, 0.01], [x, y, z + 0.029], 0.002);
  shop.box('steel', [0.014, height, 0.028], [x, y, z + 0.032], 0.003);
}

function porthole(shop, x, y, z, radius) {
  shop.cylinder('iron', radius + 0.024, radius + 0.024, 0.031, [x, y, z], front, 36);
  shop.cylinder('mica', radius, radius, 0.029, [x, y, z + 0.016], front, 36);
  shop.cylinder('glass', radius, radius, 0.008, [x, y, z + 0.033], front, 36);
  shop.torus('steel', radius, 0.009, [x, y, z + 0.031]);
  for (let index = 0; index < 8; index += 1) {
    const angle = index * Math.PI / 4;
    shop.bolt([x + Math.cos(angle) * (radius + 0.016), y + Math.sin(angle) * (radius + 0.016), z + 0.026], 0.005, front);
  }
}

function railing(shop, y, a, b, posts) {
  for (const offset of [0.15, 0.32]) {
    const height = y + offset;
    shop.pipe(offset > 0.2 ? 'steel' : 'copper', 0.011, [a[0], height, a[1]], [b[0], height, b[1]]);
  }
  for (let index = 0; index <= posts; index += 1) {
    const t = index / posts;
    const x = a[0] * (1 - t) + b[0] * t;
    const z = a[1] * (1 - t) + b[1] * t;
    shop.pipe('frame', 0.016, [x, y, z], [x, y + 0.34, z]);
    shop.box('iron', [0.06, 0.022, 0.055], [x, y, z], 0.006);
  }
}

function mooring(shop, width, depth, y) {
  for (const x of [-width * 0.37, width * 0.37]) {
    for (const z of [-depth * 0.40, depth * 0.40]) {
      shop.cylinder('iron', 0.043, 0.055, 0.095, [x, y + 0.046, z], up, 12);
      shop.cylinder('steel', 0.060, 0.058, 0.021, [x, y + 0.098, z], up, 16);
      shop.torus('rubber', 0.052, 0.012, [x, y + 0.027, z], up);
    }
  }
}

function capsule(shop, parent) {
  ellipsoid(shop, 'safety', 1.68, 0.91, 0.76, [0, 0.52, -0.023]);
  ellipsoid(shop, 'iron', 1.78, 0.34, 0.82, [0, 0.13, -0.023]);
  shop.box('rubber', [1.39, 0.085, 0.82], [0, 0.225, -0.023], 0.025);
  shop.box('wood', [0.88, 0.059, 0.19], [0, 0.226, 0.375], 0.012);
  shop.box('iron', [0.78, 0.045, 0.13], [0, 0.176, 0.391], 0.010);
  for (const x of [-0.64, 0.64]) {
    shop.torus('steel', 0.151, 0.015, [x, 0.52, -0.023], sideways);
    shop.pipe('amber', 0.02, [x, 0.22, 0.31], [x * 0.95, 0.37, 0.62 * 0.63]);
  }
  shop.box('cream', [0.31, 0.58, 0.055], [0, 0.527, 0.35], 0.052);
  shop.box('deepGreen', [0.258, 0.51, 0.034], [0, 0.527, 0.381], 0.040);
  porthole(shop, 0, 0.65, 0.408, 0.063);
  porthole(shop, -0.365, 0.56, 0.305, 0.084);
  porthole(shop, 0.365, 0.56, 0.305, 0.084);
  shop.box('copper', [0.04, 0.018, 0.024], [0.083, 0.482, 0.405], 0.005);
  shop.pipe('steel', 0.018, [-0.416, 0.349, 0.322], [0.416, 0.349, 0.322]);
  shop.box('steel', [0.42, 0.045, 0.28], [0.08, 0.954, -0.016], 0.008);
  for (const x of [-0.074, 0.025, 0.124, 0.223]) shop.box('saltBlue', [0.082, 0.007, 0.22], [x, 0.98, -0.016], 0.001);
  shop.pipe('iron', 0.013, [-0.49, 0.826, -0.1], [-0.55, 1.15, -0.1]);
  mooring(shop, 1.80, 0.9, 0.23);
  lamp(parent, shop, [0.25, 0.88, -0.025]);
}

function gable(shop, x, wallY, z, width, depth, peak) {
  const roofShape = new Shape();
  roofShape.moveTo(-width / 2, 0);
  roofShape.lineTo(0, peak);
  roofShape.lineTo(width / 2, 0);
  roofShape.closePath();
  shop.add('pale', new ExtrudeGeometry(roofShape, { depth: depth - 0.10, bevelEnabled: false }), [x, wallY - 0.01, z - depth / 2 + 0.05]);
  const pitch = Math.atan2(peak, width / 2);
  const slope = Math.hypot(width / 2, peak);
  for (const side of [-1, 1]) {
    const tilt = new Quaternion().setFromAxisAngle(front, -side * pitch);
    shop.box('saltBlue', [slope + 0.096, 0.048, depth + 0.12], [x + side * width * 0.25, wallY + peak / 2, z], 0.013, tilt);
    for (let index = 0; index < 6; index += 1) {
      const t = 0.1 + index * 0.15;
      shop.pipe('steel', 0.009, [x + side * t * width / 2, wallY + peak * (1 - t) + 0.026, z - depth / 2 - 0.066],
        [x + side * t * width / 2, wallY + peak * (1 - t) + 0.026, z + depth / 2 + 0.066]);
    }
  }
  shop.pipe('iron', 0.030, [x, wallY + peak + 0.014, z - depth / 2 - 0.07], [x, wallY + peak + 0.014, z + depth / 2 + 0.07]);
}

function pontoons(shop, width, depth, color) {
  for (const x of [-width * 0.34, width * 0.34]) {
    const center = depth * 0.75;
    shop.cylinder(color, 0.205, 0.205, center, [x, 0.038, 0], front, 36);
    for (const side of [-1, 1]) {
      ellipsoid(shop, color, 0.41, 0.41, depth * 0.21, [x, 0.038, side * center / 2]);
      shop.torus('rubber', 0.207, 0.025, [x, 0.038, side * depth * 0.28]);
      shop.box('frame', [0.16, 0.10, 0.14], [x, 0.195, side * depth * 0.34], 0.014);
    }
  }
}

function rowHouses(shop, parent) {
  pontoons(shop, 1.86, 1.86, 'deepGreen');
  shop.box('iron', [1.82, 0.10, 1.80], [0, 0.23, 0], 0.041);
  shop.plates('wood', [0, 0.291, 0], 1.77, 1.76, 14, 'sand');
  for (const x of [-0.465, 0.465]) {
    shop.box('pale', [0.68, 0.57, 1.17], [x, 0.58, -0.18], 0.024);
    for (let row = 0; row < 7; row += 1) {
      const y = 0.34 + row * 0.076;
      shop.box(row % 3 === 0 ? 'sand' : 'wood', [0.70, 0.018, 0.013], [x, y, 0.411], 0.004);
      for (const side of [-1, 1]) shop.box('sand', [0.011, 0.016, 1.16], [x + side * 0.344, y, -0.18], 0.004);
    }
    gable(shop, x, 0.86, -0.18, 0.73, 1.21, 0.32);
    shop.box('wood', [0.22, 0.42, 0.036], [x - 0.134, 0.52, 0.424], 0.009);
    shop.bolt([x - 0.062, 0.491, 0.452], 0.012, front);
    trimWindow(shop, x + 0.14, 0.634, 0.426, 0.228, 0.167, true);
    porthole(shop, x, 0.95, 0.453, 0.065);
    shop.box('deepGreen', [0.29, 0.059, 0.102], [x + 0.14, 0.53, 0.466], 0.011);
    for (const z of [-0.76, 0.58]) shop.box('steel', [0.086, 0.029, 0.12], [x, 0.317, z], 0.006);
  }
  shop.box('cream', [0.19, 0.046, 1.11], [0, 0.94, -0.04], 0.011);
  for (const x of [-0.093, 0.093]) shop.pipe('frame', 0.02, [x, 0.29, 0.491], [x, 0.94, 0.491]);
  for (const side of [-1, 1]) railing(shop, 0.30, [side * 0.85, -0.785], [side * 0.85, 0.711], 5);
  shop.pipe('copper', 0.036, [0.554, 0.91, -0.54], [0.554, 1.31, -0.54]);
  shop.cylinder('iron', 0.061, 0.023, 0.026, [0.554, 1.327, -0.54], up, 14);
  mooring(shop, 1.86, 1.86, 0.30);
  lamp(parent, shop, [0, 0.94, 0.505]);
}

function stackedHabitat(shop, parent) {
  shop.box('saltBlue', [2.85, 0.33, 1.83], [0, 0.072, 0], 0.08);
  shop.box('iron', [2.74, 0.09, 1.75], [0, -0.11, 0], 0.021);
  shop.box('cream', [2.71, 0.047, 1.79], [0, 0.247, 0], 0.012);
  for (let index = -5; index <= 5; index += 1) {
    for (const side of [-1, 1]) shop.box('rubber', [0.071, 0.23, 0.041], [0.23 * index, 0.056, side * 0.93], 0.012);
  }
  shop.box('cream', [2.35, 0.54, 1.30], [0, 0.555, -0.12], 0.061);
  shop.box('terracotta', [2.16, 0.54, 1.17], [-0.06, 1.13, -0.18], 0.052);
  shop.box('cream', [2.35, 0.062, 1.49], [0, 0.835, 0.035], 0.028);
  shop.box('iron', [2.25, 0.033, 1.44], [0, 0.802, 0.035], 0.014);
  shop.box('cream', [2.33, 0.076, 1.32], [-0.06, 1.418, -0.18], 0.030);
  for (const x of [-0.88, -0.60, -0.32, 0.32, 0.60, 0.88]) {
    trimWindow(shop, x, 0.61, 0.538, 0.185, 0.207, true);
    trimWindow(shop, x - 0.06, 1.18, 0.416, 0.151, 0.206, true);
    shop.box('copper', [0.201, 0.019, 0.052], [x - 0.06, 1.304, 0.429], 0.003);
  }
  shop.box('deepGreen', [0.302, 0.419, 0.047], [0, 0.483, 0.544], 0.028);
  shop.box('mica', [0.211, 0.127, 0.027], [0, 0.579, 0.57], 0.01);
  shop.box('deepGreen', [0.28, 0.423, 0.042], [-0.06, 1.07, 0.421], 0.02);
  railing(shop, 0.866, [-1.12, 0.730], [1.12, 0.730], 7);
  for (const x of [-1.34, 1.34]) {
    railing(shop, 0.27, [x, -0.812], [x, 0.81], 5);
    shop.pipe('copper', 0.022, [x * 0.83, 1.41, -0.61], [x * 0.83, 0.28, -0.61]);
  }
  for (let step = 0; step < 7; step += 1) {
    const rise = step * 0.078;
    shop.box('steel', [0.19, 0.029, 0.107], [1.236, 0.30 + rise, 0.71 - step * 0.14], 0.005);
  }
  for (const x of [-0.68, -0.15, 0.38]) {
    shop.box('iron', [0.44, 0.041, 0.40], [x, 1.477, -0.4], 0.008);
    for (const z of [-0.543, -0.399, -0.254]) shop.box('mica', [0.404, 0.012, 0.12], [x, 1.503, z], 0.002);
  }
  shop.cylinder('steel', 0.152, 0.13, 0.19, [0.831, 1.541, -0.48], up, 24);
  shop.cylinder('saltBlue', 0.119, 0.164, 0.051, [0.831, 1.645, -0.48], up, 24);
  mooring(shop, 2.90, 1.90, 0.27);
  lamp(parent, shop, [0, 1.44, 0.344]);
}

function foundation(shop, width, depth, floating) {
  if (floating) {
    pontoons(shop, width, depth, 'saltBlue');
    mooring(shop, width, depth, 0.27);
  }
  const y = floating ? 0.25 : 0.062;
  shop.box('iron', [width, 0.115, depth], [0, y, 0], 0.055);
  shop.plates('wood', [0, y + 0.068, 0], width - 0.055, depth - 0.058, 14, 'sand');
  return y + 0.085;
}

function weather(shop, parent, y, motion) {
  shop.box('cream', [0.73, 0.50, 0.65], [-0.35, y + 0.25, 0.17], 0.027);
  shop.box('deepGreen', [0.80, 0.075, 0.73], [-0.35, y + 0.516, 0.17], 0.018);
  trimWindow(shop, -0.34, y + 0.34, 0.51, 0.39, 0.17);
  for (let index = 0; index < 5; index += 1) shop.box('steel', [0.32, 0.012, 0.016], [-0.34, y + 0.119 + index * 0.021, 0.51], 0.002);
  const mast = [0.43, -0.185];
  for (const side of [-1, 1]) {
    shop.pipe('steel', 0.024, [mast[0] + side * 0.23, y, mast[1] + 0.20], [mast[0] + side * 0.074, y + 1.48, mast[1] + 0.058]);
    shop.pipe('steel', 0.024, [mast[0] + side * 0.23, y, mast[1] - 0.20], [mast[0] + side * 0.074, y + 1.48, mast[1] - 0.058]);
  }
  for (let tier = 0; tier < 5; tier += 1) {
    const low = tier * 0.29;
    const high = low + 0.29;
    const span = 0.23 - tier * 0.032;
    for (const side of [-1, 1]) {
      const z = mast[1] + side * (0.20 - tier * 0.028);
      shop.pipe('frame', 0.013, [mast[0] - span, y + low, z], [mast[0] + span, y + low, z]);
      shop.pipe('steel', 0.015, [mast[0] - span, y + low, z], [mast[0] + span - 0.032, y + high, z - side * 0.028]);
      shop.pipe('steel', 0.015, [mast[0] + span, y + low, z], [mast[0] - span + 0.032, y + high, z - side * 0.028]);
    }
  }
  shop.pipe('steel', 0.031, [mast[0], y + 1.39, mast[1]], [mast[0], y + 1.74, mast[1]]);
  const cups = group(parent, 'Anemometer', [mast[0], y + 1.74, mast[1]]);
  const rotor = new Shop();
  for (let blade = 0; blade < 3; blade += 1) {
    const angle = blade * Math.PI * 2 / 3;
    const x = Math.cos(angle) * 0.19;
    const z = Math.sin(angle) * 0.19;
    rotor.pipe('steel', 0.012, [0, 0, 0], [x, 0, z], 8);
    ellipsoid(rotor, 'safety', 0.095, 0.068, 0.091, [x, 0, z]);
  }
  rotor.finish(cups);
  motion.push({ node: 'Anemometer', kind: 'ambient', axis: [0, 1, 0], amount: 2.2 });
  shop.pipe('copper', 0.020, [-0.60, y, -0.52], [-0.60, y + 0.95, -0.52]);
  shop.cylinder('steel', 0.13, 0.064, 0.16, [-0.60, y + 0.85, -0.52], up, 24);
  shop.cylinder('mica', 0.115, 0.115, 0.021, [-0.60, y + 0.936, -0.52], up, 24);
  lamp(parent, shop, [-0.07, y + 0.55, 0.17]);
}

function observatory(shop, parent, y) {
  shop.cylinder('iron', 0.771, 0.82, 0.142, [0, y + 0.074, 0], up, 56);
  shop.cylinder('cream', 0.717, 0.742, 0.49, [0, y + 0.37, 0], up, 56);
  const rim = y + 0.60;
  shop.torus('copper', 0.733, 0.024, [0, rim, 0], up);
  const radius = 0.727;
  const slot = 0.19;
  const end = Math.PI / 2 - slot;
  const begin = Math.PI / 2 + slot;
  for (const [phi, length] of [[0, end], [begin, Math.PI * 2 - begin]]) {
    const dome = new SphereGeometry(radius, 48, 24, phi, length, 0.028, Math.PI / 2 - 0.028);
    dome.scale(1, 0.90, 1);
    shop.add('saltBlue', dome, [0, rim, 0]);
  }
  for (const phi of [0.35, 0.84, end, begin, 2.26, 2.75, 3.24, 3.73, 4.22, 4.71, 5.20, 5.69]) {
    const curve = [];
    for (let sample = 0; sample <= 14; sample += 1) {
      const angle = Math.PI * sample / 28;
      curve.push([-Math.cos(phi) * radius * Math.sin(angle), rim + Math.cos(angle) * 0.90 * radius, Math.sin(phi) * radius * Math.sin(angle)]);
    }
    shop.tube(Math.abs(phi - Math.PI / 2) < 0.2 ? 'copper' : 'steel', 0.009, curve);
  }
  shop.box('deepGreen', [0.26, 0.373, 0.067], [0, y + 0.25, 0.727], 0.035);
  porthole(shop, 0, y + 0.315, 0.769, 0.065);
  const viewingAxis = new Vector3(0, 0.61, 0.79);
  shop.cylinder('copper', 0.112, 0.102, 0.70, [0, y + 0.913, 0.33], viewingAxis, 40);
  shop.cylinder('iron', 0.135, 0.138, 0.071, [0, y + 1.134, 0.616], viewingAxis, 40);
  shop.cylinder('mica', 0.105, 0.105, 0.02, [0, y + 1.159, 0.648], viewingAxis, 40);
  shop.cylinder('glass', 0.10, 0.10, 0.008, [0, y + 1.168, 0.662], viewingAxis, 40);
  for (const side of [-1, 1]) {
    const x = side * 0.60;
    shop.box('iron', [0.22, 0.023, 0.30], [x, y + 0.085, 0.51], 0.007);
    railing(shop, y, [side * 0.87, -0.47], [side * 0.87, 0.63], 3);
  }
  lamp(parent, shop, [0, y + 0.48, 0.737]);
}

function fabricPoint(x, t, y) {
  const curve = Math.sin(Math.PI * t);
  const hem = 1.0 - 0.12 * Math.sin(x * Math.PI * 1.8) ** 2;
  return [x * (1.32 - 0.10 * curve), y + 0.49 - (0.18 * x * x) + 0.68 * curve * hem + 0.10 * t, 0.83 - 1.61 * t];
}

function opera(shop, parent, y) {
  shop.box('oxblood', [2.30, 0.49, 1.37], [0, y + 0.259, -0.10], 0.035);
  shop.box('wood', [2.47, 0.118, 1.47], [0, y + 0.071, -0.094], 0.023);
  shop.box('iron', [2.51, 0.075, 1.48], [0, y + 0.448, -0.085], 0.019);
  for (let seat = -3; seat <= 3; seat += 1) {
    const x = seat * 0.31;
    if (Math.abs(seat) > 1) trimWindow(shop, x, y + 0.29, 0.59, 0.188, 0.224, true);
    shop.pipe('copper', 0.02, [x, y + 0.12, 0.605], [x, y + 0.46, 0.605]);
  }
  shop.box('cream', [0.81, 0.35, 0.038], [0, y + 0.276, 0.613], 0.033);
  shop.box('mica', [0.66, 0.32, 0.025], [0, y + 0.252, 0.638], 0.018);
  shop.box('terracotta', [0.023, 0.33, 0.019], [0, y + 0.252, 0.652], 0.004);
  const position = [];
  const indices = [];
  const widthSegments = 30;
  const depthSegments = 28;
  for (let row = 0; row <= depthSegments; row += 1) {
    for (let column = 0; column <= widthSegments; column += 1) {
      position.push(...fabricPoint(column * 2 / widthSegments - 1, row / depthSegments, y));
      if (row > 0 && column > 0) {
        const end = row * (widthSegments + 1) + column;
        indices.push(end - widthSegments - 2, end - widthSegments - 1, end, end - widthSegments - 2, end, end - 1);
      }
    }
  }
  const canopy = new BufferGeometry().setAttribute('position', new Float32BufferAttribute(position, 3));
  canopy.setIndex(indices);
  canopy.computeVertexNormals();
  shop.add('cream', canopy, [0, 0, 0]);
  for (const x of [-1, -0.67, -0.33, 0, 0.33, 0.67, 1]) {
    const arch = Array.from({ length: 25 }, (_, index) => fabricPoint(x, index / 24, y + 0.008));
    shop.tube(Math.abs(x) === 1 ? 'copper' : 'sand', Math.abs(x) === 1 ? 0.021 : 0.012, arch);
    for (const t of [0.0, 1.0]) {
      const edge = fabricPoint(x, t, y);
      shop.pipe('iron', 0.022, [edge[0], y + 0.065, edge[2]], edge);
    }
  }
  shop.plates('terracotta', [0, y + 0.035, 0.715], 0.84, 0.201, 8, 'wood');
  for (const side of [-1, 1]) railing(shop, y, [side * 1.36, -0.63], [side * 1.36, 0.72], 4);
  lamp(parent, shop, [0, y + 0.463, 0.668]);
}

function mushroomShed(shop, parent, y) {
  const farm = group(parent, 'FarmAssembly');
  const rows = group(farm, 'CropRows');
  for (const x of [-0.77, 0.77]) {
    for (const z of [-0.74, 0.73]) {
      shop.pipe('frame', 0.033, [x, y, z], [x, y + 1.03, z]);
      shop.box('steel', [0.09, 0.021, 0.10], [x, y + 0.033, z], 0.007);
    }
    shop.box('deepGreen', [0.051, 0.71, 1.38], [x, y + 0.62, -0.047], 0.015);
    shop.pipe('copper', 0.014, [x * 0.975, y + 0.69, -0.65], [x * 0.975, y + 0.69, 0.6]);
  }
  shop.box('deepGreen', [1.56, 0.045, 1.48], [0, y + 0.99, -0.022], 0.018);
  for (const x of [-0.77, -0.49, -0.25, 0, 0.25, 0.49, 0.77]) {
    shop.pipe('steel', 0.008, [x, y + 1.021, -0.76], [x, y + 1.021, 0.72]);
  }
  shop.box('rust', [1.54, 0.20, 0.10], [0, y + 0.94, 0.72], 0.017);
  for (const x of [-0.59, -0.20, 0.20, 0.59]) {
    const z = 0.19;
    shop.cylinder('wood', 0.110, 0.110, 0.89, [x, y + 0.19, z - 0.1], front, 22);
    for (const offset of [-0.43, 0.34]) shop.torus('pale', 0.11, 0.013, [x, y + 0.19, z + offset - 0.10]);
    shop.box('iron', [0.24, 0.038, 0.99], [x, y + 0.09, z - 0.10], 0.009);
    for (const distance of [-0.27, 0.11, 0.4]) {
      const mushroom = group(rows, 'OysterCluster', [x, y + 0.26, z + distance - 0.11]);
      const caps = new Shop();
      for (const [lean, height, cap] of [[-0.048, 0.16, 0.14], [0.036, 0.12, 0.105], [0.006, 0.19, 0.168]]) {
        caps.pipe('cream', 0.020, [0, 0, 0], [lean, height, 0.018], 12);
        ellipsoid(caps, 'cream', cap, 0.038, cap * 0.77, [lean, height + 0.002, 0.019], 16);
        ellipsoid(caps, 'sand', cap * 0.88, 0.019, cap * 0.7, [lean, height + 0.02, 0.019], 16);
      }
      caps.finish(mushroom);
    }
  }
  shop.tube('copper', 0.02, [[-0.68, y + 0.19, 0.54], [-0.68, y + 0.84, 0.54], [0.68, y + 0.84, 0.54]]);
  for (const x of [-0.48, -0.16, 0.16, 0.48]) shop.cylinder('steel', 0.025, 0.049, 0.055, [x, y + 0.81, 0.54], up, 16);
}

function treeNursery(shop, parent, y) {
  const farm = group(parent, 'FarmAssembly');
  const rows = group(farm, 'CropRows');
  for (const x of [-0.45, 0.45]) {
    for (const z of [-0.45, 0.45]) {
      shop.cylinder('deepGreen', 0.335, 0.27, 0.22, [x, y + 0.10, z], up, 28);
      shop.cylinder('earth', 0.308, 0.308, 0.019, [x, y + 0.216, z], up, 28);
      shop.torus('steel', 0.322, 0.017, [x, y + 0.22, z], up);
      shop.pipe('wood', 0.016, [x + 0.157, y + 0.21, z + 0.03], [x + 0.157, y + 0.65, z + 0.03]);
      const tree = group(rows, 'Poplar', [x, y + 0.223, z]);
      const branches = new Shop();
      branches.cylinder('wood', 0.010, 0.038, 0.96, [0, 0.48, 0], up, 13);
      for (let layer = 0; layer < 5; layer += 1) {
        const height = 0.33 + layer * 0.129;
        for (let index = 0; index < 5; index += 1) {
          const phase = index * Math.PI * 2 / 5 + layer * 0.91;
          const range = 0.225 - layer * 0.029;
          const tx = Math.cos(phase) * range;
          const tz = Math.sin(phase) * range;
          branches.pipe('wood', 0.006, [0, height, 0], [tx, height + 0.09, tz], 6);
          ellipsoid(branches, index % 2 ? 'green' : 'deepGreen', 0.16, 0.22, 0.145, [tx, height + 0.118, tz], 14);
        }
      }
      ellipsoid(branches, 'green', 0.144, 0.253, 0.142, [0, 1.0, 0]);
      branches.finish(tree);
    }
  }
  for (const side of [-1, 1]) railing(shop, y, [side * 0.87, -0.75], [side * 0.87, 0.75], 4);
  shop.tube('copper', 0.022, [[-0.78, y + 0.24, -0.72], [0, y + 0.24, -0.72], [0, y + 0.25, 0.70], [0.44, y + 0.25, 0.70]]);
}

const buildingSpecs = {
  shelter_small: { footprint: [2, 1], build: capsule, mounts: ['floating'] },
  shelter_medium: { footprint: [2, 2], build: rowHouses, mounts: ['floating'] },
  shelter_large: { footprint: [3, 2], build: stackedHabitat, mounts: ['floating'] },
  weather_station: { footprint: [2, 2], build: weather, mounts: ['deck', 'floating'] },
  observatory: { footprint: [2, 2], build: observatory, mounts: ['deck', 'floating'] },
  opera_house: { footprint: [3, 2], build: opera, mounts: ['deck', 'floating'] },
  mushroom_cellar: { footprint: [2, 2], build: mushroomShed, mounts: ['deck', 'floating'] },
  tree_planter: { footprint: [2, 2], build: treeNursery, mounts: ['floating'], foundation: true },
};

const output = fileURLToPath(new URL('../../../Assets/Equipment/Three/residents/', import.meta.url));
await mkdir(output, { recursive: true });
const equipment = {};
const exporter = new GLTFExporter();
for (const [id, { footprint, build, mounts, foundation: requiresFoundation }] of Object.entries(buildingSpecs)) {
  for (const mount of mounts) {
    const floating = mount === 'floating';
    const name = mount === 'deck' || mounts.length === 1 ? id : `${id}_floating`;
    const scene = new Scene();
    scene.name = name;
    const assembly = group(scene, 'Assembly');
    const shop = new Shop();
    const motion = [];
    const y = mounts.length === 1 && !requiresFoundation ? 0 : foundation(shop, footprint[0] - 0.12, footprint[1] - 0.12, floating);
    build(shop, assembly, y, motion);
    if (floating) group(assembly, 'FloatingTie', [0, 0.26, footprint[1] * 0.43]);
    shop.finish(assembly);
    const buffer = await exporter.parseAsync(scene, { binary: true });
    await writeFile(join(output, `${name}.glb`), Buffer.from(buffer));
    equipment[name] = { asset: `res://Assets/Equipment/Three/residents/${name}.glb`, footprint, integrated_floats: floating, motion };
  }
}
await writeFile(join(output, '../residents_manifest.json'), `${JSON.stringify({ equipment }, null, 2)}\n`);
