// Shared native mesh writer. Callers own their import policy, orientation and paint.
import { Box3, Matrix3, Matrix4, Vector2, Vector3 } from "three";
import { createHash } from "node:crypto";

export const digest = data => createHash("sha256").update(data).digest("hex");

export function collect(scene, include = () => true, keepUnusedBones = false) {
  const meshes = [], used = new Set();
  function retain(b) {
    // Include non-deforming parents and merge bones shared by primitives.
    while (b && b !== scene && !used.has(b)) {
      used.add(b);
      b = b.parent;
    }
  }
  scene.traverseVisible(m => {
    if (!m.isMesh) return;
    if (!include(m)) return;
    meshes.push(m);
    if (!m.isSkinnedMesh) return;
    if (keepUnusedBones) m.skeleton.bones.forEach(retain);
    const { skinIndex, skinWeight } = m.geometry.attributes;
    for (let i = 0; i < skinIndex.count; i++) {
      for (let k = 0; k < 4; k++) {
        if (!skinWeight.getComponent(i, k)) continue;
        retain(m.skeleton.bones[skinIndex.getComponent(i, k)]);
      }
    }
  });
  const joints = new Map();
  scene.traverse(b => { if (used.has(b)) joints.set(b, joints.size); });
  if (!meshes.length || joints.size > 256 || joints.size !== used.size)
    throw Error("Missing geometry or unsupported skeleton");
  return { meshes, joints };
}

// Use the same world-space pose as GLTFLoader, including inverse binds.
function measure(meshes, entry, fixedHeight) {
  const box = new Box3(), point = new Vector3();
  for (const m of meshes) {
    for (let i = 0; i < m.geometry.attributes.position.count; i++)
      box.expandByPoint(m.getVertexPosition(i, point).applyMatrix4(m.matrixWorld));
  }
  const size = box.getSize(new Vector3()), center = box.getCenter(new Vector3());
  // Compress dex size differences for the battle lens. The catalog also
  // measures length for snakes/fish. Limit the span, never squash a single axis.
  const height = fixedHeight ?? Math.min(2.65, 1.12 * (entry.heightDm / 4) ** 0.43);
  const span = Math.max(2.55, height * 1.85);
  const scale = Math.min(height / size.y, span / Math.max(size.x, size.z));
  if (!(size.y > 0 && scale > 0 && Number.isFinite(scale))) throw Error("Invalid model extent");
  return new Matrix4().makeScale(scale, scale, scale)
    .multiply(new Matrix4().makeTranslation(-center.x, -box.min.y, -center.z));
}

function packSkin(out, offset, a, i, ids) {
  // Round cumulative weights so every sum is exactly 255, including ties.
  let sum = 0, assigned = 0;
  for (let k = 0; k < 4; k++) {
    sum += a.skinWeight.getComponent(i, k);
    const next = Math.round(255 * sum);
    const joint = ids[a.skinIndex.getComponent(i, k)];
    if (next > assigned && joint == null) throw Error("Unknown skin joint");
    out[offset + k] = joint ?? 0;
    out[offset + k + 4] = next - assigned;
    assigned = next;
  }
  if (assigned !== 255) throw Error("Bad skin weights");
}

function fixed(v, factor) {
  const value = Math.round(v * factor);
  if (!(value >= -32768 && value <= 32767)) throw Error("Vertex outside packed range");
  return value;
}

// A few static palette exports contain ~800k unwelded corners each. Weld
// their microscopic facets *after* quantization. Never weld across a UV or
// color seam or change the topology of a mesh that carries joint weights.
function compact(vertices, indices) {
  const slots = new Map(), remap = new Uint32Array(vertices.length / 20);
  const sums = new Int32Array(remap.length * 3);
  for (let i = 0; i < remap.length; i++) {
    const from = i * 20;
    const key = vertices.toString("latin1", from, from + 10)
      + vertices.toString("latin1", from + 14, from + 17);
    if (!slots.has(key)) {
      vertices.copy(vertices, slots.size * 20, from, from + 20);
      slots.set(key, slots.size);
    }
    const slot = slots.get(key);
    remap[i] = slot;
    for (let k = 0; k < 3; k++) sums[3 * slot + k] += vertices[from + 10 + k] - 128;
  }
  const normal = new Vector3();
  for (let i = 0; i < slots.size; i++) {
    normal.fromArray(sums, i * 3).normalize();
    if (normal.lengthSq()) for (let k = 0; k < 3; k++)
      vertices[i * 20 + 10 + k] = Math.round(128 + 127 * normal.getComponent(k));
  }
  let end = 0;
  for (let i = 0; i < indices.length; i += 12) {
    const a = remap[indices.readUInt32LE(i)], b = remap[indices.readUInt32LE(i + 4)];
    const c = remap[indices.readUInt32LE(i + 8)];
    if (a === b || a === c || b === c) continue;
    for (const v of [a, b, c]) end = indices.writeUInt32LE(v, end);
  }
  return { vertices: vertices.subarray(0, slots.size * 20), indices: indices.subarray(0, end) };
}

function drawGroup(group, transform, joints, invert) {
  const { meshes, skinned } = group;
  const count = meshes.reduce((n, m) => n + m.geometry.attributes.position.count, 0);
  const vertices = Buffer.alloc(count * 20), skin = Buffer.alloc(skinned ? count * 8 : 0);
  const indices = Buffer.alloc(meshes.reduce((n, m) => n + 4 * m.geometry.index.count, 0));
  const p = new Vector3(), n = new Vector3(), temp = new Vector3(), uv = new Vector2();
  let base = 0, index = 0;
  for (const m of meshes) {
    const g = m.geometry, a = g.attributes, { map, color } = m.material;
    const rgb = color.toArray();
    if (!a.normal) g.computeVertexNormals();
    if (map && (!a.uv || map.channel)) throw Error("Missing base color UVs");
    map?.updateMatrix();
    const nm = new Matrix3().getNormalMatrix(m.matrixWorld);
    const ids = m.skeleton?.bones.map(b => joints.get(b));
    const normals = m.skeleton?.bones.map((b, i) => new Matrix3().getNormalMatrix(
      new Matrix4().multiplyMatrices(b.matrixWorld, m.skeleton.boneInverses[i])));
    for (const v of g.index.array) {
      if (v >= a.position.count) throw Error("Invalid GLB index");
      indices.writeUInt32LE(base + v, index);
      index += 4;
    }
    for (let i = 0; i < a.position.count; i++) {
      const j = base + i, offset = 20 * j;
      m.getVertexPosition(i, p).applyMatrix4(m.matrixWorld).applyMatrix4(transform);
      if (skinned) {
        packSkin(skin, 8 * j, a, i, ids);
        n.set(0, 0, 0);
        for (let k = 0; k < 4; k++) {
          const w = a.skinWeight.getComponent(i, k);
          if (w) n.addScaledVector(temp.fromBufferAttribute(a.normal, i)
            .applyMatrix3(normals[a.skinIndex.getComponent(i, k)]), w);
        }
      } else n.fromBufferAttribute(a.normal, i).applyMatrix3(nm);
      if (n.lengthSq() === 0) n.set(0, 1, 0); // isolated degenerate GLB faces
      n.normalize();
      if (invert?.(m)) n.negate();
      if (map) {
        uv.fromBufferAttribute(a.uv, i).applyMatrix3(map.matrix);
        // Keep repeated negative tiles and mirrored periods intact.
        if (map.image.wrapS === 33648) uv.x *= .5;
      } else uv.set(0, 0);
      for (let k = 0; k < 3; k++) {
        vertices.writeInt16LE(fixed(p.getComponent(k), 768), offset + 2 * k);
        vertices[offset + 10 + k] = Math.round(128 + 127 * n.getComponent(k));
        const c = rgb[k] * (a.color?.getComponent(i, k) ?? 1);
        vertices[offset + 14 + k] = Math.min(255, Math.round(160 * Math.sqrt(c)));
      }
      vertices.writeInt16LE(fixed(uv.x, 1024), offset + 6);
      vertices.writeInt16LE(fixed(uv.y, 1024), offset + 8);
    }
    base += a.position.count;
  }
  if (!skinned && count > 500000 && meshes.every(m => !m.material.map ||
      m.material.map.image.name === "PaletteBaseColor"))
    return { ...compact(vertices, indices), skin };
  return { vertices, indices, skin };
}

export async function packModel(entry, { meshes, joints }, {
  rotation = [0, 0, 0], paint, bind, repair, invert, fixedHeight, encodeTexture, textureTag, inlineLimit = 63,
} = {}) {
  const transform = measure(meshes, entry, fixedHeight);
  const rig = [...joints.keys()].map(b => ({
    name: b.name, parent: joints.get(b.parent) ?? -1,
    pivot: b.getWorldPosition(new Vector3()).applyMatrix4(transform).toArray().map(v => +v.toFixed(6)),
  }));
  const groups = new Map(), textures = new Map(), atlases = [], files = new Map();
  for (const m of meshes) {
    const image = m.material.map?.image;
    let tex = 0;
    if (image) {
      const key = [digest(image.bytes), image.wrapS, textureTag?.(m.material.name)].join("/");
      if (!textures.has(key)) {
        tex = textures.size + 1;
        textures.set(key, tex);
        const file = "t" + tex + ".png";
        files.set(file, encodeTexture(image, m.material.name));
        atlases.push({ file, source: image.source, name: image.name, materials: [] });
      } else tex = textures.get(key);
      const materials = atlases[tex - 1].materials;
      if (!materials.includes(m.material.name)) materials.push(m.material.name);
    }
    const skinned = !!m.isSkinnedMesh, key = tex + "/" + skinned;
    if (!groups.has(key)) groups.set(key, { tex, skinned, meshes: [] });
    groups.get(key).meshes.push(m);
  }
  for (const atlas of atlases) {
    const data = files.get(atlas.file);
    const output = paint ? await paint(entry, atlas, data) : data;
    atlas.width = output.readUInt32BE(16);
    atlas.height = output.readUInt32BE(20);
    if (atlas.width * data.readUInt32BE(20) !== atlas.height * data.readUInt32BE(16))
      throw Error("Paint changed aspect of " + atlas.file);
    files.set(atlas.file, output);
  }

  const actor = entry.actor, chunks = [], buffers = [];
  let bytes = 0;
  const draws = [...groups.values()].map(group => ({ group, ...drawGroup(group, transform, joints, invert) }));
  repair?.(draws);
  for (const { group, vertices, indices, skin } of draws) {
    const start = bytes + vertices.length;
    chunks.push({
      vertex: bytes, start, count: indices.length / 4, stride: vertices.length,
      skin: skin.length ? start + indices.length : undefined,
      poses: 1, tex: group.tex, actor, material: 8,
      left: -20, right: 36, near: -20, far: 36, top: 20,
    });
    buffers.push(vertices, indices, skin);
    bytes = start + indices.length + skin.length;
  }
  let binary = Buffer.concat(buffers);
  if (!atlases.length && bind) {
    const result = bind(entry, binary);
    if (result) {
      const { geometry, atlas, png } = result;
      if (atlas.file !== "t1.png" || geometry.length !== bytes) throw Error("Invalid solid material binding");
      for (const chunk of chunks) {
        const end = chunk.start + chunk.count * 4;
        if (!geometry.subarray(chunk.start, end).equals(binary.subarray(chunk.start, end)))
          throw Error("Paint changed mesh topology");
        chunk.tex = 1;
      }
      binary = geometry;
      atlases.push({ ...atlas, width: png.readUInt32BE(16), height: png.readUInt32BE(20) });
      files.set(atlas.file, png);
    }
  }
  // Keep the older authoring tool's cutoff. New personal exports can fill
  // all 64 slots supported by the current game.
  const inline = rig.length > 0 && rig.length <= inlineLimit;
  const draw = { bytes, textures: atlases.length + 1, chunks, rigs: inline ? { [actor]: rig } : {} };
  const manifest = { ...entry, rotation, geometry: digest(binary), joints: rig.length,
    bufferRig: rig.length > inlineLimit ? rig : undefined, atlases };
  files.set("scene.bin", binary);
  files.set("scene.json", Buffer.from(JSON.stringify(draw)));
  files.set("manifest.json", Buffer.from(JSON.stringify(manifest, null, 2) + "\n"));
  return files;
}
