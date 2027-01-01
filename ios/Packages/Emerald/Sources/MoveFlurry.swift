import simd

// Stage coordinates for both performers: x toward the near sideline, y down
// the attack lane. Mirror turns and banks with the attacking side. Sample the
// same motion for the live pose, the contact socket and the trailing wake.
private struct Flurry {
  let cutter: Bool
  let side, age, set, delay, time: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "fury cutter": cutter = true
    case "pursuit": cutter = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    set = smooth(age, 32, cutter ? 69 : 81) * (1 - smooth(beat.age, 211, 262))
    // An early HP change buys up to three more ticks of approach. Zero is
    // the physical collision. With no write, stay on the announcement pose.
    delay = (cutter ? 6 : 7) + 3 * (1 - set)
    time = (beat.missed ? 0 : max(0, beat.impact)) - delay
  }

  private func bound(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  // Grovyle's outer toe is at (.45, 0, .46), the inner claw farther
  // forward. Field expands both horizontal axes before banking the body.
  private func toeLift(_ p: Pose) -> Float {
    let lean = abs(sin(p.action.z)) * cos(p.tilt)
    let pitch = sin(p.tilt)
    let low = max(0.45 * lean + 0.46 * pitch, 0.27 * lean + 0.56 * pitch)
    return max(0, low) * (1 + 0.31 * p.action.x)
  }

  func attacker(_ t: Float) -> Pose {
    let close = smooth(t, -delay, 0)
    let ready = set * (1 - close)
    let gather = smooth(age, 5, 29) * (1 - smooth(age, 33, 52)) * (1 - close)
    let land = smooth(t, 16, 21) * (1 - smooth(t, 21, 27))
    var p = Pose(position: .zero, yaw: 0)
    if cutter {
      // Raise the outside wrist on the step. The hip leads the cut, then
      // the shoulder rolls over the planted toe as the hook finds the turf.
      let cock = smooth(age, 12, 56) * (1 - smooth(age, 211, 262)) * (1 - close)
      let turn = smooth(t, 0, 4.5)
      let cut = close * (1 - smooth(t, 6, 20))
      let follow = turn * (1 - smooth(t, 6, 17))
      let hop = bound(t, 6, 20)
      let wind = smooth(age, 86, 182) * ready
      let recoil: Float = side < 0 ? hop : 0
      let stride = bound(age, 32, 69) * (1 - close)
      p.position.y = 0.70 * ready - 0.12 * wind - 0.12 * gather + 0.93 * cut + 0.18 * follow
      p.position.x = -0.17 * ready - 0.08 * cut - 0.13 * follow + 0.16 * hop - 0.48 * recoil
      p.yaw = -0.37 * cock - 0.16 * wind + 0.39 * cut + 0.32 * follow - 0.18 * hop
      p.yaw -= 0.25 * recoil
      p.tilt = 0.13 * gather - 0.08 * cock + 0.15 * cut + 0.12 * follow - 0.13 * hop
      p.action.x =
        0.20 * gather + 0.064 * ready + 0.08 * wind + 0.10 * cut + 0.095 * follow + 0.17 * land
      p.action.y = 0.71 * cock + 0.31 * cut
      p.action.z = -0.21 * cock + 0.11 * cut + 0.13 * follow - 0.09 * hop
      p.lift = 0.19 * stride + 0.10 * bound(t, -delay, 0) + 0.24 * hop
    } else {
      // Creep across the escape line in two low steps. Plant between
      // them, then turn in from outside the escaping shoulder.
      let second = smooth(age, 101, 164) * ready
      let coil = smooth(age, 164, 199) * ready
      let step = bound(age, 101, 164) * ready
      let first = bound(age, 32, 81) * (1 - close)
      let drive = close * (1 - smooth(t, 5, 21))
      let brake = smooth(t, 0, 4) * (1 - smooth(t, 5, 12))
      let dash = bound(t, -delay, 0)
      let back = bound(t, 5, 21)
      // Leave room for the far actor's trailing body on the turn.
      let outside: Float = side > 0 ? 1 : 0.72
      let crossStep: Float = side > 0 ? 0.88 : 0.44
      let arc = outside * (0.49 * dash + 0.16 * step)
      p.position.y = 0.45 * ready - 0.16 * gather + 0.35 * second - 0.09 * coil
      p.position.y += 1.67 * drive + 0.14 * brake - 0.11 * dash
      p.position.x = -0.54 * ready + crossStep * second + arc + 0.41 * drive
      p.position.x -= 0.14 * brake + (side < 0 ? 0.54 : 0.12) * back
      p.yaw = 0.31 * first - 0.44 * ready + (crossStep - 0.40) * 0.5 * second - 0.19 * step
      p.yaw += 0.26 * drive + 0.21 * brake - 0.31 * dash - 0.35 * back
      p.tilt = 0.18 * gather + 0.13 * ready + 0.08 * coil + 0.27 * drive
      p.tilt -= 0.11 * brake + 0.19 * back
      p.action.x = 0.22 * gather + 0.15 * ready + 0.12 * coil + 0.12 * drive
      p.action.x += 0.16 * brake + 0.21 * land - 0.08 * step
      p.action.y = 0.28 * first + 0.31 * step + 0.55 * dash
      p.action.z = -0.12 * first + 0.13 * ready - 0.22 * step - 0.20 * drive + 0.12 * back
      p.lift = 0.09 * first + 0.077 * step + 0.085 * dash + 0.22 * back
    }
    p.lift += toeLift(p)
    return p
  }

  func defender(_ t: Float) -> Pose {
    let shock = smooth(t, 0, 2) * (1 - smooth(t, 3, 8))
    let stop = smooth(t, 8, 13) * (1 - smooth(t, 14, 20))
    let hop = bound(t, 14, 25)
    let u = min(1, max(0, t / (cutter ? 10 : 12)))
    let skid = u * (2 - u) - smooth(t, 14, 25)
    var p = Pose(position: .zero, yaw: 0)
    if cutter {
      // The shoulder folds under the edge before the rear leg gives.
      let buckle = smooth(t, 0, 4) * (1 - smooth(t, 4, 10))
      let twist = smooth(t, 0, 5) * (1 - smooth(t, 8, 19))
      p.position = V2(-0.24 * skid, 0.35 * skid)
      p.yaw = -0.58 * twist + 0.16 * stop
      p.tilt = 0.21 * buckle - 0.16 * twist + 0.13 * stop
      p.lift = 0.069 * buckle + 0.13 * bound(t, 4, 12) + 0.052 * stop + 0.11 * hop
      p.action.x = 0.075 * set * (1 - smooth(t, 0, 4)) + 0.24 * buckle + 0.15 * stop
      p.action.z = -0.16 * twist + 0.064 * stop
    } else {
      // A step out of line gives Pursuit something to intercept. Freeze
      // the step at the HP edge, then finish the pivot before the hit.
      let step = smooth(age, 18, 65) * (1 - smooth(age, 211, 262))
      let catchUp = smooth(t, -delay, 0)
      let slip = step * (1 - catchUp) + catchUp * (1 - smooth(t, 1, 12))
      let air = bound(t, 0, 12)
      let stagger = smooth(t, 0, 5) * (1 - smooth(t, 9, 18))
      p.position = V2(0.30 * slip + 0.32 * skid, 0.17 * slip + 0.67 * skid)
      p.yaw = 0.65 * slip + 0.43 * stagger - 0.17 * stop
      p.tilt = 0.11 * slip - 0.37 * air + 0.17 * stop
      p.lift = 0.12 * bound(age, 18, 65) * (1 - catchUp) + 0.047 * slip
      p.lift += 0.28 * air + 0.071 * stop + 0.13 * hop
      p.action.x = 0.08 * slip + 0.19 * shock + 0.22 * stop
      p.action.z = 0.15 * stagger - 0.095 * stop
    }
    // A hard bank can push a planted forefoot through the turf during
    // the catch. Let it take the weight until the return hop clears it.
    p.lift = max(p.lift, toeLift(p))
    p.flash = (cutter ? 0.31 : 0.42) * shock
    return p
  }
}

extension BattleBeat {
  func poseFlurry(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Flurry(self) else { return false }
    if missed && !casting { return true }  // BattleBeat.apply owns the dodge.
    let motion = casting ? f.attacker(f.time) : f.defender(f.time)
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * motion.position.y + near * motion.position.x
    p.lift += motion.lift
    p.tilt += motion.tilt
    p.yaw += motion.yaw * side
    p.action += motion.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += motion.flash
    if !casting && knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  mutating func drawFlurry(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Flurry(beat) else { return false }
    guard !beat.missed, f.time < 27 else { return true }
    let t = f.time
    let up = V(0, 1, 0)
    let near = cross(axis, up) * f.side
    // BattleInk gives us world(victim, [0, .52, 0]). Sample that socket
    // at the instant of collision, including Pursuit's interrupted sidestep.
    func socket(_ p: Pose) -> V {
      let facing = near * sin(p.yaw) - axis * cos(p.yaw)
      let chest = facing * (0.52 * sin(p.tilt)) + up * (p.lift + 0.52 * cos(p.tilt))
      return axis * p.position.y + near * p.position.x + chest
    }
    let center = target - socket(f.defender(t)) + socket(f.defender(0))
    let tint = f.cutter ? C(0.65, 1, 0.075, 1) : C(0.95, 0.074, 0.31, 1)
    let hit = center - axis * (f.cutter ? 0.41 : 0.34) + near * (f.cutter ? 0.25 : 0.04)
      + up * (f.cutter ? 0.14 : 0.28)
    if t >= 0 {
      let impulse = f.cutter ? axis * 0.58 - up - near * 0.64 : axis + up * 0.28 + near * 0.42
      illuminate(
        Impact(source: C(hit, t + 1), impulse: C(normalize(impulse), f.cutter ? 0.88 : 1.1),
               tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    if f.cutter {
      sickle(f, root, hit, axis, near, view)
    } else {
      intercept(f, root, hit, axis, near, view)
    }
    return true
  }

  // Ink tests the actors' depth but doesn't write its own. Draw the outward
  // faces of each folded section, including a single triangle at a point.
  private struct Fold {
    let back, ridge, edge, keel: V
    init(_ center: V, _ width: V, _ depth: V, tooth: Float = 1) {
      back = center - width * tooth
      ridge = center + depth
      edge = center + width
      keel = center - depth
    }
  }

  private mutating func joinFold(
    _ a: Fold, _ b: Fold, _ view: V, _ back: C, _ ridge: C, _ edge: C
  ) {
    let center = (a.ridge + a.keel + b.ridge + b.keel) * 0.25
    func face(_ p: V, _ q: V, _ r: V, _ s: V, _ lo: C, _ hi: C) {
      let normal = cross(r - p, s - q)
      let outward = (p + q + r + s) * 0.25 - center
      guard dot(normal, view) * dot(normal, outward) > 0 else { return }
      let n = normalize(normal) * (dot(normal, view) < 0 ? -1 : 1)
      let sun = max(0, dot(n, normalize(V(9, 19, -10))))
      let light = C(V(repeating: 0.69 + 0.31 * sun), 1)
      let x = Vertex(position: p, color: lo * light)
      let z = Vertex(position: r, color: hi * light)
      if q != r {
        vertices.append(x)
        vertices.append(Vertex(position: q, color: x.color))
        vertices.append(z)
      }
      if s != p {
        vertices.append(z)
        vertices.append(Vertex(position: s, color: z.color))
        vertices.append(x)
      }
    }
    face(a.back, b.back, b.ridge, a.ridge, back, ridge)
    face(a.back, b.back, b.keel, a.keel, back, ridge)
    face(a.ridge, b.ridge, b.edge, a.edge, ridge, edge)
    face(a.keel, b.keel, b.edge, a.edge, ridge, edge)
  }

  private mutating func sickle(_ f: Flurry, _ root: V, _ hit: V, _ axis: V, _ near: V, _ view: V) {
    let t = f.time
    let up = V(0, 1, 0)
    let load = smooth(f.age, 16, 46) * (1 - smooth(f.age, 211, 251))
    let lock = smooth(t, -f.delay, -3)
    let open = (load + (1 - load) * lock) * (1 - smooth(t, 5, 12))
    let press = smooth(f.age, 10, 30) * (1 - smooth(f.age, 32, 48)) * (1 - smooth(t, -f.delay, 0))
    if press > 0 {
      bend(-axis, C(root - axis * 0.06 + near * 0.23, 0.32 * press))
    }
    guard open > 0.001 || t >= 0 else { return }

    // The tip describes one continuous cut. The point halfway through
    // the stroke is the flash, and the last point starts the grass wake.
    // Reach farther over the guard on the reverse angle so the high
    // edge clears the attacker's profile before it turns down.
    let top = hit - axis * (f.side > 0 ? 0.61 : 0.43) + up * 0.93 + near * 0.29
    let exit = V(hit.x, 0.054, hit.z) + axis * 0.22 - near * 0.44
    // Match velocity across contact. Flatten the last inch of the
    // downswing into a skid tangent to the row of stems.
    let sweep = axis * 0.11 - near * 0.24 - up * (hit.y - exit.y)
    func path(_ u: Float) -> V {
      let v = 2 * u - 1
      let end = v < 0 ? top : exit
      return hit + sweep * (2 * v * (1 - abs(v))) + (end - hit) * (v * v)
    }
    let head = smooth(t, -5, 5)
    let tail = smooth(t, 1, 15)
    if head - tail > 0.002 {
      // The outer rim hangs for a beat as the heavier spine folds away.
      var previous = Fold(path(tail), .zero, .zero)
      let fade = 1 - tail
      for i in 1...24 {
        let k = Float(i) / 24
        let u = tail + (head - tail) * k
        let tangent = path(u + 0.005) - path(u - 0.005)
        let radial = normalize(cross(near, tangent)) * f.side
        let clearance = smooth(path(u).y, 0.054, 0.31)
        let w = 0.19 * (head - tail) * 4 * k * (1 - k) * clearance
        let next = Fold(path(u) - radial * w, radial * w, near * (w * 0.46))
        joinFold(previous, next, view, C(0.035, 0.35, 0.15, 0.15 * fade),
                 C(0.69, 1, 0.09, 0.77 * fade), C(1, 1, 0.86, fade))
        previous = next
      }
    }
    if open > 0.001 {
      // L/R_Hand bind pivot of the dex Grovyle. Match Field's unskinned
      // compression, bank, pitch and yaw, in that order, on the near arm.
      let p = f.attacker(t)
      let swell = 1 + 0.31 * p.action.x
      let x = 0.646 * swell
      let y = 0.89 * (1 - p.action.x)
      let z = 0.358 * swell
      let bank = p.action.z
      let out = x * cos(bank) + y * sin(bank)
      let high = y * cos(bank) - x * sin(bank)
      let along = z * cos(p.tilt) + high * sin(p.tilt)
      let arm = near * cos(p.yaw) + axis * sin(p.yaw)
      let face = axis * cos(p.yaw) - near * sin(p.yaw)
      let wrist = root + arm * out + face * along + up * (high * cos(p.tilt) - z * sin(p.tilt))
      let draw = smooth(f.age, 78, 186)
      let pick = wrist + axis * (0.62 + 0.13 * draw) + up * (0.72 * draw - 0.23) + near * 0.12
      let tip = pick + (path(head) - pick) * lock
      let span = (tip - wrist) * open
      // Rotate the bevel with the chord. Roll the point back up once
      // the tip skims the ground instead of pinning it as the wrist leaves.
      let skim = smooth(t, 5, 11)
      let chord = span + (axis * 0.31 + up * 0.34 - near * 0.56) * (skim * open)
      let normal = normalize(cross(near, chord)) * f.side
      let arc = normal * min(0.19 * open, length(chord) * 0.24)
      var last = Fold(wrist, .zero, .zero)
      for i in 1...32 {
        let u = Float(i) / 32
        let curve = 4 * u * (1 - u)
        var point = wrist + chord * u + arc * curve
        point.y = max(0.045, point.y)
        let tangent = normalize(chord + arc * (4 - 8 * u))
        let edge = normalize(cross(near, tangent)) * f.side
        let depth = cross(tangent, edge)
        let size = min(0.099 * curve * open, max(0, point.y - 0.032) * 0.55)
        // Three teeth on the inside of the hook catch the passing glint.
        let tooth: Float = (i == 8 || i == 14 || i == 20) ? 1.65 : 0.82
        let next = Fold(point, edge * size, depth * (0.48 * size), tooth: tooth)
        let gleam = max(0, 1 - abs(0.19 + 0.22 * draw + 0.61 * smooth(t, -5, 2) - u) * 6)
        let enamel = C(0.27 + 0.65 * gleam, 0.81 + 0.19 * gleam, 0.045 + 0.43 * gleam, open)
        joinFold(last, next, view, C(0.012, 0.105, 0.072, open), enamel, C(1, 1, 0.68, open))
        last = next
      }
    }
    if t >= 0 {
      harvest(t, hit, exit, axis, near, view)
    }
  }

  // First the hard yellow flecks from the serrations, then a line of
  // severed, folded grass blades launched by the tip passing each stem.
  private mutating func harvest(_ t: Float, _ hit: V, _ exit: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let dir = normalize(axis * 0.55 - near)
    let across = normalize(near * 0.55 + axis)
    func stem(_ u: Float) -> V { exit + dir * (0.84 * u * (2 - u)) }
    let age = t - 5
    if age > 0 {
      let load = smooth(age, 0, 2) * (1 - smooth(age, 8, 16))
      bend(dir, C(stem(min(1, age / 9)), 0.77 * load))
    }
    for i in 0..<31 {
      let k = Float(i)
      let seed = abs(sin(k * 3.79))
      let leaf = i >= 13
      let start = leaf ? 5 + 7 * seed : 0.14 * k
      let u = (t - start) / (leaf ? 11 + 4 * seed : 9 + 6 * seed)
      guard u > 0 && u < 1 else { continue }
      let v = u * (2 - u)
      let fan = cos(k * 2.4)
      let turn = sin(k * 2.4)
      let roll = k + u * (leaf ? 6 : 2)
      let scale = smooth(u, 0, 0.12) * (1 - smooth(u, 0.56, 1))
      let p, stemAxis, crossAxis: V
      if leaf {
        let lift = 4 * u * (1 - u) * (0.21 + 0.41 * abs(turn))
        let flick = i.isMultiple(of: 2) ? 0.27 * u : -(0.69 + 0.61 * seed) * v
        p = stem(seed * 7 / 9) + across * (fan * (0.095 + 0.65 * v)) + dir * flick + up * lift
        stemAxis = (up * cos(roll) + across * sin(roll)) * (0.11 * scale)
        crossAxis = dir * (0.039 * scale)
      } else {
        let acrossCut = axis * fan + up * turn
        let ray = acrossCut * (0.51 + 0.37 * seed) + near * (0.42 * sin(k * 4.41) - 0.19)
        p = hit + ray * v - up * (0.37 * u * u)
        guard p.y > 0.04 else { continue }
        let size = scale * smooth(p.y, 0.04, 0.21)
        stemAxis = (ray * (1 - u) - up * (0.37 * u)) * (0.23 * size)
        crossAxis = (up * fan - axis * turn) * (0.027 * size)
      }
      let rib = cross(stemAxis, crossAxis) * (leaf ? 7 : 4)
      let tip = Fold(p + stemAxis, .zero, .zero)
      let waist = Fold(p, crossAxis, rib)
      let base = Fold(p - stemAxis * (leaf ? 0.64 : 1.27), .zero, .zero)
      let shade = leaf ? C(0.034, 0.21, 0.021, 1) : C(0.91, 0.36, 0.008, 1)
      let color = leaf ? C(0.24, 0.57 + 0.20 * sin(roll), 0.042, 1) : C(1, 0.88, 0.07, 1)
      let gleam = leaf ? C(0.78, 0.96, 0.17, 1) : C(1, 1, 0.91, 1)
      joinFold(base, waist, view, shade, color, gleam)
      joinFold(waist, tip, view, shade, color, gleam)
    }
  }

  private mutating func intercept(
    _ f: Flurry, _ root: V, _ hit: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = f.time
    let up = V(0, 1, 0)
    let chase = smooth(t, -f.delay, 0)
    let stalk = smooth(f.age, 13, 49) * (1 - smooth(f.age, 212, 257))
    let power = stalk + (1 - stalk) * chase
    let load = smooth(f.age, 12, 32) * (1 - smooth(f.age, 35, 53)) * (1 - chase)
    let skid = smooth(t, 8, 12) * (1 - smooth(t, 13, 21))
    let run = smooth(t, -f.delay, -1) * (1 - smooth(t, 0, 8))
    let dir = normalize(axis + near * 0.42)
    let ground = V(hit.x, 0.083, hit.z)
    if t < 0 {
      let bank = normalize(axis + near * (0.91 - 1.72 * chase))
      let toe = root + bank * 0.28
      let front = toe + (ground - toe) * smooth(t, -4, 0)
      bend(bank, C(front, 0.31 * load + 0.66 * run))
    } else {
      let rush = smooth(t, 0, 11)
      let trail = ground + dir * (1.44 * rush)
      let feet = ground + dir * 0.85
      bend(dir, C(trail, 0.66 * run), C(feet, 0.48 * skid))
    }
    guard power > 0.001 else { return }

    // Three angular folds of shadow. The low pair splits around the feet.
    // The last one rolls up the near arm and closes to a point at the
    // defender's shoulder. Sample the actual curve behind the lunging root.
    let live = f.attacker(t)
    let base = root - axis * live.position.y - near * live.position.x - up * live.lift
    let furl = smooth(t, -f.delay, -2)
    let release = smooth(t, 0, 9)
    let elapsed = min(0, t) + f.delay
    let shoulder = root + near * 0.37 + axis * 0.33 + up * 0.54
    let point = shoulder + (hit - shoulder) * (chase * chase)
    for i in -1...1 {
      let arm = i == 1
      let lane = Float(i)
      let collapse = smooth(t, arm ? 0 : 1, arm ? 6 : 9)
      let weight = power * (1 - collapse)
      guard weight > 0.001 else { continue }
      let ripple = sin(0.049 * f.age - 1.7 * lane) * (1 - chase)
      let reach = (0.32 + 0.075 * ripple) * power * (1 - 0.84 * furl)
      let spread = (0.16 + 0.11 * furl) * power
      let nose = point + dir * (0.36 * collapse)
      var previous: Fold?
      for j in 0...16 {
        let u = Float(j) / 16
        let s = collapse + u * (1 - collapse)
        // Let the tail stay at the planted foot through contact. Reel
        // it along the same arc only after the shoulder breaks through.
        let sample = f.attacker(-f.delay + elapsed * s)
        let track = base + axis * sample.position.y + near * sample.position.x
        let length = reach * (1 - s) * (1.21 + 0.22 * lane)
        let hook = sin(.pi * s) * (0.09 - 0.04 * lane)
        let heel = track - axis * length + near * (lane * (spread + hook))
        let lift = (0.21 + 0.071 * lane) * (1 - s) + 0.14 * s
        let floor = heel + up * (0.034 + lift * power + 0.25 * sample.lift)
        let dart =
          floor + axis * (0.47 * s * power) - near * (0.12 * s * furl)
          + dir * (0.34 * release)
        let crest = up * ((0.15 + ripple * 0.079) * sin(.pi * s) * weight)
        let center = arm ? floor + (nose - floor) * (s * s * s) + crest : dart
        // A sharp shoulder, a notch, then a long swept cutting edge.
        let taper = min(2 * u, (1 - u) * 1.7)
        let barb: Float = j == 6 ? 1.68 : j == 7 ? 0.71 : 1
        let size = weight * taper * (arm ? 0.17 : 0.09) * (0.58 + 0.42 * furl)
        let lean = 0.72 * lane - 0.61 * furl + 0.93 * s
        let lateral = normalize(near + axis * ((2 * s - 1) * 0.83 * furl))
        let width = (up * cos(lean) + lateral * sin(lean)) * size
        let depth = (lateral * cos(lean) - up * sin(lean)) * (size * 0.67)
        let next = Fold(center, width * barb, depth)
        if let previous {
          let hot = max(0, 1 - abs(u - 0.27 - 0.62 * chase - 0.14 * ripple) * 5)
          let black = C(0.007, 0.004, 0.024, weight)
          let plum = C(0.028 + 0.076 * hot, 0.009, 0.094 + 0.17 * hot, weight)
          let rim = C(0.24 + 0.76 * hot, 0.012 + 0.091 * hot, 0.24 + 0.21 * hot, weight)
          joinFold(previous, next, view, black, plum, rim)
        }
        previous = next
      }
    }
    if t >= 0 { splinterShadow(t, hit, dir, near, view) }
  }

  // Break the dark shell into swept, ruby-lined scales. Each one turns
  // edge-on, then skips once on the turf with its angular velocity reversed.
  private mutating func splinterShadow(
    _ t: Float, _ hit: V, _ dir: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let across = normalize(near - dir * dot(dir, near))
    for i in 0..<16 {
      let k = Float(i)
      let a = k * 2.4
      let seed = abs(sin(3.73 * k))
      let age = t - 0.17 * k
      let speed = 0.018 + 0.072 * sin(a)
      let fall: Float = 0.008
      let floor: Float = 0.092
      let land = (speed + sqrt(speed * speed + 4 * fall * (hit.y - floor))) / (2 * fall)
      let bounce = max(0, age - land)
      guard age > 0 && bounce < 6 else { continue }
      let drift = dir * (0.078 + 0.069 * cos(k * 4.7)) + across * (0.086 * cos(a))
      let height = bounce > 0 ? floor + fall * bounce * (6 - bounce)
        : hit.y + age * (speed - fall * age)
      let distance = min(age, land) + 0.42 * bounce
      let p = hit + drift * (distance * (1 - 0.021 * distance)) + up * (height - hit.y)
      let turn = k + (age - 2 * bounce) * (0.16 + 0.28 * seed)
      let long = dir * cos(turn) + up * sin(turn)
      let flat = up * cos(turn) - dir * sin(turn)
      let roll = a + 0.39 * age
      let wing = flat * cos(roll) + across * sin(roll)
      let normal = cross(long, wing)
      let fade = smooth(age, 0, 1.6) * (1 - smooth(bounce, 1, 6))
      let size = min(height * 0.72, (0.086 + 0.13 * seed) * (1 - smooth(age, 3, 23) * 0.63)) * fade
      let blade = long * size
      let spur = wing * size
      let heel = Fold(p - blade, .zero, .zero)
      let ridge = Fold(p + spur * 0.21, spur * 0.34, normal * (0.23 * size))
      let hook = Fold(p + blade * 0.46, spur * 0.24, normal * (0.18 * size), tooth: 1.65)
      let point = Fold(p + blade * 0.92 - spur * 0.36, .zero, .zero)
      let flash = powf(abs(dot(view, normal)), 9)
      let dark = C(0.015, 0.004, 0.047, fade)
      let vein = C(0.32 + 0.6 * flash, 0.017, 0.21 + 0.24 * flash, fade)
      let glint = C(1, 0.14 + 0.78 * flash, 0.29 + 0.49 * flash, fade)
      joinFold(heel, ridge, view, dark, vein, glint)
      joinFold(ridge, hook, view, dark, vein, glint)
      joinFold(hook, point, view, dark, vein, glint)
    }
  }
}
