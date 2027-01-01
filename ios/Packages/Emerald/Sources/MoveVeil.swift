import simd

// MedititeRig.guardMove closes the hands at 36, offers the lead palm
// at 65 and finishes spreading the arms at 101. Both guards belong to
// the caster. Their contact is with the screen, independent of HP writes.
private struct ScreenCast {
  let gather, pitch, fan, kick, land: Float
  let advance, lift: Float

  init(_ clock: MoveTimeline) {
    gather = clock.envelope(.announce, 5, 36, 40, 62)
    pitch = clock.envelope(.announce, 39, 63, 66, 88)
    fan = clock.envelope(.announce, 64, 101, 136, 185)
    kick = clock.envelope(.announce, 101, 110, 113, 137)
    land = clock.envelope(.announce, 137, 149, 151, 176)
    let rise = clock.envelope(.announce, 42, 77, 83, 148)
    advance = -0.081 * gather + 0.145 * pitch + 0.106 * fan - 0.14 * kick
    lift = 0.029 * gather + 0.149 * rise + 0.053 * kick + 0.024 * land
  }
}

private struct MirrorCast {
  let set, take, turn, strike, recoil, brace: Float
  let advance, lateral, lift: Float

  init(_ clock: MoveTimeline) {
    set = clock.envelope(.announce, 5, 36, 40, 59)
    take = clock.envelope(.announce, 38, 62, 64, 78)
    turn = clock.envelope(.announce, 64, 78, 88, 105)
    strike = clock.envelope(.announce, 88, 107, 108, 124)
    recoil = clock.envelope(.announce, 107, 117, 119, 142)
    brace = clock.envelope(.announce, 119, 137, 145, 182)
    advance = -0.072 * set + 0.094 * take - 0.118 * turn + 0.232 * strike
      - 0.096 * recoil + 0.047 * brace
    lateral = 0.056 * take + 0.074 * turn - 0.073 * strike + 0.029 * recoil
    let drive = clock.envelope(.announce, 89, 99, 100, 110)
    lift = 0.023 * set + 0.025 * take + 0.032 * turn + 0.084 * drive + 0.031 * strike
      + 0.052 * recoil + 0.019 * brace
  }
}

// Sample the same spring at the current tick and at each glint's impact.
// Once reflected, a spark mustn't follow the retreating surface.
private struct MirrorFace {
  static let angle: Float = 0.27
  let travel, radius, depth, twist: Float

  init(_ hit: Float) {
    let flex = smooth(hit, 0, 4) * (1 - smooth(hit, 4, 13))
    let rebound = smooth(hit, 4, 13) * (1 - smooth(hit, 14, 30))
    travel = 0.052 * rebound - 0.081 * flex
    radius = 0.623 + 0.041 * flex - 0.019 * rebound
    depth = 0.192 - 0.123 * flex + 0.031 * rebound
    twist = -0.15 * rebound
  }
}

extension BattleBeat {
  func poseVeil(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    switch move.rawValue {
    case "light screen":
      guard casting else { return true }
      let s = ScreenCast(timeline)
      p.position += forward * s.advance
      p.lift = s.lift
      p.tilt = 0.14 * s.gather - 0.19 * s.pitch + 0.067 * s.fan - 0.17 * s.kick + 0.106 * s.land
      p.yaw += side * (0.23 * s.gather - 0.12 * s.pitch + 0.072 * s.kick)
      p.action.x = 0.22 * s.gather + 0.16 * s.land
      p.action.y = 0.57 * s.pitch + 0.36 * s.fan
      p.flash = 0.19 * timeline.envelope(.announce, 34, 44, 47, 66)
    case "reflect":
      guard casting else { return true }
      let m = MirrorCast(timeline)
      p.position += forward * m.advance + V2(-forward.y, forward.x) * (side * m.lateral)
      p.lift = m.lift
      p.tilt = 0.112 * m.set + 0.092 * m.take - 0.151 * m.turn + 0.194 * m.strike
        - 0.184 * m.recoil + 0.078 * m.brace
      p.yaw += side * (-0.156 * m.set + 0.24 * m.take - 0.43 * m.turn + 0.17 * m.strike)
      p.action.x = 0.14 * m.set + 0.24 * m.turn + 0.17 * m.recoil
      p.action.y = 0.38 * m.take + 0.81 * m.strike + 0.16 * m.brace
      p.action.z = side * (-0.11 * m.turn + 0.088 * m.strike)
      p.flash = 0.14 * timeline.envelope(.announce, 86, 98, 100, 107)
    default: return false
    }
    return true
  }
}

extension BattleInk {
  mutating func drawVeil(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "light screen":
      if !beat.missed { lightScreen(beat, root, axis, view) }
    case "reflect":
      if !beat.missed { mirrorGuard(beat, root, axis, view) }
    default: return false
    }
    return true
  }

  // Cut crystal with two pointed ends and a four-sided girdle. Draw the
  // far facets first. Ink tests the scene depth but doesn't write its own.
  private mutating func veilCrystal(
    _ p: V, _ pole: V, _ wing: V, _ keel: V, _ view: V, _ tint: V, _ power: Float
  ) {
    guard power > 0 else { return }
    let a = dot(wing, view) < 0 ? -wing : wing
    let b = dot(keel, view) < 0 ? -keel : keel
    let dark = C(tint * 0.34, power)
    let lit = C(tint, power)
    let ice = C(0.89, 1, 0.96, power)
    quad(p - a, p + pole, p - b, p - pole, lit, dark)
    quad(p - a, p + pole, p + b, p - pole, dark, lit)
    quad(p + a, p + pole, p - b, p - pole, ice, dark)
    quad(p + a, p + pole, p + b, p - pole, ice, lit)
  }
}

extension BattleInk {
  private mutating func lightScreen(_ beat: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    let t = beat.age
    guard t > 12 && t < 192 else { return }
    let clock = beat.timeline
    let s = ScreenCast(clock)
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let foot = V(root.x, 0.042, root.z) - axis * s.advance
    let tint = V(0.075, 1, 0.54)
    let throwOut = smooth(t, 41, 68)
    let open = smooth(t, 64, 101)
    let seal = clock.envelope(.announce, 97, 101, 102, 115)
    let settle = clock.envelope(.announce, 103, 111, 113, 130)

    // The prayer lifts a seed between the thumbs to the brow. Once the
    // arms open, let the seed sail free and plant the centre flute first.
    let draw = smooth(t, 15, 39)
    let seed = root + axis * (0.265 + 0.117 * draw) + up * (0.62 + 0.46 * draw)
    let mark = foot + axis * 0.92 + up * 0.798
    let bow = 4 * throwOut * (1 - throwOut)
    let center = seed + (mark - seed) * throwOut + up * (0.214 * bow + 0.15 * throwOut * (1 - open))
    let focus = clock.envelope(.announce, 12, 34, 75, 103)
    let first = t - 101
    let light = first >= 0 && first < 14 ? C(mark - up * 0.763, first + 1) : .zero
    illuminate(Impact(source: light, impulse: C(up, 0.67), tint: C(tint, 1)))
    let wave = smooth(first, 0, 32)
    let drift = clock.envelope(.announce, 63, 91, 145, 183)
    bend(
      axis, C(center, 0.39 * focus + 0.12 * drift),
      C(foot + axis * (0.92 + 0.73 * wave), 0.67 * 4 * wave * (1 - wave)),
      C(foot + axis * (0.36 + 0.48 * open), 0.32 * s.fan + 0.24 * s.land))

    if focus > 0 {
      let a = t * 0.102
      let wing = side * cos(a) + axis * sin(a)
      let size = focus * (0.082 + 0.039 * bow)
      veilCrystal(center, up * (1.52 * size), wing * size, cross(up, wing) * size,
                  view, V(0.76, 1, 0.12), focus)
      // Split the light at the brow. Each ray has two polished faces and
      // a sharp return edge which tracks the opening hands.
      for sign: Float in [-1, 1] {
        let start = root + up * (0.61 + 0.31 * s.pitch) + axis * 0.24
        let tail = start + side * (sign * (0.061 + 0.22 * s.fan))
        let power = focus * (1 - smooth(t, 64, 91))
        guard power > 0 else { continue }
        let sun = C(0.98, 1, 0.46, power)
        let sea = C(0.015, 0.89, 0.48, power)
        var lo = tail, hi = tail, spine = tail
        for j in 1...16 {
          let f = Float(j) / 16
          let sweep = 4 * f * (1 - f)
          let angle = sign * (1.28 - 2.15 * f + 0.031 * (t - 37))
          let radial = side * (sign * cos(angle)) + axis * (sign * sin(angle))
          let reach = 0.13 + 0.34 * draw + 0.09 * throwOut
          let p = tail + (center - tail) * f + (radial * reach + up * (0.18 * bow)) * sweep
          let w = (axis * cos(angle) - side * sin(angle)) * (0.042 * sweep * power)
          let ridge = p + radial * (0.034 * sweep * power)
          quad(lo, p - w, ridge, spine, sea, sun)
          quad(spine, ridge, p + w, hi, sun, sea)
          lo = p - w
          hi = p + w
          spine = ridge
        }
      }
    }

    // A bowed, pleated screen. The two wings swing on vertical hinges.
    // Fold back to an edge on release and lift clear in outside-in pairs.
    let tangent = normalize(side + axis * 0.32)
    let normal = cross(up, tangent)
    for index in -3...3 {
      let i = dot(tangent, view) > 0 ? index : -index
      let k = Float(i)
      let distance = abs(k)
      let unfold = smooth(t, 51 + 6 * distance, 84 + 17 * distance / 3)
      let release = smooth(t, 154 - 5 * distance, 192 - 5 * distance)
      let opacity = smooth(unfold, 0, 0.33) * (1 - release)
      guard opacity > 0 else { continue }
      let sideSign: Float = k < 0 ? -1 : 1
      let tilt = sideSign * (1.32 * (1 - unfold) - 1.46 * release + distance * 0.12)
      let across = tangent * cos(tilt) - normal * sin(tilt)
      let facing = normal * cos(tilt) + tangent * sin(tilt)
      let out = k * (0.201 * unfold + 0.007 * release + 0.007 * settle)
      let advance = -0.012 * k * k - 0.11 * (1 - unfold) + 0.046 * settle
      let rise = 0.31 * release + 0.082 * (1 - unfold) * distance
      let p = center + tangent * out + normal * advance + up * rise
      let reach = (0.763 - 0.022 * distance * distance) * unfold * (1 - 0.43 * release)
      let span = 0.101 * unfold
      let gleam = (t - 123) / 24 - 0.19 * k
      // The seed splits into a lozenge across all seven flutes. Each
      // segment follows the two slopes of its own pane as it hinges.
      let split = smooth(t, 80 + 4 * distance, 96 + 4 * distance)
      let inlay = split * (1 - smooth(t, 135, 162))
      screenFlute(p, across, facing, view, reach, span, gleam, opacity, seal, k, inlay)
      if i == 0 && inlay > 0 {
        let w = 0.083 * inlay + 0.037 * seal
        veilCrystal(p, up * (1.89 * w), across * w, facing * w, view, V(0.83, 1, 0.15), inlay)
      }
      let contact = p - up * reach
      let pool = (1 - smooth(contact.y, 0.11, 0.61)) * opacity
      if pool > 0 {
        // The cuts throw a splayed spectrum onto the turf. Keep the
        // caustic on the floor when the crystal lifts away.
        let base = V(contact.x, foot.y, contact.z)
        // Let each footprint grow with its pane, hold after the seal,
        // then draw back to the hinge as the outer pairs lift first.
        let length = 0.36 * unfold * (1 - release) + 0.16 * seal
        let ray = axis - tangent * (0.076 * k)
        let w = across * (span * 0.83)
        let tip = base - ray * length
        let color = V(0.38 - 0.12 * k, 1, 0.45 + 0.14 * k)
        quad(base - w, base + w, tip + w * 0.45, tip - w * 0.45, C(color, 0.53 * pool), C(color, 0))
        strip([tip, base, base + ray * 0.2], [.zero, w, .zero], C(color, 0.51 * pool), 1)
      }

      // Six catches in the cartridge's 6, 5, 7, 6, 6 cadence.
      if i != 0 {
        let n = i > 0 ? i - 1 : 2 - i
        let delay: Float = [0, 6, 11, 18, 24, 30][n]
        let y: Float = [0, 0.41, -0.66, 0.76, -0.34, -0.66][n]
        let age = t - 107 - delay
        let flash = smooth(age, -5, 0) * (1 - smooth(age, 0, 12))
        if flash > 0 {
          let spot = p + up * (reach * y) + facing * (0.05 + 0.009 * age)
          let w = 0.036 * flash
          veilCrystal(spot, up * (5.4 * w), across * w, facing * w, view, tint, flash)
          veilCrystal(spot, across * (3.8 * w), up * w, facing * w, view, V(1, 0.94, 0.29), flash)
        }
      }
    }
  }

  private mutating func screenFlute(
    _ p: V, _ across: V, _ normal: V, _ view: V, _ height: Float, _ span: Float,
    _ gleam: Float, _ opacity: Float, _ seal: Float, _ index: Float, _ inlay: Float
  ) {
    let up = V(0, 1, 0)
    let sun = C(0.91, 1, 0.54, 0.89 * opacity)
    let malachite = C(0.012, 0.34, 0.23, 0.72 * opacity)
    let edge = C(0.18, 1, 0.56, 0.86 * opacity)
    let half = across * span
    let ridge = normal * (span * (0.49 + 0.32 * seal))
    let top = p + up * height
    let bottom = p - up * height
    // A diamond section with a raised ridge on both sides. The sky
    // reflection travels over each face at a slightly different height.
    for face: Float in [-1, 1] {
      let spine = dot(normal, view) < 0 ? -ridge * face : ridge * face
      let far = face < 0
      let high = p + up * (0.84 * height)
      let low = p - up * (0.84 * height)
      let crest = p + spine
      for sign: Float in [-1, 1] {
        let outer = half * sign
        let a = low + outer
        let b = high + outer
        let shine = dot(view, across) * sign
        let light = 0.5 + 0.5 * shine
        let tint = V(0.038 + 0.58 * light, 1, 0.58 - 0.44 * light)
        let glass = C(tint, (far ? 0.068 : 0.19 + 0.1 * light) * opacity)
        let shade = C(0.013, 0.59, 0.43, (far ? 0.08 : 0.21) * opacity)
        quad(a, b, high + spine, low + spine, shade, glass)
        if far { continue }
        quad(b, top, high + spine, crest + up * (0.73 * height), edge, glass)
        quad(a, bottom, low + spine, crest - up * (0.73 * height), malachite, edge)
        let lip = (spine - outer) * 0.13
        quad(a, b, b + lip, a + lip, malachite, edge)
        quad(b, top, top - up * (0.05 * height), b + lip, sun, edge)
        quad(a, bottom, bottom + up * (0.05 * height), a + lip, edge, sun)
        if inlay > 0 {
          let centerHeight = 0.114 * (3.5 - abs(index))
          let edgeHeight = 0.114 * (3.5 - abs(index + 0.5 * sign))
          let strength = opacity * inlay
          let gold = C(1, 0.93, 0.22, 0.89 * strength)
          let jade = C(0.009, 0.38, 0.16, 0.62 * strength)
          for y: Float in [-1, 1] {
            let u = crest + up * (y * centerHeight)
            let v = p + outer + up * (y * edgeHeight)
            let lip = up * (y * 0.03 * inlay)
            quad(u - lip, v - lip, v, u, jade, gold)
            quad(u, v, v + lip * 0.57, u + lip * 0.57, gold, C(tint, 0))
          }
        }
        let u = gleam + 0.055 * sign
        let specular = opacity * (1 - smooth(abs(u), 0.54, 0.77))
        if specular > 0 {
          let line = crest + up * (height * gleam)
          let corner = p + outer + up * (height * (u + 0.055 * sign))
          let width = up * (0.087 * height)
          quad(line - width, corner - width, corner, line, C(tint, 0), C(0.77, 1, 0.91, specular))
          let fire = C(0.94, 1, 0.68, specular)
          quad(line, corner, corner + width * 0.39, line + width * 0.39, fire, C(tint, 0))
        }
      }
      if !far {
        let glow = (0.31 + 0.52 * seal) * opacity
        strip([bottom, low + spine, high + spine, top], [.zero, half * 0.32, half * 0.32, .zero],
              C(0.39, 1, 0.74, glow), 1)
      }
    }
  }
}

extension BattleInk {
  private mutating func mirrorGuard(_ beat: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    let t = beat.age
    guard t > 16 && t < 189 else { return }
    let clock = beat.timeline
    let m = MirrorCast(clock)
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let near = side * beat.side
    let home = root - axis * m.advance - near * m.lateral - up * m.lift
    let blue = V(0.085, 0.39, 1)
    let catchTime = t - 64
    let hit = t - 107
    let take = smooth(t, 16, 64)
    let pass = smooth(t, 64, 88)
    let thrust = smooth(t, 88, 107)
    let release = smooth(t, 144, 189)
    let face = MirrorFace(hit)

    // Palm pads in the guard's pre-turn frame, just outside the fingers.
    // Move the hub from hand to hand. The finished shield is mounted on
    // the arena mark so the recoil can pull both hands clear of the back.
    let lead = near * 0.15 + up * 0.848 + axis * 0.314
    let rear = -near * 0.108 + up * 0.864 + axis * 0.283
    let arc = 4 * pass * (1 - pass)
    let carry = root + lead + (rear - lead) * pass + axis * (0.17 * arc) - up * (0.13 * arc)
    let strike = home + axis * 0.89 + up * 0.76 + side * 0.046
    let hub = carry + (strike - carry) * thrust + axis * face.travel
    let yaw = 0.81 * (1 - pass) - 0.75 * arc + MirrorFace.angle * thrust
    let across = side * cos(yaw) + axis * sin(yaw)
    let normal = cross(up, across)
    let roll = 1.66 * (1 - take) + 0.83 * pass - 0.94 * thrust + face.twist + 0.69 * release
    let ring = smooth(t, 48, 77)
    let radius = 0.21 * ring * (1 - thrust) + face.radius * thrust
    let gain = smooth(t, 48, 64) * (1 - release)

    // Two contacts, reconstructed even if a display tick skips the catch.
    // The impulse changes ends with the handoff. No attack reaches the foe.
    if catchTime >= 0 && catchTime < 14 {
      let atCatch = MirrorCast(MoveTimeline(age: 64, hit: -1))
      let contact = home + axis * atCatch.advance + near * atCatch.lateral + up * atCatch.lift
      let socket = contact + lead
      illuminate(Impact(source: C(socket, catchTime + 1), impulse: C(-axis, 0.44), tint: C(blue, 1)))
    } else if hit >= 0 && hit < 14 {
      let lock = strike + normal * MirrorFace(0).depth
      illuminate(Impact(source: C(lock, hit + 1), impulse: C(normal, 0.86), tint: C(blue, 1)))
    } else {
      illuminate(Impact(tint: C(blue, 1)))
    }
    let back = smooth(catchTime, -16, 21)
    let push = smooth(hit, 0, 30)
    let turf = V(home.x, 0.062, home.z)
    if t < 88 {
      bend(-axis, C(turf + axis * (0.98 - 1.25 * back), 0.46 * 4 * back * (1 - back)),
           C(carry, 0.23 * clock.envelope(.announce, 49, 64, 69, 88)))
    } else {
      let load = clock.envelope(.announce, 88, 102, 106, 118)
      bend(axis, C(hub, 0.43 * load),
           C(turf + axis * (0.8 + 1.03 * push), 0.8 * 4 * push * (1 - push)),
           C(turf + axis * 0.47, 0.33 * m.brace + 0.53 * m.recoil))
    }

    // Two curved rails of quicksilver are drawn up around the wrists.
    // Follow their tips all the way into the same palm before the turn.
    if t < 77 {
      for sign: Float in [-1, 1] {
        let f = max(0, (t - 16) / 48)
        let head = min(f, 1)
        let tail = smooth(t, 32, 77)
        let power = smooth(t, 16, 32) * (1 - smooth(t, 61, 77))
        var a = V.zero, b = V.zero, ridge = V.zero
        for j in 0...20 {
          let v = Float(j) / 20
          let u = tail + (head - tail) * v
          let angle = 2.76 * u + sign * 0.38
          let radial = near * (sign * cos(angle)) + axis * sin(angle)
          let tangent = axis * cos(angle) - near * (sign * sin(angle))
          let bow = 4 * u * (1 - u)
          let spread = (0.61 + 0.17 * sign) * (1 - u)
          let arch = axis * 0.267 + up * (0.29 + 0.23 * sign)
          let tip = turf + (carry - turf) * u + radial * spread + arch * bow
          let w = 0.054 * power * v * (2 - v)
          let lip = tangent * w
          let crown = tip + (up + radial) * (0.72 * w)
          if j > 0 {
            let steel = C(0.031, 0.12, 0.47, v * power)
            let ice = C(0.63, 0.97, 1, v * power)
            quad(a, tip - lip, crown, ridge, steel, ice)
            quad(ridge, crown, tip + lip, b, ice, C(blue, v * power))
          }
          a = tip - lip
          b = tip + lip
          ridge = crown
          if j == 20 {
            veilCrystal(tip, up * (1.83 * w), lip, radial * w, view, blue, power)
          }
        }
      }
    }
    guard gain > 0 else { return }

    // While the rear wrist turns under the hub, swing the halves of the
    // rim out over the knuckles, then seat them against the opening vanes.
    let sweep = clock.envelope(.announce, 59, 78, 92, 107)
    if sweep > 0 {
      let reach = 0.49 * sweep
      let span = 1.32 * sweep
      for sign: Float in [-1, 1] {
        var lo = V.zero, hi = V.zero, ridge = V.zero
        for j in 0...18 {
          let f = Float(j) / 18
          let a = (2 * f - 1) * span + 0.93 * pass - 0.41
          let ray = (up * cos(a) + side * sin(a)) * sign
          let bend = 4 * f * (1 - f)
          let p = hub + ray * (radius + 0.23 * sweep) + axis * (reach * bend)
          let w = 0.046 * bend * sweep
          let crest = p + axis * w
          if j > 0 {
            let silver = C(0.67, 0.94, 1, sweep)
            quad(lo, p - ray * w, crest, ridge, C(blue, sweep), silver)
            quad(ridge, crest, p + ray * w, hi, silver, C(0.02, 0.11, 0.48, sweep))
          }
          lo = p - ray * w
          hi = p + ray * w
          ridge = crest
        }
      }
    }

    // The mirror flexes from the boss outward on impact.
    // Lay in the distant vanes first so the silver rim occludes the seams.
    let depth = 0.29 * radius * (1 - thrust) + face.depth * thrust
    let start = atan2(dot(view, up), dot(view, across)) + Float.pi
    let step = Float.pi / 4
    let far = Int(round((start - roll) / step))
    for offset in [0, -1, 1, -2, 2, -3, 3, 4] {
      let k = Float(far + offset)
      let angle = k * step + roll
      let ray = across * cos(angle) + up * sin(angle)
      let tangent = up * cos(angle) - across * sin(angle)
      let unlatch = smooth(t, 141 + 5 * cos(2 * k * step), 184 + 5 * cos(2 * k * step))
      let fold = (1 - thrust) * 0.78 - 1.44 * unlatch
      let twist = tangent * cos(fold) + normal * sin(fold)
      let base = hub + ray * (0.105 * unlatch) + up * (0.24 * unlatch)
      let phase = 0.5 + 0.5 * sin(2 * angle + 0.069 * t)
      let skip = smooth(phase, 0.68, 1)
      let power = gain * (1 - unlatch)
      guard power > 0 else { continue }
      mirrorVane(base, ray * radius, twist * radius, normal * depth, skip, power, hit)
    }

    let core = hub + normal * depth
    let gem = gain * (1 - smooth(t, 142, 173))
    veilCrystal(core, up * (0.28 * radius), across * (0.24 * radius), normal * (0.11 * radius),
                view, V(0.044, 0.68, 1), gem)
    mirrorSkip(hit, strike, axis, side, view)
  }

  private mutating func mirrorVane(
    _ hub: V, _ radial: V, _ tangent: V, _ dome: V, _ shine: Float, _ power: Float, _ hit: Float
  ) {
    let navy = C(0.013, 0.033, 0.21, 0.89 * power)
    let blue = C(0.019, 0.15, 0.92, 0.79 * power)
    let sky = C(0.16 + 0.73 * shine, 0.61 + 0.36 * shine, 1, power)
    let white = C(0.86, 1, 1, power)
    let shoulder = hub + radial * 0.895
    let crown = shoulder + radial * 0.105 + dome * 0.094
    let rib = hub + radial * 0.27 + dome
    let boss = hub + dome * 1.17
    let rim = shoulder + dome * 0.28
    let belly = hub + radial * 0.71 + dome * 0.62
    let surge = smooth(hit, 0, 13)

    for sign: Float in [-1, 1] {
      let edge = tangent * sign
      let a = hub + radial * 0.25 + edge * 0.102 + dome * 0.66
      let b = hub + radial * 0.68 + edge * 0.256 + dome * 0.36
      let c = shoulder + edge * 0.357
      let d = c + dome * 0.19 - radial * 0.046
      // Deep blue undersides and a polished bevel around the glass.
      quad(hub, boss, rib, a, navy, sign > 0 ? sky : white)
      quad(a, rib, rib + radial * 0.048, a + radial * 0.046, navy, sky)
      let inner = C(0.017, 0.087, 0.89, 0.44 * power)
      let outer = C(0.05 + 0.56 * shine, 0.39 + 0.52 * shine, 1, (0.48 + 0.32 * shine) * power)
      quad(a, b, belly, rib, inner, outer)
      quad(b, d, rim, belly, outer, inner)
      quad(c, crown, rim, d, navy, sign > 0 ? white : sky)
      quad(c, crown, crown - dome * 0.25, c - dome * 0.25, blue, navy)
      quad(b, d, d - edge * 0.023, b - edge * 0.023, navy, sky)
      quad(a, b, b - edge * 0.023, a - edge * 0.009, blue, sky)
      // A compression wave runs from the boss to the scalloped lip.
      if surge > 0 && surge < 1 {
        let left = a + (d - a) * surge
        let right = rib + (rim - rib) * surge
        let w = radial * (0.071 * 4 * surge * (1 - surge))
        quad(left - w, right - w, right, left, C(0.16, 0.71, 1, 0), white)
      }
    }
    let w = tangent * 0.037
    quad(rib, belly, rim, belly + w, navy, sky)
    quad(rib, belly, rim, belly - w, white, blue)
    strip([rib, belly, rim], [.zero, w * 2.4, .zero], C(0.07, 0.46, 1, shine * power), 1)
  }

  // Three glints, seven frames apart. Each skips off a different part
  // of the convex mirror, reversing its normal velocity at contact.
  private mutating func mirrorSkip(
    _ hit: Float, _ strike: V, _ axis: V, _ side: V, _ view: V
  ) {
    guard hit > -8 && hit < 31 else { return }
    let up = V(0, 1, 0)
    let across = side * cos(MirrorFace.angle) + axis * sin(MirrorFace.angle)
    let normal = cross(up, across)
    let tint = V(0.17, 0.81, 1)
    for i in 0..<3 {
      let time = 7 * Float(i)
      let age = hit - time
      guard age > -8 && age < 17 else { continue }
      let mirror = MirrorFace(time)
      let hub = strike + axis * mirror.travel
      let x: Float = [0, -0.42, 0.29][i]
      let y: Float = [0, 0.39, -0.49][i]
      let offset = across * x + up * y
      let face = normalize(normal + offset * 0.53)
      let contact = hub + offset * mirror.radius + normal * (mirror.depth * (1 - x * x - y * y))
      let fade = smooth(age, -8, 0) * (1 - smooth(age, 5, 17))
      let smack = smooth(age, -3, 0) * (1 - smooth(age, 0, 6))
      let along = normalize(cross(face, up))
      let slope = cross(along, face)
      func skip(_ t: Float) -> V {
        let slide = (along * (-0.008 - 0.012 * x) + slope * (0.022 + 0.014 * y)) * t
        return contact + slide + face * (0.022 * abs(t)) - up * (0.00083 * t * t)
      }
      let p = skip(age)
      let width = along * ((0.042 + 0.046 * smack) * fade)
      let length = slope * ((0.071 + 0.145 * smack) * fade)
      veilCrystal(p, length, width, face * (0.046 * fade), view, tint, fade)
      var line = [V]()
      var widths = [V]()
      let trail = min(age + 8, 7)
      for j in 0...7 {
        let u = Float(j) / 7
        line.append(skip(age - trail * (1 - u)))
        widths.append(width * u)
      }
      strip(line, widths, C(tint, fade), 1)
    }
  }
}
