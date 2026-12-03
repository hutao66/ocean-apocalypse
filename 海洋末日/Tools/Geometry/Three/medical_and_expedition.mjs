import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';
import * as T from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then(buffer => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const colors = {
  enamel: [0x407c79, .26, .61],
  white: [0xe0ddbf, .06, .49],
  steel: [0x778f94, .42, .5],
  dark: [0x2a3b41, .26, .74],
  amber: [0xdfa84d, .14, .48],
  blue: [0x416780, .26, .62],
  glass: [0x244d61, .49, .23],
  red: [0x9e594a, .11, .58],
  wood: [0x9c7b56, .07, .86],
  lightWood: [0xb49064, .05, .85],
  fabric: [0x7e9898, .02, .91],
  cyan: [0x87cad0, .12, .38],
  brass: [0xa7875e, .51, .51],
  lamp: [0xbaffd3, .02, .42, 0x7edeb4],
};
const materials = Object.fromEntries(Object.entries(colors).map(([name, [color, metalness, roughness, emissive]]) => [
  name, new T.MeshStandardMaterial({ name, color, metalness, roughness, emissive: emissive ?? 0, emissiveIntensity: .45 }),
]));
const up = new T.Vector3(0, 1, 0);
const xAxis = new T.Vector3(1, 0, 0);
const zAxis = new T.Vector3(0, 0, 1);

class Assembly {
  staticGeometry = new Map();
  root;
  constructor(name) {
    this.root = new T.Group();
    this.root.name = name;
  }
  add(material, geometry, position, rotation = null) {
    if (rotation) geometry.applyQuaternion(rotation);
    geometry.translate(...position);
    const mesh = geometry.index ? geometry.toNonIndexed() : geometry;
    mesh.deleteAttribute('uv');
    const parts = this.staticGeometry.get(material) ?? [];
    parts.push(mesh);
    this.staticGeometry.set(material, parts);
  }
  part(name, position) {
    const part = new Assembly(name);
    part.root.position.set(...position);
    this.root.add(part.root);
    return part;
  }
  box(material, size, position, radius = .014, euler = null) {
    const rotation = euler ? new T.Quaternion().setFromEuler(new T.Euler(...euler)) : null;
    this.add(material, new RoundedBoxGeometry(...size, 1, Math.min(radius, ...size.map(n => n * .34))), position, rotation);
  }
  cyl(material, radius, size, position, axis = up, sides = 22, bottomRadius = radius) {
    const rotation = new T.Quaternion().setFromUnitVectors(up, axis);
    this.add(material, new T.CylinderGeometry(radius, bottomRadius, size, sides), position, rotation);
  }
  tube(material, radius, startPoint, finishPoint, sides = 10) {
    const start = new T.Vector3(...startPoint);
    const end = new T.Vector3(...finishPoint);
    const axis = end.clone().sub(start);
    const length = axis.length();
    if (length < .00001) return;
    this.cyl(material, radius, length, start.lerp(end, .5).toArray(), axis.normalize(), sides);
  }
  hose(material, radius, points) {
    const curve = new T.CatmullRomCurve3(points.map(point => new T.Vector3(...point)));
    this.add(material, new T.TubeGeometry(curve, 24, radius, 8), [0, 0, 0]);
  }
  ring(material, major, minor, position, axis = zAxis) {
    const rotation = new T.Quaternion().setFromUnitVectors(zAxis, axis);
    this.add(material, new T.TorusGeometry(major, minor, 8, 26), position, rotation);
  }
  dome(material, scale, position) {
    const mesh = new T.SphereGeometry(1, 26, 16);
    mesh.scale(...scale);
    this.add(material, mesh, position);
  }
  sheet(material, points) {
    const coords = [];
    for (let i = 1; i < points.length - 1; i++) coords.push(...points[0], ...points[i], ...points[i + 1]);
    const geometry = new T.BufferGeometry();
    geometry.setAttribute('position', new T.Float32BufferAttribute(coords, 3));
    geometry.computeVertexNormals();
    this.add(material, geometry, [0, 0, 0]);
  }
  finish() {
    for (const [name, parts] of this.staticGeometry) {
      const mesh = new T.Mesh(mergeVertices(mergeGeometries(parts)), materials[name]);
      mesh.name = name;
      this.root.add(mesh);
    }
    return this.root;
  }
}

function bolt(a, x, y, z, axis = up) {
  a.cyl('brass', .013, .012, [x, y, z], axis, 6);
}

function control(a, x, y, z, width = .21) {
  a.box('dark', [width, .125, .052], [x, y, z]);
  a.box('glass', [width * .57, .064, .014], [x - width * .07, y + .011, z + .030]);
  for (const n of [0, 1, 2]) a.cyl(n === 0 ? 'lamp' : 'amber', .008, .01, [x + width * .35, y + (n - 1) * .025, z + .033], zAxis, 10);
}

function plankDeck(a, width, depth, count, clear = .11) {
  a.box('dark', [width, .14, depth], [0, .07, 0]);
  const spacing = (depth - clear) / count;
  for (let i = 0; i < count; i++) {
    const z = -depth * .5 + clear * .5 + spacing * (i + .5);
    a.box(i % 3 === 0 ? 'wood' : 'lightWood', [width - .055, .037, spacing - .009], [0, .151, z], .003);
    if (i % 2 === 0) for (const x of [-width * .42, width * .42]) bolt(a, x, .169, z);
  }
}

function fenders(a, width, depth, y) {
  for (const x of [-width, width]) {
    a.tube('steel', .027, [x, y + .24, -depth], [x, y + .24, depth - .23]);
    for (const z of [-depth, 0, depth - .23]) {
      a.tube('enamel', .031, [x, y, z], [x, y + .29, z]);
      a.cyl('brass', .043, .018, [x, y + .292, z]);
      a.cyl('dark', .077, .14, [x, y - .037, z], up, 16);
    }
  }
}

function crate(a, size, pos) {
  const [w, h, d] = size;
  const [x, y, z] = pos;
  a.box('wood', size, pos);
  for (const edge of [-1, 1]) {
    a.box('dark', [.035, h + .009, d + .006], [x + edge * w * .34, y, z], .005);
  }
  a.box('white', [w * .38, h * .24, .01], [x, y + h * .14, z + d / 2], .003);
}

function dock(a, cargo) {
  plankDeck(a, 1.81, 1.84, 14);
  fenders(a, .83, .78, .19);
  a.box('amber', [1.18, .016, .084], [0, .183, .77], .003);
  for (const x of [-.45, .45]) {
    a.box('enamel', [.24, .13, .13], [x, .24, .63]);
    a.tube('brass', .025, [x - .09, .32, .63], [x + .09, .32, .63]);
  }
  if (cargo) {
    for (const x of [-.64, .64]) for (const z of [-.68,-.02]) {
      a.box('dark', [.06, .84, .06], [x, .61, z]);
      a.tube('steel', .017, [x, .88, z], [x * .74, 1.02, z]);
    }
    for (let i = 0; i < 8; i++) {
      a.box('blue', [.187, .032, .77], [-.59 + i * .17, 1.035, -.35], .005, [.105, 0, 0]);
      a.box('cyan', [.011, .018, .75], [-.665 + i * .17, 1.053, -.35], .003, [.105, 0, 0]);
    }
    crate(a, [.35, .24, .37], [-.35, .3, -.35]);
    crate(a, [.28, .21, .25], [.35, .285, -.52]);
    crate(a, [.3, .19, .32], [.44, .28, -.05]);
    a.box('dark', [.52, .11, .37], [-.36, .226, .36]);
    a.box('steel', [.55, .026, .40], [-.36, .296, .36]);
    const hoist = a.part('CranePivot', [.65, .195, .5]);
    hoist.tube('steel', .034, [0, 0, 0], [0, .65, 0]);
    hoist.tube('amber', .025, [0, .62, 0], [-.47, .62, 0]);
    hoist.tube('dark', .007, [-.45, .62, 0], [-.45, .3, 0]);
    hoist.ring('steel', .027, .008, [-.45, .265, 0]);
    hoist.finish();
  } else {
    a.tube('steel', .03, [-.64, .17, -.67], [-.64, 1.14, -.67]);
    a.cyl('amber', .051, .061, [-.64, 1.15, -.67]);
    a.box('amber', [.24, .145, .012], [-.51, .91, -.67], .003, [0, 0, -.12]);
    a.box('enamel', [.36, .31, .25], [.41, .32, -.43]);
    control(a, .41, .39, -.293);
    for (let i = 0; i < 6; i++) {
      a.box('steel', [.13, .023, .045], [0, .176, -.68 + i * .12]);
    }
  }
}

function propeller(a, name, x, y, z, radius) {
  const rotor = a.part(name, [x, y, z]);
  rotor.cyl('brass', radius * .34, .05, [0, 0, 0], zAxis, 14);
  for (let i = 0; i < 4; i++) {
    const angle = i * Math.PI / 2;
    rotor.box('steel', [radius * 1.14, radius * .34, .019], [Math.cos(angle) * radius * .57, Math.sin(angle) * radius * .57, 0], .007, [.3, 0, angle + .28]);
  }
  rotor.finish();
}

function surfaceHull(a, halfWidth, length, cutter) {
  const rows = [[.04,-.5],[.37,-.42],[.72,-.3],[.95,-.12],[1,.15],[.92,.41],[.83,.48]];
  const level = cutter ? .42 : .32;
  const keel = cutter ? .088 : .065;
  for (const side of [-1, 1]) {
    for (let i = 0; i < rows.length - 1; i++) {
      const [w,z] = rows[i];
      const [nw,nz] = rows[i + 1];
      const vertex = (width, depth, height) => [side * width * halfWidth, height, depth * length];
      const rim = vertex(w,z,level), next = vertex(nw,nz,level);
      const seam = vertex(w * .9,z,level - .083), nextSeam = vertex(nw * .9,nz,level - .083);
      const base = vertex(w * .6,z,keel), nextBase = vertex(nw * .6,nz,keel);
      for (const [color, face] of [
        ['white', [rim,next,nextSeam,seam]],
        [cutter ? 'blue' : 'enamel', [seam,nextSeam,nextBase,base]],
        ['dark', [base,nextBase,next,rim]],
      ]) a.sheet(color, side > 0 ? face : face.slice().reverse());
      a.tube('dark', .016, rim, next);
    }
  }
  a.box('dark', [halfWidth * 1.46, .1, .045], [0, level - .055, length * .48]);
  for (let i = 0; i < 13; i++) {
    const z = length * (-.28 + i * .054);
    a.box(i % 2 ? 'wood' : 'lightWood', [halfWidth * 1.36, .03, length * .05], [0, keel + .062, z], .005);
  }
  for (const x of [-halfWidth * .27, halfWidth * .27]) a.box('dark', [.11, .076, length * .72], [x, .038, 0]);
}

function boat(a, cutter) {
  const width = cutter ? .79 : .433, length = cutter ? 2.69 : 1.82;
  surfaceHull(a, width, length, cutter);
  if (cutter) {
    a.box('white', [.94, .36, .79], [0, .4, -.32]);
    a.box('glass', [.86, .23, .68], [0, .678, -.36]);
    a.box('blue', [1.03, .067, .85], [0, .824, -.36]);
    for (const x of [-.415, 0, .415]) a.box('white', [.034, .23, .71], [x, .681, -.36], .004);
    a.tube('dark', .032, [0, .81, -.41], [0, 1.39, -.41]);
    a.tube('steel', .019, [-.25, 1.25, -.41], [.25, 1.25, -.41]);
    a.box('white', [.36, .069, .13], [0, 1.28, -.41]);
    a.dome('lamp', [.048, .047, .039], [0, 1.41, -.41]);
    for (const x of [-.62, .62]) {
      a.tube('steel', .026, [x, .64, .2], [x, .64, 1.06]);
      for (const z of [.21, .63, 1.05]) a.tube('steel', .020, [x, .40, z], [x, .64, z]);
    }
    a.box('amber', [.48, .086, .38], [.12, .42, .66]);
    propeller(a, 'PortPropeller', -.27, .15, 1.27, .12);
    propeller(a, 'StarboardPropeller', .27, .15, 1.27, .12);
  } else {
    for (const z of [-.26, .15, .52]) a.box('lightWood', [.66, .05, .15], [0, .295, z]);
    a.box('amber', [.28, .13, .27], [0, .255, -.48]);
    a.tube('wood', .016, [-.32, .363, -.4], [.30, .385, .62]);
    a.box('lightWood', [.095, .033, .20], [.25, .377, .54], .01, [0, -.4, 0]);
    a.box('dark', [.20, .24, .20], [0, .342, .84]);
    a.box('amber', [.218, .044, .215], [0, .468, .84]);
    propeller(a, 'PortPropeller', 0, .115, .90, .076);
  }
}

function diveRig(a) {
  plankDeck(a, .86, 1.76, 9);
  a.box('enamel', [.68, .25, .47], [0, .29, .44]);
  for (const x of [-.205, .205]) {
    a.cyl('amber', .111, .50, [x, .54, -.42]);
    a.dome('amber', [.11, .09, .11], [x, .79, -.42]);
    a.cyl('steel', .038, .081, [x, .87, -.42]);
    for (const y of [.38, .68]) a.cyl('dark', .119, .031, [x, y, -.42]);
    a.hose('brass', .017, [[x,.91,-.42],[x,.91,-.3],[x,.76,.02],[x,.76,.14]]);
    a.cyl('steel', .071, .044, [x * .8, .758, .17], zAxis);
    a.cyl('white', .057, .012, [x * .8, .759, .195], zAxis);
    a.tube('red', .006, [x * .8, .759, .204], [x * .8 + .023, .786, .204]);
  }
  const reel = a.part('HoseReel', [0, .52, .48]);
  reel.cyl('steel', .20, .042, [-.185, 0, 0], xAxis);
  reel.cyl('steel', .20, .042, [.185, 0, 0], xAxis);
  for (let i = -4; i <= 4; i++) reel.ring('dark', .143, .014, [i * .031, 0, 0], xAxis);
  reel.finish();
  a.hose('dark', .026, [[.22,.51,.47],[.34,.51,.62],[.34,.32,.79],[.13,.26,.82]]);
}

function submarine(a) {
  const y = .46;
  a.cyl('amber', .409, 1.35, [0, y, .025], zAxis, 36);
  a.dome('amber', [.409,.409,.44], [0, y, -.627]);
  a.dome('amber', [.409,.409,.44], [0, y, .689]);
  a.cyl('steel', .238, .105, [0, y, -1.028], zAxis, 28);
  a.dome('glass', [.212,.212,.113], [0, y, -1.073]);
  for (const z of [-.54,.55]) {
    a.cyl('enamel', .422, .095, [0,y,z], zAxis, 34);
    for (let i = 0; i < 12; i++) {
      const t = i * Math.PI / 6;
      bolt(a, .422 * Math.cos(t), y + .422 * Math.sin(t), z, zAxis);
    }
  }
  a.cyl('dark', .163, .068, [0, .892, -.08]);
  a.cyl('steel', .143, .034, [0, .953, -.08]);
  a.tube('steel', .018, [.13, .853, .45], [.13, 1.19, .45]);
  a.dome('lamp', [.042, .035, .051], [.13, 1.195, .45]);
  for (const side of [-1, 1]) {
    const x = side * .57;
    a.box('dark', [.15, .105, 2.46], [x, .0525, 0]);
    a.cyl('enamel', .136, .36, [x, y, .44], zAxis, 26);
    a.ring('steel', .119, .019, [x, y, .645]);
    a.cyl('dark', .096, .018, [x, y, .635], zAxis);
    propeller(a, side < 0 ? 'PortPropeller' : 'StarboardPropeller', x, y, .665, .084);
    a.dome('lamp', [.055,.055,.043], [x * .63, .69, -.86]);
    for (const z of [-.65,.65]) a.tube('steel', .04, [x,.10,z], [x * .61,.32,z]);
    a.ring('brass', .061, .013, [x * .72, .58, -.52], xAxis);
  }
}
function table(a, width, depth, surface = 'white', raised = .59) {
  const w = width * .78, d = depth * .74;
  for (const x of [-w * .45, w * .45]) for (const z of [-d * .41, d * .41]) {
    a.box('dark', [.061, raised, .061], [x, raised / 2, z]);
    a.box('steel', [.082, .044, .083], [x, .022, z], .006);
  }
  a.box('enamel', [w, .103, d], [0, raised, 0]);
  a.box(surface, [w + .028, .035, d + .028], [0, raised + .071, 0]);
  a.box('dark', [w * .83, .042, d * .67], [0, .229, 0]);
  return raised + .095;
}

function tray(a, w, d, x, y, z, color = 'steel') {
  a.box(color, [w, .036, d], [x, y, z], .006);
  for (const side of [-1, 1]) {
    a.box(color, [.026, .04, d], [x + side * w * .467, y + .024, z], .006);
    a.box(color, [w, .04, .026], [x, y + .024, z + side * d * .47], .006);
  }
}

function packet(a, color, w, d, x, y, z) {
  a.box(color, [w, .041, d], [x, y, z], .008);
  a.box('white', [.032, .014, d * .72], [x, y + .022, z], .004);
}

function bottle(a, color, x, y, z, size = .074) {
  a.cyl(color, size, size * 1.83, [x, y + size, z], up, 14);
  a.cyl('white', size * .55, size * .39, [x, y + size * 2.06, z], up, 12);
  a.cyl('white', size * 1.03, size * .34, [x, y + size * .96, z], up, 14);
}

function medicalMarker(a, x, y, z) {
  a.box('white', [.132, .132, .017], [x, y, z], .012);
  a.box('red', [.072, .024, .012], [x, y, z + .009], .003);
  a.box('red', [.024, .071, .012], [x, y, z + .009], .003);
}

function inspection(a, x, y, z) {
  a.tube('steel', .016, [x,y - .28,z], [x,y,z]);
  const lamp = a.part('InspectionLamp', [x, y, z]);
  lamp.box('lamp', [.126, .04, .09], [0, 0, 0], .009);
  lamp.finish();
}

function bed(a, kind) {
  for (const x of [-.52,.52]) for (const z of [-.74,.74]) {
    a.tube('dark', .038, [x,.038,z], [x,.45,z]);
    a.box('steel', [.13,.07,.15], [x,.035,z]);
  }
  a.box('enamel', [1.18,.15,1.70], [0,.37,0]);
  a.box('fabric', [1.10,.14,1.59], [0,.505,-.013], .055);
  a.box('white', [.80,.126,.38], [0,.577,-.55], .059);
  a.box(kind === 'blanket_room' ? 'red' : 'blue', [1.11,.056,.94], [0,.598,.256], .022);
  for (const side of [-1,1]) a.box('white', [.026,.027,.88], [side * .46,.628,.24], .003);
  for (const x of [-.59,.59]) for (const z of [-.68,.68]) {
    a.tube('steel', .022, [x,.38,z], [x,.80,z]);
    bolt(a, x, .824, z);
  }
  if (kind === 'blanket_room') {
    a.box('enamel', [1.28,.067,1.66], [0,1.23,-.05], .021);
    for (const x of [-.60,.60]) {
      a.box('fabric', [.054,.62,1.47], [x,.897,-.04], .015);
      for (const z of [-.62,-.43,-.24,-.05,.14,.33,.52])
        a.box('white', [.015,.545,.017], [x + Math.sign(x) * .032,.904,z], .004);
    }
    inspection(a, -.48, 1.17, .32);
  } else {
    a.box('wood', [.21,.25,.38], [.77,.34,-.44]);
    bottle(a,'cyan',.77,.47,-.44,.045);
    a.tube('steel', .021, [-.57,.79,-.71], [.57,.79,-.71]);
  }
}

function rack(a, width, depth, kind) {
  const w = width * .73, d = depth * .65;
  for (const x of [-w * .45,w * .45]) for (const z of [-d * .40,d * .40]) {
    a.box('enamel', [.054, 1.20,.054], [x,.60,z]);
    a.box('dark', [.092,.043,.087], [x,.0215,z]);
  }
  a.box('dark', [w,.042,d], [0,.22,0], .006);
  a.box('steel', [w,.039,d], [0,.55,0], .006);
  a.box('white', [w,.047,d], [0,1.21,0], .006);
  if (kind === 'saline_shelf' || kind === 'water_break_station') {
    for (const x of [-.19,0,.19]) bottle(a,'cyan',x,.58,-d*.13,.061);
    if (kind === 'water_break_station') {
      a.cyl('cyan', .215,.32,[0,.916,-d*.12],up,26);
      a.cyl('steel',.218,.039,[0,1.10,-d*.12],up,26);
      a.tube('brass',.023,[0,.83,-d*.07],[0,.83,d*.43]);
      a.tube('brass',.022,[0,.83,d*.43],[0,.76,d*.43]);
      tray(a,.45,.43,0,.591,d*.19);
    } else {
      a.tube('steel', .021, [-w*.43,1.12,d*.28], [w*.43,1.12,d*.28]);
      for (const x of [-.16,.16]) {
        a.tube('brass', .008,[x,1.12,d*.28],[x,.88,d*.28]);
        a.box('cyan',[.08,.15,.038],[x,.89,d*.28]);
      }
    }
  } else {
    for (const y of [.257,.59,.893]) {
      if (y > .59) a.box('steel',[w,.034,d],[0,y - .019,0]);
      const bins = width === 1 ? [-.17,.17] : [-.44,0,.44];
      for (const x of bins) {
        if (kind === 'field_cleaning_cabinet' || kind === 'treatment_container_rack') {
          tray(a, width === 1 ? .25 : .32, d * .62, x,y+.038,-d*.07);
          for (const offset of [-.05,.05]) a.tube('brass', .009, [x+offset,y+.07,-d*.26],[x+offset,y+.07,d*.13]);
        } else {
          const color = y < .28 ? 'blue' : y > .65 ? 'white' : 'enamel';
          a.box(color, [width === 1 ? .26 : .36,.112,d*.65], [x,y+.065,-d*.04]);
          a.box('amber', [.118,.029,.014], [x,y+.065,d*.287], .004);
        }
      }
    }
  }
  if (kind === 'clinic_splint_rack') {
    for (const x of [-.38,0,.38]) {
      a.box('lightWood',[.09,.045,.47],[x,.639,0]);
      for (const z of [-.147,.14]) a.box('red',[.10,.036,.042],[x,.663,z]);
    }
  }
  medicalMarker(a,0,1.12,d*.50);
}

function care(a, width, depth, kind) {
  const y = table(a,width,depth);
  const left = width * -.21, right = width * .21, cap = depth * .26;
  tray(a,width * .36,depth * .32,left,y+.022,.04);
  if (kind === 'irritation_station') {
    a.dome('steel', [.254,.071,.182], [left,y+.046,.02]);
    a.dome('glass', [.211,.040,.145], [left,y+.078,.02]);
    a.hose('brass', .018, [[left,y,.22],[left,y+.28,.22],[left,y+.31,.08],[left,y+.255,.05]]);
    bottle(a,'cyan',right,y,cap-.11);
  } else {
    for (const i of [0,1,2]) packet(a,i === 1 ? 'fabric' : 'white',.12,.18,left + (i - 1) * .11,y+.063,.027);
    a.box('enamel',[.31,.23,.30],[right,y+.12,-cap*.52]);
    a.box('white',[.34,.036,.32],[right,y+.251,-cap*.52]);
    medicalMarker(a,right,y+.135,-cap*.52+.155);
  }
}

function press(a, width, depth, kind) {
  const y = table(a,width,depth,'steel');
  const distance = width * .245, travel = depth * .20;
  const deepBed = kind === 'med_case_mold';
  for (const x of [-distance,distance]) {
    a.tube('steel',.027,[x,y,-travel],[x,y+.54,-travel]);
    a.tube('steel',.021,[x,y,travel],[x,y+.51,travel]);
    bolt(a,x,y+.558,-travel);
  }
  a.box('enamel',[distance*2+.17,.115,.18],[0,y+.53,-travel]);
  a.box(deepBed ? 'blue' : 'amber',[distance*2+.15,.14,.27],[0,y+.56,-travel-.014]);
  const ram = a.part('PressRam',[0,y+.404,-travel]);
  ram.cyl('steel',.064,.23,[0,0,0],up,20);
  ram.box('dark',[distance*1.65,.067,.27],[0,-.135,0]);
  ram.finish();
  a.box('dark',[distance*1.76,.047,.31],[0,y+.045,-travel]);
  const product = kind === 'rest_bunk_padding' ? 'fabric' : (deepBed ? 'blue' : 'white');
  packet(a,product,distance * 1.45,.235,0,y+.095,0);
  if (kind === 'cot_support_press') {
    a.tube('steel', .033, [-distance,y+.123,travel],[distance,y+.123,travel]);
    a.box('enamel',[.16,.057,.20],[-distance*.66,y+.103,travel]);
  }
  control(a,distance,y+.528,-travel+.151,.18);
  inspection(a, -distance,y+.484,travel);
}

function roller(a, width, depth, kind) {
  const w = width*.46, y = table(a,width,depth,kind === 'cover_cloth_table' ? 'lightWood' : 'white');
  const drumAxis = width === 1 ? zAxis : xAxis;
  const half = width === 1 ? depth * .235 : width * .232;
  const coilKind = kind === 'thread_rack';
  const seamKind = kind === 'cover_cloth_table';
  if (coilKind || seamKind) {
    a.box('enamel',[w,.12,depth*.32],[0,y+.066,-depth*.12]);
    const spool = a.part('DriveSpool',[0,y+.26,-depth*.12]);
    for (const x of [-.112,.112]) spool.cyl('dark',.115,.022,[x,0,0],xAxis,14);
    for (let i=0;i<10;i++) spool.ring('fabric',.087,.012,[-.09+i*.020,0,0],xAxis);
    spool.finish();
    if (seamKind) {
      a.box('enamel',[.12,.34,.23],[-w*.49,y+.2,-depth*.05]);
      a.box('enamel',[.40,.096,.21],[-.038,y+.345,-depth*.05]);
      a.tube('steel',.01,[.125,y+.31,-depth*.03],[.125,y+.063,-depth*.03]);
      packet(a,'blue',.35,.45,0,y+.029,depth*.08);
    } else {
      a.tube('brass',.008,[0,y+.26,depth*.06],[0,y+.09,depth*.27]);
      a.cyl('steel',.067,.064,[0,y+.106,depth*.31],up,16);
    }
    return;
  }
  const base = [0,y+.24,-depth*.05];
  const spool = a.part('Roller',base);
  spool.cyl('enamel', .11, half*2,[0,0,0],drumAxis,24);
  for (let i = -2; i <= 2; i++) {
    const offset = drumAxis.clone().multiplyScalar(half * i / 2.5).toArray();
    spool.ring('steel',.110,.011,offset,drumAxis);
  }
  spool.finish();
  for (const side of [-1,1]) {
    const end = drumAxis.clone().multiplyScalar(half + .043).toArray();
    a.box('dark',[.13,.32,.13],[end[0]*side, y+.164, base[2]+end[2]*side]);
  }
  a.box(kind === 'label_printer' ? 'amber' : 'enamel',[w*1.25,.126,depth*.30],[0,y+.352,-depth*.23]);
  packet(a, kind === 'wash_roll_reclaimer' ? 'cyan' : 'fabric', width*.49,depth*.31,0,y+.041,depth*.20);
  control(a,width*.176,y+.216,depth*.33,.19);
  if (kind === 'paper_stock_cutter') {
    const blade = a.part('PressRam', [0,y+.259,depth*.18]);
    blade.box('steel',[width*.55,.032,.067],[0,0,0]);
    blade.finish();
    a.tube('amber',.018,[width*.21,y+.28,depth*.18],[width*.27,y+.44,depth*.24]);
  }
}

function smallBench(a,width,depth,kind) {
  const y = table(a,width,depth,'steel');
  const center = width * -.067;
  tray(a,width*.31,depth*.42,width*.24,y+.029,0);
  if (kind === 'measurement_scope') {
    a.tube('dark',.052,[center,y,-.19],[center,y+.41,-.19]);
    a.tube('steel',.099,[center,y+.38,-.20],[center,y+.24,.02]);
    a.cyl('cyan',.085,.056,[center,y+.22,.038],up,18);
    tray(a,.31,.32,center,y+.038,.09,'dark');
    a.box('glass',[.12,.026,.13],[center,y+.071,.09]);
    inspection(a,center-.29,y+.31,.15);
  } else if (kind === 'hood_assembly') {
    for (const x of [-.58,.58]) a.tube('enamel',.025,[x,y,-.30],[x,y+.57,-.30]);
    a.tube('steel',.024,[-.59,y+.57,-.30],[.59,y+.57,-.30]);
    for (let i=0;i<12;i++) a.box('fabric',[.085,.485,.027],[-.52+i*.091,y+.32,-.31+(i%2)*.009],.007);
    a.box('white',[.78,.058,.40],[0,y+.033,.16]);
  } else if (kind === 'medical_glass_tray' || kind === 'medical_hardware_case') {
    for (const index of [0,1,2]) {
      if (kind === 'medical_glass_tray') bottle(a,'cyan',center+(index-1)*.18,y,-.21,.049);
      else tray(a,.29,.42,center + .135,0.176 + index*.089 + y,-.36,'steel');
    }
    control(a,center,y+.15,-.1,.18);
  } else {
    const drive = a.part('ToolCarriage',[center,y+.119,-depth*.04]);
    drive.box('enamel',[.255,.112,.22],[0,0,0]);
    drive.tube('steel',.032,[0,0,.08],[0,0,.19]);
    drive.box('amber',[.134,.045,.06],[0,.07,0]);
    drive.finish();
    for (const x of [-.09,.09]) a.tube('steel',.022,[center+x,y+.038,-depth*.26],[center+x,y+.038,depth*.23]);
    if (kind === 'cot_rail_bender') {
      a.hose('steel',.025,[[-width*.32,y+.071,-.19],[-width*.22,y+.071,-.22],[width*.19,y+.071,-.18],[width*.25,y+.072,.15]]);
    } else {
      for (const n of [0,1,2]) a.box('brass',[.075,.032,.074],[width*.24,y+.076,-depth*.13+n*depth*.11],.007);
    }
  }
}
const motion = (node, kind, axis, amount) => ({ node, kind, axis, amount });
const spinX = [1, 0, 0], spinY = [0, 1, 0], spinZ = [0, 0, 1];
const gear = {
  expedition_dock: [2, 2, a => dock(a, false)],
  trade_port: [2, 2, a => dock(a, true), [motion('CranePivot','swing',spinY,.32)]],
  survey_boat: [1, 2, a => boat(a, false), [motion('PortPropeller','spin',spinZ,1.7)]],
  survey_cutter: [2, 3, a => boat(a, true), [motion('PortPropeller','spin',spinZ,1.6),motion('StarboardPropeller','spin',spinZ,-1.6)]],
  survey_submarine: [2, 3, submarine, [motion('PortPropeller','spin',spinZ,1.3),motion('StarboardPropeller','spin',spinZ,-1.3)]],
  dive_rig: [1, 2, diveRig, [motion('HoseReel','spin',spinX,.52)]],
  starter_industry: [1, 1, a => press(a,1,1,'cot_support_press'), [motion('PressRam','slide',[0,-1,0],.12)]],
  starter_medical: [1, 1, a => care(a,1,1,'first_aid_post')],
  starter_storage: [1, 1, a => rack(a,1,1,'wound_stock_bin')],
};

const healthProfiles = {
  first_aid_post: [2,1,care],
  irritation_station: [2,1,care],
  clinic_splint_rack: [2,1,rack],
  blanket_room: [2,2,bed],
  crew_bunk: [2,2,bed],
  supply_packer: [1,2,press],
  textile_reclaimer: [1,2,roller],
  splint_repair_table: [2,1,smallBench],
  blanket_service: [2,1,roller],
  saline_shelf: [1,2,rack],
  water_break_station: [1,2,rack],
  field_cleaning_cabinet: [1,2,rack],
  clean_wrap_press: [1,2,press],
  splint_frame_bench: [2,1,smallBench],
  med_case_mold: [2,2,press],
  medical_glass_tray: [1,2,smallBench],
  thread_rack: [1,2,roller],
  insulation_liner_press: [2,1,press],
  cover_cloth_table: [1,2,roller],
  rest_bunk_padding: [2,1,press],
  cot_support_press: [2,1,press],
  wound_stock_bin: [1,2,rack],
  medical_hardware_case: [1,2,smallBench],
  measurement_scope: [2,1,smallBench],
  label_printer: [1,2,roller],
  medicine_rack_repair: [1,2,smallBench],
  cot_rail_bender: [2,1,smallBench],
  paper_stock_cutter: [1,2,roller],
  treatment_container_rack: [1,2,rack],
  wash_roll_reclaimer: [2,1,roller],
  hood_assembly: [2,1,smallBench],
};

for (const [id, [width, depth, builder]] of Object.entries(healthProfiles)) {
  const assemble = builder === bed ? a => bed(a,id) : a => builder(a,width,depth,id);
  const parts = builder === press ? [motion('PressRam','slide',[0,-1,0],.12)] :
    builder === roller ? [id === 'thread_rack' || id === 'cover_cloth_table' ? motion('DriveSpool','spin',spinX,.62) :
      motion('Roller','spin',width === 1 ? spinZ : spinX,.65)] :
    [smallBench].includes(builder) && !['measurement_scope','hood_assembly','medical_glass_tray','medical_hardware_case'].includes(id) ?
      [motion('ToolCarriage','slide',spinZ,.128)] : [];
  if (id === 'paper_stock_cutter') parts.push(motion('PressRam','slide',[0,-1,0],.14));
  gear[id] = [width, depth, assemble, parts];
}

async function exportAll() {
  const directory = fileURLToPath(new URL('../../../Assets/Equipment/Three/', import.meta.url));
  const exporter = new GLTFExporter();
  const manifest = {};
  await mkdir(directory, { recursive: true });
  for (const [id, [width, depth, populate, animations = []]] of Object.entries(gear)) {
    const assembly = new Assembly(id);
    populate(assembly);
    const body = assembly.finish();
    const bounds = new T.Box3().setFromObject(body);
    const size = bounds.getSize(new T.Vector3());
    const center = bounds.getCenter(new T.Vector3());
    const fit = Math.min(1, width * .98 / size.x, depth * .98 / size.z);
    body.scale.multiplyScalar(fit);
    body.position.set(-center.x * fit, -bounds.min.y * fit, -center.z * fit);
    const scene = new T.Scene();
    scene.add(body);
    const bytes = await exporter.parseAsync(scene, { binary: true });
    const file = id + '.glb';
    await writeFile(join(directory, file), new Uint8Array(bytes));
    const row = { asset: 'res://Assets/Equipment/Three/' + file, motion: animations };
    if (body.getObjectByName('InspectionLamp')) row.lamp = 'InspectionLamp';
    for (const marker of animations)
      if (!body.getObjectByName(marker.node)) throw new Error(id + ' missing ' + marker.node);
    manifest[id] = row;
  }
  await writeFile(join(directory, 'marine_health_manifest.json'), JSON.stringify(manifest, null, 2) + '\n');
  console.log('Exported ' + Object.keys(manifest).length + ' marine, clinical, and starter equipment models.');
}
await exportAll();
function polarHabitat(a) {
  const center = 1.54;
  a.cyl('steel', 1.52, .34,[0,.17,0],up,42);
  a.cyl('white', 1.16, 1.72,[0,center,0],up,48,1.43);
  a.cyl('red', 1.06, .27,[0,2.50,0],up,48,1.18);
  a.cyl('steel', .61,.28,[0,2.71,0],up,32,.74);
  a.cyl('dark',.39,.18,[0,2.91,0],up,28,.55);
  for (const level of [.34,.66,1.85,2.18]) a.cyl(level === .66 ? 'red' : 'steel', level > 1 ? 1.28 : 1.50,.072,[0,level,0],up,40);
  for (let index=0;index<12;index++) {
    const angle = index * Math.PI / 6;
    const x = Math.sin(angle), z = Math.cos(angle);
    a.tube('steel',.055,[x*1.42,.44,z*1.42],[x*1.17,2.38,z*1.17]);
    if(index % 2 === 0) {
      a.tube('dark',.081,[x*1.45,.88,z*1.45],[x*1.65,.20,z*1.65]);
      a.cyl('brass',.14,.15,[x*1.68,.145,z*1.68],up,12);
    }
    if(index === 0 || index === 1 || index === 2 || index === 11) {
      const axis = new T.Vector3(x,0,z);
      a.cyl('steel',.219,.12,[x*1.29,1.41,z*1.29],axis,26);
      a.cyl('red',.185,.035,[x*1.36,1.41,z*1.36],axis,26);
      a.cyl('glass',.137,.035,[x*1.384,1.41,z*1.384],axis,26);
      for(let point=0;point<8;point++) {
        const rotation=point*Math.PI/4;
        a.dome('brass',[.018,.018,.018],[x*1.387+z*.16*Math.cos(rotation),1.41+.16*Math.sin(rotation),z*1.387-x*.16*Math.cos(rotation)]);
      }
    }
  }
  a.box('dark',[.65,.29,.12],[.45,1.97,1.12],.024,[0,.32,0]);
  a.box('cyan',[.36,.052,.028],[.47,2.02,1.186],.008,[0,.32,0]);
  a.box('red',[.38,.056,.028],[.47,1.905,1.186],.008,[0,.32,0]);
  for(const x of [-.28,-.17]) a.tube('brass',.027,[x,.15,1.415],[x,1.09,1.415]);
  for(let rung=0;rung<7;rung++) a.tube('brass',.016,[-.28,.22+rung*.125,1.43],[-.17,.22+rung*.125,1.43]);
}

function adelaideHull(a, bow) {
  const aftStop = bow ? 1.71 : 1.62;
  const ribs = bow ? [-1.73,-1.24,-.77,-.3,.18,.63,1.05,1.48] : [-1.69,-1.29,-.89,-.42,.07,.52,.92,1.54];
  a.box('dark',[2.67,.20,3.77],[0,.10,-.09],.067);
  a.box('wood',[2.23,.065,3.54],[0,.218,-.08],.012);
  for(const side of [-1,1]) {
    const x = side*1.195;
    const strip = [0,.34,.68,1.04,1.43];
    for (let index=0;index<strip.length-1;index++) {
      const y = strip[index];
      const top = strip[index+1];
      const rim = bow ? 1.26 : 1.31;
      const offset = (level,z) => [side*(1.015+level*.14+(z > 1.1 ? -.14 : .06)),level,z];
      let lower = [offset(y,-1.91),offset(y,aftStop),offset(top,aftStop - .09 - .055 * index),offset(top,-1.91)];
      if (side < 0) lower = lower.reverse();
      a.sheet(index === 2 ? 'red' : 'blue',lower);
      a.sheet(index === 2 ? 'red' : 'blue',lower.slice().reverse().map(([px,py,pz])=>[px*.985,py,pz]));
      a.tube(index === 2 ? 'brass' : 'steel', .022,[side*rim,top,-1.85],[side*(rim-.063),top,aftStop-.09 - .05*index]);
    }
    for(let i=0;i<ribs.length;i++) {
      const z = ribs[i], height= i > ribs.length-3 ? 1.19-i*.035 : 1.36;
      a.tube('steel',.037,[x*.82,.25,z],[x*1.032,height,z]);
      if(i % 2 === 0) a.tube('dark',.019,[x*.39,.252,z],[x*.97,.598,z]);
    }
  }
  const equipment = bow ? 'enamel' : 'red';
  a.box(equipment,[1.81,.39,1.18],[0,.473,-.83],.063);
  a.box('steel',[1.87,.054,1.23],[0,.708,-.83]);
  for(let index=0;index<4;index++) {
    const x = -.57 + index*.376;
    a.box('dark',[.272,.243,.035],[x,.477,-.222],.009);
    a.box('brass',[.028,.072,.037],[x+.09,.493,-.193]);
  }
  if(bow) {
    for(const x of [-.46,.46]) a.tube('brass',.101,[x,.31,.07],[x,.31,.91]);
    a.box('steel',[.85,.115,.45],[.052,.406,.43]);
  } else {
    a.tube('dark',.125,[0,.4,.07],[0,.4,.96]);
    a.ring('red',.19,.025,[0,.401,.84],zAxis);
    a.tube('steel',.06,[0,.37,.07],[0,.37,1.32]);
    a.tube('steel',.027,[-.62,.502,.02],[.58,.502,.02]);
  }
}

function fieldCase(a) {
  a.box('enamel',[.83,.42,.60],[0,.21,0],.044);
  a.box('steel',[.88,.065,.64],[0,.438,0],.024);
  for(const x of [-.305,.305]) {
    a.box('red',[.081,.436,.61],[x,.223,0],.017);
    a.box('brass',[.082,.077,.039],[x,.407,.327],.007);
  }
  a.box('amber',[.265,.088,.021],[0,.275,.308],.008);
  for(const x of [-.123,.123]) a.tube('dark',.025,[x,.463,.003],[x,.554,.003]);
  a.tube('steel',.021,[-.123,.551,.003],[.123,.551,.003]);
}

const fieldGear = {
  field_antarctic_pressure_habitat: [4,4,polarHabitat],
  field_adelaide_hull_bow: [2.8,4.1,a => adelaideHull(a,true)],
  field_adelaide_hull_stern: [2.8,4.1,a => adelaideHull(a,false)],
  field_adelaide_manifest_case: [1,1,fieldCase],
};

async function exportField() {
  const directory = fileURLToPath(new URL('../../../Assets/Equipment/Three/', import.meta.url));
  const exporter = new GLTFExporter();
  for (const [id, [width, depth, builder]] of Object.entries(fieldGear)) {
    const assembly = new Assembly(id);
    builder(assembly);
    const body = assembly.finish();
    const bounds = new T.Box3().setFromObject(body);
    const size = bounds.getSize(new T.Vector3());
    const center = bounds.getCenter(new T.Vector3());
    const scale = Math.min(1, width * .99 / size.x, depth * .99 / size.z);
    body.scale.multiplyScalar(scale);
    body.position.set(-center.x * scale, -bounds.min.y * scale, -center.z * scale);
    const scene = new T.Scene();
    scene.add(body);
    const bytes = await exporter.parseAsync(scene, { binary:true });
    await writeFile(join(directory,id + '.glb'),new Uint8Array(bytes));
  }
  console.log('Exported ' + Object.keys(fieldGear).length + ' expedition field landmark models.');
}
await exportField();
