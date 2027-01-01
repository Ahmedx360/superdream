import Foundation
import Metal
import simd

/// The roulette table: a turned bowl with an enamel wheel, a steel ball, and the wager board on the
/// cloth beside it. The wheel's angle, the ball's place and the pocket it takes are the cartridge's
/// own numbers. Only height is added: the ball rides the bowl's slope and clicks over the frets that
/// pass beneath it.
final class ArcadeWheel {
  typealias P2 = SIMD2<Float>
  typealias P3 = SIMD3<Float>
  private let stage: ArcadeStage
  private let print: MTLTexture?
  private var art: MTLTexture?, drawn = 0
  private static var kept: MTLTexture?
  private let bowl, gilt, frets, hub, sphere, felt, rails, tile, plate, coin, lever, steel, dark,
    counter, back, crown: ArcadeMesh
  private var coins = ArcadeCoins.wheel
  private var tick = 0, owed = 0, last: Roulette.Page?
  private var turn: Float = 0, raw: Float = 0, spun = false
  private struct Ball {
    var place = P3.zero, fall: Float = 0, seen = false, seated = false, flat = P2.zero, fret = 0
  }
  private var balls = [Ball](repeating: Ball(), count: 6)
  private var view = ArcadeView(), drift = [Float](repeating: 0, count: 7)
  private var seat: CGRect?, rise: Float = 1, light: Float = 1, joy: Float = 0,
    glow = [Float](repeating: 0, count: 20), push: Float = 0
  private(set) var camera = matrix_identity_float4x4
  private let gold = P3(0.95, 0.62, 0.22), aside: Float = 34
  static let size: Float = 5.4
  private static let order = [6, 12, 18, 9, 11, 17, 8, 14, 16, 7, 13, 19]

  /// Height of the bowl at a distance from the hub.
  static func ground(_ r: Float) -> Float {
    let line: [P2] = [
      P2(0, 1), P2(22, 1), P2(35.5, 1), P2(37.6, 4.2), P2(58.6, 7.2), P2(60, 7.6), P2(72, 13),
    ]
    for i in 1..<line.count where r <= line[i].x {
      let t = (r - line[i - 1].x) / (line[i].x - line[i - 1].x)
      return line[i - 1].y + (line[i].y - line[i - 1].y) * max(0, t)
    }
    return 13
  }

  init?(_ stage: ArcadeStage) {
    self.stage = stage
    let d = stage.device
    typealias S = ArcadeShape
    var trim = S()
    var blades = S()
    var wood = S()
    var knob = S()
    var spindle = S()
    var metal = S()
    var black = S()
    trim.add(.lathe([P2(83.5, 0), P2(84.6, 0.4), P2(84.6, 2.2), P2(83.5, 2.8)], segments: 128))
    trim.add(
      .lathe(
        [P2(58.4, 7.0), P2(58.5, 8.1), P2(59.3, 8.6), P2(60.1, 8.3), P2(60.2, 7.5)], segments: 128))
    for i in 0..<12 {
      let at = simd_float4x4.turn(-(Float(i) + 0.5) * .pi / 6, P3(0, 1, 0)) * .move(29.6, 0.6, 0)
      blades.add(
        .slab(S.rounded(15.4, 8.8, 1.6, steps: 4), back: -0.55, front: 0.55, bevel: 0.4, steps: 3),
        at)
      // A bullnose along the top edge catches a thin rolling line of light.
      blades.add(
        .lathe(
          [
            P2(0.02, -7), P2(0.44, -6.7), P2(0.67, -6.1), P2(0.67, 6.1), P2(0.44, 6.7),
            P2(0.02, 7),
          ], segments: 14),
        at * .move(0, 4, 0) * .turn(-.pi / 2, P3(0, 0, 1)))
      let peg = simd_float4x4.turn(-(Float(i) * 2 + 1) * .pi / 12, P3(0, 1, 0)) * .move(66, 10.2, 0)
      if i % 3 == 0 {
        trim.add(
          .slab(
            [P2(4.2, 0), P2(0, 1.2), P2(-4.2, 0), P2(0, -1.2)], back: -0.4, front: 0.9, bevel: 0.7),
          peg * .turn(-.pi / 2 + 0.42, P3(1, 0, 0)) * .turn(.pi / 2, P3(0, 0, 1)))
      }
    }
    knob.add(
      .lathe(
        [
          P2(22.4, 0.6), P2(22.2, 4.4), P2(20.4, 6.2), P2(19.4, 6.4), P2(19.2, 6.4), P2(18.6, 6.6),
          P2(12, 9.6), P2(7, 10.9), P2(6.9, 10.9), P2(6.4, 11.4), P2(4.8, 11.6), P2(4.6, 11.6),
          P2(3.4, 12.8), P2(0, 13.3),
        ], segments: 72))
    // Four cast handle arms and finials rotate with the pocket ring.
    spindle.add(
      .lathe([
        P2(5.2, 11.3), P2(5.2, 12.2), P2(3.4, 13.0), P2(2.4, 14.4),
        P2(2.4, 17.5), P2(3.2, 18), P2(3.2, 19), P2(0, 19.5),
      ]))
    spindle.add(.ball(2.6), .move(0, 19.2, 0))
    for i in 0..<4 {
      let at = simd_float4x4.turn((Float(i) + 0.5) * .pi * 0.5, P3(0, 1, 0))
      spindle.add(
        .lathe(
          [
            P2(1.4, 1.5), P2(1.2, 4), P2(0.82, 8), P2(1.3, 12),
            P2(1.45, 12.4), P2(1.45, 13.2), P2(1, 13.5),
          ], segments: 20),
        at * .move(0, 16, 0) * .turn(-1.49, P3(0, 0, 1)))
      spindle.add(.ball(1.9), at * .move(14.6, 17.18, 0))
    }
    for profile in [
      [P2(74.1, 16.1), P2(74.3, 16.74), P2(74.65, 16.82), P2(74.8, 16.35)],
      [P2(82.9, 13.1), P2(83.75, 13), P2(84.0, 11.4), P2(83.6, 11)],
    ] { trim.add(.lathe(profile, segments: 160)) }
    for z in [Float(-128), 134] {
      wood.add(
        .slab(S.rounded(900, z < 0 ? 20 : 480, 6), back: -4, front: 9, bevel: 4),
        .move(60, 0, z < 0 ? z : z + 230) * .turn(-.pi / 2, P3(1, 0, 0)))
      trim.add(
        .slab(S.rounded(900, 1.4, 0.6), back: 0, front: 0.8, bevel: 0.4),
        .move(60, 0, z + (z < 0 ? 13 : -13)) * .turn(-.pi / 2, P3(1, 0, 0)))
    }
    // The counter's housing, tilted to the player, and the rack for the balls.
    let desk = Self.counterPlace
    black.add(.slab(S.rounded(66, 27, 5), back: -6, front: 0, bevel: 2), desk)
    trim.add(.frame(S.rounded(66, 27, 5), thick: 1.3, tall: 1.8), desk * .move(0, 0, -0.4))
    wood.add(
      .slab(S.rounded(80, 14, 6), back: 0, front: 2.4, bevel: 1.6),
      .move(150 + 6, 0, -42) * .turn(-.pi / 2, P3(1, 0, 0)))
    trim.add(
      .frame(S.rounded(76, 10.6, 5), thick: 0.9),
      .move(156, 2.3, -42) * .turn(-.pi / 2, P3(1, 0, 0)))
    let dish = Self.bank * .move(45, 0, 102.5) * .turn(-.pi / 2, P3(1, 0, 0))
    black.add(.slab(S.rounded(106, 41, 6), back: -1, front: 2, bevel: 0.6), dish)
    black.add(.sleeve(S.rounded(102, 37, 5), back: 1, front: 8), dish)
    trim.add(.frame(S.rounded(105, 40, 6), thick: 1.9, tall: 2.4), dish * .move(0, 0, 8))
    for side: Float in [-1, 1] {
      wood.add(
        .slab(S.rounded(5.5, 41, 2), back: 0, front: 8, bevel: 1.8),
        dish * .move(53 * side, 0, 0))
    }
    wood.add(
      .slab(S.rounded(109, 4, 1.8), back: 0, front: 8.5, bevel: 1.7),
      dish * .move(0, -20, 0))
    var cover = S()
    var throat = S()
    var caps = S()
    ArcadeFeed.wheel.build(&cover, &throat, &metal, &caps)
    wood.add(cover, Self.bank)
    black.add(throat, Self.bank)
    trim.add(metal, Self.bank)
    trim.add(caps, Self.bank)
    wood.add(
      .slab(S.rounded(91, 53, 4), back: -6, front: 0, bevel: 2),
      Self.bank * .move(45, 26.5, 70.5))
    wood.add(
      .slab(S.rounded(63, 10, 3), back: -15, front: 0, bevel: 1.6),
      Self.bank * .move(45, 43, 85))
    for x: Float in [3, 87] {
      wood.add(
        .slab(S.rounded(5, 30, 1.6), back: -7, front: 0, bevel: 1.1), Self.bank * .move(x, 16, 88))
    }
    guard
      let bowl = ArcadeMesh(
        d,
        .lathe(
          [
            P2(22, 1), P2(35.5, 1), P2(35.5, 1), P2(37.6, 4.2), P2(37.6, 4.2), P2(58.6, 7.2),
            P2(58.6, 7.2), P2(60, 7.6), P2(66, 9.8), P2(70.5, 12.2), P2(72.3, 14.4),
            P2(73.4, 16), P2(76, 17), P2(80, 16.4), P2(83, 13.5), P2(84.4, 9), P2(84.4, 0),
          ], segments: 160)),
      let gilt = ArcadeMesh(d, trim), let frets = ArcadeMesh(d, blades),
      let crown = ArcadeMesh(d, spindle),
      let hub = ArcadeMesh(d, knob), let sphere = ArcadeMesh(d, .ball(Self.size)),
      let felt = ArcadeMesh(d, .plane(1000, 252, columns: 40, rows: 12)),
      let rails = ArcadeMesh(d, wood),
      let tile = ArcadeMesh(
        d, .slab(S.rounded(22, 21.4, 2.4), back: 0, front: 1.8, bevel: 0.7, steps: 3)),
      let plate = ArcadeMesh(d, .slab(S.rounded(24, 14, 3), back: 0, front: 2.4, bevel: 1)),
      let coin = ArcadeMesh(d, ArcadeCoins.shape),
      let lever = ArcadeMesh(d, .slab(S.rounded(66, 19, 7), back: -2, front: 6.5, bevel: 2.6)),
      let steel = ArcadeMesh(d, .ball(4.2)),
      let dark = ArcadeMesh(d, black), let counter = ArcadeMesh(d, .plane(59, 20)),
      let back = ArcadeMesh(d, .plane(3600, 3600))
    else { return nil }
    self.crown = crown
    (self.bowl, self.gilt, self.frets, self.hub, self.sphere, self.felt, self.rails) = (
      bowl, gilt, frets, hub, sphere, felt, rails
    )
    (self.tile, self.plate, self.coin, self.lever, self.steel, self.dark, self.counter, self.back) =
      (tile, plate, coin, lever, steel, dark, counter, back)
    guard let lettering = ArcadeArt.lettering(d) else { return nil }
    print = lettering
  }
  private static let bank = simd_float4x4.move(111, 0, -178)
  private static let counterPlace = simd_float4x4.move(156, 53, -92) * .turn(-0.74, P3(1, 0, 0))

  func prepare(_ symbols: [Int: Data]) -> Bool {
    if art != nil { return true }
    if let ready = Self.kept {
      art = ready
      return true
    }
    guard symbols.count == 4, drawn == 0 else { return false }
    drawn = 1
    DispatchQueue.global(qos: .userInitiated).async { [device = stage.device] in
      var cells = [Int: [UInt8]]()
      for (i, data) in symbols {
        cells[8 + i] = ArcadeArt.smooth(data, side: 16, to: ArcadeArt.cell, spread: 0.595)
      }
      let sheet = ArcadeArt.sheet(device, cells)
      DispatchQueue.main.async { Self.kept = sheet }
    }
    return false
  }
  func begin(from seat: CGRect?) {
    self.seat = seat
    rise = seat == nil ? 1 : 0
    light = seat == nil ? 0 : 1
    last = nil
    spun = false
    coins.clear()
    owed = 0
    joy = 0
    balls = [Ball](repeating: Ball(), count: 6)
    drift = [Float](repeating: 0, count: 7)
    view = goal(nil)
  }

  private func goal(_ p: Roulette.Page?) -> ArcadeView {
    var v = ArcadeView()
    v.far = 420
    guard let p else {
      (v.target, v.away, v.extent) = (P3(61, 0, 4), P3(0, 0.88, 0.60), 254)
      v.away = simd_normalize(v.away)
      return v
    }
    let ball = balls.last { $0.seen }
    if [WheelSpin, WheelLand].contains(p.phase), let ball {
      // As the ball loses way the eye comes down to it.
      let r = simd_length(P2(ball.place.x, ball.place.z))
      let near = 1 - simd_smoothstep(39, 64, r)
      let hold = 0.10 + 0.72 * near
      v.target = P3(ball.place.x * hold, 4, ball.place.z * hold)
      v.away = simd_normalize(
        P3(0.02 * (1 - near) - 0.07 * near, 0.86 - 0.22 * near, 0.62 + 0.14 * near))
      v.extent = 196 - 104 * near
    } else if p.phase == WheelSpin || p.phase == WheelShift && p.balls > 0 && p.visible >> 12 == 0 {
      (v.target, v.away, v.extent) = (P3(4, 2, 2), P3(0.02, 0.86, 0.62), 200)
    } else if [WheelHit, WheelPay].contains(p.phase) || coins.moving || owed > 0 {
      (v.target, v.away, v.extent) = (P3(84, 4, -6), P3(0.02, 0.80, 0.68), 254)
    } else {
      (v.target, v.away, v.extent) = (P3(61, 0, 4), P3(0, 0.88, 0.60), 254)
    }
    v.away = simd_normalize(v.away)
    return v
  }
  private func follow(_ g: ArcadeView, _ pace: Float) {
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

  func advance(_ p: Roulette.Page) {
    tick += 1
    // The cartridge turns its wheel one whole degree every other tick. Half of each step falls on either.
    if !spun { (raw, turn, spun) = (p.turn, p.turn, true) }
    var step = (p.turn - raw).truncatingRemainder(dividingBy: 360)
    if step > 180 { step -= 360 } else if step < -180 { step += 360 }
    let before = raw
    raw += step
    turn = (before + raw) / 2
    if raw > 3600 {
      raw -= 3600
      turn -= 3600
    } else if raw < -3600 {
      raw += 3600
      turn += 3600
    }
    let dt: Float = 1 / 60
    for i in 0..<6 {
      guard p.visible >> (12 + i) & 1 == 1 else {
        balls[i] = Ball()
        continue
      }
      var b = balls[i]
      let sprite = P2(Float(p.positions[24 + 2 * i]), Float(p.positions[25 + 2 * i]))
      let a = p.ballAngle * .pi / 180
      let rolling = P2(sin(a), -cos(a)) * p.distance
      let r = simd_length(sprite)
      let own = atan2(sprite.y, sprite.x) - turn * .pi / 180
      let slot = (own / (.pi / 6)).rounded()
      let off = abs(own / (.pi / 6) - slot)
      let newest = p.visible >> (13 + i) & 1 == 0
      var to = sprite
      let loose = newest && simd_distance(sprite, rolling) < 2.6 && p.phase == WheelSpin
      if loose {
        to = rolling
      } else if r > 26, r < 33, off < 0.24 {
        let angle = turn * .pi / 180 + slot * .pi / 6
        to = P2(cos(angle), sin(angle)) * 29
      }
      if !b.seen {
        b.flat = to
        b.place = P3(to.x, Self.ground(simd_length(to)) + Self.size, to.y)
        b.seated = !loose
      }
      if loose {
        b.flat = to
        b.seated = false
      } else {
        if !b.seated {
          b.seated = true
          b.fall = 105
        }
        // Settle within the turning wheel, not against it.
        let s = step / 2 * .pi / 180
        let c = P2(b.flat.x * cos(s) - b.flat.y * sin(s), b.flat.x * sin(s) + b.flat.y * cos(s))
        b.flat = c + (to - c) * 0.24
      }
      let reach = simd_length(b.flat)
      let floor = Self.ground(reach) + Self.size
      // Frets that pass below throw the ball up a little.
      let fret = Int(((atan2(b.flat.y, b.flat.x) - turn * .pi / 180) / (.pi / 6)).rounded())
      if loose, reach < 40, b.seen, fret != b.fret,
        abs(fret - b.fret) < 3 || abs(fret - b.fret) == 11
      {
        b.fall = max(b.fall, reach < 36.5 ? 92 : 58)
      }
      b.fret = fret
      b.fall -= 1050 * dt
      var y = b.place.y + b.fall * dt
      if y <= floor {
        y = floor
        b.fall = b.fall < -48 ? -b.fall * 0.42 : 0
      }
      b.place = P3(b.flat.x, y, b.flat.y)
      b.seen = true
      balls[i] = b
    }
    if let last {
      if p.credit > last.credit { owed += p.credit - last.credit }
      if p.phase == WheelSpin, last.phase != WheelSpin { push = 1 }
      if p.phase == WheelReset { coins.clear() }
    }
    push *= 0.90
    coins.step(owed: &owed, tick: tick)
    let won = p.phase == WheelHit || p.phase == WheelPay
    joy += ((won ? 1 : 0) - joy) * 0.06
    for i in 0..<20 {
      let there = p.occupied >> i & 1 == 1
      let mine = p.selected(i) && !there
      var to: Float = mine ? 0.55 : 0
      if won, i == p.landed { to = 0.8 + 0.5 * sin(Float(tick) * 0.22) }
      glow[i] += (to - glow[i]) * 0.16
    }
    light = min(1, light + 1 / 24)
    if rise < 1 { rise = min(1, rise + 1 / 96) }
    follow(goal(p), [WheelSpin, WheelLand].contains(p.phase) ? 2.6 : 2.2)
    last = p
  }

  func draw(
    _ p: Roulette.Page, picture: UnsafePointer<UInt32>?, into image: MTLTexture,
    showing drawable: MTLDrawable? = nil
  ) -> Bool {
    let aspect = Float(image.width) / Float(max(1, image.height))
    var shot = view
    shot.extent = max(shot.extent, shot.extent * 1.36 / max(0.4, aspect))
    let sway = Float(tick) / 60
    shot.away = simd_normalize(
      shot.away + P3(sin(sway * 0.40) * 0.012, 0, sin(sway * 0.29) * 0.008))
    // Where the wheel's middle lies in the cartridge's picture: aside for the board, central for the spin.
    let shift: Float = [WheelSpin, WheelLand].contains(p.phase) ? 0 : -60
    if rise < 1, let seat {
      var flat = ArcadeView()
      flat.far = 420
      flat.away = P3(0, 1, 0.0001)
      flat.target = P3(4 - shift, 0, 0)
      flat.extent = 160 / Float(seat.height)
      flat.shift = P2(Float(seat.midX) * 2 - 1, 1 - Float(seat.midY) * 2)
      let t = max(0, (rise - 0.10) / 0.90)
      shot = .mix(flat, shot, t * t * t * (t * (6 * t - 15) + 10))
    }
    camera = shot.matrix(aspect: aspect, up: P3(0, 0, -1))
    var f = ArcadeFrame()
    f.camera = camera
    f.eye = SIMD4(shot.eye, Float(tick))
    let key = simd_normalize(P3(-0.40, 0.86, -0.34))
    f.shadow = ArcadeStage.light(key, at: P3(50, 0, 0), reach: 170, up: P3(0, 0, -1))
    f.key = SIMD4(key, 1.55 * light)
    f.flat = SIMD4(rise, 1, shift, 0)

    // The same uniforms hold reel strips on the other machine. Here they locate
    // the contact shade below each visible ball, including those already at rest.
    f.strips.0 = balls[0].seen ? SIMD4(balls[0].place, Self.size) : .zero
    f.strips.1 = balls[1].seen ? SIMD4(balls[1].place, Self.size) : .zero
    f.strips.2 = balls[2].seen ? SIMD4(balls[2].place, Self.size) : .zero
    f.strips.3 = balls[3].seen ? SIMD4(balls[3].place, Self.size) : .zero
    f.strips.4 = balls[4].seen ? SIMD4(balls[4].place, Self.size) : .zero
    f.strips.5 = balls[5].seen ? SIMD4(balls[5].place, Self.size) : .zero

    var lit: UInt32 = 0x3F80_0000
    for i in 6..<20 where i % 5 != 0 && glow[i] > 0.05 { lit |= 1 << UInt32(i) }
    let sectors = Float(bitPattern: lit)
    let angle = turn * .pi / 180
    let turned = simd_float4x4.turn(-angle, P3(0, 1, 0))
    let bright = max(0.35, glow.max() ?? 0)
    var items = [
      ArcadeItem(
        mesh: felt,
        parts: [
          ArcadePart(
            .felt, .move(60, 0, 0) * .turn(-.pi / 2, P3(1, 0, 0)), P3(0.006, 0.073, 0.056),
            rough: 0.95)
        ]),
      ArcadeItem(
        mesh: rails,
        parts: [ArcadePart(.body, matrix_identity_float4x4, P3(0.085, 0.028, 0.014), rough: 0.3)]),
      ArcadeItem(
        mesh: bowl,
        parts: [
          ArcadePart(.wheel, matrix_identity_float4x4, spare: SIMD4(angle, sectors, bright, 0))
        ]),
      ArcadeItem(
        mesh: gilt,
        parts: [ArcadePart(.plain, matrix_identity_float4x4, gold, rough: 0.2, metal: 1)]),
      ArcadeItem(
        mesh: frets,
        parts: [ArcadePart(.plain, turned, P3(0.93, 0.59, 0.23), rough: 0.22, metal: 1)]),
      ArcadeItem(
        mesh: crown, parts: [ArcadePart(.plain, turned, gold, rough: 0.16, metal: 1)]),
      ArcadeItem(
        mesh: hub, parts: [ArcadePart(.hub, matrix_identity_float4x4, spare: SIMD4(angle, 0, 0, 0))]
      ),
      ArcadeItem(
        mesh: dark,
        parts: [ArcadePart(.plain, matrix_identity_float4x4, P3(0.02, 0.024, 0.045), rough: 0.35)]),
      ArcadeItem(
        mesh: counter,
        parts: [
          ArcadePart(
            .digits, Self.counterPlace * .move(0, 0, 0.3),
            print: Float(ArcadeArt.Word.credit.rawValue), a: Float(p.credit),
            spare: SIMD4(36, 20, -2.2, 0))
        ], casts: false),
    ]
    let shine = SIMD4<Float>(angle, sectors, 0, 0)
    var spheres = balls.filter(\.seen).map {
      ArcadePart(.ball, .move($0.place.x, $0.place.y, $0.place.z), spare: shine)
    }
    // The board slides clear of the bowl as it leaves the picture.
    let clear = aside * simd_smoothstep(0.45, 1, rise)
    var tiles = [ArcadePart]()
    var stake = [ArcadePart]()
    let colors = [
      P3(0.10, 0.11, 0.15), P3(0.67, 0.285, 0.012), P3(0.004, 0.192, 0.124), P3(0.34, 0.009, 0.068),
    ]
    for i in 1..<20 {
      let row = i / 5
      let column = i % 5
      let at = P3(
        (column == 0 ? 123 : 123.5 + 24 * Float(column)) - 56 + clear, 0,
        (row == 0 ? 69 : 67.5 + 24 * Float(row)) - 80)
      let there = i > 5 && column > 0 && p.occupied >> i & 1 == 1
      let quiet: Float = there ? 0.35 : 1
      tiles.append(
        ArcadePart(
          .tile, .move(at.x, 0, at.z) * .turn(-.pi / 2, P3(1, 0, 0)), colors[row] * quiet,
          print: column > 0 ? Float(7 + column) : -1, a: glow[i] * 1.5, b: column == 0 ? 1 : 0,
          spare: SIMD4(22, 21.4, there ? 0 : 1, 0)))
      if there {
        spheres.append(ArcadePart(.ball, .move(at.x, 1.8 + Self.size, at.z), spare: shine))
      }
      if i == p.cell,
        [WheelSpin, WheelLand, WheelHit].contains(p.phase) || p.phase == WheelShift && p.balls > 0,
        !there || p.landed == i
      {
        for k in 0..<max(1, p.wager) {
          stake.append(
            ArcadePart(
              .coin, .move(at.x + 6.5, 2.7 + 1.75 * Float(k), at.z + 6), P3(1, 0.66, 0.22),
              rough: 0.24, metal: 1))
        }
      }
    }
    items.append(ArcadeItem(mesh: tile, parts: tiles))
    let words: [Int: ArcadeArt.Word] = [3: .times3, 4: .times4, 6: .times6, 12: .times12]
    items.append(
      ArcadeItem(
        mesh: plate,
        parts: [
          ArcadePart(
            .label, .move(66 + clear, 0, -11) * .turn(-.pi / 2, P3(1, 0, 0)), P3(0.72, 0.05, 0.07),
            rough: 0.25,
            print: Float((words[p.multiplier] ?? .spent).rawValue), a: 0.25 + joy,
            spare: SIMD4(0.68, 0.40, 0.16, 0.30))
        ]))
    items.append(ArcadeItem(mesh: sphere, parts: spheres))
    var rack = [ArcadePart]()
    for i in 0..<max(0, 6 - p.balls) {
      rack.append(ArcadePart(.ball, .move(127 + 11.6 * Float(i), 6.4, -42), spare: shine))
    }
    items.append(ArcadeItem(mesh: steel, parts: rack))
    let ready = p.enabled(.wager)
    items.append(
      ArcadeItem(
        mesh: lever,
        parts: [
          ArcadePart(
            .label, .move(137, 0.5 - push * 3.5, 96) * .turn(-.pi / 2, P3(1, 0, 0)),
            P3(0.82, 0.035, 0.05) * (ready ? 1 : 0.5), rough: 0.25,
            print: Float(ArcadeArt.Word.spin.rawValue), a: ready ? 0.55 : 0,
            spare: SIMD4(1.3, 0.36, -0.15, 0.32))
        ]))
    var paid = coins.parts()
    for i in paid.indices { paid[i].model = Self.bank * paid[i].model }
    items.append(ArcadeItem(mesh: coin, parts: paid + stake))
    items.append(
      ArcadeItem(mesh: back, parts: [ArcadePart(.room, .move(0, 60, -420))], casts: false))
    let lamps = [
      ArcadeLamp(place: SIMD4(0, 90, -20, 190), color: SIMD4(1, 0.90, 0.72, 1.7 + 1.6 * joy)),
      ArcadeLamp(place: SIMD4(138, 80, 20, 170), color: SIMD4(1, 0.86, 0.66, 1.1)),
      ArcadeLamp(place: SIMD4(-140, 60, 60, 220), color: SIMD4(1, 0.42, 0.20, 4)),
      ArcadeLamp(place: SIMD4(40, 70, 160, 220), color: SIMD4(0.30, 0.62, 1, 3)),
      ArcadeLamp(place: SIMD4(156, 14, -52, 60), color: SIMD4(1, 0.45, 0.10, 0.9)),
    ]
    return stage.draw(
      items, f, lamps: lamps, art: art, print: print, picture: picture, into: image,
      showing: drawable)
  }

  enum Spot {
    case cell(Int)
    case spin
    case wheel(Float, Float)
  }
  func spot(_ s: Spot) -> (CGPoint, CGSize) {
    let clear = aside * simd_smoothstep(0.45, 1, rise)
    var at = P3.zero
    var half = P3(12, 0, 12)
    switch s {
    case .cell(let i):
      at = P3(
        (i % 5 == 0 ? 123 : 123.5 + 24 * Float(i % 5)) - 56 + clear, 2,
        (i < 5 ? 69 : 67.5 + 24 * Float(i / 5)) - 80)
    case .spin: (at, half) = (P3(137, 6, 96), P3(34, 0, 11))
    case .wheel(let x, let z): (at, half) = (P3(x, 14, z), P3(16, 0, 16))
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
