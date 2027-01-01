import simd

// Both calls are status moves. The jaw, advancing fronts and recoil share
// the announcement clock. A change of HP never cues a second response.
private struct Shriek {
  let screech: Bool
  let clock: MoveTimeline
  let first, spacing, arrival: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "screech": screech = true
    case "roar": screech = false
    default: return nil
    }
    clock = MoveTimeline(age: beat.age * (215 / beat.statusDuration), hit: -1)
    first = screech ? 76 : 78
    spacing = screech ? 13 : 20
    // Let the status camera cross the gap before the far rim opens.
    // The lower, longer muzzle sends the first breath a little earlier.
    arrival = screech ? 106 : (beat.side < 0 ? 111 : 115)
  }

  private func arc(_ t: Float, _ begin: Float, _ span: Float) -> Float {
    let u = min(1, max(0, (t - begin) / span))
    return 4 * u * (1 - u)
  }

  // Author in bind axes (+Z forward). Ink can then resample the actual
  // launch pose even while the second syllable rocks the chest back.
  func cast(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: t, hit: -1)
    let h = t - first
    var p = Pose(position: .zero, yaw: 0)
    if screech {
      let coil = cue.envelope(.announce, 6, 35, 39, 65)
      let cock = cue.envelope(.announce, 36, 62, 64, 77)
      let voice = cue.envelope(.announce, 63, 78, 108, 144)
      let high = cue.envelope(.announce, first - 9, first, first + 1, first + 12)
      let low = cue.envelope(.announce, first + 4, first + spacing, first + 16, first + 35)
      let ring = sin(h * 0.48) * voice * (1 - smooth(t, 94, 128))
      let swallow = cue.envelope(.announce, 121, 144, 146, 177)
      let twist = high - low
      p.position = V2(0.053 * coil - 0.034 * twist, 0.12 * voice - 0.076 * cock)
      p.position.y += 0.054 * (high + low) - 0.031 * swallow
      p.yaw = 0.29 * coil - 0.15 * cock + 0.12 * twist + 0.021 * ring
      p.tilt = 0.16 * coil - 0.16 * cock + 0.073 * high + 0.12 * low
      p.tilt += 0.017 * ring - 0.075 * voice + 0.092 * swallow
      p.action.x = 0.15 * coil + 0.055 * low + 0.085 * swallow
      p.action.y = voice * 0.82 + 0.13 * high + 0.076 * ring
      p.action.z = -0.12 * coil + 0.082 * twist
    } else {
      let dip = cue.envelope(.announce, 6, 31, 34, 52)
      let breathe = cue.envelope(.announce, 29, 62, 66, 80)
      let drive = cue.envelope(.announce, 66, first + 1, 118, 165)
      let plant = cue.envelope(.announce, 72, first + 1, 80, 91)
      let check = cue.envelope(.announce, 79, 89, 90, 99)
      let bark = cue.envelope(.announce, 89, first + spacing, 101, 125)
      let rock = cue.envelope(.announce, 102, 130, 136, 161)
      let land = cue.envelope(.announce, 156, 166, 168, 192)
      let step = arc(t, 64, 14)
      p.position.y = -0.14 * breathe + 0.22 * drive - 0.095 * check + 0.086 * bark
      p.position.x = 0.046 * breathe - 0.055 * step + 0.039 * rock
      p.yaw = -0.17 * dip + 0.24 * breathe - 0.11 * plant + 0.078 * bark
      p.tilt = 0.19 * dip - 0.24 * breathe + 0.20 * plant - 0.135 * check
      p.tilt += 0.14 * bark - 0.17 * rock + 0.084 * land
      p.lift = 0.104 * step + 0.067 * arc(t, 137, 27)
      p.action.x = 0.22 * dip + 0.14 * plant + 0.065 * bark + 0.094 * land
      p.action.y = 0.92 * drive - 0.25 * check + 0.08 * bark
      p.action.z = 0.081 * breathe - 0.089 * step + 0.06 * rock
    }
    // Pivot over the front toes on a dive, the shorter heel on the draw.
    p.lift += max(0.36 * p.tilt, -0.17 * p.tilt) + 0.16 * abs(p.action.z)
    return p
  }

  func recoil() -> Pose {
    let t = clock.age - arrival
    let h = t - spacing
    let cue = MoveTimeline(age: t, hit: -1)
    var p = Pose(position: .zero, yaw: 0)
    if screech {
      // Each ear checks in turn. The vibration dies in the shoulders
      // as the note narrows and the knees give way.
      let near = cue.envelope(.announce, 0, 4, 5, 14)
      let far = cue.envelope(.announce, spacing, spacing + 4, spacing + 6, spacing + 19)
      let wince = cue.envelope(.announce, 0, 9, 35, 62)
      let buzz = sin(0.52 * t) * wince * (1 - smooth(t, 15, 39))
      let sag = cue.envelope(.announce, 29, 47, 53, 74)
      let clear = cue.envelope(.announce, 58, 71, 72, 87)
      let sway = 0.85 * near - far + 0.11 * buzz
      p.position = V2(0.086 * sway, -0.15 * wince - 0.061 * far + 0.042 * clear)
      p.yaw = 0.36 * sway + 0.17 * sag - 0.088 * clear
      p.tilt = -0.18 * near - 0.21 * far + 0.034 * buzz + 0.145 * sag - 0.077 * clear
      p.action.z = -0.16 * sway + 0.093 * sag
      p.action.x = 0.091 * wince + 0.18 * sag
      p.lift = 0.061 * near + 0.081 * far + 0.055 * sag + 0.036 * clear
    } else {
      // Dig in against the first breath. The second breaks traction:
      // a shallow ballistic throw, heel skid, then one hop back to guard.
      let catchAir = cue.envelope(.announce, 0, 5, 7, 17)
      let resist = cue.envelope(.announce, 7, 17, 20, 27)
      let pressure = smooth(t, 0, 13)
      let flight = arc(h, 2, 22)
      let skid = cue.envelope(.announce, spacing + 20, spacing + 25, spacing + 28, spacing + 40)
      let scramble = arc(h, 37, 23)
      let plant = cue.envelope(.announce, spacing + 56, spacing + 61, spacing + 62, spacing + 72)
      let retreat = min(1, max(0, (h - 1) / 30))
      let shove = retreat * (2 - retreat)
      let back = 1 - smooth(h, 36, 62)
      p.position.y = -(0.16 * pressure + 0.66 * shove + 0.048 * skid) * back
      p.position.x = -0.14 * shove * back - 0.056 * flight + 0.066 * scramble
      p.tilt = -0.19 * catchAir + 0.12 * resist - 0.31 * flight
      p.tilt += 0.16 * skid - 0.115 * scramble + 0.083 * plant
      p.yaw = -0.16 * catchAir + 0.44 * flight + 0.21 * shove * back - 0.12 * scramble
      p.action.x = 0.20 * resist + 0.22 * skid + 0.13 * plant
      p.action.z = 0.081 * catchAir - 0.26 * flight + 0.12 * skid + 0.088 * scramble
      p.lift = 0.048 * catchAir + 0.042 * resist + 0.32 * flight
      p.lift += 0.063 * skid + 0.14 * scramble + 0.034 * plant
    }
    return p
  }
}

extension BattleBeat {
  func poseShriek(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cry = Shriek(self) else { return false }
    if missed && !casting { return true }
    let delta = casting ? cry.cast(cry.clock.age) : cry.recoil()
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.lift += delta.lift
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.action += delta.action
    return true
  }
}

extension BattleInk {
  mutating func drawShriek(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cry = Shriek(beat) else { return false }
    let t = cry.clock.age
    guard !beat.missed, t > (cry.screech ? cry.first - 24 : 25), t < 196 else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let actor = cry.cast(t)
    let base = root - axis * actor.position.y - side * actor.position.x - up * actor.lift
    let victim = cry.recoil()
    let face = axis * cos(victim.yaw) + side * sin(victim.yaw)
    // BattleInk passes world(victim, [0, .52, 0]). Remove our translation
    // and the swing of that socket so a retreat can't tow the front along.
    var chest = target + axis * victim.position.y + side * victim.position.x
    chest += face * (0.52 * sin(victim.tilt))
    chest.y += 0.52 * (1 - cos(victim.tilt)) - victim.lift

    func mouth(_ tick: Float) -> V {
      let p = cry.cast(tick)
      let wild = beat.side < 0
      // The low quadruped raises its neck with the vocal envelope.
      // The upright rig levels part of the root pitch through the spine.
      let y: Float = wild ? 0.47 + 0.19 * smooth(tick, 66, 94) : 0.97
      let z: Float = wild ? 0.77 : 0.51
      let pitch = p.tilt * (wild ? 1 : 0.55)
      let aim = axis * cos(p.yaw) + side * sin(p.yaw)
      let foot = base + axis * p.position.y + side * p.position.x
      return foot + aim * (y * sin(pitch) + z * cos(pitch))
        + up * (p.lift + y * cos(pitch) - z * sin(pitch))
    }

    let tint = cry.screech ? C(0.49, 0.095, 0.94, 1) : C(0.98, 0.34, 0.055, 1)
    // The turf fronts also drive reflected light and refraction. Leave
    // the HP flash and radial damage pass dormant for both status moves.
    illuminate(Impact(tint: tint))
    if !cry.screech && t < cry.first {
      drawIntake(cry, mouth(t), axis, side)
      return true
    }
    let age = t - cry.first
    let h = t - cry.arrival
    let from = mouth(min(t, cry.first))
    let u = max(0, min(1, age / (cry.arrival - cry.first)))
    // Aim high on the upright defender. Roar stays down at the chest.
    let ear: Float = beat.side < 0 ? 0.39 : 0.21
    let mark = chest - axis * 0.32 + up * (cry.screech ? ear : 0.025)
    let center = from + (mark - from) * u
    if cry.screech {
      // Let the leading edge cross the face, then comb back over the ears.
      let catchUp = smooth(h, 0, 16)
      let crest = center + axis * (0.48 * catchUp) + (target - chest) * catchUp
      let power = smooth(age, -16, -2) * (1 - smooth(h, 14, 39))
      if power > 0 {
        screechRim(crest, axis, side, age, u, h, power)
      }
      // A short train of compression and release travels through the grass.
      // Let it run on under the wince after the visible note has closed.
      let fall = smooth(h, 8, 37)
      let foot = center + axis * (0.78 * smooth(h, 0, 48)) - up * ((center.y - 0.06) * fall)
      let resonance = 0.5 + 0.5 * cos(0.52 * h)
      let attack = smooth(age, -10, 4) * (1 - smooth(h, 10, 29))
      let force = attack * (0.14 + 0.36 * u + 0.14 * resonance)
      let wake = smooth(age, 3, 17) * (1 - smooth(h, 25, 56))
      let echo = foot - axis * (0.46 - 0.19 * fall) - up * (0.21 * (1 - fall))
      bend(axis, C(foot, force), C(echo, wake * (0.09 + 0.25 * (1 - resonance))))
    } else {
      // The chest drives a single bell. Hold it against the brace until
      // the feet give, then carry its lower lip through the skid.
      let release = h - cry.spacing
      let load = smooth(h, -4, cry.spacing)
      let slide = min(1, max(0, release / 32))
      let travel = 0.43 * load + 1.14 * slide * (2 - slide)
      let front = center + axis * travel
      let power = smooth(age, 0, 5) * (1 - smooth(release, 3, 29))
      if power > 0 {
        roarBell(front, axis, side, view, u, h, release, power)
      }
      let push = power * (0.42 + 0.21 * u + 0.19 * load)
      let wake = smooth(age, 6, 17) * (1 - smooth(release, 0, 21))
      let low = front - axis * (0.55 + 0.19 * u) - up * 0.35
      let skid = smooth(release, 21, 25) * (1 - smooth(release, 26, 39))
      let heels = chest + axis * (0.88 + 0.32 * smooth(release, 21, 39)) - up * 0.46
      bend(axis, C(front, push), C(low, 0.32 * wake), C(heels, 0.48 * skid))
      roarWake(cry, from, chest, axis, side)
    }
    return true
  }

  // One pleated edge, open underneath. Its valleys share a translucent
  // wake. The ends sweep up into a single high point as the pitch rises.
  private mutating func screechRim(
    _ center: V, _ axis: V, _ side: V, _ age: Float, _ u: Float, _ h: Float, _ power: Float
  ) {
    let up = V(0, 1, 0)
    let tune = 1 - smooth(age, -16, 0)
    let flare = smooth(h, -6, 3) * (1 - smooth(h, 3, 17))
    let close = smooth(h, 5, 39)
    let radius = 0.095 + 0.12 * tune + 0.28 * u + 0.10 * flare
    let tilt = 0.24 + 0.62 * smooth(h, -2, 27)
    let high = up * cos(tilt) + axis * sin(tilt)
    let normal = axis * cos(tilt) - up * sin(tilt)
    let span = 2.77 * (1 - 0.95 * close)
    let reach = u * (0.68 + 0.24 * flare) * (1 - close)
    let turn = 0.36 * sin(0.095 * age) * (1 - close)
    let hue = V(0.43 + 0.41 * smooth(h, -6, 21), 0.08, 0.94)
    var last: (tail: V, edge: V, ridge: V, lip: V)?
    for j in 0...64 {
      let q = Float(j - 32) / 32
      let a = q * span + turn
      let radial = side * sin(a) + high * cos(a)
      let taper = 1 - q * q
      let tooth = 0.5 + 0.5 * cos(8 * .pi * q)
      let fold = radius * tooth * (1 - close)
      let ridge = center + radial * (radius + 0.17 * fold) + normal * (0.39 * fold)
      let width = (0.022 + 0.042 * u + 0.017 * flare) * taper * (1 - close)
      let lip = ridge + (radial - normal * 1.4) * width
      let edge = ridge - (radial + normal) * width
      let tail = ridge - (axis + radial * 0.27) * (reach * taper * (0.42 + 0.58 * tooth))
      if let p = last {
        let alpha = power * min(1, 4 * taper)
        let violet = C(hue, 0.84 * alpha)
        let pearl = C(1, 0.74 + 0.21 * tooth, 1, alpha)
        quad(p.tail, tail, edge, p.edge, C(hue, 0), C(hue, 0.28 * alpha))
        quad(p.edge, edge, ridge, p.ridge, C(0.13, 0.018, 0.39, alpha), violet)
        quad(p.lip, lip, ridge, p.ridge, violet, pearl)
      }
      last = (tail, edge, ridge, lip)
    }
  }

  // Pull the grass in first. Blades near the roots bend but stay put;
  // a few clipped tips follow the intake in a narrowing corkscrew.
  private mutating func drawIntake(_ cry: Shriek, _ mouth: V, _ axis: V, _ side: V) {
    let t = cry.clock.age
    let up = V(0, 1, 0)
    let pull = cry.clock.envelope(.announce, 25, 54, 62, cry.first)
    bend(-axis, C(mouth + axis * (1.18 - 0.97 * smooth(t, 29, 74)), 0.44 * pull))
    for i in 0..<7 {
      let seed = Float(i)
      let lane = sin(seed * 2.4)
      let u = cry.clock.phase(.announce, 25 + seed * 3.1, 29 + 3 * lane)
      guard u > 0, u < 1 else { continue }
      let a = seed * 2.4 + 2.71 * u
      let air = 4 * u * (1 - u)
      let reach = 0.49 + 0.62 * abs(cos(seed * 2.17))
      let start = V(mouth.x, 0.057, mouth.z) + side * (0.78 * lane) + axis * reach
      let curl = side * (0.27 * cos(a)) + up * (0.24 + 0.18 * sin(a))
      let p = start + (mouth - start) * (u * u) + curl * air
      let along = up * cos(a) + axis * sin(a)
      let across = side * cos(1.7 * a) + cross(side, along) * sin(1.7 * a)
      roarBlade(p, along, across, 0.064 * air)
    }
  }

  // A broad rolled lip shares one continuous outline across three ribs.
  // The crown vents first, leaving the two low shoulders to sweep the turf.
  private mutating func roarBell(
    _ center: V, _ axis: V, _ side: V, _ view: V, _ u: Float, _ h: Float,
    _ release: Float, _ power: Float
  ) {
    let up = V(0, 1, 0)
    let spread = smooth(h, -6, 21)
    let peel = smooth(release, -6, 25)
    let turn = 0.16 - 0.28 * spread
    let radius = 0.13 + 0.54 * u + 0.24 * spread + 0.21 * peel
    let length = (1.36 * u + 0.32 * spread) * (1 - 0.79 * peel)
    let ember = C(0.39, 0.018, 0.004, 0.83 * power)
    let honey = C(1, 0.26, 0.016, 0.79 * power)
    let sun = C(1, 0.95, 0.59, 0.93 * power)
    let clear = C(1, 0.28, 0.021, 0)
    let gold = C(1, 0.53, 0.06, 0.83 * power)

    func radial(_ a: Float) -> V {
      let y = cos(a)
      // Flatten the underside progressively as it meets the meadow.
      let height = y > 0 ? y : y * min(1, (center.y - 0.054) / (radius * 1.23))
      return side * sin(a) + up * height
    }

    let bridge = 0.42 * (1 - smooth(release, -12, -9))
    for branch in -1...1 {
      let vent = branch == 0 ? smooth(release, -9, 13) : peel
      guard vent < 1 else { continue }
      let a = 2 * Float.pi / 3 * Float(branch) + turn
      let span = Float.pi / 3 * (1 - 0.74 * vent)
      var lip = [V]()
      var light = [V]()
      lip.reserveCapacity(23)
      light.reserveCapacity(23)
      var last: (hem: V, fold: V, rim: V, back: V)?
      for j in 0...22 {
        let f = Float(j) / 22
        let q = 2 * f - 1
        let lobe = 0.5 + 0.5 * cos(.pi * q)
        let d = radial(a + q * span)
        let r = radius * (0.94 + 0.09 * lobe)
        // Match the parabolic retreat of the shader's turf front.
        let lag = 0.32 * r * r + length * (0.13 * (1 - lobe))
        let rim = center + d * r - axis * lag
        let weight = bridge + (1 - bridge) * lobe
        let width = weight * (0.039 + 0.105 * u + 0.045 * spread) * (1 - vent)
        let fold = rim + (d * (0.77 - peel) - axis * (0.45 + peel)) * width
        let hem = rim + (d * (0.36 - 1.4 * peel) - axis * 1.61) * width
        let back = rim - (d * 0.53 + axis) * (length * 0.61 * weight * (1 - vent))
        let gloss = max(0, dot(d, view))
        let shade = C(1, 0.24 + 0.34 * gloss, 0.056, power * 0.38)
        if let p = last {
          quad(p.back, back, rim, p.rim, clear, shade)
          quad(p.hem, hem, fold, p.fold, ember, honey)
          quad(p.fold, fold, rim, p.rim, honey, sun)
        }
        lip.append(rim)
        light.append((axis + d * 0.4) * width * 0.48)
        last = (hem, fold, rim, back)
      }
      strip(lip, light, gold, 1)

      // A swept, pointed ridge runs from each lobe towards the jaw.
      // Leave clear air between them so the subject reads through it.
      var previous: (l: V, peak: V, r: V)?
      for j in 0...16 {
        let v = Float(j) / 16
        let angle = a + 0.24 * (1 - v)
        let ray = radial(angle)
        let tangent = side * cos(angle) - up * sin(angle)
        let r = radius * (0.19 + 0.84 * v * v + 0.36 * peel * (1 - v))
        let point = center + ray * r - axis * (length * (1 - v) + 0.32 * r * r)
        let w = radius * (0.075 + 0.10 * v) * (4 * v * (1 - v)) * (1 - vent)
        let edge = tangent * w
        let peak = point + ray * (0.52 * w)
        if let p = previous {
          quad(p.l, point - edge, peak, p.peak, clear, honey)
          quad(p.r, point + edge, peak, p.peak, ember, sun)
        }
        previous = (point - edge, peak, point + edge)
      }
    }
  }

  // A folded blade turns on its long axis, exposing two different faces
  // to the sun. Neither the spine nor the edges follow the camera.
  private mutating func roarBlade(_ p: V, _ along: V, _ across: V, _ size: Float) {
    let n = cross(along, across)
    let gloss = max(0, dot(n, V(0.39, 0.89, -0.26)))
    let tip = p + along * size
    let base = p - along * (size * 0.86)
    let edge = across * (size * 0.29)
    let vein = p + n * (size * 0.31)
    let sun = C(0.46 + 0.38 * gloss, 0.80 + 0.16 * gloss, 0.089, 1)
    quad(base, p - edge, tip, vein, C(0.034, 0.19, 0.041, 1), sun)
    quad(base, vein, tip, p + edge, sun, C(0.12, 0.38, 0.041, 1))
  }

  private mutating func roarWake(
    _ cry: Shriek, _ mouth: V, _ chest: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let floor = V(chest.x, 0.048, chest.z)
    let run = max(0.1, dot(chest - mouth, axis) - 0.32)
    let span = cry.arrival - cry.first
    let landing = cry.arrival + cry.spacing + 24
    // The center path lifts first. Outer blades follow the curved lip
    // and trail it longer as the pressure fans out.
    for i in 0..<12 {
      let k = Float(i)
      let lane = 0.68 * sin(2.4 * k)
      let x = run * (0.94 - 0.084 * k)
      let at = cry.arrival + (0.32 * lane * lane - x) * span / run + 8 * abs(lane)
      let u = cry.clock.phase(.announce, at, 30 + 12 * abs(lane))
      guard u > 0, u < 1 else { continue }
      let air = 4 * u * (1 - u)
      let sweep = u * (1.71 - 0.71 * u)
      let travel = axis * (sweep * (0.78 + 0.22 * sin(k)) - x - 0.32)
      let rise = air * (0.24 + 0.13 * cos(k * 1.34))
      let p = floor + travel + side * (lane * (1 + 0.42 * sweep)) + up * rise
      let spin = k + u * (8 + 3 * lane)
      let along = axis * sin(spin) + up * cos(spin)
      let across = side * cos(k + 4 * u) + cross(along, side) * sin(k + 4 * u)
      roarBlade(p, along, across, air * (0.076 + 0.026 * cos(k)))
    }

    // Twin heel furrows behind the landing, with clods thrown wide.
    // The pose's lateral slip is positive in the attacker's local frame.
    for sign: Float in [-1, 1] {
      let track = floor + axis * 0.72 + side * (0.14 + sign * 0.15)
      let life = cry.clock.envelope(.announce, landing - 1, landing + 5, landing + 13, landing + 34)
      guard life > 0 else { continue }
      let w = side * (0.043 * life)
      let end = track + axis * (0.31 * smooth(cry.clock.age, landing - 1, landing + 9))
      let soil = C(0.22, 0.076, 0.019, 0.92 * life)
      quad(track, end + w, end + axis * 0.048, end - w, soil, C(0.61, 0.34, 0.061, life))
      for i in 0..<3 {
        let k = Float(i)
        let u = cry.clock.phase(.announce, landing - 1 + 3 * k, 16 + 4 * cos(k))
        guard u > 0, u < 1 else { continue }
        let a = 4 * u * (1 - u)
        let path = axis * (0.26 + 0.10 * sin(k)) + side * (sign * (0.17 + 0.074 * cos(k)))
        let p = track + path * u + up * ((0.19 + 0.12 * sin(k * 4 + sign)) * a)
        let size = 0.039 * a * life
        let edge = axis * size
        let chip = side * (0.82 * size)
        let peak = p + up * (size * (1 + 0.63 * cos(6 * u + k)))
        quad(p - edge, p - chip, p + edge, peak, soil, C(0.71, 0.41, 0.084, life))
        quad(p + edge, p + chip, p - edge, peak, soil, C(0.39, 0.18, 0.036, life))
      }
    }
  }
}
