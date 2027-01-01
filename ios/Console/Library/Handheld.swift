import CoreGraphics
import Foundation
import ImageIO
import Metal
import simd

/// The handheld's photographs are projections in 466 × 678 deck points. The mesh
/// uses that same coordinate system, including the original lens perspective.
/// The uploaded mesh and photos are immutable after construction. A lock
/// protects the only mutable state, the drawable-size attachment cache.
final class Handheld: @unchecked Sendable {
  private enum Failure: Error {
    case image(String)
    case resource
  }

  private let pipeline: MTLRenderPipelineState
  private let depth: MTLDepthStencilState
  private let vertices, indices: MTLBuffer
  private let fixedCount, totalCount, samples: Int
  private let front, rear, pocket, pressed: MTLTexture
  private let lock = NSLock()
  private typealias Attachments = (color: MTLTexture?, depth: MTLTexture)
  private var cached: Attachments?

  init(device: MTLDevice, library: MTLLibrary, folder: URL) throws {
    let desc = MTLRenderPipelineDescriptor()
    desc.label = "Handheld"
    desc.vertexFunction = library.makeFunction(name: "handheldVertex")
    desc.fragmentFunction = library.makeFunction(name: "handheldFragment")
    desc.colorAttachments[0].pixelFormat = .bgra8Unorm
    desc.colorAttachments[0].isBlendingEnabled = true
    desc.colorAttachments[0].sourceRGBBlendFactor = .one
    desc.colorAttachments[0].sourceAlphaBlendFactor = .one
    desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
    desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
    desc.depthAttachmentPixelFormat = .depth32Float
    samples = device.supportsTextureSampleCount(4) ? 4 : 1
    desc.rasterSampleCount = samples
    pipeline = try device.makeRenderPipelineState(descriptor: desc)
    let z = MTLDepthStencilDescriptor()
    z.depthCompareFunction = .less
    z.isDepthWriteEnabled = true
    let mesh = HandMesh()
    guard let depth = device.makeDepthStencilState(descriptor: z),
      let v = device.makeBuffer(
        bytes: mesh.vertices,
        length: mesh.vertices.count * MemoryLayout<HandMesh.Vertex>.stride, options: []),
      let i = device.makeBuffer(
        bytes: mesh.indices,
        length: mesh.indices.count * MemoryLayout<UInt16>.stride, options: [])
    else { throw Failure.resource }
    self.depth = depth
    vertices = v
    indices = i
    fixedCount = mesh.fixedCount
    totalCount = mesh.indices.count

    // ImageIO converts the HEIC plates once, on the loading queue. All textures
    // use top-left, premultiplied, sRGB-encoded bytes, with no second sRGB decode.
    func photo(_ file: String, crop: CGRect? = nil) throws -> MTLTexture {
      let url = folder.appendingPathComponent(file)
      guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
      else { throw Failure.image(file) }
      let cut: CGImage
      if let crop {
        let scale = CGFloat(image.width) / 466
        guard let piece = image.cropping(to: crop.applying(.init(scaleX: scale, y: scale)))
        else { throw Failure.image(file) }
        cut = piece
      } else {
        cut = image
      }
      let w = cut.width
      let h = cut.height
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: true)
      d.usage = .shaderRead
      guard let color = CGColorSpace(name: CGColorSpace.sRGB),
        let canvas = CGContext(
          data: nil, width: w, height: h, bitsPerComponent: 8,
          bytesPerRow: 4 * w, space: color, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
        let bytes = canvas.data, let texture = device.makeTexture(descriptor: d)
      else { throw Failure.image(file) }
      canvas.draw(cut, in: CGRect(x: 0, y: 0, width: w, height: h))
      texture.replace(
        region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0,
        withBytes: bytes, bytesPerRow: canvas.bytesPerRow)
      texture.label = file
      return texture
    }
    front = try photo("rest.heic")
    rear = try photo("rear.heic")
    pocket = try photo("pocket.png", crop: CGRect(x: 96, y: 138, width: 274, height: 80))
    pressed = try photo("a.heic")
    guard let queue = device.makeCommandQueue(), let command = queue.makeCommandBuffer(),
      let blit = command.makeBlitCommandEncoder()
    else { throw Failure.resource }
    for plate in [front, rear, pocket, pressed] {
      blit.generateMipmaps(for: plate)
    }
    blit.endEncoding()
    command.commit()
    command.waitUntilCompleted()
    guard command.status == .completed else { throw Failure.resource }
  }

  // Both targets live only in tile memory on a phone. Reusing the descriptors'
  // textures also avoids allocating new private buffers each frame in Simulator.
  private func attachments(for target: MTLTexture) -> Attachments? {
    let w = target.width
    let h = target.height
    lock.lock()
    defer { lock.unlock() }
    if let cached, cached.depth.width == w && cached.depth.height == h { return cached }
    func attachment(_ format: MTLPixelFormat) -> MTLTexture? {
      let desc = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: format, width: w, height: h, mipmapped: false)
      desc.usage = .renderTarget
      desc.textureType = samples > 1 ? .type2DMultisample : .type2D
      desc.sampleCount = samples
      #if targetEnvironment(simulator)
        desc.storageMode = .private
      #else
        desc.storageMode = .memoryless
      #endif
      return target.device.makeTexture(descriptor: desc)
    }
    guard let depth = attachment(.depth32Float) else { return nil }
    let msaa = samples > 1 ? attachment(.bgra8Unorm) : nil
    guard samples == 1 || msaa != nil else { return nil }
    cached = (msaa, depth)
    return cached
  }

  /// Frame is the complete front, measured in target pixels. A large or
  /// offscreen frame zooms through the same projection as the full console.
  func encode(
    _ command: MTLCommandBuffer, into target: MTLTexture, frame: CGRect,
    yaw: Float, pitch: Float, display: MTLTexture?, card: MTLTexture?,
    lift: Float, slide: Float, press: Float, time: Float
  ) {
    let w = target.width
    let h = target.height
    guard let surfaces = attachments(for: target) else { return }
    let pass = MTLRenderPassDescriptor()
    let color = pass.colorAttachments[0]!
    if let surface = surfaces.color {
      color.texture = surface
      color.resolveTexture = target
      color.storeAction = .multisampleResolve
    } else {
      color.texture = target
      color.storeAction = .store
    }
    color.loadAction = .clear
    color.clearColor = MTLClearColorMake(0, 0, 0, 0)
    pass.depthAttachment.texture = surfaces.depth
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.storeAction = .dontCare
    pass.depthAttachment.clearDepth = 1
    guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
    let cardHeight = card.map { (260 * Float($0.height) / Float($0.width)).rounded() } ?? 176
    var uniforms = Uniforms(
      frame: [
        2 * Float(frame.midX) / Float(w) - 1, 1 - 2 * Float(frame.midY) / Float(h),
        2 * Float(frame.width) / (466 * Float(w)), -2 * Float(frame.height) / (678 * Float(h)),
      ],
      turn: [cos(yaw), sin(yaw), cos(pitch), sin(pitch)],
      motion: [lift, slide, min(1, max(0, press)), time],
      present: [display == nil ? 0 : 1, card == nil ? 0 : 1, cardHeight, 0])
    encoder.label = "Handheld"
    encoder.setRenderPipelineState(pipeline)
    encoder.setDepthStencilState(depth)
    encoder.setVertexBuffer(vertices, offset: 0, index: 0)
    encoder.setVertexTexture(card ?? rear, index: 0)
    let length = MemoryLayout<Uniforms>.stride
    encoder.setVertexBytes(&uniforms, length: length, index: 1)
    encoder.setFragmentBytes(&uniforms, length: length, index: 1)
    for (index, texture) in [front, rear, pocket, pressed, display ?? front, card ?? rear]
      .enumerated()
    {
      encoder.setFragmentTexture(texture, index: index)
    }
    encoder.drawIndexedPrimitives(
      type: .triangle, indexCount: card == nil ? fixedCount : totalCount,
      indexType: .uint16, indexBuffer: indices, indexBufferOffset: 0)
    encoder.endEncoding()
  }

  private struct Uniforms {
    var frame, turn, motion, present: SIMD4<Float>
  }
}

/// Loft the original rounded profiles, including the case seam, clear lenses,
/// plunger skirts, tray and notched pocket. X and Y are measured on the photo.
private final class HandMesh {
  typealias Point = SIMD2<Float>
  struct Vertex {
    var point, normal: SIMD4<Float>
  }
  private(set) var vertices: [Vertex] = []
  private(set) var indices: [UInt16] = []
  private(set) var fixedCount = 0

  private enum Surface: Int {
    case front, back, wall, screen, key, lens, rearDetail, pocket, cart, cartEdge, rib
    var sign: Float {
      switch self {
      case .back, .rearDetail, .pocket, .cart, .cartEdge: return -1
      default: return 1
      }
    }
  }

  private struct Edge {
    var p, n: Point
  }

  private func box(_ x: Float, _ y: Float, _ w: Float, _ h: Float, _ r: Float, _ count: Int = 10)
    -> [Edge]
  {
    var edges: [Edge] = []
    for corner in 0..<4 {
      let dx: Float = (corner == 0 || corner == 3) ? 1 : -1
      let dy: Float = corner < 2 ? 1 : -1
      let center = Point(x + dx * (w / 2 - r), y + dy * (h / 2 - r))
      for j in 0...count {
        let angle = (Float(corner) + Float(j) / Float(count)) * (.pi / 2)
        let normal = Point(cos(angle), sin(angle))
        edges.append(Edge(p: center + r * normal, n: normal))
      }
    }
    return edges
  }

  private func circle(_ x: Float, _ y: Float, _ r: Float) -> [Edge] {
    (0..<64).map {
      let a = Float($0) * (.pi / 32)
      let n = Point(cos(a), sin(a))
      return Edge(p: Point(x, y) + r * n, n: n)
    }
  }

  private func cross() -> [Edge] {
    var edges: [Edge] = []
    for side in 0..<4 {
      let spin = Float(side) * (.pi / 2)
      let matrix = simd_float2x2(Point(cos(spin), sin(spin)), Point(-sin(spin), cos(spin)))
      func arc(_ x: Float, _ y: Float, _ r: Float, _ sweep: Float) {
        for j in 0...8 {
          let a = sweep + copysign(Float(j) * .pi / 16, r)
          let n = Point(cos(a), sin(a))
          let offset = Point(x, y) + abs(r) * n
          edges.append(
            Edge(
              p: Point(99, 514) + matrix * (offset * (74 / 62)),
              n: matrix * (r > 0 ? n : -n)))
        }
      }
      arc(49, -10, 7, -.pi / 2)
      arc(49, 10, 7, 0)
      arc(24, 24, -7, -.pi / 2)
    }
    return edges
  }

  // Each ring specifies horizontal inset, depth and the outward component of
  // the normal in a radial section, followed by its component toward the lens.
  private struct Ring {
    var inset, z, radial, axial: Float
    init(_ inset: Float, _ z: Float, _ radial: Float, _ axial: Float) {
      self.inset = inset
      self.z = z
      self.radial = radial
      self.axial = axial
    }
  }

  private func loft(
    _ path: [Edge], _ surface: Surface, _ rings: [Ring],
    fill: Bool = true, travel: Float = 0
  ) {
    let sign = surface.sign
    let count = path.count
    let base = vertices.count
    for (i, ring) in rings.enumerated() {
      for (j, edge) in path.enumerated() {
        let p = edge.p - edge.n * ring.inset
        let n = edge.n * ring.radial
        vertices.append(
          Vertex(
            point: [(p.x - 233) * sign, p.y - 339, ring.z * sign, travel],
            normal: [n.x * sign, n.y, ring.axial * sign, Float(surface.rawValue)]))
        if i != 0 {
          let start = base + i * count
          let a = start + j
          let b = start + (j + 1) % count
          indices += [
            UInt16(a - count), UInt16(b - count), UInt16(b), UInt16(a - count), UInt16(b),
            UInt16(a),
          ]
        }
      }
    }
    if fill, let end = rings.last {
      let center = path.reduce(Point.zero) { $0 + $1.p } / Float(count)
      let i = vertices.count
      vertices.append(
        Vertex(
          point: [(center.x - 233) * sign, center.y - 339, end.z * sign, travel],
          normal: [0, 0, sign * end.axial, Float(surface.rawValue)]))
      for j in 0..<count {
        indices += [UInt16(i), UInt16(i - count + j), UInt16(i - count + (j + 1) % count)]
      }
    }
  }

  private func cap(_ path: [Edge], _ surface: Surface, base: Float = 29, top: Float, radius: Float)
  {
    var rings = [Ring(0, base, 1, 0)]
    for i in 0...5 {
      let a = (.pi / 10) * Float(i)
      rings.append(Ring(radius * (1 - cos(a)), top - radius * (1 - sin(a)), cos(a), sin(a)))
    }
    loft(path, surface, rings)
  }

  private func shell() {
    let perimeter = box(233, 339.25, 465, 673.5, 38.5, 18)
    let face = Ring(8, 30, 0, 1)
    loft(perimeter, .front, [face])
    loft(perimeter, .back, [face])
    var rings: [Ring] = []
    for i in 0...9 {
      let a = Float(i) * .pi / 18
      rings.append(Ring(8 * (1 - sin(a)), 22 + 8 * cos(a), sin(a), cos(a)))
    }
    rings += [
      Ring(0, 11, 1, 0), Ring(0.42, 10, 0.78, -0.62), Ring(1.7, 9.4, 0.35, -0.93),
      Ring(1.7, 8, 0.62, 0.78), Ring(0, 7, 1, 0), Ring(0, 3, 1, 0),
      Ring(0.8, 2, 0.8, -0.6), Ring(2.6, 1.6, 0.3, -0.95), Ring(2.6, 0, 1, 0),
    ]
    let opposite = rings.dropLast().reversed().map { Ring($0.inset, -$0.z, $0.radial, -$0.axial) }
    loft(perimeter, .wall, rings + opposite, fill: false)
    // Short radiused grip ribs run across each half of the mould, separated
    // by the gasket. Even the tips stay inside the face-on projected frame.
    for side: Float in [-1, 1] {
      let start = vertices.count
      for i in -4...4 {
        let y = 485 + 11 * Float(i)
        for z: Float in [-15.7, 15.7] {
          let width = 10.8 - Float(abs(i)) * 0.88
          let grip = box(233 + z, y, width, 3.2, 1.55, 3)
          loft(
            grip, .rib,
            [
              Ring(0, 232.25, 1, 0), Ring(0.27, 232.83, 0.81, 0.59), Ring(0.92, 233.1, 0, 1),
            ])
        }
      }
      for i in start..<vertices.count {
        let a = vertices[i]
        vertices[i].point = [side * a.point.z, a.point.y, a.point.x, 0]
        vertices[i].normal = [side * a.normal.z, a.normal.y, a.normal.x, a.normal.w]
      }
    }
  }

  private func controls() {
    cap(box(233, 207.5, 452, 308.5, 12.4), .screen, top: 36, radius: 4)
    cap(circle(99, 517, 79), .front, top: 34, radius: 3.8)
    cap(cross(), .key, base: 33, top: 50, radius: 5.3)
    for (x, y) in [(Float(390), Float(486)), (311, 545)] {
      cap(circle(x, y, 48), .front, top: 38, radius: 4)
      let lens = circle(x, y - 3.5, 38.5)
      var rings = [Ring(0, 36, 1, 0)]
      for i in 0...8 {
        let a = Float(i) * .pi / 16
        rings.append(Ring(10 * (1 - cos(a)), 45 + 7 * sin(a), cos(a), sin(a)))
      }
      rings += [Ring(19, 53, 0.11, 0.994), Ring(30, 53.6, 0.04, 0.999), Ring(37, 53.8, 0, 1)]
      loft(lens, .lens, rings, travel: x == 390 ? 1 : 0)
    }
    for x: Float in [79, 387] {
      cap(box(x, 393, 96.5, 35, 12), .key, top: 47, radius: 5)
    }
    for x: Float in [171, 295] {
      cap(circle(x, 393, 19.8), .key, top: 46, radius: 5)
    }
    for x: Float in [183, 283] {
      cap(box(x, 622.5, 77, 24, 11.4), .key, top: 44, radius: 4.5)
    }
    cap(circle(228, 521, 26), .front, top: 35, radius: 4)
    cap(circle(402, 34, 6.6), .lens, top: 34, radius: 3)
  }

  private func bay() {
    cap(box(233, 110, 268, 208, 12), .back, top: 34, radius: 3)
    cap(box(233, 476, 277, 224, 17), .rearDetail, top: 40, radius: 6)
    cap(box(233, 365, 85, 32, 9), .rearDetail, base: 30, top: 44, radius: 4)
    for x: Float in [60, 406] {
      for y: Float in [53, 594] {
        cap(box(x, y, 50, 24, 11.4), .rearDetail, top: 37, radius: 4)
      }
    }
    for x: Float in [78, 388] {
      cap(box(x, 126, 34, 69, 15), .back, top: 35, radius: 3)
      cap(box(x, 134, 23, 37, 11), .rearDetail, top: 42, radius: 4)
    }
    cap(box(233, 636, 62, 22, 10), .rearDetail, top: 35, radius: 3.5)
    cap(circle(332, 635, 13), .rearDetail, top: 35, radius: 3.5)
    let shape: [Point] = [
      [102, 147], [108, 142.5], [147, 142.5], [156, 144], [165, 151], [172, 155.5],
      [294, 155.5], [301, 151], [310, 144], [319, 142.5], [358, 142.5], [364, 147],
      [364, 202], [359, 210.5], [107, 210.5], [102, 202],
    ]
    let path = shape.indices.map { i in
      let v = shape[(i + 1) % shape.count] - shape[(i + shape.count - 1) % shape.count]
      return Edge(p: shape[i], n: simd_normalize(Point(v.y, -v.x)))
    }
    cap(path, .pocket, base: 33, top: 55, radius: 3)
  }

  init() {
    shell()
    controls()
    bay()
    fixedCount = indices.count
    // The vertex shader finds the supplied portrait's silhouette along each
    // ray. A real bevel, side and opaque reverse close the outline, including
    // at exactly 90 degrees. No texture readback or per-frame mesh update.
    loft(box(233, 96, 260, 176, 0, 1), .cart, [Ring(0, 48, 0, 1)])
    var contour: [Edge] = []
    for i in 0..<256 {
      let angle = Float(i) * (.pi / 128)
      let n = Point(cos(angle), sin(angle))
      let q = n / max(abs(n.x), abs(n.y))
      let normal = simd_normalize(
        Point(
          copysign(max(abs(q.x) - 0.9, 0), q.x),
          copysign(max(abs(q.y) - 0.9, 0), q.y)))
      contour.append(Edge(p: Point(233, 96) + q * Point(130, 88), n: normal))
    }
    loft(
      contour, .cartEdge,
      [
        Ring(0, 47.95, 0.3, 0.95), Ring(0, 47.5, 0.72, 0.69), Ring(0, 46.4, 1, 0),
        Ring(0, 37.6, 1, 0), Ring(0, 36.5, 0.72, -0.69), Ring(0, 36, 0, -1),
      ])
  }
}
