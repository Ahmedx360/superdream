import Metal
import MetalCore
import simd

public enum MeadowStyle: RenderStyle {
  public typealias Uniforms = MeadowFrame
  public static let identifier = "Meadow"
  public static let version = 1

  public enum Pass: Equatable {
    case surface, normals, shadow, sky, lens, focusHalf, focusBlur
    /// A title supplies its own compiled brush entry points for special effects.
    case ink(fragment: String), inkDepth(fragment: String)
  }

  public static func pipeline(_ pass: Pass, on gpu: RenderDevice) throws -> MTLRenderPipelineState {
    let samples = gpu.canvas.samples
    switch pass {
    case .surface, .normals:
      return try gpu.makePipeline(vertex: "meadowVertex",
        fragment: pass == .surface ? "meadowShade" : "meadowNormals", samples: samples)
    case .shadow:
      return try gpu.makePipeline(vertex: "meadowVertex", fragment: nil, samples: 1, color: .invalid)
    case .ink(let fragment):
      return try gpu.makePipeline(vertex: "inkVertex", fragment: fragment, samples: samples) { p in
        let color = p.colorAttachments[0]!
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSource1Color
        color.sourceAlphaBlendFactor = .one
        color.destinationAlphaBlendFactor = .oneMinusSource1Alpha
      }
    case .inkDepth(let fragment):
      return try gpu.makePipeline(vertex: "inkVertex", fragment: fragment, samples: samples) {
        $0.colorAttachments[0].writeMask = []
      }
    case .sky:
      return try gpu.makePipeline(vertex: "skyVertex", fragment: "skyFragment", samples: samples)
    case .lens:
      return try gpu.makePipeline(vertex: "screenVertex", fragment: "lens", samples: 1, depth: .invalid)
    case .focusHalf, .focusBlur:
      return try gpu.makePipeline(vertex: "screenVertex", fragment: pass == .focusHalf ? "focusHalf" : "focusBlur",
                                  samples: 1, color: .rgba16Float, depth: .invalid) {
        if pass == .focusBlur { $0.colorAttachments[1].pixelFormat = .rgba16Float }
      }
    }
  }

  public static func validateLayout() throws {
    typealias Frame = MemoryLayout<MeadowFrame>
    guard Frame.stride == 464, Frame.offset(of: \.clip) == 0, Frame.offset(of: \.light) == 64,
          Frame.offset(of: \.player) == 128, Frame.offset(of: \.eye) == 144,
          Frame.offset(of: \.contacts) == 160, Frame.offset(of: \.impact) == 224,
          Frame.offset(of: \.turf) == 272, MemoryLayout<MeadowDraw>.stride == 80,
          MemoryLayout<MeadowFocus>.stride == 112 else { throw RenderDevice.Failure.invalidLayout }
  }
}

public final class MeadowOptics {
  public let lens: MTLRenderPipelineState
  private let focusHalf, focusBlur, sky, direct: MTLRenderPipelineState
  private let activity: MTLBuffer
  private let translucent: MTLDepthStencilState

  public init(_ gpu: RenderDevice) throws {
    try MeadowStyle.validateLayout()
    // One pair of background/foreground masks per row, including the two
    // empty border rows. A 16-pixel minimum square fits 32K textures.
    guard
      let activity = gpu.queue.device.makeBuffer(
        length: (2048 + 2) * 8, options: .storageModePrivate)
    else { throw RenderDevice.Failure.allocation }
    self.activity = activity
    translucent = gpu.translucent
    sky = try MeadowStyle.pipeline(.sky, on: gpu)
    lens = try MeadowStyle.pipeline(.lens, on: gpu)
    direct = try gpu.makePipeline(
      vertex: "screenVertex", fragment: "directLens", samples: 1, depth: .invalid)
    focusHalf = try MeadowStyle.pipeline(.focusHalf, on: gpu)
    focusBlur = try MeadowStyle.pipeline(.focusBlur, on: gpu)
  }

  public func drawSky(_ enc: MTLRenderCommandEncoder, clip: simd_float4x4, atmosphere: SIMD2<Float>) {
    var back = clip.inverse
    enc.setDepthStencilState(translucent)
    enc.setRenderPipelineState(sky)
    var place = atmosphere
    enc.setVertexBytes(&back, length: 64, index: 0)
    enc.setFragmentBytes(&place, length: 8, index: 0)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
  }

  /// Use only for a 1:1 picture with the focus returned by this frame's blur.
  public func directLens(_ enc: MTLRenderCommandEncoder) {
    enc.setRenderPipelineState(direct)
    enc.setFragmentBuffer(activity, offset: 0, index: 4)
  }

  @discardableResult
  public func blur(_ cb: MTLCommandBuffer, picture: MTLTexture, depths: MTLTexture,
    targets half: [MTLTexture], focus: MeadowFocus
  ) -> MeadowFocus {
    var focus = focus
    // Leave a clear bit at each edge. A full-resolution pixel can touch an
    // adjacent half-resolution pixel, which in turn filters its aperture.
    // Include both bilinear footprints and a margin for odd dimensions.
    var shift = 4
    let span = (half[0].width + 29) / 30
    while shift < 15 && (1 << shift < span || Float(1 << shift) < abs(focus.lens.x) + 3) {
      shift += 1
    }
    focus.lens.w = Float(shift)
    let clear = cb.makeBlitCommandEncoder()!
    let rows = ((half[0].height - 1) >> shift) + 1
    clear.fill(buffer: activity, range: 0..<(rows + 2) * 8, value: 0)
    clear.endEncoding()
    func fill(_ targets: ArraySlice<MTLTexture>, _ state: MTLRenderPipelineState, _ sources: [MTLTexture]) {
      let pass = MTLRenderPassDescriptor()
      for (i, target) in targets.enumerated() {
        pass.colorAttachments[i].texture = target
        pass.colorAttachments[i].loadAction = .dontCare
        pass.colorAttachments[i].storeAction = .store
      }
      let e = cb.makeRenderCommandEncoder(descriptor: pass)!
      e.setRenderPipelineState(state)
      e.setFragmentBytes(&focus, length: MemoryLayout<MeadowFocus>.stride, index: 0)
      e.setFragmentBuffer(activity, offset: 0, index: 1)
      for (i, source) in sources.enumerated() { e.setFragmentTexture(source, index: i) }
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.endEncoding()
    }
    fill(half[0...0], focusHalf, [picture, depths])
    fill(half[1...2], focusBlur, [half[0]])
    return focus
  }
}
