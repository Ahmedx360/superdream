import MetalCore
import Metal
import simd

/// Shared GPU prefix. A title may append a fixed-size extension in its own pass.
@frozen public struct MeadowFrame: FrameUniforms {
  public var clip = matrix_identity_float4x4
  public var light = matrix_identity_float4x4
  public var player = SIMD4<Float>.zero, eye = SIMD4<Float>.zero
  public var contacts = (SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero)
  public var impact = Impact()
  public var turf = Turf()
  public init() {}

  @frozen public struct Impact {
    public var source, impulse, tint: SIMD4<Float>
    public init(source: SIMD4<Float> = .zero, impulse: SIMD4<Float> = .zero, tint: SIMD4<Float> = .zero) {
      self.source = source
      self.impulse = impulse
      self.tint = tint
    }
  }

  @frozen public struct Turf {
    public var tracks = (SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero)
    public var fronts = (SIMD4<Float>.zero, SIMD4<Float>.zero, SIMD4<Float>.zero)
    public var direction = SIMD4<Float>.zero
    public init() {}
  }
}

@frozen public struct MeadowDraw {
  public var pose = SIMD4<Float>.zero
  public var flags: SIMD4<UInt32>
  public var motion = SIMD4<Float>(0, 1, 0, 0)
  public var action = SIMD4<Float>.zero
  public var expression = SIMD4<Float>.zero
  public init(flags: SIMD4<UInt32>) { self.flags = flags }

  public func encode(_ enc: MTLRenderCommandEncoder, mesh: MeshSlice) {
    var draw = self
    enc.setVertexBytes(&draw, length: MemoryLayout<Self>.stride, index: 3)
    enc.setFragmentBytes(&draw, length: MemoryLayout<Self>.stride, index: 3)
    mesh.draw(enc)
  }
}
