import simd

// Regular 384 is Emerald 406. The installed bind is a hovering coil built by
// skin384.mjs: 36 evenly spaced vertebrae, the skull and jaw, four crest
// blades and two arms. A pose is a path through the air. The body is laid
// along it link by link from the shoulders, so it can uncoil, strike and
// fall without ever stretching. Actions reach the tail after the head.
enum RayquazaRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  // --- The same spine as skin384.mjs, constant for constant.
  private static let count = 36, anchor = 4
  private static let link: Float = 0.1225 * 1.3
  private static let headPitch: Float = 0.10
  private static let at: [Float] = [0, 2, 4, 6, 8.5, 11, 14, 17, 20, 23, 26, 29, 32, 35]
  private static let coil: [V] = [
    V(0, 1.60, 0.30), V(0, 1.63, -0.01), V(0, 1.42, -0.22), V(0.02, 1.11, -0.23),
    V(0.10, 0.76, -0.05), V(0.37, 0.49, 0.16), V(0.68, 0.33, -0.13), V(0.52, 0.24, -0.57),
    V(0.05, 0.20, -0.72), V(-0.42, 0.23, -0.55), V(-0.71, 0.39, -0.18), V(-0.77, 0.75, 0.10),
    V(-0.71, 1.18, -0.02), V(-0.86, 1.52, -0.31),
  ]

  private static func curve(_ points: [V], slide: Float = 0) -> [V] {
    let last = points.count - 1
    let slope = points.indices.map { k -> V in
      let a = max(0, k - 1), b = min(last, k + 1)
      return (points[b] - points[a]) / (at[b] - at[a])
    }
    var k = 0
    return (0..<count).map { n in
      // The loop can run forwards or back along its own path, like a rope
      // through a ring. The shoulders and the tip of the tail stay put.
      let u = Float(n)
      let i = u + slide * smooth(u, 6, 15) * (1 - smooth(u, 25, 35))
      while k < last - 1 && i > at[k + 1] { k += 1 }
      while k > 0 && i < at[k] { k -= 1 }
      let h = at[k + 1] - at[k], f = (i - at[k]) / h, w = f * f * (3 - 2 * f)
      return points[k] * (1 - w) + points[k + 1] * w
        + slope[k] * (h * f * (1 - f) * (1 - f)) - slope[k + 1] * (h * f * f * (1 - f))
    }
  }

  private static func settle(_ goal: [V], floor: Float? = nil) -> [V] {
    var p = goal
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        var step = goal[i] - goal[i - d]
        // Where a changing path doubles back on itself its links shrink to
        // nothing and would snap round. Swing those over the top instead.
        step += V(0.12, 0.98, 0.16) * (link * max(0, 0.72 - length(step) / link))
        // Lie along the turf instead of passing through it.
        if let floor {
          let low = floor - p[i - d].y
          if normalize(step).y * link < low {
            let flat = V(step.x, 0, step.z)
            let rise = max(-link, min(link * 0.98, low))
            let run = sqrt(max(0, link * link - rise * rise))
            step = normalize(length_squared(flat) > 1e-8 ? flat : z) * run + y * rise
          }
        }
        p[i] = p[i - d] + normalize(step) * link
        i += d
      }
    }
    return p
  }

  private static func frames(_ p: [V], gaze: Q, facing: Float = 0, drill: (Float) -> Float = { _ in 0 }) -> [Q] {
    let t = p.indices.map { normalize(p[max(0, $0 - 1)] - p[min(count - 1, $0 + 1)]) }
    var q = [Q](repeating: Q(ix: 0, iy: 0, iz: 0, r: 1), count: count)
    let ahead = t[anchor], back = normalize(cross(ahead, Q(angle: facing, axis: y).act(x)))
    q[anchor] = Q(simd_float3x3(cross(back, ahead), back, ahead))
    for d in [-1, 1] {
      var i = anchor + d
      while i >= 0 && i < count {
        q[i] = Q(from: t[i - d], to: t[i]) * q[i - d]
        i += d
      }
    }
    for i in p.indices { q[i] = q[i] * Q(angle: drill(Float(i)), axis: z) }
    q[0] = simd_slerp(q[0], gaze, 0.5)
    q[1] = simd_slerp(q[1], q[0], 0.25)
    return q
  }

  private struct Rest {
    let nodes: [V], turns: [Q], gaze: Q
    init() {
      nodes = settle(curve(coil))
      gaze = Q(angle: headPitch, axis: x)
      turns = frames(nodes, gaze: gaze)
    }
  }
  private static let rest = Rest()
  /// Used by the personal model fitter before the first frame.
  static var bindCurve: (nodes: [SIMD3<Float>], turns: [simd_quatf], gaze: simd_quatf) {
    (rest.nodes, rest.turns, rest.gaze)
  }
  // --- End of the shared section.

  // Neck drawn into an S above a tight loop, ready to be thrown forward.
  private static let rear: [V] = [
    V(0, 1.66, 0.00), V(0, 1.79, -0.27), V(0, 1.60, -0.50), V(0.02, 1.29, -0.50),
    V(0.10, 0.93, -0.36), V(0.38, 0.67, -0.17), V(0.70, 0.45, -0.38), V(0.50, 0.31, -0.80),
    V(0.03, 0.27, -0.88), V(-0.42, 0.29, -0.66), V(-0.72, 0.40, -0.29), V(-0.86, 0.70, 0.04),
    V(-0.70, 1.10, 0.20), V(-0.62, 1.52, 0.02),
  ]
  // The whole length streams behind the skull in two bends.
  private static let lance: [V] = [
    V(0, 1.02, 0.95), V(0, 1.07, 0.64), V(0.01, 1.08, 0.32), V(0.04, 1.03, 0.01),
    V(0.13, 0.93, -0.36), V(0.32, 0.84, -0.68), V(0.42, 0.79, -1.10), V(0.18, 0.80, -1.49),
    V(-0.17, 0.88, -1.78), V(-0.37, 1.00, -2.16), V(-0.14, 1.12, -2.55), V(0.20, 1.20, -2.86),
    V(0.29, 1.24, -3.28), V(0.05, 1.25, -3.66),
  ]
  // Lungs full: throat back, chest forward, tail pressed down for support.
  private static let inhale: [V] = [
    V(0, 1.90, -0.12), V(0, 1.83, -0.43), V(0, 1.56, -0.58), V(0.02, 1.25, -0.52),
    V(0.12, 0.90, -0.33), V(0.40, 0.62, -0.12), V(0.72, 0.42, -0.34), V(0.54, 0.30, -0.76),
    V(0.08, 0.25, -0.89), V(-0.39, 0.26, -0.73), V(-0.72, 0.31, -0.40), V(-0.93, 0.48, 0.00),
    V(-1.02, 0.86, 0.20), V(-0.93, 1.27, 0.06),
  ]
  // The jet pushes the head down the lane and the shoulders brace over it.
  private static let exhale: [V] = [
    V(0, 0.98, 0.24), V(0, 1.19, 0.00), V(0, 1.21, -0.31), V(0.02, 0.98, -0.47),
    V(0.14, 0.69, -0.36), V(0.42, 0.46, -0.16), V(0.76, 0.32, -0.40), V(0.60, 0.23, -0.84),
    V(0.15, 0.21, -1.00), V(-0.33, 0.24, -0.92), V(-0.76, 0.30, -0.72), V(-1.08, 0.46, -0.66),
    V(-1.27, 0.80, -0.92), V(-1.18, 1.17, -1.19),
  ]
  // Shoulders thrown at the target with the skull held above the claws.
  private static let pounce: [V] = [
    V(0, 1.62, 0.80), V(0, 1.56, 0.50), V(0, 1.28, 0.44), V(0.03, 0.99, 0.32),
    V(0.16, 0.75, 0.02), V(0.34, 0.61, -0.31), V(0.42, 0.54, -0.74), V(0.16, 0.57, -1.12),
    V(-0.22, 0.67, -1.37), V(-0.40, 0.83, -1.72), V(-0.18, 0.99, -2.09), V(0.17, 1.13, -2.39),
    V(0.31, 1.26, -2.77), V(0.12, 1.37, -3.12),
  ]
  // A porpoising arch: the skull goes under while the tail still climbs.
  private static let plunge: [V] = [
    V(0, 0.42, 0.62), V(0, 0.72, 0.64), V(0, 1.03, 0.55), V(0.01, 1.27, 0.34),
    V(0.05, 1.43, -0.03), V(0.12, 1.37, -0.43), V(0.17, 1.07, -0.80), V(0.12, 0.72, -1.12),
    V(-0.04, 0.52, -1.55), V(-0.20, 0.54, -2.02), V(-0.18, 0.75, -2.44), V(-0.02, 1.05, -2.80),
    V(0.12, 1.32, -3.18), V(0.10, 1.48, -3.62),
  ]
  // Straight up out of the turf with the jaws open.
  private static let breach: [V] = [
    V(0, 1.72, 0.62), V(0, 1.48, 0.42), V(0, 1.19, 0.30), V(0.01, 0.89, 0.24),
    V(0.07, 0.53, 0.13), V(0.25, 0.29, -0.13), V(0.48, 0.24, -0.53), V(0.36, 0.24, -0.98),
    V(-0.05, 0.26, -1.15), V(-0.47, 0.30, -0.98), V(-0.73, 0.42, -0.62), V(-0.80, 0.68, -0.24),
    V(-0.78, 1.07, -0.02), V(-0.92, 1.45, -0.16),
  ]
  private static let tower: [V] = [
    V(0, 2.02, 0.09), V(0, 1.97, -0.22), V(0, 1.69, -0.36), V(0.01, 1.38, -0.32),
    V(0.09, 1.00, -0.20), V(0.36, 0.72, -0.04), V(0.66, 0.46, -0.25), V(0.50, 0.32, -0.68),
    V(0.03, 0.27, -0.80), V(-0.43, 0.30, -0.63), V(-0.74, 0.46, -0.28), V(-0.86, 0.84, -0.04),
    V(-0.92, 1.29, -0.13), V(-1.12, 1.66, -0.34),
  ]
  // Chin on the uppermost turn, tail tucked under the opposite shoulder.
  private static let nest: [V] = [
    V(0.10, 0.76, 0.28), V(0.00, 0.88, 0.01), V(-0.06, 0.84, -0.30), V(0.07, 0.71, -0.56),
    V(0.40, 0.56, -0.64), V(0.68, 0.43, -0.39), V(0.66, 0.33, 0.07), V(0.28, 0.26, 0.36),
    V(-0.20, 0.23, 0.38), V(-0.60, 0.23, 0.14), V(-0.67, 0.25, -0.32), V(-0.33, 0.29, -0.64),
    V(0.12, 0.36, -0.86), V(0.56, 0.52, -0.92),
  ]
  private static let limp: [V] = [
    V(-0.04, 0.24, 0.36), V(0.03, 0.27, 0.06), V(0.00, 0.26, -0.26), V(0.07, 0.22, -0.56),
    V(0.35, 0.19, -0.83), V(0.71, 0.18, -0.70), V(0.88, 0.18, -0.27), V(0.75, 0.18, 0.17),
    V(0.87, 0.18, 0.62), V(0.56, 0.18, 0.97), V(0.86, 0.18, 1.33), V(1.30, 0.18, 1.43),
    V(1.70, 0.18, 1.19), V(1.77, 0.18, 0.74),
  ]
  // A climbing screw. Advancing the phase sends the body up its own path.
  private static func helix(_ phase: Float, radius: Float, top: Float) -> [V] {
    at.map { n in
      let a = phase - n * 0.335, r = radius * smooth(n, -1, 9)
      return V(r * sin(a), top - 0.047 * n, r * cos(a) - 0.05)
    }
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Arm {
    var lift: Float = 0    // away from the ribs
    var reach: Float = 0   // up and ahead of the chest
    var cross: Float = 0   // towards the other arm
    var elbow: Float = 0   // straightens as it increases
    var wrist: Float = 0
    var claw: Float = 0    // closes
  }

  private struct Motion {
    let near: Float
    var path = coil
    var shift = V(0, 0.12, 0)
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0     // skull
    var facing: Float = 0                                       // whole coil
    var slide: Float = 0
    var drill: Float = 0, drillLag: Float = 0
    var swim: Float = 1                                         // remaining idle wave
    var jaw: Float = 0
    var crest: Float = 0, splay: Float = 0, whisk: Float = 0
    var arms = [Arm(), Arm()]                                   // left, right
    var grounded = false
    var follow: Float = 0                                       // keep the shared height
    var steady: Float = 0                                       // hold the lane through shared turns

    // Blend towards a shape. Each point asks for its own weight, so a
    // change starts at the skull and runs down to the fan of the tail.
    mutating func bend(_ shape: [V], _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += (shape[k] - path[k]) * weight(at[k]) }
    }
    mutating func push(_ d: V, _ weight: (Float) -> Float) {
      for k in path.indices { path[k] += d * weight(at[k]) }
    }
    // The second argument is positive for the hand nearest the camera.
    mutating func both(_ change: (inout Arm, Float) -> Void) {
      change(&arms[0], near)
      change(&arms[1], -near)
    }

    // Swim in place. Eight seconds: search the field, fill the chest and
    // flare the crest, then crack the tail. The heave rises faster than
    // it sinks and no two parts of the body turn round together.
    mutating func idle(_ tick: Int, _ w: Float) {
      let clock = tick + (near < 0 ? 211 : 0)
      let t = Float(clock % 487)
      func look(_ t: Float) -> Float {
        pulse(t, 28, 52, 118, 141) - 0.62 * pulse(t, 129, 154, 187, 226) + 0.24 * pulse(t, 371, 390, 421, 460)
      }
      let fill = pulse(t, 214, 262, 281, 322)
      let sigh = pulse(t, 284, 306, 318, 352)
      let crack = pulse(t, 338, 367, 369, 381)
      let snap = pulse(t, 366, 379, 383, 412)
      let u = Float(clock % 173) / 173
      let heave = smooth(u, 0, 0.37) * (1 - smooth(u, 0.41, 1))
      let after = smooth(u, 0.12, 0.53) * (1 - smooth(u, 0.58, 1.12))
      shift.y += w * (0.092 * heave + 0.05 * fill - 0.028 * snap)

      let gaze = look(t), drag = look(t - 11) - gaze
      yaw += w * near * (0.37 * gaze + 0.05 * fill)
      roll += w * near * (0.10 * gaze - 0.17 * drag)
      pitch += w * (0.05 * abs(gaze) - 0.18 * fill + 0.10 * sigh - 0.055 * heave + 0.04 * after)
      jaw += w * (0.10 * fill + 0.26 * sigh)
      crest += w * (0.13 * heave - 0.16 * fill + 0.29 * sigh)
      splay += w * (0.10 * after + 0.21 * fill - 0.12 * sigh)
      whisk += w * (0.55 * drag + 0.12 * after)

      // The throat follows the skull and the ribs follow the throat.
      push(V(0.13 * near * gaze, 0, 0.02 * abs(gaze)) * w) { 1 - smooth($0, 0, 5) }
      push(V(0, 0.10, -0.12) * (w * fill)) { 1 - smooth($0, 1, 11) }
      push(V(0, -0.03, 0.09) * (w * sigh)) { 1 - smooth($0, 0, 7) }
      slide += w * (0.95 * after - 0.55 * heave - 0.8 * fill + 0.9 * snap)

      // One bend at a time passes down the loop, larger towards the fan.
      let beat = Float(clock % 219) * (2 * .pi / 219)
      let old = path
      for k in path.indices {
        let n = at[k], a = beat - 0.245 * n
        let run = normalize(old[max(0, k - 1)] - old[min(at.count - 1, k + 1)])
        let side = simd_cross(run, y) + 0.35 * x
        let size = smooth(n, 3, 15) * (0.050 + 0.052 * smooth(n, 20, 35))
        let wave = sin(a) + 0.27 * sin(2 * a + 0.8)
        path[k] += (side * wave + y * (0.46 * sin(a + 1.15))) * (size * w * swim)
        // The crack is a single hump travelling out through the whip.
        let hump = arc(t - 1.9 * (n - 17), 338, 371)
        path[k] += (V(-0.10, 0.17, 0.05) * hump * smooth(n, 16, 24)
          + V(0.20, 0.10, 0.12) * (snap - 0.7 * crack) * smooth(n, 25, 35)) * w
      }
      both { arm, own in
        let work = pulse(t, own > 0 ? 58 : 73, own > 0 ? 71 : 92, 96, 124)
        arm.lift += w * (0.12 * heave - 0.07 * after + 0.18 * fill + 0.05 * own * gaze)
        arm.reach += w * (0.10 * after + 0.13 * work - 0.17 * fill)
        arm.elbow += w * (0.15 * work - 0.08 * heave)
        arm.wrist += w * (0.20 * after - 0.12 * heave - 0.15 * work)
        arm.claw += w * (0.38 * work - 0.10 * fill + 0.42 * pulse(t, 300, 313, 327, 348) - 0.06 * after)
      }
    }

    // Three kinds of physical attack: the horned skull, the jaws and claws.
    enum Weapon { case ram, bite, claw }
    mutating func strike(_ b: BattleBeat, _ weapon: Weapon, along: Float, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let past = b.missed
      let load: (Float) -> Float = { smooth(t - 0.7 * $0, past ? 8 : 18, past ? 58 : 79) * w }
      let go: (Float) -> Float = { n in
        past ? pulse(t - 0.35 * n, 58, 90, 104, 138) * w : max(smooth(t - 0.55 * n, 101, 166), smooth(h - 0.12 * n, -1, 3)) * (1 - smooth(h - 0.22 * n, 9, 31)) * w
      }
      let fire = go(0), wind = load(0) * (1 - fire)
      let hit = pulse(h, -1, 2, 4, 14), recoil = pulse(h, 5, 13, 16, 33)
      bend(rear, load)
      bend(weapon == .claw ? pounce : lance, go)
      steady = w
      swim *= 1 - 0.75 * w * max(fire, 0.6 * wind)
      slide += -1.5 * wind + 0.7 * recoil * w

      // Hold the tip short of the target until the cartridge lands the hit.
      let snout: Float = 1.60 + 0.34 * smooth(h, -1, 2) + 0.07 * hit
      // A miss sails by on the near side of whatever stepped away.
      if past { shift.x += near * 0.52 * fire }
      shift.z += fire * (snout - 1.68 - along) - (1 - fire) * w * (0.10 * wind + 0.7 * along)
      shift.y += w * (0.16 * wind + 0.10 * fire - 0.15 * hit + 0.11 * recoil)
      pitch += w * (-0.10 * wind + 0.10 * recoil)
      crest += w * (-0.18 * wind + 0.62 * fire + 0.25 * hit - 0.20 * recoil)
      splay += w * (0.26 * wind - 0.22 * fire + 0.20 * recoil)
      whisk += w * (0.65 * fire - 0.35 * recoil)

      // The blow telescopes the neck, then a fold runs out to the tail.
      push(V(0, 0.16, -0.10) * (hit * w)) { arc($0, 0, 11) }
      let ripple = b.contact ?? 0
      push(V(0.16 * near, 0.12, 0) * w) { n in arc(ripple - 0.42 * n, 1, 12) * smooth(n, 5, 14) }

      switch weapon {
      case .ram:
        // Barrel through on a half turn and drop the brow at the end.
        drill += near * w * 0.9 * pulse(t, 118, 163, 170, 260) * (1 - smooth(h, 4, 25))
        drillLag = 0.55
        pitch += w * (0.30 * fire + 0.14 * hit)
        roll += near * w * 0.25 * fire * (1 - hit)
        jaw -= 0.09 * w * fire
        both { arm, _ in
          arm.lift -= 0.12 * w * fire
          arm.reach += w * (0.24 * wind - 0.95 * fire)
          arm.elbow += w * (0.3 * wind + 0.65 * fire)
          arm.claw += w * (0.55 * wind + 0.7 * fire)
        }
      case .bite:
        let gape = pulse(t, 96, 145, 400, 401) * (1 - smooth(h, -0.5, 2.5))
        jaw += w * (0.13 * wind + 0.58 * gape - 0.15 * hit)
        pitch += w * (-0.30 * gape + 0.31 * hit)
        // Shake whatever is between the teeth before letting go.
        let worry = pulse(h, 3, 5, 10, 16)
        yaw += w * near * worry * 0.30 * sin(h * 0.95)
        roll += w * near * (0.24 * gape - worry * 0.26 * sin(h * 0.95 - 0.6))
        both { arm, s in
          arm.lift += w * (0.22 * wind + 0.32 * fire)
          arm.reach += w * (0.18 * wind + 0.55 * fire - 0.3 * recoil)
          arm.claw += w * (-0.22 * wind - 0.32 * fire + 0.85 * hit)
          arm.cross += w * 0.25 * hit * (s > 0 ? 1 : 0.6)
        }
      case .claw:
        // Draw the outside hand over the crest, then rake down and across.
        let rake = max(0.40 * smooth(t, 146, 174), smooth(h, -1, 3)) * (1 - smooth(h, 13, 31))
        let cock = smooth(t, 42, 90) * (1 - max(0.40 * smooth(t, 146, 174), smooth(h, -1, 3)))
        yaw += w * near * (0.24 * cock - 0.16 * rake)
        roll += w * near * (-0.20 * cock + 0.31 * rake)
        facing += w * near * (0.26 * cock - 0.24 * rake)
        pitch += w * 0.18 * rake
        jaw += w * (0.08 * cock + 0.30 * hit)
        both { arm, s in
          let lead = s > 0
          let c = cock * w, r = rake * w
          arm.lift += lead ? 0.75 * c - 0.15 * r : 0.18 * c + 0.30 * r
          arm.reach += lead ? 0.95 * c + 0.35 * r : 0.25 * c - 0.35 * r
          arm.cross += lead ? -0.25 * c + 0.85 * r : 0
          arm.elbow += lead ? 0.15 * c + 0.70 * r : -0.10 * c
          arm.wrist += lead ? -0.45 * c + 0.40 * r : 0
          arm.claw += lead ? -0.35 * c + 0.45 * r : 0.4 * c
        }
      }
    }

    // Leave the ground in a vertical screw, stoop on the target like a
    // falcon and pull out of the dive. MoveSoar owns the altitude.
    mutating func soar(_ b: BattleBeat, along: Float, _ altitude: Float, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let crouch: (Float) -> Float = { pulse(t - 0.4 * $0, 8, 34, 42, 62) * w }
      let past = b.missed
      let climb: (Float) -> Float = { pulse(t - 0.5 * $0, 38, past ? 60 : 70, past ? 64 : 92, past ? 94 : 134) * (past ? 0.45 : 1) * w }
      let dive: (Float) -> Float = { n in
        past ? pulse(t - 0.35 * n, 64, 95, 106, 139) * w : max(smooth(t - 0.5 * n, 92, 141), smooth(h - 0.1 * n, -1, 3)) * (1 - smooth(h - 0.25 * n, 10, 33)) * w
      }
      let up = climb(0), down = dive(0), hit = pulse(h, -1, 2, 5, 15)
      bend(rear, crouch)
      bend(helix(t * 0.105 * near, radius: 0.40, top: 1.95), climb)
      bend(lance, dive)
      steady = w
      // Nose down until the last moment. The tail stays high behind it.
      push(V(0, 0.62, 0) * (1 - smooth(h, 4, 22)), { dive($0) * smooth($0, 2, 30) })
      swim *= 1 - 0.8 * max(up, down)
      let snout: Float = 1.60 + 0.38 * smooth(h, -1, 2)
      if past { shift.x += near * 0.52 * down }
      shift.z += down * (snout - 1.68 - along) - (1 - down) * w * 0.55 * along
      shift.y += altitude * (1 - 0.92 * smooth(t, past ? 66 : 128, past ? 98 : 176) * smooth(down, 0, 0.6)) + w * (0.12 * up - 0.16 * hit)
      pitch += w * (-1.05 * up + 0.40 * down * (1 - 0.6 * smooth(h, 5, 18)))
      drill += near * w * (2 * .pi) * smooth(t, 96, 176) * (1 - smooth(h, 40, 41))
      drillLag = 0.7
      jaw += w * (0.10 * up + 0.48 * pulse(h, -2, 1, 7, 20))
      crest += w * (0.70 * up + 0.72 * down)
      splay -= w * 0.24 * max(up, down)
      whisk += w * 0.75 * max(up, down)
      push(V(0, 0.18, -0.10) * (hit * w)) { arc($0, 0, 12) }
      both { arm, _ in
        arm.reach += w * (0.25 * crouch(0) - 0.90 * max(up, down) + 1.2 * hit)
        arm.elbow += w * 0.7 * max(up, down)
        arm.claw += w * (0.55 * up - 0.3 * down + 0.6 * hit)
      }
    }

    // Pour into the ground skull first, then burst out below the target.
    // MoveSubmerge owns the depth and hides the body while it travels.
    mutating func burrow(_ b: BattleBeat, along: Float, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let arch: (Float) -> Float = { h < 0 ? smooth(t - 0.35 * $0, 10, 38) * w : 0 }
      let burst: (Float) -> Float = { h < 0 ? 0 : (1 - smooth(h - 0.25 * $0, 15, 36)) * w }
      let down = arch(0), out = burst(0)
      follow = w
      bend(plunge, arch)
      bend(breach, burst)
      swim *= 1 - 0.85 * max(down, out)
      shift.y += 0.10 * pulse(t, 12, 24, 27, 38) * w
      shift.z -= 0.80 * along * out
      pitch += 1.35 * down - 0.62 * out
      jaw += 0.55 * out - 0.05 * down
      crest += 0.85 * down + 0.45 * out
      splay -= 0.2 * down
      whisk += 0.7 * out
      drill += near * 1.1 * out
      drillLag = 0.6
      both { arm, _ in
        arm.reach += 1.0 * down * (1 - down) - 0.9 * down - 0.5 * out
        arm.elbow += 0.6 * max(down, out)
        arm.claw += 0.5 * down - 0.3 * out
      }
    }

    // Everything from an ember to Hyper Beam leaves through the throat.
    // Match the shared intake, and keep the jaws open for the whole jet.
    mutating func breathe(_ b: BattleBeat, along: Float, power: Float, _ w: Float) {
      let t = b.age, h = b.impact
      let draw: (Float) -> Float = { pulse(t - 0.6 * $0, 9, 48, 56, 82) * w }
      let blow: (Float) -> Float = { n in
        max(smooth(t - 0.45 * n, 55, 80), smooth(h, -1, 2)) * (1 - smooth(h - 0.25 * n, 13, 35)) * w
      }
      let gulp = draw(0), jet = blow(0)
      bend(inhale) { draw($0) * (0.55 + 0.45 * power) }
      bend(exhale, blow)
      swim *= 1 - 0.7 * max(gulp, jet)
      slide += -1.7 * gulp * power + 0.5 * jet
      // Pressure pulses climb from the coil to the throat, never in step
      // with the jaw. A strong jet shoves the shoulders back as it starts.
      let kick = pulse(t, 58, 66, 70, 99) + 0.8 * pulse(h, 0, 3, 5, 18)
      push(V(0, 0.055, -0.21) * (kick * power * w)) { 1 - smooth($0, 3, 15) }
      for k in path.indices where at[k] > 1 && at[k] < 19 {
        let gulp = max(0, sin(t * 0.23 + 0.44 * at[k]))
        path[k] += V(0, 0.034, -0.018) * (gulp * gulp * jet * power)
      }
      shift.z -= w * along * 0.8
      shift.y += w * (0.12 * gulp + 0.04 * jet)
      pitch += w * (-0.44 * gulp + 0.04 * jet - 0.12 * kick * power)
      yaw += near * jet * 0.030 * sin(t * 0.31)
      jaw += w * (0.15 * gulp + (0.40 + 0.20 * power) * jet + 0.05 * kick)
      crest += w * (-0.30 * gulp + 0.50 * jet + 0.14 * kick + 0.035 * sin(t * 0.83) * jet * power)
      splay += w * (0.34 * gulp - 0.10 * jet)
      whisk += w * (0.45 * jet - 0.2 * gulp)
      both { arm, s in
        let lag = s > 0 ? Float(0) : 6
        let g = pulse(t - lag, 12, 50, 58, 84) * w
        arm.lift += 0.40 * g + 0.62 * jet
        arm.reach += -0.35 * g - (0.32 + 0.12 * power) * jet
        arm.elbow += 0.15 * g + 0.45 * jet
        arm.claw += 0.50 * g - 0.42 * jet
        arm.wrist -= 0.25 * jet
      }
    }

    // Call the sky: climb into a turning column and throw the head back.
    // Used for weather, falling bodies and the dragon's own dances.
    mutating func summon(_ b: BattleBeat, along: Float, dance: Bool, quake: Bool = false, _ w: Float) {
      let t = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration : 300
      let release = b.status ? 1 - smooth(t, end - 62, end - 10) : 1 - smooth(h, 6, 32)
      let rise: (Float) -> Float = { n in smooth(t - 0.8 * n, 13, 66) * release * w }
      let up = rise(0), cry = pulse(t, 61, 82, 113, 139) * w
      let stamp = dance ? 0 : pulse(h, -1, 2, 5, 18) * w
      // The screw accelerates, coasts, then lets go of its last turn.
      let phase = near * (dance ? 0.082 : 0.056) * t
      bend(helix(phase, radius: dance ? 0.50 : 0.44, top: 1.86)) { rise($0) * smooth($0, 2, 10) }
      bend(tower) { rise($0) * (1 - smooth($0, 1, 9)) }
      swim *= 1 - 0.8 * up
      shift.y += 0.07 * up + 0.05 * cry - (quake ? 0 : 0.20 * stamp)
      if quake {
        // Hang for a moment, then bring every loop down at once. The last
        // turn lands flat, and the shock lifts it off the turf again.
        let hang = pulse(t, 118, 160, 400, 401) * (1 - smooth(h, -1, 2)) * w
        let slam = pulse(h, -1, 2.5, 9, 27) * w, skip = arc(h, 3, 11) * w
        shift.y += 0.16 * hang - 0.17 * slam
        for k in path.indices {
          let n = at[k], under = smooth(n, 7, 13)
          let flat = 0.10 + 0.11 * skip * smooth(n, 13, 26)
          path[k].y += (flat - path[k].y) * under * slam
          path[k].x *= 1 + 0.5 * under * slam
          path[k].z *= 1 + 0.5 * under * slam
        }
        grounded = slam > 0
        jaw += 0.2 * slam
      }
      shift.z -= w * along * 0.85
      let sweep = dance ? near * 0.30 * sin(t * 0.082 - 0.7) * up : 0
      yaw += sweep
      roll -= 0.8 * sweep
      push(V(0.55 * sweep, 0, 0)) { 1 - smooth($0, 1, 8) }
      pitch += -0.16 * up - 0.42 * cry + 0.50 * stamp
      jaw += 0.60 * cry + 0.22 * stamp
      crest += 0.10 * up - 0.26 * cry + 0.45 * stamp
      splay += 0.30 * cry
      whisk += 0.22 * up + 0.4 * sweep
      both { arm, s in
        let part = dance ? 0.32 * sin(t * 0.082 + s * 0.9) * up : 0
        arm.lift += 0.48 * up + 0.32 * cry + part
        arm.reach += 0.30 * up + 0.46 * cry - 0.7 * stamp + s * 0.6 * part
        arm.elbow += 0.30 * up + 0.22 * cry
        arm.claw += -0.38 * cry + 0.30 * up - 0.4 * part
      }
    }

    // Loom over the opponent. The jaw leads and the coil tightens under it.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let gather: (Float) -> Float = { pulse(t - 0.5 * $0, 12, 45, 52, 78) * w }
      let loom: (Float) -> Float = { pulse(t - 0.5 * $0, 58, 82, 148, 192) * w }
      let voice = pulse(t, 64, 80, 134, 163) * w, l = loom(0)
      bend(inhale) { 0.72 * gather($0) }
      bend(tower) { 0.75 * loom($0) }
      push(V(0, -0.20, 0.42) * l) { 1 - smooth($0, 0, 10) }
      swim *= 1 - 0.5 * l
      slide -= 1.4 * l
      shift.y += 0.09 * l
      let tremor = sin(t * 0.71) + 0.5 * sin(t * 1.13 + 0.6)
      pitch += -0.38 * gather(0) + 0.10 * l + 0.017 * tremor * voice
      yaw += near * (0.13 * l + 0.012 * tremor * voice)
      jaw += 0.10 * gather(0) + 0.63 * voice + 0.022 * tremor * voice
      crest += 0.2 * gather(0) - 0.32 * l
      splay += 0.40 * l + 0.022 * tremor * voice
      both { arm, s in
        let step = s > 0 ? l : loom(9)
        arm.lift += 0.55 * step
        arm.reach += 0.36 * step - 0.25 * gather(0)
        arm.elbow += 0.32 * step
        arm.claw += 0.35 * gather(0) - 0.48 * step
      }
    }

    // Wind down around the soft underside. Sleeping is slower than bracing.
    mutating func shelter(_ b: BattleBeat, sleep: Bool, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let hold: (Float) -> Float = { n in
        smooth(t - 0.9 * n, 8, sleep ? 76 : 49) * (1 - smooth(t - 0.6 * n, end - 72, end - 24)) * w
      }
      let c = hold(0), breath = sin(t * (sleep ? 0.049 : 0.078))
      let wake = pulse(t, end - 66, end - 41, end - 32, end - 8) * w
      bend(nest, hold)
      swim *= 1 - 0.88 * c
      shift.y -= 0.03 * c
      push(V(0, 0.026, 0.008) * (breath * c)) { arc($0, -4, 16) }
      slide += c * (0.5 * breath)
      yaw += c * near * 0.24
      roll += c * near * (sleep ? 0.20 : 0.07)
      pitch += c * (sleep ? 0.12 : -0.05) - 0.24 * wake
      jaw += -0.10 * c + 0.35 * wake
      crest += c * (0.48 - 0.04 * breath) - 0.35 * wake
      splay += -0.20 * c + 0.28 * wake
      whisk += 0.3 * c
      both { arm, _ in
        arm.lift -= 0.35 * c
        arm.reach += 0.38 * c + 0.3 * wake
        arm.cross += 0.52 * c
        arm.claw += 0.62 * c - 0.7 * wake
      }
    }

    // The far side of a blow. The skull snaps back first. The coil takes
    // the rest of the force and hands it, one plate at a time, to the tail.
    mutating func suffer(_ b: BattleBeat, along: Float) {
      let t = b.impact
      let dread = b.launch * (1 - smooth(t, -1, 1)) * (b.missed ? 0 : 1)
      push(V(0, 0.05, -0.16) * dread) { 1 - smooth($0, 0, 9) }
      pitch += 0.09 * dread
      slide -= 0.8 * dread
      crest += 0.22 * dread
      both { arm, _ in
        arm.reach += 0.34 * dread
        arm.cross += 0.22 * dread
        arm.claw -= 0.3 * dread
      }
      let sway = b.pressure * (1 - smooth(t, -1, 1))
      if b.status {
        push(V(0.05 * near, -0.04, -0.17) * sway) { 1 - smooth($0, 0, 12) }
        pitch += 0.12 * sway
        crest += 0.32 * sway
        yaw += 0.10 * near * sway
      }
      guard t >= 0 else { return }
      let jolt: (Float) -> Float = { n in pulse(t - 0.36 * n, 0, 3.5, 6, 25) }
      let back: (Float) -> Float = { n in pulse(t - 0.36 * n, 14, 25, 27, 43) }
      let first = jolt(0), answer = back(0)
      push(V(0.18 * near, 0.13, -0.44)) { jolt($0) * (1 - 0.62 * smooth($0, 0, 14)) }
      push(V(-0.05 * near, -0.05, 0.13)) { back($0) * (1 - smooth($0, 0, 18)) }
      push(V(-0.17, 0.23, -0.13)) { arc(t - 0.5 * $0, 4, 25) * smooth($0, 14, 33) }
      swim *= 1 - 0.8 * smooth(t, 0, 3) * (1 - smooth(t, 28, 50))
      slide += 1.5 * first - 0.8 * answer
      pitch += -0.62 * first + 0.20 * answer
      yaw += near * (0.42 * first - 0.10 * answer)
      roll += near * (0.36 * first - 0.14 * answer)
      jaw += 0.55 * first + 0.08 * answer
      crest += -0.44 * first + 0.38 * answer
      splay += 0.32 * first
      whisk += -0.60 * first + 0.45 * answer
      both { arm, s in
        let own: Float = s > 0 ? 1 : 0.72
        arm.lift += own * (0.66 * first - 0.2 * answer)
        arm.reach += own * (0.52 * first - 0.3 * answer)
        arm.elbow += 0.40 * first
        arm.claw += -0.42 * first + 0.55 * answer
      }
      guard b.knockout else { return }
      // It holds itself up for an instant, then the air stops carrying it.
      // Skull and shoulders land before the loops slide out after them.
      func drop(_ t: Float, _ a: Float, _ b: Float) -> Float {
        let u = min(1, max(0, (t - a) / (b - a)))
        return u * u * (2 - u)
      }
      let fall: (Float) -> Float = { drop(t - 0.24 * $0, 13, 40) }
      let down = fall(0), bounce = arc(t, 40, 50)
      bend(limp, fall)
      grounded = true
      shift.y = shift.y * (1 - down) - 0.02 * down
      push(V(0, 0.075 * bounce, 0)) { 1 - smooth($0, 0, 9) }
      pitch = pitch * (1 - down) + 0.07 * down
      yaw = yaw * (1 - down) - 0.24 * near * down
      roll = roll * (1 - down) + 0.42 * near * down
      jaw = jaw * (1 - down) + down * (0.20 + 0.12 * bounce)
      crest += 0.55 * down
      slide *= 1 - down
      both { arm, _ in
        arm.lift = arm.lift * (1 - down) + 0.20 * down
        arm.reach = arm.reach * (1 - down) + 0.75 * down
        arm.claw = arm.claw * (1 - down) + 0.30 * down
      }
    }

    // One tight barrel turn, a climb to full height and a roar at the sky.
    mutating func triumph(_ t: Float) {
      let gather: (Float) -> Float = { pulse(t - 0.25 * $0, 1, 12, 13, 31) }
      let climb: (Float) -> Float = { pulse(t - 0.2 * $0, 13, 38, 55, 81) }
      let roar = pulse(t, 32, 41, 59, 74), up = climb(0)
      bend(rear, gather)
      bend(helix(near * (0.6 + 0.17 * t), radius: 0.45, top: 1.95)) { climb($0) * smooth($0, 3, 11) }
      bend(tower) { climb($0) * (1 - smooth($0, 2, 10)) }
      swim *= 1 - 0.7 * up
      shift.y += 0.17 * up
      yaw -= near * 0.30 * gather(0)
      pitch += 0.15 * gather(0) - 0.30 * up - 0.24 * roar
      roll += near * 0.10 * sin(t * 0.21) * roar
      jaw += 0.66 * roar + 0.024 * sin(t * 0.9) * roar
      crest += 0.40 * gather(0) - 0.34 * roar
      splay += 0.38 * roar
      whisk += 0.4 * pulse(t, 18, 30, 34, 52)
      both { arm, s in
        let own = s > 0 ? up : climb(12)
        arm.lift += 0.72 * own
        arm.reach += 0.50 * own - 0.3 * gather(0)
        arm.elbow += 0.42 * own
        arm.claw += 0.5 * gather(0) - 0.55 * roar
      }
    }
  }

  private static func perform(_ m: inout Motion, _ b: BattleBeat, along: Float, _ stage: Pose, _ w: Float) {
    // Compare printed names, so moves that gain a stage later still find
    // the right performance here.
    let name = b.move.rawValue.filter { $0.isLetter }
    switch name {
    case "dig", "dive":
      if b.missed { m.strike(b, .ram, along: along, w) } else { m.burrow(b, along: along, w) }
    case "fly", "waterfall":
      m.soar(b, along: along, stage.lift, w)
    case "bite", "crunch", "hyperfang", "superfang", "astonish", "poisonsting", "peck":
      m.strike(b, .bite, along: along, w)
    case "scratch", "cut", "slash", "dragonclaw", "furycutter", "leafblade", "karatechop", "falseswipe",
      "rocksmash", "armthrust", "pound", "focuspunch", "metalclaw", "aerialace", "wingattack", "brickbreak":
      m.strike(b, .claw, along: along, w)
    case "leer", "growl", "roar", "screech", "scaryface", "howl", "yawn", "confuseray", "hypnosis",
      "supersonic", "block", "sandattack", "stringshot", "swagger", "taunt", "torment", "attract":
      m.menace(b, w)
    case "rest", "recover", "amnesia", "harden", "defensecurl", "protect", "lightscreen", "reflect",
      "safeguard", "endure", "detect", "substitute", "mudsport":
      m.shelter(b, sleep: name == "rest" || name == "recover", w)
    case "dragondance", "bulkup", "focusenergy", "cosmicpower", "calmmind", "meditate", "swordsdance":
      m.summon(b, along: along, dance: true, w)
    case "raindance", "sunnyday", "sandstorm", "hail", "earthquake", "magnitude", "rocktomb", "rockslide",
      "rockthrow", "ancientpower", "twister", "thunder", "thunderbolt", "thunderwave", "thundershock",
      "shockwave", "surf", "gust", "psychic", "futuresight", "swift":
      m.summon(b, along: along, dance: name == "twister", quake: name == "earthquake" || name == "magnitude", w)
    default:
      if b.ranged {
        let strong = ["hyperbeam", "solarbeam", "hydropump", "overheat", "fireblast", "blizzard", "sheercold"]
        m.breathe(b, along: along, power: strong.contains(name) ? 1 : 0.55, w)
      } else {
        m.strike(b, .ram, along: along, w)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 406, joints.count == 56, joints[0].name == "Spine0", joints[36].name == "Head",
      joints[38].name == "LArm", joints[50].name == "LHorn", joints[55].name == "RBarbel"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    var m = Motion(near: -side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy: Float = 0
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    var recall: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      if b.side == side {
        busy = smooth(b.age, 4, 40) * (1 - b.resolve)
      } else {
        busy = max(0.35 * b.launch, 0.6 * b.pressure) * (1 - b.resolve)
        recall = b.knockout ? smooth(b.impact, 33, 42) : 0
      }
    }
    m.idle(event.tick, (1 - 0.82 * busy) * (1 - 0.8 * pulse(cheer, 0, 10, 60, 81)))
    if let b = beat {
      let along = dot(stage.position, SIMD2<Float>(0.8, -0.6) * side)
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - smooth(b.age, 116, 144) : 1 - smooth(b.age, end - 38, end)
      if b.side == side { perform(&m, b, along: along, stage, w) } else { m.suffer(b, along: along) }
    }
    if cheer > 0 { m.triumph(cheer) }

    // The shared moves pitch and bounce a standing animal about its soles.
    // This one flies its own line, so take that out and keep the travel.
    let size = max(0.1, stage.scale)
    let level = M(Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw * m.steady, axis: y))
    let still = rest, bed = still.nodes[anchor]
    let install = joints[anchor].pivot - bed
    m.shift.y -= stage.lift * (1 - recall) * (1 - m.follow) / size
    let hull: Float? = m.grounded ? 0.205 - install.y - m.shift.y - stage.lift * (1 - recall) / size : nil

    let gaze = Q(angle: m.yaw + m.facing, axis: y) * Q(angle: headPitch + m.pitch, axis: x)
      * Q(angle: m.roll, axis: z)
    var goal = curve(m.path, slide: m.slide)
    if m.facing != 0 {
      let q = Q(angle: m.facing, axis: y)
      let hub = V(0, 0, -0.2)
      goal = goal.map { q.act($0 - hub) + hub }
    }
    if let hull { goal[anchor].y = max(goal[anchor].y, hull) }
    let nodes = settle(goal, floor: hull)
    let spin = m.drill, lag = m.drillLag
    let turns = frames(nodes, gaze: gaze, facing: m.facing) { n in
      // A roll starts at the skull and is still unwinding in the whip.
      spin == 0 ? 0 : spin * max(0, 1 - lag * n / 35)
    }

    var root = level
    root.columns.3 = level * SIMD4(m.shift + install, 1)
    return dress(joints, nodes, turns, gaze, m, root: root)
  }

  // Both the battle coil and a wider resting pose can leave the tower.
  static func uncoil(_ nodes: inout [SIMD3<Float>], launch: Float) {
    guard nodes.count == count else { return }
    if launch > 0 {
      // Rotate the segments in sequence. Interpolating the ends directly
      // would pinch the coil flat as the head accelerates into the sky.
      var previous = nodes[0]
      nodes[0] += y * (launch * 3.9)
      for i in 1..<count {
        let goal = normalize(V(0.18 * sin(Float(i) * 0.49), -1, -0.22 * cos(Float(i) * 0.44)))
        let line = normalize(nodes[i] - previous)
        previous = nodes[i]
        let turn = Q(from: line, to: goal)
        // Let the head lift the coil before unwinding the lower rings. If all
        // links turn together the tail sweeps straight through the rooftop.
        let along = Float(i) / Float(count - 1)
        let w = smooth(launch, 0.62 * along, 0.6 + 0.4 * along)
        let delta = simd_slerp(Q(ix: 0, iy: 0, iz: 0, r: 1), turn, w)
        nodes[i] = nodes[i - 1] + link * delta.act(line)
      }
    }
  }

  // The summit shares the fight's skeleton, but the tail rests against
  // the stone and the head looks down at the approaching player. The
  // cartridge's existing wake, cry and departure cues drive the gesture.
  static func summit(
    _ joints: [RescueJoint], phase: Float, awake: Float, roar: Float, charge: Float, launch: Float
  ) -> [simd_float4x4]? {
    guard joints.count == 56, joints[0].name == "Spine0", joints[36].name == "Head",
      joints[38].name == "LArm", joints[50].name == "LHorn", joints[55].name == "RBarbel"
    else { return nil }
    let air = sin(phase) * (0.025 + 0.016 * awake)
    let sway = 0.049 * sin(phase + 1.16) * awake
    let height = 0.96 + 0.74 * awake + air + 0.13 * roar - 0.24 * charge
    let back = 0.19 * roar + 0.09 * charge
    var path = coil
    path[0] = V(sway, height, 0.22 - back)
    path[1] = V(sway, height + 0.09 - 0.13 * awake, -0.075 - back)
    path[2] = V(sway * 0.6, height - 0.08 - 0.22 * awake, -0.31 - back)
    path[3] = V(0.03, 0.63 + 0.47 * awake + 0.4 * air, -0.23 - back)
    path[4] = V(0.14, 0.53 + 0.21 * awake, 0.035 - 0.4 * back)
    path[5] = V(0.43, 0.43, 0.19)
    path[10] = V(-0.71, 0.28, -0.18)
    path[11] = V(-0.63, 0.26, 0.28)
    path[12] = V(-0.20, 0.21, 0.57)
    path[13] = V(0.28 + 0.032 * sin(phase - 0.92), 0.19, 0.57)
    var nodes = settle(curve(path), floor: 0.185)
    uncoil(&nodes, launch: launch)
    let pitch = 0.25 - 0.15 * awake + 0.31 * charge - 0.53 * roar - 1.22 * launch
    let gaze = Q(angle: pitch, axis: x) * Q(angle: sway, axis: y)
    var m = Motion(near: 1)
    m.jaw = 0.065 * awake + 0.91 * roar
    m.crest = 0.22 * awake + 0.47 * roar - 0.4 * launch
    m.splay = 0.29 * awake + 0.41 * roar
    m.whisk = 2.5 * air + 0.22 * roar
    m.both { arm, side in
      arm.lift = 0.19 * awake + 0.37 * roar - 0.26 * launch
      arm.reach = 0.09 * awake + 0.24 * roar + side * sway
      arm.claw = 0.27 + 0.22 * charge - 0.21 * roar
    }
    return dress(joints, nodes, frames(nodes, gaze: gaze), gaze, m, root: matrix_identity_float4x4)
  }

  // The skin on a finished spine: skull, jaw, arms and crest.
  private static func dress(_ joints: [RescueJoint], _ nodes: [V], _ turns: [Q], _ gaze: Q, _ m: Motion, root: M) -> [M] {
    let still = rest
    let install = joints[anchor].pivot - still.nodes[anchor]
    func seat(_ p: V, _ q: Q, from p0: V, _ q0: Q) -> M {
      let turn = q * q0.inverse
      var a = M(turn)
      a.columns.3 = SIMD4(p - turn.act(p0 + install), 1)
      return root * a
    }
    var result = nodes.indices.map { seat(nodes[$0], turns[$0], from: still.nodes[$0], still.turns[$0]) }
    result.reserveCapacity(56)
    func hinge(_ parent: Int, _ joint: Int, _ q: Q) {
      let p = joints[joint].pivot
      var a = M(q)
      a.columns.3 = SIMD4(p - q.act(p), 1)
      result.append(result[parent] * a)
    }
    result.append(seat(nodes[0], gaze, from: still.nodes[0], still.gaze))
    // The bind mouth is parted. Close it on the lips, open to a full roar.
    hinge(36, 37, Q(angle: max(-0.12, min(0.66, m.jaw - 0.06)), axis: x))

    for (k, s) in [Float(1), -1].enumerated() {
      let arm = m.arms[k], first = 38 + 6 * k
      hinge(anchor, first, Q(angle: s * max(-0.45, min(1.25, arm.lift)), axis: z)
        * Q(angle: -max(-1.15, min(1.45, arm.reach)), axis: x)
        * Q(angle: -s * arm.cross, axis: y))
      hinge(first, first + 1, Q(angle: s * max(-0.35, min(0.95, arm.elbow)) * 0.8, axis: y)
        * Q(angle: 0.25 * arm.elbow, axis: x))
      hinge(first + 1, first + 2, Q(angle: 0.9 * arm.wrist, axis: x))
      for f in 0..<3 {
        let fan = Float(f - 1), late = 1 - 0.13 * Float(f)
        let grip = max(-0.45, min(0.95, arm.claw)) * late
        hinge(first + 2, first + 3 + f, Q(angle: 0.85 * grip, axis: normalize(V(1, 0.2 * fan * s, 0)))
          * Q(angle: -0.16 * min(0, grip) * fan, axis: z))
      }
    }
    for (k, s) in [Float(1), -1].enumerated() {
      let first = 50 + 3 * k
      let sweep = max(-0.5, min(0.95, m.crest)), out = m.splay
      hinge(36, first, Q(angle: -0.72 * sweep, axis: x) * Q(angle: -s * 0.55 * out, axis: z))
      // The blades are stiff at the brow and give a little near the tip.
      hinge(first, first + 1, Q(angle: -0.34 * sweep, axis: x) * Q(angle: s * 0.22 * m.whisk, axis: y))
      hinge(36, first + 2, Q(angle: 0.55 * sweep + 0.48 * m.whisk, axis: x)
        * Q(angle: s * 0.50 * out, axis: z))
    }
    return result
  }

  /// What a long flight shows besides the path itself. All 0 is a calm glide.
  struct Flight {
    var jaw: Float = 0, crest: Float = 0, splay: Float = 0, whisk: Float = 0
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0  // skull, over the line of the neck
    var reach: Float = 0, lift: Float = 0, elbow: Float = 0, claw: Float = 0  // both arms
  }
  static let links = count, spacing = link
  /// The whole body on a path that somebody else has laid out. `nodes` are the vertebrae
  /// from the snout back, `spacing` apart in the model's own size. `back` is where the spine
  /// would like to point at each of them.
  static func fly(_ joints: [RescueJoint], _ nodes: [SIMD3<Float>], back: [SIMD3<Float>], _ f: Flight) -> [simd_float4x4] {
    guard joints.count == 56, nodes.count == count, back.count == count else {
      return Array(repeating: matrix_identity_float4x4, count: joints.count)
    }
    let t = nodes.indices.map { normalize(nodes[max(0, $0 - 1)] - nodes[min(count - 1, $0 + 1)]) }
    var turns = [Q](), q = Q(ix: 0, iy: 0, iz: 0, r: 1)
    for i in nodes.indices {
      if i == 0 {
        let side = normalize(cross(back[0], t[0]))
        q = Q(simd_float3x3(side, cross(t[0], side), t[0]))
      } else {
        // Carried along without twist, and leaning back towards the wish.
        q = Q(from: t[i - 1], to: t[i]) * q
        let have = q.act(y), wish = back[i] - t[i] * dot(back[i], t[i])
        if length_squared(wish) > 0.02 {
          let w = normalize(wish)
          let angle = atan2(dot(cross(have, w), t[i]), dot(have, w))
          q = Q(angle: angle * 0.16 * min(1, length(wish) * 1.6), axis: t[i]) * q
        }
      }
      turns.append(q)
    }
    let gaze = turns[0] * Q(angle: f.yaw, axis: y) * Q(angle: f.pitch, axis: x) * Q(angle: f.roll, axis: z)
    turns[0] = simd_slerp(turns[0], gaze, 0.5)
    turns[1] = simd_slerp(turns[1], turns[0], 0.25)
    var m = Motion(near: 1)
    (m.jaw, m.crest, m.splay, m.whisk) = (f.jaw, f.crest, f.splay, f.whisk)
    m.arms = [Arm(lift: f.lift, reach: f.reach, elbow: f.elbow, claw: f.claw), Arm(lift: f.lift, reach: f.reach, elbow: f.elbow, claw: f.claw)]
    return dress(joints, nodes, turns, gaze, m, root: matrix_identity_float4x4)
  }
}
