import simd

extension Encounter {
  // Keep the rain ceiling still as heads turn and wings rise through it.
  var stormLift: Float {
    let a = BattleStage.resting(allySlot, ally.species, duel.costumes[allySlot])
    let b = BattleStage.resting(foeSlot, foe.species, duel.costumes[foeSlot])
    return min(1.85, max(0, max(a.top.y, b.top.y) - 1.23))
  }
}

// Both changes of weather play entirely on the announcement clock. A foot
// touching down or a gust reaching the other mark is never an HP contact.
private func weatherArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseStormfront(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let step: Pose
    switch move.rawValue {
    case "rain dance": step = rainSteps(casting)
    case "sunny day": step = sunSteps(casting)
    default: return false
    }
    if missed && !casting { return true }
    let actor = casting ? side : -side
    let near = V2(-forward.y, forward.x) * actor
    p.position += near * step.position.x + forward * step.position.y
    p.yaw += side * step.yaw
    p.tilt += step.tilt
    p.action += SIMD4(step.action.x, step.action.y, side * step.action.z, 0)
    // Field pitches about the root after skinning. Roll over the long
    // toes of the upright stance or the shorter front pads. On the way
    // back leave room for the low tail and the guard's sinking hips.
    let pitch = sin(step.tilt)
    let toe: Float = actor > 0 ? 0.46 : 0.20
    let tail = actor > 0 ? max(0, -0.49 * pitch - 0.014) : 0
    let brace = timeline.envelope(.announce, 110, 170, 194, 204)
    let guardUp = !casting && !targetsSelf ? brace * (1 - resolve) : 0
    p.lift += step.lift + max(toe * pitch, tail)
    p.lift += (actor > 0 ? 0.009 : 0.035) * guardUp
    return true
  }

  private func rainSteps(_ casting: Bool) -> Pose {
    let cue = timeline
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      // Two alternating pad prints, then a much higher crossing leap.
      // Hold each print through compression before reversing the turn.
      let bow = cue.envelope(.announce, 3, 13, 15, 24)
      let tap = weatherArc(age, 16, 32)
      let cross = weatherArc(age, 40, 62)
      let vault = weatherArc(age, 70, 99)
      let far = cue.envelope(.announce, 16, 32, 40, 62)
      let near = cue.envelope(.announce, 40, 62, 70, 99)
      let open = cue.envelope(.announce, 70, 99, 153, 174)
      let one = cue.envelope(.announce, 30, 34, 35, 43)
      let two = cue.envelope(.announce, 59, 65, 67, 75)
      let stamp = cue.envelope(.announce, 95, 102, 105, 120)
      let call = cue.envelope(.announce, 110, 132, 139, 161)
      let hop = weatherArc(age, 153, 174)
      let settle = cue.envelope(.announce, 171, 176, 178, 193)
      p.position.x = -0.19 * far + 0.215 * near - 0.074 * vault
      p.position.y = -0.064 * bow + 0.073 * far + 0.144 * near + 0.27 * open
      p.yaw = -0.39 * bow + 0.86 * far - 1.13 * near + 0.34 * vault + 0.17 * stamp
      p.yaw += -0.27 * call + 0.12 * hop
      p.tilt = 0.15 * bow + 0.13 * one + 0.185 * two + 0.224 * stamp + 0.083 * settle
      p.tilt -= 0.12 * tap + 0.16 * cross + 0.24 * vault + 0.142 * call + 0.09 * hop
      p.lift = 0.13 * tap + 0.21 * cross + 0.39 * vault + 0.096 * hop
      p.action.x = 0.17 * bow + 0.18 * one + 0.23 * two + 0.29 * stamp + 0.11 * settle
      p.action.y = 0.48 * tap + 0.70 * cross + 0.92 * vault + 0.72 * call
      p.action.z = 0.11 * far - 0.145 * near + 0.14 * vault - 0.075 * call
    } else {
      // Look into the first drops. The second squall takes a foot out
      // from under the guard. Shake the water off before stepping back.
      let look = cue.envelope(.announce, 69, 95, 99, 114)
      let flinch = cue.envelope(.announce, 107, 115, 117, 128)
      let skid = cue.envelope(.announce, 125, 140, 162, 181)
      let duck = cue.envelope(.announce, 126, 133, 142, 159)
      let shake = cue.envelope(.announce, 146, 151, 161, 173) * sin((age - 149) * 0.58)
      let back = weatherArc(age, 162, 181)
      let catchFoot = cue.envelope(.announce, 178, 183, 184, 198)
      p.position = V2(0.115 * skid, -0.078 * flinch - 0.193 * skid)
      p.yaw = -0.16 * look + 0.24 * flinch + 0.31 * duck + 0.19 * shake
      p.tilt = -0.127 * look + 0.14 * flinch + 0.21 * duck - 0.095 * back + 0.08 * catchFoot
      p.lift = 0.064 * weatherArc(age, 125, 137) + 0.085 * back
      p.action.x = 0.14 * flinch + 0.21 * duck + 0.11 * catchFoot
      p.action.z = 0.07 * flinch + 0.11 * duck - 0.075 * shake
    }
    return p
  }

  private func sunSteps(_ casting: Bool) -> Pose {
    let cue = timeline
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      // Scoop close to the grass. Pull the little sun overhead and let
      // its weight go on the ascent. The body falls away underneath it.
      let gather = cue.envelope(.announce, 4, 30, 37, 54)
      let toss = cue.envelope(.announce, 38, 56, 59, 77)
      let rise = weatherArc(age, 43, 77)
      let recoil = cue.envelope(.announce, 55, 73, 79, 103)
      let land = cue.envelope(.announce, 74, 80, 83, 97)
      let face = cue.envelope(.announce, 85, 108, 131, 157)
      let sway = face * sin((age - 96) * 0.117)
      let step = weatherArc(age, 145, 165)
      let dip = cue.envelope(.announce, 162, 168, 171, 189)
      p.position.x = -0.085 * gather + 0.076 * rise - 0.021 * sway
      p.position.y = 0.13 * gather + 0.22 * toss - 0.082 * recoil + 0.086 * face
      p.yaw = 0.44 * gather - 0.29 * toss - 0.22 * recoil + 0.092 * sway
      p.tilt = 0.208 * gather - 0.26 * toss - 0.117 * recoil + 0.26 * land
      p.tilt += -0.138 * face + 0.026 * sway + 0.069 * dip
      p.lift = 0.29 * rise + 0.073 * step
      p.action.x = 0.23 * gather + 0.27 * land + 0.09 * dip
      p.action.y = 0.97 * toss + 0.73 * face - 0.08 * sway
      p.action.z = -0.088 * gather + 0.094 * rise - 0.046 * sway
    } else {
      // Turn the cheek from the light. The hot updraft first rocks the
      // guard onto the heels, then lifts it into a short backward bound.
      let peek = cue.envelope(.announce, 56, 84, 95, 113)
      let shade = cue.envelope(.announce, 97, 119, 146, 177)
      let rock = cue.envelope(.announce, 112, 124, 127, 143)
      let float = weatherArc(age, 119, 140)
      let land = cue.envelope(.announce, 137, 143, 145, 158)
      let returnStep = weatherArc(age, 159, 179)
      let set = cue.envelope(.announce, 176, 181, 182, 196)
      p.position.x = -0.075 * shade
      p.position.y = 0.046 * peek - 0.206 * cue.envelope(.announce, 114, 138, 159, 179)
      p.yaw = 0.102 * peek - 0.47 * shade + 0.16 * land + 0.089 * returnStep
      p.tilt = -0.109 * peek + 0.071 * shade - 0.29 * rock + 0.132 * land + 0.072 * set
      p.lift = 0.145 * float + 0.074 * returnStep
      p.action.x = 0.172 * land + 0.095 * set
      p.action.y = 0.74 * shade
      p.action.z = -0.094 * shade - 0.067 * float
    }
    return p
  }
}

extension BattleInk {
  mutating func drawStormfront(
    _ beat: BattleBeat, root: V, target: V, view: V, axis: V, lift: Float
  ) -> Bool {
    let rain = beat.move.rawValue == "rain dance"
    guard rain || beat.move.rawValue == "sunny day" else { return false }
    guard !beat.missed, beat.age > 10, beat.age < 202 else { return true }

    // Invert BattleInk.update's two different sockets. The root carries
    // translation only. The other point also carries .52 of pitched chest.
    // Recover both prints afresh even when the cartridge skips a frame.
    let forward = V2(axis.x, axis.z)
    var cast = Pose(position: .zero, yaw: 0)
    var guardPose = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
    _ = beat.poseStormfront(&cast, forward: forward, casting: true)
    _ = beat.poseStormfront(&guardPose, forward: -forward, casting: false)
    let start = root - V(cast.position.x, cast.lift, cast.position.y)
    let facing = V(sin(guardPose.yaw), 0, cos(guardPose.yaw))
    let chest = facing * sin(guardPose.tilt) + V(0, cos(guardPose.tilt), 0)
    let offset = V(guardPose.position.x, guardPose.lift, guardPose.position.y)
    let end = target - offset - chest * (0.52 * guardPose.scale)
    let near = cross(axis, V(0, 1, 0)) * beat.side
    if rain {
      rainDance(beat, start, end, axis, near, view, lift)
    } else {
      sunnyDay(beat, start, end, axis, near, view)
    }
    return true
  }
}

extension BattleInk {
  // Ink reads scene depth but doesn't write it. Build a closed surface
  // from the far pole toward the near one. Culling with the view at the
  // defender would cut holes at the limb of a sphere above the caster.
  private mutating func weatherShell(
    _ center: V, _ radii: V, _ near: V, _ slices: Int, shade: (V) -> C
  ) {
    let rows = slices / 2
    let up = V(0, 1, 0)
    let along = cross(up, near)
    var ring = [Vertex]()
    ring.reserveCapacity(slices + 1)
    for j in 0...rows {
      let latitude = .pi * (Float(j) / Float(rows) - 0.5)
      let h = j == 0 || j == rows ? 0 : cos(latitude)
      var last = Vertex(position: .zero, color: .zero)
      for i in 0...slices {
        let a = Float(i % slices) * (2 * .pi / Float(slices))
        let r = V(h * cos(a), h * sin(a), sin(latitude))
        let p = r * radii
        let n = normalize(r / radii)
        let point = center + along * p.x + up * p.y + near * p.z
        let v = Vertex(position: point, color: shade(along * n.x + up * n.y + near * n.z))
        if j == 0 {
          ring.append(v)
        } else {
          let b = ring[i]
          if i > 0 {
            let a = ring[i - 1]
            if j > 1 { vertices.append(contentsOf: [a, b, last]) }
            if j < rows { vertices.append(contentsOf: [b, v, last]) }
            ring[i - 1] = last
          }
          if i == slices { ring[i] = v }
        }
        last = v
      }
    }
  }

  // Light and shade on the soil. Keep the ellipse in the two ground axes
  // even when the camera swings around to the other end of the pitch.
  private mutating func weatherPool(_ p: V, _ long: V, _ short: V, _ color: C) {
    guard color.w > 0.001 else { return }
    let center = Vertex(position: p, color: color)
    let clear = C(color.x, color.y, color.z, 0)
    var prior = Vertex(position: p + long, color: clear)
    for i in 1...20 {
      let a = Float(i % 20) * .pi / 10
      let next = Vertex(position: p + long * cos(a) + short * sin(a), color: clear)
      vertices.append(contentsOf: [center, prior, next])
      prior = next
    }
  }
}

extension BattleInk {
  // Drought enters with the opponent. Set the same light used by Sunny
  // Day high above the stage. A fan of shafts follows the cartridge's
  // scrolling sunlight across the field, without a fabricated attack.
  mutating func openingSun(_ tick: UInt8) {
    guard (1...128).contains(tick) else { return }
    let t = Float(tick - 1)
    let axis = V(0.8, 0, -0.6)
    let near = V(0.6, 0, 0.8)
    let center = V(10, 0.024, 15)
    let source = center + V(2.8, 5.2, -2.1)
    let light = smooth(t, 1, 24) * (1 - smooth(t, 102, 127))
    illuminate(Impact(tint: C(0.84, 0.40, 0.066, 1)))
    weatherPool(center, axis * 3.1, near * 1.75, C(1, 0.56, 0.08, 0.22 * light))
    for i in 0..<5 {
      let k = Float(i)
      let age = t - k * 6
      let power = smooth(age, 0, 15) * (1 - smooth(age, 70, 103))
      guard power > 0 else { continue }
      let sway = 0.13 * sin(age * 0.051 + k)
      let foot = center + axis * (2.1 - 3.8 * smooth(age, 4, 101)) + near * ((k - 2) * 0.81 + sway)
      sunShaft(source, foot, axis, near, age, 0.72 * power)
    }
  }

  // Rain already falling on the route. Keep it across both lanes, with
  // small splashes between the fighters and no caster, hit or camera cue.
  mutating func openingRain(_ tick: UInt8, _ eye: V, fraction: Float = 1) {
    guard (1...59).contains(tick) else { return }
    // A drop can be born on a third of a tick. Keep its path continuous
    // between cartridge frames without starting the next emitter early.
    let time = Float(tick) - (1 - fraction)
    let t = Int(time)
    for i in (max(0, t - 23) * 3)..<(min(Int(tick), 38) * 3) {
      let seed = Float(i)
      let age = (time - Float(i / 3)) - Float(i % 3) / 3
      if age <= 0 { continue }
      let fall = Float(10 + i % 4)
      let at = V(10 + 3.3 * sin(2.38 * seed), 0.034, 15 + 2.55 * sin(5.49 * seed + 1))
      let view = normalize(eye - at)
      if age <= fall {
        let u = age / fall
        let offset = V(-0.47, 2.6 + 0.95 * u, 0.16) * (1 - u)
        let tail = V(-0.036, 0.12 + 0.18 * u, 0.013)
        raindrop(at + offset, tail, 0.01 + 0.003 * cos(seed), view)
      } else if i % 3 == 0 {
        rainCrown(at, V(1, 0, 0), view, (age - fall) / 10, 0.15 + 0.04 * cos(seed), seed)
      }
    }
  }

  // A drop has a fat blue nose, a long glass shoulder and a single
  // silver facet. Its point trails the velocity, including on the rebound.
  private mutating func raindrop(_ nose: V, _ tail: V, _ r: Float, _ view: V) {
    guard r > 0.0008 else { return }
    let along = normalize(tail)
    let x = normalize(cross(along, abs(along.x) < 0.8 ? V(1, 0, 0) : V(0, 0, 1)))
    let y = cross(along, x)
    let waist = nose + along * r
    let tip = Vertex(position: nose + tail, color: C(0.41, 0.86, 1, 0.23))
    let base = Vertex(position: nose, color: C(0.14, 0.44, 0.84, 0.97))
    var prev = x
    for next in [y, -x, -y, x] {
      let n = prev + next
      let shine = smooth(dot(n, V(-0.71, 0.5, 0.49)), -0.64, 0.91)
      let hue = V(0.077, 0.55, 0.94) + V(0.96, 0.46, 0.19) * shine
      let a = Vertex(position: waist + prev * r, color: C(hue, 0.96))
      let b = Vertex(position: waist + next * r, color: C(hue, 0.96))
      if dot(n - along, view) > 0 { vertices.append(contentsOf: [a, base, b]) }
      if dot(n * (length(tail) - r) + along * r, view) > 0 {
        vertices.append(contentsOf: [a, b, tip])
      }
      prev = next
    }
  }

  // A falling drop turns inside out on contact. The moving rim loses
  // height first, then the little pearls overtake it and fall back in.
  private mutating func rainCrown(
    _ p: V, _ axis: V, _ view: V, _ u: Float, _ radius: Float, _ phase: Float
  ) {
    guard u > 0, u < 1 else { return }
    let up = V(0, 1, 0)
    let tangent = cross(up, axis)
    let large = radius > 0.4
    let count = large ? 40 : 12
    let lift = weatherArc(u, 0, 0.56) * radius
    let strength = smooth(u, 0, 0.045) * (1 - smooth(u, 0.42, 1))
    let spread = radius * (0.08 + 0.92 * u * (2 - u))
    let dark = C(0.023, 0.19, 0.49, strength * 0.42)
    let bright = C(0.67, 0.97, 1, strength * 0.92)
    var foot = p
    var lip = p
    var rim = p
    for i in 0...count {
      let a = Float(i % count) * 2 * .pi / Float(count) + phase
      let out = axis * cos(a) + tangent * sin(a)
      let peak = powf(max(0, cos((large ? 7 : 4) * a + phase)), 4)
      let w = out * (radius * (0.048 + 0.034 * sin(3 * a)))
      let at = p + out * spread
      let top = at + (up + out * 0.45) * (lift * (0.15 + 0.29 * peak))
      let edge = top + w + up * (0.017 * radius * strength)
      if i > 0 {
        if lift > 0 {
          quad(foot, at, top, lip, dark, C(0.09, 0.68, 0.97, 0.78 * strength))
        }
        quad(lip, top, edge, rim, bright, C(0.22, 0.78, 1, 0.24 * strength))
      }
      if i < count && i % 4 == 0 {
        let arc = weatherArc(u, 0.13, 0.93)
        let r = radius * 0.053 * arc
        let dir = out * (1.15 + 0.19 * sin(a * 13))
        let pos = p + dir * (radius * u) + up * (radius * arc * (0.37 + 0.19 * cos(3 * a)))
        raindrop(pos, (up * (u * 7 - 3.5) - dir * 2) * r, r, view)
      }
      foot = at
      lip = top
      rim = edge
    }
  }

  // The two steps pull opposing scoops of water out of their own prints.
  // Each cross section curls back on itself, with a narrow, lit outer lip.
  private mutating func rainScoop(
    _ print: V, _ axis: V, _ near: V, _ view: V, _ hand: Float, _ age: Float
  ) {
    guard age > 0, age < 43 else { return }
    let up = V(0, 1, 0)
    var foot = print
    var keel = print
    var lip = print
    var bead = print
    var lastSize: Float = 0
    for j in 0...36 {
      let f = Float(j) / 36
      let u = min(1, max(0, (age - (1 - f) * 17) / 26))
      let swing = 4.1 * u - 0.59
      let out = near * (hand * cos(swing)) + axis * sin(swing)
      let base = print + out * (0.64 * sin(.pi * u)) + axis * (0.43 * u)
      let size = weatherArc(f, 0, 1) * weatherArc(u, 0, 1)
      let center = base + up * (0.013 + u * (2.29 - 0.78 * u))
      let a = center - up * (0.21 * size)
      let b = center + out * (0.095 * size)
      let c = center + (up * 0.137 - out * 0.021) * size
      let d = c + (out * 0.052 - up * 0.026) * size
      let power = (size + lastSize) * 0.5
      if power > 0 {
        let ink = C(0.032, 0.24, 0.59, 0.41 * power)
        let blue = C(0.04, 0.64, 0.89, 0.86 * power)
        let ice = C(0.76, 1, 1, power)
        quad(foot, a, b, keel, ink, blue)
        quad(keel, b, c, lip, blue, ice)
        quad(lip, c, d, bead, ice, C(0.14, 0.8, 1, 0.78 * power))
      }
      if j % 3 == 1 {
        let pos = d + (out + up) * (0.18 * size * (1 + cos(f * 37)))
        raindrop(pos, (out - up) * (0.072 * size), 0.031 * size, view)
      }
      foot = a
      keel = b
      lip = c
      bead = d
      lastSize = size
    }
  }
}

extension BattleInk {
  // Rising towers, a dark rain shelf and drifting wisps occupy separate
  // depths. The bank is carried along the lane, with the nearer lip
  // overtaking the higher, sunlit pockets as the shower opens up.
  private mutating func rainBank(
    _ hub: V, _ axis: V, _ near: V, _ view: V, _ cue: MoveTimeline, _ span: Float, _ flash: Float
  ) {
    let t = cue.age
    let up = V(0, 1, 0)
    let right = normalize(cross(up, view))
    let vertical = cross(view, right)
    let storm = V(0.026, 0.061, 0.154)
    let steel = V(0.13, 0.24, 0.39)
    let sun = V(0.75, 0.92, 1)
    // Diffuse density uses the same rolling noise as ash and dust. Sample
    // multiple layers of one cell so light bleeds through its thinner rim.
    func puff(_ p: V, _ width: Float, _ height: Float, _ tint: V, _ weight: Float, _ phase: Float) {
      let color = C(tint, weight)
      func edge(_ x: Float, _ y: Float) -> Vertex {
        let q = p + right * (x * width) + vertical * (y * height)
        return Vertex(position: q, color: color, brush: C(x, y, 11, phase))
      }
      let a = edge(-1, -1)
      let b = edge(1, -1)
      let c = edge(1, 1)
      let d = edge(-1, 1)
      vertices.append(contentsOf: [a, b, c, c, d, a])
    }
    for layer in 0..<3 {
      let depth = Float(layer)
      for i in 0..<13 {
        let k = Float(i) + 2.39 * depth
        let x = Float(i - 6) / 6
        let delay = abs(x) * 19 + 3 * depth
        let growth = cue.envelope(.announce, 36 + delay, 59 + delay, 140 + delay, 176 + delay)
        if growth < 0.005 { continue }
        let boil = sin(4.72 * k + t * 0.071)
        let top = max(0, 1 - x * x)
        let drift = 0.078 * sin(0.051 * t + 2.76 * k) + 0.083 * depth * span
        let offset = axis * (x * (0.79 + 0.82 * span) + drift)
        let at = hub + offset + near * (0.32 * depth - 0.34 + 0.12 * boil)
        let lift = 0.086 * boil + (0.31 - 0.17 * depth) * top
        let radius = (0.45 + 0.14 * top + 0.069 * cos(k * 4.17)) * growth
        let p = at + up * lift
        let phase = 1.8 * k + 0.016 * t
        let gleam = flash * top * smooth(boil, -0.91, 0.72)
        if layer == 0 {
          let crown = p + up * (0.19 * top * (1 + 0.62 * boil))
          let lining = steel + (sun - steel) * (0.64 + 0.23 * boil)
          puff(crown, radius, radius * 1.09, lining, 0.87 * growth, phase)
        }
        let shadow = p - up * (0.055 + 0.09 * depth)
        let glow = storm + V(0.19, 0.48, 0.92) * gleam
        puff(shadow, radius * 1.24, radius * 0.65, glow, growth * 0.88, phase + 0.08)
        let flank = steel + (sun - steel) * (0.12 + 0.16 * boil - 0.048 * depth)
        let ridge = p + up * (radius * (0.22 + 0.19 * boil))
        puff(ridge, radius * 0.94, radius * 0.72, flank, growth * 0.87, phase + 0.43)
        if layer == 2 {
          let curl = shadow + axis * (0.18 + 0.16 * boil)
          puff(curl, 0.61 * radius, radius * 0.39, glow, 0.72 * growth, phase + 0.21)
        }
      }
    }
  }

  private mutating func rainDance(
    _ beat: BattleBeat, _ start: V, _ end: V, _ axis: V, _ near: V, _ view: V, _ lift: Float
  ) {
    let t = beat.age
    guard t > 16 else { return }
    let up = V(0, 1, 0)
    let lane = end - start
    let cue = beat.timeline
    let wet = cue.envelope(.announce, 16, 44, 159, 201)
    let blue = C(0.066, 0.39, 0.73, 1)
    illuminate(Impact(tint: blue))

    // The cloud spreads from the first scoop, then rolls over both
    // marks. Sample it at emission time so falling rain is left behind.
    func shelf(_ tick: Float) -> V {
      let drift = smooth(tick, 61, 155)
      let loft = weatherArc(tick, 61, 106)
      // The reverse insert starts at the lower shoulder. Keep the bank
      // close to that stance until the camera crosses to the guard.
      let reverse = beat.side < 0 ? 1 - smooth(tick, 94, 136) : 0
      let height = 1.83 + lift + 0.12 * drift + 0.19 * loft + 0.031 * sin(tick * 0.091)
      let center = start + lane * (0.265 + 0.32 * drift)
      let lower = reverse * (0.16 + 0.105 * loft)
      return center + up * (height - lower) - near * (0.37 + 0.22 * loft - lower)
    }
    let cloud = shelf(t)
    let wide = smooth(t, 46, 116)
    let shade = V(cloud.x, start.y + 0.008, cloud.z)
    weatherPool(
      shade, axis * (1.03 + 1.61 * wide), near * (0.94 + 0.62 * wide),
      C(0.022, 0.042, 0.126, 0.54 * wet))
    let glimmer =
      cue.envelope(.announce, 81, 88, 89, 98)
      + cue.envelope(.announce, 101, 105, 107, 119)
    rainBank(cloud, axis, near, view, cue, wide, glimmer)

    // Read the yaw at each landing rather than carrying an old root from
    // a previous render. Plant on alternate sides of the local +Z axis.
    let toes: Float = beat.side > 0 ? 0.32 : 0.19
    for (i, tick) in [Float(32), 62, 99].enumerated() {
      let age = t - tick
      guard age > 0, age < 43 else { continue }
      let hand: Float = i == 0 ? -1 : 1
      var sample = beat
      sample.age = tick
      var pose = Pose(position: .zero, yaw: 0)
      _ = sample.poseStormfront(&pose, forward: V2(axis.x, axis.z), casting: true)
      let angle = pose.yaw * beat.side
      let facing = axis * cos(angle) - near * sin(angle)
      let heel = start + V(pose.position.x, 0.019, pose.position.y)
      let across = near * cos(angle) + axis * sin(angle)
      let print = heel + facing * toes + across * (i == 2 ? 0 : hand * 0.109)
      rainCrown(print, axis, view, age / 32, 0.55 + 0.17 * Float(i), tick)
      if i < 2 { rainScoop(print, axis, near, view, hand, age) }
    }

    // Three 120-tick streams. Thick drops lead the fall. Two smaller
    // satellites shear off in the crosswind and land a few ticks later.
    for i in 0..<120 {
      let k = Float(i)
      let born = 44 + k
      let age = t - born
      guard age > 0, age < 39 else { continue }
      let span = 0.27 + 1.25 * smooth(born, 46, 115)
      let lateral: Float = i % 2 == 0 ? -1 : 1
      let source = shelf(born) + axis * (span * sin(k * 2.4)) + near * (0.26 + lateral * 0.24)
      for j in 0..<3 {
        let seed = k * 7.13 + Float(j) * 2.11
        let fall = 14 + 1.8 * Float(j) + 1.8 * cos(seed) + lift * 2.2
        let u = age / fall
        let wind = axis * (0.37 + 0.12 * cos(seed)) + near * (0.31 * sin(seed))
        let foot = V(source.x, start.y + 0.015, source.z) + wind
        if u < 1 {
          let r: Float = j == 0 ? 0.023 : 0.012
          let drop = (source.y - foot.y) * (0.32 * u + 0.68 * u * u)
          let at = source + wind * u - up * drop
          let tail = (up * (0.08 + (0.34 + 0.10 * lift) * u) - wind * 0.115) * (j == 0 ? 1 : 0.76)
          raindrop(at, tail, r * smooth(u, 0, 0.15), view)
        } else if j == 0 {
          rainCrown(foot, axis, view, (age - fall) / 19, 0.175 + 0.044 * sin(seed), seed)
        }
      }
    }

    // The bowed fronts use the same x + .32*z² phase as the meadow.
    // Raindrops kick up progressively farther behind the leading edge.
    func squall(_ arrival: Float, _ power: Float) -> C {
      let u = (t - arrival + 28) / 40
      guard u > 0, u < 1 else { return .zero }
      let edge = start + lane * (u / 0.7)
      let weight = power * weatherArc(u, 0, 1)
      for j in -6...6 {
        let z = Float(j) * 0.18
        let foot = edge + near * z - axis * (0.32 * z * z)
        let spray = weight * (0.5 + 0.48 * sin(t * 0.58 + z * 12))
        let rise = up * (0.07 + 0.32 * spray)
        let trail = -axis * (0.12 + 0.24 * spray) + rise
        raindrop(foot + up * 0.025, trail, 0.039 * spray, view)
      }
      return C(edge + up * 0.27, weight)
    }
    let first = squall(114, 0.57)
    let second = squall(133, 0.78)
    let pulse = weatherArc(t, 30, 48) + weatherArc(t, 60, 79) + weatherArc(t, 97, 115)
    bend(axis, first, second, C(start + axis * 0.32 + up * 0.18, 0.42 * pulse))

    // The drops part company with the shaking guard at each reversal.
    // Sample the shoulder once per release, so they keep their momentum
    // while the head turns back and the guard steps out of the puddle.
    for i in 0..<3 {
      let tick = 151.7 + Float(i) * (.pi / 0.58)
      let age = t - tick
      guard age > 0, age < 22 else { continue }
      var sample = beat
      sample.age = tick
      var pose = Pose(position: .zero, yaw: 0)
      _ = sample.poseStormfront(&pose, forward: -V2(axis.x, axis.z), casting: false)
      let origin = end + V(pose.position.x, pose.lift, pose.position.y)
      let facing = -axis * cos(pose.yaw) + near * (beat.side * sin(pose.yaw))
      let shoulder = origin + facing * (beat.side > 0 ? 0.38 : 0.25)
      let height: Float = beat.side > 0 ? 0.66 : 0.98
      for j in 0..<5 {
        let k = Float(j - 2)
        let u = age / (18 + 1.6 * k)
        guard u < 1 else { continue }
        let fan = near * (i == 1 ? -1 : 1) + axis * (0.34 * k)
        let arc = 0.17 + 0.075 * cos(k * 4)
        let travel = fan * (0.73 + 0.16 * sin(k * 2))
        let y = height * (1 - u * u) + 4 * arc * u * (1 - u)
        let at = shoulder + travel * u + up * (y + 0.028)
        let velocity = travel + up * (4 * arc * (1 - 2 * u) - 2 * height * u)
        raindrop(at, -velocity * 0.084, 0.029 * weatherArc(u, 0, 1), view)
      }
    }
    let pad: Float = beat.side > 0 ? 0.19 : 0.32
    rainCrown(start + axis * toes + up * 0.017, axis, view, (t - 174) / 21, 0.31, 1)
    rainCrown(end - axis * pad + up * 0.017, axis, view, (t - 181) / 19, 0.26, 2)
  }
}

extension BattleInk {
  // A rotating coronal loop is rooted at both ends on the photosphere.
  // The waist rolls away in depth as the outer, hotter strand overtakes it.
  private mutating func prominence(
    _ center: V, _ out: V, _ across: V, _ radius: Float, _ u: Float, _ seed: Float
  ) {
    let lift = weatherArc(u, 0, 1)
    let normal = cross(out, across)
    var root = center
    var prior = center
    var crest = center
    for i in 0...20 {
      let f = Float(i) / 20
      let arch = sin(.pi * f)
      let reach = 0.79 + (0.22 + 0.94 * lift) * arch
      let turn = 4 * f + seed + 3 * u
      let sweep = across * (0.57 * cos(.pi * f) + 0.19 * arch * sin(turn))
      let curl = normal * (0.41 * arch * cos(turn))
      let p = center + (out * reach + sweep + curl) * radius
      let width = (out * arch + across * cos(.pi * f)) * (radius * 0.11 * lift)
      let ridge = p + normal * (radius * 0.078 * lift)
      if i > 0 {
        let copper = C(1, 0.24, 0.023, 0.68 * lift)
        let gold = C(1.12, 0.69, 0.11, lift)
        let hot = C(1.26, 1.03, 0.65, lift)
        quad(root, p - width, ridge, prior, copper, gold)
        quad(prior, ridge, p + width, crest, hot, copper)
      }
      root = p - width
      prior = ridge
      crest = p + width
    }
  }

  private mutating func daystar(
    _ center: V, _ axis: V, _ near: V, _ view: V, _ radius: Float, _ t: Float
  ) {
    guard radius > 0.002 else { return }
    let up = V(0, 1, 0)
    // Open the staggered rows of rays in sequence as the sun rises.
    if t > 44 {
      solarRays(center, axis, near, radius, t)
    }
    for i in 0..<7 {
      let k = Float(i)
      let u = (t - 53 - 14 * k) / 39
      guard u > 0, u < 1 else { continue }
      let a = k * 2.4 + 0.74 * u
      prominence(center, up * sin(a) + axis * cos(a), near, radius, u, k)
    }
    weatherShell(center, V(repeating: radius), near, 24) { n in
      let latitude = dot(n, V(0.28, 0.87, 0.41))
      let eddy = sin(12 * n.x - t * 0.086) + cos(7 * n.z + t * 0.144)
      let band = 0.5 + 0.5 * sin(latitude * 15 - 0.061 * t + eddy)
      let hot = smooth(dot(n, view) + 0.065 * eddy, 0.12, 0.96)
      let gold = V(1.12, 0.24, 0.018) + V(0.08, 0.23, 0.029) * band
      return C(gold + V(0.12, 0.73, 0.68) * hot, 1)
    }
  }

  private mutating func solarRays(_ center: V, _ axis: V, _ near: V, _ radius: Float, _ t: Float) {
    let up = V(0, 1, 0)
    for i in 0..<18 {
      let k = Float(i)
      let phi = (k * 2 * .pi / 18) + t * 0.016
      let radial = axis * cos(phi) + up * sin(phi)
      let tangent = up * cos(phi) - axis * sin(phi)
      let depth = (i % 2 == 0 ? 0.41 : -0.48) + 0.21 * sin(t * 0.064 + 3 * k)
      let dir = normalize(radial + near * depth)
      let open = smooth(t, 44 + k, 72 + k)
      guard open > 0.001 else { continue }
      let length = open * (0.89 + 0.28 * cos(4.3 * k + t * 0.154))
      let rim = center + dir * (radius * 0.86)
      let joint = rim + dir * (radius * 0.43 * length)
      let tip = rim + (dir * length + tangent * (0.24 * open)) * radius
      let wide = tangent * (radius * 0.155 * open)
      let ridge = joint + cross(tangent, dir) * (radius * 0.087 * open)
      let shade = C(1, 0.29, 0.014, open)
      let shine = C(1.18, 0.94, 0.38, open)
      let tail = Vertex(position: tip, color: C(1, 0.53, 0.048, 0.34 * open))
      let edge = Vertex(position: ridge, color: shine)
      let a = Vertex(position: joint - wide, color: shade)
      let b = Vertex(position: joint + wide, color: C(1, 0.74, 0.14, open))
      quad(rim - wide, rim + wide, b.position, a.position, shine, shade)
      vertices.append(contentsOf: [a, b, edge, a, edge, tail, tail, edge, b])
    }
  }

  // Each shaft is a cut through a flared cone. The sections are parallel
  // to the ground, so the beam can rake across the grass at a shallow
  // angle without penetrating the floor or turning edge-on to the lens.
  private mutating func sunShaft(
    _ sun: V, _ foot: V, _ axis: V, _ near: V, _ age: Float, _ power: Float
  ) {
    let reach = smooth(age, 0, 13)
    let travel = foot - sun
    let head = sun + travel * reach
    let width = 0.085 + 0.18 * reach
    let core = C(1.17, 1.04, 0.58, 0.29 * power)
    let gold = C(1.15, 0.64, 0.092, 0.12 * power)
    let outer = C(1, 0.42, 0.028, 0.038 * power)
    var previous = axis
    for j in 1...12 {
      let a = Float(j % 12) * .pi / 6
      let dir = axis * cos(a) + near * sin(a)
      let x = sun + previous * 0.042
      let y = sun + dir * 0.042
      let l = head + previous * width
      let r = head + dir * width
      quad(x, y, r, l, gold, outer)
      if j % 4 == 1 {
        let edge = head + (previous + dir) * (width * 0.19)
        quad(x, y, edge, head + previous * (width * 0.34), core, gold)
      }
      previous = dir
    }
    // A bright column runs down inside the shell. A little wedge of
    // honey travels along one edge and fans out into the sun patch.
    let line = near * 0.028
    quad(sun - line, sun + line, head + line * 2, head - line * 2, core, gold)
    let pulse = (age * 0.07).truncatingRemainder(dividingBy: 1)
    let center = sun + (travel + axis * width) * (pulse * reach)
    let w = near * (0.036 * weatherArc(pulse, 0, 1))
    let d = travel * (0.12 * reach * weatherArc(pulse, 0, 1))
    quad(center - d, center + w, center + d, center - w, gold, core)
    let focus = power * smooth(age, 10, 14)
    weatherPool(foot, axis * 0.32, near * 0.53, C(1.17, 0.78, 0.18, 0.86 * focus))
    weatherPool(foot, axis * 0.076, near * 0.29, C(1.2, 1.07, 0.68, 0.85 * focus))
  }

  // Warm air pries up individual awns. Split an amber hull along its
  // keel, then let the seed screw upward through the shaft of light.
  private mutating func sunAwn(
    _ p: V, _ dir: V, _ angle: Float, _ size: Float, _ power: Float
  ) {
    guard power > 0.002 else { return }
    let up = V(0, 1, 0)
    let right = cross(up, dir)
    let span = (dir * cos(angle) + up * sin(angle)) * size
    let keel = (up * cos(angle) - dir * sin(angle)) * (0.21 * size)
    let edge = right * (0.38 * size)
    let a = p - span
    let b = p + span * 1.28
    let shadow = C(0.86, 0.27, 0.022, power)
    let gold = C(1, 0.71, 0.083, power)
    let pearl = C(1.16, 1.03, 0.69, power)
    quad(p - edge, a, p + keel, b, shadow, pearl)
    quad(p + keel, a, p + edge, b, pearl, gold)
    quad(p + edge, a, p - keel, b, gold, shadow)
    quad(p - keel, a, p - edge, b, shadow, gold)
  }

  private mutating func sunnyDay(
    _ beat: BattleBeat, _ start: V, _ end: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = beat.age
    let up = V(0, 1, 0)
    let lane = end - start
    let gather = smooth(t, 10, 39)
    let rise = smooth(t, 36, 76)
    let drift = smooth(t, 66, 159)
    let set = smooth(t, 150, 186)
    let toss = beat.timeline.envelope(.announce, 48, 73, 96, 132)
    let reverse = beat.side < 0 ? toss : 0
    let reach = 0.59 + 0.23 * rise + 0.15 * reverse + 0.08 * toss
    let center = start + axis * reach + lane * (0.18 * drift)
    let floor = center + near * (0.23 + 0.15 * sin(t * 0.053)) + up * 0.014
    let h = 0.13 + 1.21 * rise + 0.16 * drift + 0.54 * set - 0.11 * toss - 0.1 * reverse
    let sun = floor + up * (h + 0.078 * sin(t * 0.104) * rise)
    let pop = weatherArc(t, 56, 84)
    let radius = (0.101 * gather + 0.163 * rise + 0.049 * pop) * (1 - set)
    let warm = gather * (1 - set)
    illuminate(Impact(tint: C(0.84, 0.40, 0.066, 1)))
    weatherPool(
      floor, axis * (0.49 + 1.25 * rise), near * (0.39 + 0.77 * rise),
      C(1, 0.53, 0.036, 0.45 * warm))

    // Four six-tick calls. The middle pair share a turf front as their
    // light pools overlap. The last ray catches the guard on the hop.
    var fronts = [C.zero, C.zero, C.zero]
    for i in 0..<4 {
      let k = Float(i)
      let age = t - 72 - 6 * k
      let u = min(1, max(0, (age - 12) / 45))
      let z = (k - 1.5) * 0.34 + 0.13 * sin(5 * u + k)
      let foot = start + lane * (1.41 * u - 0.04) + near * z + up * 0.016
      let power = smooth(age, 0, 9) * (1 - smooth(age, 42, 60))
      if power > 0 { sunShaft(sun, foot, axis, near, age, power) }
      let contact = smooth(age, 10, 14) * power
      let point = foot + up * (0.17 + 0.24 * weatherArc(u, 0, 1))
      if i == 1 || i == 2 {
        fronts[1] += C(point, 0.55 * contact) * 0.5
      } else {
        fronts[i == 0 ? 0 : 2] = C(point, 0.39 * contact)
      }
    }
    if t <= 90 {
      let lift = gather * (1 - smooth(t, 72, 90))
      fronts[2] = C(start + axis * 0.25 + up * (0.13 + 0.56 * rise), 0.39 * lift)
    }
    bend(axis, fronts[0], fronts[1], fronts[2])

    for i in 0..<78 {
      let k = Float(i)
      let a = k * 2.4
      let out = axis * cos(a) + near * sin(a)
      if i < 22 {
        let u = (t - 10 - k * 1.36) / 29
        guard u > 0, u < 1 else { continue }
        let arc = weatherArc(u, 0, 1)
        let origin = start + out * (0.84 + 0.18 * sin(k))
        let at = origin + (sun - origin) * u + up * (0.33 * arc)
        sunAwn(at, out, a + u * 7, 0.053 * arc, arc)
      } else {
        let x = Float((i * 37) % 56) / 55
        let u = (t - 84 - 42 * x - Float(i % 4) * 6) / (47 + 8 * sin(k))
        guard u > 0, u < 1 else { continue }
        let arc = weatherArc(u, 0, 1)
        let origin = start + lane * (1.28 * x - 0.037) + near * (0.73 * sin(k))
        let curl = out * sin(7 * u) + cross(out, up) * (1 - cos(7 * u))
        let wind = (axis * 0.33 + curl * 0.21) * u
        let at = origin + wind + up * (u * (0.65 + 0.65 * abs(cos(k))) + 0.19 * arc)
        sunAwn(at, out, a + u * 10, (0.043 + 0.023 * sin(k)) * arc, arc)
      }
    }
    daystar(sun, axis, near, view, radius, t)
  }
}
