import simd

// Stage in the actor's own +Z heading. The same motion supplies the two
// sockets and the foot marks, even if the first draw skips the hit frame.
private struct SteamCue {
  let spin: Bool
  let clock: MoveTimeline
  let side: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "flamethrower": spin = false
    case "fire spin": spin = true
    default: return nil
    }
    clock = beat.missed ? MoveTimeline(age: beat.age, hit: -1) : beat.timeline
    side = beat.side
    knockout = beat.knockout && !beat.missed
  }

  var h: Float { clock.hit }
  var t: Float { clock.age + max(0, h) }
  var strike: Float { spin ? 5 : 4 }
  var close: Float { smooth(h, 0, strike) }
  var sustain: Float { 1 - smooth(clock.age, 222, 263) }
  var hold: Float { sustain * (1 - close) }

  // Three unequal surges along the sustained jet. Sample further down
  // the column with a delay so the throat always moves before the flame.
  func pressure(_ age: Float) -> Float {
    let first = smooth(age, 51, 64) - smooth(age, 66, 88)
    let second = smooth(age, 90, 109) - smooth(age, 113, 136)
    let last = smooth(age, 143, 158) - smooth(age, 164, 187)
    return first + 0.74 * second + last
  }

  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let release = clock.envelope(.hit, 0, strike, 7, 16)
    if spin {
      // Show the far cheek, drop low, then let the trailing foot cross
      // beneath the body. Each orbit winds the shoulders a little tighter.
      let wind = clock.envelope(.announce, 3, 36, 39, 58) * hold
      let turn = clock.envelope(.announce, 39, 56, 59, 84) * hold
      let plant = clock.envelope(.announce, 51, 63, 67, 79) * hold
      let bind = smooth(clock.age, 60, 88) * hold
      let pull = sin((t - 78) * 0.149) * bind
      let step = clock.envelope(.hit, 6, 13, 14, 23)
      let land = clock.envelope(.hit, 17, 23, 25, 35)
      let sweep = -0.59 * wind + 0.54 * turn + 0.14 * pull - 0.34 * release
      p.yaw = side * (sweep + 0.22 * step)
      p.position.x = side * (-0.12 * wind + 0.19 * turn + 0.08 * bind - 0.12 * step)
      p.position.y = -0.12 * wind + 0.17 * turn + 0.09 * bind + 0.04 * pull
      p.position.y += 0.18 * release - 0.065 * step
      p.tilt = -0.12 * wind + 0.21 * turn + 0.052 * bind - 0.048 * pull
      p.tilt += 0.17 * release - 0.18 * step + 0.095 * land
      p.action.x = 0.14 * wind + 0.19 * plant + 0.06 * bind + 0.18 * release + 0.16 * land
      p.action.y = 0.53 * turn + 0.54 * step
      p.action.z = side * (0.16 * wind - 0.20 * turn - 0.08 * pull + 0.16 * release - 0.13 * step)
      let pivot = min(1, max(0, clock.phase(.announce, 38, 24)))
      p.lift = 0.48 * pivot * (1 - pivot) * hold + 0.13 * step
      p.flash = 0.16 * turn + 0.06 * bind + 0.21 * release
    } else {
      // Squat, draw a breath, punch the bill forward. The feet hold for
      // the first few ticks of each pulse before sliding under the thrust.
      let squat = clock.envelope(.announce, 3, 24, 27, 42) * hold
      let fill = clock.envelope(.announce, 22, 46, 49, 61) * hold
      let exhale = smooth(clock.age, 49, 61) * hold
      let load = pressure(t) * hold
      let slip = pressure(t - 8) * hold
      let buzz = sin(t * 0.91) * exhale
      let brake = clock.envelope(.hit, 5, 14, 18, 30)
      let hop = clock.envelope(.hit, 18, 23, 24, 30)
      let settle = clock.envelope(.hit, 26, 30, 31, 37)
      p.position.y = -0.075 * squat - 0.14 * fill + 0.095 * exhale + 0.084 * load
      p.position.y += -0.16 * slip + 0.19 * release - 0.24 * brake
      p.tilt = 0.19 * squat - 0.23 * fill + 0.071 * exhale + 0.094 * load - 0.128 * slip
      p.tilt += 0.17 * release - 0.21 * brake + 0.12 * settle + 0.014 * buzz
      p.yaw = side * (0.19 * squat - 0.11 * fill + 0.034 * slip - 0.13 * hop)
      p.action.x = 0.22 * squat + 0.07 * exhale + 0.089 * load + 0.14 * release + 0.18 * settle
      p.action.y = 0.64 * fill + 0.42 * hop
      p.action.z = side * (-0.076 * fill + 0.038 * slip + 0.024 * buzz - 0.082 * brake)
      p.lift = 0.106 * hop
      p.flash = 0.086 * exhale + 0.097 * load + 0.025 * buzz + 0.25 * release
    }
    // Rock over the loaded pad. Only the excess is free flight.
    p.lift += 0.30 * abs(p.tilt) + 0.16 * abs(p.action.z)
    return p
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let home = knockout ? 0 : smooth(h, 23, 35)
    let step = 4 * home * (1 - home)
    let catchFoot = knockout ? 0 : clock.envelope(.hit, 31, 35, 35, 37)
    let brace = smooth(clock.age, 65, 103) * sustain * (1 - smooth(h, strike, strike + 2))
    p.action.x = 0.074 * brace
    if spin {
      // Low pull, counter-twist across the ribs, then the rising coil
      // lifts the near foot. Keep the hips inside the eye of the spiral.
      let trap = clock.envelope(.hit, strike, 7, 8, 13)
      let twist = clock.envelope(.hit, 9, 13, 14, 19)
      let turn = min(1, max(0, clock.phase(.hit, 13, 10)))
      let heave = 4 * turn * (1 - turn)
      let land = clock.envelope(.hit, 20, 23, 24, 30)
      let slip = smooth(h, strike, 13) * (1 - home)
      let swing = trap - 1.24 * twist + 1.32 * heave
      p.position.x = side * (0.094 * swing + 0.06 * slip)
      p.position.y = 0.09 * trap - 0.18 * slip - 0.13 * heave
      p.yaw = side * (0.38 * swing - 0.15 * land + 0.11 * step)
      p.tilt = 0.17 * trap - 0.09 * twist - 0.24 * heave + 0.16 * land
      p.action.z = side * (-0.16 * swing + 0.086 * step)
      p.action.x += 0.15 * trap + 0.13 * twist + 0.21 * land
      p.lift = 0.244 * heave + 0.065 * twist
      p.flash = 0.27 * trap + 0.32 * twist + 0.39 * heave
    } else {
      // The continuous blast first folds the chest, then pries the
      // front foot loose. Drag the heel a few ticks beyond touchdown.
      let fold = clock.envelope(.hit, strike, 6, 7, 11)
      let drive = clock.envelope(.hit, 6, 11, 14, 21)
      let air = min(1, max(0, clock.phase(.hit, 7, 12)))
      let land = clock.envelope(.hit, 16, 19, 21, 27)
      let skid = 0.11 * smooth(h, strike, 8) + 0.41 * air * (2 - air) + 0.085 * smooth(h, 15, 23)
      p.position.y = -skid * (1 - home)
      p.position.x = side * (0.067 * drive - 0.042 * step)
      p.yaw = side * (0.14 * fold - 0.23 * drive + 0.14 * land)
      p.tilt = 0.085 * fold - 0.33 * drive + 0.15 * land
      p.action.z = side * (0.096 * drive - 0.095 * land)
      p.action.x += 0.235 * fold + 0.19 * land
      p.lift = 0.56 * air * (1 - air)
      p.flash = 0.44 * fold + 0.24 * drive
    }
    p.tilt += 0.09 * catchFoot - 0.09 * step
    p.action.x += 0.13 * catchFoot
    p.lift += 0.32 * abs(p.tilt) + 0.21 * abs(p.action.z) + 0.084 * step
    if knockout {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseSteam(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = SteamCue(self) else { return false }
    if !casting && missed { return true }
    let delta = casting ? cue.caster() : cue.receiver()
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.lift += delta.lift
    p.tilt += delta.tilt
    p.yaw += delta.yaw
    p.action += delta.action
    p.flash += delta.flash
    p.scale *= delta.scale
    return true
  }
}

// Ink tests against field depth but doesn't write it. Order individual
// facets, since a single turn can pass both behind and in front of a limb.
private struct SteamFire {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  private struct Face {
    let a, b, c: Int
    let depth: Float
  }

  let view: V
  private var skin = [Vertex]()
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    skin.reserveCapacity(1800)
    faces.reserveCapacity(1800)
  }

  private mutating func face(_ i: Int, _ j: Int, _ k: Int) {
    let a = skin[i].position
    let b = skin[j].position
    let c = skin[k].position
    guard dot(cross(b - a, c - a), view) > 0 else { return }
    faces.append(Face(a: i, b: j, c: k, depth: dot(a + b + c, view)))
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(skin[f.a])
      ink.vertices.append(skin[f.b])
      ink.vertices.append(skin[f.c])
    }
  }

  private static let rim = (0..<10).map { j -> C in
    let a = Float(j) * (.pi / 5)
    return C(cos(a), sin(a), cos(3 * a), sin(3 * a))
  }

  // A closed, three-lobed skin. Carry the frame over the crest, advect
  // the hot seams up the folds and cool to garnet at glancing angles.
  mutating func sweep(
    _ steps: Int, across: V, phase: Float,
    _ section: (Float) -> (point: V, radius: Float, heat: Float)
  ) {
    var x = across
    var tangent = V(0, 1, 0)
    var row = section(0)
    var prior = row.point
    for i in 0...steps {
      let u = Float(i) / Float(steps)
      let next = i < steps ? section(Float(i + 1) / Float(steps)) : row
      let chord = next.point - prior
      if length_squared(chord) > 1e-9 { tangent = normalize(chord) }
      var y = cross(tangent, x)
      if length_squared(y) < 0.00001 {
        y = cross(tangent, abs(tangent.y) < 0.91 ? V(0, 1, 0) : V(1, 0, 0))
      }
      y = normalize(y)
      x = cross(y, tangent)
      let wave = phase - 9 * u
      let s = sin(wave)
      let c = cos(wave)
      let center = V(row.point.x, max(0.019, row.point.y), row.point.z)
      let width = i == 0 || i == steps ? 0 : min(row.radius, center.y - 0.015)
      let first = skin.count
      for r in Self.rim {
        let fold = r.z * c + r.w * s
        let radial = x * r.x + y * r.y
        let radius = min(width * (1 + 0.16 * fold), center.y - 0.015)
        let point = center + radial * radius
        let facing = smooth(dot(view, radial), -0.05, 0.96)
        let hot = row.heat * (0.21 + 0.79 * facing * facing + 0.14 * fold + 0.065 * s)
        let red = 0.43 + 0.57 * smooth(hot, 0, 0.29)
        let gold = smooth(hot, 0.19, 1.04)
        let lemon = 0.007 + 0.61 * smooth(hot, 0.87, 1.14)
        let color = C(red, 0.004 + 0.98 * gold * gold, lemon, 1)
        skin.append(Vertex(position: point, color: color))
      }
      if i > 0 {
        let n = Self.rim.count
        for j in 0..<n {
          let a = first + j
          let b = first + (j + 1) % n
          if i > 1 { face(a - n, b - n, b) }
          if i < steps { face(a - n, b, a) }
        }
      }
      prior = row.point
      row = next
    }
  }

  // A bulb of fresh fuel unwinds into a ragged hook. Both vectors are
  // displacements from the foot, so the tip can fold back past the belly.
  mutating func lick(
    _ foot: V, _ belly: V, _ tip: V, _ width: Float, _ phase: Float, _ heat: Float = 1
  ) {
    guard width > 0.003 else { return }
    let across = cross(belly, tip)
    let lateral = length_squared(across) > 1e-8 ? normalize(across) : V(1, 0, 0)
    sweep(8, across: lateral, phase: phase) { u in
      let kink = lateral * (width * u * sin(phase - u * 7))
      let spine = foot + belly * (2 * u * (1 - u)) + tip * (u * u) + kink
      let weight = 2.75 * sqrt(u) * (1 - u) * (1 + 0.13 * sin(phase - 11 * u))
      return (spine, width * weight, heat * (1.13 - 0.87 * u * u))
    }
  }

  // Splinters tumble on their velocity vectors. A blade has a folded
  // green underside, a coal leaves the fire gold and cools from the tail.
  mutating func chip(
    _ p: V, _ velocity: V, _ r: Float, _ turn: Float, _ cool: Float, grass: Bool = false
  ) {
    guard r > 0.001, length_squared(velocity) > 1e-9 else { return }
    let dir = normalize(velocity)
    let axis = abs(dir.y) < 0.94 ? V(0, 1, 0) : V(1, 0, 0)
    let x = normalize(cross(dir, axis))
    let w = (x * cos(turn) + cross(dir, x) * sin(turn)) * r
    let ridge = cross(dir, w) * (grass ? 0.32 : 0.72)
    let arm = dir * (r * (grass ? 2.56 : 2.8 - 1.46 * cool))
    let dark = grass ? C(0.061, 0.16, 0.008, 1) : C(0.56 - 0.51 * cool, 0.019, 0.006, 1)
    let ember = C(1 - 0.87 * cool * cool, 0.29 * (1 - cool), 0.006, 1)
    let edge = grass ? C(0.45, 0.64, 0.05, 1) : ember
    let light = grass ? C(1, 0.85, 0.18, 1) : C(1, 0.97 - 0.77 * cool, 0.41 * (1 - cool), 1)
    let i = skin.count
    skin.append(Vertex(position: p - arm, color: dark))
    skin.append(Vertex(position: p + arm, color: light))
    for v in [w, ridge, -w, -ridge] {
      skin.append(Vertex(position: p + v, color: dot(v, ridge) > 0 ? light : edge))
    }
    for j in 0..<4 {
      let a = i + 2 + j
      let b = i + 2 + (j + 1) % 4
      face(a, b, i + 1)
      face(b, a, i)
    }
  }
}

extension BattleInk {
  mutating func drawSteam(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = SteamCue(beat) else { return false }
    guard !beat.missed, cue.h < 37, cue.h > 0 || (beat.age > 9 && cue.hold > 0) else {
      return true
    }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let cast = cue.caster()
    // Same rescue bill as Ember. Root includes lift. Apply squeeze and
    // bank in bind space before tipping the head and turning down the lane.
    let bill = V(0, 0.475 * (1 - cast.action.x), 0.291 * (1 + 0.31 * cast.action.x))
    let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: cast.yaw, axis: up)
    let v = (yaw * pitch * bank).act(bill)
    let lip = root + flank * v.x + up * v.y + axis * v.z

    // Invert BattleInk.world's .52 chest sample. The live chest drives
    // deflection, while ignition, ejected blades and light stay on the mark.
    let body = cue.receiver()
    let heading = (cue.side > 0 ? Float(-0.927) : 2.215) + body.yaw
    let normal = up * cos(body.tilt) + V(sin(heading), 0, cos(heading)) * sin(body.tilt)
    let travel = axis * body.position.y + flank * body.position.x - up * body.lift
    let mark = target + travel + (up - normal * body.scale) * 0.52
    var fire = SteamFire(view)
    if cue.spin {
      fireSpin(cue, &fire, lip, mark, axis, flank)
    } else {
      flamethrower(cue, &fire, lip, mark, target, axis, flank)
    }
    fire.paint(&self)
    return true
  }

  private mutating func flamethrower(
    _ cue: SteamCue, _ fire: inout SteamFire, _ lip: V, _ mark: V,
    _ target: V, _ axis: V, _ flank: V
  ) {
    let up = V(0, 1, 0)
    let t = cue.t
    let h = cue.h
    let hit = h - cue.strike
    let depth: Float = cue.side > 0 ? 0.53 : 0.30
    let seat = mark - axis * depth
    let pilot = smooth(cue.clock.age, 10, 46) * cue.hold
    let send = smooth(cue.clock.age, 51, 87)
    let open = smooth(cue.clock.age, 47, 61) * cue.hold + cue.close
    let cut = smooth(h, 12, 21)
    let fuel = (pilot + cue.close) * (1 - smooth(h, 16, 22))
    let push = cue.pressure(t - 14)
    let reach = 0.114 + send * (0.49 + 0.075 * push + 0.063 * smooth(t, 87, 166))
    let advance = reach * pilot + cue.close
    let face = target - axis * depth
    let plume = face - lip
    let bow = up * (0.118 + 0.061 * sin(0.157 * t)) + flank * (0.091 * cos(0.116 * t))

    // A narrow white-hot throat feeds a much wider, scalloped cone.
    // The trailing cut travels along the same spine after the bill closes.
    func spine(_ u: Float) -> V {
      let bend = 4 * u * (1 - u)
      let wave = 12 * u - 0.48 * t
      let ripple = up * (0.029 * sin(wave)) + flank * (0.042 * cos(0.73 * wave))
      let curl = 0.21 * (1 - send) * u * u
      let heat = pilot + cue.close
      let eddy = bow * (bend * (1 - 0.72 * cue.close)) + ripple * (bend * u)
      return lip + plume * (advance * u) + eddy * heat + up * (curl * pilot)
    }
    func width(_ u: Float) -> Float {
      let feed = cue.pressure(t - 14 * u) * cue.hold + cue.close
      let lobes = 0.042 * sin(u * 17 - t * 0.56) + 0.025 * cos(u * 27 - t * 0.84)
      let cone = 0.054 + (0.116 + 0.065 * feed + lobes) * u
      return fuel * ((1 - open) * 0.084 + open * cone)
    }
    if fuel > 0.005 && cut < 1 {
      fire.sweep(28, across: flank, phase: 0.43 * t) { f in
        let u = cut + (1 - cut) * f
        let cap = sqrt(smooth(f, 0, 0.09)) * (1 - smooth(f, 0.71, 1.02))
        let heat = 1.18 - 0.44 * f * f + 0.11 * cos(17 * u - 0.56 * t)
        return (spine(u), width(u) * cap, heat)
      }
      // Long ridges race one another to the nose. The outer fuel rolls
      // outwards, then hooks back into the fast air down the middle.
      let ridges = open * (1 - smooth(cut, 0.35, 0.78))
      for i in 0..<5 where ridges > 0.03 {
        let k = Float(i)
        let phase = 0.31 * t + k * 2.57
        let a = k * (2 * .pi / 5) + 0.24 * cos(phase)
        let out = up * cos(a) + flank * sin(a)
        let turn = flank * cos(a) - up * sin(a)
        let start = 0.31 + 0.084 * sin(phase)
        let span = 0.61 + 0.064 * cos(phase)
        let tail = max(start, cut)
        fire.sweep(13, across: out, phase: phase) { f in
          let u = tail + f * (start + span - tail)
          let bulge = 4 * f * (1 - f)
          let radius = width(u) * (0.44 + bulge * 0.74) + f * (0.13 + 0.075 * sin(phase))
          let curl = out * radius + turn * (0.114 * sin(4 * f - phase)) + up * (0.11 * f * f)
          let size = 0.077 * ridges * bulge * (1 + 0.28 * cos(phase - 8 * f))
          return (spine(u) + curl * ridges, size, 0.96 - 0.36 * f * f)
        }
      }
      // Shorter tongues break free of the ridges. Give each its own
      // advection speed so that the gusts never repeat in lockstep.
      for i in 0..<14 {
        let k = Float(i)
        let speed = 0.039 + 0.006 * sin(k * 4.3)
        let u = (t * speed + k * 0.271).truncatingRemainder(dividingBy: 1)
        let a = k * 2.4 + u * 1.09 + 0.28 * sin(t * 0.27 + k)
        let out = up * cos(a) + flank * sin(a)
        let start = 0.055 + 0.78 * u
        let power = sin(u * .pi) * smooth(start, cut, cut + 0.13) * fuel
        let foot = spine(start) + out * (0.57 * width(start))
        let rake = 0.21 + 0.26 * u + 0.081 * sin(k * 3.1)
        let fan = (0.13 + 0.36 * u) * open + 0.079
        let along = axis * (rake * advance)
        let belly = along + out * (fan * 0.72) + up * (0.08 * u)
        let tip = along * (2 - 1.48 * u) + out * fan + up * (0.37 * u * u + 0.074)
        let size = (0.041 + 0.104 * u) * (0.31 + 0.69 * open) * power
        fire.lick(foot, belly * power, tip * power, size, t * 0.51 + k, 0.91)
      }
      // The paired, two-tick cadence of the cartridge carries little
      // bright points just outside the slower rolling fuel.
      for i in 0..<22 {
        let k = Float(i)
        let u = (t - 49 - 2 * k).truncatingRemainder(dividingBy: 44) / 22
        guard u > cut && u < 1 else { continue }
        let a = k * 2.4 + 0.09 * t
        let radial = flank * cos(a) + up * sin(a)
        let drift = radial * (0.14 + 0.39 * u) + up * (0.51 * u * u)
        let p = spine(u) + drift * open
        let r = 0.032 * open * fuel * sin(.pi * u) * smooth(u, cut, cut + 0.1)
        let velocity = plume * advance + (radial * 0.39 + up * (1.02 * u)) * open
        fire.chip(p, velocity, r, a, 0.53 * u)
      }
    }

    let tint = C(1, 0.23, 0.012, 1)
    let tail = 0.34 * fuel * (1 - cut)
    let crest = 0.55 * fuel * open
    let step = smooth(hit, 0, 19)
    let wash = seat + axis * (1.57 * step) - up * (0.42 * step)
    let shove = smooth(hit, 0, 4) * (1 - smooth(hit, 10, 27))
    bend(
      axis, C(lip, tail), C(spine(0.84 + 0.16 * cut), crest),
      C(wash, 0.83 * shove))
    guard hit >= 0 else {
      illuminate(Impact(tint: tint))
      return
    }
    illuminate(Impact(source: C(seat, hit + 1), impulse: C(axis, 1.04), tint: tint))

    // Split against the chest. The far bank climbs over one shoulder
    // while the near fork scoops under the other. Break the connection
    // to the moving chest as the last pocket of fuel passes through.
    for i in 0..<10 {
      let k = Float(i / 2)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let u = (hit - k * 2.9 - (sign > 0 ? 0 : 1.3)) / (14 + 1.8 * cos(k))
      guard u > 0 && u < 1 else { continue }
      let size = sin(.pi * u)
      let fling = u * (2 - u)
      let out = flank * (sign * cue.side)
      let lane = 0.45 + 0.14 * sin(k * 4.7)
      let rise = (sign > 0 ? Float(0.41) : -0.10) + 0.14 * cos(k * 2.4)
      let rail = out * lane + up * rise
      let split = smooth(u, 0.21, 0.94)
      let detach = seat + axis * (0.79 + 0.46 * u) + up * (0.32 * u * u)
      let foot = face + (detach - face) * split + rail * split - axis * (0.17 * size)
      let belly = rail * (1.53 - split) + axis * (0.12 + 0.31 * u)
      let through = axis * (0.84 + 0.14 * cos(k * 3)) + rail * (1 - split)
      let tip = through + up * (0.15 + 0.61 * fling) - out * (0.24 * u)
      fire.lick(foot, belly * size, tip * size, 0.157 * size, k * 4 + t * 0.39, 1.02)
    }
    // The heel skips through the grass on touchdown. Cast the torn blades
    // from the end of the slide rather than following the step home.
    for i in 0..<28 {
      let k = Float(i)
      let blade = i >= 17
      let delay = blade ? 14 + 0.21 * (k - 17) : 0.21 * k
      let u = (hit - delay) / (blade ? 14 : 19 + 5 * sin(k))
      guard u > 0 && u < 1 else { continue }
      let start = blade ? V(mark.x, 0.043, mark.z) + axis * 0.56 : seat
      let aim = axis * (0.83 + 0.39 * cos(k)) + flank * (0.98 * sin(2.4 * k))
      let path = aim * (blade ? 0.65 : 1.13)
      let arc = (blade ? Float(1.11) : 2.36) + 0.81 * sin(7.39 * k)
      let drop = start.y - 0.043
      let p = start + path * (u * (2 - u)) + up * (u * (arc * (1 - u) - drop))
      let velocity = path * (2 - 2 * u) + up * (arc * (1 - 2 * u) - drop)
      fire.chip(p, velocity, 0.035 * sin(.pi * u), k + u * 8, u, grass: blade)
    }
  }
}

extension BattleInk {
  private mutating func fireSpin(
    _ cue: SteamCue, _ fire: inout SteamFire, _ lip: V, _ mark: V, _ axis: V, _ flank: V
  ) {
    let up = V(0, 1, 0)
    let rail = flank * cue.side
    let floor = V(mark.x, 0.047, mark.z)
    let h = cue.h
    let t = cue.t
    let age = cue.clock.age
    let hit = h - cue.strike
    let tint = C(1, 0.125, 0.017, 1)
    func outward(_ a: Float) -> V { rail * sin(a) - axis * cos(a) }
    func tangent(_ a: Float) -> V { axis * sin(a) + rail * cos(a) }

    // Wind two small flames around the bill. Their tails trail the
    // cheek turn, then the lower one uncorks into the running hook.
    let draw = cue.clock.envelope(.announce, 9, 38, 46, 62) * cue.hold
    for s: Float in [-1, 1] where draw > 0 {
      let a = t * 0.127 + s * 0.5 * .pi
      let arm = up * cos(a) + rail * sin(a)
      let rake = rail * cos(a) - up * sin(a)
      let foot = lip + arm * (0.059 * draw)
      let belly = axis * 0.26 + arm * 0.29
      let tip = arm * 0.26 - rake * 0.35 - axis * 0.17
      fire.lick(foot, belly * draw, tip * draw, 0.076 * draw, a)
    }

    // The hook meets the first turn at a tangent. The tail leaves the
    // caster before that turn closes, even on an early HP write.
    let head = smooth(age, 46, 77) * (1 - cue.close) + cue.close
    let tail = smooth(age, 61, 90) * (1 - cue.close) + cue.close
    let start: Float = 1.18
    let entry = floor + outward(start) * 0.81 + up * 0.087
    func fuse(_ u: Float) -> V {
      let v = 1 - u
      let first = lip + axis * 0.64 + rail * 0.41 - up * 0.21
      let last = entry - tangent(start) * 0.62
      return lip * (v * v * v) + first * (3 * v * v * u)
        + last * (3 * u * u * v) + entry * (u * u * u)
    }
    let feed = smooth(head - tail, 0, 0.36)
    // The three broken turns share one rising curve. First draw the
    // curve around an empty eye, then rotate it faster as it contracts.
    // Let the bottom tear loose first so the landing reads through the gap.
    let grow = min(1, max(0, (age - 76) / 54))
    let wound = grow * (1 - cue.close) + cue.close
    let peel = smooth(h, 12, 29)
    let fuel = smooth(grow, 0, 0.09) * cue.hold + cue.close
    let pinch = cue.close * (1 - smooth(h, 16, 26))
    let spring = cue.clock.envelope(.hit, 11, 18, 19, 29)
    let out = smooth(h, 17, 31)
    func angle(_ u: Float, atHit: Bool = false) -> Float {
      let time = atHit ? age + cue.strike : t
      let grip = atHit ? cue.strike : max(0, h)
      return start + 0.143 * max(0, time - 90) + 0.19 * grip + 13.85 * u
    }
    func coil(_ u: Float, atHit: Bool = false) -> V {
      let a = angle(u, atHit: atHit)
      let time = atHit ? age + cue.strike : t
      let wobble = sin(3 * a - time * 0.29) * smooth(u, 0, 0.21)
      let waist = 0.81 + 0.092 * sin(u * 7) + 0.057 * wobble
      let radius = waist + (atHit ? -0.42 : -0.42 * pinch + out * (0.43 - 0.19 * u))
      let lift = atHit ? 0 : 0.23 * u * spring + 0.31 * out
      let rise = 0.087 + 1.16 * u + 0.046 * wobble + lift
      return floor + outward(a) * radius + up * rise
    }

    if feed > 0.003 {
      // Pull the thinning fuse into the base of the first turn before
      // its six tongues can bunch up at the stationary entry point.
      let carry = smooth(age, 76, 84) * (1 - cue.close)
      func hook(_ f: Float) -> V {
        let p = fuse(tail + (head - tail) * f)
        guard carry > 0 else { return p }
        return p + (coil(0.55 * grow * f) - p) * (carry * f)
      }
      fire.sweep(18, across: rail, phase: 0.54 * t) { f in
        let weight = sqrt(f) * (1 - smooth(f, 0.76, 1))
        return (hook(f), 0.134 * feed * weight, 0.51 + 0.77 * f)
      }
      for i in 0..<6 {
        let k = Float(i)
        let f = (0.069 * t + k / 6).truncatingRemainder(dividingBy: 1)
        let p = hook(f)
        let size = sin(.pi * f) * feed
        let back = -axis * 0.41 + rail * (0.29 * cos(k * 2.4))
        fire.lick(p, up * (size * 0.39), (back + up * 0.29) * size, 0.081 * size, t + k)
      }
    }

    for band in 0..<3 {
      let low = max(Float(band) / 3, peel)
      let high = min(wound, Float(band) / 3 + 0.302)
      guard high > low else { continue }
      let power = fuel * smooth(high - low, 0, 0.12)
      guard power > 0.003 else { continue }
      let phase = t * 0.41 + Float(band) * 2.4
      fire.sweep(21, across: up, phase: phase) { f in
        let u = low + f * (high - low)
        let wall = 0.138 - 0.035 * u + 0.02 * pinch + 0.021 * sin(phase - f * 17)
        let fin = sqrt(f) * (1 - smooth(f, 0.76, 1))
        return (coil(u), wall * fin * power, 0.56 + 0.62 * f + 0.12 * pinch)
      }
      // Three volleys of six. Alternate a low hook running against
      // the spin with a high crest drawn up in the main current.
      for j in 0..<6 {
        let k = Float(6 * band + j)
        let reverse = j.isMultiple(of: 2)
        let f = 0.11 + Float(j) * 0.158
        let u = low + (high - low) * f
        let a = angle(u)
        let ripple = sin(phase - k * 4.7)
        let length: Float = reverse ? 0.28 : 0.54
        let height = length * (0.94 + 0.34 * ripple + 0.42 * spring) * (1 - 0.22 * u)
        let sweep = tangent(a) * (reverse ? 0.41 : -0.39)
        let side = outward(a) * (0.17 + 0.081 * ripple)
        let root = coil(u)
        let belly = side + sweep * 0.32 + up * (height * 0.63)
        let tip = sweep + up * height - side * (0.21 + 0.63 * ripple)
        let size = power * (0.81 + 0.19 * ripple)
        let width = size * (reverse ? 0.078 : 0.118) * (0.81 + 0.38 * f)
        fire.lick(root, belly * size, tip * size, width, phase + k, reverse ? 0.88 : 1.04)
      }
    }

    // The gust follows the low flame around the turf. A fading trail
    // takes over from the fuse without pulling the grass through the eye.
    let lead = min(wound, 0.27) + 0.48 * peel
    let breeze = fuel * (1 - smooth(h, 14, 28))
    let gust = tangent(start + (angle(lead) - start) * smooth(wound, 0, 0.12))
    let trail = C(fuse(head), 0.54 * feed + 0.35 * draw)
    let sweep = C(coil(lead), 0.76 * breeze)
    let behind = C(coil(max(0, lead - 0.11)), 0.39 * breeze)
    bend(gust, sweep, trail, behind)
    if hit >= 0 {
      // Sample the broadest section of the bottom turn at first grip.
      // The ring continues upwards while the ground impulse spreads.
      let grip: Float = 0.302 * 0.76
      let a = angle(grip, atHit: true)
      let seat = coil(grip, atHit: true)
      let impulse = normalize(tangent(a) + up * 0.38)
      illuminate(Impact(source: C(seat, hit + 1), impulse: C(impulse, 0.93), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Loose sparks counter-rotate and climb. The last updraft catches
    // blades at ankle height, spirals them out and lets them fall.
    for i in 0..<30 {
      let k = Float(i)
      let grass = i >= 18
      let u =
        grass
        ? (hit - 0.43 * (k - 18)) / (23 + 3 * cos(k))
        : (0.031 * t + k * 0.382).truncatingRemainder(dividingBy: 1)
      guard u > 0 && u < 1 else { continue }
      let follow = smooth(wound, u * 0.77, u * 0.77 + 0.18)
      let force = grass ? 1 : fuel * follow * (1 - smooth(h, 22, 36))
      let life = sin(.pi * u) * force
      let a = grass ? 2.4 * k + u * (5.1 - 1.9 * u) : 2.4 * k - u * 4.4
      let radius = grass ? 0.49 + 0.73 * u : 0.94 + 0.12 * cos(k) - 0.33 * pinch + 0.34 * u
      let lift = 2.48 + 1.21 * sin(k * 1.41)
      let height = grass ? lift * u * (1 - u) : 1.68 * u
      let p = floor + outward(a) * radius + up * (0.035 + height)
      let vr = grass ? Float(0.73) : 0.34
      let vt = grass ? 5.1 - 3.8 * u : -4.4
      let vy = grass ? lift * (1 - 2 * u) : 1.68
      let velocity = outward(a) * vr + tangent(a) * (vt * radius) + up * vy
      fire.chip(p, velocity, (grass ? 0.031 : 0.024) * life, k + 9 * u, u, grass: grass)
    }
  }
}
