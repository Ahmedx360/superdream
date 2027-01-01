#include "DracoBridge.h"

#include "draco/compression/decode.h"
#include "draco/compression/point_cloud/point_cloud_decoder.h"
#include "draco/core/varint_decoding.h"

#include <cmath>
#include <cstddef>

namespace {
constexpr int fields = 6;
constexpr int stride = 20;
constexpr int widths[fields] = {3, 3, 2, 4, 4, 4};
constexpr int offsets[fields] = {0, 3, 6, 8, 12, 16};

// Check compressed topology against the bounded accessor counts *before*
// allocating a mesh. In Edgebreaker, splitting seams can add points later.
bool validHeader(draco::DecoderBuffer input, uint32_t vertices,
                 uint32_t faces) {
  draco::DracoHeader header;
  if (!draco::PointCloudDecoder::DecodeHeader(&input, &header).ok() ||
      header.version_major != 2 || header.version_minor != 2 ||
      header.encoder_type != draco::TRIANGULAR_MESH || header.flags != 0)
    return false;

  uint32_t points, triangles;
  if (header.encoder_method == draco::MESH_SEQUENTIAL_ENCODING) {
    return draco::DecodeVarint(&triangles, &input) && triangles == faces &&
           draco::DecodeVarint(&points, &input) && points == vertices;
  }
  uint8_t method, seams;
  return header.encoder_method == draco::MESH_EDGEBREAKER_ENCODING &&
         input.Decode(&method) &&
         method == draco::MESH_EDGEBREAKER_STANDARD_ENCODING &&
         draco::DecodeVarint(&points, &input) && points > 0 &&
         points <= vertices && draco::DecodeVarint(&triangles, &input) &&
         triangles == faces && input.Decode(&seams) && seams <= 16;
}

bool copyField(draco::PointAttribute &attribute, int field, int count,
               float *vertices) {
  const auto width = attribute.num_components();
  if (width != widths[field] && !(field == 3 && width == 3))
    return false;
  const auto type = attribute.data_type();
  if (type != draco::DT_FLOAT32 &&
      !(type >= draco::DT_INT8 && type <= draco::DT_UINT32))
    return false;
  const int bytes = width * draco::DataTypeLength(type);
  if (!attribute.buffer() || attribute.byte_offset() != 0 ||
      attribute.byte_stride() != bytes ||
      attribute.size() > attribute.buffer()->data_size() / bytes ||
      (!attribute.is_mapping_identity() &&
       attribute.indices_map_size() != static_cast<std::size_t>(count)))
    return false;

  // Only the glTF accessor determines whether to normalize integer data.
  attribute.set_normalized(false);
  for (int i = 0; i < count; ++i) {
    const auto index = attribute.mapped_index(draco::PointIndex(i));
    float *value = vertices + i * stride + offsets[field];
    if (index.value() >= attribute.size() ||
        !attribute.ConvertValue<float>(index, width, value))
      return false;
    for (int c = 0; c < width; ++c)
      if (!std::isfinite(value[c]))
        return false;
  }
  return true;
}
} // namespace

int32_t personalDracoDecode(const uint8_t *data, int32_t length,
                            int32_t vertexCount, int32_t indexCount,
                            const int32_t *attributeIDs, float *vertices,
                            uint32_t *indices) {
  if (!data || !attributeIDs || !vertices || !indices || length < 11 ||
      length > (32 << 20) || vertexCount < 3 || vertexCount > 419430 ||
      indexCount < 3 || indexCount > 2097150 || indexCount % 3 ||
      vertexCount * 20 + indexCount * 4 > (8 << 20) || attributeIDs[0] < 0)
    return 0;
  for (int i = 0; i < fields; ++i) {
    if (attributeIDs[i] < -1)
      return 0;
    for (int j = 0; j < i; ++j)
      if (attributeIDs[i] >= 0 && attributeIDs[i] == attributeIDs[j])
        return 0;
  }

  try {
    draco::DecoderBuffer input;
    input.Init(reinterpret_cast<const char *>(data), length);
    const auto points = static_cast<uint32_t>(vertexCount);
    const auto triangles = static_cast<uint32_t>(indexCount / 3);
    if (!validHeader(input, points, triangles))
      return 0;
    draco::Mesh mesh;
    draco::Decoder decoder;
    if (!decoder.DecodeBufferToGeometry(&input, &mesh).ok() ||
        mesh.num_points() != points || mesh.num_faces() != triangles ||
        mesh.num_attributes() > 16)
      return 0;
    // The first match for every unique ID must be the attribute itself.
    for (int i = 0; i < mesh.num_attributes(); ++i)
      if (mesh.GetAttributeIdByUniqueId(mesh.attribute(i)->unique_id()) != i)
        return 0;
    for (int k = 0; k < fields; ++k) {
      if (attributeIDs[k] < 0)
        continue;
      const auto id = mesh.GetAttributeIdByUniqueId(attributeIDs[k]);
      if (id < 0 || id >= mesh.num_attributes() ||
          !copyField(*mesh.attribute(id), k, vertexCount, vertices))
        return 0;
    }
    for (uint32_t i = 0; i < triangles; ++i) {
      const auto &face = mesh.face(draco::FaceIndex(i));
      for (int c = 0; c < 3; ++c) {
        if (face[c].value() >= points)
          return 0;
        indices[i * 3 + c] = face[c].value();
      }
    }
    return 1;
  } catch (...) {
    // Never propagate native allocation or decoder exceptions across the C ABI.
    return 0;
  }
}
