import simd

extension BattleBeat {
  func poseRefraction(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let a = performanceAge
    let h = impact
    let across = V2(0.6, 0.8) * side
    func hold(_ start: Float, _ peak: Float, _ release: Float, _ end: Float) -> Float {
      smooth(a, start, peak) * (1 - smooth(a, 217, 260)) * (1 - smooth(h, release, end))
    }
    func hit(_ peak: Float, _ release: Float, _ end: Float) -> Float {
      timeline.envelope(.hit, 0, peak, release, end)
    }

    switch move {
    case .auroraBeam:
      if casting {
        // Scoop low, then draw the chin up with the leading fold of light.
        let scoop = hold(8, 60, 0, 6) * (1 - smooth(a, 62, 110))
        let rise = hold(58, 123, 2, 21)
        let send = hold(139, 198, 4, 16)
        let exhale = timeline.envelope(.hit, 6, 15, 18, 35)
        p.position += forward * (-0.13 * scoop + 0.14 * send - 0.06 * exhale)
        p.tilt += 0.26 * scoop - 0.25 * rise + 0.32 * send + 0.12 * exhale
        p.yaw += side * (0.24 * scoop - 0.11 * rise + 0.11 * send)
        p.action.x += 0.21 * scoop + 0.12 * exhale
        p.action.y += 0.56 * rise + 0.23 * send
      } else {
        // Feet skid under a stiff torso. Knees give only after the slide.
        let skid = hit(10, 14, 36)
        let catchFoot = timeline.envelope(.hit, 9, 17, 19, 33)
        p.position -= forward * (0.34 * skid)
        p.tilt += -0.23 * hit(4, 8, 19) + 0.18 * catchFoot
        p.action.x += 0.24 * catchFoot
        p.flash += 0.28 * hit(2, 4, 13)
      }
    case .triAttack:
      if casting {
        // Shift weight after each corner lights, wind against the turn,
        // then plant both feet to squeeze the triangle shut.
        let left = hold(6, 42, 0, 7) * (1 - smooth(a, 43, 81))
        let right = hold(42, 83, 0, 7) * (1 - smooth(a, 88, 126))
        let wind = hold(83, 139, 0, 9) * (1 - smooth(a, 149, 193))
        let plant = hold(149, 191, 5, 28)
        p.position += across * (0.14 * (right - left))
        p.position += forward * (0.22 * plant - 0.15 * wind)
        p.yaw += side * (0.35 * left - 0.39 * right + 0.56 * wind - 0.18 * plant)
        p.tilt += 0.19 * plant - 0.18 * wind
        p.action.z += side * 0.16 * (right - left)
        p.action.x += 0.17 * wind + 0.21 * hit(4, 7, 18)
        p.action.y += 0.72 * plant
      } else {
        let pinch = hit(4, 5, 12)
        let leap = timeline.envelope(.hit, 4, 12, 12, 21)
        let land = timeline.envelope(.hit, 17, 22, 23, 36)
        p.position -= forward * (0.41 * timeline.envelope(.hit, 3, 15, 21, 37))
        p.lift += 0.29 * leap
        p.action.x += 0.32 * pinch + 0.21 * land
        p.tilt += 0.17 * pinch - 0.34 * leap + 0.16 * land
        p.yaw += side * 0.31 * hit(12, 16, 34)
        p.flash += 0.36 * pinch
      }
    case .signalBeam:
      if casting {
        let tune = hold(9, 54, 0, 8) * (1 - smooth(a, 115, 165))
        let scan = sin((a - 9) * 0.084) * tune
        let lock = hold(111, 155, 2, 14)
        let snap = hold(163, 195, 1, 11)
        let recoil = hit(7, 10, 30)
        p.yaw += side * (0.33 * scan - 0.15 * recoil)
        p.action.z += side * (0.14 * scan + 0.10 * recoil)
        p.action.x += 0.18 * lock
        p.action.y += 0.61 * snap
        p.tilt += 0.13 * tune - 0.18 * lock + 0.36 * snap - 0.14 * recoil
        p.position += forward * (0.16 * snap - 0.10 * lock - 0.13 * recoil)
      } else {
        let twist = hit(4, 6, 15) - 0.47 * timeline.envelope(.hit, 9, 16, 17, 31)
        p.position += across * (0.21 * twist)
        p.position -= forward * (0.16 * hit(8, 10, 30))
        p.yaw -= side * 0.46 * twist
        p.action.z += side * 0.23 * twist
        p.action.x += 0.17 * hit(7, 11, 26)
        p.flash += 0.24 * hit(2, 3, 9)
      }
    default: return false
    }
    if knockout && !casting {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }
}

// End the approach short of the body until the cartridge confirms contact.
// A shortened swing can still finish the flight on the first few hit frames.
private struct Refraction {
  let age, h, time, side: Float
  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    h = beat.impact
    time = beat.running
    side = beat.side
  }

  func cue(_ start: Float, _ peak: Float, _ by: Float) -> Float {
    let loaded = smooth(age, start, peak) * (1 - smooth(age, 217, 260))
    return loaded + (1 - loaded) * smooth(h, 0, by)
  }
}

extension BattleInk {
  // A fine green hem carries a much softer, pleated veil. Pull the hem
  // through first, leaving only its trailing folds to fall to the floor.
  mutating func auroraBeam(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let f = Refraction(beat)
    let h = f.h
    let up = V(0, 1, 0)
    let power = f.cue(26, 92, 2) * (1 - smooth(h, 7, 20))
    let start = root + axis * 0.39 + up * (0.45 + 0.32 * f.cue(57, 116, 2))
    let end = target + view * 0.24
    let head = 0.13 + 0.69 * f.cue(84, 199, 3) + 0.18 * smooth(h, 0, 3)
    let tail = smooth(h, 2, 16)
    if power > 0 && tail < head {
      var foot = start
      var crest = start
      var rim = start
      for i in 0...24 {
        let u = Float(i) / 24
        let x = tail + (head - tail) * u
        let fold = sin(13 * x - f.time * 0.083)
        let arch = sin(.pi * x)
        let base = start + (end - start) * x + up * (arch * (0.19 + 0.10 * fold))
        let taper = sin(.pi * u) * power
        let top = base + up * (taper * (0.36 + 0.14 * fold))
        let lip = base - up * (0.046 * taper)
        if i > 0 {
          quad(
            foot, base, top, crest, C(0.14, 1, 0.83, 0.76 * power), C(0.71, 0.29, 1, 0.11 * power))
          quad(rim, lip, base, foot, C(0.12, 0.64, 1, power), C(0.92, 1, 0.8, power))
        }
        foot = base
        crest = top
        rim = lip
      }
      bend(axis, C(foot - up * 0.41, 0.29 * power))
    }
    guard h >= 0, h < 32 else { return }
    illuminate(Impact(source: C(end, h + 1), impulse: C(axis, 0.58), tint: C(0.27, 1, 0.88, 1)))
    let crossLane = V(0.6, 0, 0.8) * f.side
    for i in -2...2 {
      let k = Float(i)
      let t = h - abs(k) * 2
      let ice = smooth(t, 0, 6) * (1 - smooth(t, 11, 27))
      if ice <= 0 { continue }
      let toe = V(target.x, 0.03, target.z) + crossLane * (0.22 * k) - axis * 0.15
      let tip = toe + (up * (0.74 - 0.12 * abs(k)) + axis * 0.26 + crossLane * (0.12 * k)) * ice
      let w = crossLane * (0.063 * ice)
      quad(
        toe - w, toe + w, tip + w * 0.06, tip - w * 0.06, C(0.24, 0.54, 1, 0.52 * ice),
        C(0.81, 1, 1, ice))
    }
  }

  // Assemble the three corners in the caster's stance, turn the whole
  // figure downrange, then close all three jaws on a single HP edge.
  mutating func triAttack(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ view: V, _ right: V, _ vertical: V
  ) {
    let f = Refraction(beat)
    let h = f.h
    guard h < 19 else { return }
    let start = root + axis * 0.43 + V(0, 0.78, 0)
    let end = target + view * 0.42
    let send = f.cue(146, 202, 4)
    let travel = 0.81 * send + 0.19 * smooth(h, 0, 4)
    let center = start + (end - start) * travel
    let turn = 0.17 * sin(f.time * 0.045) + 2.094 * f.cue(101, 198, 4)
    let radius = (0.38 + 0.19 * send) * (1 - smooth(h, 0, 5))
    let fade = 1 - smooth(h, 5, 18)
    let colors = [C(1, 0.19, 0.04, 1), C(0.10, 0.68, 1, 1), C(1, 0.85, 0.06, 1)]
    func spoke(_ index: Int) -> V {
      let angle = turn + Float(2 - index) * 2.094395
      return right * (sin(angle) * f.side) + vertical * cos(angle)
    }
    for i in 0..<3 {
      let delay = Float(i) * 41
      let lit = f.cue(11 + delay, 43 + delay, 3) * fade
      guard lit > 0 else { continue }
      let ray = spoke(i)
      let tangent = cross(view, ray)
      let point = center + ray * (radius + 0.19 * (1 - lit))
      var color = colors[i]
      color.w = lit
      let join = f.cue(117, 148, 3) * (1 - smooth(h, 1, 5))
      if join > 0 {
        let next = center + spoke((i + 1) % 3) * radius
        let w = cross(view, next - point) * (0.035 * join)
        quad(point - w, point + w, next + w, next - w, color, C(1, 0.96, 0.78, 0.82 * join))
      }
      // A coal, a long ice point and a bolt of gold. Their afterimages
      // peel off in the direction of rotation as the victim leaves the ground.
      let drift = smooth(h, 4, 18)
      let pivot = point + tangent * (0.47 * drift)
      let size = lit * (0.105 + 0.055 * send)
      let wide = tangent * size
      let long = ray * size
      let white = C(1, 0.99, 0.86, lit)
      switch i {
      case 0:
        let tongue = pivot + long * 1.5 + wide * (0.5 * sin(f.time * 0.23))
        quad(pivot - long, pivot + wide * 0.86, tongue, pivot - wide * 0.86, white, color)
      case 1:
        quad(
          pivot - long * 1.5, pivot + wide * 0.53, pivot + long * 1.7, pivot - wide * 0.53, white,
          color)
      default:
        let elbow = pivot + wide * 0.36
        quad(pivot - long * 1.5, elbow, pivot + long * 0.35, pivot - wide * 0.56, white, color)
        quad(
          pivot + long * 0.35, elbow, pivot + long * 1.6 + wide * 0.74, pivot + long, color, white)
      }
    }
    if h >= 0 {
      illuminate(
        Impact(
          source: C(end, h + 1), impulse: C(normalize(axis + V(0, 0.7, 0)), 0.85),
          tint: C(1, 0.77, 0.48, 1)))
      bend(axis, C(target - V(0, 0.45, 0), 0.64 * smooth(h, 1, 6) * fade))
    }
  }

  // Two antennae search out of phase. Their tips write a travelling
  // square wave which straightens as the last signal overtakes it.
  mutating func signalBeam(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ view: V, _ right: V, _ vertical: V
  ) {
    let f = Refraction(beat)
    let h = f.h
    guard h < 25 else { return }
    let scan = sin((f.age - 9) * 0.084) * (1 - smooth(f.age, 115, 165)) * (1 - smooth(h, 0, 3))
    let origin = root + axis * 0.40 + V(0, 0.69, 0) + right * (0.15 * scan * f.side)
    let end = target + view * 0.36
    let lock = f.cue(108, 157, 2)
    let head = 0.12 + 0.34 * lock + 0.35 * f.cue(162, 201, 3) + 0.19 * smooth(h, 0, 3)
    let tail = smooth(h, 1, 9)
    let power = f.cue(16, 59, 2) * (1 - smooth(h, 4, 10))
    for sign: Float in [-1, 1] {
      var hue = sign > 0 ? C(1, 0.09, 0.42, 1) : C(0.59, 1, 0.06, 1)
      if power > 0 && tail < head {
        hue.w = power
        var last = origin
        var width = V.zero
        let steps = 4 + Int(24 * lock)
        for i in 0...steps {
          let u = Float(i) / Float(steps)
          let x = tail + u * (head - tail)
          let wave = max(-1, min(1, 2.6 * sin(16 * x - f.time * 0.18)))
          let fork = u * (0.24 - 0.09 * sign * scan)
          let signal = fork + (0.13 * wave - fork) * lock
          let offset = signal * (1 - smooth(h, 0, 4)) + 0.027 * lock
          let point = origin + (end - origin) * x + vertical * (sign * offset * power)
          let w = vertical * (power * (0.021 + 0.019 * u))
          if i > 0 {
            quad(last - width, point - w, point + w, last + width, hue, C(1, 1, 0.84, power))
          }
          width = w
          last = point
        }
      }
      if h >= 0 {
        let split = smooth(h, 0, 13)
        let fade = 1 - smooth(h, 6, 24)
        hue.w = fade
        let mark = end + (right * (0.61 * split) + vertical * 0.12) * (sign * f.side)
        let slant = (right * 0.09 + vertical * 0.27) * fade
        let w = right * (0.064 * fade)
        quad(mark - slant, mark + w, mark + slant, mark - w, hue, C(1, 1, 0.74, fade))
      }
    }
    if h >= 0 {
      illuminate(Impact(source: C(end, h + 1), impulse: C(axis, 0.43), tint: C(0.73, 1, 0.29, 1)))
    }
  }
}
