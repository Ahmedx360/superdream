import MetalKit
import UIKit
import simd

// The handheld and cartridge are part of the console. The optional miniature
// on its LCD comes from the selected game's currently installed graphics.
#if CONSOLE_MODULE
  typealias V2 = SIMD2<Float>
#endif
typealias Mat4 = simd_float4x4
typealias Vec3 = SIMD3<Float>
typealias Vec4 = SIMD4<Float>
func holoTurn(_ a: Float, _ x: Vec3) -> Mat4 { Mat4(simd_quatf(angle: a, axis: x)) }
func holoMove(_ p: Vec3) -> Mat4 {
  var m = matrix_identity_float4x4
  m[3] = Vec4(p, 1)
  return m
}

private struct PageLens {
  var eye: Vec3, look: simd_quatf, zoom: V2, shift: V2  // look: x right, y up, z back
  static let distance: Float = 620, target = Vec3(0, 24, -30)
  static let page: (eye: Vec3, look: simd_quatf) = {
    let e: Float = 44 * .pi / 180
    let back = Vec3(0, sin(e), cos(e))
    let up = cross(back, Vec3(1, 0, 0))
    return (target + back * distance, simd_quatf(simd_float3x3(Vec3(1, 0, 0), up, back)))
  }()
  /// The page: `half` its width and height in millimetres, `middle` what is in its centre.
  init(half: V2, middle: V2) {
    (eye, look) = Self.page
    zoom = Self.distance / half
    shift = -middle / half
  }
  var forward: Vec3 { -look.act(Vec3(0, 0, 1)) }
  func matrix(near: Float, far: Float) -> Mat4 {
    let x = look.act(Vec3(1, 0, 0))
    let y = look.act(Vec3(0, 1, 0))
    let f = forward
    let a = zoom.x * x + shift.x * f
    let b = zoom.y * y + shift.y * f
    let z = far / (far - near)
    return Mat4(rows: [
      Vec4(a, -dot(a, eye)), Vec4(b, -dot(b, eye)), Vec4(f * z, -dot(f, eye) * z - near * z),
      Vec4(f, -dot(f, eye)),
    ])
  }

}

/// Shape of a cartridge.
enum Shell: String {
  case gba
  case gb = "gb_"
  case gbc
  var label: Vec3 { self == .gba ? [18.4, 23.05, 11.75] : [27.6, 21.55, 19.05] }  // middle, half width, half height
  var length: Float { self == .gba ? 35 : 65 }

}

final class HoloStage {
  private struct Page {
    var clip = matrix_identity_float4x4
    var eye = Vec4()
    var tilt = Vec4()
    var life = Vec4()
  }
  private struct CartU { var m: Mat4, plastic, label, a: Vec4 }
  fileprivate struct Run { var draw: SIMD4<UInt32>, first: Int, count: Int }
  private struct Body { var v, i: MTLBuffer, count: Int }

  fileprivate final class World {
    let v: MTLBuffer
    let i: MTLBuffer
    let runs: [Run]
    let paint: [Int: MTLTexture]
    let light: MTLTexture
    var radius: Float = 6.2
    var center: Float = 1.05
    init(
      _ v: MTLBuffer, _ i: MTLBuffer, _ runs: [Run], _ paint: [Int: MTLTexture], _ light: MTLTexture
    ) {
      (self.v, self.i, self.runs, self.paint, self.light) = (v, i, runs, paint, light)
    }
  }
  let device: MTLDevice
  let queue: MTLCommandQueue
  private let less: MTLDepthStencilState
  private let blank: MTLTexture
  private var bodies = [Shell: Body]()
  private var worldPipeline: MTLRenderPipelineState!
  private var cartridgePipeline: MTLRenderPipelineState!
  private var phone: Handheld!
  private var surface: MTLTexture?
  private var depth: MTLTexture?
  private var selected: World?
  private var previousUpdate: Float = -.infinity
  private let gate = DispatchSemaphore(value: 2)
  private(set) var ready = false

  init?(_ device: MTLDevice) {
    guard let queue = device.makeCommandQueue() else { return nil }
    (self.device, self.queue) = (device, queue)
    let d = MTLDepthStencilDescriptor()
    d.depthCompareFunction = .less
    d.isDepthWriteEnabled = true
    let b = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
    guard let state = device.makeDepthStencilState(descriptor: d),
      let empty = device.makeTexture(descriptor: b)
    else { return nil }
    less = state
    blank = empty
    blank.replace(
      region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: [UInt32(0)], bytesPerRow: 4)
  }

  func load() throws {
    guard let lib = device.makeDefaultLibrary() else { throw CocoaError(.fileReadCorruptFile) }
    func pipeline(_ shader: String, _ format: MTLPixelFormat, _ samples: Int) throws
      -> MTLRenderPipelineState
    {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = lib.makeFunction(name: "holo_" + shader + "V")
      d.fragmentFunction = lib.makeFunction(name: "holo_" + shader + "F")
      d.colorAttachments[0].pixelFormat = format
      d.rasterSampleCount = samples
      d.depthAttachmentPixelFormat = .depth32Float
      return try device.makeRenderPipelineState(descriptor: d)
    }
    worldPipeline = try pipeline("pic", .rgba8Unorm, 1)
    cartridgePipeline = try pipeline("cart", .rgba8Unorm_srgb, 4)
    let hardware = Library.hardware
    phone = try Handheld(
      device: device, library: lib, folder: hardware.appendingPathComponent("deck/hand"))
    let a = try Pack(hardware.appendingPathComponent("shelf/stills.bin"))
    for s in [Shell.gba, .gb, .gbc] {
      try a.bytes(s.rawValue) { b in
        guard b.count >= 8 else { throw CocoaError(.fileReadCorruptFile) }
        let nv = Int(b.loadUnaligned(as: UInt32.self))
        let ni = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self))
        guard nv > 0, ni > 0, ni % 3 == 0, 8 + nv * 28 + ni * 4 == b.count,
          let v = device.makeBuffer(length: nv * 28)
        else { throw CocoaError(.fileReadCorruptFile) }
        let p = v.contents()
        let q = b.baseAddress! + 8
        for i in 0..<nv {
          memcpy(p + i * 28, q + i * 12, 12)
          memcpy(p + i * 28 + 12, q + nv * 12 + i * 12, 12)
          memcpy(p + i * 28 + 24, q + nv * 24 + i * 4, 4)
          for axis in 0..<6 {
            let value = p.loadUnaligned(fromByteOffset: i * 28 + axis * 4, as: Float.self)
            guard value.isFinite, abs(value) <= (axis < 3 ? 256 : 1.001) else {
              throw CocoaError(.fileReadCorruptFile)
            }
          }
        }
        for index in 0..<ni
        where q.loadUnaligned(fromByteOffset: nv * 28 + index * 4, as: UInt32.self) >= nv {
          throw CocoaError(.fileReadCorruptFile)
        }
        guard let indices = device.makeBuffer(bytes: q + nv * 28, length: ni * 4) else {
          throw CocoaError(.fileReadCorruptFile)
        }
        bodies[s] = Body(v: v, i: indices, count: ni)
      }
      guard bodies[s] != nil else { throw CocoaError(.fileReadCorruptFile) }
    }
    ready = true
  }

  private func world(_ p: Pack) throws -> World {
    var runs = [Run]()
    var v: MTLBuffer!
    var i: MTLBuffer!
    try p.bytes("town") { b in
      guard b.count >= 12 else { throw CocoaError(.fileReadCorruptFile) }
      func u(_ o: Int) -> Int { Int(b.loadUnaligned(fromByteOffset: o, as: UInt32.self)) }
      let nv = u(0)
      let ni = u(4)
      let nr = u(8)
      let head = 12 + nr * 16
      guard nv > 0, ni > 0, (1...2048).contains(nr), head + nv * 24 + ni * 4 == b.count else {
        throw CocoaError(.fileReadCorruptFile)
      }
      for index in 0..<ni where u(head + nv * 24 + index * 4) >= nv {
        throw CocoaError(.fileReadCorruptFile)
      }
      for r in 0..<nr {
        let o = 12 + r * 16
        let k = UInt32(u(o))
        guard u(o + 8) + u(o + 12) <= ni else { throw CocoaError(.fileReadCorruptFile) }
        runs.append(
          Run(draw: [k & 255, UInt32(u(o + 4)), k >> 8, 0], first: u(o + 8), count: u(o + 12)))
      }
      v = device.makeBuffer(bytes: b.baseAddress! + head, length: nv * 24)
      i = device.makeBuffer(bytes: b.baseAddress! + head + nv * 24, length: ni * 4)
    }
    guard v != nil, i != nil else { throw CocoaError(.fileReadCorruptFile) }
    var paint = [Int: MTLTexture]()
    for r in runs where r.draw.y > 0 {
      paint[Int(r.draw.y)] = try paint[Int(r.draw.y)] ?? p.texture("t\(r.draw.y)", device)
    }
    let w = World(
      v, i, runs, paint, p.items["light"] == nil ? blank : try p.texture("light", device))
    p.bytes("info") { b in
      guard b.count >= 48 else { return }
      let f = (0..<12).map { b.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) }
      guard f.allSatisfy(\.isFinite), f[9] > 0, f[11] > f[10] else { return }

      w.radius = f[9]
      w.center = (f[11] + f[10]) * 0.35
    }
    return w
  }

  private final class Pack {
    struct Item { var format, w, h, layers, levels, offset, length: Int }
    let data: Data
    var items = [String: Item]()
    init(_ url: URL) throws {
      let info = try url.resourceValues(forKeys: [
        .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey,
      ])
      guard info.isRegularFile == true, info.isSymbolicLink == false,
        (info.fileSize ?? .max) <= 64 * 1024 * 1024
      else { throw CocoaError(.fileReadCorruptFile) }
      data = try Data(contentsOf: url, options: .mappedIfSafe)
      try data.withUnsafeBytes { b in
        guard b.count > 8, b.loadUnaligned(as: UInt32.self) == 0x4f4c_4f48 else {
          throw CocoaError(.fileReadCorruptFile)
        }
        let count = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self))
        guard count <= 256, 8 + count * 44 <= b.count else {
          throw CocoaError(.fileReadCorruptFile)
        }
        for i in 0..<count {
          let o = 8 + i * 44
          let name = String(decoding: b[o..<o + 16].prefix { $0 != 0 }, as: UTF8.self)
          let v = (0..<7).map {
            Int(b.loadUnaligned(fromByteOffset: o + 16 + $0 * 4, as: UInt32.self))
          }
          guard items[name] == nil, v[5] >= 8 + count * 44, v[5] + v[6] <= b.count else {
            throw CocoaError(.fileReadCorruptFile)
          }
          items[name] = Item(
            format: v[0], w: v[1], h: v[2], layers: v[3], levels: v[4], offset: v[5], length: v[6])
        }
      }
    }
    func bytes(_ name: String, _ body: (UnsafeRawBufferPointer) throws -> Void) rethrows {
      guard let i = items[name] else { return }
      try data.withUnsafeBytes {
        try body(UnsafeRawBufferPointer(rebasing: $0[i.offset..<i.offset + i.length]))
      }
    }
    func texture(_ name: String, _ device: MTLDevice) throws -> MTLTexture {
      guard let i = items[name] else { throw CocoaError(.fileReadCorruptFile) }
      let wide = i.format == 5 || i.format == 8 || i.format == 10
      let side = wide ? 8 : 4
      guard [4, 5, 6, 7, 8, 10].contains(i.format), (1...4096).contains(i.w),
        (1...4096).contains(i.h),
        i.layers == (name.hasSuffix("-own") ? 4 : 1),
        i.levels > 0 && i.levels <= Int.bitWidth - max(i.w, i.h).leadingZeroBitCount
      else { throw CocoaError(.fileReadCorruptFile) }
      var total = 0
      for level in 0..<i.levels {
        let row = (max(1, i.w >> level) + side - 1) / side
        total += row * ((max(1, i.h >> level) + side - 1) / side) * 16 * i.layers
      }
      guard total == i.length else { throw CocoaError(.fileReadCorruptFile) }
      let format: MTLPixelFormat =
        i.format == 6
        ? .astc_4x4_srgb : i.format == 10 ? .astc_8x8_srgb : wide ? .astc_8x8_ldr : .astc_4x4_ldr
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: format, width: i.w, height: i.h, mipmapped: false)
      d.mipmapLevelCount = i.levels
      if name.hasSuffix("-own") { (d.textureType, d.arrayLength) = (.type2DArray, i.layers) }
      guard let t = device.makeTexture(descriptor: d) else {
        throw CocoaError(.fileReadCorruptFile)
      }
      bytes(name) { b in
        var o = 0
        for layer in 0..<i.layers {
          for level in 0..<i.levels {
            let w = max(1, i.w >> level)
            let h = max(1, i.h >> level)
            let row = (w + side - 1) / side * 16
            let all = row * ((h + side - 1) / side)
            t.replace(
              region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: level, slice: layer,
              withBytes: b.baseAddress! + o, bytesPerRow: row, bytesPerImage: all)
            o += all
          }
        }
      }
      return t
    }
  }

  /// Generate only the active miniature. The controller owns the revision and
  /// checks it again on completion, so an old pack cannot replace a newer one.
  final class Picture {
    fileprivate let model: World
    fileprivate init(_ model: World) { self.model = model }
  }
  func picture(_ archive: URL) throws -> Picture {
    try Picture(world(Pack(archive)))
  }
  @MainActor func show(_ picture: Picture?) {
    selected = picture?.model
    previousUpdate = -.infinity
  }

  /// The LCD uses the same packed lighting and surface types as the original
  /// miniature. It needs one colour buffer and one transient depth attachment.
  private func display(_ model: World, _ command: MTLCommandBuffer, _ time: Float) -> MTLTexture? {
    let w = 864
    let h = 576
    if surface == nil || depth == nil {
      let desc = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
      desc.usage = [.shaderRead, .renderTarget]
      desc.storageMode = .private
      surface = device.makeTexture(descriptor: desc)
      desc.pixelFormat = .depth32Float
      desc.usage = .renderTarget
      desc.storageMode = .memoryless
      depth = device.makeTexture(descriptor: desc)
    }
    guard let surface, let depth else { return nil }
    if time >= previousUpdate, time - previousUpdate < 1.0 / 26 { return surface }
    previousUpdate = time
    let azimuth = 0.095 + 0.18 * sin(time * 0.245)
    let altitude = 0.71 + 0.026 * sin(time * 0.39)
    let back = Vec3(sin(azimuth) * cos(altitude), sin(altitude), cos(azimuth) * cos(altitude))
    let right = normalize(cross(Vec3(0, 1, 0), back))
    let center = Vec3(0, model.center, 0.2)
    let wide = model.radius * 0.96
    let distance = wide * 3.0
    var lens = PageLens(half: V2(wide, wide / 1.5), middle: .zero)
    lens.eye = center + distance * back
    lens.zoom *= distance / PageLens.distance
    lens.look = simd_quatf(simd_float3x3(right, cross(back, right), back))
    var page = Page()
    page.clip = lens.matrix(near: 0.1, far: distance * 3)
    page.eye = Vec4(lens.eye, 1)
    page.life = Vec4(time, 1, 0.6, 1)
    pass(command, [surface], depth, clear: MTLClearColorMake(0.36, 0.66, 0.81, 1)) { e in
      e.setRenderPipelineState(worldPipeline)
      e.setDepthStencilState(less)
      e.setVertexBuffer(model.v, offset: 0, index: 0)
      e.setVertexBytes(&page, length: MemoryLayout<Page>.stride, index: 1)
      e.setFragmentBytes(&page, length: MemoryLayout<Page>.stride, index: 1)
      e.setFragmentTexture(model.light, index: 1)
      for r in model.runs {
        var d = r.draw
        e.setVertexBytes(&d, length: 16, index: 2)
        e.setFragmentBytes(&d, length: 16, index: 2)
        e.setFragmentTexture(model.paint[Int(d.y)] ?? blank, index: 0)
        e.drawIndexedPrimitives(
          type: .triangle, indexCount: r.count, indexType: .uint32,
          indexBuffer: model.i, indexBufferOffset: r.first * 4)
      }
    }
    return surface
  }

  struct Pose {
    var frame: CGRect
    var yaw: Float = 0
    var pitch: Float = 0
    var lift: Float = 0
    var slide: Float = 0
    var press: Float = 0
    var time: Float = 0
  }

  @MainActor @discardableResult func draw(
    _ pose: Pose, in layer: CAMetalLayer, display idle: MTLTexture?, card: MTLTexture?
  ) -> Bool {
    guard ready, !pose.frame.isEmpty, gate.wait(timeout: .now()) == .success else { return false }
    guard let target = layer.nextDrawable(), let b = queue.makeCommandBuffer() else {
      gate.signal()
      return false
    }
    b.addCompletedHandler { [gate] _ in gate.signal() }
    let visible = cos(pose.yaw) > -0.1
    let image = visible ? selected.flatMap { display($0, b, pose.time) } ?? idle : nil
    let scale = layer.drawableSize.width / max(layer.bounds.width, 1)
    let box = pose.frame.applying(CGAffineTransform(scaleX: scale, y: scale))
    phone.encode(
      b, into: target.texture, frame: box, yaw: pose.yaw, pitch: pose.pitch,
      display: image, card: card, lift: pose.lift, slide: pose.slide, press: pose.press,
      time: pose.time)
    b.present(target)
    b.commit()
    return true
  }

  private func pass(
    _ b: MTLCommandBuffer, _ c: [MTLTexture], _ z: MTLTexture? = nil, load: Bool = false,
    into: MTLTexture? = nil, clear: MTLClearColor = MTLClearColor(), size: SIMD2<Int>? = nil,
    _ go: (MTLRenderCommandEncoder) -> Void
  ) {
    let d = MTLRenderPassDescriptor()
    for (i, t) in c.enumerated() {
      let a = d.colorAttachments[i]!
      (a.texture, a.loadAction, a.storeAction) = (t, load ? .load : .clear, .store)
      a.clearColor = i == 1 ? MTLClearColorMake(1e4, 0, 0, 0) : clear
    }
    if let z {
      (d.depthAttachment.texture, d.depthAttachment.loadAction, d.depthAttachment.storeAction) = (
        z, .clear, .dontCare
      )
    }
    if let into {
      (d.colorAttachments[0].resolveTexture, d.colorAttachments[0].storeAction) = (
        into, .multisampleResolve
      )
    }
    guard let e = b.makeRenderCommandEncoder(descriptor: d) else { return }
    if let size {
      e.setViewport(
        MTLViewport(
          originX: 0, originY: 0, width: Double(size.x), height: Double(size.y), znear: 0, zfar: 1))
    }
    go(e)
    e.endEncoding()
  }

}

extension HoloStage {
  @MainActor func cartridgePortrait(_ item: Cartridge, archive: URL?, supportsEnhancements: Bool)
    async -> UIImage?
  {
    guard
      let image = await cartridge(
        item, archive: archive, enhanced: supportsEnhancements, flat: false)
    else { return nil }
    let w = image.width
    let h = image.height
    guard
      let pixels = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 4 * w,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
      let bytes = pixels.data
    else { return nil }
    image.getBytes(bytes, bytesPerRow: 4 * w, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    return pixels.makeImage().map { UIImage(cgImage: $0) }
  }

  /// The tilted receipt and straight cartridge use the very same mesh and
  /// printing. Only the receipt needs to leave the GPU.
  @MainActor func cartridge(_ item: Cartridge, archive: URL?, enhanced: Bool, flat: Bool) async
    -> MTLTexture?
  {
    let shell = Cartridges.shell(item)
    guard ready, let body = bodies[shell] else { return nil }
    let picture = await Task.detached(priority: .userInitiated) {
      guard let archive, let pack = try? Pack(archive) else { return nil as CGImage? }
      var label: CGImage?
      pack.bytes("label") { label = UIImage(data: Data($0))?.cgImage }
      return label
    }.value
    guard !Task.isCancelled else { return nil }
    let (art, ink) = Cartridges.label(item, picture: picture, device, queue)

    let plastic: Vec3 = enhanced ? [0.012, 0.38, 0.25] : Cartridges.plastic(item)
    return await Task.detached(priority: .userInitiated) { [self] () -> MTLTexture? in
      let w = 680
      let h = shell == .gba ? 460 : 760
      func surface(_ format: MTLPixelFormat, samples: Int) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(
          pixelFormat: format, width: w, height: h, mipmapped: false)
        d.usage = samples == 1 ? [.renderTarget, .shaderRead, .pixelFormatView] : .renderTarget
        if samples > 1 {
          d.textureType = .type2DMultisample
          d.sampleCount = samples
          d.storageMode = .memoryless
        }
        return device.makeTexture(descriptor: d)
      }

      guard let b = queue.makeCommandBuffer(),
        let image = surface(.rgba8Unorm_srgb, samples: 1),
        let color = surface(.rgba8Unorm_srgb, samples: 4),
        let depth = surface(.depth32Float, samples: 4),
        let mould = Cartridges.mould(shell, device, queue), let art
      else { return nil }
      let lens = PageLens(half: [34, Float(h) / 20], middle: .zero)
      let rotation =
        flat
        ? matrix_identity_float4x4
        : holoTurn(-0.065, [0, 0, 1]) * holoTurn(-0.18, [1, 0, 0]) * holoTurn(-0.23, [0, 1, 0])
      let at =
        holoMove(PageLens.target) * Mat4(lens.look) * rotation
        * holoMove([0, -shell.length / 2, 0])
      var cart = CartU(
        m: at, plastic: Vec4(plastic, 0),
        label: Vec4(shell.label, shell == .gba ? 32.95 : 56.6),
        a: [0, ink == nil ? 0 : 1, 2.9, 3.4])
      var page = Page()
      page.clip = lens.matrix(near: 300, far: 1300)
      page.eye = Vec4(lens.eye, 1)
      pass(b, [color], depth, into: image) { e in
        e.setRenderPipelineState(cartridgePipeline)
        e.setDepthStencilState(less)
        e.setVertexBuffer(body.v, offset: 0, index: 0)
        e.setVertexBytes(&page, length: MemoryLayout<Page>.stride, index: 1)
        e.setFragmentBytes(&page, length: MemoryLayout<Page>.stride, index: 1)
        e.setVertexBytes(&cart, length: MemoryLayout<CartU>.stride, index: 2)
        e.setFragmentBytes(&cart, length: MemoryLayout<CartU>.stride, index: 2)
        for (i, t) in [art, ink ?? blank, mould].enumerated() {
          e.setFragmentTexture(t, index: i)
        }
        e.drawIndexedPrimitives(
          type: .triangle, indexCount: body.count, indexType: .uint32,
          indexBuffer: body.i, indexBufferOffset: 0)
      }
      b.commit()
      await b.completed()

      guard b.status == .completed else { return nil }
      return flat ? image.makeTextureView(pixelFormat: .rgba8Unorm) : image
    }.value
  }
}
