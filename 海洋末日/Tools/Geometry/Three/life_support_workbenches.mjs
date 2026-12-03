import { Vector3 } from "three";
import { Shop, gauge, group, handwheel, lamp, pipeFlanges } from "./life_support_geometry.mjs";

const X = new Vector3(1, 0, 0);
const Y = new Vector3(0, 1, 0);
const Z = new Vector3(0, 0, 1);

function tracer(id, ids) { return ids.includes(id); }

function desk(shop, w, d, height = 0.52) {
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      const x = sx * w * 0.38;
      const z = sz * d * 0.34;
      shop.box("frame", [0.083, height - 0.08, 0.080], [x, (height + 0.08) / 2, z]);
      shop.bolt([x, height + 0.066, z]);
    }
    shop.pipe("iron", 0.028, [sx * w * 0.38, 0.15, -d * 0.32], [sx * w * 0.38, 0.15, d * 0.32]);
  }
  shop.box("steel", [w * 0.84, 0.088, d * 0.76], [0, height + 0.015, 0], 0.023);
}

function movement(parent, motions, node, at, kind, axis, amount, builder) {
  const part = group(parent, node, at);
  const shop = new Shop();
  builder(shop);
  shop.finish(part);
  motions.push({ node, kind, axis, amount });
}

function dividedTray(shop, w, d, x, y, z, count, base = "wood") {
  shop.box(base, [w, 0.040, d], [x, y, z], 0.004);
  for (const side of [-1, 1]) shop.box("steel", [w, 0.065, 0.041], [x, y + 0.052, z + side * d * 0.5]);
  for (let i = 0; i <= count; i += 1) {
    shop.box("frame", [0.022, 0.064, d], [x + (i / count - 0.5) * w, y + 0.050, z]);
  }
}

function breeding(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  desk(shop, w, d, 0.67);
  const tint = id.startsWith("wheat") ? "amber" : (id.startsWith("potato") ? "copper" : "teal");
  const vesselRadius = Math.min(w * 0.16, d * 0.20);
  for (const side of [-1, 1]) {
    const x = side * w * 0.21;
    const z = d * 0.11;
    shop.cylinder(tint, vesselRadius, vesselRadius * 0.75, 0.21, [x, 0.806, z], Y, 30);
    shop.torus("steel", vesselRadius * 0.99, 0.018, [x, 0.92, z], Y);
    shop.cylinder("earth", vesselRadius * 0.91, vesselRadius * 0.91, 0.015, [x, 0.919, z], Y, 27);
    shop.pipe("steel", 0.013, [x, 0.89, z - vesselRadius * 0.6], [x, 1.06, z - vesselRadius * 0.6]);
    shop.box("pale", [0.057, 0.056, 0.012], [x + 0.016, 1.055, z - vesselRadius * 0.56]);
  }
  shop.box("amber", [w * 0.07, 0.037, d * 0.35], [0, 0.73, -d * 0.17]);
  movement(parent, steps, "ShuttleTravel", [0, 0.741, -d * 0.25], "slide", [0, 0, 1], d * 0.14, (part) => {
    dividedTray(part, w * 0.14, d * 0.16, 0, 0, 0, 2);
  });
  lamp(parent, shop, [w * 0.34, 0.75, -d * 0.26]);
}

function press(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  const vertical = w < d;
  const tall = ["aquafeed_press", "potting_tray_press"].includes(id);
  const wire = ["tide_line_press", "buoy_hook_repair"].includes(id);
  desk(shop, w, d, tall ? 0.46 : 0.59);
  const latch = w * 0.30;
  const top = tall ? 1.17 : (wire ? 0.99 : 0.89);
  const at = tall ? 0.57 : 0.67;
  for (const x of [-latch, latch]) {
    shop.pipe("frame", 0.047, [x, at, -d * 0.14], [x, top, -d * 0.14]);
    shop.box("copper", [0.094, 0.039, d * 0.58], [x, at, 0]);
  }
  shop.box(wire ? "blue" : "frame", [w * 0.66, 0.09, d * 0.21], [0, top, -d * 0.14], 0.021);
  dividedTray(shop, w * 0.46, d * 0.41, 0, at + 0.03, d * 0.09, tall ? 5 : 3, "iron");
  if (wire) {
    shop.torus("steel", Math.min(w, d) * 0.115, 0.021, [w * 0.28, at + 0.12, d * 0.17], Y);
    shop.torus("copper", Math.min(w, d) * 0.070, 0.018, [w * 0.29, at + 0.13, d * 0.17], Y);
  } else if (tall) {
    shop.cylinder("blue", 0.12, 0.17, 0.32, [0, top + 0.13, -d * 0.15], Y, 20);
  } else {
    pipeFlanges(shop, [[w * 0.30, at, -d * 0.22], [w * 0.33, at + 0.20, -d * 0.22], [w * 0.19, at + 0.20, -d * 0.22]], 0.018);
  }
  handwheel(shop, [w * 0.31, top - 0.09, d * 0.09], 0.073, vertical ? "z" : "x");
  movement(parent, steps, "WorkSlide", [0, top - 0.14, -d * 0.10], "slide", [0, -1, 0], tall ? 0.19 : 0.11, (part) => {
    part.cylinder("steel", 0.042, 0.042, 0.21, [0, 0.025, 0], Y, 18);
    part.box(wire ? "steel" : "iron", [w * 0.27, 0.054, d * 0.21], [0, -0.09, 0]);
  });
  lamp(parent, shop, [w * 0.28, top + 0.062, -d * 0.14]);
}

function loom(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  const openMesh = tracer(id, ["soil_mesh_loom", "seed_net_loom", "intake_screen_mending", "bivalve_mesh_repair"]);
  desk(shop, w, d, 0.43);
  const upper = id === "windbreak_loom" || id === "hatchery_cloth_loom" ? 1.03 : 0.74;
  const color = openMesh ? "teal" : (id === "coco_wick_loom" ? "wood" : "amber");
  for (const sides of [-1, 1]) {
    const x = sides * w * 0.38;
    shop.pipe("frame", 0.046, [x, 0.44, -d * 0.26], [x, upper + 0.08, -d * 0.26]);
    shop.pipe("steel", 0.024, [x, 0.48, d * 0.29], [x, upper, -d * 0.26]);
  }
  shop.pipe("iron", 0.055, [-w * 0.37, upper, -d * 0.26], [w * 0.37, upper, -d * 0.26]);
  const cords = Math.max(5, Math.round(w / 0.091));
  for (let i = 0; i < cords; i += 1) {
    const x = (i / (cords - 1) - 0.5) * w * 0.64;
    shop.pipe(color, openMesh ? 0.009 : 0.015, [x, upper, -d * 0.25], [x, 0.52, d * 0.25], 7);
  }
  for (let i = 0; i < 7; i += 1) {
    const t = i / 7;
    shop.pipe("steel", 0.006, [-w * 0.32, upper + (0.52 - upper) * t, -d * 0.25 + d * 0.5 * t], [w * 0.32, upper + (0.52 - upper) * t, -d * 0.25 + d * 0.5 * t], 7);
  }
  movement(parent, steps, "WorkRotor", [0, 0.55, d * 0.26], "spin", [1, 0, 0], 0.48, (part) => {
    part.cylinder(color, 0.094, 0.094, w * 0.65, [0, 0, 0], X);
    for (const side of [-1, 1]) part.cylinder("steel", 0.11, 0.11, 0.029, [side * w * 0.337, 0, 0], X);
  });
  handwheel(shop, [w * 0.42, 0.55, d * 0.25], 0.091, "x");
}

function mixer(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  const compost = id.includes("compost");
  const drum = id === "compost_turner" || id === "mulch_shredder" || id === "shell_grit_grinder" || id === "kitchen_mill";
  const s = Math.min(w, d);
  const chamber = [0, drum ? 0.61 : 0.54, -d * 0.08];
  for (const sign of [-1, 1]) shop.box("frame", [0.112, 0.29, d * 0.48], [sign * w * 0.29, 0.27, 0]);
  if (drum) {
    const radius = Math.max(0.15, s * 0.19);
    const length = w * (compost ? 0.67 : 0.49);
    shop.box("steel", [length * 0.81, 0.09, s * 0.58], [0, 0.23, d * 0.11]);
    movement(parent, steps, "WorkRotor", chamber, "spin", [1, 0, 0], 0.42, (part) => {
      part.cylinder(compost ? "frame" : "blue", radius, radius, length, [0, 0, 0], X, 36);
      for (const end of [-1, 1]) {
        part.torus("steel", radius + 0.012, 0.030, [end * length * 0.45, 0, 0], X);
        part.cylinder("iron", radius * 0.59, radius * 0.60, 0.044, [end * length * 0.53, 0, 0], X, 18);
      }
      for (let i = 0; i < 7; i += 1) {
        const angle = i * Math.PI * 2 / 7;
        part.pipe("copper", 0.014, [-length * 0.43, Math.sin(angle) * radius, Math.cos(angle) * radius], [length * 0.43, Math.sin(angle) * radius, Math.cos(angle) * radius]);
      }
    });
    shop.cylinder(compost ? "green" : "amber", 0.13, 0.095, 0.18, [-w * 0.13, chamber[1] + radius + 0.09, chamber[2]], Y, 15);
    handwheel(shop, [w * 0.42, chamber[1], chamber[2]], 0.104, "x");
  } else {
    const radius = s * 0.30;
    shop.cylinder(compost ? "green" : "frame", radius * 1.05, radius * 0.76, 0.43, chamber, Y, 32);
    shop.cylinder("earth", radius * 0.96, radius * 0.96, 0.022, [0, chamber[1] + 0.18, chamber[2]], Y, 32);
    shop.torus("copper", radius, 0.030, [0, chamber[1] + 0.22, chamber[2]], Y);
    movement(parent, steps, "WorkRotor", [0, chamber[1] + 0.228, chamber[2]], "spin", [0, 1, 0], 0.39, (part) => {
      for (const angle of [0, 2.09, 4.19]) part.pipe("steel", 0.038, [0, 0, 0], [radius * Math.cos(angle) * 0.87, 0, radius * Math.sin(angle) * 0.87]);
    });
    shop.box("iron", [s * 0.35, 0.092, d * 0.26], [0, 0.35, d * 0.29]);
  }
  lamp(parent, shop, [w * 0.34, 0.82, d * 0.28]);
}

function wetStation(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  const probe = id.includes("probe") || id.includes("sensor");
  const long = id === "raised_bed_drain" || id === "mesh_cleaner";
  desk(shop, w, d, long ? 0.37 : 0.54);
  const top = long ? 0.47 : 0.64;
  const x = -w * 0.17;
  const z = d * 0.11;
  if (probe) {
    shop.box("blue", [w * 0.55, 0.28, d * 0.24], [x + w * 0.09, 0.78, -d * 0.23]);
    shop.box("pale", [w * 0.31, 0.11, 0.020], [x + w * 0.09, 0.818, -d * 0.103]);
    for (const side of [-1, 0, 1]) {
      const px = x + w * 0.16 * side;
      shop.cylinder("glass", 0.041, 0.041, 0.20, [px, 0.74, z], Y, 20);
      shop.cylinder("teal", 0.052, 0.053, 0.023, [px, 0.66, z], Y, 18);
    }
  } else {
    dividedTray(shop, w * 0.52, d * 0.42, x, top, z, long ? 3 : 4, "blue");
    shop.box("pool", [w * 0.43, 0.009, d * 0.36], [x, top + 0.04, z]);
  }
  pipeFlanges(shop, [[w * 0.29, top + 0.02, -d * 0.15], [w * 0.29, top + 0.30, -d * 0.15], [x, top + 0.30, -d * 0.15]], 0.028, "teal");
  handwheel(shop, [w * 0.29, top + 0.16, d * 0.11], Math.min(w, d) * 0.079, "z", "amber");
  gauge(parent, shop, [w * 0.24, top + 0.32, d * 0.18], steps);
  movement(parent, steps, "WorkSlide", [x, top + 0.31, z], "slide", [0, -1, 0], 0.12, (part) => {
    part.pipe("steel", 0.016, [0, 0.04, 0], [0, -0.16, 0]);
    part.box("amber", [0.089, 0.063, 0.124], [0, 0.052, 0]);
  });
  lamp(parent, shop, [w * 0.35, top + 0.03, -d * 0.27]);
}

function distributor(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  desk(shop, w, d, 0.46);
  const at = [0, 0.86, -d * 0.13];
  const large = id === "compost_doser" || id === "fertilizer_doser";
  const radius = Math.min(w, d) * (large ? 0.235 : 0.165);
  shop.cylinder(large ? "green" : "amber", radius, radius * 0.53, 0.39, at, Y, 32);
  shop.torus("steel", radius, 0.021, [at[0], at[1] + 0.203, at[2]], Y);
  shop.cylinder("earth", radius * 0.92, radius * 0.91, 0.019, [at[0], at[1] + 0.175, at[2]], Y);
  pipeFlanges(shop, [[0, 0.67, -d * 0.13], [0, 0.60, -d * 0.13], [0, 0.55, d * 0.18]], 0.049);
  dividedTray(shop, w * 0.50, d * 0.28, 0, 0.53, d * 0.22, large ? 2 : 4);
  movement(parent, steps, "WorkRotor", [0, 0.68, -d * 0.11], "spin", [1, 0, 0], 0.37, (part) => handwheel(part, [0, 0, 0], 0.082, "x"));
  lamp(parent, shop, [w * 0.34, 0.59, d * 0.23]);
}

function assembly(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  const racking = tracer(id, ["study_seed_storage", "thermal_rations_shelf", "fish_stock_crating", "oyster_tray_assembly", "prep_boats_cutting", "fish_chill_case"]);
  const insulated = id.includes("chill") || id.includes("rations") || id.includes("smoked");
  const electronic = id.includes("coil") || id.includes("electrode") || id.includes("impeller");
  const height = racking ? 0.45 : 0.53;
  desk(shop, w, d, height);
  if (racking) {
    for (const x of [-w * 0.37, w * 0.37]) {
      shop.pipe("frame", 0.030, [x, 0.47, -d * 0.26], [x, 1.02, -d * 0.26]);
      shop.pipe("steel", 0.024, [x, 0.50, d * 0.21], [x, 0.91, -d * 0.26]);
    }
    for (const level of [0.58, 0.86]) {
      dividedTray(shop, w * 0.70, d * 0.42, 0, level, -d * 0.07, id === "study_seed_storage" ? 5 : 3, insulated ? "blue" : "wood");
      for (const x of [-w * 0.22, 0, w * 0.22]) shop.box(insulated ? "pale" : "amber", [w * 0.11, 0.080, d * 0.17], [x, level + 0.09, -d * 0.07]);
    }
  } else if (electronic) {
    for (const x of [-w * 0.25, -w * 0.09, w * 0.07]) {
      const color = id.includes("electrode") ? "pale" : "copper";
      shop.cylinder("iron", 0.077, 0.077, 0.16, [x, height + 0.17, -d * 0.15], Z, 23);
      for (const z of [-d * 0.15 - 0.066, -d * 0.15 - 0.024, -d * 0.15 + 0.024, -d * 0.15 + 0.066]) shop.torus(color, 0.081, 0.013, [x, height + 0.17, z]);
    }
    shop.box("blue", [w * 0.26, 0.22, d * 0.30], [w * 0.24, height + 0.16, -d * 0.17]);
    gauge(parent, shop, [w * 0.23, height + 0.19, 0], steps);
  } else {
    const color = id.includes("float") ? "amber" : (id.includes("grit") ? "sand" : "teal");
    for (const side of [-1, 1]) {
      const x = side * w * 0.21;
      const radius = Math.min(w, d) * 0.08;
      shop.cylinder(color, radius, radius * 0.93, 0.12, [x, height + 0.12, -d * 0.16], Y, 22);
      shop.torus("steel", radius * 0.86, 0.017, [x, height + 0.18, -d * 0.16], Y);
    }
    shop.plates("wood", [0, height + 0.075, d * 0.11], w * 0.7, d * 0.37, 10);
  }
  movement(parent, steps, "WorkSlide", [0, height + 0.10, d * 0.19], "slide", [0, 0, 1], d * 0.085, (part) => {
    dividedTray(part, w * 0.37, d * 0.20, 0, 0, 0, 2, "iron");
  });
  lamp(parent, shop, [w * 0.35, height + 0.15, d * 0.25]);
}

function sieve(spec, parent, shop, steps) {
  const { id, w, d } = spec;
  desk(shop, w, d, 0.47);
  const high = id === "dry_seed_sorter";
  const y = high ? 0.87 : 0.61;
  const pivot = [0, y, -d * 0.06];
  for (const side of [-1, 1]) shop.pipe("frame", 0.031, [w * 0.32 * side, 0.52, -d * 0.28], [w * 0.32 * side, y, -d * 0.14]);
  if (high) shop.cylinder("amber", 0.173, 0.095, 0.23, [0, 1.06, -d * 0.20], Y, 18);
  movement(parent, steps, "WorkTray", pivot, "swing", [1, 0, 0], 0.13, (part) => {
    for (const side of [-1, 1]) part.box("copper", [0.038, 0.15, d * 0.56], [side * w * 0.32, 0.06, 0]);
    for (let i = 0; i < 12; i += 1) {
      const x = w * (i / 11 - 0.5) * 0.64;
      part.pipe("steel", 0.008, [x, 0, -d * 0.26], [x, 0, d * 0.26]);
    }
    for (let i = 0; i < 6; i += 1) {
      const z = d * (i / 5 - 0.5) * 0.52;
      part.pipe("iron", 0.009, [-w * 0.32, 0, z], [w * 0.32, 0, z]);
    }
  });
  dividedTray(shop, w * 0.60, d * 0.25, 0, 0.54, d * 0.24, high ? 4 : 3, "wood");
  lamp(parent, shop, [w * 0.33, y + 0.10, -d * 0.25]);
}

const stations = [
  [breeding, ["crop_breeding_station", "wheat_breeding_station", "potato_breeding_station"]],
  [press, ["seed_packet_press", "potting_tray_press", "tide_line_press", "aquafeed_press", "buoy_hook_repair"]],
  [loom, ["coco_wick_loom", "soil_mesh_loom", "windbreak_loom", "intake_screen_mending", "seed_net_loom", "seaweed_line_station", "hatchery_cloth_loom", "bivalve_mesh_repair"]],
  [mixer, ["compost_turner", "loam_worktable", "mulch_shredder", "leaf_composter", "peat_tray_blender", "shell_grit_grinder", "kitchen_mill"]],
  [wetStation, ["capillary_irrigator", "raised_bed_drain", "sprinkler_head_assembly", "humidity_probe_rack", "salinity_probe_repair", "oxygen_sensor_service", "aerator_head_maker", "mesh_cleaner"]],
  [distributor, ["fertilizer_doser", "compost_doser", "bait_pellet_doser"]],
  [sieve, ["harvest_counter", "soil_sieve", "dry_seed_sorter"]],
  [assembly, [
    "agricultural_test_tray", "study_seed_storage", "oyster_tray_assembly", "net_float_service", "fish_chill_case",
    "fish_stock_crating", "feed_liner_bench", "thermal_rations_shelf", "smoked_stock_pack", "prep_boats_cutting",
    "aqua_pump_impeller", "eel_support_coil_bench", "eel_electrode_partition",
  ]],
];

export const workbenches = new Map(stations.flatMap(([build, names]) => names.map((name) => [name, build])));

export function workbenchFittings(spec, shop) {
  const { id, w, d } = spec;
  const x = w * 0.31;
  const z = -d * 0.27;
  switch (id) {
    case "sprinkler_head_assembly":
      for (const branch of [-1, 0, 1]) {
        const px = w * branch * 0.20;
        pipeFlanges(shop, [[px, 0.67, z], [px, 0.93, z], [px, 0.93, z + 0.09]], 0.014);
      }
      break;
    case "aerator_head_maker":
      for (const branch of [-1, 0, 1]) {
        const px = w * branch * 0.20;
        shop.cylinder("pale", 0.037, 0.031, 0.20, [px, 0.75, z], Y, 12);
        shop.torus("teal", 0.039, 0.009, [px, 0.84, z], Y);
      }
      break;
    case "peat_tray_blender":
      dividedTray(shop, w * 0.67, d * 0.32, 0, 0.34, d * 0.24, 4, "wood");
      break;
    case "shell_grit_grinder":
      dividedTray(shop, w * 0.62, d * 0.32, 0, 0.32, d * 0.24, 3, "sand");
      break;
    case "kitchen_mill":
      shop.cylinder("pale", 0.106, 0.086, 0.25, [-x, 0.32, d * 0.24], Y, 24);
      shop.torus("iron", 0.105, 0.014, [-x, 0.46, d * 0.24], Y);
      break;
    case "intake_screen_mending":
      for (const height of [0.59, 0.66, 0.73]) shop.pipe("steel", 0.020, [-x, height, d * 0.25], [x, height, d * 0.25]);
      break;
    case "seed_net_loom":
      for (const side of [-1, 1]) shop.torus("copper", 0.093, 0.016, [x * side, 0.81, z], X);
      break;
    case "bivalve_mesh_repair":
      for (const side of [-1, 1]) shop.box("blue", [0.07, 0.049, d * 0.63], [x * side, 0.47, 0]);
      break;
    case "hatchery_cloth_loom":
      shop.cylinder("pale", 0.088, 0.088, w * 0.61, [0, 0.87, z + 0.12], X, 18);
      break;
    case "salinity_probe_repair":
      shop.cylinder("glass", 0.061, 0.061, 0.23, [x, 0.71, z], Y, 18);
      shop.cylinder("pale", 0.063, 0.068, 0.032, [x, 0.84, z], Y, 15);
      break;
    case "oxygen_sensor_service":
      shop.cylinder("blue", 0.080, 0.080, 0.29, [x, 0.72, z], Y, 21);
      shop.torus("steel", 0.079, 0.015, [x, 0.876, z], Y);
      break;
    case "fish_stock_crating":
      for (const side of [-1, 1]) {
        shop.box("blue", [w * 0.26, 0.11, d * 0.21], [side * w * 0.17, 0.68, 0]);
        shop.pipe("steel", 0.018, [side * w * 0.17 - 0.06, 0.76, 0], [side * w * 0.17 + 0.06, 0.76, 0]);
      }
      break;
    case "net_float_service":
      for (const side of [-1, 1]) shop.torus("amber", 0.097, 0.029, [side * w * 0.22, 0.68, 0], Y);
      break;
    case "feed_liner_bench":
      shop.box("pale", [w * 0.29, 0.046, d * 0.34], [-w * 0.19, 0.66, 0], 0.012);
      break;
    case "smoked_stock_pack":
      for (const side of [-1, 0, 1]) shop.cylinder("pale", 0.041, 0.043, 0.13, [side * w * 0.13, 0.67, z + 0.10], Y, 16);
      break;
    case "buoy_hook_repair":
      for (const side of [-1, 1]) shop.torus("steel", 0.079, 0.013, [side * w * 0.15, 0.71, d * 0.11], Y);
      break;
    case "fish_chill_case":
      shop.box("blue", [w * 0.52, 0.23, d * 0.28], [0, 0.61, d * 0.16], 0.029);
      shop.pipe("steel", 0.014, [-w * 0.13, 0.72, d * 0.27], [w * 0.13, 0.72, d * 0.27]);
      break;
    case "thermal_rations_shelf":
      for (const pos of [-1, 0, 1]) shop.cylinder("pale", 0.044, 0.036, 0.119, [pos * w * 0.14, 0.75, d * 0.16], Y, 18);
      break;
    case "aqua_pump_impeller":
      shop.cylinder("teal", 0.118, 0.118, 0.087, [x, 0.66, d * 0.21], Z, 26);
      shop.torus("steel", 0.108, 0.014, [x, 0.66, d * 0.26]);
      break;
  }
}
