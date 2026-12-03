import { CylinderGeometry, DoubleSide, Group, Mesh, MeshStandardMaterial, Quaternion, TorusGeometry, Vector3 } from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
import { mergeGeometries, mergeVertices } from "three/addons/utils/BufferGeometryUtils.js";

export const palette = Object.fromEntries(Object.entries({
  frame: [0x496b68, 0.43], iron: [0x36494e, 0.34], steel: [0x8ba2a5, 0.62], copper: [0xb98657, 0.38],
  amber: [0xcd9a53, 0.18], pale: [0xe0d1af, 0.12], teal: [0x63928c, 0.32], blue: [0x406c81, 0.34],
  wood: [0x92765a, 0], earth: [0x594233, 0], mulch: [0x77553f, 0], rubber: [0x2b3b37, 0.05], green: [0x789059, 0.07],
  sand: [0xb69c73, 0.04], rust: [0x994d3a, 0.36], lamp: [0x74d3ae, 0.11],
  glass: [0x7caeb4, 0.02, 0.26], pool: [0x22695f, 0.03, 0.56], panel: [0x406876, 0.20, 0.56],
}).map(([key, [color, metalness, opacity]]) => [key, new MeshStandardMaterial({
  name: key,
  color,
  metalness,
  roughness: opacity ? 0.28 : 0.64,
  ...(opacity ? { transparent: true, opacity, side: DoubleSide, depthWrite: false } : {}),
})]));

const up = new Vector3(0, 1, 0);
const front = new Vector3(0, 0, 1);

export function group(parent, name, position = [0, 0, 0]) {
  const node = new Group();
  node.name = name;
  node.position.set(...position);
  parent.add(node);
  return node;
}

export class Shop {
  parts = new Map();

  add(material, geometry, position, rotation = undefined) {
    if (rotation) geometry.applyQuaternion(rotation);
    geometry.translate(...position);
    const slice = geometry.index ? geometry.toNonIndexed() : geometry;
    slice.deleteAttribute("uv");
    if (!this.parts.has(material)) this.parts.set(material, []);
    this.parts.get(material).push(slice);
  }

  box(material, size, at, bevel = 0.01, rotation = undefined) {
    const bound = Math.min(...size) * 0.26;
    this.add(material, new RoundedBoxGeometry(...size, 1, Math.min(bevel, bound)), at, rotation);
  }

  cylinder(material, top, bottom, height, at, direction = up, segments = 24) {
    this.add(material, new CylinderGeometry(top, bottom, height, segments), at,
      new Quaternion().setFromUnitVectors(up, direction.clone().normalize()));
  }

  pipe(material, radius, a, b, segments = 10) {
    const start = new Vector3(...a);
    const end = new Vector3(...b);
    const direction = end.clone().sub(start);
    const length = direction.length();
    if (length < 0.0001) return;
    this.cylinder(material, radius, radius, length, start.lerp(end, 0.5).toArray(), direction, segments);
  }

  tube(material, radius, points) {
    for (let i = 0; i < points.length - 1; i += 1) this.pipe(material, radius, points[i], points[i + 1], 14);
    for (const point of points.slice(1, -1)) this.cylinder(material, radius, radius, radius * 1.35, point, up, 12);
  }

  torus(material, radius, thickness, at, axis = front) {
    this.add(material, new TorusGeometry(radius, thickness, 8, 32), at, new Quaternion().setFromUnitVectors(front, axis.clone().normalize()));
  }

  bolt(at, radius = 0.017, axis = up) {
    this.cylinder("steel", radius, radius * 1.12, 0.018, at, axis, 6);
  }

  plates(material, center, width, length, count, alternating = material) {
    for (let index = 0; index < count; index += 1) {
      const x = center[0] + (index - (count - 1) * 0.5) * width / count;
      this.box(index % 3 === 1 ? alternating : material, [width / count - 0.004, 0.034, length], [x, center[1], center[2]], 0.004);
    }
  }

  finish(parent) {
    for (const [material, meshes] of this.parts) {
      const merged = mergeVertices(mergeGeometries(meshes));
      const mesh = new Mesh(merged, palette[material]);
      mesh.name = material;
      parent.add(mesh);
    }
  }
}

export function skid(fixed, width, depth, metal = "iron") {
  for (const x of [-width * 0.405, width * 0.405]) {
    fixed.box(metal, [0.096, 0.082, depth * 0.94], [x, 0.044, 0]);
    for (const z of [-depth * 0.375, depth * 0.375]) {
      fixed.box("steel", [0.175, 0.042, 0.16], [x, 0.021, z]);
      fixed.bolt([x, 0.098, z]);
    }
  }
  for (const z of [-depth * 0.31, depth * 0.31]) fixed.box("frame", [width * 0.82, 0.056, 0.09], [0, 0.082, z]);
}

export function lamp(parent, fixed, at) {
  fixed.cylinder("rubber", 0.050, 0.059, 0.038, at, up, 16);
  const light = new Mesh(new CylinderGeometry(0.031, 0.039, 0.044, 14), palette.lamp);
  light.name = "StatusLamp";
  light.position.set(at[0], at[1] + 0.039, at[2]);
  parent.add(light);
}

export function gauge(parent, fixed, at, motions) {
  fixed.cylinder("iron", 0.09, 0.091, 0.032, at, front, 24);
  fixed.cylinder("pale", 0.072, 0.072, 0.008, [at[0], at[1], at[2] + 0.02], front, 24);
  for (let index = 0; index < 7; index += 1) {
    const angle = -1.8 + index * 0.60;
    fixed.pipe("iron", 0.003, [at[0] + Math.sin(angle) * 0.056, at[1] + Math.cos(angle) * 0.056, at[2] + 0.026],
      [at[0] + Math.sin(angle) * 0.064, at[1] + Math.cos(angle) * 0.064, at[2] + 0.026], 6);
  }
  const pointer = group(parent, "GaugeNeedle", [at[0], at[1], at[2] + 0.029]);
  const needle = new Shop();
  needle.box("rust", [0.008, 0.067, 0.006], [0, 0.019, 0]);
  needle.finish(pointer);
  motions.push({ node: "GaugeNeedle", kind: "needle", axis: [0, 0, 1], amount: 0.86 });
}

export function handwheel(shop, at, radius, axis = "z", color = "copper") {
  const direction = axis === "z" ? front : (axis === "x" ? new Vector3(1, 0, 0) : up);
  shop.torus(color, radius, 0.017, at, direction);
  shop.cylinder("steel", 0.031, 0.031, 0.054, at, direction, 14);
  for (const angle of [0, 2.094, 4.189]) {
    const a = Math.sin(angle) * radius;
    const b = Math.cos(angle) * radius;
    const edge = axis === "z" ? [at[0] + a, at[1] + b, at[2]] : (axis === "x" ? [at[0], at[1] + b, at[2] + a] : [at[0] + a, at[1], at[2] + b]);
    shop.pipe(color, 0.012, at, edge, 8);
  }
}

export function pipeFlanges(fixed, points, radius = 0.036, color = "copper") {
  fixed.tube(color, radius, points);
  const tail = points.at(-1);
  const penultimate = points.at(-2);
  const direction = new Vector3(...tail).sub(new Vector3(...penultimate));
  fixed.cylinder("steel", radius * 1.46, radius * 1.46, radius, tail, direction, 16);
}
