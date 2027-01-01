import simd

// These four reads have no HP edge. Keep both bodies and the ink on the
// announcement clock, including the pause after recognition.
private struct Sightline {
  let t: Float
  init(_ beat: BattleBeat) { t = beat.age }

  func pulse(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  var listen: Float { pulse(31, 77, 133, 183) }
  var scan: Float { smooth(t, 76, 146) }
  var swivel: Float { pulse(25, 63, 76, 119) - pulse(102, 146, 152, 192) }
  var pin: Float { pulse(116, 122, 153, 178) }
  var scentTurn: Float {
    0.37 * (pulse(18, 46, 65, 88) - pulse(73, 95, 109, 130))
  }
  var sniff: Float { 0.72 * pulse(61, 72, 74, 90) + pulse(98, 112, 115, 137) }
  var found: Float { pulse(126, 140, 162, 199) }
}

extension BattleBeat {
  // The reader gives away the opponent's next feint a beat before it happens.
  func poseMindReader(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let s = Sightline(self)
    let lag: Float = casting ? 0 : 17
    let feint =
      s.pulse(68 + lag, 83 + lag, 86 + lag, 106 + lag)
      - 0.68 * s.pulse(95 + lag, 108 + lag, 113 + lag, 141 + lag)
    p.yaw += 0.31 * feint
    p.action.z += 0.11 * feint
    p.position += V2(-forward.y, forward.x) * (0.105 * feint)
    if casting {
      let fold = s.pulse(8, 38, 42, 65)
      let catchWeight = s.pulse(158, 181, 183, 207)
      p.tilt += 0.21 * fold - 0.095 * s.listen + 0.075 * catchWeight
      p.action.x += 0.16 * fold + 0.085 * catchWeight
      p.lift += 0.126 * s.listen
    } else {
      p.tilt -= 0.12 * s.pulse(127, 138, 143, 171)
    }
  }

  func poseForesight(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let s = Sightline(self)
    if casting {
      let peer = s.pulse(42, 74, 147, 188)
      p.position += V2(-forward.y, forward.x) * (0.155 * s.swivel)
      p.position += forward * (0.15 * peer - 0.075 * s.pulse(9, 31, 35, 57))
      p.yaw += 0.38 * s.swivel
      p.tilt += 0.15 * peer - 0.13 * s.scan * peer
      p.action.z += 0.14 * s.swivel
    } else {
      let turn = s.pulse(78, 98, 101, 125) - s.pulse(113, 139, 144, 174)
      p.yaw -= 0.32 * turn
      p.tilt += 0.16 * s.pulse(100, 111, 116, 139)
      p.flash += 0.17 * s.pulse(103, 111, 113, 125)
    }
  }

  func poseLockOn(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let s = Sightline(self)
    if casting {
      let brace = s.pulse(13, 48, 155, 194)
      let seat = s.pulse(43, 53, 56, 71)
      let trim = s.pulse(29, 58, 62, 84) - 0.44 * s.pulse(74, 89, 93, 108)
      p.yaw += 0.26 * trim
      p.position += forward * (0.116 * brace + 0.047 * seat)
      p.action.x += 0.135 * brace + 0.08 * seat
      p.tilt += 0.12 * brace - 0.065 * s.pin
    } else {
      let check = s.pulse(121, 127, 131, 151)
      p.tilt -= 0.13 * check
      p.action.x += 0.09 * s.pin
      p.position -= forward * (0.052 * check)
    }
  }

  func poseOdorSleuth(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let s = Sightline(self)
    if casting {
      let low = s.pulse(12, 49, 114, 136)
      let plant = s.pulse(141, 149, 151, 169)
      let flick = s.pulse(72, 77, 78, 87) - s.pulse(112, 117, 118, 127)
      p.position += forward * (0.16 * low + 0.079 * s.sniff + 0.25 * s.found)
      p.yaw += s.scentTurn
      p.tilt += 0.34 * low - 0.15 * s.sniff - 0.19 * s.found + 0.088 * plant
      p.action.x += 0.155 * low - 0.10 * s.sniff + 0.12 * plant
      p.action.z += 0.19 * s.scentTurn + 0.091 * flick
      p.lift += 0.082 * s.pulse(125, 136, 137, 148)
    } else {
      let avert = s.pulse(73, 105, 125, 149)
      p.yaw += 0.32 * avert - 0.21 * s.found
      p.position += V2(-forward.y, forward.x) * (0.115 * avert)
      p.tilt -= 0.12 * s.found
    }
  }
}

extension BattleInk {
  // The twin threads leave the moving brow. Each crossing flashes
  // seventeen ticks ahead of the corresponding feint from the opponent.
  mutating func mindReaderThread(
    _ beat: BattleBeat, _ eye: V, _ target: V, _ axis: V, _ view: V
  ) {
    let s = Sightline(beat)
    let light = s.pulse(46, 67, 142, 168)
    guard light > 0 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let a = eye + view * 0.10
    let b = target + up * 0.29 - axis * 0.28 + view * 0.21
    let head = smooth(s.t, 46, 93)
    let tail = smooth(s.t, 106, 151)
    let predict = s.pulse(69, 83, 85, 96) + s.pulse(97, 108, 113, 125)
    let answer = s.pulse(86, 100, 102, 113) + s.pulse(114, 125, 130, 142)
    arcLight(a, view, 0.28 + 0.23 * predict, C(0.92, 0.45, 1, light * s.listen))
    arcLight(b, view, 0.37, C(0.26, 0.91, 1, answer))
    for sign: Float in [-1, 1] {
      let hue = sign > 0 ? V(0.94, 0.42, 1) : V(0.23, 0.91, 1)
      var points = [V]()
      var widths = [V]()
      if tail < 1 {
        for i in 0...24 {
          let u = Float(i) / 24
          let x = tail + (head - tail) * u
          let phase = 7.6 * x - (s.t - 64) * 0.073
          let wave = across * cos(phase) + up * sin(phase)
          let normal = up * cos(phase) - across * sin(phase)
          let bow = sin(Float.pi * x)
          let sway = wave * (sign * (0.23 + 0.08 * predict) * bow)
          points.append(a + (b - a) * x + up * (0.21 * bow) + sway)
          widths.append((normal + up * 0.33) * (0.049 * sin(.pi * u)))
        }
        strip(points, widths, C(hue, light), 1)
        if head < 1, let point = points.last { sealGleam(point, view, 0.143 * light * head) }
      }
      // Each strand pulls a curved crescent over one shoulder; after the
      // feint they close into a single diamond mark and evaporate.
      let close = smooth(s.t, 97, 141)
      let spark = s.pulse(86, 104, 143, 168)
      if spark > 0 {
        let pivot = b + up * (0.16 + 0.28 * close)
        let right = normalize(cross(up, view)) * sign
        let vertical = cross(view, right) * sign
        let tip = vertical * (0.46 - 0.22 * close)
        let bent = right * (0.53 - 0.37 * close)
        let mid = pivot + bent - axis * ((1 - close) * 0.18)
        strip([pivot - tip, mid, pivot + tip], [.zero, right * 0.087, .zero], C(hue, spark), 1)
        if close > 0 { sealGleam(mid, view, 0.11 * close * spark) }
      }
    }
  }

  // The reader swivels from shoulder to shoulder. A tilted fan traces
  // that motion in light, the leading edge catching on the grass.
  mutating func foresightMeridian(
    _ beat: BattleBeat, _ target: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let s = Sightline(beat)
    let light = s.pulse(62, 79, 145, 165)
    guard light > 0 else { return }
    let first = vertices.count
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(target.x, 0.067, target.z)
    let r = 0.69 + 0.32 * (fit.x - 1)
    let height = 1.51 + 0.99 * (fit.y - 1)
    let angle = (s.scan - 0.5) * 3.8
    let catchLight = s.pulse(95, 111, 114, 131)
    let lightGold = C(1, 0.81, 0.25, light)
    var last = [V]()
    for j in 0...4 {
      let spread = Float(j) / 4
      let a = angle - spread * min(1.17, 3.8 * s.scan)
      let spoke = across * sin(a) - axis * cos(a)
      let tangent = across * cos(a) + axis * sin(a)
      var points = [V]()
      var widths = [V]()
      let backing = C(1, 0.56, 0.11, light * (0.22 - 0.16 * spread))
      for i in 0...18 {
        let u = Float(i) / 18
        let arc = sin(.pi * u)
        let reach = r * (0.86 + 0.32 * arc - 0.83 * u * u)
        let p = foot + spoke * reach + up * (height * u)
        if i > 0, j > 0 {
          quad(last[i - 1], points[i - 1], p, last[i], backing, backing)
        }
        points.append(p)
        widths.append((spoke + tangent * 0.6) * (0.063 * arc))
      }
      if j == 0 {
        strip(points, widths, lightGold, 1)
        let flare = points[11]
        sealGleam(flare, view, (0.12 + 0.19 * catchLight) * light)
        arcLight(flare, view, 0.47, C(1, 0.67, 0.24, catchLight))
        bend(tangent, C(points[0], 0.21 * light))
      }
      last = points
    }
    var path = [V]()
    var edge = [V]()
    for i in 0...20 {
      let u = Float(i) / 20
      let a = angle - min(2.87, 3.8 * s.scan) * (1 - u)
      let ray = across * sin(a) - axis * cos(a)
      path.append(foot + ray * (0.86 * r))
      edge.append(ray * (0.074 * u))
    }
    if s.scan > 0 { strip(path, edge, lightGold, 1) }
    anchorPlates(from: first, at: foot)
  }

  // Four brass sights rake the grass in succession, then lift and
  // contract around the target. Each notch keeps its phase as it turns.
  mutating func lockOnJaws(
    _ beat: BattleBeat, _ target: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let s = Sightline(beat)
    guard s.t > 51, s.t < 185 else { return }
    let first = vertices.count
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(target.x, 0.073, target.z)
    let size = 0.55 + 0.26 * (fit.x - 1)
    let lift = 0.39 + 0.33 * (fit.y - 1)
    let spin = smooth(s.t, 56, 118)
    let catchLight = s.pulse(114, 122, 125, 141)
    for i in 0..<4 {
      let start = 51 + 14 * Float(i)
      let light = s.pulse(start, start + 9, 150 + Float(i), 174 + 3 * Float(i))
      guard light > 0 else { continue }
      let seat = smooth(s.t, start, start + 19)
      let angle = Float(i) * .pi / 2 + 0.65 * (1 - spin) - 0.15 * s.pin
      let ray = axis * cos(angle) + across * sin(angle)
      let tangent = cross(ray, up)
      let r = size + 0.37 * (1 - seat) + 0.27 * (1 - s.pin)
      let level = lift * seat * (0.53 + 0.47 * s.pin)
      let point = foot + ray * r + up * level
      let toe = ray * 0.15
      let tilt = up * (0.12 + 0.05 * s.pin)
      let copper = C(0.63, 0.095, 0.017, 0.87 * light)
      let gold = C(1, 0.61 + 0.32 * s.pin, 0.23, light)
      let soled = point + toe
      for way: Float in [-1, 1] {
        let arm = soled + tangent * (0.146 * way)
        quad(point, arm, arm + tilt, point + tilt, copper, gold)
        quad(
          point + tilt, arm + tilt, arm + tilt + toe * 0.3, point + tilt + toe * 0.48, gold, copper)
      }
      if catchLight > 0 { sealGleam(point + tilt, view, 0.17 * catchLight) }
      var path = [V]()
      var widths = [V]()
      for j in 0...12 {
        let u = Float(j) / 12
        let phi = (u - 0.5) * (1.43 - 0.49 * s.pin)
        let out = ray * cos(phi) + tangent * sin(phi)
        path.append(foot + out * (r + 0.17) + up * level)
        widths.append((out - up * 0.67) * (0.046 * sin(.pi * u)))
      }
      strip(path, widths, C(1, 0.27 + s.pin * 0.43, 0.08, light), 1)
      if spin > 0 {
        let hit = point - up * level
        let edge = tangent * (0.103 * spin)
        strip(
          [hit - edge, hit - ray * 0.19, hit + edge],
          [.zero, ray * 0.066, .zero], gold, 1)
      }
    }
    anchorPlates(from: first, at: foot)
  }

  // Two sniffs. Each one lifts a curl off a different side of the
  // target's trail and draws pollen in toward the animated nose.
  mutating func odorSleuthDraft(_ beat: BattleBeat, _ nose: V, _ target: V, _ axis: V, _ view: V) {
    let s = Sightline(beat)
    guard s.t > 32, s.t < 199 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    var tip = nose + axis * 0.06 + view * 0.051
    tip.y = max(0.14, tip.y)
    let fresh = C(0.66, 0.99, 0.38, 1)
    for i in 0..<2 {
      let t = s.t - Float(i) * 40
      guard t > 32, t < 103 else { continue }
      let sign: Float = i == 0 ? 1 : -1
      let start = V(target.x, 0.13, target.z) + across * (0.38 * sign)
      let light = smooth(t, 32, 45) * (1 - smooth(t, 76, 103))
      let pull = smooth(t, 35, 47) * (1 - smooth(t, 48, 61))
      if pull > 0 { bend(-axis, C(start - axis * (0.67 * smooth(t, 35, 61)), 0.26 * pull)) }
      // A short rising whorl floats free, then stretches and tightens
      // on the intake. The thinner return edge turns under the lit one.
      for lobe in 0...1 {
        let first = lobe == 0
        let lag: Float = first ? 0 : 8
        let wind = t - lag
        var points = [V]()
        var widths = [V]()
        for j in 0...21 {
          let u = Float(j) / 21
          let x = smooth(wind - 19 * (1 - u), 32, 73)
          let bloom = sin(.pi * x)
          let turn = (first ? 0 : Float.pi) + sign * (u * 5.7 + 6.9 * x)
          let out = across * cos(turn) + up * sin(turn)
          let high = up * cos(turn) - across * sin(turn)
          let lift = up * (0.43 + 0.23 * sin(8 * x)) + across * (0.29 * sign * cos(6 * x))
          let ring = out * (0.24 - 0.17 * x) - axis * (0.12 * sin(turn))
          let p = start + (tip - start) * x + (lift + ring) * bloom
          let width = (first ? Float(0.105) : 0.072) * sin(.pi * u) * bloom
          points.append(p)
          widths.append((out + up * 0.54) * width)
          if j == 14 || j == 20 {
            let leaf = (high + out * 0.53) * (0.064 * bloom)
            let stem = (axis + up * cos(turn)) * (0.12 * bloom)
            let vein = p + out * (0.043 * bloom)
            let gold = C(1, 0.94, 0.43, light)
            quad(p - stem, p - leaf, p + stem, vein, C(0.16, 0.52, 0.056, light), gold)
            quad(p - stem, vein, p + stem, p + leaf, gold, C(0.62, 0.94, 0.17, light))
          }
        }
        let tint = first ? fresh : C(1, 0.84, 0.36, 0.76)
        strip(points, widths, tint * C(1, 1, 1, light), 1)
      }
      arcLight(tip, view, 0.21, fresh * (s.sniff * light))
    }
    // At recognition the snout snaps up, catching a single warm glint.
    let flick = s.pulse(123, 137, 143, 164)
    if flick > 0 {
      sealGleam(tip, view, 0.23 * flick)
      arcLight(tip, view, 0.32, C(1, 0.68, 0.23, 0.58 * flick))
    }
    // Spot the trail at last. The paired tufts fall into place on the
    // opponent's grass, away from the face that is turning toward them.
    if s.found > 0 {
      let settle = smooth(s.t, 126, 154)
      for side: Float in [-1, 1] {
        let pad = V(target.x, 0.15, target.z) + across * (side * (0.94 - 0.39 * settle))
        let stem = up * (0.13 + 0.34 * (1 - settle))
        let tilt = across * (0.14 * side)
        let edge = up * (0.032 * s.found)
        strip(
          [pad, pad + stem, pad + stem + tilt], [.zero, tilt * 0.31, .zero],
          C(0.76, 1, 0.41, s.found), 1)
        strip(
          [pad - tilt, pad + tilt * 0.38, pad + tilt - axis * 0.19],
          [.zero, edge + axis * 0.04, .zero], C(1, 0.83, 0.38, s.found), 1)
      }
    }
  }
}
