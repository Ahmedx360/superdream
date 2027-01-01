#include "TransformReader.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

// Gives every rigid part of a map mesh to the cartridge piece it stands on, so a
// house or a tree turns as one thing although the mesh is stored in 5-tile squares.
typedef struct { float low[3], high[3], rise; int piece; bool leaf; } Part;
enum { Stride = 20, N = TransformSpan };

int transformVertices(const uint8_t *mesh, const TransformRun *runs, int many) {
    uint32_t most = 0;
    for (int r = 0; r < many; r++) {
        const uint32_t *index = (const uint32_t *)(mesh + runs[r].start);
        for (int i = 0; i < runs[r].count; i++) if (index[i] > most) most = index[i];
    }
    return (int)most + 1;
}
static uint32_t root(uint32_t *up, uint32_t i) {
    while (up[i] != i) i = up[i] = up[up[i]];
    return i;
}
static bool inside(int x, int z) { return x >= 0 && z >= 0 && x < N && z < N; }

static int home(const TransformMap *map, const Part *p) {
    if (p->high[1] < .07f) return 0;
    float x = (p->low[0] + p->high[0]) * .5f, z = (p->low[2] + p->high[2]) * .5f, best = 1e6f;
    int found = 0, cx = (int)floorf(x + .5f) - map->left, cz = (int)floorf(z + .5f) - map->top;
    const TransformPiece *under = inside(cx, cz) ? map->pieces + map->base[cz][cx] : map->pieces;
    bool small = under == map->pieces || under->wide * under->deep < 1.5f;
    for (int j = cz - 1; j <= cz + 1; j++) for (int i = cx - 1; i <= cx + 1; i++) {
        if (!inside(i, j) || !map->base[j][i]) continue;
        float dx = fmaxf(0, fabsf(x - i - map->left) - .5f), dz = fmaxf(0, fabsf(z - j - map->top) - .5f);
        float d = hypotf(dx, dz);
        // A signpost may be planted a little beside its tile.
        const TransformPiece *near = map->pieces + map->base[j][i];
        bool post = near->wide * near->deep < 1.5f && p->high[0] - p->low[0] < 1.6f && p->high[2] - p->low[2] < 1.6f;
        // Bushes behind a house were never drawn, and a step in front lies in the ground.
        // Leaves in the wind belong to the garden too, wherever they grow round a house.
        // So does the crown of a tree that leans over it.
        bool behind = z < near->z - near->deep * .5f + .2f;
        if (near->house && (p->high[1] < .2f || (behind && p->low[1] < 1.6f && p->high[1] < 2.2f)
            || p->leaf || (d > .1f && p->low[1] < .3f && p->high[1] < 1.2f))) continue;
        // A pole or a flower box beside a house goes with the house.
        bool prop = near->house && p->high[0] - p->low[0] < 1.6f && p->high[2] - p->low[2] < 1.6f;
        // A corner post or a gable board may stand over the tile beside its house.
        bool thin = near->house && p->high[0] - p->low[0] < .5f;
        if (thin && ((p->high[1] - p->low[1] > 1.2f && d < .45f) || (p->high[2] - p->low[2] > 1.2f && d < .8f))) d = -1;
        if (near->house && p->low[1] > .9f && p->high[2] - p->low[2] > .7f && d < .9f) d = -1;
        // Nothing small stands that tall: what floats over a signpost is the edge of a roof.
        if (near->house && small && p->low[1] > 1.5f && d < .6f) d = -1;
        if (d >= (prop ? .95f : post ? .85f : .4f)) continue;
        if (d < best) { best = d; found = map->base[j][i]; }
    }
    if (!found) return 0;
    const TransformPiece *own = map->pieces + found;
    // A ridge or a long fence passing through is not part of this piece.
    if (p->high[0] - p->low[0] > own->wide + 2.4f || p->high[2] - p->low[2] > own->deep + 2.4f) return 0;
    return found;
}
TransformParts transformSort(TransformMap *map, const uint8_t *mesh, long vertex, const TransformRun *runs, int many, int vertices,
                   float ox, float oz, uint8_t *tags) {
    memset(tags, 0, vertices);
    uint32_t size = 1024;
    while (size < (uint32_t)vertices * 2) size *= 2;
    uint32_t *up = malloc(vertices * sizeof(*up)), *slots = calloc(size, sizeof(*slots));
    Part *parts = malloc(vertices * sizeof(*parts));
    if (up && slots && parts) {
        // Join vertices that share a position, then follow the triangles.
        for (int i = 0; i < vertices; i++) {
            int16_t v[3];
            memcpy(v, mesh + vertex + (long)Stride * i, 6);
            uint32_t h = (uint16_t)v[0] * 73856093u ^ (uint16_t)v[1] * 19349663u ^ (uint16_t)v[2] * 83492791u;
            h = (h ^ h >> 15) & (size - 1);
            while (slots[h] && memcmp(mesh + vertex + (long)Stride * (slots[h] - 1), v, 6)) h = (h + 1) & (size - 1);
            up[i] = slots[h] ? slots[h] - 1 : (uint32_t)i;
            if (!slots[h]) slots[h] = i + 1;
        }
        for (int r = 0; r < many; r++) {
            const uint32_t *index = (const uint32_t *)(mesh + runs[r].start);
            for (int i = 0; i + 2 < runs[r].count; i += 3) {
                uint32_t a = root(up, index[i]);
                up[root(up, index[i + 1])] = a;
                up[root(up, index[i + 2])] = a;
            }
        }
        for (int i = 0; i < vertices; i++) parts[i] = (Part){ {1e6f, 1e6f, 1e6f}, {-1e6f, -1e6f, -1e6f}, -1e6f, -1 };
        for (int i = 0; i < vertices; i++) {
            int16_t v[3];
            memcpy(v, mesh + vertex + (long)Stride * i, 6);
            float p[3] = { v[0] / 768.f + ox, v[1] / 768.f, v[2] / 768.f + oz };
            Part *part = parts + root(up, i);
            for (int k = 0; k < 3; k++) {
                part->low[k] = fminf(part->low[k], p[k]);
                part->high[k] = fmaxf(part->high[k], p[k]);
            }
            part->rise = fmaxf(part->rise, .8f * p[1] - p[2]);
            const uint8_t *more = mesh + vertex + (long)Stride * i;
            part->leaf |= more[13] > 0 || more[17] > 0;  // moves in the wind, or is a tree
        }
        for (int i = 0; i < vertices; i++) {
            Part *part = parts + root(up, i);
            if (part->piece < 0) {
                part->piece = home(map, part);
                TransformPiece *own = map->pieces + part->piece;
                if (part->piece) {
                    own->high = fmaxf(own->high, part->high[1]);
                    own->low = fminf(own->low, fmaxf(0, part->low[1]));
                    own->rise = fmaxf(own->rise, own->base + part->rise);
                    if (part->high[1] - part->low[1] > .9f) {  // not the flower boxes
                        own->from = fminf(own->from, part->low[0]);
                        own->to = fmaxf(own->to, part->high[0]);
                    }
                }
            }
            tags[i] = part->piece;
        }
    }
    free(slots);
    if (up && slots && parts) return (TransformParts){ up, parts, vertices };
    free(up);
    free(parts);
    return (TransformParts){0};
}

// A number for one more piece. Woods far outside the picture may have used them all up,
// and nobody sees whether one of their trees turns.
static int spare(TransformMap *map, uint32_t *ground) {
    if (map->count + 1 < TransformPieces) return ++map->count;
    float most = 14;
    int found = 0;
    for (int i = 1; i <= map->count; i++) {
        const TransformPiece *p = map->pieces + i;
        float d = fmaxf(fabsf(p->x - map->left - N / 2), fabsf(p->z - map->top - N / 2));
        if (!p->house && !p->under && p->low > 100 && d > most) most = d, found = i;
    }
    if (!found) return 0;
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) if (map->base[j][i] == found) map->base[j][i] = 0;
    for (int i = 0; i < TransformSide * TransformSide; i++) if (ground[i] >> 24 == (uint32_t)found) ground[i] &= 0xffffff;
    return found;
}
// Only what reaches clearly over the roof counts, and only if it is small. Its parts are
// often separate, so those that share a place become one crown.
void transformCrown(TransformMap *map, TransformParts *sorted, uint8_t **tags, int many, uint32_t *ground) {
    enum { Most = 32 };
    static float roof[TransformPieces];
    struct { int piece, under; float low[2], high[2], top; } crowns[Most];
    int count = 0;
    for (int i = 0; i < TransformPieces; i++) roof[i] = 0;
    for (int pass = 0; pass < 3; pass++) for (int m = 0; m < many; m++) {
        uint32_t *up = sorted[m].up;
        Part *parts = sorted[m].parts;
        for (int i = 0; up && i < sorted[m].vertices; i++) {
            uint32_t top = root(up, i);
            if (pass < 2 && top != (uint32_t)i) continue;
            Part *part = parts + top;
            int piece = part->piece;
            if (piece < 1 || piece >= TransformPieces || !map->pieces[piece].house) continue;
            const TransformPiece *own = map->pieces + piece;
            float wide = part->high[0] - part->low[0], deep = part->high[2] - part->low[2];
            if (pass == 0) {
                if (wide > .55f * own->wide && deep > .5f) roof[piece] = fmaxf(roof[piece], part->high[1]);
                continue;
            }
            if (roof[piece] == 0 || tags[m][i] != piece || wide > 2.6f || deep > 2.6f || wide > .55f * own->wide
                || part->low[1] < (pass == 1 ? .5f : .25f) * roof[piece] || part->high[1] < roof[piece] + (pass == 1 ? .48f : -.1f)) continue;
            float x = (part->low[0] + part->high[0]) * .5f, z = (part->low[2] + part->high[2]) * .5f, room = pass == 1 ? .4f : .05f;
            int found = -1;
            for (int c = 0; c < count && found < 0; c++)
                if (crowns[c].under == piece && x > crowns[c].low[0] - room && x < crowns[c].high[0] + room
                    && z > crowns[c].low[1] - room && z < crowns[c].high[1] + room) found = c;
            if (pass == 2) {
                // Its foot and its trimmings go along, but not the ridge it stands on.
                if (found >= 0) tags[m][i] = crowns[found].piece;
                continue;
            }
            if (found < 0) {
                if (count == Most) continue;
                found = count++;
                crowns[found].under = piece;
                crowns[found].top = 0;
                for (int k = 0; k < 2; k++) crowns[found].low[k] = 1e6f, crowns[found].high[k] = -1e6f;
            }
            for (int k = 0; k < 2; k++) {
                crowns[found].low[k] = fminf(crowns[found].low[k], part->low[2 * k]);
                crowns[found].high[k] = fmaxf(crowns[found].high[k], part->high[2 * k]);
            }
            crowns[found].top = fmaxf(crowns[found].top, part->high[1]);
        }
        if (pass == 1 && m == many - 1) for (int c = 0; c < count; c++) {
            crowns[c].piece = spare(map, ground);
            if (!crowns[c].piece) { crowns[c].under = 0; continue; }
            map->pieces[crowns[c].piece] = (TransformPiece){ .x = (crowns[c].low[0] + crowns[c].high[0]) * .5f,
                .z = (crowns[c].low[1] + crowns[c].high[1]) * .5f, .low = roof[crowns[c].under], .high = crowns[c].top, .under = crowns[c].under };
        }
    }
    for (int m = 0; m < many; m++) {
        free(sorted[m].up);
        free(sorted[m].parts);
    }
}

// A cave mouth is drawn like a door, but the cliff round it belongs to the land. What
// only gathered a few stones is no building: its drawing stays down, and so do they.
void transformSettle(TransformMap *map, uint8_t *tags, long count) {
    uint8_t keep[256];
    for (int i = 0; i < 256; i++) keep[i] = i;
    for (int i = 1; i <= map->count; i++) {
        TransformPiece *p = map->pieces + i;
        if (!p->house || p->low > 100 || (p->high - p->low > 1 && p->to - p->from > .6f * p->wide)) continue;
        p->low = 1e6f;
        keep[i] = 0;
    }
    for (long i = 0; i < count; i++) tags[i] = keep[tags[i]];
}

static int add(TransformMap *m, int l, int t, int r, int b, bool house) {
    if (m->count >= TransformPieces - 1) return 0;
    m->pieces[++m->count] = (TransformPiece){
        .x = m->left + (l + r) * .5f, .z = m->top + (t + b) * .5f, .base = m->top + b + .5f,
        .wide = r - l + 1, .deep = b - t + 1, .low = 1e6f, .from = 1e6f, .to = -1e6f, .house = house };
    return m->count;
}
// A wood repeats its trees without a seam. Its edges tell where one begins: the
// right reading has the most sides against open ground.
static int edges(uint16_t id[N][N], bool solid[N][N], const uint16_t q[4], int *same) {
    int votes = 0;
    *same = 0;
    for (int j = 0; j + 1 < N; j++) for (int i = 0; i + 1 < N; i++) {
        if (id[j][i] != q[0] || id[j][i + 1] != q[1] || id[j + 1][i] != q[2] || id[j + 1][i + 1] != q[3]) continue;
        (*same)++;
        votes += i > 0 && !solid[j][i - 1] && !solid[j + 1][i - 1];
        votes += i + 2 < N && !solid[j][i + 2] && !solid[j + 1][i + 2];
        votes += j > 0 && !solid[j - 1][i] && !solid[j - 1][i + 1];
        votes += j + 2 < N && !solid[j + 2][i] && !solid[j + 2][i + 1];
    }
    return votes;
}
void transformGroup(TransformMap *m, float x, float z, const struct TransformBoard *board,
                    const float *doors, int doorCount, const float *signs, int signCount, bool indoor, const uint32_t *ground) {
    enum { Kinds = 8192 };
    static uint16_t id[N][N];
    static int seen[Kinds], green[Kinds];
    static bool solid[N][N], done[N][N];
    static int16_t line[N * N];
    memset(m, 0, sizeof(*m));
    memset(seen, 0, sizeof(seen));
    memset(green, 0, sizeof(green));
    memset(done, 0, sizeof(done));
    m->left = (int)floorf(x) - N / 2;
    m->top = (int)floorf(z) - N / 2;
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        int place = 0;
        unsigned c = transformCell(board, i, j, &place), k = (c & 1023) | place << 10;
        id[j][i] = k;
        solid[j][i] = c & 0xc00;
        m->plain[j][i] = !(c & 0xc00) && c >> 12 != 1;
        // Leaf or stone? The artwork of each block answers.
        if (seen[k]) continue;
        for (int q = 0; q < 256; q += 3) {
            uint32_t p = ground[(j * 16 + q / 16) * TransformSide + i * 16 + q % 16];
            int r = p & 255, g = p >> 8 & 255, b = p >> 16 & 255;
            green[k] += g > r + 12 && g > b + 12;
            seen[k]++;
        }
    }
    #define OPEN(a, b) (solid[b][a] && !m->base[b][a])
    // Houses: grow each door along its wall and up over the blocked tiles.
    for (int d = 0; d < doorCount + N * N; d++) {
        int far = d - doorCount, i = far % N, j = far / N;
        if (far < 0) i = (int)doors[2 * d] - m->left, j = (int)doors[2 * d + 1] - m->top;
        if (!inside(i, j) || j < 1 || m->base[j][i] || (far >= 0 && !transformDoor(board, i, j))) continue;
        // Some doorways are open arches one simply walks into.
        if (!solid[j][i] && (indoor || i < 1 || i > N - 2 || !solid[j - 1][i] || !solid[j][i - 1] || !solid[j][i + 1])) continue;
        int l = i, r = i, t = j;
        // A hedge or a flower bed beside a wall is not more wall.
        #define LEAF(a, b) (green[id[b][a]] * 4 > seen[id[b][a]] * 3)
        while (i - l < 7 && l > 0 && OPEN(l - 1, j) && solid[j - 1][l - 1] && (!LEAF(l - 1, j) || LEAF(l, j))) l--;
        while (r - i < 7 && r < N - 1 && OPEN(r + 1, j) && solid[j - 1][r + 1] && (!LEAF(r + 1, j) || LEAF(r, j))) r++;
        while (j - t < 7 && t > 0) {
            int filled = 0;
            for (int k = l; k <= r; k++) filled += OPEN(k, t - 1);
            if (filled * 4 <= (r - l + 1) * 3) break;
            t--;
        }
        if (t == j) continue;
        // Side wings and the uneven end of a roof belong to the same building.
        #define WALL(a, b) (inside(a, b) && OPEN(a, b) && green[id[b][a]] * 10 <= seen[id[b][a]] * 3)
        // One tile high it is a fence or a letter box.
        #define WING(a, b) (WALL(a, b) && (WALL(a, b - 1) || WALL(a, b + 1) || (b > t && inside(a, b) && m->base[b - 1][a] == own)))
        int own = add(m, l, t, r, j, true), wl = l, wr = r, wt = t;
        if (!own) break;
        for (int b = t; b <= j; b++) for (int a = l; a <= r; a++) if (!m->base[b][a]) m->base[b][a] = own;
        for (int b = t; b <= j; b++) {
            for (int a = l - 1; a >= l - 3 && WING(a, b); a--) { m->base[b][a] = own; wl = a < wl ? a : wl; }
            for (int a = r + 1; a <= r + 3 && WING(a, b); a++) { m->base[b][a] = own; wr = a > wr ? a : wr; }
        }
        for (int a = l; t > 0 && a <= r; a++) if (WALL(a, t - 1)) { m->base[t - 1][a] = own; wt = t - 1; }
        #undef WALL
        #undef WING
        #undef LEAF
        TransformPiece *h = m->pieces + own;
        h->x = m->left + (wl + wr) * .5f;
        h->z = m->top + (wt + j) * .5f;
        h->wide = wr - wl + 1;
        h->deep = j - wt + 1;
    }
    // A signpost is one thing, even when it stands against a fence.
    for (int s = 0; s < signCount; s++) {
        int i = (int)signs[2 * s] - m->left, j = (int)signs[2 * s + 1] - m->top;
        if (!inside(i, j) || !OPEN(i, j)) continue;
        int own = add(m, i, j, i, j, false);
        if (own) m->base[j][i] = own;
    }
    int kinds = 0;
    // Trees repeat one two-by-two pattern through a wood.
    for (int j = 0; j + 1 < N; j++) for (int i = 0; i + 1 < N; i++) {
        if (!OPEN(i, j) || !OPEN(i + 1, j) || !OPEN(i, j + 1) || !OPEN(i + 1, j + 1)) continue;
        uint16_t a = id[j][i], b = id[j][i + 1], c = id[j + 1][i], e = id[j + 1][i + 1];
        if (a == b || c == e) continue;
        int total = seen[a] + seen[b] + seen[c] + seen[e];
        if (!total || (green[a] + green[b] + green[c] + green[e]) * 100 < 45 * total) continue;
        static struct { uint16_t q[4]; bool good; } known[64];
        int k = 0;
        while (k < kinds && (known[k].q[0] != a || known[k].q[1] != b || known[k].q[2] != c || known[k].q[3] != e)) k++;
        if (k == 64) continue;
        if (k == kinds) {
            const uint16_t turn[4][4] = { {a,b,c,e}, {b,a,e,c}, {c,e,a,b}, {e,c,b,a} };
            int same, other, votes = edges(id, solid, turn[0], &same);
            known[k].good = same > 1;
            for (int r = 1; r < 4; r++) known[k].good &= edges(id, solid, turn[r], &other) <= votes;
            memcpy(known[k].q, turn[0], sizeof(known[k].q));
            kinds++;
        }
        if (!known[k].good) continue;
        int own = add(m, i, j, i + 1, j + 1, false);
        if (own) m->base[j][i] = m->base[j][i + 1] = m->base[j + 1][i] = m->base[j + 1][i + 1] = own;
    }
    // One tree in the middle of a wood that is not taken apart stays in the wood.
    for (int k = 1; k <= m->count; k++) {
        int l = N, t = N, cells = 0, wood = 0;
        for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) if (m->base[j][i] == k) { l = i < l ? i : l; t = j < t ? j : t; cells++; }
        if (m->pieces[k].house || cells != 4 || m->pieces[k].wide != 2) continue;
        for (int j = t - 1; j <= t + 2; j++) for (int i = l - 1; i <= l + 2; i++) wood += inside(i, j) && OPEN(i, j);
        if (wood < 5) continue;
        for (int j = t; j < t + 2; j++) for (int i = l; i < l + 2; i++) { m->base[j][i] = 0; done[j][i] = true; }
    }
    // The back wall of a room stays put. What stands against it is its own thing.
    if (indoor) for (int j = 0; j < N; j++) for (int i = 0, run = 0; i <= N; i++) {
        if (i < N && solid[j][i]) { run++; continue; }
        for (int k = i - run; run > 8 && k < i; k++) done[j][k] = true;
        run = 0;
    }
    // Whatever else stands alone. Long ridges and walls stay with the land.
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        if (!OPEN(i, j) || done[j][i]) continue;
        int head = 0, tail = 0, l = i, r = i, t = j, b = j;
        line[tail++] = j * N + i;
        done[j][i] = true;
        while (head < tail) {
            int u = line[head] % N, v = line[head] / N;
            head++;
            l = u < l ? u : l; r = u > r ? u : r; t = v < t ? v : t; b = v > b ? v : b;
            static const int step[4][2] = {{1,0},{-1,0},{0,1},{0,-1}};
            for (int k = 0; k < 4; k++) {
                int a = u + step[k][0], c = v + step[k][1];
                if (!inside(a, c) || !OPEN(a, c) || done[c][a]) continue;
                done[c][a] = true;
                line[tail++] = c * N + a;
            }
        }
        if (r - l > (indoor ? 7 : 4) || b - t > 3 || (!indoor && r - l > 1 && b == t) || l == 0 || t == 0 || r == N - 1 || b == N - 1) continue;
        // The edge of a pier or a rock in the surf is shoreline, not a thing on it.
        int shore = 0, edge = 0;
        for (int k = 0; k < tail; k++) for (int q = 0; q < 4; q++) {
            int a = line[k] % N + (q == 0) - (q == 1), c = line[k] / N + (q == 2) - (q == 3);
            if (solid[c][a]) continue;
            edge++;
            shore += !m->plain[c][a];
        }
        if (shore * 5 > edge * 2) continue;
        int own = add(m, l, t, r, b, false);
        for (int k = 0; own && k < tail; k++) m->base[line[k] / N][line[k] % N] = own;
    }
    #undef OPEN
    // Roofs and treetops hang over tiles a walker can pass behind.
    memcpy(m->art, m->base, sizeof(m->art));
    for (int j = 1; j < N; j++) for (int i = 0; i < N; i++)
        if (m->base[j][i] && !m->base[j - 1][i] && !solid[j - 1][i]) {
            m->art[j - 1][i] = m->base[j][i];
            m->over[j - 1][i] = true;
        }
    // The drawing of a tall building goes on over several of them.
    for (int r = 0; r < 2; r++) for (int j = 1; j < N; j++) for (int i = 0; i < N; i++)
        if (m->over[j][i] && m->pieces[m->art[j][i]].house && !m->art[j - 1][i] && !solid[j - 1][i]) {
            m->art[j - 1][i] = m->art[j][i];
            m->over[j - 1][i] = true;
        }
    for (int j = 1; j < N; j++) for (int i = 0; i < N; i++) {
        int above = m->base[j - 1][i];
        if (above && m->pieces[above].house && !solid[j][i] && !m->art[j][i]) m->skirt[j][i] = above;
    }
}

// Marks everything of one piece that hangs together with this pixel.
static int sheet(const uint8_t *own, uint8_t *reach, int *line, int from, uint8_t old, uint8_t new) {
    enum { Side = TransformSide };
    static const int step[4][2] = {{1,0},{-1,0},{0,1},{0,-1}};
    int size = 0;
    line[size++] = from;
    reach[from] = new;
    for (int head = 0; head < size; head++) for (int k = 0; k < 4; k++) {
        int u = line[head] % Side + step[k][0], v = line[head] / Side + step[k][1], to = v * Side + u;
        if (u < 0 || v < 0 || u >= Side || v >= Side || own[to] != own[from] || reach[to] != old) continue;
        reach[to] = new;
        line[size++] = to;
    }
    return size;
}
void transformCut(TransformMap *map, uint32_t *ground, const uint8_t *roof, int8_t *from) {
    enum { Side = TransformSide };
    static const int step[4][2] = {{1,0},{-1,0},{0,1},{0,-1}};
    static uint8_t own[Side * Side], reach[Side * Side];
    static int line[Side * Side];
    // A treetop behind a roof is not part of the roof. What hangs over the tile tells:
    // the grass a gable is drawn on lies below and does not count.
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        if (!map->over[j][i] || !map->pieces[map->art[j][i]].house) continue;
        int high = 0, leaf = 0;
        for (int q = 0; q < 256; q++) {
            int at = (j * 16 + q / 16) * Side + i * 16 + q % 16, r = ground[at] & 255, g = ground[at] >> 8 & 255, b = ground[at] >> 16 & 255;
            if (roof[at]) high++, leaf += g > r + 12 && g > b + 12;
        }
        if (!high || leaf * 2 > high) map->art[j][i] = 0, map->over[j][i] = false;
    }
    // Colours of the open ground, to tell a tree from the grass drawn round it.
    uint32_t earth[128];
    int kinds = 0, total = 0, amount[128] = {0};
    for (int y = 0, at = 0; y < Side; y++) for (int x = 0; x < Side; x++, at++) {
        int i = x / 16, j = y / 16, k = 0;
        uint32_t c = ground[at] & 0xffffff;
        own[at] = map->art[j][i];
        reach[at] = 255;
        if (map->over[j][i] && !roof[at]) own[at] = 0;
        if (map->over[j][i] && own[at] && map->pieces[own[at]].house) {
            int r = c & 255, g = c >> 8 & 255, b = c >> 16 & 255;
            if (g > r + 12 && g > b + 12) own[at] = 0;
        }
        if (own[at] || !map->plain[j][i] || map->skirt[j][i] || (x + y) % 3) continue;
        while (k < kinds && earth[k] != c) k++;
        if (k == kinds && kinds < 128) earth[kinds++] = c;
        if (k < 128) amount[k]++;
        total++;
    }
    // A lamp post or a kerb stands on open ground too, but does not make it.
    total = total / 300 > 24 ? total / 300 : 24;
    int head = 0, tail = 0;
    // The foot of a wall is often drawn on the open tile in front of it.
    for (int at = 0; at < Side * (Side - 1); at++)
        if (own[at] && map->skirt[(at / Side + 1) / 16][at % Side / 16] == own[at]) line[tail++] = at;
    while (head < tail) {
        int at = line[head++];
        for (int k = 0; k < 4; k++) {
            int u = at % Side + step[k][0], v = at / Side + step[k][1], to = v * Side + u, c = 0;
            if (u < 0 || v < 0 || u >= Side || v >= Side || own[to] || map->skirt[v / 16][u / 16] != own[at]) continue;
            while (c < kinds && (earth[c] != (ground[to] & 0xffffff) || amount[c] < total)) c++;
            if (c < kinds) continue;
            own[to] = own[at];
            line[tail++] = to;
        }
    }
    // Its plaster may have the colour of the path. What the open ground cannot reach
    // round the outline is wall as well.
    head = tail = 0;
    for (int y = 1; y < Side - 1; y++) for (int x = 1; x < Side - 1; x++) {
        int at = y * Side + x, next = 0;
        if (own[at] || !map->skirt[y / 16][x / 16]) continue;
        for (int k = 0; k < 4; k++) {
            int u = x + step[k][0], v = y + step[k][1];
            next |= !own[v * Side + u] && !map->skirt[v / 16][u / 16];
        }
        if (next) reach[at] = 0, line[tail++] = at;
    }
    while (head < tail) {
        int at = line[head++];
        for (int k = 0; k < 4; k++) {
            int u = at % Side + step[k][0], v = at / Side + step[k][1], to = v * Side + u;
            if (u < 0 || v < 0 || u >= Side || v >= Side || own[to] || !map->skirt[v / 16][u / 16] || !reach[to]) continue;
            reach[to] = 0;
            line[tail++] = to;
        }
    }
    for (int at = 0; at < Side * Side; at++) {
        int house = map->skirt[at / Side / 16][at % Side / 16];
        if (house && !own[at] && reach[at]) own[at] = house;
        reach[at] = 255;
    }
    head = tail = 0;
    for (int y = 1; y < Side - 1; y++) for (int x = 1; x < Side - 1; x++) {
        int at = y * Side + x;
        if (own[at] || !(own[at - 1] || own[at + 1] || own[at - Side] || own[at + Side])) continue;
        reach[at] = 0;
        line[tail++] = at;
    }
    while (head < tail) {
        int at = line[head++];
        for (int k = 0; k < 4; k++) {
            int u = at % Side + step[k][0], v = at / Side + step[k][1], to = v * Side + u, c = 0;
            if (u < 0 || v < 0 || u >= Side || v >= Side || !own[to] || reach[to] != 255) continue;
            // Walls may share a colour with the path. Only shave their outline.
            if (reach[at] >= (map->pieces[own[to]].house ? 2 : 14)) continue;
            while (c < kinds && (earth[c] != (ground[to] & 0xffffff) || amount[c] < total)) c++;
            if (c == kinds) continue;
            reach[to] = reach[at] + 1;
            line[tail++] = to;
        }
    }
    // A page is one sheet. Scraps beyond a gap were drawn on something else.
    int first[TransformPieces + 1] = {0}, whole[TransformPieces + 1] = {0};
    for (int at = 0; at < Side * Side; at++) {
        if (!own[at] || reach[at] != 255 || !map->pieces[own[at]].house) continue;
        int size = sheet(own, reach, line, at, 255, 254);
        if (size > whole[own[at]]) whole[own[at]] = size, first[own[at]] = at;
    }
    for (int i = 1; i <= map->count; i++) if (whole[i]) sheet(own, reach, line, first[i], 254, 255);
    // Under each piece goes the nearest open tile, in step with the tile grid.
    memset(from, 0, 2 * N * N);
    static bool clean[N][N];
    static uint32_t look[N][N];
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        // Nothing may hang over it, or a treetop would be copied along.
        clean[j][i] = map->plain[j][i] && !map->art[j][i] && !map->skirt[j][i];
        for (int q = 0; q < 256 && clean[j][i]; q++) clean[j][i] = !roof[(j * 16 + q / 16) * Side + i * 16 + q % 16];
        look[j][i] = 2166136261u;
        for (int q = 0; q < 256; q++) look[j][i] = (look[j][i] ^ (ground[(j * 16 + q / 16) * Side + i * 16 + q % 16] & 0xffffff)) * 16777619u;
    }
    // Plain ground repeats. A plank or a flower bed does not make a good lawn.
    static uint8_t rare[N][N];
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        int same = 0;
        if (clean[j][i]) for (int b = 0; b < N; b++) for (int a = 0; a < N; a++) same += clean[b][a] && look[b][a] == look[j][i];
        rare[j][i] = same < 12 ? 60 : same < 30 ? 6 : 0;
    }
    // Under a building goes one kind of ground, the one that mostly surrounds it.
    static uint16_t round[TransformPieces + 1][N * N / 4];
    static uint8_t sort[N][N];
    static uint32_t sorts[N * N / 4];
    int looks = 0, most[TransformPieces + 1] = {0};
    memset(round, 0, sizeof(round));
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        int k = 0;
        if (!clean[j][i]) continue;
        while (k < looks && sorts[k] != look[j][i]) k++;
        if (k == looks && looks < 255) sorts[looks++] = look[j][i];
        sort[j][i] = k;
        if (rare[j][i]) continue;
        int seen = 0;
        for (int b = -2; b <= 2; b++) for (int a = -2; a <= 2; a++) {
            int own = inside(i + a, j + b) ? map->base[j + b][i + a] : 0;
            if (!own || own == seen || !map->pieces[own].house) continue;
            seen = own;
            if (++round[own][k] > most[own]) most[own] = round[own][k];
        }
    }
    for (int j = 0; j < N; j++) for (int i = 0; i < N; i++) {
        float best = 1e6f;
        int under = map->art[j][i] ? map->art[j][i] : map->skirt[j][i];
        if (map->art[j][i] || map->skirt[j][i]) for (int b = -8; b <= 8; b++) for (int a = -8; a <= 8; a++) {
            if (!inside(i + a, j + b) || !clean[j + b][i + a]) continue;
            float d = a * a + b * b + (b < 0 ? .3f : 0) + rare[j + b][i + a];
            if (most[under]) d += 60 * (1 - (float)round[under][sort[j + b][i + a]] / most[under]);
            if (d >= best) continue;
            best = d;
            from[2 * (j * N + i)] = a;
            from[2 * (j * N + i) + 1] = b;
        }
    }
    for (int i = 1; i <= map->count; i++) {
        map->pieces[i].left = map->pieces[i].top = 10000;
        map->pieces[i].right = map->pieces[i].bottom = -10000;
    }
    for (int y = 0, at = 0; y < Side; y++) for (int x = 0; x < Side; x++, at++) {
        ground[at] &= 0xffffff;
        if (!own[at] || reach[at] != 255) continue;
        ground[at] |= (uint32_t)own[at] << 24;
        TransformPiece *p = map->pieces + own[at];
        if (x < p->left) p->left = x;
        if (x + 1 > p->right) p->right = x + 1;
        if (y < p->top) p->top = y;
        if (y + 1 > p->bottom) p->bottom = y + 1;
    }
}
