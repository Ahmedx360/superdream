import simd

private func cryArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// A pair of stomps, each driving a separate compression. Keep a pocket of
// air ahead of the first one until the HP write. An early write needs a
// longer crossing, leaving less time for the step back to guard.
private struct Uproar {
  let cue: MoveTimeline
  let side, live, delay: Float
  let knockout: Bool
  var strike: Float { cue.hit - delay }

  init(_ b: BattleBeat) {
    cue = MoveTimeline(age: b.performanceAge, hit: b.missed ? -1 : b.impact)
    side = b.side
    knockout = b.knockout
    live = 1 - smooth(b.age, 218, 262)
    delay = 2 + (7 * (1 - smooth(b.performanceAge, 70, 139) * live)).rounded()
  }

  // VigorothRig.display draws the arms apart at 49, bites down between
  // 78 and 98, then lets the bib and forelock swing through the release.
  func cast(_ clock: MoveTimeline) -> Pose {
    let t = clock.age
    let h = clock.hit
    let hold = 1 - smooth(h, 0, 12)
    let crouch = clock.envelope(.announce, 4, 36, 45, 64) * hold
    let haul = clock.envelope(.announce, 32, 60, 64, 78) * hold
    let step = cryArc(t, 59, 78) * hold
    let switchFeet = cryArc(t, 82, 98) * hold
    let first = clock.envelope(.announce, 68, 78, 80, 90) * hold
    let second = clock.envelope(.announce, 89, 98, 101, 120) * hold
    let drive = clock.envelope(.announce, 60, 78, 215, 262) * hold
    let reach = clock.envelope(.announce, 83, 98, 205, 252) * hold
    let chatter = sin((t - 100) * 0.48) * reach
    let hurry = (1 - smooth(t, 59, 78)) * clock.envelope(.hit, 0, 4, 5, 11)
    let kick = clock.envelope(.hit, 0, 7, 9, 21) * (1 - 0.66 * hurry)
    let catchFoot = clock.envelope(.hit, 10, 15, 16, 24)
    let recover = cryArc(h, 20, 32)
    let stamp = first + second
    // Pitch into the step, then take the load through compression.
    // The levelled paws and the unskinned soles both reach zero lift.
    let plant =
      clock.envelope(.announce, 74, 78, 80, 85)
      + clock.envelope(.announce, 94, 98, 101, 107)
    var p = Pose(position: .zero, yaw: side * (0.27 * crouch - 0.31 * step + 0.23 * switchFeet))
    p.yaw += side * (-0.21 * first + 0.19 * second - 0.15 * kick + 0.072 * catchFoot)
    p.position.x = side * (0.072 * haul - 0.103 * drive + 0.153 * reach - 0.06 * kick)
    p.position.y = -0.17 * haul + 0.135 * drive + 0.13 * reach + 0.058 * stamp
    p.position.y += 0.18 * hurry - 0.185 * kick - 0.068 * catchFoot + 0.031 * recover
    p.tilt = 0.21 * crouch - 0.23 * haul + 0.18 * first - 0.13 * switchFeet
    p.tilt += 0.21 * second - 0.064 * drive + 0.024 * chatter + 0.14 * hurry
    p.tilt += -0.24 * kick + 0.18 * catchFoot
    p.action.x = 0.22 * crouch + 0.18 * stamp + 0.19 * catchFoot
    let shout = 0.54 * drive + 0.4 * stamp - 0.31 * switchFeet + 0.06 * chatter
    p.action.y = min(1, shout + 0.31 * kick + 0.76 * hurry)
    p.action.z = side * (0.12 * haul - 0.14 * first + 0.1 * second - 0.12 * kick)
    p.tilt *= 1 - plant * hold
    p.action.z *= 1 - plant * hold
    p.lift = 0.17 * step + 0.115 * switchFeet + 0.128 * cryArc(h, 0, 14) + 0.06 * recover
    p.lift += max(0.34 * p.tilt, -0.19 * p.tilt) + 0.15 * abs(p.action.z)
    return p
  }

  var recoil: Pose {
    let h = strike
    let clock = MoveTimeline(age: cue.age, hit: h)
    let brace = cue.envelope(.announce, 77, 127, 219, 261) * (1 - smooth(h, 0, 5))
    let fold = clock.envelope(.hit, 0, 2, 3, 7)
    let whip = clock.envelope(.hit, 2, 6, 7, 13)
    let skid = clock.envelope(.hit, 11, 14, 15, 20)
    let u = min(1, max(0, clock.phase(.hit, 2, 11)))
    let air = 4 * u * (1 - u)
    let back = knockout ? 0 : smooth(cue.hit, delay + 17, 35)
    let hop = 4 * back * (1 - back)
    let plant = knockout ? 0 : cue.envelope(.hit, 31, 35, 35, 37)
    let retreat = (0.49 * u * (1.66 - 0.66 * u) + 0.116 * smooth(h, 13, 18)) * (1 - back)
    var p = Pose(position: .zero, yaw: side * (-0.19 * fold + 0.38 * whip - 0.15 * hop))
    p.position = V2(side * (0.21 * retreat + 0.051 * air), -retreat - 0.056 * fold)
    p.tilt = 0.09 * brace + 0.107 * fold - 0.32 * whip + 0.16 * skid - 0.12 * hop + 0.062 * plant
    p.action.x = 0.12 * brace + 0.23 * fold + 0.26 * skid + 0.095 * plant
    p.action.z = side * (0.11 * fold - 0.24 * air + 0.094 * skid)
    p.lift = 0.034 * brace + 0.058 * fold + 0.32 * air + 0.058 * skid + 0.14 * hop + 0.025 * plant
    p.flash = 0.42 * clock.envelope(.hit, 0, 1, 3, 9)
    if knockout {
      let slump = clock.envelope(.hit, 15, 23, 32, 49)
      p.tilt += 0.205 * slump
      p.action.x += 0.21 * slump
      p.lift += 0.077 * slump + 0.55 * smooth(cue.hit, 33, 77)
      p.flash += smooth(cue.hit, 32, 61)
      p.scale *= 1 - smooth(cue.hit, 50, 78)
    }
    return p
  }
}

// The singer hears the same three calls. Each weight catches a little
// earlier on the short return path. Both crowns fall on the same frame.
private struct PerishSong {
  let cue: MoveTimeline
  let side: Float

  init(_ b: BattleBeat) {
    cue = MoveTimeline(age: b.age * (215 / b.statusDuration), hit: -1)
    side = b.side
  }

  func call(_ i: Int) -> Float { i == 0 ? 65 : i == 1 ? 97 : 135 }

  func arrive(_ i: Int, _ home: Bool) -> Float {
    let t: Float = i == 0 ? 111 : i == 1 ? 137 : 162
    return home ? t - (i == 2 ? 5 : 13) : t
  }

  func pose(_ casting: Bool) -> Pose {
    let t = cue.age
    let draw = casting ? cue.envelope(.announce, 3, 37, 41, 59) : 0
    let voice = casting ? cue.envelope(.announce, 43, 65, 147, 182) : 0
    // Follow AltariaRig.call's three unequal lifts of the bill.
    var note = cue.envelope(.announce, 48, 65, 69, 83)
    note += 0.64 * cue.envelope(.announce, 86, 97, 99, 112)
    note += 0.87 * cue.envelope(.announce, 115, 135, 143, 171)
    let trill = note * voice
    let turn = sin((t - 72) * 0.064) * voice
    let a = arrive(0, casting)
    let b = arrive(1, casting)
    let c = arrive(2, casting)
    let flinch = cue.envelope(.announce, a, a + 5, a + 6, a + 19)
    let pull = cue.envelope(.announce, b, b + 8, b + 10, b + 23)
    let bind = cue.envelope(.announce, a, b, c, 183)
    let hang = cue.envelope(.announce, c, 169, 171, Knell.landing)
    let drop = cue.envelope(.announce, 174, 182, 185, 201)
    let right = cue.envelope(.announce, 187, 198, 199, 210)
    let sway = (0.74 * flinch - pull + 0.53 * hang) * (casting ? 0.67 : 1)
    var p = Pose(position: .zero, yaw: side * (0.23 * draw - 0.24 * turn + 0.37 * sway))
    p.position.x = side * (0.045 * draw - 0.076 * turn + 0.105 * sway - 0.044 * right)
    p.position.y = -0.13 * draw + 0.16 * voice - 0.09 * trill - 0.145 * bind
    p.position.y += -0.085 * flinch + 0.076 * pull + 0.085 * drop - 0.038 * right
    p.tilt = 0.196 * draw - 0.24 * trill - 0.16 * flinch + 0.15 * pull
    p.tilt += -0.195 * hang + 0.25 * drop - 0.09 * right
    p.action.x = 0.17 * draw + 0.076 * bind + 0.235 * drop
    p.action.y = 0.35 * voice + 0.61 * trill + (casting ? 0 : 0.28 * hang)
    p.action.z = side * (0.095 * turn - 0.16 * sway + 0.094 * drop)
    p.lift = max(0.36 * p.tilt, -0.24 * p.tilt) + 0.12 * abs(p.action.z)
    p.lift += 0.069 * trill + 0.046 * pull + 0.19 * hang + 0.034 * right
    return p
  }
}

private enum LastCry {
  case uproar(Uproar)
  case perishSong(PerishSong)

  init?(_ beat: BattleBeat) {
    switch beat.move {
    case .uproar: self = .uproar(Uproar(beat))
    case .perishSong: self = .perishSong(PerishSong(beat))
    default: return nil
    }
  }

  func pose(_ casting: Bool) -> Pose {
    switch self {
    case .uproar(let cry): return casting ? cry.cast(cry.cue) : cry.recoil
    case .perishSong(let song): return song.pose(casting)
    }
  }
}

extension BattleBeat {
  func poseLastCry(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cry = LastCry(self) else { return false }
    if missed && !casting { return true }
    let delta = cry.pose(casting)
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.yaw += delta.yaw
    p.lift += delta.lift
    p.tilt += delta.tilt
    p.action += delta.action
    p.flash += delta.flash
    p.scale *= delta.scale
    return true
  }
}

extension BattleInk {
  mutating func drawLastCry(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cry = LastCry(beat) else { return false }
    guard !beat.missed else { return true }
    // Undo just the move delta in +Z bind space. BattleInk's target is
    // the rotated .52 socket. Neither a recoil nor a faint tows the hit.
    let attack = cry.pose(true)
    let defend = cry.pose(false)
    let side = cross(V(0, 1, 0), axis)
    let home = root - axis * attack.position.y - side * attack.position.x - V(0, attack.lift, 0)
    let yaw: Float = beat.side > 0 ? -0.927 : 2.215
    let face = V(sin(yaw + defend.yaw), 0, cos(yaw + defend.yaw))
    var chest = target + axis * defend.position.y + side * defend.position.x
    chest -= face * (0.52 * defend.scale * sin(defend.tilt))
    chest.y += 0.52 * (1 - defend.scale * cos(defend.tilt)) - defend.lift
    switch cry {
    case .uproar(let b): uproar(b, home, chest, axis, side, view)
    case .perishSong(let b): perishSong(b, home, chest, axis, side, view)
    }
    return true
  }

  private mutating func uproar(
    _ cry: Uproar, _ home: V, _ chest: V, _ axis: V, _ lateral: V, _ view: V
  ) {
    let h = cry.strike
    guard h < 28, cry.cue.age > 36 || cry.cue.hit >= 0 else { return }
    let t = cry.cue.age + max(0, cry.cue.hit)
    let up = V(0, 1, 0)
    let hit = chest - axis * (cry.side > 0 ? 0.53 : 0.30)
    let tint = C(1, 0.14, 0.035, 1)
    if h >= 0 {
      illuminate(Impact(source: C(hit, h + 1), impulse: C(axis, 0.94), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    var fronts = [C.zero, C.zero, C.zero]
    for i in 0...1 {
      let first = i == 0
      let sign: Float = first ? 1 : -1
      let fire: Float = first ? 78 : 98
      let tick = min(cry.cue.age, fire)
      let cast = cry.cast(MoveTimeline(age: tick, hit: -1))
      let foot = home + axis * cast.position.y + lateral * cast.position.x
      // Vigoroth levels the head after the root transform. Sample the
      // cleft between Jaw and Head at (0,1082,482)/768 in that level frame.
      let cock = smooth(tick, 45, 78)
      let open = smooth(tick, 49, 78)
      let answer = smooth(tick, 90, 98)
      let jaw = V(
        cry.side * (-0.127 + 0.124 * cock + 0.005 * answer),
        1.17 + 0.265 * open + 0.014 * answer,
        0.71 - 0.157 * cock - 0.01 * answer)
      let mouth = foot + lateral * jaw.x + up * (cast.lift + jaw.y) + axis * jaw.z
      let age = cry.cue.age - fire
      let pickup = smooth(age, first ? -42 : -16, -6) * (1 - smooth(age, -5, 5))
      let arrival = cry.delay + (first ? 0 : 3)
      let release = smooth(cry.cue.hit, 0, arrival)
      let after = cry.cue.hit - arrival
      let appear = smooth(age, -5, 4) * cry.live
      let power = (appear + (1 - appear) * release) * (1 - smooth(after, 8, 19))
      let intake = pickup * (1 - release)
      if intake > 0 {
        // Draw the little pressure cracks in against the cheeks. Reverse
        // their sweep between barks as the weight changes feet.
        for j in 0..<5 {
          let a = 1.256637 * Float(j) + sign * (age * 0.045 + 0.29)
          let d = lateral * sin(a) + up * cos(a)
          let across = cross(axis, d)
          let r = 0.105 + 0.23 * (1 - smooth(age, -24, 0))
          let p = mouth + d * r + axis * 0.046
          let end = p + (d * 0.27 - axis * 0.18) * intake
          let w = across * (0.026 * intake)
          let mid = p + (end - p) * 0.51 + axis * (0.096 * intake)
          let vein = mid + across * (sign * 0.042 * intake)
          let dark = C(0.64, 0.008, 0.026, intake)
          let hot = C(1, 0.74, 0.19, intake)
          quad(p, mid - w, end, vein, dark, hot)
          quad(end, mid + w + axis * 0.036, p, vein, dark, hot)
        }
      }

      // The second shout crowds into the back of the first. From the HP
      // edge onward the crests unfold three frames apart through one mark.
      let run = min(1, max(0, age / (first ? 59 : 54)))
      let pack = smooth(age, 46, 123)
      let load = (run * (1.67 - 0.67 * run) + 0.19 * pack) * (first ? 0.65 : 0.445)
      let u = load + (1 - load) * release
      let pass = min(1, max(0, after / 19))
      let sweep = pass * (1.72 - 0.72 * pass)
      let bow = 4 * u * (1 - u)
      var center = mouth + (hit - mouth) * u + axis * (1.08 * sweep)
      center += (lateral * (0.13 * sign) + up * (first ? -0.098 : 0.09)) * bow
      center.y += 0.27 * sweep
      let push = power * (0.31 + u * 0.69) * (1 - 0.6 * sweep)
      fronts[i] = C(center, (first ? 0.68 : 0.42) * push + 0.16 * intake)
      if power > 0 {
        cryTeeth(center, axis, lateral, view, t - fire, u, after, sign, power)
      }

      let stamp = t - fire
      if age >= 0 && stamp < 18 {
        // VigorothRig.solve sets the near ankle forward by .073.
        let plant = foot - lateral * (0.407 * sign * cry.side) + axis * (0.073 * sign - 0.012)
        let kick = cryArc(stamp, 0, 15)
        fronts[2] = C(plant, kick * 0.38)
        cryDivot(plant, -axis, lateral, stamp, 0.76)
      }
    }
    // The recoil travels along -forward in the receiver's frame. The
    // lateral component changes sign with that frame too.
    if h >= 13 {
      let foot = chest - up * 0.52 + axis * 0.49 - lateral * (0.103 * cry.side)
      let slide = smooth(h, 13, 18)
      let dust = slide * (1 - smooth(h, 18, 26))
      fronts[2] = C(foot + axis * (0.116 * slide), 0.58 * dust)
      for s: Float in [-1, 1] {
        cryDivot(foot + lateral * (0.145 * s), axis, lateral, h - 13, 1)
      }
    }
    bend(axis, fronts[0], fronts[1], fronts[2])
  }

  // A shouted zigzag has a wide vermilion back, two cut faces and an
  // ivory arris. The long strokes point into the lane in flight. On
  // impact their elbows snap out sideways, leaving the centre hollow.
  private mutating func cryTeeth(
    _ center: V, _ axis: V, _ lateral: V, _ view: V, _ age: Float, _ u: Float,
    _ h: Float, _ sign: Float, _ power: Float
  ) {
    let up = V(0, 1, 0)
    let split = smooth(h, 0, 9)
    let flare = cryArc(h, 0, 13)
    let spin = sign * (0.27 + 0.024 * age + 0.76 * split)
    let swell = 0.42 * u * (1 - u)
    let span = (0.14 + swell + (sign > 0 ? 0.52 : 0.42) * u) * (1 + 0.49 * split)
    let depth = 0.12 + u * (0.64 - 0.44 * split)
    let dark = sign > 0 ? C(0.28, 0.004, 0.026, power) : C(0.48, 0.049, 0.006, power)
    let hot = sign > 0 ? C(1, 0.042, 0.045, power) : C(1, 0.39, 0.024, power)
    let light = C(1, 0.93, 0.59, power)
    // Press the entire cross-section flat on the ground, including
    // the protruding bevels and the chips thrown off the corners.
    func fold(_ p: V) -> V {
      var q = p
      if p.y < 0.27 { q.y = 0.061 + 0.209 / (1 + (0.27 - p.y) / 0.209) }
      if p.y > 1.46 { q.y = 1.94 - 0.48 / (1 + (p.y - 1.46) / 0.48) }
      return q
    }
    for i in 0..<7 {
      let k = Float(i)
      let a = spin + k * (2 * .pi / 7)
      let shake = sin(age * 0.39 + k * 2.42)
      let d = lateral * sin(a) + up * cos(a)
      let tangent = lateral * cos(a) - up * sin(a)
      let r = span * (0.91 + 0.13 * cos(2.69 * k) + 0.10 * shake + 0.23 * flare)
      let length = depth * (1 + 0.17 * sin(1.75 * k) - 0.088 * shake)
      let width = (0.026 + 0.065 * u + 0.036 * flare) * (1 - 0.46 * split)
      let swing = sign * (0.15 + 0.12 * shake)
      let bias = 0.27 * split
      let low = smooth(-d.y, 0.12, 0.88) * split
      // Curl back along Field's x + .32 r² pressure surface.
      func point(_ along: Float, _ reach: Float, _ sweep: Float) -> V {
        let radial = r * (reach + bias) * (1 - 0.34 * low)
        let drift = tangent * (sweep * r * swing)
        let p = center + axis * (length * along - 0.32 * radial * radial)
        return p + d * radial + drift
      }
      let root = point(-1.14, 0.32, -1.35)
      let elbow = point(-0.49, 0.88, -0.29)
      let crook = point(-0.64, 0.49, 0.32)
      let peak = point(-0.17, 0.72, 0.84)
      let fang = point(0, 0.11 + 0.63 * split, 0.25)
      let path = [root, elbow, crook, peak, fang]
      let edge = (d - axis * 0.53) * width
      let sides = [V.zero, edge * 1.09, edge * 0.61, edge * 0.94, V.zero]
      let facing = dot(tangent, view)
      let near: Float = facing < 0 ? -1 : 1
      for face in [-near, near] {
        let rib = (tangent * face + d * 0.27) * width
        let keel = [
          fold(root), fold(elbow + rib), fold(crook + rib * 0.56), fold(peak + rib), fold(fang),
        ]
        let shine = hot + (light - hot) * (0.55 + 0.45 * facing * face)
        for j in 1...4 {
          let p = path[j - 1]
          let q = path[j]
          let x = sides[j - 1]
          let y = sides[j]
          quad(fold(p - x), fold(q - y), keel[j], keel[j - 1], dark, hot)
          quad(fold(p + x), fold(q + y), keel[j], keel[j - 1], hot, shine)
        }
        if face == near {
          strip(keel, sides.map { $0 * 0.39 }, C(1, 0.38, 0.035, 0.73 * power), 1)
        }
      }
      // At the first contact the tips meet in a star. Tear it open
      // from the centre before the second crest passes through.
      if sign > 0 && h >= 0 && h < 8 {
        let rip = smooth(h, 0, 8)
        let tip = fold(center + d * (0.26 + 0.42 * rip) + axis * (0.11 + 0.24 * rip))
        let heel = center + (tip - center) * rip
        let w = tangent * (0.069 * (1 - rip))
        let joint = fang + axis * (0.095 * (1 - rip))
        let spine = joint + d * (0.071 * (1 - rip))
        quad(heel, fold(joint - w), tip, fold(spine), light, hot)
        quad(heel, fold(spine), tip, fold(joint + w), light, dark)
      }
      let crack = smooth(h, 0, 6) * (1 - smooth(h, 10, 16))
      if crack > 0 {
        let kick = axis * (0.31 + 0.24 * shake) + tangent * (0.26 * sign) + up * (0.43 * low)
        let tip = point(0.17, 1.05, 1.2) + kick * split
        let base = tip - (d * 0.31 + kick) * crack
        let mid = tip - kick * (0.44 * crack)
        let w = (tangent + axis * 0.39) * (width * crack)
        let ridge = fold(mid + d * (width * crack))
        quad(fold(base), fold(mid - w), fold(tip), ridge, dark, hot)
        quad(fold(base), ridge, fold(tip), fold(mid + w), light, hot)
      }
    }
  }

  private mutating func cryDivot(
    _ foot: V, _ axis: V, _ lateral: V, _ age: Float, _ force: Float
  ) {
    let up = V(0, 1, 0)
    let bed = V(foot.x, 0.04, foot.z)
    for j in 0..<11 {
      let k = Float(j)
      let u = (age - 1.45 * (1 + sin(4.3 * k))) / (10 + 2 * cos(k))
      guard u > 0 && u < 1 else { continue }
      let air = 4 * u * (1 - u)
      let a = 2.4 * k
      let dir = axis * (0.78 + 0.23 * cos(a)) + lateral * (0.75 * sin(a))
      let rise = up * ((0.23 + 0.13 * cos(3.6 * k)) * air)
      let p = bed + (dir * ((0.33 + 0.23 * sin(k)) * u) + rise) * force
      let size = (0.045 + 0.017 * sin(k)) * force * air
      let spin = a + 8.6 * u
      let ridge = axis * cos(spin) + up * sin(spin)
      let stem = ridge * (j % 3 == 0 ? 1.74 * size : size)
      let w = lateral * (size * (j % 3 == 0 ? 0.27 : 0.89))
      let peak = p + cross(ridge, lateral) * (0.63 * size)
      let shade = j % 3 == 0 ? C(0.043, 0.25, 0.019, 1) : C(0.17, 0.058, 0.014, 1)
      let sun = j % 3 == 0 ? C(0.58, 0.88, 0.052, 1) : C(0.68, 0.32, 0.075, 1)
      quad(p - stem, p - w, p + stem, peak, shade, sun)
      quad(p + stem, p + w, p - stem, peak, shade, sun)
    }
  }
}

// One hanging bell on each end of a call. The cords trace the actual
// flight back to the singer. Once caught they wind into three sickles.
private struct Knell {
  typealias V = BattleInk.V
  static let landing: Float = 181
  static let radius: Float = 0.56
  let from, foot, forward, across: V
  let start, catchTime, phase, bow: Float

  init(_ song: PerishSong, _ index: Int, _ home: Bool, _ base: V, _ mark: V, _ axis: V, _ side: V) {
    start = song.call(index)
    catchTime = song.arrive(index, home)
    foot = home ? base : mark
    forward = home ? axis : -axis
    across = side * song.side
    phase = Float(index) * (2 * .pi / 3) + (home ? 0.28 : 0)
    bow = (home ? -0.53 : 0.39) * (index == 1 ? -1 : 1)
    // AltariaRig removes the cast transform. These are the three mean
    // bill tips (Skull/LowerBill, 0,881,656 in skin334) over the hover.
    let bill: V
    switch index {
    case 0: bill = V(0.034, 1.761, 0.425)
    case 1: bill = V(-0.116, 1.709, 0.508)
    default: bill = V(0.076, 1.743, 0.453)
    }
    from = base + across * bill.x + V(0, bill.y, 0) + axis * bill.z
  }

  func orbit(_ time: Float, _ fall: Float) -> V {
    let angle = phase + 0.054 * (min(Self.landing, time) - 111) + 0.87 * fall
    return forward * cos(angle) + across * sin(angle)
  }

  func point(_ time: Float, _ fall: Float, _ rebound: Float, wound: Float = 0) -> V {
    let f = min(1, max(0, (time - start) / (catchTime - start)))
    let air = 4 * f * (1 - f) * (1 - wound)
    let u = 1 - (1 - f) * (1 - 0.64 * f) * (1 - wound)
    let d = orbit(time, fall)
    let lift = smooth(time, 154, 169)
    let high = 0.91 + 0.21 * dot(d, across) + 0.24 * lift
    let y = high * (1 - fall) + 0.176 * fall + 0.13 * rebound
    let radius = (0.79 - 0.16 * lift) * (1 - fall) + Self.radius * fall + 0.073 * rebound
    let end = foot + d * radius + V(0, y, 0)
    return from + (end - from) * u + (across * bow + V(0, 0.095, 0)) * air
  }
}

extension BattleInk {
  private mutating func perishSong(
    _ song: PerishSong, _ base: V, _ chest: V, _ axis: V, _ side: V, _ view: V
  ) {
    let t = song.cue.age
    guard t > 29 && t < 206 else { return }
    let up = V(0, 1, 0)
    let mark = chest - up * 0.52
    let drop = min(1, max(0, (t - 170) / (Knell.landing - 170)))
    let fall = drop * drop
    let bounce = cryArc(t, Knell.landing, 190)
    let tint = C(0.32, 0.084, 0.79, 1)
    illuminate(Impact(tint: tint))

    var bells = [(note: Knell, center: V, size: Float)]()
    var fronts = [C.zero, C.zero, C.zero]
    let inhale = song.cue.envelope(.announce, 29, 51, 54, 68)
    for home in [true, false] {
      let here = home ? base : mark
      var taut: Float = 0
      for i in 0..<3 {
        let note = Knell(song, i, home, base, mark, axis, side)
        if i == 0 && home && inhale > 0 {
          // Pick up three folded quills at the feet. Their tips meet
          // just as the first pair of bells separates over the bill.
          for k in 0..<3 {
            let u = smooth(t, 29 + 5 * Float(k), 65)
            let a = Float(k) * 2.094395 + 3 * u
            let d = side * cos(a) + axis * sin(a)
            let r = 0.71 * (1 - u)
            let seat = base + (note.from - base) * u + d * r
            let point = seat + (up - d) * (0.41 * inhale * u)
            let curl = cross(up, d) * (0.16 * inhale * u)
            let spine = seat + up * (0.26 * inhale * u) + curl
            let dark = C(0.034, 0.009, 0.106, inhale)
            let edge = C(0.46, 0.84, 1, inhale)
            quad(seat, spine + d * (0.061 * u), point, spine, dark, edge)
            quad(seat, spine, point, spine - curl * 0.54, edge, C(0.43, 0.11, 0.94, inhale))
          }
        }
        let ring = t - note.catchTime
        let size = smooth(t, note.start - 3, note.start + 9) * (1 - smooth(t, 178, 196))
        let center = note.point(t, fall, bounce)
        let pull = cryArc(ring, -1, 14) + 0.19 * smooth(ring, 0, 8)
        taut += pull
        if !home {
          let end = i == 2 ? note.catchTime : song.call(i + 1)
          let wave = cryArc(t, note.start, end)
          if wave > 0 { fronts[2] = C(center, 0.34 * wave) }
        }
        if t > Knell.landing { knellFall(note, t - Knell.landing) }
        guard size > 0 else { continue }
        bells.append((note, center, size))
        knellCord(note, t, size, fall, bounce)
      }
      let land = song.cue.envelope(.announce, 173, Knell.landing, 183, 198)
      let y = 0.82 + 0.32 * smooth(t, 152, 170) - 1.07 * fall
      let weight = 0.21 * taut * (1 - smooth(t, 169, 184)) + 0.60 * land
      fronts[home ? 0 : 1] = C(here + up * y, weight + (home ? 0.19 * inhale : 0))
    }
    bend(axis, fronts[0], fronts[1], fronts[2])

    // Ink depth-tests against the scene without writing depth. Lay the
    // far voices down first as two paths pass through the same sightline.
    bells.sort { dot($0.center, view) < dot($1.center, view) }
    for (note, p, size) in bells {
      let d = note.orbit(t, fall)
      let caught = t - note.catchTime
      // Let the bell tip back only as its cord starts to lock, then toll on the catch.
      let swing = sin(caught * 0.38) * smooth(caught, -3, 0) * (1 - smooth(caught, 2, 20))
      let tilt = 0.13 + 0.47 * swing + 0.54 * fall
      let spin = 0.42 * sin((t - note.start) * 0.096 + note.phase)
      let stem = up * cos(tilt) + d * sin(tilt)
      let along = axis * cos(spin) + side * sin(spin)
      let normal = normalize(cross(stem, along))
      let wide = cross(normal, stem)
      knellBell(p, stem, wide, normal, view, size, swing)
    }
  }

  private mutating func knellCord(
    _ note: Knell, _ t: Float, _ size: Float, _ fall: Float, _ rebound: Float
  ) {
    let age = t - note.start
    guard age > 0 else { return }
    let lock = smooth(t, note.catchTime - 3, note.catchTime + 18)
    let span = min(age, 17 + 20 * lock)
    let dark = C(0.024, 0.005, 0.071, 0.94 * size)
    let violet = C(0.37, 0.041, 0.75, 0.96 * size)
    let gold = C(1, 0.66, 0.23, size)
    let up = V(0, 1, 0)
    var last: (inner: V, ridge: V, outer: V)?
    for j in 0...22 {
      let f = Float(j) / 22
      let tick = min(t, Knell.landing) - span * (1 - f)
      let d = note.orbit(tick, fall)
      let tip = note.point(tick, fall, rebound, wound: lock)
      let taper = (1 - f) * (1 - f)
      let width = size * (0.022 + 0.062 * lock) * (1 - taper)
      let bend = d * ((0.27 * lock * (1 - fall) + 0.11 * fall) * taper)
      let ridge = tip + bend - up * (0.40 * taper * lock * (1 - fall))
      let outer = ridge + (d * (0.68 + lock) - up) * width
      let inner = ridge - (d + up * 0.47) * width
      if let prior = last {
        quad(prior.outer, outer, ridge, prior.ridge, dark, violet)
        quad(prior.inner, inner, ridge, prior.ridge, dark, gold)
        if j % 5 == 1 && lock > 0 {
          let tooth = outer + (d + up * 0.13) * (width * 1.15 * lock)
          quad(prior.outer, tooth, outer, ridge, dark, gold)
        }
      }
      last = (inner, ridge, outer)
    }
  }

  // A hollow fluted skirt with a rolled gold lip, a free clapper and
  // a curled flag on the handle. Keep the profile in the swing plane.
  private mutating func knellBell(
    _ p: V, _ stem: V, _ wide: V, _ normal: V, _ view: V, _ size: Float, _ swing: Float
  ) {
    let ink = C(0.022, 0.006, 0.066, size)
    let enamel = C(0.19, 0.028, 0.49, size)
    let pearl = C(0.57, 0.95, 1, size)
    let gold = C(1, 0.54, 0.089, size)
    let x = wide * size
    let y = stem * size
    let z = normal * size
    let clapper = p - y * 0.122 - x * (0.069 * swing)
    for sign: Float in [-1, 1] {
      let a = clapper + x * (0.044 * sign)
      let b = clapper + z * (0.039 * sign)
      let tip = clapper - y * 0.041
      quad(p, a, tip, b, ink, gold)
      quad(p, b, tip, clapper - x * (0.044 * sign), gold, pearl)
    }

    let sun = normalize(V(-0.39, 0.82, 0.41) + 0.72 * view)
    let profile: [(radius: Float, height: Float, color: C)] = [
      (0.024, -0.044, ink), (0.118, -0.093, ink), (0.15, -0.085, gold),
      (0.153, -0.056, gold), (0.129, -0.044, ink), (0.103, 0.046, enamel),
      (0.078, 0.088, enamel), (0.022, 0.106, pearl), (0.017, 0.325, gold),
      (0, 0.349, pearl),
    ]
    let n = 12
    for j in 0..<n {
      let angle = Float(j) * (2 * .pi / Float(n))
      let next = Float(j + 1) * (2 * .pi / Float(n))
      let a = x * cos(angle) + z * sin(angle)
      let b = x * cos(next) + z * sin(next)
      let face = normalize(a + b)
      let light = 0.36 + 0.62 * max(0, dot(face, sun))
      let glint = powf(max(0, dot(face, sun)), 12)
      let highlight = C(0.69, 0.87, 1, 0) * (0.65 * glint)
      let flute: Float = j.isMultiple(of: 2) ? 1 : 0.79
      for row in 1..<profile.count {
        let lo = profile[row - 1]
        let hi = profile[row]
        let surface = face * (hi.height - lo.height) - stem * (hi.radius - lo.radius)
        if dot(surface, view) < 0 { continue }
        let low = p + y * lo.height
        let high = p + y * hi.height
        let shade = light * (row == 5 ? flute : 1)
        let lit = C(shade, shade, shade, 1)
        quad(
          low + a * lo.radius, low + b * lo.radius, high + b * hi.radius, high + a * hi.radius,
          lo.color * lit + highlight, hi.color * lit + highlight)
      }
    }

    var last: (low: V, ridge: V, high: V)?
    for j in 0...10 {
      let u = Float(j) * 0.1
      let curve = 4 * u * (1 - u)
      let t = p + x * (0.223 * u + 0.046 * curve) + y * (0.326 - 0.19 * u * u)
      let tip = t + z * (0.069 * curve + 0.13 * swing * u)
      let w = (y + x * (u * 0.81)) * ((0.038 + 0.067 * curve) * (1 - u))
      let ridge = tip - z * (0.052 * curve)
      if let prior = last {
        quad(prior.low, tip - w, ridge, prior.ridge, ink, enamel)
        quad(prior.high, tip + w, ridge, prior.ridge, pearl, enamel)
      }
      last = (tip - w, ridge, tip + w)
    }
  }

  // Three cuts meet the turf. The two lips of each furrow fold out,
  // tossing a few chips of enamel back over the collapsing bell.
  private mutating func knellFall(_ note: Knell, _ age: Float) {
    let up = V(0, 1, 0)
    let foot = note.foot
    let t = smooth(age, 0, 9)
    let fade = t * (1 - smooth(age, 11, 25))
    let gold = C(1, 0.62, 0.19, fade)
    let dark = C(0.049, 0.008, 0.088, fade)
    let light = C(0.63, 0.29, 0.91, fade)
    var last: (l: V, m: V, r: V)?
    for j in 0...14 {
      let u = Float(j) / 14
      let d = note.orbit(Knell.landing - 36 * u * t, 1)
      let w = 4 * u * (1 - u) * fade
      let p = foot + up * 0.027 + d * (Knell.radius + t * (0.11 + 0.092 * u))
      let l = p - d * (0.09 * w)
      let r = p + d * (0.12 * w)
      let ridge = p + up * ((0.148 - 0.072 * t) * w)
      if let prior = last {
        quad(prior.l, l, ridge, prior.m, dark, light)
        quad(prior.r, r, ridge, prior.m, dark, gold)
      }
      last = (l, ridge, r)
    }
    for j in 0..<7 {
      let k = Float(j)
      let u = (age - 0.65 * k) / (16 + 4 * sin(k))
      guard u > 0 && u < 1 else { continue }
      let d = note.orbit(Knell.landing - 4.4 * k, 1)
      let air = 4 * u * (1 - u)
      let p = foot + d * (Knell.radius + u * (0.33 + 0.19 * cos(k)))
      let mid = p + up * (0.05 + (0.31 + 0.19 * cos(4.74 * k)) * air)
      let roll = 8.5 * u + k
      let stem = (d * cos(roll) + up * sin(roll)) * (0.094 * air)
      let w = cross(up, d) * (0.036 * air)
      let peak = mid + cross(stem, d) * 0.25 + up * (0.027 * air)
      quad(mid - stem, mid - w, mid + stem, peak, dark, light)
      quad(mid - stem, peak, mid + stem, mid + w, gold, dark)
    }
  }
}
