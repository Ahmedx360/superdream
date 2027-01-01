import simd

// Mega Punch and Mega Kick carry the same solid enamel cuff. The shoulder
// winds back for a long straight through the guard; the kick swings up from
// below. Rolling Kick takes a full turn on the support leg and stays low.
private struct Mega {
  let move: BattleBeat.Move
  let t, h, set, approach, drive, roll, extend, back, impact: Float
  let sign, load: Float

  init(_ beat: BattleBeat, lag: Float = 0) {
    move = beat.move
    sign = beat.side
    let delay = move.contactLead
    let age = beat.missed ? smooth(beat.age, 0, 90) * 200 : min(200, beat.performanceAge)
    let contact = beat.missed ? beat.age - 89 : beat.contact ?? -1
    let tick = contact - lag
    t = min(200, age - lag + (200 - age) * smooth(tick, 0, delay))
    h = tick - delay
    let lift = smooth(t, 10, 61) * (1 - smooth(t, 79, 136))
    let strike = smooth(tick, 0, delay)
    // Let the hips lead the hand. The boot starts opening sooner.
    impact = move == .megaPunch ? strike * (0.43 + 0.57 * strike) : strike
    load = smooth(t, 116, 197) * (1 - strike)
    set = lift * (1 - strike)
    drive = smooth(t, 56, 146) * (1 - strike)
    let dash = smooth(t, 94, 184)
    approach = dash + (1 - dash) * strike
    extend = strike * (1 - smooth(h, 3, 13))
    // Avoid a discontinuous pi to minus-pi turn at maximum extension.
    roll = (0.78 * smooth(t, 68, 200) + 0.22 * strike) + 0.21 * smooth(h, 2, 10)
    back = smooth(h, 9, 26)
  }

  var attacker: Pose {
    var p = Pose(position: .zero, yaw: 0)
    let step = sin(.pi * approach)
    let hop = 4 * back * (1 - back)
    let land = sin(.pi * smooth(h, 21, 31))
    let swing = sin(.pi * smooth(h, 1, 12))
    switch move {
    case .megaPunch:
      p.position.x = sign * (0.16 * drive + 0.12 * load - 0.13 * extend)
      p.position.y = (1.14 * approach + 0.42 * extend - 0.17 * set) * (1 - back)
      p.tilt = 0.18 * set - 0.09 * drive - 0.12 * load + 0.36 * extend + 0.16 * land
      p.lift = 0.14 * step + 0.17 * hop
      p.yaw = sign * (0.44 * drive + 0.39 * load - 0.58 * extend - 0.22 * swing)
      p.action.x = 0.23 * set + 0.15 * load + 0.22 * land
      p.action.z = sign * (0.19 * drive - 0.22 * extend)
    case .megaKick:
      p.position.x = sign * (0.19 * step - 0.14 * (load + extend) - 0.07 * swing)
      p.position.y = (1.09 * approach + 0.36 * load + 0.46 * extend - 0.23 * set) * (1 - back)
      p.tilt = 0.25 * set - 0.17 * drive - 0.22 * load - 0.32 * extend + 0.13 * land
      p.lift = 0.22 * step * (1 - load) + 0.22 * hop
      p.yaw = sign * (-0.32 * drive - 0.37 * load + 0.84 * extend + 0.33 * swing)
      p.action.x = 0.23 * set + 0.2 * load + 0.17 * land
      p.action.z = sign * (-0.21 * drive + 0.37 * extend)
    default:
      let stop = smooth(h, 8, 24)
      p.position.x = sign * (0.31 * step - 0.22 * swing)
      p.position.y = (1.31 * approach + 0.29 * extend - 0.14 * set) * (1 - back)
      p.tilt = 0.19 * set + 0.21 * drive - 0.31 * extend + 0.11 * land
      p.lift = 0.055 * step + 0.14 * hop
      p.yaw = sign * (2 * .pi * roll / 1.21 - 0.18 * set + 0.28 * swing - 0.12 * stop * (1 - stop))
      p.action.x = 0.18 * set + 0.19 * approach * (1 - back) + 0.16 * land
      p.action.z = sign * 0.24 * (step - extend)
    }
    return p
  }

  var victim: Pose {
    let strike = smooth(h, 0, 4) * (1 - smooth(h, 4, 14))
    let fall = smooth(h, 1, 16)
    let launch = 4 * fall * (1 - fall)
    let land = sin(.pi * smooth(h, 13, 23))
    let slide = smooth(h, 1, 13) - smooth(h, 16, 30)
    var p = Pose(position: .zero, yaw: 0)
    if move == .rollingKick {
      p.position = V2(-0.32 * sign * slide, -0.26 * slide)
      p.tilt = 0.24 * strike - 0.11 * land
      p.lift = 0.07 * launch + 0.045 * land
      p.yaw = sign * (0.63 * slide + 0.24 * strike)
      p.action.z = 0.31 * sign * launch
    } else if move == .megaKick {
      p.position = V2(0.29 * sign * launch, -0.53 * slide)
      p.tilt = -0.43 * launch + 0.24 * land
      p.lift = 0.48 * launch + 0.17 * land
      p.yaw = -0.43 * sign * strike
      p.action.z = -0.32 * sign * launch
    } else {
      p.position = V2(0.07 * sign * launch, -0.71 * (smooth(h, 0, 8) - smooth(h, 15, 30)))
      p.tilt = -0.37 * strike + 0.13 * land
      p.lift = 0.23 * launch + 0.09 * land
      p.yaw = 0.16 * sign * launch
      p.action.z = -0.11 * sign * launch
    }
    p.action.x = 0.16 * strike + 0.19 * land
    if h >= 0 { p.flash = 0.35 * (1 - smooth(h, 1, 9)) }
    return p
  }
}

extension BattleBeat {
  func poseMega(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Mega(self)
    applyStrike(&p, casting ? k.attacker : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  // The greave shares the fist's bevel and rim lighting. Build the boot
  // from the heel out, with a split shin guard and a gold, upturned toe.
  mutating func greave(
    _ tip: V, _ x: V, _ y: V, _ z: V, _ view: V, _ live: Float
  ) {
    let deep = V(0.019, 0.038, 0.18)
    let hot = V(1, 0.29, 0.035)
    let leather = V(0.51, 0.057, 0.021)
    let gold = V(1, 0.64, 0.11)
    let pale = V(1, 0.94, 0.61)
    let steel = V(0.089, 0.31, 0.72)
    func pad(_ back: Float, _ top: Float, _ width: Float, _ height: Float, _ tone: V) -> Bevel {
      Bevel(tip - z * back + y * top, x * width, y * height, tone)
    }
    knuckleFaces(
      [
        pad(0.79, 0.037, 0.007, 0.011, deep), pad(0.77, 0.035, 0.134, 0.11, steel),
        pad(0.67, 0.034, 0.17, 0.164, deep), pad(0.49, 0.063, 0.16, 0.193, deep),
        pad(0.34, 0.04, 0.182, 0.17, steel), pad(0.31, 0.023, 0.19, 0.16, gold),
        pad(0.27, 0.014, 0.201, 0.16, leather), pad(0.11, 0.007, 0.22, 0.152, hot),
        pad(0.044, 0.009, 0.19, 0.135, gold), pad(0, 0.04, 0.141, 0.09, pale),
        pad(0, 0.041, 0.004, 0.007, hot),
      ], view, live)
    knuckleFaces(
      [
        pad(0.75, -0.114, 0.13, 0.031, leather), pad(0.65, -0.153, 0.168, 0.047, hot),
        pad(0.49, -0.139, 0.163, 0.029, gold), pad(0.19, -0.167, 0.211, 0.041, leather),
        pad(0.066, -0.132, 0.178, 0.045, hot), pad(0.012, -0.071, 0.124, 0.013, gold),
      ], view, live)
    let ankle = tip - z * 0.56 + y * 0.19
    func plate(_ f: Float, _ r: Float, _ tone: V) -> Bevel {
      let p = ankle + y * f - z * (0.44 * f)
      return Bevel(p, x * r, z * (r * 1.09), tone)
    }
    knuckleFaces(
      [
        plate(-0.11, 0.176, leather), plate(0.034, 0.152, hot), plate(0.067, 0.171, gold),
        plate(0.14, 0.184, deep), plate(0.26, 0.211, steel), plate(0.28, 0.22, pale),
        plate(0.31, 0.213, gold), plate(0.33, 0.204, deep), plate(0.45, 0.004, deep),
      ], view, live)
  }

  mutating func mega(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Mega(beat)
    let h = k.h
    guard k.t > 13, h < 30 else { return }
    let up = V(0, 1, 0)
    let lateral = cross(axis, up)
    let side = lateral * k.sign
    let d = k.victim
    let mark = target + axis * (d.position.y - 0.39) + lateral * d.position.x - up * d.lift
    let amber = C(1, 0.43, 0.022, 1)
    let strike = k.impact
    let punch = k.move == .megaPunch
    let low = k.move == .rollingKick
    let hit = mark + up * (punch ? 0.13 : low ? -0.21 : 0.22)
    let ready = smooth(k.t, 13, low ? 79 : 120)
    let live = ready * (1 - smooth(h, 2, low ? 8 : 11))
    if live > 0 {
      if punch {
        // A straight ram, driven by nested rings closing over the wrist.
        // Let the inner ring stop against the knuckles before the outer one.
        let charge = up * (0.37 + 0.14 * k.drive - 0.08 * k.load) + side * (0.39 + 0.41 * k.drive)
        let cuff = root + charge + axis * (0.36 + 0.19 * ready - 0.39 * k.load)
        let tip = cuff + (hit - cuff) * strike - axis * (0.46 * smooth(h, 2, 9))
        let dir = normalize(axis - side * (0.11 + strike * 0.29 - 0.33 * k.load) + up * 0.09)
        let crossbar = normalize(cross(dir, up))
        let normal = cross(crossbar, dir)
        let squash = sin(.pi * smooth(h, 0, 5))
        let stretch = (0.42 + 0.55 * ready + 0.65 * strike - 0.31 * smooth(h, 3, 10))
        let roll = -0.29 - 0.41 * k.load + 0.58 * strike
        let x = (crossbar * cos(roll) + normal * sin(roll)) * (1 + 0.23 * squash)
        let y = cross(x, dir)
        for i in 0..<2 {
          let n = Float(i)
          let pass = smooth(k.t, 37 + n * 48, 142 + n * 49)
          let hub = tip - dir * (0.39 + 0.53 * (1 - pass) + 0.17 * n)
          let radius = (0.41 + 0.13 * (1 - pass) + n * 0.052) * stretch
          var points = [V]()
          var widths = [V]()
          for j in 0...34 {
            let angle = Float(j) * .pi / 17
            let radial = crossbar * sin(angle) + normal * cos(angle)
            points.append(hub + radial * radius)
            widths.append((radial - dir * 0.69) * (0.055 * (1 - strike * 0.55)))
          }
          strip(points, widths, i == 0 ? C(1, 0.71, 0.18, live) : C(0.29, 0.62, 1, live), 2)
        }
        fist(
          tip, x * stretch, y * stretch, dir * (stretch * (1 - 0.27 * squash)), view, ready, live)
        arcLight(tip, view, 0.22 + 0.24 * strike, C(1, 0.61, 0.042, live))
        bend(axis, C(root, live * 0.51), C(tip, strike * live))
      } else {
        // The contact limb describes a real arc around the supporting hip.
        // Sample earlier points from the same equation for the trailing ink.
        func swing(_ state: Mega) -> V {
          if low {
            let angle = (state.roll - 1) * (2 * Float.pi / 1.21)
            let radial = axis * cos(angle) + side * sin(angle)
            let attack = state.attacker
            let delta = attack.position - k.attacker.position
            var pivot = root + axis * delta.y + lateral * delta.x
            pivot.y = 0.23 + 0.04 * state.approach
            // Rotate the reach itself so the toe never cuts across the pivot.
            let reach = hit - pivot
            let tangent = side * cos(angle) - axis * sin(angle)
            let bind = smooth(state.roll, 0.61, 1) * (1 - smooth(state.h, 1, 9))
            let radius = 0.47 + 0.38 * state.approach
            let length = radius + (dot(reach, axis) - radius) * bind
            return pivot + radial * length + tangent * (dot(reach, side) * bind)
              + up * (reach.y * bind)
          }
          // Raise the knee, drop the toe under it, then drive up through contact.
          let tuck = side * (0.48 + 0.24 * state.drive + 0.23 * state.load)
          let tucked = root + tuck + up * (0.19 + 0.16 * state.load) - axis * (0.22 * state.load)
          let release = state.impact
          let through = smooth(state.h, 0, 9)
          let bend = sin(release * .pi)
          let sweep = side * (0.31 * bend - 0.59 * through)
          return tucked + (hit - tucked) * release + sweep + up * (0.54 * through - 0.17 * bend)
        }
        let tip = swing(k)
        let yaw =
          low
          ? (k.roll - 1) * (2 * Float.pi / 1.21)
          : 0.56 * k.drive + 0.45 * k.load - 0.42 * strike - 0.39 * smooth(h, 0, 9)
        let aim = axis * cos(yaw) + side * sin(yaw)
        let dir = normalize(
          aim + up * (low ? 0.035 : -0.28 * k.drive - 0.36 * k.load + 0.38 * strike))
        let x = normalize(cross(dir, up))
        let y = cross(x, dir)
        let size = low ? 0.73 + 0.21 * ready : 0.59 + 0.28 * ready + 0.56 * strike
        for i in 0..<3 {
          let n = Float(i)
          let offset = y * ((n - 1) * 0.19)
          var streak = [V]()
          var width = [V]()
          for j in 0...15 {
            let f = Float(j) / 15
            let lag = (1 - f) * (low ? 19 : 8)
            let b = Mega(beat, lag: lag)
            let p = swing(b) + offset * (1 - f * 0.52)
            streak.append(p)
            width.append((up + x * 0.27) * (0.18 * sin(.pi * f)))
          }
          let alpha = live * (low ? k.approach : strike)
          strip(streak, width, i == 1 ? C(1, 0.94, 0.48, alpha) : C(1, 0.36, 0.021, alpha), 1)
        }
        greave(tip, x * size, y * size, dir * size, view, live)
        bend(axis, C(root, live * 0.54), C(tip, live * 0.87))
        arcLight(tip, view, 0.17 + 0.21 * strike, C(1, 0.33, 0.09, live))
      }
      illuminate(Impact(tint: amber))
    }
    guard h >= 0 else { return }
    let dir: V
    let power: Float
    if punch {
      dir = normalize(axis + up * 0.13)
      power = 1.24
    } else if low {
      dir = normalize(axis * 0.61 + side * 0.73)
      power = 0.79
    } else {
      dir = normalize(axis - side * 0.34 + up * 0.55)
      power = 1.32
    }
    illuminate(Impact(source: C(hit, h + 1), impulse: C(dir, power), tint: amber))
    let expel = smooth(h, 0, 19)
    let energy = 1 - smooth(h, 5, low ? 15 : 23)
    let front = hit + dir * expel * 1.33
    let edge = lateral * (1.13 * expel)
    bend(
      axis, C(front, power * energy), C(front - edge, 0.81 * energy), C(front + edge, 0.81 * energy)
    )
    if punch {
      // Flush out the air in a pair of rigid fronts throwing shards
      // perpendicular to the line of the arm.
      for i in 0..<2 {
        let t = h - 4 * Float(i)
        guard t > 0 && t < 21 else { continue }
        let radius = 0.34 + 1.09 * (1 - pow(1 - min(t / 17, 1), 2))
        let intensity = 1 - smooth(t, 2, 20)
        let at = hit + dir * (0.051 * t)
        for j in 0..<5 {
          var points = [V]()
          var widths = [V]()
          for n in 0...12 {
            let f = Float(n) / 12
            let phi = Float(j) * 1.256637 + f * 1.19 + t * 0.032
            let nrm = lateral * cos(phi) + up * sin(phi)
            points.append(at + nrm * radius - dir * 0.09 * f)
            widths.append((dir + nrm * 0.19) * (0.21 * sin(.pi * f) * intensity))
          }
          strip(
            points, widths, i == 0 ? C(1, 0.59, 0.014, intensity) : C(0.19, 0.63, 1, intensity), 1)
        }
      }
    } else if low {
      // A low fan of swept earth peels off along the toe's tangent.
      let sweep = smooth(h, 0, 12)
      for i in 0..<3 {
        let lane = Float(i)
        let radius = 0.67 + 0.17 * lane + sweep * 0.38
        var points = [V]()
        var widths = [V]()
        for j in 0...19 {
          let f = Float(j) / 19
          let a = -0.87 + sweep * 0.98 + f * (0.95 + sweep * 0.97) - lane * 0.14
          let radial = axis * cos(a) + side * sin(a)
          let crest = sin(.pi * f)
          var p = hit - axis * 0.79 + radial * radius
          p.y = 0.04 + crest * (0.04 + 0.09 * lane) * sweep
          points.append(p)
          widths.append((radial + up * (0.32 + sweep)) * (0.084 * crest))
        }
        let dust = C(0.82, 0.41, 0.12, energy * 0.56)
        strip(points, widths, i == 0 ? C(1, 0.78, 0.32, energy) : dust, 1)
      }
    } else {
      // A rising curtain carries the heavy kick.
      for i in 0..<4 {
        let ring = Float(i)
        let pulse = smooth(h - ring, 0, 15)
        let scale = 0.39 + pulse * (0.96 + 0.21 * sin(ring * 4.11))
        var points = [V]()
        var widths = [V]()
        for j in 0...19 {
          let f = Float(j) / 19
          let phi = f * 2.79 + ring * 1.5707963 + pulse * 0.62
          let normal = side * cos(phi) + up * sin(phi)
          let p = hit + normal * scale - dir * (0.22 - 0.69 * f)
          points.append(p)
          widths.append((axis * 0.49 + normal + up * 0.27) * (0.13 * sin(.pi * f)))
        }
        strip(points, widths, i % 2 == 0 ? C(1, 0.43, 0.03, energy) : C(1, 0.82, 0.32, energy), 1)
      }
    }
    resolveSod(mark + axis * 0.64, axis, (h - 14) * 1.64, power * 0.74)
    if low { resolveSod(hit, dir, h * 1.38, 0.88) }
    burst(hit, dir, view, h * (low ? 1.51 : 1.23), power * 0.84)
  }
}
