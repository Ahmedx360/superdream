import simd

// Directed status gestures run from the completed line. Voice drives the
// jaw and neck on vocal rigs, pressure the listener's eyes and guard.
private struct Coquetry {
  let move: BattleBeat.Move
  let t: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    t = beat.age
  }

  func hold(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  static let sobs: [Float] = [52, 77, 113]
  var sob: Float {
    Self.sobs.reduce(0) { $0 + hold($1 - 7, $1, $1 + 1, $1 + 13) }
  }

  var voice: Float {
    switch move {
    case .lovelyKiss: return 0.42 * hold(18, 43, 47, 56) + 0.72 * hold(55, 63, 69, 97)
    case .sweetKiss: return 0.84 * hold(40, 49, 53, 65)
    case .charm: return 0.34 * hold(24, 44, 47, 65) + 0.58 * hold(70, 83, 92, 118)
    default: return 0.73 * sob + 0.21 * hold(37, 51, 117, 137)
    }
  }

  var listen: Float {
    switch move {
    case .lovelyKiss: return 0.67 * hold(111, 126, 131, 145) + 0.83 * hold(143, 160, 180, 207)
    case .sweetKiss: return 0.8 * hold(80, 85, 88, 99) + 0.59 * hold(104, 117, 123, 145)
    case .charm: return 0.24 * hold(46, 62, 68, 83) + 0.57 * hold(94, 120, 128, 161)
    default: return 0.31 * hold(70, 82, 86, 101) + 0.61 * hold(106, 131, 137, 168)
    }
  }

  // Local x crosses the stance, y points toward the other performer.
  func gesture(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    switch (move, casting) {
    case (.lovelyKiss, true):
      // Draw a long breath, purse, then conduct the descending crescent.
      let draw = hold(6, 41, 46, 62)
      let send = hold(49, 64, 77, 126)
      let hush = hold(87, 115, 133, 184)
      p.position.y = -0.11 * draw + 0.17 * send
      p.tilt = -0.19 * draw + 0.16 * send + 0.09 * hush
      p.yaw = -0.23 * draw + 0.09 * send
      p.action.z = 0.14 * hush - 0.08 * draw
      p.action.x = 0.08 * hush
    case (.lovelyKiss, false):
      let follow = hold(74, 100, 106, 122)
      let nod = hold(111, 129, 130, 144)
      let sink = hold(142, 164, 178, 209)
      let fightSleep = hold(128, 141, 142, 155)
      p.tilt = -0.14 * follow + 0.2 * nod - 0.13 * fightSleep + 0.31 * sink
      p.action.x = 0.08 * nod + 0.24 * sink
      p.action.z = -0.14 * sink
      p.position.y = 0.08 * follow - 0.07 * sink
    case (.sweetKiss, true):
      // Wind past the mark. The feet catch up after the peck.
      let coil = hold(6, 30, 34, 46)
      let flick = hold(34, 48, 51, 69)
      let land = hold(53, 59, 61, 74)
      let peek = hold(67, 82, 111, 157)
      let u = min(1, max(0, (t - 36) / 22))
      p.lift = 0.72 * u * (1 - u)
      p.position = V2(0.12 * coil - 0.08 * flick, 0.24 * hold(36, 58, 72, 116))
      p.yaw = 0.53 * coil - 0.28 * flick + 0.19 * peek
      p.tilt = 0.17 * coil - 0.13 * flick + 0.21 * land
      p.action.x = 0.22 * coil + 0.16 * land
      p.action.z = 0.24 * flick - 0.13 * peek
    case (.sweetKiss, false):
      let catchUp = hold(81, 86, 88, 103)
      let spin = hold(85, 101, 139, 190)
      let angle = orbit - 0.43
      let reel = sin(angle) * spin
      p.position = V2(0.14 * reel, -0.13 * catchUp + 0.06 * spin * cos(angle))
      p.yaw = 0.39 * reel
      p.action.z = 0.23 * sin(angle - 0.56) * spin
      p.tilt = -0.26 * catchUp + 0.14 * cos(angle) * spin
      p.lift = 0.108 * MoveSculpt.arc(t, 84, 98)
      p.action.x = 0.13 * hold(90, 96, 98, 110) + 0.09 * hold(153, 166, 169, 193)
    case (.charm, true):
      // Present one cheek, switch feet, then hold still for an answer.
      let first = hold(8, 34, 48, 72)
      let switchFoot = hold(49, 60, 62, 76)
      let ask = hold(59, 81, 118, 165)
      let bow = hold(129, 144, 147, 180)
      p.position = V2(0.14 * first - 0.17 * ask, 0.09 * first + 0.19 * ask)
      p.yaw = -0.41 * first + 0.36 * ask
      p.action.z = 0.21 * first - 0.29 * ask
      p.action.x = 0.14 * switchFoot + 0.08 * bow
      p.tilt = -0.12 * ask + 0.23 * bow
    case (.charm, false):
      let mirror = hold(41, 58, 66, 88) - hold(86, 106, 113, 139)
      let soften = hold(103, 132, 151, 197)
      p.yaw = 0.23 * mirror
      p.action.z = -0.16 * mirror
      p.position.y = 0.19 * soften
      p.tilt = 0.16 * soften - 0.07 * abs(mirror)
      p.action.x = 0.14 * soften
    case (_, true):
      // Trembling chin, three uneven sobs, then a sideways check.
      let fold = hold(8, 38, 119, 146)
      let peek = hold(131, 143, 155, 184)
      let shake = sin(t * 0.49) * fold
      p.position.y = -0.13 * fold + 0.06 * peek
      p.tilt = 0.23 * fold - 0.26 * sob - 0.09 * peek
      p.yaw = 0.062 * shake + 0.42 * peek + 0.16 * hold(111, 117, 118, 132)
      p.action.x = 0.16 * fold - 0.13 * sob
      p.action.z = 0.03 * shake + 0.17 * peek
    case (_, false):
      let check = hold(54, 68, 72, 91)
      let lean = hold(83, 129, 138, 174)
      let doubleTake = hold(144, 152, 155, 184)
      p.position.y = -0.09 * check + 0.22 * lean - 0.11 * doubleTake
      p.tilt = -0.13 * check + 0.21 * lean - 0.18 * doubleTake
      p.yaw = -0.24 * check + 0.15 * lean
      p.action.z = -0.18 * lean
      p.action.x = 0.09 * lean
    }
    if casting { p.action.y = voice * 0.46 }
    p.lift += 0.18 * abs(sin(p.tilt)) + 0.12 * abs(sin(p.action.z))
    return p
  }

  var orbit: Float { 10.6 * smooth(t, 81, 174) }
}

extension BattleBeat {
  var coquetryVoice: Float { Coquetry(self).voice * (missed ? 1 - resolve : 1) }
  var coquetryResponse: Float { missed ? 0 : Coquetry(self).listen }

  func poseCoquetry(_ p: inout Pose, forward: V2, casting: Bool) {
    let m = Coquetry(self).gesture(casting)
    p.position += forward * m.position.y + V2(-forward.y, forward.x) * m.position.x
    p.yaw += m.yaw
    p.tilt += m.tilt
    p.action += m.action
    p.lift += m.lift
  }
}

extension BattleInk {
  // A raised center and individually lit bevels. Only the visible shell
  // is submitted since the ink pass doesn't write depth.
  private mutating func coquetryGem(
    _ center: V, _ x: V, _ y: V, _ outline: [V2], _ tint: V, _ alpha: Float
  ) {
    guard let last = outline.last, length(x) > 0.0001 else { return }
    let depth = normalize(cross(x, y))
    let peak = center + depth * (0.62 * length(x))
    let light = normalize(depth + V(-0.5, 1, 0.28))
    var a = center + x * last.x + y * last.y
    for uv in outline {
      let b = center + x * uv.x + y * uv.y
      let normal = normalize(cross(a - peak, b - peak))
      let key = max(0, dot(normal, light))
      let rim = tint * (0.46 + 0.54 * key)
      let gleam = V(repeating: 0.46 * pow(key, 8))
      let edge = C(rim + gleam, alpha)
      vertices.append(Vertex(position: a, color: edge))
      vertices.append(Vertex(position: b, color: edge))
      vertices.append(Vertex(position: peak, color: C(tint + gleam, alpha)))
      a = b
    }
  }

  mutating func drawCoquetry(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ right: V, _ vertical: V
  ) {
    guard !beat.missed else { return }
    let cue = Coquetry(beat)
    let side = cross(axis, V(0, 1, 0))
    let up = V(0, 1, 0)
    let mouth = root + up * 0.76 + axis * 0.52
    let cheek = target + up * 0.24 - axis * 0.48
    let view = cross(right, vertical)
    switch beat.move {
    case .lovelyKiss:
      // A sliver of moon floats out on the breath, then rolls onto its
      // back like a closing eyelid. One smaller lift on the second nod.
      let live = cue.hold(56, 70, 151, 178)
      guard live > 0 else { return }
      let u = smooth(cue.t, 63, 114)
      let roll = 1.42 * smooth(cue.t, 84, 128)
      let rebound = cue.hold(123, 141, 142, 165)
      let smooch = cue.hold(108, 115, 117, 135)
      let doze = smooth(cue.t, 117, 155)
      let rise = 0.49 * sin(.pi * u) + 0.17 * rebound - 0.06 * cue.listen
      let stroke = mouth + (cheek - mouth) * u + side * (0.12 * sin(6.28 * u))
      let center = stroke + up * rise + vertical * (0.49 * doze) + view * (0.22 * u)
      let x = right * cos(roll) + vertical * sin(roll)
      let y = vertical * cos(roll) - right * sin(roll)
      let first = vertices.count
      arcLight(center, view, 0.41 * live, C(0.69, 0.34, 1, 0.34 * live))
      if smooch > 0 {
        // A soft two-lobed lip print stays on the cheek while the crescent
        // tips up above the second nod, leaving the eye line clear.
        let stamp = cheek + view * 0.31
        let a = (right + vertical * 0.21) * (0.205 * smooch)
        let b = (vertical - right * 0.21) * (0.115 * smooch)
        let red = C(0.93, 0.049, 0.19, smooch)
        let pink = C(1, 0.36, 0.52, smooch)
        for sign: Float in [-1, 1] {
          let edge = stamp + a * sign
          let lip = stamp + a * (0.36 * sign)
          quad(stamp, edge, lip + b, stamp + b * 0.52, red, pink)
          quad(stamp, edge, lip - b * 0.68, stamp - b * 0.83, red, pink)
        }
      }
      var outer = center
      var inner = center
      for i in 0...20 {
        let a = (Float(i) / 20 - 0.5) * Float.pi
        let r = (0.235 - 0.065 * smooch) * live
        let tip = center + (y * sin(a) - x * cos(a)) * r
        let lip = tip + x * (r * 0.72 * cos(a))
        if i > 0 {
          quad(outer, tip, lip, inner, C(0.53, 0.35, 0.92, live), C(1, 0.92, 0.67, live))
        }
        outer = tip
        inner = lip
      }
      sealGleam(outer, view, 0.09 * live * (0.63 + 0.37 * cos(cue.t * 0.16)))
      anchorPlates(from: first, at: center)
    case .sweetKiss:
      // One sugar star skips up to the nose, splits there, then the
      // two halves chase each other in depth above the wobbling head.
      let live = cue.hold(43, 50, 146, 173)
      guard live > 0 else { return }
      let star: [V2] = [
        V2(1, 0), V2(0.31, 0.31), V2(0, 1.2), V2(-0.31, 0.31),
        V2(-1, 0), V2(-0.31, -0.31), V2(0, -1.2), V2(0.31, -0.31),
      ]
      let u = smooth(cue.t, 49, 82)
      let split = smooth(cue.t, 82, 101)
      let arc = 0.28 * sin(.pi * u)
      let flight = mouth + (cheek - mouth) * u + up * arc + view * (0.18 * u)
      let hub = flight + (target + up * 0.75 - axis * 0.12 - flight) * split
      for sign: Float in [1, -1] {
        let alpha = live * (sign > 0 ? 1 : split)
        guard alpha > 0 else { continue }
        let angle = cue.orbit
        func orbit(_ a: Float) -> V {
          let radial = side * sin(a) - axis * cos(a)
          return hub + (radial * 0.411 + up * (0.145 * sin(2 * a))) * (split * sign)
        }
        let point = orbit(angle)
        let turn = sign * (u * .pi + angle)
        let r = (0.187 - 0.048 * split + 0.074 * cue.hold(80, 84, 85, 91)) * alpha
        let tint = sign > 0 ? V(1, 0.63, 0.09) : V(1, 0.25, 0.42)
        // The two halves leave short, complementary traces through the
        // wobble. Keep them behind the head on the far half of the orbit.
        if split > 0 {
          var trace = [V]()
          var spans = [V]()
          for j in 0...8 {
            let f = Float(j) / 8
            trace.append(orbit(max(0, angle - 1.21 * (1 - f))))
            spans.append(vertical * (r * f * 0.49))
          }
          strip(trace, spans, C(tint, alpha * 0.77), 1)
        }
        arcLight(point, view, r * 1.43, C(tint, alpha * 0.54))
        coquetryGem(
          point, (right * cos(turn) + vertical * sin(turn)) * r,
          (vertical * cos(turn) - right * sin(turn)) * r, star, tint, alpha)
      }
    case .charm:
      // A single heart peeps around the offered cheek, ducks low during
      // the switch and swells on the held look. No projectile.
      let live = cue.hold(27, 43, 123, 149)
      guard live > 0 else { return }
      let heart: [V2] = [
        V2(0, -1), V2(0.88, 0), V2(1, 0.44), V2(0.81, 0.82),
        V2(0.4, 0.91), V2(0, 0.55), V2(-0.4, 0.91), V2(-0.81, 0.82),
        V2(-1, 0.44), V2(-0.88, 0),
      ]
      let swap = smooth(cue.t, 48, 80)
      let bank = 0.44 - 0.88 * swap
      let pulse = cue.hold(73, 82, 83, 98) + 0.53 * cue.hold(98, 104, 105, 118)
      let r = live * (0.13 + 0.05 * swap + 0.07 * pulse)
      let center = mouth + side * bank + up * (0.24 - 0.29 * sin(.pi * swap) + 0.1 * pulse)
      coquetryGem(
        center, (right + vertical * bank) * r, (vertical - right * bank) * r,
        heart, V(1, 0.16, 0.32), live)
    case .fakeTears:
      // Each drop wells at the eye. At release it leaves the shaking
      // head behind and falls to a fixed mark in the grass.
      let drop: [V2] = [
        V2(0, 1.45), V2(-0.88, 0), V2(-0.83, -0.56), V2(-0.46, -0.93),
        V2(0, -1), V2(0.46, -0.93), V2(0.83, -0.56), V2(0.88, 0),
      ]
      guard cue.t > 40, cue.t < 149 else { return }
      let body = cue.gesture(true)
      let base = root - up * body.lift - axis * body.position.y
      for (i, release) in Coquetry.sobs.enumerated() {
        let h = cue.t - release
        guard h > -12, h < 36 else { continue }
        let sign: Float = i == 1 ? -1 : 1
        let eye = base + axis * 0.38 + side * (0.29 * sign) + up * 0.83
        let stride = axis * (i == 2 ? 0.64 : 0.41) + side * (0.27 * sign)
        if h < 22 {
          let u = max(0, h / 22)
          let size = smooth(h, -12, 0) * (i == 2 ? 0.142 : 0.109)
          let track = 1 - smooth(h, -6, 0)
          let cheekMotion = axis * (0.59 * body.tilt) - side * (0.37 * body.yaw)
          let height = 0.83 + 0.35 * u - 1.18 * u * u
          let p = eye + stride * u + up * (height - 0.83) + cheekMotion * track
          // Flatten the lower pole at the turf before the bead breaks.
          let radius = min(height, size * (1 + 0.52 * u))
          let lean = right * (0.43 * sign * smooth(u, 0, 0.55))
          coquetryGem(p, right * size, (vertical - lean) * radius, drop, V(0.13, 0.63, 1), 0.94)
          let glint = p + (vertical - lean) * (radius * 0.51) - right * (0.27 * size)
          sealGleam(glint, view, size * (0.93 - 0.43 * u))
        } else {
          let u = (h - 22) / 14
          let splash = eye + stride - up * 0.83
          bend(normalize(stride), C(splash, 0.23 * (1 - u)))
          // The bead pancakes on landing and opens out into a shallow
          // rolling rim. The last, larger sob throws the highest splash.
          let rim = 0.033 + 0.26 * u * (2 - u)
          let wet = 1 - smooth(u, 0.17, 0.87)
          var edge = [V]()
          var lip = [V]()
          for j in 0...14 {
            let a = 2 * Float.pi * Float(j) / 14
            let out = axis * cos(a) + side * sin(a)
            let tooth = 0.089 + 0.043 * cos(4 * a)
            let high = tooth * MoveSculpt.arc(u, 0, 0.86) * (i == 2 ? 1.32 : 0.88)
            edge.append(splash + out * rim + up * (0.055 + high))
            lip.append((up * 0.052 + out * 0.036) * wet)
          }
          strip(edge, lip, C(0.17, 0.67, 1, wet), 1)
          for j in 0..<4 {
            let angle = Float(j) * .pi / 2 + release
            let out = axis * cos(angle) + side * sin(angle)
            let bead = splash + out * (0.39 * u) + up * (0.84 * u * (1 - u) + 0.048 * (1 - u))
            let r = 0.048 * (1 - u)
            quad(
              bead - right * r, bead - vertical * r, bead + right * r, bead + vertical * r,
              C(0.16, 0.64, 1, 1 - u), C(0.86, 1, 1, 1 - u))
          }
        }
      }
    default: break
    }
  }
}
