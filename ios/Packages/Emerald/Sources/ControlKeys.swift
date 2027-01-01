import MetalKit
import UIKit

/// Matches ControlScene in ControlSurface.metal.
struct ControlScene {
  var tile = SIMD4<Float>.zero, form = SIMD4<Float>.zero
  var pose = SIMD4<Float>.zero, trace = SIMD4<Float>.zero
}

/// Everything that changes how a control is drawn, except how it is pushed.
struct ControlDesign: Hashable {
  enum Kind: Int { case hero, pill, plate, stick }
  enum Finish: Int { case jade, coral, silver, blasted }
  enum Legend: Hashable { case none, text(String), cartridge }
  static let margin: CGFloat = 20

  var kind: Kind
  var solid: CGSize  // the metal itself, without its shadow
  var finish = Finish.silver
  var legend = Legend.none
  var scale: CGFloat
  var contrast: Bool

  var size: CGSize {
    CGSize(width: solid.width + Self.margin * 2, height: solid.height + Self.margin * 2)
  }
  /// Pressed amounts, one per drawing. The first is the cap riding up a hair on release.
  var travel: [Float] {
    kind == .hero ? [-0.07, 0, 0.12, 0.3, 0.5, 0.7, 0.86, 1] : [-0.07, 0, 0.25, 0.5, 0.75, 1]
  }
  func drawing(_ depth: CGFloat) -> Int {
    travel.indices.min { abs(CGFloat(travel[$0]) - depth) < abs(CGFloat(travel[$1]) - depth) }!
  }
  /// The stick is traced at rest, and again with the cap lifted out of its dish.
  var poses: [Float] { kind == .stick ? [0, 1] : travel }
  func scene(_ depth: Float = 0, tilt: SIMD2<Float> = .zero) -> ControlScene {
    var s = ControlScene()
    let w = Float(solid.width), h = Float(solid.height)
    let unit = kind == .hero ? w / 62.8 : kind == .stick ? w / 113 : 1
    s.tile = SIMD4(Float(size.width), Float(size.height), unit, Float(scale))
    s.form = SIMD4(Float(kind.rawValue), kind == .pill ? w / 2 - 15.6 : w / 2, h / 2, Float(finish.rawValue))
    s.pose = SIMD4(depth, tilt.x, tilt.y, contrast ? 1 : 0)
    return s
  }
}

/// Draws the controls. Every picture of a key is made once per layout, away from the
/// main thread, so a press only swaps a finished picture. A quick directly lit version
/// stands in the first time while the path traced one is made. Finished ones are kept
/// on disk.
final class ControlStudio {
  static let shared = ControlStudio()
  static let samples = 160
  let device: MTLDevice
  private let queue: MTLCommandQueue
  private let live, trace, develop, lost: MTLRenderPipelineState
  private let blank: MTLTexture
  private let quick = DispatchQueue(label: "controls.quick", qos: .userInitiated)
  private let slow = DispatchQueue(label: "controls.trace", qos: .utility)
  private let shelf: URL?

  init?(library: MTLLibrary? = nil, shelf: URL? = ControlStudio.caches()) {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
      let library = library ?? device.makeDefaultLibrary()
    else { return nil }
    func pipeline(_ name: String, _ format: MTLPixelFormat, adds: Bool = false) -> MTLRenderPipelineState? {
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = library.makeFunction(name: "controlVertex")
      d.fragmentFunction = library.makeFunction(name: name)
      let c = d.colorAttachments[0]!
      c.pixelFormat = format
      c.isBlendingEnabled = adds
      (c.destinationRGBBlendFactor, c.destinationAlphaBlendFactor) = (.one, .one)
      return try? device.makeRenderPipelineState(descriptor: d)
    }
    guard let live = pipeline("controlLive", .bgra8Unorm),
      let trace = pipeline("controlTrace", .rgba16Float, adds: true),
      let develop = pipeline("controlDevelop", .bgra8Unorm),
      let lost = pipeline("controlLost", .rgba16Float),
      let blank = Self.texture(device, 1, 1, .r8Unorm, .shaderRead)
    else { return nil }
    var zero: UInt8 = 0
    blank.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zero, bytesPerRow: 1)
    (self.device, self.queue, self.blank, self.shelf) = (device, queue, blank, shelf)
    (self.live, self.trace, self.develop, self.lost) = (live, trace, develop, lost)
  }
  /// One folder per build, so a changed shader never shows an old picture.
  private static func caches() -> URL? {
    let files = FileManager.default
    guard let root = files.urls(for: .cachesDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Controls"),
      let code = Bundle.main.url(forResource: "default", withExtension: "metallib"),
      let facts = try? files.attributesOfItem(atPath: code.path),
      let date = facts[.modificationDate] as? Date
    else { return nil }
    let mine = "\(Int(date.timeIntervalSince1970))-\(facts[.size] ?? 0)"
    for old in (try? files.contentsOfDirectory(atPath: root.path)) ?? [] where old != mine {
      try? files.removeItem(at: root.appendingPathComponent(old))
    }
    let folder = root.appendingPathComponent(mine)
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
  }
  private static func texture(
    _ device: MTLDevice, _ w: Int, _ h: Int, _ format: MTLPixelFormat, _ usage: MTLTextureUsage,
    _ storage: MTLStorageMode = .shared
  ) -> MTLTexture? {
    let d = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: format, width: w, height: h, mipmapped: false)
    d.usage = usage
    d.storageMode = storage
    return device.makeTexture(descriptor: d)
  }
  private func encode(
    _ pipeline: MTLRenderPipelineState, _ scene: ControlScene, _ target: MTLTexture,
    _ sources: [MTLTexture], _ buffer: MTLCommandBuffer, _ load: MTLLoadAction = .dontCare
  ) {
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = target
    pass.colorAttachments[0].loadAction = load
    pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
    pass.colorAttachments[0].storeAction = .store
    guard let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
    var scene = scene
    e.setRenderPipelineState(pipeline)
    e.setFragmentBytes(&scene, length: MemoryLayout<ControlScene>.stride, index: 0)
    for i in 0..<3 { e.setFragmentTexture(i < sources.count ? sources[i] : blank, index: i) }
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    e.endEncoding()
  }
  private func finish(_ buffer: MTLCommandBuffer) -> Bool {
    buffer.commit()
    buffer.waitUntilCompleted()
    return buffer.status == .completed
  }
  private func pixels(_ design: ControlDesign) -> (Int, Int) {
    (Int((design.size.width * design.scale).rounded(.up)), Int((design.size.height * design.scale).rounded(.up)))
  }

  /// Directly lit pictures, quick enough to have ready as the layout appears.
  func sketch(_ design: ControlDesign) -> [Data]? {
    let (w, h) = pixels(design)
    guard let legend = legend(design), let buffer = queue.makeCommandBuffer() else { return nil }
    let targets = design.travel.compactMap { depth -> MTLTexture? in
      guard let t = Self.texture(device, w, h, .bgra8Unorm, .renderTarget) else { return nil }
      encode(live, design.scene(depth), t, [legend], buffer)
      return t
    }
    guard targets.count == design.travel.count, finish(buffer) else { return nil }
    return targets.map(read)
  }
  /// Path traced pictures. Works in small pieces with rests between them, so a game
  /// that is running keeps its frame rate. Stops early when `wanted` turns false.
  func traced(
    _ design: ControlDesign, samples: Int = ControlStudio.samples, scenes: [ControlScene]? = nil,
    wanted: () -> Bool = { true }
  ) -> [Data]? {
    let (w, h) = pixels(design), piece = 8
    let scenes = scenes ?? design.poses.map { design.scene($0) }
    guard let legend = legend(design),
      let total = Self.texture(device, w, h, .rgba16Float, [.renderTarget, .shaderRead], .private),
      let target = Self.texture(device, w, h, .bgra8Unorm, .renderTarget)
    else { return nil }
    var results = [Data]()
    for var scene in scenes {
      var first = 0
      while first < samples {
        guard wanted(), let buffer = queue.makeCommandBuffer() else { return nil }
        scene.trace = SIMD4(Float(piece), Float(first), 0, Float(samples))
        encode(trace, scene, total, [legend], buffer, first == 0 ? .clear : .load)
        first += piece
        if first >= samples { encode(develop, scene, target, [total], buffer) }
        guard finish(buffer) else { return nil }
        if shelf != nil { Thread.sleep(forTimeInterval: min(0.012, buffer.gpuEndTime - buffer.gpuStartTime)) }
      }
      results.append(read(target))
    }
    return results
  }
  private func read(_ target: MTLTexture) -> Data {
    var bytes = Data(count: target.width * target.height * 4)
    bytes.withUnsafeMutableBytes {
      target.getBytes(
        $0.baseAddress!, bytesPerRow: target.width * 4,
        from: MTLRegionMake2D(0, 0, target.width, target.height), mipmapLevel: 0)
    }
    return bytes
  }
  func image(_ bytes: Data, _ design: ControlDesign) -> CGImage? {
    let (w, h) = pixels(design)
    guard bytes.count == w * h * 4, let provider = CGDataProvider(data: bytes as CFData) else { return nil }
    return CGImage(
      width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGBitmapInfo(
        rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
  }
  /// What to add to the live stick so that it matches the traced pictures of it.
  func correction(_ pictures: [Data], _ design: ControlDesign) -> [MTLTexture]? {
    let (w, h) = pixels(design)
    guard let buffer = queue.makeCommandBuffer() else { return nil }
    let results = zip(pictures, design.poses).compactMap { bytes, pose -> MTLTexture? in
      guard bytes.count == w * h * 4,
        let real = Self.texture(device, w, h, .bgra8Unorm, .shaderRead),
        let result = Self.texture(device, w, h, .rgba16Float, [.renderTarget, .shaderRead], .private)
      else { return nil }
      bytes.withUnsafeBytes {
        real.replace(
          region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w * 4)
      }
      encode(lost, design.scene(pose), result, [blank, real], buffer)
      return result
    }
    return results.count == 2 && finish(buffer) ? results : nil
  }

  /// Hands over a quick set of pictures if the good ones are not on disk, then the good
  /// ones, or nothing if the work was called off. The last call always says final.
  func draw(
    _ design: ControlDesign, wanted: @escaping () -> Bool, ready: @escaping ([Data]?, _ final: Bool) -> Void
  ) {
    let poses = design.poses
    func hand(_ pictures: [Data]?, _ final: Bool) { DispatchQueue.main.async { ready(pictures, final) } }
    quick.async { [self] in
      if let kept = kept(design, poses.count) { return hand(kept, true) }
      if design.kind == .stick {
        slow.async { [self] in
          let made = traced(design, wanted: wanted)
          hand(made, true)
          if let made { keep(made, design) }
        }
        return
      }
      guard var pictures = sketch(design) else { return hand(nil, true) }
      hand(pictures, false)
      // At rest and fully down first, for every key. Then the moments between, which are
      // on screen for a frame each and need far fewer paths.
      let ends = poses.indices.filter { poses[$0] == 0 || poses[$0] == 1 }
      slow.async { [self] in
        guard let made = traced(design, scenes: ends.map { design.scene(poses[$0]) }, wanted: wanted)
        else { return hand(nil, true) }
        for (i, picture) in zip(ends, made) { pictures[i] = picture }
        hand(pictures, false)
        slow.async { [self] in
          let rest = poses.indices.filter { !ends.contains($0) }
          guard let made = traced(
            design, samples: 48, scenes: rest.map { design.scene(poses[$0]) }, wanted: wanted)
          else { return hand(nil, true) }
          for (i, picture) in zip(rest, made) { pictures[i] = picture }
          hand(pictures, true)
          keep(pictures, design)
        }
      }
    }
  }
  private func file(_ design: ControlDesign) -> URL? {
    shelf?.appendingPathComponent(
      "\(design.kind)-\(design.finish)-\(design.legend)-\(design.solid.width)x\(design.solid.height)@\(design.scale)-\(design.contrast)"
        .replacingOccurrences(of: "/", with: "_"))
  }
  private func kept(_ design: ControlDesign, _ count: Int) -> [Data]? {
    let (w, h) = pixels(design), one = w * h * 4
    guard let url = file(design), let packed = NSData(contentsOf: url),
      let all = try? packed.decompressed(using: .lzfse) as Data, all.count == one * count
    else { return nil }
    return (0..<count).map { all.subdata(in: $0 * one..<($0 + 1) * one) }
  }
  private func keep(_ pictures: [Data], _ design: ControlDesign) {
    guard let url = file(design) else { return }
    let all = pictures.reduce(into: Data()) { $0.append($1) }
    try? (all as NSData).compressed(using: .lzfse).write(to: url, options: .atomic)
  }

  /// The stick follows a thumb anywhere, so it is drawn live, and only while it moves.
  func draw(
    _ scene: ControlScene, _ correction: [MTLTexture]?, samples: Float, on layer: CAMetalLayer,
    done: @escaping (MTLCommandBuffer) -> Void
  ) -> Bool {
    guard let drawable = layer.nextDrawable(), let buffer = queue.makeCommandBuffer() else {
      return false
    }
    var scene = scene
    (scene.trace.x, scene.trace.z) = (samples, correction == nil ? 0 : 1)
    encode(live, scene, drawable.texture, [blank] + (correction ?? []), buffer)
    buffer.addCompletedHandler { b in DispatchQueue.main.async { done(b) } }
    buffer.present(drawable)
    buffer.commit()
    return true
  }
  func still(_ design: ControlDesign, _ scene: ControlScene, _ correction: [MTLTexture]?) -> Data? {
    let (w, h) = pixels(design)
    guard let target = Self.texture(device, w, h, .bgra8Unorm, .renderTarget),
      let buffer = queue.makeCommandBuffer()
    else { return nil }
    var scene = scene
    scene.trace.z = correction == nil ? 0 : 1
    encode(live, scene, target, [blank] + (correction ?? []), buffer)
    return finish(buffer) ? read(target) : nil
  }

  private func legend(_ design: ControlDesign) -> MTLTexture? {
    if design.legend == .none { return blank }
    let scale = design.scale * 3
    let w = Int(design.size.width * scale), h = Int(design.size.height * scale)
    guard
      let c = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
      let texture = Self.texture(device, w, h, .r8Unorm, .shaderRead)
    else { return nil }
    c.translateBy(x: CGFloat(w) / 2, y: CGFloat(h) / 2)
    c.scaleBy(x: scale, y: scale)
    c.setFillColor(gray: 1, alpha: 1)
    switch design.legend {
    case .none: break
    case .text(let string):
      let word = string.count > 3
      let size = design.kind == .hero ? design.solid.width * 0.34 : design.kind == .plate ? 13 : word ? 10 : 14
      let font = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, size, nil)
      let line = CTLineCreateWithAttributedString(
        NSAttributedString(
          string: string,
          attributes: [
            .init(kCTFontAttributeName as String): font,
            .init(kCTKernAttributeName as String): word ? 0.9 : design.kind == .plate ? 0.5 : 0,
            .init(kCTForegroundColorFromContextAttributeName as String): true,
          ]))
      let box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
      c.textPosition = CGPoint(x: -box.midX, y: -box.midY)
      CTLineDraw(line, c)
    case .cartridge:
      // A Game Boy pak: keyed corner, grip ribs, label, and the arrow that points home.
      let pak = CGMutablePath()
      let corners = [(-7.8, -9.4), (7.8, -9.4), (7.8, 6.6), (5.0, 9.4), (-7.8, 9.4)]
      pak.move(to: CGPoint(x: 0, y: -9.4))
      for i in 1...corners.count {
        let a = corners[i % corners.count], b = corners[(i + 1) % corners.count]
        pak.addArc(
          tangent1End: CGPoint(x: a.0, y: a.1), tangent2End: CGPoint(x: b.0, y: b.1),
          radius: a.0 > 0 && a.1 > 0 ? 0.5 : 1.5)
      }
      pak.closeSubpath()
      for y in [6.6, 4.5] { pak.addRect(CGRect(x: -4.4, y: y, width: 8.2, height: 0.95)) }
      pak.addRoundedRect(in: CGRect(x: -5.2, y: -4.5, width: 10.4, height: 7.3), cornerWidth: 0.7, cornerHeight: 0.7)
      pak.addLines(between: [CGPoint(x: -2, y: -5.9), CGPoint(x: 2, y: -5.9), CGPoint(x: 0, y: -8)])
      pak.closeSubpath()
      c.addPath(pak)
      c.fillPath(using: .evenOdd)
    }
    guard let data = c.data else { return nil }
    texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: w)
    return texture
  }
}

func controlFont(_ size: CGFloat, _ weight: UIFont.Weight = .bold) -> UIFont {
  let base = UIFont.systemFont(ofSize: size, weight: weight)
  return UIFont(
    descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size)
}

/// One key. Its bounds are the touch target. The drawing can be larger or smaller.
final class ControlKey: UIView {
  let code: Int32
  let face = CALayer()
  var activate: (() -> Void)?
  weak var deck: Controls?
  private(set) var design: ControlDesign?
  private var drawings = [CGImage]()
  private var shown = -1, moulded = false
  private var depth: CGFloat = 0, start = 0.0, down = false
  private(set) var moving = false

  init(_ name: String, _ code: Int32) {
    self.code = code
    super.init(frame: .zero)
    layer.addSublayer(face)
    isMultipleTouchEnabled = true
    isAccessibilityElement = true
    accessibilityTraits = .button
    accessibilityIdentifier = name
    accessibilityLabel = name
  }
  required init?(coder: NSCoder) { fatalError() }

  func adopt(_ next: ControlDesign, _ images: [CGImage]) {
    guard !moulded else { return }
    if design == next, !down, !moving {
      let fade = CATransition()
      fade.duration = 0.25
      face.add(fade, forKey: "finish")
    }
    design = next
    drawings = images
    shown = -1
    show()
  }
  /// As a part of the moulded hardware the key shows only what differs while it is down.
  func sink(_ photo: CGImage?, _ frame: CGRect, moulded: Bool = false) {
    guard moulded || self.moulded else { return }
    self.moulded = moulded
    (design, shown) = (nil, -1)
    drawings = []
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    face.removeAnimation(forKey: "finish")
    face.contents = photo
    if moulded { face.frame = frame }
    face.opacity = moulded ? Float(max(0, min(1, depth))) : 1
    CATransaction.commit()
  }
  func place(_ size: CGSize) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    face.bounds = CGRect(origin: .zero, size: size)
    face.position = CGPoint(x: bounds.midX, y: bounds.midY)
    CATransaction.commit()
  }
  /// Distance from the edge of the touch target. Negative is inside.
  func distance(_ p: CGPoint) -> CGFloat {
    let r = min(bounds.width, bounds.height) / 2
    let half = max(0, bounds.width / 2 - r)
    return hypot(max(0, abs(p.x - center.x) - half), p.y - center.y) - r
  }

  func set(_ pressed: Bool) {
    guard pressed != down else { return }
    down = pressed
    start = CACurrentMediaTime()
    if UIAccessibility.isReduceMotionEnabled {
      depth = pressed ? 1 : 0
      moving = false
    } else {
      // Most of the travel lands with the touch. The rest follows in two frames.
      depth = pressed ? 0.63 : 1
      moving = true
    }
    show()
  }
  func step(_ now: Double) {
    let t = CGFloat(max(0, now - start))
    if down {
      depth = min(1, 0.63 + t / 0.032 * 0.37)
      moving = depth < 1
    } else {
      depth = exp(-26 * t) * cos(33 * t)
      moving = t < 0.17
      if !moving { depth = 0 }
    }
    show()
  }
  private func show() {
    if moulded {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      face.opacity = Float(max(0, min(1, depth)))
      CATransaction.commit()
      return
    }
    guard let design, !drawings.isEmpty else { return }
    let i = min(design.drawing(depth), drawings.count - 1)
    guard i != shown else { return }
    shown = i
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    face.contents = drawings[i]
    CATransaction.commit()
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches { deck?.began(t, self) }
  }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches { deck?.moved(t) }
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches { deck?.ended(t, cancelled: false) }
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    for t in touches { deck?.ended(t, cancelled: true) }
  }
  override func accessibilityActivate() -> Bool {
    activate?()
    return activate != nil
  }
}
