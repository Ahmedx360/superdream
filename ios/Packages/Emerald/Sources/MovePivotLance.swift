import simd

// One controller swing, one blow. Only the preceding confirmed strikes
// choose the foot or firing line. Nothing assumes another swing will come.
private struct PivotKick {
  let low, high: Bool
  let hand, age, h: Float

  init(_ b: BattleBeat) {
    low = b.precedingHits == 0
    high = b.precedingHits >= 2
    hand = low || high ? 1 : -1
    age = b.missed ? b.age * 2 : b.age
    h = b.missed ? -1 : b.impact
  }

  var height: Float { low ? -0.26 : high ? 0.27 : 0 }
  var snap: Float { smooth(h, 0, 3) }
  var approach: Float { smooth(age, 153, 201) * (1 - smooth(age, 211, 254)) }

  func pose(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = h - 3
    if !casting {
      let fold = smooth(t, 0, 3) * (1 - smooth(t, 4, 13))
      let slide = smooth(t, 0, 7) * (1 - smooth(t, 9, 24))
      let catchFoot = smooth(t, 7, 11) * (1 - smooth(t, 12, 19))
      p.position = V2(-hand * 0.08, low ? -0.16 : high ? -0.43 : -0.29) * slide
      p.tilt = (low ? 0.32 : high ? -0.48 : -0.22) * fold + 0.14 * catchFoot
      p.yaw = hand * (low || high ? 0.17 : 0.45) * slide
      p.action.x = 0.21 * fold + 0.14 * catchFoot
      let air = smooth(t, 0, 11)
      p.lift = (high ? 0.31 : 0.06) * 4 * air * (1 - air)
      p.flash = 0.34 * fold
      return p
    }
    // Step outside, plant, then cut under the guard. Reverse the pivot
    // across the ribs on two. On three drive up off the bent support leg.
    let load = smooth(age, 12, 52) * (1 - smooth(age, 54, 91))
    let step = high ? smooth(age, 45, 95) : smooth(age, 50, 112)
    let hook = low || high ? 0 : smooth(age, 101, 163)
    let plant = smooth(age, 92, 122) * (1 - smooth(age, 143, 185))
    let keep = (1 - snap) * (1 - smooth(age, 212, 258))
    let turn = (step + 0.42 * hook - approach * 0.44) * keep
    let kick = snap * (1 - smooth(t, 1, 11))
    let back = smooth(t, 2, high ? 22 : 17)
    let hop = 4 * back * (1 - back)
    let land = smooth(back, 0.73, 1) * (1 - smooth(t, 22, 31))
    let reach = 0.69 * step - 0.12 * load + 0.57 * approach
    p.position.y = reach * keep + (high ? 1.86 : 1.73) * snap * (1 - back)
    p.position.x = hand * (0.19 * turn - 0.14 * hook * approach * keep - 0.11 * kick - 0.09 * hop)
    p.yaw = hand * (0.56 * turn - (low || high ? 0.46 : 0.83) * kick)
    let bound: Float = high ? 0.07 : low ? 0.12 : 0.19
    p.lift = (bound * 4 * step * (1 - step) + (high ? 0.29 : 0.04) * approach) * keep
    p.lift += (high ? 0.48 : low ? 0.05 : 0.16) * snap * (1 - back) + 0.15 * hop
    p.tilt = (0.21 * load + 0.18 * plant) * keep - (low ? 0.19 : 0.49) * kick + 0.16 * land
    p.action.x = (0.17 * load + (high ? 0.32 : 0.17) * plant) * keep + 0.19 * land
    p.action.y = 0.31 * approach * keep + (high ? 0.92 : 0.63) * kick
    p.action.z = hand * (0.21 * turn - 0.33 * kick)
    return p
  }
}

private struct SpearCast {
  let bank, elevation, age, h: Float

  init(_ b: BattleBeat) {
    // Alternate shoulders and change the pitch of each successive cast.
    switch b.precedingHits {
    case 0: (bank, elevation) = (1, 0.47)
    case 1: (bank, elevation) = (-1, -0.18)
    case 2: (bank, elevation) = (0.35, 0.86)
    case 3: (bank, elevation) = (-0.68, 0.32)
    default: (bank, elevation) = (0, -0.29)
    }
    age = b.missed ? b.age * 2 : b.age
    h = b.missed ? -1 : b.impact
  }

  var held: Float { 1 - smooth(age, 211, 250) }
  var release: Float { smooth(age, 131, 160) }
  var crossing: Float { smooth(h, 0, 4) }
  var flight: Float {
    let u = min(1, max(0, (age - 153) / 47))
    let sailed = 0.81 * u * u
    return sailed + (1 - sailed) * crossing
  }

  func pose(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = h - 4
    if casting {
      let draw = smooth(age, 17, 120) * (1 - release) * (1 - crossing)
      let thrust = (release * (1 - crossing) + crossing) * (1 - smooth(t, 0, 13))
      let check = smooth(age, 160, 186) * (1 - smooth(h, 0, 15))
      p.position = V2(bank * 0.11 * draw, -0.17 * draw + 0.22 * thrust - 0.15 * check) * held
      p.yaw = bank * (0.42 * draw - 0.26 * thrust + 0.17 * check) * held
      p.tilt = (-0.21 * draw + 0.32 * thrust - 0.22 * check) * held
      p.action.x = 0.19 * draw + 0.09 * check * held
      p.action.y = 0.57 * thrust * held
      p.action.z = elevation * (draw - 0.32 * thrust) * held
    } else {
      let sting = smooth(t, 0, 2) * (1 - smooth(t, 3, 10))
      let skid = smooth(t, 0, 6) * (1 - smooth(t, 7, 22))
      p.position = V2(bank * 0.07, -0.24) * skid
      p.yaw = bank * 0.28 * sting
      p.tilt = -0.26 * sting + 0.17 * elevation * skid
      p.action.x = 0.18 * skid
      p.flash = 0.29 * sting
    }
    return p
  }
}

extension BattleBeat {
  func posePivotKick(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = PivotKick(self)
    applyStrike(&p, cue.pose(casting), forward, casting, cue.h)
  }

  func poseSpearCast(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = SpearCast(self)
    applyStrike(&p, cue.pose(casting), forward, casting, cue.h)
  }
}

extension BattleInk {
  mutating func pivotKickInk(_ beat: BattleBeat, _ target: V, _ axis: V, _ view: V) {
    let k = PivotKick(beat)
    let t = k.h - 3
    guard t < 14 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up) * k.hand
    let toe = target - axis * 0.34 + up * k.height + view * 0.12
    // A narrow scythe of air follows the foot. The trailing end catches
    // up after the stop instead of fading an entire arc in place.
    let sweep = k.approach * (1 - k.snap) * 0.57 + k.snap
    let close = smooth(t, 0, 7)
    if sweep > 0.01, close < 1 {
      var points = [V]()
      var widths = [V]()
      for i in 0...9 {
        let u = Float(i) / 9
        let r = (1 - u) * min(0.73, sweep) * (1 - close) + (1 - sweep)
        let swing = sin(r * 2.6)
        var point = toe - axis * (1.14 * r)
        point += across * ((k.high ? 0.23 : 0.49) * swing)
        point -= up * (k.high ? 0.57 * r : 0.086 * swing)
        points.append(point)
        let normal = k.high ? normalize(across + up * 0.45) : up
        widths.append(normal * (0.079 * sin(2.8 * u) * sweep))
      }
      strip(points, widths, C(1, 0.79, 0.43, 0.84 * (1 - close)), 1)
    }
    guard t >= 0 else { return }
    let force: Float = k.high ? 0.82 : k.low ? 0.42 : 0.59
    let push = normalize(axis + up * (k.high ? 0.71 : 0) - across * 0.32)
    illuminate(Impact(source: C(toe, t + 1), impulse: C(push, force), tint: C(1, 0.51, 0.12, 1)))
    if k.low {
      let skid = toe + push * (0.062 * t)
      bend(push, C(skid.x, 0.06, skid.z, 0.64 * (1 - smooth(t, 1, 14))))
    }
  }

  // Four faces meet at the long point, four at the short broken butt.
  private mutating func lanceCrystal(_ tip: V, _ dir: V, _ size: Float, _ roll: Float) {
    let edge = normalize(cross(dir, V(0, 1, 0)))
    let ridge = (edge * cos(roll) + cross(dir, edge) * sin(roll)) * size
    let wing = cross(dir, ridge)
    let hub = tip - dir * (5.4 * size)
    let tail = hub - dir * (1.7 * size)
    let corners = [hub + ridge, hub + wing, hub - ridge, hub - wing]
    let white = C(0.94, 1, 1, 1)
    let blue = C(0.12, 0.49, 0.81, 0.93)
    for i in 0..<4 {
      let a = corners[i]
      let b = corners[(i + 1) % 4]
      let shade = i == 0 ? white : i == 2 ? blue : C(0.42, 0.87, 1, 0.97)
      vertices.append(contentsOf: [
        Vertex(position: tip, color: white), Vertex(position: a, color: shade),
        Vertex(position: b, color: shade), Vertex(position: tail, color: blue),
        Vertex(position: b, color: shade), Vertex(position: a, color: blue),
      ])
    }
  }

  mutating func spearCastInk(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let s = SpearCast(beat)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let mark = target - axis * 0.29 + view * 0.11 - up * (0.16 * s.elevation)
    let t = s.h - 4
    guard t < 18 else { return }
    if t < 0 {
      let grown = smooth(s.age, 37, 128) * s.held
      let size = grown + (1 - grown) * s.crossing
      guard size > 0.002 else { return }
      let shoulder = root + across * (0.43 * s.bank)
      let aim = shoulder + up * (0.63 + s.elevation + 0.16 * (1 - s.release))
      let start = aim + axis * (0.31 + 0.43 * size)
      let tip = start + (mark - start) * s.flight
      let dir = normalize(mark - start + up * (0.89 * (1 - s.release) * (1 - s.crossing)))
      lanceCrystal(tip, dir, 0.105 * size, 0.023 * beat.running + 2 * s.flight)
      if s.flight > 0.02 {
        let tail = tip - dir * (0.63 * size)
        strip(
          [tail - dir * (0.66 * s.flight), tail], [.zero, up * 0.042],
          C(0.58, 0.93, 1, 0.61 * size), 1)
      }
      return
    }

    illuminate(Impact(source: C(mark, t + 1), impulse: C(axis, 0.43), tint: C(0.4, 0.86, 1, 1)))
    // Fracture back along the shaft. Chips stop at the turf.
    for i in -1...1 {
      let n = Float(i)
      let delta = across * (0.041 * n) - axis * (0.02 + 0.017 * abs(n))
      var chip = mark + delta * t
      chip.y += (0.086 + 0.026 * n - 0.009 * t) * t
      guard chip.y > 0.12 else { continue }
      let spin = n + 0.41 * t
      let dir = normalize(across * cos(spin) + up * sin(spin) - axis * 0.38)
      let size = 0.037 * smooth(chip.y, 0.12, 0.32) * (1 - smooth(t, 8, 18))
      lanceCrystal(chip, dir, size, spin)
    }
  }
}
