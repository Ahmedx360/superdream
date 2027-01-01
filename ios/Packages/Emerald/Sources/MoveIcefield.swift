import simd

// The announcement can stall in the windup. Only the HP edge releases
// the last stretch of the lane. An early result buys extra flight time.
private struct IceCue {
  // The second bank meets the defender at the end of the low skid.
  static let lowSkid: Float = 0.16
  static let crossSkid: Float = 0.16
  static let lockSkid: Float = 0.195
  static let fracture: Float = 11
  let storm: Bool
  let run: Float
  let age, hit, hold, arrival: Float
  var time: Float { age + max(0, hit) }
  var strike: Float { hit - arrival }
  var commit: Float { smooth(hit, 0, arrival) }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "ice beam": storm = false
    case "blizzard": storm = true
    default: return nil
    }
    age = beat.age
    hit = beat.missed ? -1 : beat.impact
    hold = 1 - smooth(age, 221, 263)
    // Planned attacks approach age 200 at the blink. Without a clock,
    // keep the point at the muzzle and use the full seven ticks on hit.
    run = !storm && beat.planned ? min(1, max(0, (age - 191) / 9)) * hold : 0
    let ready = storm ? smooth(age, 40, 100) * hold : run
    arrival = (storm ? 5 : 3) + (4 * (1 - ready)).rounded()
  }

  // Keep the point moving through the HP edge. Ease the body separately
  // so the shoulders can finish the throw before the point lands.
  var flight: Float {
    let lead = 0.74 * run
    return lead + (1 - lead) * min(1, max(0, hit / arrival))
  }
  var cast: Float { smooth(flight, 0, 0.55) }
  var draw: Float { smooth(age, 112, 187) * hold * (1 - cast) }

  // The hips settle first. Draw the chin back behind the growing point,
  // drive straight through it, then catch the weight on the trailing foot.
  func aim() -> Pose {
    let wait = hold * (1 - commit)
    let dip = clock.envelope(.announce, 3, 19, 23, 47) * wait
    let inhale = clock.envelope(.announce, 18, 55, 62, 109) * wait
    let brace = (smooth(age, 54, 104) * wait + commit) * (1 - smooth(strike, 2, 11))
    let coil = draw
    let thrust = cast * (1 - smooth(strike, 0, 6))
    let kick = clock.envelope(.hit, arrival, arrival + 5, 13, 24)
    let step = clock.envelope(.hit, 14, 21, 22, 29)
    let set = clock.envelope(.hit, 25, 29, 30, 36)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.14 * inhale - 0.055 * brace - 0.12 * coil + 0.15 * thrust - 0.16 * kick
    p.position.x = 0.043 * inhale + 0.035 * coil - 0.038 * step
    p.yaw = 0.20 * dip - 0.13 * inhale - 0.075 * coil + 0.14 * kick - 0.09 * step
    p.tilt = 0.16 * dip - 0.17 * inhale + 0.065 * brace - 0.11 * coil
    p.tilt += 0.12 * thrust - 0.18 * kick + 0.083 * set
    p.action.x = 0.21 * dip + 0.12 * coil + 0.055 * brace + 0.12 * kick + 0.14 * set
    p.action.y = 0.66 * inhale + 0.74 * brace + 0.14 * thrust
    p.action.z = -0.064 * inhale - 0.05 * coil + 0.065 * step
    p.lift = 0.088 * step
    p.flash = 0.13 * commit * (1 - smooth(strike, 0, 6))
    return p
  }

  // Scoop from the outside foot, turn in the air and drive the low
  // bank with the landing. The second, higher gust comes off the turn.
  func sweep() -> Pose {
    let wait = hold * (1 - commit)
    let load = clock.envelope(.announce, 4, 29, 34, 52) * wait
    let u = min(1, max(0, clock.phase(.announce, 34, 26)))
    let turn = 4 * u * (1 - u) * wait
    let stamp = clock.envelope(.announce, 53, 60, 63, 75) * wait
    let swing = clock.envelope(.announce, 38, 58, 62, 88) * wait
    let back = clock.envelope(.announce, 67, 84, 88, 112) * wait
    let lean = (smooth(age, 54, 85) * wait + commit) * (1 - smooth(strike, 5, 15))
    let gust = sin((time - 88) * 0.14) * lean
    let push = commit * (1 - smooth(strike, 1, 9))
    let recoil = clock.envelope(.hit, arrival + 2, arrival + 9, 19, 30)
    let step = clock.envelope(.hit, 17, 24, 24, 31)
    let set = clock.envelope(.hit, 27, 31, 32, 37)
    var p = Pose(position: .zero, yaw: 0)
    p.position.x = 0.112 * load - 0.135 * swing + 0.062 * back - 0.07 * push
    p.position.y = -0.123 * load + 0.18 * swing + 0.085 * lean + 0.12 * push - 0.15 * recoil
    p.yaw = 0.69 * load - 0.76 * swing + 0.38 * back + 0.10 * gust - 0.31 * push
    p.tilt = 0.23 * load - 0.21 * turn + 0.18 * stamp - 0.13 * back
    p.tilt += 0.10 * lean + 0.12 * push - 0.17 * recoil + 0.087 * set
    p.action.x = 0.25 * load + 0.23 * stamp + 0.087 * lean + 0.14 * set
    p.action.y = 0.78 * turn + 0.41 * back + 0.43 * lean
    p.action.z = -0.14 * load + 0.15 * swing - 0.09 * back + 0.069 * gust - 0.12 * step
    p.lift = 0.173 * turn + 0.112 * step
    p.flash = 0.11 * stamp + 0.09 * push
    return p
  }

  var escape: Float { min(1, max(0, (strike - Self.fracture) / 8)) }
  var slide: Float { 0.208 * escape * (2 - escape) }

  func defend(_ knockout: Bool) -> Pose {
    let t = strike
    let blow = MoveTimeline(age: age, hit: t)
    let watch = smooth(age, 49, 90) * hold * (1 - commit)
    let home = knockout ? 0 : smooth(hit, max(arrival + 17, 23), 35)
    let step = 4 * home * (1 - home)
    let set = knockout ? 0 : clock.envelope(.hit, 32, 35, 35, 37)
    var p = Pose(position: .zero, yaw: 0)
    if storm {
      // Cut the legs sideways. Six ticks later the high curl gets under
      // the opposite shoulder. Catch the skid on a deeply bent leg.
      let low = blow.envelope(.hit, 0, 3, 4, 9)
      let high = blow.envelope(.hit, 6, 9, 11, 17)
      let u = min(1, max(0, (t - 6) / 11))
      let toss = 4 * u * (1 - u)
      let plant = blow.envelope(.hit, 14, 17, 18, 22)
      let skid = Self.lowSkid * smooth(t, 0, 6) + 0.39 * u * (2 - u) + 0.055 * smooth(t, 16, 19)
      p.position.y = -skid * (1 - home)
      p.position.x = 0.112 * low - Self.crossSkid * smooth(t, 6, 15) * (1 - home)
      p.yaw = 0.12 * watch + 0.32 * low - 0.42 * toss - 0.17 * plant + 0.13 * step
      p.tilt = 0.105 * watch + 0.12 * low - 0.29 * high + 0.16 * plant
      p.action.x = 0.11 * watch + 0.22 * low + 0.25 * plant
      p.action.z = 0.13 * low - 0.24 * toss + 0.073 * step
      p.lift = 0.23 * toss + 0.026 * low
      p.flash = 0.24 * low + 0.45 * high
    } else {
      // The beam arrests the first recoil. Hold absolutely still in
      // the ice, then break free on the same tick the spires split.
      let sting = blow.envelope(.hit, 0, 2, 2, 5)
      let lock = blow.envelope(.hit, 1, 5, Self.fracture, 14)
      let u = escape
      let snap = 4 * u * (1 - u)
      let plant = blow.envelope(.hit, 16, 19, 19, 23)
      let slip = Self.lockSkid * smooth(t, 0, 5) + slide
      p.position.y = -slip * (1 - home)
      p.position.x = -0.065 * snap
      p.yaw = -0.11 * sting + 0.16 * lock - 0.28 * snap
      p.tilt = 0.047 * watch - 0.28 * sting - 0.14 * lock + 0.17 * snap + 0.09 * plant
      p.action.x = 0.075 * watch + 0.21 * sting + 0.072 * lock + 0.21 * plant
      p.action.z = -0.083 * lock + 0.12 * snap
      p.lift = 0.055 * sting + 0.153 * snap
      p.flash = 0.36 * sting + 0.12 * lock
    }
    p.tilt += 0.081 * set - 0.093 * step
    p.action.x += 0.13 * set
    p.lift += 0.106 * step
    if knockout {
      let fold = clock.envelope(.hit, 26, 34, 41, 57)
      p.action.x += 0.21 * fold
      p.tilt += 0.14 * fold
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseIcefield(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = IceCue(self) else { return false }
    if !casting && missed { return true }
    let d = casting ? (cue.storm ? cue.sweep() : cue.aim()) : cue.defend(knockout)
    p.position += forward * d.position.y + V2(forward.y, -forward.x) * d.position.x
    p.yaw += d.yaw
    p.tilt += d.tilt
    p.action += d.action
    p.flash += d.flash
    p.scale *= d.scale
    // Pitch is about the sole in Field.metal. Roll over the toes going
    // forward and the heel on recoil. Allow for the rig's landing sink.
    let ally = (casting ? side : -side) > 0
    let pitch = sin(d.tilt)
    let pad = max((ally ? 0.447 : 0.222) * pitch, (ally ? -0.19 : -0.46) * pitch)
    p.lift += d.lift + pad + 0.20 * abs(d.action.z)
    if !missed { p.lift += (ally ? 0.025 : 0.054) * max(0, landing) }
    return true
  }
}

// The live focus follows the caster. The strike mark is a fixed point
// on the pitch, even if the first frame we draw is halfway into recoil.
private struct IceLane {
  typealias V = BattleInk.V
  let axis, side, view, focus, start, mark, face: V
  let up = V(0, 1, 0)
  let sun = normalize(V(9, 19, -10))
  let halfway: V

  init(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    self.axis = axis
    side = cross(up, axis)
    self.view = view
    let light = sun + view
    halfway = length_squared(light) > 0.00001 ? normalize(light) : up
    let forward = V2(axis.x, axis.z)
    let near = beat.side > 0
    var cast = Pose(position: .zero, yaw: near ? 2.215 : -0.927)
    var guardPose = Pose(position: .zero, yaw: near ? -0.927 : 2.215)
    _ = beat.poseIcefield(&cast, forward: forward, casting: true)
    _ = beat.poseIcefield(&guardPose, forward: -forward, casting: false)
    start = root - V(cast.position.x, cast.lift, cast.position.y)

    // Focus the charge just beyond the snout. Match Field's compression,
    // lateral spread and bank before applying the two stage rotations.
    let y = (near ? 0.73 : Float(0.58)) * (1 - cast.action.x)
    let z = (near ? 0.51 : Float(0.78)) * (1 + 0.31 * cast.action.x)
    let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: cast.yaw, axis: up)
    focus = root + (yaw * pitch * bank).act(V(0, y, z))

    // BattleInk.world applies pitch and yaw only to the .52 pivot.
    let facing = V(sin(guardPose.yaw), 0, cos(guardPose.yaw))
    let chest = up * cos(guardPose.tilt) + facing * sin(guardPose.tilt)
    let offset = V(guardPose.position.x, guardPose.lift, guardPose.position.y)
    mark = target - offset - chest * (0.52 * guardPose.scale)
    face = mark + up * 0.52 - axis * (near ? 0.53 : 0.30)
  }
}

extension BattleInk {
  mutating func drawIcefield(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = IceCue(beat) else { return false }
    guard !beat.missed, cue.hit < 37, cue.hold > 0 || cue.hit > 0 else { return true }
    let lane = IceLane(beat, root, target, axis, view)
    let tint = cue.storm ? C(0.36, 0.63, 1, 1) : C(0.049, 0.76, 1, 1)
    let t = cue.strike
    if t >= 0 {
      let direction = normalize(axis + lane.up * (cue.storm ? 0.31 : -0.18))
      let strike = lane.face - lane.up * (cue.storm ? 0.24 : 0)
      illuminate(
        Impact(
          source: C(strike, t + 1), impulse: C(direction, cue.storm ? 1.05 : 0.84),
          tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    if cue.storm {
      blizzard(cue, lane)
    } else {
      iceBeam(cue, lane, target)
    }
    return true
  }

  // Ink tests against the scene but doesn't write depth. Cull the back
  // facets and light the cuts individually. Dark foot, blue transmitted
  // light, narrow sun return and a milkier fracture towards the tip.
  private mutating func iceFacet(
    _ lane: IceLane, _ a: V, _ b: V, _ c: V, _ d: V?, _ snow: Float
  ) {
    let n = cross(b - a, c - a)
    guard dot(n, lane.view) > 0 else { return }
    let normal = normalize(n)
    let sun = max(0, dot(normal, lane.sun))
    let edge = 1 - min(1, dot(normal, lane.view))
    let glint = powf(max(0, dot(normal, lane.halfway)), 32)
    let light = 0.59 * sun + 0.34 * edge * edge + 0.07 * normal.y
    let blue = V(0.032, 0.27, 0.64) + V(0.24, 0.83, 0.48) * light
    let white = V(0.61, 0.79, 0.97) + V(0.57, 0.34, 0.16) * light
    let color = blue + (white - blue) * snow + V(repeating: 0.78 * glint)
    let base = simd_min(color, V(repeating: 1))
    let top = base + (V(0.88, 1, 1) - base) * (0.40 + 0.31 * snow)
    let lo = C(base, 0.91 + 0.09 * snow)
    let hi = C(top, 1)
    let x = Vertex(position: a, color: lo)
    let y = Vertex(position: b, color: lo)
    let z = Vertex(position: c, color: hi)
    vertices.append(x)
    vertices.append(y)
    vertices.append(z)
    if let d {
      vertices.append(z)
      vertices.append(Vertex(position: d, color: hi))
      vertices.append(x)
    }
  }

  // A six-sided column with two cut ends, or a much lighter double
  // pyramid for the airborne splinters. Both spin about their own axis.
  private mutating func iceCut(
    _ lane: IceLane, _ a: V, _ b: V, _ radius: Float, _ spin: Float,
    snow: Float = 0, prism: Bool = false
  ) {
    let line = b - a
    guard radius > 0.0008, length_squared(line) > 0.000004 else { return }
    let pole = normalize(line)
    let ref = abs(dot(pole, lane.side)) < 0.94 ? lane.side : lane.up
    let x = normalize(cross(pole, ref))
    let y = cross(pole, x)
    let count = prism ? 6 : 4
    let bottom = a + line * (prism ? 0.13 : 0.39)
    let top = prism ? a + line * 0.72 : bottom
    let r = prism ? radius * 0.83 : radius
    var prev = x * cos(spin) + y * sin(spin)
    for i in 1...count {
      let angle = spin + Float(i % count) * (2 * .pi / Float(count))
      let next = x * cos(angle) + y * sin(angle)
      let left = bottom + prev * radius
      let right = bottom + next * radius
      let l = top + prev * r
      let h = top + next * r
      iceFacet(lane, right, left, a, nil, snow)
      if prism { iceFacet(lane, left, right, h, l, snow) }
      iceFacet(lane, l, h, b, nil, min(1, snow + 0.30))
      prev = next
    }
  }

  // A six-branched dendrite. Each fork is a solid ice needle, so even
  // edge-on the flake catches light as it rolls out of a gust.
  private mutating func iceStar(
    _ lane: IceLane, _ p: V, _ x: V, _ y: V, _ radius: Float, _ spin: Float
  ) {
    guard radius > 0.014 else { return }
    for i in 0..<6 {
      let angle = spin + Float(i) * .pi / 3
      let ray = (x * cos(angle) + y * sin(angle)) * radius
      iceCut(lane, p, p + ray, radius * 0.103, angle, snow: 0.94)
      let crossbar = (y * cos(angle) - x * sin(angle)) * (radius * 0.238)
      let joint = p + ray * 0.49
      let end = p + ray * 0.75
      iceCut(lane, joint, end + crossbar, radius * 0.067, angle, snow: 0.80)
      iceCut(lane, joint, end - crossbar, radius * 0.067, angle, snow: 0.80)
    }
  }
}

extension BattleInk {
  private mutating func iceBeam(_ cue: IceCue, _ lane: IceLane, _ target: V) {
    let t = cue.strike
    let a = cue.age
    let wait = cue.hold * (1 - cue.commit)
    let charge = smooth(a, 9, 53) * wait + cue.commit
    let beam = cue.flight
    let pinch = smooth(t, 1, 6)
    let power = charge * (1 - pinch)
    let from = lane.focus
    let aim = lane.face + (target - lane.mark - lane.up * 0.52) * cue.commit
    let tip = from + (aim - from) * beam
    let tail = from + (tip - from) * pinch
    let pin = smooth(t, 0, 4)
    let heel = lane.mark + lane.axis * (IceCue.lockSkid + cue.slide)
    let under = V(tip.x, lane.start.y + 0.06, tip.z)
    let front = under + (heel - under) * pin
    let chill = 0.36 * power * beam * (1 - pin) + 0.69 * pin * (1 - smooth(t, IceCue.fracture, 18))
    bend(lane.axis, C(from, 0.33 * power), C(tip, 0.56 * power * beam), C(front, chill))
    if beam > 0 && t < 6 {
      // Print a short herringbone wake between the two bodies. Each
      // barb sets once and thaws in the order the trailing edge passes.
      let span = dot(lane.face - lane.start, lane.axis)
      let distance = dot(under - lane.start, lane.axis)
      let cleared = dot(tail - lane.start, lane.axis)
      for i in 0..<8 {
        let k = Float(i)
        let step = 0.85 + (span - 0.85) * ((k + 0.5) / 8)
        let frost = smooth(distance, step, step + 0.18) * (1 - smooth(cleared, step, step + 0.22))
        guard frost > 0 else { continue }
        let hand: Float = i.isMultiple(of: 2) ? 1 : -1
        let root = lane.start + lane.axis * step + lane.side * (0.058 * hand)
        let height = (0.074 + 0.009 * k) * frost * power
        let ray = lane.axis * 0.96 + lane.side * (1.26 * hand) + lane.up
        iceCut(lane, root, root + ray * height, 0.23 * height, k, snow: 0.44)
      }
    }

    // Turn the flake edge-on as the chin comes down. Its six tips
    // fold into the long seed crystal, which narrows on release.
    let iris = cue.clock.envelope(.announce, 30, 54, 59, 77) * wait
    if iris > 0 {
      let close = smooth(a, 36, 76)
      let bank = 0.18 + 0.87 * close
      let spoke = lane.side * cos(bank) - lane.axis * sin(bank)
      let radius = min(0.37, 0.61 * from.y) * iris
      iceStar(lane, from, spoke, lane.up, radius, close * 2.7)
      for i in 0..<6 {
        let angle = Float(i) * .pi / 3 + close * 2.7
        let radial = spoke * cos(angle) + lane.up * sin(angle)
        let p = from + radial * (radius + min(0.15, 0.17 * from.y) * (1 - close))
        let blade = (radial * (1 - close) + lane.axis * close) * (0.29 * radius)
        iceCut(lane, p - blade, p + blade, 0.041 * iris, angle + close)
      }
    }
    if power > 0 {
      let narrow = smooth(a, 59, 100)
      let r = power * (0.14 - 0.043 * narrow - 0.026 * cue.cast)
      let nose = from + lane.axis * (1.44 * r + 0.22 * cue.draw)
      iceCut(lane, from - lane.axis * r, nose, r, 2.7 * narrow + cue.draw,
        snow: 0.28, prism: true)
    }
    let line = tip - tail
    if t < 6 && length_squared(line) > 0.0001 {
      let direction = normalize(line)
      let phase = 2.7 + beam * 1.4
      let r = 0.072 * power * smooth(beam, 0, 0.23)
      iceCut(lane, tail, tip, r, phase, snow: 1, prism: true)
      // One fork rides the point. Fold it into the contact seam.
      let fin = cross(lane.side, direction)
      let open = power * smooth(beam, 0, 0.39) * (1 - smooth(t, 0, 2))
      let rear = tip - direction * (0.42 * open)
      let edge = fin * (0.15 * open)
      iceCut(lane, rear + edge, tip, 0.042 * open, phase, snow: 0.14)
      iceCut(lane, rear - edge, tip, 0.042 * open, phase, snow: 0.14)
      let point = power * smooth(beam, 0, 0.34)
      iceCut(lane, tip - direction * (0.27 * point), tip, 0.096 * point, phase, prism: true)
    }
    if t >= 0 && t < 21 { iceCrown(lane, t, tip) }
  }

  // Follow the recoiling chest down to one fixed fork on the floor.
  private mutating func iceCrown(_ lane: IceLane, _ t: Float, _ contact: V) {
    let center = lane.mark + lane.axis * IceCue.lockSkid
    let far = lane.axis.x > 0 ? lane.side : -lane.side
    let crack = smooth(t, 0, 3)
    let foot = center - lane.axis * 0.41 + lane.up * 0.03
    let line = foot - contact
    iceCut(
      lane, contact + line * smooth(t, 3, 7), contact + line * crack,
      0.072 * crack, 0.39, snow: 0.68)
    // Trace two connected seams from the fork. Each socket must freeze
    // before a blade grows there. Leave the near side low and open.
    for flank in 0..<2 {
      let back = flank == 0
      let spread = back ? far : -far
      var base = foot
      for i in 0..<3 {
        let rank = Float(i)
        let delay = 3 + rank * 1.25 + (back ? 0 : 0.45)
        guard t > delay else { break }
        let socket = foot + lane.axis * (0.07 + rank * 0.34) + spread * (i == 1 ? 0.43 : 0.34)
        let reach = smooth(t, delay, delay + 1.25)
        let release = max(0, t - IceCue.fracture - rank)
        let seam = reach * (1 - smooth(release, 0, 3))
        iceCut(lane, base, base + (socket - base) * reach, 0.036 * seam, rank, snow: 0.65)
        base = socket

        // A thin needle shoots up first, then thickens from the foot.
        // The front pair breaks with the recoil. Each following pair
        // pitches down the lane and wastes away from the tip.
        let grow = smooth(t, delay + 1.25, delay + 3.4)
        let size = grow * (1 - smooth(release, 1, 8))
        guard size > 0 else { continue }
        let fill = smooth(t, delay + 1.6, delay + 4.3)
        let width = (back ? 0.105 : 0.075) * size * (0.37 + 0.63 * fill)
        let u = release / 8
        let drift = lane.axis * (0.43 + 0.09 * rank) + spread * 0.24
        let heel = socket + drift * u + lane.up * (0.56 * u * (1 - u))
        let angle = -0.17 + 0.26 * rank + 1.24 * u
        let pole = lane.up * cos(angle) + lane.axis * sin(angle) + spread * 0.19
        let height = (back ? 0.88 : 0.30) * (1 - 0.28 * abs(rank - 1)) * size
        let tip = heel + pole * height
        iceCut(lane, heel, tip, width, rank + 1.7 * u, snow: 0.47 * (1 - fill), prism: true)
      }
    }
  }

  // Loose chips have their own spin and one diminishing bounce. Their
  // launch site stays on the turf as the defender steps out of the spray.
  private mutating func iceSpray(_ lane: IceLane, _ source: V, _ t: Float, storm: Bool) {
    for i in 0..<28 {
      let k = Float(i)
      let elapsed = t - Float(i % 5) * 0.72
      guard elapsed > 0 else { continue }
      let angle = k * 2.39996
      let radial = lane.axis * cos(angle) + lane.side * sin(angle)
      let speed = 0.041 + 0.045 * abs(cos(5.61 * k))
      let velocity = radial * speed + lane.axis * (storm ? 0.047 : 0.017)
      let height = source.y - 0.068
      let rise = 0.039 + 0.079 * abs(sin(k * 4.28))
      let g: Float = 0.0078
      let landing = (rise + sqrt(rise * rise + 4 * g * height)) / (2 * g)
      let u = min(elapsed, landing)
      let v = max(0, elapsed - landing)
      let bounce = max(0, v * (0.33 * (2 * g * landing - rise) - g * v))
      let lift = height + u * (rise - g * u) + bounce
      let fade = smooth(elapsed, 0, 1.6) * (1 - smooth(elapsed, 12, 21)) * (1 - smooth(t, 18, 21))
      guard fade > 0 else { continue }
      var p = source + velocity * (u + 0.42 * v)
      p.y = 0.068 + lift
      let spin = k + elapsed * (0.29 + 0.13 * sin(k))
      let r = (0.027 + 0.034 * abs(cos(6.9 * k))) * fade
      let edge = (radial * cos(spin) + lane.up * sin(spin)) * r
      iceCut(lane, p - edge, p + edge, 0.51 * r, spin, snow: storm ? 0.86 : 0.26)
    }
  }
}

// Each gust has a moving leading edge. Powder rolls up the windward
// face, turns over at the lip and fans out past the two shoulders.
private struct SnowGust {
  typealias V = BattleInk.V
  let edge: V
  let high: Bool
  let weight, span, roll, split, reach: Float

  init(_ cue: IceCue, _ lane: IceLane, high: Bool) {
    self.high = high
    let launch: Float = high ? 69 : 42
    let contact = cue.arrival + (high ? 6 : 0)
    let t = cue.hit - contact
    let chase = smooth(cue.hit, high ? 3 : 0, contact)
    let gather = smooth(cue.age, launch - (high ? 9 : 2), launch + 17) * cue.hold
    weight = (gather + (1 - gather) * chase) * (1 - smooth(t, 2, 14))
    let run = smooth(cue.age, launch, launch + (high ? 52 : 46))
    let surge = min(1, max(0, t / 15))
    split = surge * (2 - surge)
    roll = cue.time * (high ? -0.16 : 0.19) + (high ? 2.1 : 0)
    let start = lane.start + lane.axis * 0.44 + lane.up * 0.52
    let stop = lane.face - lane.axis * ((high ? 0.77 : 0.39) + 0.093 * cos(roll))
    let waiting = start + (stop - start) * run
    let strike = lane.face + lane.axis * (high ? IceCue.lowSkid : 0)
    let front = waiting + (strike - waiting) * chase
    edge = front + lane.axis * (1.49 * split) + lane.up * (high ? 0.32 : -0.24)
    span = (0.59 + 0.47 * (run + (1 - run) * chase) + 0.29 * split) * weight
    reach = min(1.94, max(0.29, dot(edge - lane.start, lane.axis)))
  }

  // Sweep the crest in depth. Leave scalloped channels between the
  // fingers of snow, and a gap through the middle as the bank breaks.
  func curl(_ lane: IceLane, _ x: Float, _ u: Float) -> (point: V, normal: V) {
    let hand: Float = high ? -1 : 1
    let wave = sin(roll + 4.8 * x)
    let turn = (u - 0.72) * (2.83 + 0.62 * wave) + 0.28 * wave
    let normal = lane.axis * cos(turn) + lane.up * sin(turn)
    let bend = 0.34 + 0.085 * wave + 0.11 * hand * x
    let depth = (cos(turn) - 1) * bend - 0.31 * x * x - 0.48 * reach * (1 - u) * (1 - u)
    let drift = hand * (0.35 * (u - 0.59) + 0.11 * wave) + 0.38 * x * split
    let wing = 0.19 * x * x + 0.087 * hand * x
    let crown = (high ? Float(0.30) : 0.15) + 0.051 * wave + wing
    let rise = crown * sin(turn) + wing + (high ? 0.09 : 0.018) + 0.14 * split
    let point = edge + lane.side * (x * span + drift) + lane.axis * depth
    return (point + lane.up * rise, normal)
  }
}

extension BattleInk {
  private mutating func blizzard(_ cue: IceCue, _ lane: IceLane) {
    let low = SnowGust(cue, lane, high: false)
    let high = SnowGust(cue, lane, high: true)
    let t = cue.strike
    let gather = cue.clock.envelope(.announce, 7, 31, 43, 70) * (1 - cue.commit)
    let skid = smooth(t, 5, 11) * (1 - smooth(t, 16, 25))
    let foot = lane.mark + lane.axis * (IceCue.lowSkid + 0.45 * smooth(t, 6, 18))
    let third = gather > 0 ? C(lane.start, 0.34 * gather) : C(foot, 0.71 * skid)
    bend(lane.axis, C(low.edge, 0.69 * low.weight), C(high.edge, 0.58 * high.weight), third)

    // The caster's outside step scuffs up two handfuls of snow. They
    // bank in opposite directions and feed the first rolling crest.
    if gather > 0 {
      for i in 0..<36 {
        let k = Float(i)
        let u = (cue.age - 7 - 0.77 * k) / 34
        guard u > 0 && u < 1 else { continue }
        let hand: Float = i.isMultiple(of: 2) ? 1 : -1
        let turn = hand * (2.54 - 3.7 * u + 0.27 * sin(k * 4))
        let radial = lane.axis * cos(turn) + lane.side * sin(turn)
        let width = 0.75 - 0.31 * u + 0.088 * cos(k)
        let y = 0.049 + u * (1.52 - 1.26 * u) * (0.73 + 0.39 * sin(3.69 * k))
        let p = lane.start + radial * width + lane.up * y + lane.axis * (0.32 * u)
        let size = 4 * u * (1 - u) * gather
        let tangent = cross(radial, lane.up) * (size * 0.127)
        iceCut(lane, p - tangent, p + tangent, 0.038 * size, k + 6 * u, snow: 0.81)
      }
    }

    // Draw the further bank first in the translucent pass.
    if dot(high.edge - low.edge, lane.view) < 0 {
      snowCrest(lane, high)
      snowCrest(lane, low)
    } else {
      snowCrest(lane, low)
      snowCrest(lane, high)
    }
    drivenSnow(cue, lane, low, high)
    guard t >= 0 else { return }
    snowDrifts(lane, t)
    if t >= 6 {
      let shoulder = lane.face + lane.axis * IceCue.lowSkid + lane.up * 0.32
      iceSpray(lane, shoulder, t - 6, storm: true)
    }
  }

  // Three cut faces per section. The dark underside rolls into view
  // as each cornice folds over, exposing the white windward ridge.
  private mutating func snowCrest(_ lane: IceLane, _ gust: SnowGust) {
    guard gust.weight > 0.005 else { return }
    let reverse = dot(lane.side, lane.view) < 0
    for index in 0..<5 {
      let i = reverse ? 4 - index : index
      let x = Float(i - 2) * 0.46 + 0.08 * sin(gust.roll + Float(i))
      let width = (0.071 + 0.036 * cos(7.3 * x + gust.roll)) * gust.weight
      let start = gust.curl(lane, x, 0).point
      var a = start
      var b = start
      var c = start
      for j in 1...14 {
        let u = Float(j) / 14
        let (p, normal) = gust.curl(lane, x, u)
        let r = width * 4 * u * (1 - u)
        let ridge = p + normal * (r * 0.48)
        let left = p + lane.side * r - normal * (r * 0.23)
        let right = p - lane.side * r - normal * (r * 0.23)
        if j == 1 {
          iceFacet(lane, left, ridge, start, nil, 0.97)
          iceFacet(lane, right, left, start, nil, 0.31)
          iceFacet(lane, ridge, right, start, nil, 0.69)
        } else {
          iceFacet(lane, a, b, left, j == 14 ? nil : ridge, 0.97)
          iceFacet(lane, b, c, right, j == 14 ? nil : left, 0.31)
          iceFacet(lane, c, a, ridge, j == 14 ? nil : right, 0.69)
        }
        (a, b, c) = (ridge, left, right)
      }
    }
  }

  // Lift slivers off the turf and accelerate them into the bank. Sample
  // the flight tangent for the long axis. The larger flakes lag behind
  // the hard grains and tumble end over end through the open channels.
  private mutating func drivenSnow(
    _ cue: IceCue, _ lane: IceLane, _ low: SnowGust, _ high: SnowGust
  ) {
    for i in 0..<156 {
      let gust = i.isMultiple(of: 2) ? low : high
      guard gust.weight > 0 else { continue }
      let k = Float(i)
      let flake = i.isMultiple(of: 11)
      let speed = (flake ? 0.014 : Float(0.032)) + 0.013 * abs(cos(11.37 * k))
      let u = (cue.time * speed + 0.61803 * k).truncatingRemainder(dividingBy: 1)
      let x = sin(k * 2.4)
      let size = 4 * u * (1 - u) * gust.weight
      let run = gust.reach + 0.44 + 0.37 * sin(4.37 * k)
      let arc = gust.high ? Float(0.36) : 0.21
      let spin = k + 3.7 * u
      let sweep = x * gust.span * (0.47 + 0.71 * u) + 0.14 * sin(spin)
      let rise = arc * (1.25 + 0.97 * sin(spin)) + 0.19 * gust.split
      let trail = run * (1 - u * (0.59 + 0.41 * u))
      let pos = gust.edge - lane.axis * trail + lane.side * sweep + lane.up * rise
      if flake {
        let meridian = lane.axis * cos(spin) + lane.side * sin(spin)
        iceStar(lane, pos, meridian, lane.up, 0.167 * size, k + 2.7 * u)
      } else {
        let velocity = lane.axis * (run * (0.59 + 0.82 * u))
        let drift = lane.side * (0.71 * x * gust.span + 0.518 * cos(spin))
        let tangent = velocity + drift + lane.up * (3.589 * arc * cos(spin))
        let half = tangent * ((0.017 + 0.031 * abs(sin(k))) * size)
        let width = (0.010 + 0.021 * abs(cos(k * 7.7))) * size
        iceCut(lane, pos - half, pos + half, width, spin, snow: 0.94)
      }
    }
  }

  // The low gust piles snow against the feet. On the second skid the
  // mounds split into two stationary furrows that subside in its wake.
  private mutating func snowDrifts(_ lane: IceLane, _ t: Float) {
    for i in 0..<18 {
      let k = Float(i / 2)
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      let u = t - k * 1.73
      let pile = smooth(u, 0, 3) * (1 - smooth(u, 5, 12))
      guard pile > 0 else { continue }
      let bank = 0.35 + 0.035 * k + 0.074 * sin(k * 2.73)
      let r = (0.093 + 0.045 * cos(k * 4.2 + hand)) * pile
      // Curve the tracks toward the landing after the low skid. Use
      // distance so the deposited snow stays put through the step home.
      let along = k * 0.147 - 0.36
      let across = IceCue.crossSkid * smooth(along, IceCue.lowSkid, 0.55)
      let drift = lane.mark + lane.axis * along + lane.side * (across + hand * bank)
      let p = drift + lane.up * r
      let edge = (lane.axis + lane.side * (0.47 * hand)) * (1.96 * r)
      iceCut(lane, p - edge, p + edge, r, k, snow: 0.88, prism: true)
    }
  }
}
