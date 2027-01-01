import simd

// Dodrio is one pair of legs with three opinions on top. The body walks,
// runs and folds from the feet up: soles are placed on the turf first and the
// hocks follow. Each head is carried on its own four link neck to a point in
// space, so it can hold still while the body sways under it, the way a bird's
// does, and turns in quick saccades instead of drifting.
//
// Heads are always in the order middle, sly, sour. Everything is composed in
// the attack lane with +x towards the camera. For the outer two heads +x, a
// positive yaw and a positive roll all mean away from the middle one.
enum DodrioRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0), up = V(0, 1, 0), forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func phase(_ t: Float, _ a: Float, _ b: Float) -> Float {
    min(1, max(0, (t - a) / (b - a)))
  }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  private struct Head {
    var at = V.zero  // offset of the skull from where it is carried at ease
    var look = V.zero  // nod (down is positive), yaw, roll
    var bill: Float = 0
    var crest: Float = 0
    var limp: Float = 0

    mutating func go(_ p: V, _ l: V, _ w: Float) {
      at += (p - at) * w
      look += (l - look) * w
    }
    mutating func open(_ v: Float, _ w: Float = 1) { bill += (v - bill) * w }
  }

  private struct Stance {
    var track = V.zero  // where the body has got to in the lane
    var foot = [V.zero, V.zero]  // near, far. Sole offsets in the lane
    var heel: [Float] = [0, 0]
    var shift = V.zero  // hips, over the feet
    var hips = V.zero  // pitch, yaw, roll
    var head = [Head(), Head(), Head()]
    var tail = V.zero  // lift, swing, fan
    var sit: Float = 0
    var toes: Float = 0
    var sour: Float = 1  // which way the sour head lies from the middle, in the lane
    var mark = V.zero, stop: Float = 18  // where a blow sets the bird down, and when

    // MARK: At ease

    private static func glance(_ t: Float, _ keys: [(Float, V)]) -> V {
      var v = keys[keys.count - 1].1
      for (at, look) in keys { v += (look - v) * smooth(t, at, at + 6) }
      return v
    }

    init(_ tick: Int, _ quiet: Float, sour: Float) {
      self.sour = sour
      let t = Float(tick % 960)
      let breath = sin(Float(tick) * 0.041)
      // The hips roll onto the far leg while the near foot rakes the turf.
      let lean = pulse(t, 494, 520, 604, 636)
      let away = pulse(t, 118, 150, 214, 250)
      shift = V(-0.052 * lean + 0.034 * away, 0.007 * breath - 0.012 * (lean + away), 0) * quiet
      hips = V(0.012 * breath, -0.05 * lean, 0.055 * lean - 0.035 * away) * quiet
      for beat in [Float(526), 552, 578] {
        let up = pulse(t, beat, beat + 6, beat + 7, beat + 12)
        let rake = smooth(t, beat + 2, beat + 9) * (1 - smooth(t, beat + 11, beat + 20))
        foot[0] += V(0, 0.075 * up, 0.15 * rake - 0.03 * up) * quiet
        hips.x += 0.022 * rake * quiet
      }
      // Middle: the lookout. Snaps to a bearing, freezes, checks it twice.
      let watch = Self.glance(
        t,
        [
          (0, .zero), (74, V(-0.04, 0.52, 0)), (131, V(-0.10, 0.74, -0.10)), (188, V(0.02, 0.18, 0)),
          (262, V(0, -0.48, 0)), (318, V(-0.05, -0.62, 0.12)), (384, .zero), (470, V(0.10, 0.12, 0)),
          (640, V(0, 0, 0)), (912, .zero),
        ])
      head[0].look += watch * quiet
      head[0].at += V(watch.y * 0.05, 0.012 * abs(watch.y), 0.012 * breath) * quiet
      // Sly: an eye on the others, then dozes off standing.
      let doze = pulse(t, 300, 420, 452, 458)
      let nod = pulse(t, 404, 420, 424, 440)
      let start = pulse(t, 452, 458, 466, 492)
      let side = Self.glance(
        t,
        [
          (0, V(0, -0.30, 0.10)), (96, V(0.03, 0.34, 0)), (214, V(0, -0.36, 0.16)), (288, .zero),
          (520, V(0.04, -0.42, 0.12)), (690, V(0.02, -0.55, 0.20)), (842, V(0, 0.12, 0)), (930, V(0, -0.30, 0.10)),
        ])
      head[1].look += (side * (1 - doze) + V(0.42 * doze + 0.12 * nod - 0.20 * start, 0, 0.10 * doze)) * quiet
      head[1].at += (V(0.02, -0.080, 0.05) * doze + V(0, 0.05, -0.01) * start) * quiet
      head[1].crest += (0.5 * start - 0.25 * doze) * quiet
      // Sour: goes down for something in the grass, twice, and looks up chewing.
      let stoop = pulse(t, 286, 322, 398, 428)
      let jab = pulse(t, 330, 335, 337, 345) + pulse(t, 356, 361, 363, 372)
      let chew = pulse(t, 432, 436, 470, 478) * max(0, sin((t - 432) * 0.62))
      let sulk = Self.glance(
        t,
        [
          (0, V(0.05, 0.22, 0)), (58, V(0.02, 0.50, 0.06)), (166, V(0.03, -0.20, -0.05)), (240, V(0.10, 0.16, 0)),
          (430, V(-0.06, 0.30, 0)), (560, V(0.05, 0.05, 0)), (668, V(0, -0.34, 0)), (820, V(0.10, 0.55, 0.05)), (930, V(0.05, 0.22, 0)),
        ])
      head[2].look += (sulk * (1 - stoop) + V(0.62 * stoop + 0.10 * jab, 0.12 * stoop, 0)) * quiet
      head[2].at += (V(0.03, -0.28, 0.30) * stoop + V(0, -0.075, 0.03) * jab) * quiet
      head[2].bill += (0.30 * pulse(t, 330, 334, 335, 338) + 0.30 * pulse(t, 356, 360, 361, 364) + 0.22 * chew) * quiet
      hips.x += 0.17 * stoop * quiet
      shift += V(0, -0.045, -0.02) * stoop * quiet
      // And once in a while the sour one picks a fight and loses it.
      let snap = pulse(t, 700, 706, 709, 718) + pulse(t, 724, 729, 732, 742)
      let row = pulse(t, 704, 712, 760, 782)
      let bark = pulse(t, 742, 748, 756, 768)
      let cow = pulse(t, 746, 754, 786, 826)
      head[2].go(V(-0.03, 0.03, 0.02), V(0, -0.78, -0.14), (row * (1 - cow)) * quiet)
      head[2].at += (V(-0.045, 0.02, 0.04) * snap + V(0.08, -0.11, -0.03) * cow) * quiet
      head[2].look += V(0.10 * cow, 0.30 * cow, 0.22 * cow) * quiet
      head[2].bill += 0.42 * snap * quiet
      head[2].crest += (0.7 * row - 0.8 * cow) * quiet
      head[0].look.y += (sour * 0.85 * row) * quiet
      head[0].look.x += 0.24 * bark * quiet
      head[0].at += (V(0, 0.03, -0.045) * row + V(0, -0.045, 0.10) * bark) * quiet
      head[0].bill += (0.50 * bark + 0.16 * pulse(t, 758, 761, 762, 767)) * quiet
      head[0].crest += (0.5 * row + 0.5 * bark) * quiet
      let snigger = pulse(t, 762, 772, 806, 824) * max(0, sin((t - 762) * 0.55))
      head[1].at.y += 0.022 * snigger * quiet
      head[1].bill += 0.20 * snigger * quiet
      head[1].look.x -= 0.06 * snigger * quiet
      // One flick of the plumes to settle an itch.
      let itch = pulse(t, 226, 230, 262, 270) * sin((t - 226) * 0.66)
      tail += V(0.07 * pulse(t, 224, 234, 258, 280), 0.18 * itch, 0.10 * pulse(t, 224, 234, 258, 280)) * quiet
    }

    // MARK: Shared shapes

    mutating func crouch(_ w: Float) {
      shift += V(0, -0.20, -0.05) * w
      hips.x += 0.16 * w
      for i in 0..<3 { head[i].at += V(0, 0.03, -0.02) * w }
    }

    mutating func all(_ p: V, _ l: V, _ w: Float) {
      for i in 0..<3 { head[i].go(p, l, w) }
    }

    mutating func crests(_ v: Float) { for i in 0..<3 { head[i].crest += v } }

    // Footfalls laid out along the run, as shares of the whole distance. A
    // sole only ever moves while it is off the ground.
    mutating func run(_ u: Float, _ mark: V) {
      let size = min(1, abs(mark.z) * 1.1)
      let plan: [[(Float, Float, Float, Float)]] = [
        [(0.05, 0.18, 0, 0.24), (0.42, 0.62, 0.24, 0.74), (0.86, 1.00, 0.74, 1)],
        [(0.17, 0.38, 0, 0.48), (0.65, 0.88, 0.48, 1)],
      ]
      for i in 0..<2 {
        var at: Float = 0
        for (a, b, from, to) in plan[i] where u > a {
          let v = phase(u, a, b)
          at = from + (to - from) * v * v * (3 - 2 * v)
          foot[i].y += 0.24 * arc(v) * size
          heel[i] += 0.75 * (1 - smooth(v, 0, 0.4)) * smooth(u, a, a + 0.03) * size
        }
        foot[i] += mark * at
        // Roll up over the toes just before each lift.
        for (a, _, _, _) in plan[i] { heel[i] += 0.62 * pulse(u, a - 0.09, a, a + 0.005, a + 0.03) * size }
      }
      let float = arc(phase(u, 0.17, 0.27)) + arc(phase(u, 0.38, 0.48)) + arc(phase(u, 0.62, 0.74))
      track = mark * u
      track.y += 0.075 * float * size
      let rush = arc(u)
      hips.x += 0.24 * rush * size
      shift.y -= 0.05 * rush * size
      for i in 0..<3 {
        // Necks out like lances, heads level, each a hand's breadth apart.
        head[i].at += V(i == 0 ? 0 : -0.03, i == 0 ? -0.10 : -0.06, 0.15) * rush * size
        head[i].look.x += 0.08 * rush * size
        head[i].crest -= 0.7 * rush * size
      }
      tail += V(0.75, 0, 0.25) * rush * size
    }

    // Spring home backwards off both feet, the far one a shade late.
    mutating func back(_ w: Float, _ mark: V) {
      let size = min(1, abs(mark.z) * 1.4)
      for i in 0..<2 {
        let v = phase(w, i == 0 ? 0.06 : 0.12, i == 0 ? 0.90 : 1)
        foot[i] = mark * (1 - v * v * (3 - 2 * v))
        foot[i].y = 0.20 * arc(v) * size
        heel[i] += 0.5 * pulse(w, 0, 0.05, 0.08, 0.16) * size
      }
      track = mark * (1 - w * w * (3 - 2 * w))
      track.y = 0.17 * arc(phase(w, 0.08, 0.94)) * size
      let air = arc(w) * size
      hips.x -= 0.10 * air
      tail += V(0.45, 0, 0.5) * air
      for i in 0..<3 { head[i].at += V(0, 0.01, 0.05) * air }
    }

    // MARK: Attacks

    mutating func hunt(
      _ b: BattleBeat, _ live: Float, _ mark: V, _ reach: Float, _ ready: Float, _ peak: Float
    ) {
      let t = b.performanceAge
      // A miss still stabs, at nothing, before it turns for home.
      let h = b.missed ? b.age - 92 : b.contact ?? -1
      let w = live
      let stay = b.missed ? b.resolve : smooth(h, peak + 9, 36)
      if h >= 0 && stay > 0 {
        back(stay, mark)
      } else {
        // Run in to where the stage waits, both feet down. The blow itself
        // is one more stride, near foot first.
        run(reach, mark * ready)
        if ready < 1 && h > 0 {
          let v = phase(h, 0, peak), size = min(1, (1 - ready) * 2)
          for i in 0..<2 {
            let u = i == 0 ? phase(v, 0, 0.70) : phase(v, 0.34, 1)
            foot[i] = foot[i] + (mark - foot[i]) * smooth(u, 0, 1)
            foot[i].y += 0.16 * arc(u) * size
            heel[i] *= 1 - v
          }
          track += (mark - track) * (v * (2 - v))
        }
      }
      let fresh = 1 - smooth(reach, 0.05, 0.3)
      // Lock on: three heads swing round to one point, one after the other.
      for i in 0..<3 {
        let d = Float(i) * 5
        let lock = pulse(t, 4 + d, 10 + d, 34 + d, 50 + d) * w * fresh
        head[i].go(V(i == 0 ? 0 : -0.03, 0.035, 0), V(0.10, i == 0 ? 0 : -0.14, 0), lock)
        head[i].crest += 0.55 * lock
      }
      // A charger's rake of the near foot while the hips sink.
      let set = pulse(t, 10, 30, 40, 58) * w * fresh
      let rake = pulse(t, 14, 19, 21, 27) + pulse(t, 29, 34, 36, 42)
      crouch(0.65 * set)
      foot[0] += V(0, 0.07, -0.11) * rake * w * fresh * smooth(set, 0, 0.3)
      tail += V(0.25, 0, 0.35) * set

      // Loaded and waiting for the cartridge: necks cocked, weight bouncing.
      let cocked = smooth(t, 82, 108) * (1 - smooth(h, 0, max(2, peak * 0.55))) * w
      let bounce = sin(t * 0.31)
      crouch(cocked * (0.55 + 0.05 * bounce))
      func strike(_ i: Int, _ at: Float, _ p: V, _ l: V, gape: Float = 0) {
        // Out in two ticks, stuck for two, back in six.
        let hit = pulse(h, at - 3, at, at + 2, at + 9) * w
        let draw = pulse(h, at - 7, at - 3, at - 3, at - 1) * w
        head[i].at += V(0, 0.02, -0.07) * draw
        head[i].go(p, l, hit)
        head[i].bill += gape * pulse(h, at - 5, at - 2, at - 1, at + 1) * w
        head[i].crest -= 0.8 * hit
      }
      let down = pulse(h, peak - 5, peak, peak + 8, peak + 16) * w
      switch b.move {
      case .doubleEdge, .headbutt, .facade, .strength, .rockSmash, .vitalThrow, .bodySlam:
        // Three skulls at once, bills tucked, all of the bird behind them.
        for i in 0..<3 {
          head[i].go(V(i == 0 ? 0 : -0.05, i == 0 ? 0.02 : 0.05, -0.15), V(-0.18, 0, 0), cocked)
          strike(i, peak + Float(i) * 0.6, V(i == 0 ? 0 : -0.075, i == 0 ? -0.34 : -0.27, 0.34), V(0.72, 0, 0))
        }
        hips.x += 0.46 * down
        shift += V(0, -0.10, 0.10) * down
        if b.move != .doubleEdge { break }
        // It hurts both of them. Shake it off on the way back.
        let daze = pulse(h, peak + 12, peak + 16, 30, 37) * w
        for i in 0..<3 {
          let a = h * 0.62 + Float(i) * 2.1
          head[i].at += V(0.05 * sin(a), -0.05, 0.03 * cos(a)) * daze
          head[i].look += V(0.12 * cos(a), 0, 0.30 * sin(a)) * daze
        }
      case .flail, .outrage:
        // No plan at all. Three heads swung like chains.
        let wild = pulse(t, 46, 64, 400, 401) * (1 - smooth(h, peak + 8, peak + 18)) * w
        for i in 0..<3 {
          let a = (t + max(0, h) * 2.4) * (0.235 + 0.031 * Float(i)) + Float(i) * 2.2
          head[i].at += V(0.07 * sin(a), -0.09 + 0.07 * cos(a * 1.3), 0.09 * cos(a)) * wild
          head[i].look += V(0.36 * cos(a * 1.3), 0.52 * sin(a), 0.42 * cos(a)) * wild
          head[i].bill += (0.28 + 0.2 * sin(a * 1.7)) * wild
          strike(i, peak + Float(i) * 2.5, V(-0.04, -0.30, 0.32), V(0.55, 0, 0))
        }
        hips += V(0.30 * down, 0.10 * sin(t * 0.235) * wild, 0.06 * cos(t * 0.235) * wild)
      case .bite, .astonish, .knockOff:
        // The sour one bites and will not let go. The other two pull.
        strike(2, peak, V(-0.11, -0.32, 0.36), V(0.34, -0.08, 0.1), gape: 0.7)
        let tug = pulse(h, peak, peak + 2, peak + 7, peak + 13) * w
        head[2].go(V(-0.11, -0.30, 0.30), V(0.20, 0, 0.35 * sin(h * 1.3)), tug)
        head[0].go(V(0, 0.02, -0.12), V(-0.12, 0, 0), max(cocked * 0.8, tug))
        head[1].go(V(0, 0.02, -0.12), V(-0.10, 0, 0.1), max(cocked * 0.8, tug))
        hips.x += 0.38 * down - 0.16 * pulse(h, peak + 3, peak + 7, peak + 8, peak + 14) * w
      case .doubleKick, .lowKick, .stomp:
        // The far leg stands, the near one comes up under the chest and out.
        let lift = pulse(h, peak - 6, peak - 3, peak - 2, peak + 1) * w
        let kick = pulse(h, peak - 3, peak, peak + 2, peak + 8) * w
        foot[0] += V(-0.03, 0.42, -0.04) * lift + V(-0.05, 0.52, 0.52) * kick
        heel[0] = heel[0] * (1 - max(lift, kick))
        toes += 0.8 * lift - 0.6 * kick
        hips.x -= 0.34 * kick - 0.10 * lift
        shift += V(-0.04, -0.02, -0.06) * kick
        all(V(0, -0.02, 0.10), V(0.24, 0, 0), kick)
      default:
        // One, two, three. The middle bill opens the guard for the others.
        for i in 0..<3 {
          head[i].go(V(i == 0 ? 0 : -0.02, i == 0 ? 0 : 0.04, -0.13), V(0.20, 0, 0), cocked)
          head[i].at.y += 0.012 * sin(t * 0.31 + Float(i) * 2) * cocked
        }
        strike(0, peak, V(0, -0.36, 0.35), V(0.40, 0, 0))
        if b.move != .quickAttack {
          strike(1, peak + 4, V(-0.10, -0.29, 0.36), V(0.36, -0.07, 0.10), gape: 0.3)
          strike(2, peak + 8, V(-0.10, -0.30, 0.36), V(0.36, -0.07, 0.10), gape: 0.3)
        } else {
          strike(1, peak + 1, V(-0.08, -0.27, 0.34), V(0.34, -0.05, 0))
          strike(2, peak + 1, V(-0.08, -0.28, 0.34), V(0.34, -0.05, 0))
        }
        hips.x += 0.42 * down
        shift += V(0, -0.09, 0.09) * down
      }
      tail += V(0.75, 0, 0.45) * down
      let settle = pulse(h, 31, 34, 34, 38)
      crouch(0.35 * settle)
    }

    // Off the ground. The stage flies the bird, the legs keep running.
    mutating func soar(_ b: BattleBeat, _ live: Float, _ height: Float) {
      let air = smooth(height, 0.05, 0.36) * live
      let a = b.age * 0.27 + max(0, b.impact) * 0.35
      for i in 0..<2 {
        let c = a + (i == 0 ? 0 : .pi)
        foot[i] += V(0, 0.15 + 0.10 * max(0, sin(c)), 0.24 * cos(c) - 0.04) * air
      }
      hips.x += 0.22 * air
      let dive = pulse(b.impact, 0, 5, 9, 16) * live
      for i in 0..<3 {
        head[i].go(V(i == 0 ? 0 : -0.04, i == 0 ? -0.12 : -0.08, 0.18), V(0.05, 0, 0), air)
        head[i].go(V(i == 0 ? 0 : -0.10, -0.30, 0.34), V(0.32, 0, 0), dive)
        head[i].at.y += 0.03 * sin(a + Float(i) * 2.1) * air * (1 - dive)
        head[i].crest -= 0.9 * air
      }
      tail += V(1.0, 0, 0.8) * air
      let gather = pulse(b.age, 2, 14, 18, 30) * live * (1 - air)
      crouch(1.1 * gather)
    }

    // MARK: Calls and casts

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact, w = live
      let gather = pulse(t, 6, 38, 52, 72) * w
      let hold = smooth(t, 58, 84) * w * (1 - smooth(h, 9, 30)) * (b.status ? 1 - smooth(t, 150, 196) : 1)
      switch b.move {
      case .growl, .roar, .screech, .supersonic, .leer, .howl:
        // A round for three voices. Each comes in over the last.
        crouch(0.5 * gather)
        for i in 0..<3 {
          let d = Float(i) * 13
          let breath = pulse(t, 18 + d, 40 + d, 54 + d, 64 + d) * w
          let call = pulse(t, 56 + d, 64 + d, 138 + d * 0.5, 166 + d * 0.5) * w
          let shake = sin(t * (b.move == .screech ? 0.95 : 0.55) + Float(i) * 2)
          head[i].at += V(0, 0.03, -0.09) * breath
          head[i].look += V(-0.30, 0, 0) * breath
          head[i].go(V(i == 0 ? 0 : 0.02, -0.06, 0.16), V(-0.04, i == 0 ? 0 : -0.10, 0), call)
          head[i].look.z += 0.06 * shake * call
          head[i].bill += b.move == .leer ? 0 : (0.62 + 0.10 * shake) * call
          head[i].crest += 1.0 * call + 0.3 * breath
        }
        hips.x += 0.14 * hold
        tail += V(0.35, 0, 0.8) * hold
      case .hyperBeam, .solarBeam, .iceBeam, .flamethrower, .fireBlast, .thunder, .thunderbolt, .blizzard,
        .shadowBall, .sludgeBomb, .waterGun, .hydroPump, .weatherBall, .waterPulse, .ember, .dragonBreath, .toxic:
        // Bills laid together at one point, held there, and thrown back.
        crouch(0.9 * gather + 0.55 * hold)
        let fire = pulse(h, 0, 3, 14, 30) * w
        let throb = sin(t * 0.8) * hold
        head[0].go(V(0, 0.02, -0.10), V(-0.30, 0, 0), gather)
        head[0].go(V(0, -0.16, 0.18 + 0.006 * throb), V(0.02, 0, 0), max(hold, fire))
        for i in 1..<3 {
          head[i].go(V(0.05, 0.03, -0.08), V(-0.26, 0.22, 0.12), gather)
          head[i].go(V(-0.03, -0.12, 0.19 + 0.006 * throb), V(0, -0.29, 0), max(hold, fire))
        }
        for i in 0..<3 {
          head[i].bill += 0.34 * hold + 0.36 * fire
          head[i].crest += 0.7 * hold
          head[i].at += V(0, 0.03, -0.06) * fire
        }
        hips.x += 0.10 * hold - 0.16 * fire
        shift.z -= 0.05 * fire
        tail += V(0.5, 0, 1.0) * max(hold, fire)
      case .swift, .sonicBoom, .airCutter, .gust, .twister, .magicalLeaf, .bulletSeed:
        // Three flicks of the head, near to far, over and over until it lands.
        crouch(0.5 * gather + 0.25 * hold)
        for i in 0..<3 {
          let s = t + max(0, h) - Float([1, 0, 2][i]) * 11
          let c = (s.truncatingRemainder(dividingBy: 33) + 33).truncatingRemainder(dividingBy: 33)
          let coil = pulse(c, 0, 8, 9, 13), flick = pulse(c, 9, 13, 14, 26)
          head[i].at += (V(0.02, 0.02, -0.10) * coil + V(0, -0.07, 0.15) * flick) * hold
          head[i].look += (V(-0.22, 0.42, 0.20) * coil + V(0.16, -0.16, -0.08) * flick) * hold
          head[i].bill += 0.30 * flick * hold
          head[i].crest += 0.6 * coil * hold
        }
        tail += V(0.3, 0, 0.6) * hold
      case .mudSlap, .sandAttack:
        // Turn half away and send the turf back with one long kick.
        let set = pulse(t, 16, 44, 210, 240) * w * (1 - smooth(h, 8, 24))
        for (at, power) in [(Float(48), Float(0.7)), (66, 0.85), (84, 1)] {
          let wind = pulse(t, at, at + 6, at + 7, at + 10) * w
          let kick = pulse(t, at + 7, at + 11, at + 12, at + 18) * w
          foot[0] += (V(0, 0.09, -0.24) * wind + V(0, 0.12, 0.27) * kick) * power
          toes += (0.7 * wind - 0.7 * kick) * power
          hips += V(-0.06 * kick + 0.06 * wind, 0, 0) * power
        }
        shift += V(-0.06, -0.06, -0.02) * set
        hips.z += 0.07 * set
        all(V(0, -0.02, -0.02), V(0.34, 0, 0), 0.7 * set)
      case .taunt, .attract, .confuseRay, .hypnosis, .yawn, .flash:
        // The sly one does the talking. The others lean in behind it.
        head[1].go(V(-0.02, -0.03, 0.17), V(-0.10, -0.12, 0.26), max(gather, hold))
        let jeer = hold * max(0, sin(t * 0.36))
        head[1].at.y += 0.03 * jeer
        head[1].bill += 0.32 * jeer
        head[1].look.z += 0.16 * sin(t * 0.18) * hold
        head[0].go(V(0, 0.02, -0.05), V(0.10, 0.20 * -sour, 0), hold)
        head[2].go(V(0.02, 0, -0.04), V(0.06, -0.24, 0), hold)
        for i in [0, 2] { head[i].bill += 0.20 * hold * max(0, sin(t * 0.36 - 0.9 * Float(i))) }
        hips.z += 0.04 * hold
        crests(0.35 * hold)
        tail += V(0.25, 0.10 * sin(t * 0.18), 0.5) * hold
      case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow, .sandstorm:
        // Up on one leg, then the whole weight down through the heel.
        for beat in [Float(52), 78, 104] {
          let i = beat == 78 ? 1 : 0
          let lift = pulse(t, beat, beat + 11, beat + 13, beat + 18) * w
          let drop = pulse(t, beat + 16, beat + 19, beat + 20, beat + 28) * w
          foot[i].y += 0.30 * lift
          foot[i].z += 0.06 * lift
          shift += V(i == 0 ? -0.05 : 0.05, 0.02, 0) * lift - V(0, 0.13, 0) * drop
          hips += V(-0.10, 0, i == 0 ? 0.06 : -0.06) * lift + V(0.16, 0, 0) * drop
          all(V(0, 0.02, -0.04), V(-0.16, 0, 0), lift)
          for k in 0..<3 { head[k].at.y -= 0.05 * drop; head[k].look.x += 0.18 * drop }
        }
        crests(0.6 * hold)
      default:
        // Anything else is shouted at the sky.
        crouch(0.7 * gather)
        for i in 0..<3 {
          let d = Float(i) * 7
          let rise = pulse(t, 48 + d, 70 + d, 146, 190) * w
          head[i].go(V(i == 0 ? 0 : 0.03, i == 0 ? 0.03 : 0.075, -0.02), V(-0.62, i == 0 ? 0 : 0.16, 0), rise)
          head[i].bill += (0.42 + 0.10 * sin(t * 0.5 + d)) * rise
          head[i].crest += 0.8 * rise
        }
        shift.y += 0.03 * hold
        hips.x -= 0.10 * hold
        tail += V(0.45, 0, 1.0) * hold
      }
    }

    mutating func gatherSelf(_ b: BattleBeat, _ live: Float) {
      let t = b.age, w = live
      switch b.move {
      case .rest, .recover:
        // Fold the legs under and lay three heads on one warm back.
        let down = smooth(t, 14, 58) * w
        sit = max(sit, down)
        shift.y -= 0.50 * down
        for i in 0..<3 {
          let d = Float([1, 0, 2][i]) * 14
          let tuck = smooth(t, 34 + d, 74 + d) * w
          let puff = 0.010 * sin(t * 0.07 + Float(i))
          // The outer two sleep with their bills turned back over the plumage.
          head[i].go(
            V(i == 0 ? 0 : 0.03, (i == 0 ? -0.10 : -0.18) + puff, i == 0 ? 0.08 : -0.36),
            i == 0 ? V(0.42, 0.10, 0.10) : V(0.26, 2.55, 0), tuck)
          head[i].crest -= 0.7 * tuck
          head[i].bill += 0.16 * pulse(t, 30 + d, 38 + d, 44 + d, 54 + d) * w
        }
        tail += V(1.02, 0, 0.1) * down
      case .protect, .reflect, .lightScreen, .block, .substitute, .harden, .defenseCurl:
        // Close ranks: low, outer necks crossed in front, middle bill over them.
        let brace = pulse(t, 20, 52, 148, 196) * w
        let knock = pulse(t, 88, 92, 95, 110) * w
        crouch(1.15 * brace)
        head[0].go(V(0, -0.10, -0.06), V(0.22, 0, 0), brace)
        for i in 1..<3 {
          head[i].go(V(-0.14, i == 1 ? -0.02 : -0.11, i == 1 ? 0.18 : 0.13), V(0.10, -0.50, -0.12), brace)
        }
        crests(0.7 * brace)
        shift.z -= 0.05 * knock
        hips.x -= 0.09 * knock
        for i in 0..<3 { head[i].at.z -= 0.035 * knock }
        tail += V(0.3, 0, 1.0) * brace
      default:
        // Stamp, stamp, and three crests up on the last one.
        for (n, beat) in [Float(24), 44, 64].enumerated() {
          let i = n % 2
          let lift = pulse(t, beat, beat + 8, beat + 9, beat + 13) * w
          let drop = pulse(t, beat + 12, beat + 14, beat + 15, beat + 22) * w
          foot[i].y += 0.18 * lift
          shift += V(i == 0 ? -0.045 : 0.045, 0, 0) * lift - V(0, 0.07, 0) * drop
          hips.z += (i == 0 ? 0.05 : -0.05) * lift
          for k in 0..<3 { head[k].at.y -= 0.03 * drop }
        }
        let flare = pulse(t, 78, 94, 150, 194) * w
        let power = sin(t * 0.9) * flare
        for i in 0..<3 {
          head[i].go(V(i == 0 ? 0 : 0.05, 0.05, 0.02), V(-0.30, i == 0 ? 0 : 0.20, 0.02 * power), flare)
          head[i].bill += 0.46 * pulse(t, 84 + Float(i) * 6, 92 + Float(i) * 6, 128, 150) * w
        }
        crests(1.1 * flare)
        shift.y += 0.035 * flare
        tail += V(0.6, 0, 1.2) * flare
      }
    }

    // MARK: Taking it

    mutating func defend(_ b: BattleBeat, _ live: Float, _ moved: V, _ lift: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Skip aside. The heads leave first and the feet catch up.
        let slip = pulse(t, 44, 60, 90, 112) * live
        track = moved
        let out = phase(t, 50, 80), home = phase(t, 98, 134)
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0 : 0.2, i == 0 ? 0.8 : 1), v = phase(home, i == 0 ? 0.2 : 0, i == 0 ? 1 : 0.8)
          foot[i] = V(0.52 * (smooth(u, 0, 1) - smooth(v, 0, 1)), 0.17 * arc(u) + 0.10 * arc(v), 0)
        }
        track = V(0.52 * (smooth(out, 0, 1) - smooth(home, 0, 1)) , 0.06 * arc(out), 0)
        hips += V(-0.08, 0, -0.10) * slip
        for i in 0..<3 {
          let d = Float(i) * 3
          let duck = pulse(t, 42 + d, 52 + d, 74 + d, 92 + d) * live
          head[i].at += V(0.02, i == 0 ? -0.10 : -0.05, -0.12) * duck
          head[i].look += V(0.05, 0, i == 0 ? 0.25 : 0.12) * duck
        }
        // Then the sly one cannot resist.
        let jeer = pulse(t, 96, 104, 126, 140) * live
        head[1].go(V(-0.02, 0, 0.12), V(-0.12, -0.05, 0.22), jeer)
        head[1].bill += 0.30 * jeer * max(0, sin(t * 0.55))
        tail += V(0.4, -0.2, 0.7) * slip
        return
      }
      // Braced from the wind-up on, with every head on the attacker.
      let wary = smooth(t, 30, 80) * live * (1 - smooth(h, 0, 3))
      crouch(0.28 * wary)
      for i in 0..<3 { head[i].go(V(i == 0 ? 0 : -0.01, 0.01, -0.05), V(0.10, i == 0 ? 0 : -0.10, 0), wary) }
      crests(0.45 * wary)
      let shove = b.pressure * live
      if b.status {
        hips.x -= 0.14 * shove
        for i in 0..<3 {
          head[i].at += V(0.01, -0.02, -0.09) * shove
          head[i].look += V(0.10, 0.24 * sin(t * 0.4 + Float(i) * 2), 0.10) * shove
        }
        track = moved * V(0.5, 0, 0.5)
        shift.y -= 0.05 * shove
        return
      }
      track = moved
      guard h >= 0 else { return }

      // Two feet in the air at most for a dozen ticks: a skipping recoil,
      // hold the prints, then step home, near foot first.
      let leave = phase(h, max(2, stop - 16), stop - 1), home = b.knockout ? 0 : phase(h, stop + 2, 37)
      for i in 0..<2 {
        let u = phase(leave, i == 0 ? 0.10 : 0, i == 0 ? 1 : 0.86)
        let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
        let size = min(1, length(mark) * 3)
        foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
        foot[i].y = (0.10 * arc(u) + 0.09 * arc(v)) * size
        heel[i] += 0.4 * pulse(home, i == 0 ? 0 : 0.36, i == 0 ? 0.06 : 0.44, i == 0 ? 0.1 : 0.48, i == 0 ? 0.3 : 0.7) * size
      }
      track.y = 0.05 * arc(leave)
      if b.knockout { track += (mark * smooth(leave, 0, 1) - track * V(1, 0, 1)) * smooth(h, 6, 14) }
      // Thrown clean off the turf: the legs go with the body.
      let thrown = smooth(lift, 0.20, 0.55)
      for i in 0..<2 {
        let loose = track * V(1, 0, 1) + V(0, lift * 0.9, i == 0 ? 0.14 : -0.10)
        foot[i] += (loose - foot[i]) * thrown
      }
      track.y += (lift - track.y) * thrown
      let hit = pulse(h, 0, 3, 5, 17)
      hips += V(-0.30, 0.10, 0.05) * hit
      shift += V(0, -0.09, -0.05) * hit
      tail += V(0.9, 0.2, 0.9) * hit
      // The blow runs up the necks. The middle one takes it, the others whip.
      for i in 0..<3 {
        let d = Float([0, 2, 3][i])
        let snap = pulse(h, d, d + 3, d + 4, d + 13)
        let whip = pulse(h, d + 7, d + 11, d + 12, d + 21)
        head[i].at += V(i == 0 ? 0.03 : 0.05, -0.07, -0.17) * snap + V(0, -0.09, 0.09) * whip
        head[i].look += V(-0.62, i == 0 ? 0.16 : 0.34, i == 0 ? 0.12 : 0.28) * snap + V(0.40, 0, -0.1) * whip
        head[i].bill += 0.55 * pulse(h, d, d + 2, d + 7, d + 14)
        head[i].crest += 0.9 * snap - 0.5 * whip
      }
      if b.knockout { faint(h) } else {
        // Furious again before the feet are back.
        let glare = pulse(h, 24, 30, 34, 38)
        for i in [0, 2] { head[i].at.z += 0.05 * glare; head[i].crest += 0.8 * glare }
      }
    }

    // The knees go, the body sits down hard, and the necks follow one by one.
    // The middle head gets up once more to look, and then it does not.
    mutating func faint(_ h: Float) {
      let buckle = smooth(h, 6, 14), drop = phase(h, 11, 21)
      let fall = drop * drop
      let bump = arc(phase(h, 21, 27))
      shift.y -= 0.16 * buckle * (1 - fall) + 0.665 * fall - 0.016 * bump
      sit = max(sit, smooth(h, 9, 20))
      let tip = smooth(h, 19, 30)
      hips = hips * (1 - fall) + V(0.10 * buckle + 0.10 * tip, 0, -0.20 * tip)
      tail += V(1.22, 0, 0.6) * fall
      let rally = pulse(h, 16, 21, 22, 28)
      for (i, start, spot, look) in [
        (2, Float(8), V(0.17, -0.13, 0.30), V(0.02, 0.62, 0.45)), (1, 12, V(0.17, -0.13, 0.20), V(0.02, 0.95, 0.55)),
        (0, 21, V(0.01, -0.12, 0.37), V(0.02, 0.10, 0.22)),
      ] {
        let u = phase(h, start, start + 11)
        let limp = u * u * (3 - 2 * u)
        head[i].limp = limp
        head[i].go(spot, look, limp)
        head[i].at.y += 0.02 * arc(phase(h, start + 11, start + 17))
        head[i].bill = head[i].bill * (1 - limp) + 0.10 * limp
        head[i].crest -= 0.9 * limp
      }
      head[0].at += V(0, 0.05, 0) * rally
      head[0].look.x -= 0.20 * rally
    }

    // MARK: Winning and arriving

    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let dip = pulse(t, 0, 9, 11, 17) * w
        let u = phase(t, 13, 38)
        let leap = arc(u) * w
        let land = pulse(t, 35, 40, 42, 53) * w
        crouch(1.1 * dip + 1.0 * land)
        track.y += 0.40 * leap
        // Click the heels at the top of it.
        let kick = arc(phase(t, 17, 34)) * w
        foot[0] += V(-0.06 * kick, 0.40 * leap + 0.13 * kick, -0.10 * kick)
        foot[1] += V(0.02 * kick, 0.40 * leap + 0.10 * kick, 0.12 * kick)
        for i in 0..<3 {
          let d = Float([1, 0, 2][i]) * 7
          let shout = pulse(t, 14, 22, 32, 44) * w
          let crow = pulse(t, 44 + d, 50 + d, 58 + d, 68 + d) * w
          head[i].go(V(i == 0 ? 0 : 0.06, 0.04, 0), V(-0.45, i == 0 ? 0 : 0.22, 0), shout)
          head[i].go(V(i == 0 ? 0 : 0.03, 0.05, -0.02), V(-0.72, 0, 0), crow)
          head[i].bill += 0.55 * max(shout, crow)
          head[i].crest += 0.9 * max(shout, crow)
        }
        tail += V(0.7, 0, 1.2) * leap + V(0.3, 0, 0.5) * land
      } else {
        // Dead level stare, then the sly one starts and nobody can help it.
        for i in 0..<3 {
          let d = Float([2, 0, 1][i]) * 9
          let laugh = pulse(t, 8 + d, 16 + d, 58, 78) * w
          let beat = max(0, sin((t - d) * 0.62))
          head[i].go(V(i == 0 ? 0 : 0.02, 0.03, -0.02), V(-0.36, 0, i == 0 ? 0 : 0.10), laugh)
          head[i].at += V(0, 0.03, 0.02) * beat * laugh
          head[i].look.x -= 0.10 * beat * laugh
          head[i].bill += (0.16 + 0.34 * beat) * laugh
          head[i].crest += 0.5 * laugh
        }
        shift.y += 0.012 * pulse(t, 14, 22, 58, 78) * max(0, sin(t * 0.62)) * w
        tail += V(0.3, 0, 0.7) * pulse(t, 10, 24, 58, 78) * w
      }
    }

    // Out of the ball with everything folded, down on both feet, and then
    // the heads come up in order of rank.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -15, 0)
      let land = pulse(t, -4, 1, 3, settle + 2)
      crouch(1.0 * tuck + 1.25 * land)
      for i in 0..<2 { foot[i].y += (0.17 - 0.03 * Float(i)) * tuck }
      for i in 0..<3 {
        let d = Float([0, 9, 5][i])
        let low = 1 - smooth(t, d + 1, d + 9)
        let pop = pulse(t, d + 5, d + 11, d + 13, d + 24)
        head[i].go(V(i == 0 ? 0 : -0.08, -0.17, 0.04), V(0.40, 0, 0), low)
        head[i].at += V(0, 0.045, 0.02) * pop
        head[i].look.x -= 0.14 * pop
        head[i].bill += 0.50 * pulse(t, d + 7, d + 11, d + 16, d + 23)
        head[i].crest += 1.0 * pop - 0.5 * low
      }
      tail += V(0.6, 0, 1.0) * land + V(0.8, 0, 0.2) * tuck
    }
  }

  // MARK: The stage

  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var aloft = false
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  private static func at(_ b: BattleBeat, _ contact: Float?, _ actor: Float) -> V {
    var c = b
    c.contact = contact
    var p = Pose(position: .zero, yaw: 0)
    c.apply(&p, actor: actor)
    return lane(p.position, actor)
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
    var weight: Float = 1, motion: Float = 1
    var busy = pulse(cheer, 0, 9, 62, 80)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 9, last)
      weight = hold * rest
      motion = b.missed ? 1 : hold + (1 - hold) * smooth(b.impact, 0, 6)
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        fadeLift = smooth(b.impact, 33, 46)
      }
    }
    var entry: Float?
    if shot == nil, event.inBattle, cheer == 0 {
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 {
        let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 200) - 57) - lag
        if t < 40 { entry = t; busy = max(busy, 1 - smooth(t, 24, 40)) }
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy, sour: actor))
    out.root = root
    out.fadeLift = fadeLift
    out.yaw = 0.40 * tanh(root.yaw * motion / 0.40)
    let moved = lane(root.position, actor) * motion
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .fly, .aerialAce, .skyAttack, .dig, .dive, .faintAttack:
          out.aloft = true
          out.stance.soar(b, weight, abs(root.lift))
        case _ where b.targetsSelf:
          out.stance.gatherSelf(b, weight)
        case _ where b.ranged:
          // Stand on the prints and lean with whatever the stage asks.
          out.stance.track = moved * V(0.5, 0, 0.5)
          out.yaw *= 0.6
          out.stance.cast(b, weight)
        default:
          out.yaw = 0
          // Where the move will meet its target, and how long that takes.
          var full = b
          full.missed = false
          full.age = min(200, max(110, b.age))
          // The bills arrive a full neck ahead of the feet, so pull up short.
          let halt: Float = 1.2
          var mark = V.zero, peak: Float = 1
          for h in stride(from: Float(1), through: 13, by: 2) {
            let p = at(full, h, actor)
            if p.z > mark.z + 0.02 { mark = p; peak = h }
          }
          mark.x = 0
          var wait = full
          wait.missed = false
          wait.age = 116
          let stand = at(wait, nil, actor).z
          let far = max(0.45, mark.z)
          let ready = b.missed ? 1 : stand < 0.25 * far ? 0 : min(1, stand / far)
          wait.age = b.age - (b.contact ?? 0)
          // Nobody calls the stride of a miss, so it keeps its own time.
          let reach = b.missed
            ? smooth(b.age, 44, 94) : min(1, max(0, at(wait, nil, actor).z / max(0.1, stand)))
          mark.z = min(far, halt)
          out.stance.hunt(b, weight, mark, reach, ready, peak)
          out.stance.track.x += 0.3 * moved.x
        }
        if b.knockout {
          out.stance.celebrate(b.impact - (b.move == .absorb ? 68 : 32), 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        // Defenders of a self-aimed move have nothing to answer.
        if !b.status && b.impact >= 0 {
          let shift = (b.contact ?? 0) - b.impact
          for h in stride(from: Float(9), through: 30, by: 3) {
            let p = at(b, h + shift, actor)
            if length(p) > length(out.stance.mark) + 0.03 {
              out.stance.mark = p
              out.stance.stop = h
            }
          }
          if b.knockout { out.stance.mark = at(b, 40 + shift, actor) }
        }
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if let t = entry {
      out.stance.arrive(t, hero ? 10 : 14)
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot also turns and hops the root. Match it to undo it.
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
    guard joints.count == 58, joints[1].name == "LThigh", joints[25].name == "HeadA",
      joints[35].name == "HeadB", joints[45].name == "HeadC", joints[57].name == "RTail2"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 7)
    var frame = matrix_identity_float4x4
    if !now.aloft {
      // Field tilts about ground zero after skinning. Undo that and solve on
      // a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right), unturn = Q(angle: -root.yaw, axis: up)
      frame = M(unpitch * unturn * Q(angle: now.yaw, axis: up))
      frame.columns.3 = SIMD4(
        unpitch.act(unturn.act(track - delta) - up * (root.lift * (1 - now.fadeLift))), 1)
    }
    return solve(joints, now, late, later, near).map { frame * $0 }
  }

  // MARK: The bird

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // How each head is carried at ease, from the bind: out, up, forward.
  private static let carry = [V(0, -0.028, 0.045), V(0.150, -0.120, 0.120), V(0.168, -0.085, -0.010)]

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float
  ) -> [M] {
    let p = now.stance, l = late.stance
    let angles = V(1, near, near)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      m[i] = transform(q, j[i].pivot, j[i].parent < 0 ? j[i].pivot : point(m[j[i].parent], j[i].pivot))
    }
    let hips = turn(p.hips * angles)

    // Feet first. Pick the hip height that both legs can reach.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y - up * 0.045
    let hub = j[0].pivot
    var feet = [(V, Q)]()
    let thigh = length(j[2].pivot - j[1].pivot), shin = length(j[3].pivot - j[2].pivot)
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 11
      let base = j[k + 2].pivot
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      // A long bird stands with one foot forward and both turned out.
      let print = V(base.x + s * 0.035, 0, base.z + (i == 0 ? 0.060 : -0.065))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, p.foot[i].y)
      let heel = min(1.1, p.heel[i]) * (1 - smooth(height, 0.04, 0.2))
      let hang = min(0.85, 2.6 * height) * (1 - 0.6 * smooth(p.toes, 0, -0.6))
      let stand = Q(angle: 0.13 * s - now.yaw * (1 - smooth(height, 0, 0.1)), axis: up)
        * Q(angle: heel + hang, axis: right)
      // Roll over the ball of the foot, not the ankle.
      let ball = V(0, 0.026 - base.y, 0.135)
      ankle.y = base.y + height
      let toe = Q(angle: 0.13 * s, axis: up)
      ankle += toe.act(ball) - (toe * Q(angle: heel + hang, axis: right)).act(ball)
      if p.sit > 0 {
        // Folded under: feet slide back and out beside the plumes.
        ankle += V(s * 0.105, 0, -0.10) * p.sit
      }
      let socket = hub + hips.act(j[k].pivot - hub)
      let total = thigh + shin - 0.004
      var flat = (ankle - socket - center) * V(1, 0, 1)
      if length(flat) > total * 0.88 {
        ankle -= flat * (1 - total * 0.88 / length(flat))
        flat = (ankle - socket - center) * V(1, 0, 1)
      }
      let run = length(flat)
      let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, stand))
    }
    m[0] = transform(hips, hub, hub + center)
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 11
      let (ankle, stand) = feet[i]
      let hip = point(m[0], j[k].pivot)
      let span = ankle - hip
      let d = max(abs(thigh - shin) + 0.02, min(thigh + shin - 0.001, length(span)))
      let line = span / max(0.0001, length(span))
      let end = hip + line * d
      // Hocks point backwards; sitting, they splay and stay off the turf.
      let pole = V(s * 0.10, -line.z, line.y) * (1 - p.sit) + V(s * 0.75, 0.70, 0.35) * p.sit
      let along = (thigh * thigh - shin * shin + d * d) / (2 * d)
      let radial = normalize(pole - line * dot(line, pole))
      let hock = hip + line * along + radial * sqrt(max(0, thigh * thigh - along * along))
      func aim(_ link: Int, _ from: V, _ to: V) {
        let bind = normalize(j[link + 1].pivot - j[link].pivot)
        // Keep the leg's front facing front while it swings.
        let facing = Q(angle: 0.13 * s * 0.6 + 0.5 * p.hips.y * near, axis: up)
        m[link] = transform(Q(from: facing.act(bind), to: normalize(to - from)) * facing, j[link].pivot, from)
      }
      aim(k, hip, hock)
      aim(k + 1, hock, end)
      m[k + 2] = transform(stand, j[k + 2].pivot, end)
      // Toes stay flat while the heel rises and close when they leave.
      let height = max(0, p.foot[i].y)
      let heel = min(1.1, p.heel[i]) * (1 - smooth(height, 0.04, 0.2))
      let curl = min(0.75, 3.2 * height) * (1 + (i == 0 ? p.toes : 0)) + 0.25 * p.sit
      let flat = stand * Q(angle: -0.45 * heel, axis: right)
      let tip = stand * Q(angle: -heel, axis: right)
      for (a, b) in [(3, 4), (6, 7), (8, 9)] {
        attach(k + a, flat * Q(angle: 0.35 * curl, axis: right))
        attach(k + b, tip * Q(angle: 0.95 * curl, axis: right))
      }
      attach(k + 5, stand * Q(angle: -0.4 * heel - 0.7 * curl, axis: right))
    }

    // Loose parts answer to how the body has just moved.
    let v0 = (p.track + p.shift - l.track - l.shift) / 3
    let v1 = (l.track + l.shift - later.stance.track - later.stance.shift) / 4
    let rush = max(-1, min(1, v0.z * 14))
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let drop = max(-0.6, min(0.6, -v0.y * 10))

    for i in 0..<3 {
      let k = 21 + 10 * i
      let s: Float = i == 0 ? near : i == 1 ? 1 : -1
      let side = V(s, 1, 1)
      let h = p.head[i], before = l.head[i]
      let gaze = turn(h.look * V(1, s, -s))
      // The skull rides with the hips' travel and part of their pitch. It
      // does not ride the breathing or the roll at all.
      let ease = carry[i] * side
      let rest = j[k + 4].pivot
      let half = turn(p.hips * angles * V(0.6, 0.6, 0.2))
      var goal = hub + half.act(rest - hub) + center + up * 0.045 + (ease + h.at * side)
      let foot = point(m[0], j[k].pivot)
      let reach: Float = 4 * 84 / 768 - 0.004
      if h.limp > 0 {
        // Dead weight. Lay it out from the shoulder, not from the bind.
        let laid = foot + V(ease.x + h.at.x * s, 0, h.at.z)
        goal += (V(laid.x, 0.075, laid.z) - goal) * h.limp
      }
      var span = goal - foot
      // A pipe this stiff will not fold up into the shoulders.
      let short: Float = 0.285
      if length(span) < short { span *= short / max(0.02, length(span)); goal = foot + span }
      if length(span) > reach { span *= reach / length(span); goal = foot + span }
      // Neither a bill nor a cheek goes through the turf.
      let floor: Float = 0.006
      let bill = goal.y + gaze.act(V(0, 0.115, 0.575)).y
      let cheek = goal.y + gaze.act(V(0, 0.120, 0)).y - 0.165
      goal.y += max(0, floor - min(bill, cheek))

      // Out of the shoulders forwards, up through the throat: a loose S.
      let lead = m[0].columns.1, body = V(lead.x, lead.y, lead.z)
      let front = hips.act(forward)
      let limpness = h.limp
      let t0 = normalize(body + front * (0.75 - 0.45 * limpness) + V(s * (i == 0 ? 0 : 0.30), 0, 0))
      let drag = (h.at - before.at) * side * 0.5
      let t1 = normalize(gaze.act(V(0, 1, -0.10)) * (1 - 0.75 * limpness) + span * 1.2 * limpness - drag)
      var node = [foot]
      for n in 1...4 {
        let u = Float(n) / 4, u2 = u * u, u3 = u2 * u
        let c0: Float = 2 * u3 - 3 * u2 + 1, c1: Float = u3 - 2 * u2 + u
        let c2: Float = 3 * u2 - 2 * u3, c3: Float = u3 - u2
        node.append(foot * c0 + t0 * (0.62 * c1) + goal * c2 + t1 * (0.55 * c3))
      }
      let link = length(j[k + 1].pivot - j[k].pivot)
      for _ in 0..<10 {
        node[4] = goal
        for n in stride(from: 3, through: 0, by: -1) { node[n] = node[n + 1] + normalize(node[n] - node[n + 1]) * link }
        node[0] = foot
        for n in 1...4 { node[n] = node[n - 1] + normalize(node[n] - node[n - 1]) * link }
      }
      for n in 0..<4 {
        let u = (Float(n) + 0.5) / 4
        let twist = simd_slerp(hips, gaze, u)
        let dir = normalize(node[n + 1] - node[n])
        m[k + n] = transform(Q(from: twist.act(up), to: dir) * twist, j[k + n].pivot, node[n])
      }
      m[k + 4] = transform(gaze, rest, node[4])

      // Crest blades lag the skull and stand up with its temper.
      let whip = (before.look - h.look) * V(1, s, -s)
      let toss = max(-0.5, min(0.5, (h.at.y - before.at.y) * -3 + 0.4 * drop))
      let lift = max(-1, min(1.2, h.crest))
      let mane = gaze * turn(V(
        -0.24 * lift + 0.45 * whip.x + 0.4 * toss - 0.22 * max(0, rush), 0.40 * whip.y, 0.35 * whip.z))
      attach(k + 5, mane)
      let fan = 0.13 * max(-0.6, lift)
      attach(k + 6, mane * turn(V(0.55 * whip.x + 0.4 * toss - 0.12 * rush, 0.40 * whip.y, -fan + 0.4 * whip.z)))
      attach(k + 7, mane * turn(V(0.55 * whip.x + 0.4 * toss - 0.12 * rush, 0.40 * whip.y, fan + 0.4 * whip.z)))
      let gape = max(0, min(1, h.bill))
      attach(k + 8, gaze * Q(angle: 0.46 * gape, axis: right))
      attach(k + 9, gaze * Q(angle: -0.13 * gape, axis: right))
    }

    // Three plumes on one root. They stream in a run and fan with temper.
    let sway = (l.hips - p.hips) * angles
    let lift = max(-0.2, min(1.45, p.tail.x + 0.35 * max(0, rush) + 0.30 * max(0, drop)))
    let swing = near * p.tail.y + 0.8 * sway.y - 0.5 * sway.z
    let root = hips * turn(V(0.95 * lift - 0.5 * p.hips.x + 0.25 * surge, 0, swing * 0.5))
    attach(51, root)
    let spread = max(-0.3, min(1.3, p.tail.z))
    let ago = max(-0.2, min(1.35, l.tail.x))
    let trail = max(-0.4, min(0.4, 0.55 * (ago - lift) + 0.16 * drop - 0.18 * surge))
    for (n, s) in [(52, Float(0)), (54, 1), (56, -1)] {
      let sweep = root * turn(V(0.10 * abs(s) * spread + 0.5 * trail, 0, s * 0.24 * spread + 0.35 * swing))
      attach(n, sweep)
      attach(n + 1, sweep * turn(V(0.30 * lift + trail, 0, s * 0.10 * spread + 0.4 * swing)))
    }
    return m
  }
}
