import simd

// Regular #32, Emerald species 32, on the 37 joint bind from skin32. It moves
// like a hare that thinks it is a rhinoceros. It hops, it listens with one
// ear at a time, it thumps, and everything it dislikes gets the horn.
// Choreography is in attack-lane tiles, +X to the camera and +Z to the
// opponent. The performance is mirrored for the far mark, never the bind.
enum Nidoran_MRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func phase(_ t: Float, _ start: Float, _ end: Float) -> Float {
    min(1, max(0, (t - start) / (end - start)))
  }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Stance {
    // Where the body is, and the four prints. Near and far forepaw, near
    // and far hind foot. Paw y is clearance, aim is the way a print faces.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var aim = Array(repeating: Float(0), count: 4)
    var flex = Array(repeating: Float(0), count: 4)
    var heading: Float = 0
    var shift = V(0, -0.010, 0)
    var hips = V.zero
    var ribs = V(-0.02, 0, 0)
    var face = V(0.02, 0.03, 0)
    var gape: Float = 0.05
    var nose: Float = 0
    var blink: Float = 0
    var squint: Float = 0
    // Raise, sweep back, and turn of the cup. Near ear, then far ear.
    var ears = [V(0.14, -0.10, 0), V(0.10, -0.04, 0)]
    var bristle: Float = 0
    var limp: Float = 0

    mutating func ear(_ a: V, _ w: Float) {
      ears[0] += a * w
      ears[1] += a * w
    }

    init(_ tick: Int, _ quiet: Float) {
      // Quick shallow breaths. Every fourth one is a proper sigh.
      let b = Float(tick % 296)
      let c = b.truncatingRemainder(dividingBy: 74)
      let deep: Float = b >= 222 ? 1.7 : 1
      let breath = pulse(c, 0, 25, 31, 66) * deep
      let t = Float(tick % 547)
      let scan = pulse(t, 31, 39, 84, 97) * quiet
      let answer = pulse(t, 56, 63, 116, 127) * quiet
      let perk = pulse(t, 122, 129, 143, 166) * quiet
      let sniff = pulse(t, 170, 194, 238, 262) * quiet
      let twitch =
        (pulse(t, 184, 187, 188, 192) + pulse(t, 194, 197, 198, 203) + 0.7 * pulse(t, 206, 209, 210, 215)
          + pulse(t, 226, 229, 230, 235) + pulse(t, 466, 469, 470, 475)
          + 0.8 * pulse(t, 477, 480, 481, 486)) * quiet
      let tap = pulse(t, 288, 299, 302, 310) + 0.8 * pulse(t, 311, 319, 321, 328)
      let toss = pulse(t, 336, 349, 353, 371) * quiet
      let dip = pulse(t, 322, 334, 337, 347) * quiet
      let glance = pulse(t, 401, 419, 482, 508) * quiet
      shift += V(-0.024 * pulse(t, 280, 294, 318, 340) * quiet, 0.008 * breath, 0.014 * sniff)
      shift += V(0.018 * glance, -0.018 * dip + 0.010 * toss, -0.012 * dip)
      ribs += V(-0.030 * breath + 0.075 * sniff - 0.06 * toss, 0.055 * glance, 0)
      face += V(0.018 * breath + 0.16 * sniff - 0.045 * twitch, -0.10 * sniff, 0.05 * sniff)
      face += V(0.13 * dip - 0.30 * toss - 0.05 * perk, 0.10 * toss, 0.08 * toss)
      face += V(-0.02, 0.36, -0.11) * glance
      face += V(0, 0.09 * scan - 0.13 * answer, 0.06 * scan - 0.05 * answer)
      nose = twitch
      // One ear swings back to a noise, then the other checks it.
      ears[0] += V(-0.10, 0.52, 0.34) * scan + V(0.30, -0.16, 0) * perk
      ears[1] += V(-0.06, 0.46, 0.30) * answer + V(0.32, -0.18, 0) * perk
      ear(V(-0.16, 0.20, 0), sniff)
      ear(V(-0.10, 0.30, 0), toss)
      ears[1] += V(0.06, 0.38, 0.28) * glance
      ears[0] += V(0.17, -0.20, -0.10) * glance
      ear(V(-0.030, 0.026, 0), breath)
      bristle = 0.55 * toss + 0.05 * breath
      squint = 0.24 * toss
      blink = quiet * (pulse(t, 118, 120, 122, 127) + pulse(t, 262, 264, 266, 272)
        + pulse(t, 398, 400, 402, 408) + pulse(t, 409, 411, 412, 418))
      paw[0] = V(0.012, 0.075, 0.055) * (tap * quiet)
    }

    mutating func coil(_ w: Float) {
      shift += V(0, -0.058, -0.062) * w
      hips += V(-0.10, 0, 0) * w
      ribs += V(0.10, 0, 0) * w
      face.x += 0.05 * w
      ear(V(-0.14, 0.46, 0), w)
      bristle += 0.5 * w
      squint += 0.2 * w
    }

    // One rabbit hop. The forepaws reach and touch first. Both hind feet
    // push off together, swing through and land beside them. A new hop may
    // start from any sample of the last one, and a turn rides along.
    mutating func hop(to end: V, _ u: Float, height: Float, stride: Float, facing: Float? = nil) {
      guard u > 0 else { return }
      let air = arc(u)
      track += (end - track) * (0.35 * u + 0.65 * smooth(u, 0, 1))
      track.y += height * air
      let face = facing ?? heading
      heading += (face - heading) * smooth(u, 0.05, 0.88)
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 0.03 : -0.03
        let a = phase(u, (fore ? 0.03 : 0.17) + lead, (fore ? 0.80 : 0.97) + min(0, lead))
        let swing = arc(a)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height * (fore ? 1.05 : 0.86) + (fore ? 0.09 : 0.05) * abs(stride)) * swing
        paw[i].z += stride * (fore ? 0.12 * swing : -0.17 * sin(.pi * min(1, a * 1.7)) * (1 - a))
        aim[i] += (face - aim[i]) * smooth(a, 0.05, 0.95)
        flex[i] += (fore ? 0.35 : 0.85) * swing * min(1, abs(stride)) * (1 - a)
      }
      let rock = sin(2 * .pi * u) * min(1, abs(stride)) * (stride < 0 ? -1 : 1)
      hips.x -= 0.25 * rock
      ribs.x -= 0.21 * rock
      // The head stays level while the back seesaws under it.
      face_level(0.13 * rock)
    }

    private mutating func face_level(_ x: Float) { face.x += x }

    // Both hind heels hit the turf together.
    mutating func thump(_ t: Float, _ at: Float, _ w: Float) {
      let lift = pulse(t, at - 13, at - 5, at - 4, at) * w
      let hit = pulse(t, at - 1, at + 1, at + 2, at + 11) * w
      shift += V(0, 0.018 * lift - 0.030 * hit, 0.016 * lift)
      hips.x += 0.13 * lift - 0.05 * hit
      for i in 2..<4 {
        paw[i].y += 0.088 * lift
        flex[i] += 0.42 * lift
      }
      ear(V(0.16, -0.05, 0), lift)
      ear(V(-0.24, 0.10, 0), hit)
      bristle += 0.5 * hit
    }

    mutating func attack(_ b: BattleBeat, _ wait: Float) {
      let name = b.move.rawValue
      switch name {
      case "double kick", "low kick": mule(b, wait)
      case "peck": jab(b, wait)
      default: gore(b, wait)
      }
      let h = b.missed ? -1 : b.impact
      let abort = b.missed ? phase(b.age, 97, 142) : phase(b.age, 211, 262)
      if abort > 0 && h < 0 {
        // No contact. Pull up, look foolish for a moment, hop home.
        hop(to: .zero, abort, height: 0.12, stride: heading > 1 ? 0.5 : -0.5, facing: 0)
        face.y += 0.30 * arc(abort)
        ears[0] += V(-0.1, 0.4, 0) * arc(abort)
      }
    }

    // The horn. Scrape, lower it, two short hops into range and a held
    // crouch. HP releases the last spring, which ends in an upward rip.
    mutating func gore(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let name = b.move.rawValue
      let bite = b.move == .bite || name == "crunch"
      let quick = b.move == .quickAttack || b.move == .pursuit || name == "thief"
      let ram = b.move == .headbutt || b.move == .facade
      let slash = b.move == .scratch || b.move == .cut || b.move == .furyCutter
      let late = b.move == .tackle && b.side < 0
      let delay: Float = b.move == .pursuit || b.move == .facade ? 7 : ram ? 6 : slash ? 3 : 4
      let start: Float = ram || bite ? 30 : quick ? 82 : late ? 88 : 98
      let end: Float = ram || bite ? 84 : quick ? 128 : late ? 190 : 174
      let mid = start + 0.47 * (end - start)
      let snap = smooth(h, 0, delay)
      let before = wait * (1 - snap)
      let ready = smooth(t, mid, end) * before
      let low = smooth(t, 8, 30) * before

      // Two pulls at the turf with the near forepaw.
      let scrape = pulse(t, 7, 13, 14, 21) + (start > 60 ? pulse(t, 27, 34, 35, 42) : 0)
      let drag = pulse(t, 15, 23, 24, 28) + (start > 60 ? pulse(t, 36, 45, 46, 51) : 0)
      paw[0] += V(0, 0.085, 0.085) * (scrape * before) + V(0, 0, -0.075) * (drag * before)
      coil(0.7 * pulse(t, 5, 22, start, start + 16) * before)
      if start > 60 { thump(t, start - 14, before) }

      let sideways: Float = quick ? -0.40 : late ? 0.20 : 0.10
      hop(to: V(sideways, 0, 0.45), phase(t, start, mid), height: quick ? 0.10 : 0.17, stride: 1)
      hop(to: V(0, 0, bite ? 0.86 : 0.80), phase(t, mid + 3, end), height: quick ? 0.09 : 0.15, stride: 1)
      heading += (quick ? 0.30 : -0.10) * pulse(t, start, mid, mid + 4, end) * before
      // Loaded. The haunches sink and the rump wriggles like a cat's.
      let wriggle = sin(t * 0.33) * smooth(t, end - 6, end + 12) * before
      shift += V(0.010 * wriggle, -0.048, -0.050) * ready
      hips += V(-0.10, 0.05 * wriggle, 0.045 * wriggle) * ready
      ribs.x += 0.10 * ready
      face.x += (bite ? -0.05 : 0.17) * ready + 0.12 * low
      ear(V(-0.20, 0.72, 0), 0.75 * ready + 0.25 * low)
      bristle += 0.7 * ready
      squint += 0.34 * max(low, ready)

      let drive = late && !b.missed ? phase(b.contact ?? 0, 0, 5) : phase(h, 0, delay)
      let reach: Float = bite ? 1.36 : 1.25
      hop(to: V(0, 0, reach), drive, height: 0.075, stride: 0.75)
      let strike = snap * (1 - smooth(h, delay + 2, delay + 9))
      let rip = pulse(h, delay - 2, delay + 3, delay + 5, delay + 12)
      shift += V(0, -0.02, 0.10) * strike
      hips.x += 0.10 * strike - 0.16 * rip
      ribs.x += 0.12 * strike - 0.24 * rip
      ear(V(-0.26, 0.92, 0), strike)
      bristle += 0.6 * strike + 0.4 * rip
      squint += 0.35 * strike
      if bite {
        let shut = pulse(h, 2, 4, 11, 15)
        let shake = sin((h - 5) * 1.05) * pulse(h, 5, 7, 10, 13)
        gape += 0.42 * ready + 0.30 * pulse(h, -1, 1, 2, 4) - (0.05 + gape) * 0.9 * shut
        face += V(0.12, 0, 0) * strike + V(-0.10, 0.34, 0.20) * shake
      } else if slash {
        // A sidelong swing of the horn, near to far.
        let wind = ready * (1 - snap), swing = pulse(h, 0, delay + 1, delay + 2, delay + 11)
        face += V(0.05, 0.46, -0.24) * wind + V(-0.04, -0.58, 0.32) * swing
        ribs.y += 0.16 * wind - 0.20 * swing
      } else {
        face += V(0.20, 0, 0) * strike + V(-0.62, -0.12, 0.10) * rip
        gape += 0.10 * rip
        paw[0].y += 0.09 * rip
        paw[1].y += 0.07 * rip
      }
      // Kick off the opponent and come down on all fours, ears last.
      let back = phase(h, delay + 6, 29)
      hop(to: .zero, back, height: 0.22, stride: -0.8)
      let land = pulse(h, 26, 30, 31, 37)
      coil(0.55 * land)
      face.x += 0.10 * arc(back)
      ear(V(0.26, -0.3, 0), arc(back))
    }

    // Peck is a horn prick here. A bouncing approach, the head cocked to
    // one side and then the other to judge the distance, and one quick stab.
    mutating func jab(_ b: BattleBeat, _ wait: Float) {
      let t = b.age
      let h = b.missed ? -1 : b.impact
      let snap = smooth(h, 0, 4)
      let before = wait * (1 - snap)
      coil(0.6 * pulse(t, 8, 26, 30, 42) * before)
      hop(to: V(0.13, 0, 0.42), phase(t, 30, 54), height: 0.20, stride: 0.9)
      hop(to: V(-0.02, 0, 0.84), phase(t, 56, 80), height: 0.17, stride: 0.9)
      let aim = smooth(t, 76, 92) * before
      let one = pulse(t, 84, 91, 103, 110) * before
      let two = pulse(t, 106, 112, 126, 134) * before
      let stand = 0.5 - 0.5 * cos((t - 92) * 0.11)
      shift += V(0, -0.030 + 0.012 * stand, -0.045) * aim
      ribs.x += 0.05 * aim
      face += V(0.10, 0, 0) * aim + V(0, 0.24, 0.26) * one + V(0, -0.22, -0.25) * two
      ears[0] += V(0.18, -0.2, 0) * one + V(-0.1, 0.3, 0) * two
      ears[1] += V(-0.1, 0.3, 0) * one + V(0.18, -0.2, 0) * two
      bristle += 0.45 * aim
      hop(to: V(0, 0, 1.24), phase(h, 0, 4), height: 0.10, stride: 0.6)
      let stab = snap * (1 - smooth(h, 6, 11))
      let flick = pulse(h, 5, 8, 9, 16)
      shift += V(0, 0.015, 0.11) * stab
      hips.x += 0.20 * stab - 0.10 * flick
      ribs.x += 0.16 * stab - 0.16 * flick
      face.x += 0.20 * stab - 0.42 * flick
      ear(V(-0.22, 0.85, 0), stab)
      bristle += 0.6 * stab
      squint += 0.4 * stab
      hop(to: V(0.16, 0, 0.55), phase(h, 9, 20), height: 0.15, stride: -0.7)
      hop(to: .zero, phase(h, 20, 32), height: 0.11, stride: -0.6)
      coil(0.35 * pulse(h, 29, 32, 32, 37))
    }

    // Turn tail in the air, land with the haunches loaded and let go with
    // the near heel, then with both. The forepaws never leave their prints.
    mutating func mule(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let double = b.move == .doubleKick
      let one: Float = 7
      let two: Float = 19
      let last = b.knockout || !double ? one : two
      let before = wait * (1 - smooth(h, 0, 5))
      coil(0.8 * pulse(t, 4, 22, 25, 38) * before)
      hop(to: V(0.10, 0, 0.44), phase(t, 25, 44), height: 0.14, stride: 1)
      hop(to: V(0, 0, 1.02), phase(t, 47, 70), height: 0.21, stride: 0.6, facing: 2.95)
      let set = smooth(t, 60, 74) * wait * (1 - smooth(h, last, last + 5))
      let hold = set * (1 - smooth(h, 0, 4))
      // Look back along the flank at the target, drumming one heel.
      face += V(0.02, 0.52, -0.16) * hold
      ribs.y += 0.16 * hold
      ears[0] += V(0.05, 0.62, 0.2) * hold
      ears[1] += V(-0.1, 0.45, 0) * hold
      shift += V(0, -0.045, 0.012) * hold
      squint += 0.3 * hold
      let drum = pulse(t, 82, 87, 88, 92) + pulse(t, 95, 100, 101, 105) + pulse(t, 134, 139, 140, 144)
      paw[2].y += 0.055 * drum * hold

      func kick(_ i: Int, _ at: Float, _ height: Float, _ side: Float) {
        let out = pulse(h, at - 5, at, at + 1, at + 7)
        let draw = pulse(h, at - 8, at - 5, at - 4, at - 1)
        paw[i] += V(side, height, 0.47) * out
        paw[i] += V(0, 0.07, -0.10) * draw
        flex[i] += 1.25 * out + 0.5 * draw
      }
      let both = last == one
      kick(2, one, 0.27, -0.12)
      if both { kick(3, one, 0.25, 0.12) }
      if last == two {
        kick(2, two, 0.53, -0.11)
        kick(3, two, 0.50, 0.11)
      }
      let low = pulse(h, one - 6, one, one + 1, one + 7)
      let high = last == two ? pulse(h, two - 7, two, two + 1, two + 7) : both ? low : 0
      let buck = max(low * 0.55, high)
      shift += V(0, 0.105, -0.055) * buck
      hips.x += 0.50 * buck
      ribs.x += 0.28 * buck
      face.x -= 0.20 * buck
      ear(V(0.10, -0.55, 0), buck)
      bristle += 0.8 * buck
      squint += 0.4 * buck
      gape += 0.12 * buck
      shift.y -= 0.05 * pulse(h, one + 3, one + 6, one + 7, two - 5) * (both ? 0 : 1)
      hop(to: .zero, phase(h, last + 4, 34), height: 0.20, stride: 0.7, facing: 0)
      coil(0.4 * pulse(h, 31, 34, 34, 37))
    }

    // Kick dirt the way a rabbit does. Whisk round, throw it with
    // alternate hind feet and whisk back to look at the result.
    mutating func scuff(_ a: Float, _ w: Float) {
      coil(0.5 * pulse(a, 2, 10, 12, 22) * w)
      hop(to: V(0, 0, 0.10), phase(a, 12, 36) * w, height: 0.13, stride: 0.5, facing: 2.9 * w)
      let set = pulse(a, 30, 40, 98, 112) * w
      face += V(0.05, 0.42, -0.12) * set
      ears[0] += V(0, 0.55, 0) * set
      ears[1] += V(-0.12, 0.40, 0) * set
      for (n, at) in [Float(50), 63, 76, 88].enumerated() {
        let i = n.isMultiple(of: 2) ? 2 : 3
        let gather = pulse(a, at - 12, at - 6, at - 5, at - 2) * w
        let fling = pulse(a, at - 4, at + 2, at + 3, at + 11) * w
        paw[i] += V(0, 0.05, -0.12) * gather + V(0, 0.17, 0.26) * fling
        flex[i] += 0.3 * gather + 1.1 * fling
        shift += V((i == 2 ? -0.014 : 0.014), 0.012, -0.012) * fling
        hips += V(0.10, 0, i == 2 ? 0.07 : -0.07) * fling
        ear(V(-0.10, 0.10, 0), fling)
      }
      bristle += 0.5 * set
      hop(to: .zero, phase(a, 106, 132) * w, height: 0.13, stride: 0.5, facing: 0)
      let smug = pulse(a, 130, 142, 160, 182) * w
      face += V(-0.12, 0.10, 0.10) * smug
      ear(V(0.18, -0.15, 0), smug)
    }

    // Sight down the horn and snap a barb off the end of it.
    mutating func sting(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let dip = pulse(t, 8, 38, 47, 74) * w
      let sight = smooth(t, 62, 104) * w * (1 - smooth(h, 0, 4))
      let shot = pulse(h, 0, 4, 6, 18)
      let kick = pulse(h, 6, 10, 11, 24)
      coil(0.7 * dip)
      face += V(0.24, 0.10, 0) * dip
      let rattle = sin(t * 0.9) * dip
      bristle += 1.0 * dip + 0.10 * rattle + 0.5 * sight
      shift += V(0, -0.032, -0.055) * sight + V(0, 0.008, 0.115) * shot + V(0, 0, -0.045) * kick
      ribs.x += 0.09 * sight + 0.08 * shot - 0.10 * kick
      hips.x += 0.10 * shot
      face += V(0.02, 0, 0) * sight + V(0.12, 0, 0) * shot + V(-0.26, 0, 0.05) * kick
      squint += 0.42 * sight + 0.3 * shot
      ear(V(-0.12, 0.62, 0), sight)
      ear(V(-0.24, 0.85, 0), shot)
      ear(V(0.22, -0.25, 0), kick)
      bristle += 0.7 * shot
    }

    // Everything thrown from a distance, and every threat.
    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let name = b.move.rawValue
      let stare = b.move == .leer || name == "flatter" || name == "attract"
      let voice = b.move == .growl || b.move == .supersonic || b.move == .roar || b.move == .screech
      let charge = pulse(a, 8, 40, 58, 92) * w
      let force = min(1, max(0, b.force)) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 4, 10, 27)
      let wait = b.status ? 0 : smooth(a, 70, 112) * w * (1 - smooth(b.impact, 0, 3))
      let out = max(force, shot)
      if stare {
        // Slow and very flat. Both cups swing round on the opponent.
        shift += V(0, -0.058, 0.055) * out
        ribs.x += 0.10 * out
        hips.x += 0.05 * out
        face += V(0.06, -0.02, -0.18 * pulse(a, 104, 122, 140, 160)) * out
        ear(V(0.20, -0.52, -0.25), out)
        squint += 0.46 * out
        bristle += 0.8 * out
        paw[0] += V(0, 0.05 * arc(phase(a, 74, 92)), 0.07 * pulse(a, 74, 92, 160, 190)) * w
        return
      }
      coil(0.75 * charge)
      let shiver = sin(a * 1.13) * (0.5 * wait + out)
      if voice {
        let yap = 0.5 - 0.5 * cos(a * 0.47)
        shift += V(0, -0.020, 0.040) * out
        ribs.x += 0.05 * out
        face += V(-0.16 - 0.06 * yap, 0, 0.03 * shiver) * out
        gape += (0.20 + 0.26 * yap) * out
        ear(V(-0.05, 0.40 + 0.08 * yap, 0), out)
        squint += 0.3 * out
        bristle += 0.7 * out
      } else {
        // Brace on splayed toes and let it leave by the horn and barbs.
        shift += V(0, -0.038, -0.03) * wait + V(0, -0.020, 0.075) * out
        hips.x += 0.05 * wait + 0.09 * out
        ribs.x += 0.08 * wait + 0.06 * out
        face += V(0.13, 0, 0) * wait + V(-0.08, 0, 0.012 * shiver) * out
        gape += 0.05 * wait + 0.26 * out
        ear(V(0.20, 0.12, 0), wait)
        ear(V(-0.10, 0.62, 0), out)
        squint += 0.25 * wait + 0.35 * out
        bristle += 0.6 * wait + out + 0.08 * shiver
      }
    }

    // Draw the breath in off the floor, thump at the bottom of it, and
    // bring the horn up into the light.
    mutating func focus(_ a: Float, _ w: Float) {
      let load = pulse(a, 12, 88, 106, 116) * w
      let rise = pulse(a, 116, 132, 166, 206) * w
      let snap = pulse(a, 126, 133, 134, 150) * w
      coil(0.9 * load)
      face += V(0.24, 0, 0) * load + V(-0.24, 0, 0) * rise + V(-0.20, 0, 0) * snap
      thump(a, 113, w)
      shift += V(0, 0.026, 0.02) * rise
      ribs.x -= 0.12 * rise
      ear(V(0.34, -0.22, 0), rise)
      blink = max(blink, 0.95 * pulse(a, 34, 48, 100, 112) * w)
      squint += 0.35 * rise
      bristle += 0.35 * load + 0.9 * rise + 0.3 * snap
    }

    // Ears flat along the back, feet under, every barb on end.
    mutating func guardUp(_ b: BattleBeat, _ w: Float) {
      let hold = pulse(b.age, 14, 52, b.statusDuration - 60, b.statusDuration - 18) * w
      let brace = pulse(b.age, 96, 104, 108, 130) * w
      shift += V(0, -0.078, -0.03) * hold
      ribs.x += 0.17 * hold
      face += V(0.26, 0, 0) * hold
      ear(V(-0.44, 0.74, 0), hold)
      bristle += 1.1 * hold + 0.4 * brace
      squint += 0.4 * hold
      shift.y -= 0.014 * brace
      for i in 0..<4 { paw[i].z += (i < 2 ? -0.045 : 0.05) * hold }
    }

    // Two hind-foot scoops before the plunge. The move owns the body
    // from there to the breach.
    mutating func dig(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let first = pulse(a, 2, 11, 14, 22) * w
      let second = pulse(a, 14, 23, 25, 33) * w
      shift += V(0, -0.05, 0.02) * (first + second)
      ribs.x += 0.16 * (first + second)
      face.x += 0.30 * (first + second)
      paw[0] += V(0, 0.09, 0.09) * arc(phase(a, 2, 12)) + V(0, 0, -0.10) * second
      paw[1] += V(0, 0.09, 0.09) * arc(phase(a, 13, 24)) + V(0, 0, -0.10) * first
      ear(V(-0.25, 0.95, 0), w * smooth(a, 0, 14))
      let breach = pulse(b.impact, 0, 3, 10, 22)
      face.x -= 0.35 * breach
      ear(V(0.35, -0.8, 0), breach)
      bristle += breach
    }

    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let down = pulse(b.age, 16, 62, end - 56, end - 14) * w
      let sleep = pulse(b.age, 58, 82, end - 72, end - 54) * w
      let snore = sin(b.age * 0.082) * sleep
      shift += V(0, -0.115 + 0.007 * snore, -0.02) * down
      ribs.x += (0.04 - 0.022 * snore) * down
      face += V(0.30 - 0.02 * snore, 0.18, 0.10) * down
      ears[0] += V(-0.74, 0.50, 0) * down
      ears[1] += V(-0.68, 0.62, 0) * down
      ears[1] += V(0.20, -0.10, 0) * pulse(b.age, 108, 111, 112, 119) * w
      blink = max(blink, sleep, 0.5 * down)
      nose += 0.6 * max(0, snore)
      gape -= 0.05 * down
      limp = max(limp, 0.6 * down)
      for i in 0..<2 { paw[i].z += 0.05 * down }
      // Wake with a start, ears first.
      let wake = pulse(b.age, end - 58, end - 48, end - 40, end - 20) * w
      ear(V(0.42, -0.3, 0), wake)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // A sideways hare's jump, watching the attacker go by below.
        let go = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        track.y = 0.17 * arc(go) + 0.10 * arc(back)
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<4 {
          let late = Float(i) * 0.04
          let u = phase(go, late, late + 0.85), v = phase(back, late, late + 0.85)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.23 * arc(u) + 0.14 * arc(v)
          flex[i] = 0.4 * (arc(u) + arc(v))
        }
        let air = arc(go), out = pulse(b.age, 49, 84, 97, 138)
        ribs += V(0.02, 0, moved.x < 0 ? 0.16 : -0.16) * air
        face += V(0.05, moved.x < 0 ? 0.42 : -0.42, 0) * out
        ear(V(0.30, -0.10, 0), air)
        bristle += 0.5 * out
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow: delay = 6
      case .bite, .thunderShock, .peck: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .doubleKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let ease = 1 - smooth(h, 29, 37)
      let brace = smooth(b.performanceAge, 32, 101) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let blow = pulse(t, 0, 2, 5, 12) * ease
      let toss = pulse(t, 2, 7, 9, 18) * ease
      let sag = pulse(t, 9, 15, 17, 27) * ease
      let shake = sin((t - 19) * 1.25) * pulse(t, 18, 21, 25, 31) * ease * (b.knockout ? 0 : 1)
      // It backs into its own barbs and keeps the horn between them.
      shift += V(0, -0.040, -0.045) * brace + V(-0.02, -0.03, -0.04) * blow
      shift.y -= 0.035 * press + 0.050 * sag
      hips += V(-0.05, 0, 0) * brace + V(0.08, 0.16, -0.12) * blow
      ribs += V(0.09, 0, 0) * brace + V(-0.22, -0.18, 0.16) * blow + V(0.12, 0.05, -0.06) * sag
      ribs += V(-0.05, 0, 0) * press
      face += V(0.10, 0, 0) * brace + V(-0.40, 0.34, 0.26) * toss + V(0.20, -0.16, -0.12) * sag
      face += V(0.08, -0.14, 0.10) * press + V(0, 0.22, 0.20) * shake
      ears[0] += V(-0.10, 0.42, 0) * brace + V(-0.45, 0.70, 0) * blow + V(0.35, -0.5, 0) * toss
      ears[1] += V(-0.10, 0.34, 0) * brace + V(-0.40, 0.55, 0) * blow + V(0.42, -0.6, 0) * toss
      ear(V(-0.42, 0.42, 0), sag)
      ear(V(-0.28, 0.50, 0), press)
      gape += 0.34 * blow + 0.10 * press + 0.12 * sag
      squint += 0.32 * brace
      bristle += 0.8 * brace + 0.7 * press - 0.5 * toss
      blink = max(blink, max(pulse(t, 0, 2, 10, 17) * ease, 0.55 * press))
      track = moved
      if !b.status && h >= 0 {
        // Find where the move's own shove touches down. Skip back to those
        // prints, stand through the stagger and hop home in two beats.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let spring = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 23, 36)
        for i in 0..<4 {
          let fore = i < 2
          let u = phase(out, fore ? 0 : 0.14, fore ? 0.84 : 1)
          let v = phase(home, fore ? 0 : 0.16, fore ? 0.82 : 1)
          paw[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = ((fore ? 0.15 : 0.09) * arc(u) + 0.09 * arc(v)) * spring
          flex[i] = 0.4 * (arc(u) + arc(v)) * spring
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = (0.06 * arc(out) + 0.06 * arc(home)) * spring + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // The hind legs fold first and sit it down. It tries to hold the horn
    // up, the chin drops, and the ears settle one after the other.
    mutating func faint(_ t: Float) {
      let rump = smooth(t, 5, 15)
      let chest = smooth(t, 11, 22)
      let fight = pulse(t, 9, 14, 16, 22)
      let chin = smooth(t, 16, 26)
      let bump = pulse(t, 25, 27, 28, 32)
      shift += (V(0.02 * chest, -0.085 * rump - 0.095 * chest, -0.01) - shift) * rump
      hips += (V(-0.10 * (rump - chest), 0.10, -0.24 * chest) - hips) * rump
      ribs += (V(-0.10 * (rump - chest) + 0.02, 0.05, -0.20 * chest) - ribs) * rump
      face += (V(-0.14 * fight + 0.33 * chin - 0.04 * bump, 0.20 * chin, -0.20 * chin) - face) * rump
      gape += (0.02 + 0.22 * fight + 0.10 * chin - gape) * rump
      blink = max(blink * (1 - rump), max(0.45 * rump, chin))
      squint *= 1 - rump
      nose *= 1 - rump
      bristle += (-0.3 - bristle) * chest
      ears[0] += (V(-0.98, 0.30, 0) - ears[0]) * smooth(t, 15, 27)
      ears[1] += (V(-0.90, 0.52, 0) - ears[1]) * smooth(t, 19, 33)
      limp = max(limp, 0.4 * rump + 1.8 * chest)
    }

    // Beat somebody: a thump and two tosses of the horn. When the trainer
    // celebrates it does a proper binky, kicking out sideways in the air.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        coil(pulse(t, 0, 9, 11, 16) * w)
        let u = phase(t, 13, 39)
        let air = arc(u) * w
        let twist = pulse(t, 17, 25, 27, 37) * w
        track.y += 0.34 * air
        for i in 0..<4 {
          let near: Float = i.isMultiple(of: 2) ? 1 : -1
          paw[i].y += (0.34 + (i < 2 ? 0.10 : 0.03)) * air
          paw[i] += (i < 2 ? V(0, 0, 0.06) : V(0.13, 0.05 * near, -0.17)) * twist
          flex[i] += (i < 2 ? 0.4 : 1.0) * twist
        }
        hips += V(0.16, -0.38, -0.26) * twist
        ribs += V(-0.10, 0.26, 0.20) * twist
        face += V(-0.18, 0.20, 0.12) * twist
        ear(V(0.10, 0.18, 0), air)
        coil(0.6 * pulse(t, 37, 40, 41, 49) * w)
        thump(t, 63, w)
        let proud = pulse(t, 46, 56, 74, 90) * w
        face += V(-0.20, 0.05, 0.05) * proud
        ribs.x -= 0.08 * proud
        ear(V(0.30, -0.24, 0), proud)
        gape += 0.22 * pulse(t, 48, 53, 60, 68) * w
        blink = max(blink, 0.9 * pulse(t, 52, 56, 64, 69) * w)
        bristle += 0.5 * proud
        return
      }
      thump(t, 14, w)
      let up = pulse(t, 18, 28, 56, 72) * w
      let first = pulse(t, 20, 27, 29, 38) * w
      let second = pulse(t, 36, 43, 45, 55) * w
      shift.y += 0.014 * up
      ribs.x -= 0.09 * up
      face += V(-0.10, 0, 0) * up + V(-0.30, 0.16, 0.12) * first + V(-0.30, -0.16, -0.12) * second
      ear(V(0.26, -0.2, 0), up)
      gape += 0.20 * (first + second)
      bristle += 0.7 * up
      squint += 0.2 * up
    }

    // Tucked in the ball with the ears wrapped, then all four feet and,
    // a moment later, both ears.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -17, -1)
      shift.y -= 0.03 * folded
      ribs.x += 0.20 * folded
      face.x += 0.34 * folded
      ear(V(-0.40, 0.95, 0), folded)
      for i in 0..<4 {
        paw[i].y += 0.10 * folded
        paw[i].z += (i < 2 ? -0.09 : 0.11) * folded
        flex[i] += 0.6 * folded
      }
      coil(0.75 * pulse(t, -4, 1, 2, settle))
      let shake = sin(t * 1.15) * pulse(t, 11, 15, 22, 31)
      face += V(0, 0.16, 0.26) * shake
      ear(V(0.30, -0.18, 0), pulse(t, 20, 30, 38, 58))
      bristle += 0.9 * pulse(t, 6, 14, 24, 46)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, as it stood some frames ago.
  // Ears and barbs are drawn from the difference between two samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var fadeLift: Float = 0
    var submerged = false
  }

  private static func sample(_ event: Encounter, hero: Bool, lag: Float) -> Sample {
    let actor: Float = hero ? 1 : -1
    var shot = event.inBattle ? event.shot : nil
    if let b = shot, lag > 0 {
      if let c = b.contact, c >= lag {
        shot?.contact = c - lag
      } else {
        shot?.contact = nil
        shot?.age = max(0, b.age - (lag - (b.contact ?? 0)))
      }
    }
    let finish = hero ? event.finish?.cheer ?? 0 : 0
    let cheer = finish > 0 ? max(0.001, finish - lag) : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 74, 92)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 16) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        fadeLift = smooth(b.impact, 31, 44)
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .dig:
          out.submerged = true
          out.stance.dig(b, weight)
        case .rest, .recover:
          out.stance.rest(b, weight)
        case .sandAttack, .mudSlap, .mudSport:
          out.stance.scuff(b.age, weight)
        case .poisonSting:
          out.stance.sting(b, weight)
        case .focusEnergy, .bulkUp, .howl, .swordsDance, .meditate, .calmMind:
          out.stance.focus(b.age, weight)
        case .harden, .defenseCurl, .protect, .substitute, .block, .lightScreen, .reflect, .bide:
          out.stance.guardUp(b, weight)
        default:
          if b.ranged {
            // Lean over four planted paws, however far the move would slide.
            out.stance.shift += moved * (0.07 / max(0.07, length(moved)))
            out.stance.cast(b, weight)
          } else {
            out.stance.attack(b, weight)
          }
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 32
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        out.stance.heading += -actor * atan2(sin(root.yaw), cos(root.yaw)) * motion
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 10 : 14) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot turns and hops the root by itself. Keep only the
      // part of the turn that happens in the air.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 37, joints[13].name == "Head", joints[21].name == "LArm",
      joints[30].name == "Quills", joints[34].name == "REar3", joints[36].name == "RQuill"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 7)
    let frame: M
    if now.submerged {
      // The burrow owns the body from the plunge to the breach.
      frame = matrix_identity_float4x4
    } else {
      // The field turns, tilts and lifts the root after skinning. Undo all
      // of it and solve on a level floor that faces down the lane.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let unyaw = Q(angle: -root.yaw, axis: up)
      frame = transform(
        unpitch * unyaw, .zero,
        unpitch.act(unyaw.act(track - delta) - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now.stance, late.stance, later.stance, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Linear part about a pivot, for flesh that gives and barbs that grow.
  private static func about(_ p: V, _ m: simd_float3x3) -> M {
    let c = p - m * p
    return M(SIMD4(m.columns.0, 0), SIMD4(m.columns.1, 0), SIMD4(m.columns.2, 0), SIMD4(c, 1))
  }

  // Keep the end of a floppy link off the grass by lifting it about its root.
  private static func rest(_ q: Q, _ link: V, _ height: Float, _ floor: Float) -> Q {
    let drop = q.act(link)
    let need = floor - height
    guard drop.y < need else { return q }
    let reach = length(drop)
    let flat = max(0.0001, hypotf(drop.x, drop.z))
    let rise = min(0.85 * reach, need)
    let run = sqrt(reach * reach - rise * rise)
    let level = V(drop.x * run / flat, rise, drop.z * run / flat)
    return Q(from: drop / reach, to: level / reach) * q
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Stance, _ late: Stance, _ later: Stance, _ near: Float, _ frame: M
  ) -> [M] {
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    func yaw(_ a: Float) -> Q { Q(angle: near * a, axis: up) }
    let body = yaw(p.heading)
    let hips = body * turn(p.hips * angles)
    let ribs = body * turn(p.ribs * angles)
    let head = body * turn(p.face * angles)
    // A turn is about the middle of the four prints, not the pelvis.
    m[0] = transform(hips, j[0].pivot, body.act(j[0].pivot))
    attach(11, simd_slerp(hips, ribs, 0.4))
    attach(12, ribs)
    attach(13, head)
    // The export hangs the jaw a little open.
    let gape = max(-0.02, min(0.62, p.gape))
    attach(14, head * turn(V(gape - 0.10, 0, 0)))
    attach(17, head * turn(V(-0.22 * p.nose, 0, 0)))
    m[17].columns.3 += SIMD4(head.act(V(0, 0.012, 0.004) * p.nose), 0)

    var center = p.shift * mirror + up * p.track.y
    // Belly, brisket, chin and cheeks stay on top of the grass.
    var low: Float = 0
    for (i, q) in [(0, V(0, 0.120, -0.36)), (0, V(0.13, 0.135, -0.46)), (0, V(-0.13, 0.135, -0.46)),
      (12, V(0, 0.17, 0.02)), (13, V(0, 0.225, 0.56)), (13, V(0.24, 0.36, 0.38)), (13, V(-0.24, 0.36, 0.38))] {
      low = max(low, 0.004 - point(m[i], q).y - center.y)
    }
    center.y += low

    // Legs are short columns of flesh. Point each one from its socket to
    // its print, squash or draw it along that line and keep its volume.
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let fore = i < 2
      let limb = fore ? (s > 0 ? 21 : 26) : (s > 0 ? 2 : 7)
      let foot = limb + 2
      let base = j[foot].pivot
      let glide = p.paw[i] - p.track
      attach(limb - 1, (fore ? ribs : hips) * turn(V(fore ? -0.20 * max(-1, min(1, glide.z)) : 0, 0, 0)))
      let print = V(base.x + s * (fore ? 0.05 : 0.045) * p.limp, 0,
        base.z + (fore ? 0.05 : 0.03) * p.limp + (i.isMultiple(of: 2) ? 0.022 : -0.022))
      let stand = yaw(p.aim[i])
      var ankle = stand.act(print) + V(glide.x * near, 0, glide.z)
      ankle.y = max(0, p.paw[i].y)
      // Roll about the toes at push-off so a flexed foot clears the turf.
      let flex = p.flex[i]
      let sole = stand * turn(V(flex, 0, 0))
      let ball = V(0, -base.y, fore ? 0.14 : 0.29)
      let heel = V(0, -base.y, fore ? -0.10 : -0.15)
      ankle.y += -min(sole.act(ball).y, sole.act(heel).y)
      let socket = point(m[limb - 1], j[limb].pivot)
      let start = base - j[limb].pivot
      let rest = length(start)
      var reach = ankle - center - socket
      if length(reach) > 1.7 * rest {
        // Never pull a foot off the end of its leg.
        reach *= 1.7 * rest / length(reach)
        ankle = socket + center + reach
      }
      // A folded leg bunches under its hip instead of tipping over sideways.
      if length(reach) < 0.66 * rest { reach.y -= 0.66 * rest - length(reach) }
      let span = length(reach)
      let axis = start / rest
      let draw = max(0.42, min(1.75, span / rest))
      let girth = pow(draw, -0.38)
      let square = simd_float3x3(diagonal: V(repeating: girth))
      let along = simd_float3x3(axis * axis.x, axis * axis.y, axis * axis.z)
      let flesh = about(j[limb].pivot, square + (draw - girth) * along)
      let face = yaw(0.5 * (p.heading + p.aim[i]))
      let swing = Q(from: normalize(face.act(axis)), to: reach / max(span, 0.0001)) * face
      m[limb] = transform(swing, j[limb].pivot, socket) * flesh
      if !fore {
        // The hem of the haunch flattens on the turf, it never sinks in.
        let hem = min(0, j.surface.low(m, limb...limb) + center.y - 0.004)
        let hip = socket.y + center.y
        if hem < 0 && hip > 0.05 {
          let press = simd_float3x3(diagonal: V(1, max(0.5, hip / (hip - hem)), 1))
          m[limb] = about(socket, press) * m[limb]
        }
      }
      m[limb + 1] = m[limb]
      m[foot] = transform(sole, base, ankle - center)
      m[foot + 1] = m[foot]
      if fore || flex > 0 {
        // Toes stay down while the heel comes up.
        let bend = sole * turn(V(-0.45 * max(0, min(1, flex)), 0, 0))
        attach(foot + 1, bend)
      }
    }

    // Inertia for the ears and barbs. A rise drags the tips down, a run
    // streams them back, and a landing carries them on past.
    let climb = (p.track.y + p.shift.y - late.track.y - late.shift.y) / 3
    let before = (late.track.y + late.shift.y - later.track.y - later.shift.y) / 4
    let run = (p.track.z + p.shift.z - late.track.z - late.shift.z) / 3
    let drag = max(-0.55, min(0.55, 5.5 * climb))
    let tail = max(-0.55, min(0.55, 5.5 * before))
    let stream = max(-0.5, min(0.7, 4.5 * run * cos(p.heading)))
    let headLate = yaw(late.heading) * turn(late.face * angles)
    let headLater = yaw(later.heading) * turn(later.face * angles)
    for s in [Float(1), -1] {
      let e = s == near ? 0 : 1
      let ear = s > 0 ? 15 : 18
      let tip = s > 0 ? 31 : 34
      let lid = s > 0 ? 32 : 35
      let earTip = j.surface.end(tip, from: j[ear].pivot)
      let span = earTip - j[ear].pivot
      let line = length_squared(span) > 1e-8 ? normalize(span) : up
      func set(_ a: V) -> Q {
        let back = min(1.35, a.y)
        return Q(angle: s * back, axis: up)
          * Q(angle: s * max(-1.15, min(0.75, a.x)), axis: forward) * Q(angle: s * a.z, axis: line)
      }
      let root = rest(head * set(p.ears[e]), j[ear + 1].pivot - j[ear].pivot,
        point(m[13], j[ear].pivot).y + center.y, 0.07)
      attach(ear, root)
      let bend = simd_slerp(root, headLate * set(late.ears[e] + V(-drag, 0.6 * stream, 0)), 0.8)
      let middle = rest(bend, j[tip].pivot - j[ear + 1].pivot,
        point(m[ear], j[ear + 1].pivot).y + center.y, 0.06)
      attach(ear + 1, middle)
      let trail = simd_slerp(middle, headLater * set(later.ears[e] + V(-0.6 * drag - 0.9 * tail, stream, 0)), 0.7)
      attach(
        tip,
        rest(
          trail, earTip - j[tip].pivot,
        point(m[ear + 1], j[tip].pivot).y + center.y, 0.03))

      // Bring the upper lid down past the lower lash along the slope of the
      // cheek, and out in front of the eye as it goes, so the lash closes it.
      let shut = max(-0.10, min(1, max(p.blink, 0.42 * min(1, p.squint)))) * 1.02
      let slope = V(0, 1, 0.19)
      let out = V(0.13 * s, 0, 0.09) * max(0, shut) - up * shut
      var fold = simd_float3x3(1)
      fold.columns.1 += out * slope.y
      fold.columns.2 += out * slope.z
      m[lid] = m[13] * about(V(0, 0.5735, 0), fold)
    }

    // Barbs stand up and out, and sway against a sudden stop.
    let rise = max(-0.35, min(1.6, p.bristle))
    let sway = turn(V(0.5 * drag - 0.25 * stream, 0, 0))
    m[30] = transform(hips * sway, j[30].pivot, point(m[0], j[30].pivot))
      * about(j[30].pivot, simd_float3x3(diagonal: V(1, 1 + 0.20 * rise, 1 + 0.10 * rise)))
    for (i, s) in [(33, Float(1)), (36, -1)] {
      let out = hips * sway * turn(V(0, 0, -s * 0.16 * rise))
      m[i] = transform(out, j[i].pivot, point(m[0], j[i].pivot))
        * about(j[i].pivot, simd_float3x3(diagonal: V(1 + 0.16 * rise, 1 + 0.26 * rise, 1)))
    }
    var floor = frame
    floor.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = floor * m[i] }
    return m
  }
}
