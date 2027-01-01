import Metal
import Foundation

/// Renderer lifetime is scoped to one surface. Only the completion handler
/// crosses threads. The command buffer retains resources until GPU completion.
public final class RenderDevice {
  public enum Failure: Error {
    case unavailable, missingFunction(String), allocation, invalidLayout
  }
  public let queue: MTLCommandQueue
  public let library: MTLLibrary
  public let canvas: RenderCanvas
  public let depth, translucent: MTLDepthStencilState
  private let inflight = DispatchSemaphore(value: 3)

  public init(_ device: MTLDevice, samples: Int? = nil) throws {
    guard let queue = device.makeCommandQueue(), let lib = device.makeDefaultLibrary() else {
      throw Failure.unavailable
    }
    self.queue = queue
    library = lib
    canvas = RenderCanvas(device, samples: samples)
    let descriptor = MTLDepthStencilDescriptor()
    descriptor.depthCompareFunction = .less
    descriptor.isDepthWriteEnabled = true
    guard let opaque = device.makeDepthStencilState(descriptor: descriptor) else { throw Failure.unavailable }
    depth = opaque
    descriptor.isDepthWriteEnabled = false
    guard let transparent = device.makeDepthStencilState(descriptor: descriptor) else { throw Failure.unavailable }
    translucent = transparent
  }

  /// Acquire the drawable first. Every successful buffer must be committed.
  public func beginFrame() -> MTLCommandBuffer? {
    guard inflight.wait(timeout: .now()) == .success else { return nil }
    guard let buffer = queue.makeCommandBuffer() else { inflight.signal(); return nil }
    buffer.addCompletedHandler { [inflight, canvas] done in
      canvas.report(done)
      inflight.signal()
    }
    return buffer
  }

  public func makePipeline(
    vertex: String, fragment: String?, samples: Int, color: MTLPixelFormat = .bgra8Unorm_srgb,
    depth: MTLPixelFormat = .depth32Float, constants: MTLFunctionConstantValues? = nil,
    blending: Bool = false, configure: (MTLRenderPipelineDescriptor) -> Void = { _ in }
  ) throws -> MTLRenderPipelineState {
    func function(_ name: String) throws -> MTLFunction {
      guard let f = library.makeFunction(name: name) else { throw Failure.missingFunction(name) }
      return f
    }
    let p = MTLRenderPipelineDescriptor()
    p.vertexFunction = try function(vertex)
    if let fragment {
      if let constants {
        p.fragmentFunction = try library.makeFunction(name: fragment, constantValues: constants)
      } else {
        p.fragmentFunction = try function(fragment)
      }
    }
    let attachment = p.colorAttachments[0]!
    attachment.pixelFormat = color
    p.rasterSampleCount = samples
    p.depthAttachmentPixelFormat = depth
    if blending {
      attachment.isBlendingEnabled = true
      attachment.sourceRGBBlendFactor = .one
      attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
      attachment.sourceAlphaBlendFactor = .one
      attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
    }
    configure(p)
    return try queue.device.makeRenderPipelineState(descriptor: p)
  }
}

public struct ShadowMap {
  public let texture: MTLTexture
  public init(device: MTLDevice, size: Int, format: MTLPixelFormat = .depth32Float) throws {
    guard size > 0 else { throw RenderDevice.Failure.invalidLayout }
    let spec = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: format, width: size, height: size, mipmapped: false)
    spec.storageMode = .private
    spec.usage = [.renderTarget, .shaderRead]
    guard let target = device.makeTexture(descriptor: spec) else { throw RenderDevice.Failure.allocation }
    texture = target
  }
  public func pass() -> MTLRenderPassDescriptor {
    let desc = MTLRenderPassDescriptor()
    desc.depthAttachment.texture = texture
    desc.depthAttachment.loadAction = .clear
    desc.depthAttachment.storeAction = .store
    desc.depthAttachment.clearDepth = 1
    return desc
  }
}
