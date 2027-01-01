import simd

// The approach can stretch with the printer. Keep the last gap open until
// the blink. On a miss the same stroke carries on down the vacated lane.
private struct SickleCue {
  let t, h, weight, close: Float
  let miss: Bool

  init(_ b: BattleBeat) {
    miss = b.missed
    t = miss ? b.age * 2.25 : b.performanceAge
    h = miss ? -1 : b.impact - 3
    close = miss ? smooth(t, 181, 212) : smooth(h, -3, 0)
    weight = (1 - smooth(t, 218, 258)) * (1 - smooth(h, 7, 33))
  }

  func pulse(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d)) * weight
  }

  // Even a four-frame controller animation has a visible leading edge.
  func ink(_ start: Float, _ end: Float) -> Float {
    max(smooth(t, start, end), close * 0.8) * weight
  }

  func travel(_ start: Float, _ end: Float) -> Float {
    let approach = 0.76 * smooth(t, start, end)
    return approach + ((miss ? 1.24 : 1) - approach) * close
  }

  func mark(_ root: SIMD3<Float>, _ target: SIMD3<Float>, _ axis: SIMD3<Float>) -> SIMD3<Float> {
    miss ? root + axis * 2.6 + SIMD3(0, 0.48, 0) : target
  }
}

extension BattleBeat {
  func poseWindShear(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let q = SickleCue(self)
    var d = Pose(position: .zero, yaw: 0)
    if razorGathering {
      guard casting else { return true }
      // Ratchet down into the wind, then draw the column up under the chest.
      let dig = q.pulse(3, 31, 48, 79)
      let rise = q.pulse(40, 76, 98, 143)
      d.position.y = -0.13 * dig + 0.05 * rise
      d.action.x = 0.29 * dig
      d.action.y = 0.44 * rise
      d.yaw = -0.54 * dig + 0.32 * rise
      d.tilt = 0.21 * dig - 0.16 * rise
      d.lift = 0.13 * rise
    } else if casting {
      let draw = q.pulse(12, 89, 110, 158)
      let snap = smooth(q.t, 113, 157) * q.weight
      let check = smooth(q.h, 2, 14) * q.weight
      d.position = V2(-0.08 * draw + 0.09 * snap, -0.17 * draw + 0.23 * snap - 0.13 * check)
      d.yaw = -0.89 * draw + 0.62 * snap - 0.65 * check
      d.action.x = 0.25 * draw + 0.14 * check
      d.action.z = 0.19 * draw - 0.23 * snap
      d.tilt = -0.13 * draw + 0.26 * snap - 0.32 * check
      d.lift = 0.10 * q.pulse(102, 133, 139, 165)
    } else {
      let slice = smooth(q.h, 0, 4) * (1 - smooth(q.h, 6, 21))
      let plant = smooth(q.h, 6, 12) * (1 - smooth(q.h, 14, 30))
      d.position = V2(0.14 * slice, -0.14 * slice - 0.13 * plant)
      d.yaw = 0.24 * slice - 0.13 * plant
      d.tilt = -0.27 * slice + 0.14 * plant
      d.action.x = 0.24 * plant
      d.lift = 0.12 * slice
      d.flash = 0.26 * slice * (1 - smooth(q.h, 4, 8))
    }
    applyStrike(&p, d, forward, casting, q.h)
    return true
  }

  func posePetalTurn(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let q = SickleCue(self)
    var d = Pose(position: .zero, yaw: 0)
    if casting {
      // Cross-step, turn over the outside foot, catch the weight on the other.
      let wind = q.pulse(7, 43, 48, 89)
      let turn = smooth(q.t, 47, 139)
      let toe = q.pulse(44, 70, 79, 104)
      let catchStep = q.pulse(91, 106, 112, 131)
      let reach = q.pulse(111, 142, 170, 222)
      let angle = turn * (2 * Float.pi)
      // A shortened controller wait can interrupt the pivot. Settle
      // through the nearest facing without unwinding the completed turn.
      let facing = turn < 0.5 ? Float(0) : 2 * Float.pi
      d.yaw = facing + (angle - facing) * q.weight - 0.58 * wind + 0.39 * reach
      d.position.x = -0.16 * wind + 0.21 * sin(angle) * q.weight
      d.position.y = (1 - cos(angle)) * 0.135 * q.weight + 0.17 * reach
      d.lift = 0.21 * toe + 0.09 * reach
      d.action.x = 0.21 * wind + 0.28 * catchStep
      d.action.z = -0.19 * wind + 0.24 * toe - 0.17 * reach
      d.tilt = 0.18 * wind - 0.14 * toe + 0.21 * reach
    } else {
      let twist = smooth(q.h, 0, 8) * q.weight
      let unwind = smooth(q.h, 9, 19) * q.weight
      d.yaw = -0.71 * twist + 0.85 * unwind
      d.action.z = 0.24 * twist - 0.28 * unwind
      d.position = V2(0.13 * twist, -0.19 * twist)
      d.lift = 0.16 * (twist - unwind)
      d.action.x = 0.23 * unwind
      d.flash = 0.29 * twist * (1 - smooth(q.h, 6, 14))
    }
    applyStrike(&p, d, forward, casting, q.h)
    return true
  }

  func poseScaleFan(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let q = SickleCue(self)
    var d = Pose(position: .zero, yaw: 0)
    if casting {
      // Match the wing claps in the insect rigs. The second stroke pushes
      // the body backwards before it floats down into its resting pose.
      let open = q.pulse(12, 40, 45, 57) + q.pulse(60, 73, 76, 87)
      let row = q.pulse(45, 57, 61, 73) + q.pulse(76, 88, 96, 126)
      let coast = q.pulse(83, 112, 137, 204)
      d.lift = 0.12 * open + 0.19 * coast
      d.position.y = 0.08 * open - 0.11 * row - 0.15 * coast
      d.action.x = 0.19 * row + 0.11 * q.pulse(169, 195, 202, 226)
      d.action.y = 0.33 * open
      d.tilt = -0.21 * open + 0.23 * row - 0.09 * coast
      d.action.z = 0.12 * coast
    } else {
      let bow = q.pulse(138, 191, 211, 241) * (1 - q.close)
      let push = smooth(q.h, 0, 6) * q.weight
      let brace = smooth(q.h, 7, 15) * q.weight
      d.tilt = 0.11 * bow - 0.32 * push + 0.37 * brace
      d.position.y = -0.31 * push + 0.12 * brace
      d.action.x = 0.14 * bow + 0.22 * brace
      d.action.z = 0.09 * sin(running * 0.55) * push
      d.flash = 0.28 * push * (1 - smooth(q.h, 6, 12))
    }
    applyStrike(&p, d, forward, casting, q.h)
    return true
  }
}

extension BattleInk {
  mutating func windShear(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    let q = SickleCue(b)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    if b.razorGathering {
      let force = q.pulse(6, 42, 91, 138)
      guard force > 0 else { return }
      let draw = smooth(q.t, 33, 106)
      let radius = 0.89 - 0.48 * draw
      for i in 0..<2 {
        var points = [V]()
        var widths = [V]()
        for j in 0...16 {
          let u = Float(j) / 16
          let a = q.t * (0.055 + q.t * 0.00053) + Float(i) * .pi + u * 4.6
          let radial = axis * cos(a) + across * sin(a)
          let height = 0.05 + 0.62 * draw + u * (0.18 + 0.21 * draw)
          points.append(root + radial * (radius + 0.13 * (1 - u)) + up * height)
          widths.append((up - radial * 0.54) * (0.046 * sin(.pi * u)))
        }
        strip(points, widths, C(0.65, 0.92, 1, force * 0.84), 1)
      }
      bend(-axis, C(root + across * radius, force * 0.48), C(root - across * radius, force * 0.48))
      return
    }
    let alpha = q.ink(52, 108) * (1 - smooth(q.h, 1, 17))
    guard alpha > 0 else { return }
    let u = q.travel(126, 202)
    let origin = root + up * 0.58 + axis * 0.29
    let center = origin + (q.mark(root, target, axis) - origin) * u
    let coil = -0.86 + 1.31 * smooth(q.t, 86, 165)
    let bank = coil + (0.56 - coil) * q.close
    let span = across * cos(bank) + up * sin(bank)
    let normal = up * cos(bank) - across * sin(bank)
    let edge = center + axis * (0.054 * max(0, q.h))
    let reach = min(0.53 + 0.34 * u, max(0.1, edge.y - 0.02) / max(0.1, abs(span.y)))
    // Roll one hollow sickle out of the coiled air. The fine edge runs
    // ahead of the wake and slides clear of the shoulder after contact.
    for lip in [false, true] {
      var points = [V]()
      var widths = [V]()
      for i in -10...10 {
        let x = Float(i) / 10
        let taper = 1 - x * x
        let sweep = span * (x * reach)
        let back = 0.52 * x * x + (lip ? 0 : 0.09 * taper)
        points.append(edge + sweep - axis * back)
        widths.append((axis - normal * 0.71) * ((lip ? 0.056 : 0.14) * taper))
      }
      strip(points, widths, lip ? C(1, 1, 0.86, alpha) : C(0.32, 0.81, 0.93, alpha * 0.71), 1)
    }
    bend(axis, C(edge - span * 0.56, alpha * u * 0.68))
    guard q.h >= 0 else { return }
    // Open the sickle at its midpoint. The upper tip folds back over
    // the guard and the lower one drags through the surface.
    let split = smooth(q.h, 0, 14)
    let shine = sin(.pi * split)
    let first = vertices.count
    for sign: Float in [-1, 1] {
      var line = [V]()
      var width = [V]()
      for i in 0...12 {
        let f = Float(i) / 12
        let a = (0.67 + 1.41 * split) * f
        let radial = span * (cos(a) * sign) + axis * sin(a)
        let radius = 0.42 + 0.36 * split
        let lift = normal * (0.24 * f * sign)
        var p = center + radial * radius + lift - axis * (0.29 + 0.62 * (1 - f))
        p.y = max(0.081, p.y)
        line.append(p)
        width.append((normal + radial * 0.46) * (0.13 * shine * sin(.pi * f)))
      }
      strip(line, width, C(0.32, 0.83, 1, alpha), 1)
      strip(line, width.map { $0 * 0.39 }, C(0.89, 1, 1, alpha), 2)
    }
    anchorPlates(from: first, at: center)
    let low = center - span * (0.41 + 0.44 * split)
    let groundHit = V(low.x, 0.082, low.z)
    if ground.sod { resolveSod(groundHit, axis, q.h * 1.36, 0.91) }
    bend(axis, C(groundHit, shine * 0.79), C(edge, alpha * 0.54))
    illuminate(
      Impact(source: C(center, q.h + 1), impulse: C(axis, 0.48), tint: C(0.21, 0.62, 0.86, 1)))
  }

  mutating func petalTurn(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    let q = SickleCue(b)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let mark = q.mark(root, target, axis)
    let turn = smooth(q.t, 47, 139) * (2 * Float.pi)
    let spill = smooth(q.h, 0, 26)
    // A hem lifts off the ground on the turn. Peel it away in order,
    // tighten the helix, then let the petals tumble separately to the floor.
    for i in 0..<21 {
      let f = Float(i) / 21
      let seed = Float(i) * 2.4
      let alpha = q.ink(23 + 45 * f, 42 + 48 * f) * (1 - smooth(q.h, 16 + 8 * f, 32))
      guard alpha > 0 else { continue }
      let u = q.travel(100 + 52 * f, 186 + 27 * f)
      let angle = turn + seed + u * 4.7 + 2.3 * spill
      let radial = across * cos(angle) + up * sin(angle)
      let skirt = across * cos(angle) - axis * sin(angle)
      let high = 0.06 + (0.39 + 0.25 * f) * smooth(q.t, 35, 112)
      let start = root + up * high + skirt * (0.53 + 0.15 * sin(seed))
      var point = start + (mark - start) * u
      point += radial * (u * (0.59 - 0.21 * q.close + 0.56 * spill))
      point += up * (0.34 * sin(.pi * u) - spill * spill * 0.94)
      point += axis * (spill * (0.25 + 0.42 * f))
      point.y = max(0.022, point.y)
      let flutter = smooth(point.y, 0.022, 0.19)
      let roll = b.running * (0.10 + 0.046 * f) + seed
      let blade = axis * cos(roll) + up * sin(roll)
      let along = (axis + (blade - axis) * flutter) * (0.101 + 0.067 * f)
      let wing =
        across * 0.086 + (up * cos(roll) - axis * sin(roll)) * (0.069 * sin(angle) * flutter)
      let keel = point + up * 0.042
      let tint = i % 3 == 0 ? C(1, 0.79, 0.72, alpha) : C(1, 0.38, 0.58, alpha)
      // Folded halves share a raised midrib and a notch at the broad end.
      for sign: Float in [-1, 1] {
        let tip = point + along + wing * (sign * 0.58)
        quad(
          point - along, point + wing * sign, tip, keel + along * 0.64,
          C(0.74, 0.09, 0.29, alpha), tint)
      }
    }
    // The dancer sheds the moving hem on the turn. Let it close into
    // a blossom underneath the receiver before the loose petals fall.
    let front = q.travel(117, 198)
    let core = root + (mark - root) * front
    let foot = V(core.x, 0.09, core.z)
    let rise = q.ink(47, 112) * (1 - smooth(q.h, 9, 25))
    if rise > 0 {
      let open = smooth(q.h, 0, 13)
      let gather = 1 - smooth(q.t, 93, 186)
      let first = vertices.count
      for i in 0..<6 {
        let seed = Float(i) * (.pi / 3)
        let angle = seed + 0.44 * turn + 0.85 * open
        var hem = [V]()
        var widths = [V]()
        for j in 0...10 {
          let u = Float(j) / 10
          let curl = angle + u * (0.67 + 0.88 * gather)
          let radial = across * cos(curl) + axis * sin(curl)
          let radius = 0.13 + u * (0.28 + 0.37 * gather + 0.48 * open)
          let slope = 0.23 + 0.37 * gather + open * (0.21 + 0.14 * cos(seed))
          let crest = up * (slope * u * u + 0.16 * sin(.pi * u))
          hem.append(foot + radial * radius + crest)
          let tangent = axis * cos(curl) - across * sin(curl)
          widths.append((tangent + up * 0.24) * (0.16 * sin(.pi * u)))
        }
        strip(hem, widths, C(0.87, 0.066, 0.24, 0.64 * rise), 0)
        let lip = zip(hem, widths).map { $0 + $1 }
        strip(lip, widths.map { 0.41 * $0 }, C(1, 0.63, 0.77, rise), 1)
      }
      anchorPlates(from: first, at: core)
      if q.h >= 0 {
        let sweep = across * (0.21 + open * 0.61)
        bend(axis, C(foot, rise), C(foot + sweep, rise * open), C(foot - sweep, rise * open))
        illuminate(
          Impact(source: C(foot, q.h + 1), impulse: C(up, 0.48), tint: C(0.84, 0.15, 0.28, 1)))
      }
    }
    let scuff = q.pulse(49, 83, 113, 145)
    if scuff > 0 { bend(across, C(root + axis * 0.36, scuff * 0.45)) }
  }

  mutating func scaleFan(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let q = SickleCue(b)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let mark = q.mark(root, target, axis)
    let slip = smooth(q.h, 0, 17)
    // Scales stripped from alternating wings trace two ripples. A facet
    // catches the light as its face turns toward the eye.
    for i in 0..<18 {
      let f = Float(i / 2) / 8
      let sign: Float = i.isMultiple(of: 2) ? -1 : 1
      let seed = Float(i) * 2.399
      let onset = (i < 8 ? Float(44) : 75) + 9 * f
      let alpha = q.ink(onset, onset + 14) * (1 - smooth(q.h, 6 + 6 * f, 22))
      guard alpha > 0 else { continue }
      let u = q.travel(onset, 182 + 32 * f)
      let phase = seed + b.running * 0.115
      let spread = 0.27 + 0.32 * sin(.pi * u) - 0.14 * q.close + 0.51 * slip
      let start = root + up * (0.45 + 0.30 * sin(seed)) + axis * 0.12
      var point = start + (mark - start) * u
      point += across * (sign * spread * (0.71 + 0.4 * cos(seed)))
      point += up * (0.31 * sin(seed + 4 * u) * u + 0.062 * sin(phase))
      point += axis * (slip * (0.37 + f * 0.45))
      point.y = max(0.065, point.y)
      let blade = up * cos(phase) + across * sin(phase)
      let glint = powf(abs(dot(cross(axis, blade), view)), 8)
      let size = 0.051 + 0.049 * glint
      let edge = blade * size
      let tail = axis * (size * 1.43)
      quad(
        point - tail, point - edge, point + tail, point + edge,
        C(0.51, 0.61, 0.83, alpha * 0.79), C(0.87 + 0.13 * glint, 0.98, 1, alpha))
      if i % 4 == 0 {
        let tip = point - tail
        let mid = tip - axis * 0.16 + blade * 0.026
        strip(
          [tip - axis * 0.42, mid, tip], [.zero, blade * 0.047, .zero],
          C(0.78, 0.89, 1, 0.91 * alpha), 1)
      }
      if i.isMultiple(of: 3) { sealGleam(point, view, 0.18 * glint * alpha) }
    }
    let front = q.travel(70, 200)
    let strength = q.pulse(68, 118, 210, 252) * (1 - smooth(q.h, 1, 17))
    guard strength > 0 else { return }
    let middle = root + (mark - root) * front - axis * (0.42 * q.close) - up * (0.29 * q.close)
    let spread = 0.19 + 0.48 * sin(.pi * front) + 0.69 * slip
    let flank = across * spread
    bend(axis, C(middle, strength * 0.61), C(middle + flank, strength), C(middle - flank, strength))
    // Two shuttered wings fan open into a wake of overlapping scales.
    // Each keel turns away from the light as the wing passes.
    let first = vertices.count
    for sign: Float in [-1, 1] {
      let side = across * sign
      for i in 0..<6 {
        let f = Float(i) / 5
        let phase = b.running * 0.086 - 2.46 * f
        let tilt = 0.43 + 0.32 * cos(phase)
        let lift = 0.12 + 0.31 * f + 0.23 * sin(.pi * front)
        let root = middle - axis * (0.43 * f) + up * lift + side * (spread * 0.32)
        let span = 0.36 + spread * 0.47 - 0.17 * f
        let tip = root + side * span - axis * (0.13 + 0.65 * f) + up * (tilt - 0.23 * f)
        let fold = (root + tip) * 0.5 + up * 0.14
        let width = (up + axis * 0.62) * (0.106 + 0.027 * sin(phase))
        let cool = C(0.24, 0.29, 0.68, strength * 0.58)
        let silver = C(0.54, 0.78, 1, strength * (0.64 - 0.22 * q.close))
        quad(root, fold - width, tip, fold, cool, silver)
        strip([root, fold, tip], [.zero, width * 0.62, .zero], silver, 1)
        if i.isMultiple(of: 2) {
          sealGleam(tip, view, 0.16 * strength * max(0, cos(phase)))
        }
      }
    }
    anchorPlates(from: first, at: middle)
    if q.h >= 0 {
      arcLight(mark, view, 0.33, C(0.38, 0.77, 1, 0.41 * strength))
      illuminate(
        Impact(source: C(mark, q.h + 1), impulse: C(axis, 0.43), tint: C(0.27, 0.48, 0.69, 1)))
    }
  }
}
