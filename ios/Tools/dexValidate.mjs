import assert from "node:assert/strict";
import { crc32, inflateSync } from "node:zlib";
import { digest } from "./modelGeometry.mjs";

// Read back the actual little-endian layout consumed by Renderer and Field.
// Check PNG chunks and scanline length too. A plausible IHDR alone can mask a
// failed conversion or a truncated atlas on disk.
function checkAtlas(data, { file, width, height }) {
  assert.equal(data.toString("hex", 0, 8), "89504e470d0a1a0a", file);
  assert.equal(data.toString("ascii", 12, 16), "IHDR");
  assert.equal(data.readUInt32BE(16), width);
  assert.equal(data.readUInt32BE(20), height);
  const channels = { 2: 3, 6: 4 }[data[25]];
  assert(width > 0 && width <= 4096 && height > 0 && height <= 4096 && channels && data[24] === 8 && data[28] === 0, file);
  const compressed = [];
  let i = 8, type;
  while (i < data.length) {
    const end = i + 8 + data.readUInt32BE(i);
    type = data.toString("ascii", i + 4, i + 8);
    assert.equal(crc32(data.subarray(i + 4, end)), data.readUInt32BE(end), file);
    assert(type !== "IEND" || end + 4 === data.length, file);
    if (type === "IDAT") compressed.push(data.subarray(i + 8, end));
    i = end + 4;
  }
  assert.equal(type, "IEND");
  assert.equal(inflateSync(Buffer.concat(compressed), { maxOutputLength: (width * channels + 1) * height }).length, (width * channels + 1) * height, file);
}

export function validate(entry, files, inlineLimit = 63) {
  const bin = files.get("scene.bin");
  const scene = JSON.parse(files.get("scene.json"));
  const meta = JSON.parse(files.get("manifest.json"));
  for (const [key, value] of Object.entries(entry)) assert.equal(meta[key], value, key);
  assert.equal(meta.geometry, digest(bin), "scene.bin identity");
  assert.equal(scene.bytes, bin.length);
  assert(scene.chunks.length && entry.actor > 255 && entry.actor < 400);
  assert.equal(scene.textures, meta.atlases.length + 1);
  assert.equal(files.size, meta.atlases.length + 3);
  meta.atlases.forEach((atlas, i) => {
    assert.equal(atlas.file, "t" + (i + 1) + ".png");
    checkAtlas(files.get(atlas.file), atlas);
  });
  const rig = meta.bufferRig ?? scene.rigs[entry.actor] ?? [];
  assert.equal(meta.joints, rig.length);
  assert(rig.length <= 256 && (!!meta.bufferRig === (rig.length > inlineLimit)));
  rig.forEach(({ name, parent, pivot }, i) => {
    assert(typeof name === "string" && Number.isInteger(parent) && parent >= -1 && parent < i);
    assert(pivot.length === 3 && pivot.every(Number.isFinite));
  });

  const lo = [Infinity, Infinity, Infinity], hi = lo.map(v => -v);
  let cursor = 0, vertices = 0, triangles = 0;
  for (const c of scene.chunks) {
    const count = c.stride / 20;
    assert.equal(c.actor, entry.actor);
    assert.equal(c.material, 8);
    assert.equal(c.poses, 1);
    assert.equal(c.vertex, cursor);
    assert.equal(c.start, cursor + c.stride);
    assert(Number.isInteger(count) && count > 0 && c.count > 0 && c.count % 3 === 0);
    assert(Number.isInteger(c.tex) && c.tex >= 0 && c.tex < scene.textures);
    assert([c.left, c.right, c.near, c.far, c.top].every(Number.isFinite));
    cursor = c.start + c.count * 4;
    if (c.skin != null) {
      assert.equal(c.skin, cursor);
      cursor += count * 8;
    }
    assert(cursor <= bin.length);
    for (let i = 0; i < c.count; i++) assert(bin.readUInt32LE(c.start + i * 4) < count, "index");
    for (let i = 0; i < count; i++) {
      const v = c.vertex + i * 20;
      for (let k = 0; k < 3; k++) {
        const coord = bin.readInt16LE(v + 2 * k);
        lo[k] = Math.min(lo[k], coord);
        hi[k] = Math.max(hi[k], coord);
      }
      const length = Math.hypot(bin[v + 10] - 128, bin[v + 11] - 128, bin[v + 12] - 128);
      assert(Math.abs(length - 127) < 1, "normal");
      if (c.skin != null) {
        const p = c.skin + i * 8;
        for (let k = 0; k < 4; k++) assert(bin[p + k] < rig.length, "joint");
        assert.equal(bin[p + 4] + bin[p + 5] + bin[p + 6] + bin[p + 7], 255, "weights");
      }
    }
    vertices += count;
    triangles += c.count / 3;
  }
  assert.equal(cursor, bin.length);
  assert(lo[1] === 0 && hi[1] > 0, "ground");
  for (const k of [0, 2]) assert(Math.abs(lo[k] + hi[k]) <= 1 && hi[k] > lo[k], "center");
  return {
    vertices, triangles, bytes: [...files.values()].reduce((n, b) => n + b.length, 0),
    bounds: [lo, hi].map(v => v.map(q => q / 768)),
  };
}
