import simd

extension BattleBeat {
  // The live driver clears the ID on failure or immunity. Stage samples
  // have no live clock. Miss footwork belongs to apply(_:actor:).
  var featherfallLands: Bool { !missed && (live == 0 || scriptMove != 0) }

  func poseSweetScent(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    if casting {
      let gather = timeline.envelope(.announce, 12, 48, 52, 84)
      p.position += forward * (0.13 * force - 0.077 * gather)
      p.tilt += 0.19 * gather - 0.14 * force
      p.yaw += 0.32 * gather - 0.21 * force
      p.action.x += 0.15 * gather
      p.action.y += 0.54 * force
    } else if featherfallLands {
      // Follow the perfume, sniff twice, leave the chin in the air.
      let first = timeline.envelope(.announce, 101, 112, 114, 127)
      let second = timeline.envelope(.announce, 126, 141, 147, 168)
      let nose = first + 1.3 * second
      p.position += forward * (0.17 * pressure + 0.034 * nose)
      p.tilt -= 0.12 * pressure + 0.091 * nose
      p.yaw += 0.23 * pressure * cos((age - 106) * 0.046)
      p.action.x += 0.073 * nose
    }
    return true
  }

  func poseFeatherDance(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let flank = V2(-forward.y, forward.x)
    if casting {
      let coil = timeline.envelope(.announce, 11, 44, 47, 65)
      let catchStep = timeline.envelope(.announce, 92, 101, 104, 134)
      let air = min(1, max(0, (age - 52) / 45))
      let turn = timeline.envelope(.announce, 46, 83, 88, 128)
      p.lift += 1.16 * air * (1 - air)
      p.position += flank * (0.16 * turn - 0.071 * coil)
      p.yaw += 0.59 * coil - 0.91 * turn + 0.18 * catchStep
      p.tilt += 0.24 * coil - 0.17 * turn + 0.19 * catchStep
      p.action.x += 0.22 * coil + 0.17 * catchStep
      p.action.y += 0.86 * force
      p.action.z += 0.18 * turn
    } else if featherfallLands {
      // Track the high feather, then fold under the falling fan.
      let look = timeline.envelope(.announce, 82, 109, 113, 140)
      p.tilt += 0.26 * pressure - 0.19 * look
      p.position -= forward * (0.092 * pressure)
      p.yaw += 0.32 * look - 0.23 * pressure
      p.action.x += 0.22 * pressure
      p.action.z -= 0.12 * pressure
    }
    return true
  }

  // Two teasing reaches and a short, delayed third. The fingers, shoulders
  // and opposite hip sample the same stroke with different delays.
  fileprivate func tickleStroke(_ delay: Float, _ sign: Float) -> Float {
    let t = age - delay
    if sign < 0 { return smooth(t, 92, 105) * (1 - smooth(t, 107, 125)) }
    let a = smooth(t, 71, 80) * (1 - smooth(t, 81, 99))
    return a + 0.82 * smooth(t, 126, 136) * (1 - smooth(t, 139, 159))
  }

  func poseTickle(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let flank = V2(-forward.y, forward.x)
    if casting {
      let sneak = timeline.envelope(.announce, 17, 53, 61, 85)
      let twist = tickleStroke(-6, 1) - tickleStroke(-6, -1)
      p.position += forward * (0.30 * force - 0.064 * sneak)
      p.yaw += 0.38 * twist
      p.tilt += 0.25 * sneak + 0.12 * force
      p.action.x += 0.21 * sneak
      p.action.y += 0.63 * force
    } else if featherfallLands {
      let twist = tickleStroke(5, 1) - tickleStroke(5, -1)
      let fold = tickleStroke(10, 1) + tickleStroke(10, -1)
      p.position += flank * (0.095 * twist) - forward * (0.047 * pressure)
      p.yaw += 0.41 * twist
      p.action.z -= 0.21 * twist
      p.action.x += 0.23 * fold
      p.tilt += 0.33 * fold - 0.12 * pressure
      let hop = min(1, max(0, (age - 145) / 21))
      p.lift += 0.43 * hop * (1 - hop)
      p.action.x += 0.14 * timeline.envelope(.announce, 163, 168, 170, 189)
    }
    return true
  }
}

extension BattleInk {
  mutating func sweetScentTrail(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    guard b.featherfallLands else { return }
    let up = V(0, 1, 0)
    let flank = cross(axis, up)
    let start = root + up * 0.61 + axis * 0.27
    let end = target - axis * 0.38 + up * 0.14
    // A travelling curl unspools into a vertical spiral at the nose.
    func curl(_ t: Float) -> V {
      let u = smooth(t, 0, 58)
      let roll = t * 0.108
      let radius = 0.19 * smooth(t, 0, 32) + 0.095 * smooth(t, 59, 91)
      var p = start + (end - start) * u
      p += flank * (radius * sin(roll))
      p += up * (radius * cos(roll) + 0.31 * smooth(t, 53, 106))
      return p
    }
    let age = b.age - 51
    guard age > 0, age < 143 else { return }
    var points = [V]()
    var widths = [V]()
    for i in 0...24 {
      let t = age - Float(24 - i) * 2
      guard t >= 0, t <= 97 else { continue }
      let tangent = curl(t + 1) - curl(t - 1)
      let normal = cross(view, tangent)
      let width = 0.052 * sin(.pi * Float(i) / 24)
      points.append(curl(t))
      widths.append(normal * (width / max(0.009, length(normal))))
    }
    strip(points, widths, C(1, 0.31, 0.49, 0.68), 1)
    // Three cupped corollas turn out of the thread, smallest last.
    for i in 0..<3 {
      let t = age - Float(i) * 17
      let open = smooth(t, 0, 19) * (1 - smooth(t, 75, 105))
      guard open > 0 else { continue }
      let center = curl(t)
      let x = normalize(cross(up, view))
      let y = cross(view, x)
      let r = (0.111 - Float(i) * 0.018) * open
      for j in 0..<5 {
        let a = Float(j) * 1.256637 + t * 0.051
        let out = x * cos(a) + y * sin(a)
        let edge = (y * cos(a) - x * sin(a)) * (0.32 * r)
        let cup = center + out * (0.71 * r)
        let tip = center + out * r + view * (0.36 * r)
        quad(center, cup - edge, tip, cup + edge, C(1, 0.21, 0.36, open), C(1, 0.81, 0.67, open))
      }
    }
  }

  mutating func featherDanceFlight(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    guard b.featherfallLands else { return }
    let up = V(0, 1, 0)
    let flank = cross(axis, up)
    let start = root + up * 0.56 + axis * 0.2
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    for i in 0..<5 {
      let k = Float(i)
      let t = b.age - 52 - 6 * k
      let size = smooth(t, 0, 12) * (1 - smooth(t, 98, 131))
      guard size > 0 else { continue }
      let travel = smooth(t, 0, 67)
      let fall = smooth(t, 45, 131)
      let phase = k * 2.4 + 4.6 * travel + 2.7 * fall
      let radius = smooth(t, 0, 42) * (0.49 + 0.12 * fall)
      let orbit = flank * sin(phase) + axis * cos(phase)
      var center = start + (target - start) * travel + orbit * radius
      center.y += 0.83 * smooth(t, 0, 47) + 0.11 * sin(phase) * travel
      center.y += (0.095 - center.y) * fall
      let swing = 0.91 * sin(phase + t * 0.074) + 0.61 * travel
      let scale = size * (0.43 + 0.058 * cos(3 * k))
      let along = (y * cos(swing) + x * sin(swing)) * scale
      let across = (x * cos(swing) - y * sin(swing)) * scale
      let roll = sin(phase + fall * 4)
      let wing = across * (1 - 0.52 * roll * roll) + view * (scale * 0.72 * roll)
      // Bare quill, bowed shaft, unequal vanes with one parted barb.
      func spine(_ u: Float) -> V {
        center + along * (u - 0.5) + across * (0.14 * u * u)
      }
      let ivory = C(1, 0.96, 0.79, size)
      let shaft = across * 0.016
      quad(
        spine(0) - shaft, spine(0) + shaft, spine(0.36) + shaft, spine(0.36) - shaft, ivory, ivory)
      var last = spine(0.17)
      var left = last
      var right = last
      for j in 1...8 {
        let u = Float(j) / 8
        let mid = spine(0.17 + 0.83 * u)
        let edge = wing * (0.158 * sin(.pi * u) * (1.4 - u))
        let barb = mid + along * (0.108 * sin(.pi * u))
        let a = barb - edge * (j == 4 ? 0.42 : 1)
        let c = barb + edge * 0.68
        quad(last, mid, a, left, ivory, C(0.68, 0.81, 1, size))
        quad(last, mid, c, right, C(1, 1, 0.96, size), C(0.98, 0.81, 0.67, size))
        last = mid
        left = a
        right = c
      }
    }
    let settle = b.timeline.envelope(.announce, 151, 179, 183, 206)
    if settle > 0 { bend(flank, C(target.x, 0.04, target.z, settle * 0.16)) }
  }

  mutating func tickleFingers(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    guard b.featherfallLands else { return }
    // The camera looks almost down the flank. Keep both hands visible
    // at the silhouette while the lens travels from caster to receiver.
    let up = V(0, 1, 0)
    let flank = normalize(cross(up, view)) * b.side
    let start = root + axis * 0.24 + up * 0.48
    for sign: Float in [-1, 1] {
      let delay: Float = sign < 0 ? 11 : 0
      let t = b.age - delay
      let reach = smooth(t, 43, 74) * (1 - smooth(t, 146 - 2 * delay, 181 - delay))
      guard reach > 0.012 else { continue }
      let curl = b.tickleStroke(0, sign)
      let out = flank * sign
      let aim = target - axis * 0.16 + out * (0.51 - 0.103 * curl) + view * 0.23
      let arc = 4 * reach * (1 - reach)
      var palm = start + (aim - start) * reach
      palm += out * (0.127 * arc) + up * (0.22 * arc - 0.089 * curl)
      // Three curled digits share a soft palm. Each fingertip follows
      // a beat behind the last, then the receiver wriggles away.
      let first = vertices.count
      let cream = MoveSculpt.Skin(V(0.48, 0.18, 0.04), V(1, 0.78, 0.26), V(1, 0.89, 0.66), 0.18)
      var hand = MoveSculpt(view)
      let across = out * reach
      let tall = cross(view, flank) * (reach * b.side)
      hand.ball(palm, across * 0.098, tall * 0.139, view * (0.065 * reach), cream, 9, 6)
      let thumb = palm - tall * 0.10 - across * 0.043 + view * (0.036 * reach)
      hand.ball(
        thumb, (across + tall * curl) * 0.076, tall * 0.055, view * (0.05 * reach), cream, 7, 4)
      for j in -1...1 {
        let k = Float(j)
        let flex = b.tickleStroke(2 * k, sign)
        var p = palm + tall * (0.072 * k) - across * 0.033
        var points = [p]
        for n in 1...9 {
          let u = Float(n) / 9
          let angle = 0.87 + 0.33 * k - (1.18 + 1.42 * flex) * u * u
          let tangent = tall * sin(angle) - across * cos(angle)
          p += tangent * (0.032 - 0.005 * abs(k))
          points.append(p)
        }
        hand.loft(points, view, 7, cream) { u in
          let rad = (0.039 - 0.009 * u) * reach * (1 - 0.68 * smooth(u, 0.85, 1))
          return SIMD2<Float>(repeating: rad)
        }
      }
      hand.paint(&self)
      anchorPlates(from: first, at: palm)
    }
  }
}
