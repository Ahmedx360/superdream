import Metal
import simd

/// A single indexed primitive range with two vertex streams for interpolation.
/// Both streams can address the same frame. All offsets are measured in bytes.
public struct MeshSlice {
  public let vertices, indices: MTLBuffer
  public let offset, nextOffset, indexOffset, count: Int

  public init(vertices: MTLBuffer, offset: Int, nextOffset: Int, indices: MTLBuffer, indexOffset: Int, count: Int) {
    self.vertices = vertices
    self.indices = indices
    self.offset = offset
    self.nextOffset = nextOffset
    self.indexOffset = indexOffset
    self.count = count
  }

  public static func bindSkin(_ enc: MTLRenderCommandEncoder, buffer: MTLBuffer, offset: Int, joints: [simd_float4x4]) {
    precondition((1...64).contains(joints.count))
    enc.setVertexBuffer(buffer, offset: offset, index: 4)
    joints.withUnsafeBytes { bytes in
      enc.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 5)
    }
  }

  public func draw(_ enc: MTLRenderCommandEncoder) {
    enc.setVertexBuffer(vertices, offset: offset, index: 0)
    enc.setVertexBuffer(vertices, offset: nextOffset, index: 1)
    enc.drawIndexedPrimitives(type: .triangle, indexCount: count, indexType: .uint32,
                              indexBuffer: indices, indexBufferOffset: indexOffset)
  }
}

/// Only fixed-size value layouts with a matching Metal declaration may conform.
public protocol FrameUniforms {}
extension FrameUniforms {
  public func bind(_ enc: MTLRenderCommandEncoder, casting: Bool) {
    var value = self
    withUnsafeBytes(of: &value) { bytes in
      enc.setVertexBytes(bytes.baseAddress!, length: bytes.count, index: 2)
      if !casting { enc.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 2) }
    }
  }
}
