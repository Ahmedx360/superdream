// Node adapter for the project's Three.js GLTFLoader. No worker, DOM or URL
// fetch. Keep textures encoded until we know which base colors reach Metal.
import fs from "node:fs";
import path from "node:path";
import { createRequire } from "node:module";
import { compileFunction } from "node:vm";
import { BufferAttribute, BufferGeometry, LoadingManager, Texture } from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

async function decoder() {
  // Three ships Draco as a classic script under an ESM package.
  const require = createRequire(import.meta.url);
  const dir = path.dirname(require.resolve("three/addons/libs/draco/gltf/draco_wasm_wrapper.js"));
  const source = fs.readFileSync(path.join(dir, "draco_wasm_wrapper.js"), "utf8");
  const factory = compileFunction(source + "\nreturn DracoDecoderModule;", ["require", "__dirname"]);
  const d = await factory(require, dir)({ wasmBinary: fs.readFileSync(path.join(dir, "draco_decoder.wasm")) });
  const types = {
    Float32Array: [Float32Array, d.DT_FLOAT32],
    Uint16Array: [Uint16Array, d.DT_UINT16],
    Uint8Array: [Uint8Array, d.DT_UINT8],
  };
  function read([Type, kind], count, size, fill) {
    const bytes = count * size * Type.BYTES_PER_ELEMENT;
    const ptr = d._malloc(bytes);
    try {
      if (!ptr || !fill(kind, bytes, ptr)) throw Error("Draco attribute decode failed");
      return new BufferAttribute(new Type(d.HEAPU8.buffer, ptr, count * size).slice(), size);
    } finally {
      d._free(ptr);
    }
  }
  return {
    preload() {},
    decodeDracoFile(data, done, ids, formats) {
      const api = new d.Decoder(), mesh = new d.Mesh();
      try {
        const status = api.DecodeArrayToMesh(new Int8Array(data), data.byteLength, mesh);
        if (!status.ok()) throw Error(status.error_msg());
        const geometry = new BufferGeometry();
        for (const [name, id] of Object.entries(ids)) {
          const a = api.GetAttributeByUniqueId(mesh, id);
          geometry.setAttribute(name, read(types[formats[name]], mesh.num_points(), a.num_components(),
            (kind, bytes, ptr) => api.GetAttributeDataArrayForAllPoints(mesh, a, kind, bytes, ptr)));
        }
        geometry.setIndex(read([Uint32Array], mesh.num_faces() * 3, 1,
          (_, bytes, ptr) => api.GetTrianglesUInt32Array(mesh, bytes, ptr)));
        done(geometry);
      } finally {
        d.destroy(mesh);
        d.destroy(api);
      }
    },
  };
}

function embedded(parser) {
  const { buffers, textures, images, samplers } = parser.json;
  if (buffers.length !== 1 || buffers[0].uri != null || images?.some(i => i.uri != null))
    throw Error("Expected a self-contained GLB");
  return {
    name: "EXT_texture_webp",
    async loadTexture(index) {
      const t = textures[index];
      const source = t.extensions?.EXT_texture_webp?.source ?? t.source;
      const { bufferView, mimeType, name } = images[source];
      const bytes = Buffer.from(await parser.getDependency("bufferView", bufferView));
      const texture = new Texture({ bytes, mimeType, source, name, ...samplers?.[t.sampler] });
      texture.flipY = false;
      return texture;
    },
  };
}

let draco;
export async function loadScene(b) {
  if (b.toString("ascii", 0, 4) !== "glTF" || b.readUInt32LE(4) !== 2 || b.readUInt32LE(8) !== b.length)
    throw Error("Expected a binary GLB 2.0 file");
  draco ??= decoder();
  const manager = new LoadingManager().setURLModifier(() => {
    throw Error("Embed all buffers and textures in the GLB");
  });
  const loader = new GLTFLoader(manager).setDRACOLoader(await draco).register(embedded);
  const { scene } = await loader.parseAsync(b.buffer.slice(b.byteOffset, b.byteOffset + b.length), "");
  scene.updateMatrixWorld(true);
  return scene;
}
