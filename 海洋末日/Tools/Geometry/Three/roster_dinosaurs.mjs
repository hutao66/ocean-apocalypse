function eye(b, at, size) {
  b.pair((side, label) => {
    const [x, y, z] = at;
    b.oval(label + "Orbit", [x, y, side * z], [size * 1.4, size, size * 0.53], b.accent, "Head");
    b.oval(label + "Iris", [x + 0.017, y - 0.006, side * (z + size * 0.42)], [size * 0.64, size * 0.66, size * 0.22], "#d7a76b", "Head");
    b.oval(label + "Pupil", [x + 0.029, y - 0.006, side * (z + size * 0.58)], [size * 0.33, size * 0.51, size * 0.12], b.dark, "Head");
    b.ridge(label + "UpperEyelid", [[x - size * 1.2, y + size * 0.38, side * z],
      [x - size * 0.16, y + size * 0.75, side * (z + size * 0.48)],
      [x + size, y + size * 0.44, side * (z + size * 0.30)]], b.main, "Head", size * 0.19);
  });
}

function limb(b, name, root, knee, ankle, widths, parent = "Spine") {
  const upper = name + "Upper";
  const lower = name + "Lower";
  b.bone(upper, parent, root, knee);
  b.bone(lower, upper, knee, ankle);
  const shoulder = [root[0], root[1] + widths[0] * 0.78, root[2] * 0.75];
  const muscle = [(root[0] + knee[0]) * 0.5 - widths[0] * 0.15, (root[1] + knee[1]) * 0.5, (root[2] + knee[2]) * 0.5];
  b.tube(name, [[...shoulder, widths[0] * 0.38, widths[0] * 0.45], [...root, widths[0], widths[0] * 1.16],
    [...muscle, widths[0] * 0.88, widths[0] * 0.75], [...knee, widths[1], widths[1]], [...ankle, widths[2], widths[2] * 0.83]],
    b.main, upper, [1, 0, 0], 29, 14, (_x, y) => {
      const t = Math.max(0, Math.min(1, ((knee[1] + 0.085) - y) / 0.17));
      if (y > root[1]) return [upper, parent, Math.min(1, (y - root[1]) / (shoulder[1] - root[1]))];
      return [upper, lower, t];
    });
  return lower;
}

function feet(b, name, ankle, bone, width, claw) {
  for (let digit = 0; digit < 3; digit += 1) {
    const gap = (digit - 1) * width * 0.55;
    const reach = width * (1.45 - Math.abs(digit - 1) * 0.22);
    const [x, y, z] = ankle;
    const root = [x - 0.04, y - width * 0.28, z + gap * 0.5];
    const tip = [x + reach, y - width * 0.50, z + gap];
    b.tube(name + "Toe" + digit, [[...root, width * 0.32, width * 0.30], [...tip, width * 0.17, width * 0.17]], b.main, bone, [0, 1, 0], 10, 9);
    if (claw) {
      b.horn(name + "Claw" + digit, [[...tip, width * 0.19],
        [tip[0] + width * 0.43, tip[1] + width * 0.06, tip[2], width * 0.12],
        [tip[0] + width * 0.68, tip[1] - width * 0.11, tip[2], 0.004]], b.hornColor, bone);
    }
  }
}

const theropods = {
  microraptor: {
    body: [-0.19, 0.66, 0.18, 0.21], hips: [0.02, 0.64, 0.15], skull: [0.71, 0.99, 0.19, 0.115, 0.094],
    neck: [0.30, 0.86, 0.108], arm: [0.32, 0.69, 0.14], wing: 0.70, step: 0.18, tail: 1.36, teeth: 0, posture: 0.13,
  },
  velociraptor: {
    body: [-0.22, 0.79, 0.22, 0.244], hips: [-0.10, 0.79, 0.18], skull: [0.84, 1.16, 0.23, 0.163, 0.112],
    neck: [0.39, 1.04, 0.11], arm: [0.42, 0.83, 0.17], wing: 0.32, step: 0.25, tail: 1.52, teeth: 0, posture: 0.18,
  },
  oviraptor: {
    body: [-0.16, 0.74, 0.24, 0.28], hips: [-0.06, 0.73, 0.19], skull: [0.56, 1.26, 0.15, 0.17, 0.127],
    neck: [0.21, 1.04, 0.119], arm: [0.24, 0.79, 0.19], wing: 0.28, step: 0.23, tail: 0.93, teeth: 0, posture: 0.19,
  },
  therizinosaurus: {
    body: [-0.20, 1.03, 0.44, 0.445], hips: [-0.22, 0.98, 0.32], skull: [0.65, 1.94, 0.19, 0.14, 0.13],
    neck: [0.31, 1.59, 0.165], arm: [0.33, 1.28, 0.34], wing: 0, step: 0.32, tail: 1.58, teeth: 0, posture: 0.24,
  },
  tyrannosaurus: {
    body: [-0.29, 0.95, 0.39, 0.40], hips: [-0.28, 0.95, 0.28], skull: [0.85, 1.39, 0.43, 0.31, 0.23],
    neck: [0.43, 1.23, 0.235], arm: [0.36, 0.91, 0.28], wing: 0, step: 0.32, tail: 1.96, teeth: 9, posture: 0.24,
  },
  spinosaurus: {
    body: [-0.16, 0.76, 0.33, 0.36], hips: [-0.39, 0.74, 0.26], skull: [1.05, 1.08, 0.52, 0.15, 0.147],
    neck: [0.39, 0.96, 0.188], arm: [0.39, 0.68, 0.26], wing: 0, step: 0.25, tail: 2.12, teeth: 11, posture: 0.19,
  },
};

function featherFan(b, name, root, tips, bone) {
  tips.forEach((tip, i) => {
    const middleX = (tip[0] + root[0]) / 2;
    const middleY = (tip[1] + root[1]) / 2;
    const middleZ = (tip[2] + root[2]) / 2;
    b.blade(name + i, [
      root, [middleX + 0.042, middleY + 0.016, middleZ],
      [tip[0] + 0.023, tip[1], tip[2] - 0.014], tip,
      [tip[0] - 0.030, tip[1] - 0.028, tip[2] + 0.014], [middleX - 0.052, middleY - 0.015, middleZ],
    ], i % 3 === 1 ? b.accent : b.dark, bone, 0.010);
    b.ridge(name + "Shaft" + i, [root, [middleX, middleY + 0.007, middleZ], tip], b.accent, bone, 0.0035);
  });
}

function theropod(b, id) {
  const shape = theropods[id];
  const [bx, by, bw, bh] = shape.body;
  const [hx, hy, hz] = shape.hips;
  const [sx, sy, sr, sh, sw] = shape.skull;
  const [nx, ny, nr] = shape.neck;
  const [ax, ay, az] = shape.arm;
  const tailBone = [-Math.min(0.53, shape.tail * 0.39), by + 0.005, 0];
  b.bone("Spine", "Root", [bx, by, 0], [ax, ay, 0]);
  b.bone("Neck", "Spine", [ax - 0.08, ay + 0.03, 0], [sx - 0.17, sy - 0.03, 0]);
  b.bone("Head", "Neck", [sx - 0.17, sy - 0.03, 0], [sx + sr * 0.74, sy, 0]);
  const tail = [
    [...tailBone, bw * 0.76, bh * 0.74], [-shape.tail * 0.48, by - 0.01, 0, bw * 0.50, bh * 0.50],
    [-shape.tail * 0.72, by - 0.05, 0.017, bw * 0.24, id === "spinosaurus" ? bh * 0.65 : bh * 0.27],
    [-shape.tail, by + (id === "spinosaurus" ? -0.09 : -0.015), 0.055, 0.013, 0.015],
  ];
  b.bone("TailBase", "Spine", tailBone, tail[2].slice(0, 3));
  b.bone("TailMid", "TailBase", tail[2].slice(0, 3), tail[3].slice(0, 3));
  const shoulderX = ax - 0.12;
  const neckX = Math.max(nx, shoulderX + 0.09);
  const spine = [
    ...tail.slice(1).reverse(), [...tailBone, bw * 0.76, bh * 0.74], [bx - 0.16, by + 0.013, 0, bw, bh],
    [Math.min(bx + 0.22, shoulderX - 0.12), by + 0.018, 0, bw * 0.84, bh * 0.91],
    [shoulderX, (ay + by) * 0.5, 0, nr * 1.32, nr * 1.57],
    [neckX, ny, 0, nr, nr * 1.26], [Math.max(neckX + 0.11, sx - sr * 0.50), sy - sh * 0.20, 0, nr * 0.71, nr * 0.80],
  ];
  const clamp = (value) => Math.max(0, Math.min(1, value));
  b.tube("ContinuousTorsoNeckTail", spine, b.countershade(by, bh), "Spine", [0, 1, 0], 82, 21, (x) => {
    if (x < tail[1][0]) return ["TailBase", "TailMid", clamp((tail[1][0] - x) / (tail[1][0] - tail[2][0]))];
    if (x < bx - 0.14) return ["Spine", "TailBase", clamp((bx - 0.14 - x) / (bx - 0.14 - tail[1][0]))];
    return ["Spine", "Neck", clamp((x - ax + 0.035) / Math.max(0.17, sx - ax - sr * 0.42))];
  }, true);
  const beak = ["oviraptor", "therizinosaurus"].includes(id);
  b.tube("Skull", [
    [sx - sr * 0.87, sy, 0, sw * 0.56, sh * 0.61], [sx - sr * 0.35, sy + sh * 0.04, 0, sw, sh * 0.89],
    [sx + sr * 0.34, sy - sh * 0.18, 0, sw * 0.78, sh * 0.67], [sx + sr, sy - sh * 0.39, 0, sw * 0.19, sh * 0.22],
  ], b.main, "Head", [0, 1, 0], 32, 19);
  b.tube("LowerJaw", [
    [sx - sr * 0.63, sy - sh * 0.50, 0, sw * 0.71, sh * 0.30], [sx + sr * 0.12, sy - sh * 0.79, 0, sw * 0.72, sh * 0.26],
    [sx + sr * 0.83, sy - sh * 0.68, 0, sw * 0.27, sh * 0.14],
  ], b.belly, "Head", [0, 1, 0], 22, 14);
  if (beak) b.horn("HookedBeak", [[sx + sr * 0.43, sy - sh * 0.34, 0, sw * 0.68],
    [sx + sr * 1.02, sy - sh * 0.43, 0, sw * 0.39], [sx + sr * 1.02, sy - sh * 0.67, 0, 0.004]], b.hornColor, "Head");
  eye(b, [sx - sr * 0.40, sy + sh * 0.10, sw * 0.94], Math.min(0.06, sw * 0.31));
  b.pair((side, label) => {
    const muzzle = sx + sr * 0.70;
    const noseWidth = sw * (id === "spinosaurus" ? 0.52 : 0.43);
    b.oval(label + "Nostril", [muzzle, sy - sh * 0.12, side * noseWidth],
      [sr * 0.078, sh * 0.050, sw * 0.047], b.dark, "Head", [0, 0, -17], 0.63);
    if (id === "tyrannosaurus") {
      b.ridge(label + "BrowRidge", [[sx - sr * 0.66, sy + sh * 0.34, side * sw * 0.86],
        [sx - sr * 0.36, sy + sh * 0.54, side * sw * 0.86],
        [sx + sr * 0.04, sy + sh * 0.33, side * sw * 0.74]], b.main, "Head", sh * 0.15);
    }
    for (let tooth = 0; tooth < shape.teeth; tooth += 1) {
      const fraction = tooth / (shape.teeth - 1);
      const x = sx + sr * (-0.19 + fraction * 0.95);
      const y = sy - sh * (0.53 + fraction * 0.05);
      const z = side * sw * (0.87 - fraction * 0.52);
      b.horn(label + "Tooth" + tooth, [[x, y, z, sh * 0.063], [x - 0.008, y - sh * (0.28 - 0.08 * fraction), z, 0.002]], b.hornColor, "Head");
    }
    const root = [hx, hy, side * hz];
    const knee = [hx + shape.step, hy * 0.54, side * (hz + 0.042)];
    const ankle = [hx - shape.posture, 0.13, side * (hz + 0.056)];
    const leg = limb(b, label + "Hind", root, knee, ankle, [bh * 0.52, bh * 0.28, bh * 0.17]);
    feet(b, label + "Hind", ankle, leg, bh * 0.43, true);
    if (id === "velociraptor" || id === "microraptor") b.horn(label + "SickleClaw", [[ankle[0] + 0.13, 0.13, ankle[2] - side * 0.052, 0.028],
      [ankle[0] + 0.19, 0.20, ankle[2] - side * 0.052, 0.022], [ankle[0] + 0.26, 0.145, ankle[2] - side * 0.051, 0.004]], b.hornColor, leg);
    const long = id === "therizinosaurus";
    const short = id === "tyrannosaurus";
    const elbow = [ax - (long ? 0.09 : 0.055), ay - (long ? 0.33 : 0.14), side * (az + 0.055)];
    const hand = [ax + (short ? 0.104 : 0.24), ay - (long ? 0.56 : 0.19), side * (az + shape.wing * 0.39 + 0.05)];
    const arm = limb(b, label + "Fore", [ax - 0.045, ay, side * az], elbow, hand, [bw * 0.29, bw * 0.13, bw * 0.105]);
    if (shape.wing > 0) {
      const tips = Array.from({ length: 7 }, (_, i) => [hand[0] - (i + 1) * shape.wing * 0.15, hand[1] - i * 0.023,
        side * (Math.abs(hand[2]) + shape.wing * (0.76 - i * 0.050))]);
      featherFan(b, label + "PrimaryFeathers", elbow, tips, arm);
      featherFan(b, label + "Coverts", root, tips.slice(1, 5).map((tip) => [
        root[0] + (tip[0] - root[0]) * 0.56, root[1] + (tip[1] - root[1]) * 0.62,
        root[2] + (tip[2] - root[2]) * 0.47,
      ]), arm);
      if (id === "microraptor") {
        const tips = Array.from({ length: 7 }, (_, i) => [knee[0] - 0.19 - i * 0.051, knee[1] - 0.01 - i * 0.030,
          side * (Math.abs(knee[2]) + 0.48 - i * 0.031)]);
        featherFan(b, label + "HindWing", knee, tips, leg);
      }
    } else {
      const digits = short ? 2 : 3;
      const length = long ? 0.43 : 0.13;
      for (let digit = 0; digit < digits; digit += 1) {
        const offset = (digit - (digits - 1) * 0.5) * 0.065;
        b.horn(label + "HandClaw" + digit, [[hand[0] - 0.04, hand[1] + 0.055, hand[2] + offset, 0.032],
          [hand[0] + length * 0.39, hand[1] - length * 0.12, hand[2] + offset, 0.026],
          [hand[0] + length * 0.78, hand[1] - length * 0.62, hand[2] + offset * 1.22, 0.004]], b.hornColor, arm);
      }
    }
  });
  if (id === "oviraptor") b.tube("CranialCrest", [[sx + 0.14, sy + 0.045, 0, 0.028, 0.032], [sx + 0.031, sy + 0.155, 0, 0.058, 0.053],
    [sx - 0.049, sy + 0.259, 0, 0.050, 0.054], [sx - 0.135, sy + 0.292, 0, 0.015, 0.018]], b.accent, "Head", [0, 0, 1], 22, 14);
  if (id === "spinosaurus") {
    const spine = [[-0.94, by + 0.12, 0], [-0.78, 1.24, 0], [-0.61, 1.73, 0], [-0.32, 1.93, 0], [0.00, 1.77, 0],
      [0.22, 1.39, 0], [0.40, 1.01, 0], [0.17, by + 0.28, 0], [-0.60, by + 0.21, 0]];
    b.blade("DorsalSail", spine, b.accent, "Spine", 0.078);
    for (const [x, y] of spine.slice(1, 7)) b.horn("SailRigidity" + x, [[x + 0.055, by + 0.23, 0.031, 0.027], [x, y - 0.03, 0.024, 0.010]], b.main);
    b.blade("SwimmingTailFin", [[-0.66, by - 0.04, 0], [-0.90, by + 0.25, 0], [-1.35, by + 0.28, 0], [-1.86, by + 0.11, 0],
      [-2.10, by - 0.08, 0], [-1.74, by - 0.24, 0], [-1.14, by - 0.22, 0]], b.accent, "TailMid", 0.024);
  }
  if (id === "therizinosaurus") {
    b.pair((side, label) => featherFan(b, label + "ShoulderFeathers", [ax - 0.21, ay + 0.17, side * (az - 0.08)],
      [[ax - 0.35, ay - 0.04, side * (az + 0.045)], [ax - 0.46, ay - 0.12, side * (az + 0.073)], [ax - 0.50, ay - 0.22, side * (az + 0.07)]], "Spine"));
  }
  b.gear = [bx - 0.17, by + bh * 0.94, 0];
}

const grazers = {
  stegosaurus: { body: [0.81, 0.31, 0.42], front: [0.55, 0.57, 0.24], hind: [-0.48, 0.88, 0.27], head: [1.01, 0.57, 0.20, 0.121], tail: 1.79 },
  ankylosaurus: { body: [0.49, 0.46, 0.35], front: [0.55, 0.48, 0.31], hind: [-0.48, 0.48, 0.34], head: [1.00, 0.44, 0.28, 0.24], tail: 1.56 },
  parasaurolophus: { body: [0.83, 0.32, 0.37], front: [0.50, 0.69, 0.21], hind: [-0.49, 0.89, 0.26], head: [0.87, 1.38, 0.28, 0.19], tail: 1.72 },
  brachiosaurus: { body: [1.09, 0.36, 0.43], front: [0.61, 1.30, 0.27], hind: [-0.49, 0.96, 0.27], head: [1.19, 2.43, 0.21, 0.145], tail: 1.58 },
};

function grazer(b, id) {
  const spec = grazers[id];
  const [y, w, h] = spec.body;
  const [xHead, yHead, rHead, wHead] = spec.head;
  const longNeck = id === "brachiosaurus";
  const armored = id === "ankylosaurus";
  const stego = id === "stegosaurus";
  b.bone("Spine", "Root", [-0.53, y, 0], [0.51, spec.front[1], 0]);
  b.bone("Neck", "Spine", [0.47, spec.front[1], 0], [xHead - rHead * 0.46, yHead, 0]);
  b.bone("Head", "Neck", [xHead - rHead * 0.46, yHead, 0], [xHead + rHead * 0.55, yHead, 0]);
  b.tube("Torso", [[-0.80, y - 0.15, 0, w * 0.42, h * 0.48], [-0.51, y, 0, w * 0.91, h * 0.95],
    [-0.10, y + 0.032, 0, w, h], [0.29, y + (longNeck ? 0.15 : 0), 0, w * 0.92, h * 0.82],
    [0.63, spec.front[1], 0, w * 0.72, h * 0.70], [0.80, spec.front[1], 0, w * 0.35, h * 0.40]], b.main, "Spine", [0, 1, 0], 40, 23);
  const bend = (yHead + spec.front[1]) * 0.50;
  b.tube("Neck", [[0.52, spec.front[1], 0, w * 0.60, h * 0.52],
    [0.71, bend - (longNeck ? 0.08 : 0.02), 0, w * 0.42, h * 0.28],
    [xHead - rHead * 0.49, yHead - 0.047, 0, wHead * 0.71, wHead * 0.67]], b.main, "Neck", [0, 0, 1], 27, 16);
  b.tube("Skull", [[xHead - rHead * 0.74, yHead, 0, wHead * 0.69, wHead * 0.66],
    [xHead, yHead - 0.010, 0, wHead, wHead * 0.66], [xHead + rHead, yHead - 0.077, 0, wHead * 0.42, wHead * 0.33]],
  b.main, "Head", [0, 1, 0], 24, 18);
  b.oval("CropBeak", [xHead + rHead * 0.89, yHead - 0.073, 0], [0.069, 0.049, wHead * 0.46], b.hornColor, "Head");
  eye(b, [xHead - rHead * 0.26, yHead + 0.030, wHead * 0.91], wHead * 0.25);
  b.tail("Tail", [[-0.53, y - 0.06, 0, w * 0.64, h * 0.56], [-0.91, y * 0.89, 0.01, w * 0.38, h * 0.36],
    [-spec.tail * 0.79, y * 0.75, 0.03, w * 0.19, h * 0.18], [-spec.tail, y * 0.70, 0.06, 0.012, 0.017]]);
  b.pair((side, label) => {
    const jawWidth = wHead * (armored ? 0.84 : 0.68);
    b.ridge(label + "CheekAndMouthSeam", [[xHead - rHead * 0.46, yHead - 0.067, side * jawWidth],
      [xHead + rHead * 0.30, yHead - 0.100, side * jawWidth * 0.81],
      [xHead + rHead * 0.96, yHead - 0.101, side * jawWidth * 0.45]], b.dark, "Head", 0.009);
    if (longNeck) {
      b.oval(label + "NasalArch", [xHead + rHead * 0.06, yHead + 0.073, side * wHead * 0.19],
        [rHead * 0.50, wHead * 0.52, wHead * 0.62], b.main, "Head", [0, 0, -15]);
    }
    for (const [category, leg] of [["Fore", spec.front], ["Hind", spec.hind]]) {
      const [x, level, z] = leg;
      const root = [x, level, side * z * 0.78];
      const knee = [x + (category === "Fore" ? -0.08 : 0.13), level * 0.55, side * (z + 0.040)];
      const ankle = [x + (category === "Fore" ? 0.02 : -0.08), 0.10, side * (z + 0.046)];
      const width = w * (armored ? 0.45 : 0.35);
      const bone = limb(b, label + category, root, knee, ankle, [width, width * 0.69, width * 0.58]);
      feet(b, label + category, ankle, bone, width * 0.64, armored);
    }
    if (stego) {
      for (let row = 0; row < 8; row += 1) {
        const position = 0.53 - row * 0.175 + side * 0.040;
        const z = side * (0.13 - Math.max(0, row - 4) * 0.014);
        const base = y + h * (row > 5 ? 0.50 : 0.76);
        const height = 0.17 + Math.sin((row + 1) / 9 * Math.PI) * 0.44;
        b.blade(label + "DorsalPlate" + row, [[position + 0.086, base - 0.03, z], [position + 0.11, base + height * 0.48, z],
          [position - 0.02, base + height, z + side * 0.046], [position - 0.16, base + height * 0.32, z + side * 0.03], [position - 0.13, base - 0.035, z]],
        b.accent, row < 6 ? "Spine" : "TailBase", 0.070 - height * 0.06);
        b.ridge(label + "PlateRib" + row, [[position - 0.03, base + 0.02, z + side * 0.028],
          [position, base + height * 0.45, z + side * 0.044], [position - 0.026, base + height * 0.86, z + side * 0.051]],
        b.hornColor, row < 6 ? "Spine" : "TailBase", 0.009);
      }
      for (const t of [0, 1]) b.horn(label + "TailSpike" + t, [[-1.48 - t * 0.15, y * 0.74, side * 0.045, 0.044],
        [-1.55 - t * 0.18, y * 0.77 + 0.11, side * 0.22, 0.029], [-1.68 - t * 0.13, y * 0.78 + 0.16, side * 0.36, 0.0045]], b.hornColor, "TailMid");
    }
    if (armored) {
      for (let row = 0; row < 7; row += 1) {
        for (let column = 0; column < 3; column += 1) {
          const x = 0.53 - row * 0.176 + column * 0.021;
          const z = side * (0.080 + column * 0.159);
          const capY = y + h * (1 - column * 0.14) - Math.abs(x) * 0.09;
          b.oval(label + "Osteoderm" + row + "_" + column, [x, capY, z], [0.095, 0.039, 0.061],
            row % 3 === 0 ? b.belly : b.accent, "Spine", [column * 11 * side, 0, 0], 0.78);
          b.ridge(label + "OsteodermKeel" + row + "_" + column, [[x - 0.079, capY + 0.014, z],
            [x - 0.008, capY + 0.049, z + side * 0.010], [x + 0.072, capY + 0.018, z]], b.main, "Spine", 0.014);
        }
      }
      b.horn(label + "SquamosalHorn", [[xHead - 0.12, yHead + 0.07, side * wHead * 0.81, 0.072],
        [xHead - 0.30, yHead + 0.15, side * wHead * 1.17, 0.033], [xHead - 0.36, yHead + 0.20, side * wHead * 1.40, 0.004]], b.hornColor, "Head");
    }
  });
  if (armored) b.oval("TailClub", [-spec.tail, y * 0.70, 0.062], [0.18, 0.11, 0.178], b.accent, "TailMid");
  if (id === "parasaurolophus") b.tube("HollowCranialCrest", [[xHead - 0.024, yHead + 0.052, 0, wHead * 0.57, wHead * 0.67],
    [xHead - 0.17, yHead + 0.235, 0, wHead * 0.51, wHead * 0.60], [xHead - 0.49, yHead + 0.365, 0, wHead * 0.37, wHead * 0.45],
    [xHead - 0.77, yHead + 0.38, 0, wHead * 0.24, wHead * 0.24], [xHead - 0.87, yHead + 0.36, 0, 0.016, 0.011]],
  b.accent, "Head", [0, 1, 0], 28, 15);
  b.gear = [longNeck ? -0.35 : 0.19, y + h * (stego ? 1.36 : 0.95), stego ? -0.215 : 0];
}

function quetzalcoatlus(b) {
  b.flyer = true;
  b.bone("Spine", "Root", [-0.24, 0.06, 0], [0.48, 0.13, 0]);
  b.bone("Neck", "Spine", [0.32, 0.12, 0], [0.96, 0.41, 0]);
  b.bone("Head", "Neck", [0.96, 0.41, 0], [1.34, 0.43, 0]);
  b.tube("Chest", [[-0.51, -0.02, 0, 0.042, 0.067], [-0.31, 0.022, 0, 0.18, 0.16], [0.04, 0.063, 0, 0.24, 0.235],
    [0.33, 0.103, 0, 0.18, 0.21], [0.48, 0.12, 0, 0.07, 0.09]], b.main, "Spine", [0, 1, 0], 33, 20);
  b.tube("Neck", [[0.28, 0.10, 0, 0.123, 0.142], [0.54, 0.25, 0, 0.079, 0.102], [0.78, 0.35, 0, 0.053, 0.072], [1.02, 0.41, 0, 0.065, 0.076]],
    b.main, "Neck", [0, 1, 0], 31, 17);
  b.oval("Skull", [1.09, 0.43, 0], [0.218, 0.136, 0.092], b.main, "Head");
  b.horn("LongToothlessBill", [[1.13, 0.42, 0, 0.12], [1.51, 0.397, 0, 0.077], [2.062, 0.36, 0, 0.007]], b.hornColor, "Head");
  b.blade("SmallRearCrest", [[1.01, 0.49, 0], [1.044, 0.72, 0], [1.16, 0.65, 0], [1.27, 0.53, 0]], b.accent, "Head", 0.043);
  eye(b, [1.10, 0.48, 0.086], 0.036);
  b.pair((side, label) => {
    const root = [0.34, 0.18, side * 0.19];
    const shoulder = [0.015, 0.19, side * 0.46];
    const elbow = [0.41, 0.24, side * 0.94];
    const wrist = [0.16, 0.10, side * 1.19];
    const distal = [-0.29, -0.03, side * 1.74];
    const tip = [-0.62, -0.13, side * 2.04];
    const wing = "Wing" + label;
    b.bone(wing, "Spine", root, wrist);
    b.tube(label + "WingFinger", [[...root, 0.087, 0.065], [...shoulder, 0.063, 0.050], [...elbow, 0.049, 0.041],
      [...wrist, 0.039, 0.032], [...distal, 0.015, 0.014], [...tip, 0.004, 0.005]], b.main, wing, [0, 1, 0], 40, 18);
    b.blade(label + "FlightMembrane", [root, shoulder, elbow, wrist, distal, tip,
      [-0.72, -0.12, side * 1.73], [-0.69, -0.098, side * 1.39], [-0.58, -0.06, side * 0.89], [-0.46, -0.09, side * 0.27]],
    b.accent, wing, 0.046);
    for (let finger = 0; finger < 3; finger += 1) {
      const gap = (finger - 1) * 0.039;
      b.ridge(label + "FreeWingDigit" + finger, [wrist, [wrist[0] + 0.076, wrist[1] + 0.030 + gap, wrist[2]],
        [wrist[0] + 0.154, wrist[1] + gap, wrist[2] + gap * side]], b.hornColor, wing, 0.013);
    }
    b.horn(label + "FoldedHindLeg", [[-0.32, -0.04, side * 0.14, 0.056], [-0.54, -0.12, side * 0.28, 0.036], [-0.68, -0.13, side * 0.24, 0.014]], b.main);
  });
  b.gear = [0.06, 0.274, 0];
}

export const dinosaurs = {
  ...Object.fromEntries(Object.keys(theropods).map((id) => [id, (model) => theropod(model, id)])),
  ...Object.fromEntries(Object.keys(grazers).map((id) => [id, (model) => grazer(model, id)])),
  quetzalcoatlus,
};
