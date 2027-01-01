import simd

// Steel Wing builds a pair of armoured wings plate by plate and swings the
// near one overhead like an axe. Air Cutter carves three crescents out of
// the air and lets them go as a volley. Both load on the announcement and
// can hang there, or unwind. Only an HP write releases them.
private struct CometCue {
  typealias V = SIMD3<Float>
  // Lanes run diagonally over the clearing and share one near sideline.
  static let near = V(0.6, 0, 0.8)
  static let cuts: [Float] = [0, 4, 9]  // ticks after the first contact

  let steel, missed, knockout: Bool
  let age, side, arrival, ready: Float
  var hit: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "steel wing": steel = true
    case "air cutter": steel = false
    default: return nil
    }
    age = beat.performanceAge
    side = beat.side
    missed = beat.missed
    hit = missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    // A hurried result borrows a few ticks to finish drawing the weapon.
    ready = smooth(age, 34, steel ? 104 : 112) * (1 - smooth(age, 218, 262))
    // A miss has no contact to meet, so the lunge can take its time.
    arrival = missed && steel ? 13 : 5 + (4 * (1 - ready)).rounded()
  }

  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var time: Float { age + max(0, hit) }
  var strike: Float { hit - arrival }  // zero on contact
  var hold: Float { 1 - smooth(age, 216, 260) }

  func at(_ h: Float) -> CometCue {
    var c = self
    c.hit = max(0, h)
    return c
  }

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
    var p = steel ? hew() : volley()
    p.lift = max(p.lift, toe(p))
    return p
  }

  // Brace under the growing weight, stalk in, then vault into the chop and
  // let the buried wing drag the body to a stop.
  private func hew() -> Pose {
    let bear = smooth(age, 30, 92) * hold
    let stalk = smooth(age, 70, 128) * hold
    let tense = clock.envelope(.announce, 116, 154, 214, 246)
    let sway = sin((time - 40) * 0.074) * bear
    let t = missed ? age - 70 : hit
    let u = min(1, max(0, t / arrival))
    let drive = u * u * (3 - 2 * u)
    // The announcement clock stops on the hit. Let go of whatever it held.
    let wait = 1 - drive
    let bow = clock.envelope(.announce, 3, 22, 28, 46) * wait
    let clank = (arc(age, 58, 66) + arc(age, 84, 93) + 1.3 * arc(age, 104, 114)) * wait
    let bite = smooth(t, arrival - 1, arrival + 1) * (1 - smooth(t, arrival + 5, arrival + 11))
    let u2 = min(1, max(0, (t - arrival - 8) / 15))
    let home = 1 - smooth(u2, 0, 1)
    let hop = 4 * u2 * (1 - u2)
    let land = arc(t, arrival + 22, 36)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (-0.12 * bow + 0.44 * stalk - 0.10 * tense) * wait
    p.position.y += (1.24 * drive + 0.09 * smooth(t, arrival, arrival + 5)) * home
    p.position.x = 0.03 * sway * wait - 0.10 * drive * home
    p.lift = (0.10 * arc(age, 70, 98) + 0.08 * arc(age, 99, 126)) * wait + 0.42 * arc(t, 0, arrival)
    p.lift += 0.26 * hop
    p.yaw = (-0.22 * tense - 0.06 * bear) * wait + 0.40 * bite
    p.tilt = 0.26 * bow - (0.15 * bear + 0.12 * tense) * wait + 0.03 * sway * wait
    p.tilt += 0.05 * clank - 0.20 * arc(t, 0, arrival) + 0.36 * bite - 0.18 * hop + 0.12 * land
    p.action.x = 0.24 * bow + 0.11 * clank + (0.06 * bear + 0.09 * tense) * wait
    p.action.x += 0.24 * bite + 0.19 * land
    p.action.y = 0.55 * bear * wait + 0.95 * drive * home
    p.action.z = (0.05 * sway * wait - 0.12 * bite) * side
    p.flash = 0.13 * clock.envelope(.announce, 100, 108, 110, 134) * (1 - drive)
    return p
  }

  // Three carving strokes, each answered by the opposite shoulder. The
  // release repeats the same rhythm three times faster.
  private func volley() -> Pose {
    let float = smooth(age, 28, 60) * hold
    let hover = sin((time - 114) * 0.11) * smooth(age, 100, 124) * hold
    let tense = clock.envelope(.announce, 122, 156, 214, 244)
    let live: Float = missed ? age - 74 : hit
    let go = smooth(live, 0, 3)
    let bow = clock.envelope(.announce, 3, 20, 26, 40) * (1 - go)
    let one = arc(age, 28, 54) * (1 - go), two = arc(age, 56, 82) * (1 - go)
    let three = arc(age, 84, 114) * (1 - go)
    let t = missed ? live - 5 : strike
    // Throw each stroke four ticks ahead of its contact.
    let a = arc(t, -5, 2), b = arc(t, -1, 6), c = arc(t, 3, 13)
    let home = smooth(t, 12, 26)
    let land = arc(live, 30, 36.5)
    var p = Pose(position: .zero, yaw: 0)
    let wait = (1 - go) * hold
    p.position.y = (-0.11 * bow - 0.16 * float - 0.12 * tense) * (1 - go)
    p.position.y += go * (1 - home) * 0.16 + 0.12 * a + 0.10 * b + 0.22 * c
    p.position.x = (0.06 * two - 0.06 * one) - 0.08 * a + 0.09 * b
    p.lift = 0.24 * one + 0.21 * two + 0.34 * three + (0.13 * float + 0.035 * hover) * (1 - home)
    p.lift += 0.10 * a + 0.10 * b + 0.25 * c
    p.yaw = 0.44 * one - 0.46 * two + 0.20 * three - 0.16 * tense * wait
    p.yaw += 0.50 * a - 0.52 * b + 0.24 * c
    p.tilt = 0.22 * bow - 0.12 * float * (1 - go) - 0.12 * three - 0.10 * tense * wait
    p.tilt += 0.14 * a + 0.14 * b + 0.34 * arc(t, 5, 13) - 0.20 * arc(t, 1, 7) + 0.11 * land
    p.action.x = 0.23 * bow + 0.05 * tense * wait + 0.10 * (a + b) + 0.17 * land
    p.action.y = 0.75 * max(one, max(two, three)) + 0.9 * max(a, max(b, c))
    p.action.z = (0.14 * one - 0.15 * two + 0.17 * a - 0.18 * b + 0.02 * hover * (1 - home)) * side
    return p
  }

  func receiver() -> Pose {
    let t = strike
    let cue = MoveTimeline(age: age, hit: t)
    let brace = clock.envelope(.announce, 62, 116, 214, 255) * (1 - smooth(hit, 0, arrival))
    let home = knockout ? 0 : smooth(hit, arrival + (steel ? 16 : 20), 36)
    let step = 4 * home * (1 - home)
    var p = Pose(position: .zero, yaw: 0)
    if steel {
      // Driven into the ground for three ticks. The rebound throws the body
      // off its feet, turning away from the blade.
      let crush = cue.envelope(.hit, 0, 1.5, 3, 7)
      let u = min(1, max(0, (t - 3) / 11))
      let fly = 4 * u * (1 - u)
      let skid = cue.envelope(.hit, 12, 15, 16, 23)
      p.position.y = (0.74 * u * (2 - u) + 0.05 * crush) * (1 - home)
      p.position.x = -0.10 * fly
      p.lift = 0.46 * fly
      p.tilt = 0.30 * crush - 0.46 * fly + 0.17 * skid
      p.yaw = -0.46 * smooth(t, 3, 13) * (1 - smooth(t, 16, 27))
      p.action.x = 0.44 * crush + 0.22 * skid
      p.action.z = 0.16 * fly * side
      p.flash = 0.58 * cue.envelope(.hit, 0, 1, 2, 9)
    } else {
      // Clipped one way, clipped back, then lifted by the tall blade.
      let one = cue.envelope(.hit, 0, 1.5, 2, 7)
      let two = cue.envelope(.hit, 4, 5.5, 6, 11)
      let u = min(1, max(0, (t - 9) / 11))
      let fly = 4 * u * (1 - u)
      let skid = cue.envelope(.hit, 18, 21, 21, 27)
      let push = 0.09 * smooth(t, 0, 3) + 0.10 * smooth(t, 4, 7) + 0.44 * u * (2 - u)
      p.position.y = push * (1 - home)
      p.position.x = (0.13 * one - 0.15 * two)
      p.lift = 0.05 * one + 0.06 * two + 0.40 * fly
      p.tilt = -0.10 * one - 0.13 * two - 0.42 * fly + 0.15 * skid
      p.yaw = 0.44 * one - 0.50 * two + 0.26 * fly
      p.action.x = 0.12 * one + 0.14 * two + 0.22 * skid
      p.action.z = (-0.15 * one + 0.17 * two) * side
      p.flash = 0.24 * one + 0.28 * two + 0.46 * cue.envelope(.hit, 9, 10, 11, 17)
    }
    p.tilt -= 0.09 * step + 0.05 * brace
    p.lift += 0.13 * step
    p.action.x += 0.08 * brace
    p.lift = max(p.lift, toe(p))
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }

  // Wing attitude in the plane of the lane. Zero reaches down the lane,
  // a quarter turn stands straight up, half a turn trails behind.
  func swing(far: Bool) -> Float {
    let rise = smooth(age, 24, 96) * hold
    let sway = 0.035 * sin((time - (far ? 58 : 40)) * 0.074) * rise
    let tense = clock.envelope(.announce, 116, 154, 214, 246)
    let rest: Float = far ? 3.0 : 3.35
    let show: Float = far ? 1.02 : 1.60
    var a = rest + (show - rest) * rise + sway + (far ? 0.10 : 0.16) * tense
    guard hit >= 0 else { return a }
    let u = min(1, max(0, hit / arrival))
    let t = strike
    if far {
      a += (2.75 - a) * smooth(hit, 0, arrival + 2)
      return a + 0.2 * smooth(t, 10, 24)
    }
    a += 0.62 * arc(u, 0, 0.66)
    a += (0.16 - a) * u * u * u
    let through = 1 - powf(1 - min(1, max(0, t / 4)), 2)
    a -= 0.62 * through
    return a + 2.2 * smooth(t, 7, 18)
  }

  var spread: Float {
    let u = min(1, max(0, hit / arrival))
    return (0.80 + 0.20 * smooth(age, 92, 128)) * (1 - 0.46 * u * u) + 0.12 * smooth(strike, 8, 20)
      * (hit > 0 ? 1 : 0)
  }
}

extension BattleBeat {
  func poseComet(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = CometCue(self) else { return false }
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

// Ink tests scene depth but does not write it, so facets are collected and
// painted far to near.
private struct CometPaint {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  private struct Face {
    let a, b, c: V
    let x, y, z: C
    let depth: Float
  }
  let view: V
  let sun = normalize(V(0.39, 0.86, 0.33))
  // Overlapping plates are stacked by hand. Sorting their triangles one by
  // one would let neighbours cut into each other.
  var stack: Float?
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    faces.reserveCapacity(5200)
  }

  mutating func finish(_ ink: inout BattleInk) {
    let order = faces.indices.sorted {
      faces[$0].depth == faces[$1].depth ? $0 < $1 : faces[$0].depth < faces[$1].depth
    }
    ink.vertices.reserveCapacity(ink.vertices.count + faces.count * 3)
    for i in order {
      let f = faces[i]
      ink.vertices.append(.init(position: f.a, color: f.x))
      ink.vertices.append(.init(position: f.b, color: f.y))
      ink.vertices.append(.init(position: f.c, color: f.z))
    }
  }

  mutating func tri(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    guard max(x.w, max(y.w, z.w)) > 0.004 else { return }
    faces.append(Face(a: a, b: b, c: c, x: x, y: y, z: z, depth: stack ?? dot(view, a + b + c)))
  }

  mutating func tile(_ a: V, _ b: V, _ c: V, _ d: V, _ x: C, _ y: C, _ z: C, _ w: C) {
    tri(a, b, c, x, y, z)
    tri(a, c, d, x, z, w)
  }

  // The clearing seen in polished metal: blue overhead, a white-hot line at
  // the horizon and the dark hedge and lawn underneath it.
  func chrome(_ normal: V, _ dark: Float) -> V {
    let n = dot(normal, view) < 0 ? -normal : normal
    let r = n * (2 * dot(n, view)) - view
    var c: V
    if r.y > 0 {
      let haze = V(1, 0.97, 0.87), sky = V(0.10, 0.25, 0.56)
      c = haze + (sky - haze) * smooth(r.y, 0.02, 0.46)
    } else {
      let hedge = V(0.018, 0.030, 0.052), lawn = V(0.085, 0.135, 0.185)
      c = hedge + (lawn - hedge) * smooth(-r.y, 0.10, 0.85)
    }
    c *= 0.80 + 0.35 * max(0, dot(n, sun))
    let gloss = powf(max(0, dot(r, sun)), 34)
    let fresnel = powf(1 - abs(dot(n, view)), 4)
    c = c * dark + V(0.10, 0.13, 0.18) * (1 - dark)
    return simd_min(c + V(1, 0.94, 0.76) * gloss + V(0.42, 0.50, 0.60) * fresnel, V(repeating: 1.1))
  }

  struct Finish {
    var dark: Float = 1  // 1 mirror, lower is gunmetal
    var heat: Float = 0  // fresh from the clank
    var alpha: Float = 1
    var tang: Float = 0.42  // how far the root narrows
    var gleam: Float = -9  // position of a travelling highlight, root to tip
  }

  // One feather, forged as a blade. A raised ridge runs a third of the way
  // in from the spine. The belly has a ground bevel and a chisel point.
  mutating func blade(
    _ root: V, _ along: V, _ fore: V, _ top: V, _ length: Float, _ width: Float, _ f: Finish
  ) {
    guard length > 0.02, width > 0.002, f.alpha > 0.004 else { return }
    let steps = 9
    let facing: Float = dot(top, view) < 0 ? -1 : 1
    var last = [V](), tones = [C]()
    for i in 0...steps {
      let u = Float(i) / Float(steps)
      let neck = f.tang + (1 - f.tang) * smooth(u, 0, 0.22)
      // The spine sweeps down to the point, the belly is cut off square.
      let chisel = max(0, (u - 0.62) / 0.38)
      let spine = 0.34 * neck * (1 - 0.86 * powf(u, 5))
      let belly = 0.66 * neck * (1 - 1.07 * powf(chisel, 1.35))
      let p = root + along * (length * u) - top * (0.10 * length * u * u)
        - fore * (0.07 * length * u * u)
      let thick = 0.12 * width * neck * (1 - 0.8 * u * u) * facing
      let honed = belly - 0.15 * (1 - chisel)
      let ring = [
        p + fore * (width * spine),
        p + fore * (width * 0.10 * (1 - u)) + top * thick,
        p - fore * (width * honed) + top * (thick * 0.55),
        p - fore * (width * belly),
      ]
      // Bow the normals along the feather so reflections slide over it.
      let bend = along * ((u - 0.52) * 1.05)
      let up = top * facing
      let band = exp(-powf((u - f.gleam) / 0.12, 2))
      func paint(_ n: V, _ lift: Float) -> C {
        var c = chrome(normalize(n + bend), f.dark)
        c += (V(1, 0.99, 0.93) - c) * min(1, max(-0.2, lift) + 0.85 * band)
        let glow = f.heat * (1 - 0.45 * u)
        c = c * (1 - 0.85 * glow) + V(1.1, 0.27, 0.012) * glow
        return C(c, f.alpha)
      }
      // Three ground faces with hard edges: spine, flat and honed bevel.
      let row = [
        paint(up + fore * 0.70, 0.16), paint(up + fore * 0.46, 0.04),
        paint(up - fore * 0.10, 0.02), paint(up - fore * 0.42, -0.10),
        paint(up - fore * 0.80, 0.46), paint(up - fore * 0.95, 0.78),
      ]
      if i > 0 {
        for j in 0..<3 {
          let k = 2 * j
          tile(last[j], last[j + 1], ring[j + 1], ring[j], tones[k], tones[k + 1], row[k + 1], row[k])
        }
      }
      last = ring
      tones = row
    }
  }

  // The armoured leading edge, a tapered six-sided rail.
  mutating func rail(_ knots: [(p: V, r: Float)], _ top: V, _ f: Finish) {
    var last = [V](), tones = [C]()
    for i in knots.indices {
      let k = knots[i]
      let z = normalize(knots[min(i + 1, knots.count - 1)].p - knots[max(0, i - 1)].p)
      let x = normalize(top - z * dot(top, z))
      let y = cross(z, x)
      var ring = [V](), row = [C]()
      for j in 0...6 {
        let a = Float(j) * .pi / 3
        let n = x * cos(a) + y * sin(a)
        ring.append(k.p + n * k.r)
        var c = chrome(n, f.dark)
        c = c * (1 - 0.85 * f.heat) + V(1.1, 0.27, 0.012) * f.heat
        row.append(C(c, f.alpha))
      }
      if i > 0 {
        for j in 0..<6 where dot(ring[j] + ring[j + 1] - k.p * 2, view) > -0.3 * k.r {
          tile(last[j], last[j + 1], ring[j + 1], ring[j], tones[j], tones[j + 1], row[j + 1], row[j])
        }
      }
      last = ring
      tones = row
    }
  }

  // A crescent of squeezed air. The bright lip is the outside curve; the
  // hollow back is darker and thins out to nothing at the horns.
  mutating func crescent(
    _ center: V, _ ahead: V, _ across: V, _ radius: Float, from: Float, to: Float,
    depth: Float, alpha: Float, glint: Float, bladeReach: Float? = nil
  ) {
    guard to - from > 0.03, alpha > 0.004 else { return }
    let normal = cross(ahead, across)
    let facing: Float = dot(normal, view) < 0 ? -1 : 1
    let steps = max(6, Int((to - from) * 11))
    let rim = 1 - smooth(abs(dot(normal, view)), 0.1, 0.8)
    var last = [V](), tones = [C]()
    for i in 0...steps {
      let u = Float(i) / Float(steps)
      let a = from + (to - from) * u
      let ray = ahead * cos(a) + across * sin(a)
      let swell = powf(max(0, 4 * u * (1 - u)), 1.15)
      let w = depth * swell
      let edge = center + ray * radius - ahead * (0.30 * radius)
      let ring = [
        edge, edge - ray * (0.17 * w) + normal * (0.05 * w * facing),
        edge - ray * (0.52 * w) + normal * (0.13 * w * facing), edge - ray * w,
      ]
      let lit = max(0, dot(normalize(normal * facing + ray * 0.6), sun))
      // Each shard tapers locally, but the glint crosses the original blade only once.
      let along = bladeReach.map { (a + $0) / (2 * $0) } ?? u
      let spark = exp(-powf((along - glint) / 0.09, 2))
      let deep = V(0.004, 0.10, 0.16), aqua = V(0.05, 0.50, 0.62), ice = V(0.86, 1, 0.98)
      let body = deep + (aqua - deep) * (0.25 + 0.75 * lit) + V(0.14, 0.28, 0.28) * rim
      let row = [
        C(ice, alpha), C(ice * 0.93 + V(repeating: 0.12 * spark), alpha * 0.96),
        C(body + (ice - body) * (0.75 * spark), alpha * 0.74),
        C(aqua * 0.8 + (ice - aqua * 0.8) * (0.35 + 0.6 * spark), alpha * 0.30),
      ]
      if i > 0 {
        for j in 0..<3 {
          tile(last[j], last[j + 1], ring[j + 1], ring[j], tones[j], tones[j + 1], row[j + 1], row[j])
        }
      }
      last = ring
      tones = row
    }
  }

  // Cut stalks, chips and clods: a folded sliver that turns through light.
  mutating func sliver(_ p: V, _ long: V, _ wide: V, _ dark: V, _ lit: V, _ alpha: Float) {
    let crease = cross(long, wide)
    let l = length(crease)
    guard l > 1e-9 else { return }
    let n = crease / l
    let ridge = p + n * (0.5 * length(wide))
    for s: Float in [-1, 1] {
      var m = normalize(n + wide / max(1e-6, length(wide)) * s)
      if dot(m, view) < 0 { m = -m }
      let c = C(dark + (lit - dark) * (0.18 + 0.82 * max(0, dot(m, sun))), alpha)
      tri(p - long, p + wide * s, p + long, c, c, c)
      tri(p - long, ridge, p + long, c, c, c)
      tri(p + wide * s, ridge, p + long, c, c, c)
    }
  }
}

extension BattleInk {
  mutating func drawComet(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = CometCue(beat) else { return false }
    guard !cue.missed, cue.hit < 37 else { return true }
    let up = V(0, 1, 0)
    let near = CometCue.near
    // Both supplied sockets move. Recover the mark and the struck chest so
    // light, turf and debris stay where the blow happened.
    let c = cue.caster()
    let base = root - axis * c.position.y - near * c.position.x - up * c.lift
    let r = cue.receiver()
    let heading = (cue.side > 0 ? Float(-0.927) : 2.215) + cue.side * r.yaw
    let neck = up * cos(r.tilt) + V(sin(heading), 0, cos(heading)) * sin(r.tilt)
    let foot = target - neck * (0.52 * r.scale) - up * r.lift
      - axis * r.position.y - near * r.position.x
    let ground = V(foot.x, base.y, foot.z)
    let mark = ground - axis * (cue.side > 0 ? 0.42 : 0.32) + up * 0.54
    var paint = CometPaint(view)
    if cue.steel {
      steelWing(cue, base, ground, mark, axis, &paint)
    } else {
      airCutter(cue, base, ground, mark, axis, &paint)
    }
    return true
  }

  // MARK: Steel Wing

  private struct Plate {
    let seat: V2  // out along the arm, forward of it
    let angle, length, width, layer: Float
    let order: Float  // 0 seats first, 1 last
    let covert: Bool
  }

  // Ten flight feathers under eight coverts. They seat from the shoulder
  // out, ending with the long primaries.
  private static let plates: [Plate] = {
    var out = [Plate]()
    let reach: [Float] = [1.00, 1.07, 1.02, 0.93, 0.82, 0.72]
    for i in 0..<5 {
      let k = Float(i)
      out.append(Plate(
        seat: V2(0.09 + 0.085 * k, 0), angle: 1.76 - 0.07 * k, length: 0.44 + 0.045 * k,
        width: 0.175, layer: -0.030 + 0.006 * k, order: 0.10 + 0.075 * k, covert: false))
    }
    for i in (0..<6).reversed() {
      let k = Float(i)
      out.append(Plate(
        seat: V2(0.66 - 0.035 * k, 0.05 - 0.012 * k), angle: 0.09 + 0.228 * k, length: reach[i],
        width: 0.185, layer: -0.004 * k, order: 0.95 - 0.085 * k, covert: false))
    }
    for i in 0..<8 {
      let k = Float(i) / 7
      out.append(Plate(
        seat: V2(0.10 + 0.55 * k, 0.03 + 0.02 * k), angle: 1.62 - 1.36 * k,
        length: 0.25 + 0.12 * k, width: 0.135, layer: 0.022, order: 0.16 + 0.74 * k, covert: true))
    }
    return out
  }()

  private struct WingFrame {
    let seat, out, nose, crown: V
    let size: Float

    init(_ cue: CometCue, _ base: V, _ axis: V, far: Bool) {
      let up = V(0, 1, 0), near = CometCue.near
      let p = cue.caster()
      let sign: Float = far ? -1 : 1
      let a = cue.swing(far: far)
      let shoulder = base + axis * (p.position.y - 0.04) + near * (p.position.x + 0.17 * sign)
      seat = shoulder + up * (p.lift + 0.70 * (1 - 0.6 * p.action.x))
      // Lean out of the lane at rest and flatten into it for the blow.
      let lean = sign * (far ? 0.42 : 0.30) * (cue.hit < 0 ? 1 : 1 - 0.7 * smooth(cue.hit, 0, 4))
      let o = normalize(axis * cos(a) + up * sin(a) + near * lean)
      var n = axis * sin(a) - up * cos(a)
      n = normalize(n - o * dot(n, o))
      out = o
      nose = n
      let c = cross(o, n)
      crown = dot(c, near) < 0 ? -c : c
      size = far ? 0.86 : 0.98
    }

    func place(_ s: V2, _ layer: Float) -> V {
      let bow = 0.12 * sin(.pi * min(1, s.x / 0.8))
      return seat + (out * s.x + nose * (s.y + bow) + crown * layer) * size
    }

    func ray(_ a: Float) -> (along: V, fore: V) {
      (out * cos(a) - nose * sin(a), nose * cos(a) + out * sin(a))
    }

    var tip: V { place(V2(0.62, 0.05), 0) + (out - nose * 0.09) * (1.07 * size) }
  }

  private mutating func steelWing(
    _ cue: CometCue, _ base: V, _ ground: V, _ mark: V, _ axis: V, _ paint: inout CometPaint
  ) {
    let up = V(0, 1, 0), near = CometCue.near
    let t = cue.strike, h = cue.hit, view = paint.view
    let tint = t < 0 ? C(0.62, 0.78, 1, 1) : C(1, 0.66, 0.27, 1)
    if t >= 0 {
      let blow = normalize(axis * 0.62 - up * 0.78)
      illuminate(Impact(source: C(mark, t + 1), impulse: C(blow, 1.34), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let p = cue.caster()
    let stand = base + axis * p.position.y + near * p.position.x
    let whip = cue.arc(h, 0, cue.arrival + 3)
    let run = smooth(t, 0, 14)
    let jolt = cue.arc(cue.age, 56, 68) + cue.arc(cue.age, 102, 118)
    bend(
      axis, C(stand, h < 0 ? 0.42 * jolt : 0.6 * whip),
      C(mark + axis * (1.5 * run), t < 0 ? 0 : 0.95 * (1 - smooth(t, 7, 18))),
      C(ground + axis * 0.7, 0.55 * cue.arc(t, 12, 22)))

    // Loose plates chase the wing in, spin flat and seat with a clank.
    var lit = [(p: V, age: Float, dir: V)]()
    for far in [true, false] {
      let w = WingFrame(cue, base, axis, far: far)
      let start: Float = far ? 34 : 28
      let quick = h < 0 ? 0 : smooth(h, 0, cue.arrival - 1)
      let hurry = 1 - smooth(cue.age, 70, 112)
      var frameSeat: Float = 0
      for (i, plate) in BattleInk.plates.enumerated() {
        let lock = start + 14 + 66 * plate.order
        let u = max(smooth(cue.age, lock - 24, lock), hurry > 0 ? quick : 0)
        // On the way out the long primaries let go first.
        let drop = h < 0
          ? smooth(cue.age, 214 + 26 * (1 - plate.order), 234 + 26 * (1 - plate.order)) * (1 - quick)
          : smooth(t, 8 + 5 * (1 - plate.order), 14 + 5 * (1 - plate.order))
        let gone = !far && t >= 1 && !plate.covert && plate.order > 0.55 && i % 2 == 0
        guard u > 0.01, drop < 0.99, !gone else { continue }
        frameSeat = max(frameSeat, u * (1 - drop))
        let loose = 1 - u
        let shiver = t >= 0 && !far ? 0.05 * sin(t * 2.6 + Float(i)) * exp(-t * 0.24) : 0
        let a = plate.angle * cue.spread + shiver + 0.5 * loose
        let (along, fore) = w.ray(a)
        let roll = 5.6 * loose + 2.4 * drop
        let across = fore * cos(roll) + w.crown * sin(roll)
        let top = w.crown * cos(roll) - fore * sin(roll)
        var at = w.place(plate.seat, plate.layer)
        at += along * (0.75 * loose * loose) + w.crown * (0.34 * sin(.pi * loose))
          + up * (0.25 * loose) - up * (0.35 * drop * drop) + along * (0.22 * drop)
        let since = cue.age - lock
        let rank = Float(i) + (plate.covert ? 20 : 0)
        paint.stack = 3 * dot(view, w.seat + w.out * (0.6 * w.size))
          + 0.0004 * rank * (dot(w.crown, view) < 0 ? -1 : 1)
        let heat = since > 0 && h < 0 ? exp(-since / 6) : 0
        // A highlight runs from the shoulder out every second or so.
        let cycle = (cue.age - 118 - (far ? 16 : 0)) / 62
        let sweep = cycle > 0 && h < 0 ? (cycle - floorf(cycle)) * 3.4 - 0.5 : -9
        let gleam = sweep - plate.seat.x * 0.9 - (plate.covert ? 0 : 0.12)
        let size = w.size * smooth(u, 0, 0.35) * (1 - 0.7 * drop)
        paint.blade(
          at, along, across, top, plate.length * size, plate.width * size,
          .init(dark: plate.covert ? 0.62 : 1, heat: heat, alpha: smooth(u, 0, 0.3) * (1 - drop),
            gleam: gleam))
        if since > 0, since < 9, h < 0, i % 2 == 0 {
          lit.append((at + along * (0.12 * plate.length), since, along))
        }
      }
      if frameSeat > 0.02 {
        let knots = (0...6).map { i -> (p: V, r: Float) in
          let u = Float(i) / 6
          return (w.place(V2(0.86 * u, 0.045), 0.02), (0.058 - 0.045 * u * u) * frameSeat)
        }
        paint.stack = 3 * dot(view, w.seat + w.out * (0.6 * w.size)) + 0.02
        paint.rail(knots, w.crown, .init(dark: 0.9, alpha: frameSeat))
      }
    }
    paint.stack = nil

    if t > -1 { furrow(cue, mark, base.y, axis, &paint) }
    if t >= 1 { shed(cue, ground, mark, base.y, axis, &paint) }
    paint.finish(&self)

    // Seating sparks, short and hot, thrown off along the plate.
    for (k, s) in lit.enumerated() {
      for j in 0..<4 {
        let f = Float(j) + 3 * Float(k)
        let ray = normalize(s.dir * 0.4 + up * (0.5 + 0.5 * sin(4.1 * f)) + near * cos(2.7 * f))
        let speed = 0.045 + 0.02 * sin(f)
        let at = s.p + ray * (speed * s.age) - up * (0.0035 * s.age * s.age)
        let n = cross(ray, view)
        let wide = normalize(n) * 0.014
        strip([at - ray * 0.11, at], [wide, wide], C(1, 0.58, 0.18, 1 - s.age / 9), 2)
      }
    }

    // The path of the edge through the last ticks: a polished smear that
    // narrows toward the shoulder, with one hard line at the point.
    let sweep = smooth(h, 0.5 * cue.arrival, cue.arrival) * (1 - smooth(t, 2, 8))
    if h > 0, sweep > 0.01 {
      var points = [V](), widths = [V]()
      var lastTip = V.zero, lastMid = V.zero
      let n = 20
      let span = min(h, 4.6)
      for i in 0...n {
        let u = Float(i) / Float(n)
        let w = WingFrame(cue.at(min(h, cue.arrival + 4) - span * (1 - u)), base, axis, far: false)
        let tip = w.tip
        let mid = w.seat + (tip - w.seat) * (0.80 - 0.34 * u)
        if i > 0 {
          let a = sweep * u * u
          quad(lastMid, mid, tip, lastTip, C(0.10, 0.17, 0.27, 0.10 * a), C(0.83, 0.93, 1, 0.62 * a))
        }
        lastTip = tip
        lastMid = mid
        points.append(tip)
        widths.append((tip - w.seat) * (0.045 * u))
      }
      strip(points, widths, C(0.62, 0.84, 1, sweep), 1)
    }
    if t >= 0 { clang(cue, mark, base.y, axis, view) }
  }

  // Grinding sparks skip off the turf. Three cracked bows ring outward in
  // the plane square to the blow, one after the other like a struck bell.
  private mutating func clang(_ cue: CometCue, _ mark: V, _ floor: Float, _ axis: V, _ view: V) {
    let up = V(0, 1, 0), near = CometCue.near
    let t = cue.strike
    for i in 0..<3 {
      let u = (t - 2.2 * Float(i)) / 11
      guard u >= 0, u < 1 else { continue }
      let radius = 0.22 + (0.95 + 0.16 * Float(i)) * u * (2 - u)
      let fade = (1 - u) * (1 - u) * (1 - 0.22 * Float(i))
      let tilt = normalize(axis * 0.80 - up * 0.60)
      let rise = normalize(cross(tilt, near))
      for j in 0..<4 {
        var points = [V](), widths = [V]()
        for k in 0...14 {
          let f = Float(k) / 14
          let a = (Float(j) + 0.80 * f) * .pi / 2 + 0.5 * Float(i) + 0.2 * u
          let ray = near * cos(a) + rise * sin(a)
          let ripple = 0.022 * sin(a * 9 + t) * (1 - u)
          points.append(mark + ray * (radius + ripple) + tilt * (0.26 * u))
          widths.append((ray + tilt * 0.4) * (0.062 * (1 - 0.6 * u) * sin(.pi * f)))
        }
        strip(points, widths, C(i == 0 ? V(1, 0.79, 0.46) : V(0.55, 0.78, 1), 1.2 * fade), 1)
      }
    }
    for i in 0..<64 {
      let f = Float(i)
      func dice(_ k: Float) -> Float {
        let x = sin((f + 1) * k) * 437.5
        return x - floorf(x)
      }
      let life = 9 + 14 * dice(5.31)
      let s = t - 3.2 * dice(2.17)
      guard s > 0, s < life else { continue }
      let a = f * 2.39996
      let speed = 0.06 + 0.17 * dice(7.77)
      let v = (axis * (0.50 + 0.75 * cos(a)) + near * (1.05 * sin(a))) * speed
        + up * (0.015 + 0.145 * dice(3.19))
      let g: Float = 0.0105
      func path(_ q: Float) -> V {
        let q = max(0, q)
        // Drag, then one low skip off the ground.
        let run = 9 * (1 - exp(-q / 9))
        var y = mark.y - floor + v.y * q - 0.5 * g * q * q
        if y < 0 {
          let fall = (v.y + sqrt(v.y * v.y + 2 * g * (mark.y - floor))) / g
          let after = q - fall
          y = max(0, 0.055 * after - 0.5 * g * after * after)
        }
        return V(mark.x + v.x * run, floor + 0.015 + y, mark.z + v.z * run)
      }
      let head = path(s), tail = path(s - 1.7)
      let n = cross(head - tail, view)
      guard length_squared(n) > 1e-9 else { continue }
      let u = s / life
      let w = normalize(n) * ((0.010 + 0.007 * abs(cos(f))) * (1 - 0.6 * u))
      let hue = V(1, 0.80 - 0.42 * u, 0.42 - 0.36 * u)
      strip([tail, head + (head - tail) * 0.12], [w, w], C(hue, 1.15 * (1 - smooth(u, 0.45, 1))), 2)
    }
  }

  // The wing tip ploughs on through the lawn. Two lips of sod roll away
  // from the cut, grass side down, and settle again.
  private mutating func furrow(
    _ cue: CometCue, _ mark: V, _ floor: Float, _ axis: V, _ paint: inout CometPaint
  ) {
    let t = cue.strike
    guard t > 0, cue.hit < 36 else { return }
    let up = V(0, 1, 0), near = CometCue.near
    let run = 1 - powf(1 - min(1, t / 6), 2)
    let settle = 1 - smooth(cue.hit, 25, 36)
    let start = V(mark.x, floor, mark.z) - axis * 0.16 + near * 0.13
    let long: Float = 1.28 * run
    let soil = V(0.085, 0.040, 0.016), clay = V(0.185, 0.090, 0.036)
    let sod = V(0.060, 0.135, 0.018), sun = V(0.36, 0.50, 0.07)
    for s: Float in [-1, 1] {
      let rows = 13, cols = 6
      var last = [V](), tones = [C]()
      for i in 0...rows {
        let u = Float(i) / Float(rows)
        let swell = sqrt(max(0, sin(.pi * min(1, 0.04 + 0.95 * u))))
        let lump = 1 + 0.24 * sin(17 * u + 2 * s) + 0.13 * sin(41 * u)
        let open = swell * lump * smooth(run - u * 0.6, 0, 0.4) * settle
        let r = 0.105 * open
        let at = start + axis * (long * u) + near * (s * (0.035 + 0.05 * open) + 0.03 * sin(9 * u))
        var ring = [V](), row = [C]()
        for j in 0...cols {
          let v = Float(j) / Float(cols)
          let a = v * 4.1 * open.squareRoot()
          let x = r * (1.25 - cos(a)) , y = r * 1.5 * sin(a * 0.62) + 0.012 * open
          let frayed = j == cols ? 0.022 * sin(63 * u + s) * open : 0
          ring.append(at + near * (s * (x + frayed)) + up * (y + frayed))
          let grain = 0.5 + 0.5 * sin(37 * u + 9 * v)
          let turn = smooth(v, 0.42, 0.74)
          let earth = soil + (clay - soil) * (0.25 + 0.75 * v) * (0.7 + 0.3 * grain)
          let blade = sod + (sun - sod) * (0.3 + 0.5 * grain)
          row.append(C(earth + (blade - earth) * turn, smooth(open, 0.02, 0.20)))
        }
        if i > 0 {
          for j in 0..<cols {
            paint.tile(
              last[j], last[j + 1], ring[j + 1], ring[j], tones[j], tones[j + 1], row[j + 1], row[j])
          }
        }
        last = ring
        tones = row
      }
    }
    for i in 0..<26 {
      let f = Float(i)
      let s = t - 0.35 - 4.4 * abs(sin(3.7 * f))
      guard s > 0 else { continue }
      let vy = 0.105 + 0.085 * abs(sin(f * 2.1))
      let y = vy * s - 0.0062 * s * s
      guard y > 0 else { continue }
      let from = start + axis * (1.1 * abs(sin(3.7 * f)))
      let drift = axis * (0.022 + 0.030 * cos(f)) + near * (0.052 * sin(f * 5.1))
      let p = from + drift * s + up * (y + 0.02)
      let a = 0.37 * s + f
      let size = 0.024 + 0.030 * abs(cos(f * 1.7))
      let long = (axis * cos(a) + up * sin(a)) * (size * (i % 3 == 0 ? 1 : 1.9))
      let wide = normalize(cross(long, near + axis * 0.3)) * (size * (i % 3 == 0 ? 0.8 : 0.34))
      if i % 3 == 0 { paint.sliver(p, long, wide, soil, clay * 1.2, 1) }
      else { paint.sliver(p, long, wide, V(0.05, 0.16, 0.012), V(0.52, 0.74, 0.09), 1) }
    }
  }

  // Primaries snap off in the blow, tumble over the defender and drive
  // point-first into the lawn. They hum there, then shiver into light.
  private mutating func shed(
    _ cue: CometCue, _ ground: V, _ mark: V, _ floor: Float, _ axis: V, _ paint: inout CometPaint
  ) {
    let up = V(0, 1, 0), near = CometCue.near
    let t = cue.strike
    let spots: [V2] = [
      V2(0.66, 0.62), V2(-0.52, 0.86), V2(0.92, -0.10), V2(-0.80, 0.18), V2(0.26, 1.18),
    ]
    for (i, s) in spots.enumerated() {
      let k = Float(i)
      let flight = 9 + 1.7 * k
      let u = (t - 1) / flight
      guard u > 0 else { continue }
      let fade = smooth(cue.hit, 27.5 + k * 0.8, 34 + k * 0.5)
      guard fade < 1 else { continue }
      let end = V(ground.x, floor, ground.z) + near * s.x + axis * s.y
      let lean = normalize(-up + axis * (0.22 * sin(2 * k + 1)) + near * (0.30 * cos(3 * k)))
      let size: Float = 0.92 - 0.05 * k
      var along = lean, at = end
      if u < 1 {
        let from = mark + up * 0.12 + near * (0.05 * k - 0.1)
        at = from + (end - from) * u + up * ((0.95 + 0.17 * k) * 4 * u * (1 - u))
        // Whole turns, so the last one always ends on the point.
        let a = (1 - u) * 2 * .pi * (i % 2 == 0 ? 2 : -2)
        let side = normalize(cross(lean, near + axis * 0.2))
        along = lean * cos(a) + side * sin(a)
      } else {
        let hum = (t - 1 - flight)
        along = normalize(lean + near * (0.20 * sin(hum * 1.9) * exp(-hum * 0.21)))
      }
      let fore = normalize(cross(along, view3(paint.view, along)))
      let top = cross(fore, along)
      // Buried to a third of its length once it lands.
      let root = at - along * (size * (u < 1 ? 0.5 + 0.18 * smooth(u, 0.8, 1) : 0.68))
      paint.blade(
        root + up * (0.16 * fade), along, fore, top, size * (1 - 0.25 * fade), 0.145 * (1 - fade),
        .init(alpha: 1 - smooth(fade, 0.6, 1), tang: 0.10,
          gleam: 1.2 - 1.6 * smooth(t, 1 + flight, 6 + flight)))
      let puff = t - 1 - flight
      if puff > 0, puff < 9 {
        for j in 0..<5 {
          let a = Float(j) * 1.2566 + k
          let ray = axis * cos(a) + near * sin(a)
          let y = 0.075 * puff - 0.0085 * puff * puff
          guard y > 0 else { continue }
          let p = end + ray * (0.05 + 0.022 * puff) + up * y
          paint.sliver(
            p, (ray * cos(puff * 0.5) + up * sin(puff * 0.5)) * 0.045, cross(ray, up) * 0.016,
            V(0.05, 0.16, 0.012), V(0.52, 0.74, 0.09), 1)
        }
      }
      if fade > 0 {
        let w = near * (0.05 * sin(.pi * fade))
        strip([at, at + up * 0.35, at + up * (0.55 + 0.5 * fade)], [.zero, w, .zero],
          C(0.66, 0.86, 1, 0.9 * sin(.pi * fade)), 1)
      }
    }
  }

  private func view3(_ view: V, _ along: V) -> V {
    let v = view - along * dot(view, along)
    return length_squared(v) > 1e-5 ? normalize(v) : V(0.31, 0.2, 0.93)
  }

  // MARK: Air Cutter

  private struct Crescent {
    var center, ahead, across: V
    var radius: Float
    var open: Float  // carved so far, or 1
    var split: Float  // coming apart
    var alpha: Float
  }

  // Low and flat, crossed over it, then a tall one that shaves the turf.
  private static let bank: [Float] = [0.40, -0.80, 1.52]

  private func edge(
    _ cue: CometCue, _ i: Int, _ h: Float, _ base: V, _ mark: V, _ axis: V
  ) -> Crescent {
    let up = V(0, 1, 0), near = CometCue.near
    let k = Float(i)
    let begin = 32 + 28 * k
    let quick = h < 0 ? 0 : smooth(h, 0, cue.arrival - 1)
    let open = max(smooth(cue.age, begin, begin + 22), quick)
    let grown = max(smooth(cue.age, begin + 6, begin + 40), quick)
    let time = cue.age + max(0, h)
    let tense = smooth(cue.age, 120, 156)
    let bob = 0.022 * sin(time * 0.13 + 2.1 * k)
    // Nocked in a rising stack ahead of the chest, all aimed one way.
    let seat: [V] = [V(0.18, 0.36, 1.06), V(0.12, 0.90, 0.74), V(-0.12, 1.10, 0.22)]
    let s = seat[i]
    let station = base + near * s.x + up * (s.y + bob) + axis * (s.z - 0.14 * tense * grown)
    let sizes: [Float] = [0.58, 0.62, 0.74]
    let t = h - cue.arrival - CometCue.cuts[i]
    let aim = mark + up * ([-0.10, 0.06, 0.10] as [Float])[i]
    var center = station
    var roll = BattleInk.bank[i] + 0.05 * sin(time * 0.17 + k)
    var radius = sizes[i] * (0.62 + 0.38 * grown)
    var split: Float = 0
    var alpha = smooth(open, 0, 0.12)
    if h >= 0, t > -5 {
      let u = min(1, (t + 5) / 5)
      let fly = u * u * (1.7 - 0.7 * u)
      center = station + (aim - station) * fly
      radius *= 1 + 0.20 * fly
      if t > 0 {
        let past = 1.75 * (1 - exp(-t / 6))
        center = aim + axis * past + up * (0.05 * past * past)
        radius *= 1 + 0.20 * smooth(t, 0, 10)
        roll += 0.35 * smooth(t, 0, 12) * (i == 1 ? -1 : 1)
        split = smooth(t, 2, 13)
        alpha *= 1 - smooth(t, 6, 15)
      }
    } else if h < 0 {
      let lapse = smooth(cue.age, 214 + 8 * k, 242 + 8 * k)
      split = lapse
      alpha *= 1 - lapse
      center += axis * (0.3 * lapse) + up * (0.25 * lapse)
    }
    // Shave the lawn, do not sink into it.
    let across = near * cos(roll) + up * sin(roll)
    center.y = max(center.y, base.y + 1.0 * radius * abs(sin(roll)) - 0.03)
    let pitch = 0.10 * sin(time * 0.09 + k)
    let ahead = normalize(axis + cross(across, axis) * pitch)
    return Crescent(
      center: center, ahead: ahead, across: normalize(across - ahead * dot(across, ahead)),
      radius: radius, open: open, split: split, alpha: alpha)
  }

  private mutating func airCutter(
    _ cue: CometCue, _ base: V, _ ground: V, _ mark: V, _ axis: V, _ paint: inout CometPaint
  ) {
    let up = V(0, 1, 0)
    let h = cue.hit, t = cue.strike, view = paint.view
    let tint = C(0.44, 0.94, 1, 1)
    // Relight the body on each of the three cuts.
    let beat = CometCue.cuts.last { t >= $0 }
    let blades = (0..<3).map { edge(cue, $0, h, base, mark, axis) }
    if let cut = beat {
      let i = CometCue.cuts.firstIndex(of: cut)!
      let b = blades[i].across
      let blow = normalize(axis + b * (i == 1 ? 0.5 : -0.5) + up * (i == 2 ? 0.5 : 0))
      illuminate(Impact(
        source: C(mark, t - cut + 1), impulse: C(blow, ([0.62, 0.70, 1.12] as [Float])[i]), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    func gust(_ i: Int) -> C {
      let b = blades[i]
      let k = Float(i)
      let carve = cue.arc(cue.age, 30 + 28 * k, 60 + 28 * k) * (h < 0 ? 0.55 : 0)
      let s = t - CometCue.cuts[i]
      let pass = h < 0 ? 0 : smooth(s, -5, -1) * (1 - smooth(s, 5, 14))
      return C(b.center, max(carve, (i == 2 ? 1.0 : 0.66) * pass))
    }
    bend(axis, gust(0), gust(1), gust(2))

    for (i, b) in blades.enumerated() where b.alpha > 0.004 && b.open > 0.01 {
      let k = Float(i)
      let reach: Float = 1.52
      let depth = b.radius * 0.44
      let run = (cue.time * 0.021 + 0.37 * k)
      let glint = (run - floorf(run)) * 1.8 - 0.4
      if b.split < 0.02 {
        // Carved from one horn to the other by the stroke of the wing.
        let from = i == 1 ? reach - 2 * reach * b.open : -reach
        let to = i == 1 ? reach : -reach + 2 * reach * b.open
        paint.crescent(
          b.center, b.ahead, b.across, b.radius, from: from, to: to,
          depth: depth * smooth(b.open, 0, 0.6), alpha: b.alpha, glint: glint)
      } else {
        // The lip parts at uneven nicks and each piece peels off alone.
        let nick: [Float] = [-1.52, -0.66, 0.07, 0.91, 1.52]
        for j in 0..<4 {
          let m = Float(j) - 1.5
          let gap = 0.15 * b.split
          let turn = b.split * (0.34 * m + 0.2 * sin(k + 3 * m))
          let ahead = b.ahead * cos(turn) + b.across * sin(turn)
          let across = b.across * cos(turn) - b.ahead * sin(turn)
          let lift = cross(b.ahead, b.across) * (b.split * 0.16 * sin(2.3 * m + k))
          paint.crescent(
            b.center + lift + b.across * (0.20 * m * b.split), ahead, across, b.radius,
            from: nick[j] + gap, to: nick[j + 1] - gap, depth: depth * (0.72 - 0.55 * b.split),
            alpha: b.alpha, glint: glint, bladeReach: reach)
        }
      }
    }
    if h > 0 { clippings(cue, base, ground, axis, &paint) }
    paint.finish(&self)
    carving(cue, blades, axis, view)

    for i in 0..<3 {
      let s = t - CometCue.cuts[i]
      if h >= 0, s > -5, s < 7 { slipstream(cue, i, base, mark, axis) }
      if s >= 0, s < (i == 2 ? 10 : 6) { seam(mark, i, s, axis, view) }
    }
  }

  // Before a blade shows, the air it is made from is drawn in along long
  // curved lines. Afterwards the horns keep spilling a thin wake.
  private mutating func carving(
    _ cue: CometCue, _ blades: [Crescent], _ axis: V, _ view: V
  ) {
    for (i, b) in blades.enumerated() {
      let k = Float(i)
      let normal = cross(b.ahead, b.across)
      let flow = cue.hit < 0 ? cue.age - (20 + 28 * k) : -1
      if flow > 0, flow < 52 {
        for j in 0..<9 {
          let f = Float(j)
          let u = (flow - 2.4 * f) / 27
          guard u > 0, u < 1 else { continue }
          let a = (f / 8 - 0.5) * 2.1 * (i == 1 ? -1 : 1)
          let ray = b.ahead * cos(a) + b.across * sin(a)
          let lip = b.center + ray * b.radius - b.ahead * (0.30 * b.radius)
          let bow = normal * (0.30 * sin(2.4 * f)) + b.across * (0.42 * cos(1.7 * f))
          var points = [V](), widths = [V]()
          for m in 0...12 {
            let q = Float(m) / 12
            let s = min(1, max(0, u * 1.35 - 0.35 * (1 - q)))
            let far = (1 - s) * (1 - s)
            let p = lip + ray * (0.95 * far) + bow * (4 * s * (1 - s)) - b.ahead * (0.5 * far)
            points.append(p)
            let side = cross(ray, view)
            widths.append(side * (0.026 * sin(.pi * q) * (0.4 + 0.6 * far)))
          }
          strip(points, widths, C(0.50, 0.93, 1, 0.85 * sin(.pi * u)), 1)
        }
      }
      let calm = b.open * b.alpha * (1 - b.split) * (cue.hit < 0 ? 1 : 0)
      if calm > 0.9 || (calm > 0.05 && cue.hit < 0) {
        for s: Float in [-1, 1] {
          let a = 1.48 * s
          let horn = b.center + (b.ahead * (cos(a) - 0.30) + b.across * sin(a)) * b.radius
          var points = [V](), widths = [V]()
          for m in 0...14 {
            let q = Float(m) / 14
            let wave = sin(5.5 * q - cue.age * 0.23 + k + s) * 0.075 * q
            points.append(horn - b.ahead * (0.50 * q) + normal * wave - b.across * (0.16 * s * q * q))
            widths.append(b.across * (0.020 * (1 - q) + 0.004))
          }
          strip(points.reversed(), widths, C(0.55, 0.95, 1, 0.62 * calm), 1)
        }
      }
    }
  }

  // Sheets of disturbed air span the horns of the blade as it was a moment
  // ago and as it is now.
  private mutating func slipstream(
    _ cue: CometCue, _ i: Int, _ base: V, _ mark: V, _ axis: V
  ) {
    let s = cue.strike - CometCue.cuts[i]
    let power = smooth(s, -5, -2) * (1 - smooth(s, 1, 7))
    guard power > 0.01 else { return }
    let past = (0...5).map { edge(cue, i, cue.hit - Float($0) * 0.55, base, mark, axis) }
    func lip(_ b: Crescent, _ a: Float) -> V {
      b.center + (b.ahead * (cos(a) - 0.30) + b.across * sin(a)) * b.radius
    }
    for j in 0..<5 {
      let a0 = power * (1 - Float(j) / 5), a1 = power * (1 - Float(j + 1) / 5)
      for m in 0..<12 where m % 3 != 1 {
        let a = -1.45 + 2.9 * Float(m) / 12, c = -1.45 + 2.9 * Float(m + 1) / 12
        quad(
          lip(past[j], a), lip(past[j], c), lip(past[j + 1], c), lip(past[j + 1], a),
          C(0.62, 0.95, 1, 0.20 * a0), C(0.20, 0.62, 0.70, 0.20 * a1))
      }
    }
    for a: Float in [-1.48, -0.42, 0.50, 1.48] {
      let line = past.reversed().map { lip($0, a) }
      let w = past[0].across * 0.024
      strip(line, line.map { _ in w }, C(0.56, 0.95, 1, power), 1)
    }
  }

  // The cut itself. Two hard lips part along the line of the blade, show
  // a dark gap and zip shut from the ends.
  private mutating func seam(_ mark: V, _ i: Int, _ s: Float, _ axis: V, _ view: V) {
    let up = V(0, 1, 0), near = CometCue.near
    let roll = BattleInk.bank[i]
    let line = near * cos(roll) + up * sin(roll)
    // Turn a flat cut far enough to read from the camera.
    let across = normalize(line - view * (0.55 * dot(line, view)))
    let wide = normalize(cross(across, view))
    let grow = smooth(s, -1, 1)
    let shut = i == 2 ? smooth(s, 3, 10) : smooth(s, 2, 6)
    let long = (i == 2 ? 0.80 : 0.62) * grow * (1 - 0.35 * shut)
    let gap = (i == 2 ? 0.040 : 0.034) * grow * (1 - shut)
    let center = mark + axis * 0.10 + view * 0.34 + up * (i == 2 ? 0.08 : 0.03)
    let n = 14
    var last = (V.zero, V.zero, V.zero, V.zero)
    for j in 0...n {
      let u = 2 * Float(j) / Float(n) - 1
      let e = 1 - u * u
      let spine = center + across * (u * long) + wide * (0.07 * u * u * (i == 1 ? -1 : 1))
      let g = wide * (gap * e), l = wide * ((0.018 + 0.012 * (1 - shut)) * e * (1 - shut))
      let next = (spine + g + l, spine + g, spine - g, spine - g - l)
      if j > 0 {
        let ink = C(0.004, 0.045, 0.075, 0.86 * (1 - shut)), ice = C(0.93, 1, 1, 1 - 0.4 * shut)
        quad(last.1, next.1, next.2, last.2, ink, ink)
        quad(last.0, next.0, next.1, last.1, ice, ice)
        quad(last.2, next.2, next.3, last.3, ice, ice)
      }
      last = next
    }
    let glow = 1 - smooth(s, 0, 8)
    strip(
      [center - across * long * 1.5, center - across * long * 0.4, center + across * long * 0.6,
        center + across * long * 1.5],
      [.zero, wide * 0.05, wide * 0.05, .zero], C(0.42, 0.94, 1, 1.1 * glow), 1)
  }

  // Mown stalks lift behind each pass, stall and swing down like feathers.
  private mutating func clippings(
    _ cue: CometCue, _ base: V, _ ground: V, _ axis: V, _ paint: inout CometPaint
  ) {
    let up = V(0, 1, 0), near = CometCue.near
    let floor = V(ground.x, base.y, ground.z)
    for i in 0..<78 {
      let f = Float(i)
      let tall = i % 5 > 1
      let lane = 2.9 * abs(sin(f * 12.99)) - 1.55
      let wide = tall ? 0.10 * sin(f * 4.7) : 0.52 * sin(f * 4.7)
      let pass: Float = tall ? CometCue.cuts[2] : i % 2 == 0 ? 0 : CometCue.cuts[1]
      let s = cue.strike - pass - 2.4 * lane
      guard s > 0 else { continue }
      let leave = 1 - smooth(cue.hit, 30, 37)
      // Quick up, long flutter down.
      let top = (tall ? 0.72 : 0.42) * (0.55 + 0.45 * abs(sin(f * 3.3)))
      let rise = 1 - exp(-s / 3.2)
      let y = top * rise - 0.00092 * s * s
      guard y > 0.01, leave > 0 else { continue }
      let swing = sin(s * 0.31 + f) * 0.085 * rise
      let drift = axis * (0.48 * rise + 0.009 * s) + near * (sin(f * 4.7) * 0.36 * rise + swing)
      let p = floor + axis * lane + near * wide + drift + up * (y + 0.05)
      let a = f + 1.9 * rise + 0.65 * sin(s * 0.31 + f)
      let ray = axis * cos(f * 2.4) + near * sin(f * 2.4)
      let size = (0.068 + 0.040 * abs(cos(f * 1.9))) * leave
      let long = (ray * cos(a) + up * sin(a)) * size
      let side = normalize(cross(long, up * 0.8 + ray * 0.6 + near * 0.2)) * (size * 0.24)
      paint.sliver(p, long, side, V(0.045, 0.15, 0.012), V(0.60, 0.82, 0.12), 1)
    }
  }
}
