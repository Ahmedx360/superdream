import simd

// Lit solids for the summoned props: paws, flames, swords, a stuffed doll.
// Ink tests the meadow depth but never writes it. Collect only the outward
// faces of each closed form, light them once, then paint from back to front.
// Colors are linear, so keep the saturated channels low.
struct MoveSculpt {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  struct Skin {
    var dark, lit, rim: V
    var gloss, alpha: Float
    init(_ dark: V, _ lit: V, _ rim: V, _ gloss: Float = 0, _ alpha: Float = 1) {
      self.dark = dark
      self.lit = lit
      self.rim = rim
      self.gloss = gloss
      self.alpha = alpha
    }
    func fade(_ x: Float) -> Skin { Skin(dark, lit, rim, gloss, alpha * x) }
  }
  private struct Face {
    let a, b, c: BattleInk.Vertex
    let depth: Float
  }
  let view: V
  private let sun, half: V
  private var faces = [Face]()
  // Nudges a piece sewn onto another one ahead in the paint order, in tiles.
  // Without it, two volumes that pass through each other show a torn seam.
  var overlay: Float = 0

  init(_ view: V) {
    self.view = view
    sun = normalize(V(0.39, 0.82, -0.43) + view * 0.35)
    half = normalize(sun + view)
  }

  // One arch across [a, b], and the clearance needed by a pitched, banked
  // or squashed footprint. Shared by the poses in these files.
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  static func footing(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    return max(0.34 * pitch + 0.16 * roll, -0.43 * pitch + 0.14 * roll, 0.29 * roll) * (1 + 0.31 * p.action.x)
  }

  func shade(_ p: V, _ n: V, _ s: Skin) -> BattleInk.Vertex {
    let wrap = smooth(0.5 + 0.5 * dot(n, sun), 0.18, 0.96)
    let facing = max(0, dot(n, view))
    let edge = (1 - facing) * (1 - facing)
    var rgb = s.dark + (s.lit - s.dark) * wrap + s.rim * (0.46 * edge * edge)
    rgb += V(1, 0.96, 0.86) * (s.gloss * smooth(dot(n, half), 0.955, 0.998))
    return BattleInk.Vertex(position: p, color: C(simd_min(rgb, V(repeating: 1)), s.alpha))
  }

  // Both sides of a loose sheet, or one side of a solid.
  mutating func face(_ a: V, _ b: V, _ c: V, _ s: Skin, solid: Bool = false) {
    let cut = cross(b - a, c - a)
    guard length_squared(cut) > 1e-14 else { return }
    var n = normalize(cut)
    if dot(n, view) < 0 {
      if solid { return }
      n = -n
    }
    add(shade(a, n, s), shade(b, n, s), shade(c, n, s))
  }
  private mutating func add(
    _ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex
  ) {
    faces.append(Face(a: a, b: b, c: c, depth: dot(a.position + b.position + c.position, view) + 3 * overlay))
  }

  // Sweep an oval section along a curve. Facet the sides of a hard edge.
  mutating func loft(
    _ path: [V], _ wide: V, _ sides: Int, _ skin: Skin, hard: Bool = false,
    _ size: (Float) -> SIMD2<Float>
  ) {
    loft(path, wide, sides, hard: hard, skin: { _ in skin }, size)
  }
  mutating func loft(
    _ path: [V], _ wide: V, _ sides: Int, hard: Bool = false, skin: (Float) -> Skin,
    _ size: (Float) -> SIMD2<Float>
  ) {
    let last = path.count - 1
    guard last > 0 else { return }
    var across = wide
    var ring = [V](), normals = [V](), ends = [(V, V, [V])]()
    var paint = skin(0)
    for i in 0...last {
      let f = Float(i) / Float(last)
      let run = path[min(last, i + 1)] - path[max(0, i - 1)]
      guard length_squared(run) > 1e-12 else { continue }
      let t = normalize(run)
      let flat = across - t * dot(across, t)
      guard length_squared(flat) > 1e-9 else { continue }
      let x = normalize(flat), y = cross(t, x)
      across = x
      let r = size(f)
      var next = [V](), out = [V]()
      for j in 0..<sides {
        let a = 2 * Float.pi * Float(j) / Float(sides)
        next.append(path[i] + x * (r.x * cos(a)) + y * (r.y * sin(a)))
        out.append(normalize(x * (cos(a) * max(r.y, 0.001)) + y * (sin(a) * max(r.x, 0.001))))
      }
      let s = skin(f)
      if !ring.isEmpty {
        for j in 0..<sides {
          let k = (j + 1) % sides
          let a = ring[j], b = ring[k], c = next[j], d = next[k]
          if hard {
            face(a, b, c, s, solid: true)
            face(b, d, c, s, solid: true)
          } else {
            let va = shade(a, normals[j], paint), vb = shade(b, normals[k], paint)
            let vc = shade(c, out[j], s), vd = shade(d, out[k], s)
            if dot(cross(b - a, c - a), view) > 0 { add(va, vb, vc) }
            if dot(cross(d - b, c - b), view) > 0 { add(vb, vd, vc) }
          }
        }
      }
      if i == 0 || i == last { ends.append((path[i], i == 0 ? -t : t, next)) }
      ring = next
      normals = out
      paint = s
    }
    for (p, n, edge) in ends where dot(n, view) > 0 {
      for j in 0..<sides {
        add(shade(p, n, paint), shade(edge[j], n, paint), shade(edge[(j + 1) % sides], n, paint))
      }
    }
  }

  // Ellipsoid from three half axes. They may be skewed by squash and turn.
  mutating func ball(
    _ p: V, _ x: V, _ y: V, _ z: V, _ skin: Skin, _ columns: Int = 12, _ rows: Int = 8
  ) {
    let hand: Float = dot(cross(x, y), z) < 0 ? -1 : 1
    let a = length_squared(x), b = length_squared(y), c = length_squared(z)
    guard min(a, b, c) > 1e-9 else { return }
    func at(_ i: Int, _ j: Int) -> (V, BattleInk.Vertex) {
      let v = Float.pi * Float(j) / Float(rows), u = 2 * Float.pi * Float(i % columns) / Float(columns)
      let n = V(sin(v) * cos(u), cos(v), sin(v) * sin(u))
      let q = p + x * n.x + y * n.y + z * n.z
      return (q, shade(q, normalize(x * (n.x / a) + y * (n.y / b) + z * (n.z / c)), skin))
    }
    for j in 0..<rows {
      for i in 0..<columns {
        let a = at(i, j), b = at(i + 1, j), c = at(i, j + 1), d = at(i + 1, j + 1)
        if dot(cross(b.0 - a.0, c.0 - a.0), view) * hand > 0 { add(a.1, b.1, c.1) }
        if dot(cross(d.0 - b.0, c.0 - b.0), view) * hand > 0 { add(b.1, d.1, c.1) }
      }
    }
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
    faces.removeAll(keepingCapacity: true)
  }
}

extension BattleInk {
  // Soft-edged, self-shadowed dust or smoke (inkFragment brush 11).
  mutating func sculptPuff(
    _ p: V, _ right: V, _ vertical: V, _ radius: Float, _ hue: V, _ alpha: Float, _ age: Float
  ) {
    guard alpha > 0.004, radius > 0.002 else { return }
    func corner(_ x: Float, _ y: Float) -> Vertex {
      Vertex(position: p + right * (x * radius) + vertical * (y * radius),
        color: C(hue, alpha), brush: C(x, y, 11, age))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }
}

private func wyvernArc(_ t: Float, _ from: Float, _ to: Float) -> Float {
  let u = min(1, max(0, (t - from) / (to - from)))
  return 4 * u * (1 - u)
}

// Field expands the footprint, banks about Z, then pitches about X. In
// the regular 373 and 330 binds the front toes reach 1.18 and 1.33. The
// low part of the long tail can swing sideways before the bank.
private func wyvernFooting(_ p: Pose) -> Float {
  let pitch = sin(p.tilt)
  let roll = abs(sin(p.action.z)) * cos(p.tilt)
  let toes = max(1.33 * pitch + 0.51 * roll, 1.18 * pitch + 0.69 * roll)
  let tail = hypotf(min(0, pitch), roll)
  let stretch = 1 + 0.31 * p.action.x
  let height = (1 - p.action.x) * cos(p.tilt) * cos(p.action.z)
  return max(max(toes, tail) * stretch, 1.8 * tail * stretch - 0.13 * height)
}

// A single HP write releases both strokes. SceptileRig opens the sword
// arm over four ticks. Allow a longer closing bound on a short wind-up.
private struct DragonClaw {
  let age, wind, step, delay, hit: Float
  var time: Float { max(0, hit) - delay }

  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    wind = 1 - smooth(age, 218, 263)
    step = smooth(age, 88, 161) * wind
    delay = 4 + (4 * (1 - step)).rounded()
  }

  // X runs toward the near sideline, Y down the lane. Turn the hips
  // first, arrest the downstroke on the front foot, then drive up from
  // that foot ten ticks later. The tail follows the checks in the wrist.
  func attack(_ t: Float) -> Pose {
    let h = t + delay
    let close = smooth(h, 0, delay)
    let live = 1 - close
    let load = smooth(age, 4, 65) * (1 - smooth(age, 78, 105)) * live
    let spring = wyvernArc(age, 92, 163) * live
    let guardUp = step * live
    let breathe = sin(0.116 * (age - 146)) * guardUp
    let coil = smooth(age, 146, 199) * guardUp
    let bound = wyvernArc(h, 0, delay)
    let check = smooth(t, 0, 4)
    let cut = smooth(t, 5, 10)
    let home = smooth(h, delay + 12, 31)
    let back = wyvernArc(h, delay + 12, 31)
    let land = smooth(h, 28, 31) * (1 - smooth(h, 32, 37))
    let drive = close - home
    let catchFoot = check - cut
    let uppercut = cut - home
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.105 * load + 0.83 * guardUp + 0.043 * breathe - 0.14 * coil
    p.position.y += 1.10 * drive - 0.136 * catchFoot + 0.109 * uppercut
    p.position.x = 0.12 * guardUp - 0.11 * coil + 0.23 * spring + 0.064 * drive
    p.position.x += -0.185 * catchFoot - 0.15 * uppercut + 0.16 * back
    p.yaw = -0.32 * load - 0.49 * guardUp + 0.19 * spring - 0.054 * breathe
    p.yaw += -0.32 * coil + 0.12 * drive + 0.57 * catchFoot - 0.67 * uppercut
    p.yaw += 0.22 * back + 0.13 * land
    p.tilt = 0.064 * load - 0.13 * spring - 0.063 * guardUp
    p.tilt += 0.097 * drive - 0.049 * catchFoot - 0.23 * uppercut + 0.058 * land
    p.action.x = 0.218 * load + 0.071 * guardUp + 0.10 * coil + 0.24 * catchFoot + 0.20 * land
    p.action.y = 0.52 * spring + 0.69 * guardUp + 0.86 * drive - 0.58 * catchFoot
    p.action.z = -0.12 * spring - 0.054 * guardUp + 0.079 * drive
    p.action.z += -0.071 * coil + 0.066 * bound - 0.21 * uppercut + 0.115 * back
    let vault = 0.31 * spring + (0.17 + 0.19 * (1 - step)) * bound
    let flick = 0.30 * wyvernArc(t, 6, 15) + 0.19 * back
    p.lift = max(wyvernFooting(p), vault + 0.18 * drive - 0.13 * catchFoot + flick)
    return p
  }

  func reaction(_ t: Float) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard t > 0 else { return p }
    let h = t + delay
    let first = smooth(t, 0, 2) * (1 - smooth(t, 3, 8))
    let second = smooth(t, 10, 12) * (1 - smooth(t, 13, 18))
    let u = min(1, max(0, (t - 10) / 9))
    let air = 4 * u * (1 - u)
    let land = smooth(t, 16, 19) * (1 - smooth(t, 20, 24))
    let step = smooth(h, delay + 20, 35)
    let hop = 4 * step * (1 - step)
    let skid = u * (2 - u) - step
    let pin = smooth(t, 0, 5) - step
    p.position.y = 0.143 * pin + 0.44 * skid
    p.position.x = -0.107 * pin + 0.27 * skid
    p.tilt = 0.081 * first - 0.22 * air + 0.056 * land
    p.yaw = -0.31 * pin - 0.087 * first + 0.65 * skid - 0.19 * land
    p.action.x = 0.26 * first + 0.17 * second + 0.203 * land
    p.action.z = -0.092 * first + 0.162 * air - 0.047 * land
    p.lift = max(wyvernFooting(p), 0.104 * first + 0.37 * air + 0.12 * hop)
    p.flash = 0.28 * first + 0.43 * second
    return p
  }
}

// AltariaRig.dance solves its own flight in mark space and removes the
// stage transform. Trace its keel here for the camera, ink and other
// bodies. A full turn keeps the gaze on the original mark on release.
private struct DragonDance {
  let t, spin, bow, reel, show: Float

  init(_ beat: BattleBeat) {
    t = beat.age * (215 / beat.statusDuration)
    let clock = MoveTimeline(age: t, hit: -1)
    bow = clock.envelope(.announce, 2, 32, 37, 62)
    reel = clock.envelope(.announce, 33, 61, 107, 139)
    spin = 2 * .pi * smooth(t, 40, 131)
    show = clock.envelope(.announce, 111, 141, 158, 193)
  }

  var pose: Pose {
    let lead = sin(spin) * reel
    let rise = wyvernArc(t, 39, 84)
    let crest = wyvernArc(t, 85, 133)
    let catchFoot = smooth(t, 78, 85) * (1 - smooth(t, 86, 96))
    // Spot the end of the turn, open the chest and settle over both feet
    // as the first pair of clasps reaches the grass.
    let pivot = sin(spin * 2) * reel
    let settle = smooth(t, 151, 166) * (1 - smooth(t, 168, 193))
    let proud = smooth(t, 114, 137) * (1 - smooth(t, 143, 164))
    var p = Pose(position: .zero, yaw: 0.59 * bow - spin - 0.27 * show + 0.14 * pivot)
    p.position.x = -0.29 * lead - 0.055 * pivot
    p.position.y = 0.14 * cos(spin) * reel - 0.061 * bow + 0.053 * show
    p.tilt = 0.13 * bow - 0.085 * reel + 0.12 * catchFoot - 0.16 * proud + 0.032 * settle
    p.action.x = 0.25 * bow + 0.19 * catchFoot + 0.105 * settle
    p.action.y = 0.72 * rise + 0.83 * crest + 0.78 * show - 0.23 * catchFoot
    p.action.z = -0.09 * bow - 0.16 * rise + 0.18 * crest + 0.064 * proud
    p.lift = max(wyvernFooting(p), 0.29 * rise + 0.41 * crest + 0.19 * proud)
    p.flash = 0.08 * catchFoot + 0.18 * proud
    return p
  }
}

extension BattleBeat {
  func poseWyvern(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "dragon claw":
      let claw = DragonClaw(self)
      if missed {
        guard casting else { return true }
        // BattleBeat.apply handles the dodge and the final return step.
        let pass = smooth(age, 63, 93)
        var whiff = claw.attack(claw.time)
        whiff.position.y += 0.91 * pass
        whiff.yaw += 0.94 * pass - 0.47 * smooth(age, 94, 112)
        whiff.lift += 0.18 * wyvernArc(age, 63, 98)
        motion = whiff
      } else {
        motion = casting ? claw.attack(claw.time) : claw.reaction(claw.time)
      }
      if !casting && knockout && impact >= 0 {
        p.flash += smooth(impact, 32, 61)
        p.lift += 0.57 * smooth(impact, 33, 78)
        p.scale *= 1 - smooth(impact, 50, 78)
      }
    case "dragon dance":
      guard casting && !missed else { return true }
      motion = DragonDance(self).pose
    default: return false
    }
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * motion.position.y + near * motion.position.x
    p.yaw += side * motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += motion.flash
    return true
  }
}

// A summoned forepaw fights ahead of the caster. Most dragons in the dex
// have no hand socket, so give the paw its own frame and carry it with the
// body. BattleInk hands us the *moving* chest. Resample both cuts from the
// defender's mark so neither one skates away with the recoil.
private struct ClawPass {
  typealias V = SIMD3<Float>
  struct Paw {
    let center, along, spread, palm: V
    let curl: Float
    // Three fingers fan from the knuckles and close toward the palm.
    func finger(_ k: Float, _ u: Float) -> V {
      let dir = normalize(along + spread * (0.23 * k))
      let a = max(0.001, curl * u)
      let reach = ClawPass.reach * (1 - 0.09 * abs(k))
      let run = dir * (sin(a) / a) + palm * ((1 - cos(a)) / a)
      return center + spread * (0.20 * k) + along * 0.07 + run * (reach * u)
    }
  }
  static let reach: Float = 0.69
  let cue: DragonClaw
  let side: Float
  let axis, near, home, first, second: V
  let up = V(0, 1, 0)

  init(_ c: DragonClaw, _ side: Float, _ root: V, _ target: V, _ axis: V) {
    cue = c
    self.side = side
    self.axis = axis
    let near = cross(axis, up) * side
    self.near = near
    let a = c.attack(c.time)
    home = root - axis * a.position.y - near * a.position.x - up * a.lift
    let r = c.reaction(c.time)
    let yaw = (side > 0 ? Float(-0.927) : 2.215) + side * r.yaw
    let pitch = V(sin(yaw), 0, cos(yaw)) * sin(r.tilt) + up * cos(r.tilt)
    let mark = target - pitch * 0.52 - up * r.lift - near * r.position.x - axis * r.position.y
    let pin = c.reaction(10)
    first = mark - axis * 0.30 + near * 0.27 + up * 0.62
    second = mark + axis * (pin.position.y - 0.26) + near * (pin.position.x + 0.29) + up * 0.56
  }

  // Gather low beside the hip, then hang cocked over the shoulder.
  private func station(_ t: Float) -> V {
    let p = cue.attack(t)
    let set = smooth(cue.age, 62, 128) * cue.wind
    let coil = smooth(cue.age, 146, 199) * set
    let offset = axis * (0.48 - 0.24 * set - 0.36 * coil) + near * (0.43 + 0.16 * set)
    let height = p.lift + 0.64 + 0.37 * set + 0.19 * coil
    return home + axis * p.position.y + near * p.position.x + offset + up * height
  }

  // Keep the knuckles outside the chest. Only the hooked tips bite into
  // the mark. The wrist sweeps back under the jaw to start the return cut.
  private func heel(_ t: Float) -> V {
    if t <= -cue.delay { return station(t) }
    let begin = station(-cue.delay)
    let high = first - axis * 0.54 + near * 0.34 + up * 0.80
    let low = first + axis * 0.19 + near * 0.44 - up * 0.10
    let rake = second - axis * 0.56 + near * 0.38 - up * 0.39
    let end = second + axis * 0.37 + near * 0.27 + up * 0.73
    if t < 0 {
      let u = 1 + t / cue.delay
      let arc = 4 * u * (1 - u)
      return begin + (high - begin) * (u * u * (2 - u)) + (up * 0.22 - axis * 0.10) * arc
    }
    if t < 5 { return high + (low - high) * (1 - powf(1 - t / 5, 1.65)) }
    if t < 9 {
      return low + (rake - low) * smooth(t, 5, 9) + near * (0.12 * wyvernArc(t, 5, 9))
    }
    return rake + (end - rake) * smooth(t, 9, 16)
  }

  func paw(_ t: Float) -> Paw {
    let set = smooth(cue.age, 62, 128) * cue.wind
    let coil = smooth(cue.age, 146, 199) * set
    // Transport the finger fan with the wrist through both turns. Blending
    // the finger and spread axes separately can flip the palm edge-on.
    let raised = 0.66 + 0.91 * set + 0.48 * coil
    let strike = smooth(t, -cue.delay, 0)
    let turn = smooth(t, 4.5, 9)
    let pitch =
      raised - (raised + 0.46) * strike - 0.29 * smooth(t, 0, 5)
      + 1.04 * turn + 0.49 * smooth(t, 9, 16)
    let along = axis * cos(pitch) + up * sin(pitch)
    let across = up * cos(pitch) - axis * sin(pitch)
    let bank = -0.54 + 0.68 * strike - 0.26 * turn
    let spread = across * cos(bank) + near * sin(bank)
    let palm = cross(spread, along) * side
    let grip = smooth(t, -2, 2) - smooth(t, 3, 7) + smooth(t, 9, 13)
    let curl = 0.78 + 0.37 * grip + (0.46 - 0.41 * coil) * (1 - strike)
    let release = smooth(t, 16, 20)
    let center = heel(t) - (axis * 0.58 + near * 0.16) * release
    return Paw(center: center, along: along, spread: spread, palm: palm, curl: curl)
  }
}

extension BattleInk {
  mutating func drawWyvern(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "dragon claw":
      guard !beat.missed, beat.impact < 33 else { return true }
      let pass = ClawPass(DragonClaw(beat), beat.side, root, target, axis)
      dragonClaw(pass, root, view)
    case "dragon dance":
      guard !beat.missed else { return true }
      let dance = DragonDance(beat)
      let near = cross(axis, V(0, 1, 0)) * beat.side
      let p = dance.pose
      let floor = root - axis * p.position.y - near * p.position.x - V(0, p.lift, 0)
      // The caller's view is from the opponent. Recenter visibility at
      // the dancer for the interleaved sections on the near and far arcs.
      let direction = target + view * (4.6 + 1.2 * beat.side) - floor - V(0, 0.83, 0)
      let facing = length_squared(direction) > 0.001 ? normalize(direction) : view
      dragonDance(dance, floor, axis, near, facing)
    default: return false
    }
    return true
  }

  // A ridged, six-point solid. Use only the outward faces in the
  // translucent pass, which tests the meadow depth but writes none.
  private mutating func wyvernScale(
    _ a: V, _ b: V, _ width: V, _ depth: V, _ view: V, _ dark: C, _ lit: C
  ) {
    let middle = a + (b - a) * 0.38
    let ring = [middle + width, middle + depth, middle - width, middle - depth]
    for i in 0..<4 {
      let x = ring[i], y = ring[(i + 1) % 4]
      let facing = cross(y - x, b - a)
      let outward = dot(facing, x - middle) >= 0 ? view : -view
      let shade = i < 2 ? lit : dark + (lit - dark) * 0.42
      if dot(cross(y - x, b - x), outward) > 0 {
        vertices.append(Vertex(position: x, color: dark))
        vertices.append(Vertex(position: y, color: shade))
        vertices.append(Vertex(position: b, color: lit))
      }
      if dot(cross(a - x, y - x), outward) > 0 {
        vertices.append(Vertex(position: x, color: dark))
        vertices.append(Vertex(position: y, color: shade))
        vertices.append(Vertex(position: a, color: dark))
      }
    }
  }

  private mutating func dragonClaw(_ pass: ClawPass, _ root: V, _ view: V) {
    let c = pass.cue, t = c.time
    let axis = pass.axis, near = pass.near, up = pass.up
    let draw = smooth(c.age, 7, 41) * (1 - smooth(c.age, 208, 238))
    let forge = smooth(c.age, 34, 92) * (1 - smooth(c.age, 216, 249))
    let fire = draw * (1 - smooth(t, -c.delay, 2))
    // A very early hit still finishes forging inside the closing bound.
    let power = (forge + (1 - forge) * smooth(t, -c.delay, -2)) * (1 - smooth(t, 13, 20))
    let tint = C(1, 0.20, 0.022, 1)
    let paw = pass.paw(t)
    let hand = paw.center + paw.along * 0.2
    let low = smooth(t, 0, 4) - smooth(t, 5, 10)
    let drive = smooth(t, -c.delay, 0) - smooth(t, 1, 6)
    let hook = smooth(t, 5, 10) - smooth(t, 11, 17)
    let plant = smooth(c.hit, 27, 31) * (1 - smooth(c.hit, 31, 33))
    let side = normalize(axis + near * (0.51 * hook - 0.47 * drive))
    let cut = 0.77 * drive + 0.49 * low + 0.82 * hook
    let wave = smooth(t, 0, 10) - smooth(t, 10, 27)
    let gust = pass.first + axis * (1.14 * smooth(t, 0, 14)) - up * 0.49
    bend(side, C(root, 0.31 * fire + 0.48 * plant), C(hand, cut), C(gust, 0.62 * wave))
    if t >= 0 {
      let second = t >= 10
      let dir = second ? axis + near * 0.57 + up * 0.67 : axis - near * 0.48 - up * 0.61
      let front = second ? pass.second : pass.first
      let age = second ? t - 10 : t
      let impulse = C(normalize(dir), second ? 1.16 : 0.83)
      illuminate(Impact(source: C(front, age + 1), impulse: impulse, tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    if fire > 0 {
      // Coals climb off the heels and pack into the forming knuckles.
      let clock = c.age + max(0, c.hit)
      for i in 0..<20 {
        let k = Float(i)
        let sign: Float = i.isMultiple(of: 2) ? 1 : -1
        let u = (clock / 47 + k / 20).truncatingRemainder(dividingBy: 1)
        let angle = sign * (u * 5.1 - 1.45) + 0.031 * clock + k
        let radial = near * cos(angle) + axis * sin(angle)
        let gather = smooth(u, 0.35, 1)
        let p = root + radial * (0.50 + 0.34 * sin(.pi * u)) + up * (0.10 + 0.9 * u)
        let head = p + (hand - p) * gather
        let tangent = (axis * cos(angle) - near * sin(angle)) * sign
        let away = (tangent + up * 0.27) * (1 - gather) + (hand - p) * gather
        let size = fire * 4 * u * (1 - u)
        let w = radial * (0.042 * size)
        let ember = C(0.45, 0.006, 0.008, size)
        wyvernScale(head - away * (0.31 * size), head, w, up * (0.044 * size), view, ember,
          C(1, 0.36, 0.02, size))
      }
    }
    if t >= 0 { clawChips(pass, view, t, false) }
    if t >= 10 { clawChips(pass, view, t - 10, true) }
    for (start, end) in [(-0.12 * c.delay, Float(5)), (Float(9), Float(16))] where t > start {
      gashes(pass, start, end, t, view)
    }
    if power > 0.01 { forepaw(paw, power, t, c.age + max(0, c.hit), view) }
  }

  // Midnight scales, molten talons and a wrist that dissolves into fire.
  private mutating func forepaw(
    _ paw: ClawPass.Paw, _ power: Float, _ t: Float, _ clock: Float, _ view: V
  ) {
    var shape = MoveSculpt(view)
    let hide = MoveSculpt.Skin(V(0.012, 0.004, 0.040), V(0.110, 0.030, 0.235), V(1, 0.16, 0.02), 0.4)
    let gold = MoveSculpt.Skin(V(0.62, 0.085, 0.004), V(1, 0.62, 0.13), V(1, 0.33, 0.03), 0.9)
    let flame = MoveSculpt.Skin(V(0.52, 0.018, 0.004), V(1, 0.19, 0.012), V(1, 0.30, 0.02))
    let p = power
    let c = paw.center
    shape.ball(c, paw.spread * (0.265 * p), paw.along * (0.20 * p), paw.palm * (0.135 * p), hide)
    func digit(_ at: (Float) -> V, _ r: Float) {
      // Overlap a scaled finger with the long nail that grows out of it.
      let joint = (0...6).map { c + (at(Float($0) / 6 * 0.44) - c) * p }
      shape.loft(joint, paw.spread, 7, hide) { f in
        let knuckle = 1 + 0.24 * sin(.pi * min(1, f * 1.25))
        return V2(r * knuckle, r * 1.06 * knuckle) * p
      }
      shape.overlay = 0.07 * p
      let nail = (0...10).map { c + (at(0.34 + 0.66 * Float($0) / 10) - c) * p }
      // A deep keel catches the light along a narrow, hard cutting edge.
      shape.loft(nail, paw.spread, 4, gold, hard: true) { f in
        let taper = powf(1 - f, 0.82)
        return V2(r * 0.77 * taper, r * 1.42 * taper) * p
      }
      shape.overlay = 0
    }
    for k: Float in [-1, 0, 1] { digit({ paw.finger(k, $0) }, 0.084) }
    digit({ u in
      let dir = normalize(paw.along * 0.35 - paw.spread * 0.94)
      let a = max(0.001, 1.25 * paw.curl * u)
      return c - paw.spread * 0.16 - paw.along * 0.04
        + (dir * (sin(a) / a) + normalize(paw.palm + paw.along) * ((1 - cos(a)) / a)) * (0.44 * u)
    }, 0.074)
    shape.overlay = -0.16 * p
    for i in 0..<9 {
      let k = Float(i)
      let a = k * 2.4
      let out = paw.spread * (cos(a) * 0.19) + paw.palm * (sin(a) * 0.10)
      let beat = 0.72 + 0.28 * sin(clock * 0.31 + k * 1.9)
      let long = (0.22 + 0.18 * abs(cos(k * 1.7))) * beat * p
      let sway = paw.spread * (0.075 * sin(clock * 0.23 + k * 2.1))
      let trail = (0...6).map { j -> V in
        let f = Float(j) / 6
        return c + out * (p * (1 + 0.35 * f)) - paw.along * (0.05 + long * f) + sway * (f * f)
      }
      let hot = i % 3 == 0 ? gold : flame
      shape.loft(trail, paw.spread, 4, hot) { f in
        let w = 0.075 * p * powf(1 - f, 0.8) * (0.55 + 1.1 * f)
        return V2(w, w * 0.7)
      }
    }
    shape.paint(&self)
    // Temper light runs down the outside of each nail as the fist closes.
    for k: Float in [-1, 0, 1] {
      let line = (0...8).map { c + (paw.finger(k, 0.30 + 0.70 * Float($0) / 8) - c) * p }
      let wide = line.indices.map { i -> V in
        paw.spread * (0.085 * p * sin(.pi * Float(i) / 8))
      }
      strip(line, wide, C(1, 0.20, 0.012, 0.42 * p), 1)
    }
  }

  // Sample the actual closing fingers once per station. Fold each cut
  // inward along the palm normal, leaving a hot lip and a dark reverse.
  private mutating func gashes(
    _ pass: ClawPass, _ start: Float, _ end: Float, _ t: Float, _ view: V
  ) {
    let last = min(end, t)
    let cool = smooth(t, end - 1, end + 5)
    let fade = 1 - smooth(t, end, end + 9)
    guard fade > 0, last - start > 0.2 else { return }
    let samples = (0...18).map { pass.paw(start + (last - start) * Float($0) / 18) }
    for k: Float in [-1, 0, 1] {
      let line = samples.map { $0.finger(k, 1) }
      var normal = samples[0].spread
      var wide = [V]()
      for i in line.indices {
        let along = line[min(18, i + 1)] - line[max(0, i - 1)]
        let n = cross(along, view)
        if length_squared(n) > 0.0000001 {
          let next = normalize(n)
          normal = dot(next, normal) < 0 ? -next : next
        }
        let f = Float(i) / 18
        wide.append(normal * (powf(sin(.pi * min(0.97, 0.06 + 0.94 * f)), 0.8) * (1 - 0.25 * abs(k))))
      }
      let gape = 0.055 - 0.023 * cool
      let core = C(1, 0.97 - 0.68 * cool, 0.62 - 0.61 * cool, fade)
      let edge = C(1 - 0.35 * cool, 0.17 * (1 - cool), 0.008, fade)
      let shade = C(0.14, 0.012, 0.046, fade)
      for i in 1..<line.count {
        let a = line[i - 1], b = line[i]
        let w = wide[i - 1] * (gape * fade), x = wide[i] * (gape * fade)
        let ridgeA = a + samples[i - 1].palm * (0.65 * length(w))
        let ridgeB = b + samples[i].palm * (0.65 * length(x))
        quad(a - w, b - x, ridgeB, ridgeA, shade, core)
        quad(ridgeA, ridgeB, b + x, a + w, core, edge)
      }
      strip(line, wide.map { $0 * (0.105 * fade) }, C(1, 0.13, 0.008, 0.60 * fade * (1 - 0.4 * cool)), 1)
    }
  }

  // The opening rake shears three strips of sod below the wrist. The
  // backhand throws a higher fan of hot scales through the same notch.
  private mutating func clawChips(_ pass: ClawPass, _ view: V, _ t: Float, _ hook: Bool) {
    let axis = pass.axis, near = pass.near, up = pass.up
    let point = hook ? pass.second : pass.first
    let scales = hook ? 7 : 5
    for i in 0..<(scales + (hook ? 0 : 6)) {
      let sod = i >= scales
      let k = Float(i)
      let delay = sod ? 2.4 + (k - Float(scales)) * 0.46 : 0.14 * k
      let u = (t + 0.65 - delay) / (sod ? 16 + 2 * sin(k) : 10 + 2.4 * cos(k))
      guard u > 0, u < 1 else { continue }
      let seed = sin(k * 3.81)
      let drift = near * ((hook ? 0.37 : -0.42) + 0.56 * seed)
      let reach = axis * (0.44 + 0.65 * cos(2.3 * k))
      let dir = reach + drift
      let height: Float = sod ? 0.41 + 0.15 * seed : (hook ? 0.8 : 0.47) + 0.28 * seed
      let start = sod ? V(point.x, 0.034, point.z) + axis * (Float(i % 3) - 1) * 0.15 : point
      let arc = 4 * u * (1 - u)
      let lift = height * arc - (sod ? 0 : 0.39 * u)
      let p = start + dir * (u * (2 - u)) + up * lift
      let turn = 8 * u + k
      let velocity = dir * (2 - 2 * u) + up * (4 * height * (1 - 2 * u) - 0.39)
      let long = sod ? axis * cos(turn) + up * sin(turn) : normalize(velocity)
      let scale = sod ? 0.155 * arc : 0.24 * (1 - u)
      let w = near * (scale * 0.24)
      let depth = cross(long, near) * (scale * 0.23)
      let dark = sod ? C(0.050, 0.030, 0.008, 1) : C(0.42, 0.008, 0.004, 1 - u)
      let light = sod ? C(0.38, 0.49, 0.064, 1) : C(1, 0.42, 0.035, 1)
      wyvernScale(p - long * scale, p + long * scale, w, depth, view, dark, light)
    }
  }
}

// Three pierced links on each of two spines. Start with the six evenly
// spaced hollow orbs, then tip them on edge as the dragons swim through.
// Each successive vertebra takes the bow, climb and exit a little later.
private struct DanceSpine {
  typealias V = SIMD3<Float>
  struct Section {
    let point, out, top: V
    let clock, awake, radius: Float
  }

  let cue: DragonDance
  let floor, axis, near: V
  let sign: Float
  var time: Float { cue.t - (sign < 0 ? 5 : 0) }

  private func point(_ f: Float) -> V {
    let t = cue.t
    let clock = time - 17 * f
    let rise = smooth(clock, 29, 81)
    let dive = smooth(clock, 71, 94)
    let fly = smooth(clock, 91, 132)
    let release = smooth(clock, 135, 162)
    let phase = cue.spin + 0.022 * (t - 12) + 0.51 * fly + 1.38 * release
    let a = phase - .pi * f + 0.16 * sin(clock * 0.092) * rise
    let radial = (axis * cos(a) + near * sin(a)) * sign
    let undulate = sin(8.6 * f - t * 0.127) * rise
    let radius = 0.43 + 0.36 * cue.bow + 0.51 * cue.reel + 0.37 * cue.show
    let orbit = radius + 0.055 * undulate
    let reach = orbit + (0.49 - orbit) * release
    let swell = 0.24 * sign * sin(a + 0.4) + 0.075 * undulate
    let y = 0.237 + 0.66 * rise - 0.37 * dive + 1.28 * fly
    // Tuck the tail on the low pass, then stretch out on the climb.
    let drop = (0.22 + 0.48 * fly) * f
    let jump = 0.29 * wyvernArc(t, 33, 78)
    // Let the heads clear the face before diving. The lag along the
    // spines winds the trailing links down to the same ankle-high orbit.
    let high = y + (swell - drop) * rise + 0.16 * cue.bow + jump
    let height = high + (0.12 - high) * release
    let lean = 0.043 * cue.reel + 0.16 * cue.show
    return floor + axis * lean + radial * reach + V(0, height, 0)
  }

  // Transport each cross section once. Adjacent vertebrae share the
  // same four corners, including at the steepest part of the climb.
  func sections() -> [Section] {
    var previous = point(-1 / 30)
    var center = point(0)
    var result = [Section]()
    result.reserveCapacity(31)
    for i in 0...30 {
      let f = Float(i) / 30
      let next = point(Float(i + 1) / 30)
      let along = normalize(previous - next)
      let out = normalize(cross(V(0, 1, 0), along))
      let clock = time - 17 * f
      let awake = smooth(clock, 30, 57) * (1 - smooth(clock, 136, 166))
      let r = 0.088 * (1 - f * f) * (0.87 + 0.13 * cos(15 * f)) * awake
      result.append(Section(point: center, out: out, top: cross(along, out),
        clock: clock, awake: awake, radius: r))
      previous = center
      center = next
    }
    return result
  }
}

extension BattleInk {
  private mutating func dragonDance(
    _ dance: DragonDance, _ floor: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = dance.t
    guard t > 9, t < 202 else { return }
    let up = V(0, 1, 0)
    let blue = DanceSpine(cue: dance, floor: floor, axis: axis, near: near, sign: 1).sections()
    let rose = DanceSpine(cue: dance, floor: floor, axis: axis, near: near, sign: -1).sections()
    // Take the turf around with the two passes of the tail. Only tint
    // the fronts on this self move. There's no damage pulse or target.
    let direction = cross(blue[26].out, up)
    let rise = smooth(t, 9, 35) * (1 - smooth(t, 108, 146))
    let sweep = 0.27 * rise + 0.29 * wyvernArc(t, 33, 58) + 0.38 * wyvernArc(t, 72, 101)
    let settle = 0.56 * wyvernArc(t, 151, 187)
    if sweep + settle > 0 {
      let wind = blue[26].point + up * 0.08
      let bow = floor + direction * (0.53 * (1 - smooth(t, 151, 171))) + up * 0.10
      bend(direction, C(wind, sweep), C(blue[19].point, 0.48 * sweep), C(bow, settle))
      let tint = C(0.083, 0.38, 0.91, 1) + C(0.71, -0.22, -0.44, 0) * dance.show
      illuminate(Impact(tint: tint))
    }

    // Sort short sections of both bodies together. Their two tails can
    // pass behind the caster while the horns are still in front.
    var order: [(depth: Float, index: Int, blue: Bool)] = []
    order.reserveCapacity(60)
    for isBlue in [true, false] {
      let spine = isBlue ? blue : rose
      for i in 0..<30 where spine[i].awake > 0 || i % 10 == 4 {
        let middle = (spine[i].point + spine[i + 1].point) * 0.5
        order.append((dot(middle - floor, view), i, isBlue))
      }
    }
    order.sort { $0.depth < $1.depth }
    for (_, i, isBlue) in order {
      let spine = isBlue ? blue : rose
      danceSegment(spine[i], spine[i + 1], i, isBlue, view, floor)
    }
  }

  private mutating func danceSegment(
    _ start: DanceSpine.Section, _ end: DanceSpine.Section, _ i: Int, _ blue: Bool, _ view: V,
    _ floor: V
  ) {
    let f = Float(i) / 30
    let clock = start.clock, awake = start.awake
    let t = clock + 17 * f
    let bright = smooth(t, 9, 27) * (1 - smooth(clock, 153, 179))
    guard bright > 0 else { return }
    let navy = blue ? C(0.018, 0.04, 0.32, bright) : C(0.24, 0.018, 0.19, bright)
    let scale = blue ? C(0.014, 0.56, 0.93, bright) : C(1, 0.13, 0.28, bright)
    let crest = blue ? C(0.56, 1, 0.97, bright) : C(1, 0.82, 0.41, bright)
    let gold = C(1, 0.58, 0.11, bright)
    let pearl = C(1, 0.99, 0.78, bright)
    let head = start.point, tail = end.point
    let along = normalize(head - tail)
    let out = start.out, top = start.top
    if awake > 0 {
      let a = out * start.radius, b = top * (1.08 * start.radius)
      let c = end.out * end.radius, d = end.top * (1.08 * end.radius)
      // Slide the light from snout to tail on each 30-tick downbeat.
      let light = 0.5 + 0.5 * cos(0.20944 * (t - 9) - 11 * f)
      let glint = scale + (crest - scale) * (0.73 * light * light)
      let side: Float = dot(out, view) >= 0 ? 1 : -1
      let front = head + a * side, flank = tail + c * side
      let back = head - a * side, far = tail - c * side
      if dot(top, view) >= 0 {
        quad(back, far, tail + d, head + b, navy, glint)
      } else {
        quad(back, far, tail - d, head - b, navy, gold)
      }
      quad(front, flank, tail - d, head - b, navy, gold)
      quad(front, flank, tail + d, head + b, scale, crest)
      if i.isMultiple(of: 2) {
        let tip = tail + d * 2.03 - along * (0.071 * awake)
        wyvernScale(head + b * 0.37, tip, a * 0.49, b * 0.57, view, navy, glint)
      }
      if i == 0 {
        // Broad brow, tapered muzzle, two swept horns and flared gill
        // plates. All turn with the actual inclined tangent of the neck.
        let jaw = head + along * (0.31 * awake) - b * 0.19
        let gape = 0.44 + 0.83 * wyvernArc(t, 111, 145) + 0.17 * sin(t * 0.21)
        wyvernScale(head - along * (0.08 * awake), jaw, a * 1.45, b * 1.28, view, navy, scale)
        wyvernScale(head - b * 0.71, jaw - b * gape, a * 0.97, b * 0.48, view, gold, pearl)
        for s: Float in [-side, side] {
          let cheek = head + a * s
          let horn = cheek + b * 0.59
          let tip = horn + a * (s * 0.93) + b * 1.53 - along * (0.21 * awake)
          wyvernScale(horn, tip, a * 0.37, b * 0.54, view, gold, pearl)
          let fin = cheek + a * (s * 1.27) - along * (0.17 * awake)
          wyvernScale(cheek, fin, b * 0.65, a * 0.44, view, navy, crest)
          let eye = cheek + a * (0.17 * s) + b * 0.43 + along * (0.046 * awake)
          let brow = eye + along * (0.11 * awake) - b * 0.31
          wyvernScale(eye, brow, b * 0.41, a * 0.33, view, navy, navy)
          wyvernScale(eye + a * (0.15 * s), brow, b * 0.19, a * 0.28, view, gold, pearl)
        }
      }
    }

    if i % 10 == 4 {
      // Level the clasps on the descent. Their last scales skim inward
      // over the turf, then lift together at the planted foot.
      let release = smooth(clock, 135, 162)
      let angle = 0.84 * (1 - awake) + 0.29 * sin(clock * 0.098)
      // Level the clasp as the scales leave, even on a steep tail.
      // Keep the slower drift of its centre independent of the roll.
      let up = V(0, 1, 0)
      let roll = smooth(clock, 135, 150)
      let tangent = roll > 0 ? normalize(along + (cross(out, up) - along) * roll) : along
      let crown = roll > 0 ? normalize(top + (up - top) * roll) : top
      let span = out * cos(angle) + tangent * sin(angle)
      let normal = tangent * cos(angle) - out * sin(angle)
      let flash = 0.5 + 0.5 * cos(0.20944 * (t - 9) - 6 * f)
      let radius = (0.093 + 0.039 * flash + 0.018 * awake) * bright
      let center = head + up * (0.18 * sin(.pi * release))
      let tilt = roll * (.pi / 2)
      let y = crown * cos(tilt) + normal * sin(tilt)
      let z = normal * cos(tilt) - crown * sin(tilt)
      danceLink(center, span, y, z, view, radius, navy, scale, pearl)
      let inward = normalize(V(floor.x - center.x, 0, floor.z - center.z))
      for k: Float in [-1, 0, 1] {
        let u = (clock - 155 - abs(k) * 2) / 21
        guard u > 0, u < 1 else { continue }
        let open = 4 * u * (1 - u)
        let p = center + inward * (0.39 * u) + up * (0.29 * u * u) + tangent * (k * 0.12 * open)
        let shaft = (inward + up * (1.6 * u)) * ((0.13 - abs(k) * 0.05) * open)
        wyvernScale(
          p - shaft, p + shaft, tangent * (0.049 * open), up * (0.043 * open), view, scale, pearl)
      }
    }
  }

  // A hollow torus with a diamond section. The inner bevel goes dark
  // on the near rim, and catches the travelling light on the far rim.
  private mutating func danceLink(
    _ center: V, _ x: V, _ y: V, _ z: V, _ view: V, _ radius: Float,
    _ dark: C, _ hue: C, _ pearl: C
  ) {
    let normal = dot(view, z) > 0 ? z : -z
    let depth = normal * (0.23 * radius)
    var a = x * radius
    for i in 1...16 {
      let angle = Float(i) * (.pi / 8)
      let b = (x * cos(angle) + y * sin(angle)) * radius
      let face = dot(a + b, view)
      let hot = smooth((a.y + b.y) / radius, 0.49, 1.95)
      let edge = hue + (pearl - hue) * hot
      let p = center + a
      let q = center + b
      let r = a * 0.24, s = b * 0.24
      if face > 0 {
        quad(p - depth, q - depth, q + s, p + r, dark, hue)
      } else {
        quad(p - depth, q - depth, q - s, p - r, dark, hue)
      }
      quad(p - r, q - s, q + depth, p + depth, dark, edge)
      quad(p + depth, q + depth, q + s, p + r, pearl, hue)
      a = b
    }
  }
}
