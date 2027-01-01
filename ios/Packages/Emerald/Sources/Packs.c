// Compact packs: the very bytes of a mesh file, rearranged so that they shrink to a sixth.
// Vertices are kept as differences from the one before (and from the pose before), byte by
// byte in columns. Indices are differences too. LZFSE then packs each block of about 1 MB.
// ios/Tools/slim.c writes them and compares every file after unpacking.
#include <stdbool.h>
#include "Packs.h"
#include "PacksFormat.h"
#include <arm_neon.h>
#include <compression.h>
#include <stdlib.h>
#include <string.h>

uint64_t packSize(const void *pack, size_t length) {
    const PackHeader *h = pack;
    if (length < sizeof *h || h->magic != PACK_MAGIC) return 0;
    return (length - sizeof *h) / sizeof(PackBlock) >= h->blocks ? h->size : 0;
}
uint32_t packBlocks(const void *pack) { return ((const PackHeader *)pack)->blocks; }

// Sixteen columns of sixteen bytes into rows.
static inline void turn(const uint8_t *in, size_t step, uint8x16_t r[16]) {
    uint8x16_t a[16], b[16];
    for (int i = 0; i < 16; i++) a[i] = vld1q_u8(in + i * step);
    for (int s = 0; s < 4; s++) {
        for (int i = 0; i < 8; i++) { b[2 * i] = vzip1q_u8(a[i], a[i + 8]); b[2 * i + 1] = vzip2q_u8(a[i], a[i + 8]); }
        memcpy(a, b, sizeof a);
    }
    memcpy(r, a, sizeof a);
}
// Bytes 0-9 are five 16 bit numbers with the sign in the lowest bit, the rest are plain bytes.
static inline uint8x16_t step(uint8x16_t row, uint8x16_t before) {
    uint16x8_t d = vreinterpretq_u16_u8(row);
    d = veorq_u16(vshrq_n_u16(d, 1), vreinterpretq_u16_s16(vnegq_s16(vreinterpretq_s16_u16(vandq_u16(d, vdupq_n_u16(1))))));
    uint8x16_t wide = vreinterpretq_u8_u16(vaddq_u16(d, vreinterpretq_u16_u8(before))), bytes = vaddq_u8(row, before);
    static const uint8_t mask[16] = {255, 255, 255, 255, 255, 255, 255, 255, 255, 255};
    return vbslq_u8(vld1q_u8(mask), wide, bytes);
}
// Adds what the pose before moved by, when there is one: the differences are of differences.
static inline uint8x16_t join(uint8x16_t a, uint8x16_t b, uint8x16_t c) {  // a + b - c by field
    static const uint8_t mask[16] = {255, 255, 255, 255, 255, 255, 255, 255, 255, 255};
    uint16x8_t w = vsubq_u16(vaddq_u16(vreinterpretq_u16_u8(a), vreinterpretq_u16_u8(b)), vreinterpretq_u16_u8(c));
    return vbslq_u8(vld1q_u8(mask), vreinterpretq_u8_u16(w), vsubq_u8(vaddq_u8(a, b), c));
}

static void vertices(const uint8_t *in, size_t all, size_t at, size_t n, uint8_t *out, const uint8_t *before) {
    uint8x16_t last = vdupq_n_u8(0), lastBefore = last;
    uint32_t end = 0, endBefore = 0;
    for (size_t i = 0; i < n; i += 16) {
        size_t m = n - i < 16 ? n - i : 16;
        uint8x16_t rows[16];
        uint8_t tail[4][16] = {{0}};
        if (all - at - i >= 16) {
            turn(in + at + i, all, rows);
            for (int k = 0; k < 4; k++) memcpy(tail[k], in + (16 + k) * all + at + i, 16);
        } else {
            uint8_t part[16][16] = {{0}};
            for (int k = 0; k < 16; k++) memcpy(part[k], in + k * all + at + i, m);
            for (int k = 0; k < 4; k++) memcpy(tail[k], in + (16 + k) * all + at + i, m);
            turn(part[0], 16, rows);
        }
        for (size_t j = 0; j < m; j++) {
            uint8_t *o = out + (i + j) * 20;
            uint8_t e[4] = {tail[0][j], tail[1][j], tail[2][j], tail[3][j]}, was[4], old[4], prior[4];
            memcpy(was, &end, 4);
            if (before) {
                const uint8_t *b = before + (i + j) * 20;
                uint8x16_t now = vld1q_u8(b);
                last = step(rows[j], join(last, now, lastBefore));
                lastBefore = now;
                memcpy(old, &endBefore, 4);
                memcpy(prior, b + 16, 4);
                for (int k = 0; k < 4; k++) e[k] = (uint8_t)(e[k] + was[k] + prior[k] - old[k]);
                memcpy(&endBefore, b + 16, 4);
            } else {
                last = step(rows[j], last);
                for (int k = 0; k < 4; k++) e[k] = (uint8_t)(e[k] + was[k]);
            }
            vst1q_u8(o, last);
            memcpy(o + 16, e, 4);
            memcpy(&end, e, 4);
        }
    }
}

static void indices(const uint8_t *in, size_t all, size_t at, size_t n, uint8_t *out) {
    uint32_t last = 0;
    for (size_t i = 0; i < n; i++) {
        const uint8_t *p = in + at + i;
        uint32_t d = p[0] | (uint32_t)p[all] << 8 | (uint32_t)p[2 * all] << 16 | (uint32_t)p[3 * all] << 24;
        last += (d >> 1) ^ (0u - (d & 1));
        memcpy(out + i * 4, &last, 4);
    }
}

bool packUnpack(const void *pack, size_t length, uint32_t block, uint8_t *out) {
    uint64_t size = packSize(pack, length);
    const uint8_t *base = pack;
    if (!size || block >= packBlocks(pack)) return false;
    PackBlock b;
    memcpy(&b, base + sizeof(PackHeader) + block * sizeof b, sizeof b);
    uint64_t room = (uint64_t)b.vertices * 20 + (uint64_t)b.indices * 4 + (uint64_t)b.skins * 8 + b.plain;
    if (room > PACK_ROOM || b.at > length || (uint64_t)b.parts * sizeof(PackPart) + b.packed > length - b.at) return false;
    const uint8_t *parts = base + b.at, *packed = parts + b.parts * sizeof(PackPart);
    size_t scratch = compression_decode_scratch_buffer_size(COMPRESSION_LZFSE);
    uint8_t *mine = b.packed == room ? NULL : malloc(room + scratch), *flat = mine ?: (uint8_t *)packed;
    if (b.packed != room && (!mine || compression_decode_buffer(mine, room, packed, b.packed, mine + room, COMPRESSION_LZFSE) != room)) {
        free(mine);
        return false;
    }
    const uint8_t *v = flat, *t = v + (size_t)b.vertices * 20, *s = t + (size_t)b.indices * 4, *plain = s + (size_t)b.skins * 8;
    size_t nv = 0, nt = 0, ns = 0, np = 0;
    bool good = true;
    for (uint32_t i = 0; good && i < b.parts; i++) {
        PackPart p;
        memcpy(&p, parts + i * sizeof p, sizeof p);
        uint32_t poses = p.kind == PACK_VERTICES ? p.poses : 1, each = p.kind == PACK_VERTICES ? 20 : p.kind == PACK_INDICES ? 4 : p.kind == PACK_SKINS ? 8 : 1;
        uint64_t count = (uint64_t)p.count * poses, span = (uint64_t)p.count * each;
        size_t *used = each == 20 ? &nv : each == 4 ? &nt : each == 8 ? &ns : &np;
        size_t most = each == 20 ? b.vertices : each == 4 ? b.indices : each == 8 ? b.skins : b.plain;
        good = poses > 0 && count <= most - *used && p.at <= size && span <= size - p.at
            && (uint64_t)(poses - 1) * p.stride <= size - p.at - span;
        if (!good) break;
        uint8_t *to = out + p.at;
        if (p.kind == PACK_VERTICES) {
            for (uint32_t k = 0; k < poses; k++) {
                vertices(v, b.vertices, nv + (size_t)k * p.count, p.count, to + (size_t)k * p.stride, k ? to + (size_t)(k - 1) * p.stride : NULL);
            }
        } else if (p.kind == PACK_INDICES) {
            indices(t, b.indices, nt, p.count, to);
        } else if (p.kind == PACK_SKINS) {
            for (uint32_t j = 0; j < p.count; j++) for (int k = 0; k < 8; k++) to[j * 8 + k] = s[k * (size_t)b.skins + ns + j];
        } else {
            memcpy(to, plain + np, p.count);
        }
        *used += count;
    }
    free(mine);
    return good;
}
