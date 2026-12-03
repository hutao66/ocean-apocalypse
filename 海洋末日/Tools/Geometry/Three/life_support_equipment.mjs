import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { Box3, Scene, Vector3 } from "three";
import { GLTFExporter } from "three/addons/exporters/GLTFExporter.js";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";
import { aquatic, buildAquatic } from "./life_support_aquatic.mjs";
import { fields, buildField } from "./life_support_fields.mjs";
import { Shop, group, skid } from "./life_support_geometry.mjs";
import { workbenches, workbenchFittings } from "./life_support_workbenches.mjs";

globalThis.FileReader ??= class {
  readAsArrayBuffer(blob) { blob.arrayBuffer().then((buffer) => { this.result = buffer; this.onloadend?.(); }); }
};

const project = resolve(dirname(fileURLToPath(import.meta.url)), "../../..");
const assetDir = join(project, "Assets", "Equipment");
const outputDir = join(assetDir, "Three");
const catalog = await readFile(join(project, "Data", "Construction", "equipment_catalog.gd"), "utf8");
const manifest = {};
await mkdir(outputDir, { recursive: true });

function fromCatalog(category) {
  const block = catalog.match(new RegExp(`"${category}": """([\\s\\S]*?)""",`))?.[1];
  if (!block) throw new Error(`Equipment catalogue missing ${category}`);
  return block.trim().split(/\r?\n/).map((line) => {
    const [id, name, footprint] = line.split("|");
    const [width, depth] = footprint.split("x").map(Number);
    return { id, name, width, depth, w: width * 0.965, d: depth * 0.965, category };
  });
}

async function useEelGenerator(scene, motions, entry) {
  const saved = await readFile(join(assetDir, "eel_generator.glb"));
  const bytes = saved.buffer.slice(saved.byteOffset, saved.byteOffset + saved.byteLength);
  const existing = await new GLTFLoader().parseAsync(bytes, "");
  scene.add(...existing.scene.children.slice());
  const motor = scene.getObjectByName("GeneratorRotor");
  if (!motor) throw new Error("Eel generator asset requires GeneratorRotor");
  motions.push({ node: "GeneratorRotor", kind: "spin", axis: [0, 0, 1], amount: 0.8 });
  if (scene.getObjectByName("WaterSurfaceCenter")) {
    const anchor = scene.getObjectByName("EelSwimCenter");
    if (anchor) {
      scene.updateMatrixWorld(true);
      const position = anchor.getWorldPosition(new Vector3());
      group(scene, "LiveStockCenter", position.toArray());
      entry.stock = "LiveStockCenter";
    }
  }
}

for (const spec of ["agriculture", "aquaculture", "companions"].flatMap(fromCatalog)) {
  const scene = new Scene();
  scene.name = spec.id;
  const motions = [];
  const entry = { asset: `res://Assets/Equipment/Three/${spec.id}.glb`, motion: motions };
  if (spec.id === "eel_generator") {
    await useEelGenerator(scene, motions, entry);
  } else {
    const root = group(scene, "Machine");
    const fixed = new Shop();
    if (fields.has(spec.id)) {
      buildField(spec, root, fixed);
    } else {
      skid(fixed, spec.w, spec.d);
      const workbench = workbenches.get(spec.id);
      if (workbench) {
        workbench(spec, root, fixed, motions);
        workbenchFittings(spec, fixed);
      }
      else if (aquatic.has(spec.id)) buildAquatic(spec, root, fixed, motions);
      else throw new Error(`No Three.js recipe for ${spec.id}`);
    }
    fixed.finish(root);
  }
  if (scene.getObjectByName("StatusLamp")?.isMesh) entry.lamp = "StatusLamp";
  if (scene.getObjectByName("LiveStockCenter")) entry.stock = "LiveStockCenter";
  if (fields.has(spec.id)) entry.field = true;
  for (const motion of motions) {
    if (!scene.getObjectByName(motion.node)) throw new Error(`Unknown motion node ${spec.id}/${motion.node}`);
  }
  const bounds = new Box3().setFromObject(scene);
  if (![...bounds.min.toArray(), ...bounds.max.toArray()].every(Number.isFinite) || bounds.min.y < -0.04 ||
      Math.max(Math.abs(bounds.min.x), Math.abs(bounds.max.x)) > spec.width / 2 + 0.09 ||
      Math.max(Math.abs(bounds.min.z), Math.abs(bounds.max.z)) > spec.depth / 2 + 0.09) {
    throw new Error(`${spec.id} exceeds ${spec.width}x${spec.depth}m base: ${bounds.min.toArray()}, ${bounds.max.toArray()}`);
  }
  const result = await new GLTFExporter().parseAsync(scene, { binary: true });
  await writeFile(join(outputDir, `${spec.id}.glb`), Buffer.from(result));
  manifest[spec.id] = entry;
}

await writeFile(join(outputDir, "life_support_manifest.json"), JSON.stringify(manifest, null, 2) + "\n");
console.log(`Built ${Object.keys(manifest).length} native-meter agriculture, aquaculture and companion assemblies.`);
