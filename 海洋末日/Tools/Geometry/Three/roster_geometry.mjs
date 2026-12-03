import { Box3, BoxGeometry, BufferGeometry, CatmullRomCurve3, Color, Float32BufferAttribute, SphereGeometry, Vector3 } from "three";

const vector = (values) => new Vector3(...values);
const TAU = Math.PI * 2;
const round = (number) => Number(number.toFixed(6));
const smooth = (a, b, x) => {
  const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};

export class Model {
  constructor(palette, detail = 1, plumage = false) {
    Object.assign(this, { main: palette[0], accent: palette[1], belly: palette[2], dark: "#252e2c", hornColor: "#c2ab85" });
    this.parts = [];
    this.detail = detail;
    this.plumage = plumage;
    this.joints = new Map();
    this.materials = {};
    this.equipment = [];
    this.swimmer = false;
    this.bone("Root", null, [0, 0, 0], [0, 0.2, 0]);
    this.bone("Spine", "Root", [-0.30, 0, 0], [0.30, 0, 0]);
    this.bone("Neck", "Spine", [0.30, 0, 0], [0.65, 0, 0]);
    this.bone("Head", "Neck", [0.65, 0, 0], [1.00, 0, 0]);
    this.bone("TailBase", "Spine", [-0.30, 0, 0], [-0.75, 0, 0]);
    this.bone("TailMid", "TailBase", [-0.75, 0, 0], [-1.20, 0, 0]);
  }

  bone(name, parent, head, tail) {
    this.joints.set(name, { name, parent, head, tail });
  }

  pair(callback) {
    callback(-1, "Left");
    callback(1, "Right");
  }

  mesh(name, geometry, color = this.main, bone = "Spine", weights = undefined, attachment = false) {
    const position = geometry.getAttribute("position");
    if (!this.joints.has(bone)) throw new Error(`Unknown ${name} bone ${bone}`);
    const pigment = typeof color === "function" ? color : () => base.clone();
    const base = typeof color === "function" ? null : new Color(color);
    const materials = "VertexPigment";
    this.materials[materials] = [1, 1, 1];
    const indices = Array.from(geometry.index.array);
    const colors = [];
    const skin = [];
    for (let index = 0; index < position.count; index += 1) {
      const [x, y, z] = [position.getX(index), position.getY(index), position.getZ(index)];
      const cloud = 0.91 + 0.09 * Math.sin(x * 12.7 + z * 16.4) * Math.sin(y * 15.3 - x * 8.7);
      const tint = pigment(x, y, z).multiplyScalar(cloud);
      colors.push(...tint.toArray().map(round));
      skin.push(weights ? weights(x, y, z) : [bone, bone, 0]);
    }
    const part = { name, bone, material: materials, positions: Array.from(position.array), indices, colors, skin };
    if (attachment) part.attachment = true;
    this.parts.push(part);
  }

  oval(name, center, radius, color, bone, rotation = [0, 0, 0], resolution = 1) {
    const geometry = new SphereGeometry(1, Math.ceil(13 * this.detail * resolution), Math.ceil(8 * this.detail * resolution));
    if (this.detail > 1) {
      const position = geometry.getAttribute("position");
      for (let index = 0; index < position.count; index += 1) {
        const [x, y, z] = [position.getX(index), position.getY(index), position.getZ(index)];
        let relief = 0;
        if (/Osteoderm|UrchinTest|AbdomenSegment|Carapace/.test(name)) {
          const seam = Math.sin(11 * x + 1.7 * y) * Math.sin(13 * z - 2 * y);
          relief = 0.06 * Math.max(0, seam) * Math.max(0, y);
        } else if (/Body|Breast|Coverts/.test(name)) {
          relief = 0.018 * Math.sin(28 * x + 1.4 * Math.cos(11 * z)) * Math.cos(16 * z + 11 * y);
        }
        position.setXYZ(index, x * (1 + relief), y * (1 + relief), z * (1 + relief));
      }
    }
    geometry.scale(...radius);
    geometry.rotateX(rotation[0] * Math.PI / 180);
    geometry.rotateY(rotation[1] * Math.PI / 180);
    geometry.rotateZ(rotation[2] * Math.PI / 180);
    geometry.translate(...center);
    this.mesh(name, geometry, color, bone);
  }

  tube(name, points, color, bone = "Spine", hint = [0, 1, 0], rings = 26, sides = 14, weights = undefined, verticalSections = false) {
    const spine = new CatmullRomCurve3(points.map((point) => vector(point.slice(0, 3))), false, "catmullrom", 0.37);
    const widths = new CatmullRomCurve3(points.map((point, index) => new Vector3(point[3], point[4], index)), false, "catmullrom", 0.39);
    const position = [];
    const indices = [];
    rings = Math.ceil(rings * this.detail);
    sides = Math.ceil(sides * this.detail);
    for (let row = 0; row < rings; row += 1) {
      const ratio = row / (rings - 1);
      const point = spine.getPoint(ratio);
      if (verticalSections) {
        const segment = ratio * (points.length - 1);
        const left = Math.min(points.length - 2, Math.floor(segment));
        point.x = points[left][0] + (points[left + 1][0] - points[left][0]) * (segment - left);
      }
      const tangent = verticalSections ? new Vector3(1, 0, 0) : spine.getTangent(ratio);
      let side = vector(hint).cross(tangent);
      if (side.lengthSq() < 0.000001) side = new Vector3(0, 0, 1).cross(tangent);
      if (side.lengthSq() < 0.000001) side = new Vector3(1, 0, 0).cross(tangent);
      side.normalize();
      const secondary = tangent.clone().cross(side).normalize();
      const radii = widths.getPoint(ratio);
      for (let column = 0; column < sides; column += 1) {
        const angle = TAU * column / sides;
        let relief = 1;
        if (this.detail > 1) {
          const edge = smooth(0, 0.12, ratio) * (1 - smooth(0.88, 1, ratio));
          if (name === "SpiralShell") {
            const growth = angle + TAU * ratio * 11;
            relief += edge * (0.022 * Math.cos(growth) + 0.012 * Math.cos(growth * 4) ** 6);
          } else if (/Whisker|EyeStalk|Leg|Spine\d|Horn|Claw/.test(name)) {
            relief += edge * 0.055 * Math.cos(angle * 5 + ratio * 7);
          } else if (/Torso|Neck|Skull|Tail|Chest|Eel/.test(name)) {
            const row = TAU * ratio * 18;
            const pattern = this.plumage ? Math.cos(row + 2.2 * Math.sin(angle * 16)) * Math.cos(angle * 4)
              : Math.cos(row + Math.sin(angle * 10) * 1.1) * Math.cos(angle * 10);
            relief += edge * (this.plumage ? 0.007 : 0.010) * pattern;
          }
        }
        position.push(...point.clone().addScaledVector(side, Math.max(0.002, radii.x) * Math.cos(angle) * relief)
          .addScaledVector(secondary, Math.max(0.002, radii.y) * Math.sin(angle) * relief).toArray());
        if (row < rings - 1) {
          const a = row * sides + column;
          const b = row * sides + (column + 1) % sides;
          indices.push(a, b, a + sides, b, b + sides, a + sides);
        }
      }
    }
    for (const row of [0, rings - 1]) {
      const a = position.length / 3;
      position.push(...spine.getPoint(row / (rings - 1)).toArray());
      for (let column = 0; column < sides; column += 1) {
        const b = row * sides + column;
        const c = row * sides + (column + 1) % sides;
        indices.push(...(row === 0 ? [a, c, b] : [a, b, c]));
      }
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(position, 3));
    geometry.setIndex(indices);
    this.mesh(name, geometry, color, bone, weights);
  }

  horn(name, points, color = this.hornColor, bone) {
    this.tube(name, points.map((point) => [...point, point[3]]), color, bone, [0, 0, 1], 13, 9);
  }

  ridge(name, points, color, bone, radius) {
    this.tube(name, points.map((point, index) => {
      const width = index === 0 || index === points.length - 1 ? radius * 0.30 : radius;
      return [...point, width, width];
    }), color, bone, [0, 1, 0], 7, 5);
  }

  countershade(height, range) {
    const upper = new Color(this.main);
    const lower = new Color(this.belly);
    const dorsal = new Color(this.accent);
    return (x, y, z) => {
      const level = (y - height) / range;
      const mottle = 0.5 + 0.5 * Math.sin(14 * x + 7 * z) * Math.cos(11 * z - 8 * y);
      return lower.clone().lerp(upper, smooth(-0.82, 0.18, level))
        .lerp(dorsal, smooth(0.35, 1, level) * mottle * 0.36);
    };
  }

  blade(name, outline, color, bone, thickness = 0.025) {
    const center = outline.reduce((sum, point) => sum.add(vector(point)), new Vector3()).divideScalar(outline.length);
    const normal = new Vector3();
    for (let index = 0; index < outline.length; index += 1) {
      const current = vector(outline[index]).sub(center);
      normal.add(current.cross(vector(outline[(index + 1) % outline.length]).sub(center)));
    }
    normal.normalize();
    if (this.detail > 1) {
      this.roundedBlade(name, outline, center, normal, color, bone, thickness);
      return;
    }
    const count = outline.length;
    const position = [];
    const indices = [];
    for (const direction of [-1, 1]) {
      const offset = thickness * direction * 0.5;
      const start = position.length / 3;
      position.push(...center.clone().addScaledVector(normal, offset).toArray());
      for (const point of outline) position.push(...vector(point).addScaledVector(normal, offset * 0.25).toArray());
      for (let n = 0; n < count; n += 1) {
        const a = start + 1 + n;
        const b = start + 1 + (n + 1) % count;
        indices.push(...(direction === 1 ? [start, a, b] : [start, b, a]));
      }
    }
    for (let n = 0; n < count; n += 1) {
      const a = n + 1;
      const b = 1 + (n + 1) % count;
      indices.push(a, b, a + count + 1, b, b + count + 1, a + count + 1);
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(position, 3));
    geometry.setIndex(indices);
    this.mesh(name, geometry, color, bone);
  }

  roundedBlade(name, outline, center, normal, color, bone, thickness) {
    const position = [];
    const indices = [];
    const perimeter = new CatmullRomCurve3(outline.map(vector), true, "catmullrom", 0.21);
    const columns = outline.length * 5;
    const rows = 4;
    const halfSize = rows * columns + 1;
    for (const sign of [-1, 1]) {
      const first = position.length / 3;
      position.push(...center.clone().addScaledVector(normal, sign * thickness * 0.5).toArray());
      for (let row = 1; row <= rows; row += 1) {
        const radial = row / rows;
        const bevel = Math.sqrt(1 - radial ** 4);
        for (let column = 0; column < columns; column += 1) {
          const phase = column / columns;
          const quill = /Feather|Membrane|DorsalPlate/.test(name) ? 0.09 * Math.cos(phase * TAU * 6) * Math.sin(radial * Math.PI) : 0;
          const offset = sign * thickness * (0.125 + 0.375 * bevel + quill);
          const point = center.clone().lerp(perimeter.getPoint(phase), radial).addScaledVector(normal, offset);
          position.push(...point.toArray());
          const index = first + 1 + (row - 1) * columns + column;
          const next = first + 1 + (row - 1) * columns + (column + 1) % columns;
          if (row === 1) indices.push(...(sign > 0 ? [first, index, next] : [first, next, index]));
          else if (sign > 0) indices.push(index - columns, index, next, index - columns, next, next - columns);
          else indices.push(index - columns, next, index, index - columns, next - columns, next);
        }
      }
    }
    const rim = 1 + (rows - 1) * columns;
    for (let column = 0; column < columns; column += 1) {
      const a = rim + column;
      const b = rim + (column + 1) % columns;
      indices.push(a, b, a + halfSize, b, b + halfSize, a + halfSize);
    }
    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(position, 3));
    geometry.setIndex(indices);
    this.mesh(name, geometry, color, bone);
  }

  tail(name, points, color = this.main) {
    const start = points[0].slice(0, 3);
    const joint = points[Math.floor(points.length / 2)].slice(0, 3);
    const end = points.at(-1).slice(0, 3);
    this.bone("TailBase", "Spine", start, joint);
    this.bone("TailMid", "TailBase", joint, end);
    const middle = (start[0] + end[0]) / 2;
    this.tube(name, points, color, "TailBase", [0, 1, 0], 28, 15,
      (x) => ["TailMid", "TailBase", smooth(end[0], middle, x)]);
  }

  wearables(gear, reach) {
    const [x, y, z] = gear;
    const s = Math.max(0.04, reach * 0.06);
    const specs = [
      ["WearableHarness", "back", "#547c74", [x, y - s * 0.08, z], [s * 1.9, s * 0.24, s * 1.72]],
      ["WearableHousing", "back", "#b18450", [x, y + s * 0.27, z], [s * 1.40, s * 0.40, s * 0.76]],
      ["WearableBuckles", "back", "#829391", [x + s * 0.72, y + s * 0.19, z], [s * 0.27, s * 0.24, s * 0.82]],
      ["WearableBeacon", "back", "#69b6ad", [x - s * 0.23, y + s * 0.61, z], [s * 0.59, s * 0.32, s * 0.43]],
    ];
    for (const [name, socket, tint, at, size] of specs) {
      const geometry = new BoxGeometry(...size);
      geometry.translate(...at);
      this.mesh(name, geometry, tint, "Spine", undefined, true);
      this.equipment.push({ object: name, socket });
    }
  }

  finish(spec) {
    const anatomy = new Box3();
    for (const part of this.parts) {
      for (let n = 0; n < part.positions.length; n += 3) anatomy.expandByPoint(vector(part.positions.slice(n, n + 3)));
    }
    if (anatomy.isEmpty()) throw new Error("No geometry for " + spec.id);
    const xSpan = anatomy.max.x - anatomy.min.x;
    const mode = this.metric || (spec.group === "pterosaur" ? "span" : "length");
    const extent = mode === "span" ? anatomy.max.z - anatomy.min.z : xSpan;
    const scale = spec.length_m / extent;
    const origin = anatomy.getCenter(new Vector3());
    if (!this.swimmer && !this.flyer) origin.y = anatomy.min.y;
    const gear = this.gear || [origin.x + xSpan * 0.10, anatomy.max.y * 0.89, 0];
    const sockets = {
      head: this.joints.get("Head").tail,
      back: gear,
      left: [gear[0], gear[1] - xSpan * 0.055, anatomy.min.z * 0.48],
      right: [gear[0], gear[1] - xSpan * 0.055, anatomy.max.z * 0.48],
      tail: this.joints.get("TailMid").head,
    };
    if (this.gear !== false) this.wearables(gear, xSpan);
    const transform = (point) => vector(point).sub(origin).multiplyScalar(scale).toArray().map(round);
    const ids = new Map(Array.from(this.joints.keys(), (name, n) => [name, n]));
    const parts = this.parts.map(({ skin, ...part }) => {
      const skin_indices = [];
      const skin_weights = [];
      for (const [first, second, weight] of skin) {
        if (!ids.has(first) || !ids.has(second)) throw new Error("Unknown skin joint");
        skin_indices.push(ids.get(first), ids.get(second));
        skin_weights.push(round(1 - weight), round(weight));
      }
      for (let n = 0; n < part.positions.length; n += 3) {
        const point = transform(part.positions.slice(n, n + 3));
        for (let axis = 0; axis < 3; axis += 1) part.positions[n + axis] = point[axis];
      }
      return { ...part, skin_indices, skin_weights };
    });
    return {
      species: spec.id, common_name: spec.name, scientific: spec.scientific, length_m: spec.length_m,
      coordinate_system: "+X forward, +Y up, +Z right", material_color_space: "linear-srgb", generator: "Three.js",
      locomotion: this.flyer ? "roster_flight" : this.swimmer ? "roster_swim" : "roster_land",
      joints: Array.from(this.joints.values(), ({ name, parent, head, tail }) => ({ name, parent, head: transform(head), tail: transform(tail) })),
      sockets: Object.fromEntries(Object.entries(sockets).map(([name, point]) => [name, transform(point)])),
      materials: this.materials, equipment: this.equipment, parts,
    };
  }
}
