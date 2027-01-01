import simd

// Dynamic Punch draws energy into one rotating knuckle. Superpower sets both
// feet, takes a breath, then catches, hoists and drives the opponent down.
private struct Breaker {
  let smash: Bool
  let age, hit, stroke, load, approach, coil, strike, reset, flicker: Float

  init(_ beat: BattleBeat) {
    smash = beat.move == .superpower
    age = beat.missed ? smooth(beat.age, 0, 90) * 200 : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    hit = edge - beat.move.contactLead
    flicker = beat.running
    let step = smooth(age, 91, smash ? 172 : 154)
    let unleash = smooth(edge, 0, beat.move.contactLead)
    stroke = unleash
    approach = step + (1 - step) * unleash
    load = smooth(age, 4, smash ? 61 : 42) * (1 - smooth(age, 78, 135)) * (1 - unleash)
    coil = smooth(age, 41, 128) * (1 - unleash)
    strike = unleash * (1 - smooth(hit, 3, smash ? 18 : 11))
    reset = smooth(hit, smash ? 14 : 7, smash ? 29 : 26)
  }

  var attacker: Pose {
    let arc = 4 * reset * (1 - reset)
    let step = sin(approach * .pi)
    let planted = sin(.pi * smooth(hit, 22, 30))
    var p = Pose(position: .zero, yaw: 0)
    if smash {
      let hoist = sin(.pi * smooth(hit, 0, 13))
      let drive = sin(.pi * smooth(hit, 9, 19))
      p.position.y = (1.19 * approach + 0.28 * strike - 0.23 * load) * (1 - reset)
      p.tilt = 0.27 * load + 0.19 * coil - 0.41 * hoist + 0.42 * drive
      p.lift = 0.16 * step + 0.34 * hoist + 0.16 * arc
      p.action.x = 0.31 * load + 0.14 * coil + 0.24 * drive + 0.17 * planted
      p.action.y = 0.39 * hoist
      p.yaw = 0.26 * step - 0.14 * drive
    } else {
      let catchFoot = sin(.pi * smooth(age, 143, 192))
      let follow = sin(.pi * smooth(hit, 2, 14))
      p.position = V2(0.18 * coil - 0.13 * strike, (0.97 * approach + 0.58 * strike) * (1 - reset))
      p.tilt = -0.12 * coil + 0.35 * strike + 0.13 * follow
      p.yaw = 0.85 * coil - 0.69 * strike - 0.31 * follow
      p.lift = 0.23 * step + 0.11 * strike + 0.18 * arc
      p.action.x = 0.21 * load + 0.16 * catchFoot + 0.13 * planted
      p.action.z = 0.21 * coil - 0.25 * strike
    }
    return p
  }

  var victim: Pose {
    let t = hit
    let knock = smooth(t, 0, 4) * (1 - smooth(t, 4, 11))
    var p = Pose(position: .zero, yaw: 0)
    if smash {
      let airborne = smooth(t, 0, 14)
      let arc = 4 * airborne * (1 - airborne)
      let land: Float = t <= 11 || t >= 20 ? 0 : sin(.pi * smooth(t, 11, 20))
      let bounce = sin(.pi * smooth(t, 15, 25))
      p.position.y = 0.16 * arc - 0.46 * (smooth(t, 8, 17) - smooth(t, 21, 30))
      p.lift = 0.96 * arc + 0.19 * bounce
      p.tilt = -0.32 * knock + 0.26 * arc + 0.19 * bounce
      p.action.x = 0.13 * knock + 0.28 * land
      p.action.z = -0.29 * arc
      p.flash = 0.16 * knock + 0.21 * land
    } else {
      let travel = smooth(t, 0, 16)
      let flight = 4 * travel * (1 - travel)
      let stumble = smooth(t, 12, 24) - smooth(t, 24, 32)
      p.position.x = 0.22 * flight - 0.12 * stumble
      p.position.y = -0.59 * (smooth(t, 0, 11) - smooth(t, 18, 31))
      p.lift = 0.23 * flight + 0.12 * stumble
      p.tilt = -0.41 * knock + 0.17 * stumble
      p.yaw = 0.48 * flight - 0.37 * stumble
      p.action.x = 0.22 * knock + 0.17 * stumble
      p.action.z = 0.27 * flight - 0.24 * stumble
    }
    if t >= 0 { p.flash += 0.29 * (1 - smooth(t, 1, 6)) }
    return p
  }
}

extension BattleBeat {
  func poseBreaker(_ p: inout Pose, forward: V2, casting: Bool) {
    let b = Breaker(self)
    applyStrike(&p, casting ? b.attacker : b.victim, forward, casting, b.hit)
  }
}

extension BattleInk {
  mutating func breaker(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Breaker(beat)
    guard k.hit < 30, k.age > 6 || k.hit >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let deflection = k.victim
    let rest =
      target + axis * deflection.position.y + side * deflection.position.x
      - up * deflection.lift
    if k.smash {
      overload(k, root, rest, target, axis, side, view)
    } else {
      corkscrew(k, root, rest - axis * 0.38, axis, side, view)
    }
  }

  // Tighten three counter-rotating seals around a real closed fist. A
  // compressed flash at contact blows them apart into sharp, curling rays.
  private mutating func corkscrew(
    _ b: Breaker, _ root: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let h = b.hit
    let up = V(0, 1, 0)
    let pulse = smooth(b.age, 6, 102)
    let live = pulse * (1 - smooth(h, 2, 11))
    let warm = C(1, 0.28, 0.017, 1)
    if live > 0 {
      let elbow = root + axis * 0.51 + side * (0.31 + 0.21 * b.coil) + up * 0.64
      let tip = elbow + (mark - elbow) * b.stroke
      let aim = normalize(axis - side * (0.39 + 0.18 * b.stroke) + up * 0.17)
      let narrow = normalize(cross(aim, up))
      let high = cross(narrow, aim)
      let roll = 0.28 * b.coil - 1.73 * b.stroke
      let x = narrow * cos(roll) + high * sin(roll)
      let y = high * cos(roll) - narrow * sin(roll)
      let size = 0.62 + 0.49 * pulse + 0.32 * b.stroke
      // The spirals travel into the gauntlet, winding up more tightly
      // as the upper arm peels back.
      for i in 0..<3 {
        let turns: Float = i == 0 ? 1 : -1
        let spin = turns * b.flicker * 0.069 + Float(i) * 2.09
        let r = (0.72 - 0.26 * pulse) * (1 - 0.31 * b.stroke)
        var points = [V]()
        var widths = [V]()
        for j in 0...24 {
          let f = Float(j) / 24
          let angle = spin + turns * f * 3.52
          let normal = x * cos(angle) + y * sin(angle)
          let spread = r * (1 + 0.26 * (1 - f))
          let tail = (1 - f) * (0.76 + b.stroke * 0.95)
          points.append(tip + normal * spread - aim * tail)
          widths.append((normal - aim * 0.3) * (0.14 * sin(.pi * f)))
        }
        let tone = i == 0 ? C(1, 0.24, 0.04, live) : C(0.54, 0.16, 0.83, live)
        strip(points, widths, tone, 1)
      }
      fist(tip, x * size, y * size, aim * size, view, pulse, live)
      arcLight(tip, view, 0.37, C(1, 0.23, 0.04, live * 0.65))
      illuminate(Impact(tint: warm))
      bend(axis, C(root, live * 0.55), C(tip, live * b.stroke))
    }
    guard h >= 0 else { return }
    let out = smooth(h, 0, 19)
    let heat = 1 - smooth(h, 2, 22)
    let dir = normalize(axis - side * 0.32 + up * 0.13)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, 1.48), tint: warm))
    for i in 0..<12 where heat > 0 {
      let n = Float(i)
      let start = 0.52 * n
      var flare = [V]()
      var edge = [V]()
      for j in 0...10 {
        let f = Float(j) * 0.1
        let angle = start + out * 1.7 - f * 0.95
        let normal = side * sin(angle) + up * cos(angle)
        let radius = (0.26 + out * (1.13 + 0.28 * sin(4.37 * n))) * (0.27 + 0.73 * f)
        let trail = mark + axis * ((out - 0.34) * 0.96)
        flare.append(trail + normal * radius)
        edge.append((normal + dir) * (0.16 * sin(.pi * f)))
      }
      strip(flare, edge, i % 3 == 0 ? C(0.81, 0.2, 1, heat) : C(1, 0.46, 0.03, heat), 2)
    }
    arcLight(mark + view * 0.16, view, 0.92, C(1, 0.56, 0.02, 1.52 * (1 - out)))
    let front = mark + dir * (1.76 * out)
    bend(
      dir, C(front, heat), C(front - side * out, 0.83 * heat), C(front + side * out, 0.83 * heat))
    burst(mark, dir, view, h * 1.36, 1.10)
  }

  // Weight travels from the ground, into both hands, then under the
  // opponent. Hold the rising dust back until its feet actually land.
  private mutating func overload(
    _ b: Breaker, _ root: V, _ rest: V, _ target: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = b.hit
    let lift = sin(.pi * smooth(h, 0, 14))
    let slam = h - 14
    let heat = C(1, 0.36, 0.071, 1)
    let aura = smooth(b.age, 7, 92) * (1 - smooth(h, 8, 15))
    let foot = V(root.x, 0.05, root.z)
    let spread = 1 - smooth(h, 6, 14)
    if aura > 0 {
      let scale = b.load + b.coil + lift
      let grip = target - axis * 0.49 - up * 0.15
      let bound = smooth(b.age, 69, 157)
      let hold = 0.31 * bound + 0.69 * b.stroke
      for sign: Float in [-1, 1] {
        let breath = 0.5 - 0.5 * cos(0.079 * b.flicker)
        let high = 0.46 + 0.31 * b.coil + 0.14 * breath * b.load
        let rib = root + side * (sign * (0.38 + 0.15 * b.load)) + up * high
        let wrist = rib + (grip - rib) * hold + side * (0.44 * sign * hold)
        // Two ascending folds run up the lower arms, locked to the
        // receiver while it is in the air.
        for i in 0..<3 {
          let phase = 0.076 * b.flicker + Float(i) * 2.094
          var path = [V]()
          var widths = [V]()
          for j in 0...16 {
            let u = Float(j) / 16
            let angle = phase + u * (1.13 + scale * 0.44)
            let beam = axis * cos(angle) + side * sin(angle)
            let high = 1.09 + 0.27 * cos(phase)
            let x = wrist + beam * (0.41 - 0.29 * u)
            let y = 0.06 + smooth(u, 0, 1) * (wrist.y - 0.06) + u * u * 0.23 * high
            path.append(V(x.x, y, x.z) - axis * (1 - u) * (0.21 + 0.44 * lift))
            widths.append(beam * (0.19 * sin(.pi * u)))
          }
          strip(path, widths, C(1, 0.18 + 0.09 * Float(i), 0.02, aura), 1)
        }
        arcLight(wrist, view, 0.53, C(1, 0.44, 0.08, aura * 0.91))
        // Pull the loose turf toward the standing foot in two breaths.
        // As the hands rise, these folds lift clear of the ground.
        let curl = b.load * breath + b.coil * (0.23 + 0.61 * (1 - breath)) + lift
        if curl > 0.01 {
          let heel = foot + side * (0.32 * sign) - axis * 0.12
          let brim = wrist + side * (sign * (0.46 + 0.29 * curl))
          let flight = wrist + up * (curl * 0.66) + axis * 0.24
          let width = (side * sign + up * 0.27) * (0.16 * curl)
          let guide = [heel, (heel + brim) * 0.5 - up * 0.16, brim, (brim + flight) * 0.5, flight]
          strip(
            guide, [.zero, width * 0.65, width, width * 0.43, .zero],
            C(1, 0.46, 0.06, aura), 1)
          strip(
            guide, [.zero, width * 0.23, width * 0.31, width * 0.16, .zero],
            C(1, 0.86, 0.37, aura), 2)
        }
      }
      bend(axis, C(foot, 0.85 * aura), C(grip, hold * spread))
      illuminate(Impact(tint: C(1, 0.44, 0.07, 1 - 0.11 * aura)))
    }
    guard h >= 0 else { return }
    let clasp = rest - axis * 0.41
    if slam < 0 {
      let rise = normalize(axis * 0.37 + up)
      illuminate(Impact(source: C(clasp, h + 1), impulse: C(rise, 0.82), tint: heat))
      arcLight(clasp, view, 0.69, C(1, 0.33, 0.05, 1 - smooth(h, 0, 8)))
      resolveSod(clasp, axis, h, 0.78)
      return
    }
    // The second pressure front belongs to the landing, not a second
    // cartridge blow. Start it from the ground under the airborne arc.
    let mark = V(rest.x, 0.055, rest.z) + axis * 0.46
    let open = smooth(slam, 0, 15)
    let drag = 1 - smooth(slam, 4, 15)
    let down = normalize(axis * 0.31 - up)
    illuminate(Impact(source: C(mark, slam + 1), impulse: C(down, 1.46 * drag), tint: heat))
    let push = mark + axis * (1.15 * open)
    let edge = side * (1.27 * open)
    bend(axis, C(push, drag), C(push + edge, drag), C(push - edge, drag))
    resolveSod(mark, axis, slam * 1.33, 1.24)
    resolveSod(mark, -axis, slam * 1.47, 0.91)
    arcLight(mark + up * 0.13, view, 1.27, C(1, 0.51, 0.04, 1.36 * (1 - open)))
    for i in 0..<11 where drag > 0 {
      let n = Float(i)
      let angle = 0.5712 * n
      let ray = side * sin(angle) + axis * cos(angle)
      let across = cross(ray, up)
      let root = mark + ray * (0.36 + 1.24 * open)
      let width = (0.114 + 0.27 * open) * (0.86 + 0.14 * cos(n * 3.1))
      let bottom = root + ray * 0.19
      let crest = root - ray * 0.26 + up * (sin(.pi * open) * (0.23 + 0.24 * abs(cos(n))))
      let cap = across * width
      let shadow = C(0.19, 0.044, 0.013, drag)
      let rock = C(0.65, 0.29, 0.074, drag)
      let ridge = C(1, 0.83, 0.38, drag)
      quad(bottom - cap, bottom + cap, crest + cap * 0.73, crest - cap * 0.84, shadow, rock)
      quad(
        crest - cap * 0.84, crest + cap * 0.73, crest + up * 0.062, crest - cap * 0.32, rock, ridge)
      strip(
        [mark, crest, root + ray * 1.14], [.zero, up * 0.13, .zero], C(1, 0.27, 0.02, drag), 2)
    }
  }
}
