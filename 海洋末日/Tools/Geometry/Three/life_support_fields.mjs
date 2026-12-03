import { Mesh, Quaternion, Vector3 } from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
import { Shop, group, palette, handwheel, pipeFlanges } from "./life_support_geometry.mjs";

export const fields = new Set([
  "rice_paddy", "floating_farm", "greenhouse", "fertile_bed", "topsoil_bed", "seed_rack_wheat", "seed_rack_potato",
  "seed_rack_greens", "wheat_line_sower", "selected_potato_planter", "selected_greens_planter",
]);

function bed(shop, center, width, depth, color, ribs = 3, water = false) {
  const [x, , z] = center;
  shop.box("frame", [width, 0.11, depth], [x, 0.070, z], 0.024);
  shop.box(color, [width - 0.08, 0.043, depth - 0.08], [x, 0.131, z], 0.017);
  for (const side of [-1, 1]) {
    shop.box("wood", [0.088, water ? 0.25 : 0.17, depth - 0.04], [x + side * (width - 0.09) / 2, 0.16, z]);
    shop.box("wood", [width - 0.05, water ? 0.25 : 0.17, 0.08], [x, 0.16, z + side * (depth - 0.09) / 2]);
    for (const end of [-1, 1]) shop.bolt([x + side * width * 0.44, 0.256, z + end * depth * 0.42]);
  }
  for (let lane = 0; lane < ribs; lane += 1) {
    const laneX = x + (lane / Math.max(1, ribs - 1) - (ribs === 1 ? 0 : 0.5)) * width * 0.62;
    shop.box(color === "earth" ? "mulch" : "earth", [0.09, 0.020, depth * 0.83], [laneX, 0.158, z], 0.008);
  }
}

export function buildField(spec, parent, shop) {
  const { id, w, d } = spec;
  const farm = group(parent, "FarmAssembly");
  const crops = group(farm, "CropRows");
  crops.userData.function = "Dynamic plant geometry anchor";
  if (id === "rice_paddy") {
    bed(shop, [0, 0, 0], w * 0.93, d * 0.92, "earth", 4, true);
    const surface = new Mesh(new RoundedBoxGeometry(w * 0.84, 0.012, d * 0.83, 1, 0.003), palette.pool);
    surface.name = "PaddyWater";
    surface.position.y = 0.20;
    farm.add(surface);
    for (const s of [-1, 1]) {
      const x = s * w * 0.21;
      const z = s * d * 0.40;
      pipeFlanges(shop, [[x, 0.12, z], [x, 0.48, z], [x, 0.48, s * d * 0.455]], 0.036, "teal");
      handwheel(shop, [x, 0.54, z], 0.053, "y", "amber");
    }
    group(farm, "PaddyInlet", [-w * 0.21, 0.48, -d * 0.455]);
    return;
  }
  if (id === "floating_farm" || id === "greenhouse") {
    shop.plates("wood", [0, 0.10, 0], w * 0.94, d * 0.91, 18, "teal");
    for (const side of [-1, 1]) {
      bed(shop, [side * w * 0.235, 0, 0.0], w * 0.365, d * 0.76, "earth", 3);
      for (const z of [-d * 0.43, 0, d * 0.43]) shop.pipe("steel", 0.027, [side * w * 0.46, 0.13, z], [side * w * 0.46, 0.51, z]);
      shop.pipe("steel", 0.021, [side * w * 0.46, 0.46, -d * 0.43], [side * w * 0.46, 0.46, d * 0.43]);
    }
    pipeFlanges(shop, [[-w * 0.43, 0.27, -d * 0.428], [w * 0.43, 0.27, -d * 0.428], [w * 0.43, 0.41, -d * 0.428]], 0.026, "teal");
    if (id === "greenhouse") greenhouse(farm, shop, w, d);
    return;
  }
  bed(shop, [0, 0, 0], w * 0.88, d * 0.83, id === "fertile_bed" ? "mulch" : "earth", 3);
  if (id === "fertile_bed") {
    for (let lane = 0; lane < 6; lane += 1) {
      for (let row = 0; row < 7; row += 1) {
        const x = ((lane + 0.26 * Math.sin(row * 2.4)) / 5 - 0.5) * w * 0.66;
        const z = (row / 6 - 0.5) * d * 0.58;
        shop.cylinder(row % 3 === 0 ? "pale" : "amber", 0.010, 0.014, 0.012, [x, 0.171, z], undefined, 6);
      }
    }
  } else if (id !== "topsoil_bed") {
    const potato = id.includes("potato");
    const greens = id.includes("greens");
    const selected = id.includes("selected") || id === "wheat_line_sower";
    const cross = selected ? "copper" : "teal";
    const elevation = selected ? 0.48 : 0.37;
    shop.pipe(cross, selected ? 0.039 : 0.030, [-w * 0.39, elevation, -d * 0.37], [w * 0.39, elevation, -d * 0.37]);
    for (const x of [-w * 0.35, w * 0.35]) shop.pipe("steel", 0.024, [x, 0.22, -d * 0.37], [x, 0.45, -d * 0.37]);
    const count = potato ? 4 : (greens ? 7 : 5);
    for (let index = 0; index < count; index += 1) {
      const x = w * (0.62 * index / (count - 1) - 0.31);
      shop.cylinder(potato ? "rubber" : cross, 0.035, 0.022, 0.07, [x, 0.33, -d * 0.37], undefined, 10);
      if (selected) shop.pipe("copper", 0.014, [x, elevation, -d * 0.37], [x, 0.35, -d * 0.37]);
    }
    if (greens) shop.box("panel", [w * 0.63, 0.019, d * 0.34], [0, 0.41, -d * 0.20]);
    if (potato) shop.plates("wood", [0, 0.242, -d * 0.20], w * 0.73, d * 0.25, 8);
  }
}

function greenhouse(farm, shop, w, d) {
  const half = w * 0.43;
  const edge = d * 0.42;
  const lower = 1.13;
  const peak = lower + w * 0.14;
  const angle = Math.atan2(peak - lower, half);
  const slope = Math.hypot(peak - lower, half);
  for (const z of [-edge, 0, edge]) {
    for (const s of [-1, 1]) {
      shop.pipe("steel", 0.036, [s * half, 0.21, z], [s * half, lower, z]);
      shop.pipe("steel", 0.033, [s * half, lower, z], [0, peak, z]);
    }
  }
  shop.pipe("frame", 0.044, [0, peak, -edge], [0, peak, edge]);
  for (const s of [-1, 1]) {
    shop.box("glass", [0.02, lower - 0.25, 2 * edge], [s * half, (lower + 0.25) / 2, 0], 0.003);
    shop.pipe("frame", 0.025, [s * half, lower, -edge], [s * half, lower, edge]);
    const tilt = new Quaternion().setFromAxisAngle(new Vector3(0, 0, 1), -s * angle);
    if (s < 0) {
      shop.box("glass", [slope, 0.023, 2 * edge], [s * half / 2, (peak + lower) / 2, 0], 0.003, tilt);
    } else {
      shop.box("glass", [slope, 0.023, edge], [half / 2, (peak + lower) / 2, -edge / 2], 0.003, tilt);
      const vent = group(farm, "RoofVent", [0, peak, 0]);
      const panel = new Shop();
      panel.box("glass", [slope, 0.024, edge], [half / 2, (lower - peak) / 2, edge / 2], 0.003, tilt);
      panel.pipe("frame", 0.034, [half, lower - peak, 0], [half, lower - peak, edge]);
      panel.finish(vent);
    }
  }
  for (const z of [-edge, edge]) {
    for (const s of [-1, 1]) shop.box("glass", [half * 0.69, lower - 0.27, 0.022], [s * half * 0.66, (lower + 0.27) / 2, z], 0.003);
    shop.box("frame", [half * 0.63, lower - 0.34, 0.058], [0, (lower + 0.30) / 2, z - 0.008]);
    shop.box("glass", [half * 0.49, lower - 0.47, 0.021], [0, (lower + 0.44) / 2, z + 0.030]);
  }
  const light = new Mesh(new RoundedBoxGeometry(0.08, 0.05, 0.09, 1, 0.008), palette.lamp);
  light.name = "AerationLamp";
  light.position.set(-w * 0.43, 0.58, d * 0.38);
  farm.add(light);
  shop.box("frame", [0.23, 0.27, 0.24], [-w * 0.43, 0.415, d * 0.38]);
  handwheel(shop, [-w * 0.43, 0.415, d * 0.45], 0.067);
}
