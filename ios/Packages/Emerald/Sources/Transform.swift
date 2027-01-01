import MetalKit
import UIKit
import simd

/// Turns the running cartridge picture into the 3D scene, and back.
///
/// The picture is taken apart into the things drawn in it. Each house, tree, sign and
/// person is a flat cutout of its own pixels, lying where the cartridge drew it. It
/// stands up on its front edge, turns, and comes round as its model. A building stands
/// up the same way and then opens backwards, like a page of a pop-up book. The land beneath
/// turns quietly from pixels to paint. Everything is a function of `progress`, so it
/// can turn around at any moment.
final class Transform {
  private(set) var progress: Float = 0  // 0 is the cartridge screen, 1 the 3D scene
  private(set) var active = false
  /// 3D side of any interface that wants to follow along.
  var presence: Float { active ? progress : (toOriginal ? 0 : 1) }
  /// The flip has begun, but the pieces of the place are still being found.
  var unready: Bool { active && kind == .field && !sorted }
  /// They did not come in time: one picture replaces the other behind a passing light.
  var behindLight: Bool { active && kind == .fade && swept }
  var completion: ((_ original: Bool) -> Void)?
  private(set) var toOriginal = false

  /// The choreography, in shares of the whole move.
  private struct Beat {
    var arrive: Float = 0.46, tilt: Float = 0.64  // ground beyond the picture; the lens
    var hero: Float = 0.17, first: Float = 0.25, spread: Float = 0.27  // who goes when
    var turn: Float = 0.36, forward: Float = 1.6, back: Float = 1.0  // one piece; seconds
    var weight: Float = 0.5, close: Float = 0.9  // a building takes longer, and ends the wave
    var paint: Float = 0.6, wild: Float = 0.45  // ground finished; order loosened
  }
  private static let beat = Beat()
  private enum Kind { case field, battle, fade, still }
  private struct Uniform {
    var inverse = matrix_identity_float4x4
    var project = matrix_identity_float4x4
    var cart = SIMD4<Float>.zero
    var calm = SIMD4<Float>.zero
    var rect = SIMD4<Float>.zero
    var clear = SIMD4<Float>.zero
    var state = SIMD4<Float>.zero
    var view = SIMD4<Float>.zero
    var board = SIMD4<Float>.zero
  }
  private struct Piece {
    var place = SIMD4<Float>.zero, rect = SIMD4<Float>.zero
    var turn = SIMD4<Float>(.pi / 2, .pi, 0, 1), tint = SIMD4<Float>.zero, form = SIMD4<Float>(1, 0, 1, 0)
  }
  private struct Plates { let ground, cast, sign, bare: MTLTexture }
  private static let stranger = 239, sprite = 240, many = 256

  private let device: MTLDevice
  private let library: MTLLibrary
  private var pipelines: Pipelines?
  var ready: Bool { pipelines != nil }
  /// An arena brings surfaces of its own. They are built when the game nears it.
  var groups = SurfaceGroups() { didSet { if groups != oldValue { build(groups) } } }
  private var arenas = [SurfaceGroups: Arena](), begun: Set<SurfaceGroups> = [[]]
  private struct Arena { let field, solid: MTLRenderPipelineState }
  private let samples: Int
  private var kind = Kind.field
  private var speed: Float = 0
  private var last = 0.0
  private var uniform = Uniform()
  private var picture = TransformPicture()
  private var plates = [Plates](), slot = 0
  private var stage: MTLTexture?
  private var glass: MTLTexture?
  private var pixels = [UInt32](repeating: 0, count: 0)
  private var size = SIMD2<Float>(1, 1)
  // Where the picture and the 3D focus sat while each was last on screen.
  private var flatRect = CGRect.zero
  /// Where the picture is while something else moves it, in the units of the renderer's
  /// originalRect. Set it before every frame for as long as it moves, and nil after that.
  var seat: CGRect?
  private var focus = SIMD2<Float>(1, 1), awaited = SIMD2<Float>(1, 1), calm = 0
  // The 3D hero walks freely between tiles. The difference is eased away.
  private var hero: V2?, eye: V2?, slip = V2.zero, drift = V2.zero, start: Float = 1
  private var rebase = false
  private var stagedLast = false, waiting = 0, loose: Float = 1
  private var slots: (Int32, Int32) = (0, 0), fighters = [(foot: SIMD3<Float>, tall: Float)]()
  private var discs = [Int32](repeating: 0, count: 8), flat = matrix_identity_float4x4
  private var pieces = [Piece](), delays = [Float]()
  /// The house a thing goes with, or itself.
  private var lead = [Int]()
  /// What stands here, found ahead of time. See TransformGroups.swift.
  private var group: TransformGroup?
  private var map: UnsafeMutablePointer<TransformMap>? { group?.map }
  private var sorted: Bool { group != nil }
  private let groupsHere: TransformGroups
  private var sheets = [TransformGroup.Sheet](), turn = 0, held = 0.0, swept = false, blink = 0
  // The ground around the picture, as the cartridge would have drawn it.
  private var boards = [MTLTexture](), sheet = 0, shown: MTLTexture?, blank: MTLTexture?
  private var stock = [MTLBuffer]()
  private var indoor: Bool { group?.indoor ?? false }
  private var hollow: Bool { group?.hollow ?? false }
  private let strike = UIImpactFeedbackGenerator(style: .soft)
  private let land = UIImpactFeedbackGenerator(style: .rigid)
  private var beats = 0, beat = 0.0

  private struct Pipelines {
    let field, solid, shore, shadow, solidShadow, ink, open, card, paper, sign, lens, fade, still: MTLRenderPipelineState
    let over, near: MTLDepthStencilState
  }

  private let hasInk: Bool
  init(
    _ device: MTLDevice, _ library: MTLLibrary, samples: Int, shadow: MTLPixelFormat,
    hasInk: Bool = false
  ) {
    self.hasInk = hasInk
    self.device = device
    self.library = library
    self.samples = samples
    groupsHere = TransformGroups(device)
    NotificationCenter.default.addObserver(
      forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.trim() }
    // Compile away from the main thread. Until it is done the switch is immediate.
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      do {
        let made = try Self.build(device, library, samples, shadow, hasInk)
        DispatchQueue.main.async { self?.pipelines = made }
      } catch { NSLog("Transformation unavailable · %@", String(describing: error)) }
    }
  }
  func build(_ groups: SurfaceGroups) {
    guard begun.insert(groups).inserted else { return }
    let (device, library, samples, hasInk) = (device, library, samples, hasInk)
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      func make(_ cuts: Bool) throws -> MTLRenderPipelineState {
        let p = MTLRenderPipelineDescriptor()
        p.vertexFunction = library.makeFunction(name: "transformVertex")
        p.fragmentFunction = try library.makeFunction(
          name: "transformShade", constantValues: Self.constants(cuts, groups, hasInk))
        p.rasterSampleCount = samples
        p.colorAttachments[0].pixelFormat = .bgra8Unorm_srgb
        p.depthAttachmentPixelFormat = .depth32Float
        return try device.makeRenderPipelineState(descriptor: p)
      }
      do {
        let made = try Arena(field: make(true), solid: make(false))
        DispatchQueue.main.async { self?.arenas[groups] = made }
      } catch { NSLog("Transformation unavailable here · %@", String(describing: error)) }
    }
  }
  private static func constants(_ cuts: Bool, _ groups: SurfaceGroups, _ hasInk: Bool)
    -> MTLFunctionConstantValues
  {
    let constants = MTLFunctionConstantValues()
    var cuts = cuts, bits = groups.rawValue
    constants.setConstantValue(&cuts, type: .bool, index: 0)
    constants.setConstantValue(&bits, type: .uint, index: 1)
    if hasInk {
      var enabled = true
      constants.setConstantValue(&enabled, type: .bool, index: 6)
    }
    return constants
  }
  private static func build(
    _ device: MTLDevice, _ library: MTLLibrary, _ samples: Int, _ depth: MTLPixelFormat,
    _ hasInk: Bool
  )
    throws -> Pipelines
  {
    func make(_ vertex: String, _ fragment: String?, shadow: Bool = false, ink: Bool = false,
      still: Bool = false, flat: Bool = false, page: Bool = false, cuts: Bool = true
    ) throws
      -> MTLRenderPipelineState
    {
      let p = MTLRenderPipelineDescriptor()
      p.vertexFunction = library.makeFunction(name: vertex)
      let constants = Self.constants(cuts, [], hasInk && fragment == "transformShade")
      if let fragment { p.fragmentFunction = try library.makeFunction(name: fragment, constantValues: constants) }
      p.rasterSampleCount = shadow || flat ? 1 : samples
      if !shadow { p.colorAttachments[0].pixelFormat = .bgra8Unorm_srgb }
      if ink, let color = p.colorAttachments[0] {
        color.writeMask = [.red, .green, .blue]
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
      }
      if still, let color = p.colorAttachments[0] {
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .blendAlpha
        color.destinationRGBBlendFactor = .oneMinusBlendAlpha
      }
      if page, let color = p.colorAttachments[0] {
        // A page can fade. What it leaves in the alpha channel is nothing, as before.
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .sourceAlpha
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.sourceAlphaBlendFactor = .zero
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
      }
      if !flat { p.depthAttachmentPixelFormat = shadow ? depth : .depth32Float }
      return try device.makeRenderPipelineState(descriptor: p)
    }
    let d = MTLDepthStencilDescriptor()
    let over = device.makeDepthStencilState(descriptor: d)!
    d.depthCompareFunction = .less
    d.isDepthWriteEnabled = true
    let near = device.makeDepthStencilState(descriptor: d)!
    return try Pipelines(
      field: make("transformVertex", "transformShade"),
      solid: make("transformVertex", "transformShade", cuts: false),
      shore: make("transformVertex", "transformShadeShore", cuts: false),
      shadow: make("transformVertex", "transformCast", shadow: true),
      solidShadow: make("transformVertex", nil, shadow: true),
      ink: make("transformInkVertex", "inkFragment", ink: true),
      open: make("screenVertex", "transformOpen"),
      card: make("transformCard", "transformSprite", page: true),
      paper: make("transformCard", "transformSilhouette", shadow: true),
      sign: make("screenVertex", "transformSign", ink: true),
      lens: make("screenVertex", "transformLens", flat: true),
      fade: make("screenVertex", "transformFade", ink: true, flat: true),
      still: make("screenVertex", "transformLens", still: true, flat: true), over: over, near: near)
  }

  /// The whole switch: game, picture and layout. Safe to call at any time, including
  /// midway, when it turns round from where it is.
  func flip(_ game: Session, in view: UIView, again: @escaping () -> Void) {
    let button = active ? nil : Self.button(in: view).map { $0.convert($0.bounds, to: view) }
    let side = !game.original
    let joined = active || (pipelines != nil && (scene(game) != nil || (side && game.field)))
    let curtain = joined || game.profile == nil ? nil : TransformCurtain(over: view)
    game.original = side
    begin(toOriginal: side, game: game)
    view.setNeedsLayout()
    if active, let button {
      // The button leaves with its side. Until the other one is there, the same spot turns it round.
      let spot = UIControl(frame: button.insetBy(dx: -8, dy: -8))
      spot.addAction(UIAction { _ in again() }, for: .touchUpInside)
      spot.accessibilityLabel = "Turn back"
      view.addSubview(spot)
      self.spot = spot
    }
    guard let curtain else { return }
    strike.impactOccurred(intensity: 0.4)
    // The panel for the new side is seated by the next tick of the game.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.034) { curtain.open() }
  }

  /// Returns false when there is nothing to join and the switch has simply happened.
  @discardableResult
  private func begin(toOriginal: Bool, game: Session) -> Bool {
    self.toOriginal = toOriginal
    if active {
      if kind == .field || kind == .battle { strike.impactOccurred(intensity: 0.4) }
      if toOriginal { rebase = true }
      if kind == .still && !toOriginal {
        kind = .fade
        waiting = 12
      }
      return true
    }
    guard pipelines != nil, game.profile != nil else { return false }
    waiting = 0
    held = 0
    swept = false
    if let next = scene(game) {
      // An arena whose surfaces are not built yet cannot join.
      let bare = next == .battle && !groups.isEmpty && arenas[groups] == nil
      kind = UIAccessibility.isReduceMotionEnabled || bare ? .fade : next
      swept = bare && !UIAccessibility.isReduceMotionEnabled
    } else if toOriginal {
      // Its models are already gone. Let the last finished view go softly.
      guard stagedLast else { return false }
      kind = .still
    } else {
      // A paired battle needs a moment to seat its models again.
      kind = .fade
      waiting = 12
    }
    progress = toOriginal ? 1 : 0
    speed = 0
    last = 0
    guard peel() else { return false }
    active = true
    rebase = toOriginal
    slip = .zero
    drift = .zero
    beats = -1
    if kind == .field {
      group = groupsHere.find(V2(picture.x, picture.z), within: 8, sheets)
      dress()
    }
    strike.prepare()
    land.prepare()
    if kind == .field || kind == .battle { strike.impactOccurred(intensity: 0.55) }
    return true
  }
  private weak var spot: UIView?
  private static func button(in view: UIView) -> UIView? {
    for v in view.subviews.reversed() where !v.isHidden && v.alpha > 0.05 {
      if v is UIControl, v.accessibilityIdentifier == "GBA" || ["GBA", "3D"].contains(v.accessibilityLabel ?? "") {
        return v
      }
      if let found = button(in: v) { return found }
    }
    return nil
  }
  func cancel() {
    if active { finish() }
    groupsHere.forget()
  }
  /// Everything here can be made again. What is kept saves that work at the next flip.
  private func trim() {
    groupsHere.trim()
    guard !active else { return }
    (plates, boards, stock, pixels) = ([], [], [], [])
  }
  private func finish() {
    NSLog("Flip: %@ to %@ ended at %.2f, pieces %d, waited %.0f ms", "\(kind)", toOriginal ? "flat" : "3D", progress, sorted ? 1 : 0, held * 1000)
    active = false
    spot?.removeFromSuperview()
    progress = toOriginal ? 0 : 1
    stage = nil
    glass = nil
    shown = nil
    group = nil
    pieces = []
    delays = []
    completion?(toOriginal)
  }
  /// A light tap as each thing lands on its feet, or lies down again.
  private func feel() {
    let up = pieces.reduce(0) { $0 + ($1.place.w > 0 && $1.rect.z > $1.rect.x && ($1.form.y > 0 ? $1.turn.y > 0.6 : $1.turn.y > 2.9) ? 1 : 0) }
    if up != beats, beats >= 0, last - beat > 0.07 {
      strike.impactOccurred(intensity: 0.3)
      beat = last
    }
    beats = up
  }
  private func scene(_ game: Session) -> Kind? {
    guard !game.pair.active, case .town(_, let poses) = game.profile?.presentation ?? .original
    else { return nil }
    guard let event = (game.profile as? EmeraldProfile)?.encounter,
      event.mode > 0 || event.departing else { return .field }
    guard event.inBattle, let a = poses[event.allySlot], let b = poses[event.foeSlot],
      a.scale > 0.5, b.scale > 0.5 else { return .fade }
    slots = (event.allySlot, event.foeSlot)
    return .battle
  }

  /// Advances once per displayed frame and returns the scene to draw.
  func step(_ game: Session, at time: Double) -> Presentation {
    guard active else {
      toOriginal = game.original
      stagedLast = game.field
      return game.presentation
    }
    let shown: Presentation
    if kind == .still {
      shown = game.presentation
    } else if waiting > 0, !game.field {
      waiting -= 1
      if waiting == 0 { finish() }
      return game.presentation
    } else if kind == .fade {
      waiting = 0
      shown = game.original ? game.profile?.presentation ?? .original : game.presentation
      guard case .town = shown else {
        finish()
        return game.presentation
      }
    } else {
      guard let live = scene(game), live == kind, let own = game.profile?.presentation else {
        finish()
        return game.presentation
      }
      shown = own
    }
    var dt = last == 0 ? 1 / 60 : Float(min(1 / 30, max(0, time - last)))
    #if DEBUG
      if Self.slow > 1, last > 0 { dt = Float(time - last) / Self.slow }
    #endif
    last = time
    // Carry momentum through a change of mind instead of snapping around.
    if kind == .fade || kind == .still {
      speed = (toOriginal ? -1 : 1) / (swept ? 0.42 : 0.24)
    } else {
      let target: Float = toOriginal ? -1 / Self.beat.back : 1 / Self.beat.forward
      speed += (target - speed) * (1 - exp(-dt / 0.07))
    }
    progress += speed * dt
    // Until then the camera stays over the picture, and leaves it softly afterwards.
    loose = unready && !toOriginal ? 0 : held == 0 || toOriginal ? 1 : min(1, loose + dt / 0.35)
    // Nothing can stand up before the place is taken apart, so the picture waits for it. On
    // a busy phone that takes a moment. If that takes too long, a light
    // runs over the glass and changes one picture for the other.
    if kind == .field, !sorted {
      // Meanwhile the way into the picture goes on, ever slower, so that a press is answered.
      held += Double(dt)
      let creep = 0.12 - 0.06 * exp(-Float(held) / 0.4)
      progress = toOriginal ? max(progress, 1 - 0.15 * creep) : min(progress, creep)
      if held > 1 {
        NSLog("Flip: no pieces after 1 s, changes behind the light")
        (kind, swept) = (.fade, true)
        progress = toOriginal ? 1 : 0
      }
    }
    #if DEBUG
      if let fixed = Self.fixed { progress = fixed }
    #endif
    if (toOriginal && progress <= 0) || (!toOriginal && progress >= 1) {
      if kind == .field || kind == .battle { land.impactOccurred(intensity: toOriginal ? 0.6 : 0.45) }
      finish()
      return game.presentation
    }
    progress = min(1, max(0, progress))
    if !peel() {
      finish()
      return game.presentation
    }
    return shown
  }
  #if DEBUG
    /// Slow motion for films that need every frame.
    private static let slow = Float(UserDefaults.standard.string(forKey: "TransformSlow") ?? "") ?? 1
    private static let fixed: Float? = {
      let a = ProcessInfo.processInfo.arguments
      guard let i = a.firstIndex(of: "-TransformAt"), i + 1 < a.count else { return nil }
      return Float(a[i + 1])
    }()
  #endif

  private static func seen(_ p: TransformPicture) -> Int {
    withUnsafeBytes(of: p.cards) { $0.bindMemory(to: TransformCard.self).prefix(Int(p.count)).filter { $0.right > $0.left }.count }
  }
  private func peel() -> Bool {
    let count = TransformWidth * TransformHeight
    if pixels.count != count * 4 { pixels = [UInt32](repeating: 0, count: count * 4) }
    var next = TransformPicture()
    let before = discs
    let good = pixels.withUnsafeMutableBufferPointer { p -> Bool in
      let a = p.baseAddress!
      switch kind {
      case .field: return transformField(&next, a, a + count, a + 2 * count)
      case .battle: return transformBattle(&next, a, a + count, a + 2 * count, a + 3 * count, &discs)
      case .fade, .still:
        a.update(from: gameVideo(), count: count)
        return gameWidth() == TransformWidth
      }
    }
    // A fighter that is hit blinks. The picture with both in it stays until it is back,
    // or the stage would have only one of them to stand on.
    if kind == .battle, active, !plates.isEmpty, blink < 24, !good || Self.seen(next) < Self.seen(picture) {
      blink += 1
      discs = before
      return true
    }
    blink = 0
    guard good else { return false }
    // Walking over a border renumbers every tile. Nothing here would line up.
    if map != nil, hypot(next.x - picture.x, next.z - picture.z) > 3 { return false }
    picture = next
    if let group, transformPaint(group.world, &group.board, &group.roof) { spread() }
    if plates.isEmpty {
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm_srgb, width: TransformWidth, height: TransformHeight, mipmapped: false)
      let tiny = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Sint, width: 1, height: 1, mipmapped: false)
      blank = device.makeTexture(descriptor: tiny)
      for _ in 0..<4 {
        guard let a = device.makeTexture(descriptor: d), let b = device.makeTexture(descriptor: d),
          let c = device.makeTexture(descriptor: d), let e = device.makeTexture(descriptor: d)
        else { return false }
        plates.append(Plates(ground: a, cast: b, sign: c, bare: e))
      }
    }
    slot = (slot + 1) % plates.count
    let region = MTLRegionMake2D(0, 0, TransformWidth, TransformHeight)
    pixels.withUnsafeBytes { p in
      for (i, t) in [plates[slot].ground, plates[slot].cast, plates[slot].sign, plates[slot].bare].prefix(kind == .battle ? 4 : 3).enumerated() {
        t.replace(region: region, mipmapLevel: 0, withBytes: p.baseAddress! + i * count * 4,
                  bytesPerRow: TransformWidth * 4)
      }
    }
    return true
  }

  private func spread() {
    guard let group else { return }
    let side = Int(TransformSide)
    if boards.isEmpty { boards = (0..<4).compactMap { _ in TransformGroup.page(device) } }
    guard !boards.isEmpty else { return }
    group.changed = true
    sheet = (sheet + 1) % boards.count
    boards[sheet].replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, withBytes: group.board, bytesPerRow: side * 4)
    shown = boards[sheet]
  }
  /// Puts a group that has just come in to use.
  private func dress() {
    guard let group else { return }
    shown = group.drawing
    if group.changed || transformPaint(group.world, &group.board, &group.roof) { spread() }
  }
  /// Called for every frame of the field, flat or not. Looks for the pieces as soon as a
  /// place is there, and again every few steps, so that a flip finds them ready.
  func prepare(_ game: Session, _ loaded: [(id: Int32, mesh: MTLBuffer, offset: V2)]?,
               _ parts: (V2) -> [TransformGroup.Key: TransformGroup.Part]) {
    // The pieces need no pipelines, so they are looked for while those are still being built.
    guard let profile = game.profile as? EmeraldProfile, !active || kind == .field && group == nil else { return }
    var x: Float = 0, z: Float = 0
    guard transformSpot(&x, &z) else { return }
    let at = V2(x, z)
    if let loaded { sheets = loaded.map { .init(id: $0.id, mesh: ObjectIdentifier($0.mesh), offset: $0.offset) } }
    if active {
      group = groupsHere.find(at, within: 8, sheets, parts)
      dress()
      if group == nil { groupsHere.hurry() }
    } else {
      turn += 1
      guard turn % 4 == 0, !groupsHere.busy, groupsHere.find(at, within: 4, sheets, parts) == nil else { return }
    }
    if group == nil, !groupsHere.busy {
      groupsHere.request(at, doors: profile.follow.doors, parts: parts(at), sheets: sheets, urgent: active)
    }
  }

  /// Keeps the 3D side continuous when its analog position gives way to whole tiles.
  func carry(_ poses: inout [Int32: Pose], _ position: inout V2) {
    if active {
      if rebase {
        rebase = false
        start = max(0.05, progress)
        func small(_ v: V2) -> V2 { simd_length(v) < 3 ? v : .zero }
        if let hero, let now = poses[255]?.position { slip = small(hero - now) }
        if let eye { drift = small(eye - position) }
      }
      let hold = smooth(progress / start, 0.25, 1)
      poses[255]?.position += slip * hold
      position += drift * hold
    }
    fighters = [slots.0, slots.1].compactMap { poses[$0] }.map {
      (SIMD3($0.position.x, $0.lift, $0.position.y), 1.2 * $0.scale)
    }
    hero = poses[255]?.position
    eye = position
  }
  /// Remembers where each side was last drawn, so both ends of the move line up.
  func settle(original: Bool, rect: CGRect, focus: SIMD2<Float>) {
    if original {
      flatRect = rect
    } else if !active {
      self.focus = focus
    } else if focus != awaited {
      // Turned round midway, the layout needs a frame or two to follow. Until it
      // rests, its framing belongs to neither side and would flash the camera.
      (awaited, calm) = (focus, 0)
    } else {
      calm += 1
      if calm > 3 { self.focus = focus }
    }
  }
  func view(_ focus: SIMD2<Float>) -> SIMD2<Float> { active ? self.focus : focus }

  private func ease(_ x: Float) -> Float {
    let t = min(1, max(0, x))
    return t * t * t * (t * (t * 6 - 15) + 10)
  }
  /// Moves the finished 3D camera back toward the cartridge's overhead drawing.
  func bend(_ clip: inout simd_float4x4, _ eye: inout SIMD4<Float>, width: Double, height: Double,
            rect: CGRect, clear: SIMD4<Float>) {
    guard active else { return }
    if kind == .fade { uniform.view = SIMD4(0, 0, 0, swept ? 1 : 0) }
    size = SIMD2(Float(width), Float(height))
    let box = (seat ?? (flatRect.isEmpty ? rect : flatRect)).applying(CGAffineTransform(scaleX: width, y: height))
    let s = min(box.width / 240, box.height / 160) * 0.96
    let tile = SIMD2<Float>(Float(32 * s / width), Float(32 * s / height))
    let middle = SIMD2<Float>(Float(2 * box.midX / width - 1), Float(1 - 2 * box.midY / height))
    uniform.state = SIMD4(progress, ease((progress - 0.35) / 0.65), size.x, size.y)
    uniform.rect = SIMD4(
      Float((box.midX - 120 * s) / width), Float((box.midY - 80 * s) / height),
      Float(240 * s / width), Float(160 * s / height))
    guard staged else { return }
    let battle = kind == .battle && fighters.count == 2
    var anchor = SIMD3<Float>(picture.x, 0, picture.z)
    if battle {
      anchor = (fighters[0].foot + fighters[1].foot) * 0.5
      anchor.y = 0
    }
    let t = clip.transpose
    func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
    let rows = (t[0], t[1], t[3])
    let depth = dot(xyz(rows.2), anchor) + rows.2.w
    guard depth > 0.1 else { return }
    let way = progress * loose
    let e = smooth(pow(max(0, way) / 0.8, 0.85), 0, 1)
    // Everything is relative to the anchor's own depth, which removes the
    // difference between a drawing with no perspective and a camera with it.
    let forward = normalize(xyz(rows.2))
    let k = length(xyz(rows.2)) / depth
    let c = SIMD2((dot(xyz(rows.0), anchor) + rows.0.w) / depth, (dot(xyz(rows.1), anchor) + rows.1.w) / depth)
    let gx = xyz(rows.0) / depth - c.x * k * forward, gy = xyz(rows.1) / depth - c.y * k * forward
    let up = normalize(gy - forward * dot(gy, forward))
    let right = cross(forward, up)
    let far = simd_quatf(simd_float3x3(right, up, -forward))
    var near = simd_quatf(simd_float3x3(SIMD3(1, 0, 0), SIMD3(0, 0, -1), SIMD3(0, 1, 0)))
    var size0 = tile, middle0 = middle, k0: Float = 0
    if battle {
      // The battle drawing already looks across the ground. Flatten the lens
      // and raise it slightly, then fit it to where the two sprites stand.
      near = far * simd_quatf(angle: -0.17, axis: SIMD3(1, 0, 0))
      k0 = 0.3 * k
      let b = simd_float3x3(near)
      size0 = tile * 3.1
      let feet = sprites().map { c in
        middle + SIMD2(((c.left + c.right) / 2 - 120) / 16 * tile.x, (80 - c.bottom) / 16 * tile.y)
      }
      let spots = fighters.map { fighter -> SIMD2<Float> in
        let d = fighter.foot - anchor
        return SIMD2(dot(d, b[0]), dot(d, b[1])) / (1 - k0 * dot(d, b[2]))
      }
      if feet.count == 2, abs(spots[1].x - spots[0].x) > 0.3 {
        let fit = (feet[1].x - feet[0].x) / (spots[1].x - spots[0].x)
        size0 *= min(1.6, max(0.6, fit / size0.x))
      }
      if feet.count == 2 {
        middle0 = ((feet[0] - size0 * spots[0]) + (feet[1] - size0 * spots[1])) * 0.5
      }
    }
    func compose(_ e: Float) -> simd_float4x4 {
      // The tilt runs ahead, so that the first figure is seen to stand up.
      let turn = simd_float3x3(simd_slerp(near, far, battle ? e : smooth(way, 0, Self.beat.tilt)))
      let r = turn[0], u = turn[1], f = -turn[2]
      func blend(_ a: Float, _ b: Float) -> Float { a * pow(max(b, 1e-4) / a, e) }
      let ax = blend(size0.x, dot(gx, right)), ay = blend(size0.y, dot(gy, up))
      let kk = k0 + (k - k0) * e
      let cc = middle0 + (c - middle0) * e
      let wide = r * ax + u * (dot(gx, up) * e) + f * (dot(gx, forward) * e)
      let tall = u * ay + r * (dot(gy, right) * e) + f * (dot(gy, forward) * e)
      let first: Float = max(-34, kk > 0 ? -0.965 / kk : -34), end: Float = 74
      let slope = (1 + kk * end) / (end - first)
      func row(_ g: SIMD3<Float>, _ base: Float) -> SIMD4<Float> { SIMD4(g, base - dot(g, anchor)) }
      return simd_float4x4(rows: [
        row(wide + f * (kk * cc.x), cc.x), row(tall + f * (kk * cc.y), cc.y),
        row(f * slope, -first * slope), row(f * kk, 1),
      ])
    }
    clip = compose(e)
    let lens = SIMD3(eye.x, eye.y, eye.z)
    if !battle {
      let above = anchor + SIMD3<Float>(0, distance(lens, anchor), 0)
      eye = SIMD4(above + (lens - above) * e, eye.w)
    }

    uniform.inverse = clip.inverse
    uniform.cart = SIMD4(picture.x, picture.z, 0.8, battle ? 1 : 0)
    // The land and the surround change evenly. Only the pieces draw the eye.
    uniform.calm = SIMD4(
      hollow && !battle ? smooth(progress, 0.55, 0.61) : smooth(progress, 0.1, Self.beat.paint), smooth(progress, 0.04, 0.4),
      smooth(progress, 0.22, 0.7), hollow && !battle ? 0 : smooth(progress, 0.05, 0.6))
    uniform.clear = clear
    uniform.view = SIMD4(
      smooth(progress, 0.1, 0.6) * .pi / 2, smooth(progress, 0.4, 0.85), 1 - smooth(progress, 0, 0.13), hollow && !battle ? 1 : 0)
    uniform.board = SIMD4(0, 0, 0, min(1, progress / Self.beat.arrive))
    if let map, !battle {
      uniform.board = SIMD4(
        (16 * (picture.x - Float(map.pointee.left))).rounded() - 112,
        (16 * (picture.z - Float(map.pointee.top))).rounded() - 72, Float(TransformSide), min(1, progress / Self.beat.arrive))
    }
    if battle {
      let half = SIMD2<Float>(7.5 * tile.x, 5 * tile.y)
      uniform.project = simd_float4x4(rows: [
        SIMD4(1 / half.x, 0, 0, -middle.x / half.x), SIMD4(0, 1 / half.y, 0, -middle.y / half.y),
        SIMD4(0, 0, 1, 0), SIMD4(0, 0, 0, 1),
      ]) * compose(0)
      flat = compose(0)
      seat(clip, middle, tile, e)
    } else {
      stand()
    }
    feel()
  }

  /// One piece at one moment. t runs from lying in the picture to standing as a model.
  private func turn(_ piece: inout Piece, _ t: Float, standing: Bool = false) {
    let u = min(1, max(0, (t - 0.2) / 0.62)), v = min(1, max(0, (t - 0.82) / 0.18))
    // A quick turn that swings a few degrees too far and comes back.
    let spin = .pi * ease(u) + 0.15 * sin(.pi * v) * (1 - v)
    let hinge = standing ? .pi / 2 : .pi / 2 * smooth(t, 0, 0.44)
    let hop = standing ? 0 : 0.16 * sin(.pi * smooth(t, 0.05, 0.86))
    piece.turn = SIMD4(hinge, spin, hop, 0.04 + 0.96 * smooth(spin, 1.65, 3.1))
    piece.form.x = 1 - 0.05 * sin(.pi * v) * (1 - v)
    piece.form.z = spin >= .pi / 2 ? 1 : 0
    piece.form.y = 0
    piece.place.w = 1
  }
  /// A building at one moment. The page rises whole on its front edge, then opens
  /// backwards, a little too far, and settles. Nothing turns and nothing comes apart.
  /// The shader gives every point its own share of the way, see transformPop.
  private func pop(_ piece: inout Piece, _ t: Float, _ p: TransformPiece, _ tint: SIMD4<Float>) {
    piece.tint = tint
    guard let map else { return }
    let ground = p.low < 100 ? p.low : 0
    let open = min(1, max(0, (t - 0.36) / 0.64))
    piece.turn = SIMD4(.pi / 2 * smooth(t, 0, 0.4), open, ground * sin(uniform.view.x), 1)
    // Drawing and model are not quite the same size. They agree while they share the page.
    func agree(_ x: Float) -> Bool { x > 0.75 && x < 1.3 }
    let fit = (p.base - Float(map.pointee.top) + (8 - Float(p.top)) / 16) / max(0.1, p.rise - 0.8 * ground)
    let stretch = Float(p.right - p.left) / 16 / max(0.1, p.to - p.from)
    if agree(stretch) {
      (piece.place.x, piece.place.y) = (stretch, Float(p.left) / 16 + Float(map.pointee.left) - 0.5 - p.from * stretch)
    } else { (piece.place.x, piece.place.y) = (1, 0) }
    piece.form = SIMD4(agree(fit) ? fit : 1, 1 + min(1, max(0, (open - 0.22) / 0.76)), open > 0 ? 1 : 0, 1 + ground)
    piece.place.w = 1
  }
  /// Chimneys, domes and spires come up through the roof once it lies in place, finished
  /// from the start. Until then the drawing shows them.
  private func crown(_ piece: inout Piece, _ p: TransformPiece) {
    let e = min(1, max(0, (piece.turn.y - 0.52) / 0.44)), back = 1 + 1.8 * pow(e - 1, 3) + 0.8 * pow(e - 1, 2)
    piece.turn.z -= (1 - back) * (p.high - p.low + 0.1)
    piece.turn.w = 2
    if e <= 0 { piece.form.z = 0 }
  }
  private func hash(_ a: Int, _ b: Int) -> Float {
    let v = sin(Float(a) * 12.9898 + Float(b) * 78.233) * 43758.547
    return v - floor(v)
  }
  private func moment(_ delay: Float, _ length: Float = Transform.beat.turn) -> Float { min(1, max(0, (progress - delay) / length)) }
  /// Wide buildings are heavier than cottages.
  private func weight(_ p: TransformPiece) -> Float { Self.beat.weight + 0.08 * smooth(p.wide, 4, 9) }
  /// What opens as a page instead of turning over: buildings, and anything as large.
  private func big(_ p: TransformPiece) -> Bool {
    p.house || p.wide >= 3 && (indoor || p.deep >= 2)
  }
  private func stand() {
    pieces = [Piece](repeating: Piece(), count: Self.many)
    if let map { withUnsafeBytes(of: &map.pointee.pieces) { raw in
      let own = raw.bindMemory(to: TransformPiece.self)
      if delays.isEmpty {
        // The player goes first, then roughly near to far, loosely enough that
        // neighbours overlap and no line or ring can be read in the order.
        let order = (1..<own.count).sorted {
          hypot(own[$0].x - picture.x, own[$0].z - picture.z) < hypot(own[$1].x - picture.x, own[$1].z - picture.z)
        }
        delays = [Float](repeating: 0, count: own.count)
        // A letter box or a sign right beside a house opens with it, not on its own.
        lead = own.indices.map { i in
          let p = own[i]
          guard i > 0, i <= map.pointee.count, !p.house, p.under == 0, p.wide * p.deep < 1.5, !indoor else { return i }
          return (1...Int(map.pointee.count)).first { j in
            let h = own[j]
            return h.house && h.low < 100 && abs(p.x - h.x) - h.wide / 2 < 1 && p.base <= h.base + 0.1 && p.base > h.base - 1.1
          } ?? i
        }
        let seen = max(1, order.filter { $0 <= map.pointee.count && own[$0].right > own[$0].left }.count - 1)
        for (rank, i) in order.enumerated() {
          let place = min(1, Float(rank) / Float(seen))
          let order = (1 - Self.beat.wild) * place + Self.beat.wild * hash(Int(own[i].x * 2), Int(own[i].z * 2))
          delays[i] = lead[i] != i ? 0 : big(own[i]) ? Self.beat.close + (1 - Self.beat.close) * order - weight(own[i]) : Self.beat.first + Self.beat.spread * order
        }
        for i in own.indices where lead[i] != i { delays[i] = delays[lead[i]] }
      }
      for i in 1..<own.count where i <= map.pointee.count {
        let p = own[i], seen = p.right > p.left
        guard sorted, p.low < 100 else { continue }
        pieces[i].place = SIMD4(p.x, p.z, p.base, 0)
        let o = uniform.board
        pieces[i].rect = seen ? SIMD4(Float(p.left), Float(p.top), Float(p.right), Float(p.bottom)) - SIMD4(o.x, o.y, o.x, o.y) : .zero
        // Off the picture there is nothing to turn over. It stands behind the glass.
        let opens = lead[i] != i || big(p)
        let t = seen ? opens ? moment(delays[i], weight(own[lead[i]])) : moment(delays[i]) : 1
        if opens, t < 1 {
          pop(&pieces[i], t, p, group?.tints[i] ?? .zero)
          continue
        }
        turn(&pieces[i], t)
        pieces[i].form.w = seen && sorted ? 1 : 0
        pieces[i].turn.z += p.low * sin(uniform.view.x) * (pieces[i].form.z > 0.5 ? 0 : 1)
      }
      for i in 1..<own.count where own[i].under > 0 {
        pieces[i] = pieces[Int(own[i].under)]
        pieces[i].rect = .zero
        if pieces[i].form.y > 0 { crown(&pieces[i], own[i]) }
      }
    } }
    turn(&pieces[Self.stranger], moment(Self.beat.first + Self.beat.spread))
    pieces[Self.stranger].form.w = 1
    // People get up from the hero outwards, his neighbours right behind him.
    let cards = sprites(), hero = cards.first { $0.id == 255 }.map { V2($0.x, $0.z) } ?? V2(picture.x, picture.z)
    for (i, c) in cards.enumerated() where c.right > c.left {
      pieces[Self.sprite + i].place = SIMD4(c.x, c.z, c.z + 0.5, 0)
      pieces[Self.sprite + i].rect = SIMD4(c.left, c.top, c.right, c.bottom)
      turn(&pieces[Self.sprite + i], moment(min(Self.beat.first + Self.beat.spread, Self.beat.hero + (c.id == 255 ? 0 : 0.03 + 0.045 * simd_distance(V2(c.x, c.z), hero)))))
      pieces[Self.sprite + i].form.w = 1
      pieces[Self.sprite + i].tint.x = step(c)
    }
  }
  /// A page that still lies down is drawn over the land, and would hide whoever stands on
  /// the doorstep. They come forward as far as the page does, unless a house stands before them.
  private func step(_ c: TransformCard) -> Float {
    guard let map else { return 0 }
    return withUnsafeBytes(of: &map.pointee.pieces) { raw in
      var pull: Float = 0
      for (i, p) in raw.bindMemory(to: TransformPiece.self).enumerated() where p.house && p.low < 100 && pieces[i].form.y > 0 {
        guard abs(c.x - p.x) < p.wide / 2 + 0.6 else { continue }
        let front = c.z - p.base
        if front < 0, front > -p.deep - 3 { return 0 }
        if front >= 0, front < 2 { pull = max(pull, 0.6 + 3.2 * (1 - smooth(pieces[i].turn.x, 0.15, 1.3))) }
      }
      return pull
    }
  }

  /// How much of a fighter's shadow there is yet: none before the figure itself.
  func footing(_ slot: Int) -> Float {
    guard staged, kind == .battle else { return 1 }
    return smooth(moment(slot == 0 ? 0.14 : 0.3), 0.5, 0.85)
  }
  private func sprites() -> [TransformCard] {
    withUnsafeBytes(of: picture.cards) {
      Array($0.bindMemory(to: TransformCard.self).prefix(Int(picture.count)))
    }
  }
  /// Moves each fighter's sprite from its place in the drawing to its figure.
  private func seat(_ clip: simd_float4x4, _ middle: SIMD2<Float>, _ tile: SIMD2<Float>, _ e: Float) {
    pieces = [Piece](repeating: Piece(), count: Self.many)
    for (i, c) in sprites().prefix(2).enumerated() where c.right > c.left {
      let slot = min(1, Int(c.id))
      let foot = clip * SIMD4(fighters[slot].foot, 1)
      let head = clip * SIMD4(fighters[slot].foot + SIMD3(0, fighters[slot].tall, 0), 1)
      guard foot.w > 0, head.w > 0 else { continue }
      let from = SIMD4(middle.x + (c.left - 120) / 16 * tile.x, middle.y + (80 - c.top) / 16 * tile.y,
                       middle.x + (c.right - 120) / 16 * tile.x, middle.y + (80 - c.bottom) / 16 * tile.y)
      let high = abs(head.y / head.w - foot.y / foot.w)
      let wide = high * tile.x / tile.y * (c.right - c.left) / max(1, c.bottom - c.top)
      let x = foot.x / foot.w, y = foot.y / foot.w - 0.06 * high
      let to = SIMD4(x - wide / 2, y + high * 1.04, x + wide / 2, y)
      // The sprite reaches its figure's feet by the time it is seen edge-on.
      let delay: Float = slot == 0 ? 0.14 : 0.3
      let quad = from + (to - from) * smooth(progress, 0, delay + 0.5 * Self.beat.turn)
      let rect = SIMD4(c.left, c.top, c.right, c.bottom)
      pieces[Self.sprite + i].place = quad
      pieces[Self.sprite + i].rect = rect
      turn(&pieces[Self.sprite + i], moment(delay), standing: true)
      pieces[Self.sprite + i].place = quad
      pieces[Self.sprite + i].form.y = max(0.001, head.z / head.w - 0.02)
      pieces[Self.sprite + i].form.w = 1

      // Its platform lies on the ground, so it follows the lens like the ground does.
      let d = discs[(4 * i)..<(4 * i + 4)].map(Float.init)
      guard d[2] > d[0] else { continue }
      let back = flat.inverse
      func floor(_ x: Float, _ y: Float) -> SIMD3<Float>? {
        let at = SIMD2(middle.x + (x - 120) / 16 * tile.x, middle.y + (80 - y) / 16 * tile.y)
        let a = back * SIMD4(at.x, at.y, 0, 1), b = back * SIMD4(at.x, at.y, 1, 1)
        let p = SIMD3(a.x, a.y, a.z) / a.w, ray = SIMD3(b.x, b.y, b.z) / b.w - p
        guard abs(ray.y) > 1e-6 else { return nil }
        let q = clip * SIMD4(p - ray * (p.y / ray.y), 1)
        return q.w > 0 ? SIMD3(q.x, q.y, q.z) / q.w : nil
      }
      let cx = (d[0] + d[2]) / 2, cy = (d[1] + d[3]) / 2
      guard let l = floor(d[0], cy), let r = floor(d[2], cy), let t = floor(cx, d[1]), let b = floor(cx, d[3])
      else { continue }
      let roll = min(1, max(0, (progress - (slot == 0 ? 0.1 : 0.2)) / 0.3))
      guard roll > 0, roll < 1 else {
        pieces[1 + i].form.w = roll > 0 ? 1 : 0
        pieces[1 + i].rect = .zero
        continue
      }
      let angle = .pi / 2 * smooth(roll, 0, 1), rise = 0.35 * abs(t.y - b.y) * sin(.pi * roll)
      pieces[1 + i].place = SIMD4(l.x, t.y, r.x, b.y)
      pieces[1 + i].rect = SIMD4(d[0], d[1], d[2], d[3])
      pieces[1 + i].turn = SIMD4(angle, 0, rise, 1)
      pieces[1 + i].form = SIMD4(1, max(0.001, b.z - 0.004), 0, 1)
    }
  }

  /// Sends the finished scene to a picture of its own while the last one is still showing.
  func target(_ pass: MTLRenderPassDescriptor, glass: MTLTexture?) -> MTLTexture? {
    let color = pass.colorAttachments[0]!
    guard let texture = color.resolveTexture ?? color.texture else { return nil }
    if stage?.width != texture.width || stage?.height != texture.height {
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .bgra8Unorm_srgb, width: texture.width, height: texture.height, mipmapped: true)
      d.storageMode = .private
      d.usage = [.renderTarget, .shaderRead]
      stage = device.makeTexture(descriptor: d)
    }
    self.glass = glass
    if color.resolveTexture != nil { color.resolveTexture = stage } else { color.texture = stage }
    return stage
  }
  func pipeline(casting: Bool, cuts: Bool) -> MTLRenderPipelineState? {
    guard staged, let pipelines else { return nil }
    if !casting, let arena = arenas[groups] { return cuts ? arena.field : arena.solid }
    return casting ? (cuts ? pipelines.shadow : pipelines.solidShadow) : (cuts ? pipelines.field : pipelines.solid)
  }
  private var staged: Bool { active && (kind == .field || kind == .battle) }
  var shore: MTLRenderPipelineState? { staged ? pipelines?.shore : nil }
  var ink: MTLRenderPipelineState? { staged ? pipelines?.ink : nil }
  var lens: MTLRenderPipelineState? { staged ? pipelines?.lens : nil }
  private func bind(_ enc: MTLRenderCommandEncoder) {
    enc.setVertexBytes(&uniform, length: MemoryLayout<Uniform>.stride, index: 9)
    enc.setFragmentBytes(&uniform, length: MemoryLayout<Uniform>.stride, index: 9)
    let now = plates[slot]
    enc.setFragmentTexture(now.ground, index: 8)
    enc.setFragmentTexture(now.cast, index: 9)
    enc.setFragmentTexture(now.sign, index: 10)
    enc.setFragmentTexture(glass, index: 11)
    enc.setFragmentTexture(shown ?? now.bare, index: 12)
    enc.setFragmentTexture(group?.from ?? blank, index: 13)
    if pieces.count != Self.many { pieces = [Piece](repeating: Piece(), count: Self.many) }
    let bytes = Self.many * MemoryLayout<Piece>.stride
    if stock.isEmpty { stock = plates.compactMap { _ in device.makeBuffer(length: bytes, options: .storageModeShared) } }
    if slot < stock.count {
      stock[slot].contents().copyMemory(from: pieces, byteCount: bytes)
      enc.setVertexBuffer(stock[slot], offset: 0, index: 12)
      enc.setFragmentBuffer(stock[slot], offset: 0, index: 12)
    }
    loose(enc)
  }
  /// Before the scene: uniforms, and the picture wherever no geometry will land.
  func open(_ enc: MTLRenderCommandEncoder, casting: Bool) {
    guard staged, let pipelines else { return }
    bind(enc)
    if casting { return }
    enc.setDepthStencilState(pipelines.over)
    enc.setRenderPipelineState(pipelines.open)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
  }
  /// Parts of the map mesh belong to whichever piece they stand on.
  func tag(_ enc: MTLRenderCommandEncoder, mesh: MTLBuffer, vertex: Int, start: Int, count: Int,
           at: V2, radius: Float, shift: V2, whole: Bool, land: Bool) {
    guard staged else { return }
    var piece: Int32 = 0
    if kind == .field, !land, let map, hypot(at.x - picture.x, at.y - picture.z) < radius + Float(TransformSpan) * 0.7 {
      if whole {
        // An instance of one tree. Its place says which.
        let i = Int((at.x + 0.5).rounded(.down)) - Int(map.pointee.left)
        let j = Int((at.y + 0.5).rounded(.down)) - Int(map.pointee.top), n = Int(TransformSpan)
        if sorted, i >= 0, j >= 0, i < n, j < n {
          piece = withUnsafeBytes(of: &map.pointee.base) { Int32($0[j * n + i]) }
          withUnsafeMutableBytes(of: &map.pointee.pieces) {
            $0.bindMemory(to: TransformPiece.self)[Int(piece)].low = 0
          }
        }
      } else {
        let key = TransformGroup.Key(mesh: ObjectIdentifier(mesh), vertex: vertex, shift: shift)
        if let offset = group?.tags[key], let labels = group?.labels {
          enc.setVertexBuffer(labels, offset: offset, index: 10)
          piece = -1
        }
      }
    }
    enc.setVertexBytes(&piece, length: 4, index: 11)
  }
  /// People and creatures find the sprite they were drawn as.
  func tag(_ enc: MTLRenderCommandEncoder, actor: Int32, at: V2) {
    guard staged else { return }
    var piece = Int32(Self.stranger), best: Float = 0.75
    for (i, c) in sprites().enumerated() where c.right > c.left {
      if kind == .battle {
        if (c.id == 0 ? slots.0 : slots.1) == actor { piece = Int32(Self.sprite + i) }
      } else {
        let d = c.id == actor ? 0 : distance(V2(c.x, c.z), at)
        if d < best {
          best = d
          piece = Int32(Self.sprite + i)
        }
      }
    }
    enc.setVertexBytes(&piece, length: 4, index: 11)
  }
  func loose(_ enc: MTLRenderCommandEncoder) {
    guard staged else { return }
    var none: Int32 = 0
    enc.setVertexBytes(&none, length: 4, index: 11)
    enc.setVertexBytes(&none, length: 4, index: 10)
  }
  /// After the scene: the cutouts, then the windows that sit on the screen.
  func close(_ enc: MTLRenderCommandEncoder, clip: simd_float4x4, casting: Bool) {
    guard staged, let pipelines else { return }
    var clip = clip
    if !casting || kind == .field {
      enc.setDepthStencilState(pipelines.near)
      enc.setRenderPipelineState(casting ? pipelines.paper : pipelines.card)
      enc.setVertexBytes(&clip, length: 64, index: 2)
      enc.setCullMode(.none)
      enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: Self.many)
    }
    if casting { return }
    if progress < 0.15 {
      enc.setDepthStencilState(pipelines.over)
      enc.setRenderPipelineState(pipelines.sign)
      enc.setViewport(MTLViewport(
        originX: Double(uniform.rect.x * size.x), originY: Double(uniform.rect.y * size.y),
        width: Double(uniform.rect.z * size.x), height: Double(uniform.rect.w * size.y),
        znear: 0, zfar: 1))
      enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
  }
  func dressLens(_ enc: MTLRenderCommandEncoder) {
    enc.setFragmentBytes(&uniform, length: MemoryLayout<Uniform>.stride, index: 9)
  }
  func fade(_ enc: MTLRenderCommandEncoder) {
    guard active, kind == .fade, let pipelines else { return }
    bind(enc)
    enc.setRenderPipelineState(pipelines.fade)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
  }

  /// The last 3D view, still behind the picture, for when its scene has closed.
  func still(_ enc: MTLRenderCommandEncoder, _ view: MTLTexture?, focus: SIMD2<Float>) {
    guard active, kind == .still, let view, let pipelines else { return }
    var plain = Uniform(), settings = SIMD4<Float>(focus.x, focus.y, 0, 0), none = SIMD4<Float>.zero
    plain.state = SIMD4(progress, 1, Float(view.width), Float(view.height))
    var calm = (none, none, none, none)
    enc.setRenderPipelineState(pipelines.still)
    enc.setBlendColor(red: 0, green: 0, blue: 0, alpha: progress)
    enc.setFragmentBytes(&settings, length: 16, index: 0)
    enc.setFragmentBytes(&none, length: 16, index: 1)
    enc.setFragmentBytes(&calm, length: 64, index: 2)
    enc.setFragmentBytes(&plain, length: MemoryLayout<Uniform>.stride, index: 9)
    enc.setFragmentTexture(view, index: 0)
    enc.setFragmentTexture(view, index: 1)
    let sharp = [UInt8](repeating: 0, count: 256)
    enc.setFragmentBytes(sharp, length: 256, index: 3)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
  }
}
