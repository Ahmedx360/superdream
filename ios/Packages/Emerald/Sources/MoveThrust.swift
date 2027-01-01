import simd

// Encounter gives a multihit move one HP edge. Fit the combination and both
// landings inside the 38 display ticks that follow it. A KO ends on the opener.
private let palms: [Float] = [6, 12, 20]
private let hammer: Float = 8

private func hop(_ t: Float, _ from: Float, _ to: Float) -> Float {
  let u = min(1, max(0, (t - from) / (to - from)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseThrust(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let delta: Pose
    switch move.rawValue {
    case "arm thrust": delta = casting ? palmDrive(h) : palmRecoil(h)
    case "rock smash": delta = casting ? hammerDrive(h) : hammerRecoil(h)
    default: return false
    }
    // Pose deltas are in bind space, +X towards the left hand, +Z forward.
    p.position += V2(forward.y, -forward.x) * delta.position.x + forward * delta.position.y
    p.lift += delta.lift
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.action += delta.action
    p.flash += delta.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.55 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  fileprivate var lastPalm: Float { knockout ? palms[0] : palms[2] }

  // Shuffle in low, cock the near shoulder and rock over the outside foot.
  // From any point in the shuffle, finish the step on the contact clock.
  fileprivate func palmDrive(_ h: Float) -> Pose {
    let t = performanceAge
    let coil = timeline.envelope(.announce, 3, 19, 22, 39)
    let step = smooth(t, 21, 56) * (1 - smooth(t, 214, 262))
    let sway = step * sin((t - 56) * 0.115)
    let jab = smooth(h, 0, palms[0])
    let cross = knockout ? 0 : smooth(h, palms[0] + 1, palms[1])
    let push = knockout ? 0 : smooth(h, palms[1] + 2, palms[2])
    let load = 1 - jab
    let near = jab - cross
    let far = cross - push
    let wind = knockout ? 0 : hop(h, palms[1] + 1, palms[2])
    let r = h - lastPalm
    let stay = 1 - smooth(r, 1, 14)
    let back = hop(r, 1, 14)
    let land = smooth(r, 11, 14) * (1 - smooth(r, 14, 17))
    let twist = (-0.34 * step + 0.15 * coil + 0.084 * sway) * load
    let pivot = 0.51 * near - 0.54 * far + 0.61 * push
    var p = Pose(position: .zero, yaw: twist + pivot * stay - 0.12 * back)
    let slide = (0.94 * step - 0.14 * coil + 0.034 * sway) * load
    // Give the second hand room to accelerate as the first shoulder folds.
    let reset = knockout ? 0 : hop(h, palms[0], palms[1])
    let stride: Float = side > 0 ? 1.21 : 1.14
    p.position.y = (slide + stride * jab + 0.145 * cross + 0.15 * push) * stay
    p.position.y -= 0.094 * reset + 0.14 * wind
    p.position.x = (0.11 * step + 0.053 * sway) * load + 0.11 * back
    p.position.x += (0.065 * near - 0.11 * far + 0.09 * push) * stay
    let sink = (0.21 * coil + 0.12 * step + 0.03 * sway) * load
    p.tilt = 0.52 * sink + (0.15 * near + 0.045 * far + 0.09 * push) * stay
    p.tilt += 0.11 * wind - 0.15 * back + 0.12 * land
    p.action.x = sink + 0.078 * jab * stay + 0.073 * reset + 0.12 * wind + 0.17 * land
    p.action.y = (0.69 * near + 0.81 * far + push) * stay
    p.action.z = 0.063 * pivot * stay - 0.053 * step * load
    // Allow for the sole out to x = ±0.50 and the rear spur at z = -0.26.
    p.lift = 0.51 * abs(p.action.z) + max(0.18 * p.tilt, -0.27 * p.tilt)
    p.lift += 0.095 * hop(t, 21, 56) * load + 0.073 * hop(h, 0, palms[0]) + 0.23 * back
    p.lift += 0.053 * push * stay
    return p.thrustFacing(side)
  }

  fileprivate func palmRecoil(_ h: Float) -> Pose {
    let a = h - palms[0]
    let b = h - palms[1]
    let c = h - lastPalm
    let one = knockout ? 0 : smooth(a, 0, 2) * (1 - smooth(a, 2, 6))
    let two = knockout ? 0 : smooth(b, 0, 2) * (1 - smooth(b, 3, 8))
    let send = smooth(c, 0, 3) * (1 - smooth(c, 4, 10))
    let land = smooth(c, 6, 9) * (1 - smooth(c, 9, 15))
    let drift = knockout ? 0 : 0.14 * smooth(a, 0, 4) + 0.13 * smooth(b, 0, 5)
    let slip = 0.071 * (one - two)
    var p = Pose(position: .zero, yaw: -0.24 * one + 0.29 * two - 0.32 * send)
    p.position.y = -(drift + 0.43 * smooth(c, 0, 7)) * (1 - smooth(c, 9, 17))
    p.position.x = slip + 0.13 * smooth(c, 0, 6) * (1 - smooth(c, 9, 17))
    p.tilt = 0.13 * one - 0.16 * two - 0.32 * send + 0.12 * land
    p.action.x = 0.19 * one + 0.12 * two + 0.14 * send + 0.21 * land
    p.action.z = slip + 0.19 * send
    p.lift = 0.09 * (one + two) + 0.27 * hop(c, 0, 9) + 0.062 * land + 0.12 * hop(c, 9, 17)
    p.flash = 0.23 * one + 0.28 * two + 0.43 * send
    return p.thrustFacing(side)
  }

  // Raise the hammer on the turn, vault over the planted leg, then drive
  // the shoulder down through the blow. Hold the low point for two frames.
  fileprivate func hammerDrive(_ h: Float) -> Pose {
    let t = performanceAge
    let set = timeline.envelope(.announce, 4, 23, 26, 42)
    let step = smooth(t, 24, 62) * (1 - smooth(t, 214, 262))
    let strain = step * sin((t - 61) * 0.094)
    let u = smooth(h, 0, hammer)
    let blow = u * u
    let r = h - hammer
    let stay = 1 - smooth(r, 4, 23)
    let follow = smooth(r, 0, 3) * (1 - smooth(r, 5, 11))
    let vault = hop(h, 0, hammer)
    let back = hop(r, 4, 23)
    let land = smooth(r, 20, 23) * (1 - smooth(r, 23, 29))
    let wind = (0.42 * step - 0.23 * set + 0.047 * strain) * (1 - u)
    var p = Pose(position: .zero, yaw: -wind + 0.94 * u * stay + 0.12 * follow - 0.18 * back)
    let stride = (0.72 * step - 0.15 * set) * (1 - u)
    // Check the shoulder at the apex. Save the last bit of horizontal
    // travel for the drop so the stone clears the defender on the way up.
    p.position.y = stride + 0.98 * u * stay - 0.13 * hop(h, 3, hammer) + 0.086 * follow
    p.position.x = 0.12 * wind + 0.12 * vault + 0.13 * u * stay - 0.13 * back
    p.tilt = -0.44 * wind - 0.15 * vault + 0.24 * blow * stay + 0.09 * follow
    p.tilt += 0.094 * land - 0.13 * back
    p.action.x = (0.21 * set + 0.064 * step) * (1 - u) + 0.16 * blow * stay
    p.action.x += 0.103 * follow + 0.16 * land
    p.action.y = 0.74 * step * (1 - u) + blow * stay
    p.action.z = -0.18 * wind + 0.072 * blow * stay
    // Grovyle's toes reach z = 0.56 in the battle bind.
    p.lift = max(0, 0.34 * abs(p.action.z) + (p.tilt > 0 ? 0.58 : 0.11) * p.tilt)
    p.lift += 0.14 * hop(t, 24, 62) * (1 - u) + 0.35 * vault + 0.23 * back
    return p.thrustFacing(side)
  }

  fileprivate func hammerRecoil(_ h: Float) -> Pose {
    let r = h - hammer
    let crush = smooth(r, 0, 2) * (1 - smooth(r, 4, 9))
    let toss = smooth(r, 3, 7) * (1 - smooth(r, 9, 15))
    let land = smooth(r, 12, 15) * (1 - smooth(r, 16, 23))
    let slide = 0.14 * smooth(r, 0, 3) + 0.44 * smooth(r, 3, 14)
    var p = Pose(position: .zero, yaw: -0.26 * crush - 0.17 * toss + 0.11 * land)
    p.position.y = -slide * (1 - smooth(r, 16, 28))
    p.position.x = 0.14 * smooth(r, 0, 13) * (1 - smooth(r, 16, 27))
    p.tilt = 0.17 * crush - 0.39 * toss + 0.17 * land
    p.lift = 0.088 * crush + 0.29 * hop(r, 4, 15) + 0.081 * land + 0.117 * hop(r, 16, 28)
    p.action.x = 0.31 * crush + 0.22 * land
    p.action.z = 0.13 * crush + 0.18 * toss - 0.053 * land
    p.flash = 0.43 * crush + 0.11 * toss
    return p.thrustFacing(side)
  }
}

extension Pose {
  // Lead with the near hand on both sides of the battle lens.
  fileprivate func thrustFacing(_ side: Float) -> Pose {
    var p = self
    p.position.x *= side
    p.yaw *= side
    p.action.z *= side
    return p
  }

  // Mirror Field.metal's compression, bank, pitch and yaw. BattleInk passes
  // an undeformed local chest and a root that already includes floor bias.
  fileprivate func thrustOffset(_ axis: BattleInk.V, hand: BattleInk.V? = nil) -> BattleInk.V {
    typealias V = BattleInk.V
    let up = V(0, 1, 0)
    var point = up * 0.52
    if let hand {
      let spread = 1 + 0.31 * action.x
      let scaled = hand * V(spread, 1 - action.x, spread)
      point = simd_quatf(angle: action.z, axis: V(0, 0, 1)).act(scaled)
    }
    let lean = simd_quatf(angle: tilt, axis: V(1, 0, 0))
    let v = simd_quatf(angle: yaw, axis: up).act(lean.act(point))
    return cross(up, axis) * (position.x + v.x) + axis * (position.y + v.z) + up * (lift + v.y)
  }
}

extension BattleInk {
  mutating func drawThrust(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "arm thrust":
      if !beat.missed { palmRush(beat, root, target, axis) }
    case "rock smash":
      if !beat.missed { rockSmash(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  private mutating func palmRush(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V
  ) {
    let h = beat.impact
    let last = beat.lastPalm
    guard h < last + 17 else { return }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let base = root - beat.palmDrive(h).thrustOffset(axis, hand: .zero)
    let mark = target - beat.palmRecoil(h).thrustOffset(-axis)
    let brace = hop(beat.performanceAge + max(0, h), 21, 56) * (1 - smooth(h, 0, 6))
    let catchFoot = hop(h, last + 11, last + 17)
    let gold = C(1, 0.42, 0.057, 1)
    var waves = [C.zero, C.zero, C.zero]
    if brace + catchFoot > 0 {
      illuminate(Impact(tint: gold))
      waves[0] = C(root + axis * 0.26, 0.38 * brace)
      waves[1] = C(base - axis * 0.17, 0.47 * catchFoot)
    }
    for (i, stamp) in palms.enumerated() where stamp <= last {
      let start = i == 0 ? 0 : palms[i - 1] + 1
      let dt = h - stamp
      guard h > start || i == 0, dt < 11 else { continue }
      let hand = i == 1 ? beat.side : -beat.side
      let reach: Float = stamp == last ? 1.09 : (i == 0 ? 0.71 : 0.84)
      let rise: Float = i == 0 ? -0.16 : (i == 1 ? 0.08 : 0.33)
      let dir = normalize(axis - flank * (0.29 * hand) + up * rise)
      // Sample the struck rib at each palm's arrival. The second and third
      // catches advance with the skid, but released air stays in world space.
      let chest = mark + beat.palmRecoil(stamp).thrustOffset(-axis)
      let hit = chest - axis * 0.41 + flank * (hand * 0.13) + up * (0.059 + rise * 0.33)
      let prime = i == 0 ? beat.timeline.envelope(.announce, 21, 49, 200, 257) * 0.44 : 0
      let weight = prime + (1 - prime) * smooth(h, start, start + 3)
      if weight > 0 && dt < 6 {
        // The Makuhita hand pivot is (±.532, .712, .304). Sweep from inside
        // the mitt through its striking pad, flattening against the ribs.
        var path = [V]()
        let head = min(stamp, max(start, h))
        let tail = max(start, head - 2.2 * (1 - smooth(dt, 0, 2)))
        for j in 0...12 {
          let f = Float(j) / 12
          let time = tail + (head - tail) * f
          let pad = V(hand * 0.43, 0.69 - 0.056 * f, 0.26 + 0.28 * f)
          let glove = base + beat.palmDrive(time).thrustOffset(axis, hand: pad)
          let contact = smooth(time, start, stamp) * (0.33 + 0.67 * f)
          path.append(glove + (hit - glove) * contact)
        }
        palmFan(path, dir, hand, dt, reach, weight)
      }
      guard dt >= 0 else { continue }
      let pulse = reach * (1 - smooth(dt, 1, 8))
      illuminate(Impact(source: C(hit, dt + 1), impulse: C(dir, pulse * 0.78), tint: gold))
      // The loaded foot shears the grass out to the striking side, then forward.
      let skid = smooth(dt, 0, 10)
      let foot = V(chest.x, 0.035, chest.z) - axis * 0.23
      let bank = flank * (hand * (0.16 + 0.43 * smooth(dt, 0, 6)))
      waves[i] = C(foot + bank + axis * (skid * reach), reach * (1 - smooth(dt, 2, 11)))

      // Two unequal lips of compressed air peel off the heel of the palm.
      let u = min(1, dt / (stamp == last ? 7 : 5))
      guard u < 1 else { continue }
      let across = normalize(cross(up, dir))
      let high = cross(dir, across)
      let spread = u * (2 - u)
      let center = hit + dir * (0.28 * spread - 0.07)
      for side in [hand, -hand] {
        let leading = side == hand
        let radius = 0.15 + spread * reach * (leading ? 0.46 : 0.33)
        var previous: (V, V)?
        for j in 0...10 {
          let f = Float(j) / 10
          let a = (f - 0.5) * (leading ? 2.74 : 1.98) + rise
          let out = across * (side * cos(a)) + high * sin(a)
          let lip = center + out * radius
          let width = (0.052 + 0.046 * reach) * sin(.pi * f) * (1 - u)
          let inner = lip - (out + dir * 0.72) * width
          if let (l, r) = previous {
            quad(l, lip, inner, r, C(1, 0.97, 0.74, 1 - u * u), gold * (1 - u))
          }
          previous = (lip, inner)
        }
      }
    }
    bend(axis, waves[0], waves[1], waves[2])
  }

  // Five curved pressure vanes wrap the mitt. As the heel stops, their tips
  // turn out and slip past the opponent. A hard ivory ridge separates the
  // gold outside of each fold from its lacquer-red underside.
  private mutating func palmFan(
    _ path: [V], _ dir: V, _ hand: Float, _ dt: Float, _ power: Float, _ weight: Float
  ) {
    let across = normalize(cross(V(0, 1, 0), dir))
    let high = cross(dir, across)
    let open = smooth(dt, 0, 5)
    let fade = weight * (1 - smooth(dt, 0, 6))
    let tip = path[path.count - 1]
    let red = C(0.84, 0.066, 0.018, 0.78 * fade)
    let honey = C(1, 0.56, 0.046, 0.93 * fade)
    let shine = C(1, 0.983, 0.74, fade)
    for i in 0..<5 {
      let k = Float(i)
      let twist = 0.24 * sin(4.2 * k)
      var prior: (V, V, V)?
      for (j, sample) in path.enumerated() {
        let f = Float(j) / Float(path.count - 1)
        let a = hand * (k * 1.256637 + 0.86 * f + 0.74 * open + twist * 0.33)
        let out = high * cos(a) + across * sin(a)
        let around = cross(dir, out)
        let belly = sin(.pi * f)
        let flare = power * open * (0.24 + f * 0.21 + twist * 0.5)
        let radius = 0.106 + 0.093 * belly + flare
        let along = 0.12 * (f - 1) + open * power * (0.15 + 0.34 * f + twist)
        var p = sample + (tip - sample) * open + out * radius + dir * along
        let w = fade * (0.066 + 0.018 * open) * sin(2.96 * f)
        p.y = max(0.04 + w, p.y)
        let edge = around * w
        let ridge = p + (out - dir * 0.42) * (0.61 * w)
        if let (lo, mid, hi) = prior {
          quad(lo, p - edge, ridge, mid, red, honey)
          quad(mid, ridge, p + edge, hi, shine, honey)
        }
        prior = (p - edge, ridge, p + edge)
      }
    }
  }

  // Solid, pointed chips with a sunlit facet. Stop a chip at its first
  // turf crossing. Ink reads scene depth but doesn't write its own.
  private mutating func thrustFlake(_ p: V, _ span: V, _ w: Float, _ view: V, _ tint: C) {
    guard w > 0.001, length_squared(span) > 1e-7, p.y > max(abs(span.y), w) + 0.012 else { return }
    let long = normalize(span)
    let a = normalize(cross(long, abs(long.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0)))
    let b = cross(long, a)
    let tip = p + span
    let tail = p - span
    var start = a
    for end in [b, -a, -b, a] {
      let n = (start + end) * 0.7071
      let key = max(0, dot(n, V(-0.57, 0.77, 0.29)))
      let lit = tint + (C(1, 1, 0.85, 1) - tint) * (0.19 + 0.81 * key)
      let l = p + start * w
      let r = p + end * w
      let facing = dot(n, view)
      let slope = dot(long, view) * w * 0.7071 / length(span)
      if facing + slope > 0 { quad(l, r, tip, tip, lit, C(1, 0.94, 0.61, 1)) }
      if facing - slope > 0 { quad(l, r, tail, tail, lit, tint) }
      start = end
    }
  }
}

extension BattleInk {
  private mutating func rockSmash(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let dt = h - hammer
    guard dt < 29 else { return }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let base = root - beat.hammerDrive(h).thrustOffset(axis, hand: .zero)
    let chest = target - beat.hammerRecoil(h).thrustOffset(-axis) + up * 0.52
    let hit = chest - axis * 0.42 + up * 0.053 - flank * (0.079 * beat.side)
    let force = normalize(axis - up * 0.91 + flank * (0.12 * beat.side))
    let amber = C(1, 0.34, 0.038, 1)
    let load = beat.timeline.envelope(.announce, 22, 61, 211, 262)
    let drive = smooth(h, 0, hammer)
    let mass = load + (1 - load) * drive
    guard mass > 0 else { return }

    // Grovyle's outer knuckles sweep from x = ±.80, z = .48. Close the
    // stone around them on the backswing. The fist carries on through the
    // split, but every fragment inherits the frame of the original blow.
    func knuckle(_ time: Float) -> V {
      let hand = V(-0.64 * beat.side, 0.86, 0.48)
      let fist = base + beat.hammerDrive(time).thrustOffset(axis, hand: hand)
      let lock = smooth(time, hammer - 3.5, hammer)
      return fist + (hit - force * 0.17 - fist) * lock
    }
    let stone = knuckle(min(h, hammer))
    let tilt = 0.42 - 1.33 * drive
    let nose = normalize(axis + up * tilt + flank * ((0.42 - 0.30 * drive) * beat.side))
    let rim = normalize(cross(up, nose))
    let high = cross(nose, rim)
    // Flatten against the contact plane before the two banks spring apart.
    let pressure = smooth(dt, -0.9, 0.85)
    let radius = mass * (0.262 + 0.068 * drive + 0.034 * pressure)
    let thickness = radius * (1 - 0.32 * pressure)
    let air = hop(h, 0, hammer + 3)
    let heel = hop(dt, 19, 29)
    let shock = smooth(dt, 0, 3) * (1 - smooth(dt, 6, 23))
    let ground = V(hit.x, 0.032, hit.z)
    let front = ground + axis * (1.63 * smooth(dt, 0, 22))
    illuminate(Impact(tint: amber))
    bend(
      axis, C(front, shock), C(root + axis * 0.24, 0.48 * air),
      C(base - axis * 0.21, 0.48 * heel))
    if dt >= 0 && dt < 25 {
      illuminate(Impact(source: C(hit, dt + 1), impulse: C(force, 1.21), tint: amber))
    }

    // Three sharp planes describe the outside of the descending arc.
    if h > 0 && dt < 5 {
      let end = min(h, hammer)
      let start = max(0, h - 5)
      let arc = (0...11).map { knuckle(start + Float($0) / 11 * (end - start)) }
      let light = hop(h, 0, hammer + 5)
      for lane in -1...1 {
        let s = Float(lane)
        let out = high * cos(s * 1.24) + rim * sin(s * 1.24)
        let w = cross(nose, out)
        var prev: (V, V, V)?
        for (j, point) in arc.enumerated() {
          let f = Float(j) / 11
          let p = point + out * (radius * (1.15 - 0.33 * f))
          let width = radius * sin(f * 2.78) * 0.19
          let fold = p + out * (width * 0.67)
          if let (l, m, r) = prev {
            quad(l, p - w * width, fold, m, C(1, 0.23, 0.06, light * f), C(1, 0.75, 0.22, light))
            quad(m, fold, p + w * width, r, C(1, 1, 0.83, light), C(1, 0.56, 0.08, light * f))
          }
          prev = (p - w * width, fold, p + w * width)
        }
      }
    }
    guard radius > 0.003 else { return }
    // Adjacent wedges share their exact back, shoulder and crown edges.
    // Spall the lower lip first, letting the heavier upper slabs hang back.
    let roll = 0.38 * load + (1.21 - 0.38 * load) * drive
    func seam(_ i: Int) -> (rear: V, lip: V) {
      let k = Float(i % 8)
      let a = roll + k * (.pi / 4) + 0.18 * cos(k * 3.9)
      let radial = (rim * cos(a) + high * sin(a)) * radius
      let back = radial * (0.73 + 0.115 * sin(k * 4.36))
      let edge = radial * (0.94 + 0.15 * cos(k * 4.16))
      let rear = back - nose * (thickness * (0.46 + 0.12 * cos(k * 1.75)))
      let lip = edge + nose * (thickness * (0.14 + 0.15 * sin(k * 2.41)))
      return (rear, lip)
    }
    // Run the fault between opposing seams. Keep each bank together for
    // the first instant, then let the individual plates pitch and skip.
    let fault = normalize(cross(nose, seam(0).lip))
    var pieces = [HammerPiece]()
    for i in 0..<8 {
      let k = Float(i)
      let a = seam(i)
      let b = seam(i + 1)
      let out = normalize(a.lip + b.lip)
      let back = nose * (-0.81 * thickness)
      let points = [back, a.rear, b.rear, a.lip, b.lip, nose * (0.65 * thickness)]
      let bank: Float = i < 4 ? 1 : -1
      let elapsed = max(0, dt - 1.25 - 0.48 * out.y)
      let size = 1 - smooth(elapsed, 16 + 1.85 * sin(k), 25 + 0.95 * cos(k))
      guard size > 0 else { continue }
      let center = points.reduce(V.zero, +) / 6
      let spin = normalize(cross(nose, out) + nose * (0.87 * sin(k * 2.7)))
      let shear = fault * (bank * 0.046)
      let scatter = out * (0.064 + 0.016 * cos(k * 4.7))
      let v = shear + scatter + axis * (0.008 + 0.041 * sin(k * 4.6))
      let start = stone + center
      let vy = v.y + 0.042 + 0.023 * sin(k * 5.48)
      // Solve y(t) = .15, then ease onto the rotated lowest vertex.
      // The short second hop loses most of its spin and horizontal speed.
      let g: Float = 0.0085
      let fall = (vy + sqrt(max(0, vy * vy + 4 * g * (start.y - 0.15)))) / (2 * g)
      let flight = min(fall, elapsed)
      let bounce = min(6, elapsed - flight)
      let travel = flight + 0.39 * bounce * (1 - bounce / 12)
      let rate = (i.isMultiple(of: 2) ? 0.28 : -0.21) + 0.11 * sin(k * 4)
      let turn = simd_quatf(angle: travel * rate * smooth(elapsed, 0, 4), axis: spin)
      let offsets = points.map { turn.act(($0 - center) * size) }
      let floorY = 0.022 - offsets.reduce(Float.zero) { min($0, $1.y) }
      var p = start + v * travel
      let low = start.y + flight * (vy - g * flight)
      p.y = max(floorY, low + (floorY - 0.15) * smooth(flight, fall - 3, fall))
      p.y += 0.078 * hop(bounce, 0, 6)
      pieces.append(
        HammerPiece(center: p, points: offsets.map { p + $0 }, size: size, split: elapsed > 0))
      // The first landing chips the lowest corner. Leave the grit at the
      // landing site as the larger piece skips clear.
      if bounce > 0 && bounce < 6 {
        let foot = start + v * flight
        let u = bounce / 6
        for j in -1...1 {
          let ray = v + flank * (Float(j) * 0.055)
          let rise = hop(bounce, 0, 6) * (0.11 + 0.063 * cos(k + Float(j)))
          let pos = V(foot.x, 0.032 + rise, foot.z) + V(ray.x, 0, ray.z) * (7 * u)
          let span = (ray + up * (0.097 * (1 - 2 * u))) * (0.62 * (1 - u))
          thrustFlake(pos, span, 0.026 * (1 - u), view, C(0.41, 0.21, 0.09, 1))
        }
      }
    }
    // Draw contact shadows first, then the visible stone faces back to front.
    for piece in pieces {
      let p = piece.center
      let depth = max(0, 1 - p.y * 1.22)
      guard depth > 0 else { continue }
      let shade = C(0.088, 0.047, 0.071, 0.59 * piece.size * depth)
      let c = V(p.x, 0.021, p.z)
      let r = radius * piece.size * (0.66 + 0.31 * depth)
      for i in 0..<8 {
        let a = Float(i) * (.pi / 4)
        let b = a + .pi / 4
        quad(c, c, c + V(cos(a), 0, sin(a)) * r, c + V(cos(b), 0, sin(b)) * r, shade, .zero)
      }
    }
    pieces.sort { dot($0.center - $1.center, view) < 0 }
    for piece in pieces {
      hammerFacets(piece, view, dt)
    }
    // A narrow jet exits the opened seam and fans out where it meets
    // the turf. Leave a clear channel between the two banks of sediment.
    guard dt > 1 else { return }
    let floor = stone + force * ((stone.y - ground.y) / -force.y)
    if dt < 9 {
      let tip = smooth(dt, 1, 5)
      let tail = smooth(dt, 3, 9)
      for lane in -1...1 {
        let s = Float(lane)
        let wing = rim * s
        var prior: (V, V)?
        for j in 0...8 {
          let f = Float(j) / 8
          let t = tail + f * (tip - tail)
          let flare = wing * (0.044 * t + 0.31 * t * t)
          let center = stone + (floor - stone) * t + flare
          let width = (lane == 0 ? 0.078 : 0.036) * sin(.pi * f) * (1 - tail)
          let edge = (rim + high * 0.36) * width
          if let (l, r) = prior {
            quad(
              l, center - edge, center + edge, r,
              C(1, 0.52, 0.14, 0.56 * (1 - tail)), C(1, 1, 0.86, 1 - tail))
          }
          prior = (center - edge, center + edge)
        }
      }
    }
    guard dt > 4 && dt < 20 else { return }
    for i in 0..<6 {
      let k = Float(i / 2)
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let u = max(0, (dt - 4 - k) / (11 + k + side))
      guard u > 0 && u < 1 else { continue }
      let ray = normalize(flank * side + axis * (0.83 - 0.62 * k))
      let travel = u * (2 - u)
      let end = floor + ray * ((1.26 - 0.22 * k + 0.1 * side) * travel)
      let base = floor + (end - floor) * u
      let crest = end - ray * (0.16 * travel) + up * (0.13 * hop(u, 0, 1))
      let edge = cross(up, ray) * (0.112 * hop(u, 0, 1))
      let dust = C(0.61, 0.29, 0.105, 0.55 * (1 - u))
      let shade = C(0.17, 0.074, 0.036, 0.32 * (1 - u))
      quad(base, end - edge, crest, base, shade, dust)
      quad(base, end + edge, crest, base, shade, dust)
      let chip = end + up * ((0.21 + 0.09 * k) * hop(u, 0, 1))
      let span = (ray + up * (1 - 2 * u)) * (0.086 * (1 - u))
      thrustFlake(chip, span, 0.045 * (1 - u), view, C(0.36, 0.16, 0.055, 1))
    }
  }

  private struct HammerPiece {
    let center: V
    let points: [V]
    let size: Float
    let split: Bool
  }

  private mutating func hammerFacets(_ piece: HammerPiece, _ view: V, _ dt: Float) {
    let p = piece.points
    let faces = [
      (0, 1, 2), (1, 2, 4), (1, 4, 3), (3, 4, 5),
      (0, 1, 3), (0, 3, 5), (0, 2, 4), (0, 4, 5),
    ]
    let sun = V(-0.57, 0.77, 0.29)
    let heat = 1 - smooth(dt, 2, 12)
    for (i, face) in faces.enumerated() {
      let cut = i >= 4
      if cut && !piece.split { break }
      let a = p[face.0]
      let b = p[face.1]
      let c = p[face.2]
      let area = cross(b - a, c - a)
      guard length_squared(area) > 1e-14 else { continue }
      let n = normalize(dot(area, a - piece.center) < 0 ? -area : area)
      guard dot(n, view) > 0 else { continue }
      let key = max(0, dot(n, sun))
      let slate = V(0.126, 0.099, 0.16) + V(0.49, 0.47, 0.42) * key
      let edge = i == 0 || i == 3 ? V(0.18, 0.14, 0.082) : .zero
      let ochre = V(0.15, 0.061, 0.036) + V(0.49, 0.43, 0.32) * key
      let tint = cut ? ochre + V(0.49, 0.26, 0.07) * heat : slate + edge
      vertices.append(Vertex(position: a, color: C(tint * (cut ? 0.46 : 0.74), 1)))
      vertices.append(Vertex(position: b, color: C(tint * 0.96, 1)))
      vertices.append(Vertex(position: c, color: C(tint * 1.08, 1)))
      if cut {
        // A pale mineral vein crosses both triangles of each freshly
        // exposed face. Keep the kink on their common diagonal.
        let lower = i.isMultiple(of: 2)
        let x = (b - a) * (lower ? 0.39 : 0.56)
        let y = (c - a) * (lower ? 0.56 : 0.74)
        let glint = C(0.95, 0.68 + 0.26 * heat, 0.38 + 0.31 * heat, 0.81)
        let deep = C(tint * 0.43, 1)
        quad(a + x, a + y, a + y * 1.13, a + x * 1.13, glint, deep)
      } else if i != 1 {
        // Each seam belongs to exactly one adjoining plate. The flash
        // races from the nose to the heel before the rock breaks open.
        let origin = i == 0 ? b : c
        let inner = i == 0 ? c : b
        let speed: Float = i == 3 ? 0 : (i == 2 ? 0.36 : 0.73)
        let fire = smooth(dt, speed - 0.6, speed + 0.4) * heat
        let width = 0.057 + 0.082 * fire
        let glint = C(0.97, 0.53, 0.12, 0.81) + C(0.03, 0.46, 0.48, 0.19) * fire
        let rim = C(0.15 + 0.85 * fire, 0.061 + 0.28 * fire, 0.053, 1)
        quad(origin, a, a + (inner - a) * width, origin + (inner - origin) * width, glint, rim)
      }
    }
  }
}
