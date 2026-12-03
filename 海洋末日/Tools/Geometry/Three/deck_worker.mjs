import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import {
  CatmullRomCurve3, Group, LatheGeometry, Mesh, MeshStandardMaterial, Scene,
  SphereGeometry, TubeGeometry, Vector2, Vector3,
} from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) {
    blob.arrayBuffer().then((buffer) => {
      this.result = buffer;
      this.onloadend?.();
    });
  }
};

const body = new Group();
body.name = 'Assembly';
const scene = new Scene();
scene.add(body);
const groups = new Map();
const paints = {
  canvas: [0xae6142, .88], stitching: [0x673c30, .91], insulation: [0x866754, .9],
  trousers: [0x4e6268, .94], boot: [0x334243, .78], tread: [0x252f30, .95],
  cuff: [0xb9bd9c, .58], face: [0xb67c62, .83], belt: [0x403a36, .8],
  helmet: [0xd2a55a, .6], trim: [0x45534d, .79], steel: [0x9aada8, .48],
  hair: [0x3c322a, .9], light: [0xd7c8ad, .54],
};

function pivot(name, at) {
  const item = new Group();
  item.name = name;
  item.position.set(...at);
  body.add(item);
  return item;
}

function shape(parent, paint, geo, at = [0, 0, 0], roll = 0) {
  geo.rotateZ(roll);
  geo.translate(...at);
  const buffer = geo.index ? geo.toNonIndexed() : geo;
  buffer.deleteAttribute('uv');
  if (!groups.has(parent)) groups.set(parent, new Map());
  const byPaint = groups.get(parent);
  if (!byPaint.has(paint)) byPaint.set(paint, []);
  byPaint.get(paint).push(buffer);
}

function ellipse(parent, paint, radii, at, roll = 0) {
  shape(parent, paint, new SphereGeometry(1, 24, 17).scale(...radii), at, roll);
}

function block(parent, paint, size, at, taper = .01, roll = 0) {
  shape(parent, paint, new RoundedBoxGeometry(...size, 2, Math.min(taper, ...size.map((v) => v * .35))), at, roll);
}

function seam(parent, paint, thickness, points) {
  const curve = new CatmullRomCurve3(points.map((point) => new Vector3(...point)));
  shape(parent, paint, new TubeGeometry(curve, 12, thickness, 5));
}

const coat = new LatheGeometry([
  [0, .283], [.115, .284], [.126, .307], [.121, .355],
  [.134, .417], [.137, .457], [.112, .49], [.078, .505], [0, .506],
].map(([r, y]) => new Vector2(r, y)), 32);
coat.scale(1, 1, .75);
shape(body, 'canvas', coat);
block(body, 'belt', [.244, .022, .179], [0, .299, .002]);
block(body, 'steel', [.032, .019, .011], [.009, .302, .096], .004);
seam(body, 'stitching', .005, [[0,.309,.093],[0,.37,.096],[0,.425,.104],[0,.477,.084]]);
for (const s of [-1, 1]) {
  const x = s * .061;
  block(body, 'insulation', [.083,.062,.02], [x,.388,.091], .009, -s*.08);
  block(body, 'canvas', [.089,.023,.018], [x,.415,.103], .006, -s*.08);
  seam(body, 'cuff', .005, [[s*.025,.349,.099],[s*.076,.35,.095],[s*.116,.354,.060]]);
  seam(body, 'insulation', .006, [[s*.054,.495,.068],[s*.120,.476,.058],[s*.133,.446,.031]]);
  ellipse(body, 'canvas', [.052,.048,.075], [s*.088,.454,-.012], s*-.26);
  block(body, 'canvas', [.077,.152,.036], [s*.076,.389,-.086], .017, s*.09);
}
block(body, 'belt', [.055,.082,.036], [.123,.322,.019], .009, -.14);
block(body, 'steel', [.023,.045,.011], [.137,.322,.038], .004, -.14);
ellipse(body, 'insulation', [.077,.031,.061], [0,.504,-.004]);
ellipse(body, 'face', [.046,.036,.044], [0,.523,.002]);
ellipse(body, 'face', [.066,.074,.064], [0,.572,.009]);
ellipse(body, 'face', [.046,.035,.051], [0,.541,.025]);
ellipse(body, 'face', [.013,.015,.021], [0,.571,.069]);
for (const s of [-1,1]) {
  ellipse(body, 'face', [.015,.021,.013], [s*.065,.568,.008], -s*.15);
  seam(body, 'hair', .0026, [[s*.017,.586,.068],[s*.030,.589,.066],[s*.043,.586,.061]]);
  ellipse(body, 'light', [.011,.004,.003], [s*.028,.579,.065]);
  ellipse(body, 'hair', [.004,.004,.004], [s*.027,.579,.068]);
}
seam(body, 'insulation', .0027, [[-.018,.546,.065],[0,.543,.072],[.018,.546,.065]]);
ellipse(body, 'trim', [.077,.026,.071], [0,.609,.004]);
ellipse(body, 'helmet', [.080,.047,.076], [0,.630,.004]);
ellipse(body, 'helmet', [.078,.009,.051], [0,.613,.054]);
seam(body, 'cuff', .0028, [[-.074,.625,.018],[0,.665,.035],[.075,.625,.018]]);
block(body, 'trim', [.033,.027,.018], [0,.637,.075], .006);
block(body, 'light', [.025,.016,.009], [0,.637,.084], .004);

for (const s of [-1,1]) {
  const arm = pivot('Arm' + s, [s*.130,.459,0]);
  ellipse(arm, 'canvas', [.040,.075,.051], [s*.017,-.048,-.002], s*.25);
  ellipse(arm, 'canvas', [.037,.061,.041], [s*.043,-.132,.010], s*.15);
  seam(arm, 'stitching', .0036, [[s*.023,-.018,-.043],[s*.039,-.074,-.038],[s*.063,-.138,-.019]]);
  block(arm, 'cuff', [.058,.024,.052], [s*.049,-.168,.014], .009, s*.14);
  ellipse(arm, 'boot', [.027,.040,.024], [s*.055,-.190,.023], s*.12);
  ellipse(arm, 'boot', [.013,.019,.014], [s*.037,-.187,.043], -s*.35);

  const leg = pivot('Leg' + s, [s*.067,.287,0]);
  ellipse(leg, 'trousers', [.058,.085,.057], [0,-.067,.002]);
  ellipse(leg, 'trousers', [.044,.082,.049], [s*.009,-.169,.004], s*.05);
  block(leg, 'insulation', [.064,.074,.020], [s*.006,-.123,.052], .011);
  block(leg, 'boot', [.080,.075,.092], [s*.008,-.220,.012], .016);
  block(leg, 'boot', [.088,.047,.139], [s*.009,-.258,.035], .015);
  block(leg, 'tread', [.093,.018,.143], [s*.009,-.277,.037], .004);
  for (const z of [-.02,.004,.029,.054,.079]) {
    block(leg, 'tread', [.094,.01,.013], [s*.009,-.284,z], .003);
  }
  seam(leg, 'stitching', .0035, [[s*.045,-.016,.034],[s*.052,-.083,.023],[s*.048,-.113,.024]]);
}

for (const [parent, byPaint] of groups) {
  for (const [paint, pieces] of byPaint) {
    const [color, roughness] = paints[paint];
    const mesh = new Mesh(mergeVertices(mergeGeometries(pieces)), new MeshStandardMaterial({ color, roughness }));
    mesh.name = paint;
    parent.add(mesh);
  }
}
const output = new URL('../../../Assets/Equipment/Three/starter/', import.meta.url);
await mkdir(output, { recursive: true });
const result = await new GLTFExporter().parseAsync(scene, { binary: true });
await writeFile(fileURLToPath(new URL('deck_worker.glb', output)), new Uint8Array(result));

