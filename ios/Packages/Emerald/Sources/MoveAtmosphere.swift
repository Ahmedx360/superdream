import Metal
import simd

/// A region in the arena. The size and the motion are chosen by the move,
/// in the same units as the character poses and the battle camera.
struct MoveVolume {
  enum Medium: Int { case ash, frost, gravity, plasma }
  let medium: Medium
  let origin, destination, center: V3
  let radius, gain: Float

  var isFinite: Bool {
    [origin, destination, center].allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }
      && gain.isFinite && radius.isFinite && radius > 0 && gain >= 0 && gain <= 1
  }

  var active: Bool { gain > 0.001 && isFinite }
}

/// All moves share the flow field, the work textures and the compositor.
/// No textures are read back. The three passes follow the same command
/// queue as the main scene and are safe with multiple frames in flight.
final class MoveAtmosphere {
  private struct Data {
    let inverse: simd_float4x4
    let eye, origin, destination, center, direction, time: V4
  }

  private let field: MTLComputePipelineState
  private let media: MTLRenderPipelineState
  private let composite: MTLRenderPipelineState
  private var flow: MTLTexture?
  private var layers: (source: MTLTexture, light: MTLTexture, bend: MTLTexture)?

  init?(_ device: MTLDevice, _ library: MTLLibrary) {
    func pipeline(_ name: String, _ format: MTLPixelFormat, second: Bool) -> MTLRenderPipelineState?
    {
      let p = MTLRenderPipelineDescriptor()
      p.vertexFunction = library.makeFunction(name: "atmosphereTriangle")
      p.fragmentFunction = library.makeFunction(name: name)
      p.colorAttachments[0].pixelFormat = format
      if second { p.colorAttachments[1].pixelFormat = .rgba16Float }
      return try? device.makeRenderPipelineState(descriptor: p)
    }
    guard let f = library.makeFunction(name: "atmosphereFlow"),
      let field = try? device.makeComputePipelineState(function: f),
      let media = pipeline("atmosphereTrace", .rgba16Float, second: true),
      let composite = pipeline("atmosphereBlend", .bgra8Unorm_srgb, second: false)
    else { return nil }
    self.field = field
    self.media = media
    self.composite = composite
  }

  private func bake(_ cb: MTLCommandBuffer) -> MTLTexture? {
    if let flow { return flow }
    let size = 96
    let d = MTLTextureDescriptor()
    d.textureType = .type3D
    d.pixelFormat = .rgba8Unorm
    d.width = size
    d.height = size
    d.depth = size
    d.usage = [.shaderWrite, .shaderRead]
    d.storageMode = .private
    guard let volume = cb.device.makeTexture(descriptor: d),
      let e = cb.makeComputeCommandEncoder()
    else { return nil }
    e.label = "Build periodic wind field"
    e.setComputePipelineState(field)
    e.setTexture(volume, index: 0)
    e.dispatchThreadgroups(
      MTLSize(width: size / 8, height: size / 4, depth: size / 4),
      threadsPerThreadgroup: MTLSize(width: 8, height: 4, depth: 4))
    e.endEncoding()
    flow = volume
    return volume
  }

  func render(
    _ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture,
    _ v: MoveVolume, _ cue: Cue, _ court: Court, _ view: TakeView,
    ice: Bool, crystals: (MTLRenderCommandEncoder) -> Void
  ) {
    guard v.active, let noise = bake(cb) else { return }
    if layers?.source.width != picture.width || layers?.source.height != picture.height {
      let shape = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: picture.pixelFormat, width: picture.width, height: picture.height,
        mipmapped: false)
      shape.storageMode = .private
      shape.usage = [.renderTarget, .shaderRead]
      guard let copy = cb.device.makeTexture(descriptor: shape) else { return }
      // Resolve the light at roughly half resolution and preserve surface
      // depth separately. Fine geometry stays at display resolution.
      let ratio = min(0.58, 800 / Float(max(shape.width, shape.height)))
      shape.width = max(1, Int(Float(shape.width) * ratio))
      shape.height = max(1, Int(Float(shape.height) * ratio))
      shape.pixelFormat = .rgba16Float
      shape.usage = [.renderTarget, .shaderRead]
      guard let light = cb.device.makeTexture(descriptor: shape),
        let bend = cb.device.makeTexture(descriptor: shape)
      else { return }
      layers = (copy, light, bend)
    }
    guard let layers else { return }
    let axis = v.destination - v.origin
    let span = max(length(axis), 0.0001)
    var data = Data(
      inverse: view.clip.inverse,
      eye: V4(view.eye, Float(v.medium.rawValue)),
      origin: V4(v.origin, court.crown(.user)),
      destination: V4(v.destination, court.crown(.target)),
      center: V4(v.center, v.radius),
      direction: V4(axis / span, span),
      time: V4(cue.hit, cue.t, v.gain, cue.landed ? 1 : 0))
    guard let blit = cb.makeBlitCommandEncoder() else { return }
    blit.copy(
      from: picture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
      sourceSize: MTLSize(width: picture.width, height: picture.height, depth: 1),
      to: layers.source, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
    blit.endEncoding()
    if ice {
      // Refract the resolved arena into the copy. Write the actual facets
      // into its depth so only the wind in front of the ice obscures it.
      let r = MTLRenderPassDescriptor()
      r.colorAttachments[0].texture = layers.source
      r.colorAttachments[0].loadAction = .load
      r.colorAttachments[0].storeAction = .store
      r.depthAttachment.texture = depth
      r.depthAttachment.loadAction = .load
      r.depthAttachment.storeAction = .store
      guard let e = cb.makeRenderCommandEncoder(descriptor: r) else { return }
      e.label = "Ice refraction"
      e.setFragmentTexture(picture, index: 0)
      crystals(e)
      e.endEncoding()
    }

    func draw(
      _ pass: MTLRenderPipelineState, _ target: MTLTexture, _ extra: MTLTexture?,
      _ textures: [MTLTexture], _ label: String
    ) {
      let render = MTLRenderPassDescriptor()
      for (i, texture) in [target, extra].enumerated() where texture != nil {
        let c = render.colorAttachments[i]!
        c.texture = texture
        c.loadAction = .dontCare
        c.storeAction = .store
      }
      guard let e = cb.makeRenderCommandEncoder(descriptor: render) else { return }
      e.label = label
      e.setRenderPipelineState(pass)
      e.setFragmentBytes(&data, length: MemoryLayout<Data>.stride, index: 0)
      for (i, texture) in textures.enumerated() { e.setFragmentTexture(texture, index: i) }
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.endEncoding()
    }
    draw(media, layers.light, layers.bend, [depth, noise], "Light through the arena")
    draw(
      composite, picture, nil, [layers.source, layers.light, layers.bend, depth],
      "Resolve light against the actors")
  }
}
