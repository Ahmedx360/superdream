import simd

// National and Emerald 162, on the 56 joints of skin162.mjs. Four units of
// weasel in a one unit burrow: it stands lookout on its hind feet, drops to
// all fours to hunt, wriggles its seat before a pounce and dances sideways
// with its tail blown up when it is cross. A pose is a path for the spine,
// laid out link by link from the hips so that it can fold and shoot forward
// but never stretch. Feet and forepaws are put down at places on the turf and
// stay there until something picks them up again.
enum FurretRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  // --- The same spine as skin162.mjs, constant for constant.
  private static let count = 24, anchor = 7
  private static let link: Float = 0.146, headPitch: Float = 0.05
  private static let lookout: [V] = [
    V(0, 1.27, 0.25), V(0, 1.02, 0.10), V(0, 0.74, 0.06), V(0, 0.47, -0.02),
    V(0, 0.325, -0.24), V(0.03, 0.315, -0.53), V(0.15, 0.305, -0.79), V(0.38, 0.295, -0.93),
    V(0.66, 0.29, -0.90), V(0.87, 0.33, -0.70), V(0.95, 0.48, -0.46), V(0.93, 0.74, -0.33),
  ]

  private static func curve(_ points: [V]) -> [V] {
    let last = points.count - 1
    let slope = points.indices.map { k -> V in
      let a = max(0, k - 1), b = min(last, k + 1)
      return (points[b] - points[a]) / Float(2 * (b - a))
    }
    return (0..<count).map { n in
      let k = min(last - 1, n >> 1), u = Float(n) / 2 - Float(k), w = u * u * (3 - 2 * u)
      return points[k] * (1 - w) + points[k + 1] * w
        + slope[k] * (2 * u * (1 - u) * (1 - u)) - slope[k + 1] * (2 * u * u * (1 - u))
    }
  }

  // From the axis to the lowest hide at each vertebra.
  private static let girth: [Float] = [
    0.284, 0.267, 0.263, 0.272, 0.281, 0.296, 0.300, 0.300, 0.305, 0.308, 0.310, 0.310,
    0.310, 0.308, 0.306, 0.302, 0.294, 0.275, 0.245, 0.210, 0.180, 0.140, 0.090, 0.020,
  ]
  // How much the brush stands out when it is blown up.
  private static func bulk(_ n: Float, _ puff: Float) -> Float {
    0.30 * puff * smooth(n, 9, 14) * (1 - 0.5 * smooth(n, 20, 23))
  }
  private static func settle(_ goal: [V], turf: Float? = nil, puff: Float = 0) -> [V] {
    let girth = girth.enumerated().map { $1 * (1 + bulk(Float($0), puff)) }
    var p = goal
    if let turf { p[anchor].y = max(p[anchor].y, turf + girth[anchor]) }
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        var step = goal[i] - goal[i - d]
        // Between two very different paths a link can shrink to nothing.
        // Swing those over the top instead of letting them snap round.
        step += V(0.03, 0.10, 0.02) * max(0, 0.45 - length(step) / link)
        if let turf {
          let low = turf + girth[i] - p[i - d].y
          if normalize(step).y * link < low {
            let flat = V(step.x, 0, step.z)
            let rise = max(-link, min(link * 0.98, low))
            step = normalize(length_squared(flat) > 1e-8 ? flat : z) * sqrt(max(0, link * link - rise * rise)) + y * rise
          }
        }
        p[i] = p[i - d] + normalize(step) * link
        i += d
      }
    }
    return p
  }
  // Carry the back along the spine, always leaning it towards the sky.
  private static func frames(_ p: [V], roll: (Int) -> Float = { _ in 0 }) -> [Q] {
    let t = p.indices.map { normalize(p[max(0, $0 - 1)] - p[min(count - 1, $0 + 1)]) }
    var back = [V](repeating: y, count: count)
    func sky(_ i: Int) -> V { y - t[i] * t[i].y }
    back[anchor] = normalize(sky(anchor))
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        var v = Q(from: t[i - d], to: t[i]).act(back[i - d])
        let s = sky(i)
        v += s * (0.5 * length_squared(s))
        back[i] = normalize(v - t[i] * dot(v, t[i]))
        i += d
      }
    }
    return p.indices.map { i in
      Q(simd_float3x3(cross(back[i], t[i]), back[i], t[i])) * Q(angle: roll(i), axis: z)
    }
  }
  private static func level(_ q: inout [Q], _ gaze: Q) {
    q[0] = simd_slerp(q[0], gaze, 0.55)
    q[1] = simd_slerp(q[1], q[0], 0.35)
    q[2] = simd_slerp(q[2], q[1], 0.15)
  }
  private struct Rest {
    let nodes: [V], turns: [Q], gaze: Q
    // Upper arm, forearm and paw as they were bound, near and far the same.
    let arms: [[Q]]
    init() {
      nodes = settle(curve(lookout))
      gaze = Q(angle: headPitch, axis: x)
      var q = frames(nodes)
      level(&q, gaze)
      turns = q
      let chest = q[2]
      arms = [Float(1), -1].map { s in
        let a = chest * Q(angle: 0.62, axis: x) * Q(angle: 0.10 * s, axis: z)
        let b = a * Q(angle: -0.42, axis: x) * Q(angle: -0.20 * s, axis: z)
        return [a, b, b * Q(angle: 0.72, axis: x)]
      }
    }
  }
  private static let rest = Rest()
  // --- End of the shared section.

  // Hide to turf at rest, and where the animal stands in its lane.
  private static let stand = V(0, 0.05, 0.10)

  // Right up on its toes.
  private static let sentinel: [V] = [
    V(0, 1.46, 0.12), V(0, 1.18, 0.03), V(0, 0.89, 0.00), V(0, 0.61, -0.05),
    V(0, 0.38, -0.21), V(0.02, 0.31, -0.48), V(0.10, 0.30, -0.76), V(0.27, 0.32, -0.98),
    V(0.52, 0.42, -1.08), V(0.77, 0.58, -1.02), V(0.92, 0.80, -0.91), V(0.93, 1.07, -0.83),
  ]
  // Level on four feet with the tail carried behind.
  private static let prowl: [V] = [
    V(0, 0.60, 0.86), V(0, 0.51, 0.59), V(0, 0.45, 0.31), V(0, 0.42, 0.02),
    V(0, 0.42, -0.27), V(0.02, 0.40, -0.56), V(0.06, 0.40, -0.85), V(0.12, 0.44, -1.13),
    V(0.17, 0.51, -1.41), V(0.18, 0.61, -1.68), V(0.14, 0.75, -1.93), V(0.07, 0.93, -2.16),
  ]
  // Chin down, seat up, loaded.
  private static let stalk: [V] = [
    V(0, 0.40, 0.64), V(0, 0.33, 0.37), V(0, 0.40, 0.10), V(0, 0.54, -0.14),
    V(0, 0.54, -0.40), V(0.02, 0.50, -0.68), V(0.05, 0.56, -0.96), V(0.09, 0.71, -1.20),
    V(0.12, 0.93, -1.38), V(0.12, 1.19, -1.50), V(0.09, 1.47, -1.52), V(0.05, 1.75, -1.44),
  ]
  // The hoop a weasel makes when its hind feet land beside its forefeet.
  private static let hoop: [V] = [
    V(0, 0.61, 0.70), V(0, 0.57, 0.42), V(0, 0.73, 0.18), V(0, 0.63, -0.07),
    V(0, 0.44, -0.29), V(0.02, 0.43, -0.57), V(0.07, 0.52, -0.84), V(0.14, 0.67, -1.09),
    V(0.20, 0.88, -1.27), V(0.22, 1.14, -1.38), V(0.17, 1.42, -1.40), V(0.08, 1.69, -1.32),
  ]
  // All of it in one line.
  private static let arrow: [V] = [
    V(0, 0.74, 1.10), V(0, 0.73, 0.81), V(0, 0.69, 0.52), V(0, 0.62, 0.24),
    V(0, 0.55, -0.04), V(0.02, 0.50, -0.33), V(0.05, 0.50, -0.62), V(0.09, 0.53, -0.91),
    V(0.12, 0.58, -1.20), V(0.12, 0.64, -1.48), V(0.09, 0.69, -1.77), V(0.05, 0.72, -2.06),
  ]
  // Standing up to it at arm's length, leaning in.
  private static let spar: [V] = [
    V(0, 1.20, 0.46), V(0, 1.00, 0.24), V(0, 0.75, 0.10), V(0, 0.49, -0.02),
    V(0, 0.36, -0.27), V(0.05, 0.34, -0.55), V(0.19, 0.37, -0.80), V(0.42, 0.45, -0.95),
    V(0.68, 0.58, -0.93), V(0.87, 0.77, -0.80), V(0.93, 1.03, -0.68), V(0.87, 1.30, -0.62),
  ]
  // On its back foot, drawn up and away.
  private static let recoil: [V] = [
    V(0, 1.24, -0.10), V(0, 1.03, -0.28), V(0, 0.78, -0.27), V(0, 0.52, -0.15),
    V(0, 0.34, -0.29), V(0.03, 0.315, -0.57), V(0.14, 0.31, -0.83), V(0.36, 0.34, -0.99),
    V(0.63, 0.44, -1.00), V(0.85, 0.61, -0.89), V(0.93, 0.86, -0.75), V(0.88, 1.13, -0.67),
  ]
  // Out like a light, on its side along the lane.
  private static let spent: [V] = [
    V(0.07, 0.27, 0.76), V(0.01, 0.28, 0.48), V(-0.09, 0.29, 0.21), V(-0.10, 0.29, -0.08),
    V(-0.01, 0.29, -0.36), V(0.11, 0.29, -0.62), V(0.15, 0.29, -0.91), V(0.06, 0.28, -1.18),
    V(-0.14, 0.25, -1.39), V(-0.42, 0.20, -1.46), V(-0.69, 0.13, -1.37), V(-0.86, 0.07, -1.14),
  ]
  // A ring with the brush drawn round over the nose.
  private static let nest: [V] = {
    var p = [V](), a: Float = 0.30
    for k in 0..<12 {
      let out = smooth(Float(k), 6.2, 8.8), r = 0.41 + 0.32 * out
      p.append(V(-r * sin(a), 0.30 - 0.04 * smooth(Float(k), 1, 4) + 0.17 * out, -0.22 + r * cos(a)))
      a -= 0.292 / r
    }
    return p
  }()

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Something flicked and let go. Dies out completely by the end.
  private static func ring(_ t: Float, _ span: Float, _ rate: Float = 0.55) -> Float {
    guard t > 0, t < span else { return 0 }
    let left = 1 - t / span
    return sin(t * rate) * left * left
  }

  private enum Look: Int { case open, glare, half, happy, shut, worry, wince, wide }
  private enum Mouth: Int { case smile, shout, peep, frown }

  // A foot on the turf. Hop picks it up, carries it and puts it down.
  private struct Print {
    var at: V
    var peel: Float = 0
    mutating func hop(_ t: Float, _ a: Float, _ b: Float, to: V, high: Float = 0.10) {
      at += (to - at) * smooth(t, a, b)
      at.y += high * arc(t, a, b)
      peel += 0.7 * pulse(t, a - 3, a + 1, a + 2, b)
    }
  }
  private struct Paw {
    var print = Print(at: .zero)
    var down: Float = 0          // 1 stands on the print
    var reach: Float = 0         // shoulder, up and forward from the tuck
    var spread: Float = 0        // away from the middle
    var bend: Float = 0          // elbow
    var droop: Float = 0         // wrist, as modelled at 0
  }

  private struct Weasel {
    let near: Float                    // local X toward the camera
    var hand: Float { -near }          // the side the tail lies on
    var path: [V]
    var shift = V.zero                 // the body, in its own lane
    var facing: Float = 0              // the body, about the hips
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0  // skull, free of the neck
    var twist: Float = 0, lag: Float = 0  // roll along the spine, late toward the tail
    var jaw: Float = 0
    var look = Look.open, mouth = Mouth.smile
    var lay: Float = 0                 // ears flat along the neck
    var prick = SIMD2<Float>.zero      // near and far ear, turned out
    var puff: Float = 0                // the brush, blown up
    var chest: Float = 0               // a breath
    var feet: [Print]                  // near, far
    var paws: [Paw]                    // near, far
    var tuck: Float = 0                // 1 carries the feet with the hips
    var own: Float = 0                 // 1 replaces the shared footwork
    var float: Float = 0               // 1 follows the shared height and pitch
    var pin: Float = 0                 // 1 holds the mouth where a jet starts
    var turf = true

    init(_ near: Float) {
      self.near = near
      path = lookout.map { $0 * V(-near, 1, 1) }
      feet = [Print(at: Self.sole(near, 0)), Print(at: Self.sole(-near, 0))]
      paws = [Paw(), Paw()]
      for i in 0..<2 { paws[i].print.at = Self.palm(i == 0 ? near : -near, 0) }
    }
    // Homes for the feet, and for forepaws set down under level shoulders.
    static func sole(_ s: Float, _ along: Float) -> V { V(0.213 * s, 0, 0.084 + along) }
    static func palm(_ s: Float, _ along: Float) -> V { V(0.190 * s, 0, 0.70 + along) }
    func side(_ i: Int) -> Float { i == 0 ? near : -near }

    // Each vertebra asks for its own weight, so a change runs down the body.
    mutating func bend(_ shape: [V], _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += (shape[k] * V(hand, 1, 1) - path[k]) * weight(Float(2 * k)) }
    }
    mutating func bend(_ shape: [V], _ weight: Float) { bend(shape) { _ in weight } }
    mutating func push(_ d: V, _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += d * weight(Float(2 * k)) }
    }
    // A bump that starts at the hips and runs out along the tail.
    mutating func lash(_ t: Float, _ d: V, _ w: Float, pace: Float = 1.6) {
      guard t > 0, t < 60, w != 0 else { return }
      push(d) { n in w * pulse(t - max(0, n - 8) * pace, 0, 6, 8, 20) * smooth(n, 8, 17) }
    }
    mutating func set(_ i: Int, _ down: Float, _ along: Float) {
      paws[i].down = max(paws[i].down, down)
      paws[i].print.at = Self.palm(side(i), along)
    }

    // MARK: keeping watch

    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(tick % 823), c = Float(tick % 97)
      // Small quick lungs.
      let breath = smooth(c, 0, 34) * (1 - smooth(c, 46, 82))
      chest += w * breath
      push(V(0, 0.014, 0.004) * w * breath) { n in 1 - smooth(n, 2, 7) }
      pitch -= w * 0.018 * breath
      // The tail lies still, then the tip thinks of something.
      for (at, s) in [(Float(40), Float(1)), (61, -0.7), (233, 0.8), (512, -1), (531, 0.8), (690, 0.6)] {
        lash(t - at, V(0.12 * hand * s, 0.09, 0.05), w)
      }

      // Hears it before it sees it: one ear, then the eyes, then the neck.
      let left = pulse(t, 86, 100, 150, 172), right = pulse(t, 172, 192, 236, 262)
      prick[0] += w * (0.55 * pulse(t, 72, 78, 140, 160) - 0.3 * right)
      prick[1] += w * (0.55 * pulse(t, 160, 166, 226, 246) - 0.3 * left)
      yaw += w * (near * 0.55 * left - near * 0.42 * right)
      roll += w * near * (0.13 * left - 0.12 * right)
      push(V(0.06 * near, 0, 0) * w * (left - right)) { n in 1 - smooth(n, 0, 6) }

      // Nose up, four sniffs and a verdict.
      let sniff = pulse(t, 276, 288, 330, 346)
      let quick = sniff * sin((t - 284) * 0.82)
      pitch += w * (-0.17 * sniff + 0.030 * quick)
      push(V(0, 0.03, 0.05) * w * sniff) { n in 1 - smooth(n, 0, 5) }
      if t > 284 && t < 338 && quick > 0.35 { mouth = .peep }
      jaw += w * 0.10 * max(0, quick)

      // Washes its face. Both paws come up, the head goes down to meet them,
      // and they are drawn forward over the cheeks three times.
      let wash = pulse(t, 372, 392, 458, 478), rub = wash * sin((t - 392) * 0.285)
      pitch += w * (0.34 * wash + 0.10 * rub)
      push(V(0, -0.045, -0.02) * w * wash) { n in 1 - smooth(n, 0, 6) }
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        paws[i].reach += w * (1.42 * wash + 0.24 * rub + 0.08 * s * wash)
        paws[i].spread += w * 0.10 * wash
        paws[i].bend += w * (-0.05 * wash - 0.20 * rub)
        paws[i].droop += w * (-0.45 * wash + 0.35 * rub)
      }
      roll += w * near * 0.10 * wash * sin((t - 392) * 0.142)
      lay += w * 0.30 * wash
      if w > 0.5 && t > 386 && t < 466 { look = .happy }
      // Shakes the wet off, ears last.
      let shake = ring(t - 480, 26, 0.95)
      roll += w * 0.30 * shake
      prick += SIMD2(-0.5, 0.5) * (w * ring(t - 484, 30, 0.95))

      // Up on its toes for a proper look over the grass.
      let up = pulse(t, 566, 588, 664, 690)
      bend(sentinel) { n in w * pulse(t + 0.8 * (n - 8), 566, 590, 662, 692) }
      for i in 0..<2 {
        feet[i].peel += w * 0.32 * up
        paws[i].droop += w * 0.35 * up
        paws[i].reach -= w * 0.22 * up
      }
      let scan = pulse(t, 596, 610, 624, 632) - pulse(t, 632, 640, 654, 664)
      yaw += w * near * 0.62 * scan
      prick += SIMD2(repeating: w * 0.25 * up)
      if w > 0.5 && up > 0.7 && t < 604 { look = .wide }

      // Blinks. One of them is a pair.
      for at in [Float(52), 178, 262, 366, 486, 552, 560, 632, 742] {
        let b = t - at
        if b >= 0 && b < 7 && look == .open { look = b < 2 || b >= 5 ? .half : .shut }
      }
    }

    // MARK: getting about

    // Down off the hind legs onto all fours at a given place in the lane.
    mutating func drop(_ t: Float, _ a: Float, _ b: Float, along: Float, first: Int = 0) {
      for i in 0..<2 {
        let late: Float = i == first ? 0 : 3
        let on = smooth(t, a + late, b + late)
        paws[i].down = max(paws[i].down, on)
        paws[i].print.at = Self.palm(side(i), along)
        paws[i].print.at.y += 0.12 * (1 - smooth(t, a + late + 2, b + late))
        paws[i].reach += 0.4 * arc(t, a, b)
      }
    }

    enum Blow { case pounce, dart, rake, punch }
    mutating func strike(_ b: BattleBeat, _ blow: Blow, _ w: Float) {
      // Its own clock. The shared one races ahead on the shortest moves.
      let t = b.age * 1.7, h = b.impact
      let standing = blow == .rake || blow == .punch
      let drive: Float = 4
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let ready = w * (1 - hit)
      let after = (b.contact ?? 0) - drive
      own = 1
      look = .glare
      mouth = .frown

      // Down on all fours, seat up, and the wriggle that goes with it.
      let set = smooth(t, 14, 36), load = set * (1 - smooth(t, 88, 97))
      let wag = pulse(t, 44, 50, 82, 90) * ready
      bend(prowl) { n in ready * smooth(t + 0.5 * n, 16, 38) }
      bend(stalk) { n in ready * load * smooth(t + 0.4 * n, 24, 48) }
      push(V(0.060 * sin(b.age * 0.5), 0.012 * sin(b.age), 0)) { n in wag * smooth(n, 2, 7) * (1 - smooth(n, 12, 18)) }
      push(V(-0.11 * sin(b.age * 0.5 - 0.9), 0, 0)) { n in wag * smooth(n, 12, 22) }
      shift.z -= 0.10 * load * ready
      lay += 0.55 * set * ready
      pitch -= 0.10 * load * ready
      puff += 0.45 * set * ready
      for i in 0..<2 { feet[i].peel += wag * 0.25 * (1 + (i == 0 ? 1 : -1) * sin(b.age * 0.5)) }

      // Two bounds, hind feet landing up beside the forefeet each time.
      let run: Float = blow == .dart ? 0.52 : 0.42
      drop(t, 18, 32, along: 0)
      for (k, a) in [Float(90), 116].enumerated() {
        let to = run * (k == 0 ? 0.5 : 1), late: Float = 3
        for i in 0..<2 {
          let j = Float(i) * late
          paws[i].print.hop(t, a + j, a + 11 + j, to: Self.palm(side(i), to), high: 0.13)
          feet[i].hop(t, a + 13 + j, a + 23 + j, to: Self.sole(side(i), to), high: 0.10)
        }
        bend(arrow) { n in 0.45 * ready * pulse(t, a, a + 8, a + 11, a + 18) * (1 - smooth(n, 14, 22)) }
        bend(hoop) { n in 0.85 * ready * pulse(t - 0.3 * n, a + 12, a + 19, a + 21, a + 31) }
        shift.y += 0.075 * arc(t, a + 3, a + 16) * ready + 0.03 * arc(t, a + 14, a + 24) * ready
        lash(t - a - 8, V(0, 0.16, -0.02), ready, pace: 1.2)
      }
      let gone = 0.5 * (smooth(t, 90, 110) + smooth(t, 116, 136)) * run
      shift.z += gone * ready
      // Held under the target for as long as the cartridge likes.
      let hold = smooth(t, 138, 152) * ready
      let quiver = hold * smooth(t, 176, 190)
      push(V(0.010 * sin(t * 0.95), 0, 0)) { n in quiver * smooth(n, 3, 9) }
      // The tip gives it away for as long as it has to wait.
      let wait = max(0, b.age - 100).truncatingRemainder(dividingBy: 74)
      lash(wait, V(0.13 * hand, 0.05, 0), hold)
      lash(wait - 24, V(-0.13 * hand, 0.05, 0), hold)

      if standing {
        // Comes up under its guard with one arm cocked.
        let up = smooth(t, 134, 158)
        bend(spar) { n in ready * smooth(t - 0.5 * n, 134, 154) }
        bend(recoil) { n in 0.55 * hold * (1 - smooth(n, 6, 14)) }
        for i in 0..<2 {
          paws[i].down *= 1 - up * w
          paws[i].reach += ready * up * (i == 0 ? 1.25 : 0.40)
          paws[i].spread += ready * up * (i == 0 ? 0.80 : 0.12)
          paws[i].bend += ready * up * (i == 0 ? 0.10 : 0.35)
          paws[i].droop -= ready * up * 0.5
        }
        yaw += near * 0.20 * up * ready
        facing += near * 0.34 * up * ready
        roll -= near * 0.10 * up * ready
        shift.z += 0.28 * up * ready
        // Shuffles in on its hind feet.
        for i in 0..<2 {
          feet[i].hop(t, 138 + 6 * Float(i), 147 + 6 * Float(i), to: Self.sole(side(i), run + 0.28), high: 0.07)
        }
      } else {
        bend(stalk) { n in 0.9 * hold * (1 - smooth(n, 14, 22)) }
        shift.z -= 0.09 * hold
      }

      guard b.contact != nil, !b.missed else {
        if b.missed { stumble(b, standing) }
        return
      }
      // Whatever the windup had got to, the print it leaves from is this one.
      let back = smooth(after, standing ? 11 : 3, standing ? 28 : 24)
      let hop = arc(after, standing ? 11 : 2, standing ? 27 : 23)
      let land = pulse(after, 20, 24, 26, 34)
      let from = standing ? run + 0.28 : run
      let stay = hit * (1 - back)

      if standing {
        bend(spar) { n in hit * (1 - smooth(after - 0.3 * n, 10, 20)) }
        push(V(0, -0.10, 0.16)) { n in stay * pulse(after, -4, 0, 6, 14) * (1 - smooth(n, 1, 7)) }
        shift.z += (from + 0.20) * stay
        let one = smooth(h, 0, 4), two = blow == .rake ? smooth(h, 6, 11) : 0
        let done = 1 - smooth(h, 15, 24)
        // Near paw down across the body, then the far one back the other way.
        paws[0].reach += (1.70 - 1.60 * one) * hit * done
        paws[0].spread += (0.80 - 1.35 * one) * hit * done
        paws[0].bend += (0.1 - 0.4 * one + 0.4 * two) * hit * done
        paws[0].droop -= 0.55 * hit * done
        if blow == .rake {
          let rise = pulse(h, 0, 5, 6, 8)
          paws[1].reach += (1.5 * rise - 0.35 * two) * hit * done
          paws[1].spread += (0.5 * rise - 0.7 * two) * hit * done
          paws[1].bend += (0.1 * rise - 0.3 * two) * hit * done
          paws[1].droop -= 0.5 * hit * done
        } else {
          paws[1].reach -= 0.35 * hit * done
          paws[1].bend += 0.6 * hit * done
          // The whole coil of the tail goes into it.
          lash(h, V(0.30 * hand, 0.10, 0.25), 1, pace: 0.7)
          push(V(0, 0, 0.10)) { n in pulse(h, 1, 4, 8, 16) * (1 - smooth(n, 1, 6)) }
        }
        facing += near * (0.34 - 0.80 * one + 0.72 * two) * hit * done
        yaw += near * (0.20 + 0.30 * one - 0.42 * two) * hit * done
        roll += near * (0.22 * one - 0.40 * two) * hit * done
        pitch += 0.16 * hit * done
        puff += 0.55 * hit * done
        lay += 0.5 * hit * done
        mouth = h < 18 ? .shout : .smile
        jaw += 0.55 * pulse(h, 0, 3, 12, 20)
      } else {
        // Leaves the ground in one line and hits with its forehead.
        bend(arrow) { n in hit * (1 - smooth(after - 0.25 * n, 2, 13)) }
        shift.z += (from + 0.04) * stay
        shift.y += 0.10 * pulse(b.contact ?? 0, 0, 3, 5, 14)
        push(V(0, -0.16, 0)) { n in pulse(after, -2, 0, 2, 8) * (1 - smooth(n, 0, 6)) }
        pitch += 0.52 * pulse(after, -3, 0, 3, 11) - 0.20 * pulse(after, 6, 12, 15, 24)
        lay += pulse(after, -4, -1, 10, 26)
        for i in 0..<2 {
          paws[i].down *= 1 - smooth(b.contact ?? 0, 0, 2)
          paws[i].reach -= 0.95 * hit * (1 - smooth(after, 3, 12))
          paws[i].droop += 0.5 * hit * (1 - smooth(after, 3, 12))
        }
        tuck = max(tuck, smooth(b.contact ?? 0, 1, 4) * (1 - smooth(after, 17, 23)))
        // Kicks off again backwards, and goes over the top on the way home.
        bend(hoop) { n in pulse(after - 0.2 * n, 4, 11, 15, 25) }
        if blow == .pounce { twist += near * 2 * .pi * smooth(after, 4, 20) * (after < 20.5 ? 1 : 0) }
        lag = 3
        look = h < 11 ? .wince : .open
        mouth = .smile
      }
      shift.y += (standing ? 0.20 : 0.46) * hop
      for i in 0..<2 {
        // Down where it started. In the air they come with it.
        let gone = smooth(after, standing ? 12 : 0, standing ? 24 : 2)
        let there = Self.sole(side(i), from), start = feet[i].at
        feet[i].at = start + (there - start) * hit * (1 - gone)
        feet[i].at += (Self.sole(side(i), 0) - feet[i].at) * gone
        if standing { feet[i].at.y += 0.18 * hop }
        feet[i].peel *= 1 - hit
      }
      // Knees take it, and it is up again.
      push(V(0, -0.15, 0.04)) { n in land * (1 - smooth(n, 1, 9)) }
      pitch += 0.12 * land
      for i in 0..<2 { paws[i].spread += 0.45 * land; paws[i].reach += 0.35 * hop }
      lash(after - 20, V(0.10 * hand, 0.20, 0), 1)
      if after > 22 { look = .open; mouth = .smile }
    }

    // Goes straight through the place it was aiming at and has to pull up.
    mutating func stumble(_ b: BattleBeat, _ standing: Bool) {
      let a = b.age
      let on = pulse(a, 58, 80, 92, 128)
      bend(arrow) { n in on * (1 - smooth(n, 16, 23)) }
      shift.z += 0.16 * on
      shift.x += near * 0.10 * on
      pitch += 0.34 * pulse(a, 74, 84, 92, 108)
      roll += near * 0.30 * pulse(a, 80, 92, 100, 124)
      for i in 0..<2 {
        paws[i].down = max(paws[i].down * (1 - on), smooth(a, 76, 82) * (1 - smooth(a, 104, 122)))
        paws[i].print.at = Self.palm(side(i), 0.62 * (1 - smooth(a, 102, 120)))
        paws[i].reach += 0.7 * pulse(a, 58, 68, 72, 82)
        feet[i].hop(a, 60, 78, to: Self.sole(side(i), 0.42), high: 0.12)
        feet[i].hop(a, 106 + 4 * Float(i), 122 + 4 * Float(i), to: Self.sole(side(i), 0), high: 0.12)
      }
      look = a > 74 && a < 100 ? .wince : a < 134 ? .worry : .open
      mouth = a < 134 ? .frown : .smile
      lash(a - 84, V(0.14 * near, 0.26, 0), 1)
    }

    // Hops back to make room, fills up, and is shoved along the turf by it.
    mutating func blast(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 5, 24))
      let sip = pulse(t, 10, 32, 38, 47) * hold, pour = smooth(t, 42, 52) * hold
      let last = pulse(h, 0, 3, 6, 15) * w
      own = 1
      let room: Float = -0.46
      let home = smooth(h, 10, 28)
      bend(stalk) { n in hold * smooth(t + 0.5 * n, 6, 26) }
      bend(recoil) { n in 0.60 * sip * (1 - smooth(n, 5, 12)) }
      bend(hoop) { n in 0.55 * pulse(t, 6, 14, 17, 26) * w }
      push(V(0, 0.10, 0)) { n in pour * smooth(n, 10, 20) }
      shift.z += room * (smooth(t, 6, 22) * (1 - home)) * w - 0.05 * last
      shift.y += 0.10 * arc(t, 6, 22) * w + 0.12 * arc(h, 11, 27) * w
      drop(t, 8, 24, along: room)
      for i in 0..<2 {
        paws[i].down *= w * (1 - smooth(h, 8, 16)) * (1 - 0.8 * sip)
        feet[i].hop(t, 6 + 2 * Float(i), 20 + 2 * Float(i), to: Self.sole(side(i), room), high: 0.12)
        feet[i].hop(h, 11 + 2 * Float(i), 25 + 2 * Float(i), to: Self.sole(side(i), 0), high: 0.12)
        // Dug in, and still sliding.
        let skid = 0.07 * smooth(t, 52, 190) * pour
        feet[i].at.z -= skid
        paws[i].print.at.z -= skid
        paws[i].spread += 0.35 * sip
        paws[i].reach += 0.35 * sip
      }
      shift.z -= 0.07 * smooth(t, 52, 190) * pour
      pin = max(pin, smooth(t, 34, 48) * w * (1 - smooth(h, 6, 20)))
      chest += 1.8 * sip - 0.5 * pour
      pitch += -0.30 * sip + 0.04 * pour - 0.12 * last + 0.016 * sin(t * 1.3) * pour
      roll += 0.014 * sin(t * 0.91) * pour
      jaw += 0.30 * sip + 0.85 * pour + 0.25 * last
      lay += 0.9 * pour + 0.3 * sip
      puff += 0.35 * sip + 0.75 * pour
      push(V(0.018 * sin(t * 1.1), 0, 0)) { n in pour * smooth(n, 11, 21) }
      lash(t - 44, V(0, 0.18, -0.10), w, pace: 0.8)
      lash(h, V(0, 0.18, -0.12), w, pace: 0.8)
      look = pour > 0.4 ? .glare : sip > 0.4 ? .shut : t < 46 ? .glare : .open
      mouth = pour > 0.4 || last > 0.1 ? .shout : sip > 0.3 ? .peep : .smile
    }

    // Stands up into the weather and calls it down with both paws.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = (b.status ? 1 - smooth(t, 150, 200) : 1 - smooth(h, 0, 6)) * w
      let dip = pulse(t, 4, 22, 28, 44) * hold, up = smooth(t, 32, 58) * hold
      let slam = pulse(h, 1, 6, 12, 28) * w * (b.status ? 0 : 1)
      own = 1
      bend(stalk) { n in 0.40 * dip * (1 - smooth(n, 8, 16)) }
      bend(sentinel) { n in smooth(t - 0.8 * (8 - min(n, 8)), 32, 56) * hold }
      push(V(0, -0.14, 0.05)) { n in dip * (1 - smooth(n, 1, 9)) }
      // Leans its whole length from one side to the other, twice.
      let sway = up * (pulse(t, 60, 78, 88, 106) - pulse(t, 96, 114, 124, 142))
      push(V(0.15 * near, -0.02, 0) * sway) { n in 1 - smooth(n, 0, 6) }
      roll -= near * 0.24 * sway
      yaw += near * 0.16 * sway
      pitch += 0.20 * dip - 0.34 * up
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        paws[i].reach += up * (1.42 + 0.30 * s * sway) - 0.3 * dip
        paws[i].spread += up * 0.95
        paws[i].bend -= up * 0.10
        paws[i].droop -= up * (0.55 + 0.30 * sin(t * 0.21 + s))
        feet[i].peel += 0.38 * up
      }
      push(V(0, 0.20, 0.08)) { n in up * smooth(n, 13, 21) }
      lash(t - 62, V(0.18 * hand, 0.12, 0), hold)
      lash(t - 98, V(-0.18 * hand, 0.12, 0), hold)
      puff += 0.7 * up
      prick += SIMD2(repeating: 0.4 * up)
      look = dip > 0.4 ? .shut : up > 0.3 ? .glare : .open
      mouth = up > 0.4 ? .shout : .smile
      jaw += up * (0.45 + 0.15 * sin(t * 0.21))
      if slam > 0 {
        bend(prowl) { n in slam * (1 - smooth(n, 12, 20)) }
        push(V(0, -0.12, 0)) { n in pulse(h, 4, 7, 9, 18) * (1 - smooth(n, 2, 8)) }
        for i in 0..<2 {
          set(i, pulse(h, 3, 6, 13, 22) * w, 0)
          paws[i].reach += 0.8 * pulse(h, 0, 2, 3, 6)
        }
        pitch += 0.24 * slam
        look = .glare
        mouth = .shout
        jaw += 0.4 * slam
      }
    }

    // The war dance. Back up in a hoop, brush like a bottle, and four stiff
    // hops that go sideways as much as anywhere.
    mutating func menace(_ b: BattleBeat, _ w: Float, dance: Bool) {
      let t = b.age * (215 / max(1, b.statusDuration))
      let on = pulse(t, 8, 30, 158, 186) * w
      own = 1
      bend(hoop) { n in on * smooth(t + 0.6 * (12 - n), 10, 34) }
      drop(t, 10, 24, along: 0)
      puff += 1.0 * on
      look = .glare
      mouth = .frown
      let beats: [(Float, Float)] = dance
        ? [(40, 1), (58, -1), (76, 1), (94, -1), (112, 1), (130, 0)]
        : [(40, 0.8), (66, 0), (130, -0.6), (148, 0)]
      for i in 0..<2 {
        for (k, m) in beats.enumerated() {
          let a = m.0, late = Float(i) * 2
          let q = V(0.20 * near * m.1, 0, 0.05 * Float(k % 2))
          paws[i].print.hop(t, a + late, a + 10 + late, to: Self.palm(side(i), 0) + q, high: 0.12)
          feet[i].hop(t, a + 3 + late, a + 13 + late, to: Self.sole(side(i), 0) + q, high: 0.12)
        }
        paws[i].down *= on
      }
      var x: Float = 0
      for m in beats {
        x += (0.20 * near * m.1 - x) * smooth(t, m.0 + 1, m.0 + 12)
        shift.y += 0.13 * arc(t, m.0 + 1, m.0 + 13) * on
        push(V(0, -0.07, 0)) { n in pulse(t, m.0 + 11, m.0 + 14, m.0 + 15, m.0 + 20) * on * (1 - smooth(n, 6, 12)) }
        lash(t - m.0 - 9, V(-0.12 * near * m.1, 0.14, 0), on, pace: 0.9)
      }
      shift.x += x * on
      facing += near * 0.30 * on * (dance ? sin((t - 40) * 0.175) : 0.6)
      yaw -= near * 0.30 * on * (dance ? sin((t - 40) * 0.175) : 0.6)
      if dance {
        roll += 0.16 * sin((t - 40) * 0.175) * on
        mouth = .smile
      } else {
        // Then it says what it came to say, from as close as it dares.
        let cry = pulse(t, 78, 90, 122, 136) * w
        push(V(0, -0.02, 0.17)) { n in cry * (1 - smooth(n, 1, 7)) }
        let silent = b.move == .leer || b.move == .block || b.move == .taunt
        pitch += silent ? 0.16 * cry : -0.14 * cry
        lay += 0.95 * cry + 0.4 * on
        yaw += (silent ? 0 : 0.05) * sin(t * 1.5) * cry
        roll += silent ? near * 0.32 * pulse(t, 92, 104, 116, 128) * w : 0
        if !silent {
          jaw += 1.0 * cry
          if cry > 0.25 { mouth = .shout }
          chest += 1.2 * pulse(t, 62, 76, 80, 92) * w
        }
      }
    }

    // Three quick turns of itself and the brush pulled in over the top.
    mutating func curl(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.status ? b.statusDuration - 52 : 150
      let on = pulse(t, 6, 24, end, end + 30) * w
      own = 1
      bend(nest) { n in pulse(t - 0.3 * n, 4, 20, end - 4, end + 24) * w }
      tuck = max(tuck, on)
      shift.y += 0.13 * arc(t, 6, 24) * w
      if t < 40 { facing -= hand * 2 * .pi * smooth(t, 6, 34) }
      yaw += hand * 1.15 * on
      pitch += 0.42 * on
      lay += 0.45 * on
      facing += near * 0.95 * on
      puff += 0.05 * on
      for i in 0..<2 {
        paws[i].reach -= 0.5 * on
        paws[i].bend += 0.6 * on
      }
      // Something bounces off it.
      let ping = t - 88
      push(V(0, 0.05 * ring(ping, 30, 0.7), 0)) { _ in w }
      puff += 0.5 * pulse(ping, 0, 3, 6, 24) * w
      let peek = pulse(t, end - 34, end - 26, end - 10, end) * w
      pitch -= 0.34 * peek
      push(V(0, 0.09, 0.05)) { n in peek * (1 - smooth(n, 0, 4)) }
      prick += SIMD2(repeating: 0.6 * peek)
      look = peek > 0.3 ? .wide : on > 0.35 ? (abs(ping - 6) < 8 ? .wince : .shut) : .open
      mouth = on > 0.35 ? .frown : .smile
    }

    // Treads its bed round once, yawns, and goes out like a lamp.
    mutating func sleep(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration - 48
      let down = pulse(t, 38, 78, end, end + 34) * w
      let yawn = pulse(t, 6, 20, 30, 42) * w
      own = 1
      pitch -= 0.42 * yawn
      jaw += 1.0 * yawn
      chest += 1.4 * yawn
      for i in 0..<2 {
        paws[i].reach += yawn * (i == 0 ? 1.5 : 1.1)
        paws[i].spread += 0.5 * yawn
      }
      bend(prowl) { n in 0.6 * pulse(t, 30, 42, 50, 66) * w * (1 - smooth(n, 10, 16)) }
      bend(nest) { n in pulse(t + 0.8 * (n - 22), 26, 66, end - 6, end + 26) * w }
      if t < 86 { facing -= hand * 2 * .pi * smooth(t, 34, 84) }
      tuck = max(tuck, pulse(t, 34, 46, end + 10, end + 32) * w)
      yaw += hand * 1.15 * down
      pitch += 0.30 * down
      roll += hand * 0.30 * down
      facing += near * 0.95 * down
      lay += 0.45 * down
      for i in 0..<2 { paws[i].reach -= 0.5 * down; paws[i].bend += 0.6 * down }
      let snore = pulse(t, 84, 104, 108, 128) + pulse(t, 126, 146, 149, 164)
      chest += 1.5 * snore * down
      push(V(0, 0.022, 0) * snore * down) { n in 1 - smooth(n, 5, 12) }
      jaw += 0.14 * snore * down
      // It is chasing something.
      prick[0] += 0.6 * ring(t - 116, 22, 0.9) * w
      lash(t - 118, V(0.05 * hand, 0.08, 0), w)
      look = yawn > 0.3 ? .wince : down > 0.3 ? .shut : t > 24 && t < end + 34 ? .half : .open
      mouth = yawn > 0.25 ? .shout : snore > 0.5 ? .peep : .smile
    }

    // Head on one side, paws to its cheeks, and it knows exactly.
    mutating func charm(_ b: BattleBeat, _ w: Float) {
      let t = b.age * (215 / (b.status ? max(1, b.statusDuration) : 264))
      let on = pulse(t, 12, 40, 160, 194) * w
      own = 1
      bend(sentinel) { n in 0.55 * on * (1 - smooth(n, 8, 14)) }
      let first = pulse(t, 30, 48, 82, 96), second = pulse(t, 86, 104, 140, 160)
      let tilt = (first - second) * w
      roll += near * 0.42 * tilt
      push(V(0.10 * near, -0.02, 0.03) * tilt) { n in 1 - smooth(n, 0, 6) }
      yaw -= near * 0.14 * tilt
      for i in 0..<2 {
        paws[i].reach += 1.30 * on
        paws[i].spread += 0.16 * on
        paws[i].bend -= 0.05 * on
        paws[i].droop -= 0.25 * on
        feet[i].peel += 0.7 * pulse(t, i == 0 ? 44 : 100, i == 0 ? 52 : 108, i == 0 ? 74 : 130, i == 0 ? 84 : 142) * w
      }
      push(V(0, 0.24, 0.10)) { n in on * smooth(n, 12, 20) }
      let swish = sin((t - 30) * 0.15) * on
      push(V(0.20 * swish, 0, 0)) { n in smooth(n, 11, 21) }
      puff += 0.35 * on
      prick += SIMD2(0.35, 0.35) * on
      look = on > 0.4 ? (t > 104 && t < 136 ? .happy : .open) : .open
      mouth = .smile
    }

    // Down a hole. The shared path does the travelling.
    mutating func burrow(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      float = 1
      let burst = pulse(h, 0, 4, 12, 28) * w
      let under = pulse(t, 18, 34, 236, 256) * w * (1 - smooth(h, 0, 3))
      bend(prowl) { n in smooth(t + 0.4 * n, 4, 18) * w * (1 - smooth(h, 12, 32)) }
      bend(arrow) { n in 0.8 * under * (1 - burst) }
      for i in 0..<2 {
        // Shovels hand over hand.
        let dig = sin(t * 0.75 + Float(i) * .pi)
        let on = pulse(t, 2, 8, 30, 40) * w
        paws[i].reach += on * (0.6 + 0.8 * dig)
        paws[i].bend += on * 0.4 * (1 - dig)
      }
      tuck = max(tuck, smooth(t, 14, 24) * w * (1 - smooth(h, 20, 30)))
      turf = t < 14 || h > 30
      // Straight up out of the hole, right under its chin.
      bend(sentinel) { n in 0.9 * burst }
      shift.z -= 0.30 * burst
      for i in 0..<2 { paws[i].reach += 1.6 * burst; paws[i].spread += 0.4 * burst }
      pitch += 0.24 * under - 0.34 * burst
      lay += 0.9 * under
      look = h >= 0 || t < 40 ? .glare : .shut
      mouth = burst > 0.2 ? .shout : .frown
      jaw += 0.6 * burst
      if h > 26 { look = .open; mouth = .smile }
    }

    // MARK: on the other end of it

    mutating func suffer(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      own = 1
      if b.missed {
        // Goes flat on its belly and lets it pass over.
        let duck = pulse(t, 46, 62, 92, 124)
        bend(prowl) { n in duck * (1 - smooth(n, 18, 24)) }
        push(V(0, -0.24, -0.06)) { n in duck * (1 - smooth(n, 1, 8)) }
        shift.x -= near * 0.10 * duck
        lay += duck
        pitch += 0.05 * duck
        for i in 0..<2 { set(i, smooth(t, 52, 62) * (1 - smooth(t, 100, 116)), 0); paws[i].spread += 0.5 * duck }
        look = t > 50 && t < 92 ? .wince : t > 92 && t < 124 ? .wide : .open
        lash(t - 60, V(0, -0.10, 0), 1)
        prick[0] += 0.7 * pulse(t, 98, 106, 116, 134)
        return
      }
      let brace = smooth(b.performanceAge, 64, 100) * w * (1 - smooth(h, 0, 3))
      let press = b.pressure * w * (1 - smooth(h, 0, 4))
      push(V(0, -0.05, -0.10)) { n in brace * (1 - smooth(n, 1, 8)) }
      push(V(0, 0.01, -0.17)) { n in press * (1 - smooth(n, 0, 7)) }
      lay += 0.45 * brace + 0.7 * press
      pitch += 0.10 * brace - 0.12 * press
      yaw += 0.05 * sin(t * 1.3) * press
      puff += 0.5 * press + 0.2 * brace
      for i in 0..<2 {
        paws[i].reach += 0.45 * press + 0.2 * brace
        paws[i].bend += 0.4 * press + 0.3 * brace
      }
      if press > 0.25 { look = .worry; mouth = .frown } else if brace > 0.6 { mouth = .frown }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      let a = h - late
      guard a >= 0 else { return }
      // The skull goes first. The spine is still finding out.
      let jolt = pulse(a, 0, 3, 5, 14)
      bend(recoil) { n in pulse(a - 0.45 * n, 0, 5, 9, 27) }
      push(V(near * 0.13, 0.02, -0.12)) { n in pulse(a - 0.5 * n, 0, 4, 6, 19) * (1 - smooth(n, 3, 12)) }
      push(V(-near * 0.08, 0, 0.06)) { n in pulse(a - 0.5 * n, 9, 15, 17, 30) * (1 - smooth(n, 3, 12)) }
      yaw += near * (0.62 * jolt - 0.26 * pulse(a, 8, 15, 17, 30))
      roll += near * (0.44 * jolt - 0.20 * pulse(a, 8, 15, 17, 30))
      pitch += -0.40 * jolt + 0.24 * pulse(a, 14, 21, 23, 33)
      // Two hops back on the hind feet, and a step up to the mark again.
      let slip = 0.22 * (smooth(a, 1, 8) + 0.6 * smooth(a, 9, 16))
      let back = b.knockout ? 0 : smooth(a, 22, 34)
      shift.z -= slip * (1 - back)
      shift.y += 0.10 * arc(a, 1, 8) + 0.05 * arc(a, 9, 16)
      for i in 0..<2 {
        let j = Float(i)
        feet[i].hop(a, 1 + j, 8 + j, to: Self.sole(side(i), -0.22), high: 0.11)
        feet[i].hop(a, 9 + j, 16 + j, to: Self.sole(side(i), -0.352), high: 0.06)
        if !b.knockout { feet[i].hop(a, 21 + 5 * j, 28 + 5 * j, to: Self.sole(side(i), 0), high: 0.06) }
        paws[i].reach += (i == 0 ? 1.5 : 1.0) * pulse(a, 0, 4, 9, 22)
        paws[i].spread += 0.75 * pulse(a, 0, 4, 9, 22)
        paws[i].bend -= 0.3 * jolt
      }
      lay += pulse(a, 0, 2, 14, 31)
      jaw += 0.75 * pulse(a, 0, 2, 9, 18)
      puff += 0.8 * pulse(a, 1, 6, 12, 32)
      lash(a - 2, V(0.15 * near, 0.30, 0), 1, pace: 0.9)
      look = a < 17 ? .wince : a < 30 ? .worry : .open
      mouth = a < 14 ? .shout : a < 30 ? .frown : .smile
      prick += SIMD2(-0.6, 0.6) * ring(a - 22, 16, 1.0)
      if b.knockout { faint(a) }
    }

    // Pulls itself up to its full height, forgets why, and goes over
    // sideways. The brush is the last to land.
    mutating func faint(_ a: Float) {
      let reel = pulse(a, 9, 16, 18, 25)
      bend(sentinel) { n in 0.8 * reel * (1 - smooth(n, 8, 14)) }
      push(V(-near * 0.12, 0, -0.04)) { n in reel * (1 - smooth(n, 0, 7)) }
      let u = smooth(a, 16, 31), fall = u * u
      bend(spent) { n in
        let v = smooth(a, 16 + 0.35 * n, 30 + 0.35 * n)
        return v * v
      }
      // Lying on its side it is wider than it is deep.
      push(V(0, 0.062, 0)) { n in fall * (1 - smooth(n, 12, 17)) }
      let bump = arc(a, 31, 38) + 0.3 * arc(a, 38, 43)
      push(V(0, 0.06, 0)) { n in bump * (1 - smooth(n, 2, 10)) }
      push(V(0, 0.34, 0)) { n in pulse(a, 18, 26, 30, 42) * smooth(n, 13, 22) }
      push(V(0, 0.10, 0)) { n in arc(a, 42, 49) * smooth(n, 15, 22) }
      // Belly to the camera, legs out.
      twist += near * 1.36 * fall
      lag = 0
      tuck = max(tuck, smooth(a, 19, 28))
      shift.z += 0.10 * fall
      yaw *= 1 - fall
      pitch += (0.16 - pitch) * fall
      roll += (near * 1.30 - 0.08 * bump * near - roll) * fall
      for i in 0..<2 {
        paws[i].reach += ((i == 0 ? 0.75 : 0.35) - paws[i].reach) * fall
        paws[i].spread += ((i == 0 ? 0.25 : -0.10) - paws[i].spread) * fall
        paws[i].bend += (-0.25 - paws[i].bend) * fall
        paws[i].droop += (0.15 - paws[i].droop) * fall
      }
      lay += (0.45 - lay) * fall
      puff *= 1 - fall
      jaw += (0.16 - jaw) * fall
      look = a < 15 ? .wince : a < 25 ? .wide : .shut
      mouth = a < 12 ? .shout : a < 25 ? .frown : .peep
    }

    // MARK: coming and going

    // Out of the ball in a ring, still rolling, and pops up like a cork.
    mutating func emerge(_ t: Float, _ land: Float) {
      let a = t - land
      let ball = 1 - smooth(a, 1, 12)
      own = 0
      turf = a > -3
      bend(nest) { n in 1 - smooth(a - 0.35 * abs(n - 8), 1, 12) }
      shift.y += 0.50 * (1 - smooth(a, -17, 0)) + 0.06 * arc(a, 1, 9)
      facing -= hand * (1 - smooth(a, -26, 7)) * 4 * .pi
      tuck = max(tuck, 1 - smooth(a, 0, 7))
      yaw += hand * 1.15 * ball
      pitch += 0.42 * ball
      lay += ball
      bend(sentinel) { n in pulse(a - 0.4 * n, 7, 15, 24, 40) }
      push(V(0, -0.06, 0)) { n in pulse(a, 17, 21, 23, 32) * (1 - smooth(n, 1, 8)) }
      for i in 0..<2 {
        paws[i].reach += -0.5 * ball + 0.7 * pulse(a, 8, 14, 18, 32)
        paws[i].bend += 0.6 * ball
        paws[i].spread += 0.6 * pulse(a, 8, 14, 18, 32)
        feet[i].peel += 0.35 * pulse(a, 10, 16, 24, 36)
      }
      yaw += near * (0.40 * pulse(a, 18, 24, 28, 34) - 0.30 * pulse(a, 28, 34, 36, 44))
      prick += SIMD2(-0.6, 0.6) * ring(a - 12, 22, 0.95)
      puff += 0.7 * pulse(a, 2, 10, 16, 38)
      lash(a - 6, V(0.14 * hand, 0.24, 0), 1, pace: 0.9)
      look = a < 6 ? .shut : a < 18 ? .wide : .open
      mouth = a > 10 && a < 26 ? .shout : .smile
      jaw += 0.45 * pulse(a, 9, 14, 20, 27)
    }

    // A corkscrew straight up, and then it wants to be told.
    mutating func triumph(_ t: Float, staged: Bool) {
      let dip = pulse(t, 0, 9, 11, 17), fly = arc(t, 12, 39), land = pulse(t, 36, 41, 43, 54)
      let show = pulse(t, 46, 58, 76, 91)
      push(V(0, -0.20, 0.05)) { n in (dip + 0.8 * land) * (1 - smooth(n, 1, 9)) }
      bend(sentinel) { n in max(pulse(t - 0.3 * n, 8, 17, 27, 38), 0.75 * show * (1 - smooth(n, 8, 14))) }
      push(V(0, 0.10, 0)) { n in pulse(t, 10, 18, 26, 38) * smooth(n, 9, 14) * (1 - smooth(n, 18, 22)) }
      shift.y += (staged ? 0.36 : 0.44) * fly
      turf = fly < 0.05
      tuck = max(tuck, smooth(t, 13, 16) * (1 - smooth(t, 35, 39)))
      if t > 12 && t < 39.5 { facing += near * 2 * .pi * smooth(t, 12, 39) }
      pitch += 0.20 * dip - 0.28 * fly + 0.14 * land - 0.12 * show
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        paws[i].reach += 1.9 * fly - 0.4 * dip + show * (1.40 + 0.32 * s * sin(t * 0.55))
        paws[i].spread += 0.5 * fly + 0.85 * show + 0.4 * land
        paws[i].droop -= 0.4 * fly + 0.4 * show
      }
      let wag = show * sin(t * 0.50)
      push(V(0.20 * wag, 0.10 * show, 0)) { n in smooth(n, 10, 20) }
      roll += near * 0.20 * show
      lay += 0.6 * fly - 0.1 * show
      prick += SIMD2(-0.6, 0.6) * ring(t - 41, 20, 0.95)
      puff += 0.6 * fly + 0.5 * show
      jaw += 0.65 * pulse(t, 12, 19, 33, 40) + 0.55 * show
      if t > 8 && t < 90 { look = t < 40 || show > 0.2 ? .happy : .open }
      mouth = fly > 0.15 || show > 0.2 ? .shout : .smile
    }
  }

  // MARK: casting

  private static func perform(_ e: inout Weasel, _ b: BattleBeat, _ w: Float) {
    switch b.move {
    case .dig, .dive: b.missed ? e.strike(b, .pounce, w) : e.burrow(b, w)
    case .scratch, .cut, .furyCutter, .falseSwipe, .leafBlade, .dragonClaw, .counter, .aerialAce, .wingAttack, .knockOff:
      e.strike(b, .rake, w)
    case .focusPunch, .brickBreak, .rockSmash, .skyUppercut, .armThrust, .karateChop, .lowKick, .doubleKick, .vitalThrow:
      e.strike(b, .punch, w)
    case .quickAttack, .pursuit, .faintAttack, .fakeOut: e.strike(b, .dart, w)
    case .surf, .muddyWater, .waterSpout, .rainDance, .sunnyDay, .hail, .sandstorm, .twister, .gust, .thunder,
         .thunderbolt, .thunderShock, .shockWave, .rockSlide, .rockTomb, .rockThrow, .sheerCold, .psychic, .futureSight,
         .cosmicPower, .earthquake, .magnitude, .lightScreen, .reflect, .calmMind, .meditate, .magicalLeaf, .confusion,
         .thunderWave, .flash:
      e.summon(b, w)
    case .rest, .recover: e.sleep(b, w)
    case .defenseCurl, .protect, .harden, .substitute: e.curl(b, w)
    case .attract, .amnesia, .yawn, .hypnosis, .confuseRay, .absorb, .megaDrain, .gigaDrain: e.charm(b, w)
    case .focusEnergy, .bulkUp, .swordsDance, .dragonDance, .mudSport: e.menace(b, w, dance: true)
    case .leer, .growl, .roar, .screech, .howl, .block, .taunt, .supersonic, .stringShot, .sandAttack, .curse, .toxic:
      e.menace(b, w, dance: false)
    default:
      if b.status { e.menace(b, w, dance: false) } else if b.ranged { e.blast(b, w) } else { e.strike(b, .pounce, w) }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 162, joints.count == 56, joints[0].name == "Spine0", joints[24].name == "Head",
      joints[30].name == "LArm", joints[36].name == "LFoot", joints[40].name == "EyeOpen", joints[55].name == "ChinFrown"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    var body = Weasel(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 76, 92)
    var recall: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      body.own = 1
      let attack = b.side == side
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if attack || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 14) * w * (1 - smooth(b.impact, 21, 37)))
        busy = max(busy, smooth(b.impact, 0, 4) * (1 - smooth(b.impact, 21, 37)))
      }
      if attack {
        perform(&body, b, w)
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          if t > 0 {
            body.triumph(t, staged: false)
            busy = max(busy, pulse(t, 0, 4, 78, 92))
          }
        }
      } else if !b.targetsSelf {
        body.suffer(b, w)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 4))
          recall = smooth(b.impact, 33, 42)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 72 {
        body.emerge(t, hero ? 27 : 25)
        busy = 1 - smooth(t, 50, 71)
      }
    }
    if cheer > 0 {
      // MoveFinish turns the partner to its trainer and springs it up.
      body.triumph(cheer, staged: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      body.bend(sentinel) { n in 0.7 * proud * (1 - smooth(n, 8, 14)) }
      body.puff += 0.4 * proud
      if proud > 0.6 { body.look = .happy }
    }
    body.idle(event.tick, 1 - busy)
    return solve(joints, body, stage, recall: recall)
  }

  private static func about(_ p: V, _ q: Q) -> M {
    var a = M(q)
    a.columns.3 = SIMD4(p - q.act(p), 1)
    return a
  }

  private static func solve(_ joints: [RescueJoint], _ e: Weasel, _ stage: Pose, recall: Float) -> [M] {
    let still = rest
    let bound = joints[anchor].pivot - still.nodes[anchor]
    let size = max(0.1, stage.scale)

    // The shared footwork bounces and pitches a standing animal about its
    // soles. Take it out again, except under ground and into the ball.
    let along = V2(0.8, -0.6) * -e.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), 0, dot(stage.position, along)) / size
    let lift = stage.lift / size * (1 - max(recall, e.float))
    let own = e.own * (1 - e.float)
    let heading = Q(angle: -stage.yaw * own, axis: y)
    let upright = Q(angle: -stage.tilt * (1 - e.float), axis: x)
    var root = M(upright * heading)
    root.columns.3 = SIMD4(upright.act(heading.act(-travel * own) - y * lift), 1)

    let place = stand + e.shift
    var goal = curve(e.path)
    let spun = Q(angle: e.facing, axis: y), hub = V(0, 0, goal[anchor].z)
    if e.facing != 0 { goal = goal.map { spun.act($0 - hub) + hub } }
    let pitch = headPitch + max(-0.9, min(1.0, e.pitch))
    let gaze = Q(angle: e.facing + max(-1.4, min(1.4, e.yaw)), axis: y) * Q(angle: pitch, axis: x) * Q(angle: e.roll, axis: z)
    if e.pin > 0 {
      // Middle of the lips to the socket the breath is drawn from.
      let mouth = goal[0] + gaze.act(V(0, -0.055, 0.56)) + place
      let d = (V(0, 0.448, 0.60) - mouth) * e.pin
      for i in 0..<anchor { goal[i] += d * (1 - smooth(Float(i), 2, 7)) }
    }
    let puff = max(0, min(1.3, e.puff))
    let nodes = settle(goal, turf: e.turf ? 0.004 - place.y : nil, puff: puff)
    // A roll starts at the skull and is still unwinding in the tail.
    func wound(_ i: Int) -> Float {
      guard e.twist != 0, e.lag != 0 else { return e.twist }
      let whole = 2 * Float.pi, u = min(1, abs(e.twist) / whole), n = Float(i) * e.lag / 5
      return (e.twist < 0 ? -1 : 1) * whole * smooth(u, n * 0.012, 0.72 + n * 0.0125)
    }
    var turns = frames(nodes, roll: wound)
    let skull = gaze * Q(angle: e.lag == 0 ? 0 : wound(0), axis: z)
    level(&turns, skull)

    var part = [M]()
    part.reserveCapacity(56)
    let chest = max(-0.6, min(2.2, e.chest))
    for i in 0..<count {
      // The brush stands out all round. A breath only fills the ribs.
      let n = Float(i)
      let fat = 1 + bulk(n, puff) + 0.022 * chest * pulse(n, 1, 3, 4, 7)
      let turn = turns[i], back = still.turns[i].inverse
      var a = M(turn) * M(diagonal: SIMD4(fat, fat, 1, 1)) * M(back)
      let p = SIMD4(still.nodes[i] + bound, 0)
      a.columns.3 = SIMD4(nodes[i] + place, 1) - a * p
      a.columns.3.w = 1
      part.append(root * a)
    }
    // Axes are the animal's own, at rest, about the joint.
    func hinge(_ parent: Int, _ joint: Int, _ q: Q, in frame: Q) {
      part.append(part[parent] * about(joints[joint].pivot, frame * q * frame.inverse))
    }
    let face = still.gaze
    var head = M(skull * face.inverse)
    head.columns.3 = SIMD4(nodes[0] + place - (skull * face.inverse).act(still.nodes[0] + bound), 1)
    part.append(root * head)
    let jaw = max(0, min(1.1, e.jaw))
    let gape = Q(angle: 0.24 * jaw, axis: x)
    hinge(24, 25, gape, in: face)
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1
      let mine = (s == e.near) ? e.prick[0] : e.prick[1]
      let lay = max(-0.3, min(1.1, e.lay)), out = max(-0.8, min(0.8, mine))
      let j = 26 + 2 * i
      // Back along the neck and a little down, never through it.
      hinge(24, j, Q(angle: -s * (0.16 * lay + 0.30 * out), axis: y) * Q(angle: -0.52 * lay - 0.10 * out, axis: x)
        * Q(angle: -s * 0.34 * lay, axis: z), in: face)
      hinge(j, j + 1, Q(angle: -0.20 * lay + 0.16 * out, axis: x) * Q(angle: -s * 0.18 * out, axis: z), in: face)
    }

    // Forelimbs. Loose ones hang from the shoulder, set ones run from the
    // shoulder to a wrist that is standing on its print.
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1, w = e.paws[s == e.near ? 0 : 1]
      let j = 30 + 3 * i, bind = still.arms[i]
      let trunk = turns[2] * still.turns[2].inverse
      let hub = nodes[2] + place + trunk.act(joints[j].pivot - still.nodes[2] - bound)
      let reach = max(-1.2, min(2.6, w.reach)), spread = max(-0.9, min(1.3, w.spread))
      let q0 = trunk * bind[0] * Q(angle: s * spread, axis: z) * Q(angle: -reach, axis: x)
      let q1 = q0 * bind[0].inverse * bind[1] * Q(angle: -max(-0.4, min(1.6, w.bend)), axis: x)
      let q2 = q1 * bind[1].inverse * bind[2] * Q(angle: max(-1.2, min(1.0, w.droop)), axis: x)
      let long = joints[j + 1].pivot - joints[j].pivot, short = joints[j + 2].pivot - joints[j + 1].pivot
      var elbow = hub + (q0 * bind[0].inverse).act(long)
      var wrist = elbow + (q1 * bind[1].inverse).act(short)
      var a = q0, b = q1, c = q2
      if e.turf {
        elbow.y = max(elbow.y, 0.10)
        wrist.y = max(wrist.y, 0.125)
      }
      if w.down > 0.001 {
        // The straight export stands with its wrists 0.115 off the turf.
        var goal = w.print.at + V(0, 0.120, 0)
        let far = goal - hub, limit: Float = 0.31
        if length(far) > limit { goal = hub + far * (limit / length(far)) }
        let line = goal - hub, bow = V(0, 0, -0.035) * max(0, 1 - length(line) / 0.24)
        let mid = hub + line * 0.60 + bow
        let down = V(0, -1, 0)
        let f0 = Q(from: down, to: normalize(mid - hub)), f1 = Q(from: down, to: normalize(goal - mid))
        let k = w.down
        elbow += (mid - elbow) * k
        wrist += (goal - wrist) * k
        a = simd_slerp(a, f0, k)
        b = simd_slerp(b, f1, k)
        c = simd_slerp(c, Q(angle: 0.9 * min(1, w.print.peel), axis: x), k)
      }
      func set(_ joint: Int, _ p: V, _ q: Q, _ q0: Q) {
        let r = q * q0.inverse
        var m = M(r)
        m.columns.3 = SIMD4(p - r.act(joints[joint].pivot), 1)
        part.append(root * m)
      }
      set(j, hub, a, bind[0])
      set(j + 1, elbow, b, bind[1])
      set(j + 2, wrist, c, bind[2])
    }

    // Hind feet, flat on the print or carried along under the hips.
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1, f = e.feet[s == e.near ? 0 : 1]
      let j = 36 + 2 * i, pivot = joints[j].pivot
      let sole = V(0, pivot.y, 0)
      let hang = nodes[anchor] + place + turns[anchor].act(V(0.191 * s, -0.285, -0.084))
      let peel = max(0, min(1.1, f.peel))
      var p = f.at + sole + V(0, 0.16 * peel * peel + 0.05 * peel, 0.05 * peel)
      let loose = p - hang, limit: Float = 0.30
      if length(loose) > limit { p = hang + loose * (limit / length(loose)) }
      let tuck = max(0, min(1, e.tuck))
      p += (hang - p) * tuck
      p.y = max(p.y, e.turf ? sole.y + 0.03 * tuck : -.infinity)
      let q = simd_slerp(Q(angle: 0.75 * peel, axis: x), turns[anchor] * Q(angle: e.turf ? 0.12 : 0.45, axis: x), tuck)
      var m = M(q)
      m.columns.3 = SIMD4(p - q.act(pivot), 1)
      part.append(root * m)
      // Toes stay down while the heel comes up.
      hinge(j, j + 1, Q(angle: -0.75 * peel * (1 - tuck) + (e.turf ? 0 : 0.25) * tuck, axis: x), in: Q(angle: 0, axis: y))
    }

    // One pair of eyes and one mouth forward, the rest back in the skull.
    // The first of each was bound in front, the others a hand behind it.
    let skullPart = part[24]
    // Whole steps of the vertex grid along the gaze, as skin162.mjs stored them.
    let forward = V(0, -8, 169) / 768
    func slot(_ on: Bool, _ first: Bool) -> M {
      var m = matrix_identity_float4x4
      if on != first { m.columns.3 = SIMD4(on ? forward : -forward, 1) }
      return skullPart * m
    }
    for i in 0..<8 { part.append(slot(i == e.look.rawValue, i == 0)) }
    for i in 0..<4 {
      let m = slot(i == e.mouth.rawValue, i == 0)
      part.append(m)
      part.append(m * about(joints[25].pivot + (i == 0 ? .zero : -forward), face * gape * face.inverse))
    }
    return part
  }
}
