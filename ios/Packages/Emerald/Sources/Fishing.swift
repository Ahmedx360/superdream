import Foundation
import simd

// A snapshot, never a second fishing clock. In particular step 8 acknowledges
// a pull, not a catch. Good and Super can go straight back to printing dots.
struct Fishing {
  private let state: FishingFrame
  let page: (text: String, waiting: Bool)?
  var landed: Bool { state.step == 10 }
  var water: SurfRide.Signal? {
    state.mounted ? .init(phase: 3, partner: state.partner, jump: 0, diveTick: 0) : nil
  }

  static func read() -> Fishing? {
    var f = FishingFrame()
    guard fishingRead(&f) else { return nil }
    let rod = withUnsafeBytes(of: f.rod) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    let message = withUnsafeBytes(of: f.message) {
      String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
    }
    var text = rod
    switch f.step {
    case 4...6:
      text += "  " + String(repeating: "· ", count: Int(f.dots))
    case 7:
      if f.timer + 1 < f.limit {
        text = message + "   A"
      } else {
        text = message
      }
    case 8, 9:
      text = rod + "  ✓"
    case 10, 15:
      if f.step == 10 && f.timer != 0 { return Fishing(state: f, page: nil) }
      if !message.isEmpty { text = message }
    default: break
    }
    return Fishing(
      state: f, page: (text, f.waiting))
  }

  // SurfRide still owns heading, flotation and the carrier. Give it the
  // riding outfit for its checks, then pose the fishing mesh on that root.
  func rider(_ actor: FieldActor) -> FieldActor {
    var a = actor
    if state.mounted { a.graphic = state.costume == 138 || state.costume == 92 ? 92 : 2 }
    return a
  }

  private var armed: Bool { state.costume == 137 || state.costume == 138 }
  private var beat: Float { Float(state.dots * 20 + state.timer) }
  private var pull: Float {
    let t = Float(state.timer)
    switch state.step {
    case 2: return t < 16 ? sin(.pi * t / 16) : 0
    case 3: return state.pulls > 0 ? 1 : 0
    case 4: return state.pulls > 0 ? max(0, 1 - beat / 18) : 0
    case 7, 12: return 0.32 + 0.27 * sin(t * 0.47)
    case 8, 9: return 1
    case 10: return 0.81 + 0.18 * cos(Float(state.printed) * 0.37)
    case 14: return sin(.pi * Float(state.retract) / 16)
    default: return 0
    }
  }

  func stage(_ poses: inout [Int32: Pose]) {
    guard armed, var p = poses[255] else { return }
    p.graphic = Int32(state.costume)
    p.weight = pull
    p.phase = 0  // First moving cel is the high, two-handed pull.
    p.tilt = 0
    if state.mounted, let mount = poses[SurfRide.mount] {
      // Riding meshes have folded legs. Both fishing packs have planted
      // soles, so seat those on the back at the fitted SurfRide scale.
      let back: Float
      switch mount.graphic {
      case 183:
        back = 0.86
        p.position += V2(sin(p.yaw), cos(p.yaw)) * 0.15
      case 184: back = 0.91
      default: back = 1.16
      }
      p.lift = mount.lift + back
    }
    poses[255] = p
  }

  // The registered 13-pose packs end with a five-sided line fixed to
  // the floor. Keep everything through the last guide, replacing just that
  // span and its caps with the moving world-space line below.
  static func tackleCount(_ count: Int, stride: Int, poses: Int, texture: Int) -> Int {
    guard texture == 0, poses == 13, stride == 87080, count == 23466 else { return count }
    return count - 48
  }

  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>

  func draw(_ ink: inout BattleInk, hero: Pose, map: Int32, field: Follow, quiet: Bool) {
    guard armed, hero.graphic == Int32(state.costume) else { return }
    let up = V(0, 1, 0)
    let front = V(sin(hero.yaw), 0, cos(hero.yaw))
    let side = V(front.z, 0, -front.x)
    let root = V(hero.position.x, hero.lift + 0.012, hero.position.y)
    // Last two eyes of the supplied 137/138 tackle chunk. Follow the
    // renderer's idle-to-pull blend and extend the fine thread to the float.
    let guide = V(-0.231, 0.937, 1.224) + V(-0.035, 0.394, -0.225) * hero.weight
    let tip = root + (side * guide.x + up * guide.y + front * guide.z) * hero.scale
    var pool = root + (front * 1.91 - side * 0.394) * hero.scale
    // A valid cast only guarantees the adjacent square. In a narrow
    // inlet keep the cork and its wake on that tile instead of the bank.
    let x = Int(pool.x.rounded())
    let z = Int(pool.z.rounded())
    let index = z * field.width + x
    let narrow =
      x >= 0 && x < field.width && field.cells.indices.contains(index)
      && field.cells[index] >> 12 != 1
    if narrow { pool = root + front * 1.04 - side * 0.08 }
    pool.y = map == 0x1200 ? 0.075 : 0.028
    let biting = state.step == 7
    let age = Float(state.timer)
    // Cast and return each have four four-tick sprite commands. The
    // initial task timer continues to 60 even after the float has settled.
    let cast = state.step == 2 ? max(0, 1 - age / 16) : 0
    let reel = state.step == 14 ? Float(state.retract) / 16 : 0
    let air = max(cast, reel)
    let dip: Float = biting ? 0.078 + 0.04 * sin(age * 0.59) : 0
    let bob = quiet ? 0 : 0.015 * sin(beat * 0.22)
    let arc = up * (0.068 + bob - dip + air * (1 - air) * 0.95)
    let cork = pool + (tip - pool) * (air * 0.84) + arc
    let pearl = C(0.98, 0.97, 0.79, 1)
    let red = C(1, 0.13, 0.054, 1)
    let dark = C(0.039, 0.083, 0.13, 1)
    let thin = C(0.79, 0.97, 0.92, 0.83)
    for axis in [side, front] {
      let edge = axis * 0.009
      ink.quad(tip - edge, tip + edge, cork + edge, cork - edge, thin, pearl)
    }
    // Faceted, lacquered cork with a pale belt and a red antenna.
    func rim(_ i: Int) -> V {
      let a = Float(i) * .pi / 4
      return front * cos(a) + side * sin(a)
    }
    func band(_ y: Float, _ r: Float, _ h: Float, _ s: Float, _ a: C, _ b: C) {
      let lo = cork + up * y
      let hi = cork + up * h
      for i in 0..<8 {
        let u = rim(i)
        let v = rim(i + 1)
        ink.quad(lo + u * r, lo + v * r, hi + v * s, hi + u * s, a, b)
      }
    }
    band(-0.09, 0.01, 0, 0.073, dark, dark)
    band(0, 0.073, 0.036, 0.071, pearl, pearl)
    band(0.036, 0.071, 0.102, 0.016, red, red)
    band(0.102, 0.016, 0.174, 0.009, red, pearl)
    guard air == 0 else { return }

    let strike = biting || landed || state.step == 8 || state.step == 9
    let t: Float
    switch state.step {
    case 2: t = age - 16
    case 7, 8, 9, 12: t = age
    case 10: t = Float(state.printed)
    default: t = beat + 45
    }
    for offset: Float in [0, 0.5] {
      let wave = t / (strike ? 19 : 40) + offset
      let u = quiet ? offset + 0.2 : wave - floor(wave)
      let radius = 0.09 + u * (narrow ? 0.29 : strike ? 0.55 : 0.36)
      var points = [V]()
      var widths = [V]()
      for i in 0...24 {
        let a = Float(i) * .pi / 12
        let ray = front * cos(a) + side * sin(a)
        points.append(pool + ray * radius + up * 0.012)
        widths.append(ray * ((strike ? 0.045 : 0.026) * (1 - u)))
      }
      ink.strip(points, widths, C(0.68, 0.97, 1, 0.93 - u * 0.8), 1)
    }
    if !quiet && t < 17 && (strike || state.step == 2) {
      for i in 0..<8 {
        let u = t / (13 + Float(i % 3) * 2)
        if u >= 1 { continue }
        let height: Float = strike ? 0.42 : 0.19
        let p = pool + rim(i) * (0.1 + u * 0.36) + up * (height * 4 * u * (1 - u))
        let w = rim(i + 2) * (0.038 * (1 - u))
        let h = (rim(i) * 0.04 + up * 0.1) * (1 - u)
        ink.quad(p - w, p - h, p + w, p + h, thin, pearl)
      }
    }
  }
}

// The battle starter is shared by wild encounters. Only bridge it when
// the immediately preceding observation was a landed rod or that bridge.
struct FishingRoute {
  private(set) var cast: Fishing?
  private(set) var returning = false
  private var caught = false

  mutating func sample() -> RegionPhase? {
    cast = Fishing.read()
    returning = cast == nil && fishingBagReturn()
    if caught && cast == nil && fishingBattleStart() { return RegionBattlePan }
    caught = cast?.landed == true
    return cast == nil ? nil : RegionScript
  }
}
