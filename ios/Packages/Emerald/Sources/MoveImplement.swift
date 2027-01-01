import simd

// Three strikes where the silhouette does most of the storytelling. Keep
// the camera on the club, knuckle or thorns until the body catches up.
private struct Implement {
  let move: BattleBeat.Move
  let sign, t, h, approach, wind, load, cast, stroke, back: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    sign = beat.side
    t = beat.missed ? smooth(beat.age, 0, 89) * 200 : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    let send = smooth(edge, 0, move.contactLead)
    h = edge - move.contactLead
    cast = send
    load = smooth(t, 3, 51) * (1 - smooth(t, 69, 123)) * (1 - send)
    wind = smooth(t, 42, 139) * (1 - send)
    let stride: Float
    switch move {
    case .boneClub: stride = smooth(t, 89, 196)
    case .dizzyPunch: stride = smooth(t, 112, 199)
    default: stride = smooth(t, 134, 200)
    }
    approach = stride + (1 - stride) * send
    stroke = send * (1 - smooth(h, 2, 12))
    back = smooth(h, 7, 26)
  }

  // Set the shoulder before the short contact lead. Release from that pose.
  var cock: Float { smooth(t, 86, 174) * (1 - cast) }
  var drive: Float { smooth(t, 163, 200) * (1 - cast) }

  var attacker: Pose {
    let leap = sin(.pi * approach)
    let hop = 4 * back * (1 - back)
    let follow = sin(.pi * smooth(h, 0, 13))
    let land = sin(.pi * smooth(h, 21, 31))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .boneClub:
      p.position = V2(
        sign * (0.23 * wind - 0.12 * stroke - 0.13 * follow),
        (1.18 * approach + 0.39 * stroke - 0.13 * load) * (1 - back))
      p.tilt = -0.34 * cock + 0.39 * stroke + 0.16 * follow + 0.13 * land
      p.lift = 0.36 * leap + 0.13 * hop
      p.yaw = sign * (0.46 * wind - 0.51 * stroke)
      p.action.z = sign * (0.17 * wind - 0.31 * stroke)
    case .dizzyPunch:
      let weave = sin(2 * .pi * smooth(t, 24, 198)) * wind
      p.position = V2(
        sign * (0.27 * weave - 0.16 * stroke - 0.19 * follow),
        (1.16 * approach + 0.39 * stroke) * (1 - back))
      p.tilt = 0.16 * load - 0.22 * wind + 0.29 * stroke
      p.yaw = sign * (0.54 * wind - 0.62 * stroke - 0.31 * follow)
      p.lift = 0.12 * leap + 0.19 * stroke + 0.13 * follow + 0.21 * hop
      p.action.z = sign * (0.31 * weave - 0.23 * stroke)
    default:
      p.position = V2(
        sign * (-0.24 * cock + 0.11 * stroke + 0.16 * follow),
        (1.19 * approach + 0.39 * stroke - 0.21 * load - 0.18 * cock) * (1 - back))
      p.tilt = 0.16 * load - 0.21 * wind + 0.29 * stroke
      p.yaw = sign * (-0.68 * cock + 0.43 * stroke + 0.31 * follow)
      p.lift = 0.17 * leap + 0.13 * hop
      p.action.z = sign * (-0.19 * wind + 0.21 * stroke)
    }
    p.action.x = 0.21 * load + 0.13 * follow + 0.13 * land
    if move == .dizzyPunch { p.action.x += 0.22 * cock }
    if move == .needleArm { p.action.x += 0.16 * cock }
    return p
  }

  var victim: Pose {
    let hit = smooth(h, 0, 3) * (1 - smooth(h, 5, 12))
    let slide = smooth(h, 2, 12) - smooth(h, 18, 30)
    let lift = sin(.pi * smooth(h, 0, 16))
    let land = sin(.pi * smooth(h, 13, 24))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .boneClub:
      p.position.y = -0.26 * slide
      p.tilt = 0.41 * hit - 0.13 * land
      p.lift = 0.16 * sin(.pi * smooth(h, 6, 19))
      p.yaw = sign * 0.21 * lift
      p.action.x = 0.41 * hit + 0.15 * land
    case .dizzyPunch:
      let wobble = sin((h - 4) * 0.37) * slide * (1 - smooth(h, 10, 30))
      p.position = V2(sign * (0.31 * lift + 0.09 * wobble), -0.34 * slide)
      p.lift = 0.31 * lift + 0.11 * land
      p.tilt = -0.26 * hit + 0.19 * land + 0.14 * wobble
      p.yaw = sign * (0.46 * hit - 0.29 * wobble)
      p.action.z = sign * (0.19 * hit - 0.23 * wobble)
    default:
      p.position = V2(-0.17 * sign * lift, -0.33 * slide)
      p.lift = 0.19 * lift + 0.09 * land
      p.tilt = -0.31 * hit + 0.13 * land
      p.yaw = sign * (-0.37 * hit + 0.16 * land)
      p.action.x = 0.19 * hit + 0.16 * land
      p.action.z = -0.21 * sign * lift
    }
    if h >= 0 { p.flash = 0.31 * (1 - smooth(h, 1, 8)) }
    return p
  }
}

extension BattleBeat {
  func poseImplement(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Implement(self)
    applyStrike(&p, casting ? k.attacker : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func implement(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Implement(beat)
    let h = k.h
    guard h < 30, k.t > 11 || h >= 0 else { return }
    let club = k.move == .boneClub
    let thorn = k.move == .needleArm
    let up = V(0, 1, 0)
    let lateral = cross(axis, up)
    let side = lateral * k.sign
    let d = k.victim
    let spot = target + axis * (d.position.y - 0.41) + lateral * d.position.x - up * d.lift
    let mark = spot + up * (club ? 0.31 : thorn ? 0.01 : 0.19)
    let warm = C(1, 0.46, 0.021, 1)
    let leaf = C(0.44, 1, 0.073, 1)
    let yellow = C(1, 0.89, 0.026, 1)
    let tint = club ? warm : thorn ? leaf : yellow
    let load = smooth(k.t, 11, 97)
    let live = load * (1 - smooth(h, 3, 13))
    if live > 0 {
      let arm = root + up * (0.53 + 0.24 * k.wind) + axis * 0.37
      let hook = sin(.pi * k.cast)
      let follow = sin(.pi * smooth(h, 0, 12))
      let tip: V
      if club {
        // Trace the head's actual swing. Let the handle lead on the way up
        // and the heavy end kick back off the compressed target.
        let drop = smooth(h, 0, 3) - smooth(h, 3, 8)
        let rebound = smooth(h, 3, 9)
        let high = arm + side * 0.39 + up * (0.31 + 0.42 * k.wind + 0.66 * k.cast)
        let start = high - axis * (0.37 * (k.cock + k.cast))
        let finish = mark - up * (0.21 * drop) + (up - axis) * (0.29 * rebound)
        func swing(_ f: Float) -> V {
          let bow = (up * 0.46 + axis * 0.24) * sin(.pi * f)
          return start + (finish - start) * f + bow
        }
        let sweep = k.cast + 0.13 * k.drive
        tip = swing(sweep)
        let reach = 0.21 - 0.61 * k.cock + 0.81 * sweep
        let rise = 1 - 1.32 * sweep - 0.29 * drop + 0.47 * rebound
        let dir = normalize(axis * reach + up * rise - side * 0.39)
        let x = normalize(cross(dir, up))
        baton(tip, dir, x, cross(x, dir), view, live)
        let tail = smooth(h, 0, 6)
        if sweep > 0 && tail < 1 {
          var guide = [V]()
          var width = [V]()
          for j in 0...14 {
            let f = Float(j) / 14
            let along = sweep * (tail + (1 - tail) * f)
            guide.append(swing(along))
            width.append((up * along - axis * (1 - along)) * (0.14 * sin(.pi * f)))
          }
          strip(guide, width, C(1, 0.69, 0.21, sweep * (1 - tail)), 1)
        }
      } else if thorn {
        // Open outside the shoulder, then rake across and pull free.
        let draw = arm - side * (0.42 + 0.32 * k.cock) + up * (0.32 * k.cock)
        let rake = side * (0.33 * follow - 0.17 * hook) - up * (0.18 * follow)
        let pull = smooth(h, 4, 12)
        tip = draw + (mark - draw) * (k.cast + 0.19 * k.drive) + rake - axis * (0.56 * pull)
        let yaw = 0.12 + 0.36 * k.cast + 0.29 * follow
        let n = normalize(axis + up * (0.27 * k.cock - 0.18 * k.cast) + side * yaw)
        spineArm(tip, n, view, live, k.t)
      } else {
        // A single low windmill rolls into a rising hook.
        let roll = 2 * Float.pi * smooth(k.t, 21, 193)
        let draw = arm + side * (0.43 + 0.22 * sin(roll)) - up * (0.24 * cos(roll))
        let lift = up * (0.33 * follow - 0.18 * hook)
        let sweep = side * (0.29 * hook - 0.36 * follow)
        tip = draw + (mark - draw) * (k.cast + 0.16 * k.drive) + lift + sweep
        let aim = normalize(axis + up * (0.13 + 0.26 * k.cast) - side * (0.19 + 0.31 * follow))
        let across = normalize(cross(aim, up))
        let vertical = cross(across, aim)
        let turn = 0.31 * sin(roll) + 1.13 * k.cast + 0.47 * follow
        let x = across * cos(turn) + vertical * sin(turn)
        let y = cross(x, aim)
        let scale = live * (0.96 + 0.18 * k.cast)
        fist(tip, x * scale, y * scale, aim * scale, view, load, live)
        for i in 0..<3 {
          let phi = roll + Float(i) * 2.094
          let spark = tip + (side * cos(phi) + up * sin(phi)) * (0.43 * live)
          meteorStar(spark, view, view, live * 0.11 * (1 - k.cast), phi)
        }
      }
      bend(axis, C(root, live * 0.49), C(tip, k.cast * live))
      illuminate(Impact(tint: tint))
    }
    guard h >= 0 else { return }
    let dir = normalize(
      club ? axis * 0.27 - up : thorn ? axis + side * 0.37 : axis - side * 0.41 + up * 0.21)
    let power: Float = club ? 0.83 : thorn ? 0.94 : 1.01
    let shove = smooth(h, 0, 17)
    let scorch = 1 - smooth(h, 3, club ? 14 : 18)
    let push = mark + axis * (shove * 1.33)
    let edge = side * (shove * 1.09)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, power), tint: tint))
    bend(
      axis, C(push, power * scorch), C(push - edge, scorch * 0.79), C(push + edge, scorch * 0.79))
    arcLight(mark, view, 0.86, C(tint.x, tint.y, tint.z, 1.33 * (1 - smooth(h, 0, 8))))
    if club {
      resolveSod(mark, axis, (h - 2) * 1.19, 0.89)
      resolveSod(mark, -axis, (h - 2) * 1.43, 0.64)
    } else if thorn {
      // A small fan of broken spines carries the rake past the silhouette.
      for i in 0..<7 {
        let n = Float(i)
        let spread = (n - 3) / 3
        let age = h - 0.38 * n
        if age < 0 || scorch <= 0 { continue }
        let fan = side * (0.14 * spread) + axis * (0.12 - 0.06 * abs(spread))
        let velocity = fan + up * (0.09 + 0.044 * cos(n * 2.4))
        let point = mark + velocity * age - up * (0.006 * age * age)
        if point.y < 0.046 { continue }
        let tangent = normalize(velocity - up * (0.012 * age))
        let across = normalize(cross(tangent, up))
        let x = across * (0.063 * scorch)
        let y = cross(tangent, x)
        knuckleFaces(
          [
            Bevel(point - tangent * 0.13, x, y, V(0.071, 0.46, 0.11)),
            Bevel(point, x * 0.76, y * 0.81, V(0.81, 1, 0.18)),
            Bevel(point + tangent * 0.17, x * 0.013, y * 0.013, V(1, 0.95, 0.71)),
          ], view, scorch)
      }
    } else {
      let fade = smooth(h, 0, 5) * (1 - smooth(h, 17, 28))
      let halo = target + up * (0.27 + 0.48 * smooth(h, 0, 11))
      for i in 0..<5 {
        let a = Float(i) * 1.256637 + h * 0.24 - h * h * 0.0025
        let orbit = side * cos(a) + axis * sin(a)
        let star = halo + orbit * (0.17 + 0.48 * smooth(h, 0, 10)) + up * (0.19 * sin(a * 2))
        let swipe = side * sin(a) - axis * cos(a)
        strip(
          [star + swipe * 0.39, star + swipe * 0.16, star], [.zero, up * 0.063, .zero],
          C(1, 0.74, 0.067, fade), 1)
        meteorStar(star, view, view, 0.16 * fade, -a)
      }
    }
    burst(mark, dir, view, h * (thorn ? 1.85 : 1.41), power * (thorn ? 0.58 : 0.77))
  }

  private mutating func baton(_ tip: V, _ axis: V, _ x: V, _ y: V, _ view: V, _ live: Float) {
    // Twin lobes on both ends, with a waist, a narrow gold binding
    // and a strip of reflected light along the polished shaft.
    let base = tip - axis * (1.07 * live)
    let ivory = V(1, 0.89, 0.59)
    let bright = V(1, 0.99, 0.91)
    let shade = V(0.41, 0.19, 0.073)
    let gold = V(1, 0.51, 0.061)
    let u = x * (0.11 * live)
    let v = y * (0.097 * live)
    func ring(_ t: Float, _ r: Float, _ tone: V) -> Bevel {
      Bevel(base + (tip - base) * t, u * r, v * r, tone)
    }
    knuckleFaces(
      [
        ring(0, 0.81, ivory), ring(0.13, 1.19, shade), ring(0.19, 0.93, ivory),
        ring(0.26, 0.81, gold), ring(0.31, 0.81, shade), ring(0.33, 0.93, gold),
        ring(0.37, 0.81, shade), ring(0.61, 0.87, ivory), ring(0.81, 1.37, bright),
        ring(0.96, 1.16, shade), ring(1, 0.84, ivory),
      ], view, live)
    for sign: Float in [-1, 1] {
      for end: Float in [0, 1] {
        let p = base + (tip - base) * end
        let outward = axis * ((2 * end - 1) * live)
        let cheek = p + u * (0.84 * sign)
        let r: Float = end == 1 ? 1.51 : 1.17
        knuckleFaces(
          [
            Bevel(cheek - outward * 0.16, u * 0.61, v * 0.69, shade),
            Bevel(cheek - outward * 0.046, u * r, v * r, ivory),
            Bevel(cheek + outward * 0.057, u * r, v * r, bright),
            Bevel(cheek + outward * 0.13, u * r * 0.63, v * 0.71, ivory),
            Bevel(cheek + outward * 0.16, u * 0.19, v * 0.21, bright),
          ], view, live)
      }
    }
  }

  // Four staggered rows open like bracts. Pale spines sit in cups
  // along the hand and are thrown outward as the stroke lands.
  private mutating func spineArm(_ tip: V, _ dir: V, _ view: V, _ live: Float, _ t: Float) {
    let x = normalize(cross(dir, V(0, 1, 0)))
    let y = cross(x, dir)
    let n = dir * live
    let deep = V(0.029, 0.18, 0.13)
    let lime = V(0.47, 0.81, 0.073)
    let fern = V(0.052, 0.53, 0.19)
    let yellow = V(1, 0.94, 0.31)
    func layer(_ u: Float, _ r: Float, _ hue: V) -> Bevel {
      Bevel(tip - n * u, x * (r * live), y * (r * live), hue)
    }
    knuckleFaces(
      [
        layer(0.79, 0.029, deep), layer(0.67, 0.17, fern), layer(0.53, 0.21, deep),
        layer(0.39, 0.29, fern), layer(0.21, 0.33, lime), layer(0.064, 0.21, fern),
        layer(0, 0.083, yellow),
      ], view, live)
    for ring in 0..<4 {
      let j = Float(ring)
      let deploy = smooth(t, 16 + 19 * j, 79 + 26 * j)
      let along = 0.56 - j * 0.139
      for i in 0..<6 {
        let a = Float(i) * 1.047 + 0.51 * j
        let norm = x * cos(a) + y * sin(a)
        let u = cross(norm, dir) * (0.073 * live)
        let w = n * 0.093
        let base = tip - n * along + norm * (0.18 * live)
        let spike = base + (norm * 0.31 + dir * 0.11) * (deploy * live)
        knuckleFaces(
          [
            Bevel(base, u * 1.21, w * 1.11, deep),
            Bevel((base + spike) * 0.5, u, w, fern),
            Bevel((base + spike) * 0.5 + norm * 0.041, u * 0.81, w * 0.71, lime),
            Bevel(spike, u * 0.023, w * 0.011, yellow),
          ], view, live)
      }
    }
  }
}
