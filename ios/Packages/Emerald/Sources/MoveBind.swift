import simd

// Two ways to be caught. Wrap is thrown: a crimson sash leaves the body like a
// gymnast's ribbon, floats round the target in wide open hoops, and is only
// drawn tight on the HP write. Pulling it off again sets the target spinning.
// Bind is a snare: a hemp cable crawls through the grass, lies down in a ring
// and waits. The HP write is the first of three heaves, and the cable parts on
// the last one, so the user pays for it with its own footing.
//
// Everything is a function of the announcement and hit clocks. Neither line
// touches the target, and the target never answers, before the hit clock runs.
private struct Bond {
  typealias V = BattleInk.V
  let wrap, missed, knockout: Bool
  let side, age, run, hit: Float
  // Ticks from the HP write to the first real contact.
  let bite: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "wrap": wrap = true
    case "bind": wrap = false
    default: return nil
    }
    side = beat.side
    missed = beat.missed
    hit = missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    age = beat.performanceAge
    // The announcement clock all but stops while the cartridge finishes its
    // own animation. Undo that brake for idle motion only.
    var free = age
    if beat.planned {
      free = beat.live
    } else if beat.scriptMove != 0, age > 182 {
      free = 182
      let ramp = min(20, age - 182) / 8
      for i in 0..<8 {
        free += ramp / (1 - 0.976 * smooth(182 + (Float(i) + 0.5) * ramp, 182, 202))
      }
      free += 41 * min(7, max(0, age - 202)) + max(0, age - 209)
    }
    run = free
    // A line that is still on its way needs a moment longer to close.
    let ready = smooth(age, 90, 160) * (1 - smooth(age, 218, 258))
    bite = 4 + (3 * (1 - ready)).rounded()
  }

  static let snap: Float = 34
  var hold: Float { 1 - smooth(age, 218, 256) }
  // Hit clock shifted so that zero is the touch.
  var t: Float { hit - bite }

  static func arc(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  static func pulse(_ x: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(x, a, b) * (1 - smooth(x, c, d))
  }
  // Quick away, slow in.
  static func out(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = 1 - min(1, max(0, (x - a) / (b - a)))
    return 1 - u * u * u
  }
  private func cue(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    Self.pulse(age, a, b, c, d)
  }
  // Field stretches the footprint, banks, then pitches about the sole.
  private static func footing(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    return max(0.34 * pitch + 0.16 * roll, -0.43 * pitch + 0.14 * roll, 0.29 * roll)
      * (1 + 0.31 * p.action.x)
  }

  // How hard the coils bear down, zero to one.
  var squeeze: Float {
    guard hit >= 0 else { return 0 }
    if wrap { return Self.pulse(t, 0, 3, 6, 11) + Self.pulse(t, 10, 13, 16, 22) }
    let s = Self.snap
    return 0.8 * Self.pulse(t, 0, 3, 6, 11) + 0.9 * Self.pulse(hit, 15, 18, 21, 25)
      + Self.pulse(hit, 26, 29, s - 1, s + 1)
  }
  static let heaves: [Float] = [0, 15, 26]

  // MARK: Bodies. X runs down the lane, Y toward the far flank.

  func caster() -> Pose { wrap ? gymnast() : anchorman() }
  func victim() -> Pose { wrap ? top() : captive() }

  private func gymnast() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let wait = 1 - smooth(hit, 0, 3)
    let wind = cue(6, 34, 44, 60) * wait
    var whirl = smooth(age, 44, 92)
    // Caught mid-turn by an early hit: go round by the shorter way.
    whirl += (whirl.rounded() - whirl) * smooth(hit, 0, 11)
    let hop = Self.arc(age, 50, 80) * wait
    let present = smooth(age, 80, 112) * hold * wait
    let sway = sin(0.075 * run) * present
    p.yaw = -side * (2 * .pi * whirl - 0.55 * wind + 0.09 * sway)
    p.position.x = -0.10 * wind + 0.12 * present + 0.02 * sway
    p.tilt = -0.09 * wind + 0.15 * present + 0.02 * sway
    p.action.x = 0.20 * wind - 0.10 * hop + 0.13 * cue(78, 83, 85, 98) * wait
    p.action.y = 0.45 * cue(48, 60, 78, 96) * wait
    p.action.z = 0.05 * sway
    p.lift = 0.13 * hop
    guard hit >= 0 else { return finish(p) }
    // Draw it shut, lean on it, then haul the whole thing off.
    let away = 1 - smooth(hit, 48, 67)
    let haul = Self.pulse(hit, 24, 30, 36, 52)
    let grip = smooth(hit, 0, 4) * away
    p.position.x += -0.20 * grip - 0.05 * squeeze - 0.17 * haul
    p.tilt += -0.17 * grip - 0.06 * squeeze - 0.10 * haul + 0.10 * Self.pulse(hit, 50, 55, 57, 66)
    p.action.x += 0.10 * grip + 0.10 * squeeze + 0.10 * haul
    p.action.y += 0.6 * Self.pulse(hit, 0, 3, 18, 28) + 0.5 * haul
    p.yaw += side * 0.42 * haul
    p.lift += 0.10 * Self.arc(hit, 26, 38) + 0.06 * Self.arc(hit, 50, 60)
    return finish(p)
  }

  private func top() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard hit >= 0 else {
      // Only the eyes and the weight follow the hoops round.
      let wary = smooth(age, 92, 130) * hold * (missed ? 0 : 1)
      p.yaw = 0.10 * sin(0.06 * run) * wary
      p.action.x = 0.06 * wary
      return p
    }
    let ease = 1 - smooth(hit, 0, bite)
    p.yaw = 0.10 * sin(0.06 * run) * smooth(age, 92, 130) * hold * ease
    let s = squeeze, held = Self.pulse(t, 0, 3, 18, 26)
    let fight = sin(1.25 * t) * held
    p.action.x = 0.06 * smooth(age, 92, 130) * hold * ease - 0.17 * s - 0.05 * held
    p.position.x = 0.09 * held
    p.tilt = 0.07 * held - 0.15 * Self.pulse(t, 0, 2, 3, 9) + 0.035 * fight
    p.action.z = 0.07 * fight
    p.action.y = 0.7 * Self.pulse(t, 0, 3, 18, 30)
    p.lift = 0.05 * s
    p.flash = 0.30 * Self.pulse(t, 0, 1, 2, 8) + 0.16 * Self.pulse(t, 10, 12, 13, 19)
    // Spun off the end of the sash like a top, and it takes a moment to stop.
    let spin = min(1, max(0, (hit - 25) / 31))
    p.yaw += side * 4 * .pi * (spin * spin * (3 - 2 * spin))
    p.lift += 0.13 * Self.arc(hit, 27, 43)
    p.position.x += 0.12 * Self.pulse(hit, 27, 38, 44, 60)
    p.action.x += 0.17 * Self.pulse(hit, 42, 45, 46, 53)
    let dizzy = Self.pulse(hit, 38, 47, 50, 68)
    p.action.z += 0.15 * dizzy * sin(0.38 * (hit - 38))
    p.tilt += 0.07 * dizzy * cos(0.38 * (hit - 38))
    return faint(finish(p))
  }

  private func anchorman() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let wait = 1 - smooth(hit, 0, 3)
    let squat = cue(6, 17, 21, 34) * wait
    let toss = cue(22, 30, 34, 54) * wait
    let feed = cue(44, 70, 142, 166) * wait
    let lean = smooth(age, 150, 190) * hold * wait
    let pay = sin(0.17 * run) * feed
    p.action.x = 0.18 * squat + 0.08 * feed + 0.03 * pay + 0.15 * lean
    p.tilt = -0.10 * squat + 0.20 * toss + (0.09 + 0.022 * pay) * feed - (0.13 + 0.012 * sin(0.21 * run)) * lean
    p.position.x = -0.06 * squat + 0.10 * toss + 0.05 * feed - 0.08 * lean
    p.yaw = side * (0.05 * pay - 0.07 * lean)
    p.lift = 0.07 * Self.arc(age, 17, 29) * wait
    guard hit >= 0 else { return finish(p) }
    let s = Self.snap
    let away = 1 - smooth(hit, s + 24, s + 41)
    let taut = 1 - smooth(hit, s, s + 2)
    for (i, h) in Self.heaves.enumerated() {
      let k = Float(i)
      let pull = Self.pulse(hit, h, h + 4, h + 6, h + 12)
      p.position.x -= ((0.10 + 0.02 * k) * smooth(hit, h, h + 4)) * away + 0.05 * pull * taut
      p.tilt -= (0.14 + 0.03 * k) * pull * taut
      p.action.x += (0.12 + 0.03 * k) * pull * taut
      p.action.y += 0.7 * pull * taut
    }
    p.tilt -= 0.11 * smooth(hit, 0, 5) * taut
    // The load vanishes. Three quick steps back and a sit.
    let u = hit - s
    p.position.x -= 0.32 * Self.out(u, 0, 11) * away
    p.tilt += -0.40 * Self.pulse(u, 0, 5, 7, 15) + 0.17 * Self.pulse(u, 13, 18, 20, 32)
    p.lift += 0.17 * Self.arc(u, 0, 11) + 0.05 * Self.arc(u, 11, 18) + 0.07 * Self.arc(u, 26, 36)
    p.action.x += 0.24 * Self.pulse(u, 10, 12, 14, 23)
    p.action.z += 0.08 * sin(0.5 * u) * Self.pulse(u, 0, 4, 10, 22)
    return finish(p)
  }

  private func captive() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let wary = smooth(age, 96, 150) * hold * (missed ? 0 : 1) * (1 - smooth(hit, 0, bite))
    p.tilt = 0.06 * wary
    p.yaw = 0.09 * sin(0.05 * run) * wary
    guard hit >= 0 else { return finish(p) }
    let s = Self.snap, u = hit - s
    let held = smooth(t, 0, 3) * (1 - smooth(u, 0, 3))
    let fight = sin(0.95 * t) * held
    var drawn: Float = 0
    for h in Self.heaves {
      let from = h == 0 ? bite : h
      drawn += 0.10 * smooth(hit, from, from + 5)
      p.flash += (h == 0 ? 0.30 : 0.15) * Self.pulse(hit, from, from + 1, from + 2, from + 8)
    }
    p.position.x = drawn * (1 - smooth(u, 2, 15))
    p.action.x = -0.20 * squeeze - 0.05 * held
    p.tilt += 0.10 * held + 0.10 * squeeze + 0.02 * fight
    p.yaw += 0.06 * fight
    p.action.z = 0.06 * fight
    p.lift = 0.035 * squeeze
    p.action.y = 0.75 * smooth(t, 0, 4) * (1 - smooth(u, 22, 36))
    // Let go all at once: it pops up, lands heavily and catches its breath.
    p.lift += 0.25 * Self.arc(u, 0, 14)
    p.tilt += -0.20 * Self.pulse(u, 0, 4, 7, 15) + 0.09 * Self.pulse(u, 14, 20, 26, 40)
    p.action.x += 0.24 * Self.pulse(u, 13, 15, 17, 24) + 0.05 * sin(0.42 * (u - 20)) * Self.pulse(u, 20, 24, 32, 41)
    p.yaw += 0.20 * sin(0.85 * (u - 15)) * Self.pulse(u, 15, 18, 22, 32)
    return faint(finish(p))
  }

  private func finish(_ p: Pose) -> Pose {
    var p = p
    p.lift += Self.footing(p)
    return p
  }
  private func faint(_ p: Pose) -> Pose {
    guard knockout else { return p }
    var p = p
    p.flash += smooth(hit, 38, 62)
    p.lift += 0.40 * smooth(hit, 38, 78)
    p.scale *= 1 - smooth(hit, 52, 79)
    return p
  }
}

extension BattleBeat {
  // How long the hit portion runs. The cable needs longer to settle.
  var bindSpan: Float { move.rawValue == "wrap" ? 70 : 78 }

  func poseBind(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let bond = Bond(self) else { return false }
    let q = casting ? bond.caster() : bond.victim()
    p.position += forward * q.position.x
    p.lift += q.lift
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.action += q.action
    p.flash += q.flash
    p.scale *= q.scale
    return true
  }
}

// MARK: Paint

// Ink reads the scene depth but never writes it. Cull what faces away, light
// each corner once and paint from far to near.
private struct Loom {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  private struct Face {
    let a, b, c: V
    let x, y, z: C
    let depth: Float
  }
  let view, sun, half: V
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    sun = normalize(V(0.39, 0.82, -0.43) + view * 0.45)
    half = normalize(sun + view)
    faces.reserveCapacity(9000)
  }

  mutating func tri(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C, _ over: Float = 0) {
    guard max(x.w, y.w, z.w) > 0.004 else { return }
    faces.append(Face(a: a, b: b, c: c, x: x, y: y, z: z, depth: dot(view, a + b + c) / 3 + over))
  }
  mutating func tile(_ a: V, _ b: V, _ c: V, _ d: V, _ x: C, _ y: C, _ z: C, _ w: C, _ over: Float = 0) {
    tri(a, b, c, x, y, z, over)
    tri(a, c, d, x, z, w, over)
  }
  mutating func finish(_ ink: inout BattleInk) {
    let order = faces.indices.sorted {
      faces[$0].depth == faces[$1].depth ? $0 < $1 : faces[$0].depth < faces[$1].depth
    }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for i in order {
      let f = faces[i]
      ink.vertices.append(.init(position: f.a, color: f.x))
      ink.vertices.append(.init(position: f.b, color: f.y))
      ink.vertices.append(.init(position: f.c, color: f.z))
    }
  }

  // MARK: Silk

  // The outside of the sash is crimson satin between gold hems with a woven
  // lozenge; the lining is a brighter red. 'at' is the distance from the free end.
  private func silk(_ n: V, _ along: V, _ e: Float, _ at: Float) -> V {
    let outer = dot(n, view) > 0
    let m = outer ? n : -n
    let wrap = smooth(0.5 + 0.5 * dot(m, sun), 0.10, 0.98)
    // Satin shines across the thread, so the highlight runs over every fold.
    let h = half - along * (0.85 * dot(half, along))
    let sheen = powf(max(0, dot(m, normalize(h))), 14)
    let rim = powf(1 - max(0, dot(m, view)), 3)
    let hem = smooth(abs(e), 0.71, 0.78)
    var dark = V(0.115, 0.004, 0.018), lit = V(0.66, 0.022, 0.040), shine = V(0.46, 0.10, 0.075)
    if !outer {
      dark = V(0.150, 0.010, 0.020)
      lit = V(0.76, 0.050, 0.050)
    }
    let cell = at / 0.304
    let x = abs(cell - floor(cell) - 0.5) * 2
    let motif = 1 - smooth(x + abs(e) * 1.25, 0.42, 0.62)
    let gold = max(hem, motif)
    dark += (V(0.24, 0.095, 0.010) - dark) * gold
    lit += (V(0.95, 0.56, 0.12) - lit) * gold
    shine += (V(0.50, 0.42, 0.22) - shine) * gold
    return simd_min(dark + (lit - dark) * wrap + shine * (sheen * 0.75 + 0.22 * rim), V(repeating: 1.05))
  }

  struct Knot {
    var p, wide: V
    var half: Float
  }
  mutating func sash(_ knots: [Knot]) {
    let k = Self.woven(knots, 0.038)
    let last = k.count - 1
    guard last > 2 else { return }
    var free = [Float](repeating: 0, count: k.count)
    for i in stride(from: last - 1, through: 0, by: -1) { free[i] = free[i + 1] + length(k[i + 1].p - k[i].p) }
    guard free[0] > 0.02 else { return }
    let across: [Float] = [-1, -0.78, -0.71, -0.38, 0, 0.38, 0.71, 0.78, 1]
    var row = [V](), tint = [C]()
    for i in 0...last {
      let d = k[min(last, i + 1)].p - k[max(0, i - 1)].p
      guard length_squared(d) > 1e-10 else { continue }
      let along = normalize(d)
      let flat = k[i].wide - along * dot(k[i].wide, along)
      guard length_squared(flat) > 1e-8 else { continue }
      let w = normalize(flat), n = cross(along, w)
      let size = k[i].half * smooth(free[0] - free[i], -0.02, 0.26) * (0.35 + 0.65 * smooth(free[i], 0, 0.30))
      var next = [V](), paint = [C]()
      for e in across {
        // Slightly cupped, so the band has a lit side and a shaded side.
        let q = k[i].p + w * (e * size) - n * (0.20 * size * e * e)
        // The free end is cut to a swallowtail.
        let notch = along * (0.14 * abs(e) * (1 - smooth(free[i], 0, 0.24)) * min(1, size / 0.05))
        next.append(q + notch)
        paint.append(C(silk(normalize(n + w * (0.42 * e)), along, e, free[i]), 1))
      }
      if !row.isEmpty {
        for j in 0..<(across.count - 1) {
          // Split each cell along the weave, so the lozenges keep their points.
          if length_squared(tint[j] - paint[j + 1]) < length_squared(paint[j] - tint[j + 1]) {
            tile(row[j], next[j], next[j + 1], row[j + 1], tint[j], paint[j], paint[j + 1], tint[j + 1])
          } else {
            tile(next[j], next[j + 1], row[j + 1], row[j], paint[j], paint[j + 1], tint[j + 1], tint[j])
          }
        }
      }
      row = next
      tint = paint
    }
  }

  // MARK: Hemp

  private func hemp(_ n: V, _ shade: Float, _ tone: Float) -> V {
    let wrap = smooth(0.5 + 0.5 * dot(n, sun), 0.14, 0.98)
    let rim = powf(1 - max(0, dot(n, view)), 3)
    let dark = V(0.100, 0.044, 0.014), lit = V(0.70, 0.415, 0.150)
    let c = (dark + (lit - dark) * wrap) * tone + V(0.30, 0.24, 0.15) * (0.35 * rim)
    return simd_min(c * shade + V(1, 0.9, 0.66) * (0.10 * powf(max(0, dot(n, half)), 20) * shade), V(repeating: 1))
  }

  // Hawser-laid: three strands turn round each other, each one a bundle of
  // yarns. Both ends are worked with a dark red whipping.
  mutating func cable(
    _ line: [V], _ r: Float, whipped: Bool = false, taper: Bool = false, over: Float = 0
  ) {
    guard r > 0.004, line.count > 2 else { return }
    let path = Self.even(line, max(0.026, 0.52 * r))
    let last = path.count - 1
    guard last > 2 else { return }
    let step = length(path[1] - path[0])
    var x = V(0, 1, 0)
    let arcs: [Float] = [-1.95, -1.17, -0.39, 0.39, 1.17, 1.95]
    let tones: [Float] = [0.86, 1.05, 0.93, 1.10, 0.88]
    var ring = [V](), norm = [V]()
    for i in 0...last {
      let along = normalize(path[min(last, i + 1)] - path[max(0, i - 1)])
      var flat = x - along * dot(x, along)
      if length_squared(flat) < 1e-6 { flat = cross(along, V(0.6, 0, 0.8)) }
      x = normalize(flat)
      let y = cross(along, x)
      let free = Float(last - i) * step
      let turn = free / (4.4 * r)  // one strand turn in about 28 radii
      let bound = whipped && free < 3.0 * r && free > 0.7 * r
      let size = r * (taper ? 1 - 0.5 * smooth(Float(i) / Float(last), 0.4, 1) : 1)
      var next = [V](), out = [V]()
      for k in 0..<3 {
        let a = -turn + Float(k) * 2.0944
        let c = x * cos(a) + y * sin(a), d = y * cos(a) - x * sin(a)
        for q in arcs {
          let n = c * cos(q) + d * sin(q)
          let p = c * (0.50 * size) + n * (0.52 * size)
          next.append(path[i] + (bound ? normalize(p) * (1.10 * size) : p))
          out.append(bound ? normalize(p) : normalize(n - along * 0.25))
        }
      }
      if !ring.isEmpty {
        for k in 0..<3 {
          for j in 0..<5 {
            let u = 6 * k + j, v = u + 1
            guard dot(out[u] + out[v] + norm[u] + norm[v], view) > -0.25 else { continue }
            func tint(_ n: V, _ e: Int) -> C {
              if bound {
                let l = smooth(0.5 + 0.5 * dot(n, sun), 0.1, 1) * (i % 2 == 0 ? 1 : 0.62)
                return C(V(0.07, 0.006, 0.010) + V(0.42, 0.030, 0.034) * l, 1)
              }
              let crease: Float = e == 0 || e == 5 ? 0.30 : (e == 1 || e == 4 ? 0.84 : 1)
              return C(hemp(n, crease, tones[j]), 1)
            }
            tile(
              ring[u], next[u], next[v], ring[v], tint(norm[u], j), tint(out[u], j),
              tint(out[v], j + 1), tint(norm[v], j + 1), over)
          }
        }
      }
      ring = next
      norm = out
    }
    // Close the cut end so that nobody looks down the pipe.
    let n = normalize(path[last] - path[last - 1])
    if dot(n, view) > 0 {
      for j in 0..<17 { tri(path[last], ring[j], ring[j + 1], C(0.30, 0.16, 0.06, 1), C(0.14, 0.07, 0.025, 1), C(0.14, 0.07, 0.025, 1), over) }
    }
  }

  // Fibres standing out of a break. 'open' splays them.
  mutating func fray(_ p: V, _ along: V, _ r: Float, _ open: Float, _ long: Float) {
    guard r > 0.006, open > 0.01 else { return }
    let x = normalize(cross(abs(along.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0), along)), y = cross(along, x)
    for i in 0..<15 {
      let k = Float(i), a = k * 2.39996
      let ray = x * cos(a) + y * sin(a)
      let spread = (0.35 + 0.65 * abs(sin(7.3 * k))) * open
      let reach = long * (0.6 + 0.4 * abs(cos(3.9 * k)))
      let from = p + ray * (0.72 * r)
      let mid = from + along * (reach * 0.5) + ray * (reach * 0.42 * spread)
      let tip = from + along * (reach * 0.72) + ray * (reach * 1.05 * spread) - V(0, 0.16 * reach, 0)
      thread([from, mid, tip], 0.30 * r, i % 3 == 0 ? V(0.82, 0.55, 0.23) : V(0.50, 0.27, 0.090))
    }
  }

  // A sliver that always shows its width, tapering to a point.
  mutating func thread(_ q: [V], _ w: Float, _ tint: V, _ alpha: Float = 1) {
    for i in 1..<q.count {
      let side = cross(q[i] - q[i - 1], view)
      guard length_squared(side) > 1e-12 else { continue }
      let s = normalize(side)
      let a = s * (w * (1 - Float(i - 1) / Float(q.count - 1))), b = s * (w * (1 - Float(i) / Float(q.count - 1)))
      let lit = C(tint * 1.12, alpha), low = C(tint * 0.55, alpha)
      tile(q[i - 1] - a, q[i] - b, q[i] + b, q[i - 1] + a, low, low, lit, lit, 0.01)
    }
  }

  static func woven(_ k: [Knot], _ gap: Float) -> [Knot] {
    var run: [Float] = [0]
    for i in 1..<max(1, k.count) { run.append(run[i - 1] + length(k[i].p - k[i - 1].p)) }
    guard k.count > 2, let whole = run.last, whole > gap * 3 else { return [] }
    // Count from the free end, so the pattern rides on the cloth.
    let n = min(520, Int(whole / gap))
    var out = [Knot](), j = 0
    for i in 0...n {
      let d = i == 0 ? 0 : whole - gap * Float(n - i)
      while j < run.count - 2, run[j + 1] < d { j += 1 }
      let f = min(1, max(0, (d - run[j]) / max(1e-6, run[j + 1] - run[j])))
      out.append(Knot(
        p: k[j].p + (k[j + 1].p - k[j].p) * f, wide: k[j].wide + (k[j + 1].wide - k[j].wide) * f,
        half: k[j].half))
    }
    return out
  }
  static func even(_ line: [V], _ gap: Float) -> [V] {
    var run: [Float] = [0]
    for i in 1..<line.count { run.append(run[i - 1] + length(line[i] - line[i - 1])) }
    let whole = run[run.count - 1]
    guard whole > gap * 3 else { return [] }
    let n = min(460, Int(whole / gap))
    var out = [V](), j = 0
    for i in 0...n {
      let d = whole * Float(i) / Float(n)
      while j < run.count - 2, run[j + 1] < d { j += 1 }
      let f = (d - run[j]) / max(1e-6, run[j + 1] - run[j])
      out.append(line[j] + (line[j + 1] - line[j]) * min(1, max(0, f)))
    }
    return out
  }
}

extension BattleInk {
  mutating func drawBind(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let bond = Bond(beat) else { return false }
    guard !bond.missed, bond.age > 6 else { return true }
    if bond.wrap {
      sash(bond, root, target, view, axis)
    } else {
      snare(bond, root, target, view, axis)
    }
    return true
  }

  // Soft contact shadow under a line, fading as it leaves the ground.
  private mutating func grounded(_ line: [V], _ width: Float, _ depth: Float) {
    guard line.count > 2 else { return }
    let gap = max(1, line.count / 130)
    var last: (V, V, Float)?
    for i in stride(from: 0, to: line.count, by: gap) {
      let d = line[min(line.count - 1, i + 1)] - line[max(0, i - 1)]
      let flat = V(d.x, 0, d.z)
      guard length_squared(flat) > 1e-9 else { continue }
      let high = max(0, line[i].y)
      let q = V(line[i].x + 0.10 * high, 0.022, line[i].z + 0.12 * high)
      let w = normalize(cross(V(0, 1, 0), flat)) * (width * (1 + 1.3 * high))
      let a = depth * (1 - smooth(high, 0.05, 1.0))
      if let p = last {
        let x = C(0.010, 0.022, 0.008, p.2), y = C(0.010, 0.022, 0.008, a), o = C(0.010, 0.022, 0.008, 0)
        for s: Float in [-1, 1] {
          for (e, f, g) in [(p.0, q, q + w * s), (p.0, q + w * s, p.0 + p.1 * s)] {
            func tint(_ v: V) -> C { v == p.0 ? x : (v == q ? y : o) }
            vertices.append(Vertex(position: e, color: tint(e)))
            vertices.append(Vertex(position: f, color: tint(f)))
            vertices.append(Vertex(position: g, color: tint(g)))
          }
        }
      }
      last = (q, w, a)
    }
  }

  // Torn grass thrown out by a stamp or a jerk at ground level.
  private mutating func blades(_ at: V, _ t: Float, _ count: Int, _ radius: Float, _ power: Float, _ seed: Float) {
    guard t > 0, t < 34 else { return }
    for i in 0..<count {
      let k = Float(i) + seed * 17
      let a = k * 2.39996
      let out = V(cos(a), 0, sin(a))
      let speed = (0.020 + 0.026 * abs(sin(k * 5.1))) * power
      let rise = (0.040 + 0.046 * abs(sin(k * 3.7))) * power
      let y = 0.03 + rise * t - 0.0026 * t * t
      guard y > 0 else { continue }
      let p = V(at.x, y, at.z) + out * (radius + speed * t)
      let spin = 0.33 * t + k
      let long = (out * cos(spin) + V(0, 1, 0) * sin(spin)) * (0.055 + 0.022 * sin(k * 2))
      let wide = V(-out.z, 0.25, out.x) * 0.015
      let low = C(0.045, 0.115, 0.012, 1), lit = C(0.26, 0.44, 0.050, 1)
      quad(p - long, p + wide, p + long, p - wide, low, lit)
    }
  }

  // MARK: Wrap

  private mutating func sash(_ bond: Bond, _ root: V, _ target: V, _ view: V, _ axis: V) {
    let up = V(0, 1, 0)
    let far = cross(up, axis) * bond.side  // away from the camera for either user
    let base = target - up * 0.52
    let age = bond.age, h = bond.hit, run = bond.run
    let struck = h >= 0

    // Front of the line: one on the flank, two at the target, three all round.
    let sent = 0.35 * min(1, max(0, (age - 12) / 46)) + 0.65 * powf(min(1, max(0, (age - 12) / 46)), 2)
    let open = 1 - powf(1 - min(1, max(0, (age - 76) / 88)), 1.7)
    var front = sent + min(1, max(0, (age - 58) / 18)) + open
    front *= bond.hold
    if struck { front += (3 - front) * smooth(h, -1, bond.bite) }
    let peel = smooth(h, 25, 46)
    let home = smooth(h, 44, 66)
    if struck { front -= peel + home }
    let width = 0.088 * smooth(age, 10, 38) * smooth(bond.hold, 0, 0.35) * (1 - smooth(h, 58, 68)) * (1 - 0.12 * smooth(h, 0, 6))
    guard front > 0.02, width > 0.003 else { return }

    let taut = smooth(h, 0, 4) * (1 - smooth(h, 23, 31))
    var feed = smooth(age, 62, 116)
    feed += (1 - feed) * smooth(h, 0, 12)
    let held = smooth(age, 96, 132)
    let flank = root + far * 0.60 + up * 0.50
    let chest = root + axis * 0.22 + up * 0.46
    let start = flank + (chest - flank) * (struck ? max(held, smooth(h, 0, 4)) : held)

    // Tangent from the user's end to the hoop, on the far side.
    var line = V(base.x - start.x, 0, base.z - start.z)
    let gap = max(0.5, length(line))
    line /= gap
    let out = normalize(far - line * dot(far, line))
    func radius(_ v: Float) -> Float {
      let loose = 0.90 + 0.05 * sin(5.1 * v - 0.05 * run) - 0.05 * v
      let shut = smooth(h, bond.bite * v * 0.8, bond.bite * (1 + 0.9 * v))
      let tight = 0.485 - 0.030 * v - 0.050 * bond.squeeze
      return loose + (tight - loose) * shut + peel * (0.10 + 0.42 * v * v)
    }
    func level(_ v: Float, _ a: Float) -> Float {
      let loose = 0.24 + 0.56 * v + 0.11 * sin(a + 0.021 * run) + 0.03 * sin(2 * a - 0.06 * run)
      let shut = smooth(h, bond.bite * v * 0.8, bond.bite * (1 + 0.9 * v))
      return loose + (0.125 + 0.41 * v - loose) * shut + 0.16 * peel * v
    }
    let first = acosf(min(0.92, radius(0) / gap))
    func hoop(_ v: Float, _ turns: Float) -> V {
      let a = first + v * turns * 2 * .pi
      let r = radius(v)
      return base + (out * sin(a) - line * cos(a)) * r + up * level(v, a)
    }

    var knots = [Loom.Knot]()
    // Swirl round the user, consumed from its near end as the sash flies.
    if front > feed, feed < 1 {
      let stop = min(1, front)
      for i in 0..<64 {
        let u = feed + (stop - feed) * Float(i) / 64
        let a = Float.pi / 2 - 2 * .pi * 1.45 * (1 - u)
        let r = 0.62 + 0.10 * sin(3 * a + 0.09 * run)
        let p = root + (far * sin(a) - axis * cos(a)) * r + up * (0.16 + 0.34 * u + 0.09 * sin(2 * a + 0.1 * run))
        let lean = 0.35 * sin(a * 1.5 + 0.08 * run)
        knots.append(.init(p: p + (start - flank) * (u * u), wide: up + (far * sin(a) - axis * cos(a)) * lean, half: width))
      }
    }
    // Down the lane as a travelling helix that opens out near the hand.
    if front > 1 {
      let end = min(1, front - 1)
      let to = hoop(0, 0)
      let fly = smooth(age, 56, 72) * (1 - smooth(age, 122, 170)) * (1 - smooth(h, 0, 8))
      let wave = (0.10 + 0.17 * fly) * (1 - taut) + 0.13 * smooth(h, 38, 48)
      let spin = -0.16 * run + 0.34 * max(0, h - 24)
      for i in 0...78 {
        let x = end * Float(i) / 78
        let body = sin(.pi * min(1, x)) * (struck && peel > 0.9 ? 1 + 0.6 * x : 1)
        let a = 2 * .pi * (1.55 * x) + spin
        var p = start + (to - start) * x
        p += (up * cos(a) + out * sin(a)) * (wave * body)
        p.y -= 0.10 * body * (1 - taut)
        p += up * (0.018 * taut * sin(.pi * x) * sin(2.3 * h) * exp(-0.12 * h))
        let roll = (0.9 * sin(a * 0.8) + 0.4) * (1 - taut) * (1 - 0.6 * x)
        knots.append(.init(p: p, wide: up * cos(roll) + out * sin(roll), half: width))
      }
    }
    let round = min(1, max(0, front - 2))
    if round > 0 {
      let turns = 2.62 * round
      let n = max(6, Int(54 * turns))
      // Coming off, the last hoop has to run out exactly where the lane ends.
      let settle = struck ? smooth(h, 27, 43) : 1
      let last = 1 + (round - 1) * settle
      for i in 1...n {
        let v = Float(i) / Float(n)
        let a = first + v * turns * 2 * .pi
        let ray = out * sin(a) - line * cos(a)
        // While growing, a hoop keeps the place it will have when complete.
        let place = v * round
        let shift = v + (place - v) * settle
        let r = radius(shift)
        let p = base + ray * r + up * level(shift, a)
        let loose = 1 - smooth(h, 0, bond.bite)
        let lean = 0.55 * sin(a * 0.9 - 0.05 * run) * loose + 0.6 * peel * v
        knots.append(.init(p: p, wide: up + ray * lean, half: width))
      }
      // The loose end streams off behind the last turn.
      let tail = 0.62 * smooth(h, 1, 7) * smooth(round, 0, 0.30)
      if tail > 0.02 {
        let a = first + turns * 2 * .pi
        let ray = out * sin(a) - line * cos(a), dir = out * cos(a) + line * sin(a)
        let p = base + ray * radius(last) + up * level(last, a)
        for i in 1...18 {
          let u = Float(i) / 18, l = tail * u
          let flap = sin(7 * u - 0.75 * h) * 0.075 * u
          let q = p + dir * (l * 0.80) + ray * (0.10 * u + flap) + up * (flap * 0.8 - 0.42 * l * l * (1 - peel) + 0.05 * u)
          knots.append(.init(p: q, wide: up + ray * (0.5 * flap / 0.075) + dir * (0.3 * u), half: width))
        }
      }
    }
    // Round off the joints between the parts.
    if knots.count > 4 {
      for _ in 0..<5 {
        var prior = knots[0].p, turn = knots[0].wide
        for i in 1..<(knots.count - 1) {
          let here = knots[i].p, face = knots[i].wide
          knots[i].p = here * 0.5 + (prior + knots[i + 1].p) * 0.25
          knots[i].wide = face * 0.5 + (turn + knots[i + 1].wide) * 0.25
          prior = here
          turn = face
        }
      }
      for i in knots.indices { knots[i].p.y = max(knots[i].p.y, 0.05) }
    }
    grounded(knots.map(\.p), 0.12, 0.40)
    var loom = Loom(view)
    loom.sash(knots)

    let heart = base + up * 0.42
    // The bent grass also lights up in this tint, so keep it dark between blows.
    var glow = Impact(tint: C(0.02, 0.02, 0.015, 1))
    if struck {
      // Each lap slaps home a little after the one below it, and every
      // squeeze wrings gold thread and scraps of crimson out of the cloth.
      for (s, start, n) in [(Float(0), Float(0), 20), (1, 10, 26)] {
        let t = bond.t - start
        guard t >= 0, t < 34 else { continue }
        for i in 0..<n {
          let k = Float(i) + s * 31
          let a = k * 2.39996
          let ray = V(cos(a), 0, sin(a))
          let late = t - 2 * abs(sin(k * 1.7))
          guard late > 0 else { continue }
          let speed = 0.034 + 0.034 * abs(sin(k * 4.3))
          let reach = speed * 13 * (1 - exp(-late / 13))
          let y = 0.10 + 0.50 * abs(sin(k * 2.9)) + (0.034 + 0.028 * abs(cos(k * 3.3))) * late - 0.0021 * late * late
          guard y > 0.02 else { continue }
          let p = V(heart.x, base.y + y, heart.z) + ray * (0.50 + reach)
          let turn = 0.31 * late + k
          let live = 1 - smooth(late, 20, 32)
          guard live > 0.02 else { continue }
          let long = (ray * cos(turn) + up * sin(turn)) * (0.062 * live), side = cross(ray, up)
          if i % 3 == 0 {
            let w = (side * 0.8 + up * 0.3) * (0.026 * live)
            let lit = dot(normalize(cross(long, w)), loom.sun)
            let tint = V(0.62, 0.020, 0.036) * (0.42 + 0.70 * abs(lit))
            loom.tile(p - long, p - w, p + long, p + w, C(tint * 0.6, 1), C(tint, 1), C(tint * 1.2, 1), C(tint, 1))
          } else {
            loom.thread([p - long, p + side * (0.02 * live), p + long * 1.1], 0.0085, V(0.98, 0.62, 0.16))
          }
        }
        if t < 26 {
          glow = Impact(source: C(heart, t + 1), impulse: C(0, -1, 0, s == 0 ? 0.62 : 0.42), tint: C(0.46, 0.18, 0.09, 1) * (1 - 0.9 * smooth(t, 3, 14)) + C(0, 0, 0, 0.9 * smooth(t, 3, 14)))
        }
        blades(base, t, 12, 0.44, 0.72, s)
      }
      blades(base, h - 42, 14, 0.30, 0.66, 3)
    }
    loom.finish(&self)
    illuminate(glow)
    let ring = smooth(front, 2, 2.6) * (1 - smooth(h, 40, 56))
    let lead = knots.last?.p ?? root
    bend(
      axis, C(V(lead.x, 0.1, lead.z), 0.40 * smooth(age, 20, 50) * (1 - home)),
      C(V(base.x, 0.1, base.z), (0.22 + 0.42 * bond.squeeze) * ring),
      C(V(root.x, 0.1, root.z), 0.30 * Bond.pulse(age, 14, 40, 70, 104)))
  }

  // MARK: Bind

  private mutating func snare(_ bond: Bond, _ root: V, _ target: V, _ view: V, _ axis: V) {
    let up = V(0, 1, 0)
    let far = cross(up, axis) * bond.side
    let base = V(target.x, 0, target.z)
    let raised = max(0, target.y - 0.52)
    let age = bond.age, h = bond.hit, run = bond.run
    let struck = h >= 0
    let snap = Bond.snap, u = h - snap
    let thick: Float = 0.068
    let r = thick * smooth(age, 8, 24) * smooth(bond.hold, 0, 0.4) * (1 - 0.5 * smooth(u, 30, 41)) * (u < 41 ? 1 : 0)
    // Afterwards the grass closes over it.
    let sunk = 0.19 * smooth(u, 25, 41)
    guard r > 0.004 else { return }

    // Front of the line: one at the target, two when the ring is laid.
    var front = min(1, max(0, (age - 14) / 58)) + 1 - powf(1 - min(1, max(0, (age - 72) / 90)), 1.6)
    front *= bond.hold
    if struck { front += (2 - front) * smooth(h, -1, bond.bite) }
    guard front > 0.03 else { return }

    let start = root + axis * 0.24 + up * 0.40
    var line = V(base.x - start.x, 0, base.z - start.z)
    let gap = max(0.5, length(line))
    line /= gap
    let out = normalize(far - line * dot(far, line))
    let turns: Float = 2.62
    let broken = u > 0
    func shut(_ v: Float) -> Float { smooth(h, bond.bite * 0.30 * v, bond.bite * (1 + 0.40 * v)) }
    func radius(_ v: Float) -> Float {
      let creep = 0.09 * smooth(age, 150, 196) * bond.hold
      let laid = 1.06 - 0.38 * v - creep + 0.03 * sin(7 * v + 1)
      let tight = 0.468 - 0.02 * v - 0.055 * bond.squeeze
      let c = shut(v)
      let caught = laid + (tight - laid) * c
      return broken ? caught + (0.70 + 0.30 * v - caught) * Bond.out(u, 0, 15) : caught
    }
    func level(_ v: Float) -> Float {
      let c = shut(v)
      var y = r + (0.135 + 2.12 * thick * turns * v + raised - r) * c + 0.20 * Bond.arc(c, 0, 1) * v
      if broken { y -= 0.0062 * u * u }
      return max(y, r) - sunk
    }
    let first = acosf(min(0.94, radius(0) / gap))
    func hoop(_ v: Float) -> V {
      let a = first + v * turns * 2 * .pi
      return base + (out * sin(a) - line * cos(a)) * radius(v) + up * level(v)
    }

    // The lead: paid out through the grass, then lifted, then a bar.
    let slack = smooth(age, 150, 198) * bond.hold
    let taut = struck ? max(0.62 * slack, smooth(h, 0, 3.5)) : 0.62 * slack
    let entry = hoop(0)
    let sag = 0.30 * (1 - smooth(h, 0, 3.5)) + 0.07 * (1 - min(1, bond.squeeze)) * smooth(h, 8, 12)
    func lead(_ x: Float) -> V {
      let straight = start + (entry - start) * x
      let lie = 1 - smooth(x, 0, 0.32)
      var low = straight
      low.y = r + (start.y - r) * powf(lie, 1.4)
      low += out * (0.24 * sin(2 * .pi * 1.25 * x - 0.035 * min(run, 150)) * sin(.pi * min(1, x)))
      var high = straight - up * (sag * 4 * x * (1 - x))
      let ring = sin(.pi * x) * (sin(2.6 * h) * exp(-0.16 * h) + 0.45 * sin(2.9 * (h - 15)) * (h > 15 ? exp(-0.2 * (h - 15)) : 0)
        + 0.45 * sin(3.1 * (h - 26)) * (h > 26 ? exp(-0.2 * (h - 26)) : 0))
      if struck { high += (up + out * 0.4) * (0.045 * ring) }
      high.y = max(high.y, r)
      var p = low + (high - low) * taut
      p.y = max(p.y, r)
      return p
    }

    var loom = Loom(view)
    let cut: Float = 0.50
    var lines = [[V]]()
    // The body of the ring, with a free end lying clear of the last turn.
    var coil = [V]()
    let round = min(1, max(0, front - 1))
    if round > 0 {
      let n = max(8, Int(170 * round))
      for i in 0...n { coil.append(hoop(round * Float(i) / Float(n))) }
      let c = shut(1) * (broken ? 1 - smooth(u, 0, 10) : 1)
      if round > 0.98, let p = coil.last {
        let a = first + turns * 2 * .pi
        let ray = out * sin(a) - line * cos(a), dir = out * cos(a) + line * sin(a)
        let grow = 0.36 * smooth(round, 0.98, 1)
        for i in 1...9 {
          let f = Float(i) / 9, l = grow * f
          var q = p + dir * (l * 0.85) + ray * (0.16 * f * f + 0.10 * c * f)
          q.y = max(r - sunk, q.y + c * (0.16 * f - 0.34 * f * f + 0.03 * sin(1.4 * h) * f * bond.squeeze))
          coil.append(q)
        }
      }
    }
    if !broken {
      let stop = min(1, front)
      var whole = (0...70).map { lead(stop * Float($0) / 70) }
      whole += coil.dropFirst()
      for _ in 0..<4 {
        for i in 1..<max(2, whole.count - 1) { whole[i] = whole[i] * 0.5 + (whole[i - 1] + whole[i + 1]) * 0.25 }
      }
      lines = [whole]
      loom.cable(whole, r, whipped: true)
    } else {
      // The user's half cracks back over its head and drops across the grass.
      let long = gap * cut
      let whip = 2.75 * Bond.pulse(u, 0, 5, 7, 17) - 0.55 * smooth(u, 8, 18)
      var p = start
      p.y += (r - p.y) * smooth(u, 13, 24)
      var half = [p - up * sunk]
      for i in 1...40 {
        let f = Float(i) / 40
        let a = whip * powf(f, 0.8) + 0.10 * sin(9 * f - u) * (1 - smooth(u, 10, 22))
        p += (line * cos(a) + up * sin(a) + out * (0.20 * sin(4 * f) * smooth(u, 6, 18))) * (long / 40)
        p.y = max(p.y, r)
        half.append(p - up * sunk)
      }
      // The other half goes slack from the break inward.
      var rest = [V]()
      for i in 0...30 {
        let f = Float(i) / 30
        var q = lead(1 - (1 - cut) * f)
        q += line * (0.34 * f * Bond.out(u, 0, 9)) + out * (0.20 * sin(3.6 * f) * smooth(u, 0, 14))
        q.y = max(r - sunk, q.y - 0.0070 * u * u * (0.5 + 0.8 * f) + 0.20 * f * Bond.arc(u, 0, 11))
        rest.append(q)
      }
      let ring: [V] = Array(rest.reversed()) + Array(coil.dropFirst())
      lines = [half, ring]
      loom.cable(half, r)
      loom.cable(ring, r, whipped: true)
      let open = smooth(u, 0, 5)
      loom.fray(half[40], normalize(half[40] - half[37]), r, open, 0.24)
      loom.fray(rest[30], normalize(rest[30] - rest[27]), r, open, 0.24)
    }
    // Two seizing turns where the lead passes through its own eye.
    let knot = shut(0) * smooth(front, 1.5, 2) * (1 - smooth(u, 2, 7))
    if knot > 0.05 {
      let along = normalize(entry - lead(0.93))
      let x = normalize(cross(up, along)), y = cross(along, x)
      for k in 0..<2 {
        let c = lead(0.965 - 0.055 * Float(k)) - up * (broken ? 0.0062 * u * u : 0)
        var turn = [V]()
        for i in 0...26 {
          let a = Float(i) / 26 * 2 * .pi
          var q = c + (x * cos(a) + y * sin(a)) * (1.75 * r * knot) + along * (0.02 * sin(a))
          q.y = max(q.y, 0.6 * r)
          turn.append(q)
        }
        loom.cable(turn, r * 0.70 * knot, over: 0.03)
      }
    }
    for l in lines { grounded(l, 0.14, 0.62 * min(1, r / thick) * (1 - smooth(u, 25, 36))) }

    var glow = Impact(tint: C(0.02, 0.02, 0.015, 1))
    let heart = base + up * (0.42 + raised)
    if struck {
      for (i, at) in Bond.heaves.enumerated() {
        let k = Float(i), t = h - (i == 0 ? bond.bite : at)
        guard t >= 0 else { continue }
        lint(&loom, heart, t, 16, 0.50, k, axis: up)
        if t < 11 + (i == 2 ? 20 : 0) {
          glow = Impact(source: C(heart, t + 1), impulse: C(0, -1, 0, i == 0 ? 0.72 : 0.44), tint: C(0.46, 0.29, 0.12, 1) * (1 - 0.9 * smooth(t, 3, 12)) + C(0, 0, 0, 0.9 * smooth(t, 3, 12)))
        }
        blades(base, t, i == 0 ? 22 : 10, 0.46, i == 0 ? 1 : 0.7, k)
        // The user's heels tear the turf at the same moment.
        blades(root + axis * 0.10, h - at - 1, 9, 0.24, 0.66, 5 + k)
      }
      if broken {
        let p = start + (entry - start) * cut
        lint(&loom, p, u, 34, 0.02, 9, axis: line)
        blades(root - axis * 0.10, u - 10, 16, 0.26, 0.8, 11)
        blades(base, u - 13, 14, 0.34, 0.74, 13)
        if u < 24 { glow = Impact(source: C(p, u + 1), impulse: C(axis, 0.36), tint: C(0.42, 0.29, 0.13, 1) * (1 - 0.9 * smooth(u, 3, 14)) + C(0, 0, 0, 0.9 * smooth(u, 3, 14))) }
      }
    }
    loom.finish(&self)
    illuminate(glow)
    let tip = lines.last?.last ?? root
    let crawl = smooth(age, 16, 34) * (1 - smooth(age, 150, 172)) * (struck ? 0 : 1)
    bend(
      axis, C(V(tip.x, 0.08, tip.z), 0.62 * crawl),
      C(V(base.x, 0.08, base.z), struck ? 0.25 + 0.55 * min(1, bond.squeeze) * (1 - smooth(u, 20, 38)) - 0.25 * smooth(u, 20, 38) : 0),
      C(V(root.x, 0.08, root.z), struck ? 0.45 * (1 - smooth(u, 10, 34)) : 0.30 * Bond.pulse(age, 8, 20, 30, 60)))
  }

  // Hemp dust and broken yarn shaken out of a line under load.
  private mutating func lint(
    _ loom: inout Loom, _ at: V, _ t: Float, _ count: Int, _ ring: Float, _ seed: Float, axis: V
  ) {
    guard t < 30 else { return }
    let x = normalize(cross(abs(axis.y) < 0.9 ? V(0, 1, 0) : V(0.8, 0, -0.6), axis)), y = cross(axis, x)
    for i in 0..<count {
      let k = Float(i) + seed * 23
      let a = k * 2.39996
      let ray = x * cos(a) + y * sin(a)
      let push = (0.030 + 0.045 * abs(sin(k * 4.1))) * 11 * (1 - exp(-t / 11))
      var p = at + ray * (ring + push) + axis * (0.20 * sin(k * 5.3) + 0.012 * t * cos(k * 2.2))
      p.y += (0.022 + 0.02 * abs(cos(k))) * t - 0.0021 * t * t
      guard p.y > 0.02 else { continue }
      let turn = 0.27 * t + k, live = 1 - smooth(t, 16, 29)
      let long = (ray * cos(turn) + V(0, 1, 0) * sin(turn)) * ((0.045 + 0.04 * abs(sin(k * 7))) * live)
      let curl = cross(long, axis) * 0.35
      loom.thread([p - long, p + curl, p + long], 0.0095, i % 2 == 0 ? V(0.90, 0.62, 0.27) : V(0.52, 0.29, 0.10))
    }
  }
}
