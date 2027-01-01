#pragma once
#include <stdint.h>
// "LRPK", then the blocks, then for each block its parts and one LZFSE stream
// (or the plain bytes, when they do not shrink). All little endian.
enum { PACK_MAGIC = 0x4b50524c, PACK_ROOM = 1 << 24 };
enum { PACK_PLAIN, PACK_VERTICES, PACK_INDICES, PACK_SKINS };
typedef struct { uint32_t magic, blocks; uint64_t size; } PackHeader;
typedef struct { uint64_t at; uint32_t packed, parts, vertices, indices, skins, plain; } PackBlock;
/// count is per pose. The poses of a mesh lie stride bytes apart.
typedef struct { uint64_t at; uint32_t kind, count, poses, stride; } PackPart;
