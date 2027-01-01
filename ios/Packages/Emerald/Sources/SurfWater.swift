import Metal
import simd

/// The numbers Surf.metal works with. The same order as `struct Surf` there.
struct WaterState {
  var clip = matrix_identity_float4x4, back = matrix_identity_float4x4, sun = matrix_identity_float4x4
  var eye = V4.zero, user = V4.zero, target = V4.zero, forward = V4.zero, near = V4.zero
  var wave = V4.zero       // s of the crest, height, key, how much of it there is
  var wave2 = V4.zero      // throw of the lip, foam, light through it, half width
  var flood = V4.zero      // 1 gathers at the user, 2 spreads from the blow; front, level, wet stone
  var burst = V4(-1, 1, 0, 0)  // seconds, strength, s, rainbow
  var grade = V4(1, 1, 1, 0)
  var glass = V4.zero      // water over the lens, white, hanging drops, mist
  var size = V4.zero
  var more = V4.zero       // rain, steam off the target, reach of the shadow, free
  var glare = V4.zero      // the sun behind the crest: place on screen, strength
  var jet = V4.zero        // water leaping in from the falls: how far its head and its tail have come
}

/// Water for any move: give it a state each frame.
final class SurfWater {
  private let queue: MTLDevice
  private let base, wave, flood, crown, drop, glass, jet: MTLRenderPipelineState
  private let write, test, off: MTLDepthStencilState
  private let sheet: MTLTexture, sheetMaker: MTLComputePipelineState
  private var made = false
  private var copy: MTLTexture?, color: MTLTexture?, depth: MTLTexture?
  private let samples: Int
  private let waveGrid = SIMD2<UInt32>(120, 220), floodGrid = SIMD2<UInt32>(70, 160), crownGrid = SIMD2<UInt32>(20, 160)
  private let waveMesh, floodMesh, crownMesh: MTLBuffer

  init?(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) {
    queue = device
    self.samples = samples
    func pipe(_ v: String, _ f: String, blend: Bool = true) -> MTLRenderPipelineState? {
      let p = MTLRenderPipelineDescriptor()
      p.vertexFunction = library.makeFunction(name: v)
      p.fragmentFunction = library.makeFunction(name: f)
      p.rasterSampleCount = samples
      p.depthAttachmentPixelFormat = .depth32Float
      let c = p.colorAttachments[0]!
      c.pixelFormat = .bgra8Unorm_srgb
      if blend {
        // Alpha of the picture is the creatures' matte. Water covers it.
        c.isBlendingEnabled = true
        (c.sourceRGBBlendFactor, c.destinationRGBBlendFactor) = (.one, .oneMinusSourceAlpha)
        (c.sourceAlphaBlendFactor, c.destinationAlphaBlendFactor) = (.zero, .oneMinusSourceAlpha)
      }
      return try? device.makeRenderPipelineState(descriptor: p)
    }
    guard let a = pipe("surfPane", "surfScene", blend: false), let b = pipe("surfWave", "surfWaveInk"),
      let c = pipe("surfFlood", "surfFloodInk"), let d = pipe("surfCrown", "surfCrownInk"),
      let e = pipe("surfDrop", "surfDropInk"), let g = pipe("surfPane", "surfGlass"), let j = pipe("surfJet", "surfJetInk"),
      let k = library.makeFunction(name: "surfSheet"), let maker = try? device.makeComputePipelineState(function: k)
    else { return nil }
    (base, wave, flood, crown, drop, glass, jet, sheetMaker) = (a, b, c, d, e, g, j, maker)
    func state(_ f: MTLCompareFunction, _ w: Bool) -> MTLDepthStencilState {
      let d = MTLDepthStencilDescriptor()
      (d.depthCompareFunction, d.isDepthWriteEnabled) = (f, w)
      return device.makeDepthStencilState(descriptor: d)!
    }
    (write, test, off) = (state(.lessEqual, true), state(.lessEqual, false), state(.always, true))
    let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 512, height: 512, mipmapped: true)
    (t.usage, t.storageMode) = ([.shaderRead, .shaderWrite], .private)
    func mesh(_ g: SIMD2<UInt32>) -> MTLBuffer? {
      var list = [UInt32]()
      for y in 0..<g.y { for x in 0..<g.x {
        let i = y * (g.x + 1) + x, j = i + g.x + 1
        list += [i, i + 1, j, j, i + 1, j + 1]
      } }
      return device.makeBuffer(bytes: list, length: list.count * 4)
    }
    guard let s = device.makeTexture(descriptor: t), let m = mesh(waveGrid), let n = mesh(floodGrid), let o = mesh(crownGrid) else { return nil }
    (sheet, waveMesh, floodMesh, crownMesh) = (s, m, n, o)
  }
  /// The full-size textures go when the move is over.
  func rest() { (copy, color, depth) = (nil, nil, nil) }

  private func fit(_ picture: MTLTexture) -> Bool {
    if let copy, copy.width == picture.width, copy.height == picture.height { return true }
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: picture.width, height: picture.height, mipmapped: false)
    (d.usage, d.storageMode) = (.shaderRead, .private)
    copy = queue.makeTexture(descriptor: d)
    guard samples > 1 else { return copy != nil }
    (d.textureType, d.sampleCount, d.usage, d.storageMode) = (.type2DMultisample, samples, .renderTarget, .memoryless)
    color = queue.makeTexture(descriptor: d)
    d.pixelFormat = .depth32Float
    depth = queue.makeTexture(descriptor: d)
    return copy != nil && color != nil && depth != nil
  }

  func draw(_ cb: MTLCommandBuffer, _ picture: MTLTexture, _ depths: MTLTexture, _ now: WaterState) {
    let under = now.jet.z > 0
    guard samples > 1, fit(picture), let copy, let color, let depth else { return }
    if !made, let e = cb.makeComputeCommandEncoder() {
      e.setComputePipelineState(sheetMaker)
      e.setTexture(sheet, index: 0)
      e.dispatchThreadgroups(MTLSize(width: 64, height: 64, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1))
      e.endEncoding()
    }
    guard let b = cb.makeBlitCommandEncoder() else { return }
    if !made { b.generateMipmaps(for: sheet); made = true }
    b.copy(from: picture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: picture.width, height: picture.height, depth: 1),
           to: copy, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
    b.endEncoding()
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = color
    pass.colorAttachments[0].resolveTexture = picture
    pass.colorAttachments[0].loadAction = .dontCare
    pass.colorAttachments[0].storeAction = .multisampleResolve
    pass.depthAttachment.texture = depth
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.storeAction = .dontCare
    guard let e = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
    var s = now
    let w = Float(picture.width), h = Float(picture.height)
    s.size = V4(w, h, 1 / w, 1 / h)
    let bytes = MemoryLayout<WaterState>.stride
    e.setVertexBytes(&s, length: bytes, index: 0)
    e.setFragmentBytes(&s, length: bytes, index: 0)
    for (i, t) in [copy, depths, sheet].enumerated() { e.setFragmentTexture(t, index: i) }
    e.setCullMode(.none)
    e.setDepthStencilState(off)
    e.setRenderPipelineState(base)
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    func grid(_ state: MTLRenderPipelineState, _ size: SIMD2<UInt32>, _ mesh: MTLBuffer, _ layers: Int = 1) {
      var size = size
      e.setRenderPipelineState(state)
      e.setVertexBytes(&size, length: 8, index: 1)
      e.drawIndexedPrimitives(type: .triangle, indexCount: Int(size.x * size.y) * 6, indexType: .uint32, indexBuffer: mesh, indexBufferOffset: 0, instanceCount: layers)
    }
    func drops(_ kind: Float, _ amount: Float, _ count: Int) {
      guard amount > 0.004 else { return }
      var set = V4(kind, amount, Float(count), 0)
      e.setRenderPipelineState(drop)
      e.setVertexBytes(&set, length: 16, index: 1)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: count)
    }
    if under {
      e.setDepthStencilState(test)
      drops(8, 1, 700)
      return e.endEncoding()
    }
    e.setDepthStencilState(write)
    if s.flood.x > 0, s.flood.z > 0.002 { grid(flood, floodGrid, floodMesh) }
    if s.wave.w > 0.01, s.wave.y > 0.02 { grid(wave, waveGrid, waveMesh) }
    if s.jet.x > 0, s.jet.y < 1 { grid(jet, crownGrid, crownMesh, 7) }
    e.setDepthStencilState(test)
    if s.burst.x >= 0, s.burst.x < 1.2 { grid(crown, crownGrid, crownMesh, 3) }
    if s.jet.x > 0, s.jet.y < 1 { drops(7, 1, 900) }
    if s.wave.w > 0.01 { drops(0, s.wave.w, 4200); drops(5, s.wave.w * smooth(s.wave.z, 0.5, 1.1), 90) }
    if s.burst.x >= 0, s.burst.x < 2.2 { drops(1, 1, 2200); drops(2, 1, 46) }
    if s.wave.w > 0.01 { drops(3, s.glass.z, 320) }
    if s.glare.w > 0.01 { drops(9, 1, 420); drops(10, 1, 34) }
    drops(4, s.more.x, 700)
    drops(6, s.more.y, 26)
    if s.glass.x > 0 || s.glass.y > 0 {
      e.setDepthStencilState(off)
      e.setRenderPipelineState(glass)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
    e.endEncoding()
  }
}
