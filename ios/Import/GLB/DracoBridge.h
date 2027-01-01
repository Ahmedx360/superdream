#ifndef SUPERDREAM_DRACO_BRIDGE_H
#define SUPERDREAM_DRACO_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Decode one KHR_draco_mesh_compression bufferView. Supply six unique IDs
// (position, normal, UV0, color0, joints0, weights0) with -1 for omissions.
// vertices holds vertexCount * 20 zeroed floats. Raw numeric components start
// at offsets 0, 3, 6, 8, 12 and 16. The caller applies accessor normalization.
// indices holds indexCount uint32_t values. Returns 1 on success. Discard
// both output buffers on failure. The decoder retains no pointers.
int32_t personalDracoDecode(const uint8_t *data, int32_t length,
                            int32_t vertexCount, int32_t indexCount,
                            const int32_t *attributeIDs, float *vertices,
                            uint32_t *indices);

#ifdef __cplusplus
}
#endif
#endif
