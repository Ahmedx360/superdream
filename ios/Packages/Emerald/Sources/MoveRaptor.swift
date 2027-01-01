import simd

// Sky Attack raises a hawk of hard light above the caster, one quill at a
// time. Knock Off winds up a shadow arm for a single open-handed swat. The
// announcement can load and unwind on its own. Only an HP write lets go.
private struct RaptorCue {
  typealias V = SIMD3<Float>
  // Lanes run diagonally over the clearing. Both sides share one near
  // sideline, and the hawk displays to the same seat in the audience.
  static let near = V(0.6, 0, 0.8)
  static let house = V(0.36, 0, 0.933)

  let sky, missed, knockout: Bool
  let age, hit, side, arrival, ready: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "sky attack": sky = true
    case "knock off": sky = false
    default: return nil
    }
    age = beat.performanceAge
    side = beat.side
    missed = beat.missed
    hit = missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    // Six ticks is also the airfoil contact in AltariaRig's dive. An early
    // HP write borrows a few more to finish the turn onto the lane.
    ready = smooth(age, 28, 76) * (1 - smooth(age, 223, 263))
    // The camera stage measures reach at this same fully extended pose.
    arrival = beat.move.contactLead + ((sky ? 5 : 3) * (1 - ready)).rounded()
  }

  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var time: Float { age + max(0, hit) }
  var strike: Float { hit - arrival }  // zero on contact
  var close: Float { min(1, max(0, hit / arrival)) }
  var hold: Float { 1 - smooth(age, 214, 261) }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Field pitches around the sole. Lift the low toe clear of the lawn.
  private func toe(_ p: Pose) -> Float {
    let s = sin(p.tilt)
    return max(0.33 * s, -0.42 * s) + 0.16 * abs(sin(p.action.z))
  }

  // Local x is toward the camera, y down the lane. Yaw is toward the camera.
  func caster() -> Pose {
    var p = sky ? stoop() : swat()
    p.lift = max(p.lift, toe(p))
    return p
  }

  // Sink under the gathering light, float up into it, then fall with it.
  private func stoop() -> Pose {
    let bow = clock.envelope(.announce, 3, 25, 31, 47)
    let float = smooth(age, 31, 74) * hold
    let sway = sin((time - 60) * 0.082) * float
    let tense = clock.envelope(.announce, 112, 150, 214, 244)
    let t = missed ? age - 72 : hit
    let u = min(1, max(0, t / arrival))
    let dive = u * u * (1.4 - 0.4 * u)
    let release = arrival + 2
    let back = min(1, max(0, (t - release) / (31 - release)))
    let home = 1 - smooth(back, 0, 1)
    let vault = 4 * back * (1 - back)
    let flare = smooth(t, arrival, release + 4) * (1 - smooth(t, 20, 30))
    let land = arc(t, 28, 37) + clock.envelope(.announce, 254, 260, 260, 264) * (1 - u)
    let wait = 1 - dive
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (-0.13 * bow - 0.22 * float - 0.09 * tense) * wait + 1.48 * dive * home
    p.position.x = 0.07 * sway * wait - 0.33 * vault
    p.lift = (0.62 * float + 0.055 * sway - 0.075 * tense) * wait
    p.lift += 0.46 * arc(t, 0, arrival) + 0.70 * dive * (1 - smooth(back, 0.2, 1)) + 0.42 * vault
    p.yaw = (0.17 * float + 0.05 * sway) * wait + 0.42 * flare
    p.tilt = 0.25 * bow * wait - 0.21 * float * wait - 0.09 * tense * wait
    p.tilt += 0.64 * dive * (1 - smooth(t, arrival, arrival + 6)) - 0.33 * flare + 0.13 * land
    p.action.x = (0.24 * bow + 0.09 * tense) * wait + 0.18 * land
    p.action.y = 0.78 * float * wait + 0.93 * flare
    p.action.z = 0.05 * sway * wait
    // The body itself is "glowing", brightest as the last quill sets.
    let gleam = clock.envelope(.announce, 34, 88, 96, 132)
    p.flash = (0.23 * float + 0.26 * gleam) * (1 - smooth(hit, arrival, arrival + 9))
    return p
  }

  // Slink to the blind side on SableyeRig's ambush line, coil, then whip the
  // shoulders back across the lane and let the empty swing turn the heels.
  private func swat() -> Pose {
    let creep = smooth(age, 31, 81) * (1 - smooth(age, 216, 263))
    let coil = smooth(age, 44, 92) * hold
    let dip = arc(age, 4, 36)
    let itch = sin((time - 70) * 0.12) * coil
    let t = missed ? age - 72 : hit
    let u = min(1, max(0, t / arrival))
    let drive = u * u * (3 - 2 * u)
    let wait = 1 - drive
    let whip = smooth(t, arrival - 3, arrival + 3)
    let skid = clock.envelope(.hit, arrival + 1, arrival + 5, arrival + 6, arrival + 13)
    let back = min(1, max(0, (t - arrival - 7) / (30 - arrival - 7)))
    let home = 1 - smooth(back, 0, 1)
    let hop = 4 * back * (1 - back)
    let land = arc(t, 28, 37)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.73 * creep - 0.07 * coil + 0.018 * itch) * wait + 1.34 * drive * home
    p.position.y += 0.10 * skid
    p.position.x = -(0.43 * creep) * wait + 0.15 * whip * home
    p.yaw = -(0.22 * dip + 0.52 * coil + 0.03 * itch) * wait
    p.yaw += (1.02 * whip - 0.32 * drive) * home
    p.tilt = (0.13 * dip + 0.19 * coil) * wait + 0.24 * drive * home - 0.17 * hop + 0.12 * land
    p.action.x = (0.12 * dip + 0.20 * coil + 0.02 * itch) * wait + 0.17 * skid + 0.17 * land
    p.action.y = 0.82 * drive * (1 - smooth(t, arrival + 3, arrival + 10))
    p.action.z = (0.24 * whip * home - 0.16 * coil * wait) * side
    p.lift = 0.17 * arc(age, 31, 81) * wait + 0.19 * arc(t, 0, arrival) + 0.25 * hop
    return p
  }

  func receiver() -> Pose {
    let t = strike
    let cue = MoveTimeline(age: age, hit: t)
    let flinch = clock.envelope(.announce, 58, 112, 214, 255) * (1 - smooth(hit, 0, arrival))
    let home = knockout ? 0 : smooth(hit, arrival + 16, 35)
    let step = 4 * home * (1 - home)
    var p = Pose(position: .zero, yaw: 0)
    if sky {
      // Pressed flat for two frames, then blown back off both feet.
      let crush = cue.envelope(.hit, 0, 2, 2, 7)
      let u = min(1, max(0, (t - 2) / 13))
      let fly = 4 * u * (1 - u)
      let skid = cue.envelope(.hit, 13, 16, 17, 24)
      p.position.y = (0.79 * u * (2 - u) + 0.06 * crush) * (1 - home)
      p.position.x = 0.13 * fly
      p.lift = 0.49 * fly
      p.tilt = 0.27 * crush - 0.57 * fly + 0.19 * skid
      p.yaw = 0.31 * fly - 0.12 * skid
      p.action.x = 0.36 * crush + 0.23 * skid
      p.action.z = -0.21 * fly
      p.flash = 0.62 * cue.envelope(.hit, 0, 1, 3, 10)
    } else {
      // All the force goes across the lane. The body turns after the hand,
      // catches one foot and shakes off the surprise.
      let slap = cue.envelope(.hit, 0, 2, 3, 9)
      let u = min(1, max(0, t / 10))
      let shove = u * (2 - u) * (1 - home)
      let spin = smooth(t, 0, 7) * (1 - smooth(t, 10, 21))
      let shake = sin((t - 12) * 0.86) * cue.envelope(.hit, 12, 15, 17, 25)
      p.position = V2(0.40 * shove, 0.23 * shove)
      p.yaw = 0.94 * spin - 0.16 * shake
      p.tilt = 0.21 * slap - 0.11 * spin
      p.lift = 0.17 * arc(t, 1, 11)
      p.action.x = 0.21 * slap + 0.12 * cue.envelope(.hit, 9, 12, 12, 17)
      p.action.z = (0.05 * shake - 0.29 * spin) * side
      p.flash = 0.36 * cue.envelope(.hit, 0, 1, 2, 8)
    }
    p.tilt -= 0.09 * step
    p.lift += 0.13 * step
    p.action.x += 0.085 * flinch
    p.tilt -= 0.05 * flinch
    p.lift = max(p.lift, toe(p))
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseRaptor(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = RaptorCue(self) else { return false }
    if missed && !casting { return true }
    let delta = casting ? cue.caster() : cue.receiver()
    let lane = casting ? forward : -forward
    p.position += lane * delta.position.y + V2(0.6, 0.8) * delta.position.x
    p.yaw += delta.yaw * (casting ? -side : side)
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.scale *= delta.scale
    p.action += delta.action
    p.flash += delta.flash
    return true
  }
}

// Closed facets are painted far to near. Ink tests scene depth but does not
// write it, so a wing has to pass in front of its own body here.
private struct RaptorPaint {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  private struct Face {
    let a, b, c: V
    let x, y, z: C
    let depth: Float
  }
  let view: V
  private let sun = normalize(V(0.39, 0.86, 0.33))
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    faces.reserveCapacity(4200)
  }

  mutating func finish(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + faces.count * 3)
    for f in faces {
      ink.vertices.append(.init(position: f.a, color: f.x))
      ink.vertices.append(.init(position: f.b, color: f.y))
      ink.vertices.append(.init(position: f.c, color: f.z))
    }
  }

  enum Skin { case light, shadow }
  struct Dab {
    var p: V
    var u: Float  // root to tip
    var edge: Float = 0
  }

  mutating func facet(
    _ a: Dab, _ b: Dab, _ c: Dab, _ skin: Skin, _ alpha: Float, closed: Bool = false
  ) {
    var n = cross(b.p - a.p, c.p - a.p)
    let area = length_squared(n)
    guard alpha > 0.004, area > 1e-15 else { return }
    n /= sqrt(area)
    let face = dot(n, view)
    if closed && face < 0 { return }
    if face < 0 { n = -n }
    let key = max(0, dot(n, sun))
    let rim = 1 - smooth(abs(face), 0.04, 0.72)
    func tone(_ d: Dab) -> C {
      switch skin {
      case .light:
        // Gold at the quill, white-hot past the middle, a blue lee edge.
        // Shade keeps the layers legible in front of white plumage.
        let gold = V(1, 0.53, 0.035), white = V(1, 0.99, 0.84), blue = V(0.03, 0.34, 1)
        var rgb = gold + (white - gold) * smooth(d.u, 0.04, 0.60)
        rgb += (blue - rgb) * min(1, d.edge)
        rgb *= 0.58 + 0.70 * key
        rgb += V(0.26, 0.21, 0.09) * (rim * (1 - 0.8 * min(1, d.edge)))
        return C(simd_min(rgb, V(repeating: 1.12)), alpha)
      case .shadow:
        let ink = V(0.012, 0.004, 0.035), plum = V(0.13, 0.018, 0.33), rose = V(1, 0.10, 0.53)
        var rgb = ink + (plum - ink) * (0.10 + 1.25 * key * key)
        let nail = 0.72 * smooth(d.u, 0.62, 1)
        rgb += (rose - rgb) * min(1, 0.70 * rim + d.edge + nail)
        return C(rgb, alpha)
      }
    }
    faces.append(
      Face(a: a.p, b: b.p, c: c.p, x: tone(a), y: tone(b), z: tone(c),
        depth: dot(view, a.p + b.p + c.p)))
  }

  mutating func tile(
    _ a: Dab, _ b: Dab, _ c: Dab, _ d: Dab, _ skin: Skin, _ alpha: Float, closed: Bool = false
  ) {
    facet(a, b, c, skin, alpha, closed: closed)
    facet(a, c, d, skin, alpha, closed: closed)
  }

  // A keeled quill: raised shaft, narrow leading vane, split trailing vane.
  // 'fore' points at the leading edge and 'top' away from the wing surface.
  mutating func quill(
    _ root: V, _ along: V, _ fore: V, _ top: V, _ length: Float, _ width: Float,
    bow: Float, alpha: Float, notch: Bool = false, sharp: Bool = false, skin: Skin = .light
  ) {
    guard length > 0.012, alpha > 0.004 else { return }
    let steps = 6
    var last: (Dab, Dab, Dab)?
    for i in 0...steps {
      let u = Float(i) / Float(steps)
      let swell = smooth(u, -0.12, 0.30) * (sharp ? 1 - u * u : sqrt(max(0, 1 - powf(u, 5))))
      let w = width * swell
      let spine = root + along * (length * u) - top * (bow * length * u * u)
        - fore * (0.10 * length * u * u)
      let cut: Float = notch && i == 4 ? 0.55 : 1
      let ridge = Dab(p: spine + top * (0.20 * w), u: u * 0.82)
      let lead = Dab(p: spine + fore * (0.42 * w), u: u, edge: 0.04)
      let trail = Dab(p: spine - fore * (0.95 * w * cut) - along * (0.16 * w), u: u, edge: 0.22 + 0.50 * u)
      if let (r, l, t) = last {
        tile(l, lead, ridge, r, skin, alpha)
        tile(r, ridge, trail, t, skin, alpha)
      }
      last = (ridge, lead, trail)
    }
  }

  // A round-section limb through a list of knots, capped by zero radii.
  mutating func limb(_ knots: [(p: V, r: Float, u: Float)], _ skin: Skin, _ alpha: Float,
    sides: Int = 7, flat: Float = 1, across: V = V(0, 1, 0)
  ) {
    guard knots.count > 1 else { return }
    var previous = [Dab]()
    for i in knots.indices {
      let k = knots[i]
      let run = knots[min(i + 1, knots.count - 1)].p - knots[max(0, i - 1)].p
      let z = length_squared(run) > 1e-10 ? normalize(run) : V(0, 1, 0)
      var x = across - z * dot(across, z)
      if length_squared(x) < 1e-5 { x = cross(z, V(0.3, 0.2, 0.93)) }
      x = normalize(x)
      let y = cross(z, x)
      let ring = (0..<sides).map { j -> Dab in
        let a = 2 * Float.pi * Float(j) / Float(sides)
        return Dab(p: k.p + (x * (cos(a) * flat) + y * sin(a)) * k.r, u: k.u)
      }
      if i > 0 {
        for j in 0..<sides {
          let n = (j + 1) % sides
          tile(previous[j], previous[n], ring[n], ring[j], skin, alpha, closed: true)
        }
      }
      previous = ring
    }
  }

  // Splintered light or shadow, a long octahedron with one heavy end.
  mutating func shard(_ p: V, _ along: V, _ across: V, _ size: Float, _ stretch: Float,
    _ skin: Skin, _ alpha: Float, u: Float = 0.5
  ) {
    guard size > 0.002 else { return }
    let side = cross(along, across)
    let tip = Dab(p: p + along * (size * stretch), u: u + 0.3, edge: 0.35)
    let heel = Dab(p: p - along * (size * stretch * 0.48), u: u - 0.3)
    let belt = [across, side, -across, -side].map { Dab(p: p + $0 * size, u: u) }
    for i in 0..<4 {
      let n = belt[(i + 1) % 4]
      facet(belt[i], n, tip, skin, alpha, closed: true)
      facet(n, belt[i], heel, skin, alpha, closed: true)
    }
  }
}

// The hawk's own frame: right wing, bill and back. The body hangs from the
// breast so a nose-up display and a head-down stoop share every socket.
private struct Hawk {
  typealias V = SIMD3<Float>
  var origin: V
  var right, nose, back: V
  var gaze: V
  var size: Float
  var open: Float  // folded sickle to full display
  var flap: Float  // wings behind (+) or in front (-) of the breast
  var grown: Float
  var shed: Float
  var alpha: Float

  init(_ cue: RaptorCue, base: V, mark: V, axis: V) {
    let up = V(0, 1, 0), house = RaptorCue.house
    let t = cue.strike
    let u = cue.close
    grown = smooth(cue.age, 34, 98)
    let wave = sin((cue.time - 66) * 0.094)
    let load = cue.clock.envelope(.announce, 116, 158, 214, 244)
    // Clear a tall caster on the near mark. The far one can stand below.
    let ahead: Float = cue.side > 0 ? 1.12 : 0.66
    let perch = base + axis * (ahead - 0.12 * load) - house * 0.50
      + up * (1.10 + 0.32 * grown + 0.052 * wave + 0.07 * load)
    let turn = smooth(u, 0, 0.62)
    let dive = u * u * (1.6 - 0.6 * u)
    // Climb out steeply. The display belongs over the hit, not off screen.
    let exit = t < 0 ? 0 : 1 - powf(max(0, 1 - t / 13), 3)
    let rear = smooth(t, 0.5, 6)
    let high = mark - axis * 0.34 + up * 0.98 - house * 0.40
    var p = perch + (mark - perch) * dive + up * (0.24 * cue.arc(u, 0, 1))
    if t > 0 {
      p = mark + (high - mark) * exit + axis * (0.63 * sin(.pi * min(1, t / 9))) + up * (0.008 * t)
    }
    origin = p
    let line = normalize(mark - perch)
    let display = normalize(house * 0.84 + axis * (t > 0 ? 0.10 : 0.42))
    let rise = normalize(up + display * 0.24)
    var n = rise + (line - rise) * turn
    n += (rise - n) * rear
    nose = normalize(n)
    var b = -display + (up + display) * turn
    b += (-display - b) * rear
    b -= nose * dot(b, nose)
    back = normalize(b)
    right = cross(nose, back)
    let watch = normalize(axis * 0.92 + house * 0.24 - up * 0.17)
    gaze = normalize(watch + (nose - watch) * max(turn * (1 - rear), 0))
    open = 1 - turn * (1 - smooth(t, 1, 7))
    flap = 0.11 * wave + 0.31 * load + 0.46 * cue.arc(u, 0, 0.8)
    // Sweep the folded wings back through the first three ticks of the pull-up.
    flap += 0.74 * smooth(t, 0, 3) * (1 - smooth(t, 3, 9)) - 0.27 * cue.arc(t, 6, 17)
    flap -= 0.33 * cue.arc(cue.age, 62, 104)
    size = (0.60 + 0.12 * grown) * (1 + 0.17 * smooth(t, 1, 9))
    shed = max(smooth(t, 14, 28), 1 - cue.hold) * 1.0
    alpha = smooth(cue.age, 30, 46) * (1 - smooth(shed, 0.9, 1))
  }

  func at(_ x: Float, _ y: Float, _ z: Float) -> V {
    origin + (right * x + nose * y + back * z) * size
  }
}

extension BattleInk {
  mutating func drawRaptor(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = RaptorCue(beat) else { return false }
    guard !cue.missed, cue.hit < 37 else { return true }
    let up = V(0, 1, 0)
    let near = RaptorCue.near
    // Both supplied sockets move. Recover the mark and the struck chest so
    // light, turf and debris stay where the blow happened.
    let c = cue.caster()
    let base = root - axis * c.position.y - near * c.position.x - up * c.lift
    let r = cue.receiver()
    let heading = (cue.side > 0 ? Float(-0.927) : 2.215) + cue.side * r.yaw
    let neck = up * cos(r.tilt) + V(sin(heading), 0, cos(heading)) * sin(r.tilt)
    let foot = target - neck * (0.52 * r.scale) - up * r.lift
      - axis * r.position.y - near * r.position.x
    var paint = RaptorPaint(view)
    if cue.sky {
      skyAttack(cue, base, foot, axis, view, &paint)
    } else {
      knockOff(cue, base, root, foot, axis, view, &paint)
    }
    paint.finish(&self)
    return true
  }

  private mutating func skyAttack(
    _ cue: RaptorCue, _ base: V, _ foot: V, _ axis: V, _ view: V, _ paint: inout RaptorPaint
  ) {
    let up = V(0, 1, 0)
    let near = RaptorCue.near
    let t = cue.strike
    let mark = foot - axis * 0.26 + up * 0.62
    let ground = V(foot.x, base.y + 0.02, foot.z)
    let gold = C(1, 0.72, 0.24, 1)
    let charge = smooth(cue.age, 12, 70) * cue.hold * (1 - smooth(cue.hit, 0, cue.arrival))
    let wash = smooth(t, 0, 3) * (1 - smooth(t, 9, 24))
    let run = smooth(t, 0, 18)
    if t >= 0 {
      illuminate(Impact(source: C(mark, t + 1), impulse: C(normalize(axis * 0.7 - up * 0.7), 1.42),
        tint: C(1, 0.80, 0.42, 1)))
      bend(axis, C(ground + axis * (1.25 * run) + near * (0.62 * run), 0.92 * wash),
        C(ground + axis * (1.25 * run) - near * (0.62 * run), 0.92 * wash),
        C(ground - axis * (0.72 * run), 0.55 * wash))
    } else {
      illuminate(Impact(tint: gold))
      let swoop = base + axis * (2.2 * cue.close)
      bend(axis, C(base + near * 0.5, 0.40 * charge), C(base - near * 0.5, 0.40 * charge),
        C(swoop, 0.7 * smooth(cue.close, 0, 0.8)))
    }

    let hawk = Hawk(cue, base: base, mark: mark, axis: axis)
    // A broken corona behind the shoulders. Unequal rays turn slowly while
    // the bird holds, then flash once more over the wound.
    let corona = max(
      smooth(cue.age, 66, 112) * cue.hold * (1 - smooth(cue.close, 0, 0.5)),
      smooth(t, 3, 8) * (1 - smooth(t, 15, 25)))
    if corona > 0.01 {
      let hub = hawk.at(0, 0.12, 0.25)
      for i in 0..<22 {
        let k = Float(i)
        let a = k * (2 * .pi / 22) + cue.time * 0.0055
        let ray = hawk.right * cos(a) + hawk.nose * sin(a)
        let twist = cross(ray, hawk.back)
        let long: Float = i % 2 == 0 ? 1.42 : 1.02 + 0.13 * sin(4 * k)
        let from = hub + ray * (0.52 * hawk.size)
        let to = hub + ray * (long * (0.55 + 0.45 * corona) * hawk.size * 1.2)
        let w = twist * ((i % 2 == 0 ? 0.034 : 0.019) * corona)
        strip([from, from + (to - from) * 0.4, to], [w * 0.4, w, .zero],
          C(1, 0.79, 0.35, 0.85 * corona), 1)
      }
    }
    // Splinters lift off the lawn and fall upward into the breast.
    for i in 0..<30 {
      let k = Float(i)
      let u = (cue.age - 12 - 3.1 * k) / 38
      guard u > 0, u < 1, cue.hit < 0 else { continue }
      let a = k * 2.4 + 2.7 * u
      let reach = (1.25 + 0.35 * sin(3.1 * k)) * (1 - u) + 0.10
      let out = V(cos(a), 0, sin(a))
      let p = base + out * reach + (hawk.origin - base) * (u * u) + up * (0.08 + 0.35 * u * (1 - u))
      let run = normalize(hawk.origin - p + V(-sin(a), 0, cos(a)) * 0.5)
      paint.shard(p, run, normalize(cross(run, out)), 0.031 * sin(.pi * u), 3.8, .light, 1, u: 0.72)
    }

    if hawk.alpha > 0.004 { paintHawk(hawk, cue, &paint) }

    // Pressed air peels away from the stoop as four narrow blades.
    let fall = smooth(cue.close, 0.25, 0.8) * (1 - smooth(t, 1, 7))
    if fall > 0.01 {
      for i in 0..<4 {
        let a = Float(i) * .pi / 2 + 0.6
        let out = hawk.right * cos(a) + hawk.back * sin(a)
        let points = (0...12).map { j -> V in
          let u = Float(j) / 12
          return hawk.at(0, 0.78 - 2.5 * (1 - u), 0) + out * (0.10 + 0.42 * sqrt(1 - u))
        }
        let widths = (0...12).map { out * (0.075 * sin(.pi * Float($0) / 12) * fall) }
        strip(points, widths, C(0.30, 0.68, 1, 1.1 * fall), 1)
      }
    }
    guard t >= 0 else { return }

    // The ground answers with a crown of standing blades. It opens from
    // the attacker's side and closes away down the lane.
    for i in 0..<19 {
      let k = Float(i)
      let a = k * (2 * .pi / 19)
      let out = axis * cos(a) + near * sin(a)
      let lag = 1.1 * (1 + cos(a))
      let grow = smooth(t, lag * 0.5, 4 + lag)
      let sink = smooth(t, 9 + lag, 19 + 2 * lag)
      let tall = (0.62 + 0.27 * sin(5.3 * k)) * (1 + 0.38 * cos(a)) * grow * (1 - sink) * 1.12
      guard tall > 0.02 else { continue }
      let p = ground + out * (0.30 + 0.62 * grow + 0.36 * sink)
      let lean = normalize(up + out * (0.38 + 0.75 * sink))
      paint.quill(p, lean, normalize(cross(out, lean)), -out, tall, 0.105 * (1 - 0.4 * sink),
        bow: 0.24, alpha: 1 - smooth(sink, 0.7, 1), sharp: true)
    }
    if t < 17 {
      let u = smooth(t, 0, 16)
      for j in 0..<2 {
        let radius = 0.34 + (1.35 + 0.42 * Float(j)) * u
        let points = (0...40).map { i -> V in
          let a = Float(i) * .pi / 20
          return ground + (axis * cos(a) + near * sin(a)) * radius + up * (0.035 + 0.02 * Float(j))
        }
        let widths = (0...40).map { i -> V in
          let a = Float(i) * .pi / 20
          return (axis * cos(a) + near * sin(a)) * (0.13 * (1 - u))
        }
        strip(points, widths, j == 0 ? gold : C(0.24, 0.62, 1, 1 - u), 1)
      }
    }
    burst(mark, normalize(axis - up * 0.35), view, t, 1.16)
    // Loose quills inherit the blast, stall, then rock down edge to edge.
    for i in 0..<13 {
      let k = Float(i)
      let u = (t - 2 - 0.45 * k) / (27 - 0.3 * k)
      guard u > 0, cue.hit < 36.9 else { continue }
      let v = min(1, u)
      let a = k * 2.4
      let out = axis * (0.35 + 0.8 * cos(a)) + near * (0.95 * sin(a))
      let drift = 1 - exp(-4.4 * v)
      let rock = sin(9 * v + k)
      let y = 1.55 * drift * (0.62 + 0.38 * abs(sin(2.2 * k))) - 1.25 * v * v
      let p = mark + out * (0.86 * drift) + near * (0.13 * rock * v) + up * y
      let along = normalize(out * (0.4 + rock * 0.4) + near * cos(4 * v + k) + up * (0.7 * rock))
      let top = normalize(cross(along, normalize(up + near * 0.8 * cos(7 * v + k))))
      let fade = smooth(u, 0, 0.12) * (1 - smooth(cue.hit, 30, 36.8))
      paint.quill(V(p.x, max(ground.y + 0.05, p.y), p.z), along, cross(top, along), top,
        (0.37 + 0.09 * sin(4 * k)) * (0.5 + 0.5 * fade), 0.064, bow: 0.28 * rock, alpha: fade)
    }
  }

  private func paintHawk(_ h: Hawk, _ cue: RaptorCue, _ paint: inout RaptorPaint) {
    // Raise the small feathers on whichever face the lens can see.
    let front: Float = dot(h.back, paint.view) > 0 ? 1 : -1
    let s = h.size
    // Coming apart: outermost quills let go first and slide down the wind.
    func loose(_ order: Float) -> Float { smooth(h.shed * 1.45 - order * 0.45, 0, 1) }
    func emerge(_ order: Float) -> Float { smooth(h.grown * 1.55 - order * 0.55, 0, 1) }

    for sign: Float in [-1, 1] {
      let x = h.right * sign
      func dir(_ a: Float, _ lift: Float) -> V {
        // Rotate each bone in the wing plane, then behind the breast.
        normalize((x * cos(a)) * cos(lift) + h.back * (cos(a) * sin(lift)) + h.nose * sin(a))
      }
      func mix(_ shut: Float, _ wide: Float) -> Float { shut + (wide - shut) * h.open }
      let l0 = h.flap, l1 = h.flap * 1.28 + 0.07, l2 = h.flap * 1.52 - 0.05
      let upper = dir(mix(-1.02, 0.66), l0)
      let fore = dir(mix(0.80, 0.33), l1)
      let handAngle = mix(-1.33, 0.60)
      let hand = dir(handAngle, l2)
      let shoulder = h.at(0.13 * sign, 0.21, 0.03)
      let sprout = emerge(0)
      let elbow = shoulder + upper * (0.31 * s * sprout)
      let wrist = elbow + fore * (0.45 * s * emerge(0.25))
      let finger = wrist + hand * (0.25 * s * emerge(0.5))
      let armAlpha = h.alpha * (1 - loose(0.1))
      paint.limb(
        [(shoulder - upper * (0.07 * s), 0, 0.2), (shoulder, 0.082 * s, 0.25),
          (elbow, 0.063 * s, 0.3), (wrist, 0.047 * s, 0.4), (finger, 0.024 * s, 0.5),
          (finger + hand * (0.05 * s), 0, 0.5)], .light, armAlpha)
      func feather(
        _ root: V, _ angle: Float, _ lift: Float, _ length: Float, _ width: Float,
        _ order: Float, _ rise: Float, bow: Float, notch: Bool = false
      ) {
        let e = emerge(order)
        let drop = loose(1 - order)
        guard e > 0.01, drop < 0.99 else { return }
        let along = dir(angle, lift)
        // Leading vane: a quarter turn back toward the bill in the plane.
        var lead = h.nose * cos(angle) - x * sin(angle)
        lead = normalize(lead - along * dot(lead, along))
        var top = cross(along, lead)
        if dot(top, h.back) < 0 { top = -top }
        top *= front
        let wind = along * 0.55 - h.nose * 0.5 + h.back * 0.3
        let p = root + top * (rise * s) + wind * (drop * 0.62 * s)
        let turn = normalize(along + lead * (1.3 * drop * sin(order * 21)))
        paint.quill(p, turn, normalize(lead - turn * dot(lead, turn)), top,
          length * s * e * (1 - 0.72 * drop), width * s * (0.35 + 0.65 * e) * (1 - 0.6 * drop),
          bow: bow * front, alpha: h.alpha * (1 - drop), notch: notch)
      }
      // Ten primaries fan from the hand. The outer five emarginate.
      for i in 0..<10 {
        let k = Float(i) / 9
        let root = wrist + (finger - wrist) * (1 - k)
        let fan = mix(handAngle - 0.02 - 0.07 * k, handAngle - 0.10 - 1.66 * powf(k, 0.86))
        let length = 0.88 + 0.26 * sin(.pi * (0.24 + 0.60 * k)) - 0.19 * k
        let ripple = 0.05 * sin(cue.time * 0.17 - k * 3) * h.open
        feather(root, fan, l2 + ripple - 0.05 * k, length, 0.088, 1 - 0.42 * k, -0.012 * k,
          bow: 0.12 - 0.20 * h.flap, notch: i < 5)
      }
      for i in 0..<10 {
        let k = Float(i) / 9
        let root = wrist + (elbow - wrist) * k * 1.12
        let fan = mix(-1.42 - 0.04 * k, -1.17 - 0.33 * k)
        feather(root, fan, l1 - 0.06 * k, 0.66 - 0.13 * k, 0.094, 0.56 - 0.38 * k,
          -0.013 - 0.012 * k, bow: 0.10)
      }
      // Three scalloped covert rows roof over the quills.
      for row in 0..<3 {
        let n = [11, 9, 8][row]
        for i in 0..<n {
          let k = Float(i) / Float(n - 1)
          let bone = k < 0.36
          let root = bone ? finger + (wrist - finger) * (k / 0.36)
            : wrist + (elbow - wrist) * ((k - 0.36) / 0.64)
          let fan = mix(-1.36, bone ? handAngle - (row == 2 ? 0.20 : 0.52) - 2.4 * k : -1.12 - 0.22 * k)
          feather(root, fan, l1, [0.37, 0.23, 0.13][row], [0.072, 0.063, 0.052][row],
            0.72 - 0.5 * k, [0.024, 0.047, 0.070][row], bow: 0.16)
        }
      }
    }

    // Seven tail quills and two streamers, spread as an air brake.
    for i in -4...4 {
      let k = Float(i) / 4
      let stream = abs(i) == 4
      let e = emerge(0.25 + 0.4 * abs(k))
      let drop = loose(1 - abs(k) * 0.8)
      guard e > 0.01, drop < 0.99 else { continue }
      let a = k * (0.13 + 0.55 * h.open)
      let along = normalize(-h.nose * cos(a) + h.right * sin(a) - h.back * (0.12 * h.open))
      let lead = normalize(cross(along, h.back)) * (k < 0 ? 1 : -1)
      let sway = 0.07 * sin(cue.time * 0.11 + k * 2)
      paint.quill(h.at(0.045 * k, -0.35, 0.01) + along * (0.4 * drop * s),
        normalize(along + h.right * sway), lead, h.back * front,
        (stream ? 1.18 : 0.72 - 0.12 * abs(k)) * s * e, (stream ? 0.052 : 0.090) * s,
        bow: (stream ? 0.30 : 0.10) * front, alpha: h.alpha * (1 - drop))
    }

    // Deep breast, narrow waist and a hooked bill turned to the mark.
    let e = emerge(0)
    let bodyAlpha = h.alpha * (1 - loose(0))
    let throat = h.at(0, 0.41, -0.02)
    let skull = throat + (h.nose * 0.13 + h.gaze * 0.10) * s
    paint.limb(
      [(h.at(0, -0.46, 0.02), 0, 0.62), (h.at(0, -0.33, 0), 0.075 * s * e, 0.55),
        (h.at(0, -0.10, -0.02), 0.150 * s * e, 0.44), (h.at(0, 0.14, -0.03), 0.183 * s * e, 0.36),
        (h.at(0, 0.30, -0.02), 0.140 * s * e, 0.33), (throat, 0.098 * s * e, 0.36),
        (skull, 0.108 * s * e, 0.40), (skull + h.gaze * (0.09 * s), 0.070 * s * e, 0.42),
        (skull + h.gaze * (0.13 * s), 0, 0.4)], .light, bodyAlpha, sides: 14)
    let brow = normalize(h.nose - h.gaze * dot(h.nose, h.gaze))
    let cheek = cross(h.gaze, brow)
    paint.limb(
      [(skull + h.gaze * (0.07 * s), 0.052 * s * e, 0.06), (skull + (h.gaze * 0.155 - brow * 0.004) * s, 0.036 * s * e, 0.03),
        (skull + (h.gaze * 0.205 - brow * 0.045) * s, 0.017 * s * e, 0),
        (skull + (h.gaze * 0.20 - brow * 0.105) * s, 0, 0)], .light, bodyAlpha, sides: 6)
    for sign: Float in [-1, 1] {
      let eye = skull + (h.gaze * 0.055 + brow * 0.022 + cheek * (0.088 * sign)) * s
      paint.shard(eye, normalize(h.gaze - brow * 0.3), brow, 0.023 * s * e, 2.0, .shadow, bodyAlpha)
      for i in 0..<3 {
        let k = Float(i)
        let along = normalize(-h.gaze + brow * (0.75 - 0.3 * k) + cheek * (0.24 * sign))
        paint.quill(skull + (brow * 0.075 - h.gaze * (0.02 + 0.03 * k)) * s, along,
          normalize(cross(along, cheek)), cheek * sign, (0.30 - 0.05 * k) * s * e, 0.035 * s,
          bow: 0.1, alpha: bodyAlpha)
      }
    }
    // Breast plumage, laid like roof slate over the smooth core.
    for row in 0..<7 {
      let y = 0.45 - 0.115 * Float(row)
      let girth: Float = [0.100, 0.128, 0.164, 0.190, 0.178, 0.148, 0.108][row]
      for i in 0..<7 {
        let a = (Float(i) - 3 + (row % 2 == 0 ? 0 : 0.5)) * 0.47
        let out = normalize(h.right * sin(a) + h.back * (front * cos(a)))
        let along = normalize(-h.nose + out * 0.16)
        let lead = normalize(cross(along, out))
        paint.quill(h.at(0, y, -0.02) + out * (girth * 1.05 * s * e), along, lead, out,
          0.23 * s * e, 0.064 * s, bow: 0.10, alpha: bodyAlpha)
      }
    }
  }
}

// An open palm of shadow on a long arm. The four fingers curl together on
// the wind-up and flick out one after another behind the slap.
private struct ShadowHand {
  typealias V = SIMD3<Float>
  let palm, reach, press, thumb: V
  let curl: Float

  init(_ cue: RaptorCue, _ base: V, _ mark: V, _ axis: V, at t: Float) {
    let up = V(0, 1, 0), near = RaptorCue.near
    let coil = smooth(cue.age, 36, 92) * cue.hold
    let tense = cue.clock.envelope(.announce, 108, 150, 214, 246)
    let breath = sin((cue.time - 60) * 0.11)
    // Hold beside the far shoulder on the wind-up, cross the body on contact.
    // The arm travels with the feet, so take the caster's pose at 'loaded'.
    let slink = smooth(cue.age, 31, 81) * (1 - smooth(cue.age, 216, 263))
    let feet = base + axis * (0.73 * slink) - near * (0.43 * slink)
    let rest = feet - near * (0.16 + 0.20 * coil) - axis * (0.06 + 0.24 * coil + 0.11 * tense)
      + up * (0.62 + 0.88 * coil + 0.045 * breath + 0.05 * tense)
    let u = min(1, max(0, 1 + t / cue.arrival))
    let swing = u * u * (2.2 - 1.2 * u)
    let path = normalize(axis * 0.50 + near * 0.70 - up * 0.52)
    let over = (mark - rest) * 0.5 + rest + up * 0.66 - near * 0.34
    let v = 1 - swing
    var p = rest * (v * v) + over * (2 * v * swing) + mark * (swing * swing)
    let through = smooth(t, -1, 8)
    if t > 0 { p = mark + path * (1.12 * (1 - exp(-t / 4.2))) + up * (0.018 * t) }
    palm = p
    let cocked = normalize(up * 0.93 - axis * 0.36 - near * 0.12)
    let slap = normalize(up * 0.67 + axis * 0.50 + near * 0.10)
    let after = normalize(axis * 0.74 + near * 0.62 - up * 0.1)
    var f = cocked + (slap - cocked) * smooth(u, 0.2, 1)
    f = normalize(f + (after - f) * through)
    reach = f
    // Show the open back of the hand to the audience until it swings.
    let aim = normalize(axis * 0.18 - RaptorCue.house)
    var q = aim + (path - aim) * smooth(u, 0.1, 0.9)
    q -= f * dot(q, f)
    press = normalize(q)
    thumb = cross(press, reach)
    curl = 0.27 + 0.10 * breath * coil + 0.24 * tense * (1 - u) - 0.42 * smooth(u, 0.5, 1) + 0.52 * through
  }
}

extension BattleInk {
  private mutating func knockOff(
    _ cue: RaptorCue, _ base: V, _ root: V, _ foot: V, _ axis: V, _ view: V,
    _ paint: inout RaptorPaint
  ) {
    let up = V(0, 1, 0)
    let near = RaptorCue.near
    let t = cue.strike
    let mark = foot - axis * 0.26 - near * 0.10 + up * 0.66
    let rose = C(1, 0.12, 0.48, 1)
    let send = normalize(axis * 0.50 + near * 0.70 - up * 0.52)
    let ground = V(foot.x, base.y + 0.02, foot.z)
    let form = smooth(cue.age, 22, 74) * cue.hold
    let power = max(form, smooth(cue.hit, 0, 3)) * (1 - smooth(t, 5, 13))
    if t >= 0 {
      illuminate(Impact(source: C(mark, t + 1), impulse: C(send, 0.88), tint: rose))
      let run = smooth(t, 0, 14)
      let kick = smooth(t, 0, 2) * (1 - smooth(t, 7, 19))
      let along = normalize(V(send.x, 0, send.z))
      bend(along, C(ground + along * (0.95 * run), 0.76 * kick), C(root, 0.28 * kick))
    } else {
      illuminate(Impact(tint: C(0.55, 0.10, 0.72, 1)))
      bend(axis, C(base, 0.22 * form), C(root + axis * 0.5, 0.6 * smooth(cue.close, 0, 0.8)))
    }

    if power > 0.01 {
      let hand = ShadowHand(cue, base, mark, axis, at: t)
      paintHand(hand, power, root + up * 0.50, t, cue, &paint)
      // Tongues of shade feed the wrist while the arm is cocked.
      for i in 0..<14 where cue.hit < 0 {
        let k = Float(i)
        let cycle = cue.age * 0.021 + k * 0.618
        let u = cycle - floorf(cycle)
        let a = k * 2.4 + 2.2 * u
        let out = (axis * cos(a) + near * sin(a)) * (0.62 * (1 - u) + 0.06)
        let p = base + up * (0.05 + 0.2 * u) + (hand.palm - base) * (u * u) + out
        let rise = normalize(up + (hand.palm - p) * 0.7)
        paint.shard(p, rise, normalize(cross(rise, out)), 0.030 * sin(.pi * u) * form, 3.4,
          .shadow, 0.95)
      }
    }
    // Sample the actual fingertips backwards. The sheet is widest along the
    // reach of the hand, with a hot outer lip and a hollow inner edge.
    let cut = smooth(cue.close, 0.2, 0.7) * (1 - smooth(t, 4, 13))
    if cut > 0.01 {
      let span = min(cue.hit, 7)
      var last: (V, V, V)?
      var edge = [V](), lip = [V]()
      let tail = smooth(t, 3, 13)
      for i in 0...22 {
        let u = Float(i) / 22
        let at = t - span * (1 - u) * (1 - tail)
        let h = ShadowHand(cue, base, mark, axis, at: at)
        let w = u * (1.5 - 0.5 * u) * (1 - 0.55 * smooth(u, 0.82, 1))
        let outer = h.palm + h.reach * 0.60
        let mid = h.palm + h.reach * (0.60 - 0.27 * w) - h.press * (0.05 * w)
        let inner = h.palm + h.reach * (0.60 - 0.72 * w)
        if let (a, b, c) = last {
          let body = cut * smooth(u, 0, 0.55)
          quad(a, outer, mid, b, C(0.92, 0.055, 0.44, 0.92 * body), C(0.21, 0.012, 0.42, 0.86 * body))
          quad(b, mid, inner, c, C(0.21, 0.012, 0.42, 0.86 * body), C(0.02, 0.003, 0.09, 0.04 * body))
        }
        last = (outer, mid, inner)
        edge.append(outer)
        lip.append(h.reach * (0.050 * w))
      }
      strip(edge, lip, C(1, 0.30, 0.62, 1.2 * cut), 1)
    }
    guard t >= 0 else { return }

    // One loud, lopsided star. Long points follow the hand; short ones
    // fold back at the shoulder.
    if t < 11 {
      let open = 1 - powf(1 - min(1, (t + 1) / 4), 2)
      let fade = smooth(t, 4, 11)
      let hub = mark + view * 0.52 + up * 0.10
      let a0 = normalize(cross(send, view))
      let b0 = normalize(cross(view, a0))
      for i in 0..<11 {
        let k = Float(i)
        let a = k * (2 * .pi / 11) + 0.21 * sin(3.7 * k)
        let ray = normalize(b0 * cos(a) + a0 * sin(a) + view * (0.30 * sin(2.3 * k)))
        let long = (i % 2 == 0 ? 0.66 : 0.36) * (1 + 0.55 * max(0, dot(ray, send))) * open
        let from = hub + ray * (0.015 + 0.60 * long * fade)
        let tip = hub + ray * (0.08 + 0.86 * long)
        let w = normalize(cross(ray, view)) * (0.080 * (1 - fade) * open)
        let ridge = from + view * (0.07 * (1 - fade)) + ray * 0.05
        let white = C(1, 0.93, 0.83, 1), hot = C(1, 0.16, 0.42, 1), dusk = C(0.38, 0.02, 0.42, 1)
        quad(from - w, ridge, tip, tip, white, hot)
        quad(from + w, ridge, tip, tip, hot, dusk)
      }
    }
    // Shade is struck off the body in lumps. Each lump follows its own arc,
    // bounces twice with less height and burns away where it settles.
    for i in 0..<17 {
      let k = Float(i)
      let spread = sin(k * 2.4)
      let flat = normalize(axis * (0.55 + 0.45 * cos(1.7 * k)) + near * (0.82 + 0.3 * spread))
      let speed = 0.056 + 0.030 * abs(cos(4.1 * k))
      let g: Float = 0.0125
      var vy = 0.025 + 0.070 * abs(sin(3.3 * k))
      var y = mark.y - ground.y - 0.1 + 0.16 * spread
      var clock = t - 0.35 * Float(i % 4)
      guard clock > 0 else { continue }
      let travelTime = clock
      var bounces = 0
      while bounces < 3 {
        let land = (vy + sqrt(vy * vy + 2 * g * y)) / g
        if clock <= land {
          y += clock * (vy - 0.5 * g * clock)
          break
        }
        clock -= land
        vy = (g * land - vy) * 0.44
        y = 0
        bounces += 1
      }
      let size = (0.040 + 0.022 * abs(cos(2.9 * k))) * (1 - smooth(cue.hit, 25 + 4 * spread, 36.5))
      let run = 1 - exp(-0.10 * travelTime)
      let p = V(ground.x, ground.y + size + max(0, y), ground.z) - axis * 0.1
        + near * 0.24 + flat * (speed * run * 13)
      let spin = travelTime * (0.5 - 0.10 * Float(bounces)) + k
      let along = normalize(flat * cos(spin) + up * sin(spin) + near * 0.2 * spread)
      paint.shard(p, along, normalize(cross(along, near + up * 0.2)), size, 1.9, .shadow, 1)
      if bounces > 0, bounces < 3, clock < 5 {
        // A short skirt of dust opens under every bounce.
        let u = clock / 5
        let spot = V(p.x, ground.y + 0.03, p.z)
        var previous = spot + axis * (0.05 + 0.17 * u)
        for j in 1...9 {
          let a = Float(j) * 2 * .pi / 9
          let out = axis * cos(a) + near * sin(a)
          let next = spot + out * (0.05 + 0.17 * u)
          let rise = up * (0.07 * sin(.pi * u))
          quad(previous, next, next + rise + out * 0.04, previous + rise + out * 0.04,
            C(0.46, 0.20, 0.55, 0.62 * (1 - u)), C(0.80, 0.50, 0.72, 0))
          previous = next
        }
      }
    }
  }

  private func paintHand(
    _ h: ShadowHand, _ power: Float, _ shoulder: V, _ t: Float, _ cue: RaptorCue,
    _ paint: inout RaptorPaint
  ) {
    typealias Knot = (p: V, r: Float, u: Float)
    let size: Float = 1.24 * (0.55 + 0.45 * power)
    let alpha = min(1, power * 1.8) * 0.97
    let burst = smooth(t, 4, 12)
    let wrist = h.palm - h.reach * (0.17 * size)
    // The sleeve bows away from the body and twists into the shoulder.
    let bend = wrist - h.reach * 0.30 - h.press * 0.10
    let sleeve = (0...9).map { i -> Knot in
      let u = Float(i) / 9
      let v = 1 - u
      let p = shoulder * (v * v) + bend * (2 * u * v) + wrist * (u * u)
      let wave = sin(8 * u - cue.time * 0.16) * 0.022 * sin(.pi * u)
      let r = i == 0 ? 0 : (0.026 + 0.050 * u + 0.018 * sin(.pi * u)) * size * (1 - burst)
      return (p + h.thumb * wave, r, 0.2)
    }
    paint.limb(sleeve, .shadow, alpha * (1 - burst), sides: 7, across: h.thumb)
    paint.limb(
      [(wrist - h.reach * (0.02 * size), 0.03 * size, 0), (wrist + h.reach * (0.03 * size), 0.066 * size, 0),
        (h.palm - h.reach * (0.04 * size), 0.083 * size, 0), (h.palm + h.reach * (0.07 * size), 0.086 * size, 0),
        (h.palm + h.reach * (0.14 * size), 0.063 * size, 0), (h.palm + h.reach * (0.17 * size), 0, 0)],
      .shadow, alpha * (1 - burst), sides: 9, flat: 2.0, across: h.thumb)
    for i in 0..<5 {
      let k = Float(i)
      let isThumb = i == 4
      let appear = smooth(power * 1.5 - 0.11 * k, 0, 1)
      let lane = isThumb ? Float(1.55) : 1.35 - 0.90 * k
      var p = h.palm + h.thumb * (0.112 * lane * size)
        + h.reach * ((isThumb ? -0.03 : 0.13 - 0.018 * abs(k - 1.2)) * size)
      let splay = isThumb ? Float(0.95) : 0.17 * lane
      var dir = normalize(h.reach + h.thumb * splay)
      let length = [0.35, 0.41, 0.39, 0.31, 0.27][i] * size * appear
      let bend = h.curl + 0.05 * sin(cue.time * 0.13 - 0.8 * k) + (t > 0 ? 0.06 * k * (1 - burst) : 0)
      var knots: [Knot] = [(p - dir * (0.05 * size), 0.030 * size, 0)]
      for j in 0..<6 {
        // Swollen knuckles, then a long hooked nail.
        let bulge: Float = [0.040, 0.034, 0.038, 0.031, 0.020, 0][j]
        knots.append((p, bulge * size * appear * (1 - burst), Float(j) / 5))
        dir = normalize(dir + h.press * (bend * 0.52))
        p += dir * (length / 5)
      }
      paint.limb(knots, .shadow, alpha * (1 - burst), sides: 6, across: h.thumb)
    }
  }
}
