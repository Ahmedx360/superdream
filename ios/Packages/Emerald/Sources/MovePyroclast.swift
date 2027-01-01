import simd

// The score ends just short of the defender. Only a cartridge result can
// carry the leading edge through it. Keep the air moving during a late blink.
private struct Pyroclast {
  let heat: Bool
  let approach, t, h, clock, side, fade: Float
  let knockout: Bool

  init(_ beat: BattleBeat) {
    heat = beat.move == .heatWave
    h = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && h >= 0
    clock = beat.running
    side = beat.side
    approach = min(200, beat.performanceAge)
    let rush = smooth(h, 0, 6)
    t = approach + (200 - approach) * rush + max(0, h)
    fade = h < 0 ? 1 - smooth(beat.age, 220, 261) : 1
  }

  func beat(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    func weight(_ x: Float) -> Float { smooth(x, a, b) * (1 - smooth(x, c, d)) }
    // A shortened script releases the pose it actually reached. Never
    // squeeze several seconds of anticipation into the first hit frames.
    let first = weight(approach)
    return (first + (weight(200 + h) - first) * smooth(h, 0, 5)) * fade
  }

  // Two failed lifts before the plug comes free.
  var pressure: Float {
    0.42 * beat(4, 26, 28, 42) + 0.69 * beat(37, 63, 65, 81) + beat(72, 99, 103, 112)
  }
  var column: Float {
    0.24 * beat(26, 30, 32, 47) + 0.42 * beat(63, 68, 71, 89) + beat(103, 113, 150, 189)
  }
  var blast: Float { beat(57, 77, 185, 218) }
  var front: Float {
    let u = min(1, max(0, (t - 61) / 139))
    return 0.89 * u * (0.55 + 0.45 * u) + 0.52 * smooth(h, 0, 19)
  }

  // Local travel is positive into the lane for each actor.
  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if heat {
      let draw = beat(3, 40, 48, 68)
      let plant = beat(45, 59, 63, 81)
      let gust = blast * (0.88 + 0.12 * cos((t - 78) * 0.107))
      let empty = beat(179, 205, 210, 235)
      p.position.y = -0.18 * draw + 0.22 * plant + 0.13 * gust + 0.09 * empty
      p.tilt = -0.24 * draw + 0.29 * plant + 0.13 * gust + 0.21 * empty
      p.yaw = side * (0.28 * draw - 0.16 * plant + 0.13 * blast * sin(t * 0.045))
      p.action.x = 0.17 * plant + 0.09 * gust + 0.18 * empty
      p.action.y = 0.31 * draw + 0.92 * gust
    } else {
      let heave = beat(26, 30, 31, 40) * 0.38 + beat(63, 68, 69, 78) * 0.62
      let throwBack = beat(101, 109, 113, 129)
      let catchWeight = beat(117, 124, 127, 151)
      let watch = beat(139, 164, 190, 207)
      let spent = beat(199, 216, 225, 256)
      let shudder = pressure * pressure * sin(clock * 0.68)
      p.position.y = -0.14 * pressure + 0.09 * heave - 0.21 * throwBack - 0.14 * catchWeight
      p.tilt = 0.32 * pressure - 0.29 * heave - 0.44 * throwBack + 0.28 * catchWeight
      p.tilt += -0.21 * watch + 0.26 * spent + 0.022 * shudder
      p.action.x = 0.35 * pressure + 0.32 * catchWeight + 0.20 * spent
      p.action.y = 0.76 * heave + throwBack + 0.39 * watch
      p.action.z = side * (0.10 * pressure - 0.14 * catchWeight + 0.04 * shudder)
      let u = max(0, min(1, (approach - 104) / 19))
      p.lift = 1.04 * u * (1 - u) * (1 - smooth(h, 0, 6))
    }
    p.lift += 0.38 * abs(sin(p.tilt)) + 0.20 * abs(p.action.z)
    return p
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let guardUp = heat ? beat(138, 191, 201, 208) : beat(146, 183, 199, 206)
    p.tilt = (heat ? 0.12 : -0.22) * guardUp
    p.action.x = 0.13 * guardUp
    guard h >= 0 else {
      p.lift = 0.38 * abs(p.tilt)
      return p
    }
    let hit = beat(203, 206, 207, 214)
    if heat {
      // Turn one shoulder into the blast, skid, then step back in.
      let skid = beat(203, 215, 219, 236)
      let twist = beat(203, 211, 215, 229)
      p.position.y = -0.42 * skid
      p.yaw = side * 0.57 * twist
      p.action.z = -0.16 * side * twist
      p.tilt += -0.32 * twist + 0.14 * beat(218, 226, 227, 235)
      p.lift = 0.085 * beat(219, 225, 225, 231)
    } else {
      // The falling mass drives the body down before it rebounds.
      let air = max(0, min(1, (h - 9) / 18))
      let land = beat(223, 228, 231, 254)
      p.position.y = -0.39 * (air * (2 - air) - smooth(h, 33, 56))
      p.lift = 1.21 * air * (1 - air)
      p.tilt += 0.36 * hit - 0.33 * beat(208, 215, 219, 227) + 0.23 * land
      p.action.x += 0.23 * hit + 0.25 * land
      p.action.z = side * 0.22 * beat(205, 216, 225, 240)
    }
    p.lift += 0.38 * abs(p.tilt)
    p.flash = 0.32 * hit
    if knockout {
      p.flash += smooth(h, 32, 62)
      p.lift += 0.52 * smooth(h, 36, 77)
      p.scale *= 1 - smooth(h, 51, 79)
    }
    return p
  }
}

extension BattleBeat {
  func posePyroclast(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let cue = Pyroclast(self)
    let q = casting ? cue.caster() : cue.receiver()
    p.position += forward * q.position.y
    p.tilt += q.tilt
    p.yaw += q.yaw
    p.action += q.action
    p.lift += q.lift
    p.flash += q.flash
    p.scale *= q.scale
    return true
  }
}

extension BattleInk {
  // A low sheet rolls over itself. Alternate absorbing and luminous edges
  // to suggest refraction without sampling or replacing the scene.
  mutating func heatWave(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Pyroclast(beat)
    let power = k.beat(54, 78, 202, 233)
    guard power > 0 else { return }
    let up = V(0, 1, 0)
    let across = cross(up, axis)
    let mouth = root + axis * 0.32 + up * 0.55
    let lane = target - mouth
    let head = mouth + lane * k.front
    heatFront(k, head, axis, across, view, power)
    let wake = head - axis * min(0.53, k.front * length(lane))
    bend(
      axis, C(head.x, 0.08, head.z, power * 0.84),
      C(wake.x, 0.08, wake.z, power * 0.52))
    if k.h >= 4 && k.h < 16 {
      illuminate(
        Impact(source: C(target, k.h - 3), impulse: C(axis, 0.83), tint: C(1, 0.38, 0.06, 1)))
    }
    for i in -2...2 {
      let s = Float(i)
      let reach = k.front * (1 - 0.044 * s * s)
      let tail = max(0, reach - 0.77, 1.44 * smooth(k.h, 0, 32))
      guard reach > tail else { continue }
      var last = V.zero
      var width = V.zero
      for j in 0...22 {
        let u = Float(j) / 22
        let x = tail + (reach - tail) * u
        let phase = 12 * x - k.clock * 0.16 + s * 1.37
        let curl = smooth(u, 0.68, 1)
        let angle = 4.9 * curl + 0.24 * sin(phase)
        let spread = 0.05 + 0.27 * x
        let rise = spread * (0.52 * sin(phase) - 0.34 * abs(s))
        let lip = (0.08 + spread * 0.48) * curl
        var point = mouth + lane * x + across * (spread * (s + 0.23 * cos(phase)))
        point += up * (rise + lip * (1 - cos(angle))) + axis * (lip * sin(angle))
        let w = power * sin(.pi * u) * min(1, 5 * (reach - tail))
        let normal = up * cos(angle) - axis * sin(angle)
        let next = normal * (w * (0.089 + 0.047 * cos(phase)))
        if j > 0 {
          let gold = C(1, 0.42 + 0.24 * cos(phase), 0.09, power * 0.69)
          let edge = C(0.88, 0.054, 0.009, 0)
          quad(last - width, point - next, point, last, edge, gold)
          quad(last, point, point + next, last + width, C(0.23, 0.045, 0.016, power * 0.28), edge)
        }
        last = point
        width = next
      }
    }
  }

  // One banked front rises from the grass. The inside turns under and
  // darkens first. Each lip breaks at a different height across the lane.
  private mutating func heatFront(
    _ k: Pyroclast, _ nose: V, _ axis: V, _ across: V, _ view: V, _ power: Float
  ) {
    let up = V(0, 1, 0)
    let right = normalize(cross(up, view))
    let vertical = cross(view, right)
    let roll = smooth(k.front, 0.1, 0.82)
    let rush = k.beat(182, 204, 212, 230)
    let split = smooth(k.h, 0, 14)
    let reach = 0.21 + 0.78 * roll + 0.67 * split
    let alpha = power * smooth(k.front, 0, 0.42)
    guard alpha > 0 else { return }
    let foot = V(nose.x, 0.096, nose.z)
    let first = vertices.count
    for sign: Float in [-1, 1] {
      for row in 0..<3 {
        let n = Float(row)
        var edge = [V]()
        var crest = [V]()
        var bend = [V]()
        for j in 0...16 {
          let u = Float(j) / 16
          let phase = 5.1 * u - k.clock * 0.11 + sign + 0.76 * n
          let bow = sin(.pi * u)
          let spread = 0.035 + 0.97 * u + 0.18 * split
          let offset = across * (sign * reach * spread)
          let back = axis * (0.19 * n + 0.54 * u * u - 0.076 * sin(phase))
          let base = foot + offset - back
          let high = 0.24 + 0.16 * n + 0.18 * bow + 0.39 * rush
          let curl = up * (high + 0.117 * cos(phase)) - axis * (0.24 * bow)
          let lip = base + curl + offset * (0.19 * bow)
          if j > 0 {
            let shade = C(0.53, 0.024, 0.003, 0.32 * alpha * bow)
            let light = C(1, 0.47, 0.095, 0.44 * alpha * bow)
            quad(edge[j - 1], base, lip, crest[j - 1], shade, light)
          }
          edge.append(base)
          crest.append(lip)
          bend.append((up + axis * (0.53 * cos(phase))) * (0.079 * bow))
        }
        strip(crest, bend, C(1, 0.35 + n * 0.23, 0.083, alpha), 1)
        // Air rolls back on itself and carries a hot vein off the lip.
        let plume = 0.16 + 0.23 * rush
        for j in 0..<3 {
          let i = 3 + j * 4
          let phase = (n + Float(j)) * 2.71 - k.clock * 0.13
          let c = crest[i]
          let out = across * (0.12 * sign)
          let tip =
            c - axis * (plume * (0.83 + 0.51 * cos(phase))) + up * (0.15 + 0.12 * sin(phase))
          let span = (up + out) * (0.056 * alpha)
          strip(
            [crest[i + 1], c + out, tip], [.zero, span, .zero], C(1, 0.68, 0.15, 0.62 * alpha), 1)
        }
      }
    }
    anchorPlates(from: first, at: nose)
    for i in 0..<14 {
      let n = Float(i)
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let offset = side * (0.13 + 0.79 * Self.spark(n) + 0.32 * split)
      let age = k.clock * 0.043 + n * 0.37
      let u = age - floor(age)
      let life = alpha * sin(.pi * u)
      let ash = foot + across * (reach * offset) - axis * (0.08 + u * 0.49)
      let tip = ash + up * (0.05 + u * (0.57 + rush * 0.68))
      let tail = tip - up * (0.13 * u) + axis * (0.24 * (1 - u))
      let hot = C(1, 0.67, 0.11, life)
      strip([tail, tip], [.zero, right * (0.036 * life)], hot, 1)
      if i < 8 {
        let curl = V2(0.29, 0.13 + 0.14 * u)
        vaporLobe(
          ash, right, vertical, curl, V(0.69, 0.084, 0.014),
          V(1, 0.57, 0.16), 0.37 * life, age)
      }
    }
  }

  mutating func eruption(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let k = Pyroclast(beat)
    guard k.fade > 0, k.h < 57 else { return }
    let up = V(0, 1, 0)
    let across = cross(up, axis)
    // Undo the actors' motion so the vent and the landing sites stay planted.
    let foot = root - axis * k.caster().position.y
    // Open the vent by the near forefoot. Lift the bomb clear of a
    // long neck without dragging the source as the camera turns.
    let reach = smooth(fit.x, 1.4, 2.8) * smooth(fit.y, 1.18, 2.18)
    let rim = across * (beat.side * reach * 0.61)
    let vent = V(foot.x, 0.055, foot.z) + axis * (0.57 + 0.61 * reach) + rim
    let foe = k.receiver()
    let stand = target + axis * (foe.position.y + 0.52 * foe.scale * sin(foe.tilt))
    // Break the crust on the near edge of the footprint. The centre is
    // hidden inside a large body until the recoil gets it clear.
    let mark = V(stand.x, 0.055, stand.z) - axis * 0.43
    let heat = k.beat(2, 34, 160, 216)
    let quake = k.beat(204, 207, 209, 232)
    let age = k.h - 5
    let fan = smooth(age, 0, 21)
    let front = mark + axis * (0.84 * fan)
    let shear = across * (1.25 * fan)
    bend(
      normalize(up + axis * 0.12), C(vent, 0.49 * k.pressure + k.column),
      C(front + shear, quake), C(front - shear, quake))
    if k.h >= 5 && k.h < 19 {
      illuminate(
        Impact(
          source: C(mark + up * 0.42, k.h - 4),
          impulse: C(normalize(axis - up * 2), 1.46), tint: C(1, 0.27, 0.018, 1)))
    } else if heat > 0 || quake > 0 {
      illuminate(Impact(tint: C(1, 0.32, 0.025, 1)))
    }
    // The same seams open in stages, then pinch shut around the throat.
    if heat > 0 {
      for i in 0..<7 {
        let a = Float(i) * 0.898
        let out = axis * cos(a) + across * sin(a)
        let skew = cross(up, out)
        let extent = heat * (0.46 + 0.16 * sin(a * 4) + 0.23 * k.pressure)
        let gap = skew * (0.012 + 0.048 * k.pressure + 0.06 * k.column)
        let joint = vent + out * (extent * 0.61) + skew * (0.084 * heat)
        let edge = C(0.76, 0.055, 0.002, heat)
        let tip = vent + out * extent
        quad(vent - gap, vent + gap, joint + gap * 0.34, joint, C(1, 0.49, 0.04, heat), edge)
        quad(joint, joint + gap * 0.34, tip, tip, edge, C(ground.shade, heat))
      }
    }
    if k.column > 0 {
      magma(k, vent, axis, view)
    }
    if age > 0 { lavaCrown(mark, axis, view, age) }
    // A high central bomb, then staggered smaller pieces on either side.
    // A short result skips the long climb and joins the falling branch.
    let lateStart = k.h >= 0 && k.approach < 137
    let flight = lateStart ? 184 + 16 * smooth(k.h, 0, 5) + k.h : k.t
    let emerge = lateStart ? smooth(k.h, 0, 3) : 1
    for i in 0..<9 {
      let f = Float(i)
      let offset: Float = i == 0 ? 0 : (i % 2 == 0 ? -1 : 1) * (0.31 + 0.081 * f)
      let end = mark + across * offset + axis * (0.43 * sin(2.4 * f))
      let start: Float = i == 0 ? 137 : 138 + Float(i * 13 % 29)
      let land: Float = 205 + Float(i * 7 % 17)
      guard flight > start && flight < land + 36 else { continue }
      let u = min(1, (flight - start) / (land - start))
      let age = max(0, flight - land)
      let size: Float = i == 0 ? 0.29 : 0.085 + 0.027 * cos(4 * f)
      let height: Float = i == 0 ? 2.12 : 1.29 + 0.52 * cos(f * 2.7)
      let skip = min(1, age / (i == 0 ? 7 : 12))
      let drift = axis * 0.19 + across * (offset * 0.44)
      func path(_ v: Float) -> V {
        vent + (end - vent) * v + up * (size + 4 * height * v * (1 - v))
      }
      let center = path(u) + drift * skip + up * (0.69 * skip * (1 - skip))
      let cool = i == 0 ? smooth(age, 0, 5) : smooth(age, 18, 36)
      let opacity = emerge * smooth(u, 0, 0.09) * k.fade * (1 - cool)
      guard opacity > 0 else { continue }
      if age == 0 && u > 0.03 {
        var points = [V]()
        var widths = [V]()
        for j in 0...6 {
          let v = Float(j) / 6
          let x = max(0, u - (1 - v) * 0.16)
          let tangent = end - vent + up * (4 * height * (1 - 2 * x))
          let normal = cross(view, tangent)
          points.append(path(x))
          widths.append(normal * (size * v / max(0.01, length(normal))))
        }
        strip(points, widths, C(1, 0.18, 0.008, opacity * 0.83), 2)
        if i == 0 {
          // Keep the leading bomb readable against the forest. The three
          // streams of lava peel back along its actual ballistic arc.
          for j in 0..<3 {
            let a = Float(j) * 2.0944 + 8 * u
            let r = size * opacity
            let tangent = normalize(end - vent + up * (4 * height * (1 - 2 * u)))
            let radial = across * cos(a) + cross(tangent, across) * sin(a)
            tongue(view, across: radial, radius: 0.38 * r, segments: 8, heat: 1.16) { t in
              let back = max(0, u - 0.18 * t)
              let flare = radial * (r * (1 + 0.57 * sin(t * .pi)))
              return path(back) + flare + across * (r * t * cos(5 * t + a))
            }
          }
        }
      }
      if age > 0 {
        let stain = size * (1 + 1.6 * smooth(age, 0, 7))
        let hot = 1 - smooth(age, 1, 23)
        let color = C(ground.shade + V(0.97, 0.19, 0.01) * hot, opacity * 0.94)
        for j in 0..<8 {
          func rim(_ n: Int) -> V {
            let a = Float(n) * (.pi / 4)
            return end + (axis * cos(a) + across * sin(a)) * stain
          }
          vertices.append(Vertex(position: end, color: color))
          vertices.append(Vertex(position: rim(j), color: C(ground.shade, 0)))
          vertices.append(Vertex(position: rim(j + 1), color: C(ground.shade, 0)))
        }
      }
      let spin = f + 12 * u + skip * 2
      let x = (axis * cos(spin) + up * sin(spin)) * size
      let y = (up * cos(spin) - axis * sin(spin)) * size
      let ring = [x, across * size, -x, -across * size, x]
      let hot = 1 - smooth(age, 0, 24)
      for sign: Float in [-1, 1] {
        let pole = y * sign
        for j in 0..<4 {
          let a = ring[j]
          let b = ring[j + 1]
          guard dot(cross(a - pole, b - pole), view) * sign > 0 else { continue }
          let crust = ground.shade * 0.6 + V(0.47, 0.028, 0.003) * hot
          let seam = crust + V(0.65, 0.57, 0.081) * hot
          vertices.append(Vertex(position: center + pole, color: C(crust, opacity)))
          vertices.append(Vertex(position: center + a, color: C(seam, opacity)))
          vertices.append(Vertex(position: center + b, color: C(ground.shade, opacity)))
        }
      }
    }
  }

  // The central bomb collapses into a low molten sheet. Its rim buckles
  // into jets, then spits out cooling fragments. A lower front edge keeps
  // the recoiling defender visible through the crown.
  private mutating func lavaCrown(_ mark: V, _ axis: V, _ view: V, _ t: Float) {
    let up = V(0, 1, 0)
    let across = cross(up, axis)
    let open = smooth(t, 0, 5)
    let settle = smooth(t, 9, 24)
    let thrust = open * (1 - settle)
    let wash = smooth(t, 0, 18)
    let fade = 1 - smooth(t, 14, 34)
    for i in 0..<10 {
      let k = Float(i)
      let a = k * 0.62832 + 0.24
      let ray = axis * cos(a) + across * sin(a)
      let side = cross(up, ray)
      let angle = 0.28 * sin(k * 2.7)
      let far = smooth(dot(ray, view), -0.65, 0.46)
      let reach = 0.88 + 0.19 * sin(k * 8.2)
      let height = (1.54 - 0.83 * far) * (0.88 + 0.20 * cos(k * 7.4))
      let foot = mark + ray * (0.18 * open)
      if thrust > 0 {
        let radius = (0.18 - 0.065 * far) * thrust
        tongue(
          view, across: side, radius: radius, segments: 8, heat: 1.13 - 0.21 * settle, phase: a
        ) { u in
          let spread = (0.52 * u + 0.31 * u * u) * (open + 0.28 * settle)
          let rise = height * thrust * u * (1.85 - 0.85 * u)
          return foot + ray * (reach * spread) + up * rise + side * (u * u * angle)
        }
      }
      if fade > 0 {
        let lip = mark + ray * (wash * (reach + 0.64)) + up * (0.12 * thrust)
        let knee = foot + ray * (0.66 * wash) + side * (angle * wash)
        let gap = side * (0.13 * fade * open)
        let ore = C(1, 0.16, 0.004, 0.9 * fade)
        quad(foot - gap, foot + gap, knee + gap, knee - gap, C(1, 0.89, 0.18, fade), ore)
        quad(knee - gap, knee + gap, lip, lip, ore, C(0.38, 0.047, 0.005, 0))
      }
      for j in 0..<3 {
        let f = Float(j)
        let u = (t - 1 - f * 3.2) / (20 + 5 * f + 3 * sin(k))
        guard u > 0 && u < 1 else { continue }
        let drift = ray * (1.08 + 0.42 * f) + side * (angle + 0.14 * f)
        let lift = height * (1.39 - 0.23 * f)
        let p = mark + drift * u + up * (4 * lift * u * (1 - u))
        let velocity = drift + up * (4 * lift * (1 - 2 * u))
        clinker(p, velocity, (0.066 - 0.014 * f) * sin(.pi * u), view)
      }
    }
  }

  // Only the visible half of the chimney. Dark folds travel up and out,
  // exposing a white-gold channel through the middle of the moving crust.
  private mutating func magma(_ k: Pyroclast, _ vent: V, _ axis: V, _ view: V) {
    let up = V(0, 1, 0)
    let across = normalize(cross(up, view))
    let near = cross(across, up)
    let height = k.column * (2.34 + 0.09 * sin(k.clock * 0.32))
    // A few rolling ash lobes peel off the back of the jet. Independent
    // buoyancy lets them keep climbing when the fountain subsides.
    if k.approach > 107 {
      let vertical = cross(view, across)
      for i in 0..<5 {
        let f = Float(i)
        let age = k.approach - 107 - f * 8
        guard age > 0 && age < 44 else { continue }
        let u = age / 44
        let drift: Float = i % 2 == 0 ? -1 : 1
        let p = vent + across * (drift * (0.14 + u * 0.64)) + up * (0.45 + 1.94 * u)
        let radius = 0.20 + 0.39 * u
        let density = smooth(u, 0, 0.22) * (1 - smooth(u, 0.55, 1)) * k.column
        let soot = C(0.29 - 0.22 * u, 0.071, 0.064, density * 0.87)
        func corner(_ x: Float, _ y: Float) -> Vertex {
          let q = p + (across * x + vertical * y) * radius
          return Vertex(position: q, color: soot, brush: C(x, y, 11, f + u))
        }
        let a = corner(-1, -1)
        let b = corner(1, -1)
        let c = corner(1, 1)
        let d = corner(-1, 1)
        vertices.append(contentsOf: [a, b, c, c, d, a])
      }
    }
    var row = [Vertex]()
    for j in 0...16 {
      let u = Float(j) / 16
      let phase = u * 13 - k.clock * 0.22
      let flare = smooth(u, 0.52, 1)
      let radius = (0.26 + 0.38 * flare + 0.058 * sin(phase)) * k.column
      let spine = vent + axis * (0.37 * u * u) + across * (0.068 * u * sin(phase))
      var next = [Vertex]()
      for i in -5...5 {
        let v = Float(i) / 5
        let fold = sin(phase + 7 * v) * cos(phase * 0.45 - 9 * v)
        let top = u * height * (1 + flare * (0.12 * fold - 0.11 * v * v))
        let arc = near * cos(v * 1.57) + across * sin(v * 1.57)
        let p = spine + up * top + arc * (radius * (1 + 0.18 * fold))
        let heat = 1 - smooth(abs(v) + 0.25 * fold + 0.46 * flare, 0.06, 1.14)
        let lava = V(0.15, 0.014, 0.011) + V(0.92, 0.14, 0.002) * smooth(heat, 0, 0.48)
        let color = lava + V(0.19, 0.84, 0.47) * smooth(heat, 0.38, 1)
        let alpha = k.column * (1 - smooth(u, 0.83, 1))
        let point = Vertex(position: p, color: C(color, alpha))
        let n = next.count
        if j > 0 && n > 0 {
          vertices.append(contentsOf: [row[n - 1], row[n], point, point, next[n - 1], row[n - 1]])
        }
        next.append(point)
      }
      row = next
    }
  }
}
