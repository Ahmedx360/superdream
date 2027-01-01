import simd

// National 336 is Emerald 379. The installed bind is a fighting coil built by
// skin336.mjs: 29 evenly spaced vertebrae, the blade, skull, jaw, two hinged
// fangs and a forked tongue. A pose is a line on the turf. The belly stays
// planted at the back of the loop and the body is laid out from there link by
// link, so a strike uncoils the neck instead of sliding or stretching it.
enum SeviperRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  // --- The same spine as skin336.mjs.
  private static let count = 29, anchor = 20
  private static let link: Float = 1.5 * (2.30 - 0.43) / 28
  private static let planted = V(0.22, 0.121, -0.26)
  private static let headPitch: Float = 0.06, restRoll: Float = -0.75

  // Half thickness of the tube at each vertebra. This is what meets the turf.
  private static let girth: [Float] = [
    0.098, 0.111, 0.130, 0.138, 0.140, 0.140, 0.139, 0.139, 0.139, 0.139, 0.138, 0.138, 0.138, 0.137, 0.137,
    0.136, 0.134, 0.131, 0.128, 0.123, 0.121, 0.114, 0.106, 0.096, 0.084, 0.070, 0.054, 0.038, 0.028,
  ]

  private static func settle(_ goal: [V], solid: Bool = true) -> [V] {
    var p = goal
    if solid { p[anchor].y = max(p[anchor].y, girth[anchor]) }
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        var step = goal[i] - goal[i - d]
        // Two shapes can fold a link away to nothing while they cross.
        step += V(0.10, 0.99, 0.06) * (link * max(0, 0.6 - length(step) / link))
        step = normalize(step) * link
        // Lie along the turf instead of passing through it.
        let low = girth[i] - p[i - d].y
        if solid && step.y < low {
          let flat = V(step.x, 0, step.z)
          let rise = max(-link, min(link * 0.98, low))
          let run = sqrt(max(0, link * link - rise * rise))
          step = normalize(length_squared(flat) > 1e-8 ? flat : z) * run + y * rise
        }
        p[i] = p[i - d] + step
        i += d
      }
    }
    return p
  }

  private static func frames(_ p: [V], head: Q, roll: Float) -> [Q] {
    let t = p.indices.map { normalize(p[max(0, $0 - 1)] - p[min(count - 1, $0 + 1)]) }
    var q = [Q](repeating: Q(ix: 0, iy: 0, iz: 0, r: 1), count: count)
    let along = t[anchor], belly = normalize(along * along.y - y)
    q[anchor] = Q(simd_float3x3(cross(along, belly), along, belly))
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        q[i] = Q(from: t[i - d], to: t[i]) * q[i - d]
        i += d
      }
    }
    let side = q[0].act(x), aim = head.act(x)
    let twist = atan2(dot(cross(side, aim), t[0]), dot(side, aim))
    for i in p.indices {
      let n = Float(i)
      q[i] = q[i] * Q(angle: twist * (1 - smooth(n, 0, 13)) + roll * smooth(n, 20, 28), axis: y)
    }
    q[0] = simd_slerp(q[0], head, 0.45)
    q[1] = simd_slerp(q[1], q[0], 0.25)
    return q
  }
  // --- End of the shared section.

  // Draw a pose as a loose line from the skull to the blade, naming the point
  // that sits on the planted vertebra. Walk it in whole links both ways.
  private static func lay(_ line: [V], at pin: Int) -> [V] {
    let last = line.count - 1
    func dense(_ range: StrideThrough<Int>) -> [V] {
      var out = [line[pin]]
      let stops = Array(range)
      for (a, b) in zip(stops, stops.dropFirst()) {
        let d = b - a
        let before = line[min(last, max(0, a - d))], after = line[min(last, max(0, b + d))]
        for k in 1...24 {
          let f = Float(k) / 24, g = f * f, h = g * f
          var c = 2 * line[a] + (line[b] - before) * f
          c += (2 * before - 5 * line[a] + 4 * line[b] - after) * g
          c += (3 * line[a] - before - 3 * line[b] + after) * h
          out.append(0.5 * c)
        }
      }
      return out
    }
    func walk(_ path: [V], _ steps: Int) -> [V] {
      var out = [V](), here = path[0], k = 1
      let end = path.count - 1
      let run = normalize(path[end] - path[end - 3])
      for _ in 0..<steps {
        while k <= end && length(path[k] - here) < link { k += 1 }
        if k <= end {
          var a: Float = 0, b: Float = 1
          for _ in 0..<12 {
            let m = 0.5 * (a + b)
            if length(simd_mix(path[k - 1], path[k], V(repeating: m)) - here) < link { a = m } else { b = m }
          }
          here = simd_mix(path[k - 1], path[k], V(repeating: b))
        } else {
          here += run * link
        }
        out.append(here)
      }
      return out
    }
    let front = walk(dense(stride(from: pin, through: 0, by: -1)), anchor)
    let back = walk(dense(stride(from: pin, through: last, by: 1)), count - 1 - anchor)
    return front.reversed() + [line[pin]] + back
  }

  // Neck folded into a flat S over the loop, skull drawn back behind it.
  private static let cocked = lay([
    V(0.02, 0.93, 0.02), V(0.01, 0.86, -0.20), V(-0.02, 0.64, -0.30), V(-0.04, 0.44, -0.12), V(-0.02, 0.26, 0.12),
    V(0.08, 0.14, 0.29), V(0.29, 0.138, 0.30), V(0.44, 0.137, 0.10), V(0.40, 0.13, -0.14), planted,
    V(0.02, 0.15, -0.31), V(-0.19, 0.27, -0.30), V(-0.36, 0.48, -0.24), V(-0.42, 0.75, -0.12),
  ], at: 9)
  // Everything ahead of the planted loop thrown at the target in one line.
  private static let lunge = lay([
    V(0, 0.98, 1.66), V(0, 0.78, 1.52), V(0.00, 0.55, 1.20), V(0.02, 0.34, 0.80), V(0.07, 0.19, 0.42),
    V(0.17, 0.135, 0.06), planted, V(0.10, 0.12, -0.44), V(-0.10, 0.20, -0.54), V(-0.30, 0.38, -0.58),
    V(-0.42, 0.62, -0.60),
  ], at: 6)
  // Brow first, neck low and nearly straight.
  private static let butt = lay([
    V(0, 0.60, 1.68), V(0, 0.52, 1.46), V(0.00, 0.42, 1.14), V(0.03, 0.30, 0.78), V(0.08, 0.18, 0.40),
    V(0.17, 0.135, 0.06), planted, V(0.10, 0.12, -0.44), V(-0.10, 0.19, -0.54), V(-0.32, 0.33, -0.56),
    V(-0.50, 0.52, -0.56),
  ], at: 6)
  // The blade hangs over its own back while the skull ducks to the side.
  private static let sting = lay([
    V(-0.36, 0.76, 0.36), V(-0.38, 0.55, 0.31), V(-0.34, 0.33, 0.33), V(-0.20, 0.17, 0.40), V(0.04, 0.138, 0.43),
    V(0.29, 0.138, 0.34), V(0.45, 0.137, 0.12), V(0.40, 0.13, -0.13), planted, V(0.11, 0.21, -0.45),
    V(0.02, 0.46, -0.56), V(-0.01, 0.74, -0.47), V(0.00, 0.94, -0.28),
  ], at: 8)
  private static let chop = lay([
    V(-0.62, 0.58, 0.16), V(-0.58, 0.40, 0.06), V(-0.45, 0.23, 0.12), V(-0.24, 0.145, 0.28), V(0.02, 0.138, 0.36),
    V(0.28, 0.138, 0.30), V(0.45, 0.137, 0.11), V(0.40, 0.13, -0.13), planted, V(0.17, 0.36, -0.25),
    V(0.10, 0.63, -0.09), V(0.04, 0.76, 0.14), V(0.00, 0.72, 0.42),
  ], at: 8)
  // Full height. Nothing but the loop still touches the ground.
  private static let tower = lay([
    V(0, 1.46, 0.07), V(0, 1.22, -0.02), V(0, 0.94, -0.06), V(0.00, 0.64, -0.01), V(0.05, 0.36, 0.10),
    V(0.17, 0.18, 0.20), V(0.35, 0.138, 0.13), V(0.40, 0.135, -0.09), planted, V(0.03, 0.17, -0.34),
    V(-0.12, 0.35, -0.42), V(-0.22, 0.60, -0.42), V(-0.26, 0.86, -0.34),
  ], at: 8)
  // Neck pushed down the lane to hold a jet or a stare.
  private static let level = lay([
    V(0, 0.95, 0.72), V(0, 0.86, 0.52), V(0, 0.68, 0.36), V(-0.01, 0.46, 0.20), V(0.00, 0.26, 0.16),
    V(0.10, 0.145, 0.30), V(0.30, 0.138, 0.29), V(0.44, 0.137, 0.10), V(0.40, 0.13, -0.13), planted,
    V(0.01, 0.14, -0.33), V(-0.20, 0.22, -0.36), V(-0.40, 0.36, -0.36), V(-0.56, 0.55, -0.32),
  ], at: 9)
  // Chin on the inner turn, blade laid flat across the front door.
  private static let nest = lay([
    V(0.07, 0.42, 0.22), V(0.11, 0.37, 0.04), V(-0.03, 0.28, -0.12), V(-0.22, 0.19, -0.06), V(-0.25, 0.145, 0.16),
    V(-0.06, 0.138, 0.32), V(0.19, 0.138, 0.31), V(0.38, 0.137, 0.12), V(0.37, 0.13, -0.12), V(0.18, 0.121, -0.28),
    V(-0.06, 0.106, -0.36), V(-0.30, 0.09, -0.29), V(-0.48, 0.10, -0.08), V(-0.52, 0.145, 0.16),
  ], at: 9)
  private static let limp = lay([
    V(-0.12, 0.17, 0.98), V(-0.10, 0.125, 0.78), V(-0.27, 0.14, 0.62), V(-0.40, 0.14, 0.44), V(-0.27, 0.139, 0.24),
    V(-0.05, 0.139, 0.27), V(0.18, 0.138, 0.30), V(0.37, 0.137, 0.13), V(0.37, 0.13, -0.12), planted,
    V(0.00, 0.106, -0.36), V(-0.20, 0.08, -0.44), V(-0.42, 0.05, -0.38), V(-0.62, 0.04, -0.44),
  ], at: 9)
  // Over the edge of its own burrow.
  private static let plunge = lay([
    V(0, -0.30, 0.92), V(0, -0.15, 0.76), V(0, 0.10, 0.60), V(0, 0.36, 0.42), V(0.01, 0.46, 0.14),
    V(0.10, 0.32, -0.04), V(0.28, 0.17, 0.02), V(0.40, 0.137, -0.06), planted,
    V(0.02, 0.18, -0.33), V(-0.14, 0.36, -0.36), V(-0.22, 0.60, -0.32), V(-0.24, 0.85, -0.24),
  ], at: 8)
  // Neck brought down like a felled tree for the ground moves.
  private static let fell = lay([
    V(0, 0.30, 1.18), V(0, 0.17, 0.98), V(-0.02, 0.14, 0.76), V(-0.02, 0.139, 0.52), V(0.10, 0.139, 0.34),
    V(0.30, 0.138, 0.26), V(0.43, 0.137, 0.08), V(0.39, 0.13, -0.14), planted,
    V(0.02, 0.107, -0.36), V(-0.20, 0.09, -0.42), V(-0.42, 0.08, -0.38), V(-0.62, 0.075, -0.30),
  ], at: 8)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    let near: Float                       // +1 when the camera is on the left flank
    let coil: [V]
    var path: [V]
    var shift = V.zero
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0      // skull
    var jaw: Float = 0                    // 0 shut, 1 is the supplied gape
    var fang: Float = 0                   // swings forward out of the palate
    var lick: Float = 0, wag: Float = 0, curl: Float = 0       // tongue
    var twist: Float = 0                  // blade about the tail
    var hook: Float = 0                   // blade towards its red edge
    var solid = true
    // How much of the shared stage motion this performance accepts.
    var travel: Float = 0, lift: Float = 0, turn: Float = 0

    init(near: Float, coil: [V]) {
      self.near = near
      self.coil = coil
      path = coil
    }

    // Each vertebra asks for its own weight, so a change can start at the
    // skull, at the planted loop or at the blade and run along the body.
    mutating func bend(_ shape: [V], _ weight: (Float) -> Float) {
      for i in path.indices { path[i] += (shape[i] - path[i]) * weight(Float(i)) }
    }
    mutating func push(_ d: V, _ weight: (Float) -> Float) {
      for i in path.indices { path[i] += d * weight(Float(i)) }
    }
    static func neck(_ n: Float) -> Float { 1 - smooth(n, 0, 11) }
    static func tail(_ n: Float) -> Float { smooth(n, 20, 28) }

    // Three quick tastes of the air, never evenly spaced.
    mutating func taste(_ t: Float, _ starts: [Float], _ w: Float) {
      for a in starts {
        let out = pulse(t, a, a + 4, a + 13, a + 18) * w
        guard out > 0 else { continue }
        lick = max(lick, out)
        wag += 0.5 * out * sin((t - a) * 0.95)
        curl += out * (0.30 * sin((t - a) * 0.95 - 0.8) - 0.10)
        jaw += 0.10 * out
      }
    }

    // A patient ambush predator. It watches, weaves to judge the distance,
    // then holds dead still. The loop on the ground does not move at all.
    mutating func idle(_ tick: Int, _ w: Float) {
      let clock = tick + (near < 0 ? 263 : 0)
      let t = Float(clock % 541)
      func weave(_ t: Float) -> Float {
        pulse(t, 36, 66, 84, 118) - 0.85 * pulse(t, 92, 126, 148, 184) + 0.45 * pulse(t, 158, 190, 212, 246)
      }
      func search(_ t: Float) -> Float { pulse(t, 292, 318, 366, 392) - 0.55 * pulse(t, 380, 408, 446, 474) }
      let s = weave(t), late = weave(t - 9), eye = search(t), body = search(t - 12)

      // Breath fills behind the throat, more slowly out than in.
      let u = Float(clock % 158) / 158
      let breath = smooth(u, 0, 0.36) * (1 - smooth(u, 0.44, 1))
      let rise = pulse(t, 272, 304, 452, 497)
      push(V(0, 0.026 * breath + 0.045 * rise, -0.020 * breath) * w, Self.neck)
      push(V(0, 0, 0.022) * (w * breath)) { arc($0, 1, 9) }

      push(V(0.135 * s, -0.020 * abs(s), 0.030 * abs(s)) * w) { 1 - smooth($0, 0, 9) }
      push(V(-0.070 * late, 0, 0) * w) { arc($0, 3, 11) }
      push(V(0.085 * near * body, 0, 0.03 * abs(body)) * w) { 1 - smooth($0, 0, 8) }
      yaw += w * (-0.13 * s + near * (0.40 * eye + 0.10 * body))
      roll += w * (0.11 * (late - s) - 0.10 * near * eye)
      pitch += w * (0.035 * breath - 0.05 * rise + 0.05 * abs(eye))
      jaw += w * (0.10 + 0.03 * breath)
      taste(t, [18, 41, 226, 336, 421, 440], w)

      // The blade has its own temper: a slow carry, then an impatient flick.
      let carry = pulse(t, 120, 176, 232, 300), flick = pulse(t, 505, 512, 514, 531) - 0.7 * pulse(t, 494, 503, 504, 512)
      for i in 21..<count {
        let n = Float(i), a = Float(clock % 263) * (2 * .pi / 263) - 0.21 * (n - 20)
        let size = Self.tail(n) * w
        path[i] += V(0.050 * sin(a) - 0.05 * carry, 0.022 * sin(a + 1.2) + 0.05 * carry, 0.055 * sin(2 * a + 0.5) * 0.5) * size
        path[i] += V(0.03, 0.04, 0.15) * (size * (pulse(t - 1.4 * (28 - n), 505, 512, 514, 531) - 0.6 * pulse(t, 494, 503, 504, 512)))
      }
      hook += w * (0.10 * carry + 0.42 * flick + 0.05 * sin(Float(clock % 263) * (2 * .pi / 263) - 2.3))
      twist += w * (0.22 * carry + 0.16 * flick)
    }

    enum Weapon { case fang, brow, blade }

    // The coil winds up and the neck goes out like a released spring. Only the
    // confirmed hit lets the last third of it go.
    mutating func strike(_ b: BattleBeat, _ weapon: Weapon, _ w: Float) {
      let t = b.performanceAge, h = b.impact, past = b.missed
      let load: (Float) -> Float = { smooth(t - 0.6 * $0, past ? 10 : 20, past ? 52 : 82) * w }
      let back: (Float) -> Float = { n in 1 - smooth(h - 0.30 * n, 10, 33) }
      let go: (Float) -> Float = { n in
        past ? pulse(t - 0.25 * n, 60, 80, 96, 136) * w
          : max(0.58 * smooth(t - 0.4 * n, 128, 172), smooth(h - 0.05 * n, -1, 2.4)) * back(n) * w
      }
      let fire = go(0), wind = load(0) * (1 - fire) * (h > 8 ? back(0) : 1)
      let hit = pulse(h, -1, 1.6, 4, 13), recoil = pulse(h, 7, 16, 19, 36) * w
      if weapon == .blade {
        whip(b, w)
        return
      }
      bend(cocked) { n in load(n) * back(n) }
      bend(weapon == .fang ? lunge : butt, go)
      // The loop is dragged after a full stretch and creeps home afterwards.
      let haul = past ? pulse(t, 74, 92, 104, 142) : max(0.35 * smooth(t, 140, 176), smooth(h, -1, 3)) * (1 - smooth(h, 13, 36))
      shift.z += (weapon == .fang ? 0.03 : -0.20) * haul * w
      if past {
        // Teeth close on nothing beside the place where the target stood.
        push(V(near * 0.50, -0.08, 0) * fire, Self.neck)
        yaw += near * 0.12 * fire
      }
      // Weigh up the distance: a small weave that stills before the strike.
      let measure = pulse(t, 78, 92, 118, 131) * w * (past ? 0 : 1)
      push(V(0.060 * sin((t - 78) * 0.17), 0, 0) * measure, Self.neck)
      yaw -= 0.07 * sin((t - 78) * 0.17) * measure
      push(V(0.08, 0.14, 0.02) * (wind + 0.6 * fire), Self.tail)
      push(V(0, 0.10, -0.13) * recoil, Self.neck)
      // Impact runs back down the neck as one fold.
      push(V(0.05 * near, 0.13, 0) * (w * (past ? 0 : 1))) { n in arc(h - 0.5 * n, 1, 11) * arc(n, 0, 16) }

      if weapon == .fang {
        let gape = past ? pulse(t, 56, 74, 88, 95) : pulse(t, 104, 150, 900, 901) * (1 - smooth(h, 0.4, 3))
        jaw += w * (0.10 * wind + 1.18 * gape - 0.25 * hit)
        fang += w * (0.75 * gape + 0.18 * hit)
        pitch += w * (0.10 * wind - 0.44 * gape + 0.52 * hit - 0.10 * recoil)
        // Hang on and chew the venom in, twice, from side to side.
        let chew = pulse(h, 3, 5, 10, 15) * w
        yaw += near * chew * 0.24 * sin(h * 1.05)
        roll += near * w * (0.16 * gape - 0.28 * chew * sin(h * 1.05 - 0.6))
        jaw += 0.16 * chew * (0.5 + 0.5 * sin(h * 2.1))
      } else {
        pitch += w * (-0.10 * wind + 0.62 * fire + 0.16 * hit - 0.26 * recoil)
        roll += near * w * 0.20 * wind
        jaw -= 0.10 * w * max(wind, fire)
        fang -= 0.35 * w * fire
      }
      taste(t, [30, 52], w)
      hook += 0.30 * wind - 0.35 * fire + 0.25 * recoil
      twist += 0.3 * wind
    }

    // Poison sword. Slither in close with the blade over the back, then chop
    // it down past the skull. The front half of the loop carries the weight.
    mutating func whip(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact, past = b.missed
      let up: (Float) -> Float = { n in
        smooth(t - 0.5 * (28 - n), past ? 8 : 22, past ? 50 : 88) * (1 - smooth(h - 0.3 * (28 - n), 14, 38)) * w
      }
      let cut: (Float) -> Float = { n in
        let lag = 0.22 * max(0, n - 20)
        return past ? pulse(t - lag, 70, 88, 100, 130) * w
          : max(0.16 * smooth(t, 150, 176), smooth(h - 0.6 * lag, -1.4, 2.6)) * (1 - smooth(h - lag, 9, 28)) * w
      }
      let c = cut(28), raised = up(28) * (1 - c)
      let hit = pulse(h, -1, 2, 4, 12) * w
      bend(sting, up)
      bend(chop, cut)
      let run = past ? pulse(t, 34, 76, 100, 142) : smooth(t, 92, 168) * (1 - smooth(h, 13, 37))
      let step = past ? 0 : smooth(h, -1, 2.5) * (1 - smooth(h, 13, 37))
      shift.z += w * (0.98 * run + 0.42 * step)
      if past { shift.x += near * 0.34 * run * w }
      // Serpentine travel: the ground loop swings side to side as it moves.
      let going = w * arc(t, past ? 34 : 92, past ? 76 : 168)
      push(V(0.10, 0, 0) * going) { n in sin(t * 0.19 - 0.42 * n) * (1 - smooth(n, 22, 28)) }
      yaw += 0.20 * going * sin(t * 0.19) - 0.16 * near * raised
      roll += near * 0.18 * raised - 0.20 * near * c
      pitch += 0.06 * raised + 0.10 * c
      jaw += 0.22 * raised + 0.55 * hit
      fang += 0.3 * hit
      twist -= 1.04 * max(raised, c)
      hook += 0.25 * raised + 0.38 * c
      push(V(0, 0.05 * hit, -0.05 * hit), Self.neck)
      taste(t, [34, 112, 131], w * (1 - c))
    }

    // Down a burrow head first, then straight up under the target.
    mutating func burrow(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let over: (Float) -> Float = { h < 0 ? smooth(t - 0.4 * $0, 8, 34) * w : 0 }
      let burst: (Float) -> Float = { h < 0 ? 0 : (1 - smooth(h - 0.25 * $0, 14, 36)) * w }
      let down = over(0), out = burst(0)
      travel = w
      lift = w
      solid = down <= 0
      bend(plunge, over)
      bend(tower, burst)
      push(V(0, 0.05, 0.10) * out, Self.neck)
      shift.z -= 0.55 * out
      pitch += 1.30 * down - 0.52 * out
      jaw += 0.95 * out - 0.10 * down
      fang += 0.7 * out
      hook += 0.5 * down - 0.3 * out
      yaw += near * 0.3 * out * sin(h * 0.5) * smooth(h, 2, 6)
    }

    // Venom, flame or water. Fill from the loop upwards, then hold the head
    // rock steady on the line while the neck behind it takes the kick.
    mutating func spit(_ b: BattleBeat, _ power: Float, _ w: Float) {
      let t = b.age, h = b.impact
      let draw: (Float) -> Float = { pulse(t - 0.5 * (12 - min(12, $0)), 8, 46, 57, 80) * w }
      let blow: (Float) -> Float = { n in
        max(smooth(t - 0.4 * n, 56, 76), smooth(h, -1, 2)) * (1 - smooth(h - 0.25 * n, 13, 35)) * w
      }
      let gulp = draw(0), jet = blow(0)
      bend(cocked) { draw($0) * (0.6 + 0.4 * power) }
      bend(level, blow)
      let kick = (pulse(t, 57, 64, 68, 96) + 0.7 * pulse(h, 0, 3, 5, 18)) * w * power
      push(V(0, 0.05, -0.16) * kick) { 1 - smooth($0, 1, 11) }
      // Swallowing in reverse: a bulge climbs the throat again and again.
      for i in 1..<13 {
        let g = max(0, sin(t * 0.27 + 0.62 * Float(i)))
        path[i] += V(0, 0.022, 0.030) * (g * g * jet * power * arc(Float(i), 0, 13))
      }
      pitch += -0.38 * gulp + 0.03 * jet - 0.10 * kick
      yaw += near * 0.025 * jet * sin(t * 0.33)
      jaw += 0.12 * gulp + (0.62 + 0.36 * power) * jet
      fang += 0.72 * jet - 0.2 * gulp
      hook += 0.35 * gulp - 0.28 * jet + 0.06 * sin(t * 0.5) * jet
      push(V(-0.03, 0.12, 0.02) * gulp, Self.tail)
    }

    // The snake charmer turned round: a tall figure-of-eight, tongue out,
    // blade counting time behind it. Weather and dances share this.
    mutating func charm(_ b: BattleBeat, dance: Bool, _ w: Float) {
      let t = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration : 300
      let free = b.status ? 1 - smooth(t, end - 60, end - 12) : 1 - smooth(h, 6, 32)
      let rise: (Float) -> Float = { n in smooth(t - 0.7 * (20 - min(20, n)), 12, 58) * free * w }
      let up = rise(0), call = pulse(t, 66, 86, 118, 144) * w
      bend(tower, rise)
      let beat = t * (dance ? 0.112 : 0.074), size: Float = dance ? 0.17 : 0.09
      for i in 0..<12 {
        let n = Float(i), a = beat - 0.26 * n
        path[i] += V(size * sin(a), 0, 0.55 * size * sin(2 * a)) * (up * (1 - smooth(n, 1, 12)))
      }
      yaw -= up * size * 1.3 * cos(beat)
      roll += up * size * 1.1 * sin(beat - 0.5)
      pitch += -0.10 * up - 0.34 * call * (dance ? 0.3 : 1)
      jaw += 0.70 * call
      fang += 0.35 * call
      let count = sin(beat * 2 - 1.1)
      push(V(0.10 * count, 0.05 - 0.04 * abs(count), 0.05) * up, Self.tail)
      hook += 0.30 * up * count
      twist += up * (dance ? 0.55 : 0.25) * sin(beat)
      taste(t, [24, 150, 171], w)
    }

    // Rear up, then bring the neck and the flat of the blade down together.
    mutating func pound(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let rise: (Float) -> Float = { n in smooth(t - 0.7 * (20 - min(20, n)), 20, 92) * (1 - smooth(h - 0.3 * n, 12, 38)) * w }
      let drop: (Float) -> Float = { n in smooth(h, -1, 4) * (1 - smooth(h - 0.35 * n, 9, 34)) * w }
      let up = rise(0), down = drop(0), shock = pulse(h, 2, 5, 6, 15) * w
      bend(tower, rise)
      bend(fell, drop)
      push(V(0, 0.09, -0.07) * (up * (1 - down) * pulse(t, 120, 158, 900, 901)), Self.neck)
      push(V(0, 0.10, 0) * shock) { arc($0, 0, 12) + arc($0, 21, 34) }
      pitch += -0.24 * up * (1 - down) + 0.10 * down
      jaw += 0.18 * up + 0.35 * pulse(h, 3, 6, 9, 20) * w
      hook -= 0.30 * down
      twist += -0.82 * down
    }

    // Glare and hiss. The head sinks between the turns, then swells out at the
    // opponent and stays there while the blade trembles.
    mutating func menace(_ b: BattleBeat, voice: Bool, _ w: Float) {
      let t = b.age
      let sink: (Float) -> Float = { pulse(t - 0.4 * $0, 10, 42, 52, 74) * w }
      let loom: (Float) -> Float = { pulse(t - 0.5 * $0, 56, 78, 148, 194) * w }
      let l = loom(0), cry = voice ? pulse(t, 62, 78, 136, 164) * w : 0
      bend(cocked) { 0.85 * sink($0) }
      bend(tower) { 0.55 * loom($0) }
      push(V(0, -0.16, 0.38) * l) { 1 - smooth($0, 0, 10) }
      let buzz = sin(t * 1.31) + 0.5 * sin(t * 0.77 + 0.4)
      pitch += 0.12 * sink(0) + 0.16 * l - (voice ? 0.26 * cry : 0)
      yaw += near * (0.10 * l + 0.012 * buzz * cry)
      roll += near * (voice ? 0 : 0.20 * l)
      jaw += 0.98 * cry + 0.03 * buzz * cry + 0.10 * l
      fang += 0.70 * cry + (voice ? 0 : 0.10 * l)
      push(V(-0.04, 0.16, 0.05) * l, Self.tail)
      push(V(0, 0, 0.012 * buzz) * l, Self.tail)
      hook += 0.24 * l + 0.05 * buzz * l
      twist += 0.35 * l
      if !voice { taste(t, [84, 107, 129], w) }
    }

    mutating func shelter(_ b: BattleBeat, sleep: Bool, _ w: Float) {
      let t = b.age, end = b.status ? b.statusDuration : 264
      let hold: (Float) -> Float = { n in
        smooth(t - 0.7 * n, 8, sleep ? 74 : 46) * (1 - smooth(t - 0.5 * (28 - n), end - 70, end - 22)) * w
      }
      let c = hold(0), breath = sin(t * (sleep ? 0.052 : 0.085))
      let wake = pulse(t, end - 62, end - 42, end - 34, end - 10) * w
      bend(nest, hold)
      push(V(0, 0.016, 0) * ((1 + breath) * c)) { 1 - smooth($0, 0, 9) }
      pitch += c * (sleep ? 0.16 : 0.02) - 0.18 * wake
      yaw += c * (sleep ? -0.35 : -0.08)
      roll += c * (sleep ? 0.12 : 0)
      jaw += -0.10 * c + 0.75 * wake
      fang += 0.4 * wake
      twist += 0.75 * c
      if !sleep { taste(t, [70, 96], w) }
    }

    // The far side of a blow. The skull snaps away, the neck folds after it
    // and the loop skids as one piece. The blade flies up as a counterweight.
    mutating func suffer(_ b: BattleBeat) {
      let t = b.impact
      if b.missed {
        // Lean out of the way. Most of the dodge is in the neck.
        let slip = pulse(b.age, 47, 80, 98, 136)
        travel = 0.55
        push(V(-0.30 * near, -0.10, -0.12) * slip) { 1 - smooth($0, 0, 13) }
        yaw += 0.30 * near * slip
        roll += 0.26 * near * slip
        jaw += 0.35 * pulse(b.age, 88, 98, 116, 138)
        push(V(0.05, 0.10, 0) * slip, Self.tail)
        return
      }
      let carried = ["psychic", "confusion", "gust", "twister", "vitalthrow", "lowkick", "strength", "surf",
        "muddywater", "waterfall", "dig", "dive", "fly"].contains(b.move.rawValue.filter { $0.isLetter })
      travel = 1
      lift = carried ? 1 : 0.18
      turn = carried ? 1 : 0.3
      let dread = max(b.launch, 0) * (1 - smooth(t, -1, 1)) * (b.status ? 0 : 1)
      bend(cocked) { 0.38 * dread * (1 - smooth($0, 6, 14)) }
      jaw += 0.28 * dread
      hook += 0.2 * dread
      if b.status {
        let sway = b.pressure
        push(V(-0.04 * near, -0.13, -0.18) * sway) { 1 - smooth($0, 0, 12) }
        pitch += 0.20 * sway
        yaw -= 0.16 * near * sway
        jaw -= 0.08 * sway
      }
      guard t >= 0 else { return }
      let jolt: (Float) -> Float = { n in pulse(t - 0.34 * n, 0, 3.2, 5.5, 22) }
      let answer: (Float) -> Float = { n in pulse(t - 0.34 * n, 13, 23, 25, 40) }
      let first = jolt(0), reply = answer(0)
      push(V(-0.17 * near, -0.02, -0.46)) { jolt($0) * (1 - smooth($0, 1, 14)) }
      push(V(0, 0.09, -0.12)) { jolt($0) * arc($0, 3, 15) }
      push(V(0.05 * near, -0.05, 0.16)) { answer($0) * (1 - smooth($0, 0, 12)) }
      push(V(-0.05, 0.22, 0.08)) { arc(t - 0.4 * (28 - $0), 1, 24) * Self.tail($0) }
      pitch += -0.58 * first + 0.24 * reply
      yaw += near * (-0.40 * first + 0.10 * reply)
      roll += near * (-0.34 * first + 0.12 * reply)
      jaw += 0.85 * first - 0.05 * reply
      fang += 0.35 * first
      lick = max(lick, 0.7 * pulse(t, 1, 3, 9, 18))
      wag += 0.5 * first
      hook += 0.45 * first - 0.20 * reply
      guard b.knockout else { return }
      // It reaches for height once more, sways, and the neck comes down along
      // its own length: throat, chin, and the blade last with one dead bounce.
      func drop(_ t: Float, _ a: Float, _ b: Float) -> Float {
        let u = min(1, max(0, (t - a) / (b - a)))
        return u * u * (2 - u)
      }
      let fall: (Float) -> Float = { n in drop(t - 0.35 * (n < 14 ? 14 - n : n - 14), 9, 32) }
      let down = fall(0), bounce = arc(t, 37, 46), last = fall(28)
      push(V(0.05 * near, 0.10, 0) * pulse(t, 7, 13, 15, 24), Self.neck)
      bend(limp, fall)
      push(V(0, 0.06 * bounce, 0)) { 1 - smooth($0, 0, 7) }
      push(V(0, 0.05 * arc(t, 41, 50), 0), Self.tail)
      let hold = 1 - down
      pitch = pitch * hold + 0.05 * down
      yaw = yaw * hold + 0.10 * down
      roll = roll * hold + 0.95 * down
      jaw = jaw * hold + down * (0.45 + 0.2 * bounce)
      fang *= hold
      lick = max(lick * hold, 0.85 * down)
      wag = wag * hold + 0.35 * down
      curl = curl * hold - 0.35 * down
      twist = twist * (1 - last) - 0.80 * last
      hook *= 1 - last
    }

    // Rise, open the jaws at the sky, cut one bright circle with the blade.
    mutating func triumph(_ t: Float) {
      let climb: (Float) -> Float = { pulse(t - 0.6 * (20 - min(20, $0)), 2, 24, 58, 82) }
      let up = climb(0), hiss = pulse(t, 25, 33, 52, 68)
      bend(tower, climb)
      push(V(0.05 * near, 0.03, 0.06) * hiss, Self.neck)
      let turn = smooth(t, 16, 50) * 2 * .pi, open = pulse(t, 12, 22, 48, 62)
      for i in 21..<count {
        let a = turn - 0.22 * Float(28 - i)
        path[i] += V(0.22 * sin(a), 0.10 + 0.05 * cos(a), 0.22 * (1 - cos(a)) - 0.08) * (open * Self.tail(Float(i)))
      }
      twist += 1.1 * open
      hook += 0.35 * open + 0.3 * pulse(t, 46, 52, 54, 66)
      yaw += near * 0.38 * pulse(t, 8, 24, 60, 80)
      pitch += -0.34 * hiss + 0.10 * pulse(t, 0, 8, 10, 20)
      roll += near * 0.09 * sin(t * 0.26) * hiss
      jaw += 1.0 * hiss + 0.03 * sin(t * 1.1) * hiss - 0.1 * up
      fang += 0.7 * hiss
      taste(t, [58, 70], 1)
    }
  }

  private static func perform(_ m: inout Motion, _ b: BattleBeat, _ w: Float) {
    // Compare printed names, so moves that gain a stage later still find
    // the right performance here.
    let name = b.move.rawValue.filter { $0.isLetter }
    switch name {
    case "poisontail":
      // MoveSerpent carries the whole body through its turn.
      m.travel = 1
      m.lift = 1
      m.turn = 1
    case "dig", "dive":
      if b.missed { m.strike(b, .fang, w) } else { m.burrow(b, w) }
    case "scratch", "cut", "slash", "pound", "irontail", "poisontail", "falseswipe", "furycutter", "leafblade",
      "aerialace", "karatechop", "wingattack", "dragonclaw", "rapidspin", "rocksmash", "brickbreak", "counter",
      "strength", "lowkick", "doublekick", "armthrust", "focuspunch", "vitalthrow":
      m.strike(b, .blade, w)
    case "tackle", "headbutt", "quickattack", "doubleedge", "takedown", "bodyslam", "facade", "flail", "rollout",
      "bide", "flamewheel", "spark", "waterfall", "fly", "pursuit", "outrage":
      m.strike(b, .brow, w)
    case "leer", "glare", "scaryface", "confuseray", "hypnosis", "swagger", "attract", "block", "stringshot",
      "sandattack", "yawn", "thunderwave":
      m.menace(b, voice: false, w)
    case "growl", "roar", "screech", "howl", "supersonic", "taunt", "torment":
      m.menace(b, voice: true, w)
    case "rest", "recover", "amnesia", "harden", "defensecurl", "protect", "lightscreen", "reflect", "safeguard",
      "endure", "detect", "substitute", "mudsport":
      m.shelter(b, sleep: name == "rest" || name == "recover", w)
    case "swordsdance", "dragondance", "bulkup", "focusenergy", "cosmicpower", "calmmind", "meditate":
      m.charm(b, dance: true, w)
    case "earthquake", "magnitude", "rocktomb", "rockslide", "rockthrow", "ancientpower", "surf", "muddywater":
      m.pound(b, w)
    case "raindance", "sunnyday", "sandstorm", "hail", "twister", "gust", "psychic", "confusion", "futuresight",
      "thunder", "thunderbolt", "thundershock", "shockwave", "swift", "haze", "blizzard", "sheercold", "absorb",
      "megadrain", "gigadrain":
      m.charm(b, dance: false, w)
    default:
      if b.ranged {
        let strong = ["hyperbeam", "solarbeam", "hydropump", "hydrocannon", "overheat", "fireblast", "flamethrower",
          "sludgebomb"]
        m.spit(b, strong.contains(name) ? 1 : 0.55, w)
      } else {
        m.strike(b, .fang, w)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 379, joints.count == 41, joints[0].name == "Spine0", joints[29].name == "Blade",
      joints[30].name == "Head", joints[31].name == "Jaw", joints[32].name == "LFang", joints[34].name == "Tongue1",
      joints[40].name == "RTongue"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let install = joints[anchor].pivot - planted
    let bed = (0..<count).map { joints[$0].pivot - install }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    var m = Motion(near: -side, coil: bed)
    var stage = Pose(position: .zero, yaw: 0)
    var busy: Float = 0, recall: Float = 0
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    if let b = beat {
      b.apply(&stage, actor: side)
      if b.side == side {
        busy = smooth(b.age, 4, 34) * (1 - b.resolve)
      } else {
        busy = max(0.5 * b.launch, 0.6 * b.pressure, smooth(b.impact, 0, 2)) * (1 - b.resolve)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 2))
          recall = smooth(b.impact, 33, 42)
        }
      }
    }
    m.idle(event.tick, (1 - 0.90 * busy) * (1 - 0.85 * pulse(cheer, 0, 10, 60, 81)))
    if let b = beat {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - smooth(b.age, 116, 144) : 1 - smooth(b.age, end - 38, end)
      if b.side == side { perform(&m, b, w) } else { m.suffer(b) }
    }
    if cheer > 0 { m.triumph(cheer) }

    // The shared moves hop and pitch a standing animal about its soles. Take
    // that out again and leave only what this performance asked to keep.
    let forward = SIMD2<Float>(0.8, -0.6) * side, across = SIMD2<Float>(-0.6, -0.8) * side
    let away = V(dot(stage.position, across), 0, dot(stage.position, forward))
    let size = max(0.05, stage.scale)
    let rise = max(m.lift, recall)
    let turned = Q(angle: -stage.yaw * (1 - m.turn), axis: y)
    let upright = Q(angle: -stage.tilt, axis: x)
    var origin = Q(angle: -stage.yaw, axis: y).act(-away * (1 - m.travel))
    origin.y += stage.lift * (rise - 1)
    var root = M(upright * turned)
    root.columns.3 = SIMD4(upright.act(origin) / size + (upright * turned).act(m.shift + install), 1)

    let q0 = Q(angle: headPitch, axis: x)
    let head = Q(angle: m.yaw, axis: y) * Q(angle: headPitch + m.pitch, axis: x) * Q(angle: m.roll, axis: z)
    let nodes = settle(m.path, solid: m.solid)
    let still = frames(bed, head: q0, roll: restRoll)
    let turns = frames(nodes, head: head, roll: restRoll + m.twist)
    func seat(_ p: V, _ q: Q, from p0: V, _ r0: Q) -> M {
      let turn = q * r0.inverse
      var a = M(turn)
      a.columns.3 = SIMD4(p - turn.act(p0 + install), 1)
      return root * a
    }
    var result = nodes.indices.map { seat(nodes[$0], turns[$0], from: bed[$0], still[$0]) }
    result.reserveCapacity(41)
    func hinge(_ parent: Int, _ joint: Int, _ q: Q, _ grow: Float = 1) {
      let p = joints[joint].pivot
      var a = M(q) * M(diagonal: SIMD4(grow, grow, grow, 1))
      a.columns.3 = SIMD4(p - q.act(p) * grow, 1)
      result.append(result[parent] * a)
    }
    // The red edge is the belly side, so a hook leans about the lateral axis.
    let wide = still[count - 1].act(x)
    hinge(count - 1, 29, Q(angle: -max(-0.8, min(0.9, m.hook)), axis: wide))
    result.append(seat(nodes[0], head, from: bed[0], q0))
    let lateral = q0.act(x)
    // The bind mouth is ajar by 0.30 of a radian short of the full gape.
    let gape = max(0, min(1.15, m.jaw))
    hinge(30, 31, Q(angle: -0.20 + 0.50 * gape, axis: lateral))
    let swing = Q(angle: -0.42 * max(-0.5, min(1, m.fang)), axis: lateral)
    hinge(30, 32, swing)
    hinge(30, 33, swing)
    // The tongue slides out of the floor of the mouth and is thrown in a
    // wave from root to fork. At rest it is folded away behind the lip.
    let out = 0.24 + 0.76 * max(0, min(1, m.lick))
    let sag = Q(angle: 0.05 + 0.28 * gape * min(1, 2 * m.lick), axis: lateral)
    hinge(30, 34, sag * Q(angle: 0.25 * m.wag, axis: y), out)
    for k in 0..<4 {
      let late = Float(k + 1) / 4
      hinge(34 + k, 35 + k, Q(angle: 0.55 * m.curl * late, axis: lateral) * Q(angle: 0.22 * m.wag * (1 - 1.6 * late), axis: y))
    }
    hinge(38, 39, Q(angle: 0.25 * abs(m.wag), axis: y))
    hinge(38, 40, Q(angle: -0.25 * abs(m.wag), axis: y))
    return result
  }
}
