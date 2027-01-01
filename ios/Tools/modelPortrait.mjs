// CPU portrait renderer for the native pack format. The caller supplies
// the shot and an optional atlas adjustment for its own art.
import { crc32, deflateSync, inflateSync } from "node:zlib";

const size = 256, samples = 3, width = size * samples;
const { min, max, floor, ceil, round, sin, cos, abs, sqrt } = Math;
const clamp = x => min(1, max(0, x));

const signature = Buffer.from("89504e470d0a1a0a", "hex");

// dexValidate accepts non-interlaced, 8-bit RGB and RGBA. Undo the PNG
// scanline predictors in byte space before converting texels to linear light.
function texture(data) {
  const w = data.readUInt32BE(16), h = data.readUInt32BE(20);
  const channels = { 2: 3, 6: 4 }[data[25]];
  if (!data.subarray(0, 8).equals(signature) || !w || !h || !channels || data[24] !== 8 || data[28])
    throw Error("Expected an RGB or RGBA dex atlas");
  const parts = [];
  for (let i = 8; i < data.length;) {
    const end = i + 8 + data.readUInt32BE(i);
    if (crc32(data.subarray(i + 4, end)) !== data.readUInt32BE(end)) throw Error("PNG checksum");
    if (data.toString("ascii", i + 4, i + 8) === "IDAT") parts.push(data.subarray(i + 8, end));
    i = end + 4;
  }
  const stride = 1 + w * channels;
  const bytes = inflateSync(Buffer.concat(parts), { maxOutputLength: h * stride });
  if (bytes.length !== h * stride) throw Error("Truncated atlas");
  for (let row = 0; row < bytes.length; row += stride) {
    const mode = bytes[row];
    if (mode > 4) throw Error("Invalid PNG filter");
    for (let i = row + 1; mode && i < row + stride; i++) {
      const a = i > row + channels ? bytes[i - channels] : 0;
      const b = row ? bytes[i - stride] : 0;
      const c = row && i > row + channels ? bytes[i - stride - channels] : 0;
      if (mode === 4) {
        const da = abs(b - c), db = abs(a - c), dc = abs(a + b - 2 * c);
        bytes[i] += da <= db && da <= dc ? a : db <= dc ? b : c;
      } else bytes[i] += mode === 1 ? a : mode === 2 ? b : (a + b) >> 1;
    }
  }
  const map = { w, h, bytes, stride, channels };
  // Small RGB atlases can have fewer than 20 texels across an eyelid.
  // Reconstruct the painted curves before lighting. Keep alpha masks at
  // their native resolution for the same coverage test as the game.
  return channels === 3 && max(w, h) <= 256 ? enlarge(enlarge(map)) : map;
}

// One separable Catmull-Rom pass. Transpose for the next axis.
function enlarge({ w, h, bytes, stride }) {
  const step = 3 * h + 1, out = Buffer.alloc(4 * w * step);
  for (let y = 0; y < h; y++) {
    for (let i = 0; i < 4 * w; i++) {
      const x = (i + .5) / 4 - .5 + w, j = floor(x), t = x - j;
      for (let k = 0; k < 3; k++) {
        const start = y * stride + k + 1;
        const a = bytes[start + (j - 1) % w * 3], b = bytes[start + j % w * 3];
        const c = bytes[start + (j + 1) % w * 3], d = bytes[start + (j + 2) % w * 3];
        const value = b + t * .5 * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)));
        out[i * step + y * 3 + k + 1] = min(255, max(0, round(value)));
      }
    }
  }
  return { w: h, h: w * 4, bytes: out, stride: step, channels: 3 };
}

function png(rows) {
  function word(n) {
    const b = Buffer.alloc(4);
    b.writeUInt32BE(n);
    return b;
  }
  function chunk(type, data) {
    const body = Buffer.concat([Buffer.from(type), data]);
    return Buffer.concat([word(data.length), body, word(crc32(body))]);
  }
  const header = Buffer.concat([word(size), word(size), Buffer.from([8, 6, 0, 0, 0])]);
  return Buffer.concat([signature, chunk("IHDR", header), chunk("sRGB", Buffer.of(0)),
    chunk("IDAT", deflateSync(rows)), chunk("IEND", Buffer.alloc(0))]);
}

const linear = Float32Array.from({ length: 256 }, (_, i) => {
  const x = i / 255;
  return x <= .04045 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4;
});

// Like Field.metal: repeat after interpolation (including negative eye UVs),
// use texel centres, cut out transparent fragments before writing depth.
function paint({ w, h, bytes, stride, channels }, u, v, rgb, p) {
  const x = (u - floor(u) + 1) * w - .5, y = (v - floor(v) + 1) * h - .5;
  const fx = x - floor(x), fy = y - floor(y);
  const left = floor(x) % w * channels + 1, right = (floor(x) + 1) % w * channels + 1;
  const top = floor(y) % h * stride, bottom = (floor(y) + 1) % h * stride;
  const a = (1 - fx) * (1 - fy), b = fx * (1 - fy), c = (1 - fx) * fy, d = fx * fy;
  if (channels === 4 && a * bytes[top + left + 3] + b * bytes[top + right + 3]
      + c * bytes[bottom + left + 3] + d * bytes[bottom + right + 3] < .45 * 255) return false;
  for (let k = 0; k < 3; k++) {
    rgb[p + k] = a * linear[bytes[top + left + k]] + b * linear[bytes[top + right + k]]
      + c * linear[bytes[bottom + left + k]] + d * linear[bytes[bottom + right + k]];
  }
  return true;
}

// Some packs store one flat normal per triangle, even on
// round cheeks. Blend coincident corners there, retaining sharp folds.
// Leave authored smooth normals, vertex colours, UV seams and indices alone.
function softenFacets(data, mesh, vertices) {
  const normal = i => data.readUIntLE(mesh.vertex + data.readUInt32LE(i) * 20 + 10, 3);
  for (let i = mesh.start; i < mesh.start + mesh.count * 4; i += 12) {
    if (normal(i) !== normal(i + 4) || normal(i) !== normal(i + 8)) return;
  }
  const corners = new Map();
  vertices.forEach((v, i) => {
    const key = data.readUIntLE(mesh.vertex + 20 * i, 6);
    if (!corners.has(key)) corners.set(key, []);
    corners.get(key).push(v);
  });
  for (const group of corners.values()) {
    if (group.length < 2) continue;
    const normals = group.map(v => [v.nx, v.ny, v.nz]);
    for (const v of group) {
      let x = 0, y = 0, z = 0;
      for (const [a, b, c] of normals) {
        if (v.nx * a + v.ny * b + v.nz * c < .45 * 127 ** 2) continue;
        x += a;
        y += b;
        z += c;
      }
      const k = 127 / Math.hypot(x, y, z);
      v.nx = x * k;
      v.ny = y * k;
      v.nz = z * k;
    }
  }
}

function draw({ depth, normal, color }, data, mesh, map, shot) {
  const [y0, z0, span, turn, elevation = 6, x0 = 0] = shot;
  const yaw = turn * Math.PI / 180, pitch = elevation * Math.PI / 180;
  const turnSin = sin(yaw), turnCos = cos(yaw), sp = sin(pitch), cp = cos(pitch);
  const scale = width / span;
  const vertices = [];
  for (let i = mesh.vertex; i < mesh.start; i += 20) {
    const x = data.readInt16LE(i) / 768 - x0, y = data.readInt16LE(i + 2) / 768 - y0;
    const z = data.readInt16LE(i + 4) / 768 - z0, forward = z * turnCos - x * turnSin;
    const nx = data[i + 10] - 128, ny = data[i + 11] - 128, nz = data[i + 12] - 128;
    const nf = nz * turnCos - nx * turnSin;
    vertices.push({
      x: (width - 1) / 2 + scale * (x * turnCos + z * turnSin),
      y: (width - 1) / 2 - scale * (y * cp - forward * sp),
      z: scale * (forward * cp + y * sp),
      nx: nx * turnCos + nz * turnSin, ny: ny * cp - nf * sp, nz: nf * cp + ny * sp,
      u: data.readInt16LE(i + 6) / 1024, v: data.readInt16LE(i + 8) / 1024,
      r: (data[i + 14] / 160) ** 2, g: (data[i + 15] / 160) ** 2, b: (data[i + 16] / 160) ** 2,
    });
  }
  softenFacets(data, mesh, vertices);
  // Draw both windings. Indices restart at each vertex byte offset. Joint
  // tables follow the index buffer and aren't needed for the baked pose.
  for (let i = mesh.start; i < mesh.start + 4 * mesh.count; i += 12) {
    const a = vertices[data.readUInt32LE(i)], b = vertices[data.readUInt32LE(i + 4)];
    const c = vertices[data.readUInt32LE(i + 8)];
    const bx = b.x - a.x, by = b.y - a.y, cx = c.x - a.x, cy = c.y - a.y;
    const area = bx * cy - by * cx;
    if (abs(area) < 1e-8) continue;
    const left = max(0, ceil(min(a.x, b.x, c.x))), right = min(width - 1, floor(max(a.x, b.x, c.x)));
    const top = max(0, ceil(min(a.y, b.y, c.y))), bottom = min(width - 1, floor(max(a.y, b.y, c.y)));
    for (let y = top; y <= bottom; y++) {
      for (let x = left; x <= right; x++) {
        const s = ((x - a.x) * cy - (y - a.y) * cx) / area;
        const t = ((y - a.y) * bx - (x - a.x) * by) / area;
        const r = 1 - s - t;
        if (min(r, s, t) < -1e-8) continue;
        const j = y * width + x, p = 3 * j;
        // Compare with the same precision as the buffer. Coplanar paint
        // layers would otherwise alternate winners across a single triangle.
        const z = Math.fround(r * a.z + s * b.z + t * c.z);
        if (z < depth[j]) continue;
        if (map) {
          if (!paint(map, r * a.u + s * b.u + t * c.u, r * a.v + s * b.v + t * c.v, color, p)) continue;
        } else color[p] = color[p + 1] = color[p + 2] = 1;
        depth[j] = z;
        color[p] *= r * a.r + s * b.r + t * c.r;
        color[p + 1] *= r * a.g + s * b.g + t * c.g;
        color[p + 2] *= r * a.b + s * b.b + t * c.b;
        const nx = r * a.nx + s * b.nx + t * c.nx;
        const ny = r * a.ny + s * b.ny + t * c.ny;
        const nz = r * a.nz + s * b.nz + t * c.nz;
        const length = sqrt(nx * nx + ny * ny + nz * nz) || 1;
        normal[p] = nx / length;
        normal[p + 1] = ny / length;
        normal[p + 2] = nz / length;
      }
    }
  }
}

// Estimate local sky occlusion from visible surfaces above the tangent
// plane. Interleave the spiral taps across subpixels for soft contact under
// a brow, bill or chin. Depth and image distances are in the same units.
const kernels = Array.from({ length: samples ** 2 }, (_, phase) =>
  Array.from({ length: 18 }, (_, j) => {
    const a = 2.4 * j + 2 * Math.PI * phase / samples ** 2;
    const radius = 3 + width * .135 * ((j + .5) / 18) ** 1.5;
    return [round(radius * cos(a)), round(radius * sin(a))];
  }));

function visibility(depth, i, nx, ny, nz) {
  const x = i % width, y = floor(i / width);
  const taps = kernels[y % samples * samples + x % samples];
  let blocked = 0;
  for (const [dx, dy] of taps) {
    if (x + dx < 0 || x + dx >= width || y + dy < 0 || y + dy >= width) continue;
    const dz = depth[i + dx + width * dy] - depth[i];
    const d2 = dx * dx + dy * dy + dz * dz;
    if (d2 >= (.24 * width) ** 2) continue;
    const facing = (dx * nx - dy * ny + dz * nz) / sqrt(d2);
    blocked += max(0, facing - .095) * (1 - d2 / (.24 * width) ** 2);
  }
  return max(.42, 1 - 1.45 * blocked / taps.length);
}

// A warm upper-left key, cool rim and sky over a peach bounce.
// Keep the key in camera space so a profile gets the same light as a frontal.
function light({ depth, normal, color }) {
  for (let i = 0; i < depth.length; i++) {
    if (depth[i] === -Infinity) continue;
    const p = 3 * i, x = normal[p], y = normal[p + 1], z = normal[p + 2];
    const sky = visibility(depth, i, x, y, z);
    const key = clamp((.1 - .46 * x + .65 * y + .605 * z) / 1.1);
    const rim = clamp(.65 * x + .58 * y - .49 * z);
    const gloss = clamp(-.257 * x + .363 * y + .896 * z) ** 36;
    const edge = (1 - clamp(z)) ** 3 * clamp(.5 + y * .65 + x * .35);
    color[p] = sky * (color[p] * (.31 + 1.09 * key + .52 * rim) + .057 * gloss + .16 * edge);
    color[p + 1] = sky * (color[p + 1] * (.32 + .045 * y + key + .7 * rim) + .047 * gloss + .25 * edge);
    color[p + 2] = sky * (color[p + 2] * (.4 + .105 * y + .88 * key + .96 * rim) + .042 * gloss + .33 * edge);
  }
}

function srgb(x) {
  if (x > .77) x = .77 + .23 * (1 - Math.exp((.77 - x) / .23));
  return round(255 * (x <= .0031308 ? 12.92 * x : 1.055 * clamp(x) ** (1 / 2.4) - .055));
}

// Box-filter premultiplied linear radiance and coverage separately. PNG
// stores straight alpha. Empty samples should never darken a contour.
function resolve({ depth, color }) {
  const rows = Buffer.alloc(size * (4 * size + 1));
  let written = 0;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let r = 0, g = 0, b = 0, n = 0;
      for (let dy = 0; dy < samples; dy++) for (let dx = 0; dx < samples; dx++) {
        const i = (y * samples + dy) * width + x * samples + dx;
        if (depth[i] === -Infinity) continue;
        r += color[3 * i];
        g += color[3 * i + 1];
        b += color[3 * i + 2];
        n++;
      }
      if (!n) continue;
      written++;
      const p = y * (size * 4 + 1) + 1 + x * 4;
      rows[p] = srgb(r / n);
      rows[p + 1] = srgb(g / n);
      rows[p + 2] = srgb(b / n);
      rows[p + 3] = round(255 * n / (samples * samples));
    }
  }
  if (!written) throw Error("Empty portrait");
  return png(rows);
}

export function portrait(read, entry, camera, adjust) {
  const scene = JSON.parse(read("scene.json"));
  const data = read("scene.bin");
  if (scene.bytes !== data.length) throw Error("Incomplete scene.bin");
  for (const mesh of scene.chunks) {
    if (mesh.material !== 8 || mesh.poses !== 1 || mesh.actor !== entry.actor ||
        mesh.vertex < 0 || mesh.start !== mesh.vertex + mesh.stride || mesh.stride % 20 ||
        mesh.count % 3 || mesh.start + mesh.count * 4 > data.length ||
        !Number.isInteger(mesh.tex) || mesh.tex < 0 || mesh.tex >= scene.textures)
      throw Error("Unexpected dex draw in " + entry.key);
  }
  const shot = camera(scene, data);
  const frame = {
    depth: new Float32Array(width * width).fill(-Infinity),
    normal: new Float32Array(width * width * 3),
    color: new Float32Array(width * width * 3),
  };
  for (const mesh of scene.chunks) {
    const map = mesh.tex ? texture(read("t" + mesh.tex + ".png")) : null;
    if (map) adjust?.(mesh.tex, map);
    draw(frame, data, mesh, map, shot);
  }
  light(frame);
  return resolve(frame);
}
