import Meadow
import simd

/// Selection and presentation of an authored court belong to this title.
/// Mesh and query use identical units, translation, origin and scale.
enum ArenaSurface {
  static let seaLevel: Float = -0.105
  static let offshoreShift: Float = 3.75

  static func environment(
    strand: SurfaceMesh?, swimmer: Bool, scale: Float
  ) -> SurfaceEnvironment {
    guard let strand else { return SurfaceEnvironment() }
    return SurfaceEnvironment(
      mesh: strand, ground: .sand, anchor: BattleStage.origin,
      translation: SIMD2(0, swimmer ? offshoreShift : 0),
      scale: scale, waterLevel: seaLevel)
  }

  // Mirror geometry::Vertex and the two meshes emitted by natureShore.mjs.
  // The foreshore's UVs are signed distance and depth. The dry mesh's second
  // channel is *ripple strength*, never water. Its vertices also include the
  // actual heights of the dunes. Neither depends on a species or camera.
  struct Patch: Decodable {
    let material: UInt32
    let vertex, stride, start, count: Int
  }

  static func strand(_ patches: [Patch], bytes: UnsafeRawBufferPointer) -> SurfaceMesh? {
    var vertices = [SurfaceMesh.Vertex]()
    var indices = [UInt32]()
    for part in patches where part.material == 43 || part.material == 47 {
      guard part.vertex >= 0, part.stride > 0, part.stride.isMultiple(of: 20),
        part.vertex <= bytes.count - part.stride, part.start >= 0, part.start < bytes.count,
        part.count > 0, part.count.isMultiple(of: 3), part.count <= (bytes.count - part.start) / 4
      else { return nil }
      let base = vertices.count
      let count = part.stride / 20
      guard base + count <= 250_000, indices.count + part.count <= 1_500_000 else { return nil }
      vertices.reserveCapacity(base + count)
      indices.reserveCapacity(indices.count + part.count)
      for index in 0..<count {
        let offset = part.vertex + 20 * index
        func read(_ n: Int) -> Float {
          Float(bytes.loadUnaligned(fromByteOffset: offset + n, as: Int16.self))
        }
        vertices.append(
          SurfaceMesh.Vertex(
            SIMD3(read(0), read(2), read(4)) / 768,
            distance: read(6) / 1024, depth: part.material == 43 ? read(8) / 1024 : 0))
      }
      for i in 0..<part.count {
        let index = bytes.loadUnaligned(fromByteOffset: part.start + i * 4, as: UInt32.self)
        guard index < count else { return nil }
        indices.append(UInt32(base) + index)
      }
    }
    return SurfaceMesh(vertices: vertices, indices: indices)
  }
}
