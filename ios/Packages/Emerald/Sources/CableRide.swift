import simd

// The mountain panorama is a render-only pack. It never supplies a
// collision layout, an emulator destination or an input mode.
struct CableRide {
  static let skyway: Int32 = 254
  static let cabin: Int32 = 9700, opposite: Int32 = 9701
  static let panels: [Int32] = [9702, 9703, 9704, 9705]
  static func station(_ id: Int32) -> Bool { id == 19 || id == 0x113 }
  private(set) var tick: Int32 = -1
  private(set) var opacity: Float = 1
  private(set) var shot: Shot?
  private var boarding = 0
  private var exitFrames = 0

  private func ramp(_ f: Float) -> Float {
    let t = min(1, max(0, f))
    return t * t * (3 - 2 * t)
  }

  // Sliding panels and the suspended body share a transform during sway.
  private func place(_ body: Pose, opening: Float, returning: Bool, in poses: inout [Int32: Pose]) {
    poses[returning ? Self.opposite : Self.cabin] = body
    for side in 0...1 {
      var door = body
      let travel: Float = (side == 0 ? -1 : 1) * (0.264 + opening * 0.52)
      door.position += V2(cos(body.yaw), -sin(body.yaw)) * travel
      poses[Self.panels[(returning ? 2 : 0) + side]] = door
    }
  }

  mutating func platform(_ poses: inout [Int32: Pose]) {
    guard let car = poses[1002], car.graphic == 114 else { return }
    poses[1002] = nil
    let position = car.position
    place(Pose(position: position, yaw: 0), opening: 1, returning: false, in: &poses)
    if var hero = poses[255], abs(hero.position.x - position.x) < 0.35 {
      hero.lift += 0.088 * ramp((1.44 - abs(hero.position.y - position.y)) * 2)
      poses[255] = hero
    }
  }

  // Pull back to show the valley as the second car passes, then track in to
  // meet the mountain side of the cabin, in a single continuous camera move.
  struct Shot {
    let focus: SIMD3<Float>
    let offset: SIMD3<Float>
    let time: Float
    func projection(_ aspect: Float) -> simd_float4x4 {
      let t = 2.52 * min(1, sqrt(aspect / 0.84))
      typealias V = SIMD4<Float>
      return simd_float4x4(rows: [
        V(t / aspect, 0, 0, 0), V(0, t, 0, 0), V(0, 0, -1.001, -0.08), V(0, 0, -1, 0),
      ])
    }
  }

  // Called before FieldHandoff. Only the two known transit callbacks can
  // start a flight. A bounded load bridge ends on the first destination
  // frame, when the normal station entry and actor reader take over.
  mutating func sample(_ phase: RegionPhase, current: Int32, poses: inout [Int32: Pose]) -> Bool {
    var ride = FieldCable()
    switch fieldCableRead(&ride) {
    case 1 where ride.source == current:
      boarding += 1
      guard boarding <= 40, var hero = poses[255], let body = poses[Self.cabin] else { break }
      let age = Float(boarding)
      let step = ramp(age / 15)
      hero.position = body.position + V2(0, 1 - step * 0.79)
      hero.yaw = .pi * (1 - ramp((age - 12) / 14))
      hero.weight = sin(step * .pi)
      hero.phase = 4.44 * step
      hero.lift = 0.088
      poses[255] = hero
      place(body, opening: 1 - ramp((age - 14) / 14), returning: false, in: &poses)
      opacity = 1 - ramp((age - 12) / 21)
      return true
    case 2:
      boarding = 0
      tick = ride.tick
      exitFrames = 0
      let t = Float(tick) / 617
      // Brake gently during the first and last fifth of the transit.
      let q = min(t, 1 - t)
      let distance = q < 0.2 ? q * q * 3.125 : (q - 0.1) * 1.25
      let along = t < 0.5 ? distance : 1 - distance
      let outbound = ride.source == 19
      let x = 5 + 38 * (outbound ? along : 1 - along)
      let sign: Float = outbound ? 1 : -1
      let sec = Float(tick) / 59.7275
      func height(_ x: Float) -> Float {
        // Same span and sag as the twin ropes in skyway.mjs.
        let span = x / 16 - floor(x / 16)
        return 5.3 + 0.225 * x - 1.2 * span * (1 - span)
      }
      let sway = 0.018 * sin(2.91 * sec) + 0.009 * sin(sec * 5.1)
      let body = Pose(position: V2(x, 20 - 3.24 * sway), lift: height(x), tilt: sway, yaw: 0)
      let other = Pose(position: V2(48 - x, 16.35), lift: height(48 - x), yaw: 0)
      poses.removeAll(keepingCapacity: true)
      place(body, opening: 0, returning: false, in: &poses)
      place(other, opening: 0, returning: true, in: &poses)
      let glance = ramp((t - 0.24) * 6) - ramp((t - 0.54) * 5)
      let facing = sign * (0.42 - 1.18 * glance + 0.19 * sin(sec * 1.28))
      poses[255] = Pose(
        position: body.position + V2(0, 0.30), graphic: ride.graphic,
        lift: body.lift + 0.088 - 0.30 * sway, scale: 0.9, tilt: sway, yaw: facing)
      let opening = sin(.pi * t)
      let radius: Float = 5.20 + opening * 4.08
      var arc = -0.58 * sign * cos(.pi * t)
      if outbound {
        // Lead the orbit over the wooded shoulder at x = 7 so the middle
        // ridge lingers. Rejoin the original arc before the cars meet.
        arc += 0.032 * (ramp((x - 5.5) / 4.5) - ramp((x - 10) / 10))
      }
      let focus = SIMD3<Float>(x + 0.35 * sign * opening, body.lift + 1.41, 20)
      let offset = SIMD3<Float>(radius * sin(arc), 1.85 + 1.48 * opening, radius * cos(arc))
      shot = Shot(focus: focus, offset: offset, time: sec)
      opacity = ramp(Float(tick) / 22) * ramp(Float(617 - tick) / 23)
      return true
    default:
      if current == Self.skyway, phase == RegionLoad, tick == 617, exitFrames < 20 {
        exitFrames += 1
        return true
      }
    }
    if tick >= 0 || boarding > 0 { self = Self() }
    return false
  }
}
