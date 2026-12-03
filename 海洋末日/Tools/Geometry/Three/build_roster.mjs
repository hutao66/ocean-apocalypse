import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { dinosaurs } from "./roster_dinosaurs.mjs";
import { Model } from "./roster_geometry.mjs";

const here = dirname(fileURLToPath(import.meta.url));
const project = resolve(here, "../../..");
const destination = join(project, "Assets", "Companions");
const arguments_ = process.argv.slice(2);
const inspection = arguments_.includes("--inspection");
const staging = resolve(here, inspection ? "../intermediate/inspection" : "../intermediate/roster");
const manifestPath = join(destination, "manifest.json");
const manifest = JSON.parse(await readFile(manifestPath, "utf8"));
let authors = { ...dinosaurs };
try {
  const { marine } = await import("./roster_marine.mjs");
  Object.assign(authors, marine);
} catch (error) {
  if (error.code !== "ERR_MODULE_NOT_FOUND" || !arguments_.includes("--land")) throw error;
}

const paint = {
  microraptor: ["#43565e", "#385d81", "#a1a687"],
  velociraptor: ["#7b6150", "#9e8c67", "#b3a487"],
  oviraptor: ["#7e7862", "#bd7954", "#c3ac8b"],
  therizinosaurus: ["#5c725d", "#a17d5d", "#b3aa8d"],
  tyrannosaurus: ["#5d6652", "#907957", "#aa926e"],
  spinosaurus: ["#69817b", "#a46c52", "#bac7aa"],
  stegosaurus: ["#6e7956", "#b57d59", "#b6a47a"],
  ankylosaurus: ["#66746d", "#879382", "#a9a790"],
  parasaurolophus: ["#7f8461", "#ae7f4f", "#b9a47c"],
  brachiosaurus: ["#72837a", "#a29569", "#c5b79a"],
  sea_lion: ["#655348", "#987655", "#b6a28b"],
  sea_otter: ["#604c42", "#9a7654", "#bda28a"],
  duck: ["#7a704e", "#477353", "#dfd3b8"],
  pelican: ["#acaaa0", "#526267", "#d5d0b9"],
  puffer: ["#929760", "#aa9967", "#c9ba92"],
  small_shark: ["#5f7e86", "#45636e", "#bfc6bb"],
  electric_eel: ["#565d49", "#a68552", "#aba586"],
  mantis_shrimp: ["#597969", "#bd7855", "#b2ab8a"],
  sea_urchin: ["#5d536a", "#92717a", "#baa78d"],
  conch: ["#a3816f", "#be9d80", "#d1ae95"],
  mosasaurus: ["#425f63", "#527a79", "#a8b2a6"],
  plesiosaurus: ["#536f68", "#728c83", "#b5b4a1"],
  quetzalcoatlus: ["#856e61", "#ac8a77", "#c9b49a"],
};

const species = arguments_.find((argument) => argument.startsWith("--species="))?.split("=")[1];
const selected = manifest.species.filter((entry) => (!species || entry.id === species) && (arguments_.includes("--land")
  ? Object.hasOwn(dinosaurs, entry.id) : Object.hasOwn(authors, entry.id)));
if (selected.length === 0) throw new Error("No matching companion species");

if (arguments_.includes("--install-manifest")) {
  if (inspection) throw new Error("The inspection build has its own manifest");
  const install = arguments_.includes("--land") ? selected : manifest.species;
  for (const entry of install) {
    const file = join(destination, entry.id + ".glb");
    const bytes = await readFile(file);
    const json = JSON.parse(bytes.subarray(20, 20 + bytes.readUInt32LE(12)));
    const meshNames = new Map(json.meshes.map((item) => [item.name, item]));
    const triangles = (parts) => parts.reduce((sum, item) => sum + item.primitives.reduce((count, primitive) =>
      count + json.accessors[primitive.indices].count / 3, 0), 0);
    const anatomy = [...meshNames.entries()].filter(([name]) => !name.startsWith("Wearable")).map(([, mesh]) => mesh);
    const meshes = json.meshes;
    const wearables = json.nodes.map((item) => item.name).filter((name) => name.startsWith("Wearable"));
    Object.assign(entry, {
      path: `res://Assets/Companions/${entry.id}.glb`, generator: "Three.js + Blender",
      anatomy_triangles: triangles(anatomy), rendered_triangles: triangles(meshes), size_bytes: bytes.length,
      skeleton_bones: json.skins[0].joints.length, animations: json.animations.map((item) => item.name),
      attachments: { head: "SocketHead", back: "SocketBack", left: "SocketLeft", right: "SocketRight", tail: "SocketTail" },
      wearables, file_sha256: createHash("sha256").update(bytes).digest("hex"),
    });
  }
  await writeFile(manifestPath, JSON.stringify(manifest, null, 2) + "\n");
} else {
  await mkdir(staging, { recursive: true });
  for (const entry of selected) {
    const plumage = ["microraptor", "velociraptor", "oviraptor", "therizinosaurus", "duck", "pelican"].includes(entry.id);
    const createModel = (detail) => {
      const model = new Model(paint[entry.id], detail, plumage);
      authors[entry.id](model);
      return model;
    };
    const standard = createModel(1);
    const standardFaces = standard.parts.reduce((sum, part) => sum + part.indices.length / 3, 0);
    const model = inspection ? createModel(Math.sqrt(114000 / standardFaces)) : standard;
    const exported = model.finish(entry);
    const triangles = exported.parts.reduce((sum, part) => sum + part.indices.length / 3, 0);
    const anatomyTriangles = exported.parts.filter((part) => !part.attachment)
      .reduce((sum, part) => sum + part.indices.length / 3, 0);
    if (inspection && anatomyTriangles < 100000) throw new Error(`${entry.id} has only ${anatomyTriangles} anatomy triangles`);
    if (!inspection && triangles > 26000) throw new Error(`${entry.id} exceeds the 26,000 triangle limit: ${triangles}`);
    await writeFile(join(staging, entry.id + ".json"), JSON.stringify(exported));
    console.log(`${entry.id}: ${triangles} triangles, ${exported.joints.length} bones`);
  }
}
