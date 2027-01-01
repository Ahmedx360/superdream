import simd

// The announcement can stretch or end early. Spend only the last part of
// the crossing on the blink clock and key the receiving body to its end.
private struct EonCue {
  let age, clock, hit, land, hold: Float

  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    clock = beat.running
    hit = beat.missed ? -1 : beat.impact
    hold = 1 - smooth(age, 221, 262)
    let travel: Float
    switch beat.move {
    case .mistBall: travel = 6
    case .extrasensory: travel = 2
    default: travel = 3
    }
    land = hit - travel - 3 * (1 - smooth(age, 55, 148))
  }

  var close: Float { smooth(hit, 0, hit - land) }

  func wind(_ a: Float, _ b: Float) -> Float {
    smooth(age, a, b) * hold * (1 - close)
  }

  func blow(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(land, a, b) * (1 - smooth(land, c, d))
  }

  var bank: Float { wind(23, 81) - wind(88, 151) }
  var fold: Float { wind(65, 137) }
  var sight: Float { wind(41, 108) }
  var twist: Float { sight * sin(clock * 0.072) }
}

extension BattleBeat {
  func poseEonRefraction(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let f = EonCue(self)
    let across = V2(-forward.y, forward.x)
    let snap = f.close * (1 - smooth(f.land, 3, 12))
    let settle = f.blow(9, 15, 17, 27)
    if casting {
      switch move {
      case .mirrorCoat:
        // Turn edge on, sink behind the silver, then shoulder it back out.
        let turn = f.wind(8, 68)
        let catchLight = f.wind(61, 138)
        p.yaw += side * (0.51 * turn - 0.68 * catchLight - 0.23 * snap)
        p.position += forward * (0.09 * turn - 0.24 * catchLight + 0.21 * snap)
        p.tilt += 0.18 * turn - 0.32 * catchLight + 0.21 * snap
        p.action.x += 0.24 * catchLight + 0.09 * settle
        p.action.y += 0.48 * snap
      case .lusterPurge:
        // Open both wings on the ascent. Fire from a locked glide and
        // let the recoil take the chest up before the feet come down.
        let dip = f.wind(9, 39) - f.wind(39, 71)
        let climb = smooth(f.age, 39, 129) * f.hold * (1 - smooth(f.land, 3, 16))
        let aim = f.wind(97, 186)
        p.lift += climb * (0.46 + 0.032 * sin(f.clock * 0.065)) + 0.08 * snap
        p.position += forward * (0.24 * aim - 0.13 * climb - 0.19 * snap)
        p.tilt += 0.23 * dip - 0.24 * climb + 0.39 * aim + 0.16 * settle
        p.action.x += 0.22 * dip + 0.24 * settle
        p.action.y += 0.67 * climb + 0.18 * aim
        p.action.z += side * 0.16 * f.bank
      case .mistBall:
        // Scoop low on one wing, roll across the lane and coast out wide.
        let cast = smooth(f.age, 92, 163) * f.hold * (1 - smooth(f.land, 0, 23))
        let turn = f.bank - 0.76 * cast
        p.position += across * (0.27 * turn)
        p.position += forward * (0.32 * cast - 0.11 * f.bank)
        p.yaw += side * (0.43 * turn + 0.17 * settle)
        p.action.z += side * 0.33 * turn
        p.lift += 0.17 * f.bank + 0.30 * cast + 0.095 * settle
        p.tilt += 0.21 * f.bank - 0.25 * cast + 0.14 * snap
        p.action.y += 0.63 * cast
        p.action.x += 0.16 * f.bank + 0.11 * f.blow(17, 23, 24, 27)
      case .extrasensory:
        let listen = f.wind(13, 57)
        p.yaw += side * (0.33 * listen - 0.41 * f.sight + 0.13 * f.twist)
        p.action.z += side * (0.19 * listen - 0.26 * f.sight)
        p.action.x += 0.16 * listen
        p.tilt += -0.16 * f.sight + 0.32 * snap - 0.07 * settle
        p.position += forward * (0.12 * f.sight + 0.10 * snap)
        p.action.y += 0.42 * snap
      default: return false
      }
      p.lift += 0.32 * abs(p.tilt)
      return true
    }

    guard f.land >= 0 else { return true }
    let jolt = f.blow(0, 2, 3, 9)
    let slide = f.blow(0, 8, 11, 27)
    let hop = min(1, max(0, (f.land - 2) / 12))
    switch move {
    case .mirrorCoat:
      p.position -= forward * (0.32 * slide)
      p.tilt -= 0.32 * jolt - 0.12 * settle
      p.yaw += side * 0.24 * slide
      p.action.x += 0.19 * jolt + 0.13 * settle
    case .lusterPurge:
      p.position -= forward * (0.43 * slide)
      p.lift += 1.06 * hop * (1 - hop)
      p.tilt -= 0.39 * jolt + 0.12 * slide - 0.22 * settle
      p.action.x += 0.22 * jolt + 0.26 * settle
    case .mistBall:
      let roll = 0.34 * slide - 0.24 * settle
      p.position += across * (0.61 * roll) - forward * (0.14 * slide)
      p.action.z += side * roll
      p.yaw += side * 1.42 * roll
      p.action.x += 0.26 * jolt
      p.lift += 0.51 * hop * (1 - hop)
    case .extrasensory:
      let wrench = 0.42 * jolt - 0.31 * f.blow(3, 8, 9, 18) + 0.12 * settle
      p.action.z += side * wrench
      p.yaw -= side * 1.32 * wrench
      p.position += across * (0.33 * wrench)
      p.action.x += 0.31 * jolt + 0.11 * settle
      p.lift += 0.13 * abs(wrench)
    default: return false
    }
    p.flash += (move == .lusterPurge ? 0.31 : 0.39) * jolt
    if knockout {
      p.flash += smooth(f.hit, 32, 61)
      p.lift += 0.57 * smooth(f.hit, 33, 78)
      p.scale *= 1 - smooth(f.hit, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  // Both Eon attacks start with a paired, swept leading edge. Latios
  // straightens it into a lens. Latias rolls it around the travelling seed.
  private mutating func eonWing(_ origin: V, _ span: V, _ sweep: V, _ tint: C) {
    let elbow = origin + span * 0.55 + sweep * 0.21
    let tip = origin + span + sweep
    let edge = sweep * 0.16
    strip([origin, elbow, tip], [.zero, edge, .zero], tint, 1)
    strip(
      [origin, elbow - edge, tip], [.zero, edge * 0.23, .zero],
      C(1, 0.99, 0.87, tint.w), 2)
  }

  mutating func eonRefraction(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    guard !beat.missed else { return }
    let f = EonCue(beat)
    let up = V(0, 1, 0)
    let wing = cross(axis, up)
    let source = root + up * 0.61 + axis * 0.45
    let mark = target - axis * 0.23 + view * 0.12
    let right = normalize(cross(up, view))
    let vertical = cross(view, right)
    let ready = f.wind(12, 66) + f.close
    guard ready > 0.001 else { return }
    switch beat.move {
    case .mirrorCoat:
      // Two halves of the coat flex inward, then the silver seam itself
      // flies back down the lane. No invented incoming projectile.
      let bow = f.wind(54, 148)
      let shine = ready * (1 - smooth(f.hit, 0, 6))
      let hinge = source - axis * (0.17 * bow)
      let high = up * (0.52 * shine)
      if shine > 0 {
        for sign: Float in [-1, 1] {
          let rim = hinge + wing * (sign * 0.51 * shine) + axis * (0.41 * bow - 0.14)
          quad(
            hinge - high, hinge + high, rim + high * 0.54, rim - high * 0.54,
            C(0.79, 0.98, 1, 0.65 * shine), C(0.16, 0.29, 0.95, 0.32 * shine))
          let glint = rim + high * (0.47 - 0.94 * smooth(f.age, 34, 168))
          let tip = hinge + high * (0.81 - 1.62 * smooth(f.age, 34, 168))
          let beam = vertical * (0.071 * shine)
          strip([tip, glint], [beam * 1.6, beam], C(0.85, 0.99, 1, shine), 1)
          sealGleam(glint, view, 0.12 * shine)
          strip(
            [hinge + high, glint, hinge - high], [.zero, axis * 0.039, .zero],
            C(0.75, 0.98, 1, shine), 2)
        }
      }
      let echo = ready * (1 - smooth(f.land, 0, 7))
      let edge = mark - axis * 0.19
      if echo > 0 {
        let seam = hinge + (edge - hinge) * f.close
        let width = axis * (0.032 + 0.13 * f.close)
        let reach = up * (0.48 * echo)
        strip(
          [seam - reach, seam, seam + reach], [.zero, width, .zero],
          C(1, 0.92, 1, echo), 1)
        // Retain a tapered reflection of the silver for a few frames.
        // The actual crossing can be as short as three display ticks.
        if f.close > 0 {
          let release = smooth(f.land, 0, 7)
          let tail = hinge + (seam - hinge) * release
          let middle = 0.5 * (tail + seam)
          strip(
            [tail, middle, seam], [.zero, reach * 0.46, reach],
            C(0.39, 0.67, 1, 0.67 * echo), 1)
          strip(
            [tail, middle, seam], [.zero, reach * 0.09, reach * 0.16],
            C(1, 0.97, 1, echo), 2)
        }
      }
      if f.land >= 0 && f.land < 22 {
        // The two halves meet at the target, cleave down the hinge and
        // peel apart. A short skid bends the grass under the receiver.
        let jolt = f.land
        illuminate(
          Impact(source: C(edge, jolt + 1), impulse: C(axis, 0.63), tint: C(0.43, 0.72, 1, 1)))
        bend(axis, C(edge + axis * 0.38, 0.58 * f.blow(0, 5, 7, 21)))
        sealGleam(edge, view, 0.32 * (1 - smooth(jolt, 0, 8)))
        for i in 0..<8 {
          let k = Float(i)
          let sign: Float = i < 4 ? -1 : 1
          let u = min(1, jolt / (14 + 5 * sin(2.2 * k)))
          let r = 0.131 * MoveSculpt.arc(u, 0, 1)
          guard r > 0 else { continue }
          let flight = right * (sign * (0.61 + 0.34 * cos(k))) + view * 0.16
          let lift = (1.41 + 1.03 * sin(k * 3.49)) * u * (1 - u)
          let shard = edge + flight * u + up * (lift - u * u * (edge.y - 0.12))
          let a = k + 4 * sign * u
          let long = (vertical * cos(a) + right * sin(a)) * r
          let short = (right * cos(a) - vertical * sin(a)) * (0.56 * r)
          let tint = C(0.32, 0.49, 1, 0.8)
          let silver = C(0.86, 1, 1, 1)
          quad(shard - long, shard - short, shard + long, shard, tint, silver)
          quad(shard + long, shard + short, shard - long, shard, silver, tint)
        }
      }
    case .extrasensory:
      // Opposing eyelids shear out of register, pinch shut and recoil
      // through one another in time with the head wrench.
      let pressure = ready * (1 - smooth(f.land, 3, 17))
      guard pressure > 0 else { return }
      let angle = 0.54 * f.twist + 0.84 * f.blow(0, 3, 4, 11)
      // Tip the gaze towards the eye of the camera. From the far side
      // a plane normal to the attack would be edge-on behind the head.
      let gaze = normalize(view * 0.79 - axis * 0.21)
      let horizontal = normalize(cross(up, gaze))
      let y = cross(gaze, horizontal)
      let across = y * sin(angle) + horizontal * cos(angle)
      let normal = y * cos(angle) - horizontal * sin(angle)
      let center = mark + view * 0.32 - axis * 0.067
      let pinch = 1 - f.close - 0.48 * f.blow(0, 4, 5, 16)
      let shear = f.blow(0, 4, 5, 16)
      let height = 0.16 + 0.27 * f.sight
      let focus = f.sight * (1 - f.close)
      if focus > 0 {
        let iris = center + across * (0.124 * f.twist)
        let r = 0.168 * focus
        arcLight(iris, view, 1.61 * r, C(1, 0.34, 0.068, 0.54 * focus))
        var pupil = MoveSculpt(view)
        pupil.ball(
          iris, across * (r * 0.61), normal * r, gaze * (r * 0.53),
          .init(V(0.34, 0.049, 0.018), V(1, 0.62, 0.038), V(1, 0.83, 0.26), 0.72))
        pupil.paint(&self)
        let slit = iris + gaze * (r * 0.56)
        strip(
          [slit - normal * r, slit, slit + normal * r], [.zero, across * (0.32 * r), .zero],
          C(0.25, 0.013, 0.084, focus), 0)
      }
      for sign: Float in [-1, 1] {
        var lid = [V]()
        var width = [V]()
        let span = across * (pressure * (0.57 + shear * 0.29))
        let arch = normal * (sign * pinch * height)
        let shift = sign * (0.18 * f.twist + 0.39 * shear)
        for j in 0...14 {
          let u = Float(j) / 7 - 1
          let bow = 1 - u * u
          lid.append(center + span * u + arch * bow + across * (shift * (0.57 + 0.43 * bow)))
          width.append(normal * (0.073 * pressure * bow))
        }
        strip(lid, width, C(1, 0.51, 0.092, pressure), 1)
        strip(lid, width.map { $0 * 0.29 }, C(1, 0.94, 0.59, pressure), 2)
      }
      if f.land >= 0 {
        let squeeze = 1 - smooth(f.land, 0, 7)
        arcLight(center, view, 0.42, C(1, 0.31, 0.037, 0.72 * squeeze))
        bend(wing, C(target + wing * (0.51 * shear), 0.38 * shear))
      }
    default: break
    }
  }

  mutating func eonCast(_ beat: BattleBeat, _ origin: V, _ target: V, _ axis: V, _ view: V) {
    guard !beat.missed else { return }
    let f = EonCue(beat)
    let wing = cross(axis, V(0, 1, 0))
    let mark = target - axis * 0.31 + view * (beat.side > 0 ? 0.29 : 0.47)
    let ready = f.wind(12, 66) + f.close
    guard ready > 0.001 else { return }
    if beat.move == .mistBall {
      mistBallPlumes(f, origin, mark, axis, wing, view, ready)
    } else {
      lusterLens(f, origin, mark, axis, wing, view, ready)
    }
  }

  // A cold lens splits the caster's light into two caustics. They converge
  // as the beak releases the ray, then peel off the defender in glassy fans.
  private mutating func lusterLens(
    _ f: EonCue, _ origin: V, _ mark: V, _ axis: V, _ wing: V, _ view: V, _ ready: Float
  ) {
    let up = V(0, 1, 0)
    let focus = origin + axis * (0.26 + 0.12 * f.fold)
    let light = ready * (1 - smooth(f.land, 1, 13))
    let flare = f.blow(-2, 1, 4, 14)
    let ice = V(0.16, 0.61, 1)
    let indigo = V(0.51, 0.24, 1)
    let angle = 0.31 + 2.46 * smooth(f.age, 42, 171) + 0.11 * sin(f.clock * 0.069)
    let span = wing * cos(angle) + up * sin(angle)
    let blade = up * cos(angle) - wing * sin(angle)
    if light > 0 {
      let first = vertices.count
      let fold = f.fold + f.close
      let spread = min(max(0.48, focus.y * 0.89), 0.91 - 0.36 * fold) * light
      let edge = focus + axis * 0.16
      let radius = (0.14 + 0.22 * fold + 0.11 * flare) * light
      for side: Float in [-1, 1] {
        let tint = side > 0 ? ice : indigo
        let sweep = blade * (0.49 * side * light) - axis * (0.57 * spread)
        eonWing(focus, span * (side * spread), sweep, C(tint, light))
        // Two bevels catch in succession while the lens banks.
        for i in 0..<10 {
          let a = Float(i) * .pi / 10
          let b = a + .pi / 10
          let v = (span * cos(a) + blade * sin(a)) * side
          let w = (span * cos(b) + blade * sin(b)) * side
          let p = edge + v * radius
          let q = edge + w * radius
          let rim = C(tint, 0.62 * light)
          let glow = C(0.75, 0.9, 1, 0.51 * light)
          quad(focus, p, q, focus, glow, rim)
          quad(edge + axis * 0.19, q, p, edge + axis * 0.19, glow, rim)
          quad(p, q, q + w * 0.036, p + v * 0.036, glow, rim)
        }
        let tip = edge + span * (side * radius)
        sealGleam(tip, view, 0.19 * light)
      }
      arcLight(edge, view, 0.52, C(ice, 0.44 * light))
      anchorPlates(from: first, at: focus)
      let cast = f.wind(94, 189) + f.close
      if cast > 0 {
        let ray = vertices.count
        let end = edge + (mark - edge) * (0.64 * cast + 0.36 * f.close)
        let mid = (edge + end) * 0.5
        let h = up * ((0.043 + 0.11 * flare) * cast)
        for side: Float in [-1, 1] {
          let offset = span * (0.84 * side * radius)
          let arc = mid + blade * (0.19 * side * (1 - f.close))
          let tint = side > 0 ? ice : indigo
          strip([edge + offset, arc, end], [h * 0.59, h, h * 0.47], C(tint, light * cast), 1)
        }
        strip([edge, mid, end], [h, h * 0.53, h], C(0.92, 1, 1, light * cast), 2)
        // Pin each cross section to its point on the beam. The lane
        // stretches between large combatants, while the glass stays rigid.
        let a = BattleStage.lane(V2(focus.x, focus.z))
        let b = BattleStage.lane(V2(end.x, end.z))
        for i in ray..<vertices.count {
          vertices[i].brush.w = -100 - (a + (b - a) * vertices[i].brush.x)
        }
        arcLight(end, view, 0.29 + 0.46 * flare, C(ice, light * cast * 0.82))
      }
    }
    guard f.land >= 0, f.land < 32 else { return }
    illuminate(Impact(source: C(mark, f.land + 1), impulse: C(axis, 0.94), tint: C(ice, 1)))
    let split = f.blow(0, 4, 10, 29)
    guard split > 0 else { return }
    let fan = smooth(f.land, 0, 25)
    let first = vertices.count
    let foot = V(mark.x, 0.05, mark.z)
    let screen = normalize(cross(up, view))
    let spread = normalize(screen + wing * 0.24)
    let wave = wing * (1.28 * fan)
    bend(axis, C(foot, 0.58 * flare), C(foot + wave, 0.72 * split), C(foot - wave, 0.72 * split))
    for i in 0..<10 {
      let n = Float(i)
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let theta = 0.11 + 0.36 * floor(n * 0.5) + 0.24 * fan
      let direction = normalize(spread * (cos(theta) * side) + up * sin(theta) + view * 0.23)
      let rim = cross(view, direction)
      let width = rim * ((0.071 + 0.042 * sin(n * 2.12)) * split)
      let base = mark + direction * (0.14 + 0.72 * fan)
      let elbow = base + direction * (0.38 * split) + axis * (0.28 * fan)
      let tip = base + direction * ((0.83 + 0.31 * cos(n * 2.1)) * split) + axis * (0.13 * fan)
      let tint = i.isMultiple(of: 3) ? ice : indigo
      quad(base, elbow + width, tip, elbow, C(tint, split), C(1, 1, 1, split))
      quad(base, elbow, tip, elbow - width, C(0.73, 1, 1, split), C(tint, 0.82 * split))
      if i.isMultiple(of: 3) { sealGleam(tip, view, 0.12 * split) }
    }
    anchorPlates(from: first, at: mark)
  }

  // A pearl borne on swept plumes, then the same vanes roll out in
  // opposite directions while the rose mist collapses onto the ground.
  private mutating func mistBallPlumes(
    _ f: EonCue, _ origin: V, _ mark: V, _ axis: V, _ wing: V, _ view: V, _ ready: Float
  ) {
    let mist = ready * (1 - smooth(f.land, 9, 32))
    guard mist > 0 else { return }
    let up = V(0, 1, 0)
    let right = normalize(cross(up, view))
    let vertical = cross(view, right)
    let u = 0.63 * f.wind(79, 197) + f.close
    let arc = 4 * u * (1 - u)
    let source = origin + axis * 0.37
    let center = source + (mark - source) * u + (up * 0.29 - wing * 0.33) * arc
    let peel = smooth(f.land, 0, 21)
    let spin = f.clock * 0.051 + 3.74 * u + 2.44 * peel
    let seed = mist * (1 - smooth(f.land, 0, 11))
    let rose = V(1, 0.21, 0.40)
    let pearl = V(1, 0.89, 0.76)
    if seed > 0 {
      let first = vertices.count
      let r = seed * (0.16 + 0.12 * f.fold + 0.11 * f.close)
      let pole = center + axis * r
      for i in 0..<16 {
        let a = spin + Float(i) * .pi / 8
        let b = a + .pi / 8
        let p = center + (wing * cos(a) + up * sin(a)) * r
        let q = center + (wing * cos(b) + up * sin(b)) * r
        let color = C(rose + (pearl - rose) * (0.41 + 0.26 * cos(a)), 0.78 * seed)
        quad(pole, p, q, pole, C(pearl, seed), color)
        quad(center - axis * r, q, p, center - axis * r, C(rose, 0.75 * seed), color)
      }
      arcLight(center + view * r, view, r * 1.74, C(1, 0.61, 0.63, seed))
      sealGleam(center + (view + vertical * 0.38) * r, view, 0.17 * seed)
      anchorPlates(from: first, at: center)
    }
    let radius = (0.27 + 0.13 * f.fold + 0.82 * peel) * ready
    for i in 0..<8 {
      let n = Float(i)
      let angle = spin + n * .pi / 4
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let sweep = wing * cos(angle) + up * sin(angle)
      let corona = right * cos(angle) + view * sin(angle)
      let radial = sweep * (1 - peel) + corona * peel
      let rim = up * cos(angle) - wing * sin(angle)
      var base = center + radial * radius - up * (0.28 * peel)
      base.y = max(0.13, base.y)
      let drag = 0.09 + 0.38 * arc - 0.25 * peel
      let turn = 0.32 + 0.16 * sin(n) + 0.19 * peel
      let tip = base + (rim * turn - axis * drag + up * (0.53 * peel)) * mist
      let barb = (sweep * 0.078 + up * (0.045 * peel)) * mist
      let knot = base + (tip - base) * 0.5 - radial * (0.072 * mist)
      let shade = side > 0 ? rose : V(0.7, 0.4, 0.99)
      let gleam = C(1, 0.95, 0.97, mist)
      let first = vertices.count
      quad(base, knot - barb, tip, knot, C(shade, mist), gleam)
      quad(base, knot, tip, knot + barb, gleam, C(shade, mist))
      if peel > 0 {
        let reach = base + right * (cos(angle) * peel * 0.67)
        let breeze = radial * (0.053 * peel)
        strip([base, tip, reach], [.zero, breeze, .zero], C(shade, peel * mist), 1)
        if side > 0 { sealGleam(reach, view, 0.13 * peel * mist) }
      }
      anchorPlates(from: first, at: center)
      let curl = 0.18 + 0.11 * arc + 0.31 * peel
      let wisp = base - axis * (0.12 * arc) - radial * (0.21 * peel)
      vaporLobe(wisp, right, vertical, V2(curl, 0.91 * curl), shade, pearl, 0.49 * mist, n + spin)
    }
    if f.land >= 0 {
      let crosswind = wing * (1.04 * peel)
      let foot = V(mark.x, 0.05, mark.z)
      let burst = f.blow(0, 3, 6, 17)
      bend(axis, C(foot, burst), C(foot - crosswind, mist * peel), C(foot + crosswind, mist * peel))
      illuminate(Impact(source: C(mark, f.land + 1), impulse: C(axis, 0.81), tint: C(rose, 1)))
    }
  }
}
