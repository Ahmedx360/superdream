import simd

// Both attacks stop short of the other mark. If the script reports damage
// during the wind-up, spend a few more display ticks crossing the lane.
private struct CycloneClock {
  let age, hit, hold, touch: Float
  var time: Float { age + max(0, hit) }
  var strike: Float { hit - touch }

  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    hold = 1 - smooth(age, 218, 263)
    touch = 8 - (4 * smooth(age, 44, 113) * hold).rounded()
  }
}

private let swiftBeats: [Float] = [0, 2, 5, 7, 11]

private func cycloneArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseCyclone(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let wind = move.rawValue == "twister"
    guard wind || move.rawValue == "swift" else { return false }
    let clock = CycloneClock(self)
    let cue = MoveTimeline(age: clock.age, hit: clock.hit)
    let t = clock.age
    let h = clock.hit
    let r = clock.strike
    let hand = casting ? side : -side
    let flank = V2(forward.y, -forward.x) * hand
    var pitch: Float
    var bank: Float
    if casting {
      let ready = clock.hold * (1 - smooth(h, 0, clock.touch + 3))
      if wind {
        // Match the long intake and 43...65 throat extension of the
        // ranged flight rig. Follow the outside wing around on one foot.
        let dip = cue.envelope(.announce, 3, 18, 19, 37) * ready
        let coil = cue.envelope(.announce, 13, 39, 42, 60) * ready
        let turn = cue.envelope(.announce, 42, 65, 67, 94) * ready
        let drive = smooth(t, 52, 87) * ready
        let pull = drive * sin((t - 87) * 0.114)
        let whip = cue.envelope(.hit, 0, clock.touch, clock.touch + 2, 19)
        let check = cue.envelope(.hit, 10, 18, 19, 31)
        let step = cycloneArc(h, 12, 30)
        let plant = cue.envelope(.hit, 27, 30, 31, 37)
        let reach = 0.24 * turn + 0.19 * drive - 0.16 * coil + 0.32 * whip - 0.06 * check
        p.position += forward * reach + flank * (0.10 * turn - 0.087 * coil - 0.074 * step)
        p.yaw += hand * (0.58 * turn - 0.78 * coil + 0.11 * pull + 0.39 * whip - 0.18 * check)
        pitch = 0.14 * dip - 0.21 * coil + 0.23 * turn + 0.081 * drive + 0.19 * whip - 0.11 * check
        bank = 0.15 * coil - 0.19 * turn + 0.056 * pull - 0.11 * whip + 0.068 * check
        p.lift += 0.19 * cycloneArc(t, 40, 73) * ready + 0.116 * step
        p.action.x += 0.21 * dip + 0.13 * turn + 0.16 * whip + 0.14 * plant
        p.action.y += 0.56 * turn + 0.31 * drive + 0.69 * whip
      } else {
        // Cock the shoulder under the growing fan, skip forward, then
        // direct the two pairs and the heavier last star with three flicks.
        let load = cue.envelope(.announce, 5, 41, 47, 69) * ready
        let skip = cycloneArc(t, 48, 83) * ready
        let send = cue.envelope(.announce, 59, 83, 86, 105) * ready
        let aim = smooth(t, 76, 104) * ready
        let breathe = sin(t * 0.14) * aim
        let first = cue.envelope(.hit, 0, clock.touch, clock.touch, clock.touch + 5)
        let second = cue.envelope(
          .hit, clock.touch, clock.touch + 5, clock.touch + 6, clock.touch + 10)
        let last = smooth(r, 6, 11) * (1 - smooth(r, 12, 21))
        let flick = first - second + 1.24 * last
        let brace = smooth(h, 0, clock.touch) * (1 - smooth(r, 11, 25))
        let step = cycloneArc(r, 13, 25)
        let plant = smooth(r, 22, 25) * (1 - smooth(r, 25, 29))
        let reach = -0.124 * load + 0.18 * send + 0.15 * aim + 0.21 * brace - 0.094 * last
        p.position += forward * reach + flank * (0.087 * skip + 0.049 * flick - 0.052 * step)
        p.yaw += hand * (-0.47 * load + 0.46 * send + 0.075 * breathe + 0.24 * flick)
        pitch = 0.18 * load - 0.21 * skip + 0.17 * send + 0.064 * aim + 0.12 * brace - 0.19 * last
        bank = 0.084 * load - 0.16 * skip - 0.103 * flick
        p.lift += 0.22 * skip + 0.101 * step
        p.action.x += 0.23 * load + 0.13 * send + 0.092 * abs(flick) + 0.14 * plant
        p.action.y += 0.44 * skip + 0.28 * aim + 0.52 * brace
      }
    } else {
      guard r >= 0 else { return true }
      if wind {
        // The toe pulls the feet in first. Roll around the moving axis,
        // fall on the far foot, then take a shorter hop back to the mark.
        let pinch = smooth(r, 0, 2) * (1 - smooth(r, 3, 7))
        let ride = min(1, max(0, (r - 2) / 18))
        let arc = 4 * ride * (1 - ride)
        let turn = ride * 5.32 - 0.91
        let swing = arc * sin(turn)
        let skid = smooth(r, 4, 18) * (1 - smooth(r, 21, 29))
        let land = smooth(r, 17, 20) * (1 - smooth(r, 21, 26))
        let hop = cycloneArc(r, 21, 29)
        let reach = 0.106 * pinch + 0.17 * arc * cos(turn) - 0.45 * skid
        // The defender faces back down the lane. Carry the turn in the
        // same world direction as the wind, then counterstep on landing.
        p.position += forward * reach - flank * (0.245 * swing - 0.087 * hop)
        p.yaw += side * (0.94 * arc + 0.34 * swing - 0.24 * hop)
        pitch = 0.11 * pinch - 0.31 * arc + 0.16 * land - 0.09 * hop
        bank = -0.34 * swing + 0.14 * land
        p.action.x += 0.24 * pinch + 0.29 * land
        p.lift += 0.48 * arc + 0.105 * hop
        p.flash += 0.36 * pinch
      } else {
        func check(_ i: Int) -> Float {
          let t = r - swiftBeats[i]
          return smooth(t, 0, 2) * (1 - smooth(t, 2, 5))
        }
        let nearHigh = check(0)
        let farLow = check(1)
        let farHigh = check(2)
        let nearLow = check(3)
        let high = nearHigh + farHigh
        let low = farLow + nearLow
        let twist = nearHigh - farLow - farHigh + nearLow
        let back = r - swiftBeats[4]
        let knock = smooth(back, 0, 3) * (1 - smooth(back, 4, 10))
        let step = 0.086 * smooth(r, 0, 4) + 0.083 * smooth(r, 5, 9) + 0.26 * smooth(back, 0, 8)
        let land = smooth(back, 8, 11) * (1 - smooth(back, 11, 16))
        let hop = cycloneArc(back, 11, 18)
        p.position -= forward * (step * (1 - smooth(back, 10, 18)))
        p.position += flank * (0.063 * twist - 0.089 * knock + 0.044 * hop)
        p.yaw += side * (0.22 * twist + 0.34 * knock - 0.11 * hop)
        pitch = -0.13 * high + 0.071 * low - 0.24 * knock + 0.146 * land
        bank = -0.114 * twist + 0.19 * knock
        p.action.x += 0.113 * (high + low) + 0.18 * knock + 0.22 * land
        p.lift += 0.17 * cycloneArc(back, 0, 11) + 0.079 * hop
        p.flash += 0.16 * (high + low) + 0.36 * knock
      }
      if knockout {
        p.flash += smooth(h, 32, 61)
        p.lift += 0.57 * smooth(h, 33, 78)
        p.scale *= 1 - smooth(h, 50, 78)
      }
    }
    p.tilt += pitch
    p.action.z += bank * hand
    // Rock around the supporting edge as pitch and bank change sign.
    p.lift += max(0.34 * pitch, -0.24 * pitch) + 0.24 * abs(bank)
    return true
  }
}

extension BattleInk {
  mutating func drawCyclone(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let wind = beat.move.rawValue == "twister"
    guard wind || beat.move.rawValue == "swift" else { return false }
    let clock = CycloneClock(beat)
    guard !beat.missed, clock.hit < 37, clock.hold > 0 || clock.hit > 0 else { return true }

    // BattleInk.update includes the floor bias in both marks. Undo the
    // rendered .52 socket (pitch, then rounded Encounter yaw, no bank).
    // Resample it at a strike to pin each broken star to its own hit.
    let forward = V2(axis.x, axis.z)
    let far = cross(V(0, 1, 0), axis) * beat.side
    var cast = Pose(position: .zero, yaw: 0)
    _ = beat.poseCyclone(&cast, forward: forward, casting: true)
    let base = root - V(cast.position.x, cast.lift, cast.position.y)
    func socket(_ hit: Float) -> V {
      var b = beat
      b.contact = hit < 0 ? nil : hit
      var p = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
      _ = b.poseCyclone(&p, forward: -forward, casting: false)
      let s = sin(p.tilt)
      let chest = V(sin(p.yaw) * s, cos(p.tilt), cos(p.yaw) * s)
      return V(p.position.x, p.lift, p.position.y) + chest * (0.52 * p.scale)
    }
    let foot = target - socket(clock.hit)
    let reach = axis * (beat.side > 0 ? 0.43 : 0.34)
    if wind {
      twister(clock, base, foot, foot + socket(clock.touch) - reach, axis, far, view)
    } else {
      swiftStars(clock, base, foot, axis, far, view) { i in
        foot + socket(clock.touch + swiftBeats[i]) - reach
      }
    }
    return true
  }
}

// The foot runs ahead of the crown. During the pickup the waist bends
// across the lane, then the mouth opens and tears loose.
private struct TwisterFlow {
  typealias V = BattleInk.V
  let up = V(0, 1, 0)
  let axis, far, toe, bow, lean: V
  let power, spin, height, flare, shed: Float

  init(_ c: CycloneClock, _ base: V, _ foot: V, _ axis: V, _ far: V, hit: Float) {
    self.axis = axis
    self.far = far
    let charge = smooth(c.age, 28, 78) * c.hold
    let run = smooth(c.age, 47, 127)
    let snap = smooth(hit, 0, c.touch)
    let r = hit - c.touch
    let track = smooth(r, 0, 17)
    let t = c.age + max(0, hit)
    power = charge + (1 - charge) * snap
    spin = (t - 32) * 0.166 + 2.4 * run + 1.65 * snap + 2.6 * track
    flare = smooth(r, 0, 9)
    shed = smooth(r, 7, 24)

    let start = base + axis * 0.46
    let stop = foot - axis * (0.93 + 0.052 * sin(t * 0.107))
    let switchback = sin(run * 5.5) * (4 * run * (1 - run))
    let front = start + (stop - start) * run + far * (0.31 * switchback)
    let sweep = axis * (0.29 - 0.56 * track) + far * (0.17 * sin(track * 5.2))
    toe = front + (foot - sweep - front) * snap
    let sway = sin(0.57 * spin)
    bow = axis * (0.16 * sway - 0.19 * (1 - run)) + far * (0.19 * cos(spin * 0.52))
    // Let the crown lag the pickup so the outside lip stays in the
    // reverse shot as the camera punches in on the leading foot.
    let lag = 0.13 * smooth(r, 0, 6) * (1 - shed)
    lean = axis * (-0.34 + 0.18 * run + 0.07 * track - lag) + far * (0.18 * sway)
    height = 0.28 + power * (0.69 + 0.48 * max(run, snap) + 0.054 * sway - 0.37 * shed)
  }

  func spine(_ z: Float) -> V {
    let y = 0.074 + height * z + 0.57 * shed
    return toe + up * y + bow * (4 * z * (1 - z)) + lean * (z * z)
  }

  func radius(_ z: Float) -> Float {
    let lip = 0.105 + z * (0.18 + 0.43 * z)
    return (0.59 + 0.41 * power) * lip + flare * (0.38 - 0.41 * z) + (0.12 - 0.29 * z) * shed
  }

  func ray(_ angle: Float) -> V { axis * cos(angle) + far * sin(angle) }
}

extension BattleInk {
  private mutating func twister(
    _ c: CycloneClock, _ base: V, _ foot: V, _ mark: V, _ axis: V, _ far: V, _ view: V
  ) {
    let wind = TwisterFlow(c, base, foot, axis, far, hit: c.hit)
    let up = wind.up
    let h = c.hit
    let r = c.strike
    let intake = smooth(c.age, 11, 37) * (1 - smooth(c.age, 42, 70)) * (1 - smooth(h, 0, 5))
    let force = wind.power * (1 - wind.shed)
    let grip = smooth(h, 0, c.touch) * (1 - smooth(r, 6, 18))
    let kick = smooth(r, 17, 20) * (1 - smooth(r, 20, 28))
    let roll = wind.ray(wind.spin)
    let heel = foot + axis * 0.45
    let tint = C(0.41, 0.21, 0.97, 1)
    let dir = normalize(axis + far * (0.56 * sin(wind.spin) * force))
    let gather = base - axis * 0.24 - roll * 0.43 + up * 0.12
    let land = heel + axis * (0.62 * smooth(r, 20, 28))
    bend(
      dir, C(wind.spine(0.09) + roll * 0.17, 0.71 * force),
      C(wind.spine(0.37) - roll * 0.23, 0.38 * force + 0.24 * grip),
      intake > 0 ? C(gather, 0.44 * intake) : C(land, 0.64 * kick))
    if r >= 0 {
      illuminate(
        Impact(source: C(mark, r + 1), impulse: C(normalize(axis + up * 1.4), 0.94), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Hook a pair of low scythes into the turf. Pull the wide ends under
    // the running spindle before the upper turns have finished growing.
    let skirt = max(intake, force * (1 - smooth(r, 1, 13)))
    if skirt > 0 {
      for i in 0...1 {
        let turn = Float(i) * .pi + wind.spin
        var path = [V]()
        var widths = [V]()
        for j in 0...26 {
          let u = Float(j) / 26
          let out = wind.ray(turn - (1 - u) * 4.43)
          let start = base + axis * (0.13 * u)
          let center = start + (wind.toe - start) * (1 - intake * (1 - u))
          let size = 0.145 + (0.65 + 0.34 * intake - 0.32 * wind.flare) * (1 - u) * (1 - u)
          let rise = 0.066 + (0.08 + 0.32 * intake) * (1 - u) + 0.066 * u * u
          let p = center + out * size + up * rise
          let w = (out - up * 0.39) * (0.092 * skirt * 4 * u * (1 - u))
          if let prev = path.last, let width = widths.last {
            quad(
              prev - width, p - w, p, prev, C(0.17, 0.046, 0.45, 0.71 * skirt),
              C(0.83, 0.68, 1, skirt))
          }
          path.append(p)
          widths.append(w)
        }
        strip(path, widths, C(0.59, 0.23, 1, 0.85 * skirt), 1)
      }
    }
    guard wind.power > 0 else { return }
    if force > 0 {
      // Two offset sheets leave sight lines through the bore. The thinner
      // one breaks first. Unspool from the turf upwards on the catch.
      for i in 0...1 {
        let k = Float(i)
        let peel = smooth(r, 2 - k, 23 - 5 * k)
        let end = (1 - k * 0.083) * (0.42 + 0.58 * wind.power)
        let size = force * (1 - 0.39 * k) * (1 - peel)
        if size > 0.001 {
          twisterFlute(wind, from: peel * end, to: end, phase: 3.04 * k, power: size, view: view)
        }
      }
      // Loose threads catch up with and overrun the mouth of the roll.
      for i in 0..<6 {
        let k = Float(i)
        let z0 = 0.139 * k
        let angle = wind.spin * 1.24 - z0 * 10.4 + k * 2.4
        var path = [V]()
        var widths = [V]()
        for j in 0...18 {
          let f = Float(j) / 18
          let z = z0 + f * 0.29
          let out = wind.ray(angle - f * 4.4)
          let gap = (0.19 + 0.11 * sin(k + wind.spin * 0.39)) * f * (1 - 0.68 * wind.flare)
          let p = wind.spine(z) + out * (wind.radius(z) + gap)
          let w = (up + out * 0.73) * ((0.015 + z * 0.021) * sin(.pi * f))
          path.append(p)
          widths.append(w)
        }
        strip(path, widths, C(0.21, 0.87, 1, force * 0.93), 1)
      }
    }
    if r > 0 && r < 15 { twisterCatch(r, wind) }
    let release = r > 0 ? TwisterFlow(c, base, foot, axis, far, hit: c.touch) : wind
    twisterDebris(c, release, heel)
  }

  // Three hooked crests cut up through the skirt in the direction of
  // the defender's turn. Draw their heels up after the points accelerate.
  private mutating func twisterCatch(_ r: Float, _ wind: TwisterFlow) {
    for i in 0..<3 {
      let k = Float(i)
      let u = (r - k) / 13
      guard u > 0, u < 1 else { continue }
      let power = 4 * u * (1 - u)
      let tip = 1 - (1 - u) * (1 - u)
      let plum = C(0.39, 0.025, 0.51, 0.86 * power)
      let ice = C(0.48, 0.97, 1, power)
      let white = C(1, 0.94, 1, power)
      var back = V.zero
      var lip = V.zero
      var spine = V.zero
      for j in 0...14 {
        let f = Float(j) / 14
        let s = u * u + f * (tip - u * u)
        let ray = wind.ray(k * 2.0944 + 2.63 * s - 1.7)
        let radius = 0.21 + s * (0.89 - 0.53 * s)
        let height = 0.054 + s * (0.29 + 0.94 * s)
        let ridge = wind.toe + ray * radius + wind.up * height
        let w = 0.138 * power * (4 * f * (1 - f)) * (1.44 - f)
        let inner = ridge - ray * w - wind.up * (0.45 * w)
        let edge = ridge + (wind.up - ray * 0.39) * (w * 0.57)
        if j > 0 {
          quad(back, inner, ridge, spine, plum, white)
          quad(spine, ridge, edge, lip, white, ice)
        }
        back = inner
        spine = ridge
        lip = edge
      }
    }
  }

  // Cut the outer edge of the flute into overlapping swept points. The
  // shadowed belly folds over a lilac ridge and a hard, silver-blue lip.
  private mutating func twisterFlute(
    _ wind: TwisterFlow, from: Float, to: Float, phase: Float, power: Float, view: V
  ) {
    let turns = 13.7 - wind.shed * 4.8
    var path = [V]()
    var widths = [V]()
    var inner = V.zero
    var seam = V.zero
    var outer = V.zero
    let count = 80
    path.reserveCapacity(count + 1)
    widths.reserveCapacity(count + 1)
    for j in 0...count {
      let u = Float(j) / Float(count)
      let z = from + (to - from) * u
      let angle = wind.spin + phase - turns * z
      let out = wind.ray(angle)
      let crest = 0.5 + 0.5 * cos(3 * angle - 0.53 * wind.spin)
      let edge = crest * crest * crest
      let taper = smooth(u, 0, 0.12) * (1 - smooth(u, 0.87, 1))
      let span = (0.052 + 0.128 * z) * taper * (0.58 + 0.42 * power)
      let radius = wind.radius(z) + 0.034 * crest + 0.078 * z * edge
      let ridge = wind.spine(z) + out * radius
      let lip = ridge + (wind.up * 0.33 + out * (0.34 + edge * 0.48)) * span
      let belly = ridge - (wind.up + out * 0.69) * span
      if j > 0 {
        let face = 0.5 + 0.5 * dot(out, view)
        let alpha = power * (0.49 + 0.37 * face) * (1 - 0.48 * wind.flare)
        let shade = C(0.055, 0.014, 0.22, 0.73 * alpha)
        let violet = C(0.31 + 0.26 * edge, 0.13 + 0.19 * face, 0.96, alpha)
        let frost = C(0.62 + 0.35 * edge, 0.91, 1, alpha)
        quad(inner, belly, ridge, seam, shade, violet)
        quad(seam, ridge, lip, outer, violet, frost)
      }
      inner = belly
      seam = ridge
      outer = lip
      path.append(lip)
      widths.append((wind.up + out * 0.59) * (span * 0.36))
    }
    strip(path, widths, C(0.57, 0.48, 1, 0.83 * power), 1)
  }

  // Sample the last attached frame to launch folded blades and heavier
  // clods along their tangents. The funnel can move on without them.
  private mutating func twisterDebris(_ c: CycloneClock, _ wind: TwisterFlow, _ heel: V) {
    let r = c.strike
    let up = wind.up
    for i in 0..<34 {
      let k = Float(i)
      let sod = i.isMultiple(of: 3)
      let landing = i >= 26
      let seed = abs(cos(k * 4.6))
      let turn = 2.4 * k
      let center: V
      let out: V
      let scale: Float
      let roll: Float
      if landing {
        let u = (r - 19 - seed) / (7 + 2 * seed)
        guard u > 0, u < 1 else { continue }
        out = wind.ray(turn)
        let y = 0.052 + (0.47 + 0.44 * seed) * u * (1 - u)
        center = heel + out * (0.16 + 0.49 * u) + up * y
        scale = 0.083 * (1 - u)
        roll = turn + 6 * u
      } else {
        let age = c.age + max(0, min(c.hit, c.touch))
        let life = 29 + seed * 23
        let cycle = (age / life + k * 0.618).truncatingRemainder(dividingBy: 1)
        let z = cycle * (sod ? 0.39 : 0.94)
        let a = turn + 8.6 * cycle
        out = wind.ray(a)
        let tangent = wind.ray(a + .pi / 2)
        let u = min(1, max(0, r / (sod ? 11 + 6 * seed : 19 + 9 * seed)))
        guard u < 1 else { continue }
        let launch = wind.spine(z) + out * (wind.radius(z) + 0.13 * seed)
        let range = u * (2 - u) * (0.53 + 0.43 * seed)
        let flight = launch + tangent * range + out * (0.27 * u)
        let arc = (sod ? 1.07 : 1.63) * u * (1 - u)
        center = V(flight.x, 0.062 + (launch.y - 0.062) * (1 - u) + arc, flight.z)
        let weight = smooth(cycle, 0, 0.11) * (1 - smooth(cycle, 0.79, 1))
        scale = (0.047 + 0.066 * seed) * weight * wind.power * (1 - smooth(u, 0.65, 1))
        roll = turn + cycle * 9.2 + u * (sod ? 4.5 : 7.6)
      }
      let size = min(scale, center.y - 0.012)
      guard size > 0.002 else { continue }
      let tangent = cross(up, out)
      let span = (tangent * cos(roll) + up * sin(roll)) * size
      let edge = out * (size * (sod ? 0.64 : 0.34))
      let ridge = cross(out, span) * (sod ? 0.55 : 0.27)
      let tip = center + span
      let tail = center - span * (sod ? 0.55 : 0.91)
      let vein = center + ridge
      let dark = sod ? C(0.15, 0.048, 0.022, 1) : C(0.017, 0.23, 0.079, 1)
      let light = sod ? C(0.76, 0.39, 0.12, 1) : C(0.79, 0.98, 0.16, 1)
      quad(tail, center - edge, tip, vein, dark, light)
      quad(tail, vein, tip, center + edge, light, sod ? dark : C(0.089, 0.51, 0.16, 1))
    }
  }
}

// The forward pair, the high and low outriders, then the keystone.
// Rewind through the announcement/hit splice for a true flight trail.
private struct SwiftFlight {
  typealias V = BattleInk.V
  let clock: CycloneClock
  let base, goal, axis, far, socket: V
  let index: Int
  let up = V(0, 1, 0)
  var k: Float { Float(index) }
  var delay: Float { swiftBeats[index] }
  var wing: Float { index == 4 ? 0 : index.isMultiple(of: 2) ? 1 : -1 }
  var mark: V {
    let depth: Float = index < 2 ? -0.12 : 0.10
    return socket + (up * 0.147 + far * depth) * wing
  }
  var contact: Float { clock.touch + delay }
  var since: Float { clock.hit - contact }
  var angle: Float {
    if index == 4 { return .pi }
    return wing * (index < 2 ? 0.2 : 0.6) * .pi
  }
  var size: Float {
    let birth = smooth(clock.age, 11 + 7 * k, 29 + 7 * k) * clock.hold
    let fill = birth + (1 - birth) * smooth(clock.hit, 0, clock.touch)
    return fill * (index == 4 ? 0.224 : 0.168)
  }

  func point(_ lag: Float) -> V {
    let h = max(0, clock.hit) - lag
    let age = clock.age + min(0, h)
    let time = age + max(0, h)
    // Even with animations skipped, open the fan before the first
    // collision. Otherwise all five stars would take the same socket.
    let t = age + max(0, 64 - age) * smooth(h, 0, clock.touch - 1)
    let draw = smooth(t, 11 + 7 * k, 42 + 6 * k)
    let send = smooth(t, 57 + 5 * k, 103 + 6 * k)
    let arch = 4 * send * (1 - send)
    let start = base + axis * 0.41 + up * 0.62 - far * 0.16
    let a = angle + 0.12 * sin((time - 46) * 0.073)
    let high = index == 4 ? 1.48 : 0.857 + 0.49 * sin(a)
    let reach = index == 4 ? 0.03 : 0.64 + 0.47 * cos(a)
    let fan = base + axis * reach + up * high - far * (0.26 + 0.056 * cos(a))
    let from = start + (fan - start) * draw
    let curve = time * 0.093 + k * 1.87
    let turn = angle + 0.17 * sin(time * 0.081)
    let spread = axis * (0.52 * cos(turn)) + up * (0.51 * sin(turn))
    let bank = far * (0.24 * sin(curve)) + up * (0.046 * cos(curve))
    let aim = goal + spread + bank + axis * (0.054 * sin(time * 0.11 + k))
    let lift: Float = index == 4 ? 0.21 : (wing > 0 ? 0.179 : -0.059)
    let sling = up * lift + far * (0.34 * cos(k * 3.7))
    let waiting = from + (aim - from) * send + sling * arch

    // Accelerate all the way into the socket. The last star passes
    // between the two crossing pairs, dropping steeply into the chest.
    let u = min(1, max(0, (h - delay * 0.77) / (contact - delay * 0.77)))
    let chase = u * u * (1.64 - 0.64 * u)
    let bend = far * (0.23 * sin(k * 2.4)) + up * (index == 4 ? 0.32 : 0.12 * wing)
    return waiting + (mark - waiting) * chase + bend * (4 * u * (1 - u))
  }
}

extension BattleInk {
  private mutating func swiftStars(
    _ c: CycloneClock, _ base: V, _ foot: V, _ axis: V, _ far: V, _ view: V, _ socket: (Int) -> V
  ) {
    let up = V(0, 1, 0)
    let goal = base + (foot - base) * 0.49 + up * 0.891
    let gold = C(1, 0.49, 0.055, 1)
    let stars = swiftBeats.indices.map { i in
      SwiftFlight(
        clock: c, base: base, goal: goal, axis: axis, far: far, socket: socket(i), index: i)
    }
    guard stars[0].size > 0.001 else { return }
    let light = stars[0].mark
    if c.strike >= 0 {
      illuminate(
        Impact(
          source: C(light, c.strike + 1), impulse: C(normalize(axis - up * 0.32), 0.79), tint: gold)
      )
    } else {
      illuminate(Impact(tint: gold))
    }
    // Low points comb the meadow under the flight. Keep one front for
    // the final downstroke and send it through the landing patch.
    func wake(_ star: SwiftFlight) -> C {
      let p = star.point(0)
      let power = star.size * (1 - smooth(star.since, 0, 5))
      let energy = power * (1.1 + 1.8 * (1 - smooth(p.y, 0.2, 1)))
      return C(p, energy)
    }
    let last = stars[4].since
    let trail = stars[4].mark + axis * (1.16 * smooth(last, 1, 13))
    let crest = C(trail, 0.84 * (1 - smooth(last, 2, 12)))
    let center = wake(stars[4])
    bend(axis, wake(stars[1]), wake(stars[3]), center + (crest - center) * smooth(last, 0, 2))

    // Ink depth-tests against the actors but doesn't write depth. Draw
    // all the streamers first, then the solid stars from far to near.
    var visible = stars.filter { $0.size > 0.001 && $0.since < 18 }
    for star in visible { swiftWake(star) }
    visible.sort { dot($0.point(0) - $1.point(0), view) < 0 }
    for star in visible { swiftCrown(star, view) }
  }

  private mutating func swiftWake(_ star: SwiftFlight) {
    let since = star.since
    guard since < 5 else { return }
    let start = max(0, since)
    let travel = smooth(star.clock.hit - star.delay * 0.77, 0, star.clock.touch)
    let span = (15 + star.k) * (1 - 0.69 * travel) * (1 - smooth(since, 0, 5))
    let length = distance(star.point(start), star.point(start + span))
    let power = smooth(length, 0.028, 0.34) * (1 - smooth(since, 0, 5))
    guard power > 0 else { return }
    var path = [V]()
    var widths = [V]()
    path.reserveCapacity(25)
    widths.reserveCapacity(25)
    for j in 0...24 {
      let u = Float(j) / 24
      let lag = start + (1 - u) * span
      let p = star.point(lag)
      let roll = sin((star.clock.time - lag) * 0.26 + star.k) * 0.93
      let radius = star.size * power * sin(.pi * u) * (0.16 + 0.47 * u)
      let w = (star.up * cos(roll) + star.far * sin(roll)) * radius
      if let prior = path.last, let width = widths.last {
        let amber = C(1, 0.24 + 0.38 * u, 0.024, power * u * 0.84)
        let rose = C(0.97, 0.056, 0.064, power * u * 0.42)
        quad(prior - width, p - w, p, prior, rose, amber)
        quad(prior + width, p + w, p + w * 0.76, prior + width * 0.76, rose, amber)
      }
      path.append(p)
      widths.append(w)
    }
    strip(path, widths, C(1, 0.6, 0.068, power), 1)
  }

  // Five raised kites share the bevelled shoulders of a solid star. At
  // contact each one leaves with its own radial and tangential velocity.
  private mutating func swiftCrown(_ star: SwiftFlight, _ view: V) {
    let hit = max(0, star.since)
    let t = star.clock.time - hit
    let center = star.point(hit)
    let pitch = 0.35 + 0.32 * sin(t * 0.123 + star.k)
    let bank = 0.34 * cos(t * 0.105 + star.k * 2.4)
    let face = normalize(-star.far + star.up * pitch + star.axis * bank)
    let x = normalize(cross(star.up, face))
    let y = cross(face, x)
    let spin = (star.index.isMultiple(of: 2) ? 1 : -1) * (t * 0.104 + 0.16 * star.k)
    let final = star.index == 4
    let sun = normalize(V(-0.46, 0.84, 0.29))
    let halfRay = sun + view
    let shine = halfRay / max(0.001, length(halfRay))
    for i in 0..<5 {
      let a = spin + Float(i) * (2 * .pi / 5)
      let ray = x * cos(a) + y * sin(a)
      let tangent = cross(face, ray)
      let seed = cos(Float(i) * 3.47 + star.k)
      let life = (final ? 16 : 10) + 1.9 * seed
      let u = hit / life
      guard u < 1 else { continue }
      let travel = u * (2 - u)
      let reach: Float = final ? 1.02 : 0.66
      let forward = ray * (reach + 0.14 * seed) + face * (0.39 * seed)
      let slide = tangent * (star.index.isMultiple(of: 2) ? 0.27 : -0.27) - star.axis * 0.14
      let arc = star.up * (u * (0.49 - 0.97 * u))
      let p = center + (forward + slide) * travel + arc
      let twirl = simd_quatf(angle: u * (4.6 + seed * 2.1), axis: normalize(ray + face * 0.43))
      let size = min(star.size * (1 - smooth(u, 0.08, 1)), p.y - 0.015)
      guard size > 0.002 else { continue }
      let along = twirl.act(ray) * size
      let across = twirl.act(tangent) * size
      let normal = twirl.act(face) * size
      let tip = p + along
      let left = p + along * 0.35 - across * 0.2543
      let right = p + along * 0.35 + across * 0.2543
      let glint = 0.5 + 0.5 * sin(t * 0.31 + a)
      let honey = C(0.53, 0.062, 0.008, 1)
      let hot = C(1, 1, 0.69 + 0.31 * glint, 1)
      if u > 0 {
        // Leave a short hot sliver in the cut as the five points part.
        // The last, larger star throws its points past the shoulder.
        let tail = max(0, u - (final ? 0.17 : 0.13))
        let path = (forward + slide) * (tail * (2 - tail))
        let root = center + path + star.up * (tail * (0.49 - 0.97 * tail))
        let flash = smooth(u, 0, 0.09) * (1 - smooth(u, 0.21, 0.56))
        let w = tangent * (size * 0.19 * flash)
        if flash > 0 {
          let tint = C(1, 0.42, 0.041, 0.81 * flash)
          strip([root, p - (p - root) * 0.28, p], [.zero, w, .zero], tint, 1)
        }
      }
      for sign: Float in [-1, 1] {
        let n = normal * sign
        let crown = p + n * 0.34
        let ridge = p + along * 0.79 + n * 0.135
        let heel = p + along * 0.308 + n * 0.19
        for edge: Float in [-1, 1] {
          let notch = edge > 0 ? right : left
          let shoulder = heel + across * (0.2238 * edge)
          let side = sign * edge
          let light = dot(normalize(cross(shoulder - crown, ridge - crown)) * -side, sun)
          let broad = smooth(light, -0.61, 0.77)
          let spec = dot(normalize(cross(notch - tip, ridge - tip)) * side, shine)
          let flash = smooth(spec, 0.81, 1)
          let gold = C(0.90 + 0.10 * broad, 0.17 + 0.64 * broad, 0.008 + 0.124 * broad, 1)
          let rim = C(1, 0.74 + 0.24 * flash, 0.18 + 0.82 * flash, 1)
          swiftFacet(crown, ridge, shoulder, hot, rim, gold, view * side)
          swiftFacet(ridge, tip, notch, rim, hot, honey, view * side)
          swiftFacet(ridge, notch, shoulder, rim, honey, gold, view * side)
          if hit > 0 {
            // Expose the copper cut faces only once the points detach.
            swiftFacet(crown, shoulder, p, rim, honey, gold, view * side)
            swiftFacet(p, shoulder, notch, gold, honey, rim, view * side)
          }
        }
      }
    }
  }

  private mutating func swiftFacet(
    _ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C, _ view: V
  ) {
    guard dot(cross(b - a, c - a), view) > 0 else { return }
    vertices.append(Vertex(position: a, color: x))
    vertices.append(Vertex(position: b, color: y))
    vertices.append(Vertex(position: c, color: z))
  }
}
