// Local converter invoked once per batch by personal_models.py. No downloads,
// authoring-specific pose overrides, or original paths in the model metadata.
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { loadScene } from "./modelGlb.mjs";
import { collect, packModel } from "./modelGeometry.mjs";
import { portrait } from "./modelPortrait.mjs";
import { validate } from "./dexValidate.mjs";

const [python, destination] = process.argv.slice(2);
const required = new Set(["KHR_draco_mesh_compression", "KHR_mesh_quantization", "KHR_texture_transform",
  "EXT_texture_webp", "KHR_materials_unlit"]);

function preflight(data) {
  if (data.toString("ascii", 16, 20) !== "JSON") throw Error("Missing GLB scene");
  const doc = JSON.parse(data.toString("utf8", 20, 20 + data.readUInt32LE(12)));
  if (doc.buffers?.length !== 1 || doc.buffers[0].uri != null ||
      doc.images?.some(i => i.uri != null || i.bufferView == null))
    throw Error("Embed every buffer and image in this GLB");
  for (const ext of doc.extensionsRequired ?? []) {
    if (!required.has(ext)) throw Error("Unsupported required extension " + ext);
  }
  if (doc.accessors?.some(a => !Number.isSafeInteger(a.count) || a.count < 1 || a.count > 2097152))
    throw Error("Reduce the geometry to fit an 8 MiB game mesh");
  for (const mesh of doc.meshes ?? []) for (const p of mesh.primitives) {
    if ((p.mode ?? 4) !== 4 || p.targets?.length || p.attributes.JOINTS_1 != null ||
        p.attributes.WEIGHTS_1 != null || p.attributes.POSITION == null)
      throw Error("Use triangles with positions, at most four weights and no morph targets");
  }
  if (doc.animations?.length) console.error("  Embedded animation clips are unused. The game drives motion.");
}

// Re-encode locally to strip metadata and color profiles unsupported by the
// native texture loader. The mesh writer halves U for a mirrored period.
function encodeTexture({ bytes, wrapS, wrapT, mimeType }) {
  if (!["image/png", "image/jpeg", "image/webp"].includes(mimeType))
    throw Error("Use embedded PNG, JPEG or WebP base colors");
  if (wrapT === 33648) throw Error("Bake vertical mirrored texture repeats before exporting");
  return execFileSync(python, ["-B", "-c", "from personal_models import texture; texture()",
    wrapS === 33648 ? "2" : "1"], {
    input: bytes, cwd: new URL(".", import.meta.url), maxBuffer: 24 * 1024 * 1024,
  });
}

async function convert({ file, entry }) {
  const data = fs.readFileSync(file);
  preflight(data);
  const scene = await loadScene(data);
  scene.traverseVisible(m => {
    if (m.isLine || m.isPoints || m.isInstancedMesh) throw Error("Export ordinary triangle meshes");
    if (!m.isMesh) return;
    const g = m.geometry, a = g.attributes;
    if (!g.index) g.setIndex(Array.from({ length: a.position.count }, (_, i) => i));
    if (g.index.count % 3) throw Error("Incomplete triangle");
    if (m.material.alphaMap || m.material.opacity !== 1 || m.material.transparent)
      throw Error("Bake transparency into a cutout base-color texture");
    if (m.isSkinnedMesh && (!a.skinIndex || !a.skinWeight || a.skinIndex.itemSize !== 4 ||
        a.skinWeight.itemSize !== 4 || a.skinIndex.count !== a.position.count ||
        a.skinWeight.count !== a.position.count)) throw Error("Invalid joint weights");
    if (!m.isSkinnedMesh && (a.skinIndex || a.skinWeight)) throw Error("Missing skeleton binding");
    if (m.isSkinnedMesh) for (let i = 0; i < a.position.count; i++) {
      for (let k = 0; k < 4; k++) {
        const weight = a.skinWeight.getComponent(i, k), joint = a.skinIndex.getComponent(i, k);
        if (!(weight >= 0 && weight <= 1) || (weight && !m.skeleton.bones[joint]))
          throw Error("Invalid weight or missing bone");
      }
    }
    // Avoid triggering the game's authored expression sheets by a coincidental
    // material name. Keep the actual texels, coordinates and joint names.
    m.material.name = "surface";
    if (m.material.map) m.material.map.image.name = undefined;
  });
  const parts = collect(scene, undefined, true);
  for (const [joint, i] of parts.joints) {
    if (!joint.name) joint.name = "joint_" + i;
  }
  const files = await packModel(entry, parts, { encodeTexture, inlineLimit: 64 });
  if (files.get("scene.bin").length > 8 * 1024 * 1024)
    throw Error("Reduce the geometry to fit an 8 MiB game mesh");
  const stats = validate(entry, files, 64);
  // Fit the projected native geometry, including wings and tails. Arbitrary
  // personal meshes need not match the camera crop of any previous artwork.
  const [lo, hi] = stats.bounds;
  const w = hi[0] - lo[0], d = hi[2] - lo[2], h = hi[1] - lo[1];
  const span = Math.max(h, Math.cos(Math.PI / 9) * w + Math.sin(Math.PI / 9) * d);
  files.set("face.png", portrait(name => files.get(name), entry, () =>
    [(lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, span * 1.1, 20, 0, (lo[0] + hi[0]) / 2]));
  const folder = path.join(destination, entry.key);
  fs.mkdirSync(folder);
  for (const [name, body] of files) fs.writeFileSync(path.join(folder, name), body, { flag: "wx" });
}

for (const job of JSON.parse(fs.readFileSync(0, "utf8"))) {
  try {
    await convert(job);
  } catch (error) {
    console.error("Cannot convert model " + job.entry.key + ": " + error.message);
    process.exitCode = 1;
    break;
  }
}
