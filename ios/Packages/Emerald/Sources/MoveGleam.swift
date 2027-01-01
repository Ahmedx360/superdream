import simd

// Psybeam focuses through a floating lens. Psywave carries the target on a rising front.
private struct Gleam {
  static let cinch: Float = 6  // the beam enters the chest
  static let crest: Float = 8  // the swell stands under the feet
  static let catchUp: Float = 25  // back down on the second, smaller swell
  let beam: Bool
  let age, h, side, span: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "psybeam": beam = true
    case "psywave": beam = false
    default: return nil
    }
    age = beat.age
    h = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && h >= 0
    span = beat.gleamSpan
  }

  var time: Float { age + max(0, h) }
  var kept: Float { 1 - smooth(age, 226, 260) }
  // An early result finishes the setup in the few ticks before the blow.
  func cue(_ a: Float, _ b: Float, by late: Float = 4) -> Float {
    let set = smooth(age, a, b) * kept
    return set + (1 - set) * smooth(h, 0, late)
  }
  func envelope(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d)) * (1 - smooth(h, 0, 5))
  }
  func strike(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(h, a, b) * (1 - smooth(h, c, d))
  }
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Pulse spacing. The caster bobs on the same clock.
  static let pace: Float = 0.128
  var swing: Float { sin(time * Self.pace) }

  // Local x crosses the stance, y runs down the lane.
  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if beam {
      // Draw the light in, nod it into the glass, then lean on the beam.
      let draw = envelope(5, 38, 48, 66)
      let nod = envelope(54, 68, 72, 88)
      let aim = envelope(78, 104, 226, 260)
      let sway = aim * sin(age * 0.074)
      let sink = envelope(172, 199, 226, 260) * 0.72 + strike(0, 2, 2.5, Self.cinch) * 0.45
      let drive = strike(3.5, Self.cinch, 11, 25)
      let kick = strike(7, 15, 18, 39)
      let settle = strike(30, 37, 41, span - 4)
      p.position.y = -0.13 * draw + 0.05 * nod + 0.12 * aim - 0.05 * sink + 0.11 * drive - 0.20 * kick
      p.position.x = side * (0.06 * draw - 0.03 * sway)
      p.tilt = -0.17 * draw + 0.20 * nod + 0.07 * aim + 0.02 * sway
      p.tilt += -0.13 * sink + 0.21 * drive - 0.12 * kick + 0.09 * settle
      p.yaw = side * (0.30 * draw - 0.10 * nod + 0.07 * sway - 0.12 * drive)
      p.action.x = 0.17 * draw + 0.12 * nod + 0.20 * sink + 0.12 * settle
      p.action.y = 0.45 * nod + 0.34 * aim + 0.66 * drive
      p.action.z = side * (0.07 * draw - 0.05 * sway - 0.05 * kick)
      p.flash = 0.10 * nod + 0.16 * drive
    } else {
      // Crouch and listen, then let the swell carry the body up and down.
      let hush = envelope(4, 26, 32, 50)
      let raise = envelope(38, 58, 64, 88)
      let ride = envelope(62, 104, 226, 260)
      let beat = ride * swing
      let hop = envelope(177, 198, 226, 260) * 0.60 + Self.arc(h, 0, 4) * 0.56
      let stamp = strike(2, 4, 7, 18)
      let hold = strike(9, 17, 28, 42)
      let settle = strike(34, 40, 44, span - 4)
      p.position.y = -0.06 * hush + 0.06 * raise + 0.08 * ride + 0.03 * beat + 0.16 * stamp + 0.05 * hold
      p.position.x = side * 0.05 * ride * sin(time * Self.pace * 0.5)
      p.tilt = 0.17 * hush - 0.14 * raise + 0.07 * beat - 0.10 * hop + 0.24 * stamp - 0.10 * hold
      p.tilt += 0.08 * settle
      p.yaw = side * (0.14 * hush + 0.15 * ride * sin(time * Self.pace * 0.5) - 0.12 * hold)
      p.action.x = 0.24 * hush - 0.06 * beat + 0.28 * stamp + 0.12 * settle
      p.action.y = 0.62 * raise + 0.26 * ride + 0.12 * beat + 0.70 * hop + 0.36 * hold
      p.action.z = side * (0.10 * ride * sin(time * Self.pace * 0.5) - 0.06 * hold)
      p.lift = 0.045 * ride * (1 + swing) + 0.24 * hop
      p.flash = 0.10 * stamp
    }
    p.lift += 0.37 * abs(p.tilt) + 0.22 * abs(p.action.z)
    return p
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if h >= 0 {
      let home: Float = knockout ? 0 : smooth(h, 42, span - 3)
      let step = 4 * home * (1 - home)
      if beam {
        let grip = strike(0, 4, 5, 8)
        let pierce = strike(5, 7.5, 20, 31)
        let recoil = Self.arc(h, Self.cinch, 21)
        // Out of step with itself: the feet and the head sway at two rates.
        let daze = strike(22, 29, 40, span - 3)
        let reel = daze * sin((h - 22) * 0.27)
        let push = 0.46 * (1 - powf(1 - smooth(h, Self.cinch, 25), 3))
        p.position.y = 0.07 * grip - push * (1 - home) - 0.04 * reel
        p.position.x = side * (0.08 * recoil + 0.13 * reel)
        p.tilt = 0.10 * grip - 0.24 * pierce - 0.12 * recoil + 0.09 * daze * cos((h - 22) * 0.21)
        p.yaw = side * (0.30 * pierce + 0.42 * reel - 0.10 * step)
        p.action.x = 0.24 * grip - 0.08 * pierce + 0.13 * daze
        p.action.y = 0.30 * pierce
        p.action.z = side * (0.12 * recoil - 0.17 * reel)
        p.lift = 0.23 * recoil + 0.07 * step
        p.flash = 0.10 * grip + 0.36 * strike(5, 7, 12, 23)
      } else {
        // The swell lifts first and throws second. Two bobs on the way out.
        let rise = smooth(h, 6, Self.crest + 1)
        let air = min(1, max(0, (h - 6) / (Self.catchUp - 6)))
        let toss = 4 * air * (1 - air)
        let land = strike(Self.catchUp - 1, Self.catchUp + 1, 27, 33)
        let bob = Self.arc(h, Self.catchUp + 1, 36)
        let small = Self.arc(h, 36, 43)
        p.position.y = -0.40 * smooth(h, 6, 27) * (1 - home)
        p.position.x = side * (0.10 * toss - 0.05 * bob)
        p.lift = 0.64 * toss + 0.13 * bob + 0.035 * small + 0.06 * step
        p.tilt = -0.46 * rise * (1 - smooth(h, 13, 25)) + 0.18 * land - 0.11 * bob + 0.06 * small
        p.yaw = side * (0.42 * toss - 0.16 * bob - 0.09 * step)
        p.action.x = 0.24 * strike(4, 6, 7, 11) + 0.30 * land + 0.10 * small
        p.action.y = 0.52 * toss
        p.action.z = side * (0.34 * toss - 0.15 * bob + 0.06 * small)
        p.flash = 0.32 * strike(5, 7, 10, 19)
      }
      p.lift += 0.37 * abs(p.tilt) * (1 - smooth(p.lift, 0, 0.4))
      if knockout {
        p.flash += smooth(h, 42, 66)
        p.lift += 0.57 * smooth(h, 44, 82)
        p.scale *= 1 - smooth(h, 56, 82)
      }
    }
    return p
  }
}

extension BattleBeat {
  var gleamSpan: Float { knockout ? 90 : 60 }

  func poseGleam(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Gleam(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? move.caster() : move.receiver()
    p.position += V2(forward.y, -forward.x) * q.position.x + forward * q.position.y
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= q.scale
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

// MARK: - Solid ink

// The ink pass reads depth but does not write it, so the pieces of one effect
// have to be laid down back to front. Gather faces first, sort once, then paint.
private struct GleamMesh {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  let view: V
  private var points = [V]()
  private var tints = [C]()
  private var keys = [(Float, Int32)]()
  static let sun = simd_normalize(SIMD3<Float>(-0.57, 0.77, 0.29))

  init(_ view: V) {
    self.view = view
    points.reserveCapacity(9000)
    tints.reserveCapacity(9000)
    keys.reserveCapacity(3000)
  }

  mutating func tri(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C) {
    keys.append((dot(a + b + c, view) / 3, Int32(points.count)))
    points.append(a); points.append(b); points.append(c)
    tints.append(x); tints.append(y); tints.append(z)
  }

  // Join successive sections, sharing the tint and opacity at every seam.
  typealias Row = [(V, C)]

  mutating func join(_ a: Row, _ b: Row) {
    guard !a.isEmpty else { return }
    for i in 1..<a.count {
      let (p, x) = a[i - 1]
      let (q, y) = a[i]
      let (r, z) = b[i]
      let (s, w) = b[i - 1]
      tri(p, q, r, x, y, z)
      tri(r, s, p, z, w, x)
    }
  }

  mutating func paint(_ ink: inout BattleInk) {
    keys.sort { $0.0 < $1.0 }
    for (_, i) in keys {
      for k in Int(i)..<Int(i) + 3 {
        ink.vertices.append(BattleInk.Vertex(position: points[k], color: tints[k]))
      }
    }
  }

  static func shade(_ n: V) -> Float { 0.42 + 0.58 * smooth(dot(n, sun), -0.7, 1) }

  // A four sided chip, lit per facet.
  mutating func chip(_ p: V, _ long: V, _ wide: V, _ deep: V, _ tint: C, _ hot: Float = 0.3) {
    var a = wide
    for b in [deep, -wide, -deep, wide] {
      for tip in [long, -long] {
        var n = cross(b - a, tip - a)
        if dot(n, a + tip) < 0 { n = -n }
        guard dot(n, view) > 0, length_squared(n) > 1e-14 else { continue }
        n = normalize(n)
        let glint = powf(max(0, dot(n, normalize(Self.sun + view))), 14)
        let base = tint * C(repeating: 0.35 + 0.75 * Self.shade(n))
        let rgb = simd_min(base + C(1, 1, 1, 0) * (hot * glint + 0.08), C(repeating: 1.1))
        let body = C(rgb.x, rgb.y, rgb.z, tint.w)
        tri(p + a, p + b, p + tip, body, body, simd_min(body * C(1.25, 1.25, 1.25, 1) + C(0.1, 0.1, 0.1, 0), C(repeating: 1.1)))
      }
      a = b
    }
  }
}

extension BattleInk {
  private static let spectrum: [C] = [
    C(1, 0.045, 0.10, 1), C(1, 0.29, 0.015, 1), C(1, 0.78, 0.03, 1),
    C(0.07, 0.86, 0.23, 1), C(0.03, 0.42, 1, 1), C(0.50, 0.07, 1, 1),
  ]

  mutating func drawGleam(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Gleam(beat) else { return false }
    guard !beat.missed, f.h < f.span - 1 else { return true }
    let up = V(0, 1, 0)
    // Undo both poses so that nothing detached from a body moves with it.
    // Receiver x is measured from its own forward, which points back up the lane.
    let across = V(axis.z, 0, -axis.x)
    let c = f.caster()
    let base = root - across * c.position.x - axis * c.position.y - up * c.lift
    let q = f.receiver()
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw
    let nose = V(sin(yaw), 0, cos(yaw))
    let socket = up * (0.52 * cos(q.tilt)) + nose * (0.52 * sin(q.tilt))
    let mark = target - socket * q.scale + across * q.position.x + axis * q.position.y - up * q.lift
    let near = dot(across, view) > 0 ? across : -across
    if f.beam {
      psybeam(f, base, mark, target, axis, near, view)
    } else {
      psywave(f, base, mark, axis, near, view)
    }
    return true
  }

  // MARK: Psybeam

  private mutating func psybeam(
    _ f: Gleam, _ base: V, _ mark: V, _ body: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let t = f.age
    let h = f.h
    let b = h - Gleam.cinch
    var mesh = GleamMesh(view)
    let lock = f.cue(16, 66, by: 3)
    let fed = f.cue(72, 98)
    let reach = f.cue(92, 158, by: 4)
    let tight = smooth(h, 0, 5)
    let pour = smooth(h, 2, Gleam.cinch) * (1 - smooth(b, 12, 22))
    let recoil = f.strike(5, 9, 15, 34)
    let spin = f.time * 0.062 + 0.9 * smooth(h, 0, 30)
    let hover = 0.018 * sin(f.time * 0.09)
    let lens = base + axis * (0.82 - 0.16 * recoil) + up * (0.71 + hover)
    // Follow the socket during recoil so the incident and dispersed rays meet.
    let focus = smooth(h, 3, Gleam.cinch)
    let chest = mark + up * 0.60 + (body - mark - up * 0.60) * focus
    let lane = chest - lens
    let length = simd_length(lane)
    let along = lane / length
    let lateral = normalize(cross(along, up))
    let high = cross(lateral, along)
    let mouth = lens + along * (0.10 * lock)
    let white = C(1, 0.98, 0.94, 1)

    // The advancing focus brushes the grass before the discharge.
    let advance = reach * (1 - smooth(h, 4, 9))
    if b >= 0 {
      illuminate(
        Impact(
          source: C(chest - axis * 0.22, b + 1),
          impulse: C(normalize(axis - up * 0.1), 1.0), tint: C(1, 0.62, 0.92, 1)))
    } else {
      illuminate(Impact(tint: C(0.72, 0.42, 1, 1)))
    }
    let out = smooth(b, 0, 18)
    bend(
      axis, C(lens - up * 0.4, 0.10 * lock * (1 - smooth(h, 17, 36))),
      C(base + axis * (0.82 + reach * (length - 0.55)), 0.22 * advance),
      C(mark + axis * (0.2 + 1.5 * out) + up * 0.1, 0.92 * f.strike(5, 8, 14, 32)))

    // Loose light: motes climb out of the meadow and wind into the back of the lens.
    for i in 0..<10 {
      let k = Float(i)
      let u = (t - 14 - 6.8 * k) / 34
      guard u > 0, u < 1, h < 0 else { continue }
      let a = 2.4 * k + 3.4 * u
      let r = 0.72 * (1 - u) * (1 - u) + 0.02
      let start = V(lens.x, base.y + 0.08, lens.z) - axis * 0.25
      let p =
        start + (lens - axis * 0.2 - start) * (u * u * (3 - 2 * u))
        + (axis * cos(a) + near * sin(a)) * r
      let s = sin(.pi * min(1, u * 1.06)) * 0.030
      let hue = Self.spectrum[i % 6]
      mesh.chip(p, up * (s * 1.7), axis * s, near * s, hue * 0.45 + white * 0.55)
    }

    let normal = normalize(cross(along, view))
    let feed = fed * (1 - smooth(b, 8, 13))
    gleamLens(&mesh, f, lens, along, lateral, high, lock, feed, spin, pour)

    // A single continuous optical profile. Warm and cool fringes separate
    // at the glass and reunite at the focus just short of the receiver.
    let gone = smooth(b, 11, 22)
    let distance = length - 0.10 * lock
    let front = reach * (distance - 0.54 * (1 - tight))
    var path = [V]()
    var widths = [V]()
    if front > 0.001, gone < 1 {
      var last = GleamMesh.Row()
      let strength = smooth(front, 0, 0.28) * (1 - gone)
      for j in 0...36 {
        let u = Float(j) / 36
        let z = front * (gone + (1 - gone) * u)
        let phase = z * 3.6 - f.time * 0.15
        let surge = exp(-40 * powf(z / distance - smooth(h, 1, 7), 2))
        let waist = sin(.pi * u)
        let dispersion = (0.052 + 0.029 * cos(phase)) * waist * (1 - 0.65 * tight)
        let radius = (0.036 + dispersion + 0.041 * pour + 0.044 * surge * pour) * strength
        let tail = 1 - gone * (1 - smooth(u, 0, 0.22))
        let tip = 1 - (1 - tight) * smooth(u, 0.84, 1)
        let w = normal * (radius * tail * (0.32 + 0.68 * tip))
        let p = mouth + along * z + normal * (0.016 * waist * sin(phase) * (1 - tight))
        let light = strength * tail * (0.68 + 0.32 * tip)
        let core = C(1, 0.99, 0.96, light)
        var row = GleamMesh.Row()
        for sign: Float in [-1, 1] {
          let shift = 0.5 + 0.5 * sin(phase + sign)
          let hue =
            sign < 0 ? V(1, 0.15 + 0.46 * shift, 0.34) : V(0.33 * shift, 0.87 - 0.56 * shift, 1)
          let edge = w * (sign * (1 + 0.18 * shift))
          let fringe: GleamMesh.Row = [
            (p + edge * 2.45, C(hue, 0)), (p + edge * 1.24, C(hue, 0.24 * light)),
            (p + edge * 0.86, C(hue, 0.93 * light)), (p + edge * 0.44, core),
          ]
          if sign < 0 {
            row = fringe
          } else {
            row.append(contentsOf: fringe.reversed())
          }
        }
        mesh.join(last, row)
        last = row
        path.append(p)
        widths.append(w * (0.57 + 0.21 * pour))
      }
    }

    // Light spreads again behind the receiver. The red edge opens first,
    // then the trailing violet peels away as the shaft goes dark.
    let exit = chest + along * 0.06
    let shut = smooth(b, 17, 32)
    if b > 0, shut < 1 {
      var last = GleamMesh.Row()
      for k in 0...14 {
        let v = Float(k) / 14
        let open = smooth(b, 1.8 * v, 6 + 4 * v)
        let lean = (1.04 - 1.47 * v) * (0.32 + 0.68 * open)
        let ray = normalize(axis * cos(lean) + up * sin(lean) + near * (0.41 * v - 0.27))
        var far = (1.43 - 0.32 * v * v) * open
        if ray.y < 0 { far = min(far, (exit.y - base.y - 0.05) / -ray.y) }
        let slot = min(4.999, max(0, 6 * v - 0.5))
        let i = Int(slot)
        let hue = Self.spectrum[i] + (Self.spectrum[i + 1] - Self.spectrum[i]) * (slot - Float(i))
        let fade = smooth(min(v, 1 - v), 0, 0.16) * open * (1 - shut)
        let slip = smooth(shut, 0.2 * v, 1)
        var row = GleamMesh.Row()
        for j in 0...12 {
          let u = Float(j) / 12
          let z = slip + (1 - slip) * u
          let p = exit + ray * (z * far)
          var tint = hue + (white - hue) * (0.84 * (1 - smooth(z, 0.15, 0.52)))
          tint.w = fade * (1 - smooth(z, 0.34, 1)) * (1 - shut * (1 - smooth(u, 0, 0.3)))
          row.append((p, tint))
        }
        mesh.join(last, row)
        last = row
      }
    }

    // Colour left lying on the grass, wide to narrow, violet nearest the feet.
    let stain = smooth(b, 3, 10) * (1 - smooth(h, 34, f.span - 3))
    if stain > 0 {
      for k in 0..<6 {
        let seed = Float(k)
        let p = V(mark.x, base.y + 0.035, mark.z) + axis * (0.72 + 0.19 * (5 - seed)) + near * 0.05
        let hue = Self.spectrum[k]
        let long = near * (0.34 + 0.035 * (5 - seed)), wide = axis * 0.10
        let core = C(hue.x, hue.y, hue.z, 0.62 * stain), rim = C(hue.x, hue.y, hue.z, 0)
        for i in 0..<14 {
          let a = Float(i) * (.pi / 7), c = a + .pi / 7
          vertices.append(Vertex(position: p, color: core))
          vertices.append(Vertex(position: p + long * cos(a) + wide * sin(a), color: rim))
          vertices.append(Vertex(position: p + long * cos(c) + wide * sin(c), color: rim))
        }
      }
    }

    // Splinters, two bounces, then gone.
    if b > 0 {
      for i in 0..<12 {
        let k = Float(i)
        let a = 2.4 * k
        let speed = 0.55 + 0.75 * abs(sin(4.7 * k))
        let throwOut = axis * (0.45 + 0.75 * abs(cos(3.1 * k))) + near * (0.8 * sin(a))
        let p = gleamFall(
          mark + up * 0.60, throwOut * speed, 0.030 + 0.034 * abs(cos(5.3 * k)), b, base.y + 0.05)
        let s = (0.020 + 0.026 * abs(sin(7.9 * k))) * smooth(b, 0, 2) * (1 - smooth(h, 40 + 6 * sin(k), f.span - 2))
        guard s > 0.001 else { continue }
        let r = a + 0.34 * min(b, 34)
        let long = normalize(axis * cos(r) + up * sin(r) + near * 0.3)
        let wide = normalize(cross(long, near))
        mesh.chip(p, long * (s * 2), wide * s, cross(long, wide) * (s * 0.8), Self.spectrum[i % 6], 0.9)
      }
    }
    // A few lingering flecks track the daze.
    let daze = f.strike(23, 30, 37, 51)
    if daze > 0 {
      let crown = body + up * 0.42
      for k in 0..<6 {
        let a = Float(k) * (.pi / 3) + h * 0.17
        let r = 0.50 * (0.6 + 0.4 * daze)
        let p = crown + axis * (r * cos(a)) + near * (r * sin(a)) + up * (0.07 * sin(2 * a + h * 0.1))
        let go = axis * -sin(a) + near * cos(a)
        let s = 0.033 * daze
        mesh.chip(p, go * (s * 2.1), up * s, cross(go, up) * s, Self.spectrum[k], 0.8)
      }
    }
    mesh.paint(&self)

    // The incident ray spreads in the lens and meets again at its front surface.
    if feed > 0 {
      let brow = base + axis * 0.20 + up * 0.78
      let back = lens - along * 0.10
      let w = normal * (0.032 * feed)
      strip([brow, (brow + back) * 0.5, back], [w * 0.4, w, w], C(0.85, 0.87, 1, feed), 1)
      for side: Float in [-1, 1] {
        let cut = lens + normal * (side * (0.09 + 0.035 * sin(spin)))
        let tint = side < 0 ? C(1, 0.58, 0.42, feed) : C(0.45, 0.91, 1, feed)
        strip([back, cut, mouth], [w * 0.6, w, w * 0.6], tint, 1)
      }
    }
    if !path.isEmpty {
      strip(path, widths, C(0.89, 0.96, 1, (0.64 + 0.36 * pour) * (1 - gone)), 1)
    }
    let star = 0.56 * f.strike(5, 7, 9, 16)
    if star > 0 {
      let face = chest - along * 0.30 + view * 0.12
      for i in 0..<4 {
        let a = Float(i) * (.pi / 4) + 0.3
        let r = normalize(cross(up, view))
        let ray = (r * cos(a) + cross(view, r) * sin(a)) * (star * (i.isMultiple(of: 2) ? 1 : 0.6))
        let n = normalize(cross(ray + view * 1e-4, view)) * (0.05 * star)
        strip([face - ray, face, face + ray], [.zero, n, .zero], C(1, 0.9, 1, star), 1)
      }
    }
  }

  // Closed form throw with two dying bounces. Works at any tick, in any order.
  private func gleamFall(_ p: V, _ v: V, _ rise: Float, _ t: Float, _ floor: Float) -> V {
    let g: Float = 0.0042
    let fall = (rise + sqrt(rise * rise + 2 * g * max(0.01, p.y - floor))) / g
    let slide = 1 - exp(-t / 19)
    var q = p + v * slide
    if t < fall {
      q.y = p.y + rise * t - 0.5 * g * t * t
    } else {
      let hop = 0.42 * (g * fall - rise)
      let one = 2 * hop / g
      let u = t - fall
      q.y = floor + (u < one ? hop * u - 0.5 * g * u * u : 0)
    }
    return q
  }

  // Two shallow caps meet at a polished rim. Sweep the reflection around
  // the glass as it seats, then close the aperture behind the departing light.
  private func gleamLens(
    _ mesh: inout GleamMesh, _ f: Gleam, _ p: V, _ along: V, _ x: V, _ y: V,
    _ lock: Float, _ feed: Float, _ spin: Float, _ pour: Float
  ) {
    let size = lock * (1 - smooth(f.h, 17, 36))
    guard size > 0.001 else { return }
    let snap = f.envelope(55, 67, 69, 82)
    let radius = (0.218 + 0.035 * snap + 0.024 * feed - 0.035 * pour) * size
    let turn = 0.55 * (1 - lock) + 0.08 * sin(spin)
    let axis = along * cos(turn) + x * sin(turn)
    let across = x * cos(turn) - along * sin(turn)
    var last = GleamMesh.Row()
    for j in 0...32 {
      let a = Float(j) * (.pi / 16)
      let radial = across * cos(a) + y * sin(a)
      let catchLight = powf(abs(cos(a - spin * 0.65)), 12)
      let warm = 0.5 + 0.5 * sin(a + 0.4 * sin(spin))
      let hue = V(0.26, 0.76, 1) + V(0.74, -0.43, -0.41) * warm
      let shine = V(1, 0.99, 0.94)
      let rim = p + radial * radius
      let edge = shine * (0.67 + 0.33 * catchLight) + hue * 0.33
      let center = C(shine, 0.16 + 0.42 * feed + 0.38 * pour)
      let cap = axis * (0.10 * size)
      let inner = p + radial * (radius * 0.78)
      let tint = C(hue + shine * (0.13 + 0.52 * catchLight), 0.28 + 0.23 * catchLight)
      let row: GleamMesh.Row = [
        (p - cap, center), (inner - cap * 0.55, tint),
        (rim - cap * 0.14, C(edge, 0.83)), (rim + cap * 0.14, C(edge, 0.83)),
        (inner + cap * 0.55, tint), (p + cap, center),
      ]
      mesh.join(last, row)
      last = row
    }
  }

  // MARK: Psywave

  // The film shifts from lavender through sea glass to peach as it rolls over.
  private static let nacre: [V] = [
    V(0.52, 0.32, 1), V(0.21, 0.68, 1), V(0.21, 1, 0.84),
    V(0.97, 1, 0.72), V(1, 0.58, 0.78), V(0.75, 0.46, 1),
  ]

  private static func film(_ x: Float) -> V {
    let u = min(4.999, max(0, x * 5))
    let i = Int(u)
    return nacre[i] + (nacre[i + 1] - nacre[i]) * smooth(u - Float(i), 0, 1)
  }

  private mutating func psywave(
    _ f: Gleam, _ base: V, _ mark: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = f.h
    var mesh = GleamMesh(view)
    let origin = base + axis * 0.39
    let full = dot(mark - origin, axis)
    let tick = f.time * Gleam.pace
    if h >= Gleam.crest - 1 {
      let foot = V(mark.x, base.y + 0.16, mark.z)
      illuminate(
        Impact(
          source: C(foot, h - Gleam.crest + 2),
          impulse: C(normalize(up + axis * 0.6), 0.72), tint: C(0.36, 0.86, 0.92, 1)))
    } else {
      illuminate(Impact(tint: C(0.62, 0.30, 1, 1)))
    }

    // Each pressure front bends the meadow directly below its suspended lip.
    // A pulse takes just under two caster beats to cross the gap.
    var fronts = [C]()
    let period = 2 * Float.pi / Gleam.pace
    let wind = f.kept * (1 - smooth(h, 0, 7))
    if wind > 0 {
      let cycle = (f.time - 23) / period
      for i in 0...1 {
        let beat = floor(cycle) - Float(i)
        let u = (cycle - beat) * 0.52
        guard beat >= 0, u < 1 else { continue }
        let strength = wind * smooth(u, 0, 0.22) * (1 - smooth(u, 0.72, 1))
        let z = 0.11 + (full - 0.53) * u
        let phase = tick - beat * 2.1
        let lift = 0.60 + 0.17 * sin(.pi * u) + 0.075 * sin(phase)
        let center = origin + axis * z
        fronts.append(C(center, 0.44 * strength))
        gleamCrest(&mesh, center, axis, near, phase, strength, lift, 0.46 + 0.23 * u, 0)
      }
    }

    // The strike overtakes the last rolling wave. Peel the middle open as
    // the body rises, leaving just two luminous shoulders to pass behind it.
    let lead = f.strike(0, 4, 9, 19)
    if lead > 0 {
      let travel = smooth(h, 0, Gleam.crest)
      let z = (full - 0.05) * travel + 0.075 * max(0, h - Gleam.crest)
      let center = origin + axis * z
      let lift = 0.66 + 0.30 * travel + 0.16 * smooth(h, 8, 14)
      fronts.append(C(center, 0.98 * lead))
      gleamCrest(&mesh, center, axis, near, tick, lead, lift, 0.74, smooth(h, 6, 11))
    }
    let echo = f.strike(11, 17, Gleam.catchUp, 37)
    if echo > 0 {
      let z = (full + 0.38) * smooth(h, 11, Gleam.catchUp) + 0.035 * max(0, h - Gleam.catchUp)
      let center = origin + axis * z
      fronts.append(C(center, 0.52 * echo))
      let lift = 0.54 - 0.24 * smooth(h, 18, Gleam.catchUp) + 0.23 * smooth(h, 26, 37)
      gleamCrest(&mesh, center, axis, near, tick + 2, echo * 0.78, lift, 0.55, smooth(h, 23, 31))
    }
    fronts.append(contentsOf: [.zero, .zero, .zero])
    bend(axis, fronts[0], fronts[1], fronts[2])
    mesh.paint(&self)
  }

  private func gleamCrest(
    _ mesh: inout GleamMesh, _ center: V, _ axis: V, _ near: V, _ phase: Float,
    _ strength: Float, _ lift: Float, _ span: Float, _ split: Float
  ) {
    let up = V(0, 1, 0)
    let width = span * (0.54 + 0.46 * strength + 0.35 * split)
    var last = GleamMesh.Row()
    for i in 0...28 {
      let u = Float(i) / 14 - 1
      let arch = 1 - u * u
      let roll = sin(3.8 * u - phase)
      let sweep = 0.5 + 0.5 * cos(4.6 * u - phase * 1.35)
      let taper = smooth(arch, 0, 0.60)
      let part = 1 - split * (1 - smooth(abs(u), 0.14, 0.64))
      let energy = strength * taper * part
      let height = lift * (0.58 + 0.42 * arch) + 0.064 * roll + 0.08 * split * abs(u)
      let bow = 0.46 * (arch - 1) + 0.11 * u * cos(phase * 0.65)
      let lip = center + axis * bow + near * (width * u) + up * height
      let depth = (0.34 + 0.24 * sweep + 0.16 * strength) * arch
      let drop = height * arch * (0.49 + 0.12 * roll)
      var row = GleamMesh.Row()
      // Long translucent backs steepen into a narrow rolling highlight.
      // Curl forward and down on the far side, fading before the lower edge.
      for j in 0...14 {
        let v = Float(j) / 10
        let back = max(0, 1 - v)
        let curl = max(0, v - 1) * 2.5
        let z = depth * (0.16 * curl - back * back)
        let y = drop * (back + 0.65 * curl * curl)
        let p = lip + axis * z - up * y
        let sheen = exp(-85 * powf(v - 0.94 + 0.065 * roll, 2))
        let tone = 0.12 + 0.54 * v + 0.18 * sin(4.1 * u + 4 * v - phase)
        let hue = Self.film(tone)
        let gleam = sheen * (0.35 + 0.61 * sweep)
        let rgb = hue + (V(1, 1, 0.97) - hue) * gleam
        let alpha = smooth(v, 0, 0.78) * (1 - smooth(curl, 0, 1))
        let opacity = energy * alpha * (0.34 + 0.13 * sweep + 0.42 * sheen)
        row.append((p, C(rgb, opacity)))
      }
      mesh.join(last, row)
      last = row

      // A few glints lift free of the brightest portions of the moving rim.
      if i == 6 || i == 13 || i == 21 {
        let drift = 0.5 + 0.5 * sin(phase + 5 * u)
        let size = 0.034 * energy * sweep * (1 - drift * drift)
        let p = lip + up * (0.045 + 0.18 * drift) - axis * (0.11 * drift)
        mesh.chip(p, up * (1.9 * size), near * size, axis * size, C(0.88, 1, 0.97, energy))
      }
    }
  }
}
