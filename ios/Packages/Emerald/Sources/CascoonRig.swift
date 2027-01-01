import simd

// National 268, BPEE 293, packed by skin268.mjs. The cocoon that remembers
// who hurt it. Next to its cousin it is a grudge with spikes on: it does not
// hop, spring or startle. It walks by tipping from foot to foot like a heavy
// wardrobe, turns by stepping round, and strikes with a whole turn of its
// body. Three spikes are its feet. They stay where they are put until they
// are picked up. When it holds still, only a pulse shows through the silk.
// Author in packed 1/768 units and degrees. Positive X is the side nearer to
// the battle camera, Z points at the opponent, path is in world units.
enum CascoonRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180
  private static let heart = V(-45, 521, 9) / 768
  private static let girth = V(462, 367, 555) / 768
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

  // One moment of the shell. Lengths are in packed units, angles in degrees,
  // path in world units. Motion speaks of near and far, never left and right.
  private struct Motion {
    var path = V.zero
    var spin: Float = 0
    var body = V.zero, lean = V.zero
    // Share of a lean that pivots at the turf and not at the heart.
    var hinge: Float = 0
    var squash: Float = 0, crush: Float = 0
    // Near front foot, far front foot, heel: a shift, and a turn around the
    // shell. A foot that turns has to be picked up and put down.
    var feet = [V.zero, V.zero, V.zero], stance = V.zero
    // Feet hang from the shell instead of standing.
    var air: Float = 0
    // Length and set of the spikes: near foot, far foot, heel, horn, near arm,
    // far arm, near quill, far quill.
    var bristle: Float = 0, poke = [Float](repeating: 0, count: 8)
    var sweep = V.zero, horn: Float = 0, limp: Float = 0
    // A horn that is being used does not trail or fold.
    var tense: Float = 0
    // Pressure on the silk from inside, in one direction or everywhere.
    var stir = V(0, 0, 1), bulge: Float = 0, puff: Float = 0
    // 1 is a full scowl, below 0 the brow comes up. Near and far.
    var brow = SIMD2<Float>.zero

    init(_ frame: Int, _ free: Float, heartbeat: Float) {
      let t = Float(((frame % 720) + 720) % 720)
      // It holds so still that only the pulse of the thing inside shows.
      let beat = Float(((frame % 90) + 90) % 90)
      let pulse2 = pulse(beat, 0, 4, 5, 12) + 0.6 * pulse(beat, 13, 17, 18, 27)
      puff = 0.0065 * pulse2 * heartbeat
      body.y = 2.2 * pulse2 * heartbeat
      guard free > 0 else { return }
      // It has not forgotten. The glare goes round in hard little notches.
      let look = -7 * smooth(t, 40, 45) - 6 * smooth(t, 66, 71) + 23 * smooth(t, 104, 113)
        - 10 * smooth(t, 158, 172)
      lean += V(0, look, -0.13 * look) * free
      brow += SIMD2(0.55 * pulse(t, 62, 72, 100, 108), 0.7 * pulse(t, 104, 114, 150, 172)) * free
      // Digs in again, one foot after the other. Up slowly, down hard.
      for (i, s) in [Float(212), 244, 276].enumerated() {
        let up = smooth(t, s, s + 14) * (1 - smooth(t, s + 17, s + 20)) * free
        let jar = ring(t - s - 20, 7, 20) * free
        let side: Float = [-1, 1, 0][i], back: Float = i == 2 ? 1 : -0.45
        feet[i].y += 78 * up
        feet[i] += V(-9 * side, 0, -10 * back) * up
        lean += V(4.6 * back * up + 1.5 * back * jar, 0, -4.8 * side * up - 1.6 * side * jar)
        body += V(13 * side, 0, 15 * back) * up
        body.y -= 10 * jar
        for k in 3..<8 { poke[k] += 0.022 * jar }
        brow += SIMD2(repeating: 0.3 * up)
      }
      // Broods. It bears down over its feet and every spike creeps outward,
      // until it shakes with it. Then it lets go of the whole thing.
      let brood = smooth(t, 366, 470) * (1 - smooth(t, 548, 553)) * free
      let shake = smooth(t, 470, 545) * brood, drop = t - 550
      sink(0.62 * brood)
      lean += V(9 * brood, 0, 0.75 * sin(t * 1.31) * shake)
      body.z += 34 * brood
      bristle += 0.13 * brood
      brow += SIMD2(repeating: 0.95 * brood - 0.3 * pulse(drop, 0, 5, 16, 40) * free)
      bulge += 0.05 * brood
      let sigh = pulse(drop, 0, 5, 9, 34) * free
      body.y += 17 * sigh
      puff += 0.017 * sigh
      bristle -= 0.09 * sigh
      lean += V(-5 * sigh + 2.2 * ring(drop - 4, 13, 34) * free, 0, 0)
      // One quill at a time settles back.
      for (i, k) in [6, 4, 3, 5, 7].enumerated() {
        let s = 584 + 11 * Float(i)
        poke[k] += (0.10 * arc(t, s, s + 5) - 0.06 * arc(t, s + 4, s + 14)) * free
      }
    }

    // Down on bent spikes. Feet spread a little under the load.
    mutating func sink(_ t: Float) {
      body.y -= 96 * t
      squash += 0.055 * t
      feet[0] += V(24, 0, 11) * t
      feet[1] += V(-24, 0, 11) * t
      feet[2].z -= 26 * t
    }

    // Tip a rigid shell on its feet. It stands on whichever is lowest and the
    // others leave the turf by as much as the lean asks.
    mutating func rock(_ pitch: Float, _ bank: Float) {
      lean += V(pitch, 0, bank)
      let a = sin(pitch * rad), b = sin(bank * rad)
      let rise = [525 * b - 255 * a, -525 * b - 255 * a, 602 * a]
      let low = rise.min()!
      for i in 0..<3 { feet[i].y += rise[i] - low }
      body.y -= low
    }

    // Three feet cannot run. It walks like a heavy wardrobe: tip, swing the
    // free foot round, set it down, tip the other way. Ends `far` further on.
    mutating func pace(_ t: Float, _ a: Float, _ b: Float, _ far: Float, _ weight: Float) {
      let l = b - a, go = smooth(t, a + 0.12 * l, b - 0.1 * l)
      path.z += far * go
      for (i, s) in [Float(0), 0.31, 0.60].enumerated() {
        let u = min(1, max(0, (t - a - s * l) / (0.38 * l)))
        let up = 4 * u * (1 - u) * weight, side: Float = [-1, 1, 0][i]
        feet[i].z += 768 * far * (smooth(u, 0, 1) - go)
        feet[i].y += 92 * up
        lean += V(i == 2 ? 5 * up : -2.5 * up, 5 * side * up, -7.5 * side * up)
        body += V(17 * side, 5, 0) * up
        // Every step comes down with a knock.
        let jar = ring(t - a - (s + 0.38) * l, 5, 10) * weight
        body.y -= 12 * jar
        bristle += 0.018 * jar
      }
    }

    // Turn on the spot, a foot at a time. `on` is the share that is done.
    mutating func pivot(_ t: Float, _ a: Float, _ b: Float, _ angle: Float, _ order: [Int], _ hold: Float) {
      let l = b - a
      for (n, i) in order.enumerated() {
        let u = min(1, max(0, (t - a - 0.3 * Float(n) * l) / (0.4 * l)))
        let up = 4 * u * (1 - u) * hold, side: Float = [-1, 1, 0][i]
        stance[i] += angle * smooth(u, 0, 1) * hold
        feet[i].y += 70 * up
        lean += V(i == 2 ? 4 * up : -2 * up, 0, -4.5 * side * up)
      }
      lean.y += angle * smooth(t, a, b) * hold
    }

    // Comes out of the ball already turning, spikes folded, and lands on one
    // edge. It rolls round its own feet like a dropped coin, faster and
    // flatter, stops dead, and throws every spike out.
    mutating func enter(_ t: Float) {
      spin -= 300 * (1 - smooth(t, 0, 27))
      air = max(air, 1 - smooth(t, 24, 27))
      let left = 1 - smooth(t, 25, 62), high = 15 * left
      let u = max(0, t - 26), way = -0.6 + 0.15 * u + 0.0026 * u * u
      rock(high * cos(way), high * sin(way))
      sink(0.5 * pulse(t, 25, 29, 31, 40) + 0.25 * pulse(t, 61, 64, 66, 76))
      squash += 0.08 * pulse(t, 25, 28, 30, 38)
      for (i, k) in [6, 7, 4, 5, 3].enumerated() {
        let s = 60 + 0.8 * Float(i)
        poke[k] -= 0.6 * (1 - smooth(t, s, s + 3)) - 0.16 * pulse(t, s + 1, s + 4, s + 5, s + 13)
      }
      for i in 0..<3 { poke[i] -= 0.35 * (1 - smooth(t, 16, 25)) }
      brow += SIMD2(repeating: 1.05 * pulse(t, 60, 65, 70, 80))
    }

    // Everything physical starts the same way: two heavy paces into range.
    private mutating func close(_ t: Float, _ weight: Float) {
      pace(t, 26, 54, 0.30, weight)
      pace(t, 55, 83, 0.30, weight)
    }

    private func closed(_ t: Float) -> Float {
      0.30 * (smooth(t, 29.4, 51.2) + smooth(t, 58.4, 80.2))
    }

    // Mace. It turns its shoulder away foot by foot, holds that, and comes
    // round with a whole turn. The near spike goes through the target's
    // guard side on, sticks for a blink, and the rest of the turn takes it home.
    mutating func swing(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(6, collision(beat) + (beat.move == .tackle && beat.side < 0 ? 5 : 0))
      let ends: Float = 33, turn: Float = 42
      if struck {
        // A blow can land before it is wound up. Take up from there.
        let was = t - tick, wound = smooth(was, 90, 124)
        let go = smooth(tick, 0, hit), back = min(1, max(0, (tick - hit - 3) / (ends - hit - 3)))
        path.z = closed(was) + (1.12 - closed(was)) * go * (2 - go)
        path.z *= 1 - smooth(back, 0, 1)
        path.y += 0.07 * arc(tick, 0, hit) + 0.09 * go * (1 - back) + 0.26 * 4 * back * (1 - back)
        lean.y += turn * wound * (1 - go)
        stance += V(repeating: turn * wound * (1 - go))
        spin -= 104 * go * go + 7 * smooth(tick, hit, hit + 3) + 249 * (1 - (1 - back) * (1 - back))
        let off = go * (1 - smooth(tick, ends - 2, ends))
        air = max(air, off)
        let jab = pulse(tick, 1, hit - 1, hit + 3, hit + 8), thump = pulse(tick, hit - 1, hit + 1, hit + 3, hit + 9)
        lean += V(0, 0, -9 * jab)
        poke[4] += 0.20 * jab - 0.13 * pulse(tick, hit - 1, hit + 1, hit + 2, hit + 7) + 0.07 * ring(tick - hit - 5, 5, 18)
        for i in 0..<8 where i != 4 { poke[i] -= 0.09 * off * (1 - thump) }
        crush -= 0.05 * jab
        squash += 0.05 * thump
        stir = x
        bulge += 0.07 * thump
        brow += SIMD2(repeating: 1 - smooth(tick, ends, ends + 8))
        sink(0.85 * pulse(tick, ends - 1, ends + 2, ends + 3, ends + 13))
        rock(3 * ring(tick - ends - 1, 11, 18), 5 * ring(tick - ends - 1, 13, 20))
      } else {
        close(t, weight)
        pivot(t, 90, 124, turn, [0, 2, 1], weight)
        let wind = smooth(t, 104, 130) * weight
        sink(0.55 * wind)
        lean += V(0, 5 * wind + 0.8 * sin(t * 0.97) * wind, 5 * wind)
        body += V(-26, 0, -30) * wind
        poke[4] -= 0.17 * wind
        stir = V(1, 0, -0.3)
        bulge += 0.05 * wind
        brow += SIMD2(repeating: 0.95 * smooth(t, 6, 24) * weight)
      }
    }

    // Pick. The horn is on top, so it comes down from above: rear up on the
    // heel, topple over the front feet, and drive the point in. Then it has
    // to lever itself loose.
    mutating func pick(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(5, collision(beat)), ends = hit + 27
      if struck {
        let was = t - tick, up = smooth(was, 90, 126)
        let go = smooth(tick, 0, hit), home = smooth(tick, hit + 9, ends)
        path.z = (closed(was) + (1.15 - closed(was)) * go) * (1 - home)
        path.y += 0.15 * arc(tick, 0, hit) + 0.17 * go * (1 - smooth(tick, hit + 9, hit + 17))
          + 0.20 * arc(tick, hit + 9, ends)
        air = max(air, go * (1 - smooth(tick, ends - 2, ends)))
        rock(-20 * up * (1 - go), 0)
        let stuck = go * (1 - smooth(tick, hit + 8, hit + 15))
        // Two short wrenches, one to each side.
        let pry = arc(tick, hit + 3, hit + 7) - arc(tick, hit + 6, hit + 10)
        lean += V(42 * stuck - 13 * arc(tick, hit + 9, ends), 6 * pry, 11 * pry)
        horn += 3 * stuck
        tense = max(tense, max(stuck, go * (1 - home)))
        poke[3] += 0.13 * stuck - 0.10 * pulse(tick, hit - 1, hit + 1, hit + 2, hit + 6) + 0.05 * ring(tick - hit - 10, 5, 14)
        sweep += V(0, 0.1, -0.5) * (go * (1 - smooth(tick, hit, hit + 4)))
        crush -= 0.04 * stuck
        body.z -= 40 * abs(pry)
        sink(0.85 * pulse(tick, ends - 1, ends + 2, ends + 3, ends + 13))
        brow += SIMD2(repeating: 1 - smooth(tick, ends, ends + 8))
      } else {
        close(t, weight)
        let dip = pulse(t, 84, 92, 95, 106) * weight, up = smooth(t, 90, 126) * weight
        sink(0.6 * dip)
        lean.x += 7 * dip
        rock(-20 * up + 0.7 * sin(t * 0.71) * up, 0)
        body.z -= 40 * up
        poke[3] += 0.08 * up
        tense = max(tense, 0.6 * up)
        stir = V(0, 1, 0.4)
        bulge += 0.045 * up
        brow += SIMD2(repeating: 0.95 * smooth(t, 6, 24) * weight)
      }
    }

    // Poison Sting. It has no mouth. The thorn is pressed out through the
    // seam between its eyes, so the whole shell wrings itself from behind.
    mutating func sting(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 5))
      let load = pulse(t, 6, 30, 46, 72) * hold, press = smooth(t, 40, 104) * hold
      let aim = smooth(t, 84, 130) * hold, jerk = pulse(h, 0, 3, 5, 18)
      path = .zero
      sink(0.7 * load + 0.45 * press)
      lean += V(6 * load - 9 * press * (1 - aim) + 3 * aim + 8 * jerk - 11 * pulse(h, 5, 11, 13, 30), 0, 0.9 * sin(t * 0.77) * press)
      body.z += -44 * press + 40 * jerk
      stir = normalize(V(0, 0.15, -1 + 2 * smooth(t, 36, 88)))
      bulge += 0.035 * load + 0.09 * press - 0.10 * jerk
      crush += 0.05 * press - 0.07 * jerk
      // Back spikes draw in first, then the arms. All of them kick on release.
      for (k, s) in [(6, Float(34)), (7, 40), (4, 58), (5, 64)] {
        poke[k] += -0.30 * smooth(t, s, s + 26) * hold + 0.17 * jerk + 0.06 * ring(h - 7, 6, 24)
      }
      sweep += V(0, 0.45, -0.25) * aim
      tense = max(tense, 0.4 * press)
      brow += SIMD2(repeating: 0.95 * smooth(t, 6, 30) * hold + 0.9 * pulse(h, 0, 2, 16, 30))
    }

    // String Shot. Three throws, swung from the hip to alternate sides. Then
    // it turns its shoulder to the line and leans on it until it gives.
    mutating func spin(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      path = .zero
      let ready = pulse(t, 3, 24, 34, 46)
      sink(0.6 * ready)
      stir = V(0, 0.05, 1)
      brow += SIMD2(repeating: 0.6 * smooth(t, 8, 30) * (1 - smooth(t, 224, 250)))
      for i in 0..<3 {
        let s = 42 + 31 * Float(i)
        let draw = pulse(t, s - 16, s - 4, s - 1, s + 3), shoot = pulse(t, s - 1, s + 4, s + 7, s + 19)
        let side: Float = i == 1 ? -1 : i == 0 ? 1 : 0.35
        rock(-7 * draw + 5 * shoot, -4 * side * draw)
        lean += V(-3 * draw + 5 * shoot, 17 * side * draw - 7 * side * shoot, 0)
        body.z += -30 * draw + 40 * shoot
        crush += -0.05 * draw + 0.10 * shoot
        bulge += 0.05 * draw + 0.09 * shoot
        bristle += -0.09 * draw + 0.07 * shoot
      }
      let lean0 = smooth(t, 150, 172) * (1 - smooth(t, 214, 220))
      pivot(t, 128, 156, 30, [2, 0, 1], 1 - smooth(t, 214, 224))
      let tug = arc(t, 164, 181) + arc(t, 180, 197) + 1.4 * arc(t, 196, 217)
      sink(0.55 * lean0)
      lean += V(-10 * lean0 - 5 * tug * lean0, 7 * tug * lean0, 5 * lean0 + 4 * tug * lean0)
      hinge = max(hinge, 0.3 * lean0)
      body.z -= (44 + 30 * tug) * lean0
      feet[0].z += 44 * lean0
      feet[2].z -= 30 * lean0
      brow += SIMD2(repeating: 0.45 * lean0)
      bristle -= 0.06 * lean0
      // It gives. Back over the heel, front feet off the grass, thud.
      let snap = pulse(t, 215, 223, 226, 240)
      rock(-17 * snap, 0)
      body.z -= 40 * snap
      // The feet come round with the shell while they are off the ground.
      for i in 0..<3 { feet[i].y += 44 * arc(t, 213 + Float(i), 225 + Float(i)) }
      sink(0.5 * pulse(t, 238, 243, 245, 258))
      lean += V(2.5, 0, 1.2) * ring(t - 241, 14, 40)
      brow -= 0.35 * pulse(t, 215, 220, 246, 262)
    }

    // Harden. It drives its feet in, one, two, three, comes down between
    // them, and locks every spike with a clack from the back to the horn.
    // After that nothing about it moves at all.
    mutating func harden(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (239 / beat.statusDuration)
      path = .zero
      let off = 1 - smooth(t, 196, 228)
      for (i, s) in [Float(6), 26, 46].enumerated() {
        let up = smooth(t, s, s + 11) * (1 - smooth(t, s + 13, s + 16))
        let side: Float = [-1, 1, 0][i], back: Float = i == 2 ? 1 : -0.45
        let deep = smooth(t, s + 13, s + 17) * off, jar = ring(t - s - 16, 6, 18)
        feet[i].y += 128 * up
        feet[i] += V(-34 * side, 0, i == 2 ? -42 : 22) * deep
        lean += V(6 * back * up + 2 * back * jar, 0, -6.5 * side * up - 2 * side * jar)
        body += V(16 * side, -28 * deep, 17 * back)
          * V(up, 1, up)
        body.y -= 12 * jar
      }
      let clench = smooth(t, 62, 84) * (1 - smooth(t, 118, 122))
      for (i, k) in [6, 7, 5, 4, 3].enumerated() {
        let s = 84 + 8 * Float(i)
        poke[k] += -0.34 * smooth(t, 60, 82) * (1 - smooth(t, s, s + 2))
        poke[k] += (0.24 * pulse(t, s, s + 3, s + 4, s + 9) + 0.12 * smooth(t, s, s + 3)) * off
        // Each clack throws the shell a hair towards the other side.
        let kick = ring(t - s, 4.6, 14)
        lean += V([1.1, 1.1, 0, 0, -1.6][i], 0, [-0.9, 0.9, 1.6, -1.6, 0][i]) * kick
      }
      squash += 0.05 * clench + 0.02 * smooth(t, 118, 124) * off
      puff += -0.024 * clench + 0.022 * pulse(t, 118, 122, 126, 160) + 0.007 * smooth(t, 118, 124) * off
      let a = t * 0.16
      stir = V(sin(a), 0, cos(a))
      bulge += 0.05 * clench
      tense = max(tense, smooth(t, 116, 120) * off)
      brow += SIMD2(repeating: 1.05 * clench + 0.9 * smooth(t, 118, 122) * off)
    }

    // Leer and the like. It turns away as if it did not care. Then the
    // eyes come round first, and the rest of it, and it leans in close.
    mutating func stare(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      path = .zero
      let away = smooth(t, 6, 34) * (1 - smooth(t, 58, 68))
      let out = smooth(t, 64, 96) * (1 - smooth(t, 160, 196))
      lean += V(-4 * away + 15 * out, 17 * away - 5 * arc(t, 64, 80), 4 * away)
      sink(0.25 * away + 0.85 * out)
      body.z += 62 * out - 24 * away
      feet[0].z += 24 * out
      feet[1].z += 24 * out
      brow += SIMD2(repeating: -0.25 * away + 1.1 * out)
      // Not a flicker, except that the spikes keep coming.
      for (i, k) in [6, 7, 5, 4, 3].enumerated() {
        poke[k] += 0.16 * smooth(t, 84 + 9 * Float(i), 104 + 9 * Float(i)) * (1 - smooth(t, 156, 186))
      }
      lean.z += 0.6 * sin(t * 1.37) * smooth(t, 110, 140) * out
      sweep += V(0, 0, 0.34) * out
      bulge += 0.045 * out
    }

    // Anything thrown from a distance. It braces, winds up over the heel and
    // stamps, and the stamp is what sends it.
    mutating func cast(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 4))
      let load = pulse(t, 3, 27, 40, 66) * hold, brim = smooth(t, 44, 98) * hold
      let fire = pulse(h, 1, 4, 8, 22)
      path = .zero
      sink(0.7 * load + 0.9 * fire)
      rock(-14 * brim, 0.9 * sin(t * 0.83) * brim)
      lean += V(8 * load + 9 * fire + 2.4 * ring(h - 9, 11, 26), 0, 0)
      body.z += -26 * brim + 30 * fire
      stir = normalize(V(0, 0.1, -1 + 2 * smooth(t, 40, 104)))
      bulge += 0.095 * brim + 0.04 * fire
      crush += -0.05 * brim + 0.08 * fire
      bristle += -0.14 * brim + 0.13 * fire
      sweep += V(0, 0, -0.3) * brim
      brow += SIMD2(repeating: 0.9 * smooth(t, 6, 26) * hold + 0.9 * fire)
    }

    // Its own miss: the swing meets nothing, so it goes on, and on, and the
    // coin has to run down. Someone else's: it opens like a door on its far
    // foot, lets the thing past, and shuts again. It never takes its eyes off.
    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      if attacking {
        let wind = smooth(t, 14, 40) * (1 - smooth(t, 47, 57))
        pivot(t, 10, 42, 34, [0, 2, 1], 1 - smooth(t, 47, 57))
        sink(0.7 * wind)
        let go = smooth(t, 47, 70), home = min(1, max(0, (t - 109) / 27))
        path = V(0, 0.19 * arc(t, 47, 70) + 0.22 * 4 * home * (1 - home), 0.62 * go * (1 - smooth(home, 0, 1)))
        air = max(air, max(smooth(arc(t, 47, 70), 0, 0.4), smooth(4 * home * (1 - home), 0, 0.4)))
        // Turns in the air, a last one on the ground, always the same way.
        spin -= 720 * smooth(t, 47, 62 + 22)
        air = max(air, smooth(t, 66, 70) * (1 - smooth(t, 80, 84)))
        body.y += 26 * smooth(t, 66, 70) * (1 - smooth(t, 80, 84))
        poke[4] += 0.12 * arc(t, 49, 80)
        let left = pulse(t, 70, 80, 82, 107), u = max(0, t - 80)
        let way = 0.4 - 0.17 * u - 0.0026 * u * u
        rock(12 * left * cos(way), 12 * left * sin(way))
        brow += SIMD2(repeating: 0.9 * smooth(t, 6, 24) * (1 - smooth(t, 70, 78)) - 0.4 * pulse(t, 78, 84, 98, 108))
        brow += SIMD2(repeating: 0.8 * smooth(t, 106, 116) * (1 - smooth(t, 134, 144)))
        sink(0.75 * pulse(t, 135, 138, 139, 145))
      } else {
        let open = smooth(t, 48, 68) * (1 - smooth(t, 102, 122))
        let out = pulse(t, 48, 56, 60, 68) + pulse(t, 102, 110, 114, 122)
        // The far foot stays. Near foot and heel swing round it.
        sink(0.45 * pulse(t, 34, 44, 47, 54) + 0.55 * pulse(t, 66, 71, 72, 84) + 0.5 * pulse(t, 120, 125, 126, 136))
        lean += V(-3 * open, 47 * open, -9 * open + 3 * ring(t - 68, 13, 26))
        path = V(-0.30, 0, -0.25) * open
        stance = V(47, 0, 47) * open
        feet[1] += V(0.30, 0, 0.25) * (768 * open)
        feet[0].y += 86 * out
        feet[2].y += 86 * out
        bristle -= 0.10 * open
        brow += SIMD2(0.9, 0.6) * open
      }
    }

    // It does not flinch and it does not hop. The blow shoves it across the
    // grass on three dug-in feet, and it is already glaring again.
    mutating func react(_ beat: BattleBeat, _ weight: Float) {
      let h = beat.impact, t = h - collision(beat)
      // The stage bounces everyone and floats them off when they faint.
      // Only the floating off is wanted.
      let rise = path.y
      path = .zero
      if !beat.status {
        path.z = -0.33 * smooth(t, 1, 9)
        if beat.knockout {
          path.y = rise * smooth(h, 38, 56)
        } else {
          // And then it walks back to where it stood.
          pace(h, h - t + 13, 36, 0.33, 1)
        }
      }
      let ready = smooth(beat.performanceAge, 21, beat.ranged ? 76 : 98)
      let brace = ready * weight * (1 - smooth(t, -1, 3))
      let strain = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let quake = sin(beat.age * 1.07) * strain
      let dent = pulse(t, 0, 2, 5, 13), shove = pulse(t, 1, 5, 11, 22)
      let alive: Float = beat.knockout ? 0 : 1
      sink(0.55 * brace + 0.5 * strain + 0.7 * shove * alive)
      lean += V(5 * brace + 4 * strain - 13 * dent + 7 * shove * alive, 0, -5 * dent + 1.3 * quake)
      body.z -= 44 * dent
      feet[0].z += 30 * brace
      feet[1].z += 30 * brace
      feet[2].z -= 34 * brace
      bristle += 0.05 * brace - 0.12 * strain - 0.10 * dent + 0.15 * pulse(t, 6, 10, 13, 24)
      crush += 0.17 * dent
      squash -= 0.03 * dent
      stir = z
      bulge += 0.05 * brace - 0.05 * dent
      sweep += V(0, 0, 0.5) * dent
      brow += SIMD2(repeating: 0.7 * brace + 0.6 * strain + 1.15 * pulse(t, 0, 2, 26, 38))
      lean += V(2.4 * ring(t - 14, 9, 20), 0, 1.7 * ring(t - 13, 8, 20)) * alive
      guard beat.knockout else { return }
      // Shoved up on its heel, it hangs there, feet searching for the lawn.
      // Then it rolls off the heel onto its back, seesaws, and the feet sag.
      // The shut eyes stay turned to whoever did it.
      let up = smooth(t, 2, 9), over = smooth(t, 13, 27), still = smooth(t, 36, 52)
      let teeter = up * (1 - over)
      rock(-27 * teeter + 3 * sin(t * 0.9) * teeter, 0)
      body.z -= 60 * teeter
      air = max(air, smooth(t, 14, 20))
      body.y -= 200 * over
      body.x -= 230 * over
      let saw = pulse(t, 25, 31, 32, 40) - 0.55 * pulse(t, 36, 42, 43, 51) + 0.2 * pulse(t, 47, 52, 53, 60)
      lean += (V(-8 + 3 * saw, -13, 156 - 17 * saw) - lean) * over
      squash += 0.12 * pulse(t, 23, 26, 27, 35) * over
      // What it lies on is folded underneath.
      poke[3] -= 0.55 * over
      poke[6] -= 0.55 * over
      poke[7] -= 0.55 * over
      let kick = pulse(t, 5, 9, 11, 15) - pulse(t, 10, 14, 15, 19)
      feet[0].y += 40 * kick * teeter
      feet[1].y -= 40 * kick * teeter
      limp += 0.8 * still
      puff -= 0.014 * still
      bulge *= 1 - over
      brow += (SIMD2(repeating: 0.5) - brow) * over
    }

    // It does not jump for joy either. Near foot, stamp. Far foot, stamp.
    // Then it plants itself, throws out every spike and stares the loser down.
    mutating func win(_ t: Float, held: Bool) {
      for (i, s) in [Float(2), 24].enumerated() {
        let up = smooth(t, s, s + 11) * (1 - smooth(t, s + 14, s + 18))
        let jar = pulse(t, s + 16, s + 18, s + 19, s + 26), side: Float = i == 0 ? -1 : 1
        rock(0, -13 * side * up)
        lean += V(-3 * up, 7 * side * up, 0)
        feet[i].y += 60 * up
        body.x += 38 * side * up
        sink(0.75 * jar)
        for k in 3..<8 { poke[k] += 0.05 * ring(t - s - 18, 5, 18) }
        rock(0, 2.4 * side * ring(t - s - 18, 8, 18))
      }
      let proud = smooth(t, 48, 54) * (held ? 1 : 1 - smooth(t, 68, 81))
      sink(0.4 * pulse(t, 44, 48, 49, 54))
      bristle += 0.17 * pulse(t, 48, 52, 54, 64) + 0.10 * proud
      lean += V(6 * proud, 0, 1.6 * ring(t - 51, 4.5, 24))
      body += V(0, 15, 24) * proud
      puff += 0.012 * proud
      brow += SIMD2(repeating: 0.9 * smooth(t, 8, 18) * (held ? 1 : 1 - smooth(t, 66, 80)))
    }
  }

  private struct Shell {
    var q: Q, at: V, stretch: V, path: V

    init(_ m: Motion, _ near: Float) {
      q = CascoonRig.turn(m.lean * V(1, near, near))
      let s = max(-0.18, min(0.3, m.squash)), c = max(-0.12, min(0.24, m.crush))
      stretch = V(1 + 0.42 * s + 0.35 * c, 1 - s + 0.3 * c, 1 + 0.42 * s - c)
      // Lean from the turf by the share that is asked for.
      let foot = V(CascoonRig.heart.x, 0, CascoonRig.heart.z)
      let arm = CascoonRig.heart - foot
      at = CascoonRig.heart + (q.act(arm) - arm) * m.hinge + m.body * V(near, 1, 1) / 768
      path = m.path * V(near, 1, 1)
      // An egg rolls on its own curve. It never sinks into the grass.
      var low: Float = 0
      for (i, axis) in [CascoonRig.x, CascoonRig.y, CascoonRig.z].enumerated() {
        let h = q.act(axis).y * CascoonRig.girth[i]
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
    func act(_ p: V) -> V { at + q.act(p - CascoonRig.heart) * stretch }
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
      let lid = max(-0.4, min(1.15, s == near ? m.brow.x : m.brow.y))
      // Down and a little forward, so the scowl stands out from the shell.
      palette[7 + i] = shell.matrix(shell.q, p, to: shell.act(p + V(-0.12 * s, -0.92, 0.36) * (37 * lid / 768)))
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
      var tip = shell.act(ideal) + soft(late * min(1, grow * grow), 0.085 * min(1, grow)) * (k == 3 ? 1 - 0.9 * m.tense : 1)
      if m.limp > 0 {
        let flat = shell.q.act(aim)
        tip.y -= m.limp * long * (0.35 + 0.35 * max(0, 1 - abs(flat.y)))
      }
      let free = tip
      if k < 3 {
        // Planted: a point on the turf, whatever the shell is doing.
        let hub = V(heart.x, 0, heart.z)
        let round = Q(angle: near * m.stance[part] * rad, axis: y)
        let stand = hub + round.act(V(end.x, 0, end.z) - hub) + m.feet[part] * V(near, 1, 1) / 768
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
        if length_squared(line) > 1e-6 { out = normalize(out + (normalize(line) - out) * (0.85 * (1 - m.air))) }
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
    let frame = event.tick + (hero ? 0 : 331) - lag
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
    // The last horn clack stills the pulse under the silk. Let it return
    // on its own clock as the shell softens, before the feet draw in.
    var heartbeat: Float = 1
    if let b = beat, b.move == .harden, b.side == -near, !b.missed {
      heartbeat -= pulse(b.age, 116, 124, 174, 190)
    }
    var m = Motion(frame, 1 - busy, heartbeat: heartbeat)
    // The painted eye shuts on this same count. Let the brow go with it.
    if current == nil {
      let blink = Float((event.tick - lag + 293 * 13) % (160 + 293 % 53))
      m.brow += 0.6 * pulse(blink, -2, 2, 5, 11) * (1 - busy)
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
          m.pick(b, weight)
        default:
          if b.targetsSelf { m.harden(b, weight) }
          else if b.status { m.stare(b, weight) }
          else if b.ranged { m.cast(b, weight) }
          else { m.swing(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 42 {
          m.win(min(81, (b.impact - 42) * 1.7), held: held)
        }
      }
    } else if event.inBattle {
      if entry >= -30 && entry < 81 { m.enter(max(0, entry)) }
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
    guard joints.count == 41, joints[0].name == "Shell", joints[7].name == "LBrow",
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
