import simd

// National 367 is Emerald 374, bound by skin367.mjs. A deep sea ambusher
// that hunts with its tail: the little fish on the end is a puppet, and it
// is the liveliest part of the animal. The rest lies in a loop on the turf,
// neck reared, and hardly moves until it goes off like a trap. A pose is a
// path for the spine. The body is laid along it link by link outwards from
// the loop, so it can uncoil and strike but never stretch.
enum HuntailRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  // --- The same spine as skin367.mjs, constant for constant.
  private static let count = 23, anchor = 13
  private static let link: Float = 0.12, headPitch: Float = 0.06
  private static let coil: [V] = [
    V(0, 0.86, 0.02), V(0, 0.82, -0.21), V(0.02, 0.65, -0.38), V(0.05, 0.43, -0.50),
    V(0.10, 0.22, -0.62), V(0.28, 0.12, -0.73), V(0.48, 0.105, -0.66), V(0.55, 0.10, -0.44),
    V(0.44, 0.095, -0.23), V(0.22, 0.10, -0.15), V(-0.01, 0.19, -0.17), V(-0.20, 0.37, -0.23),
  ]

  // Slide feeds the loop along its own path, like a rope through a ring.
  private static func curve(_ points: [V], slide: Float = 0) -> [V] {
    let last = points.count - 1
    let slope = points.indices.map { k -> V in
      let a = max(0, k - 1), b = min(last, k + 1)
      return (points[b] - points[a]) / Float(2 * (b - a))
    }
    return (0..<count).map { n in
      let i = Float(n) + slide * smooth(Float(n), 5, 10) * (1 - smooth(Float(n), 17, 22))
      let k = max(0, min(last - 1, Int(i / 2))), u = i / 2 - Float(k), w = u * u * (3 - 2 * u)
      return points[k] * (1 - w) + points[k + 1] * w
        + slope[k] * (2 * u * (1 - u) * (1 - u)) - slope[k + 1] * (2 * u * u * (1 - u))
    }
  }

  // From the axis to the lowest hide at each vertebra.
  private static let girth: [Float] = [
    0.30, 0.20, 0.175, 0.16, 0.145, 0.13, 0.12, 0.112, 0.104, 0.098, 0.092, 0.087,
    0.080, 0.075, 0.070, 0.066, 0.062, 0.060, 0.058, 0.058, 0.070, 0.090, 0.115,
  ]
  private static func settle(_ goal: [V], turf: Float? = nil) -> [V] {
    var p = goal
    if let turf { p[anchor].y = max(p[anchor].y, turf + girth[anchor]) }
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        var step = goal[i] - goal[i - d]
        // Between two very different paths a link can shrink to nothing.
        // Swing those over the top instead of letting them snap round.
        step += V(0.05, 0.10, 0.02) * max(0, 0.5 - length(step) / link)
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
  // Carry the back along the spine, always leaning it towards the sky. The
  // sky itself turns with the roll asked for at each vertebra.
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
    q[0] = simd_slerp(q[0], gaze, 0.5)
    q[1] = simd_slerp(q[1], q[0], 0.3)
  }
  private struct Rest {
    let nodes: [V], turns: [Q], gaze: Q
    init() {
      nodes = settle(curve(coil))
      gaze = Q(angle: headPitch, axis: x)
      var q = frames(nodes)
      level(&q, gaze)
      turns = q
    }
  }
  private static let rest = Rest()
  // --- End of the shared section.

  // Neck folded back over the loop, the trap set.
  private static let rear: [V] = [
    V(0, 1.02, -0.32), V(0, 0.99, -0.55), V(0, 0.80, -0.70), V(0.02, 0.56, -0.70),
    V(0.07, 0.33, -0.64), V(0.23, 0.16, -0.68), V(0.45, 0.105, -0.66), V(0.55, 0.10, -0.44),
    V(0.44, 0.095, -0.23), V(0.22, 0.10, -0.15), V(-0.01, 0.20, -0.17), V(-0.18, 0.40, -0.22),
  ]
  // Everything behind the skull runs out straight. Only the tail still holds.
  private static let lance: [V] = [
    V(0, 0.70, 0.72), V(0, 0.73, 0.49), V(0, 0.69, 0.26), V(0.01, 0.58, 0.05),
    V(0.04, 0.42, -0.12), V(0.14, 0.26, -0.27), V(0.31, 0.14, -0.39), V(0.49, 0.105, -0.35),
    V(0.52, 0.095, -0.13), V(0.35, 0.09, 0.02), V(0.12, 0.14, 0.05), V(-0.08, 0.27, 0.02),
  ]
  // Jaws level with the ground a jet is drawn from, shoulders humped behind.
  private static let crouch: [V] = [
    V(0, 0.56, 0.02), V(0, 0.64, -0.21), V(0, 0.63, -0.44), V(0.04, 0.48, -0.62),
    V(0.12, 0.27, -0.71), V(0.32, 0.13, -0.73), V(0.52, 0.105, -0.60), V(0.55, 0.10, -0.36),
    V(0.41, 0.095, -0.17), V(0.18, 0.10, -0.13), V(-0.04, 0.21, -0.17), V(-0.22, 0.38, -0.25),
  ]
  // As tall as the neck will go with the loop pulled in under it.
  private static let tower: [V] = [
    V(0, 1.18, -0.10), V(0, 1.06, -0.30), V(0, 0.84, -0.39), V(0.02, 0.60, -0.43),
    V(0.06, 0.37, -0.50), V(0.20, 0.19, -0.62), V(0.42, 0.11, -0.65), V(0.53, 0.10, -0.45),
    V(0.44, 0.095, -0.24), V(0.23, 0.10, -0.15), V(0.00, 0.21, -0.13), V(-0.20, 0.39, -0.16),
  ]
  // Wound tight with the chin on the top turn and the lure tucked away.
  private static let nest: [V] = [
    V(0.02, 0.52, 0.04), V(0.00, 0.57, -0.19), V(0.12, 0.50, -0.38), V(0.33, 0.35, -0.42),
    V(0.46, 0.20, -0.25), V(0.42, 0.11, -0.04), V(0.21, 0.10, 0.09), V(-0.03, 0.095, 0.05),
    V(-0.19, 0.09, -0.12), V(-0.19, 0.085, -0.35), V(-0.02, 0.16, -0.50), V(0.20, 0.33, -0.55),
  ]
  // The tail swung up over the back with the puppet hung beside the jaw.
  private static let puppet: [V] = [
    V(0, 0.90, -0.12), V(0, 0.86, -0.35), V(0.04, 0.69, -0.50), V(0.10, 0.47, -0.58),
    V(0.20, 0.26, -0.64), V(0.39, 0.13, -0.66), V(0.55, 0.105, -0.50), V(0.51, 0.10, -0.27),
    V(0.31, 0.13, -0.15), V(0.09, 0.24, -0.12), V(-0.13, 0.36, -0.11), V(-0.34, 0.53, -0.07),
  ]
  // Tail cocked high behind the crest like a hammer.
  private static let hammer: [V] = [
    V(0, 0.72, 0.16), V(0, 0.72, -0.07), V(0.02, 0.59, -0.26), V(0.06, 0.39, -0.38),
    V(0.13, 0.21, -0.51), V(0.30, 0.12, -0.63), V(0.50, 0.105, -0.56), V(0.53, 0.14, -0.33),
    V(0.43, 0.32, -0.24), V(0.28, 0.52, -0.27), V(0.12, 0.72, -0.33), V(-0.03, 0.93, -0.35),
  ]
  // Out of the water and over: the skull leads, the tail is still climbing.
  private static let arch: [V] = [
    V(0, 0.68, 0.62), V(0, 0.87, 0.48), V(0, 0.98, 0.27), V(0.01, 0.98, 0.03),
    V(0.04, 0.88, -0.18), V(0.09, 0.72, -0.35), V(0.12, 0.54, -0.50), V(0.09, 0.40, -0.69),
    V(0.02, 0.36, -0.92), V(-0.05, 0.41, -1.14), V(-0.06, 0.54, -1.34), V(-0.02, 0.71, -1.51),
  ]
  // Straight up out of the floor.
  private static let breach: [V] = [
    V(0, 1.10, 0.28), V(0, 0.92, 0.13), V(0, 0.70, 0.04), V(0.01, 0.46, 0.00),
    V(0.04, 0.24, -0.09), V(0.13, 0.12, -0.28), V(0.29, 0.105, -0.46), V(0.50, 0.10, -0.38),
    V(0.51, 0.095, -0.14), V(0.31, 0.10, -0.01), V(0.08, 0.20, -0.02), V(-0.13, 0.36, -0.06),
  ]
  // All the string gone out of it.
  private static let limp: [V] = [
    V(-0.04, 0.50, 0.25), V(0.00, 0.42, 0.03), V(0.06, 0.25, -0.17), V(0.19, 0.16, -0.38),
    V(0.41, 0.12, -0.46), V(0.60, 0.11, -0.32), V(0.69, 0.10, -0.09), V(0.87, 0.09, 0.06),
    V(1.08, 0.08, -0.05), V(1.12, 0.07, -0.28), V(0.95, 0.07, -0.46), V(0.72, 0.07, -0.52),
  ]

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

  private struct Eel {
    let near: Float                    // local X toward the camera
    // The loop lies away from the camera, so the puppet is on the near side.
    var hand: Float { -near }
    var path: [V]
    var shift = V.zero                 // the whole animal, in its own lane
    var facing: Float = 0              // the whole animal, about the loop
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0  // skull, free of the neck
    var slide: Float = 0
    var twist: Float = 0, lag: Float = 0  // roll along the spine, late toward the tail
    var jaw: Float = 0.62              // 1 shut on the fangs, 0 as modelled, below that a gape
    var lick: Float = 0
    var crest: Float = 0, splay: Float = 0  // laid back along the neck, spread
    var paddle = SIMD2<Float>.zero     // left, right: pressed out from the jaw
    var comb = [Float](repeating: 0, count: 7)  // vanes, folded sideways
    var bristle: Float = 0
    var wag: Float = 0, nod: Float = 0, spin: Float = 0, pinch: Float = 0  // the puppet
    var own: Float = 0                 // 1 replaces the shared footwork
    var pin: Float = 0                 // 1 holds the mouth where a jet starts
    var float: Float = 0               // 1 follows the shared height
    var turf = true

    init(_ near: Float) {
      self.near = near
      path = coil.map { $0 * V(-near, 1, 1) }
    }

    // Each vertebra asks for its own weight, so a change runs down the body.
    mutating func bend(_ shape: [V], _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += (shape[k] * V(hand, 1, 1) - path[k]) * weight(Float(2 * k)) }
    }
    mutating func bend(_ shape: [V], _ weight: Float) { bend(shape) { _ in weight } }
    mutating func push(_ d: V, _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += d * weight(Float(2 * k)) }
    }
    // A bump that passes from the skull to the tail root.
    mutating func ripple(_ t: Float, _ d: V, _ w: Float, pace: Float = 1.9) {
      guard t > 0, t < 80, w != 0 else { return }
      push(d) { n in w * pulse(t - n * pace, 0, 7, 9, 21) * smooth(n, -1, 4) }
    }
    mutating func comb(_ t: Float, _ w: Float) {
      for i in 0..<7 { comb[i] += w * ring(t - 4 * Float(i), 30, 0.42) }
    }

    // The puppet darts, stops dead, and darts again. A real fish never
    // swims in a circle and never repeats a gap.
    mutating func dart(_ t: Float, _ s: Float, _ w: Float) {
      guard t > 0, t < 46 else { return }
      wag += w * s * (0.75 * pulse(t, 0, 4, 9, 24) + 0.30 * ring(t - 4, 34, 0.85))
      nod += w * 0.28 * pulse(t, 2, 7, 12, 30)
      pinch += w * 0.8 * pulse(t, 0, 3, 6, 16)
      push(V(-0.075 * s, 0.030, 0.050) * w) { n in smooth(n, 14, 22) * pulse(t, 0, 6, 12, 38) }
    }
    mutating func chomp(_ t: Float, _ w: Float) {
      jaw += w * (-0.55 * pulse(t, 0, 7, 9, 12) + 0.42 * pulse(t, 10, 13, 16, 26))
      pitch += w * (-0.07 * pulse(t, 0, 7, 9, 13) + 0.06 * pulse(t, 11, 14, 16, 26))
    }

    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(tick % 742), c = Float(tick % 149)
      // Gills. In slowly, held, out quickly.
      let breath = smooth(c, 0, 58) * (1 - smooth(c, 82, 118))
      push(V(0, 0.026, -0.018) * w * breath) { n in 1 - smooth(n, 0, 9) }
      pitch += w * (-0.035 * breath + 0.03 * pulse(c, 96, 112, 122, 146))
      jaw += w * 0.10 * (0.4 - breath)
      splay += w * 0.16 * breath
      paddle += SIMD2(repeating: w * 0.20 * pulse(c, 66, 88, 98, 130))

      // It holds the eye of the thing opposite and lets the neck drift.
      let left = pulse(t, 24, 78, 128, 176), right = pulse(t, 150, 206, 246, 300)
      let lean = left - 0.8 * right + 0.5 * pulse(t, 560, 604, 640, 700)
      push(V(0.095 * lean, -0.028 * abs(lean), 0.02 * abs(lean)) * w) { n in 1 - smooth(n, 1, 8) }
      yaw -= w * 0.15 * lean
      roll -= w * 0.09 * lean

      // Three darts of the lure, a wait, and one more to be sure.
      for (at, s, k) in [(Float(66), Float(1), Float(1)), (92, -1, 0.8), (111, 1, 0.55), (212, -1, 0.9),
                         (478, 1, 0.8), (505, -1, 1), (662, 1, 0.6)] {
        dart(t - at, s, k * w)
      }
      // The puppet is pleased with itself. The owner looks round to check.
      let glance = pulse(t, 488, 508, 536, 560)
      yaw -= w * hand * 0.50 * glance
      pitch += w * 0.12 * glance
      roll += w * 0.10 * glance

      // A wide slow gape, crest up, then two dry snaps.
      let gape = pulse(t, 330, 366, 388, 403)
      jaw -= w * 0.86 * gape
      lick += w * 0.7 * pulse(t, 344, 368, 384, 400)
      pitch -= w * 0.17 * gape
      crest -= w * 0.30 * gape
      splay += w * 0.55 * gape
      push(V(0, 0.055, -0.05) * w * gape) { n in 1 - smooth(n, 1, 9) }
      paddle += SIMD2(repeating: w * 0.55 * gape)
      jaw += w * 0.36 * pulse(t, 398, 404, 408, 418)
      chomp(t - 418, w)
      comb(t - 396, 0.42 * w)

      // The loop gathers itself a hand's breadth and lets go again.
      slide += w * (0.85 * pulse(t, 556, 612, 648, 728) - 0.45 * pulse(t, 262, 312, 420, 470))
      comb(t - 572, 0.24 * w)
    }

    // Out of the ball in a tight ring, already turning, and it unwinds
    // from the tail so the jaws arrive last.
    mutating func emerge(_ t: Float, _ land: Float) {
      let a = t - land
      let ball = 1 - smooth(a, -3, 16)
      turf = a > -4
      bend(nest) { n in 1 - smooth(a + 0.35 * n, 1, 19) }
      shift.y += 0.55 * (1 - smooth(a, -17, 0)) + 0.10 * arc(a, 1, 14)
      facing += (1 - smooth(a, -24, 13)) * 2 * .pi * near
      push(V(0, -0.045, 0)) { n in pulse(a, -1, 2, 3, 11) * (1 - smooth(n, 4, 12)) }
      push(V(0, 0.20, 0.05)) { n in pulse(a, 8, 17, 20, 38) * (1 - smooth(n, 1, 9)) }
      jaw += 0.38 * ball - 1.0 * pulse(a, 12, 18, 27, 38)
      lick += 0.6 * pulse(a, 14, 20, 26, 36)
      pitch += 0.30 * ball - 0.20 * pulse(a, 10, 18, 26, 38)
      crest += 0.95 * ball - 0.32 * pulse(a, 12, 19, 26, 42)
      splay += 0.7 * pulse(a, 12, 19, 27, 42) - 0.3 * ball
      paddle += SIMD2(repeating: 0.7 * pulse(a, 10, 18, 26, 42) - 0.3 * ball)
      comb(a - 12, 0.7)
      dart(a - 20, 1, 0.9)
    }

    enum Blow { case bite, ram, roll, fall }
    // Fold back over the loop, then let it all go down one line. The loop
    // skates in behind and the neck recoils off whatever it hit.
    mutating func strike(_ b: BattleBeat, _ blow: Blow, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let quick = b.move == .bite || b.move == .headbutt || b.move == .facade
      let drive: Float = quick ? 5 : 4
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let ready = w * (1 - hit)
      let set = quick ? smooth(t, 6, 36) : smooth(t, 16, 74)
      let go = quick ? smooth(t, 42, 70) : smooth(t, 92, 148)
      let wind = set * (1 - go) * ready
      let creep = go * ready
      let after = h - drive
      let stay = hit * (1 - smooth(after, blow == .bite || blow == .roll ? 9 : 4, 30))
      let snap = pulse(after, -2, 0, 3, 9)
      own = max(own, w)

      // Waiting: low, close, coiled and trembling. Contact: full length.
      bend(rear) { n in 0.92 * max(wind, 0.80 * creep) * (1 - smooth(n, 10, 20)) }
      push(V(0, -0.20, 0.12)) { n in creep * (1 - smooth(n, 2, 11)) }
      bend(lance) { n in smooth(b.contact ?? 0, 0.10 * n, drive + 0.10 * n) * (b.missed ? 0 : 1) * (1 - smooth(after, 6 + 0.3 * n, 27)) }
      shift.z += -0.10 * wind + 0.46 * creep + 0.62 * stay
      shift.x += near * (0.10 * wind - 0.05 * creep)
      slide += 0.7 * wind - 0.8 * creep
      ripple(t - (quick ? 40 : 92), V(0.085, 0.01, 0), w * (1 - hit), pace: 1.2)
      ripple(t - (quick ? 56 : 118), V(-0.075, 0.01, 0), w * (1 - hit), pace: 1.2)
      push(V(0.010, 0.006, 0) * sin(t * 1.35)) { n in creep * smooth(t, 150, 190) * (1 - smooth(n, 0, 7)) }
      comb(after, 0.8 * hit)
      dart(after - 3, -1, hit)
      wag += 0.22 * sin(t * 0.9) * wind
      crest += 0.75 * (creep + stay) - 0.25 * wind
      splay += 0.5 * wind - 0.4 * creep
      paddle += SIMD2(repeating: 0.55 * wind - 0.45 * creep + 0.7 * pulse(after, 3, 9, 14, 28))

      // Neck thrown back in a hoop, then the loop catches the weight.
      push(V(near * 0.05, 0.17, -0.10)) { n in hit * pulse(after - 0.4 * n, 8, 15, 17, 30) * (1 - smooth(n, 3, 12)) }

      switch blow {
      case .bite, .roll:
        jaw += -0.35 * wind - 1.02 * creep - 1.05 * hit * (1 - smooth(after, -2.5, 0))
        jaw += 0.42 * hit * pulse(after, -1, 0.5, 10, 20)
        pitch += -0.14 * wind - 0.20 * creep - 0.30 * hit * (1 - smooth(after, -2, 0.5)) + 0.24 * snap
        // Hangs on and worries it from side to side.
        let worry = sin(after * 0.95) * pulse(after, 1, 3, 9, 14) * hit
        yaw += 0.42 * worry
        roll += 0.30 * worry
        push(V(0.055, 0, 0) * worry) { n in smooth(n, 0, 4) * (1 - smooth(n, 6, 13)) }
        if blow == .roll {
          // An eel's own trick: lock the jaws and spin the whole body.
          twist += near * 2 * .pi * smooth(after, 0, 15) * hit * (after < 15.5 ? 1 : 0)
          lag = 5
          shift.y += 0.13 * arc(after, 1, 16) * hit
        }
      case .ram:
        jaw += 0.36 * max(wind, creep, stay)
        pitch += 0.12 * wind + 0.30 * creep + 0.42 * stay
        push(V(0, 0.08, 0)) { n in stay * (1 - smooth(n, 0, 6)) }
        roll += near * 0.16 * snap
      case .fall:
        // Climbs the water and comes down on it from above.
        let rise = smooth(t, 60, 134) * ready
        bend(breach) { n in rise * smooth(t - 1.4 * n, 60, 128) }
        shift.y += rise * (0.30 + 0.03 * sin(t * 0.17))
        turf = rise < 0.02
        shift.y += 0.46 * arc(h, 0, drive + 1) * hit
        jaw -= 0.75 * rise
        pitch += -0.42 * rise + 0.50 * hit * pulse(after, -3, 0, 4, 12)
        twist -= near * (0.18 + 0.20 * sin(t * 0.11)) * rise
        crest += 0.5 * rise
      }

      if b.missed {
        // Teeth shut on nothing, and the neck follows them past.
        let a = b.age, gone = pulse(a, 62, 84, 92, 134), clack = pulse(a, 80, 83, 92, 106)
        bend(lance) { n in 0.9 * pulse(a - 0.3 * n, 62, 82, 94, 132) }
        shift.z += 0.50 * gone
        yaw += near * 0.35 * pulse(a, 82, 98, 106, 136)
        push(V(near * 0.16, -0.06, 0)) { n in gone * (1 - smooth(n, 0, 8)) }
        jaw += blow == .bite || blow == .roll ? 1.05 * smooth(a, 78, 82) * creep + 0.40 * clack : 0
        pitch += 0.20 * clack
        roll += near * 0.25 * gone
        comb(a - 82, 0.7)
        chomp(a - 104, 0.8)
      }
    }

    // Swallow the pool, then the jet shoves the head back down the neck and
    // the loop has to brace it.
    mutating func jet(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 3, 13))
      let sip = pulse(t, 4, 32, 41, 53) * hold
      let pour = smooth(t, 43, 54) * hold
      let last = pulse(h, 0, 3, 6, 15) * w
      bend(rear) { n in 0.75 * sip * (1 - smooth(n, 8, 18)) }
      bend(crouch) { n in max(smooth(t - 0.5 * n, 42, 56), 0) * w * (1 - smooth(h, 10, 32)) }
      pin = max(pin, smooth(t, 14, 48) * w * (1 - smooth(h, 9, 24)))
      // Each gulp can be seen going down, and the water coming back up.
      for k in 0..<3 { ripple(t - 6 - 11 * Float(k), V(0, -0.050, 0.01), hold, pace: 1.1) }
      let surge = (t - 46).truncatingRemainder(dividingBy: 23)
      if t > 46 { push(V(0.012, 0.050, 0)) { n in pour * pulse(-(surge - 23) - n * 1.2, 0, 4, 5, 12) * smooth(n, 1, 4) } }
      jaw += -0.95 * sip - 0.34 * pour - 0.55 * last + 0.30 * pulse(h, 12, 17, 22, 34) * w
      lick -= 0.5 * pour
      pitch += -0.16 * sip + 0.05 * pour - 0.10 * last + 0.018 * sin(t * 1.25) * pour
      roll += 0.015 * sin(t * 0.93) * pour
      crest += 0.55 * pour + 0.25 * last - 0.28 * sip
      splay += 0.5 * sip
      paddle += SIMD2(repeating: 0.75 * pour + 0.2 * sip)
      slide -= 0.6 * pour * smooth(t, 60, 200) + 0.5 * last
      bristle += 0.5 * pour
      comb(t - 50, 0.5 * w)
      comb(h, 0.6 * w)
      nod += 0.35 * pour
      wag += 0.30 * ring(t - 48, 70, 0.32) * w
      push(V(0, 0.09, -0.07)) { n in pulse(h - 0.4 * n, 12, 20, 22, 36) * w * (1 - smooth(n, 3, 11)) }
      if pour > 0.1 { pinch += 0.35 * pour }
    }

    // Sea, sky and weather. Climbs its own height, corkscrewing, and holds
    // the wave up on the paddles.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = (b.status ? 1 - smooth(t, 150, 205) : 1 - smooth(h, 0, 8)) * w
      let dip = pulse(t, 4, 26, 34, 52) * hold
      let up = smooth(t, 36, 78) * hold
      let crash = pulse(h, 0, 5, 9, 26) * w
      own = max(own, w)
      bend(nest) { n in 0.55 * dip * (1 - smooth(n, 12, 20)) }
      bend(tower) { n in smooth(t - 1.1 * n, 34, 74) * hold }
      bend(lance) { n in 0.80 * smooth(h - 0.3 * n, 0, 7) * w * (b.status ? 0 : 1 - smooth(h, 12, 34)) }
      shift.z += 0.12 * crash
      twist -= near * 0.45 * pulse(t, 38, 58, 74, 104) * hold
      yaw += near * (0.34 * pulse(t, 40, 60, 72, 96) - 0.22 * pulse(t, 88, 104, 116, 136)) * hold
      roll -= near * 0.16 * pulse(t, 46, 64, 74, 98) * hold
      pitch += 0.26 * dip - 0.44 * up + 0.58 * crash
      jaw += 0.32 * dip - 0.95 * up - 0.4 * crash
      lick += 0.5 * up
      crest += 0.6 * dip - 0.40 * up + 0.8 * crash
      splay += 0.75 * up
      // One paddle, then the other, treading water under the crest.
      let stroke = (t - 80) / 27
      for i in 0..<2 {
        let beat = (stroke + 0.5 * Float(i)).truncatingRemainder(dividingBy: 1) * 27
        paddle[i] += up * (0.35 + (t > 80 ? 0.6 * pulse(beat, 0, 7, 9, 23) : 0)) + 0.6 * crash
      }
      for k in 0..<5 { ripple(t - 76 - 26 * Float(k), V(k & 1 == 0 ? 0.07 : -0.07, 0, 0), hold) }
      for k in 0..<4 { comb(t - 74 - 31 * Float(k), 0.55 * hold) }
      bristle += 0.7 * up
      dart(t - 92, 1, hold)
      dart(t - 126, -1, hold)
    }

    // The trick it is named for. The tail comes up beside the jaw and the
    // puppet does all the talking while the head hangs quite still.
    mutating func beguile(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let end: Float = b.status ? 158 : 205
      let up = pulse(t, 10, 48, end, end + 42) * w
      own = max(own, up)
      bend(puppet) { n in pulse(t, 8 + 0.8 * (22 - n), 38 + 0.8 * (22 - n), end, end + 40) * w }
      push(V(0, -0.06, 0.02)) { n in up * (1 - smooth(n, 0, 6)) }
      pitch += 0.16 * up
      yaw -= hand * 0.16 * up
      jaw += 0.22 * up - 0.75 * pulse(t, end - 22, end - 8, end - 2, end + 6) * w
      crest += 0.35 * up
      // Two loops of the bait, a freeze, then a shiver.
      let swim = pulse(t, 44, 62, 120, 134) * w
      let a = (t - 48) * 0.155
      push(V(0.085 * sin(a), 0.075 * cos(a) - 0.04, 0.06 * sin(a + 0.8))) { n in swim * smooth(n, 11, 22) }
      wag += swim * 0.62 * cos(a + 0.5) + 0.34 * sin(t * 1.5) * pulse(t, 136, 141, 150, 158) * w
      nod += swim * 0.35 * sin(a) + 0.25 * up
      spin += swim * 0.30 * sin(a + 1.2)
      pinch += pulse(t, 134, 138, 150, 160) * w
      yaw += hand * 0.10 * sin(a - 0.9) * swim
    }

    // Everything opens at once.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let stare = b.move == .leer || b.move == .block
      let draw = pulse(t, 6, 40, 54, 74) * w
      let out = pulse(t, 60, 80, 150, 196) * w
      own = max(own, w)
      bend(rear) { n in 0.85 * draw * (1 - smooth(n, 9, 19)) }
      bend(stare ? lance : tower) { n in (stare ? 0.62 : 0.55) * pulse(t - 0.8 * n, 58, stare ? 96 : 76, 146, 190) * w }
      shift.z += -0.08 * draw + (stare ? 0.18 : 0.10) * out
      crest += 0.6 * draw - 0.45 * out
      splay += 1.0 * out - 0.4 * draw
      paddle += SIMD2(repeating: 1.0 * out)
      bristle += out
      if stare {
        // Slides its face up to yours with the mouth shut, tips it, waits.
        jaw += 0.34 * max(draw, out) - 0.95 * pulse(t, 128, 137, 146, 160) * w
        roll += near * 0.36 * pulse(t, 84, 106, 126, 142) * w
        pitch += 0.12 * out
        dart(t - 100, 1, 0.6 * w)
      } else {
        let gap: Float = b.move == .growl || b.move == .roar || b.move == .howl ? 34 : 15
        let k = max(0, t - 66).truncatingRemainder(dividingBy: gap)
        let bark = t > 66 ? pulse(k, 0, 3, 6, gap - 2) * out : 0
        jaw += 0.36 * draw - 1.02 * out - 0.18 * bark
        lick += 0.8 * out
        pitch += 0.16 * draw - 0.16 * out - 0.10 * bark
        yaw += 0.07 * sin(t * 1.7) * out
        push(V(0, 0.018, 0.075)) { n in bark * (1 - smooth(n, 1, 9)) }
        for i in 0..<7 { comb[i] += 0.16 * sin(t * 1.5 + Float(i) * 1.1) * out }
        wag += 0.4 * sin(t * 1.1) * out
        pinch += out
      }
    }

    mutating func guarded(_ b: BattleBeat, sleep: Bool, _ w: Float) {
      let t = b.age
      let end: Float = sleep ? 160 : 150
      own = max(own, w * pulse(t, 0, 20, end + 20, end + 45))
      if sleep {
        // Turns round twice on the spot in its head, and once in the flesh.
        let down = pulse(t, 26, 78, end, end + 42) * w
        bend(nest) { n in pulse(t - 0.9 * (22 - n), 18, 60, end - 14, end + 24) * w }
        facing += near * 2 * .pi * (t < 90 ? smooth(t, 18, 86) : 0)
        let yawn = pulse(t, 6, 22, 32, 46) * w
        jaw += 0.34 * down - 1.1 * yawn
        lick += 0.9 * yawn
        pitch += 0.10 * down - 0.28 * yawn
        roll += near * 0.18 * down
        crest += 0.95 * down - 0.3 * yawn
        let snore = pulse(t, 84, 104, 108, 128) + pulse(t, 128, 146, 149, 164)
        push(V(0, 0.035, 0) * snore * down) { n in 1 - smooth(n, 4, 12) }
        jaw -= 0.24 * snore * down
        paddle += SIMD2(repeating: 0.18 * snore * down - 0.3 * down)
        nod -= 0.2 * down
        dart(t - 116, 1, 0.45 * w)  // the lure dreams
        chomp(t - 168, 0.8 * w)
      } else {
        // Snaps into a tight coil and the comb stands on end all round.
        let tuck = pulse(t, 10, 26, end, end + 34) * w
        let ping = t - 88
        bend(nest) { n in pulse(t - 0.35 * n, 8, 24, end - 6, end + 26) * w }
        pitch += 0.30 * tuck - 0.10 * pulse(ping, 0, 3, 5, 18) * w
        jaw += 0.38 * tuck
        crest += 1.0 * tuck
        paddle += SIMD2(repeating: 0.45 * tuck)
        bristle += 1.2 * tuck + 0.6 * ring(ping, 28) * w
        comb(t - 24, 0.8 * w)
        comb(ping, 0.8 * w)
        shift.y += 0.028 * ring(ping, 26) * w
        push(V(0, -0.05, -0.03)) { n in pulse(ping, 0, 3, 4, 16) * w * (1 - smooth(n, 3, 12)) }
        // One look out, to see whether it is over.
        let peek = pulse(t, end - 34, end - 24, end - 12, end - 4) * w
        push(V(0, 0.10, 0.04)) { n in peek * (1 - smooth(n, 0, 6)) }
        pitch -= 0.26 * peek
        yaw += near * 0.3 * peek
      }
    }

    // The puppet is also a club.
    mutating func pound(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let up = smooth(t, 14, 66) * w * (1 - smooth(h, 0, 3))
      let blow: Float = 4
      let thud = pulse(h, blow - 1, blow, blow + 2, blow + 10) * w
      own = max(own, w)
      bend(hammer) { n in smooth(t - 0.8 * (22 - n), 10, 58) * w * (1 - smooth(h, 0, blow)) }
      push(V(0.02, 0.05, 0) * sin(t * 0.33)) { n in up * smooth(n, 14, 22) }
      // The slap lands before the shock runs forward up the spine.
      push(V(-0.12 * hand, -0.34, 0.16)) { n in pulse(h, 1, blow, blow + 7, 32) * w * smooth(n, 15, 22) }
      push(V(0, 0.09, 0)) { n in pulse(h - blow - 0.45 * (22 - n), 0, 4, 5, 14) * w * smooth(n, 0, 6) * (1 - smooth(n, 15, 20)) }
      push(V(0, -0.10, 0.04)) { n in thud * (1 - smooth(n, 0, 8)) }
      nod += 0.7 * up - 0.9 * thud
      wag += 0.25 * sin(t * 0.5) * up
      pinch += up
      jaw += 0.36 * max(up, thud)
      pitch += 0.20 * up - 0.24 * pulse(h, blow + 7, blow + 13, blow + 15, 34) * w
      crest += 0.4 * up - 0.4 * thud
      splay += 0.6 * thud
      comb(h - blow, 1.0 * w)
      paddle += SIMD2(repeating: 0.8 * thud + 0.3 * up)
    }

    // Dive swims under the floor on the shared path and returns jaws first.
    mutating func submerge(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      float = 1
      turf = t < 24 || h > 27
      let over = pulse(t, 20, 42, 236, 256) * w * (1 - smooth(h, 0, 3))
      bend(rear) { n in 0.8 * pulse(t, 2, 18, 22, 34) * w * (1 - smooth(n, 8, 18)) }
      bend(arch) { n in over * smooth(t - 0.8 * n, 18, 40) }
      pitch += 0.95 * over
      let burst = smooth(h, 1, 7) * (1 - smooth(h, 14, 31)) * w
      bend(breach) { n in smooth(h - 0.35 * n, 0, 7) * (1 - smooth(h, 14, 32)) * w }
      pitch += -0.62 * burst + 0.35 * pulse(h, 14, 20, 23, 34) * w
      jaw += 0.36 * over - 1.1 * pulse(h, 0, 4, 7, 9) * w + 0.36 * pulse(h, 8, 10, 18, 28) * w
      crest += 0.9 * over - 0.3 * burst
      twist -= near * (0.55 * over + 0.6 * burst)
      paddle += SIMD2(repeating: 0.8 * burst - 0.3 * over)
      comb(h - 6, 0.8 * w)
      wag += 0.6 * sin(t * 0.55) * over
    }

    mutating func suffer(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Goes flat. The blow passes through the place the neck was.
        let duck = pulse(t, 46, 66, 88, 126)
        push(V(near * 0.20, -0.36, -0.12)) { n in duck * (1 - smooth(n, 1, 9)) }
        yaw -= near * 0.30 * duck
        roll += near * 0.30 * duck
        jaw += 0.36 * duck
        crest += duck
        own = max(own, 0.6 * duck)
        chomp(t - 112, 1)
        dart(t - 104, 1, 1)
        return
      }
      let brace = smooth(b.performanceAge, 60, 96) * w * (1 - smooth(h, 0, 3))
      let press = b.pressure * w * (1 - smooth(h, 0, 4))
      push(V(0, -0.07, -0.09)) { n in brace * (1 - smooth(n, 2, 11)) }
      push(V(0, 0.02, -0.15)) { n in press * (1 - smooth(n, 1, 10)) }
      pitch += 0.10 * brace - 0.24 * press
      jaw += 0.24 * brace - 0.5 * press
      crest += 0.45 * brace + 0.5 * press
      slide += 0.6 * brace
      if press > 0.1 { yaw += 0.08 * sin(t * 1.2) * press }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      // The skull is knocked back into the neck. The kink it makes runs
      // down through the loop and comes out of the tail as a crack.
      let a = h - late
      let jolt = pulse(a, 0, 3, 5, 13), whip = pulse(a, 4, 11, 13, 27)
      push(V(near * 0.10, 0.08, -0.26)) { n in pulse(a - 0.5 * n, 0, 4, 6, 20) * (1 - smooth(n, 4, 13)) }
      push(V(-near * 0.08, 0.15, -0.05)) { n in pulse(a - 0.5 * n, 7, 13, 15, 30) * (1 - smooth(n, 3, 12)) }
      for (delay, s) in [(Float(1), Float(1)), (9, -0.6)] {
        ripple(a - delay, V(0.10 * near * s, 0.05, 0), 1, pace: 0.75)
      }
      yaw += near * (0.55 * jolt - 0.28 * whip)
      roll += near * (0.42 * jolt - 0.25 * whip)
      pitch += -0.42 * jolt + 0.20 * pulse(a, 14, 21, 23, 34)
      jaw -= 0.90 * pulse(a, 0, 2, 9, 20)
      lick += 0.9 * pulse(a, 1, 4, 10, 20)
      crest += 0.7 * pulse(a, 0, 3, 16, 34)
      splay -= 0.5 * jolt
      paddle += SIMD2(0.8 * jolt, 0.5 * whip)
      comb(a, 0.9)
      dart(a - 13, -near, 1.1)
      chomp(a - 24, 0.6 * (b.knockout ? 0 : 1))
      if b.knockout { faint(a) }
    }

    // Sways up blind, tips, and pours down. The puppet drops last, gives
    // two small flaps, and stops.
    mutating func faint(_ h: Float) {
      let reel = pulse(h, 7, 15, 18, 26)
      push(V(-near * 0.12, 0.14, 0.02)) { n in reel * (1 - smooth(n, 1, 9)) }
      bend(limp) { n in
        // Neck first, then the loop lets go.
        let start = n < 12 ? 15 + 0.35 * n : 20 + 0.5 * n
        let u = smooth(h, start, start + 14)
        return u * u
      }
      let fall = smooth(h, 17, 30) * smooth(h, 17, 30)
      let bump = arc(h, 30, 38) + 0.3 * arc(h, 38, 43)
      push(V(0, 0.055, 0)) { n in bump * (1 - smooth(n, 1, 8)) }
      push(V(0.02, 0.24, -0.02)) { n in pulse(h, 16, 24, 27, 38) * smooth(n, 15, 22) }
      own = max(own, fall)
      yaw += (near * 0.24 - yaw) * fall
      roll += (near * 1.00 - 0.05 * bump - roll) * fall
      pitch += (0.12 - pitch) * fall
      jaw += (0.10 - 0.25 * pulse(h, 29, 31, 33, 44) + 0.12 * pulse(h, 42, 50, 53, 66) - jaw) * smooth(h, 14, 28)
      lick += (0.9 - lick) * fall
      crest += (1.0 - 0.4 * bump - crest) * fall
      splay += (-0.5 - splay) * fall
      // The fin on the down side is folded under the chin.
      paddle += ((near > 0 ? SIMD2(-0.2, -1.9) : SIMD2(-1.9, -0.2)) - paddle) * fall
      for i in 0..<7 { comb[i] += 0.55 * near * smooth(h, 22 + 2.5 * Float(i), 34 + 2.5 * Float(i)) }
      wag *= 1 - fall
      dart(h - 42, 1, 0.6)
      dart(h - 56, -1, 0.35)
      spin += near * 0.9 * smooth(h, 30, 40)
      nod *= 1 - fall
    }

    // Leaps out of its own loop, rolls once in the air, and presents the
    // puppet as if that had done all the work.
    mutating func triumph(_ t: Float, staged: Bool) {
      let dip = pulse(t, 0, 9, 11, 18), fly = arc(t, 12, 39), land = pulse(t, 36, 41, 43, 55)
      let show = pulse(t, 46, 60, 74, 90)
      bend(nest) { n in 0.65 * dip * (1 - smooth(n, 12, 20)) }
      bend(breach) { n in pulse(t - 0.35 * n, 9, 18, 26, 38) }
      bend(puppet) { n in show * (0.4 + 0.6 * smooth(n, 6, 16)) }
      push(V(0, -0.14, 0.03)) { n in land * (1 - smooth(n, 1, 9)) }
      shift.y += (staged ? 0.34 : 0.40) * fly
      turf = fly < 0.05
      if t > 12 && t < 40 { twist += near * 2 * .pi * smooth(t, 13, 38) }
      lag = 4
      pitch += 0.20 * dip - 0.42 * fly + 0.12 * land - 0.18 * show
      jaw += 0.34 * dip - 1.05 * pulse(t, 13, 20, 34, 42) + 0.34 * land - 0.85 * pulse(t, 50, 58, 76, 88)
      lick += 0.8 * show
      crest += 0.6 * dip - 0.35 * show + 0.35 * fly
      splay += 0.7 * fly + 0.8 * show - 0.3 * dip
      paddle += SIMD2(repeating: 1.0 * fly + 0.6 * show)
      yaw -= hand * 0.26 * show
      comb(t - 38, 0.9)
      comb(t - 56, 0.7)
      dart(t - 52, 1, 1)
      dart(t - 64, -1, 1)
      dart(t - 76, 1, 0.6)
    }
  }

  private static func perform(_ e: inout Eel, _ b: BattleBeat, _ w: Float) {
    switch b.move {
    case .dive where !b.missed: e.submerge(b, w)
    case .waterfall, .fly: e.strike(b, b.missed ? .ram : .fall, w)
    case .facade, .outrage, .doubleEdge, .strength, .rapidSpin, .flail, .rollout, .counter, .bide:
      e.strike(b, .roll, w)
    case .bite, .astonish, .peck, .pursuit, .furyCutter, .falseSwipe, .dragonClaw, .leafBlade, .scratch, .cut, .poisonSting:
      e.strike(b, .bite, w)
    case .surf, .muddyWater, .waterSpout, .rainDance, .sunnyDay, .hail, .sandstorm, .twister, .gust,
         .dragonDance, .swordsDance, .bulkUp, .focusEnergy, .cosmicPower, .calmMind, .meditate,
         .thunder, .thunderbolt, .thunderShock, .shockWave, .rockSlide, .rockTomb, .rockThrow, .sheerCold, .psychic, .futureSight:
      e.summon(b, w)
    case .confuseRay, .hypnosis, .thunderWave, .yawn, .absorb, .megaDrain, .gigaDrain, .confusion:
      e.beguile(b, w)
    case .leer, .growl, .roar, .screech, .supersonic, .howl, .block, .sonicBoom, .sandAttack, .stringShot, .mudSport:
      e.menace(b, w)
    case .rest, .recover: e.guarded(b, sleep: true, w)
    case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute, .amnesia:
      e.guarded(b, sleep: false, w)
    case .earthquake, .magnitude: e.pound(b, w)
    default:
      if b.ranged { e.jet(b, w) } else { e.strike(b, .ram, w) }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 374, joints.count == 44, joints[0].name == "Spine0", joints[23].name == "Head",
      joints[27].name == "Crest", joints[34].name == "Vane0", joints[41].name == "Lure", joints[43].name == "LowBlade"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    var eel = Eel(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 74, 92)
    var recall: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let attack = b.side == side
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if attack || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 22) * w * (1 - smooth(b.impact, 21, 37)))
        busy = max(busy, smooth(b.impact, 0, 4) * (1 - smooth(b.impact, 21, 37)))
      }
      if attack {
        perform(&eel, b, w)
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          eel.triumph(t, staged: false)
          busy = max(busy, pulse(t, 0, 4, 78, 92))
        }
      } else if !b.targetsSelf {
        eel.suffer(b, w)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 4))
          recall = smooth(b.impact, 33, 42)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 70 {
        eel.emerge(t, hero ? 27 : 25)
        busy = 1 - smooth(t, 48, 69)
      }
    }
    if cheer > 0 {
      // MoveFinish turns the partner to its trainer and springs it up.
      eel.triumph(cheer, staged: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      eel.bend(tower, 0.45 * proud)
      eel.pitch -= 0.12 * proud
      eel.jaw -= 0.55 * proud
      eel.splay += 0.5 * proud
    }
    eel.idle(event.tick, 1 - busy)
    return solve(joints, eel, stage, recall: recall)
  }

  private static func solve(_ joints: [RescueJoint], _ e: Eel, _ stage: Pose, recall: Float) -> [M] {
    let still = rest
    let install = joints[anchor].pivot - still.nodes[anchor]
    let size = max(0.1, stage.scale)

    // The shared footwork pitches and bounces a standing animal about its
    // soles. This one stays on its belly unless the move really lifts it.
    let along = V2(0.8, -0.6) * -e.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), 0, dot(stage.position, along)) / size
    let lift = stage.lift / size * (1 - max(recall, e.float))
    let heading = Q(angle: -stage.yaw * e.own, axis: y), upright = Q(angle: -stage.tilt, axis: x)
    var root = M(upright * heading)
    let place = heading.act(e.shift + install) - heading.act(travel * e.own) - y * lift
    root.columns.3 = SIMD4(upright.act(place), 1)

    var goal = curve(e.path, slide: e.slide)
    if e.facing != 0 {
      let q = Q(angle: e.facing, axis: y), hub = V(0.18 * e.hand, 0, -0.38)
      goal = goal.map { q.act($0 - hub) + hub }
    }
    let gaze = Q(angle: e.facing + max(-1, min(1, e.yaw)), axis: y)
      * Q(angle: headPitch + max(-1.1, min(1.4, e.pitch)), axis: x) * Q(angle: e.roll, axis: z)
    if e.pin > 0 {
      // Middle of the lips to the socket the water effects draw from.
      let mouth = goal[0] + gaze.act(V(0, -0.12, 0.62)) + e.shift + install
      let d = (V(0, 0.448, 0.60) - mouth) * e.pin
      for i in 0..<anchor { goal[i] += d * (1 - smooth(Float(i), 3, 12)) }
    }
    let turf: Float? = e.turf ? 0.004 - install.y - e.shift.y : nil
    let nodes = settle(goal, turf: turf)
    let twist = e.twist, lag = e.lag
    // A roll starts at the skull and is still unwinding in the tail.
    func wound(_ i: Int) -> Float {
      guard twist != 0 else { return 0 }
      let whole = 2 * Float.pi, u = min(1, abs(twist) / whole)
      return lag == 0 ? twist : (twist < 0 ? -1 : 1) * whole * smooth(u, Float(i) * 0.012 * lag / 5, 0.72 + Float(i) * 0.0125 * lag / 5)
    }
    var turns = frames(nodes, roll: wound)
    let skull = gaze * Q(angle: wound(0), axis: z)
    level(&turns, skull)

    func seat(_ p: V, _ q: Q, from p0: V, _ q0: Q) -> M {
      let turn = q * q0.inverse
      var a = M(turn)
      a.columns.3 = SIMD4(p - turn.act(p0 + install), 1)
      return root * a
    }
    var part = nodes.indices.map { seat(nodes[$0], turns[$0], from: still.nodes[$0], still.turns[$0]) }
    part.reserveCapacity(44)
    // Axes are the animal's own, at rest, about the joint.
    func hinge(_ parent: Int, _ joint: Int, _ q: Q, in frame: Q) {
      let p = joints[joint].pivot, r = frame * q * frame.inverse
      var a = M(r)
      a.columns.3 = SIMD4(p - r.act(p), 1)
      part.append(part[parent] * a)
    }
    // Soft edges splay on the turf instead of going into it: the least swing
    // about the hinge, past the one asked for, that keeps the tip out.
    let ground = e.float > 0 ? -Float.infinity : 0.006 - lift
    func graze(_ parent: Int, _ joint: Int, _ tip: V, _ axis: V, in frame: Q, from a: Float, way: Float, limit: Float) -> Q {
      let hub = (part[parent] * SIMD4(joints[joint].pivot, 1)).y
      let turn = frame.inverse.act(tip)
      func height(_ a: Float) -> Float {
        hub + (part[parent] * SIMD4(frame.act(Q(angle: a, axis: axis).act(turn)), 0)).y
      }
      var extra: Float = 0
      while extra < limit && height(a + way * extra) < ground { extra += 0.03 }
      return Q(angle: a + way * extra, axis: axis)
    }
    let face = still.gaze
    part.append(seat(nodes[0], skull, from: still.nodes[0], still.gaze))
    let jaw = max(-0.75, min(1, e.jaw))
    hinge(23, 24, Q(angle: jaw > 0 ? -0.40 * jaw - 0.28 * jaw * jaw * jaw * jaw : -0.40 * jaw, axis: x), in: face)
    let lick = max(-0.6, min(1, e.lick))
    hinge(24, 25, Q(angle: 0.16 * max(0, jaw) - 0.12 * lick, axis: x), in: face)
    hinge(25, 26, Q(angle: 0.10 * max(0, jaw) - 0.30 * lick, axis: x), in: face)
    let crest = max(-0.6, min(1.05, e.crest)), splay = max(-0.6, min(1.1, e.splay))
    hinge(23, 27, Q(angle: -1.05 * crest, axis: x), in: face)
    for s in [Float(1), -1] {
      hinge(27, s > 0 ? 28 : 29, Q(angle: -s * 0.24 * splay, axis: z) * Q(angle: s * 0.20 * max(0, crest), axis: y), in: face)
    }
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1, out = max(-1.9, min(1.2, e.paddle[i]))
      let edge = joints[31 + 2 * i].pivot - joints[30 + 2 * i].pivot + V(-s * 0.035, -0.085, 0.10)
      hinge(24, 30 + 2 * i, graze(24, 30 + 2 * i, edge, z, in: face, from: s * 0.62 * out, way: s, limit: 1.5), in: face)
      hinge(30 + 2 * i, 31 + 2 * i, Q(angle: s * 0.34 * out, axis: z), in: face)
    }
    for i in 0..<7 {
      let n = [3, 6, 9, 12, 15, 18, 20][i], fold = 1.0 * tanh(e.comb[i])
      hinge(n, 34 + i, Q(angle: fold, axis: z) * Q(angle: -0.16 * e.bristle, axis: x), in: still.turns[n])
    }
    let tail = still.turns[count - 1]
    hinge(count - 1, 41, Q(angle: 0.85 * tanh(e.wag), axis: y) * Q(angle: 0.7 * tanh(e.nod), axis: x)
      * Q(angle: e.spin, axis: z), in: tail)
    let pinch = max(0, min(1.2, e.pinch))
    for s in [Float(1), -1] {
      let j = s > 0 ? 42 : 43
      let tip = s > 0 ? V(0.290, 0.007, 0.077) : V(-0.007, -0.300, 0.023)
      hinge(41, j, graze(41, j, tip, x, in: tail, from: -s * 0.55 * pinch, way: -s, limit: 2.2), in: tail)
    }
    return part
  }
}
