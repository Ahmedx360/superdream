import simd

// A shaft connects the same tile on two different, independently streamed
// floors. The live task owns the swap. Keep its airborne trainer and its
// steam continuous across the short period when neither map is readable.
struct SpringJet {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  private enum Shot: Int32 {
    case idle, pit, fall, vent, hop
  }
  private var shot = Shot.idle
  private var age: Float = 0
  private var clock: Float = 0
  private var loader = 0
  private var challenger: Int32 = 0
  var discharge: Bool { active || challenger != 0 }
  private var origin = V2.zero
  private var heading: Float = 0
  private var thrust: Float = 0
  private var burst: Float = 0
  private var shift: Float = 0
  private(set) var avatar: FieldActor?
  private(set) var vapor: Float = 0
  var active: Bool { shot != .idle }
  var rising: Bool { shot == .vent || shot == .hop }
  func camera(_ position: V2) -> V2 {
    position + V2(0, shift)
  }
  mutating func hold(_ phase: RegionPhase) -> Bool {
    guard phase == RegionLoad, shot == .pit || shot == .vent,
      loader < 16, vapor == 1
    else { return false }
    loader += 1
    clock += 1
    return true
  }
  private func ease(_ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (age - start) / (end - start)))
    return u * u * (3 - 2 * u)
  }
  // Rejoin an in-flight snapshot at the current task step. The incoming
  // tasks have their own timers and must also work without a departure.
  private func firstFrame(_ shot: Shot, _ state: SpringState) -> Float {
    let count = Float(state.count)
    switch (shot, state.step) {
    case (.pit, 2): return 17
    case (.pit, 3): return 30
    case (.pit, 4): return 49
    case (.fall, 1), (.hop, 1): return 1
    case (.fall, 2), (.hop, 2): return 20
    case (.fall, 3): return 21
    case (.fall, 4): return 35
    case (.fall, 5), (.fall, 6): return 35 + count
    case (.vent, 1): return count - 1
    case (.vent, 2): return 7
    case (.vent, 3): return 7 + count
    case (.vent, 4): return 33
    case (.vent, 5): return 34
    case (.hop, 3): return 32 + Float(state.leap)
    default: return 0
    }
  }
  mutating func sample(_ map: Int32, locked: Bool, missing: Set<Int32>) {
    var data = SpringState()
    guard locked, map == 0x104 || map == 0x204,
      let next = Shot(rawValue: fieldSpringRead(&data)), next != .idle,
      RegionStream.catalog[0x104] != nil, RegionStream.catalog[0x204] != nil,
      !missing.contains(0x104), !missing.contains(0x204)
    else {
      if active || (challenger != 0 && map != 0x104 && map != 0x204) { self = Self() }
      return
    }
    if challenger != 0 { self = Self() }
    let start = firstFrame(next, data)
    age = next == shot ? max(age + 1, start) : start
    clock = active ? clock + 1 : start
    if next != shot {
      heading = Pose.angle(data.face)
      origin = V2(Float(data.x - (data.leap > 0 ? 1 : 0)), Float(data.z))
    }
    shot = next
    loader = 0
    let leap = Float(data.leap) / 16
    let p = origin + V2(leap, 0)
    avatar = FieldActor(
      id: 255, tx: data.x, tz: data.z, face: data.face, action: 255,
      x: p.x, z: p.y, phase: 1, distant: false, graphic: UInt8(data.graphic))
    switch shot {
    case .pit:
      thrust = ease(5, 37)
      burst = ease(13, 42)
      vapor = ease(33, 69)
      shift = 0.57 * ease(17, 47) * (1 - ease(48, 70))
    case .fall:
      thrust = 0.27 + 0.73 * ease(28, 37)
      burst = (1 - ease(36, 47)) * (0.44 + 0.56 * ease(31, 36))
      vapor = 1 - ease(0, 19)
      shift = -1.16 * ease(0, 16) * (1 - ease(16, 38))
    case .vent:
      thrust = ease(5, 27)
      burst = ease(0, 14)
      vapor = ease(24, 54)
      shift = -1.58 * ease(10, 35) * (1 - ease(35, 55))
    case .hop:
      thrust = 1 - ease(20, 46)
      burst = 1 - ease(22, 48)
      vapor = 1 - ease(0, 19)
      shift = -0.31 * ease(8, 30) * (1 - ease(32, 48))
    case .idle: break
    }
  }
  // Rival reveals are independent of the player's shaft travel. Their
  // trainer approach and text still use the ordinary field input rules.
  private mutating func trainers(_ poses: inout [Int32: Pose]) {
    let state = fieldSpringTrainers()
    for i: Int32 in 1...8 where state.buried & (1 << i) != 0 { poses.removeValue(forKey: 1000 + i) }
    guard !active else { return }
    let id = 1000 + state.challenger
    guard state.challenger > 0, var trainer = poses[id] else {
      if challenger != 0 { self = Self() }
      return
    }
    age = challenger == id ? age + 1 : 0
    challenger = id
    if state.height >= 0 { age = max(age, 14) }
    clock = age
    origin = trainer.position
    burst = 0.85 * ease(0, 10) * (1 - ease(16, 30))
    thrust = 0.72 * ease(0, 14)
    if state.height < 0 {
      trainer.lift = -1.85 + 1.94 * ease(1, 14)
    } else {
      trainer.lift = Float(state.height) / 16
    }
    trainer.action.x = max(0, trainer.lift)
    trainer.tilt = -0.18 * sin(.pi * ease(0, 27))
    poses[id] = trainer
  }
  mutating func stage(_ poses: inout [Int32: Pose], position: V2) {
    trainers(&poses)
    guard let avatar else { return }
    var hero = Pose(position: position, graphic: Int32(avatar.graphic), scale: 0.84, yaw: heading)
    var tuck: Float = 0
    var bend: Float = 0
    var gait: Float = 0
    switch shot {
    case .pit:
      let drop = ease(16, 39)
      hero.lift = 0.16 * sin(.pi * ease(4, 20)) - 1.84 * drop
      hero.yaw += 3.42 * ease(2, 35)
      hero.tilt = -0.18 * sin(.pi * ease(3, 30))
      gait = ease(0, 20)
      tuck = ease(5, 22)
      bend = sin(.pi * ease(0, 12))
    case .fall:
      let descent = min(1, age / 35)
      hero.lift = 3.72 * (1 - descent * descent)
      hero.yaw += 1.63 * (1 - ease(0, 36))
      hero.tilt = 0.22 * sin(.pi * ease(32, 47))
      gait = 1 - ease(30, 46)
      tuck = 1 - ease(21, 35)
      bend = sin(.pi * ease(32, 45))
    case .vent:
      let rise = min(1, max(0, (age - 9) / 30))
      hero.lift = 4.6 * rise * rise
      hero.yaw -= 1.3 * ease(10, 33)
      hero.tilt = 0.21 * sin(.pi * ease(0, 16)) - 0.24 * ease(10, 25)
      gait = ease(3, 24)
      tuck = ease(7, 19)
      bend = sin(.pi * ease(0, 16))
    case .hop:
      let leap = ease(32, 48)
      let release = ease(3, 30)
      hero.lift = -1.88 * (1 - release) + 0.56 * release * (1 - leap) + 0.42 * sin(leap * .pi)
      hero.yaw = .pi * 0.5 * ease(18, 37)
      hero.tilt = -0.13 * sin(.pi * release) + 0.19 * sin(.pi * leap)
      gait = 1 - leap
      tuck = 1 - ease(30, 47)
      bend = sin(.pi * ease(43, 48))
    case .idle: break
    }
    hero.action = C(tuck, 0, bend, 0)
    hero.phase = 1.1 + age * 0.076
    hero.weight = gait
    poses[255] = hero
  }

  // A rolling wall of vapour reaches both edges before swapping floor
  // geometry. The camera can keep moving inside it during the loader.
  func lens(quiet: Bool) -> C {
    C(vapor, quiet ? 0 : clock / 60, rising ? 1 : -1, -1)
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard discharge, burst > 0, !quiet, vapor < 1 else { return }
    let foot = V(origin.x, 0.065, origin.y)
    let upright = V(0, 0.59, -0.81)
    let strength = (rising ? 0.62 : 0.47) * burst
    // Small hot pulses vent through the rim. They cool, roll outwards
    // and rise in the wake. Depth testing carries them around the body.
    for i in 0..<43 {
      let n = Float(i)
      let wind = clock * (0.023 + 0.003 * sin(n * 5.2))
      let t = (wind + n * 0.618).truncatingRemainder(dividingBy: 1)
      let a = n * 2.037 + 1.17 * t
      let radial = V(cos(a), 0, sin(a))
      let speed = 0.89 + 0.36 * sin(6.7 * n)
      let height = speed * (0.28 + thrust * (rising ? 2.73 : 1.1))
      let cloud = foot + radial * (0.24 + 0.87 * t * t) + V(0, t * height, 0)
      let size = (0.14 + t * 0.47) * speed
      let dx = V(size, 0, 0)
      let dy = upright * (size * (0.91 + 0.58 * thrust))
      let opacity = strength * sin(.pi * t) * (sin(a) > 0 ? 0.29 : 0.84)
      let color = C(1 - 0.29 * t, 0.86 + 0.04 * t, 0.65 + 0.32 * t, opacity)
      func billow(_ u: Float, _ v: Float) -> BattleInk.Vertex {
        .init(position: cloud + dx * u + dy * v, color: color, brush: C(u, v, 11, n + 3 * t))
      }
      let l = billow(-1, -1)
      let r = billow(1, -1)
      let s = billow(1, 1)
      let q = billow(-1, 1)
      ink.vertices.append(contentsOf: [l, r, s, s, q, l])
    }
    // Beads of condensed water break away from the spout on short,
    // individually timed ballistic arcs. Shades pick up the copper floor.
    for i in 0..<27 {
      let n = Float(i)
      let u = (clock * 0.039 + n * 0.753).truncatingRemainder(dividingBy: 1)
      let dir = V(cos(n * 3.72), 0, sin(n * 3.72))
      let h = (0.45 + thrust * (rising ? 1.13 : 0.43)) * (1 + 0.3 * sin(n * 6))
      let drop = foot + dir * (0.27 + u * 0.91) + V(0, h * 4 * u * (1 - u), 0)
      let edge = (dir * 0.91 + V(0, h * (4 - 8 * u), 0)) * 0.019
      let glint = C(1, 0.97, 0.84, burst * sin(.pi * u))
      let side = V(0.017, 0, 0)
      ink.quad(drop - edge, drop + side, drop + edge, drop - side, glint, glint)
    }
  }
}
