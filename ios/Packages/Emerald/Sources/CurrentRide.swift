import simd

// One per SurfRide. Sample once per cartridge frame, before SurfRide computes
// forward, stroke and wake. The ROM owns both the route and the end of a run.
struct CurrentRide {
  private(set) var center: V2?
  private(set) var forced = false
  private var bank: Float = 0
  private var pressure: Float = 0
  private var yawRate: Float = 0
  private var axis = V2.zero
  private var wash = CurrentWash()

  mutating func rebase(_ shift: V2) {
    if let point = center { center = point + shift }
    wash.rebase(shift)
  }

  // Ease only the half of a step that touches a corner. Unit slope at
  // the splice, zero slope at the turn, no diagonal through the bank.
  private func ease(_ t: Float) -> Float {
    let u = max(0, 1 - 2.5 * t)
    return t * (1 - u * u)
  }

  private func turn(_ from: Int32, _ to: Int32) -> Float {
    if to == 0 { return 0 }
    let a = Pose.angle(to) - Pose.angle(from)
    // Choose the same side of a half turn on both sides of the tile.
    if a > .pi { return a - 2 * .pi }
    if a < -.pi { return a + 2 * .pi }
    return a
  }

  // Split the heading change across the two actions. A short elbow may
  // have a second bend only six frames away. Both ease to zero angular
  // speed in the middle of that tile. Allow more time for a reversal.
  private func shoulder(_ angle: Float, _ ticks: Float) -> Float {
    let radius: Float = abs(angle) > 2 ? 4 : 3
    let u = 0.5 * max(0, 1 - ticks / radius)
    return angle * u * u * (3 - 2 * u)
  }

  private mutating func steer(_ heading: Float, toward target: Float) -> Float {
    let error = atan2(sin(target - heading), cos(target - heading))
    // A manually held direction can oppose a one-tile jet over and over.
    // Bound both speed and acceleration when the next input was unknowable.
    let rate = min(0.45, max(-0.45, error))
    yawRate += min(0.21, max(-0.21, rate - yawRate))
    bank += (yawRate * 2.2 - bank) * 0.48
    return heading + yawRate
  }

  mutating func sample(
    _ state: SurfRide.Signal, hero: FieldActor, map: Int32, heading: Float
  ) -> Float? {
    // A jet can hand directly to the dismount jump. Release the saddle
    // immediately, but let the last spray fall alongside SurfWake's splash.
    if state.phase == 4 {
      center = nil
      forced = false
      pressure = 0
      bank = 0
      yawRate = 0
      wash.advance()
      return nil
    }
    guard state.phase == 3, state.diveTick == 0 else {
      self = Self()
      return nil
    }
    let raw = V2(hero.x, hero.z)
    if let center, distance(center, raw) > 0.55 { self = Self() }
    var step = FieldCurrent()
    guard fieldCurrentRead(&step), step.map == map, step.x == hero.tx, step.z == hero.tz,
          step.face == hero.face else {
      center = nil
      forced = false
      wash.advance()
      pressure *= 0.74
      guard pressure >= 0.002 else {
        pressure = 0
        yawRate = 0
        bank = 0
        return nil
      }
      return steer(heading, toward: Pose.angle(hero.face))
    }

    let t = Float(step.frame) / Float(step.duration)
    let entering = turn(step.incoming, step.face)
    let leaving = turn(step.face, step.outgoing)
    axis = V2(directions[Int(step.face - 1)].0)
    let end = V2(Float(step.x), Float(step.z))
    let start = end - axis
    var progress = t
    if t < 0.5 && entering != 0 { progress = ease(t) }
    if t > 0.5 && step.outgoing != step.face { progress = 1 - ease(1 - t) }
    let point = start + axis * progress

    let entry = shoulder(entering, Float(step.frame))
    let exit = shoulder(leaving, Float(step.duration - step.frame))
    let target = Pose.angle(step.face) - entry + exit
    let stride = distance(point, center ?? raw)
    let load = min(1, stride * 6)
    let drive: Float = step.forced ? 0.62 + 0.38 * load : 0.32 * t * t
    pressure += (drive - pressure) * 0.33
    forced = step.forced
    center = point
    wash.advance()
    wash.shore(step)
    return steer(heading, toward: target)
  }

  // Match the positive pitch and +Z forward convention of Field.metal.
  // Preserve the supplied species' fitted contact under the rider. The
  // rider's root stays on the camera rail. Move the saddle with the hips
  // as the trainer braces, then rotate the swimmer around that contact.
  mutating func fit(_ rider: inout Pose, _ body: inout Pose) {
    guard pressure > 0 else { return }
    let forward = V2(sin(body.yaw), cos(body.yaw))
    let pitch = -0.053 * pressure + 0.036 * abs(bank)
    let dip = -0.043 * pressure - 0.031 * abs(bank)
    let seat: Float = 0.64
    let reach = seat * sin(rider.tilt)
    let height = seat * cos(rider.tilt)
    let below = body.lift - rider.lift - height
    let fore = dot(body.position - rider.position, forward) - reach
    rider.yaw += 0.23 * bank
    rider.tilt += 0.124 * pressure + 0.094 * abs(bank)
    rider.lift += dip
    let lean = V2(sin(rider.yaw), cos(rider.yaw))
    let saddle = rider.position + lean * (seat * sin(rider.tilt))
    body.position = saddle + forward * (fore * cos(pitch) + below * sin(pitch))
    body.lift = rider.lift + seat * cos(rider.tilt) + below * cos(pitch) - fore * sin(pitch)
    // Bank in local skin space. Store the pivot height before adding pitch.
    body.action.y = -(below * cos(body.tilt) + fore * sin(body.tilt)) / body.scale
    body.action.z = -0.24 * bank
    body.tilt += pitch
    if center != nil {
      wash.strike(body, axis: axis, pressure: pressure, bank: bank)
    }
  }

  static func banked(_ joints: [simd_float4x4], body: Pose) -> [simd_float4x4] {
    guard body.action.z != 0 else { return joints }
    let pivot = SIMD3<Float>(0, body.action.y, 0)
    let roll = simd_quatf(angle: body.action.z, axis: SIMD3<Float>(0, 0, 1))
    var transform = simd_float4x4(roll)
    transform.columns.3 = SIMD4(pivot - roll.act(pivot), 1)
    return joints.map { transform * $0 }
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    if !quiet { wash.draw(&ink) }
  }
}

// SurfWake owns the displacement, shadow and persistent twin trails.
// Add the short, asymmetric bow sheet and spray thrown off the outside
// shoulder. Detached beads retain their launch velocity across a turn.
private struct CurrentWash {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  private struct Bead {
    var source: V2
    let velocity: V2
    let life, height, size: Float
    var age: Float = 0
  }
  private var beads = [Bead]()
  private var tick = 0
  private var origin = V2.zero
  private var water: UInt64 = 0
  private var bow: V2?
  private var face = V2.zero
  private var beam: Float = 0
  private var reach: Float = 0
  private var bank: Float = 0
  private var pressure: Float = 0

  mutating func rebase(_ shift: V2) {
    origin += shift
    for i in beads.indices { beads[i].source += shift }
    if let p = bow { bow = p + shift }
  }

  mutating func advance() {
    bow = nil
    for i in beads.indices { beads[i].age += 1 }
    beads.removeAll { $0.age > $0.life + 7 }
  }

  mutating func shore(_ step: FieldCurrent) {
    origin = V2(Float(step.x - 4), Float(step.z - 4))
    water = step.water
  }

  private func wet(_ p: V2) -> Bool {
    let x = Int(p.x.rounded() - origin.x), z = Int(p.y.rounded() - origin.y)
    return (0..<8).contains(x) && (0..<8).contains(z) && water >> (8 * z + x) & 1 != 0
  }

  private func force(_ side: Float) -> Float {
    min(1.45, pressure * (0.77 - 0.79 * side * bank) + 0.21 * abs(bank))
  }

  mutating func strike(_ body: Pose, axis: V2, pressure: Float, bank: Float) {
    face = V2(sin(body.yaw), cos(body.yaw))
    // Waterline sections measured from the three fitted swimmer meshes.
    // Marill sits farther forward. The whale parts a broad sheet just
    // ahead of its flippers. Keep each crest attached to the pitching hull.
    let offset: Float
    switch body.graphic {
    case 183: (offset, beam, reach) = (0.45, 0.55, 0.57)
    case 184: (offset, beam, reach) = (0.51, 0.47, 0.49)
    default: (offset, beam, reach) = (0, 0.81, 0.78)
    }
    let root = body.position + face * offset
    bow = root
    self.bank = bank
    self.pressure = pressure
    tick = (tick + 1) % 65536
    for side: Float in [-1, 1] {
      let strength = force(side)
      guard strength > 0.22 else { continue }
      let cross = side * V2(face.y, -face.x)
      let seed = Float(tick) * 2.398 + 2.11 * side
      let pulse = 0.5 + 0.5 * sin(seed)
      let origin = root + cross * (beam * (0.76 + 0.12 * pulse))
        + face * (reach * (0.53 + 0.15 * cos(seed)))
      guard wet(origin) else { continue }
      let velocity = axis * (0.042 + 0.018 * pulse) + cross * (0.019 + 0.023 * strength)
      let life = 7 + 3.3 * strength + 4 * pulse
      let peak = (0.09 + 0.25 * pulse) * strength
      let size = 0.019 + 0.014 * (1 + cos(seed * 1.73))
      beads.append(Bead(source: origin, velocity: velocity, life: life, height: peak, size: size))
    }
  }

  private func surface(_ p: V2, _ lift: Float = 0) -> V { V(p.x, 0.071 + lift, p.y) }

  func draw(_ ink: inout BattleInk) {
    if let bow {
      for side: Float in [-1, 1] {
        let k = force(side)
        let lateral = side * V2(face.y, -face.x)
        var last: (V, V, V, C)?
        for i in 0...12 {
          let u = Float(i) / 12
          let wave = sin(Float(tick) * 0.49 - 8.2 * u + side)
          let curl = max(0, sin(u * .pi)) * k
          let along = reach * (1 - u * (0.52 + 0.94 * u))
          let cross = 0.055 + beam * sin(u * 1.67) + 0.022 * wave
          let rim = bow + face * along + lateral * cross
          let normal = face * (1 - u) + lateral * u
          let outer = rim + normal * (0.078 * curl)
          let inner = rim - normal * (0.105 * curl)
          guard wet(outer), wet(inner) else { last = nil; continue }
          let crest = surface(rim, curl * (0.104 + 0.041 * wave))
          let foot = surface(inner)
          let tip = surface(outer, curl * 0.032)
          let white = C(0.81, 1, 0.99, min(0.96, curl * (0.83 + 0.14 * wave)))
          if let (a, b, c, color) = last {
            ink.quad(a, foot, crest, b, C(0.05, 0.62, 0.79, 0.48 * curl), white)
            ink.quad(b, c, tip, crest, color, white)
          }
          last = (foot, crest, tip, white)
        }
      }
    }
    for bead in beads {
      let t = min(1, bead.age / bead.life)
      let p = bead.source + bead.velocity * (bead.life * t)
      guard wet(p) else { continue }
      if t < 1 {
        let y = 4 * t * (1 - t) * bead.height
        let tip = surface(p, y)
        let r = bead.size * (1 - 0.42 * t)
        let tangent = V(bead.velocity.x, (1 - 2 * t) * 4 * bead.height / bead.life, bead.velocity.y)
        let side = simd_cross(tangent, V(0, 0.77, 0.64))
        let span = (length_squared(side) < 0.00001 ? V(1, 0, 0) : normalize(side)) * r
        let tail = tangent * (1.6 * r / max(0.01, length(tangent)))
        ink.quad(tip - span, tip + tail, tip + span, tip - tail,
                 C(0.97, 1, 1, 0.91), C(0.33, 0.82, 1, 0.53))
      } else {
        let q = (bead.age - bead.life) / 7
        let span = V(0.052 + 0.084 * q, 0, 0)
        let depth = V(0, 0, bead.size * (1 - q))
        let hit = surface(p)
        let foam = C(0.7, 0.98, 1, 0.57 * (1 - q))
        ink.quad(hit - span, hit + depth, hit + span, hit - depth, foam, foam)
      }
    }
  }
}
