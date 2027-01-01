import Foundation
import Metal
import simd

/// Contours for the rolled steel, shaped keytops and curved drawer apron.
/// Cross sections go from the back of the part to its face in local Z.
extension ArcadeShape {
  fileprivate typealias Ring = (width: Float, height: Float, corner: Float, depth: Float)

  fileprivate static func molding(_ rings: [Ring], cap: Bool = false) -> ArcadeShape {
    typealias P = SIMD3<Float>
    var shape = ArcadeShape()
    // Leave a short straight run at the four tangencies of a circular key.
    let contours = rings.map {
      rounded($0.width, $0.height, min($0.corner, min($0.width, $0.height) * 0.499), steps: 8)
    }
    let sides = contours[0].count
    let size = SIMD2(rings[0].width, rings[0].height)
    func point(_ r: Int, _ j: Int) -> P {
      let p = contours[r][(j + sides) % sides]
      return P(p.x, p.y, rings[r].depth)
    }
    func vertex(_ at: P, _ normal: P) -> ArcadeVertex {
      ArcadeVertex(at, normal, SIMD2(0.5 + at.x / size.x, 0.5 - at.y / size.y))
    }
    for r in rings.indices {
      for j in 0..<sides {
        let p = point(r, j)
        let along = simd_normalize(point(r, j + 1) - p) + simd_normalize(p - point(r, j - 1))
        var across = P.zero
        if r > 0 { across += simd_normalize(p - point(r - 1, j)) }
        if r + 1 < rings.count { across += simd_normalize(point(r + 1, j) - p) }
        let normal = simd_normalize(simd_cross(along, across))
        let k = UInt32(shape.vertices.count)
        shape.vertices.append(vertex(p, normal))
        if r > 0 {
          let next = j + 1 == sides ? k - UInt32(sides - 1) : k + 1
          let n = UInt32(sides)
          shape.indices += [k - n, next - n, k, next - n, next, k]
        }
      }
    }
    if cap, let last = rings.last {
      let k = UInt32(shape.vertices.count)
      shape.vertices.append(vertex(P(0, 0, last.depth), P(0, 0, 1)))
      let base = k - UInt32(sides)
      for j in 0..<sides {
        shape.indices += [k, base + UInt32(j), base + UInt32((j + 1) % sides)]
      }
    }
    return shape
  }

  fileprivate static func switchCap(_ w: Float) -> ArcadeShape {
    molding(
      [
        (w, 18, 6, 0), (w, 18, 6, 2.2), (w - 0.65, 17.35, 5.7, 2.65),
        (w - 1.8, 16.2, 5.1, 2.9), (w - 2.1, 15.9, 4.9, 4.5),
        (w - 3.0, 15, 4.5, 5.7), (w - 5, 13, 3.5, 6.25),
        (w - 6.6, 11.4, 2.7, 6.45),
      ], cap: true)
  }

  fileprivate static func gleam(_ size: Float) -> ArcadeShape {
    let lines = (0..<8).map { i -> SIMD2<Float> in
      let phase = Float(i) * .pi / 4
      return SIMD2(cos(phase), sin(phase)) * (i % 2 == 0 ? size : size * 0.37)
    }
    return .slab(lines, back: -0.4, front: 0.74, bevel: 0.32)
  }
}

/// A seaside arcade cabinet. Drums, backlit wagers, energy gauge and payout
/// follow the same cartridge tick, including during the rise out of the screen.
final class ArcadeSlots {
  typealias P2 = SIMD2<Float>
  typealias P3 = SIMD3<Float>
  private let stage: ArcadeStage
  private let print: MTLTexture?
  private var art: MTLTexture?, drawn = 0
  private var still = [ArcadeItem](), neighbours = [ArcadeItem]()
  private let drum, dial, marquee, button, bulb, bolts, coin, wide, small, pill, pane, counter,
    back, shutter: ArcadeMesh
  private var coins = ArcadeCoins.slots
  private var drawer = [ArcadeItem]()
  private var collection = 0
  private var slide: Float {
    guard collection > 0 else { return 0 }
    let t = min(1, Float(min(collection, 48 - collection)) / 21)
    return -87 * t * t * (3 - 2 * t)
  }
  private var keyDepth = P3.zero
  private var openingIn = 0, gate: Float = 0
  private var tick = 0, owed = 0, joy = 0, last: SlotMachine.Page?
  private var strips = [[Float]](repeating: [], count: 3), speed = [Float](repeating: 0, count: 3)
  private var press = [Float](repeating: 0, count: 3), shine: Float = 0,
    heat = [Float](repeating: 0, count: 10)
  private var view = ArcadeView(), drift = [Float](repeating: 0, count: 7)
  private var seat: CGRect?, rise: Float = 1, light: Float = 1
  private(set) var camera = matrix_identity_float4x4
  private let gold = P3(0.93, 0.48, 0.10), enamel = P3(0.022, 0.153, 0.195)

  init?(_ stage: ArcadeStage) {
    self.stage = stage
    let d = stage.device
    typealias S = ArcadeShape
    func bolt() -> [P2] {
      [P2(1.7, 4), P2(-1.9, -0.6), P2(-0.1, -0.6), P2(-1.7, -4), P2(1.9, 0.6), P2(0.1, 0.6)]
    }
    guard let drum = ArcadeMesh(d, .drum(33.6, radius: 80, reach: 58)),
      let dial = ArcadeMesh(d, .plane(61.4, 103)),
      let marquee = ArcadeMesh(d, .dome(1.92, 1.92, 1.45, rows: 5, columns: 18)),
      let button = ArcadeMesh(
        d,
        .molding(
          [
            (14.8, 14.8, 7.4, 0), (14.8, 14.8, 7.4, 2.6), (14, 14, 7, 3.5), (12.8, 12.8, 6.4, 3.96),
            (11, 11, 5.5, 4.1),
          ], cap: true)),
      let bulb = ArcadeMesh(d, .slab(S.rounded(18.2, 11.9, 3.8), back: 0, front: 2, bevel: 1.25)),
      let bolts = ArcadeMesh(d, .slab(bolt(), back: 0, front: 1.4, bevel: 0.4, steps: 2)),
      let coin = ArcadeMesh(d, ArcadeCoins.shape),
      let wide = ArcadeMesh(d, .switchCap(66)),
      let small = ArcadeMesh(d, .switchCap(42)),
      let pill = ArcadeMesh(d, .slab(S.rounded(37.2, 9.6, 3.4), back: -1, front: 2.1, bevel: 1.05)),
      let pane = ArcadeMesh(d, .plane(1, 1)), let counter = ArcadeMesh(d, .plane(29.2, 22.8)),
      let shutter = ArcadeMesh(
        d, .slab(S.rounded(194, 9.6, 1.1), back: -0.7, front: 0.08, bevel: 0.27)),
      let back = ArcadeMesh(d, .plane(3600, 3600))
    else { return nil }
    self.shutter = shutter
    (self.drum, self.dial, self.marquee, self.button, self.bulb, self.bolts, self.coin) = (
      drum, dial, marquee, button, bulb, bolts, coin
    )
    (self.wide, self.small, self.pill, self.pane, self.counter, self.back) = (
      wide, small, pill, pane, counter, back
    )
    guard let lettering = ArcadeArt.lettering(d, cabinet: true) else { return nil }
    print = lettering

    var body = S()
    var gilt = S()
    var steel = S()
    var black = S()
    var stripes = S()
    var ivory = S()
    var red = S()
    body.add(
      .slab(S.rounded(272, 290, 9, top: 34), back: -128, front: -1.2, bevel: 5, steps: 5),
      .move(0, -13, 0))
    // A rolled porcelain face floats proud of a painted timber surround.
    black.add(.frame(S.rounded(246, 166, 6), thick: 2.4), .move(0, 0, -0.9))
    gilt.add(.frame(S.rounded(243, 163, 4), thick: 1.25, tall: 1.6))
    ivory.add(
      .molding([
        (260, 181, 13, -1.4), (259, 180, 12.5, 0.5), (256, 177, 11, 2.2),
        (252, 173, 9, 2.7), (249, 170, 7.5, 2.4), (246, 167, 6, 0),
      ]))
    for sign: Float in [-1, 1] {
      // Stepped side cheeks and their brass end shoes.
      let edge = simd_float4x4.move(sign * 129, -12, 0)
      red.add(.slab(S.rounded(14, 238, 6), back: -6, front: 4.1, bevel: 3.8), edge)
      gilt.add(.slab(S.rounded(2.2, 158, 1.1), back: 3.8, front: 4.6, bevel: 0.5), edge)
      for y: Float in [-108, 108] {
        gilt.add(
          .slab(S.rounded(15, 16, 4.8), back: -4.5, front: 5.3, bevel: 2.5), edge * .move(0, y, 0))
        red.add(
          .slab(S.rounded(15.2, 3, 1.4), back: 3, front: 5.85, bevel: 0.8), edge * .move(0, y, 0))
      }
    }
    for i in 0..<3 {
      let line = S.rounded(33.2, 73.2, 3)
      let at = simd_float4x4.move(-72 + 40 * Float(i), 4, 0)
      black.add(.frame(S.rounded(35.4, 75.4, 4.1), thick: 1.75), at)
      ivory.add(.frame(S.rounded(34.6, 74.6, 3.7), thick: 1.16, tall: 1.4), at * .move(0, 0, 0.9))
      gilt.add(.frame(line, thick: 0.72, tall: 0.86), at * .move(0, 0, 1.3))
      black.add(.sleeve(line, back: -30, front: 0.4), at)
      black.add(
        .slab(S.rounded(16.8, 16.8, 8.4, steps: 12), back: -1.6, front: 0.28, bevel: 0.2),
        .move(-72 + 40 * Float(i), -48.5, 0))
      gilt.add(.frame(S.rounded(22.9, 22.9, 11.45), thick: 0.82), at * .move(0, -52.5, 1))
      ivory.add(
        .lathe(
          [P2(7.6, 0), P2(7.6, 3.0), P2(8.6, 4.0), P2(10.2, 3.4), P2(11.4, 1.4), P2(11.6, 0)],
          segments: 40),
        .move(-72 + 40 * Float(i), -48.5, 0) * .turn(.pi / 2, P3(1, 0, 0)))
    }
    let display = S.rounded(61.2, 102.8, 3)
    steel.add(.frame(display, thick: 1.3, tall: 1.8), .move(88, -4.4, 0))
    black.add(.sleeve(display, back: -3.4, front: 0.4), .move(88, -4.4, 0))
    for x in [Float(72.6), 103.8] {
      steel.add(.frame(S.rounded(29.2, 22.8, 2), thick: 0.9, tall: 1.3), .move(x, 62, 0))
      black.add(.sleeve(S.rounded(29.2, 22.8, 2), back: -2.4, front: 0.4), .move(x, 62, 0))
    }
    // The cartridge drives all sixteen steps of the power gauge.
    black.add(
      .slab(S.rounded(129, 9.4, 3), back: -1, front: 0.7, bevel: 0.6, steps: 2), .move(-32, 60.2, 0)
    )
    steel.add(.frame(S.rounded(130, 10.4, 3.4), thick: 0.9, tall: 1.4), .move(-32, 60.2, 0.3))
    // The small chaser lights are hidden behind brass sockets until the
    // cabinet unfolds. Each wing runs away from the centre on a win.
    let crest = simd_float4x4.move(-32, 73.4, 0)
    black.add(.slab(S.rounded(174, 12.5, 5.9), back: -1, front: 0.5, bevel: 0.62), crest)
    gilt.add(.frame(S.rounded(174, 12.5, 5.9), thick: 0.75, tall: 0.8), crest * .move(0, 0, 0.5))
    let plate: [P2] = [P2(28, 5), P2(-28, 5), P2(-21, -5.35), P2(21, -5.35)]
    red.add(.slab(plate, back: 0.25, front: 2.2, bevel: 0.74), crest)
    gilt.add(.frame(plate, thick: 0.64), crest * .move(0, 0, 1.97))
    // Three little enamel sevens, struck in relief on the marquee.
    let crown = [P2(-3.5, 1.12), P2(3.19, 1.12), P2(3.55, 3.14), P2(-3.15, 3.14)]
    let leg = [P2(-2.5, -3.43), P2(0.27, -3.43), P2(3.2, 1.27), P2(0.64, 1.27)]
    for j: Float in [-1, 0, 1] {
      let at = crest * .move(j * 8.36, 0, 2.16)
      ivory.add(.slab(crown, back: -0.14, front: 0.72, bevel: 0.22), at)
      ivory.add(.slab(leg, back: -0.14, front: 0.66, bevel: 0.18), at)
    }
    for sign: Float in [-1, 1] {
      gilt.add(
        .slab(S.rounded(7.7, 1, 0.49), back: 2.1, front: 2.58, bevel: 0.19),
        crest * .move(sign * 17.43, 0, 0))
      gilt.add(.gleam(4.3), crest * .move(sign * 33, 0, 1.65))
      for j in 0..<6 {
        let x = sign * (42 + Float(j) * 7.42)
        gilt.add(
          .frame(S.rounded(4.5, 4.5, 2.25, steps: 4), thick: 0.48, tall: 0.61),
          crest * .move(x, 0, 0.96))
      }
    }
    for x in [Float(-108), 44] {
      for y in [Float(47.5), 28, 4.5, -20, -39.5] {
        gilt.add(
          .frame(S.rounded(18.9, 12.7, 4.2), thick: 0.80, tall: 1.2), .move(x, y, 0.2))
      }
    }
    // A stamped two-level surround around each bakelite key.
    let keybed = simd_float4x4.move(0, -88.6, 19) * .turn(-1.20, P3(1, 0, 0))
    for x: Float in [-90, -42, 78] {
      let width: Float = x == 78 ? 66 : 42
      black.add(
        .slab(S.rounded(width + 5, 23, 8), back: -3.8, front: 1.35, bevel: 1.2),
        keybed * .move(x, 0, 0))
      gilt.add(
        .frame(S.rounded(width + 4.4, 22.4, 8.2), thick: 0.96, tall: 0.75),
        keybed * .move(x, 0, 1.1))
    }
    for x: Float in [6, 82] {
      let slot = simd_float4x4.move(x, -71.8, 0.27)
      black.add(.slab(S.rounded(40.6, 12.6, 5), back: -1, front: 0.67, bevel: 0.55), slot)
      gilt.add(.frame(S.rounded(40, 12, 4.8), thick: 0.56, tall: 0.66), slot)
    }
    // An inset between the main keys holds the same pressed star as the tray.
    let centre = keybed * .move(12, 0, 0)
    for sign: Float in [-1, 1] {
      for j in 0..<3 {
        let span: Float = 16 - Float(j) * 4
        gilt.add(
          .slab(S.rounded(span, 1.12, 0.56), back: -2, front: 0.85, bevel: 0.4),
          centre * .move(sign * (10 + span / 2), 3.3 - Float(j) * 3.3, 0))
      }
    }
    gilt.add(.gleam(7.25), centre * .move(0, 0, 0.4))
    for x: Float in [-114, 51, 114] {
      for y: Float in [-58, 55] {
        let at = simd_float4x4.move(x, y, 0.5)
        steel.add(.dome(1.28, 1.28, 0.55, rows: 4, columns: 20), at)
        black.add(
          .slab(S.rounded(1.52, 0.34, 0.16), back: 0, front: 0.13, bevel: 0.06),
          at * .move(0, 0, 0.47) * .turn(x * 0.37, P3(0, 0, 1)))
      }
    }
    // The desk under the face, the mouth the coins fall from, and the dish that catches them.
    body.add(
      .slab(
        [P2(37, -4), P2(2, 9), P2(-2, 9), P2(-2, -14), P2(33, -14), P2(37, -11)], back: -119,
        front: 119, bevel: 2.5),
      .move(0, -91, 0) * .turn(-.pi / 2, P3(0, 1, 0)))
    // An overhanging porcelain ledge curves around the inclined keybed.
    ivory.add(
      .molding([
        (244, 38, 9, -8), (244, 38, 9, -4), (242, 36, 8, -1.75),
        (240, 34, 7, -0.36), (237, 31, 6, 0.18), (230, 24, 3, -1.4),
      ]), keybed)
    red.add(
      .slab(S.rounded(240, 7.5, 3.7), back: -8, front: 1.55, bevel: 1.2), .move(0, -101, 36.3))
    gilt.add(
      .slab(S.rounded(236, 1.4, 0.7), back: 0, front: 1.45, bevel: 0.55), .move(0, -99, 37.3))
    let lip = S.rounded(216, 85, 10)
    let dish = simd_float4x4.move(0, -158.4, 45.5) * .turn(-.pi / 2, P3(1, 0, 0))
    var tub = S()
    var bin = S()
    var lock = S()
    var edge = S()
    var handle = S()
    var rim = S()
    tub.add(.slab(lip, back: -6, front: 2.4, bevel: 0.5), dish)
    tub.add(.sleeve(lip, back: 0, front: 22), dish)
    // The rolled lip flares outwards then folds over the felt. The handles
    // and braces stay outside the simulated coin volume, even at the corners.
    bin.add(
      .molding([
        (214, 83, 12, -9), (219, 88, 13, -7.4), (224, 93, 14, -2),
        (230, 99, 17, 14), (230, 99, 17, 19), (228, 97, 16, 21),
        (216, 85, 10, 21.8),
      ]), dish)
    rim.add(
      .molding([
        (229.5, 98.5, 17, 12), (231.5, 100.5, 18, 14), (232, 101, 18.25, 19),
        (230, 99, 17, 21.85), (227, 96, 15.5, 23.3), (220, 89, 12, 23.3),
        (216, 85, 10, 21.5),
      ]), dish)
    edge.add(.frame(S.rounded(218, 87, 11), thick: 1.1, tall: 1.1), dish * .move(0, 0, 22.78))
    edge.add(.frame(S.rounded(231, 100, 17.5), thick: 0.86), dish * .move(0, 0, 13.4))
    for sign: Float in [-1, 1] {
      let cap = simd_float4x4.move(sign * 124, -130, 25)
      red.add(.slab(S.rounded(15, 37, 7.45), back: -24, front: 8, bevel: 4.8), cap)
      gilt.add(.frame(S.rounded(9.8, 29.4, 4.9), thick: 0.85), cap * .move(0, 0, 7.4))
      ivory.add(.dome(2.6, 2.6, 1.4), cap * .move(0, 6, 8.2))
      let leading = simd_float4x4.move(sign * 94, -155.1, 92.7)
      handle.add(.slab(S.rounded(13.2, 16.2, 4.8), back: -8, front: 3.2, bevel: 2.6), leading)
      edge.add(.dome(2.2, 2.2, 0.9), leading * .move(0, 0, 3.3))
    }
    let pull = simd_float4x4.move(0, -154, 93.8)
    lock.add(.slab(S.rounded(82, 14, 6.9), back: -6, front: 1, bevel: 0.9), pull)
    edge.add(.frame(S.rounded(82, 14, 6.9), thick: 1.0, tall: 0.85), pull * .move(0, 0, 0.87))
    for sign: Float in [-1, 1] {
      edge.add(.gleam(3.7), pull * .move(sign * 28, 0, 1.6))
    }
    black.add(.slab(S.rounded(237, 44, 5), back: -9, front: -0.25, bevel: 2.1), .move(0, -149, 0))
    ArcadeFeed.slots.build(&body, &black, &steel, &gilt)
    body.add(.slab(S.rounded(214, 14, 3), back: -21, front: 0, bevel: 1.6), .move(0, -108, 23))

    stripes.add(.plane(240, 160, columns: 60, rows: 40))

    guard let bodyMesh = ArcadeMesh(d, body), let giltMesh = ArcadeMesh(d, gilt),
      let steelMesh = ArcadeMesh(d, steel),
      let blackMesh = ArcadeMesh(d, black), let tubMesh = ArcadeMesh(d, tub),
      let faceMesh = ArcadeMesh(d, stripes), let ivoryMesh = ArcadeMesh(d, ivory),
      let redMesh = ArcadeMesh(d, red),
      let binMesh = ArcadeMesh(d, bin), let lockMesh = ArcadeMesh(d, lock),
      let edgeMesh = ArcadeMesh(d, edge), let handleMesh = ArcadeMesh(d, handle),
      let rimMesh = ArcadeMesh(d, rim)
    else { return nil }
    func set(_ x: Float) -> [ArcadeItem] {
      let at = simd_float4x4.move(x, 0, 0)
      return [
        ArcadeItem(mesh: bodyMesh, parts: [ArcadePart(.body, at, enamel, rough: 0.47)]),
        ArcadeItem(
          mesh: ivoryMesh, parts: [ArcadePart(.plain, at, P3(0.91, 0.73, 0.46), rough: 0.42)]),
        ArcadeItem(
          mesh: redMesh, parts: [ArcadePart(.plain, at, P3(0.57, 0.048, 0.046), rough: 0.39)]),
        ArcadeItem(mesh: faceMesh, parts: [ArcadePart(.face, at)]),
        ArcadeItem(mesh: giltMesh, parts: [ArcadePart(.plain, at, gold, rough: 0.2, metal: 1)]),
        ArcadeItem(
          mesh: steelMesh,
          parts: [ArcadePart(.plain, at, P3(0.66, 0.66, 0.54), rough: 0.41, metal: 0.74)]),
        ArcadeItem(
          mesh: blackMesh, parts: [ArcadePart(.plain, at, P3(0.012, 0.024, 0.045), rough: 0.72)]),
      ]
    }
    func carriage(_ x: Float) -> [ArcadeItem] {
      let at = simd_float4x4.move(x, 0, 0)
      return [
        ArcadeItem(mesh: binMesh, parts: [ArcadePart(.body, at, enamel, rough: 0.47)]),
        ArcadeItem(
          mesh: lockMesh, parts: [ArcadePart(.plain, at, P3(0.012, 0.024, 0.045), rough: 0.72)]),
        ArcadeItem(mesh: edgeMesh, parts: [ArcadePart(.plain, at, gold, rough: 0.2, metal: 1)]),
        ArcadeItem(
          mesh: handleMesh, parts: [ArcadePart(.plain, at, P3(0.57, 0.048, 0.046), rough: 0.39)]),
        ArcadeItem(
          mesh: rimMesh, parts: [ArcadePart(.plain, at, P3(0.91, 0.73, 0.46), rough: 0.42)]),
        ArcadeItem(
          mesh: tubMesh,
          parts: [ArcadePart(.plain, at, P3(0.019, 0.165, 0.17), rough: 0.88, b: 1)]),
      ]
    }
    still = set(0)
    drawer = carriage(0)
    let left = set(-290) + carriage(-290)
    let right = set(290) + carriage(290)
    for (i, item) in left.enumerated() {
      neighbours.append(ArcadeItem(mesh: item.mesh, parts: item.parts + right[i].parts))
    }
  }

  // MARK: - State

  /// Sit down. With a `seat` the machine first lies in the picture that filled that share of the screen.
  func begin(from seat: CGRect?) {
    self.seat = seat
    rise = seat == nil ? 1 : 0
    light = seat == nil ? 0 : 1
    last = nil
    keyDepth = .zero
    collection = 0
    openingIn = 0
    joy = 0
    shine = 0
    gate = 0
    coins.clear()
    owed = 0
    drift = [Float](repeating: 0, count: 7)
    view = goal(nil)
    speed = [0, 0, 0]
    strips = [[], [], []]
    heat = [Float](repeating: 0, count: 10)
  }
  var standing: Bool { rise >= 1 }

  private func goal(_ p: SlotMachine.Page?) -> ArcadeView {
    var v = ArcadeView()
    v.far = 560
    let spinning = p.map { (11...14).contains($0.phase) } ?? false
    if let p, p.payout > 0, joy < 28 {
      // Hold on the winning row before looking down to the coins.
      (v.target, v.away, v.extent) = (P3(0, 0, 0), P3(-0.042, 0.089, 1), 195)
    } else if let p, p.phase == 10 {
      (v.target, v.away, v.extent) = (P3(52, 2, 0), P3(0.10, 0.03, 1), 158)
    } else if let p, spinning, !(p.payout > 0) {
      (v.target, v.away, v.extent) = (P3(2, -6, 0), P3(-0.146, 0.107, 1), 210)
    } else if owed >= 40 || coins.coins.count > 70, owed > 0 || coins.moving {
      // Follow a continuous cascade from the payout rail to the felt.
      let u = min(1, Float(coins.coins.count) / Float(coins.coins.count + owed))
      let sweep = u * u * (3 - 2 * u)
      v.target = P3(3 * (1 - 2 * sweep), -115 - 4 * sweep, 40 + 4 * sweep)
      v.away = P3(0.19 - 0.31 * sweep, 0.73 + 0.25 * sweep, 1)
      v.extent = 183 - 6 * sweep
    } else if owed > 0 || coins.moving || p?.phase == 15 {
      (v.target, v.away, v.extent) = (P3(-4, -85, 30), P3(0.11, 0.53, 1), 219)
    } else {
      (v.target, v.away, v.extent) = (P3(0, -33, 0), P3(-0.15, 0.13, 1), 272)
    }
    v.away = simd_normalize(v.away)
    return v
  }
  /// A heavy camera: it gathers way and settles, and never cuts.
  private func follow(_ g: ArcadeView, _ pace: Float = 2.5) {
    let dt: Float = 1 / 60
    func pull(_ i: Int, _ x: Float, _ to: Float) -> Float {
      drift[i] += (pace * pace * (to - x) - 2 * pace * drift[i]) * dt
      return x + drift[i] * dt
    }
    view.target = P3(
      pull(0, view.target.x, g.target.x), pull(1, view.target.y, g.target.y),
      pull(2, view.target.z, g.target.z))
    view.away = simd_normalize(
      P3(
        pull(3, view.away.x, g.away.x), pull(4, view.away.y, g.away.y),
        pull(5, view.away.z, g.away.z)))
    view.extent = exp(pull(6, log(view.extent), log(g.extent)))
  }
  // The cartridge arms line sprites even on a zero-credit replay.
  static func wins(_ p: SlotMachine.Page) -> (lines: Int, rows: [Int]) {
    let lines = [[1, 1, 1], [0, 0, 0], [2, 2, 2], [0, 1, 2], [2, 1, 0]]
    var bits = 0
    var rows = [0, 0, 0]
    guard p.phase == 15 else { return (bits, rows) }
    for (i, line) in lines.enumerated() where p.lamps[i] > 0 {
      bits |= 1 << i
      // A cherry pays on the first reel alone.
      let cherry = (0..<5).contains {
        p.marks[2 * $0 + 1] == 52 + 24 * line[0] && p.marks[2 * $0] == 4
      }
      for r in 0..<(cherry ? 1 : 3) { rows[r] |= 1 << line[r] }
    }
    return (bits, rows)
  }

  /// One tick of the game: read what it holds and move what is loose.
  func advance(_ p: SlotMachine.Page) {
    tick += 1
    for r in 0..<3 {
      let now = (0..<5).map {
        (Float(p.marks[2 * (5 * r + $0)]), 76 - Float(p.marks[2 * (5 * r + $0) + 1]))
      }.sorted { $0.1 < $1.1 }
      let low = now[0].1
      let was = strips[r].isEmpty ? low : strips[r][5]
      var step = (low - was).truncatingRemainder(dividingBy: 24)
      if step > 12 { step -= 24 } else if step < -12 { step += 24 }
      speed[r] = step
      strips[r] = now.map(\.0) + [low]
      let armed = p.phase == 12 && p.reel == r
      press[r] += ((armed ? 0 : 1) - press[r]) * (armed ? 0.12 : 0.55)
    }
    keyDepth *= 0.84
    // A new spin banks the idle tray behind the cabinet. Don't disturb
    // a coin still in flight, and never clear a visible tray.
    if collection == 0, !coins.moving, !coins.coins.isEmpty,
      ((11...14).contains(p.phase) && owed == 0) || owed > coins.most - coins.coins.count
    {
      collection = 1
    }
    if collection > 0 {
      if collection == 21 { coins.clear() }
      collection = (collection + 1) % 48
    }
    if let last {
      if last.bet < p.bet {
        keyDepth[p.bet - last.bet == 1 ? 0 : 1] = 2.9
      }
      if last.enabled(.spin) && !p.enabled(.spin) && p.bet > 0 { keyDepth.z = 3.2 }
      if p.phase == 5, last.phase != 5, p.payout == 0, owed == 0 { shine = 0 }
    }
    // Let the last reel click into place and the winning line light up.
    // The physical hopper then runs alongside the game's own count-up.
    let prize = p.newPrize(after: last)
    if prize > 0 {
      if owed == 0 { openingIn = prize >= 40 ? 58 : 42 }
      owed += prize
    }
    let winding = openingIn > 0 || collection > 0
    if openingIn > 0 { openingIn -= 1 }
    let open = (owed > 0 && !winding) || (gate > 0.6 && coins.moving)
    gate += ((open ? 1 : 0) - gate) * (open ? 0.49 : 0.036)
    if winding {
      var held = 0
      coins.step(owed: &held, tick: tick)
    } else {
      coins.step(owed: &owed, tick: tick)
    }
    joy = p.payout > 0 ? joy + 1 : owed > 0 ? joy : 0
    let bright: Float = p.payout > 0 || owed > 0 ? 1 : 0
    shine += (bright - shine) * 0.08
    let won = Self.wins(p).lines
    // Bulbs from the top: 3, 2, 1, 2, 3.
    let tier = [3, 2, 1, 2, 3]
    let line = [3, 1, 0, 2, 4]
    let far = [4, 1, 0, 2, 3]
    for i in 0..<10 {
      let on = p.bet >= tier[i % 5]
      let paying = won >> (i < 5 ? line[i % 5] : far[i % 5]) & 1 == 1
      let to: Float =
        paying ? 0.75 + 0.55 * sin(Float(tick) * 0.35) : on ? (won != 0 ? 0.25 : 0.8) : 0
      heat[i] += (to - heat[i]) * 0.3
    }
    light = min(1, light + 1 / 24)
    if rise < 1 { rise = min(1, rise + 1 / 96) }
    follow(goal(p), owed >= 40 ? 6.8 : 2.5)
    last = p
  }

  /// The seven symbols are redrawn once. False until they are there.
  func prepare(_ symbols: [Int: Data]) -> Bool {
    if art != nil { return true }
    if let ready = Self.kept {
      art = ready
      return true
    }
    guard symbols.count == 7, drawn == 0 else { return false }
    drawn = 1
    DispatchQueue.global(qos: .userInitiated).async { [device = stage.device] in
      var cells = [Int: [UInt8]]()
      let lock = NSLock()
      let keys = Array(symbols.keys)
      DispatchQueue.concurrentPerform(iterations: keys.count) { i in
        guard let data = symbols[keys[i]] else { return }
        let cell = ArcadeArt.smooth(
          data, side: 32, to: ArcadeArt.cell, spread: keys[i] == 6 ? 0.49 : 0.80)
        lock.lock()
        cells[keys[i]] = cell
        lock.unlock()
      }
      let sheet = ArcadeArt.sheet(device, cells)
      DispatchQueue.main.async { Self.kept = sheet }
    }
    return false
  }
  private static var kept: MTLTexture?

  // MARK: - Picture

  func draw(
    _ p: SlotMachine.Page, picture: UnsafePointer<UInt32>?, live: Bool, into image: MTLTexture,
    showing drawable: MTLDrawable? = nil
  ) -> Bool {
    let aspect = Float(image.width) / Float(max(1, image.height))
    var shot = view
    // A narrow screen steps back until the whole face fits.
    shot.extent = max(shot.extent, shot.extent * 1.36 / max(0.4, aspect))
    let sway = Float(tick) / 60
    shot.away = simd_normalize(
      shot.away + P3(sin(sway * 0.42) * 0.012, sin(sway * 0.31) * 0.007, 0))
    if rise < 1, let seat {
      var flat = ArcadeView()
      flat.far = 560
      flat.extent = 160 / Float(seat.height)
      flat.shift = P2(Float(seat.midX) * 2 - 1, 1 - Float(seat.midY) * 2)
      let t = max(0, (rise - 0.10) / 0.90)
      shot = .mix(flat, shot, t * t * t * (t * (6 * t - 15) + 10))
    }
    camera = shot.matrix(aspect: aspect, up: P3(0, 1, 0))
    var f = ArcadeFrame()
    f.camera = camera
    f.eye = SIMD4(shot.eye, Float(tick))
    let key = simd_normalize(P3(-0.42, 0.62, 0.78))
    f.shadow = ArcadeStage.light(key, at: P3(0, -18, 0), reach: 210, up: P3(0, 1, 0))
    f.key = SIMD4(key, 2.3 * light)
    f.flat = SIMD4(rise, 0, shine, gate)
    let won = Self.wins(p)
    func strip(_ r: Int) -> (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) {
      let s = strips[r]
      guard s.count == 6 else { return (.zero, .init(repeating: -1), .init(-1, 0, 0, 0)) }
      return (
        SIMD4(s[5], speed[r], 0, 0), SIMD4(s[0], s[1], s[2], s[3]),
        SIMD4(
          s[4], r == 0 ? Float(won.lines) : 0, r == 0 ? Float([0, 1, 3, 5][p.bet]) : 0,
          Float(won.rows[r]))
      )
    }
    let a = strip(0)
    let b = strip(1)
    let c = strip(2)
    f.strips = (a.0, a.1, a.2, b.0, b.1, b.2, c.0, c.1, c.2)

    var items = still
    let travel = slide
    if travel == 0 {
      items.append(contentsOf: drawer)
    } else {
      for var item in drawer {
        item.parts[0].model.columns.3.z += travel
        items.append(item)
      }
    }
    items.append(contentsOf: neighbours)
    var drums = [ArcadePart]()
    var dials = [ArcadePart]()
    var beacons = [ArcadePart]()
    var lenses = [ArcadePart]()
    var keys = [ArcadePart]()
    var teeth = [ArcadePart]()
    var counters = [ArcadePart]()
    var panes = [ArcadePart]()
    var drawerLabels = [ArcadePart]()
    // Short four-point glints sit on the glass of a winning line and on
    // exposed rims. Like the reflection pass they obey the cabinet's depth.
    func glint(_ at: P3, _ width: Float, _ strength: Float) {
      if strength <= 0.02 { return }
      let tilt = simd_float4x4(simd_quatf(from: P3(0, 0, 1), to: shot.away))
      let span = width * (0.32 + 0.68 * strength)
      let transform = simd_float4x4.move(at.x, at.y, at.z) * tilt * .size(span, span, 1)
      panes.append(ArcadePart(.plain, transform, a: strength, b: 4))
    }
    if joy > 0 && won.lines > 0 {
      for r in 0..<3 {
        for row in 0..<3 where (won.rows[r] >> row) & 1 == 1 {
          let t = (joy + 55 - r * 7) % 64
          let a = max(0, 1 - abs(Float(t) - 9) / 9)
          let sign: Float = (joy / 64) % 2 == 0 ? 1 : -1
          glint(P3(-72 + 40 * Float(r) + sign * 11, 28 - 24 * Float(row) + 7, 2), 15, a)
        }
      }
    }
    let pulse = Float(tick)
    for (m, x) in [Float(0), -290, 290].enumerated() {
      let mine = m == 0
      drawerLabels.append(
        ArcadePart(
          .label, .move(x, -154, 95 + (mine ? travel : 0)) * .size(40, 10, 1),
          P3(0.012, 0.024, 0.045), rough: 0.63, print: Float(ArcadeArt.Word.payout.rawValue),
          spare: SIMD4(1.18, 0.29, -0.09, 0.355)))
      for r in 0..<3 {
        drums.append(ArcadePart(.reel, .move(x - 72 + 40 * Float(r), 4, -7), a: Float(r)))
        let ready = mine && p.phase == 12 && p.reel == r
        let depth: Float = mine ? press[r] * 2.6 : 0
        keys.append(
          ArcadePart(
            .bulb, .move(x - 72 + 40 * Float(r), -48.5, 1.2 - depth), P3(0.95, 0.93, 0.88),
            a: ready ? 0.42 + 0.14 * sin(pulse * 0.2) : 0.03, b: 1))
      }
      dials.append(
        ArcadePart(.matrix, .move(x + 88, -4.4, -3), a: mine && live ? 1 : mine ? 0 : 0.45))
      for sign: Float in [-1, 1] {
        for j in 0..<6 {
          let t = max(0, cos(0.258 * pulse - Float(j) * 1.04))
          let flash: Float = mine ? 0.11 + shine * (0.32 + 1.52 * t * t) : 0
          beacons.append(
            ArcadePart(
              .bulb, .move(x - 32 + sign * (42 + Float(j) * 7.42), 73.4, 0.96),
              P3(1, 0.54, 0.092), a: flash, b: 2))
        }
      }
      for i in 0..<10 {
        let y = [Float(47.5), 28, 4.5, -20, -39.5][i % 5]
        let tier = [2, 1, 0, 1, 2][i % 5]
        let ink = [P3(0.018, 0.197, 0.62), P3(0.92, 0.283, 0.007), P3(0.74, 0.033, 0.036)][tier]
        lenses.append(
          ArcadePart(
            .bulb, .move(x + (i < 5 ? -108 : 44), y, 0.2), ink, print: Float(tier),
            a: mine ? heat[i] : 0.12, b: 0.62))
      }
      for i in 0..<16 {
        let on = mine && i < p.energy
        teeth.append(
          ArcadePart(
            .plain, .move(x - 92 + 8 * Float(i), 60.2, 0.7),
            on ? P3(1, 0.72, 0.10) : P3(0.10, 0.10, 0.12), rough: 0.3, metal: on ? 0 : 0.6,
            glow: on ? P3(1, 0.62, 0.08) * 1.7 : .zero))
      }
      for (i, dx) in [Float(72.6), 103.8].enumerated() {
        let value = mine ? (i == 0 ? p.credit : p.payout) : 0
        counters.append(
          ArcadePart(
            .digits, .move(x + dx, 62, -2),
            print: Float((i == 0 ? ArcadeArt.Word.credit : .payout).rawValue), a: Float(value),
            spare: SIMD4(29.2, 22.8, -2.6, 0)))
      }
      for r in 0..<3 {
        panes.append(
          ArcadePart(.plain, .move(x - 72 + 40 * Float(r), 4, 0.6) * .size(33.4, 73.4, 1)))
      }
      panes.append(
        ArcadePart(.plain, .move(x + 88, -4.4, 0.5) * .size(61, 103, 1), P3(repeating: 0.7)))
    }
    items.append(ArcadeItem(mesh: drum, parts: drums, casts: false))
    items.append(ArcadeItem(mesh: dial, parts: dials, casts: false))
    items.append(ArcadeItem(mesh: marquee, parts: beacons))
    items.append(ArcadeItem(mesh: button, parts: keys))
    items.append(ArcadeItem(mesh: bulb, parts: lenses))
    items.append(ArcadeItem(mesh: bolts, parts: teeth, casts: false))
    items.append(ArcadeItem(mesh: counter, parts: counters, casts: false))
    // Buttons on the shelf and along the lower edge of the face.
    func label(
      _ word: ArcadeArt.Word, _ key: SlotMachine.Key, _ at: simd_float4x4, _ color: P3, crop: Float
    ) -> ArcadePart {
      let on = p.enabled(key)
      let wide: Float = key == .spin || key == .info || key == .quit ? 1.3 : 1.25
      return ArcadePart(
        .label, at, on ? color : color * 0.66, rough: 0.41, print: Float(word.rawValue),
        a: on ? 0.55 : 0.0, spare: SIMD4(wide, crop, 0.5 - wide / 2, 0.5 - crop / 2))
    }
    let desk = simd_float4x4.move(0, -88.6, 19) * .turn(-1.20, P3(1, 0, 0))
    let red = P3(0.89, 0.044, 0.054)
    let blue = P3(0.009, 0.162, 0.222)
    var big = [
      label(
        .spin, .spin, desk * .move(78, 0, 0.45 - keyDepth.z), red, crop: 0.43)
    ]
    var little = [
      label(.bet, .bet, desk * .move(-90, 0, 0.45 - keyDepth.x), blue, crop: 0.50),
      label(.max, .maxBet, desk * .move(-42, 0, 0.45 - keyDepth.y), blue, crop: 0.50),
    ]
    var pills = [
      label(.info, .info, .move(6, -71.8, 0), P3(0.03, 0.05, 0.09), crop: 0.34),
      label(.quit, .quit, .move(82, -71.8, 0), P3(0.03, 0.05, 0.09), crop: 0.34),
    ]
    for x in [Float(-290), 290] {
      let there = simd_float4x4.move(x, 0, 0)
      func copy(_ p: ArcadePart) -> ArcadePart {
        var q = p
        q.model = there * p.model
        return q
      }
      big.append(copy(big[0]))
      little.append(copy(little[0]))
      little.append(copy(little[1]))
      pills.append(copy(pills[0]))
      pills.append(copy(pills[1]))
    }
    let gates = [Float(0), -290, 290].map { x in
      ArcadePart(
        .plain, .move(x, -118.4 + (x == 0 ? gate * 9.9 : 0), 21.6),
        enamel, rough: 0.57, b: 2)
    }
    items.append(ArcadeItem(mesh: shutter, parts: gates))
    items.append(ArcadeItem(mesh: pane, parts: drawerLabels, casts: false))
    items.append(ArcadeItem(mesh: wide, parts: big))
    items.append(ArcadeItem(mesh: small, parts: little))
    items.append(ArcadeItem(mesh: pill, parts: pills))
    // The minting die leaves a narrow clearance inside the contact cylinder.
    // Broad painted rim edges stay distinct even in a settled stack.
    var tokens = coins.parts(visibleScale: P3(0.93, 0.88, 0.93))
    if travel != 0 {
      for i in tokens.indices { tokens[i].model.columns.3.z += travel }
    }
    items.append(ArcadeItem(mesh: coin, parts: tokens))
    // A short contact shadow at each landing. The opaque depth buffer
    // cuts out covered felt and coins, so a shade never paints over a stack.
    for (i, c) in coins.coins.enumerated() where c.place.y < coins.floor + 10 {
      if travel == 0 && i % 19 == 8 && c.supported {
        let wave = (tick + 19 * i) % 128
        let pulse = max(0, 1 - abs(Float(wave) - 8) / 8)
        glint(c.place + P3(-2, c.span + 0.26, -1), 9.8, pulse)
      }
      let distance = max(0, c.place.y - c.span - coins.floor)
      let radius = 13.9 + distance * 0.28
      let floor = simd_float4x4.move(c.place.x, coins.floor + 0.075, c.place.z + travel)
      panes.append(
        ArcadePart(
          .plain, floor * .turn(-.pi / 2, P3(1, 0, 0)) * .size(radius, radius, 1),
          a: 0.64 / (1 + 0.46 * distance), b: 3))
    }
    items.append(
      ArcadeItem(mesh: back, parts: [ArcadePart(.room, .move(0, 0, -420))], casts: false))
    items.append(ArcadeItem(mesh: pane, parts: panes, casts: false, glass: true))

    let flash = 0.5 + 0.5 * sin(pulse * 0.24)
    let lamps = [
      ArcadeLamp(
        place: SIMD4(-96, 78, 26, 120), color: SIMD4(1, 0.12, 0.05, 9 * (0.2 + shine * flash))),
      ArcadeLamp(
        place: SIMD4(32, 78, 26, 120), color: SIMD4(1, 0.12, 0.05, 9 * (0.2 + shine * (1 - flash)))),
      ArcadeLamp(place: SIMD4(-32, 4, 40, 130), color: SIMD4(1, 0.93, 0.80, 0.8)),
      ArcadeLamp(place: SIMD4(88, 0, 26, 90), color: SIMD4(1, 0.55, 0.10, live ? 1.4 : 0.5)),
      ArcadeLamp(place: SIMD4(0, -113, 47, 128), color: SIMD4(1, 0.78, 0.49, 2.8 + 2.8 * shine)),
      ArcadeLamp(place: SIMD4(-200, 40, 120, 260), color: SIMD4(1, 0.42, 0.20, 9)),
      ArcadeLamp(place: SIMD4(210, 60, 110, 260), color: SIMD4(0.25, 0.65, 1, 7)),
    ]
    return stage.draw(
      items, f, lamps: lamps, art: art, print: print, picture: picture, into: image,
      showing: drawable)
  }

  /// Where a control is on the screen, in shares of it, for a finger.
  func spot(_ key: SlotMachine.Key, reel: Int = 0) -> (CGPoint, CGSize) {
    let at: P3
    let half: P3
    switch key {
    case .stop: (at, half) = (P3(-72 + 40 * Float(reel), -48.5, 3), P3(17, 13, 0))
    case .bet: (at, half) = (P3(-90, -87, 21), P3(22, 11, 0))
    case .maxBet: (at, half) = (P3(-42, -87, 21), P3(22, 11, 0))
    case .spin: (at, half) = (P3(78, -87, 21), P3(35, 11, 0))
    case .info: (at, half) = (P3(6, -71.8, 3), P3(20, 7, 0))
    case .quit: (at, half) = (P3(82, -71.8, 3), P3(20, 7, 0))
    default: (at, half) = (P3(0, -120, 30), P3(110, 30, 0))
    }
    func seen(_ p: P3) -> CGPoint {
      let q = camera * SIMD4(p, 1)
      return CGPoint(x: CGFloat(q.x / q.w * 0.5 + 0.5), y: CGFloat(0.5 - q.y / q.w * 0.5))
    }
    let a = seen(at - half)
    let b = seen(at + half)
    return (seen(at), CGSize(width: abs(b.x - a.x), height: abs(b.y - a.y)))
  }
}
