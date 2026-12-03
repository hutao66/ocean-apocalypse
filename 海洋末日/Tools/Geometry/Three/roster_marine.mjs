import { Vector3 } from "three";

const UP = [0, 1, 0];

function eyes(b, x, y, z, size, tint = "#b19b6d") {
  b.pair((s, side) => {
    b.oval(side + "EyeRing", [x, y, s * z], [size, size * 0.83, size * 0.44], tint, "Head");
    b.oval(side + "Eye", [x + size * 0.18, y, s * (z + size * 0.23)], [size * 0.53, size * 0.53, size * 0.28], b.dark, "Head");
  });
}

function flippers(b, root, tips, tint) {
  b.pair((s, label) => {
    const name = "Flipper" + label;
    const place = ([x, y, z]) => [x, y, s * z];
    b.bone(name, "Spine", place(root), place(tips[1]));
    b.blade(label + "Flipper", [root, ...tips].map(place), tint, name, 0.075);
  });
}

function pinniped(b, otter) {
  b.swimmer = true;
  b.tube("Torso", [[-0.84, -0.01, 0, 0.052, 0.079], [-0.54, -0.025, 0, 0.201, 0.176], [-0.19, 0.02, 0, 0.269, 0.228],
    [0.22, 0.04, 0, 0.218, 0.226], [0.44, 0.09, 0, 0.116, 0.131]], b.main, "Spine", UP, 37, 21);
  b.bone("Neck", "Spine", [0.24, 0.06, 0], [0.56, otter ? 0.13 : 0.40, 0]);
  b.bone("Head", "Neck", [0.56, otter ? 0.13 : 0.40, 0], [0.89, otter ? 0.15 : 0.44, 0]);
  const height = otter ? 0.15 : 0.43;
  b.tube("Neck", [[0.17, 0.046, 0, 0.185, 0.180], [0.37, height * 0.63, 0, otter ? 0.144 : 0.193, otter ? 0.130 : 0.175],
    [0.62, height, 0, 0.124, 0.119]], b.main, "Neck", UP, 26, 14,
    (x) => ["Spine", "Neck", Math.max(0, Math.min(1, (x - 0.23) / 0.21))]);
  b.oval("Skull", [0.68, height, 0], [otter ? 0.205 : 0.175, otter ? 0.155 : 0.133, otter ? 0.155 : 0.121], otter ? b.belly : b.main, "Head");
  b.oval("Muzzle", [0.833, height - 0.032, 0], [0.13, otter ? 0.083 : 0.068, otter ? 0.109 : 0.079], b.belly, "Head");
  b.oval("Nose", [0.933, height - 0.022, 0], [0.04, 0.035, 0.061], b.dark, "Head");
  eyes(b, 0.728, height + 0.041, 0.113, 0.031);
  b.pair((s, label) => {
    b.oval(label + "Ear", [0.563, height + 0.074, s * 0.122], [0.047, 0.055, 0.025], b.main, "Head");
    b.oval(label + "ExternalEarFold", [0.565, height + 0.087, s * 0.141], [0.022, 0.036, 0.009], b.dark, "Head", [s * 23, 0, 0], 0.72);
    b.oval(label + "WhiskerPad", [0.836, height - 0.040, s * 0.058], [0.081, 0.045, 0.051], b.belly, "Head");
    for (let i = 0; i < 4; i += 1) {
      b.horn(label + "Whisker" + i, [[0.859, height - 0.057 + i * 0.012, s * 0.079, 0.004],
        [0.91 - i * 0.015, height - 0.052 + i * 0.012, s * (0.143 + i * 0.01), 0.0015]], b.hornColor, "Head");
    }
    b.blade(label + "HindPaddle", [[-0.59, -0.04, s * 0.085], [-0.79, -0.082, s * 0.17], [-1.00, -0.13, s * 0.28],
      [-1.06, -0.14, s * 0.195], [-0.96, -0.16, s * 0.088]], b.accent, "TailBase", 0.075);
  });
  if (otter) {
    b.tail("TaperedTail", [[-0.63, -0.04, 0, 0.12, 0.063], [-0.97, -0.10, 0.03, 0.083, 0.043], [-1.22, -0.13, 0.09, 0.041, 0.023],
      [-1.51, -0.09, 0.11, 0.007, 0.010]]);
    flippers(b, [0.28, -0.08, 0.14], [[0.20, -0.15, 0.25], [0.04, -0.22, 0.31], [0.005, -0.26, 0.26], [0.23, -0.12, 0.10]], b.belly);
  } else {
    flippers(b, [0.24, -0.08, 0.16], [[0.15, -0.18, 0.32], [-0.20, -0.25, 0.44], [-0.38, -0.31, 0.33], [-0.12, -0.26, 0.20]], b.main);
  }
  b.gear = [-0.06, 0.250, 0];
}

function bird(b, pelican) {
  const y = pelican ? 0.54 : 0.43;
  const head = pelican ? 1.03 : 0.81;
  const headX = pelican ? 0.51 : 0.48;
  b.bone("Neck", "Spine", [0.26, y, 0], [headX, head, 0]);
  b.bone("Head", "Neck", [headX, head, 0], [headX + 0.30, head - 0.025, 0]);
  b.oval("Body", [-0.065, y, 0], [0.46, 0.244, 0.233], b.main, "Spine");
  b.oval("Breast", [0.22, y - 0.03, 0], [0.244, 0.207, 0.222], b.belly, "Spine");
  b.tube("CurvedNeck", [[0.13, y + 0.07, 0, 0.15, 0.15], [0.40, y + 0.22, 0, 0.11, 0.10],
    [0.39, head - 0.12, 0, 0.078, 0.08], [headX, head, 0, 0.097, 0.092]], pelican ? b.belly : b.accent, "Neck");
  b.oval("Head", [headX, head, 0], [0.139, 0.128, 0.116], pelican ? b.belly : b.accent, "Head");
  if (pelican) {
    b.tube("StraightBill", [[headX + 0.052, head - 0.028, 0, 0.082, 0.024], [headX + 0.32, head - 0.057, 0, 0.064, 0.016],
      [headX + 0.58, head - 0.078, 0, 0.016, 0.008]], "#c79f79", "Head");
    b.tube("ThroatPouch", [[headX + 0.010, head - 0.072, 0, 0.056, 0.048], [headX + 0.17, head - 0.113, 0, 0.088, 0.081],
      [headX + 0.36, head - 0.119, 0, 0.066, 0.056], [headX + 0.59, head - 0.093, 0, 0.011, 0.015]], "#c59b69", "Head");
    b.horn("BillHook", [[headX + 0.53, head - 0.076, 0, 0.023], [headX + 0.584, head - 0.079, 0, 0.020],
      [headX + 0.574, head - 0.112, 0, 0.005]], "#925e50", "Head");
  } else {
    b.tube("FlatBill", [[headX + 0.072, head - 0.04, 0, 0.080, 0.040], [headX + 0.18, head - 0.071, 0, 0.073, 0.025],
      [headX + 0.24, head - 0.070, 0, 0.045, 0.018]], "#b79245", "Head");
    b.oval("NeckCollar", [0.43, head - 0.14, 0], [0.098, 0.032, 0.099], b.belly, "Neck");
  }
  eyes(b, headX + 0.026, head + 0.040, 0.101, 0.024);
  b.pair((s, label) => {
    b.oval(label + "BillNaris", [headX + (pelican ? 0.125 : 0.143), head - (pelican ? 0.017 : 0.054), s * (pelican ? 0.070 : 0.065)],
      [0.019, 0.006, 0.006], b.dark, "Head", [0, 0, -8], 0.64);
    const wing = "Wing" + label;
    b.bone(wing, "Spine", [0.12, y + 0.025, s * 0.18], [-0.44, y + 0.016, s * 0.25]);
    b.blade(label + "FoldedWing", [[0.14, y + 0.11, s * 0.17], [-0.17, y + 0.14, s * 0.28],
      [-0.53, y + 0.011, s * 0.20], [-0.62, y - 0.035, s * 0.13], [-0.28, y - 0.051, s * 0.23], [0.10, y - 0.062, s * 0.21]],
      pelican ? b.accent : "#665f3d", wing, 0.10);
    b.oval(label + "WingCoverts", [-0.11, y + 0.041, s * 0.22], [0.24, 0.122, 0.077], b.main, wing);
    if (!pelican) b.oval(label + "Speculum", [-0.24, y - 0.016, s * 0.282], [0.12, 0.041, 0.016], "#4e638a", wing);
    for (let feather = 0; feather < 5; feather += 1) {
      const step = feather * 0.044;
      b.ridge(label + "SecondaryFeather" + feather, [[-0.10 - step, y + 0.079, s * 0.282],
        [-0.237 - step, y + 0.044, s * 0.287], [-0.333 - step, y - 0.008, s * (0.272 - step * 0.22)]],
      pelican ? "#827a69" : "#a28b4d", wing, 0.009);
    }
    b.horn(label + "Shin", [[-0.07, y - 0.10, s * 0.104, 0.039], [-0.13, 0.14, s * 0.117, 0.024],
      [-0.10, 0.055, s * 0.128, 0.023]], "#b18158");
    b.blade(label + "WebbedFoot", [[-0.17, 0.057, s * 0.12], [-0.012, 0.039, s * 0.056], [0.06, 0.035, s * 0.128],
      [0.027, 0.04, s * 0.209], [-0.15, 0.052, s * 0.171]], "#b18158", "Spine", 0.032);
  });
  b.blade("TailCoverts", [[-0.28, y, -0.15], [-0.58, y + 0.05, -0.12], [-0.68, y + 0.07, 0],
    [-0.58, y + 0.05, 0.12], [-0.28, y, 0.15]], b.main, "TailBase", 0.061);
  b.gear = [-0.12, y + 0.245, 0];
}

function fish(b, kind) {
  b.swimmer = true;
  if (kind === "eel") {
    b.tube("ElongatedElectricEel", [[-1.27, -0.02, 0, 0.011, 0.015], [-0.85, -0.035, 0.055, 0.058, 0.071],
      [-0.36, -0.041, -0.021, 0.103, 0.107], [0.28, -0.017, 0, 0.125, 0.125], [0.76, 0.028, 0, 0.104, 0.094],
      [1.00, 0.022, 0, 0.041, 0.046]], b.countershade(0, 0.115), "Spine", UP, 66, 20, (x) =>
      x < -0.60 ? ["TailBase", "TailMid", Math.min(1, (-x - 0.60) / 0.62)] :
        x < 0.06 ? ["Spine", "TailBase", Math.min(1, (0.06 - x) / 0.66)] : ["Spine", "Head", Math.min(1, Math.max(0, (x - 0.53) / 0.35))]);
    for (let i = 0; i < 15; i += 1) {
      const x = 0.60 - i * 0.116;
      const y = -0.11 * (1 - i * 0.04);
      b.blade("AnalFin" + i, [[x + 0.070, y, 0], [x + 0.05, y - 0.056, 0], [x - 0.12, y - 0.039, 0],
        [x - 0.13, y + 0.028, 0]], b.accent, i > 11 ? "TailMid" : i > 6 ? "TailBase" : "Spine", 0.009);
    }
    eyes(b, 0.874, 0.068, 0.079, 0.023);
    b.pair((s, label) => {
      b.ridge(label + "TerminalMouth", [[0.835, -0.017, s * 0.087], [0.925, -0.010, s * 0.077], [0.995, 0.004, s * 0.039]], b.dark, "Head", 0.007);
      b.blade(label + "Pectoral", [[0.66, 0.010, s * 0.087], [0.45, -0.039, s * 0.158], [0.34, -0.066, s * 0.144],
        [0.49, -0.061, s * 0.078]], b.accent, "Spine", 0.018);
    });
    b.gear = [0.38, 0.127, 0];
    return;
  }
  const puffer = kind === "puffer";
  const countershade = b.countershade(0, puffer ? 0.32 : 0.15);
  const pigment = (x, y, z) => {
    const row = Math.atan2(y, Math.abs(z));
    const patch = Math.max(0, Math.cos(40 * x + 1.35 * Math.sin(row * 6)) * Math.sin(10 * row)) ** 3;
    return countershade(x, y, z).multiplyScalar(1 - patch * (puffer ? 0.47 : 0.31));
  };
  b.tube("Body", puffer ? [[-0.79, 0.01, 0, 0.045, 0.059], [-0.52, 0.01, 0, 0.22, 0.24], [-0.19, 0.0, 0, 0.366, 0.38],
    [0.14, 0.018, 0, 0.349, 0.34], [0.43, 0.027, 0, 0.23, 0.208], [0.56, 0.014, 0, 0.109, 0.092]] :
    [[-1.19, -0.006, 0, 0.034, 0.044], [-0.75, 0.01, 0, 0.082, 0.108], [-0.33, 0.023, 0, 0.183, 0.165],
      [0.20, 0.009, 0, 0.217, 0.165], [0.56, 0.032, 0, 0.167, 0.118], [0.91, 0.015, 0, 0.073, 0.041], [1.05, 0.011, 0, 0.023, 0.020]], pigment, "Spine", UP, 60, 34,
  (x) => x < -0.15 ? ["Spine", "TailBase", Math.min(1, (-x - 0.15) / 0.75)] :
    ["Spine", "Head", Math.min(1, Math.max(0, (x - 0.30) / 0.36))]);
  const root = puffer ? -0.73 : -1.09;
  b.bone("TailBase", "Spine", [-0.40, 0, 0], [root, 0, 0]);
  b.bone("TailMid", "TailBase", [root, 0, 0], [root - 0.35, 0, 0]);
  b.blade("CaudalFin", [[root + 0.02, 0.06, 0], [root - 0.28, puffer ? 0.17 : 0.38, 0], [root - 0.34, puffer ? 0.10 : 0.29, 0],
    [root - 0.24, 0.0, 0], [root - 0.23, puffer ? -0.16 : -0.27, 0], [root - 0.17, -0.14, 0], [root + 0.004, -0.05, 0]],
  b.accent, "TailMid", 0.051);
  b.blade("DorsalFin", puffer ? [[-0.14, 0.27, 0], [-0.30, 0.405, 0], [-0.48, 0.38, 0], [-0.63, 0.22, 0]] :
    [[-0.18, 0.158, 0], [-0.36, 0.295, 0], [-0.54, 0.287, 0], [-0.56, 0.189, 0], [-0.68, 0.087, 0]], b.accent, "Spine", 0.041);
  flippers(b, puffer ? [0.31, -0.05, 0.26] : [0.34, -0.05, 0.17], puffer ?
    [[0.16, -0.083, 0.42], [0.015, -0.13, 0.41], [0.073, -0.14, 0.28]] :
    [[0.08, -0.104, 0.38], [-0.24, -0.184, 0.48], [-0.11, -0.157, 0.24]], b.accent);
  eyes(b, puffer ? 0.36 : 0.72, puffer ? 0.14 : 0.057, puffer ? 0.245 : 0.142, puffer ? 0.078 : 0.028);
  if (puffer) {
    b.oval("Beak", [0.548, -0.015, 0], [0.044, 0.035, 0.060], b.hornColor, "Head");
    b.oval("LowerBeakPlate", [0.563, -0.054, 0], [0.027, 0.022, 0.044], "#a68d69", "Head");
    b.pair((s, label) => b.ridge(label + "GillOpening", [[0.24, 0.095, s * 0.317], [0.261, 0.052, s * 0.331],
      [0.248, 0.011, s * 0.327]], b.dark, "Head", 0.010));
  } else {
    b.blade("SecondDorsalFin", [[-0.66, 0.103, 0], [-0.78, 0.194, 0], [-0.90, 0.188, 0], [-0.98, 0.058, 0]], b.accent, "TailBase", 0.023);
    b.pair((s, label) => {
      b.ridge(label + "VentralMouth", [[0.61, -0.050, s * 0.143], [0.75, -0.052, s * 0.106], [0.92, -0.043, s * 0.024]],
      b.dark, "Head", 0.008);
      for (let i = 0; i < 5; i += 1) {
        const x = 0.32 + i * 0.045;
        b.horn(label + "Gill" + i, [[x, 0.047, s * 0.192, 0.006], [x + 0.015, -0.018, s * 0.201, 0.005],
          [x + 0.037, -0.066, s * 0.181, 0.002]], b.dark, "Head");
      }
    });
  }
  b.gear = [puffer ? -0.15 : 0.19, puffer ? 0.369 : 0.172, 0];
}

function swimmingReptile(b, plesio) {
  b.swimmer = true;
  const tip = plesio ? 1.48 : 1.19;
  b.tube("StrongTorso", [[-0.78, 0.012, 0, 0.077, 0.103], [-0.50, 0.02, 0, 0.20, 0.184], [-0.090, 0.031, 0, 0.267, 0.211],
    [0.29, 0.051, 0, 0.205, 0.171], [0.52, 0.059, 0, 0.143, 0.130]], b.main, "Spine", UP, 36, 20);
  b.tail("Tail", [[-0.47, 0.016, 0, 0.179, 0.158], [-0.81, 0.003, 0, 0.111, 0.104],
    [-1.17, -0.04, 0.017, 0.055, 0.081], [plesio ? -1.38 : -1.74, -0.11, 0.032, 0.004, 0.009]]);
  b.bone("Neck", "Spine", [0.20, 0.04, 0], [tip - 0.27, plesio ? 0.50 : 0.12, 0]);
  const head = plesio ? 0.50 : 0.12;
  b.bone("Head", "Neck", [tip - 0.27, head, 0], [tip, head, 0]);
  b.tube("Neck", [[0.25, 0.039, 0, 0.173, 0.143], [0.56, plesio ? 0.19 : 0.13, 0, plesio ? 0.094 : 0.113, 0.104], [0.84, plesio ? 0.39 : 0.14, 0, 0.081, 0.095],
    [tip - 0.21, head, 0, 0.069, 0.076]], b.main, "Neck", UP, 35, 16, x => ["Spine", "Neck", Math.max(0, Math.min(1, (x - 0.29) / 0.39))]);
  const size = plesio ? 0.112 : 0.186;
  b.tube("Skull", [[tip - 0.40, head, 0, size * 0.52, size * 0.68], [tip - 0.24, head + 0.010, 0, size, size * 0.75],
    [tip - 0.08, head - 0.010, 0, size * 0.62, size * 0.36], [tip + 0.076, head - 0.045, 0, size * 0.13, size * 0.12]], b.main, "Head");
  b.tube("LowerJaw", [[tip - 0.36, head - 0.061, 0, size * 0.54, size * 0.20], [tip - 0.20, head - 0.084, 0, size * 0.66, size * 0.20],
    [tip + 0.052, head - 0.064, 0, size * 0.20, size * 0.07]], b.belly, "Head");
  eyes(b, tip - 0.285, head + 0.029, size * 0.85, 0.032);
  flippers(b, [0.21, -0.035, 0.154], [[0.19, -0.13, 0.326], [-0.17, -0.19, plesio ? 0.66 : 0.53],
    [-0.31, -0.22, 0.47], [-0.16, -0.10, 0.24]], b.accent);
  b.pair((s, side) => {
    const fin = "Flipper" + side + "Hind";
    b.bone(fin, "Spine", [-0.42, -0.04, s * 0.128], [-0.76, -0.17, s * 0.40]);
    b.tube(side + "HindFlipper", [[-0.43, -0.04, s * 0.13, 0.11, 0.047], [-0.58, -0.105, s * 0.286, 0.123, 0.033],
      [-0.74, -0.16, s * (plesio ? 0.49 : 0.38), 0.069, 0.020], [-0.86, -0.20, s * (plesio ? 0.64 : 0.46), 0.009, 0.006]], b.accent, fin, UP, 24, 12);
    b.ridge(side + "JawSeam", [[tip - 0.35, head - 0.052, s * size * 0.72], [tip - 0.135, head - 0.043, s * size * 0.58],
      [tip + 0.035, head - 0.053, s * size * 0.23]], b.dark, "Head", plesio ? 0.006 : 0.008);
    b.oval(side + "Naris", [tip - 0.09, head + 0.008, s * size * 0.51], [0.021, 0.010, 0.008], b.dark, "Head", [0, 0, -10], 0.63);
    if (!plesio) {
      for (let i = 0; i < 7; i += 1) {
        const x = tip - 0.17 + i * 0.033;
        const z = s * (size * 0.68 - i * 0.011);
        b.horn(side + "Tooth" + i, [[x, head - 0.05, z, 0.010], [x + 0.009, head - 0.083, z, 0.002]], b.hornColor, "Head");
      }
    }
  });
  if (!plesio) {
    b.blade("HypocercalTail", [[-1.25, -0.035, 0], [-1.48, 0.21, 0], [-1.67, 0.30, 0],
      [-1.71, 0.24, 0], [-1.65, -0.016, 0], [-1.94, -0.42, 0], [-1.93, -0.33, 0], [-1.66, -0.13, 0]], b.accent, "TailMid", 0.045);
  }
  b.gear = [-0.10, 0.244, 0];
}

function mantisShrimp(b) {
  b.swimmer = true;
  b.tube("SegmentedTrunk", [[-0.75, 0.051, 0, 0.097, 0.063], [-0.45, 0.081, 0, 0.155, 0.089],
    [-0.19, 0.092, 0, 0.171, 0.097], [0.20, 0.113, 0, 0.162, 0.101], [0.42, 0.126, 0, 0.122, 0.073]], b.main, "Spine", UP, 34, 17);
  for (let ring = 0; ring < 7; ring += 1) {
    const x = 0.19 - ring * 0.126;
    b.oval("ArmorSegment" + ring, [x, 0.129 - ring * 0.009, 0], [0.077, 0.077 - ring * 0.005, 0.177 - ring * 0.010],
      ring % 3 === 0 ? b.accent : b.main);
    b.ridge("AbdomenKeel" + ring, [[x - 0.053, 0.183 - ring * 0.013, 0], [x, 0.212 - ring * 0.012, 0],
      [x + 0.063, 0.181 - ring * 0.011, 0]], "#748760", "Spine", 0.009);
  }
  b.pair((s, side) => {
    b.horn(side + "EyeStalk", [[0.37, 0.145, s * 0.088, 0.034], [0.46, 0.227, s * 0.129, 0.028]], b.accent, "Head");
    b.oval(side + "StalkEye", [0.477, 0.232, s * 0.134], [0.057, 0.044, 0.041], b.dark, "Head");
    b.oval(side + "EyeMidband", [0.495, 0.233, s * 0.163], [0.038, 0.010, 0.017], "#72a28a", "Head", [0, 0, 12], 0.72);
    b.horn(side + "Antenna", [[0.40, 0.151, s * 0.078, 0.020], [0.65, 0.17, s * 0.182, 0.011],
      [0.94, 0.16, s * 0.245, 0.003]], b.hornColor, "Head");
    b.tube(side + "RaptorialClub", [[0.22, 0.059, s * 0.121, 0.064, 0.048], [0.36, -0.026, s * 0.206, 0.071, 0.048],
      [0.61, 0.043, s * 0.193, 0.049, 0.041], [0.545, 0.114, s * 0.155, 0.021, 0.021]], b.accent, "Head");
    for (let leg = 0; leg < 5; leg += 1) {
      const x = 0.19 - 0.14 * leg;
      b.horn(side + "WalkingLeg" + leg, [[x, 0.047, s * 0.079, 0.018], [x - 0.054, -0.012, s * 0.169, 0.013],
        [x + 0.027, -0.107, s * 0.19, 0.003]], b.belly);
    }
    b.blade(side + "TailFan", [[-0.57, 0.06, s * 0.078], [-0.77, 0.039, s * 0.182], [-0.98, 0.032, s * 0.174],
      [-0.93, 0.04, s * 0.077]], b.accent, "TailMid", 0.04);
  });
  b.blade("CentralTelson", [[-0.60, 0.068, -0.089], [-0.82, 0.051, -0.073], [-0.99, 0.043, 0],
    [-0.82, 0.051, 0.073], [-0.60, 0.068, 0.089]], "#967655", "TailMid", 0.036);
  b.gear = false;
}

function urchin(b) {
  const pigment = b.countershade(0.14, 0.25);
  b.oval("UrchinTest", [0, 0.14, 0], [0.382, 0.236, 0.382], (x, y, z) => {
    const meridian = 0.5 + 0.5 * Math.cos(5 * Math.atan2(z, x));
    return pigment(x, y, z).multiplyScalar(0.79 + 0.21 * meridian);
  }, "Spine", [0, 0, 0], 1.5);
  b.oval("MouthDisk", [0, -0.107, 0], [0.135, 0.032, 0.128], b.belly);
  for (let ring = 0; ring < 4; ring += 1) {
    const latitude = -0.40 + ring * 0.46;
    for (let column = 0; column < 13; column += 1) {
      const phase = column * 2 * Math.PI / 13 + 0.26 * ring;
      const x = Math.cos(phase) * Math.cos(latitude), z = Math.sin(phase) * Math.cos(latitude), y = Math.sin(latitude);
      const start = [x * 0.364, 0.14 + y * 0.229, z * 0.364];
      const gain = 0.15 + ((ring + column * 3) % 4) * 0.021;
      b.horn("Spine" + ring + "_" + column, [[...start, 0.022], [start[0] + x * gain, start[1] + y * gain, start[2] + z * gain, 0.003]],
        ring % 2 === 0 ? b.accent : b.main);
    }
  }
  for (let sector = 0; sector < 5; sector += 1) {
    const angle = sector * Math.PI * 0.4;
    const path = [-0.86, -0.45, 0, 0.45, 0.86].map((latitude) => [0.381 * Math.cos(latitude) * Math.cos(angle),
      0.14 + 0.237 * Math.sin(latitude), 0.381 * Math.cos(latitude) * Math.sin(angle)]);
    b.ridge("AmbulacralPlateRow" + sector, path, "#9a798f", "Spine", 0.010);
  }
  b.gear = false;
}

function conch(b) {
  b.oval("Foot", [0.11, 0.11, 0], [0.47, 0.085, 0.205], b.belly);
  b.oval("Head", [0.44, 0.133, 0], [0.175, 0.101, 0.146], b.accent, "Head");
  b.tube("SpiralShell", [[-0.724, 0.564, -0.073, 0.008, 0.010], [-0.608, 0.522, -0.053, 0.066, 0.063],
    [-0.485, 0.463, -0.024, 0.112, 0.102], [-0.339, 0.411, -0.005, 0.185, 0.195],
    [-0.121, 0.376, 0.005, 0.269, 0.257], [0.048, 0.349, 0.008, 0.225, 0.200],
    [0.204, 0.285, 0.065, 0.104, 0.088], [0.264, 0.211, 0.113, 0.024, 0.019]], b.countershade(0.37, 0.31), "Spine", UP, 44, 35);
  for (let node = 0; node < 7; node += 1) {
    const angle = node * Math.PI * 2 / 7;
    const z = 0.183 * Math.cos(angle);
    const y = 0.401 + 0.182 * Math.sin(angle);
    b.horn("ShoulderKnot" + node, [[-0.265, y, z, 0.044],
      [-0.286, 0.405 + (y - 0.405) * 1.32, z * 1.36, 0.021],
      [-0.308, 0.406 + (y - 0.406) * 1.50, z * 1.53, 0.006]], b.belly, "Spine");
  }
  const lip = [[0.13, 0.14, 0.21], [0.27, 0.17, 0.26], [0.31, 0.30, 0.27], [0.12, 0.50, 0.22],
    [-0.14, 0.54, 0.24], [-0.19, 0.21, 0.27]];
  lip[3][2] += 0.036;
  lip[4][2] += 0.048;
  lip[5][2] += 0.037;
  b.roundedBlade("FlaredOuterLip", lip, new Vector3(0.09, 0.31, 0.294), new Vector3(0, 0, 1), "#d7a38e", "Spine", 0.026);
  b.pair((s, side) => {
    b.horn(side + "EyeStalk", [[0.49, 0.18, s * 0.077, 0.018], [0.64, 0.244, s * 0.132, 0.008]], b.main, "Head");
    b.oval(side + "Eye", [0.647, 0.248, s * 0.133], [0.026, 0.023, 0.025], b.dark, "Head");
  });
  b.gear = false;
}

export const marine = {
  sea_lion: (b) => pinniped(b, false),
  sea_otter: (b) => pinniped(b, true),
  duck: (b) => bird(b, false),
  pelican: (b) => bird(b, true),
  puffer: (b) => fish(b, "puffer"),
  small_shark: (b) => fish(b, "shark"),
  electric_eel: (b) => fish(b, "eel"),
  mantis_shrimp: mantisShrimp,
  sea_urchin: urchin,
  conch,
  mosasaurus: (b) => swimmingReptile(b, false),
  plesiosaurus: (b) => swimmingReptile(b, true),
};
