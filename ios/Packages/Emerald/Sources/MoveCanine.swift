import simd

private struct Canine {
  let move: BattleBeat.Move
  let age, h, time, crouch, arch, approach, drive, hold, release, back: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    age = beat.missed ? 200 * smooth(beat.age, 0, 89) : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    let delay = move.contactLead
    time = beat.running
    h = edge - delay
    let bite = smooth(edge, 0, delay)
    drive = bite
    crouch = smooth(age, 0, 56) * (1 - smooth(age, 83, 142)) * (1 - bite)
    arch = smooth(age, 48, 167) * (1 - bite)
    let stride = smooth(age, 107, 185)
    approach = stride + (1 - stride) * bite
    release = smooth(h, move == .poisonFang ? 7 : 4, move == .poisonFang ? 16 : 12)
    hold = bite * (1 - release)
    back = smooth(h, move == .poisonFang ? 12 : 8, 27)
  }

  var attacker: Pose {
    let leap = sin(.pi * approach)
    let returnHop = 4 * back * (1 - back)
    let tug = sin(.pi * smooth(h, 2, 13))
    let plant = sin(.pi * smooth(h, 20, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .hyperFang:
      p.position.x = 0.23 * leap - 0.14 * hold - 0.12 * tug
      p.position.y = (1.20 * approach + 0.37 * hold - 0.13 * crouch) * (1 - back)
      p.lift = 0.16 * leap + 0.13 * hold + 0.21 * returnHop
      p.tilt = -0.14 * arch + 0.31 * hold - 0.27 * tug
      p.yaw = 0.37 * arch - 0.26 * hold - 0.36 * tug
      p.action.z = 0.23 * leap - 0.18 * hold
    case .superFang:
      p.position.y = (1.06 * approach + 0.48 * hold - 0.19 * crouch) * (1 - back)
      p.lift = 0.34 * leap + 0.16 * returnHop
      p.tilt = 0.17 * crouch - 0.37 * arch + 0.43 * hold - 0.16 * tug
      p.yaw = -0.23 * crouch + 0.11 * hold
    default:
      let sway = sin(time * 0.079) * arch
      p.position.x = -0.29 * leap + 0.09 * sway + 0.11 * hold
      p.position.y = (0.98 * approach + 0.58 * hold - 0.16 * crouch) * (1 - back)
      p.lift = 0.31 * leap + 0.27 * arch + 0.17 * returnHop
      p.tilt = -0.21 * arch + 0.42 * hold + 0.16 * tug
      p.yaw = -0.19 * arch + 0.41 * hold + 0.13 * sway
      p.action.z = -0.14 * arch + 0.23 * hold
    }
    p.action.x = 0.23 * crouch + 0.16 * plant + 0.13 * tug
    return p
  }

  var victim: Pose {
    let pinch = smooth(h, 0, 3) * (1 - smooth(h, 4, 10))
    let travel = smooth(h, 5, 16) - smooth(h, 20, 30)
    let snap = sin(.pi * smooth(h, 0, 13))
    let skip = sin(.pi * smooth(h, 7, 21))
    let land = sin(.pi * smooth(h, 17, 27))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .hyperFang:
      p.position = V2(0.17 * snap - 0.21 * travel, 0.18 * snap - 0.36 * travel)
      p.lift = 0.18 * snap + 0.16 * skip
      p.yaw = -0.37 * pinch + 0.31 * skip
      p.tilt = -0.31 * pinch + 0.21 * skip
      p.action.z = -0.24 * snap
    case .superFang:
      p.position.y = -0.51 * travel
      p.tilt = 0.19 * pinch - 0.28 * skip + 0.19 * land
      p.lift = 0.33 * skip + 0.11 * land
    default:
      let shiver = sin(h * 1.04) * snap
      p.position = V2(-0.16 * travel, -0.31 * travel)
      p.yaw = 0.28 * snap + 0.086 * shiver
      p.tilt = 0.15 * pinch - 0.21 * skip + 0.13 * land
      p.lift = 0.14 * skip
      p.action.z = 0.21 * pinch + 0.14 * shiver
    }
    p.action.x = 0.31 * pinch + 0.14 * land
    if h >= 0 { p.flash = 0.32 * (1 - smooth(h, 1, 7)) }
    return p
  }
}

extension BattleBeat {
  func poseCanine(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = Canine(self)
    applyStrike(&p, casting ? cue.attacker : cue.victim, forward, casting, cue.h)
  }
}

extension BattleInk {
  mutating func canine(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let jaw = Canine(beat)
    let h = jaw.h
    guard h < 30, jaw.age > 8 || h >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let shift = jaw.victim
    let rest = target + axis * shift.position.y + side * shift.position.x - up * shift.lift
    let sink = jaw.hold
    let reach = smooth(jaw.age, 57, 176)
    let front = target - axis * 0.31
    let muzzle = root + axis * (0.27 + 0.32 * reach) + up * (0.61 + 0.11 * jaw.arch)
    let hinge = muzzle + (front - muzzle) * jaw.drive
    let load = smooth(jaw.age, 8, 115)
    let live = load * (1 - smooth(h, 9, 17))
    let venomous = jaw.move == .poisonFang
    let split = jaw.move == .superFang
    let amber = C(1, 0.63, 0.051, 1)
    let purple = C(0.74, 0.053, 1, 1)
    let tint = split ? amber : venomous ? purple : C(1, 0.24, 0.06, 1)
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, 0.54 * live), C(hinge, live * sink))
      if split {
        incisors(jaw, hinge, axis, side, view, live)
      } else if venomous {
        needleTeeth(jaw, hinge, axis, side, view, live)
      } else {
        tearingBite(jaw, hinge, axis, side, view, live)
      }
    }
    guard h >= 0 else { return }
    let mark = rest - axis * 0.33
    let dir = normalize(split ? axis - up * 0.59 : venomous ? axis - up * 0.94 : axis + side * 0.63)
    let force: Float = split ? 1.29 : venomous ? 0.84 : 1.11
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, force), tint: tint))
    let wave = smooth(h, 1, 19)
    let heat = 1 - smooth(h, 4, 26)
    let crest = mark + axis * (wave * 1.27)
    let width = side * (1.16 * wave)
    bend(dir, C(crest, heat * force), C(crest + width, heat), C(crest - width, heat))
    arcLight(mark, view, 0.94, C(tint.x, tint.y, tint.z, 1.49 * (1 - smooth(h, 0, 8))))
    if venomous {
      // Droplets leave from the puncture points. Each strikes the meadow
      // on its own ballistic clock and flattens into a small spreading spot.
      for i in 0..<15 {
        let n = Float(i)
        let sign: Float = i.isMultiple(of: 2) ? -1 : 1
        let fly = h - 0.31 * n
        if fly < 0 { continue }
        let vx = 0.036 + 0.043 * abs(cos(n * 2.23))
        let vy = 0.059 + 0.036 * sin(4.32 * n)
        let dz = 0.051 * sin(2.41 * n)
        let seed = mark + side * (sign * 0.21)
        let airborne = (vy + sqrt(vy * vy + 0.016 * max(0, seed.y))) / 0.008
        let t = min(airborne, fly)
        let lateral = seed + (side * (vx * sign) + axis * dz) * t
        let bounce = smooth(fly - airborne, 0, 5)
        let p = lateral + up * (0.042 + t * (vy - 0.004 * t))
        let size = (0.046 + 0.032 * abs(sin(n))) * heat
        venom(p, size * (1 + 1.1 * bounce), size * (1.37 - bounce), axis, view)
        if t == fly {
          let slip = up * (vy - 0.008 * t) + side * (vx * sign) + axis * dz
          strip(
            [p - slip * 2.8, p - slip * 1.2, p], [.zero, axis * size, .zero],
            C(0.77, 0.23, 1, heat), 2)
        }
      }
    } else if split {
      // Two pressure crescents peel off in opposite directions after the
      // incisors meet. Keep the centre empty between the halves.
      for sign: Float in [-1, 1] {
        let p = mark + side * sign * (0.09 + 1.04 * wave)
        let bend = axis * (0.36 * wave)
        var path = [V]()
        var edge = [V]()
        for j in 0...17 {
          let f = Float(j) / 17
          let turn = (f - 0.5) * 2.77
          let normal = side * (sign * cos(turn)) + up * sin(turn)
          path.append(p + (normal * 0.76 + bend) * wave)
          edge.append((normal - axis * 0.63) * (0.23 * heat * sin(f * .pi)))
        }
        strip(path, edge, C(1, 0.63, 0.064, heat), 1)
        resolveSod(p, side * sign, h * 1.23, 1.03)
      }
      burst(mark, dir, view, h * 1.19, 0.91)
    } else {
      let release = smooth(h, 1, 13)
      for i in 0..<8 {
        let n = Float(i)
        let spin = 0.79 * n - release
        let radial = side * cos(spin) + up * sin(spin)
        let shear = cross(axis, radial)
        let point = mark + radial * (0.21 + 0.94 * release) - axis * (0.53 * release)
        let rear = mark + radial * 0.17 + shear * 0.31
        strip(
          [rear, (point + rear) * 0.5 + shear * 0.22, point],
          [.zero, radial * (release * 0.11), .zero], C(1, 0.43, 0.063, heat), 1)
      }
      burst(mark, dir, view, h * 1.39, 0.84)
    }
  }

  // Two unusually long incisors in bevelled amber sockets. Wind and
  // spring the halves apart, then lock them against the lower jaw.
  private mutating func incisors(
    _ k: Canine, _ center: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let split = 0.26 * k.arch + 0.33 * k.release
    let aim = axis * live
    let rise = up * live
    for sign: Float in [-1, 1] {
      let sideways = side * sign
      let crown = center + sideways * (0.17 + split) + rise * (0.49 + 0.47 * k.arch)
      let length = rise * (0.69 + 0.11 * k.hold)
      let base = crown - aim * 0.12
      // Build an enamel arch around the central pair. The two rims
      // separate first, then the large front teeth slide together.
      let joint = center - aim * 0.53 + sideways * (live * 0.39)
      let high = joint + rise * (0.31 + 0.29 * k.arch)
      let lip = crown + rise * 0.081
      let ridge = sideways * live * 0.082
      let height = rise * 0.13
      let coral = V(0.94, 0.19, 0.041)
      let amber = V(1, 0.63, 0.061)
      let red = V(0.31, 0.019, 0.043)
      knuckleFaces(
        [
          Bevel(joint, ridge * 0.23, height * 0.29, red),
          Bevel(high, ridge, height * 0.81, coral),
          Bevel((high + lip) * 0.5 + height * 0.76, ridge * 1.26, height, amber),
          Bevel(lip, ridge * 1.33, height, red),
        ], view, live)
      let cheek = joint - rise * 0.23
      let chin = center - rise * (0.35 + 0.18 * k.arch)
      knuckleFaces(
        [
          Bevel(joint, ridge * 0.31, height * 0.39, red),
          Bevel(cheek, ridge, height * 0.74, coral),
          Bevel(chin + sideways * (0.29 * live), ridge * 1.31, height * 0.81, amber),
          Bevel(chin, aim * 0.073, height * 0.47, red),
        ], view, live)
      strip([joint, high, lip], [.zero, ridge * 1.51, .zero], C(1, 0.49, 0.036, live), 2)
      let end = crown - length - aim * 0.036
      let left = sideways * (0.144 * live)
      let reach = aim * 0.111
      knuckleFaces(
        [
          Bevel(base + rise * 0.23, left * 0.13, reach * 0.11, V(0.21, 0.021, 0.037)),
          Bevel(base + rise * 0.12, left * 1.19, reach * 1.23, V(0.91, 0.21, 0.022)),
          Bevel(crown, left * 1.08, reach * 1.41, V(1, 0.64, 0.038)),
          Bevel(crown - rise * 0.047, left * 1.02, reach * 1.19, V(0.46, 0.097, 0.017)),
          Bevel((crown + end) * 0.5 + aim * 0.13, left, reach * 0.86, V(1, 0.89, 0.52)),
          Bevel(end, left * 0.93, reach * 0.26, V(1, 1, 0.93)),
          Bevel(end - rise * 0.067, left * 0.67, reach * 0.02, V(1, 0.67, 0.14)),
        ], view, live)
      let jaw = center + sideways * 0.32 - rise * (0.36 + 0.18 * k.arch)
      knuckleFaces(
        [
          Bevel(jaw - rise * 0.13, left, reach, V(0.37, 0.036, 0.016)),
          Bevel(jaw, left * 1.16, reach, V(0.96, 0.49, 0.03)),
          Bevel(jaw + rise * 0.32, left * 0.21, reach * 0.42, V(1, 0.96, 0.71)),
        ], view, live)
      arcLight(end, view, 0.33, C(1, 0.64, 0.037, live))
    }
  }

  // Viper fangs first hang slack at the sides of the jaw, then unfold
  // down the front. A bead at each tip elongates until contact.
  private mutating func needleTeeth(
    _ k: Canine, _ anchor: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let hinge = anchor + up * (0.47 + 0.21 * k.arch)
    let rotate = 0.96 * (1 - k.drive) + 0.17 * k.hold
    let down = (axis * sin(rotate) - up * cos(rotate)) * live
    let normal = (axis * cos(rotate) + up * sin(rotate)) * live
    for sign: Float in [-1, 1] {
      let out = side * sign
      let base = hinge + out * (0.22 + 0.17 * k.arch)
      let end = base + down * 0.79 - normal * 0.09 - out * 0.06
      let mid = base + down * 0.39 + normal * 0.14
      let x = out * (0.11 * live)
      let y = normal * 0.11
      knuckleFaces(
        [
          Bevel(base - down * 0.11, x * 0.39, y * 0.36, V(0.19, 0.009, 0.28)),
          Bevel(base, x * 1.31, y * 1.36, V(0.53, 0.071, 0.84)),
          Bevel(base + down * 0.13, x * 1.13, y * 1.07, V(0.71, 0.39, 1)),
          Bevel(mid, x * 0.83, y * 0.78, V(0.95, 0.87, 1)),
          Bevel((end + mid) * 0.5 + normal * 0.041, x * 0.46, y * 0.51, V(0.77, 0.64, 1)),
          Bevel(end, x * 0.017, y * 0.031, V(1, 1, 1)),
        ], view, live)
      let drip = live * (1 - smooth(k.h, 0, 4))
      let swell = 0.076 + 0.019 * sin(0.19 * k.time + sign * 1.31)
      let bead = end + down * 0.051
      venom(bead, swell * drip, drip * (swell + 0.037), axis, view)
      arcLight(bead, view, 0.29, C(0.83, 0.094, 1, drip))
      let ribbon = [base, mid + y, end]
      strip(ribbon, [.zero, x * 0.46, .zero], C(0.97, 0.17, 0.81, live), 1)
    }
  }

  private mutating func tearingBite(
    _ k: Canine, _ anchor: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let swivel = -0.39 * k.arch + 0.67 * k.hold
    let out = up * cos(swivel) + side * sin(swivel)
    let across = side * cos(swivel) - up * sin(swivel)
    let open = 0.13 + 0.58 * k.arch + 0.33 * k.release
    let clamp = anchor - axis * (0.49 * live)
    // Turn the lower jaw over a fraction later than the upper, so the
    // serrations interlock rather than passing through one another.
    for sign: Float in [-1, 1] {
      let wind = open + (sign < 0 ? 0.09 * k.arch : 0)
      let n = (out * cos(wind) * sign - axis * sin(wind)) * live
      let direction = (axis * cos(wind) + out * (sign * sin(wind))) * live
      for j in 0..<5 {
        let f = Float(j) * 0.5 - 1 + sign * 0.11
        let curve = 0.69 - 0.24 * f * f
        let root = clamp + direction * curve + across * (0.37 * f * live) + n * 0.13
        let end = root - n * (0.29 + 0.13 * abs(f)) + direction * 0.061
        let w = across * (0.082 * live)
        let z = direction * 0.084
        knuckleFaces(
          [
            Bevel(root + n * 0.14, w * 0.87, z * 0.84, V(0.38, 0.014, 0.036)),
            Bevel(root + n * 0.036, w * 1.28, z * 1.26, V(0.91, 0.063, 0.028)),
            Bevel(root, w, z, V(1, 0.61, 0.074)),
            Bevel((root + end) * 0.5 + z * 0.86, w * 0.73, z * 0.91, V(1, 0.93, 0.63)),
            Bevel(end, w * 0.026, z * 0.043, V(1, 1, 0.91)),
          ], view, live)
        if j == 0 || j == 4 {
          let tail = root - direction * 0.76
          strip(
            [tail, (tail + root) * 0.5 + n * 0.23, root], [.zero, n * 0.16, .zero],
            C(1, 0.31, 0.047, live), 1)
          arcLight(end, view, 0.26, C(1, 0.46, 0.018, live))
        }
      }
    }
  }
}
