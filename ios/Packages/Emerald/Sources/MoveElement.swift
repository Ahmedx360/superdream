import simd

extension BattleBeat {
  // Age stops on the HP write. Keep the flow moving on display ticks and
  // let an unanswered announcement settle before the beat retires.
  fileprivate var elementTime: Float { age + max(0, impact) }
  fileprivate var breathLeft: Float { 1 - smooth(age, 231, 263) }

  // The paced announcement aims at age 200. Rescue has no countdown,
  // so keep its early release and let the HP edge finish the flight.
  fileprivate var emberRelease: Float { age - (planned ? 166 : 56) }
  fileprivate var emberTime: Float { emberRelease + max(0, impact) }

  func poseElement(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let fire: Bool
    switch move.rawValue {
    case "ember": fire = true
    case "water gun": fire = false
    default: return false
    }

    let h = impact
    let t = elementTime
    if casting {
      let hold = breathLeft * (1 - smooth(h, 3, 18))
      if fire {
        // Draw back through the chest, then tip the bill forward once.
        // Two smaller catches interrupt the exhale. Feet stay planted.
        let e = emberTime
        let draw = smooth(e, -26, -9) * (1 - smooth(e, -6, 2)) * hold
        let spit = smooth(e, -6, 1) * (1 - smooth(e, 13, 29)) * hold
        let catchBreath = spit * (0.5 - 0.5 * cos(e * .pi / 3))
        p.position += forward * (0.094 * spit - 0.068 * draw - 0.024 * catchBreath)
        p.tilt += 0.15 * spit - 0.12 * draw - 0.055 * catchBreath
        p.yaw -= 0.095 * draw
        p.action.x = 0.083 * spit - 0.042 * draw
        p.action.z = 0.044 * draw - 0.03 * spit
      } else {
        // Swell on the intake. The first slug sets the front feet down,
        // drives the haunches back, then holds the tail against the thrust.
        let fill = timeline.envelope(.announce, 4, 43, 49, 67) * hold
        let press = smooth(t, 48, 63) * hold
        let kick = smooth(t, 61, 72) * (1 - smooth(t, 72, 94)) * hold
        let surge = press * sin((t - 63) * 0.31)
        let skid = smooth(t, 61, 84) * (1 - smooth(h, 8, 29)) * breathLeft
        let step = timeline.envelope(.hit, 9, 18, 18, 29)
        p.position += forward * (0.10 * press - 0.25 * skid - 0.067 * fill)
        p.lift += 0.013 * fill + 0.055 * step + 0.016 * (press - kick)
        p.tilt += -0.105 * fill + 0.061 * press - 0.14 * kick + 0.017 * surge
        p.tilt += 0.095 * step
        p.yaw += 0.14 * fill - 0.035 * kick
        p.action.x = 0.075 * fill + 0.13 * press + 0.074 * kick + 0.018 * surge
        p.action.z = -0.057 * fill + 0.038 * surge
      }
      return true
    }

    // Brace without giving ground until contact. The coals land four
    // ticks apart, the jet keeps pushing after the initial slap.
    let ready = fire ? smooth(emberTime, 10, 32) : smooth(age, 71, 118)
    let brace = ready * breathLeft * (1 - smooth(h, 2, 9))
    let catchWeight = timeline.envelope(.hit, 19, 23, 24, 31)
    let home = smooth(h, 22, 35)
    let hop = 4 * home * (1 - home)
    p.action.x = 0.085 * brace + 0.18 * catchWeight
    p.tilt += 0.055 * brace + 0.14 * catchWeight
    p.lift += 0.089 * hop
    if fire {
      let left = timeline.envelope(.hit, 2, 4, 4, 9)
      let right = timeline.envelope(.hit, 6, 8, 8, 13)
      let last = timeline.envelope(.hit, 10, 12, 13, 21)
      let u = min(1, max(0, (h - 10) / 13))
      let pop = 4 * u * (1 - u)
      let shove = 0.06 * smooth(h, 2, 10) + 0.14 * u * (2 - u)
      p.position -= forward * (shove * (1 - home))
      p.lift += 0.083 * pop
      p.tilt -= 0.13 * (left + right) + 0.26 * pop
      p.yaw += 0.19 * (left - right) + 0.12 * pop
      p.action.x += 0.12 * (left + right) + 0.13 * last
      p.action.z = 0.11 * (right - left) - 0.16 * pop
      p.flash = 0.045 * (left + right) + 0.10 * last
    } else {
      let slap = timeline.envelope(.hit, 2, 5, 6, 12)
      let push = timeline.envelope(.hit, 4, 11, 15, 23)
      let skid = min(1, max(0, (h - 2) / 18))
      p.position -= forward * (0.52 * skid * (2 - skid) * (1 - home))
      p.lift += 0.073 * slap + 0.038 * push
      p.tilt -= 0.22 * slap + 0.19 * push
      p.yaw += 0.18 * push - 0.10 * hop
      p.action.x += 0.16 * slap + 0.093 * push
      p.action.z = 0.09 * push
      p.flash = 0.36 * slap
    }
    if knockout {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  mutating func drawElement(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let fire: Bool
    switch beat.move.rawValue {
    case "ember": fire = true
    case "water gun": fire = false
    default: return false
    }
    guard !beat.missed, beat.impact < 37 else { return true }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    // Bind-space lip edges on rescue actors 280 and 283. Field.metal
    // compresses, banks, pitches, then yaws. Root already includes lift.
    var cast = Pose(position: .zero, yaw: 0)
    _ = beat.poseElement(&cast, forward: .zero, casting: true)
    let y = (fire ? Float(0.475) : 0.448) * (1 - cast.action.x)
    let z = (fire ? Float(0.291) : 0.617) * (1 + 0.31 * cast.action.x)
    let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: cast.yaw, axis: up)
    let lip = (yaw * pitch * bank).act(V(0, y, z))
    let from = root + flank * lip.x + up * lip.y + axis * lip.z
    let face = target - axis * (beat.side > 0 ? 0.53 : 0.30)

    if fire {
      ember(beat, from, face, axis, view)
    } else {
      waterGun(beat, from, face, axis, view)
    }
    return true
  }
}

extension BattleInk {
  // Join successive cross sections into a closed skin. Ink reads scene depth
  // but doesn't write it, so only draw the near faces, including the end caps.
  private mutating func stream(
    along direction: V, view: V, water: Bool, rings: Int, sides: Int, twist: Float = 0,
    section: (Float) -> (V, Float)
  ) {
    let axis = normalize(direction)
    let x = normalize(cross(abs(axis.y) > 0.95 ? V(1, 0, 0) : V(0, 1, 0), axis))
    let y = cross(axis, x)
    let halfLight = normalize(view + V(0.37, 0.84, -0.29))
    var (base, r) = section(0)
    for i in 1...rings {
      let u = Float(i) / Float(rings)
      let (top, radius) = section(u)
      let turn = twist * u
      let prior = twist * (Float(i - 1) / Float(rings))
      var a = base + (x * cos(prior) + y * sin(prior)) * r
      var d = top + (x * cos(turn) + y * sin(turn)) * radius
      for j in 1...sides {
        let angle = 2 * Float.pi * Float(j % sides) / Float(sides)
        let b = base + (x * cos(angle + prior) + y * sin(angle + prior)) * r
        let c = top + (x * cos(angle + turn) + y * sin(angle + turn)) * radius
        let normal = cross(c - a, d - b)
        if dot(normal, view) > 0 {
          let n = normalize(normal)
          let facing = dot(n, view)
          let color: V
          if water {
            // Dark blue waist, refracted turquoise underside and a hard
            // reflection of the sky running along the moving surface.
            let sky = smooth(n.y, 0.04, 0.89)
            let rim = 1 - smooth(facing, 0, 0.52)
            let shine = smooth(dot(n, halfLight), 0.945, 0.997)
            let blue = V(0.008, 0.103, 0.69) + V(0.082, 0.50, 0.31) * sky
            let caustic = V(0.06, 0.49, 0.19) * max(rim, -n.y)
            let reflection = V(0.84, 0.62, 0.35) * shine
            color = simd_min(V(repeating: 1), blue + caustic + reflection)
          } else {
            let core = smooth(u, 0.27, 0.88) * smooth(facing, 0.14, 0.87)
            let heat = 0.11 + 0.27 * u + 0.62 * core
            color = V(1, heat * heat, 0.004 + 0.27 * core * core)
          }
          let lit = C(color, water ? 0.91 : 1)
          let shade = C(color * V(1, 0.93, 0.91), lit.w)
          let v = Vertex(position: a, color: shade)
          let w = Vertex(position: c, color: lit)
          if r > 0 {
            vertices.append(v)
            vertices.append(Vertex(position: b, color: shade))
            vertices.append(w)
          }
          if radius > 0 {
            vertices.append(w)
            vertices.append(Vertex(position: d, color: lit))
            vertices.append(v)
          }
        }
        a = b
        d = c
      }
      base = top
      r = radius
    }
  }

  // Three unequal tongues share a rounded, incandescent nose. The split
  // tips roll away from one another and turn up as the coal loses speed.
  private mutating func coal(
    _ nose: V, _ tail: V, _ width: Float, _ twist: Float, _ view: V
  ) {
    guard width > 0.002 else { return }
    let up = V(0, 1, 0)
    let across = normalize(cross(up, nose - tail))
    for i in [-1, 1, 0] {
      let k = Float(i)
      let reach: Float = i == 0 ? 1 : 0.72 + 0.13 * sin(twist + k)
      let r = width * (i == 0 ? 1 : 0.48)
      stream(along: nose - tail, view: view, water: false, rings: 7, sides: 7, twist: k) { u in
        let lag = (1 - u) * reach
        let turn = twist + 3 * lag
        let spread = across * cos(turn) + up * sin(turn)
        let curl = up * (1.35 * lag * lag) + across * (0.48 * sin(turn * 2) * lag)
        let p = nose + (tail - nose) * lag + (curl + spread * (k * lag * 2.65)) * width
        return (p, r * u * sqrt(1 - u) * 2.6)
      }
    }
  }
}

extension BattleInk {
  // Recover the hit socket at emission. Detached sparks and falling water
  // must not ride the defender back to its mark on the recovery step.
  private func emission(
    _ beat: BattleBeat, _ face: V, _ axis: V, at hit: Float
  ) -> V {
    guard beat.impact > hit else { return face }
    func offset(_ frame: BattleBeat) -> V {
      var p = Pose(position: .zero, yaw: 0)
      _ = frame.poseElement(&p, forward: -V2(axis.x, axis.z), casting: false)
      let up = V(0, 1, 0)
      let forward = simd_quatf(angle: p.yaw, axis: up).act(-axis)
      let pivot = forward * sin(p.tilt) + up * cos(p.tilt)
      return V(p.position.x, p.lift, p.position.y) + pivot * (0.52 * p.scale)
    }
    var start = beat
    start.contact = hit
    return face + offset(start) - offset(beat)
  }

  private mutating func ember(
    _ beat: BattleBeat, _ from: V, _ face: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let e = beat.emberTime
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let near = dot(flank, view) < 0 ? -flank : flank
    let pilot = smooth(e, -11, -2) * (1 - smooth(e, 11, 17)) * (1 - smooth(h, 0, 3))
    coal(from + axis * (0.117 * pilot), from + up * 0.045, 0.052 * pilot, e * 0.31, view)

    // A high fleck, a low hook and the heavy centre. Trail a previous
    // point on each arc so the tips turn over as the noses descend.
    for i in 0..<3 {
      let k = Float(i)
      let hit = 2 + 4 * k
      let elapsed = h - hit
      guard elapsed < 8 else { continue }
      let lane: Float = i == 0 ? 1 : i == 1 ? -1 : 0
      let mark = emission(beat, face, axis, at: hit) + near * (0.16 * lane) + up * (0.09 * lane)
      // A shortened announcement can end before the inhale. In that
      // case leave only the cheek response and the falling chip.
      guard beat.emberRelease > 6 * k else { continue }
      let span: Float = beat.planned ? 36 : 105
      let flight = min(1, max(0, (beat.emberRelease - 6 * k) / (span - 6 * k)))
      let drift = smooth(beat.emberRelease, span, span + 75) * 0.05
      let lead = flight * (0.92 - 0.15 * k) + drift
      let u = lead + (1 - lead) * max(0, min(1, h / hit))
      let bow = near * (0.23 * lane) + up * (i == 0 ? 0.39 : i == 1 ? -0.13 : 0.11)
      func path(_ s: Float) -> V {
        let hook = i == 1 ? near * (0.25 * (s - 0.5)) : V.zero
        return from + (mark - from) * s + (bow + hook) * (4 * s * (1 - s))
      }
      let head = path(u)
      let tail = path(max(0, u - 0.145))
      let heat = beat.breathLeft * smooth(u, 0, 0.14) * (1 - smooth(elapsed, 0, 4))
      let radius: Float = i == 2 ? 0.086 : 0.061
      coal(head, tail, radius * heat, e * 0.23 + k * 2, view)
      arcLight(head, view, radius * 2.6, C(1, 0.21, 0.019, 0.45 * heat))
      if elapsed > 0 {
        // Each coal folds back into one tongue at a different angle. The
        // third curls up sharply as the charred core drops out underneath.
        let s = elapsed / 8
        let curl = sin(.pi * s)
        let peel = near * (0.22 + 0.135 * lane) - axis * (0.30 - 0.09 * lane)
        let tip = mark + peel * s + up * (s * (0.42 + 0.21 * lane))
        let belly = 0.5 * (mark + tip) - axis * (0.105 * curl)
        strip([mark, belly, tip], [.zero, up * (0.11 * curl), .zero], C(1, 0.32, 0.015, curl), 1)
        droplet(tip, peel + up * 0.51, 0.044 * curl, 2, view, water: false)
      }
    }

    // Use Field's bounded lamp (100 + radius). Keep the far cheek dark
    // and let the last spark leave the body before the receiver steps back.
    let cheek = face + near * 0.255 + up * 0.10 - axis * 0.055
    let glow = beat.timeline.envelope(.hit, 0, 2, 4, 13)
    if glow > 0 {
      illuminate(Impact(source: C(cheek, 100.39), impulse: C(up, 0.73 * glow),
                        tint: C(1, 0.28, 0.025, 1)))
    }
    guard h > 10 else { return }
    let start = emission(beat, face, axis, at: 10)
    let fall = min(1, (h - 10) / 11)
    let skip = smooth(h, 21, 26)
    let out = near * 0.44 - axis * 0.18
    var chip = start + out * (fall + 0.18 * skip)
    chip.y += (0.064 - start.y) * fall * fall + 0.19 * fall * (1 - fall)
    chip.y += 0.26 * skip * (1 - skip)
    let warmth = 1 - smooth(h, 19, 34)
    let size = smooth(h, 10, 13) * (1 - smooth(h, 30, 36))
    let settle = beat.timeline.envelope(.hit, 19, 21, 22, 30)
    bend(normalize(out), C(chip, 0.18 * settle))
    if h > 13 && warmth > 0 {
      illuminate(
        Impact(
          source: C(chip, 100.265), impulse: C(up, 0.47 * warmth * smooth(h, 13, 20)),
          tint: C(1, 0.23, 0.036, 1)))
    }

    // A chipped rind with one bright seam. It goes black from the
    // outside in, then slips below the grass at the end of recovery.
    guard size > 0 else { return }
    let wide = normalize(cross(up, view)) * (0.066 * size)
    let edge = (up * 0.047 + near * 0.026) * size
    let rind = C(V(0.07, 0.023, 0.014) + V(0.93, 0.13, 0) * warmth * warmth, size)
    let seam = C(V(0.12, 0.035, 0.012) + V(0.88, 0.75 * warmth, 0.09) * warmth, size)
    chip.y -= 0.055 * (1 - size)
    let ridge = chip + view * (0.035 * size)
    quad(chip - wide, chip - edge, ridge + wide * 0.48, ridge - wide * 0.6, rind, seam)
    quad(ridge - wide * 0.6, ridge + wide * 0.48, chip + wide, chip + edge, seam, rind)
  }
}

extension BattleInk {
  private mutating func droplet(
    _ center: V, _ velocity: V, _ r: Float, _ stretch: Float, _ view: V, water: Bool = true
  ) {
    guard r > 0.002 else { return }
    let span = normalize(velocity) * (r * stretch)
    stream(along: velocity, view: view, water: water, rings: 4, sides: 6) { u in
      let width = 2 * sqrt(u * (1 - u)) * (0.65 + 0.65 * u)
      return (center + span * (2 * u - 1), r * width)
    }
  }

  private mutating func waterGun(
    _ beat: BattleBeat, _ from: V, _ face: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let t = beat.elementTime
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let tint = C(0.035, 0.52, 0.97, 1)
    let flow = smooth(beat.age, 23, 56) * beat.breathLeft * (1 - smooth(h, 9, 17))
    let launch = 0.54 * smooth(beat.age, 61, 104) + 0.46 * smooth(beat.age, 69, 155)
    let hit = smooth(h, 0, 2)
    let travel = launch * (0.68 + 0.024 * sin(t * 0.32)) * (1 - hit) + hit
    let cut = smooth(h, 4, 17)
    let start = from - axis * (0.016 * flow)
    let end = start + (face - start) * travel + axis * (0.265 * flow * (1 - travel))
    let rush = t * 0.31
    let draw = beat.timeline.envelope(.announce, 17, 33, 43, 60) * (1 - hit)
    for i in 0..<6 where draw > 0 {
      let k = Float(i)
      let gather = smooth(t, 15 + k * 3, 43 + k * 3)
      let angle = k * 2.4 + 2 * gather
      let out = up * cos(angle) + side * sin(angle)
      let p = from + out * (0.41 - 0.33 * gather) + axis * (0.25 * gather - 0.14)
      droplet(p, axis - out, 0.046 * draw * sin(.pi * gather), 1.24, view)
    }
    // A hanging bead draws out into a continuous jet. Carry moving knots
    // down the curved column, then pinch it off at the lip first.
    func center(_ u: Float) -> V {
      let bow = 4 * u * (1 - u) * travel
      let roll = 11 * u - rush
      let delta = up * (0.18 + 0.021 * cos(roll)) + side * (0.019 * sin(roll))
      return start + (end - start) * u + delta * bow
    }
    func radius(_ u: Float) -> Float {
      let bead = 0.142 * 2 * sqrt(u * (1 - u))
      let wave = 0.016 * cos(16 * u - rush) + 0.012 * sin(27 * u - rush * 1.62)
      let column = 0.058 + 0.042 * u + wave + 0.032 * smooth(u, 0.71, 0.86)
      return flow * (bead + (column - bead) * smooth(travel, 0, 0.43))
    }
    if flow > 0.01 {
      stream(along: axis, view: view, water: true, rings: 28, sides: 10, twist: 3 * travel) { f in
        let u = cut + (1 - cut) * f
        let edge = max(0, 1 - min(f * 14, (1 - f) * 7))
        let cap = sqrt(1 - edge * edge)
        return (center(u), radius(u) * cap)
      }
      // Broken crests shear off the surface. Each one follows a moving
      // cross section, clearing the jet as it races toward the target.
      for i in 0..<17 {
        let k = Float(i)
        let u = (t * 0.029 + k * 0.414).truncatingRemainder(dividingBy: 1)
        let a = k * 2.4 + u * 2.3
        let f = cut + (1 - cut) * u
        let spread = up * cos(a) + side * sin(a)
        let peel = sin(.pi * u)
        let p = center(f) + spread * (radius(f) + 0.19 * peel * u) - up * (0.083 * u * u)
        let v = axis + up * (0.45 - u) + spread * 0.21
        droplet(p, v, (0.024 + 0.013 * cos(k)) * flow * peel * travel, 2.5, view)
      }
    }

    let mark = emission(beat, face, axis, at: 2)
    let wash = beat.timeline.envelope(.hit, 2, 7, 12, 31)
    let wake = mark + axis * (1.52 * smooth(h, 2, 28))
    let trail = center(cut + 0.42 * (1 - cut))
    bend(axis, C(end, 0.54 * flow), C(trail, 0.24 * travel * flow), C(wake, 0.71 * wash))
    guard h >= 2 else {
      illuminate(Impact(tint: tint))
      return
    }
    let strike = normalize(axis - up * 0.29)
    illuminate(Impact(source: C(mark, h - 1), impulse: C(strike, 0.97), tint: tint))
    splash(mark, face, axis, view, h - 2)
  }

  private mutating func splash(_ mark: V, _ face: V, _ axis: V, _ view: V, _ t: Float) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    // Sweep a scalloped sheet out from the chest. The white lip rolls
    // back into the spray as the centre tears free of the defender.
    for i in 0..<9 {
      let k = Float(i)
      let s = t / (16 + 4 * cos(k * 1.37))
      guard s > 0, s < 1 else { continue }
      let rise = s * (2 - s)
      let tear = smooth(s, 0.34, 1)
      let alpha = 1 - smooth(s, 0.57, 1)
      let base = C(0.014, 0.18, 0.76, 0.58 * alpha)
      let sky = C(0.085, 0.74, 1, 0.81 * alpha)
      let foam = C(0.86, 1, 1, alpha)
      func edge(_ f: Float) -> (core: V, belly: V, lip: V, tip: V) {
        let a = (k + f * (1 - 0.63 * tear)) * 0.698132 + 0.39 * rise
        let out = up * cos(a) + side * sin(a)
        let tooth = 0.5 + 0.5 * cos(2 * .pi * f)
        let scallop = 0.44 + tooth * (0.24 + 0.11 * sin(k * 4))
        let span = scallop * rise * (1 + 0.49 * min(0, out.y))
        func point(_ u: Float) -> V {
          let curl = 0.10 * u - 0.58 * u * u * u
          return face + (mark - face) * (0.43 * u) + (out * u + axis * curl) * span
        }
        let core = 0.12 + 0.81 * tear
        let lip = 0.91 + 0.045 * tear
        return (point(core), point(core + (lip - core) * 0.63), point(lip), point(1))
      }
      var a = edge(-0.5)
      for j in 1...6 {
        let b = edge(Float(j) / 6 - 0.5)
        quad(a.core, b.core, b.belly, a.belly, base, sky)
        quad(a.belly, b.belly, b.lip, a.lip, sky, sky)
        quad(a.lip, b.lip, b.tip, a.tip, sky, foam)
        a = b
      }
      droplet(edge(0).tip, -axis, 0.049 * sin(.pi * s), 1.3, view)
    }

    // Stagger the three showers. Solve for the vertical velocity that
    // lands each bead on the turf, then skip once at the same footprint.
    for i in 0..<27 {
      let k = Float(i)
      let a = k * 2.4
      let dir = side * sin(a) + axis * cos(a)
      let life = 12 + 12 * abs(sin(k * 1.47))
      let age = t - Float(i % 3) * 3
      guard age > 0, age < life + 5 else { continue }
      let speed = 0.043 + 0.018 * cos(k * 1.71)
      let v = (dir + axis * 0.23) * speed
      let size = 0.038 + 0.018 * sin(k * 3.36)
      let ground: Float = 0.064
      let gravity: Float = 0.0048
      let vy = gravity * life - (mark.y - ground) / life
      if age < life {
        let p = mark + v * age + up * (age * (vy - gravity * age))
        let tangent = v + up * (vy - 2 * gravity * age)
        let stretch = 8 * length(tangent) * (1 - smooth(age, life - 2, life))
        droplet(p, tangent, size * smooth(age, 0, 3), 0.84 + stretch, view)
      } else {
        let s = (age - life) / 5
        let landing = V(mark.x, ground, mark.z) + v * life
        let p = landing + v * (2 * s) + up * (0.38 * s * (1 - s))
        droplet(p, dir, size * (1 - s), 1.85 - s, view)
      }
    }
  }
}
