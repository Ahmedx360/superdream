import simd

// Sweep the shoulder across a single cut, spread the arms for the cross
// or rake all three metal fingers in sequence. Keep the cartridge's one
// hit and one HP change even where the edges cross on separate frames.
private struct Rend {
  let move: BattleBeat.Move
  let t, h, wait, load, step, cast, turn, back, sign: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    sign = beat.side
    let age = beat.missed ? smooth(beat.age, 2, 89) * 200 : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    let delay = move.contactLead
    t = age
    h = edge - delay
    let send = smooth(edge, 0, delay)
    cast = send
    wait = smooth(t, 23, 106) * (1 - send)
    load = smooth(t, 8, 63) * (1 - smooth(t, 79, 136)) * (1 - send)
    let stride = smooth(t, 84, 183)
    step = stride + (1 - stride) * send
    turn = send * (1 - smooth(h, 3, 16))
    back = smooth(h, 7, 25)
  }

  var user: Pose {
    let hop = 4 * back * (1 - back)
    let run = sin(.pi * step)
    let pulse = sin(.pi * smooth(h, 0, 11))
    let plant = sin(.pi * smooth(h, 21, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .slash:
      p.position.x = sign * (0.31 * run - 0.11 * turn - 0.24 * pulse)
      p.position.y = (1.31 * step + 0.28 * turn - 0.11 * load) * (1 - back)
      p.yaw = sign * (0.65 * wait - 0.67 * turn - 0.36 * pulse)
      p.tilt = 0.18 * load + 0.17 * turn + 0.14 * plant
      p.lift = 0.18 * run + 0.09 * turn + 0.17 * hop
      p.action.z = sign * (0.17 * wait - 0.16 * turn)
    case .metalClaw:
      p.position.x = sign * (-0.25 * run + 0.14 * turn + 0.16 * pulse)
      p.position.y = (1.16 * step + 0.39 * turn - 0.18 * load) * (1 - back)
      p.yaw = sign * (-0.59 * wait + 0.76 * turn + 0.28 * pulse)
      p.tilt = 0.13 * load - 0.21 * wait + 0.34 * turn + 0.19 * plant
      p.lift = 0.24 * run + 0.18 * hop
      p.action.z = sign * (-0.23 * wait + 0.24 * turn)
    default:
      p.position.y = (1.08 * step + 0.49 * turn - 0.21 * load) * (1 - back)
      p.yaw = sign * (0.19 * wait - 0.43 * turn + 0.11 * pulse)
      p.tilt = -0.15 * wait + 0.23 * load + 0.27 * turn + 0.17 * plant
      p.lift = 0.37 * run + 0.09 * turn + 0.19 * hop
      p.action.z = sign * (0.11 * wait - 0.16 * turn)
      p.action.y = 0.29 * run + 0.16 * wait
    }
    p.action.x = 0.26 * load + 0.09 * pulse + 0.16 * plant
    return p
  }

  var victim: Pose {
    let knock = smooth(h, 0, 4) * (1 - smooth(h, 6, 13))
    let slide = smooth(h, 1, 12) - smooth(h, 15, 28)
    let recoil = sin(.pi * smooth(h, 0, 16))
    let brake = sin(.pi * smooth(h, 13, 24))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .slash:
      p.position = V2(0.29 * sign * slide, -0.33 * slide)
      p.tilt = -0.26 * knock + 0.14 * brake
      p.yaw = sign * (0.48 * knock - 0.16 * brake)
      p.lift = 0.13 * recoil + 0.08 * brake
      p.action.z = sign * 0.21 * knock
    case .metalClaw:
      p.position = V2(-0.34 * sign * slide, -0.29 * slide)
      p.tilt = 0.24 * knock - 0.14 * brake
      p.yaw = sign * (-0.39 * knock + 0.17 * brake)
      p.lift = 0.16 * brake
      p.action.z = -sign * 0.31 * recoil
    default:
      p.position.y = -0.68 * slide
      p.tilt = -0.41 * knock + 0.31 * brake
      p.lift = 0.37 * recoil + 0.14 * brake
      p.action.z = sign * 0.09 * recoil
    }
    p.action.x = 0.23 * knock + 0.17 * brake
    if h >= 0 { p.flash = 0.41 * (1 - smooth(h, 1, 8)) }
    return p
  }
}

extension BattleBeat {
  func poseRend(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Rend(self)
    applyStrike(&p, casting ? k.user : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func rend(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Rend(beat)
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let victim = k.victim
    let center =
      target + axis * (victim.position.y - 0.41) + side * victim.position.x - up * victim.lift
    let h = k.h
    guard h < 28, k.t > 16 || h >= 0 else { return }
    let match = k.move == .crossChop
    let steel = k.move == .metalClaw
    let cool = C(0.29, 0.73, 1, 1)
    let bronze = C(1, 0.51, 0.036, 1)
    let ivory = C(1, 0.93, 0.62, 1)
    let tint = steel ? cool : match ? bronze : ivory
    let load = smooth(k.t, 16, 137)
    let live = load * (1 - smooth(h, 2, 11))
    let along = side * k.sign
    let hand = root + axis * 0.49 + up * (0.55 + 0.41 * k.wait)
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, 0.53 * load), C(center, 0.73 * k.cast))
      if match {
        for sign: Float in [-1, 1] {
          let raised = hand + along * (sign * (0.43 + 0.29 * k.step))
          let sweep = smooth(h, 0, 8)
          let end = center - (along * sign + up) * (0.63 * sweep)
          let palm = raised + (end - raised) * k.cast
          let across = normalize(along * sign - up)
          let edge = normalize(axis - (along * sign + up) * 0.43)
          chop(palm, across, edge, view, live)
          arcLight(palm, view, 0.44, C(1, 0.43, 0.023, live * 0.73))
        }
      } else {
        // Raise a single hooked edge for Slash. The metal gauntlet
        // deploys three claws in order and runs a glint along the bevel.
        let crease = normalize(along + up * (steel ? -0.61 : 0.71))
        let count = steel ? 3 : 1
        for j in 0..<count {
          let n = steel ? Float(j) - 1 : 0
          let extend = smooth(k.t, 19 + 24 * Float(j), 92 + 27 * Float(j))
          let spread = (0.15 + 0.09 * k.wait) * n
          let high = steel ? -along : along
          let joint = hand + high * (0.27 + 0.25 * k.wait) + crease * spread
          let target = center + crease * (0.14 * n)
          let across = normalize(high + up * (steel ? 0.84 : 0.72))
          let through = smooth(h, 0, 8)
          let aim = target - across * (through * 0.91)
          let bend = sin(.pi * k.cast)
          let tip = joint + (aim - joint) * k.cast + across * (0.29 * bend)
          let reach = 0.71 * extend + 0.29 * k.cast
          let width = steel ? 0.08 * reach : 0.12 * reach
          let base = tip - axis * (0.63 * reach) + across * (0.31 * k.cast)
          let spine = (base + tip) * 0.5 + up * (0.14 * reach)
          let edge = normalize(cross(crease, axis))
          let dark = steel ? V(0.041, 0.076, 0.25) : V(0.27, 0.054, 0.031)
          let body = steel ? V(0.42, 0.68, 0.94) : V(1, 0.51, 0.13)
          let light = V(1, 0.98, 0.87)
          let x = crease * width
          let y = edge * width
          knuckleFaces(
            [
              Bevel(base, x * 1.31, y * 1.08, dark),
              Bevel((base + spine) * 0.5, x * 1.07, y * 1.19, body),
              Bevel(spine, x * 0.79, y, light),
              Bevel((spine + tip) * 0.5 + up * 0.031, x * 0.39, y * 0.63, body),
              Bevel(tip, x * 0.01, y * 0.014, light),
            ], view, live)
          let shine = smooth(k.t, 91 + 13 * n, 180 + 9 * n)
          let glint = base + (tip - base) * shine + up * (0.14 * reach * sin(.pi * shine))
          arcLight(glint, view, 0.25, C(tint.x, tint.y, tint.z, live))
          if k.cast > 0 {
            strip(
              [joint, spine, tip], [.zero, edge * 0.13, .zero], C(tint.x, tint.y, tint.z, live), 1)
          }
        }
      }
    }
    guard h >= 0 else { return }
    let dir = match ? axis : normalize(axis * 0.68 + along * (steel ? 0.63 : -0.71) - up * 0.36)
    let force: Float = match ? 1.33 : steel ? 0.96 : 0.85
    illuminate(Impact(source: C(center, h + 1), impulse: C(dir, force), tint: tint))
    let sweep = smooth(h, 0, 17)
    let wash = 1 - smooth(h, 7, 23)
    let front = center + axis * (sweep * 1.16)
    let edge = side * (1.21 * sweep)
    bend(dir, C(front, wash * force), C(front - edge, wash * 0.91), C(front + edge, wash * 0.91))
    let cuts = steel ? 3 : match ? 2 : 1
    for i in 0..<cuts {
      let sign: Float = (steel || i == 1) ? -1 : 1
      let age = h - Float(i) * 0.83
      if age < 0 || age >= 21 { continue }
      let down = normalize(along * sign + up * (match ? 1 : 0.66))
      let across = normalize(cross(axis, down))
      let shift = steel ? (Float(i) - 1) * 0.18 : 0
      let open = smooth(age, 0, 5)
      let fade = 1 - smooth(age, 6, 21)
      let length: Float = match ? 1.36 : steel ? 0.98 : 1.16
      let stretch = 0.31 + 0.69 * open
      let cut = center + across * shift + axis * (0.11 + 0.32 * sweep)
      var trail = [V]()
      var width = [V]()
      var bright = [V]()
      for j in 0...18 {
        let f = Float(j) / 18
        let a = 0.12 + 0.88 * open - 2 * f * stretch
        let point = cut + down * (a * length) + axis * (a * a * 0.31)
        let taper = sin(.pi * f) * (0.56 + 0.44 * f)
        trail.append(point)
        width.append((across + axis * 0.33) * (taper * (steel ? 0.11 : 0.21)))
        bright.append(across * (taper * (steel ? 0.031 : 0.051)))
      }
      strip(trail, width, C(tint.x, tint.y, tint.z, fade), 1)
      strip(trail, bright, C(1, 0.96, 0.76, fade), 2)
      arcLight(trail.last!, view, 0.39, C(tint.x, tint.y, tint.z, fade * 0.93))
      let spark = cut - down * (length * open)
      if k.move == .slash {
        // Hot chips skip off the cutting edge in sequence. Stop them at
        // the soil and keep the thin scoring line legible underneath.
        for j in 0..<8 {
          let n = Float(j)
          let t = age - n * 0.61
          guard t > 0 else { continue }
          let spin = n * 2.39
          let base = cut + down * (0.53 - n * 0.16)
          let radial = axis * sin(spin) + across * cos(spin)
          let ray = radial * 0.051 + up * 0.022 - down * 0.034
          let lob = base + ray * t - up * (t * t * 0.0031)
          if lob.y <= 0.035 { continue }
          let heading = ray - up * (t * 0.0062)
          let edge = cross(heading, view)
          strip(
            [lob - heading * 3, lob, lob + heading],
            [.zero, edge * 0.51, .zero], C(1, 0.46, 0.07, fade), 1)
        }
      }
      if steel {
        for j in 0..<4 {
          let life = max(0, age - Float(j))
          let ray = axis * (0.033 + Float(j) * 0.025) + along * (0.069 + 0.029 * cos(Float(i + j)))
          let point = center + ray * life + up * (life * (0.08 - 0.004 * life))
          let drift = cross(ray, up)
          quad(
            point - ray * 0.89, point + drift * 0.37, point + ray, point - drift * 0.29,
            C(0.16, 0.51, 1, fade), C(1, 1, 1, fade))
        }
      }
      let turf = V(spark.x, 0.06, spark.z)
      resolveSod(turf, dir, (age - 4) * 1.63, match ? 0.81 : 0.57)
    }
    arcLight(
      center, view, match ? 1.29 : 0.81, C(tint.x, tint.y, tint.z, 1.31 * (1 - smooth(h, 0, 6))))
    if match { burst(center, axis, view, h * 1.39, 0.95) }
  }

  mutating func chop(_ edge: V, _ x: V, _ z: V, _ view: V, _ live: Float) {
    let y = normalize(cross(x, z))
    let palm = edge - z * 0.36
    let dark = V(0.29, 0.047, 0.029)
    let amber = V(0.92, 0.31, 0.036)
    let light = V(1, 0.79, 0.24)
    let bright = V(1, 0.98, 0.73)
    knuckleFaces(
      [
        Bevel(palm - z * 0.41, x * 0.026, y * 0.017, dark),
        Bevel(palm - z * 0.35, x * 0.13, y * 0.14, amber),
        Bevel(palm - z * 0.23, x * 0.14, y * 0.14, light),
        Bevel(palm - z * 0.21, x * 0.13, y * 0.12, dark),
        Bevel(palm - z * 0.084, x * 0.16, y * 0.074, amber),
        Bevel(palm, x * 0.18, y * 0.061, light),
      ], view, live)
    for j in 0..<4 {
      let n = Float(j) - 1.5
      let base = palm + x * (n * 0.091)
      let tip = base + z * (0.37 - 0.043 * n * n)
      let width = x * 0.046
      let thick = y * 0.053
      knuckleFaces(
        [
          Bevel(base - z * 0.016, width, thick, dark),
          Bevel((base + tip) * 0.5, width * 0.96, thick * 0.86, amber),
          Bevel(tip - z * 0.039, width * 0.84, thick * 0.76, light),
          Bevel(tip, width * 0.39, thick * 0.41, bright),
        ], view, live)
    }
  }
}
