import simd

// skin342, in dex units with +Z forward. A brawler that lives behind its two
// pincers. The palms, the mouth under the star and every lap joint of the
// tail are real hinges. Feet stay on their own marks and step between them.
enum CrawdauntRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: roll, axis: z)
  }

  private static func place(_ pivot: V, _ point: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(point - q.act(pivot), 1)
    return m
  }

  private static func carry(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // One arm as directions in the hull. X points away from the body on
  // either side. "Shell" is the red back of the claw, opposite its palm.
  private struct Hold {
    let upper, fore, claw, shell: V
    init(_ upper: V, _ fore: V, _ claw: V, _ shell: V) {
      self.upper = normalize(upper)
      self.fore = normalize(fore)
      self.claw = normalize(claw)
      self.shell = normalize(shell)
    }
    // The supplied stance, knuckles hanging just above the ground.
    static let rest = Hold(V(133, -64, 77), V(145, -82, 105), V(379, -390, 212), V(0.42, 0.74, 0.23))
    static let brace = Hold(V(0.90, -0.42, 0.35), V(0.55, -0.66, 0.62), V(0.24, -0.62, 0.78), V(0.22, 0.75, 0.62))
    static let tuck = Hold(V(0.78, -0.34, 0.12), V(0.46, -0.24, 0.84), V(0.08, -0.36, 1), V(0.34, 1, 0.30))
    static let trail = Hold(V(1, -0.02, -0.42), V(0.92, -0.12, -0.34), V(0.80, -0.42, -0.10), V(0.40, 0.90, -0.10))
    static let raise = Hold(V(0.86, 0.58, 0.20), V(0.50, 1, 0.22), V(-0.12, 1, 0.30), V(0.72, 0.16, -0.62))
    static let cock = Hold(V(0.66, 0.76, -0.22), V(0.18, 1, 0.02), V(-0.14, 0.92, -0.40), V(0.10, -0.30, -1))
    static let slam = Hold(V(0.34, -0.05, 1), V(-0.02, -0.16, 1), V(-0.16, -0.44, 1), V(0.05, 1, 0.42))
    static let sweep = Hold(V(1, 0.24, 0.16), V(0.78, 0.22, 0.74), V(0.40, 0.10, 1), V(0.52, 0.86, -0.10))
    static let shut = Hold(V(0.46, -0.10, 1), V(-0.10, -0.02, 1), V(-0.42, -0.14, 1), V(0.52, 0.82, 0.26))
    static let guardUp = Hold(V(0.62, -0.12, 0.92), V(-0.16, 0.32, 1), V(-0.62, 0.62, 0.42), V(0.30, 0.10, 1))
    static let fling = Hold(V(1, 0.50, 0.08), V(0.86, 0.62, 0.30), V(0.72, 0.50, 0.52), V(-0.10, 0.90, -0.44))
    static let flop = Hold(V(1, 0.26, -0.24), V(0.94, 0.30, -0.12), V(0.86, 0.22, 0.34), V(0.12, 0.68, -0.72))
  }

  private struct Arm {
    var upper = Hold.rest.upper, fore = Hold.rest.fore
    var claw = Hold.rest.claw, shell = Hold.rest.shell
    var open: Float = 0.05

    mutating func reach(_ w: Float, _ h: Hold, _ gape: Float) {
      upper += (h.upper - upper) * w
      fore += (h.fore - fore) * w
      claw += (h.claw - claw) * w
      shell += (h.shell - shell) * w
      open += (gape - open) * w
    }
  }

  private struct Stance {
    // Feet: near, far. Nippers: near, far. Offsets are from the rest marks.
    var arm = [Arm(), Arm()]
    var foot = [V.zero, V.zero]
    var nip = [V.zero, V.zero]
    var way = V.zero          // full path of the current charge
    var go: Float = 0         // progress along it
    var glide: Float = 0      // 1 = legs travel with the hull
    var air: Float = 0
    var loose: Float = 0      // 1 = legs belong to a tumbling body
    var shift = V(0, -0.042, 0)
    var angles = V(0.02, 0, 0)
    var jaw: Float = 0
    var star = V.zero
    var aim = V.zero
    var tail = V.zero         // + lifts, sweeps, rolls
    var flick: Float = 0
    var spread: Float = 0

    // Never quite still. It glances, drums its little nippers like bored
    // fingers, then hoists the near claw and snaps it twice at the air.
    init(_ tick: Int, _ q: Float) {
      let t = Float(tick % 448)
      let breath = sin(t * .pi * 2 / 112)
      let lag = sin(t * .pi * 2 / 112 - 0.9)
      let look = pulse(t, 18, 30, 74, 92) - pulse(t, 96, 110, 148, 168)
      let scan = pulse(t, 24, 48, 80, 104) - pulse(t, 102, 128, 152, 184)
      let hoist = pulse(t, 214, 240, 286, 312)
      let snap = pulse(t, 252, 257, 258, 264) + pulse(t, 270, 275, 276, 283)
      let thump = pulse(t, 302, 311, 313, 330)
      let bob = pulse(t, 356, 372, 384, 404)
      shift.y += (0.011 * breath + 0.016 * hoist - 0.036 * thump) * q
      shift.x += (0.020 * scan - 0.044 * hoist) * q
      shift.z += 0.008 * lag * q
      angles.x += (0.018 * lag - 0.070 * hoist + 0.062 * thump + 0.050 * bob) * q
      angles.y += (0.150 * scan + 0.070 * hoist) * q
      angles.z += (0.028 * scan + 0.055 * hoist) * q
      jaw += (0.045 + 0.035 * breath + 0.150 * snap) * q
      aim += V(0.05 * hoist, 0.16 * look, 0) * q
      star.z += 0.030 * lag * scan * q
      tail += V(0.035 * lag + 0.090 * hoist, -0.110 * scan, 0) * q
      flick += (0.050 * breath + 0.30 * pulse(t, 188, 196, 198, 208) + 0.22 * pulse(t, 206, 213, 214, 226)) * q
      spread += (0.060 * lag + 0.20 * hoist) * q
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].upper += V(0, 0.035 * lag, 0.030 * s * scan) * q
        arm[i].fore += V(0, 0.045 * lag, 0.050 * s * scan) * q
        arm[i].claw += V(0.020 * lag, 0.040 * breath, 0.060 * s * scan) * q
        arm[i].open += (0.030 + 0.030 * breath) * q
        // Four quick taps, the outer nipper answering the inner one.
        var tap: Float = 0
        for k in 0..<4 {
          let start = 330 + Float(k) * 13 + Float(i) * 6
          tap += arc(t, start, start + 10)
        }
        nip[i] += V(0, 0.050, 0.026) * tap * q
      }
      arm[0].reach(hoist * q, .raise, 0.62 - 0.60 * snap)
      arm[1].reach(0.30 * bob * q, .tuck, 0.40 * pulse(t, 366, 374, 376, 386))
    }

    mutating func sink(_ w: Float) {
      shift.y -= 0.110 * w
      shift.z -= 0.024 * w
      angles.x += 0.060 * w
      spread += 0.24 * w
    }

    mutating func both(_ w: Float, _ h: Hold, _ gape: Float) {
      for i in 0..<2 { arm[i].reach(w, h, gape) }
    }

    // Low scuttle, a loaded beat, then the last stretch only on contact.
    private struct Charge {
      let w, t, fire, load, wind, h, press, recoil, land, lunge: Float
      init(_ b: BattleBeat, _ weight: Float, _ frames: Float) {
        w = weight
        t = b.performanceAge * (b.move == .quickAttack ? 1.3 : 1)
        let slip = b.missed ? smooth(b.age, 76, 86) : 0
        fire = b.missed ? slip : smooth(b.contact ?? 0, 0, frames)
        h = b.missed ? b.age - 82 : b.impact
        wind = pulse(t, 6, 34, 44, 66) * w
        // Let go of the wind-up once the blow is spent, or the idle snaps in.
        load = smooth(t, 58, 118) * w * (1 - smooth(h, 14, 36))
        press = fire * (1 - smooth(h, 9, 25))
        recoil = arc(h, 12, 31)
        land = pulse(h, 28, 32, 33, 37)
        lunge = 4 * fire * (1 - fire)
      }
    }

    private mutating func advance(_ c: Charge, _ far: Float, _ hop: Float) {
      way = V(0, 0, far)
      go = (0.58 * smooth(c.t, 58, 118) + 0.42 * c.fire) * c.w * (1 - smooth(c.h, 12, 31))
      glide = c.fire * (1 - smooth(c.h, 30, 34))
      air += (hop * c.lunge + 0.150 * c.recoil) * c.w
      sink(1.1 * c.wind + 0.55 * c.load * (1 - c.fire) + 0.9 * c.land)
      angles.x -= 0.13 * c.recoil
    }

    // Crabhammer. The near fist goes right up behind the star, hangs there
    // and comes down with the whole shell behind it.
    mutating func hammer(_ b: BattleBeat, _ weight: Float) {
      let c = Charge(b, weight, 6), t = b.performanceAge
      let coil = c.load * (1 - c.fire)
      let quiver = sin(t * 0.55) * smooth(t, 140, 178) * coil
      let bite = pulse(c.h, 1, 5, 11, 19)
      advance(c, 0.80, 0.11)
      angles += V(-0.17 * coil + 0.25 * c.press, 0.36 * coil - 0.30 * c.press, 0.15 * coil - 0.13 * c.press)
      shift += V(-0.035 * coil, -0.050 * c.press + 0.045 * coil, 0.07 * c.press)
      star.x += 0.16 * bite
      jaw += 0.20 * c.wind + 0.12 * coil + 0.44 * c.press
      tail += V(0.20 * coil - 0.34 * c.press + 0.18 * c.recoil, -0.22 * coil + 0.24 * c.press, 0)
      flick += 0.30 * coil - 0.44 * bite
      arm[0].reach(c.load, .cock, 0.36 + 0.05 * quiver)
      arm[0].claw += V(0, 0, 0.05 * quiver)
      arm[0].reach(c.press, .slam, 0.52 - 0.52 * bite)
      arm[0].reach(0.55 * c.recoil, .sweep, 0.30)
      // The other claw is the outrigger, then the counterweight.
      arm[1].reach(0.85 * coil, .brace, 0.20)
      arm[1].reach(c.press, .trail, 0.34)
    }

    // Vice Grip, Cut and Guillotine. Two open arcs meet in front of it.
    mutating func shear(_ b: BattleBeat, _ weight: Float, single: Bool) {
      let c = Charge(b, weight, 6), t = b.performanceAge
      let coil = c.load * (1 - c.fire)
      let test = pulse(t, 66, 74, 75, 82) + pulse(t, 88, 96, 97, 104)
      let clip = smooth(c.h, 2, 6)
      let twist = pulse(c.h, 5, 10, 12, 20)
      advance(c, 0.78, 0.07)
      angles += V(-0.10 * coil + 0.15 * c.press, single ? 0.30 * coil - 0.26 * c.press : 0, 0.20 * twist)
      shift.z += 0.06 * c.press - 0.03 * coil
      jaw += 0.16 * coil + 0.30 * c.press * (1 - 0.6 * twist)
      tail += V(0.14 * coil - 0.18 * c.press, single ? -0.24 * coil : 0, -0.25 * twist)
      spread += 0.40 * coil
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        let lead: Float = single && i == 1 ? 0.45 : 1
        arm[i].reach(c.load * lead, .sweep, 0.92 - 0.72 * test * (1 - c.fire))
        arm[i].reach(c.press * lead, .shut, 0.92 * (1 - clip))
        arm[i].claw += V(0, 0.22 * s * twist, 0)
        arm[i].reach(0.50 * c.recoil, .sweep, 0.55)
      }
    }

    // Head down behind the badge, with the claws folded back like armour.
    // Bite and Crunch lift the star at the last instant and use the mouth.
    mutating func ram(_ b: BattleBeat, _ weight: Float, bite: Bool) {
      let c = Charge(b, weight, 5)
      let coil = c.load * (1 - c.fire)
      let clamp = bite ? smooth(c.h, 1, 5) : 0
      let shake = bite ? sin(c.h * 0.95) * pulse(c.h, 4, 7, 14, 21) : 0
      let hit = pulse(c.h, 0, 4, 7, 15)
      advance(c, 1.26, 0.13)
      sink(0.35 * coil)
      angles += V((bite ? 0.02 : 0.20) * coil + (bite ? 0.10 : 0.42) * c.press, 0.18 * shake, 0.12 * shake)
      angles.x -= 0.10 * hit
      star.x -= bite ? 0 : 0.14 * hit
      jaw += bite ? 0.62 * (coil * 0.55 + c.fire * (1 - clamp)) : 0.06 * c.press
      tail += V(0.22 * coil + 0.14 * c.press, -0.36 * shake, 0)
      flick += 0.26 * c.lunge
      spread -= 0.25 * c.press
      both(min(1, 0.9 * c.load), bite ? .tuck : .trail, 0.12)
      both(bite ? 0.85 * c.press : 0.35 * hit, bite ? .shut : .sweep, bite ? 0.7 * (1 - clamp) : 0.3)
      both(0.45 * c.recoil, .fling, 0.4)
    }

    // Feet wide, claws dug in as stakes. Draw in, then spit from under the
    // star. The jet pushes the hull back against the planted legs.
    mutating func spout(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let wait = w * (1 - smooth(h, 2, 11))
      let gulp = pulse(t, 3, 34, 42, 54) * wait
      let jet = smooth(t, 45, 55) * wait
      let kick = pulse(t, 45, 52, 54, 78) * wait
      let hum = sin(t * 0.62) * jet * (1 - 0.6 * smooth(t, 60, 150))
      let snap = pulse(h, 2, 6, 7, 16)
      let settle = pulse(h, 12, 19, 21, 34)
      sink(0.75 * jet + 0.25 * gulp + 0.4 * settle)
      shift.z += -0.080 * gulp + 0.055 * jet - 0.085 * kick + 0.006 * hum
      shift.y += 0.045 * gulp
      angles.x += -0.24 * gulp - 0.10 * jet - 0.07 * kick + 0.12 * snap + 0.006 * hum
      jaw += 0.10 * gulp + 0.66 * jet + 0.03 * hum - 0.05 * snap
      star.x -= 0.07 * kick
      star.z += 0.014 * hum
      tail += V(0.24 * gulp - 0.18 * jet + 0.16 * snap, 0, 0)
      flick += -0.30 * jet + 0.35 * snap
      spread += 0.55 * jet
      both(gulp, .sweep, 0.40)
      both(jet, .brace, 0.14 + 0.02 * hum)
      both(0.6 * snap, .tuck, 0.5 * (1 - smooth(h, 5, 8)))
      foot[0] += V(0.030, 0, 0.030) * jet
      foot[1] += V(0.030, 0, -0.050) * jet
    }

    // Both fists overhead, one hop, everything lands on the same beat.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let beat: Float = b.move == .rockSlide ? 46 : 54
      let wait = w * (1 - smooth(h, 3, 13))
      let lift = pulse(t, 8, 30, beat - 6, beat) * wait
      let jump = arc(t, beat - 24, beat) * wait
      let drop = pulse(t, beat - 5, beat, beat + 6, beat + 26) * wait
      let hold = smooth(t, beat, beat + 6) * wait
      let after = (0.7 * pulse(t, 78, 84, 85, 98) + 0.45 * pulse(t, 110, 116, 117, 130)) * wait
      let end = pulse(h, 0, 4, 6, 16) * w
      air += 0.210 * jump
      glide = max(glide, smooth(jump, 0, 0.2))
      sink(pulse(t, 6, 22, 26, 34) * wait + 1.15 * drop + 0.45 * hold + 0.5 * after + 0.7 * end)
      angles.x += -0.26 * lift + 0.17 * drop + 0.08 * hold + 0.07 * end
      jaw += 0.42 * lift + 0.24 * drop + 0.16 * end
      star.x += 0.12 * drop + 0.08 * after
      tail += V(0.22 * lift - 0.10 * drop + 0.24 * after, 0, 0)
      flick -= 0.36 * drop + 0.30 * end
      both(lift, .cock, 0.45)
      both(hold, .brace, 0.10 + 0.18 * after)
      both(end * 0.5, .slam, 0.05)
    }

    // The crustacean threat display. Up on its toes, claws high and wide,
    // snapping left, right, then both together on the last beat.
    mutating func display(_ b: BattleBeat, _ w: Float, shout: Bool) {
      let t = b.age
      let end = b.status ? b.statusDuration : 190
      let up = pulse(t, 16, 38, end - 68, end - 30) * w
      let crouch = pulse(t, 2, 14, 18, 34) * w
      let last = pulse(t, 104, 110, 112, 124) * w
      let stomp = pulse(t, 30, 38, 40, 56) * w
      let cry = shout ? pulse(t, 56, 72, 118, 146) * w : 0
      sink(0.95 * crouch + 0.55 * stomp)
      shift.y += 0.032 * up
      shift.z += 0.050 * up + 0.060 * cry
      angles.x += -0.15 * up + 0.14 * cry + 0.06 * last
      let rock = pulse(t, 56, 66, 70, 80) - pulse(t, 76, 86, 90, 101)
      angles.z += 0.10 * rock * w
      angles.y += 0.09 * rock * w
      jaw += 0.12 * up + 0.42 * cry + 0.20 * last
      star.z -= 0.09 * rock * w
      star.x += 0.08 * last
      tail += V(0.34 * up, -0.22 * rock * w, 0)
      spread += 0.62 * up
      flick += 0.26 * last
      foot[0] += V(0.034, 0, 0.060) * smooth(t, 24, 38) * up + V(0, 0.080, 0) * arc(t, 22, 39) * w
      let snaps = [pulse(t, 60, 65, 66, 73), pulse(t, 80, 85, 86, 93)]
      for i in 0..<2 {
        arm[i].reach(0.6 * crouch, .tuck, 0.1)
        arm[i].reach(up, .raise, 0.88 - 0.86 * min(1, snaps[i] + last))
        arm[i].claw += V(-0.24, -0.05, 0.16) * (snaps[i] + 0.8 * last) * up
      }
    }

    // Fold everything soft behind two crossed shells.
    mutating func wall(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let up = pulse(t, 14, 34, end - 58, end - 24) * w
      let knock = pulse(t, 34, 38, 40, 54) + 0.6 * pulse(t, 96, 100, 102, 114)
      sink(0.70 * up + 0.35 * knock * w + 0.4 * pulse(t, 2, 11, 14, 26) * w)
      angles.x += 0.13 * up
      shift.z += -0.030 * up + 0.034 * knock * up
      tail += V(-0.30 * up, 0, 0)
      flick -= 0.34 * up
      spread -= 0.30 * up
      jaw -= 0.02 * up
      for i in 0..<2 {
        // One claw locks in over the other, never through it.
        arm[i].reach(up, .guardUp, 0.03)
        arm[i].fore += V(0.06, i == 0 ? 0.13 : -0.20, i == 0 ? 0.24 : -0.06) * up
        arm[i].claw += V(-0.10 * knock, i == 0 ? 0.04 : -0.24, i == 0 ? 0.10 : 0) * up
      }
    }

    // Frames between the cartridge hit and the visible blow of each move.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .focusPunch, .lowKick, .poisonSting, .pursuit, .dig: return 7
      case .rockSmash, .bide, .psychic, .flail: return 8
      case .furyCutter, .armThrust, .spark, .headbutt, .rockSlide: return 6
      case .bite, .peck, .thunderShock, .earthquake: return 4
      case .mudSlap, .magnitude: return 3
      case .waterGun, .scratch, .cut: return 3
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 16
      case .vitalThrow: return 14
      default: return 0
      }
    }

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed { return escape(b) }
      let wait = Self.delay(b)
      let t = (b.impact - wait) * max(1, 34 / (37 - wait))
      let before = (1 - smooth(t, 0, 3)) * w
      let ready = smooth(b.age, 24, b.ranged ? 82 : 122) * before
      let force = min(1, max(0, b.pressure)) * before
      let mental = b.move == .psychic || b.move == .confusion
      let held = mental ? pulse(b.age, 81, 123, 215, 260) * before : 0

      // Brace: weight low, one claw half across the bib.
      sink(0.55 * ready + 0.45 * force)
      angles.x += 0.05 * ready - 0.10 * force - 0.10 * held
      angles.y += 0.10 * ready
      angles.z += 0.13 * sin((b.age - 86) * 0.115) * held
      air += 0.26 * held
      glide = max(glide, held)
      arm[0].reach(0.62 * ready, .guardUp, 0.10)
      arm[1].reach(0.60 * ready, .tuck, 0.20)
      both(0.7 * held, .fling, 0.6)
      tail.x += 0.10 * ready + 0.20 * held
      jaw += 0.16 * force + 0.22 * held

      let shock = pulse(t, 0, 3, 5, 13)
      let whip = pulse(t, 2, 7, 9, 19)
      let skid = smooth(t, 0, 9)
      if b.knockout { return topple(t, shock, skid) }
      // Skid back on planted feet, claws thrown open, then shake the badge
      // straight and hop to the mark in two quick steps.
      let home = smooth(t, 18, 34)
      let rattle = sin((t - 9) * 0.86) * pulse(t, 9, 12, 19, 27)
      way = V(0, 0, -0.34)
      go = skid * (1 - home)
      glide = max(glide, 1 - smooth(t, 13, 17))
      air += 0.050 * arc(t, 0, 9) + 0.040 * arc(t, 25, 34)
      sink(0.95 * pulse(t, 6, 11, 14, 22) + 0.4 * pulse(t, 30, 33, 34, 37))
      angles += V(-0.34 * shock + 0.12 * whip, -0.20 * shock + 0.10 * rattle, 0.16 * shock + 0.11 * rattle)
      star += V(-0.16 * shock, 0, 0.20 * rattle)
      jaw += 0.54 * shock + 0.10 * whip
      tail += V(-0.42 * whip + 0.20 * shock, 0.24 * rattle, 0)
      flick -= 0.46 * whip
      both(shock, .fling, 0.80)
      both(0.7 * pulse(t, 9, 14, 20, 32), .brace, 0.30)
    }

    // Beaten, it goes over like any crab. Thrown up off its forelegs, onto
    // the armour of its back, claws spilling out and legs still paddling.
    private mutating func topple(_ t: Float, _ shock: Float, _ skid: Float) {
      let over = smooth(t, 3, 21)
      let hop = arc(t, 1, 20)
      let bounce = arc(t, 21, 28) + 0.35 * arc(t, 28, 33)
      way = V(0, 0, -0.30)
      go = skid
      glide = 1
      air += 0.34 * hop + 0.035 * bounce
      loose = smooth(t, 1, 9)
      shift.y += 0.042 * over
      angles += (V(-2.28, 0.14, 0) - angles) * over
      angles.x -= 0.16 * shock * (1 - over)
      angles.z += 0.10 * bounce
      jaw = 0.54 * shock * (1 - over) + 0.26 * over
      star = V(-0.12 * bounce, 0, 0)
      tail = V(0.16 * bounce - 0.10 * over, 0, 0)
      flick = -0.20 * over + 0.30 * bounce
      spread = -0.20 * over
      both(shock, .fling, 0.8)
      both(over, .flop, 0.42 - 0.20 * bounce)
      for i in 0..<2 {
        let kick = sin(t * 0.72 + Float(i) * 2.2) * smooth(t, 14, 20) * (1 - 0.8 * smooth(t, 34, 58))
        foot[i] += V(-0.050, 0.035 + 0.022 * kick, 0.050 + 0.034 * kick) * over
        nip[i] += V(-0.02, 0.045 - 0.030 * kick, 0.05 + 0.045 * kick) * over
      }
    }

    // Tail-flip. The fan claps under the belly and shoots it backwards,
    // then it bustles home, side-on and offended.
    private mutating func escape(_ b: BattleBeat) {
      let t = b.age
      let coil = pulse(t, 40, 52, 54, 60)
      let clap = pulse(t, 55, 64, 66, 77)
      let out = smooth(t, 54, 78)
      let home = smooth(t, 92, 138)
      let run = out * (1 - home)
      way = V(-0.52, 0, -0.30)
      go = run
      glide = 1 - smooth(t, 79, 84)
      air += 0.440 * arc(t, 51, 79)
      sink(coil + 0.9 * pulse(t, 76, 81, 83, 93))
      angles += V(0.20 * coil - 0.22 * clap, 0.34 * run, 0.14 * clap)
      tail += V(0.36 * coil - 0.92 * clap, -0.12 * run, 0)
      flick += 0.40 * coil - 0.72 * clap
      spread += 0.72 * coil + 0.30 * clap
      jaw += 0.22 * clap
      aim.y -= 0.12 * run
      both(clap, .shut, 0.10)
      let scold = pulse(t, 82, 96, 108, 128)
      arm[0].reach(0.8 * scold, .raise, 0.7 - 0.7 * (pulse(t, 94, 98, 99, 103) + pulse(t, 104, 108, 109, 113)))
    }

    // Hoist left, hoist right, then crash both claws shut over the star.
    mutating func gloat(_ t: Float, _ w: Float) {
      let near = pulse(t, 6, 14, 24, 32) * w
      let far = pulse(t, 20, 28, 36, 44) * w
      let both = pulse(t, 38, 46, 58, 74) * w
      let clack = pulse(t, 48, 51, 52, 56) + pulse(t, 57, 60, 61, 65)
      let tilt = near - far
      sink((0.7 * pulse(t, 0, 6, 8, 15) + 0.6 * pulse(t, 33, 38, 39, 46)) * w)
      shift.y += 0.024 * both
      shift.x -= 0.026 * tilt
      angles += V(-0.15 * both, 0.10 * tilt, 0.12 * tilt)
      star.z -= 0.10 * tilt
      jaw += 0.26 * both + 0.12 * (near + far)
      tail += V(0.30 * both, -0.24 * tilt, 0)
      spread += 0.55 * both
      flick += 0.30 * clack * w
      arm[0].reach(max(near, both), .raise, 0.86 - 0.86 * max(pulse(t, 14, 18, 19, 24), clack))
      arm[1].reach(max(far, both), .raise, 0.86 - 0.86 * max(pulse(t, 28, 32, 33, 38), clack))
    }

    // Arrive as a ball of shell and burst open on touchdown.
    mutating func unfold(_ entry: Float, _ tail: Float) {
      let fold = 1 - smooth(entry, -14, -2)
      let land = pulse(entry, -3, 2, 4, tail)
      both(fold, .guardUp, 0)
      self.tail.x -= 0.62 * fold
      flick -= 0.40 * fold
      angles.x += 0.16 * fold
      sink(1.1 * land)
      both(0.75 * land, .fling, 0.70)
      jaw += 0.30 * land
      loose = max(loose, 0.6 * fold)
    }
  }

  // Quantized progress of one leg. It waits on a mark while the body moves
  // over it, then swings. Works in both directions along the same path.
  private static func step(_ go: Float, _ phase: Float, _ path: Float) -> (Float, Float) {
    let n = max(1, (path / 0.26).rounded())
    let u = go * n + phase
    let k = u.rounded(.down)
    let f = u - k
    let swing = smooth(f, 0.30, 0.96)
    let at = min(1, max(0, (k + swing - phase) / n))
    let ends = min(1, go * n * 4) * min(1, (1 - go) * n * 4)
    return (at, 0.075 * sin(.pi * swing) * ends)
  }

  private static func solve(_ j: [RescueJoint], _ p: Stance, _ near: Float, _ space: M) -> [M] {
    let mirror = V(near, 1, 1)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let q = turn(p.angles.x, near * p.angles.y, near * p.angles.z)
    let travel = p.way * p.go
    var center = j[0].pivot + (p.shift + travel) * mirror + y * p.air
    let depth = j.surface.reach(0...5, from: j[0].pivot, toward: q.inverse.act(-y))
    let low = center.y - depth
    center.y += max(0, 0.006 - low)
    let hull = place(j[0].pivot, center, q)
    m[0] = hull
    m[1] = hull * place(j[1].pivot, j[1].pivot, turn(max(0, p.jaw)))
    m[2] = hull * place(j[2].pivot, j[2].pivot - y * (0.03 * max(0, p.jaw)), turn(0.45 * max(0, p.jaw)))
    m[3] = hull * place(j[3].pivot, j[3].pivot, turn(p.star.x, near * p.star.y, near * p.star.z))
    for i in 4...5 {
      m[i] = hull * place(j[i].pivot, j[i].pivot, turn(-p.aim.x, near * p.aim.y))
    }

    // The tail balances the shell. It holds its own height as the head
    // pitches, then curls evenly through the three lap joints.
    // Whatever part would dip into the ground lies along it instead.
    let level = -0.62 * p.angles.x * (1 - p.loose)
    let up: Float = q.act(y).y < 0 ? -1 : 1
    func trail(_ curl: Float, _ fold: Float) {
      for i in 6...8 {
        let k = Float(i - 5)
        let bend = turn((p.tail.x + level) * (0.22 + 0.08 * k) * 1.05 + up * curl / 3,
          near * p.tail.y * 0.4, near * p.tail.z * 0.3)
        m[i] = m[i == 6 ? 0 : i - 1] * place(j[i].pivot, j[i].pivot, bend)
      }
      m[9] = m[8] * place(j[9].pivot, j[9].pivot,
        turn(p.flick + 0.3 * p.tail.x + up * fold, near * p.tail.y * 0.4))
      for i in 10...11 {
        let s: Float = i == 10 ? 1 : -1
        m[i] = m[9] * place(j[i].pivot, j[i].pivot, turn(0, -0.35 * s * p.spread, 0.42 * s * p.spread))
      }
    }
    var curl: Float = 0, fold: Float = 0
    trail(0, 0)
    for _ in 0..<8 {
      let root = max(0, 0.006 - j.surface.low(m, 7...8))
      let blade = max(0, 0.006 - j.surface.low(m, 9...11))
      if max(root, blade) < 0.001 { break }
      curl = min(1.1, curl + 1.4 * root + 0.45 * blade)
      fold = min(1.4, fold + 2.2 * blade)
      trail(curl, fold)
    }

    for i in 0..<2 {
      let s: Float = i == 0 ? near : -near
      let side = V(s, 1, 1), k = s > 0 ? 12 : 19
      let arm = p.arm[i], rest = Hold.rest

      // Rigid upper link, forearm and claw. Directions live in the hull.
      let shoulder = carry(hull, j[k].pivot)
      let u = q * Q(from: normalize(j[k + 1].pivot - j[k].pivot), to: normalize(arm.upper * side))
      let elbow = shoulder + u.act(j[k + 1].pivot - j[k].pivot)
      let f = q * Q(from: normalize(j[k + 2].pivot - j[k + 1].pivot), to: normalize(arm.fore * side))
      let wrist = elbow + f.act(j[k + 2].pivot - j[k + 1].pivot)
      func frame(_ claw: V, _ shell: V) -> Q {
        let c = normalize(claw)
        let n = normalize(shell - dot(shell, c) * c)
        return Q(simd_float3x3(cross(n, c), n, c))
      }
      var grip = q * frame(arm.claw * side, arm.shell * side) * frame(rest.claw * side, rest.shell * side).inverse
      // Knuckles rest on the ground, never in it. Pivot about the wrist.
      let probes = [V(961, 194, 604), V(1024, 340, 640), V(930, 340, 650), V(700, 330, 545), V(1000, 285, 480)]
      for _ in 0..<3 {
        var deepest = V.zero, depth: Float = 0
        for a in probes {
          let d = grip.act(a * side / 768 - j[k + 2].pivot)
          if 0.008 - wrist.y - d.y > depth { depth = 0.008 - wrist.y - d.y; deepest = d }
        }
        let flat = length(V(deepest.x, 0, deepest.z))
        if depth <= 0 || flat < 0.05 { break }
        let hinge = normalize(cross(deepest, y))
        grip = Q(angle: min(0.6, depth / flat), axis: hinge) * grip
      }
      m[k] = place(j[k].pivot, shoulder, u)
      m[k + 1] = place(j[k + 1].pivot, elbow, f)
      m[k + 2] = place(j[k + 2].pivot, wrist, grip)
      let hinge = V(0.4986, 0, -0.8669 * s)
      m[k + 3] = m[k + 2] * place(j[k + 3].pivot, j[k + 3].pivot, Q(angle: 0.72 * max(0, arm.open), axis: hinge))

      // Legs. Diagonal pairs swing together.
      let phase: Float = i == 0 ? 0 : 0.5
      let path = length(p.way)
      func mark(_ phase: Float) -> V {
        let (at, up) = step(p.go, phase, path)
        let on = at + (p.go - at) * p.glide
        return (p.way * on) * mirror + y * (p.air + up * (1 - p.glide))
      }
      let foot = j[k + 4].pivot
      let stand = place(foot, foot + mark(phase) + p.foot[i] * side * (1 - p.loose), turn(0.25 * min(0.4, p.air)))
      let hung = hull * place(foot, foot + p.foot[i] * side, turn(0.35 * p.loose, 0, 0.25 * s * p.loose))
      m[k + 4] = blend(stand, hung, foot, p.loose)

      let hip = carry(hull, j[k + 5].pivot)
      let toe = V(133 * s, 2, 260) / 768
      let planted = toe + mark(0.5 - phase) + p.nip[i] * side
      let limp = carry(hull, toe + (p.nip[i] + V(0, 0.05, 0.02)) * side)
      let target = planted + (limp - planted) * p.loose
      let a = j[k + 6].pivot - j[k + 5].pivot, b = toe - j[k + 6].pivot
      let la = length(a), lb = length(b)
      let delta = target - hip
      let reach = min(la + lb - 0.0005, max(lb - la + 0.0005, length(delta)))
      let ray = normalize(delta)
      let pole = q.act(V(0.35 * s, 0.1, 1))
      let outward = normalize(pole - dot(pole, ray) * ray)
      let along = (la * la + reach * reach - lb * lb) / (2 * reach)
      let knee = along * ray + sqrt(max(0, la * la - along * along)) * outward
      m[k + 5] = place(j[k + 5].pivot, hip, Q(from: q.act(normalize(a)), to: normalize(knee)) * q)
      m[k + 6] = place(j[k + 6].pivot, hip + knee,
        Q(from: q.act(normalize(b)), to: normalize(ray * reach - knee)) * q)
    }
    return m.map { space * $0 }
  }

  private static func blend(_ a: M, _ b: M, _ pivot: V, _ w: Float) -> M {
    if w <= 0 { return a }
    if w >= 1 { return b }
    let from = carry(a, pivot), to = carry(b, pivot)
    return place(pivot, from + (to - from) * w, simd_slerp(Q(a), Q(b), w))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 26, joints[0].name == "Hull", joints[9].name == "Fan",
      joints[12].name == "LShoulder", joints[25].name == "RNipper"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = own && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let entry = own ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 66, 80)
    var weight: Float = 1
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if side == b.side || !b.targetsSelf {
        let last: Float = b.knockout ? 89 : 37
        let acting = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 4))
        busy = max(busy, acting * (1 - smooth(b.impact, last - 14, last)))
      }
    }
    var p = Stance(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        p.receive(b, weight)
      } else {
        // The cartridge move can be more specific than its shared family.
        switch b.scriptMove {
        case 152: p.hammer(b, weight)                                // Crabhammer
        case 11, 12: p.shear(b, weight, single: false)               // Vice Grip, Guillotine
        case 282: p.shear(b, weight, single: true)                   // Knock Off
        case 242: p.ram(b, weight, bite: true)                       // Crunch
        case 61, 145: p.spout(b, weight)                             // Bubble Beam, Bubble
        case 14: p.display(b, weight, shout: false)                  // Swords Dance
        case 269: p.display(b, weight, shout: true)                  // Taunt
        default:
          switch b.move {
          case .harden, .protect, .defenseCurl, .reflect, .lightScreen, .block, .rest, .recover:
            p.wall(b, weight)
          case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow, .mudSlap, .sandstorm:
            p.quake(b, weight)
          case .scratch, .cut, .furyCutter, .leafBlade:
            p.shear(b, weight, single: b.move == .scratch || b.move == .furyCutter)
          case .bite: p.ram(b, weight, bite: true)
          case .tackle, .headbutt, .quickAttack, .waterfall, .dive, .facade, .rollout, .flameWheel, .pursuit,
            .wingAttack, .aerialAce, .rapidSpin, .spark, .dig, .fly, .flail, .bide:
            p.ram(b, weight, bite: false)
          default:
            if b.status {
              p.display(b, weight, shout: !b.targetsSelf)
            } else if b.ranged {
              p.spout(b, weight)
            } else {
              p.hammer(b, weight)
            }
          }
        }
        if b.knockout {
          p.gloat(b.impact - 32, (1 - smooth(cheer, 0, 10)) * (1 - smooth(b.impact, 80, 89)))
        }
      }
    } else if event.inBattle && cheer == 0 && (own ? event.sending : (event.foeThrow ?? 0) >= 32) {
      p.unfold(entry, own ? 9 : 22)
    }
    if cheer > 0 {
      p.gloat(cheer, 1)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }

    // Field adds the shared stage AFTER skinning. Cancel its slide, hop,
    // lean and turn, since this body walks itself to the opponent. Send-out,
    // the winner's jump and the recall of a fainted partner stay external.
    let yaw: Float = own ? 2.215 : -0.927
    let dx = dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let dz = dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    let undo = turn(-stage.tilt) * turn(0, -stage.yaw)
    var shift = -V(dx, stage.lift, dz)
    var scale: Float = beat?.move == .bulkUp ? stage.scale : 1
    if let b = beat, b.knockout && b.side != side {
      shift.y *= 1 - smooth(b.impact, 30, 36)
      shift *= 1 - smooth(b.impact, 38, 53)
      scale = 1
    }
    var space = M(undo)
    space.columns.3 = SIMD4(undo.act(shift), 1)
    if scale > 0 && scale != 1 {
      let k = 1 / scale
      space = M(diagonal: SIMD4(k, k, k, 1)) * space
    }
    return solve(joints, p, -side, space)
  }
}
