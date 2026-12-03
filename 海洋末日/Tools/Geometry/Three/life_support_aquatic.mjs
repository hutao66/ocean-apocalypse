import { CylinderGeometry, Quaternion, SphereGeometry, Vector3 } from "three";
import { Shop, group, handwheel, pipeFlanges, gauge, lamp } from "./life_support_geometry.mjs";

export const aquatic = new Set([
  "fish_pen", "shrimp_pen", "seaweed_rack", "galley", "fishing_raft", "shore_cast_net", "shellfish_trap",
  "puffer_oxygenator", "shark_mixer", "mantis_hammer", "urchin_brush", "pelican_sorter", "conch_pump", "revival_chamber",
]);

const xAxis = new Vector3(1, 0, 0);
const yAxis = new Vector3(0, 1, 0);
const zAxis = new Vector3(0, 0, 1);

function motion(parent, list, name, at, kind, axis, amount) {
  const node = group(parent, name, at);
  list.push({ node: name, kind, axis, amount });
  return node;
}

function screen(shop, x, y, z, width, height, alongZ = false) {
  const scale = Math.round(width / 0.10);
  const getPoint = (u, v) => alongZ ? [x, v, z + u] : [x + u, v, z];
  for (let i = 0; i <= scale; i += 1) {
    const u = width * (i / scale - 0.5);
    shop.pipe("steel", 0.007, getPoint(u, y), getPoint(u, y + height), 6);
  }
  for (let i = 0; i <= 4; i += 1) {
    const v = y + height * i / 4;
    shop.pipe("iron", 0.010, getPoint(-width / 2, v), getPoint(width / 2, v), 6);
  }
}

function tank(shop, width, depth, x, z, style) {
  const tint = style === "shrimp" ? "blue" : "frame";
  shop.box(tint, [width, 0.093, depth], [x, 0.155, z], 0.03);
  shop.box(style === "shrimp" ? "sand" : "rubber", [width * 0.91, 0.028, depth * 0.89], [x, 0.217, z]);
  const top = style === "shrimp" ? 0.42 : 0.65;
  for (const sx of [-1, 1]) {
    const fx = x + sx * width * 0.48;
    shop.box(tint, [0.082, 0.079, depth], [fx, top, z]);
    screen(shop, fx, 0.24, z, depth * 0.91, top - 0.25, true);
    for (const sz of [-1, 1]) {
      const fz = z + sz * depth * 0.46;
      shop.box("teal", [0.078, top - 0.15, 0.078], [fx, (top + 0.18) / 2, fz]);
      shop.bolt([fx, top + 0.050, fz]);
    }
  }
  for (const side of [-1, 1]) {
    const fz = z + side * depth * 0.47;
    shop.box(tint, [width, 0.077, 0.080], [x, top, fz]);
    screen(shop, x, 0.24, fz, width * 0.92, top - 0.25);
  }
  shop.box("pool", [width * 0.91, 0.011, depth * 0.90], [x, top - 0.095, z], 0.002);
  return top;
}

function aquaculture(spec, parent, shop, list) {
  const { id, w, d } = spec;
  if (id === "seaweed_rack") {
    for (const s of [-1, 1]) {
      const x = s * w * 0.41;
      shop.box("blue", [0.15, 0.09, d * 0.89], [x, 0.155, 0]);
      for (const z of [-d * 0.35, d * 0.35]) shop.pipe("steel", 0.034, [x, 0.18, z], [x, 0.63, z]);
    }
    for (const z of [-d * 0.35, -d * 0.12, d * 0.12, d * 0.35]) {
      shop.pipe("copper", 0.019, [-w * 0.42, 0.61, z], [w * 0.42, 0.61, z]);
      for (let index = 0; index < 6; index += 1) {
        const x = w * (index / 5 - 0.5) * 0.76;
        shop.tube("rubber", 0.012, [[x, 0.61, z], [x + 0.011, 0.41, z], [x - 0.042, 0.20, z + 0.020]]);
        shop.cylinder("pale", 0.028, 0.028, 0.026, [x, 0.42, z], yAxis, 10);
      }
    }
    group(parent, "LiveStockCenter", [0, 0.25, 0]);
    return;
  }
  const top = tank(shop, w * 0.73, d * 0.83, -w * 0.062, 0, id === "shrimp_pen" ? "shrimp" : "fish");
  const x = w * 0.35;
  pipeFlanges(shop, [[x, 0.17, d * 0.22], [x, top + 0.14, d * 0.22], [w * 0.12, top + 0.14, d * 0.22]], 0.032);
  const at = [x, top + 0.088, -d * 0.20];
  shop.cylinder("blue", 0.122, 0.141, 0.19, at, yAxis, 24);
  const impeller = new Shop();
  const pivot = motion(parent, list, "WaterImpeller", [at[0], at[1] + 0.104, at[2]], "spin", [0, 1, 0], 0.55);
  for (const angle of [0, 1.57, 3.14, 4.71]) impeller.pipe("steel", 0.019, [0, 0, 0], [0.099 * Math.sin(angle), 0, 0.10 * Math.cos(angle)]);
  impeller.finish(pivot);
  group(parent, "LiveStockCenter", [-w * 0.07, top - 0.17, 0]);
  lamp(parent, shop, [x, top + 0.19, at[2]]);
}

function animalWork(spec, parent, shop, list) {
  const { id, w, d } = spec;
  if (id === "pelican_sorter") {
    const perchX = -w * 0.25;
    for (const side of [-1, 1]) {
      const x = perchX + side * w * 0.16;
      shop.pipe("frame", 0.038, [x, 0.13, d * 0.14], [x, 0.57, -d * 0.19]);
      shop.pipe("frame", 0.034, [x, 0.13, -d * 0.34], [x, 0.57, -d * 0.19]);
    }
    shop.plates("wood", [perchX, 0.58, -d * 0.19], w * 0.35, d * 0.44, 8, "teal");
    shop.pipe("wood", 0.047, [-w * 0.46, 0.70, -d * 0.19], [-w * 0.044, 0.70, -d * 0.19]);
    wetBed(shop, [-w * 0.24, 0, d * 0.22], w * 0.34, d * 0.41, 0.22, "sand");
    const tray = new Shop();
    tray.box("wood", [w * 0.51, 0.079, d * 0.46], [0, 0, 0]);
    for (const s of [-1, 1]) tray.box("steel", [0.057, 0.083, d * 0.46], [s * w * 0.248, 0.05, 0]);
    tray.finish(motion(parent, list, "WeightedSortingTray", [w * 0.17, 0.53, d * 0.05], "swing", [1, 0, 0], 0.23));
    group(parent, "LiveStockCenter", [perchX, 0.80, -d * 0.19]);
    return;
  }
  const horse = w * 0.25;
  const habitatX = -w * 0.195;
  const basinDepth = { puffer_oxygenator: 0.55, shark_mixer: 0.54, mantis_hammer: 0.38, urchin_brush: 0.32, conch_pump: 0.34 }[id];
  const substrate = { puffer_oxygenator: "blue", shark_mixer: "teal", mantis_hammer: "sand", urchin_brush: "iron", conch_pump: "sand" }[id];
  wetBed(shop, [habitatX, 0, 0], w * (id === "shark_mixer" ? 0.55 : 0.49), d * 0.83, basinDepth, substrate);
  const stockHeight = id === "mantis_hammer" || id === "conch_pump" || id === "urchin_brush" ? 0.24 : basinDepth - 0.10;
  group(parent, "LiveStockCenter", [habitatX, stockHeight, 0]);
  if (id === "mantis_hammer" || id === "urchin_brush" || id === "conch_pump") {
    for (let n = 0; n < 5; n += 1) {
      const size = 0.046 + (n % 3) * 0.014;
      const rock = new SphereGeometry(1, 8, 5);
      rock.scale(size * 1.41, size * 0.71, size);
      shop.add(id === "conch_pump" ? "pale" : "frame", rock, [habitatX - w * 0.15 + n * w * 0.053, 0.224, -d * 0.26 + (n % 2) * d * 0.081]);
    }
  }
  const machine = new Shop();
  const at = [horse, id === "puffer_oxygenator" ? 0.79 : 0.61, 0];
  switch (id) {
    case "puffer_oxygenator":
      shop.cylinder("pale", 0.147, 0.21, 0.65, [horse, 0.49, 0], yAxis, 28);
      for (const height of [0.32, 0.64]) shop.torus("frame", 0.173, 0.019, [horse, height, 0], yAxis);
      pipeFlanges(shop, [[horse, 0.80, 0], [horse, 0.91, 0], [-w * 0.12, 0.91, 0], [-w * 0.12, 0.64, 0]]);
      machine.cylinder("copper", 0.052, 0.079, 0.19, [0, 0, 0], yAxis, 18);
      machine.finish(motion(parent, list, "FloatCarriage", [horse, 0.51, d * 0.27], "slide", [0, 1, 0], 0.105));
      break;
    case "shark_mixer":
      shop.cylinder("blue", 0.35, 0.31, 0.39, [horse, 0.38, 0], yAxis, 34);
      shop.torus("steel", 0.35, 0.036, [horse, 0.59, 0], yAxis);
      shop.cylinder("earth", 0.32, 0.31, 0.018, [horse, 0.546, 0], yAxis, 28);
      for (const angle of [0, 2.09, 4.19]) machine.pipe("steel", 0.052, [0, 0, 0], [Math.cos(angle) * 0.28, 0, Math.sin(angle) * 0.28]);
      machine.finish(motion(parent, list, "SoilPaddles", at, "spin", [0, 1, 0], 0.30));
      break;
    case "mantis_hammer":
      simpleFrame(shop, [horse, 0, 0], w * 0.32, d * 0.65, 0.78);
      shop.box("pale", [0.35, 0.11, 0.26], [horse, 0.23, 0]);
      machine.cylinder("steel", 0.044, 0.044, 0.40, [0, 0, 0], yAxis, 18);
      machine.box("iron", [0.23, 0.13, 0.19], [0, -0.22, 0]);
      machine.finish(motion(parent, list, "SpringHammer", at, "slide", [0, -1, 0], 0.19));
      break;
    case "urchin_brush":
      simpleFrame(shop, [horse, 0, 0], w * 0.34, d * 0.68, 0.42);
      machine.cylinder("rubber", 0.112, 0.112, 0.56, [0, 0, 0], xAxis, 24);
      for (let i = 0; i < 12; i += 1) {
        const angle = i / 12 * Math.PI * 2;
        machine.pipe("copper", 0.014, [-0.27, Math.sin(angle) * 0.116, Math.cos(angle) * 0.116], [0.27, Math.sin(angle) * 0.116, Math.cos(angle) * 0.116]);
      }
      machine.finish(motion(parent, list, "ScreenBrush", at, "spin", [1, 0, 0], 0.50));
      break;
    case "conch_pump":
      shop.cylinder("frame", 0.16, 0.19, 0.33, [horse, 0.34, 0], yAxis, 28);
      pipeFlanges(shop, [[horse, 0.29, d * 0.22], [0.01, 0.29, d * 0.22], [0.01, 0.24, d * 0.36]], 0.051, "teal");
      machine.cylinder("steel", 0.046, 0.047, 0.34, [0, 0, 0], yAxis);
      machine.box("copper", [0.24, 0.078, 0.16], [0, 0.17, 0]);
      machine.finish(motion(parent, list, "IntakePlunger", at, "slide", [0, -1, 0], 0.14));
      break;
  }
  const consoleZ = d * 0.32;
  shop.box("frame", [0.19, 0.22, 0.114], [horse, 0.43, consoleZ], 0.021);
  shop.pipe("iron", 0.027, [horse, 0.12, consoleZ], [horse, 0.34, consoleZ]);
  gauge(parent, shop, [horse, 0.45, consoleZ + 0.064], list);
  const postZ = -d * 0.30;
  shop.pipe("frame", 0.032, [horse, 0.13, postZ], [horse, 0.72, postZ]);
  shop.box("amber", [0.115, 0.049, 0.12], [horse, 0.73, postZ], 0.012);
  lamp(parent, shop, [horse, 0.766, postZ]);
}

function wetBed(shop, center, width, depth, top, color) {
  const [x, , z] = center;
  const radiusX = width / 2;
  const radiusZ = depth / 2;
  const bottom = 0.17;
  const disk = new CylinderGeometry(1, 0.96, 0.12, 30);
  disk.scale(radiusX, 1, radiusZ);
  shop.add("frame", disk, [x, 0.139, z]);
  const liner = new CylinderGeometry(1, 1, 0.021, 30);
  liner.scale(radiusX * 0.88, 1, radiusZ * 0.89);
  shop.add(color, liner, [x, 0.205, z]);
  for (let side = 0; side < 24; side += 1) {
    const angle = side * Math.PI / 12;
    const next = (side + 1) * Math.PI / 12;
    const a = [x + Math.cos(angle) * radiusX, top, z + Math.sin(angle) * radiusZ];
    const b = [x + Math.cos(next) * radiusX, top, z + Math.sin(next) * radiusZ];
    const direction = new Vector3(b[0] - a[0], 0, b[2] - a[2]);
    const rotation = new Quaternion().setFromUnitVectors(new Vector3(1, 0, 0), direction.clone().normalize());
    const height = side < 12 ? Math.min(0.15, top - bottom) : top - bottom;
    const wall = [(a[0] + b[0]) / 2, bottom + height / 2, (a[2] + b[2]) / 2];
    shop.box(side < 12 ? "teal" : "frame", [direction.length() + 0.007, height, 0.038], wall, 0.003, rotation);
    if (side >= 12) shop.pipe("steel", 0.022, a, b, 8);
  }
  const surface = new CylinderGeometry(1, 1, 0.009, 36);
  surface.scale(radiusX * 0.91, 1, radiusZ * 0.91);
  shop.add("pool", surface, [x, Math.min(top - 0.026, 0.33), z]);
  pipeFlanges(shop, [[x - radiusX * 0.32, 0.21, z - radiusZ * 0.83],
    [x - radiusX * 0.32, top + 0.055, z - radiusZ * 0.83],
    [x - radiusX * 0.32, top + 0.055, z - radiusZ * 0.62]], 0.022, "teal");
}

function simpleFrame(shop, position, width, depth, top) {
  const [x, , z] = position;
  for (const s of [-1, 1]) {
    for (const t of [-1, 1]) shop.box("frame", [0.077, top - 0.11, 0.077], [x + s * width * 0.45, (top + 0.11) / 2, z + t * depth * 0.41]);
  }
  shop.box("steel", [width, 0.081, depth], [x, top, z]);
}

function fisheries(spec, parent, shop, list) {
  const { id, w, d } = spec;
  shop.plates("wood", [-w * 0.14, 0.118, 0], w * 0.58, d * 0.86, 9, "teal");
  if (id === "fishing_raft") {
    shop.box("amber", [w * 0.24, 0.19, d * 0.42], [-w * 0.25, 0.24, 0]);
    const rod = new Shop();
    rod.pipe("wood", 0.030, [-0.21, -0.081, 0], [0.27, 0.26, -0.09]);
    rod.pipe("steel", 0.013, [0.27, 0.26, -0.09], [0.59, 0.40, -0.20]);
    rod.pipe("pale", 0.004, [0.59, 0.40, -0.20], [0.59, -0.20, -0.20], 6);
    rod.torus("iron", 0.071, 0.022, [-0.09, 0, 0]);
    rod.finish(motion(parent, list, "FishingRod", [w * 0.135, 0.43, d * 0.16], "swing", [0, 0, -1], 0.20));
    return;
  }
  const winch = new Shop();
  winch.cylinder("copper", 0.113, 0.113, 0.31, [0, 0, 0], xAxis);
  for (const s of [-1, 1]) winch.cylinder("steel", 0.158, 0.158, 0.034, [s * 0.17, 0, 0], xAxis);
  winch.finish(motion(parent, list, "HaulWinch", [-w * 0.22, 0.39, d * 0.25], "spin", [1, 0, 0], 0.46));
  const beamX = w * 0.12;
  shop.pipe("frame", 0.065, [beamX, 0.12, -d * 0.32], [beamX, 0.90, -d * 0.32]);
  shop.pipe("steel", 0.044, [beamX, 0.87, -d * 0.32], [w * 0.34, 0.80, 0]);
  shop.pipe("copper", 0.013, [w * 0.34, 0.80, 0], [w * 0.34, 0.52, 0]);
  const catchGear = new Shop();
  if (id === "shellfish_trap") {
    const length = Math.min(d * 0.66, 0.56);
    catchGear.box("iron", [0.52, 0.05, length], [0, -0.35, 0]);
    for (const s of [-1, 1]) {
      screen(catchGear, s * 0.25, -0.33, 0, length, 0.26, true);
      screen(catchGear, 0, -0.33, s * length * 0.49, 0.50, 0.26);
    }
    catchGear.torus("copper", 0.108, 0.017, [0, -0.20, length * 0.50]);
  } else {
    catchGear.torus("copper", 0.35, 0.020, [0, -0.30, 0], yAxis);
    for (let i = 0; i < 18; i += 1) {
      const angle = i / 18 * Math.PI * 2;
      catchGear.pipe("iron", 0.012, [0, 0, 0], [Math.cos(angle) * 0.35, -0.30, Math.sin(angle) * 0.35]);
    }
  }
  catchGear.finish(motion(parent, list, "HoistedGear", [w * 0.34, 0.53, 0], "slide", [0, -1, 0], 0.16));
  lamp(parent, shop, [beamX, 0.86, -d * 0.32]);
}

function galley(spec, parent, shop, list) {
  const { w, d } = spec;
  simpleFrame(shop, [0, 0, -d * 0.11], w * 0.87, d * 0.67, 0.65);
  shop.box("blue", [w * 0.39, 0.46, d * 0.31], [w * 0.23, 0.405, -d * 0.10]);
  shop.box("iron", [w * 0.32, 0.29, 0.045], [w * 0.23, 0.419, d * 0.068]);
  shop.box("glass", [w * 0.24, 0.16, 0.044], [w * 0.23, 0.446, d * 0.080]);
  shop.pipe("steel", 0.026, [w * 0.10, 0.53, d * 0.105], [w * 0.35, 0.53, d * 0.105]);
  shop.cylinder("iron", 0.26, 0.22, 0.34, [-w * 0.213, 0.84, -d * 0.10], yAxis, 30);
  shop.torus("copper", 0.25, 0.023, [-w * 0.213, 1.013, -d * 0.10], yAxis);
  shop.cylinder("earth", 0.23, 0.23, 0.018, [-w * 0.213, 0.981, -d * 0.10], yAxis, 27);
  const paddle = new Shop();
  paddle.pipe("steel", 0.019, [-0.15, 0, 0], [0.15, 0, 0]);
  paddle.box("wood", [0.07, 0.062, 0.048], [0.13, -0.017, 0]);
  paddle.finish(motion(parent, list, "CookPotMixer", [-w * 0.213, 1.022, -d * 0.10], "spin", [0, 1, 0], 0.35));
  shop.plates("wood", [w * 0.23, 0.71, d * 0.12], w * 0.28, d * 0.27, 9);
  shop.pipe("iron", 0.067, [w * 0.34, 0.69, -d * 0.38], [w * 0.34, 1.28, -d * 0.38]);
  shop.cylinder("steel", 0.10, 0.081, 0.079, [w * 0.34, 1.28, -d * 0.38], yAxis, 22);
  lamp(parent, shop, [w * 0.30, 0.73, -d * 0.31]);
}

function revival(spec, parent, shop, list) {
  const { w, d } = spec;
  const center = [-w * 0.14, 0.68, -d * 0.06];
  const housing = group(parent, "InsulatedChamber", center);
  const hull = new Shop();
  const radius = Math.min(w, d) * 0.23;
  const half = d * 0.31;
  hull.cylinder("teal", radius, radius, half * 2, [0, 0, 0], zAxis, 40);
  for (const along of [-0.90, -0.54, 0.12, 0.63, 0.96]) hull.torus("steel", radius * 0.99, 0.040, [0, 0, along * half]);
  for (const s of [-1, 1]) {
    hull.box("frame", [0.12, 0.39, half * 1.72], [s * radius * 0.71, -0.37, 0]);
    hull.pipe("copper", 0.021, [s * radius * 0.98, 0.066, -half * 0.86], [s * radius * 0.98, 0.066, half * 0.79]);
  }
  hull.finish(housing);
  const hatch = group(housing, "Hatch", [0, 0, half + 0.05]);
  const door = new Shop();
  door.cylinder("iron", radius * 0.95, radius * 0.95, 0.087, [0, 0, 0], zAxis, 42);
  door.torus("copper", radius * 0.80, 0.035, [0, 0, 0.049]);
  door.cylinder("blue", radius * 0.67, radius * 0.67, 0.033, [0, 0, 0.044], zAxis, 38);
  door.cylinder("glass", radius * 0.57, radius * 0.57, 0.024, [0, 0, 0.061], zAxis, 38);
  for (let i = 0; i < 8; i += 1) {
    const angle = i / 8 * Math.PI * 2;
    door.bolt([Math.sin(angle) * radius * 0.86, Math.cos(angle) * radius * 0.86, 0.068], 0.014, zAxis);
  }
  door.box("amber", [0.15, 0.073, 0.072], [-radius * 0.68, -0.073, 0.09]);
  door.box("copper", [0.060, 0.18, 0.068], [-radius * 0.48, -0.14, 0.10]);
  door.finish(hatch);
  const console = w * 0.29;
  shop.box("iron", [w * 0.225, 0.64, d * 0.36], [console, 0.44, -d * 0.095]);
  shop.box("amber", [w * 0.25, 0.069, d * 0.37], [console, 0.78, -d * 0.095]);
  gauge(parent, shop, [console, 0.61, d * 0.096], list);
  lamp(parent, shop, [console, 0.84, -d * 0.14]);
  const care = group(parent, "CareTray", [console, 0.22, d * 0.30]);
  const tray = new Shop();
  tray.plates("wood", [0, 0, 0], w * 0.25, d * 0.26, 6);
  for (const s of [-1, 1]) tray.box("copper", [0.054, 0.084, d * 0.26], [s * w * 0.12, 0.054, 0]);
  tray.finish(care);
}

export function buildAquatic(spec, parent, shop, list) {
  if (spec.id === "revival_chamber") revival(spec, parent, shop, list);
  else if (spec.id === "galley") galley(spec, parent, shop, list);
  else if (["fish_pen", "shrimp_pen", "seaweed_rack"].includes(spec.id)) aquaculture(spec, parent, shop, list);
  else if (["fishing_raft", "shore_cast_net", "shellfish_trap"].includes(spec.id)) fisheries(spec, parent, shop, list);
  else animalWork(spec, parent, shop, list);
}
