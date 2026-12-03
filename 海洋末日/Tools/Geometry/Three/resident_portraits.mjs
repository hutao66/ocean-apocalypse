import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((buffer) => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const contacts = [
  { id: 'xia_he', skin: 0xbf8364, hair: 0x302525, jacket: 0x387477, collar: 0x929063, shape: [.127, .168, .127], shoulders: .37, jaw: .17, brow: .009, eyes: 1.12, nose: .88, smile: .005, dress: harborClerk },
  { id: 'qin_yan', skin: 0xb37350, hair: 0x292728, jacket: 0x76745c, collar: 0x3b4842, shape: [.142, .166, .136], shoulders: .43, jaw: .04, brow: .006, eyes: .88, nose: 1.06, smile: -.002, dress: sampleInspector },
  { id: 'yan_tao', skin: 0xae785b, hair: 0x55413b, jacket: 0xa95131, collar: 0x383a37, shape: [.142, .178, .130], shoulders: .47, jaw: .03, brow: .003, eyes: .92, nose: 1.17, smile: -.004, dress: electrician },
  { id: 'zhu_hui', skin: 0xd59c78, hair: 0x2e282b, jacket: 0xcec7a9, collar: 0x5f877b, shape: [.124, .166, .123], shoulders: .37, jaw: .19, brow: .008, eyes: 1.14, nose: .91, smile: .004, dress: medic },
  { id: 'mi_li', skin: 0xbc875c, hair: 0x503324, jacket: 0x5f7b4f, collar: 0xad8a59, shape: [.139, .157, .127], shoulders: .41, jaw: .13, brow: .011, eyes: 1.16, nose: .97, smile: .008, dress: aquacultureKeeper },
  { id: 'lin_che', skin: 0xcf9671, hair: 0x343b3e, jacket: 0x3b5c77, collar: 0xa87d50, shape: [.124, .180, .123], shoulders: .42, jaw: .09, brow: .006, eyes: 1.05, nose: 1.10, smile: .001, dress: surveyor },
];
const cream = 0xd8ceab;
const coal = 0x252f34;
const steel = 0x8aa09d;
const brass = 0xb99559;
const paper = 0xe8d5a2;
const red = 0x943f36;
const white = 0xe3dace;
const axisUp = new THREE.Vector3(0, 1, 0);
const headCenter = 1.115;

function tint(color, offset) {
  const result = new THREE.Color(color);
  return (offset < 0 ? result.multiplyScalar(1 + offset) : result.lerp(new THREE.Color(0xffffff), offset)).getHex();
}

function bump(value, center, width) {
  return Math.exp(-((value - center) ** 2) / (width ** 2));
}

class MeshAssembly {
  groups = new Map();

  shape(geometry, color, position, rotation = null) {
    if (rotation) geometry.rotateZ(rotation);
    geometry.translate(...position);
    const mesh = geometry.index ? geometry.toNonIndexed() : geometry;
    mesh.deleteAttribute('uv');
    const batch = this.groups.get(color) ?? [];
    batch.push(mesh);
    this.groups.set(color, batch);
  }

  ellipsoid(color, scales, position, rotation = 0) {
    const geometry = new THREE.SphereGeometry(1, 24, 16);
    geometry.scale(...scales);
    this.shape(geometry, color, position, rotation);
  }

  box(color, scales, position, rotation = 0, rounding = .006) {
    this.shape(new RoundedBoxGeometry(...scales, 1, Math.min(rounding, ...scales.map((size) => size * .30))), color, position, rotation);
  }

  cable(color, radius, points) {
    const curve = new THREE.CatmullRomCurve3(points.map((point) => new THREE.Vector3(...point)));
    this.shape(new THREE.TubeGeometry(curve, 16, radius, 6), color, [0, 0, 0]);
  }

  lock(color, width, depth, points) {
    const curve = new THREE.CatmullRomCurve3(points.map((point) => new THREE.Vector3(...point)));
    const steps = 18;
    const sides = 8;
    const vertices = [];
    const indices = [];
    for (let step = 0; step <= steps; step += 1) {
      const position = step / steps;
      const center = curve.getPointAt(position);
      const tangent = curve.getTangentAt(position);
      const lateral = new THREE.Vector3(-tangent.y, tangent.x, 0).normalize();
      const taper = Math.max(.04, Math.sin(Math.PI * position ** 1.56));
      for (let side = 0; side < sides; side += 1) {
        const angle = side / sides * Math.PI * 2;
        vertices.push(center.x + lateral.x * Math.cos(angle) * width * taper,
          center.y + lateral.y * Math.cos(angle) * width * taper,
          center.z + Math.sin(angle) * depth * taper);
        if (step === steps) continue;
        const first = step * sides + side;
        const next = step * sides + (side + 1) % sides;
        indices.push(first, next, first + sides, next, next + sides, first + sides);
      }
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
    geometry.setIndex(indices);
    geometry.computeVertexNormals();
    this.shape(geometry, color, [0, 0, 0]);
  }

  pipe(color, radius, from, to) {
    const start = new THREE.Vector3(...from);
    const end = new THREE.Vector3(...to);
    const vector = end.clone().sub(start);
    const geometry = new THREE.CylinderGeometry(radius, radius, vector.length(), 12);
    geometry.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(axisUp, vector.normalize()));
    this.shape(geometry, color, start.lerp(end, .5).toArray());
  }

  polygon(color, points) {
    const coordinates = [];
    for (let index = 1; index < points.length - 1; index += 1) {
      coordinates.push(...points[0], ...points[index], ...points[index + 1]);
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(coordinates, 3));
    geometry.computeVertexNormals();
    this.shape(geometry, color, [0, 0, 0]);
  }

  finish(name) {
    const root = new THREE.Group();
    root.name = name;
    for (const [color, geometries] of this.groups) {
      const material = new THREE.MeshStandardMaterial({ color, roughness: .75 });
      const mesh = new THREE.Mesh(mergeVertices(mergeGeometries(geometries)), material);
      mesh.name = 'Material_' + color.toString(16);
      root.add(mesh);
    }
    return root;
  }
}

function jawWidth(outfit, y) {
  return outfit.shape[0] * (1 - Math.max(0, -y - .12) * outfit.jaw + .045 * bump(y, -.20, .27));
}

function sculptFace(outfit, x, y, z) {
  const front = THREE.MathUtils.smoothstep(z, .2, .88);
  const horizontal = Math.abs(x / outfit.shape[0]);
  const flatFace = (Math.sqrt(Math.max(0, 1 - y * y)) - z) * .34;
  const cheek = .009 * bump(horizontal, .64, .17) * bump(y, -.21, .25);
  const eyeSocket = .005 * bump(horizontal, .43, .22) * bump(y, .15, .14);
  const browRidge = .006 * bump(horizontal, .42, .32) * bump(y, .31, .11);
  const noseBridge = .018 * bump(horizontal, 0, .14) * bump(y, .02, .33);
  const noseTip = .026 * bump(horizontal, 0, .18) * bump(y, -.145, .095);
  const nostrilWings = .009 * bump(horizontal, .14, .07) * bump(y, -.188, .06);
  const lipBase = .011 * bump(horizontal, 0, .29) * bump(y, -.36, .14);
  const chin = .012 * bump(horizontal, 0, .37) * bump(y, -.72, .12);
  const nose = (noseBridge + noseTip + nostrilWings) * outfit.nose;
  return z * outfit.shape[2] + front * (flatFace * outfit.shape[2] + cheek - eyeSocket + browRidge + nose + lipBase + chin);
}

function faceSurface(outfit, x, y) {
  const height = (y - headCenter) / outfit.shape[1];
  const meridian = Math.sqrt(Math.max(0, 1 - height * height - (x / jawWidth(outfit, height)) ** 2));
  return sculptFace(outfit, x, height, meridian);
}

function faceLine(outfit, points, offset) {
  return points.map(([x, y]) => [x, y, faceSurface(outfit, x, y) + offset]);
}

function eyeShell(a, outfit, shade, x, y, width, height, depth) {
  const geometry = new THREE.SphereGeometry(1, 24, 12);
  const positions = geometry.getAttribute('position');
  for (let index = 0; index < positions.count; index += 1) {
    const horizontal = positions.getX(index) * width;
    const atX = x + horizontal;
    const atY = y + positions.getY(index) * height + horizontal * Math.sign(x) * .08;
    positions.setXYZ(index, atX, atY, faceSurface(outfit, atX, atY) + positions.getZ(index) * depth);
  }
  geometry.computeVertexNormals();
  a.shape(geometry, shade, [0, 0, 0]);
}

// Facial features share the sculpted surface so that eyelids and lips wrap around the head.
function face(a, outfit) {
  const [w, h] = outfit.shape;
  const geometry = new THREE.SphereGeometry(1, 72, 52);
  const points = geometry.getAttribute('position');
  for (let index = 0; index < points.count; index += 1) {
    const y = points.getY(index);
    const x = points.getX(index) * jawWidth(outfit, y);
    points.setXYZ(index, x, y * h, sculptFace(outfit, x, y, points.getZ(index)));
  }
  geometry.computeVertexNormals();
  a.shape(geometry, outfit.skin, [0, headCenter, 0]);
  const shadow = tint(outfit.skin, -.38);
  const lid = tint(outfit.skin, -.24);
  for (const side of [-1, 1]) {
    const ear = side * (w + .007);
    a.ellipsoid(outfit.skin, [.023, .037, .020], [ear, 1.099, -.002], side * -.16);
    a.ellipsoid(lid, [.013, .023, .007], [ear, 1.104, .016], side * -.18);
    a.cable(tint(outfit.skin, .025), .003, [[ear - side * .006, 1.080, .019], [ear + side * .009, 1.091, .021], [ear + side * .010, 1.115, .021], [ear - side * .004, 1.122, .016]]);
    a.ellipsoid(shadow, [.006, .010, .004], [ear - side * .005, 1.102, .023]);
    a.ellipsoid(outfit.skin, [.006, .010, .005], [ear - side * .011, 1.094, .023]);
    const eyeX = side * w * .407;
    const eyeY = headCenter + h * .132;
    const eyeWidth = w * .197;
    const eyeOpening = outfit.eyes * .0071;
    eyeShell(a, outfit, shadow, eyeX, eyeY, eyeWidth + .002, eyeOpening + .0031, .005);
    eyeShell(a, outfit, white, eyeX, eyeY, eyeWidth, eyeOpening, .0074);
    const irisX = eyeX - side * .0012;
    const irisZ = faceSurface(outfit, irisX, eyeY) + .008;
    a.ellipsoid(0x544438, [.0082, .0085, .0034], [irisX, eyeY, irisZ]);
    a.ellipsoid(0x231f1d, [.0044, .0052, .002], [irisX, eyeY, irisZ + .0027]);
    a.ellipsoid(0xf7e9ce, [.0021, .0021, .0011], [irisX - .0021, eyeY + .0026, irisZ + .0043]);
    a.lock(outfit.hair, .0025, .0019, faceLine(outfit, [[eyeX - eyeWidth, eyeY-.001], [eyeX-.007, eyeY+eyeOpening], [eyeX+.008, eyeY+eyeOpening], [eyeX+eyeWidth, eyeY+.001]], .006));
    a.lock(lid, .0021, .0014, faceLine(outfit, [[eyeX-eyeWidth, eyeY-.001], [eyeX-.009, eyeY-eyeOpening], [eyeX+.010, eyeY-eyeOpening], [eyeX+eyeWidth, eyeY+.001]], .004));
    const browY = eyeY + .024;
    a.lock(tint(outfit.hair, .009), .0044, .0021, faceLine(outfit, [[eyeX-side*.024, browY], [eyeX-side*.010, browY+.006], [eyeX+side*.010, browY+outfit.brow], [eyeX+side*.028, browY+.001]], .003));
    const noseY = headCenter - h * .172;
    const noseX = side * .014;
    a.ellipsoid(shadow, [.0056, .0028, .0030], [noseX, noseY, faceSurface(outfit, noseX, noseY) + .0015], side * -.21);
  }
  const lipY = headCenter - h * .373;
  const lipWidth = w * .203;
  const cornerY = lipY + outfit.smile;
  const upperLip = new THREE.Color(outfit.skin).lerp(new THREE.Color(0x69342d), .44).getHex();
  const lowerLip = new THREE.Color(outfit.skin).lerp(new THREE.Color(0xc48778), .65).getHex();
  a.lock(upperLip, .0037, .0027, faceLine(outfit, [[-lipWidth, cornerY], [-lipWidth*.38, lipY+.0038], [0, lipY+.0025], [lipWidth*.35, lipY+.0045], [lipWidth, cornerY+.0008]], .0010));
  a.lock(lowerLip, .0046, .0034, faceLine(outfit, [[-lipWidth, cornerY], [-lipWidth*.48, lipY-.003], [0, lipY-.004], [lipWidth*.43, lipY-.0034], [lipWidth, cornerY+.0008]], .0014));
  a.lock(tint(upperLip, -.31), .0013, .0010, faceLine(outfit, [[-lipWidth, cornerY], [-lipWidth*.49, lipY], [0, lipY-.0007], [lipWidth*.49, lipY], [lipWidth, cornerY+.0008]], .0042));
}

function body(a, outfit) {
  const width = outfit.shoulders;
  const jacket = new THREE.LatheGeometry([
    new THREE.Vector2(0, .42), new THREE.Vector2(.42, .42),
    new THREE.Vector2(.46, .55), new THREE.Vector2(.50, .72),
    new THREE.Vector2(.49, .81), new THREE.Vector2(.397, .87),
    new THREE.Vector2(.26, .911), new THREE.Vector2(.13, .92),
    new THREE.Vector2(0, .922),
  ], 48);
  jacket.scale(width, 1, .309);
  a.shape(jacket, outfit.jacket, [0, 0, -.020]);
  const seam = tint(outfit.jacket, -.32);
  const fold = tint(outfit.jacket, -.16);
  const raised = tint(outfit.jacket, .021);
  for (const side of [-1, 1]) {
    const x = side * width;
    a.ellipsoid(outfit.jacket, [.085,.231,.103], [x * .43,.659,-.020], side * .20);
    a.ellipsoid(raised, [.083,.111,.074], [x * .387,.775,.001], side * .36);
    a.cable(seam, .0029, [[x*.37,.853,.052],[x*.44,.801,.072],[x*.50,.747,.075]]);
    a.cable(raised, .0021, [[x*.36,.857,.052],[x*.43,.805,.075],[x*.49,.749,.078]]);
    a.lock(fold,.004,.003,[[x*.46,.682,.068],[x*.51,.662,.079],[x*.57,.665,.055]]);
    a.lock(raised,.005,.0035,[[x*.43,.609,.066],[x*.50,.593,.079],[x*.56,.597,.056]]);
    a.lock(fold,.004,.0023,[[x*.16,.675,.126],[x*.24,.655,.120],[x*.30,.659,.112]]);
    a.box(seam,[.082,.048,.009],[side*.104,.735,.116],side*-.09,.004);
    a.box(raised,[.084,.013,.015],[side*.103,.749,.123],side*-.08,.003);
    a.box(brass,[.007,.007,.005],[side*.094,.733,.123],0,.002);
  }
  a.ellipsoid(outfit.skin,[.062,.095,.059],[0,.940,-.009]);
  a.ellipsoid(seam,[.072,.042,.028],[0,.894,.064]);
  a.cable(outfit.collar,.007,[[-.071,.909,.069],[-.039,.876,.101],[0,.861,.120],[.039,.876,.101],[.071,.909,.069]]);
  a.polygon(outfit.collar,[[.038,.867,.116],[.096,.864,.094],[.107,.883,.077],[.068,.921,.049],[.042,.922,.070]]);
  a.polygon(outfit.collar,[[-.038,.867,.116],[-.042,.922,.070],[-.068,.921,.049],[-.107,.883,.077],[-.096,.864,.094]]);
  a.cable(tint(outfit.collar,.020),.002,[[.038,.867,.118],[.096,.864,.096],[.107,.883,.079],[.068,.921,.051]]);
  a.cable(tint(outfit.collar,.020),.002,[[-.038,.867,.118],[-.096,.864,.096],[-.107,.883,.079],[-.068,.921,.051]]);
  a.cable(seam,.007,[[0,.851,.124],[0,.752,.139],[0,.661,.129],[0,.535,.113]]);
  for (let index = 0; index < 21; index += 1) {
    const progress = index / 20;
    const z = .116 + Math.sin(progress * Math.PI) * .023;
    a.box(brass,[.009,.0036,.004],[0,.551 + progress*.257,z],0,.0007);
  }
  a.box(brass,[.013,.024,.010],[0,.811,.135],.12,.002);
}

function crown(a, outfit) {
  const [w, h, d] = outfit.shape;
  const scalp = new THREE.SphereGeometry(1, 48, 22, 0, Math.PI*2, 0, Math.PI*.50);
  scalp.scale(w * 1.045, h * 1.02, d * 1.07);
  a.shape(scalp,outfit.hair,[0,1.14,-.012]);
  a.ellipsoid(outfit.hair,[w*.97,h*.84,d*.70],[0,1.114,-d*.49]);
}

function sideSweep(a, outfit, direction, strands, fullness) {
  const [w, h, d] = outfit.shape;
  const temple = headCenter + h * .31;
  const ridge = headCenter + h * .99;
  for (let strand = 0; strand < strands; strand += 1) {
    const position = strand / (strands - 1);
    const endX = direction * w * (.31 + position*.69);
    const curve = [
      [-direction*w*(.09 + position*.40), ridge + .008 - position*.041,-.042],
      [-direction*w*(.04 + position*.34), ridge + .012 - position*.063,.040],
      [direction*w*(.27 + position*.28), ridge - position*.107,d*(.76 + position*.28)],
      [endX,temple + (1-position)*h*.63 + Math.sin(strand*1.9)*.007,d*(.68 + (1-position)*.20)],
    ];
    const shade = tint(outfit.hair, .003 + (strand % 4)*.004);
    a.lock(shade, fullness * (1.05 - position*.33), .016, curve);
  }
}

function glasses(a, color) {
  for (const x of [-.054,.054]) {
    a.cable(color,.0045,[[x-.032,1.154,.128],[x,1.157,.143],[x+.032,1.154,.128],[x+.028,1.125,.125],[x,1.118,.145],[x-.029,1.125,.129],[x-.032,1.154,.128]]);
  }
  a.cable(color,.004,[[ -.021,1.144,.134],[0,1.147,.148],[.021,1.144,.134]]);
}

function foldedManifest(a, at) {
  const [x,y,z] = at;
  a.polygon(paper,[[x-.059,y-.02,z],[x+.066,y-.02,z],[x+.024,y+.016,z+.022],[x-.030,y+.014,z+.022]]);
  a.polygon(cream,[[x-.031,y+.014,z+.022],[x+.024,y+.016,z+.022],[x+.002,y+.053,z+.020]]);
  a.cable(0x947a57,.0023,[[x-.025,y-.009,z+.015],[x,y-.009,z+.018],[x+.025,y-.009,z+.014]]);
}

function harborClerk(a, outfit) {
  crown(a,outfit);
  sideSweep(a,outfit,-1,9,.024);
  a.lock(outfit.hair,.038,.029,[[.070,1.198,-.090],[.112,1.135,-.067],[.102,1.063,-.064],[.071,.996,-.084]]);
  a.ellipsoid(outfit.hair,[.051,.048,.059],[-.098,1.042,-.080],.28);
  for (const turn of [-1, 0, 1]) {
    a.cable(tint(outfit.hair,.01),.003,[[-.130+turn*.008,1.061,-.043],[-.137+turn*.008,1.020,-.042],[-.096+turn*.008,1.007,-.031]]);
  }
  foldedManifest(a,[.108,.755,.140]);
  a.box(coal,[.044,.070,.028],[-.108,.774,.144],-.13,.006);
  a.box(brass,[.025,.020,.007],[-.107,.788,.161],-.13,.002);
  for (const y of [.754, .762, .770]) a.box(steel,[.022,.003,.003],[-.110,y,.162],-.13,.001);
  a.cable(coal,.005,[[-.114,.811,.145],[-.139,.837,.121],[-.128,.892,.103],[-.101,.932,.067]]);
}

function sampleInspector(a, outfit) {
  crown(a,outfit);
  a.ellipsoid(0x887f56,[.152,.074,.145],[0,1.233,-.012]);
  a.ellipsoid(0xafa676,[.152,.013,.102],[0,1.211,.098]);
  a.cable(0x847d51,.004,[[-.145,1.211,.096],[-.115,1.221,.159],[0,1.223,.206],[.115,1.221,.159],[.145,1.211,.096]]);
  a.cable(0xbbb181,.0032,[[-.126,1.251,.058],[-.089,1.281,.079],[0,1.301,.035],[.089,1.282,.079],[.126,1.251,.058]]);
  a.box(coal,[.070,.022,.009],[0,1.253,.129],0,.003);
  a.box(brass,[.038,.003,.003],[0,1.252,.135],0,.001);
  for (const x of [-.103,.103]) {
    a.ellipsoid(steel,[.005,.005,.005],[x,1.255,.093]);
    a.lock(outfit.hair,.018,.016,[[x,1.213,.056],[x*1.18,1.174,.028],[x*1.22,1.132,.035],[x*1.17,1.121,.036]]);
  }
  const vial = .115;
  a.pipe(0x6e814d,.019,[vial,.722,.155],[vial,.787,.155]);
  a.pipe(brass,.022,[vial,.787,.155],[vial,.803,.155]);
  a.pipe(brass,.021,[vial,.716,.155],[vial,.723,.155]);
  a.cable(0xadbd9c,.0024,[[vial-.010,.730,.171],[vial-.010,.754,.175],[vial-.010,.780,.171]]);
  a.box(cream,[.019,.025,.003],[vial+.004,.760,.174],.04,.002);
  a.cable(cream,.006,[[-.123,.703,.138],[-.175,.749,.134],[-.169,.779,.134],[-.13,.805,.122]]);
}

function electrician(a, outfit) {
  crown(a,outfit);
  sideSweep(a,outfit,1,10,.020);
  for (let tuft = 0; tuft < 6; tuft += 1) {
    const x = -.090 + tuft * .031;
    const y = 1.295 + Math.sin(tuft * 1.8) * .009;
    a.lock(tint(outfit.hair, .015),.020,.015,[[x-.025,y-.019,-.066],[x,y+.013,-.035],[x+.021,y+.017,.011],[x+.044,y-.027,.046]]);
  }
  a.ellipsoid(steel,[.006,.006,.004],[.151,1.074,.015]);
  for (const x of [-.173,.173]) {
    a.cable(cream,.010,[[x,.600,.095],[x,.73,.107],[x*1.05,.81,.080]]);
    a.cable(tint(outfit.jacket,-.39),.0034,[[x-.010,.601,.090],[x-.010,.73,.110],[x*1.05-.010,.81,.086]]);
  }
  a.box(coal,[.064,.089,.045],[-.111,.734,.133],.06);
  a.box(0x76a79c,[.039,.026,.007],[-.112,.752,.158],.06);
  a.ellipsoid(brass,[.011,.011,.006],[-.109,.725,.160]);
  a.cable(red,.0035,[[-.090,.702,.148],[-.060,.670,.156],[-.087,.637,.143],[-.118,.686,.144]]);
  a.cable(coal,.0035,[[-.117,.695,.147],[-.128,.647,.159],[-.155,.675,.151]]);
}

function medic(a, outfit) {
  crown(a,outfit);
  sideSweep(a,outfit,1,9,.022);
  a.ellipsoid(outfit.hair,[.049,.043,.057],[-.102,1.051,-.087],.18);
  a.cable(0x839b90,.006,[[-.124,1.141,.020],[-.133,1.217,.060],[0,1.282,.082],[.135,1.208,.058],[.123,1.133,.014]]);
  a.cable(coal,.008,[[-.073,.911,.099],[-.101,.822,.147],[-.074,.723,.148],[.011,.696,.147],[.062,.741,.147]]);
  a.ellipsoid(steel,[.023,.027,.010],[.062,.741,.151]);
  a.box(red,[.066,.018,.011],[.114,.792,.13],0,.003);
  a.box(red,[.019,.061,.011],[.114,.792,.13],0,.003);
  a.box(cream,[.052,.088,.027],[-.139,.751,.137],.16,.007);
  for (const y of [.739, .752, .765]) a.cable(0xb7aa91,.0023,[[-.158,y,.146],[-.136,y+.004,.153],[-.122,y+.007,.149]]);
}

function aquacultureKeeper(a, outfit) {
  crown(a,outfit);
  sideSweep(a,outfit,-1,8,.021);
  for (const x of [-.10,.10]) {
    a.lock(outfit.hair,.032,.024,[[x*.90,1.172,.020],[x*1.24,1.103,.016],[x*1.27,1.045,.009],[x*1.17,1.000,.013]]);
    for (const side of [-1, 1]) {
      const braid = [];
      for (let turn=0; turn<=9; turn+=1) {
        braid.push([x*1.15 + side*.013*Math.sin(turn*1.68),1.015-turn*.013,.011+side*.015*Math.cos(turn*1.68)]);
      }
      a.lock(tint(outfit.hair,.008+Math.abs(x+side)*.009),.021,.015,braid);
    }
    a.ellipsoid(brass,[.016,.007,.015],[x*1.15,.902,.011]);
  }
  a.cable(brass,.010,[[-.122,1.20,.041],[-.080,1.242,.114],[.008,1.247,.127],[.096,1.218,.094]]);
  a.box(0x343f32,[.232,.238,.036],[0,.691,.119],0,.019);
  for (const x of [-.085,.085]) {
    a.cable(0x343f32,.012,[[x,.783,.142],[x*.92,.879,.101],[x*.89,.914,.047]]);
    a.cable(0x809274,.0023,[[x-.006,.783,.147],[x*.92-.006,.879,.111],[x*.89-.006,.914,.052]]);
    a.ellipsoid(brass,[.008,.008,.005],[x,.786,.144]);
  }
  a.box(paper,[.090,.095,.022],[.064,.703,.159],.13,.006);
  for (const y of [.678,.699,.719]) a.box(0x8b7651,[.055,.003,.004],[.061,y,.172],.13,.001);
}

function surveyor(a, outfit) {
  crown(a,outfit);
  sideSweep(a,outfit,-1,10,.027);
  a.lock(tint(outfit.hair,.008),.022,.021,[[.014,1.304,.001],[.059,1.282,.062],[.105,1.226,.096],[.114,1.162,.091]]);
  glasses(a,steel);
  for (const side of [-1,1]) {
    a.cable(steel,.0034,[[side*.078,1.150,.135],[side*.104,1.152,.080],[side*.128,1.133,.018]]);
  }
  a.cable(0xb3a284,.014,[[.126,.89,.046],[.066,.811,.134],[0,.745,.149],[-.086,.657,.113]]);
  a.cable(cream,.0022,[[.129,.893,.052],[.070,.817,.145],[.003,.751,.163],[-.079,.666,.130]]);
  a.box(paper,[.124,.133,.029],[.097,.715,.14],-.13,.006);
  a.box(cream,[.108,.118,.008],[.097,.715,.158],-.13,.004);
  a.box(brass,[.044,.012,.009],[.103,.773,.163],-.13,.003);
  a.cable(0x52778b,.003,[[.070,.676,.163],[.063,.716,.163],[.119,.721,.163],[.123,.745,.163]]);
  a.cable(0x52778b,.003,[[.112,.738,.163],[.123,.745,.163],[.134,.738,.163]]);
}

const output = new URL('../../..' + '/Assets/Residents/', import.meta.url);
const exporter = new GLTFExporter();
await mkdir(output, { recursive: true });
for (const contact of contacts) {
  const assembly = new MeshAssembly();
  body(assembly, contact);
  face(assembly, contact);
  contact.dress(assembly, contact);
  const subject = assembly.finish(contact.id);
  const scene = new THREE.Scene();
  scene.add(subject);
  const data = await exporter.parseAsync(scene, { binary: true });
  await writeFile(fileURLToPath(new URL(contact.id + '.glb', output)), new Uint8Array(data));
}
console.log('Exported six role-specific radio portraits.');
