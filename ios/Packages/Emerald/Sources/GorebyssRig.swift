import simd

// National 368 is Emerald 375, bound by skin368.mjs. She never touches the
// floor: she hangs in the air as if it were water, sinking a little between
// strokes and lifted by each one. A stroke is a single bend that is born
// behind the gills and runs down to the tail fan. A pose is the bend at each
// link, laid out from the skull, so the body can whip but never stretch, and
// it is balanced on its own weight: throw the tail and the head answers.
// The plume, breast fin and tail fan trail behind where she was a moment ago.
enum GorebyssRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  // --- Constant for constant with skin368.mjs.
  private static let count = 22, links = 21, link: Float = 0.13, lean: Float = -0.10
  private static let rest: [Float] = [
    0.13, 0.17, 0.20, 0.22, 0.22, 0.22, 0.20, 0.16, 0.09, 0.00, -0.10,
    -0.20, -0.28, -0.33, -0.35, -0.36, -0.36, -0.36, -0.36, -0.35, -0.32,
  ]
  // ---
  private static let hover: Float = 0.17
  private static let snout = V(0, -0.055, 0.808)   // tip, from vertebra 0
  private static let girth: [Float] = [
    0.26, 0.25, 0.24, 0.22, 0.19, 0.17, 0.155, 0.145, 0.135, 0.13, 0.12,
    0.115, 0.11, 0.10, 0.095, 0.09, 0.085, 0.08, 0.07, 0.06, 0.05, 0.04,
  ]

  // Bend per link on the way back from the skull, + is down. Seven keys.
  private static func shape(_ k: [Float]) -> [Float] {
    (0..<links).map { i in
      let u = Float(i) * 6 / Float(links - 1), a = min(5, Int(u)), f = u - Float(a)
      return k[a] + (k[a + 1] - k[a]) * f
    }
  }
  private static let arrow = shape([0.015, 0.01, 0, -0.01, -0.015, -0.02, -0.03])
  // Neck folded right back with the tail still behind it: a loaded spring.
  private static let spring = shape([0.22, 0.26, 0.27, 0.02, -0.34, -0.46, -0.36])
  // Snout low and level, tail arched up and over behind.
  private static let brace = shape([-0.06, -0.13, -0.14, -0.05, 0.10, 0.20, 0.22])
  // Hung straight down under the skull.
  private static let pillar = shape([0.24, 0.25, 0.15, 0.00, -0.02, -0.14, -0.26])
  // Snout to tail fan.
  private static let hoop = shape([0.25, 0.28, 0.30, 0.32, 0.33, 0.34, 0.34])
  // Tail thrown up past the back of the skull.
  private static let sting = shape([-0.10, -0.20, -0.27, -0.32, -0.34, -0.30, -0.10])
  private static let limp = shape([0.02, 0.04, -0.03, -0.05, 0.03, 0.08, 0.06])

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  private static func ring(_ t: Float, _ span: Float, _ rate: Float = 0.5) -> Float {
    guard t > 0, t < span else { return 0 }
    let left = 1 - t / span
    return sin(t * rate) * left * left
  }
  private static func bent(_ q: Q, _ share: Float, most: Float) -> Q {
    let r = q.real < 0 ? Q(vector: -q.vector) : q
    let s = length(r.imag)
    guard s > 1e-5 else { return Q(angle: 0, axis: y) }
    let a = 2 * atan2(s, r.real) * share
    return Q(angle: most * tanh(a / most), axis: r.imag / s)
  }

  private struct Swimmer {
    let near: Float                    // local X toward the camera
    var arch = rest                    // bend at each link, down
    var sway = [Float](repeating: 0, count: links)  // and toward the camera
    var wring: Float = 0               // roll gained per link
    var shift = V.zero                 // of her weight, in her own lane
    var facing: Float = 0, dip: Float = 0, bank: Float = 0  // the whole animal
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0   // skull on the neck
    var plume: Float = 0, plumeSide: Float = 0   // raised, leaned to camera
    var keel: Float = 0                // breast fin, swung forward
    var shells = SIMD2<Float>(repeating: 0.12)   // left, right: opened
    var row = SIMD2<Float>.zero        // swept up
    var fan: Float = 0, fold: Float = 0  // tail fan: swung to camera, cupped
    var aim = SIMD4<Float>.zero        // snout tip held at xyz, by w
    var swat = SIMD4<Float>.zero       // tail fan held at xyz, by w
    var own: Float = 0                 // 1 replaces the shared footwork
    var float: Float = 0               // 1 follows the shared height
    var sink = false                   // may go through the floor

    init(_ near: Float) {
      self.near = near
      // Never quite in one plane: the tail curls round on the near side.
      for i in 0..<links {
        let n = Float(i)
        sway[i] = -0.030 * (1 - smooth(n, 3, 9)) + 0.085 * smooth(n, 8, 15)
      }
    }

    // Each link asks for its own weight, so a change can run down the body.
    mutating func bend(_ to: [Float], _ weight: (Float) -> Float) {
      for i in 0..<links { arch[i] += (to[i] - arch[i]) * weight(Float(i)) }
    }
    mutating func bend(_ to: [Float], _ weight: Float) { bend(to) { _ in weight } }
    mutating func flatten(_ weight: Float) { for i in 0..<links { sway[i] *= 1 - weight } }

    // One stroke. The bend runs back, and a counter-bend straightens the
    // body behind it. What it pushes against lifts her.
    mutating func stroke(_ t: Float, _ s: Float, _ w: Float, pace: Float = 2.1) {
      guard t > 0, t < 150, w != 0 else { return }
      for i in 0..<links {
        let n = Float(i), a = t - n * pace
        guard a > 0, a < 46 else { continue }
        let reach = 0.35 + 0.65 * smooth(n, 2, 14)
        sway[i] += s * w * 0.150 * reach * (pulse(a, 0, 11, 13, 26) - 0.85 * pulse(a, 13, 26, 29, 46))
      }
      let push = pulse(t, 14, 44, 52, 148)
      shift.y += 0.055 * w * push
      shift.z += 0.030 * w * pulse(t, 14, 40, 48, 120)
      bank += 0.055 * near * s * w * pulse(t, 6, 22, 28, 60)
      dip -= 0.030 * w * push
      fold += 0.35 * s * w * pulse(t, 40, 52, 56, 80)
    }
    // A kink knocked into the spine at one end or the other.
    mutating func shock(_ t: Float, _ w: Float, side: Float = 0, pace: Float = 0.8, up: Bool = false) {
      guard t > 0, t < 60, w != 0 else { return }
      for i in 0..<links {
        let a = t - Float(up ? links - 1 - i : i) * pace
        let k = pulse(a, 0, 3, 4, 11) - 0.9 * pulse(a, 5, 11, 12, 22)
        arch[i] += w * 0.10 * k
        sway[i] += side * 0.16 * k
      }
    }
    // Shell fins sculling: quick down, slow up, not quite together.
    mutating func scull(_ t: Float, _ w: Float) {
      guard t > 0, t < 44 else { return }
      for i in 0..<2 {
        let a = t - 3.5 * Float(i)
        shells[i] += w * (0.55 * pulse(a, 0, 6, 9, 17) + 0.40 * pulse(a, 17, 23, 26, 38))
        row[i] += w * (0.50 * pulse(a, 0, 7, 8, 13) - 0.45 * pulse(a, 9, 13, 15, 24)
          + 0.32 * pulse(a, 17, 23, 25, 30) - 0.26 * pulse(a, 26, 30, 32, 40))
      }
    }

    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(tick % 780)
      // She swims in place, and only as often as she has to. The gaps are
      // uneven because she lets herself sink a different way each time.
      for (at, s, k) in [(Float(4), Float(1), Float(0.9)), (74, -1, 1.0), (176, 1, 1.15), (232, -1, 0.7),
                         (404, -1, 1.1), (470, 1, 0.8), (612, 1, 1.0), (628, -1, 0.9)] {
        stroke(t - at, s, k * w)
      }
      for (at, k) in [(Float(38), Float(0.8)), (128, 1), (262, 0.7), (438, 0.9), (560, 1), (690, 0.8)] { scull(t - at, k * w) }

      // Looks the other one over, first past one eye and then the other.
      let one = pulse(t, 96, 132, 172, 214), two = pulse(t, 196, 236, 268, 312)
      yaw += near * w * (0.20 * one - 0.26 * two)
      roll += near * w * (0.06 * one - 0.13 * two)
      pitch += w * (0.05 * one - 0.07 * two)

      // Turns to admire her own tail. It is brought round to be admired,
      // opened, and shivered twice.
      let vain = pulse(t, 296, 346, 414, 462)
      for i in 0..<links {
        let n = Float(i)
        sway[i] += w * vain * 0.060 * smooth(n, 5, 13)
        arch[i] -= w * vain * 0.055 * smooth(n, 11, 17)
      }
      yaw += near * w * 0.50 * vain
      pitch += w * 0.17 * vain
      roll += near * w * 0.12 * vain
      plume -= w * 0.18 * vain
      fan += w * (0.30 * vain + 0.34 * ring(t - 364, 26, 0.72) + 0.26 * ring(t - 394, 22, 0.8))
      fold -= w * 0.30 * vain

      // A toss of the head to put the plume straight.
      pitch += w * (0.13 * pulse(t, 500, 518, 522, 532) - 0.24 * pulse(t, 520, 530, 534, 556))
      yaw -= near * w * 0.16 * pulse(t, 520, 532, 536, 560)
      plume += w * (0.42 * pulse(t, 524, 536, 540, 580) + 0.12 * ring(t - 540, 50, 0.3))
      keel += w * 0.25 * pulse(t, 524, 540, 548, 590)

      // Folds herself up small, then lets the whole length go again.
      let gather = pulse(t, 642, 688, 704, 748)
      bend(spring) { n in 0.24 * w * pulse(t - n * 0.7, 640, 680, 694, 734) }
      shift.y += w * 0.05 * gather
      shells += SIMD2(repeating: 0.30 * w * gather)
    }

    // The ball lets go of a hoop, still spinning, and it opens into her.
    mutating func emerge(_ t: Float, _ land: Float) {
      let a = t - land
      let curled = 1 - smooth(a, -3, 24)
      bend(hoop) { n in 1 - smooth(a - 0.45 * (21 - n), -5, 15) }
      flatten(curled)
      dip -= 2 * .pi * (1 - smooth(a, -26, 18)) - 0.12 * pulse(a, 14, 24, 30, 48)
      shift.y += 0.42 * (1 - smooth(a, -16, 14)) - 0.10 * pulse(a, 4, 14, 17, 36)
      shells += SIMD2(repeating: 0.95 * pulse(a, 8, 20, 28, 48) - 0.1 * curled)
      row += SIMD2(repeating: 0.5 * pulse(a, 8, 17, 21, 34))
      plume += 0.38 * pulse(a, 12, 24, 30, 54) - 0.25 * curled
      keel -= 0.4 * curled
      fold += 0.5 * ring(a - 16, 32, 0.4)
      stroke(a - 6, near, 1.1, pace: 1.6)
    }

    enum Blow { case lance, sip, lash, fall }
    mutating func strike(_ b: BattleBeat, _ blow: Blow, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let quick = b.move == .bite || b.move == .headbutt || b.move == .facade || b.move == .poisonSting || b.move == .peck
      let drive: Float = quick || blow == .lash ? 5 : 4
      let c = b.missed ? 0 : b.contact ?? 0
      let hit = b.missed ? 0 : smooth(c, 0, drive)
      let ready = w * (1 - hit)
      let set = quick ? smooth(t, 6, 36) : smooth(t, 16, 72)
      let go = quick ? smooth(t, 42, 70) : smooth(t, 92, 148)
      let wind = set * (1 - go) * ready, creep = go * ready
      let after = h - drive
      let hold: Float = blow == .sip ? 13 : blow == .lash ? 2 : 3
      let stay = hit * (1 - smooth(after, hold, hold + 23))
      own = max(own, w)

      if blow == .lash {
        // Turns her back, tail cocked, and brings the fan round flat like a
        // slap. The turn carries on until she faces front again.
        let turnTo: Float = 2 * .pi
        let cock = max(wind, creep)
        facing += near * (0.95 * creep - 0.60 * wind)
        facing += near * (hit * (.pi - 0.28) + (turnTo - .pi + 0.28) * hit * smooth(after, 1, 25))
        if hit >= 1 && after >= 25 { facing -= near * turnTo }
        bend(spring) { n in 0.55 * cock * (1 - smooth(n, 10, 18)) }
        bend(arrow) { n in hit * (1 - smooth(after, 4 + 0.4 * n, 27)) }
        for i in 0..<links {
          let n = Float(i)
          sway[i] += 0.10 * cock * smooth(n, 5, 12) - 0.045 * hit * pulse(after + 0.3 * n, -4, 2, 6, 24)
        }
        shift.z += -0.14 * wind + 0.62 * creep
        shift.y += 0.10 * cock
        swat = SIMD4(near * 0.02, 0.74, 2.02, hit * (1 - smooth(after, 0, 14)))
        shift.z += 0.30 * hit * pulse(after, 0, 10, 12, 27)
        bank -= near * 0.30 * hit * pulse(after, -3, 1, 6, 24)
        fan += 0.7 * hit * (1 - smooth(after, -2, 0)) - 0.8 * hit * pulse(after, -1, 1, 3, 12)
        fold += 0.7 * hit * pulse(after, -1, 1, 5, 16)
        yaw += near * 0.55 * creep + near * 0.30 * hit * (1 - smooth(after, 0, 18))
        shells += SIMD2(repeating: 0.6 * cock + 0.4 * stay)
        plume += 0.3 * cock
        keel -= 1.3 * stay + 0.5 * creep
        stroke(t - (quick ? 34 : 88), near, ready, pace: 1.4)
      } else {
        // Waiting: neck folded right back, snout never off its mark. Then
        // the fold goes out of her and all of it arrives behind the point.
        let high: Float = blow == .fall ? 1 : 0
        bend(spring) { n in max(0.95 * wind, 0.78 * creep) * (1 - 0.55 * high * go) * (1 - 0.3 * smooth(n, 14, 20)) }
        flatten(0.75 * max(wind, creep, stay))
        bend(arrow) { n in (b.missed ? 0 : 1) * smooth(c, 0.05 * n, drive + 0.06 * n) * (1 - smooth(after, hold + 3 + 0.35 * n, hold + 24)) }
        shift.z += -0.26 * wind + 0.34 * creep
        shift.y += 0.05 * wind + 0.02 * creep
        dip += -0.06 * wind + 0.05 * creep
        // Two hard strokes close the distance; the last one is held.
        stroke(t - (quick ? 34 : 86), 1, 1.1 * ready, pace: 1.3)
        stroke(t - (quick ? 58 : 116), -1, 1.2 * ready, pace: 1.3)
        shift.x += near * 0.10 * wind
        yaw += near * 0.10 * wind
        plume += -0.42 * max(creep, stay) + 0.22 * wind
        keel -= 0.55 * max(creep, stay)
        shells += SIMD2(repeating: 0.55 * wind - 0.16 * max(creep, stay))
        fold += 0.10 * sin(t * 1.3) * creep * smooth(t, 150, 190)
        aim = SIMD4(0, 0.80, 2.14, hit * (1 - smooth(after, hold, hold + 20)))

        // The body runs up behind the point it has stuck, then backs out.
        shock(after + 2, 0.9 * hit * (blow == .sip ? 0.6 : 1), pace: 0.7)
        shift.y += 0.12 * hit * pulse(after, hold + 3, hold + 12, hold + 15, hold + 29)
        dip -= 0.24 * hit * pulse(after, hold, hold + 8, hold + 11, hold + 26)
        shells += SIMD2(repeating: 0.95 * hit * pulse(after, hold - 1, hold + 5, hold + 10, hold + 24))
        row += SIMD2(repeating: hit * (0.6 * pulse(after, hold - 1, hold + 4, hold + 5, hold + 11) - 0.5 * pulse(after, hold + 5, hold + 11, hold + 13, hold + 23)))
        keel += 0.5 * hit * pulse(after, hold + 2, hold + 9, hold + 12, hold + 28)

        if blow == .sip {
          // Three swallows. Each draws her a little further on.
          for k in 0..<3 {
            let g = after - 1 - 4.2 * Float(k)
            shock(g, 0.55 * hit, pace: 0.55)
            aim.z += 0.055 * hit * pulse(g, 0, 1.6, 2, 4.2)
            plume += 0.16 * hit * pulse(g, 0, 2, 2.4, 5)
          }
          roll += near * 0.20 * hit * pulse(after, 0, 4, 9, 16)
        }
        if blow == .fall {
          // Swims straight up the water, hangs over the top, and drops.
          let climb = smooth(t, 58, 128) * ready, tip = smooth(t, 128, 172) * ready
          dip += -1.15 * climb * (1 - tip) + 0.42 * tip
          shift.y += 0.46 * climb + 0.05 * sin(t * 0.10) * climb
          shift.z -= 0.28 * climb
          bend(arrow) { n in 0.55 * climb * (1 - tip) }
          wring += near * 0.035 * climb * (1 - tip)
          stroke(t - 70, 1, 1.2 * ready, pace: 1.2)
          stroke(t - 92, -1, 1.2 * ready, pace: 1.2)
          dip += 0.62 * hit * (1 - smooth(after, 1, 14))
          shift.y += 0.50 * hit * (1 - smooth(after, 0, 22))
        }
      }

      if b.missed {
        // Clean through the place it was, and a banked turn to come back.
        let a = b.age, gone = pulse(a, 62, 84, 92, 136)
        bend(arrow) { n in 0.92 * pulse(a - 0.4 * n, 60, 78, 92, 130) }
        shift.z += 0.62 * gone
        shift.y += 0.14 * pulse(a, 78, 96, 104, 138)
        bank += near * 0.75 * pulse(a, 78, 98, 106, 136)
        yaw += near * 0.34 * pulse(a, 86, 102, 110, 138)
        dip -= 0.22 * pulse(a, 84, 100, 108, 138)
        shells += SIMD2(near > 0 ? 0.9 : 0.2, near > 0 ? 0.2 : 0.9) * pulse(a, 80, 94, 106, 134)
        stroke(a - 88, -1, 1, pace: 1.2)
        plume -= 0.3 * gone
      }
    }

    // Water leaves by the snout and wants to push the rest of her backwards,
    // so she brings the tail over and leans the whole length into it.
    mutating func jet(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 3, 13))
      let sip = pulse(t, 3, 30, 40, 52) * hold
      let pour = smooth(t, 43, 54) * hold
      let last = pulse(h, 0, 3, 6, 16) * w
      bend(spring) { n in 0.55 * sip * (1 - smooth(n, 8, 18)) }
      bend(brace) { n in smooth(t - 0.6 * n, 38, 56) * w * (1 - smooth(h, 8 + 0.3 * n, 34)) }
      flatten(0.6 * pour)
      let on = smooth(t, 14, 46) * w * (1 - smooth(h, 8, 28))
      // The effect draws its water from this point, whatever the recoil.
      own = max(own, on)
      aim = SIMD4(0, 0.452 + 0.05 * sip, 0.640 - 0.10 * sip - 0.035 * last, on)
      dip += -0.20 * sip + 0.03 * pour - 0.10 * last
      pitch += 0.08 * pour - 0.10 * sip
      // She rides it: the surge comes back up the spine and is damped out.
      if t > 46 && h < 4 {
        for k in 0..<9 { shock(t - 46 - 24 * Float(k), 0.42 * pour, side: 0.16 * (k & 1 == 0 ? 1 : -1), pace: 0.9) }
        for k in 0..<3 { stroke(t - 50 - 74 * Float(k), k & 1 == 0 ? 1 : -1, 0.65 * pour, pace: 1.5) }
      }
      roll += 0.012 * sin(t * 1.31) * pour
      plume += 0.40 * sip - 0.34 * pour - 0.20 * last
      keel += 0.30 * sip - 1.25 * smooth(t, 43, 54) * w * (1 - smooth(h, 14, 30))
      shells += SIMD2(repeating: 0.75 * sip + 0.95 * pour + 0.2 * last)
      row += SIMD2(repeating: 0.35 * sip - 0.25 * pour + 0.06 * sin(t * 0.9) * pour)
      fan += 0.20 * ring(t - 48, 60, 0.35) * w
      fold += 0.35 * pour
      shift.y += 0.14 * pulse(h, 12, 21, 24, 38) * w
      stroke(h - 6, -1, w, pace: 1.1)
    }

    // Sea, sky and weather are danced up: once round on her own axis with
    // the body wound under her, held at the top, and let fall.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = (b.status ? 1 - smooth(t, 150, 205) : 1 - smooth(h, 0, 8)) * w
      let low = pulse(t, 2, 26, 34, 54) * hold, up = smooth(t, 34, 80) * hold
      let crash = b.status ? 0 : pulse(h, 0, 5, 9, 28) * w
      own = max(own, w)
      bend(spring) { n in 0.75 * low }
      bend(pillar) { n in 0.72 * smooth(t - 0.9 * n, 32, 66) * hold }
      facing += near * 2 * .pi * (t < 130 && b.contact == nil ? smooth(t, 34, 112) : 0)
      let wound = pulse(t, 36, 62, 86, 124) * hold
      wring += near * 0.085 * wound
      for i in 0..<links {
        let n = Float(i)
        // The bend walks round her, so from the front she reads as a spiral.
        sway[i] += up * 0.085 * sin(0.62 * n - 0.082 * (t - 40)) * smooth(n, 2, 8)
      }
      shift.y += -0.10 * low + 0.24 * up + 0.05 * pulse(t, 96, 118, 124, 150) * hold
      dip += 0.16 * low - 0.34 * up
      pitch += 0.14 * low - 0.16 * up
      plume += -0.30 * low + 0.62 * up - 0.3 * crash
      keel += 0.55 * up
      shells += SIMD2(repeating: 1.05 * up - 0.1 * low)
      for k in 0..<5 { scull(t - 82 - 33 * Float(k), 0.55 * hold) }
      fold -= 0.4 * up
      fan += 0.3 * wound
      if crash > 0 {
        bend(arrow) { n in 0.85 * smooth(h - 0.35 * n, 0, 7) * w * (1 - smooth(h, 14, 35)) }
        dip += 0.55 * crash
        shift.z += 0.34 * crash
        shift.y -= 0.06 * crash
        shells += SIMD2(repeating: 0.4 * crash)
        fold += 0.6 * crash
      }
      stroke(h - 12, 1, w, pace: 1.2)
    }

    // The head does not move at all. Everything else does, slowly.
    mutating func entrance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let inward = b.targetsSelf
      let end: Float = b.status ? 158 : 214
      let on = pulse(t, 8, 48, end, end + 42) * (b.status ? 1 : 1 - smooth(h, 4, 26)) * w
      own = max(own, on)
      bend(pillar) { n in 0.55 * pulse(t - n * 0.7, 6, 44, end, end + 38) * w * (b.status ? 1 : 1 - smooth(h, 6, 30)) }
      let a = (t - 30) * 0.058
      for i in 0..<links {
        let n = Float(i), k = on * smooth(n, 1, 9)
        sway[i] += k * 0.120 * sin(a - 0.27 * n)
        arch[i] += k * 0.075 * cos(a - 0.27 * n + 0.6)
      }
      aim = SIMD4(0, 1.16, inward ? 0.98 : 1.12, 0.9 * on)
      dip += (inward ? 0.36 : 0.10) * on
      plume += (inward ? 0.45 : 0.72) * on
      plumeSide += 0.42 * sin(a * 2 + 0.6) * on
      keel += 0.20 * on
      shells += SIMD2(0.45 + 0.30 * sin(a), 0.45 - 0.30 * sin(a)) * on
      fan += 0.32 * sin(a - 5.6) * on
      // Then the look, and it goes across.
      let send = b.status ? pulse(t, end - 34, end - 24, end - 18, end - 4) * w : pulse(h, 0, 4, 9, 24) * w
      dip += 0.16 * send
      aim.z += 0.16 * send
      plume -= 0.55 * send
      shells += SIMD2(repeating: 0.7 * send)
      fold += 0.4 * send
      shock(b.status ? t - end + 30 : h - 2, 0.55 * w, pace: 0.9)
    }

    // A display: everything she has, opened at once, and held out at you.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let cry = b.move != .leer && b.move != .block && b.move != .taunt
      let draw = pulse(t, 4, 38, 52, 70) * w, out = pulse(t, 56, 74, 150, 196) * w
      own = max(own, w)
      bend(spring) { n in 0.85 * draw }
      bend(sting) { n in 0.42 * pulse(t - 0.8 * (20 - n), 48, 72, 142, 186) * w * smooth(n, 5, 13) }
      shift.z += -0.18 * draw + 0.24 * out
      shift.y += 0.08 * out
      dip += -0.10 * draw + 0.10 * out
      plume += -0.25 * draw + 0.70 * out
      keel += 0.55 * out
      shells += SIMD2(repeating: 1.10 * out - 0.12 * draw)
      fold -= 0.45 * out
      if cry {
        let gap: Float = b.move == .growl || b.move == .roar || b.move == .howl ? 34 : 17
        let k = max(0, t - 62).truncatingRemainder(dividingBy: gap)
        let bark = t > 62 ? pulse(k, 0, 3, 6, gap - 2) * out : 0
        pitch -= 0.13 * bark
        shift.z += 0.06 * bark
        shells -= SIMD2(repeating: 0.55 * bark)
        plume += 0.12 * bark
        fan += 0.22 * sin(t * 1.35) * out
        yaw += 0.025 * sin(t * 1.9) * out
      } else {
        // Slides past, side on, so the eye never leaves you.
        let slide = pulse(t, 72, 104, 128, 160) * w
        facing -= near * 0.62 * slide
        yaw += near * 0.38 * slide
        roll += near * 0.22 * slide
        shift.x += near * 0.10 * slide
        fan += 0.30 * ring(t - 104, 34, 0.6) * w
        stroke(t - 70, 1, 0.9 * w)
      }
    }

    mutating func guarded(_ b: BattleBeat, sleep: Bool, _ w: Float) {
      let t = b.age
      let end: Float = sleep ? 162 : 150
      own = max(own, w * pulse(t, 0, 20, end + 20, end + 45))
      if sleep {
        // Sinks turning, lays herself round in a ring and puts her chin on
        // her own tail.
        let down = pulse(t, 14, 76, end, end + 40) * w
        for i in 0..<links {
          let n = Float(i), k = pulse(t - 0.5 * (20 - n), 12, 62, end - 8, end + 32) * w
          arch[i] += (0.055 * (1 - smooth(n, 0, 6)) - 0.012 * smooth(n, 6, 12) - arch[i]) * k
          sway[i] += (-0.235 - 0.085 * smooth(n, 2, 12) - sway[i]) * k
        }
        facing += near * 0.42 * down
        shift.y -= 0.62 * down
        dip += 0.10 * down
        yaw -= near * 0.30 * down
        roll -= near * 0.10 * down
        plume -= 0.42 * down
        keel -= 1.45 * down
        shells -= SIMD2(repeating: 0.10 * down)
        let breath = pulse(t, 78, 100, 104, 124) + pulse(t, 122, 144, 147, 166)
        shift.y += 0.030 * breath * down
        plume += 0.10 * breath * down
        shells += SIMD2(repeating: 0.24 * breath * down)
        fan += 0.18 * ring(t - 112, 30, 0.45) * w   // a dream
        stroke(t - end, 1, 1.1 * w, pace: 1.5)
        shells += SIMD2(repeating: 0.8 * pulse(t, end + 6, end + 18, end + 24, end + 44) * w)
      } else {
        // A closed hoop, snout tucked behind the tail fan, turning.
        let tuck = pulse(t, 8, 30, end, end + 34) * w, ping = t - 88
        bend(hoop) { n in pulse(t - 0.4 * n, 6, 26, end - 6, end + 26) * w }
        flatten(tuck)
        dip -= 0.55 * tuck - 0.16 * sin(max(0, t - 30) * 0.045) * tuck
        facing -= near * 0.85 * tuck
        shift.y += 0.14 * tuck
        yaw += near * 0.12 * tuck
        shells += SIMD2(repeating: 0.75 * tuck + 0.5 * pulse(ping, 0, 3, 6, 20) * w)
        plume -= 0.25 * tuck
        fold += 0.6 * pulse(ping, 0, 3, 5, 18) * w - 0.35 * tuck
        shift.z -= 0.13 * pulse(ping, 0, 4, 6, 26) * w
        shift.y += 0.03 * ring(ping, 30) * w
        shock(ping, 0.5 * w)
        stroke(t - end - 4, -1, w, pace: 1.3)
      }
    }

    // Brings the tail right over and slaps the ground with the flat of it.
    mutating func pound(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact, blow: Float = 4
      let up = smooth(t, 14, 66) * w * (1 - smooth(h, 0, blow))
      let thud = pulse(h, blow - 1, blow, blow + 2, blow + 11) * w
      own = max(own, w)
      bend(sting) { n in smooth(t - 0.8 * (20 - n), 6, 54) * w * (1 - smooth(h, 0, blow)) }
      for i in 0..<links {
        let n = Float(i)
        arch[i] += pulse(h, 1, blow, blow + 5, 32) * w * 0.10 * smooth(n, 8, 15) - 0.018 * sin(t * 0.21) * up
      }
      shift.y += 0.22 * up - 0.10 * thud + 0.10 * pulse(h, blow + 4, blow + 11, blow + 14, 36) * w
      dip += 0.24 * up - 0.12 * thud
      shock(h - blow, 1.0 * w, pace: 0.6, up: true)
      swat = SIMD4(0, 0.20, -0.75, 0.9 * pulse(h, 1, blow, blow + 2, blow + 13) * w)
      fan += 0.25 * sin(t * 0.33) * up
      fold += 0.8 * thud
      plume += 0.4 * up - 0.5 * thud
      shells += SIMD2(repeating: 0.55 * up + 0.8 * thud)
      stroke(h - blow - 8, 1, w, pace: 1.1)
    }

    // Dive follows the shared path under the floor and comes back snout first.
    mutating func submerge(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      float = 1
      sink = t > 20 && h < 30
      let over = pulse(t, 18, 42, 236, 256) * w * (1 - smooth(h, 0, 3))
      let burst = smooth(h, 0, 6) * (1 - smooth(h, 14, 32)) * w
      bend(spring) { n in 0.8 * pulse(t, 2, 16, 20, 32) * w }
      bend(arrow) { n in 0.85 * over * smooth(t - 0.7 * n, 16, 38) }
      bend(arrow) { n in 0.75 * smooth(h - 0.3 * n, 0, 6) * (1 - smooth(h, 14 + 0.3 * n, 34)) * w }
      flatten(0.6 * max(over, burst))
      dip += 1.00 * over - 0.95 * burst
      wring += near * 0.03 * max(over, burst)
      for k in 0..<4 { stroke(t - 40 - 60 * Float(k), k & 1 == 0 ? 1 : -1, 0.9 * over, pace: 1.2) }
      plume -= 0.35 * max(over, burst)
      keel -= 0.7 * max(over, burst)
      shells += SIMD2(repeating: 0.95 * pulse(h, 8, 16, 22, 36) * w)
      stroke(h - 14, 1, w, pace: 1.0)
    }

    mutating func suffer(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // One flick and the S goes flat out sideways round it.
        let duck = pulse(t, 46, 64, 86, 126)
        bank -= near * 0.95 * duck
        shift += V(near * 0.16, 0.12, -0.10) * duck
        yaw += near * 0.30 * duck
        shells += SIMD2(repeating: 0.6 * duck)
        plume -= 0.25 * duck
        stroke(t - 48, 1, 1.2, pace: 1.1)
        stroke(t - 92, -1, 0.9, pace: 1.4)
        scull(t - 98, 1)
        own = max(own, 0.6 * duck)
        return
      }
      let guardUp = smooth(b.performanceAge, 60, 96) * w * (1 - smooth(h, 0, 3))
      let press = b.pressure * w * (1 - smooth(h, 0, 4))
      bend(spring) { n in 0.42 * guardUp }
      shift.z -= 0.10 * guardUp + 0.16 * press
      dip -= 0.05 * guardUp + 0.22 * press
      plume -= 0.30 * guardUp + 0.35 * press
      keel -= 0.5 * press
      shells += SIMD2(repeating: 0.30 * guardUp + 0.5 * press)
      if press > 0.05 {
        for i in 0..<links { arch[i] += 0.03 * press * sin(t * 0.62 - Float(i) * 0.7) }
      }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      // Struck at one end with nothing under her: she is turned over by it.
      // The kink goes down the spine and the fan cracks at the end of it.
      let a = h - late
      let jolt = pulse(a, 0, 3, 5, 15), reel = pulse(a, 3, 11, 14, 31)
      let calm: Float = b.knockout ? 1 - smooth(a, 14, 30) : 1
      shock(a, 1.3, side: 0.7, pace: 0.65)
      shift += V(-near * 0.10, 0.10, -0.24) * reel * calm
      dip -= (0.34 * jolt + 0.36 * reel) * calm
      yaw += near * (0.50 * jolt - 0.18 * reel) * calm
      roll += near * 0.34 * jolt
      bank += near * 0.52 * reel * calm
      fan -= 0.8 * pulse(a, 12, 17, 18, 30)
      fold += 0.8 * pulse(a, 13, 17, 19, 32)
      plume -= 0.40 * jolt - 0.30 * pulse(a, 8, 16, 20, 36)
      keel += 0.8 * pulse(a, 1, 6, 10, 28)
      shells += SIMD2(near > 0 ? 1.0 : 0.6, near > 0 ? 0.6 : 1.0) * pulse(a, 1, 5, 14, 32)
      if b.knockout { faint(a) } else {
        stroke(a - 12, -1, 1.1, pace: 1.0)
        scull(a - 14, 0.9)
      }
    }

    // The strokes stop. She goes over on her side and comes down like a
    // ribbon, neck first, the tail still drifting after it has landed.
    mutating func faint(_ h: Float) {
      own = max(own, smooth(h, 4, 20))
      let over = smooth(h, 9, 31), fall = smooth(h, 14, 36)
      let down = fall * fall
      bend(limp) { n in smooth(h, 10 + 0.55 * n, 26 + 0.7 * n) }
      for i in 0..<links {
        let n = Float(i)
        let k = smooth(h, 12 + 0.5 * n, 30 + 0.6 * n)
        // On her side now, so this lies along the ground.
        arch[i] += k * 0.12 * sin(0.50 * n + 0.6)
        // Head end thick, tail end thin: ease the tail down to the floor,
        // but let it hang in the air a moment first.
        let late = pulse(h, 18, 28, 32 + 0.4 * n, 44 + 0.6 * n) * smooth(n, 9, 18)
        sway[i] += (-0.012 * smooth(n, 2, 5) + 0.012 * smooth(n, 14, 18) + 0.075 * late - sway[i]) * k
      }
      bank += (near * (.pi / 2 - 0.03) - bank) * over
      dip += (0.02 - dip) * over
      facing += near * 0.34 * over
      yaw += (0 - yaw) * over
      roll += (0 - roll) * over
      shift += (V(near * 0.05, -1.25, -0.04) - shift) * down
      shift.y += 0.07 * arc(h, 36, 46) + 0.02 * arc(h, 46, 52)
      plume += (0.20 + 0.25 * pulse(h, 26, 36, 38, 56) - plume) * over
      plumeSide += (-0.18 * smooth(h, 36, 50) - plumeSide) * over
      keel += (-1.3 - keel) * over
      shells += (SIMD2(repeating: 0.02) - shells) * smooth(h, 30, 46)
      fan += (0.22 * pulse(h, 30, 40, 44, 62) - 0.04 - fan) * over
      fold += (0.10 * smooth(h, 40, 58) - fold) * over
    }

    // Straight up into a loop, snout to tail, out of it into a curtsey with
    // the fan brought round beside her face.
    mutating func triumph(_ t: Float) {
      let load = pulse(t, 0, 9, 12, 21), show = pulse(t, 46, 60, 74, 91)
      let loop = pulse(t, 13, 22, 36, 48)
      bend(spring) { n in 0.9 * load }
      bend(hoop) { n in 0.88 * pulse(t - 0.25 * n, 12, 21, 32, 44) }
      flatten(loop)
      dip -= 2 * .pi * (t < 48 ? smooth(t, 13, 46) : 0)
      shift.y += -0.10 * load + 0.30 * arc(t, 12, 47)
      shells += SIMD2(repeating: 0.4 * load + 1.0 * show)
      row += SIMD2(repeating: 0.35 * show)
      plume += 0.40 * show - 0.3 * load
      keel += 0.45 * show
      dip += 0.30 * pulse(t, 54, 64, 68, 84)
      pitch += 0.20 * pulse(t, 54, 64, 68, 84)
      yaw += near * 0.38 * show
      roll += near * 0.15 * show
      for i in 0..<links {
        let n = Float(i)
        sway[i] += show * 0.075 * smooth(n, 6, 13)
        arch[i] -= show * 0.070 * smooth(n, 10, 16)
      }
      fan += 0.45 * ring(t - 60, 28, 0.75)
      fold -= 0.35 * show
      stroke(t - 44, 1, 0.9, pace: 0.9)
    }
  }

  private static func perform(_ e: inout Swimmer, _ b: BattleBeat, _ w: Float) {
    switch b.move {
    case .dive where !b.missed: e.submerge(b, w)
    case .waterfall, .fly, .skyAttack: e.strike(b, b.missed ? .lance : .fall, w)
    case .facade, .outrage, .strength, .rapidSpin, .flail, .rollout, .counter, .bide, .pound, .cut, .scratch,
         .furyCutter, .falseSwipe, .leafBlade, .karateChop, .knockOff, .steelWing, .wingAttack, .brickBreak:
      e.strike(b, b.missed ? .lance : .lash, w)
    case .bite, .astonish, .pursuit, .poisonSting, .dragonClaw: e.strike(b, .sip, w)
    case .surf, .muddyWater, .waterSpout, .rainDance, .sunnyDay, .hail, .sandstorm, .twister, .gust,
         .dragonDance, .swordsDance, .bulkUp, .focusEnergy, .cosmicPower, .thunder, .thunderbolt, .thunderShock,
         .shockWave, .rockSlide, .rockTomb, .rockThrow, .sheerCold, .blizzard, .swift, .magicalLeaf:
      e.summon(b, w)
    case .psychic, .futureSight, .confusion, .confuseRay, .hypnosis, .thunderWave, .yawn, .absorb, .megaDrain,
         .gigaDrain, .calmMind, .meditate, .amnesia, .attract, .shadowBall, .curse, .toxic, .flash:
      e.entrance(b, w)
    case .leer, .growl, .roar, .screech, .supersonic, .howl, .block, .taunt, .sonicBoom, .sandAttack, .stringShot, .mudSport:
      e.menace(b, w)
    case .rest, .recover: e.guarded(b, sleep: true, w)
    case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute: e.guarded(b, sleep: false, w)
    case .earthquake, .magnitude: e.pound(b, w)
    default:
      if b.ranged { e.jet(b, w) } else { e.strike(b, .lance, w) }
    }
  }

  // The whole performance a few ticks ago, for things that trail behind it.
  private static func pose(_ event: Encounter, _ side: Float, ago: Int) -> (Swimmer, Pose, Float) {
    let hero = side > 0, back = Float(ago)
    var beat = event.inBattle ? event.shot : nil
    if ago > 0, let b = beat {
      if b.age < back { beat = nil } else {
        beat!.age -= back
        if let c = b.contact { beat!.contact = c < back ? nil : c - back }
      }
    }
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? max(0, (finish?.cheer ?? 0) - back) : 0
    var s = Swimmer(-side)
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
        perform(&s, b, w)
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          s.triumph(t)
          busy = max(busy, pulse(t, 0, 4, 78, 92))
        }
      } else if !b.targetsSelf {
        s.suffer(b, w)
        if b.knockout {
          busy = max(busy, smooth(b.impact, 0, 4))
          recall = smooth(b.impact, 33, 42)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32) - back
      if t >= -back && t < 76 {
        s.emerge(max(0, t), hero ? 27 : 25)
        busy = 1 - smooth(t, 50, 75)
      }
    }
    if cheer > 0 {
      s.triumph(cheer)
      // MoveFinish leans and springs a standing partner. She has no feet.
      let jump = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - jump)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      s.bend(pillar, 0.40 * proud)
      s.plume += 0.35 * proud
      s.dip -= 0.10 * proud
      s.shells += SIMD2(repeating: 0.4 * proud)
    }
    s.idle(event.tick - ago + 780, 1 - busy)
    return (s, stage, recall)
  }

  private struct Spine { var nodes: [V], turns: [Q], skull: Q }

  // Laid out from the skull and then balanced over its own centre of mass.
  private static func lay(_ s: Swimmer, over still: Spine?) -> Spine {
    let base = Q(angle: s.facing, axis: y) * Q(angle: -lean + s.dip, axis: x) * Q(angle: s.bank, axis: z)
    var turns = [base], nodes = [V.zero]
    turns.reserveCapacity(count)
    nodes.reserveCapacity(count)
    for i in 0..<links {
      let a = -s.near * s.sway[i], b = -s.arch[i], c = s.wring
      nodes.append(nodes[i] + (turns[i] * Q(angle: 0.5 * a, axis: y) * Q(angle: 0.5 * b, axis: x)).act(z * -link))
      turns.append((turns[i] * Q(angle: a, axis: y) * Q(angle: b, axis: x) * Q(angle: c, axis: z)).normalized)
    }
    let skull = base * Q(angle: s.near * max(-1, min(1, s.near * s.yaw)), axis: y)
      * Q(angle: max(-0.9, min(0.9, s.pitch)), axis: x) * Q(angle: s.roll, axis: z)
    guard let still else { return Spine(nodes: nodes, turns: turns, skull: skull) }
    var drift = V.zero, mass: Float = 0
    for i in 0..<count {
      let m = girth[i] * girth[i]
      drift += (still.nodes[i] - nodes[i]) * m
      mass += m
    }
    var move = drift / mass + s.shift + y * hover
    if s.aim.w > 0 {
      let tip = nodes[0] + skull.act(snout) + move
      move += (V(s.aim.x, s.aim.y, s.aim.z) - tip) * min(1, s.aim.w)
    }
    if s.swat.w > 0 {
      let tip = nodes[count - 1] + turns[count - 1].act(V(0, 0, -0.30)) + move
      move += (V(s.swat.x, s.swat.y, s.swat.z) - tip) * min(1, s.swat.w)
    }
    if !s.sink {
      // Whatever is lowest just clears the turf.
      var low = (nodes[0] + skull.act(snout)).y - 0.02
      for i in 0..<count {
        // Taller than she is wide, so it matters which way up she is.
        let up = abs(turns[i].act(y).y), flat = abs(turns[i].act(x).y)
        low = min(low, nodes[i].y - girth[i] * (0.62 + 0.38 * up / max(0.01, up + flat)))
      }
      let q = turns[count - 1]
      let rim = 0.20 * sqrt(max(0, 1 - pow(q.act(x).y, 2)))
      low = min(low, (nodes[count - 1] + q.act(V(0, 0, -0.21))).y - rim)
      let need = 0.012 - low - move.y
      move.y += 0.5 * (need + sqrt(need * need + 0.0004))
    }
    for i in 0..<count { nodes[i] += move }
    return Spine(nodes: nodes, turns: turns, skull: skull)
  }

  private static func still(_ joints: [RescueJoint]) -> Spine {
    var turns = [Q(angle: -lean, axis: x)]
    for a in rest { turns.append(turns[turns.count - 1] * Q(angle: -a, axis: x)) }
    return Spine(nodes: (0..<count).map { joints[$0].pivot }, turns: turns, skull: turns[0])
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 375, joints.count == 38, joints[0].name == "Spine0", joints[22].name == "Head",
      joints[23].name == "Plume0", joints[27].name == "Keel0", joints[30].name == "LShell", joints[37].name == "LowFan"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let side: Float = event.ally.species == species ? 1 : -1
    let bind = still(joints)
    let (s, stage, recall) = pose(event, side, ago: 0)
    let (s1, stage1, _) = pose(event, side, ago: 5)
    let body = lay(s, over: bind), past = lay(s1, over: bind)

    // Own footwork: undo as much of the shared stage pose as asked for.
    func travel(_ p: Pose) -> V {
      let size = max(0.1, p.scale), along = V2(0.8, -0.6) * -s.near
      return V(dot(p.position, V2(along.y, -along.x)), 0, dot(p.position, along)) / size
    }
    let lift = stage.lift / max(0.1, stage.scale) * (1 - max(recall, s.float))
    let heading = Q(angle: -stage.yaw * s.own, axis: y), upright = Q(angle: -stage.tilt, axis: x)
    var root = M(upright * heading)
    root.columns.3 = SIMD4(upright.act(-heading.act(travel(stage) * s.own) - y * lift), 1)
    let dash = travel(stage) * (1 - s.own) - travel(stage1) * (1 - s1.own)

    func seat(_ p: V, _ q: Q, from p0: V, _ q0: Q) -> M {
      let turn = q * q0.inverse
      var a = M(turn)
      a.columns.3 = SIMD4(p - turn.act(p0), 1)
      return root * a
    }
    var part = (0..<count).map { seat(body.nodes[$0], body.turns[$0], from: bind.nodes[$0], bind.turns[$0]) }
    part.reserveCapacity(38)
    part.append(seat(body.nodes[0], body.skull, from: bind.nodes[0], bind.skull))
    // Axes are the animal's own, at rest, about the joint.
    func hinge(_ parent: Int, _ joint: Int, _ q: Q, in frame: Q) {
      let p = joints[joint].pivot, r = frame * q * frame.inverse
      var a = M(r)
      a.columns.3 = SIMD4(p - r.act(p), 1)
      part.append(part[parent] * a)
    }

    // Soft fins: they keep some of the turn they had and lie down along the
    // water going past.
    let face = bind.skull
    let turned = body.skull.inverse * past.skull
    let root0 = body.nodes[0] + body.skull.act(V(0, 0.3, 0.1)), root1 = past.nodes[0] + past.skull.act(V(0, 0.3, 0.1))
    let flow = body.skull.inverse.act(root1 - root0 - dash)
    func swept(_ along: V, _ k: Float, most: Float) -> Q {
      let c = cross(along, flow) * k, n = length(c)
      return n < 1e-5 ? Q(angle: 0, axis: y) : Q(angle: most * tanh(n / most), axis: c / n)
    }
    let share: [Float] = [0.10, 0.26, 0.34, 0.36]
    for i in 0..<4 {
      let k = share[i], raise = max(-0.55, min(0.9, s.plume)), lean = max(-0.8, min(0.8, s.plumeSide))
      hinge(i == 0 ? 22 : 22 + i, 23 + i, bent(turned, k, most: 0.45) * swept(V(0, 0.42, -0.90), 2.4 * k, most: 0.30)
        * Q(angle: (i == 0 ? 0.62 : 0.17) * raise, axis: x)
        * Q(angle: -s.near * (i == 0 ? 0.10 : 0.34) * lean, axis: y), in: face)
    }
    for i in 0..<3 {
      let k = 0.16 + 0.12 * Float(i), swing = max(-1.5, min(0.8, s.keel))
      hinge(i == 0 ? 22 : 26 + i, 27 + i, bent(turned, k, most: 0.35) * swept(V(0, -0.95, -0.25), 1.9 * k, most: 0.24)
        * Q(angle: -(i == 0 ? (swing < 0 ? 0.80 : 0.55) : 0.16) * swing, axis: x), in: face)
    }
    for i in 0..<2 {
      let a: Float = i == 0 ? 1 : -1, frame = bind.turns[5]
      let open = max(-0.05, min(1.25, s.shells[i])), up = max(-0.8, min(0.9, s.row[i]))
      hinge(5, 30 + 2 * i, Q(angle: -a * 0.72 * open, axis: y) * Q(angle: a * 0.62 * up * min(1, 2 * open), axis: z)
        * Q(angle: -0.30 * up, axis: x), in: frame)
      hinge(30 + 2 * i, 31 + 2 * i, Q(angle: -a * 0.35 * open, axis: y) * Q(angle: 0.30 * up, axis: x), in: frame)
    }
    let last = count - 1, stern = bind.turns[last]
    let whip = body.turns[last].inverse * past.turns[last]
    let swing = -s.near * 0.55 * tanh(s.fan)
    hinge(last, 34, bent(whip, 0.34, most: 0.6) * Q(angle: swing, axis: y), in: stern)
    hinge(34, 35, bent(whip, 0.30, most: 0.5) * Q(angle: 0.8 * swing, axis: y), in: stern)
    let cup = 0.75 * tanh(s.fold)
    hinge(34, 36, Q(angle: -s.near * cup, axis: z), in: stern)
    hinge(34, 37, Q(angle: s.near * cup, axis: z), in: stern)
    return part
  }
}
