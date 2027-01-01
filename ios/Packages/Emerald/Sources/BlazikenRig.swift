import simd

// National #257 (cartridge species 282) on its 53 joint performance rig, +Z ahead, +X its left.
//
// Everything is a row of key poses on one clock. Limbs read the same row a few
// frames late, so a swing starts in the hips and arrives in the claws, and hair
// answers what the head did. Feet are solved to the floor unless a pose says air.
enum BlazikenRig {
  fileprivate typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf

  private enum J {
    static let hips = 0, lThigh = 1, lLeg = 2, lFoot = 3, rThigh = 8, rLeg = 9, rFoot = 10, tail = 15
    static let spine1 = 16, spine2 = 17, lShoulder = 18, lArm = 19, lFore = 20, lHand = 22, neck = 32, head = 33, jaw = 34
    static let lHair = 35, rHair = 37, rShoulder = 39, rArm = 40, rFore = 41, rHand = 43, count = 53
    static let lFingers = 23...31, rFingers = 44...52
  }

  // Radians about the bind axes: x nods forward, y turns to its left, z rolls.
  fileprivate struct Pose {
    var hips = V.zero, root = V.zero
    var spine1 = V.zero, spine2 = V.zero, neck = V.zero, head = V.zero, jaw: Float = 0
    var lArm = V.zero, lFore = V.zero, lHand = V.zero, rArm = V.zero, rFore = V.zero, rHand = V.zero
    var lThigh = V.zero, lLeg = V.zero, lSole = V.zero, rThigh = V.zero, rLeg = V.zero, rSole = V.zero
    // Prints on the floor, from the bind place of the ankle, and the way the foot points.
    var lFoot = V.zero, lTurn = V.zero, rFoot = V.zero, rTurn = V.zero
    var air: Float = 0          // 1 when the legs hang from the body
    var fist = V2(0.25, 0.25)   // how far the claws close, left and right
    var tail: Float = 0

    static func mix(_ a: Pose, _ b: Pose, _ t: Float) -> Pose {
      var p = Pose()
      func m(_ k: WritableKeyPath<Pose, V>) { p[keyPath: k] = a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * t }
      for k in all { m(k) }
      p.jaw = a.jaw + (b.jaw - a.jaw) * t
      p.air = a.air + (b.air - a.air) * t
      p.tail = a.tail + (b.tail - a.tail) * t
      p.fist = a.fist + (b.fist - a.fist) * t
      return p
    }
    static let all: [WritableKeyPath<Pose, V>] = [
      \.hips, \.root, \.spine1, \.spine2, \.neck, \.head, \.lArm, \.lFore, \.lHand, \.rArm, \.rFore, \.rHand,
      \.lThigh, \.lLeg, \.lSole, \.rThigh, \.rLeg, \.rSole, \.lFoot, \.lTurn, \.rFoot, \.rTurn,
    ]
    mutating func arms(_ l: (V, V, V), _ r: (V, V, V)) {
      (lArm, lFore, lHand) = l
      (rArm, rFore, rHand) = r
    }
    static func flip(_ a: (V, V, V)) -> (V, V, V) {
      let s = V(1, -1, -1)
      return (a.0 * s, a.1 * s, a.2 * s)
    }
    mutating func plant(_ l: V, _ lt: Float, _ r: V, _ rt: Float) {
      (lFoot, lTurn, rFoot, rTurn) = (l, V(0, lt, 0), r, V(0, rt, 0))
    }
  }

  private static func make(_ f: (inout Pose) -> Void) -> Pose { var p = Pose(); f(&p); return p }

  private static let raised = (V(0, -0.75, -0.55), V(0, -1.75, 0.75), V(0, -0.15, 0))
  private static let guarding = make {
    $0.hips = V(0, -0.17, -0.02); $0.root = V(0.10, 0.38, 0)
    $0.spine1 = V(0.06, 0, 0); $0.spine2 = V(0.06, -0.12, 0); $0.neck = V(-0.04, -0.12, 0); $0.head = V(-0.06, -0.14, 0)
    $0.arms(raised, Pose.flip((V(0, -0.45, -0.80), V(0, -1.9, 0.55), V(0, -0.15, 0))))
    $0.plant(V(0.10, 0, 0.28), 0.25, V(-0.10, 0, -0.28), -0.5)
    $0.fist = V2(0.55, 0.55)
  }
  private static let ignite = make {
    $0.hips = V(0, -0.30, -0.02); $0.root = V(0.16, 0, 0)
    $0.spine1 = V(0.10, 0, 0); $0.spine2 = V(0.12, 0, 0); $0.neck = V(-0.08, 0, 0); $0.head = V(0.10, 0, 0)
    let a = (V(0, -0.55, -0.30), V(0, -2.05, 0.9), V.zero)
    $0.arms(a, Pose.flip(a))
    $0.plant(V(0.22, 0, 0.05), 0.45, V(-0.22, 0, -0.05), -0.45)
    $0.fist = V2(1.15, 1.15)
  }
  private static let roar = make {
    $0.hips = V(0, -0.22, 0.02); $0.root = V(-0.10, 0, 0)
    $0.spine1 = V(-0.12, 0, 0); $0.spine2 = V(-0.18, 0, 0); $0.neck = V(-0.12, 0, 0); $0.head = V(-0.22, 0, 0)
    $0.jaw = 0.45
    let a = (V(0, 0.35, -0.62), V(0, -0.95, 0.55), V(0, -0.2, 0))
    $0.arms(a, Pose.flip(a))
    $0.plant(V(0.26, 0, 0.05), 0.45, V(-0.26, 0, -0.05), -0.45)
    $0.fist = V2(-0.25, -0.25)
    $0.tail = -0.3
  }
  private static let crouch = make {
    $0.hips = V(0, -0.72, -0.12); $0.root = V(0.75, 0, 0)
    $0.spine1 = V(0.18, 0, 0); $0.spine2 = V(0.15, 0, 0); $0.neck = V(-0.40, 0, 0); $0.head = V(-0.45, 0, 0)
    let a = (V(0, 0.75, -0.75), V(0, -0.25, 0), V.zero)
    $0.arms(a, Pose.flip(a))
    $0.plant(V(0.14, 0, 0.18), 0.2, V(-0.14, 0, -0.16), -0.2)
    $0.fist = V2(0.9, 0.9)
    $0.tail = 0.4
  }
  private static let spring = make {
    $0.hips = V(0, 0.10, 0); $0.root = V(-0.10, 0, 0)
    $0.spine1 = V(-0.10, 0, 0); $0.spine2 = V(-0.12, 0, 0); $0.neck = V(-0.2, 0, 0); $0.head = V(-0.25, 0, 0)
    $0.arms((V(0, -0.2, 1.25), V(0, -0.35, 0), .zero), Pose.flip((V(0, 0.6, -1.1), V(0, -0.4, 0), .zero)))
    $0.lThigh = V(-1.1, 0, 0); $0.lLeg = V(1.5, 0, 0); $0.lSole = V(0.4, 0, 0)
    $0.rThigh = V(0.12, 0, 0); $0.rLeg = V(0.12, 0, 0); $0.rSole = V(0.8, 0, 0)
    $0.air = 1; $0.fist = V2(1.1, 0.4); $0.tail = -0.5
  }
  private static let tuck = make {
    $0.root = V(0.5, 0, 0)
    $0.spine1 = V(0.35, 0, 0); $0.spine2 = V(0.3, 0, 0); $0.neck = V(0.2, 0, 0); $0.head = V(0.1, 0, 0)
    let a = (V(0, -0.9, -0.7), V(0, -1.7, 0.3), V.zero)
    $0.arms(a, Pose.flip(a))
    $0.lThigh = V(-1.9, 0, 0); $0.lLeg = V(2.1, 0, 0); $0.rThigh = V(-1.6, 0, 0); $0.rLeg = V(2.0, 0, 0)
    $0.air = 1; $0.fist = V2(1.1, 1.1)
  }
  private static let dive = make {
    // Head first, the fist ahead of everything, the legs drawn out behind.
    $0.root = V(1.95, -0.30, 0)
    $0.spine1 = V(-0.05, -0.15, 0); $0.spine2 = V(-0.10, -0.25, 0); $0.neck = V(-0.40, 0.15, 0); $0.head = V(-0.60, 0.2, 0)
    $0.jaw = 0.4
    $0.arms((V(0, 0.55, -0.95), V(0, -0.35, 0), .zero), Pose.flip((V(0, -0.35, 1.20), V(0, -0.10, 0), .zero)))
    $0.lThigh = V(-0.75, 0, 0); $0.lLeg = V(1.55, 0, 0); $0.lSole = V(0.7, 0, 0)
    $0.rThigh = V(0.25, 0, 0); $0.rLeg = V(0.30, 0, 0); $0.rSole = V(0.9, 0, 0)
    $0.air = 1; $0.fist = V2(0.3, 1.25); $0.tail = -0.4
  }
  private static let thrust = make {
    // The last frames of the dive: steeper, the fist right at the lens.
    $0.root = V(2.30, -0.45, 0)
    $0.spine1 = V(-0.05, -0.25, 0); $0.spine2 = V(-0.05, -0.40, 0); $0.neck = V(-0.45, 0.35, 0); $0.head = V(-0.65, 0.35, 0)
    $0.jaw = 0.5
    $0.arms((V(0, 0.75, -1.05), V(0, -0.35, 0), .zero), Pose.flip((V(0, -0.62, 1.05), V(0, 0, 0), .zero)))
    $0.lThigh = V(-0.55, 0, 0); $0.lLeg = V(1.45, 0, 0); $0.lSole = V(0.7, 0, 0)
    $0.rThigh = V(0.30, 0, 0); $0.rLeg = V(0.20, 0, 0); $0.rSole = V(0.9, 0, 0)
    $0.air = 1; $0.fist = V2(0.3, 1.3); $0.tail = -0.4
  }
  private static let slam = make {
    $0.hips = V(0, -0.84, -0.04); $0.root = V(0.46, 0.36, 0)
    $0.spine1 = V(0.20, 0.12, 0); $0.spine2 = V(0.22, 0.18, 0); $0.neck = V(-0.18, -0.25, 0); $0.head = V(-0.30, -0.30, 0)
    $0.arms((V(0, 0.75, 0.75), V(0, -0.45, 0.2), .zero), Pose.flip((V(0, -0.42, -1.12), V(0, -0.10, 0), .zero)))
    $0.plant(V(0.16, 0, 0.46), 0.2, V(-0.12, 0, -0.34), -0.35)
    $0.rTurn.x = 0.5
    $0.fist = V2(0.1, 1.3); $0.tail = -0.45
  }
  private static let away = make {
    $0.hips = V(0, -0.10, 0); $0.root = V(0.04, 0, 0)
    $0.spine1 = V(-0.02, 0, 0); $0.spine2 = V(-0.04, 0, 0); $0.neck = V(0.05, 0.2, 0); $0.head = V(0.12, 0.45, 0)
    let a = (V(0, -0.1, -1.20), V(0, -0.45, 0), V.zero)
    $0.arms(a, Pose.flip(a))
    $0.plant(V(0.12, 0, 0.06), 0.3, V(-0.12, 0, -0.04), -0.35)
    $0.fist = V2(0.95, 0.95)
  }
  // For every other move, and for being hit.
  private static let cocked = make {
    $0.hips = V(0, -0.32, -0.16); $0.root = V(0.06, -0.55, 0)
    $0.spine1 = V(0.08, -0.15, 0); $0.spine2 = V(0.04, -0.25, 0); $0.neck = V(-0.05, 0.35, 0); $0.head = V(0, 0.45, 0)
    $0.arms((V(0, -0.9, -0.35), V(0, -1.2, 0.5), .zero), Pose.flip((V(0, 0.7, -0.75), V(0, -1.9, 0.2), .zero)))
    $0.plant(V(0.12, 0, 0.30), 0.2, V(-0.12, 0, -0.34), -0.7)
    $0.fist = V2(0.8, 1.2)
  }
  private static let punch = make {
    $0.hips = V(0, -0.30, 0.22); $0.root = V(0.28, 0.45, 0)
    $0.spine1 = V(0.10, 0.2, 0); $0.spine2 = V(0.08, 0.35, 0); $0.neck = V(-0.15, -0.35, 0); $0.head = V(-0.15, -0.4, 0)
    $0.jaw = 0.4
    $0.arms((V(0, 0.4, -0.7), V(0, -1.6, 0.4), .zero), Pose.flip((V(0, -0.75, 0.02), V(0, -0.08, 0), .zero)))
    $0.plant(V(0.12, 0, 0.42), 0.2, V(-0.12, 0, -0.34), -0.5)
    $0.fist = V2(0.9, 1.3); $0.tail = -0.4
  }
  private static let struck = make {
    $0.hips = V(0, -0.20, -0.16); $0.root = V(-0.30, -0.25, 0.10)
    $0.spine1 = V(-0.16, 0, 0); $0.spine2 = V(-0.12, -0.2, 0); $0.neck = V(-0.2, 0.2, 0); $0.head = V(-0.25, 0.3, 0.15)
    $0.jaw = 0.4
    $0.arms((V(0, -0.5, -0.1), V(0, -0.9, 0), .zero), Pose.flip((V(0, -0.35, -0.35), V(0, -0.8, 0), .zero)))
    $0.plant(V(0.14, 0, 0.20), 0.2, V(-0.14, 0, -0.42), -0.5)
    $0.fist = V2(-0.2, -0.2); $0.tail = 0.4
  }
  private static let spent = make {
    $0.hips = V(0, -0.92, -0.10); $0.root = V(0.55, 0, 0)
    $0.spine1 = V(0.30, 0, 0); $0.spine2 = V(0.30, 0, 0); $0.neck = V(0.25, 0, 0); $0.head = V(0.35, 0, 0)
    $0.arms((V(0, -0.5, -1.25), V(0, -0.2, 0), .zero), Pose.flip((V(0, -0.5, -1.25), V(0, -0.2, 0), .zero)))
    $0.plant(V(0.14, 0, 0.20), 0.2, V(-0.14, 0, -0.42), -0.2)
    $0.rTurn.x = 0.7
  }

  // MARK: Time

  private enum Ease { case soft, snap, throwing, drift }
  private struct Key { let at: Float, pose: Pose; var ease = Ease.soft }

  private static func shape(_ u: Float, _ e: Ease) -> Float {
    switch e {
    case .soft: return u * u * (3 - 2 * u)
    case .snap: return 1 - pow(1 - u, 4)            // there at once, then settles
    case .throwing: return u * u * u                 // gathers, arrives at full speed
    case .drift: return u
    }
  }

  private static func read(_ keys: [Key], _ t: Float) -> Pose {
    guard let i = keys.lastIndex(where: { $0.at <= t }) else { return keys[0].pose }
    guard i + 1 < keys.count else { return keys[i].pose }
    let a = keys[i], b = keys[i + 1]
    return .mix(a.pose, b.pose, shape((t - a.at) / (b.at - a.at), b.ease))
  }

  /// A little further into the pose, for holds that must not freeze.
  private static func more(_ p: Pose, _ from: Pose, _ k: Float) -> Pose { .mix(from, p, 1 + k) }

  /// Blast Burn, in frames from the blow. The fist meets the floor at `BlastBurnTake.slam`.
  private static let burn: [Key] = {
    let s = BlastBurnTake.slam, j = BlastBurnTake.jump
    let back = BlastBurnTake.rise
    return [
      Key(at: -400, pose: guarding), Key(at: -232, pose: guarding, ease: .drift), Key(at: -220, pose: ignite, ease: .snap),
      Key(at: -199, pose: more(ignite, guarding, 0.14), ease: .drift),
      Key(at: -189, pose: roar, ease: .snap), Key(at: j - 26, pose: more(roar, ignite, 0.05), ease: .drift),
      Key(at: j - 13, pose: crouch), Key(at: j - 3, pose: more(crouch, roar, 0.06), ease: .drift),
      Key(at: j + 3, pose: spring, ease: .snap), Key(at: j + 14, pose: spring, ease: .drift),
      Key(at: j + 24, pose: tuck), Key(at: j + 36, pose: tuck, ease: .drift),
      Key(at: s - 12, pose: dive), Key(at: s - 7, pose: more(dive, tuck, 0.05), ease: .drift), Key(at: s - 2, pose: thrust),
      Key(at: s, pose: slam, ease: .throwing), Key(at: s + 14, pose: more(slam, dive, 0.03), ease: .snap),
      Key(at: -4, pose: more(slam, crouch, 0.10), ease: .drift), Key(at: 6, pose: slam, ease: .snap),
      Key(at: back, pose: slam, ease: .drift), Key(at: back + 34, pose: away),
      Key(at: 4000, pose: away, ease: .drift),
    ]
  }()

  private static func idle(_ tick: Float) -> Pose {
    // Sit into the back (right) leg, drive across the prints, then ease off.
    // Stay low through the transfer. The crest catches up via the lift in hair().
    let t = tick - 156 * floor(tick / 156)
    let load = smooth(t, 0, 55) - smooth(t, 55, 80)
    let press = smooth(t, 55, 80) - smooth(t, 80, 156)
    let sink = smooth(t, 8, 59) - smooth(t, 59, 95)
    var p = guarding
    p.hips += V(-0.039, -0.010, -0.028) * load + V(0.026, -0.012, 0.019) * press
    p.hips.y -= 0.034 * sink
    // Close behind the lead claw, keeping the gaze down the lane.
    p.spine1.x += 0.035 * load
    p.neck.x -= 0.035 * load
    p.lArm.z += 0.075 * load
    p.lFore.y += 0.10 * press
    return p
  }

  private static func sample(_ e: Encounter, _ hero: Bool, _ lag: Float) -> Pose {
    let tick = Float(e.tick) - lag
    let rest = idle(tick)
    if let own = e.shot?.own {
      let h = own - lag
      if own > 500 { return .mix(away, rest, smooth(h, 1000, 1020)) }
      var p = read(burn, h)
      // It has given everything: the shoulders heave, slower and slower.
      let pant = smooth(h, BlastBurnTake.rise + 20, BlastBurnTake.rise + 40), b = sin(h * 0.15)
      p.spine2.x += 0.07 * pant * b
      p.hips.y += 0.02 * pant * b
      p.lArm.z += 0.07 * pant * b
      p.rArm.z -= 0.07 * pant * b
      p.head.x += 0.05 * pant * sin(h * 0.15 - 0.9)
      return p
    }
    guard let b = e.shot else { return rest }
    if (b.side > 0) == hero {
      if b.move == .blazeKick {
        // Plant, pivot on the right foot, then open the tucked left leg
        // from hip to toe. Each leg and sole sampler trails its parent by
        // one tick. Keep the guard counter-rotating.
        let k = BattleBeat.BlazeKick(b, lag: lag)
        let air = k.high
        let extend = k.extensionWeight
        let brace = k.load + k.plant
        var p = Pose.mix(rest, guarding, 0.58 * brace)
        p.hips.y -= 0.13 * brace + 0.055 * air
        p.air = air
        p.root.y -= 0.45 * extend
        p.root.z += 0.08 * air
        p.spine1.y -= 0.31 * air - 0.38 * extend
        p.neck.y -= 0.23 * air - 0.26 * extend
        p.head.x += 0.13 * air
        p.lThigh += V(-1.61 * air + 0.33 * extend, 0, 0.28 * (air - extend))
        p.lLeg.x += 1.88 * air - 1.81 * extend
        p.lSole.x += 0.12 * air + 0.69 * extend
        p.rThigh.x -= 0.19 * air
        p.rLeg.x += 0.55 * air
        p.rSole.x += 0.24 * air
        p.lArm.y += 0.81 * air - 0.94 * extend
        p.rArm.y += 0.42 * air
        p.lFore.y += 0.41 * extend
        p.tail += 0.42 * air
        p.jaw += 0.19 * extend
        return p
      }
      let t = b.performanceAge, h = b.impact - lag
      let wind = smooth(t - lag, 20, 90) * (1 - b.resolve)
      var p = Pose.mix(rest, cocked, wind)
      if b.contact != nil { p = .mix(p, punch, 1 - pow(1 - min(1, max(0, h / 5)), 3)) }
      return .mix(p, rest, smooth(h, 14, 36))
    }
    if b.targetsSelf || b.missed { return rest }
    let h = b.impact - lag
    var p = Pose.mix(rest, struck, h <= 0 ? 0 : 1 - pow(1 - min(1, h / 5), 3))
    p = .mix(p, b.knockout ? spent : rest, smooth(h, 14, b.knockout ? 30 : 37))
    return p
  }

  // MARK: Skeleton

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: V(0, 1, 0)) * Q(angle: a.x, axis: V(1, 0, 0)) * Q(angle: a.z, axis: V(0, 0, 1))
  }
  private static func aim(_ a: V, _ b: V) -> Q {
    let a = normalize(a), b = normalize(b)
    return dot(a, b) < -0.9995 ? Q(angle: .pi, axis: V(1, 0, 0)) : Q(from: a, to: b)
  }

  // shiny/257 has the same bind axes but puts the arms first and splits
  // Waist into coincident Spine1 and Hips. Solve with its own limb lengths.
  // Indexed by J, in the order hips, legs, tail, trunk, left arm, head, right arm.
  private static let shinyIndex = [
    41, 50, 51, 52, 53, 54, 55, 56, 42, 43, 44, 45, 46, 47, 48, 49,
    4, 5, 6, 7, 8, 19, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,
    20, 21, 26, 22, 23, 24, 25, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
  ]
  private static let shinyParentIndex: [Int] = {
    var index = Array(repeating: -1, count: 57)
    for (i, source) in shinyIndex.enumerated() { index[source] = i }
    return index
  }()

  static func palette(_ joints: [RescueJoint], _ id: Int32, _ event: Encounter) -> [simd_float4x4] {
    if joints.count == 57, joints[3].name == "Waist_83", joints[41].name == "Hips_82",
      joints[21].name == "head_neck_upper_32", joints[29].name == "RForeArm_50",
      joints[44].name == "RFoot_64", joints[52].name == "LFoot_79",
      shinyIndex.allSatisfy({ (3..<$0).contains(joints[$0].parent) })
    {
      let bind = shinyIndex.map { i -> RescueJoint in
        let j = joints[i]
        return RescueJoint(name: j.name, parent: shinyParentIndex[j.parent], pivot: j.pivot)
      }
      let solved = solve(bind, id, event)
      var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
      result[3] = solved[J.hips]
      for (i, source) in shinyIndex.enumerated() { result[source] = solved[i] }
      return result
    }
    guard joints.count == J.count, joints[J.head].name == "Head", joints[J.rFore].name == "RForeArm" else {
      return Array(repeating: matrix_identity_float4x4, count: joints.count)
    }
    return solve(joints, id, event)
  }

  private static func solve(_ joints: [RescueJoint], _ id: Int32, _ event: Encounter) -> [M] {
    let hero = id == event.ally.species
    // Hips first, claws last.
    let now = sample(event, hero, 0), one = sample(event, hero, 1), two = sample(event, hero, 2)
    let four = sample(event, hero, 4), eight = sample(event, hero, 8)
    var spin: Float = 0, step: Float = 0
    if let own = event.shot?.own {
      spin = BlastBurnTake.flip(own)
      step = BlastBurnTake.step(own)
    }

    var q = Array(repeating: Q(angle: 0, axis: V(0, 1, 0)), count: J.count), at = [V](repeating: .zero, count: J.count)
    var own = q
    own[J.spine1] = turn(now.spine1); own[J.spine2] = turn(one.spine2)
    own[J.neck] = turn(now.neck); own[J.head] = turn(now.head)
    own[J.jaw] = turn(V(now.jaw, 0, 0))
    own[J.lArm] = turn(one.lArm); own[J.lFore] = turn(two.lFore); own[J.lHand] = turn(four.lHand)
    own[J.rArm] = turn(one.rArm); own[J.rFore] = turn(two.rFore); own[J.rHand] = turn(four.rHand)
    own[J.lThigh] = turn(now.lThigh); own[J.lLeg] = turn(one.lLeg); own[J.lFoot] = turn(two.lSole)
    own[J.rThigh] = turn(now.rThigh); own[J.rLeg] = turn(one.rLeg); own[J.rFoot] = turn(two.rSole)
    own[J.tail] = turn(V(four.tail, 0, 0))
    for (fingers, close, s) in [(J.lFingers, two.fist.x, Float(1)), (J.rFingers, two.fist.y, Float(-1))] {
      for i in fingers { own[i] = turn(V(0, 0, -s * close * ((i - fingers.lowerBound) % 3 == 0 ? 0.55 : 0.75))) }
    }
    // Hair: what the skull did over the last frames, more at the tips, and gravity.
    func skull(_ p: Pose) -> V { p.root + p.spine1 + p.spine2 + p.neck + p.head }
    let s0 = skull(now), s1 = skull(four), s2 = skull(eight)
    let lift = now.hips.y - four.hips.y
    func hair(_ d: V, _ k: Float) -> V {
      V(min(0.7, max(-0.7, d.x * k - 1.6 * lift)), min(0.6, max(-0.6, d.y * k)), min(0.4, max(-0.4, d.z * k)))
    }
    let sway = 0.03 * sin(Float(event.tick) * 0.05)
    let upright = -0.55 * max(-0.4, min(1.1, s0.x))   // hangs down however the head is held
    let level = 0.3 * (1 - now.air)
    for (i, s) in [(J.lHair, Float(1)), (J.rHair, Float(-1))] {
      own[i] = turn(hair(s1 - s0, 0.7) + V(upright * level + sway, 0, s * 0.02))
      own[i + 1] = turn(hair(s2 - s0, 0.6) + V(upright * level + 1.5 * sway, 0, 0))
    }

    let flip = Q(angle: spin, axis: V(1, 0, 0))
    let base = joints[J.hips].pivot + now.hips
    let root = flip * turn(now.root)
    for i in 0..<J.count {
      let p = joints[i]
      if i == J.hips { q[i] = root; at[i] = base; continue }
      // The trunk hinges on the hips although the pack lists it on its own.
      let k = max(0, p.parent)
      at[i] = at[k] + q[k].act(p.pivot - joints[k].pivot)
      q[i] = q[k] * own[i]
      guard i == J.lFoot || i == J.rFoot, now.air < 1 else { continue }

      let thigh = i - 2, leg = i - 1, s: Float = i == J.lFoot ? 1 : -1
      let print = i == J.lFoot ? now.lFoot : now.rFoot, way = i == J.lFoot ? now.lTurn : now.rTurn
      let put = 1 - now.air
      var goal = p.pivot + print + V(0, 0.16 * max(0, s * step), 0)
      // On the ball of the foot the ankle rises.
      goal.y += 0.26 * sin(way.x)
      goal = at[i] + (goal - at[i]) * put
      let a = at[thigh], upper = joints[leg].pivot - joints[thigh].pivot, lower = p.pivot - joints[leg].pivot
      let u = length(upper), l = length(lower)
      var d = goal - a
      let far = min(u + l - 0.004, max(abs(u - l) + 0.02, length(d)))
      d = normalize(d)
      goal = a + d * far
      var knee = at[leg] - a
      knee = knee * now.air + (root.act(V(0, 0, 0.3)) + V(s * 0.35, 0, 0.8)) * put
      knee = normalize(knee - d * dot(knee, d))
      let c = (u * u + far * far - l * l) / (2 * u * far)
      at[leg] = a + d * (u * c) + knee * (u * max(0, 1 - c * c).squareRoot())
      q[thigh] = aim(root.act(upper), at[leg] - a) * root
      q[leg] = aim(q[thigh].act(lower), goal - at[leg]) * q[thigh]
      at[i] = goal
      q[i] = simd_slerp(q[i], turn(way), put)
    }
    return (0..<J.count).map { i in
      var m = M(q[i])
      m.columns.3 = SIMD4(at[i] - q[i].act(joints[i].pivot), 1)
      return m
    }
  }
}
