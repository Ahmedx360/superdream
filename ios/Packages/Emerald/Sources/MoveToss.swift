import simd

private struct Toss {
  let move: BattleBeat.Move
  let t, h, clock, load, run, set, cast, release, back, sign: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    t = beat.missed ? 200 * smooth(beat.age, 0, 86) : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    h = edge - move.contactLead
    sign = beat.side
    clock = beat.running
    let send = smooth(edge, 0, move.contactLead)
    let dash = smooth(t, 98, 181)
    run = dash + (1 - dash) * send
    load = smooth(t, 4, 61) * (1 - smooth(t, 66, 128)) * (1 - send)
    set = smooth(t, 64, 146) * (1 - send)
    cast = send
    release = send * (1 - smooth(h, 4, 14))
    back = smooth(h, move == .slam ? 9 : 15, 29)
  }

  var striker: Pose {
    var p = Pose(position: .zero, yaw: 0)
    let step = sin(.pi * run)
    let land = sin(.pi * smooth(h, 21, 30))
    let rise = 4 * back * (1 - back)
    switch move {
    case .slam:
      let riseArc = 0.79 * step + 0.53 * set
      let slam = sin(.pi * smooth(h, 0, 8))
      p.position = V2(
        sign * (-0.17 * step + 0.12 * release),
        (1.21 * run + 0.36 * release - 0.13 * load) * (1 - back))
      p.tilt = 0.19 * load - 0.21 * set + 0.39 * release + 0.16 * land
      p.lift = riseArc + 0.23 * slam + 0.19 * rise
      p.yaw = sign * (0.43 * set - 0.44 * release)
      p.action.z = sign * (0.17 * step - 0.23 * release)
    case .submission:
      // Shift onto the outside leg, then turn both bodies together.
      let grapple = smooth(h, 1, 16)
      let hold = sin(.pi * grapple)
      let lock = sin(.pi * smooth(h, 8, 21))
      p.position.x = sign * (0.21 * set - 0.34 * hold - 0.11 * release)
      p.position.y = (1.28 * run + 0.29 * release + 0.17 * lock - 0.19 * load) * (1 - back)
      p.lift = 0.14 * step + 0.39 * hold + 0.19 * rise
      p.yaw = sign * (0.34 * set - 0.39 * release - 0.89 * hold + 0.41 * lock)
      p.tilt = 0.17 * load + 0.21 * set - 0.31 * hold + 0.49 * lock
      p.action.z = sign * (-0.21 * hold + 0.29 * lock)
    default:
      let throwUp = sin(.pi * smooth(h, 0, 12))
      let sweep = sin(.pi * smooth(h, 8, 21))
      p.position.x = sign * (-0.23 * step + 0.16 * release - 0.33 * throwUp)
      p.position.y = (1.11 * run + 0.46 * release - 0.21 * load) * (1 - back)
      p.lift = 0.18 * step + 0.67 * throwUp + 0.27 * sweep + 0.16 * rise
      p.tilt = 0.19 * load + 0.24 * set - 0.53 * throwUp + 0.39 * sweep
      p.yaw = sign * (0.18 * set + 0.49 * release - 0.59 * sweep)
      p.action.y = 0.41 * throwUp
      p.action.z = sign * (-0.29 * throwUp + 0.21 * sweep)
    }
    p.action.x = 0.27 * load + 0.13 * release + 0.21 * land
    return p
  }

  var target: Pose {
    let hold = smooth(h, 0, 3) * (1 - smooth(h, 4, 11))
    let land = sin(.pi * smooth(h, 13, 22))
    let home = smooth(h, 20, 30)
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .slam:
      let lift = sin(.pi * smooth(h, 4, 17))
      p.position.y = -0.37 * (smooth(h, 3, 12) - home)
      p.lift = 0.23 * lift + 0.11 * land
      p.tilt = 0.33 * hold - 0.19 * lift + 0.17 * land
      p.action.x = 0.39 * hold + 0.19 * land
    case .submission:
      let arc = sin(.pi * smooth(h, 0, 13))
      let twist = sin(.pi * smooth(h, 4, 17))
      let rebound = sin(.pi * smooth(h, 14, 24))
      p.position.x = sign * (-0.47 * arc + 0.21 * twist)
      p.position.y = 0.36 * arc - 0.41 * (smooth(h, 7, 15) - home)
      p.lift = 0.49 * arc + 0.16 * rebound
      p.tilt = 0.33 * hold - 0.42 * twist
      p.yaw = sign * (-1.19 * arc + 0.51 * twist)
      p.action.x = 0.21 * hold + 0.29 * land
      p.action.z = sign * (0.19 * hold - 0.39 * twist)
    default:
      // The opponent crosses the shoulder along a parabolic flight.
      // Keep the feet clear as the stance turns over, and tip forward
      // into the bounce only after the feet have met the ground.
      let u = smooth(h, 0, 16)
      let flight = 4 * u * (1 - u)
      let fall = sin(.pi * smooth(h, 8, 17))
      let rebound = sin(.pi * smooth(h, 16, 26))
      p.position.x = sign * (0.43 * flight - 0.22 * fall)
      p.position.y = 0.29 * flight - 0.46 * (smooth(h, 9, 17) - home)
      p.lift = 1.53 * flight + 0.27 * rebound
      p.yaw = sign * (2 * .pi * u)
      p.tilt = -0.37 * flight + 0.73 * fall - 0.13 * rebound
      p.action.x = 0.13 * hold + 0.29 * land
      p.action.z = sign * (0.43 * flight - 0.41 * fall)
    }
    if h >= 0 { p.flash = 0.28 * (1 - smooth(h, 1, 7)) }
    return p
  }
}

extension BattleBeat {
  func poseToss(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Toss(self)
    applyStrike(&p, casting ? k.striker : k.target, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func toss(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Toss(beat)
    let h = k.h
    guard h < 31, k.t > 11 || h >= 0 else { return }
    let lateral = cross(axis, V(0, 1, 0))
    let side = lateral * k.sign
    let up = V(0, 1, 0)
    let v = k.target
    let mark = target + axis * v.position.y + lateral * v.position.x - up * v.lift
    let mass = k.move == .seismicToss
    let slam = k.move == .slam
    let gold = C(1, 0.59, 0.029, 1)
    let red = C(1, 0.21, 0.041, 1)
    let tint = mass ? gold : red
    let clock = mass ? h - 16 : slam ? h : h - 13
    let gather = smooth(k.t, 11, 119)
    let live = gather * (1 - smooth(clock, 0, 7))
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, live * 0.69), C(target, k.cast * live * 0.67))
      if slam {
        // First show the takeoff, then the plunge. The trails close in
        // around the shoulder and meet at the floor below the target.
        let center = root + up * 0.53 + axis * 0.31
        let angle = smooth(k.t, 54, 184)
        let cap = mark - axis * 0.39
        let focus = center + (cap - center) * k.cast
        for i in 0..<5 {
          let a = Float(i) * 1.256637 + k.clock * 0.061
          let radial = side * sin(a) + axis * cos(a)
          let base = focus + radial * (0.39 - 0.26 * k.cast)
          let end =
            base + radial * 0.36 + up * (0.37 + 0.54 * angle + 0.69 * k.cast) - axis
            * (0.33 + 0.23 * angle)
          let wide = (radial + axis * 0.37) * 0.16
          var path = [V]()
          var width = [V]()
          for j in 0...14 {
            let f = Float(j) / 14
            path.append(end + (base - end) * f + radial * (1.08 * f * (1 - f)))
            width.append(wide * sin(f * .pi))
          }
          strip(path, width, C(1, 0.51, 0.029, live), 1)
        }
        arcLight(focus, view, 0.63, C(1, 0.47, 0.043, live))
      } else if mass {
        meridians(k, root, target, side, axis, view, live)
      } else {
        // The leading and trailing ends of a sash stay at opposite
        // hips as it winds once around the pair during the throw.
        let cast = root + up * 0.53
        let slide = smooth(h, 0, 13)
        let seize = 0.33 * k.run + 0.67 * k.cast
        let hub = cast + (target - cast) * seize * 0.54
        for sign: Float in [-1, 1] {
          let wrap = sign * 1.57 + 4.93 * slide + 0.021 * k.clock
          var points = [V]()
          var widths = [V]()
          for i in 0...26 {
            let f = Float(i) / 26
            let angle = wrap + f * 4.03
            let n = side * cos(angle) + axis * sin(angle)
            let locus = hub + n * (0.66 + 0.27 * seize + 0.11 * f)
            let height = sign * (f - 0.5) * 0.81 + 0.19 * sin(.pi * f)
            points.append(locus + up * height)
            widths.append((up + 0.39 * n) * (0.16 * sin(.pi * f)))
          }
          strip(points, widths, sign < 0 ? C(1, 0.31, 0.031, live) : C(0.22, 0.49, 1, live), 1)
          strip(points, widths.map { $0 * 0.24 }, C(1, 0.84, 0.24, live), 2)
        }
      }
    }
    guard h >= 0 else { return }
    if clock < 0 {
      let launch = normalize(axis * 0.47 + up)
      let grip = mark - axis * 0.39
      illuminate(Impact(source: C(grip, h + 1), impulse: C(launch, 0.84), tint: tint))
      arcLight(grip, view, 0.81, C(1, 0.47, 0.12, 1 - smooth(h, 0, 7)))
      resolveSod(grip, axis, h * 1.14, 0.79)
      return
    }
    let center = V(mark.x, 0.061, mark.z) + axis * (slam ? -0.19 : 0.44)
    let dir = normalize(axis * 0.29 - up)
    let depth: Float = mass ? 1.47 : slam ? 0.97 : 1.16
    let age = clock * (mass ? 1.51 : slam ? 1.02 : 1.31)
    let fade = 1 - smooth(age, 8, 21)
    let pulse = smooth(age, 0, 20)
    let crest = center + axis * (1.24 * pulse)
    let edge = side * (1.33 * pulse)
    illuminate(Impact(source: C(center, clock + 1), impulse: C(dir, depth * fade), tint: tint))
    bend(axis, C(crest, fade * depth), C(crest - edge, fade), C(crest + edge, fade))
    resolveSod(center, axis, age, depth)
    resolveSod(center, -axis, age * 1.09, depth * 0.71)
    arcLight(center + up * 0.19, view, depth, C(1, 0.61, 0.057, 1.37 * (1 - pulse)))
    for i in 0..<(mass ? 13 : 9) where fade > 0 {
      let n = Float(i)
      let theta = n * 2.39996
      let ray = axis * cos(theta) + side * sin(theta)
      let across = cross(ray, up)
      let height = sin(.pi * pulse) * depth * (0.34 + 0.21 * cos(n * 4.38))
      let radius = (0.43 + 1.17 * pulse) * (0.91 + 0.11 * sin(theta))
      let root = center + ray * radius
      let peak = root + up * height - ray * (0.39 * pulse)
      let width = across * (0.11 + 0.13 * pulse)
      let reach = ray * 0.14
      if mass {
        knuckleFaces(
          [
            Bevel(root, width, reach, V(0.16, 0.023, 0.011)),
            Bevel((root + peak) * 0.5, width * 0.81, reach * 1.14, V(0.49, 0.13, 0.017)),
            Bevel(peak, width * 0.69, reach * 0.84, V(0.89, 0.39, 0.047)),
            Bevel(peak + up * 0.071, width * 0.19, reach * 0.17, V(1, 0.93, 0.34)),
          ], view, fade)
      }
      strip(
        [center, peak, root + ray * 0.41], [.zero, width * 0.61, .zero], C(1, 0.51, 0.021, fade), 2)
    }
  }

  // Wrapped around the opponent, the rising wisps form a small rotating
  // globe. A tilted equator and two meridians break apart on the descent.
  private mutating func meridians(
    _ k: Toss, _ root: V, _ target: V, _ side: V, _ axis: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let hold = smooth(k.t, 41, 147)
    let toss = smooth(k.h, 0, 8)
    let fall = smooth(k.h, 8, 16)
    let radius = (0.41 + 0.36 * hold + 0.24 * toss + 0.41 * fall) * live
    let origin = root + up * 0.61 + axis * 0.49
    let at = origin + (target - origin) * (0.29 * hold + 0.71 * k.cast)
    let polar = normalize(up + side * 0.44 + axis * 0.16)
    let across = normalize(cross(axis, polar))
    let deep = cross(polar, across)
    let clock = k.clock * 0.031 + toss * 1.41 + fall * 0.71
    for i in 0..<3 {
      let yaw = clock + Float(i) * 1.57
      let n = across * cos(yaw) + deep * sin(yaw)
      let m = i == 2 ? cross(n, polar) : polar
      let normal = cross(n, m)
      for j in 0..<3 {
        let start = Float(j) * 2.094 + 0.23 * clock
        var path = [V]()
        var width = [V]()
        for ix in 0...18 {
          let f = Float(ix) / 18
          let angle = start + f * (2.04 - 0.83 * fall)
          let radial = n * cos(angle) + m * sin(angle)
          let fragment = normal * (0.31 * fall * Float(j - 1))
          let p = at + radial * radius + fragment
          path.append(p)
          let span: Float = i == 2 ? 0.116 : 0.065
          width.append((normal + radial * 0.53) * (sin(.pi * f) * span))
        }
        let alpha = live * (1 - fall)
        strip(path, width, i == 2 ? C(1, 0.61, 0.061, alpha) : C(0.12, 0.59, 1, alpha), 1)
        let head = path[path.count - 1]
        arcLight(head, view, 0.31, C(1, 0.84, 0.39, alpha))
      }
    }
    let power = sin(.pi * smooth(k.h, 3, 17))
    if power > 0.001 {
      for i in 0..<8 {
        let s = Float(i) * 0.785398 + clock
        let direction = side * sin(s) + axis * cos(s)
        let p = at + direction * 0.61
        let trail = p + up * (0.47 + 0.79 * toss) + direction * 0.33
        strip(
          [p, (p + trail) * 0.5 + direction * 0.16, trail], [.zero, direction * 0.14, .zero],
          C(1, 0.47, 0.039, power), 1)
      }
    }
  }
}
