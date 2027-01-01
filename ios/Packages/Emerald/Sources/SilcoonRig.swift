import simd

// National 266, BPEE 291, packed by skin266.mjs. A hard cocoon that waits.
// It has no limbs, only eight spikes. Three of them are its feet, and they
// stay exactly where they stand while the shell leans, sinks and turns above
// them. It never walks: anything further than a lean is a hop. Someone lives
// inside, so the silk bulges from within, and two loose hoods of it work as
// eyelids. Everything is stiff. Life shows in how it springs back.
// Author in packed 1/768 units and degrees. Positive X is the side nearer to
// the battle camera, Z points at the opponent, path is in world units.
enum SilcoonRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180
  private static let heart = V(34, 488, 9) / 768
  private static let girth = V(428, 342, 522) / 768
  private static let lagTicks = 2, samples = 7
  private static let ways = [V(0, 1, 0.1), V(0, 0.12, 1), V(0, 0.2, -1), V(1, 0.05, -0.35),
                             V(-1, 0.05, -0.35), V(0, -1, 0)].map { normalize($0) }
  private static let reach: [Float] = [0, 0.36, 0.7, 1]

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // A stiff thing let go. Starts through the middle and dies out.
  private static func ring(_ t: Float, _ period: Float, _ last: Float) -> Float {
    guard t > 0, t < last else { return 0 }
    let left = 1 - t / last
    return sin(2 * .pi * t / period) * left * left
  }

  private struct Motion {
    var path = V.zero
    var spin: Float = 0
    var body = V.zero, lean = V.zero
    // Share of a lean that pivots at the turf and not at the heart.
    var hinge: Float = 0
    var squash: Float = 0, crush: Float = 0
    // Near front foot, far front foot, heel.
    var feet = [V.zero, V.zero, V.zero]
    // Feet hang from the shell instead of standing.
    var air: Float = 0
    // Length and set of the spikes: near foot, far foot, heel, horn, near arm,
    // far arm, near quill, far quill.
    var bristle: Float = 0, poke = [Float](repeating: 0, count: 8)
    var sweep = V.zero, horn: Float = 0, limp: Float = 0
    // A horn that is being used does not trail or fold.
    var tense: Float = 0
    // The lodger leans on the silk in one direction, or swells all of it.
    var stir = V(0, 0, -1), bulge: Float = 0, puff: Float = 0
    // 1 lets the silk down over the eye. Near and far.
    var lids = SIMD2<Float>.zero

    init(_ frame: Int, _ free: Float) {
      let t = Float(((frame % 640) + 640) % 640)
      let breath = sin(Float(frame) * 0.031)
      body.y = 2.5 * breath
      puff = 0.004 * breath
      guard free > 0 else { return }
      // It turns over in its sleep. A lump travels from the back, round the
      // near flank to the front, and the shell gives a little to that side.
      let roll = pulse(t, 26, 44, 88, 108)
      let a = (170 - 160 * smooth(t, 30, 104)) * rad
      stir = V(sin(a), 0.22, cos(a))
      bulge += 0.105 * roll * free
      lean += V(4.5 * cos(a), 0, -5 * sin(a)) * (roll * free)
      body.x += 9 * sin(a) * roll * free
      // Then it takes a look outside with one eye, and only then with both.
      let peek = pulse(t, 132, 146, 214, 232), both = pulse(t, 172, 180, 214, 232)
      lids += SIMD2(-0.15 * peek, 0.55 * peek - 0.7 * both) * free
      lean += V(3 * peek + 2 * both, 15 * peek - 7 * both, -3 * peek) * free
      body.z += 10 * peek * free
      // The near foot comes up, tries the grass twice, and settles.
      let lift = pulse(t, 262, 274, 318, 330)
      // Touch down, lift only halfway to feel again, then draw clear.
      let press = pulse(t, 279, 286, 303, 311)
      let retry = pulse(t, 287, 294, 294, 301)
      feet[0] += V(15 * lift, 84 * (lift - press) + 42 * retry, 26 * lift) * free
      lean += V(-3 * lift, -4 * lift, 5.5 * lift) * free
      body += V(-19, -7, -11) * (lift * free)
      lids += SIMD2(0.32, 0.18) * (lift * free)
      // A shiver goes round the spikes, one at a time.
      for (i, k) in [2, 7, 5, 3, 4, 6].enumerated() {
        let s = 398 + 7 * Float(i)
        poke[k] += (0.13 * arc(t, s, s + 9) - 0.05 * arc(t, s + 8, s + 17)) * free
      }
      let shiver = ring(t - 398, 5.5, 52)
      lean += V(0, 1.1, 0.9) * (shiver * free)
      // It sags as it dozes off, jerks awake, and pretends nothing happened.
      let doze = pulse(t, 478, 556, 560, 566), jolt = pulse(t, 560, 565, 568, 588)
      body.y += (-33 * doze + 15 * jolt) * free
      lean += V(8 * doze - 5 * jolt, 0, 3 * doze) * free
      lids += SIMD2(1.25, 1.35) * (doze * free) - 0.17 * jolt * free
      bristle += (-0.05 * doze + 0.10 * jolt) * free
      limp += 0.22 * doze * free
    }

    // Down on bent spikes. Feet spread a little under the load.
    mutating func sink(_ t: Float) {
      body.y -= 88 * t
      squash += 0.06 * t
      feet[0] += V(20, 0, 14) * t
      feet[1] += V(-20, 0, 14) * t
      feet[2].z -= 23 * t
    }

    // One hop: load, leave the turf, land, give. Every foot leaves together,
    // so nothing slides.
    mutating func hop(_ t: Float, _ a: Float, _ b: Float, _ high: Float, _ far: V, _ weight: Float = 1) {
      let load = pulse(t, a - 9, a - 3, a - 1, a + 3) * weight
      let land = pulse(t, b - 1, b + 3, b + 4, b + 12) * weight
      let u = min(1, max(0, (t - a) / (b - a)))
      let up = 4 * u * (1 - u)
      path += far * u
      path.y += high * up * weight
      air = max(air, smooth(up, 0.05, 0.6) * weight)
      sink(0.55 * load + 0.62 * land)
      squash -= 0.05 * up * weight
      lean.x += (-7 * load + 9 * sin(2 * .pi * u) + 4 * land) * weight
      bristle += (0.05 * up - 0.04 * land) * weight
    }

    // Comes out of the ball shut tight, a bare egg. It drops on its belly,
    // and then the feet push out one after the other and jack it up.
    mutating func enter(_ t: Float) {
      let splat = pulse(t, 18, 22, 24, 34)
      let out = [smooth(t, 33, 38), smooth(t, 39, 44), smooth(t, 28, 33)]
      let high = (out[0] + out[1] + out[2]) / 3
      let snap = smooth(t, 47, 51)
      body.y += -168 * (1 - high) + 13 * pulse(t, 45, 50, 52, 62)
      lean += V(9 * out[2] - 5 * out[0] - 4 * out[1], 0, -10 * (out[0] - out[1]) + 3 * ring(t - 44, 13, 30))
      squash += 0.19 * splat - 0.05 * pulse(t, 46, 50, 51, 60)
      for i in 0..<3 {
        poke[i] -= 0.62 * (1 - out[i])
        feet[i] += V([26, -26, 0][i], 0, [20, 20, -26][i]) * (1 - out[i])
      }
      for (i, k) in [3, 4, 5, 6, 7].enumerated() {
        let s = 46 + 1.5 * Float(i)
        poke[k] -= 0.66 * (1 - smooth(t, s, s + 3)) - 0.17 * pulse(t, s + 1, s + 4, s + 5, s + 12)
      }
      lids += 1.4 * (1 - smooth(t, 49, 55)) - 0.15 * pulse(t, 51, 56, 63, 74)
      puff += 0.02 * splat + 0.02 * snap * (1 - smooth(t, 52, 60))
    }

    // Ram. Hop into range, rock back on the heel until the front feet leave
    // the grass, and go as one lump. It glances off spinning like a top.
    mutating func ram(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(6, collision(beat) + (beat.move == .tackle && beat.side < 0 ? 5 : 0))
      let ends: Float = 32
      let hold = weight * (1 - smooth(tick, 0, 3))
      let near: Float = 0.60
      let glare = smooth(t, 6, 24)
      if struck {
        // A blow can land before the hops are over. Take up from there.
        let from = near * advance(t - tick)
        let go = smooth(tick, 0, hit), back = min(1, max(0, (tick - hit - 1) / (ends - hit - 1)))
        path.z += from + (1.56 - from) * go * (2 - go)
        path.z *= 1 - smooth(back, 0, 1)
        path.y += 0.10 * arc(tick, 0, hit) + 0.12 * go * (1 - back) + 0.50 * 4 * back * (1 - back)
        spin += 360 * smooth(tick, hit + 1, ends - 1)
        let off = go * (1 - smooth(tick, ends - 2, ends))
        air = max(air, off)
        let thump = pulse(tick, hit - 1, hit + 1, hit + 2, hit + 9)
        let fly = go * (1 - smooth(tick, hit, hit + 7))
        let top = pulse(tick, hit + 3, hit + 9, ends - 7, ends)
        lean += V(17 * fly - 9 * top, 0, 13 * top)
        crush += 0.20 * thump - 0.06 * fly * (1 - thump)
        bristle += -0.12 * fly + 0.10 * top
        sweep += V(0, 0.15, -1.1) * fly
        horn -= 46 * fly
        bulge += 0.085 * thump
        stir = z
        lids += SIMD2(repeating: 0.55 * go * (1 - smooth(tick, hit + 6, ends)))
        let land = pulse(tick, ends - 1, ends + 2, ends + 3, ends + 12)
        sink(0.8 * land)
        lean += V(3, 0, 6) * ring(tick - ends, 11, 14)
      } else {
        path.z += near * advance(t) * weight
        hop(t, 42, 57, 0.17, .zero, weight)
        hop(t, 68, 83, 0.17, .zero, weight)
      }
      // Settle in, tip back, and quiver there. The lodger is winding up.
      let tip = smooth(t, 92, 122) * hold
      let gather = pulse(t, 10, 24, 30, 38) * hold
      sink(0.5 * gather + 0.35 * tip)
      lean += V(6 * gather - 23 * tip, 0, 0.9 * sin(t * 0.83) * tip)
      hinge = max(hinge, 0.35 * tip)
      body.z -= 47 * tip
      feet[0] += V(6, 74, -37) * tip
      feet[1] += V(-6, 66, -41) * tip
      sweep += V(0, 0.1, -0.35) * tip
      if tip > 0.01 { stir = normalize(V(0.35 * sin(t * 0.17), 0, -1)) }
      bulge += 0.06 * tip
      lids += SIMD2(repeating: 0.42 * glare * hold)
    }

    private func advance(_ t: Float) -> Float {
      0.5 * (min(1, max(0, (t - 42) / 15)) + min(1, max(0, (t - 68) / 15)))
    }

    // The horn is a lance. Close in, bow until it points at the target,
    // take the measure of it with two short nods, then thrust.
    mutating func lance(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(4, collision(beat))
      let ends = hit + 25
      let hold = weight * (1 - smooth(tick, 0, 4))
      let near: Float = 0.60
      let bow = smooth(t, 88, 114) * weight
      if struck {
        let from = near * advance(t - tick)
        let go = smooth(tick, 0, hit), stick = smooth(tick, hit + 5, ends)
        path.z += from + (1.33 - from) * go
        path.z *= 1 - stick
        path.y += 0.07 * arc(tick, 0, hit) + 0.05 * go * (1 - smooth(tick, hit + 5, hit + 9)) + 0.30 * arc(tick, hit + 5, ends)
        air = max(air, go * (1 - smooth(tick, ends - 2, ends)))
        let jab = go * (1 - smooth(tick, hit + 3, hit + 10))
        let kick = pulse(tick, hit + 6, hit + 12, ends - 6, ends)
        lean += V((29 - 29 * bow * (1 - stick)) * jab - 15 * kick, 0, 7 * ring(tick - hit, 7, 17))
        poke[3] += 0.16 * jab - 0.11 * pulse(tick, hit, hit + 1, hit + 2, hit + 6) + 0.05 * ring(tick - hit - 6, 5, 16)
        horn += (15 - 15 * bow * (1 - stick)) * jab
        tense = max(tense, jab)
        sweep += V(0, 0.2, -0.75) * jab
        crush -= 0.05 * jab
        sink(0.75 * pulse(tick, ends - 1, ends + 2, ends + 3, ends + 11))
        lids += SIMD2(repeating: 0.4 * jab)
      } else {
        path.z += near * advance(t) * weight
        hop(t, 42, 57, 0.17, .zero, weight)
        hop(t, 68, 83, 0.17, .zero, weight)
      }
      let aim = bow * (struck ? 1 - smooth(tick, hit + 4, hit + 14) : 1)
      let nod = arc(t, 124, 137) + arc(t, 141, 154)
      lean.x += 27 * aim + 5 * nod * hold
      horn += 15 * aim
      tense = max(tense, 0.8 * aim)
      body += V(0, 8, -52) * (aim * hold)
      sink(0.2 * aim * hold)
      feet[2] += V(0, 0, -36) * (aim * hold)
      stir = V(0, 0, -1)
      bulge += 0.055 * aim * hold
      lids += SIMD2(repeating: 0.45 * smooth(t, 6, 24) * hold)
    }

    // Poison Sting. The thorn grows out of the tip of the horn: rear up with
    // it, bring it down to the line, and spit it off with a jerk.
    mutating func sting(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 5))
      let dip = pulse(t, 7, 29, 36, 55) * hold
      let rear = pulse(t, 38, 72, 84, 128) * hold
      let sight = smooth(t, 84, 130) * hold
      let jerk = pulse(h, 0, 4, 6, 17), after = pulse(h, 9, 17, 18, 32)
      path = V(0, 0, 0)
      sink(0.62 * dip + 0.15 * sight + 0.3 * jerk)
      lean += V(13 * dip - 19 * rear + 24 * sight + 28 * jerk - 8 * after, 0, 1.1 * sin(t * 0.61) * sight)
      horn += 14 * max(sight, jerk)
      tense = max(tense, max(0.8 * sight, jerk))
      hinge = max(hinge, 0.4 * rear)
      body += V(0, 6, -40) * rear + V(0, -10, -48) * sight + V(0, 0, 66) * jerk
      feet[0] += V(4, 52, -20) * rear
      feet[1] += V(-4, 45, -20) * rear
      feet[2] += V(0, 0, -30) * max(sight, jerk)
      // Venom is squeezed up from the back, in time with the drops.
      let climb = (t * 0.018).truncatingRemainder(dividingBy: 1)
      let a = (-130 + 175 * climb) * rad
      stir = V(0, sin(a) * 0.9 + 0.1, cos(a))
      bulge += 0.07 * max(rear, sight) * sin(.pi * climb)
      poke[3] += -0.10 * sight + 0.24 * jerk + 0.12 * ring(h - 6, 6, 22)
      for i in 4..<8 { poke[i] += 0.07 * sight - 0.10 * jerk }
      sweep += V(0, 0, -0.4) * jerk
      lids += SIMD2(repeating: 0.45 * smooth(t, 6, 30) * hold + 0.4 * jerk)
    }

    // String Shot. Three throws, each squeezed out by the whole body. Then it
    // digs in its heel and hauls on the line until the line gives.
    mutating func spin(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      path = .zero
      let ready = pulse(t, 3, 24, 34, 46)
      sink(0.55 * ready)
      lean.x += 7 * ready
      stir = V(0, 0.05, 1)
      for i in 0..<3 {
        let s = 42 + 31 * Float(i)
        let draw = pulse(t, s - 15, s - 3, s - 1, s + 3), shoot = pulse(t, s - 1, s + 4, s + 7, s + 19)
        let side: Float = i == 1 ? -1 : i == 0 ? 1 : 0
        lean += V(-15 * draw + 14 * shoot, 5 * side * (draw + shoot), -3 * side * draw)
        body.z += -26 * draw + 37 * shoot
        crush += -0.05 * draw + 0.09 * shoot
        bulge += 0.05 * draw + 0.10 * shoot
        bristle += -0.07 * draw + 0.05 * shoot
        lids += SIMD2(repeating: 0.45 * shoot)
      }
      let haul = smooth(t, 132, 164) * (1 - smooth(t, 214, 220))
      let tug = arc(t, 158, 176) + arc(t, 177, 195) + arc(t, 196, 216)
      let side = arc(t, 158, 176) - arc(t, 177, 195)
      sink(0.62 * haul)
      lean += V(-17 * haul - 8 * tug * haul, 9 * side * haul, 5 * side * haul)
      hinge = max(hinge, 0.3 * haul)
      body.z -= (56 + 29 * tug) * haul
      feet[0].z += 57 * haul
      feet[1].z += 49 * haul
      feet[2].z -= 25 * haul
      lids += SIMD2(repeating: 0.62 * haul)
      bristle -= 0.05 * haul
      // Free. It nearly sits down, then rocks level again.
      let snap = pulse(t, 215, 223, 226, 243)
      lean += V(-19 * snap + 7 * ring(t - 238, 26, 60), 0, 3 * ring(t - 238, 19, 50))
      hinge = max(hinge, 0.35 * snap)
      body.z -= 52 * snap
      body.y -= 33 * snap
      feet[0] += V(3, 61, 28) * snap
      feet[1] += V(-3, 54, 22) * snap
      lids -= 0.16 * pulse(t, 216, 222, 250, 270)
    }

    // Harden. Draw every spike in, wind the silk tight, and on the ring of
    // it throw them all out again at once, stiff as nails.
    mutating func harden(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (239 / beat.statusDuration)
      path = .zero
      let pull = smooth(t, 6, 58) * (1 - smooth(t, 119, 123))
      let twist = smooth(t, 58, 117) * (1 - smooth(t, 119, 125))
      let burst = pulse(t, 119, 124, 128, 150)
      let proud = pulse(t, 120, 127, 172, 214)
      sink(0.95 * pull)
      for i in 0..<3 { feet[i] -= V([44, -44, 0][i], 0, [38, 38, -60][i]) * pull }
      body.y -= 22 * pull
      for i in 3..<8 {
        let s = 6 + 6 * Float(i - 3)
        poke[i] -= 0.60 * smooth(t, s, s + 24) * (1 - smooth(t, 119, 122))
      }
      // The silk creaks round, a notch at a time.
      let notch = (0..<4).reduce(Float(0)) { $0 + smooth(t, 60 + 14 * Float($1), 66 + 14 * Float($1)) } / 4
      lean += V(5 * pull - 4 * proud, 13 * notch * (1 - smooth(t, 119, 128)), 1.0 * sin(t * 1.23) * twist)
      puff += -0.030 * pull - 0.014 * twist + 0.032 * burst
      let a = t * 0.13
      stir = V(sin(a), 0, cos(a))
      bulge += 0.045 * pulse(t, 14, 30, 60, 90)
      squash += -0.07 * burst + 0.03 * pull
      body.y += 40 * burst + 11 * proud
      bristle += 0.20 * burst + 0.09 * proud
      let buzz = ring(t - 123, 4.3, 40)
      lean += V(1.5, 0, 1.9) * buzz
      poke[3] += 0.045 * buzz
      lids += SIMD2(repeating: 1.4 * smooth(t, 20, 52) * (1 - smooth(t, 119, 124)) - 0.15 * burst + 0.28 * proud)
    }

    // Nothing to shout with. It lowers itself, lifts the silk clear of both
    // eyes and looks, with every spike slowly coming round to point.
    mutating func stare(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      let low = pulse(t, 4, 30, 44, 66), out = pulse(t, 48, 82, 136, 180)
      path = .zero
      sink(0.72 * low + 0.3 * out)
      lean += V(8 * low + 13 * out, 0, 0)
      lean.z += (6 * sin((t - 60) * 0.062) + 0.8 * sin(t * 1.17)) * out
      body.z += 57 * out
      feet[0].z += 30 * out
      feet[1].z += 30 * out
      lids += SIMD2(repeating: 0.95 * low - 0.17 * out)
      sweep += V(0, 0, 0.42) * out
      bristle += -0.10 * low + 0.11 * out
      stir = V(0, 0.1, 1)
      bulge += 0.06 * pulse((t * 0.031).truncatingRemainder(dividingBy: 1), 0.05, 0.3, 0.4, 0.8) * out
      lids = simd_max(lids, SIMD2(repeating: -0.17))
    }

    // Anything thrown from a distance is pressed out through the front by
    // the lodger, and the shell jumps back from it.
    mutating func cast(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 4))
      let load = pulse(t, 3, 27, 40, 66) * hold, brim = smooth(t, 44, 96) * hold
      let fire = pulse(h, 0, 3, 7, 19)
      path = V(0, 0.16 * arc(h, 4, 17), -0.17 * smooth(h, 4, 17) * (1 - smooth(h, 23, 34)))
      path.y += 0.07 * arc(h, 23, 34)
      air = max(air, smooth(path.y, 0.01, 0.07))
      sink(0.6 * load + 0.4 * brim + 0.6 * pulse(h, 15, 19, 20, 29))
      lean += V(9 * load - 15 * brim + 13 * fire - 9 * arc(h, 4, 17), 0, 1.2 * sin(t * 0.9) * brim)
      body.z += -38 * brim + 45 * fire
      let a = (-170 + 170 * smooth(t, 40, 104)) * rad
      stir = V(0, -sin(a) * 0.8, cos(a))
      bulge += 0.10 * brim + 0.05 * fire
      puff += 0.02 * brim - 0.02 * fire
      crush += -0.06 * brim + 0.10 * fire
      bristle += 0.08 * brim - 0.10 * fire
      sweep += V(0, 0, -0.35) * brim
      lids += SIMD2(repeating: 0.4 * brim + 0.4 * fire)
    }

    // Its own miss: over the top, and the horn goes into the lawn. Two tugs
    // and it comes free. Someone else's: tip off the line on one foot.
    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      if attacking {
        let load = pulse(t, 14, 38, 44, 50)
        let go = smooth(t, 48, 76), home = min(1, max(0, (t - 107) / 27))
        let stuck = smooth(t, 60, 77) * (1 - smooth(t, 104, 112))
        let tug = arc(t, 84, 94) + 1.3 * arc(t, 95, 105)
        sink(0.9 * load)
        path = V(0, 0.30 * arc(t, 48, 76) + 0.33 * 4 * home * (1 - home), 0.72 * go * (1 - smooth(home, 0, 1)))
        air = max(max(arc(t, 48, 76), 4 * home * (1 - home)), 0)
        lean += V(-14 * load + 78 * stuck - 9 * tug * stuck - 25 * arc(t, 107, 134), 0, 5 * tug * stuck)
        body += V(0, -110 + 30 * tug, 20 - 20 * tug) * stuck
        air = max(air, stuck)
        tense = max(tense, stuck)
        sweep += V(0, 0, -0.4) * arc(t, 48, 76)
        lids += SIMD2(repeating: 0.45 * load + 1.0 * pulse(t, 74, 78, 82, 90) - 0.15 * pulse(t, 84, 92, 102, 112))
        sink(0.7 * pulse(t, 132, 136, 137, 144))
      } else {
        let out = smooth(t, 49, 74), back = smooth(t, 104, 128)
        path = V(0.50, 0, -0.10) * (out * (1 - back))
        path.y = 0.21 * arc(t, 50, 73) + 0.15 * arc(t, 105, 127)
        air = max(air, smooth(path.y, 0.01, 0.09))
        sink(0.6 * pulse(t, 36, 45, 48, 54) + 0.7 * pulse(t, 71, 76, 77, 88) + 0.5 * pulse(t, 126, 130, 131, 140))
        lean += V(0, 9 * out * (1 - back), -24 * arc(t, 50, 73) + 11 * ring(t - 74, 17, 40) + 13 * arc(t, 105, 127))
        lids += SIMD2(repeating: -0.17 * pulse(t, 40, 50, 62, 78) + 0.5 * pulse(t, 80, 88, 96, 104))
      }
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float) {
      let h = beat.impact, t = h - collision(beat)
      if beat.status { path = .zero }
      path.y *= smooth(path.y, 0.016, 0.08)
      let ready = smooth(beat.performanceAge, 21, beat.ranged ? 76 : 98)
      let brace = ready * weight * (1 - smooth(t, -1, 3))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let quake = sin(beat.age * 0.93) * fear
      let dent = pulse(t, 0, 2, 4, 11), knock = pulse(t, 1, 6, 9, 20)
      let alive: Float = beat.knockout ? 0 : 1
      air = max(air, smooth(path.y, 0.02, 0.10))
      // It cannot dodge what it sees coming. Spikes in, silk down.
      sink(0.42 * brace + 0.66 * fear)
      bristle += -0.13 * brace - 0.20 * fear
      lids += SIMD2(0.45, 0.62) * brace + 0.5 * fear + 0.9 * pulse(t, 0, 2, 13, 22)
      lean += V(4 * brace - 21 * dent - 10 * knock, 5 * brace - 10 * knock + 1.8 * quake, -8 * knock + 1.5 * quake)
      body.z -= 30 * dent
      crush += 0.17 * dent
      squash -= 0.03 * dent
      // The dent runs through and knocks the lodger against the back wall.
      stir = V(0, 0.1, -1)
      bulge += 0.12 * pulse(t, 2, 5, 9, 20) - 0.05 * brace
      bristle += 0.13 * pulse(t, 3, 7, 9, 19)
      sweep += V(0, 0, 0.55) * dent - V(0, 0, 0.3) * knock
      let land = pulse(t, 14, 18, 19, 27) * alive
      sink(0.6 * land)
      lean += V(5 * ring(t - 17, 12, 19), 0, 7 * ring(t - 16, 10, 20)) * alive
      guard beat.knockout else { return }
      // The near feet leave the turf and it goes over on the far side like a
      // boulder, rocks on its curve, and shows its belly. Then the spikes sag.
      let down = smooth(t, 5, 19), still = smooth(t, 26, 46)
      let gone = 1 - smooth(h, 40, 58)
      path.y *= 1 - down * gone
      path.y += 0.09 * arc(t, 3, 17)
      air = max(air, smooth(t, 2, 8))
      body.y -= 420 * down * gone
      body.x -= 60 * down
      let rock = pulse(t, 17, 23, 24, 32) - 0.6 * pulse(t, 28, 34, 35, 43) + 0.25 * pulse(t, 40, 45, 46, 53)
      lean += (V(-13 + 3 * rock, -11, 66 - 17 * rock) - lean) * down
      squash += 0.11 * pulse(t, 15, 18, 19, 27)
      // What it lies on is folded underneath.
      poke[1] -= 0.45 * down
      poke[5] -= 0.62 * down
      poke[7] -= 0.40 * down
      limp += 0.15 * down + 0.75 * still
      puff -= 0.016 * still
      bulge *= 1 - down
      lids = lids + (SIMD2(1.3, 1.3) - lids) * smooth(t, 0, 3)
    }

    // One jump, one clean turn in the air with the spikes flung wide, and a
    // three-point landing. Then knocking from inside. It is pleased in there.
    mutating func win(_ t: Float, held: Bool) {
      let u = min(1, max(0, (t - 13) / 26)), jump = 4 * u * (1 - u)
      let proud = smooth(t, 45, 56) * (held ? 1 : 1 - smooth(t, 66, 80))
      path.y = 0.34 * jump
      spin += 360 * smooth(t, 13, 39)
      air = max(air, smooth(jump, 0.02, 0.4) )
      sink(0.95 * pulse(t, 0, 9, 11, 15) + 0.8 * pulse(t, 38, 42, 43, 52))
      squash -= 0.06 * jump
      bristle += 0.17 * jump + 0.08 * proud
      lean += V(-4 * jump - 8 * proud, 0, 7 * ring(t - 40, 9, 22))
      body.y += 13 * proud
      let knock = arc(t, 52, 58) + arc(t, 60, 66) + arc(t, 68, 74)
      stir = normalize(V(0.35, 1, 0.35))
      bulge += 0.095 * knock
      body.y += 11 * knock
      lids += SIMD2(repeating: -0.15 * jump + 0.35 * proud)
    }
  }

  private struct Shell {
    var q: Q, at: V, stretch: V, path: V

    init(_ m: Motion, _ near: Float) {
      q = SilcoonRig.turn(m.lean * V(1, near, near))
      let s = max(-0.18, min(0.3, m.squash)), c = max(-0.12, min(0.24, m.crush))
      stretch = V(1 + 0.42 * s + 0.35 * c, 1 - s + 0.3 * c, 1 + 0.42 * s - c)
      // Lean from the turf by the share that is asked for.
      let foot = V(SilcoonRig.heart.x, 0, SilcoonRig.heart.z)
      let arm = SilcoonRig.heart - foot
      at = SilcoonRig.heart + (q.act(arm) - arm) * m.hinge + m.body * V(near, 1, 1) / 768
      path = m.path * V(near, 1, 1)
      // An egg rolls on its own curve. It never sinks into the grass.
      var low: Float = 0
      for (i, axis) in [SilcoonRig.x, SilcoonRig.y, SilcoonRig.z].enumerated() {
        let h = q.act(axis).y * SilcoonRig.girth[i]
        low += h * h
      }
      at.y = max(at.y, sqrt(low) * stretch.y - 0.012 - max(0, path.y))
    }

    init(_ a: Shell, _ b: Shell, _ t: Float) {
      q = simd_slerp(a.q, b.q, t)
      at = a.at + (b.at - a.at) * t
      stretch = a.stretch + (b.stretch - a.stretch) * t
      path = a.path + (b.path - a.path) * t
    }

    // Squash works upright in the world, whichever way the shell is tipped.
    func act(_ p: V) -> V { at + q.act(p - SilcoonRig.heart) * stretch }
    func lane(_ p: V) -> V { path + act(p) }

    func matrix(_ q: Q, _ pivot: V, to target: V) -> M {
      let r = simd_float3x3(q)
      var m = matrix_identity_float4x4
      for c in 0..<3 { m[c] = SIMD4(r[c] * stretch, 0) }
      m.columns.3 = SIMD4(target - r * pivot * stretch, 1)
      return m
    }
  }

  private static func soft(_ v: V, _ limit: Float) -> V {
    let n = length(v)
    return n < 0.00001 ? .zero : v * (limit * tanh(n / limit) / n)
  }

  private static func pose(_ joints: [RescueJoint], _ past: [Motion], _ near: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    let m = past[0], floor = -max(0, m.path.y)
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let trail = past.map { Shell($0, near) }
    let shell = trail[0]
    func was(_ ticks: Float) -> Shell {
      let s = min(Float(samples - 1) - 0.001, max(0, ticks / Float(lagTicks))), i = Int(s)
      return Shell(trail[i], trail[i + 1], s - Float(i))
    }
    palette[0] = shell.matrix(shell.q, heart, to: shell.at)
    let stir = m.stir * V(near, 1, 1)
    for (i, way) in ways.enumerated() {
      let p = joints[1 + i].pivot, d = max(0, dot(way, stir))
      let push = max(-0.05, min(0.13, m.puff + m.bulge * d * d))
      palette[1 + i] = shell.matrix(shell.q, p, to: shell.act(p + way * push))
    }
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1, p = joints[7 + i].pivot
      let lid = max(-0.18, min(1.4, s == near ? m.lids.x : m.lids.y))
      // Out first and then down, so the silk clears the eye.
      let out = 34 * min(1, 1.6 * max(0, lid)) + 45 * max(0, lid - 0.9)
      palette[7 + i] = shell.matrix(shell.q, p, to: shell.act(p + V(0.66 * s * out, -78 * lid, 0.75 * out) / 768))
    }

    // Packed order is the animal's left and right. Motion speaks near and far.
    let role = near > 0 ? [0, 1, 2, 3, 4, 5, 6, 7] : [1, 0, 2, 3, 5, 4, 7, 6]
    let recent = was(2.5), older = was(6), oldest = was(9)
    for k in 0..<8 {
      let first = 9 + 4 * k, part = role[k]
      let base = joints[first].pivot, end = joints[first + 3].pivot
      let long = length(end - base), rest = (end - base) / long
      let root = shell.act(base)
      // Where the spike would be if it hung free. Its tip is late, and then
      // swings through by a part of what the shell did a moment ago.
      var aim = rest + m.sweep * V(near, 1, 1) * (k < 3 ? 0.3 : k == 3 ? 1 - m.tense : 1)
      if k == 3 { aim = Q(angle: m.horn * rad, axis: x).act(aim) }
      aim = normalize(aim)
      let grow = max(0.3, 1 + m.bristle * (k < 3 ? m.air : 1) + m.poke[part])
      let ideal = base + aim * (long * grow)
      let here = shell.lane(ideal)
      let late = 0.55 * (recent.lane(ideal) - here) - 0.38 * (oldest.lane(ideal) - older.lane(ideal))
      var tip = shell.act(ideal) + soft(late, 0.085) * (k == 3 ? 1 - 0.9 * m.tense : 1)
      if m.limp > 0 {
        let flat = shell.q.act(aim)
        tip.y -= m.limp * long * (0.35 + 0.35 * max(0, 1 - abs(flat.y)))
      }
      let free = tip
      if k < 3 {
        // Planted: a point on the turf, whatever the shell is doing.
        let stand = V(end.x, 0, end.z) + m.feet[part] * V(near, 1, 1) / 768
        let short = 1 + min(0, m.poke[part])
        let place = short < 1 ? V(root.x, 0, root.z) + (stand - V(root.x, 0, root.z)) * short : stand
        tip = place + (free - place) * m.air
      }
      tip.y = max(tip.y, floor + 0.003)

      // Bend it on a curve that leaves the shell the way it was rooted.
      var out = shell.q.act(k < 3 ? rest : aim)
      if k < 3 {
        // A stiff foot swings at its root and does not curl under itself.
        let line = tip - root
        if length_squared(line) > 1e-6 { out = normalize(out + (normalize(line) - out) * (0.62 * (1 - m.air))) }
      }
      let span = length(tip - root)
      let bow = root + out * (0.5 * max(span, 0.8 * long * min(1, grow)))
      let size = max(0.2, span / long)
      let wide = min(1.12, max(0.84, 1 / sqrt(size)))
      let start = shell.q.act(rest)
      for n in 0..<4 {
        let t = reach[n], pivot = joints[first + n].pivot
        var at = root * ((1 - t) * (1 - t)) + bow * (2 * t * (1 - t)) + tip * (t * t)
        at.y = max(at.y, floor + 0.085 * (1 - t) + 0.003)
        let tangent = (bow - root) * (1 - t) + (tip - bow) * t
        let way = length_squared(tangent) > 1e-6 ? normalize(tangent) : start
        var q = Q(from: start, to: way) * shell.q
        if n == 0 { q = simd_slerp(shell.q, q, 0.5) }
        let r = simd_float3x3(q)
        // Along the spike it stretches, across it swells a little.
        let along = n == 0 ? 1 + 0.4 * (size - 1) : size
        let thick = n == 0 ? 1 : wide
        var scale = matrix_identity_float3x3 * thick
        for c in 0..<3 { scale[c] += rest * (rest[c] * (along - thick)) }
        let s = r * scale
        var matrix = matrix_identity_float4x4
        for c in 0..<3 { matrix[c] = SIMD4(s[c], 0) }
        matrix.columns.3 = SIMD4(at - s * pivot, 1)
        palette[first + n] = matrix
      }
    }
    var stage = M(undo * Q(angle: near * m.spin * rad, axis: y))
    stage.columns.3 = SIMD4(undo.act(offset), 1)
    return palette.map { stage * $0 }
  }

  // Ticks between the HP write and the visible contact of each effect.
  private static func collision(_ beat: BattleBeat) -> Float {
    let t = beat.performanceAge
    switch beat.move {
    case .scratch, .cut:
      let cut = beat.move == .cut
      let ready = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(beat.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready)
    case .pursuit, .furyCutter:
      let cut = beat.move == .furyCutter
      let ready = smooth(t, 32, cut ? 69 : 81) * (1 - smooth(beat.age, 211, 262))
      return (cut ? 6 : 7) + 3 * (1 - ready)
    case .shadowBall:
      return 4 + (4 * (1 - smooth(t, 68, 138) * (1 - smooth(beat.age, 216, 263)))).rounded()
    case .astonish: return 3
    case .rockSmash: return 8
    case .headbutt, .spark, .armThrust, .rockSlide: return 6
    case .facade, .poisonSting, .rollout, .lowKick, .dig: return 7
    case .bite, .thunderShock: return 4
    default: return 0
    }
  }

  // Everything is a pure function of the clocks. Wind each of them back to
  // find where the shell is coming from.
  private static func motion(_ event: Encounter, hero: Bool, near: Float, beat current: BattleBeat?,
                             back lag: Int) -> (Motion, Pose) {
    let d = Float(lag)
    let frame = event.tick + (hero ? 0 : 287) - lag
    let entry = (hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32) - d
    let held = event.inBattle && !hero && event.finish?.won == false
    let shown = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    let cheer = max(0, shown - d)
    var beat = current
    beat?.age = max(0, (current?.age ?? 0) - d)
    if let contact = current?.contact { beat?.contact = contact > d ? contact - d : nil }
    var busy: Float = held ? 1 : pulse(cheer, 0, 10, 59, 80)
    var weight: Float = 0
    if let b = beat {
      let duration: Float = b.status ? b.statusDuration : b.move == .absorb ? 426
        : b.move == .rockThrow || b.move == .rockTomb ? 382 : 264
      weight = 1 - smooth(b.age, duration - 48, duration - 1)
      let active = max(smooth(b.age, 0, 23) * weight, smooth(b.impact, 0, 5))
      let end: Float = b.knockout ? (b.move == .absorb ? 134 : 89) : b.move == .absorb ? 134 : 40
      // Judged on the live clock, so the idle fades in evenly.
      let live = current ?? b
      busy = max(busy, active * (1 - (b.missed ? live.resolve : smooth(live.impact, end - 14, end - 1))))
    } else if event.inBattle && current == nil && entry >= -30 {
      busy = max(busy, 1 - smooth(entry, 56, 80))
    }
    var m = Motion(frame, 1 - busy)
    // The painted eye shuts on this same count. Bring the silk down with it.
    if current == nil {
      let blink = Float((event.tick - lag + 291 * 13) % (160 + 291 % 53))
      m.lids += 0.75 * pulse(blink, -1, 2, 5, 11) * (1 - busy)
    }
    var stage = Pose(position: .zero, yaw: 0)
    if let b = beat {
      let attacking = b.side == -near
      b.apply(&stage, actor: -near)
      if !attacking {
        m.path = V(dot(stage.position, SIMD2(0.6, 0.8)), stage.lift,
                   dot(stage.position, SIMD2(0.8, -0.6)) * -near)
      }
      if b.missed {
        m.miss(b, attacking)
      } else if !attacking {
        m.react(b, weight)
      } else {
        switch b.move {
        case .stringShot: m.spin(b, weight)
        case .poisonSting: m.sting(b, weight)
        case .cut, .scratch, .peck, .furyCutter, .bite, .pursuit, .falseSwipe, .astonish, .leafBlade, .aerialAce:
          m.lance(b, weight)
        default:
          if b.targetsSelf { m.harden(b, weight) }
          else if b.status { m.stare(b, weight) }
          else if b.ranged { m.cast(b, weight) }
          else { m.ram(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 42 {
          m.win(min(81, (b.impact - 42) * 1.7), held: held)
        }
      }
    } else if event.inBattle {
      if entry >= -30 && entry < 80 { m.enter(max(0, entry)) }
      if held { m.win(81, held: true) }
    }
    if cheer > 0 { m.win(cheer, held: false) }
    if shown > 0 && lag == 0 {
      let jump = sin(Float.pi * smooth(shown, 13, 39))
      let dip = sin(Float.pi * smooth(shown, 0, 15)) + 0.7 * sin(Float.pi * smooth(shown, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
    }
    return (m, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 41, joints[0].name == "Shell", joints[7].name == "LHood",
      joints[9].name == "FootL0", joints[21].name == "Horn0", joints[40].name == "QuillR3"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    var beat = event.inBattle ? event.shot : nil
    if let b = beat, b.side == near && b.targetsSelf && !b.missed { beat = nil }
    let (now, stage) = motion(event, hero: hero, near: near, beat: beat, back: 0)
    var past = [now]
    for i in 1..<samples {
      past.append(motion(event, hero: hero, near: near, beat: beat, back: i * lagTicks).0)
    }
    // The battle stage moves every actor alike. Take that back out and use
    // the hops above, which know when the feet are on the ground.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let actual = V(dot(stage.position, SIMD2(0.6, 0.8)) * near, stage.lift,
                   dot(stage.position, SIMD2(0.8, -0.6)) * -near)
    let delta = (now.path * V(near, 1, 1) - actual) / max(0.001, stage.scale)
    return pose(joints, past, near, undo, delta)
  }
}
