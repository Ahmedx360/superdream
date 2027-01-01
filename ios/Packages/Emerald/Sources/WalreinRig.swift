import simd

// Regular 365 is Emerald 343. A ton and a half of blubber on four short
// flippers. The barrel leads, the flippers stay where they were put, and
// everything soft (paunch, mane, cheeks, fluke) arrives a few frames late.
enum WalreinRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let ahead = V(0, 0, 1)

  private enum J {
    static let hull = 0, rump = 1, chest = 2, paunch = 3, neck = 4, head = 5, jaw = 6
    static let tongue = 7, nose = 8, mane = 9, tail = 10, stem = 11, fringe = 12
    static let left = 13, mirror = 24, count = 35
    // Offsets inside each mirrored block.
    static let ruff = 0, lock = 1, cheek = 2, tuft = 3, fluke = 4
    static let arm = 5, palm = 6, digits = 7, thigh = 8, sole = 9, toes = 10
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func bound(_ x: Float, _ a: Float, _ b: Float) -> Float { min(b, max(a, x)) }

  // One instant of the battle. Soft parts sample earlier instants instead
  // of running on clocks of their own.
  private struct Moment {
    var tick: Int
    var beat: BattleBeat?
    var entry: Float?
    var cheer: Float
    var proud: Bool

    func earlier(_ d: Float) -> Moment {
      var m = self
      m.tick -= Int(d)
      m.entry = entry.map { $0 - d }
      m.cheer = max(0, cheer - d)
      if var b = beat {
        b.own = b.own.map { $0 - d }
        if let c = b.contact, c >= d {
          b.contact = c - d
        } else {
          let over = d - (b.contact ?? 0)
          b.contact = nil
          b.age = max(0, b.age - over)
        }
        m.beat = b
      }
      return m
    }
  }

  private struct Motion {
    let near: Float
    // Lane space, tiles. Ground carries the flipper prints with it.
    var shift = V.zero
    var ground = V.zero
    var foreAir: Float = 0
    var hindAir: Float = 0
    var pitch: Float = 0
    var yaw: Float = 0
    var roll: Float = 0
    var squash: Float = 0
    var rear: Float = 0      // chest lifts off the hips
    var twist: Float = 0     // chest turns on the hips
    var neck = V.zero        // pitch, yaw, roll
    var head = V.zero
    var gape: Float = 0
    var lick: Float = 0
    var sniff: Float = 0
    var flare: Float = 0
    var tail = V.zero        // raise, swing, curl
    var fan: Float = 0
    var nearHand = V.zero    // outward, up, forward from the print
    var farHand = V.zero
    var nearFoot = V.zero
    var farFoot = V.zero
    var claw: Float = 0      // digits press (+) or curl up (-)
    var slack: Float = 0

    // Watch the other fighter down the tusks, snuff the air, lift one
    // flipper and let it fall, shake out the mane, slap the fluke. The
    // breath is slow and deep, two of them for every glance.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0 else { return }
      let t = Float(((tick + (near < 0 ? 0 : 193)) % 432 + 432) % 432)
      let b = Float((tick % 108 + 108) % 108)
      let breath = smooth(b, 0, 41) - smooth(b, 49, 104)
      squash += w * (0.012 - 0.034 * breath)
      rear += w * 0.034 * breath
      neck.x -= w * 0.021 * breath
      flare += w * 0.07 * breath
      gape -= w * 0.05 * breath

      let look = pulse(t, 18, 41, 92, 121) - 0.72 * pulse(t, 130, 149, 184, 208)
      let snuff = pulse(t, 48, 52, 54, 60) + 0.8 * pulse(t, 62, 66, 68, 74) + pulse(t, 76, 81, 86, 98)
      neck.y += w * near * 0.17 * look
      head.y += w * near * 0.15 * look
      head.z -= w * near * 0.07 * look
      head.x -= w * (0.05 * snuff + 0.045 * pulse(t, 44, 56, 88, 104))
      sniff += w * snuff

      // Lean off the far flipper first, or it could not leave the floor.
      let lean = pulse(t, 206, 226, 243, 259)
      let raise = smooth(t, 222, 238) * (1 - smooth(t, 243, 249))
      let clap = pulse(t, 246, 250, 251, 264)
      roll += w * near * -0.052 * lean
      shift.x += w * near * 0.036 * lean
      farHand += w * raise * V(0.05, 0.17, 0.07)
      squash += w * 0.038 * clap
      neck.x += w * 0.04 * clap
      neck.y -= w * near * 0.09 * lean
      claw += w * (0.5 * raise - 0.25 * clap)

      let wring = pulse(t, 284, 293, 314, 334)
      let shake = sin((t - 284) * 0.46) * wring
      head.z += w * 0.21 * shake
      head.y += w * 0.10 * sin((t - 288) * 0.46) * wring
      neck.x += w * 0.13 * pulse(t, 272, 291, 312, 338)
      flare += w * 0.42 * wring
      gape += w * 0.12 * wring

      let hoist = smooth(t, 352, 370) * (1 - smooth(t, 373, 379))
      let slap = pulse(t, 377, 380, 382, 396)
      tail.x += w * (0.31 * hoist - 0.21 * slap)
      tail.z += w * (0.28 * hoist - 0.3 * slap)
      fan += w * (0.16 * hoist + 0.1 * slap)
      squash += w * 0.014 * slap
      tail.y += w * near * 0.08 * (pulse(t, 96, 124, 150, 190) - pulse(t, 260, 282, 300, 330))
    }

    // The cartridge may hold the caption for seconds. Paw the ground with
    // one flipper and grind the jaw. No body part returns on a single beat.
    mutating func wait(_ tick: Int, _ w: Float) {
      guard w > 0 else { return }
      let t = Float(((tick + (near < 0 ? 0 : 71)) % 149 + 149) % 149)
      let heave = pulse(t, 6, 31, 40, 69)
      let grit = pulse(t, 72, 80, 88, 101) + 0.7 * pulse(t, 106, 112, 118, 133)
      squash -= w * 0.022 * heave
      rear += w * 0.03 * heave
      head.x += w * 0.035 * grit
      head.z += w * near * 0.045 * (grit - heave)
      gape += w * 0.1 * grit
      tail.y += w * near * 0.10 * (heave - grit)
      flare += w * 0.12 * heave
    }

    // Two lurching bounds and a full stop, chest reared over the target.
    // The contact frame drops the weight through both tusks.
    mutating func gore(_ b: BattleBeat, _ w: Float) {
      let butt = b.move == .headbutt || b.move == .facade
      let toss = b.move == .strength || b.move == .rockSmash || b.move == .vitalThrow
      let t = b.performanceAge
      let h = b.impact
      let c = b.contact ?? 0
      let hold = w * (1 - smooth(h, 0, 6))
      let load = pulse(t, 12, 58, 74, 92) * hold
      let push = pulse(t, 78, 87, 90, 100) * hold
      let one = arc(t, 87, 112) * hold
      let sink = pulse(t, 108, 113, 115, 124) * hold
      let two = arc(t, 119, 145) * hold
      let stop = pulse(t, 141, 146, 149, 161) * hold
      let tower = smooth(t, 147, 176) * hold
      let far = 0.17 * smooth(t, 88, 111) + 0.21 * smooth(t, 120, 144)
      let fire = b.contact == nil ? 0 : smooth(c, 0, 6)
      let blow = pulse(h, 0, 5, 8, 15)
      let home = b.missed ? smooth(t, 101, 137) : smooth(h, 10, 30)
      let back = b.missed ? arc(t, 100, 138) : arc(h, 10, 31)
      let thud = b.missed ? pulse(t, 135, 139, 140, 145) : pulse(h, 28, 32, 32, 38)
      let run = (far + (0.60 - far) * fire) * (1 - home)
      let strike = arc(c, 0, 9) * (b.contact == nil ? 0 : 1)

      ground.z += run
      shift.z += run - 0.17 * load + 0.09 * push - 0.10 * tower + 0.15 * blow
      shift.y += 0.19 * one + 0.23 * two + 0.15 * strike + 0.21 * back
      let flight = max(max(pulse(t, 87, 92, 107, 112), pulse(t, 119, 124, 140, 145)) * hold,
        b.missed ? pulse(t, 100, 106, 130, 138) : pulse(h, 10, 14, 26, 31))
      hindAir = max(hindAir, max(flight, smooth(strike, 0, 0.4)))
      foreAir = max(foreAir, max(flight, max(tower, strike * (1 - smooth(c, 2, 6.5)))))

      squash += 0.11 * load + 0.10 * sink - 0.055 * (one + two) + 0.09 * stop + 0.075 * blow + 0.13 * thud
      pitch += -0.07 * load + 0.05 * push - 0.13 * one + 0.10 * sink - 0.12 * two - 0.31 * tower
      pitch += 0.13 * blow - 0.10 * back + 0.045 * thud
      rear += 0.13 * load + 0.24 * tower - 0.09 * blow - 0.07 * thud
      yaw += near * (0.12 * load - 0.10 * blow + 0.12 * back)
      twist += near * (0.10 * load + 0.12 * tower - 0.16 * blow)
      roll += near * (0.06 * one - 0.06 * two + 0.05 * tower)
      neck.x += -0.11 * load + 0.08 * (one + two) + 0.12 * thud - 0.07 * back
      head.x += -0.13 * load - 0.10 * (one + two) + 0.11 * (sink + stop)
      if toss {        // hook low, then heave the target upward
        neck.x += 0.30 * tower + 0.32 * strike - 0.42 * blow
        head.x += 0.24 * tower + 0.20 * strike - 0.46 * blow
      } else if butt { // chin tucked, crown first
        neck.x += 0.16 * tower + 0.25 * blow
        head.x += 0.30 * tower + 0.25 * blow
      } else {         // tusks high, then straight down
        neck.x += -0.10 * tower + 0.33 * blow
        head.x += -0.26 * tower + 0.23 * blow
      }
      head.z += near * (0.13 * tower - 0.17 * blow)
      gape += 0.2 * load + 0.75 * tower + 0.5 * blow - 0.3 * thud
      flare += 0.3 * load + 0.55 * tower - 0.3 * blow
      sniff += 0.7 * load
      nearHand.y += 0.09 * (one + two + back) + 0.16 * strike
      farHand.y += 0.09 * (one + two + back) + 0.16 * strike
      nearFoot.y += 0.05 * (one + two + back + strike)
      farFoot.y += 0.05 * (one + two + back + strike)
      nearHand += V(-0.05, 0.16, 0.10) * tower
      farHand += V(-0.05, 0.25, 0.16) * tower
      claw += 0.55 * tower - 0.4 * push - 0.35 * blow
      tail.x += 0.22 * load - 0.12 * (one + two) + 0.25 * blow + 0.12 * thud
      tail.z += 0.25 * (one + two) - 0.2 * blow
      fan += 0.12 * (load + tower)
    }

    // Fill the chest until the cheeks stand out, then drive the breath
    // forward over planted flippers. The recoil walks up the back.
    mutating func blast(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let h = b.impact
      let rings = b.move == .waterPulse
      let sweep = b.move == .blizzard
      let heavy: Float = b.move == .hydroPump || b.move == .hyperBeam || sweep ? 1 : 0.76
      let fire: Float = rings ? 52 : b.move == .iceBeam || sweep ? 57 : b.move == .hydroPump ? 60 : 63
      let hold = w * (1 - smooth(h, 0, 8))
      let settle = pulse(t, 2, 14, 18, 34) * hold
      let fill = pulse(t, 12, fire - 14, fire - 8, fire) * hold
      let jet = max(smooth(t, fire - 7, fire + 3) * hold, (h < 0 ? 0 : 1) * (1 - smooth(h, 10, 22)) * w)
      let crack = pulse(t, fire - 3, fire + 2, fire + 4, fire + 17) * hold
      let clock = t + max(0, h)
      var throb = jet * sin((clock - fire) * 0.52) * 0.5
      if rings {
        throb = 0
        for i in 0..<3 {
          let a = t - 5 * Float(i)
          throb += pulse(a, 52, 54, 55, 60) * hold
        }
      }
      let gasp = pulse(h, 18, 25, 27, 37)
      squash += 0.06 * settle - 0.065 * fill + 0.065 * jet + 0.016 * throb + 0.05 * gasp
      rear += 0.17 * fill - 0.05 * jet - 0.03 * crack
      pitch += 0.04 * settle - 0.055 * fill + 0.035 * jet
      shift.z += 0.03 * settle - 0.12 * fill + heavy * (0.035 * jet - 0.075 * crack - 0.01 * throb)
      neck.x += 0.07 * settle - 0.19 * fill + 0.17 * jet - 0.06 * crack + 0.07 * gasp
      head.x += 0.05 * settle - 0.25 * fill - 0.12 * jet - 0.09 * crack + 0.012 * throb + 0.12 * gasp
      neck.y += near * 0.09 * fill
      if sweep {
        let pan = sin((clock - fire) * 0.075) * jet
        neck.y += 0.15 * pan
        head.y += 0.14 * pan
        twist += 0.06 * pan
      }
      gape += 0.42 * fill + (0.85 + 0.2 * heavy) * jet + 0.06 * throb + 0.35 * gasp
      lick += 0.3 * fill - 0.8 * jet + 0.9 * gasp
      flare += 0.6 * fill + (0.34 + 0.12 * throb) * jet + 0.4 * crack
      sniff += fill
      claw += 0.45 * jet
      nearHand += V(0.03, 0, 0) * jet
      tail.x += 0.16 * fill + 0.10 * jet - 0.10 * crack
      fan += 0.13 * jet
    }

    // Rear onto the hips and drop both fore flippers together. Freezing
    // moves also drive the tusks into the floor and lever the frost out.
    mutating func stamp(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let h = b.impact
      let frost = b.move == .sheerCold
      let rock = b.move == .rockTomb || b.move == .rockSlide || b.move == .rockThrow
      let base: Float = rock ? 34 : 0
      let hold = w * (1 - smooth(h, 0, 8))
      let dip = pulse(t, base + 2, base + 15, base + 18, base + 30) * hold
      let high = smooth(t, base + 20, base + 41) * (1 - smooth(t, base + 47, base + 55)) * hold
      let slam = pulse(t, base + 52, base + 56, base + 60, base + 78) * hold
      let pin = frost ? smooth(t, 50, 57) * (1 - smooth(t, 104, 146)) * hold : 0
      let lever = frost ? pulse(t, 96, 150, 400, 401) * hold : 0
      let again = frost ? pulse(h, 0, 4, 9, 22) : pulse(h, 0, 3, 5, 14)
      let hop = arc(h, 12, 29)
      let land = pulse(h, 27, 31, 32, 38)
      pitch += 0.055 * dip - 0.40 * high + 0.075 * slam - 0.10 * lever + 0.07 * again - 0.05 * hop
      rear += -0.05 * dip + 0.30 * high - 0.10 * slam - 0.05 * pin + 0.12 * lever - 0.11 * again
      shift.y += 0.045 * high + 0.10 * hop
      shift.z += -0.05 * dip - 0.07 * high + 0.06 * slam + 0.05 * pin
      squash += 0.09 * dip - 0.05 * high + 0.15 * slam + 0.10 * again + 0.10 * land
      foreAir = max(foreAir, max(high, pulse(h, 12, 16, 25, 29)))
      hindAir = max(hindAir, pulse(h, 12, 16, 25, 29))
      nearHand += V(0.09, 0.30, 0.06) * high
      farHand += V(0.09, 0.36, 0.08) * high
      claw += 0.6 * high - 0.5 * slam
      neck.x += 0.06 * dip - 0.10 * high + 0.20 * slam + 0.30 * pin - 0.24 * lever + 0.28 * again
      head.x += 0.08 * dip - 0.24 * high + 0.16 * slam + 0.38 * pin - 0.28 * lever + 0.36 * again
      head.z += near * (0.09 * high + 0.10 * sin((t - 96) * 0.11) * lever)
      gape += 0.8 * high + 0.35 * slam + 0.55 * lever + 0.5 * again
      flare += 0.5 * high + 0.5 * slam + 0.35 * lever
      tail.x += 0.12 * dip - 0.05 * high + 0.33 * slam + 0.2 * again
      tail.z += 0.3 * slam
      fan += 0.2 * slam + 0.1 * lever
    }

    // Three bellows with the tusks at the sky. The flippers applaud on
    // rain and hail, and stay down for a plain growl.
    mutating func bellow(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let drum = b.move == .rainDance || b.move == .hail || b.move == .sunnyDay || b.move == .howl
      let draw = pulse(t, 4, 32, 40, 56) * w
      var call: Float = 0
      var peak: Float = 0
      for i in 0..<3 {
        let a = t - 30 * Float(i)
        call += pulse(a, 50, 58, 66, 80) * w
        peak += pulse(a, 50, 54, 55, 62) * w
      }
      let proud = pulse(t, 46, 64, 138, 170) * w
      squash += 0.075 * draw - 0.02 * proud - 0.022 * call
      rear += 0.05 * draw + 0.20 * proud + 0.03 * peak
      pitch += 0.05 * draw - 0.06 * proud
      shift.z += -0.07 * draw + 0.04 * proud
      neck.x += 0.15 * draw - 0.18 * proud - 0.05 * call
      head.x += 0.20 * draw - 0.21 * proud - 0.12 * call + 0.05 * peak
      head.z += near * 0.10 * (pulse(t, 78, 88, 98, 110) - pulse(t, 108, 118, 128, 142)) * w
      gape += 0.28 * proud + 0.72 * call
      lick += 0.5 * call
      flare += 0.45 * proud + 0.35 * peak
      sniff += 0.8 * draw
      tail.x += 0.2 * proud + 0.08 * peak
      fan += 0.2 * proud
      if drum {
        let first = arc(t, 60, 78) * w
        let second = arc(t, 90, 108) * w
        let beat = pulse(t, 76, 79, 80, 90) * w + pulse(t, 106, 109, 110, 122) * w
        nearHand += V(0.06, 0.25, 0.06) * first
        farHand += V(0.06, 0.25, 0.06) * second
        roll += near * 0.05 * (first - second)
        squash += 0.055 * beat
        claw += 0.45 * (first + second) - 0.3 * beat
      }
    }

    // Haul the flippers in, sit the belly on the floor and tuck the face
    // behind the mane. Rest goes all the way down, chin on the ground.
    mutating func hunker(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let sleep = b.move == .rest || b.move == .yawn
      let curl = pulse(t, 6, 48, b.statusDuration - 56, b.statusDuration - 12) * w
      let yawn = sleep ? pulse(t, 12, 34, 44, 62) * w : 0
      let sigh = pulse(t, 70, 92, 100, 132) * w
      let deep: Float = sleep ? 1 : 0.55
      shift.y -= 0.105 * curl
      squash += (0.07 + 0.05 * deep) * curl - 0.045 * sigh
      let bed: Float = sleep ? curl : 0
      pitch += 0.085 * bed - 0.05 * yawn
      rear += -0.17 * bed + 0.05 * sigh
      neck.x += (sleep ? 0.42 : 0.25) * curl - 0.42 * yawn
      head.x += (sleep ? -0.22 : 0.36) * curl - 0.28 * yawn
      head.z += near * 0.10 * deep * curl
      gape += 0.95 * yawn + 0.12 * sigh - 0.2 * curl
      lick += 0.8 * yawn
      flare += 0.5 * curl * (1 - 0.7 * deep) + 0.3 * yawn
      // Draw the prints inward by one short, lifted step each.
      let a = smooth(t, 16, 28) - smooth(t, b.statusDuration - 40, b.statusDuration - 28)
      let z = smooth(t, 30, 42) - smooth(t, b.statusDuration - 26, b.statusDuration - 14)
      nearHand += (V(-0.07, 0, 0.03) * a + V(0, 0.07, 0) * 4 * a * (1 - a)) * w
      farHand += (V(-0.07, 0, 0.03) * z + V(0, 0.07, 0) * 4 * z * (1 - z)) * w
      tail.x -= 0.06 * curl
      tail.y += near * 0.24 * curl
      tail.z -= 0.12 * curl
    }

    // Heave up the face of the swell, carve once, crash down with it.
    mutating func surf(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age
      let h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let dip = pulse(t, 4, 24, 27, 42) * hold
      let ride = pulse(t, 25, 58, 76, 101) * hold
      let carve = pulse(t, 52, 76, 80, 97) * hold
      let crash = pulse(t, 98, 103, 106, 122) * hold
      let send = pulse(h, 0, 4, 7, 17)
      let hop = arc(h, 13, 30)
      shift += V(lane.x, 0, lane.z) * ride
      ground += V(lane.x, 0, lane.z) * ride
      shift.y += 0.43 * ride + 0.16 * carve + 0.13 * hop
      foreAir = max(foreAir, max(smooth(ride, 0, 0.22), pulse(h, 13, 17, 26, 30)))
      hindAir = foreAir
      yaw += near * (0.10 * dip - 0.24 * ride + 0.42 * carve)
      roll += near * (0.08 * dip - 0.20 * ride + 0.33 * carve)
      pitch += 0.08 * dip - 0.23 * ride + 0.20 * carve + 0.07 * crash - 0.06 * hop + 0.05 * send
      rear += 0.17 * ride + 0.06 * send
      squash += 0.10 * dip - 0.05 * ride + 0.15 * crash + 0.05 * send
      neck.x += 0.10 * dip - 0.05 * ride + 0.14 * crash - 0.12 * send
      head.x += -0.12 * ride + 0.12 * crash - 0.16 * send
      nearHand += V(0.10, 0.16, -0.12) * ride
      farHand += V(0.10, 0.22, -0.10) * ride
      gape += 0.7 * ride + 0.6 * send
      flare += 0.7 * ride + 0.4 * crash
      tail.x += 0.25 * ride - 0.25 * carve + 0.3 * crash
      tail.y -= near * 0.26 * carve
      fan += 0.2 * ride
    }

    // Moves with their own path through the arena (Dive, Waterfall, Fly,
    // Dig, Rollout). Streamline the animal and keep the stage's travel.
    mutating func travel(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let fly = smooth(abs(stage.lift), 0.02, 0.14)
      let ball = b.move == .rollout ? bound((1 - stage.scale) / 0.46, 0, 1) : 0
      let swim = max(fly, smooth(length(lane), 0.05, 0.3)) * (1 - ball)
      shift += lane + up * stage.lift
      ground += lane + up * stage.lift
      yaw += stage.yaw
      pitch += stage.tilt
      foreAir = max(foreAir, max(swim, ball))
      hindAir = foreAir
      nearHand += V(-0.10, 0.02, -0.34) * swim + V(-0.22, 0.16, -0.10) * ball
      farHand += V(-0.10, 0.02, -0.34) * swim + V(-0.22, 0.16, -0.10) * ball
      nearFoot += V(-0.08, 0.04, -0.16) * swim + V(-0.14, 0.08, 0.14) * ball
      farFoot += V(-0.08, 0.04, -0.16) * swim + V(-0.14, 0.08, 0.14) * ball
      neck.x += 0.16 * swim + 0.36 * ball
      head.x += -0.20 * swim + 0.42 * ball
      tail.x += 0.12 * sin(b.age * 0.33) * swim + 0.5 * ball
      tail.z += 0.17 * sin(b.age * 0.33 - 0.9) * swim
      gape += 0.3 * swim - 0.3 * ball
      squash += 0.1 * b.landing * w
    }

    // Everything else that is cast on the spot.
    mutating func cast(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let h = b.impact
      let hold = w * (1 - smooth(h, 0, 12))
      let draw = pulse(b.age, 4, 32, 40, 62) * hold
      let show = max(b.force, pulse(b.age, 34, 70, 108, 172)) * hold
      let hit = pulse(h, 0, 5, 8, 17)
      let hop = arc(h, 12, 29)
      shift.z += bound(lane.z, -0.15, 0.15) * w
      shift.y += 0.09 * hop
      foreAir = max(foreAir, pulse(h, 12, 16, 25, 29))
      hindAir = foreAir
      pitch += 0.3 * bound(stage.tilt, -0.3, 0.3) + 0.04 * draw
      squash += 0.07 * draw - 0.03 * show + 0.07 * hit + 0.08 * b.landing
      rear += 0.15 * show - 0.07 * hit
      neck.x += 0.12 * draw - 0.10 * show + 0.15 * hit
      head.x += 0.14 * draw - 0.16 * show + 0.16 * hit
      head.z += near * 0.07 * (show - draw)
      gape += 0.42 * show + 0.55 * hit
      flare += 0.5 * show
      let lift = pulse(b.age, 44, 62, 74, 84) * hold
      farHand += V(0.05, 0.24, 0.12) * lift
      claw += 0.5 * lift
      tail.x += 0.15 * show + 0.15 * hit
    }

    // Bow behind the tusks. A blow stops in the blubber, runs along the
    // back and only then moves the feet.
    mutating func react(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ skid: Float, _ w: Float) {
      let t = b.age
      let h = b.impact
      shift += lane
      ground += lane
      yaw += 0.7 * stage.yaw
      if b.missed {
        let slip = pulse(t, 48, 60, 80, 90)
        let back = pulse(t, 96, 106, 128, 138)
        shift.y += stage.lift + 0.07 * arc(t, 96, 138)
        foreAir = max(foreAir, max(slip, back))
        hindAir = foreAir
        roll -= near * 0.12 * slip
        neck.x -= 0.16 * slip
        head.y += near * 0.2 * pulse(t, 60, 84, 100, 130)
        squash += 0.10 * pulse(t, 88, 93, 94, 104) + 0.08 * pulse(t, 136, 140, 140, 145)
        gape += 0.4 * slip
        flare += 0.4 * slip
        return
      }
      let ko = b.knockout
      let brace = smooth(b.performanceAge, 30, 96) * w * (1 - smooth(h, 0, 5))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let crush = b.move == .rockTomb || b.move == .rockSlide || b.move == .rockThrow
        || b.move == .earthquake || b.move == .pound
      let shock = pulse(h, 0, 3, 6, 15)
      let ripple = pulse(h, 5, 9, 11, 21)
      let recoil = pulse(h, 11, 17, 20, 30)
      let land = pulse(h, 29, 33, 33, 38) * (ko ? 0 : 1)
      let tremble = sin((t + max(0, h)) * 0.61) * strain
      let raised = max(0, stage.lift) * (ko ? 1 - smooth(h, 13, 19) : 1)
      shift.y += raised + 0.05 * skid
      foreAir = max(foreAir, max(skid, smooth(raised, 0.0, 0.06)))
      nearHand.y += 0.05 * skid
      farHand.y += 0.05 * skid
      hindAir = foreAir
      squash += 0.055 * brace + 0.05 * strain + (crush ? 0.17 : 0.03) * shock - 0.05 * ripple + 0.09 * land
      pitch += 0.02 * brace + 0.3 * bound(stage.tilt, -0.35, 0.35) * (ko ? 1 - smooth(h, 10, 22) : 1)
      rear += -0.03 * brace + (crush ? -0.08 : 0.15) * shock - 0.06 * ripple
      twist += near * (0.05 * brace - 0.20 * shock + 0.10 * ripple)
      roll += near * (-0.10 * shock + 0.05 * recoil + 0.03 * tremble)
      neck.x += 0.12 * brace + 0.07 * strain + (crush ? 0.30 : -0.24) * shock + 0.12 * recoil
      neck.y += near * (0.24 * shock - 0.10 * recoil)
      head.x += 0.14 * brace + 0.08 * strain + (crush ? 0.26 : -0.26) * shock + 0.12 * recoil + 0.03 * tremble
      head.y += near * (0.2 * shock - 0.12 * recoil)
      head.z += near * (0.21 * shock - 0.12 * ripple + 0.05 * tremble)
      gape += 0.35 * strain + 0.9 * shock + 0.3 * recoil - 0.25 * brace
      lick += 0.7 * ripple
      flare += 0.25 * brace + 0.8 * shock
      claw += 0.3 * brace + 0.4 * strain
      tail.x += -0.05 * brace + 0.3 * shock - 0.15 * recoil
      tail.y += near * 0.2 * ripple
      guard ko else { return }

      // The fore flippers slide apart first. The chest falls between them,
      // the tusks stop the head short of the ground, and the last breath
      // leaves on the second, smaller drop.
      let fold = smooth(h, 12, 25)
      let drop = smooth(h, 14, 24)
      let bump = pulse(h, 23, 27, 27, 33)
      let sigh = pulse(h, 30, 37, 38, 49)
      slack = fold
      func rest(_ x: inout Float, _ v: Float) { x += (v - x) * fold }
      shift.y -= 0.16 * drop - 0.028 * bump
      rest(&squash, 0.13 - 0.05 * bump + 0.03 * sigh)
      rest(&pitch, 0.115 - 0.02 * bump)
      rest(&rear, -0.20 + 0.05 * bump)
      rest(&roll, -near * (0.15 - 0.05 * bump))
      rest(&twist, -near * 0.05)
      rest(&neck.x, 0.40 - 0.07 * bump)
      rest(&neck.y, near * 0.10)
      rest(&neck.z, 0)
      rest(&head.x, -0.30 - 0.06 * bump)
      rest(&head.y, near * 0.12)
      rest(&head.z, near * 0.20)
      rest(&gape, 0.30 + 0.35 * sigh)
      rest(&lick, 0.6)
      rest(&flare, -0.10 + 0.25 * bump)
      rest(&tail.x, -0.14 + 0.12 * bump)
      rest(&tail.y, near * 0.16)
      rest(&tail.z, -0.18)
      rest(&claw, -0.15)
      nearHand += V(0.17, 0, 0.15) * fold
      farHand += V(0.19, 0, 0.05) * fold
      nearFoot += V(0.05, 0, -0.06) * fold
      farFoot += V(0.05, 0, -0.04) * fold
    }

    // Blast Burn, on the clock of the move. It feels the floor go, is thrown up
    // inside the fire with its limbs trailing, comes down on its belly, and stays
    // there while the bar runs. From 1000 it gathers itself, from 2000 it does not.
    mutating func scorched(_ own: Float) {
      let late = own > 500
      let ko = own > 1500
      let rise = ko ? 0 : smooth(own, 1000, 1022)
      let p = late ? 400 : own
      // The cracks arrive under it about 18 frames before.
      let feel = pulse(p, -26, -20, -9, 0), look = smooth(p, -24, -17) * (1 - smooth(p, -2, 1))
      neck.x += 0.34 * look
      head.x += 0.36 * look
      head.y += near * 0.16 * feel
      squash += 0.05 * look + 0.05 * pulse(p, -9, -3, -1, 1)
      claw += 0.7 * look
      flare += 0.5 * feel
      farHand.y += 0.13 * pulse(p, -22, -18, -14, -9)
      nearFoot.y += 0.07 * pulse(p, -19, -15, -12, -8)
      gape += 0.25 * look

      let c: Float = 108
      let up = smooth(p, 0, 5) * (1 - smooth(p, c - 5, c + 1))
      let hop = arc(p, c + 3, c + 17)
      foreAir = max(foreAir, max(up, hop))
      hindAir = max(hindAir, max(up, hop))
      // The blow drives in from below: folded for a moment, then flung open.
      let fold = pulse(p, 0, 4, 6, 16)
      let open = smooth(p, 7, 20) * (1 - smooth(p, c - 16, c - 1))
      squash += 0.20 * fold - 0.08 * open
      rear += -0.12 * fold + 0.20 * open
      neck.x += 0.20 * fold - 0.30 * open
      head.x += 0.20 * fold - 0.34 * open
      head.z += near * 0.18 * open * sin(p * 0.07)
      twist += near * 0.12 * open * sin(p * 0.055 + 1)
      gape += 0.95 * open + 0.4 * fold
      flare += 0.8 * open
      let trail = sin(p * 0.16), other = sin(p * 0.16 + 1.7)
      nearHand += V(0.10, 0.10 + 0.07 * trail, -0.05) * open
      farHand += V(0.10, 0.14 + 0.07 * other, 0.05) * open
      nearFoot += V(0.05, -0.05 + 0.04 * other, -0.08) * open
      farFoot += V(0.05, -0.05 + 0.04 * trail, -0.08) * open
      claw += 0.5 * open
      tail.x += -0.28 * open + 0.10 * open * other
      tail.y += near * 0.14 * open * trail
      fan += 0.2 * open

      // The floor stops the belly first, then the chin; the blubber runs on.
      let thud = pulse(p, c - 1, c + 2, c + 3, c + 9), second = pulse(p, c + 16, c + 19, c + 20, c + 34)
      squash += 0.30 * thud + 0.15 * second - 0.06 * hop
      gape += 0.7 * thud
      lick += 0.8 * thud + 0.4 * second
      flare += 0.9 * thud + 0.4 * second
      tail.x += 0.35 * hop + 0.2 * second

      let lie = smooth(p, c - 3, c + 18) * (1 - rise)
      let breath = sin(p * 0.105)
      slack = 0.8 * lie
      func rest(_ x: inout Float, _ v: Float) { x += (v - x) * lie }
      shift.y -= 0.13 * lie
      rest(&pitch, 0.10)
      squash += lie * (0.10 + 0.028 * breath)
      rest(&rear, -0.18 + 0.03 * breath)
      roll -= near * 0.10 * lie
      rest(&neck.x, 0.34 - 0.05 * breath)
      rest(&neck.y, near * 0.10)
      rest(&head.x, -0.22 - 0.06 * breath)
      rest(&head.z, near * 0.16)
      gape += lie * (0.32 + 0.16 * breath)
      lick += 0.4 * lie
      nearHand += V(0.15, 0, 0.13) * lie
      farHand += V(0.17, 0, 0.04) * lie
      nearFoot += V(0.05, 0, -0.06) * lie
      farFoot += V(0.05, 0, -0.04) * lie
      tail.x -= 0.12 * lie
      tail.z -= 0.15 * lie
      // Once it gets its chest off the floor. The flippers slide away again.
      let heave = pulse(p, c + 58, c + 70, c + 74, c + 82), strain = heave * sin(p * 0.9)
      rear += 0.24 * heave
      neck.x -= 0.26 * heave
      head.x -= 0.20 * heave - 0.02 * strain
      head.z += near * 0.05 * strain
      gape += 0.4 * heave
      claw += 0.7 * heave
      squash += 0.10 * pulse(p, c + 80, c + 84, c + 86, c + 98)
      flare += 0.5 * pulse(p, c + 80, c + 84, c + 86, c + 98)
      // Up on its fore flippers first, and a shake of the mane.
      let push = ko ? 0 : pulse(own, 1002, 1010, 1014, 1026)
      squash += 0.09 * push
      rear += 0.10 * push
      if !ko && late { head.z += 0.14 * sin((own - 1008) * 0.55) * pulse(own, 1008, 1013, 1020, 1030) }
    }

    mutating func arrive(_ t: Float, _ end: Float) {
      // Falls out of the ball spread wide, and the floor pays for it.
      let fall = 1 - smooth(t, -5, 0)
      let thump = pulse(t, -2, 1, 3, end)
      foreAir = max(foreAir, fall)
      hindAir = max(hindAir, fall)
      nearHand += V(0.05, 0.20, 0.05) * fall
      farHand += V(0.05, 0.20, 0.05) * fall
      pitch += -0.10 * fall + 0.03 * thump
      rear += 0.12 * fall - 0.05 * thump
      squash += -0.05 * fall + 0.14 * thump
      neck.x += -0.10 * fall + 0.16 * thump
      head.x += -0.14 * fall + 0.12 * thump
      gape += 0.7 * fall + 0.3 * thump
      flare += 0.6 * fall + 0.5 * thump
      tail.x += 0.3 * fall - 0.1 * thump
      fan += 0.2 * fall
    }

    // Sit up like a circus animal, clap twice, finish on a long bellow.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let squat = pulse(t, 0, 9, 11, 16)
      let leap = arc(t, 13, 39)
      let slam = pulse(t, 36, 40, 42, 50)
      let sit = pulse(t, 42, 53, 72, 86)
      let clap = pulse(t, 54, 58, 58, 62) + pulse(t, 64, 68, 68, 73)
      let roar = pulse(t, 48, 56, 70, 84)
      let air = pulse(t, 12, 17, 34, 39)
      shift.y += (staged ? 0 : 0.24) * leap
      foreAir = max(foreAir, max(air, sit))
      hindAir = max(hindAir, air)
      squash += 0.11 * squat - 0.05 * leap + 0.14 * slam - 0.02 * clap
      pitch += -0.09 * leap - 0.29 * sit
      rear += 0.06 * leap + 0.27 * sit
      neck.x += 0.12 * squat - 0.08 * leap + 0.14 * slam - 0.03 * sit
      head.x += 0.10 * squat - 0.14 * leap + 0.10 * slam - 0.18 * roar
      head.z += near * 0.10 * (pulse(t, 52, 57, 60, 66) - pulse(t, 62, 68, 70, 78))
      nearHand += V(0.02, 0.24, 0.14) * sit + V(-0.15, 0.09, 0.12) * clap + V(0.08, 0.15, 0) * leap
      farHand += V(0.02, 0.24, 0.14) * sit + V(-0.15, 0.09, 0.12) * clap + V(0.08, 0.15, 0) * leap
      claw += 0.5 * sit - 0.5 * clap
      gape += 0.4 * leap + 0.95 * roar
      lick += 0.6 * roar
      flare += 0.4 * leap + 0.5 * roar + 0.2 * clap
      tail.x += 0.2 * leap + 0.12 * clap
      tail.y += near * 0.14 * (pulse(t, 48, 55, 58, 65) - pulse(t, 60, 67, 71, 80))
      fan += 0.18 * (leap + sit)
    }
  }

  private static func compose(
    _ e: Moment, _ side: Float, _ stage: Pose, _ lane: V, _ skid: Float = 0
  ) -> Motion {
    var m = Motion(near: -side)
    var busy: Float = 0
    var victory = e.cheer
    if let own = e.beat?.own {
      m.scorched(own)
      busy = smooth(own, -28, -14) * (own > 500 && own < 1500 ? 1 - smooth(own, 1008, 1026) : 1)
    } else if let b = e.beat {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 40, end)
      let started = b.contact == nil ? 0 : smooth(b.contact ?? 0, 0, 2)
      busy = max(smooth(b.age, 0, 16) * w, started) * (1 - smooth(b.impact, 22, 37))
      if !b.missed && !b.status {
        m.wait(e.tick, smooth(b.age, 118, 176) * w * (1 - smooth(b.impact, 0, 6)))
      }
      if b.side == side {
        switch b.move {
        case .hydroPump, .waterGun, .waterPulse, .iceBeam, .blizzard, .hyperBeam, .flamethrower,
          .dragonBreath, .weatherBall, .sonicBoom, .solarBeam, .waterSpout, .muddyWater:
          m.blast(b, w)
        case .earthquake, .magnitude, .sheerCold, .rockTomb, .rockSlide, .rockThrow, .mudSlap:
          m.stamp(b, w)
        case .growl, .roar, .hail, .rainDance, .sunnyDay, .howl, .screech, .supersonic, .leer:
          m.bellow(b, w)
        case .rest, .yawn, .amnesia, .protect, .defenseCurl, .harden, .recover, .bide:
          m.hunker(b, w)
        case .surf:
          m.surf(b, stage, lane, w)
        case .dive, .waterfall, .fly, .dig, .rollout, .flameWheel, .rapidSpin:
          m.travel(b, stage, lane, w)
        default:
          if b.ranged { m.cast(b, stage, lane, w) } else { m.gore(b, w) }
        }
        if b.knockout && e.cheer == 0 {
          victory = max(0, (b.impact - 37) * 1.5)
        }
      } else if !b.targetsSelf {
        m.react(b, stage, lane, skid, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        busy = 0
      }
    } else if let t = e.entry {
      let end: Float = side > 0 ? 7 : 23
      if t >= -27 && t < end {
        m.arrive(t, end)
        busy = 1 - smooth(t, 0, end)
      }
    }
    if victory > 0 {
      m.celebrate(victory, staged: e.cheer > 0)
      busy = max(busy, pulse(victory, 0, 9, 68, 92))
    }
    if e.proud {
      let p = e.beat.map { smooth($0.impact, 67, 87) } ?? 1
      m.neck.x -= 0.09 * p
      m.head.x -= 0.09 * p
      m.rear += 0.08 * p
      m.flare += 0.25 * p
      busy = max(busy, 0.5 * p)
    }
    m.idle(e.tick, 1 - busy)
    return m
  }

  // Lowest skin under each part of the barrel, plus the tusk tips and the
  // lower lip. The body rides up on whichever of these arrives first.
  private static let soles: [(Int, V)] = [
    (J.hull, V(0, 87, 10)), (J.hull, V(165, 105, 10)), (J.hull, V(-165, 105, 10)),
    (J.hull, V(0, 100, 150)), (J.hull, V(0, 100, -160)),
    (J.chest, V(0, 141, 436)), (J.chest, V(0, 260, 690)), (J.chest, V(150, 160, 400)),
    (J.chest, V(-150, 160, 400)), (J.chest, V(135, 203, 586)), (J.chest, V(-135, 203, 586)),
    (J.rump, V(0, 114, -290)), (J.rump, V(0, 242, -476)),
    (J.rump, V(170, 140, -290)), (J.rump, V(-170, 140, -290)),
    (J.head, V(134, 831, 1056)), (J.head, V(-134, 831, 1056)),
  ]

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: ahead)
  }

  private static func place(_ at: V, _ q: Q, _ pivot: V, _ size: V = V(repeating: 1)) -> M {
    let m = simd_float3x3(q) * simd_float3x3(diagonal: size)
    return M(columns: (SIMD4(m.columns.0, 0), SIMD4(m.columns.1, 0), SIMD4(m.columns.2, 0),
      SIMD4(at - m * pivot, 1)))
  }

  private static func carry(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private static func skin(_ joints: [RescueJoint], _ m: Motion, _ a: Motion, _ z: Motion) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let alive = 1 - 0.75 * m.slack
    let high = 1 - bound(m.squash, -0.10, 0.22)
    let wide = 1 / high.squareRoot()
    let size = V(wide, high, wide)
    // Hips carry the turn, the chest follows on its own hinge.
    let qHull = turn(V(bound(m.pitch, -0.62, 6.5), m.yaw, m.roll))
    let hip = joints[J.hull].pivot
    out[J.hull] = place(V(m.shift.x, hip.y * high + m.shift.y, hip.z + m.shift.z), qHull, hip, size)
    func hang(_ j: Int, _ q: Q, _ s: V = V(repeating: 1), _ slip: V = .zero) {
      let p = joints[j]
      out[j] = place(carry(out[p.parent], p.pivot) + slip, q, p.pivot, s)
    }
    let qRump = qHull * turn(V(0.42 * max(0, m.rear) - 0.2 * min(0, m.rear), -0.35 * m.twist, 0))
    hang(J.rump, qRump, size)
    let qChest = qHull * turn(V(-m.rear, m.twist, 0))
    hang(J.chest, qChest, size)

    // Late motion of the barrel, positive while it is moving that way.
    func total(_ k: Motion) -> V {
      V(k.pitch - k.rear + k.neck.x + k.head.x, k.yaw + k.twist + k.neck.y + k.head.y, k.roll + k.neck.z + k.head.z)
    }
    let now = total(m), soon = total(a), late = total(z)
    let nod = bound(now.x - soon.x, -0.5, 0.5), nodLate = bound(now.x - late.x, -0.7, 0.7)
    let sway = bound(now.y - late.y, -0.6, 0.6), list = bound(now.z - late.z, -0.6, 0.6)
    let rise = bound(m.shift.y - a.shift.y - 0.6 * (m.squash - a.squash), -0.2, 0.2)
    let riseLate = bound(m.shift.y - z.shift.y - 0.6 * (m.squash - z.squash), -0.3, 0.3)
    let surge = bound(m.shift.z - z.shift.z, -0.3, 0.3)

    let jiggle = V(0, bound(-0.35 * rise, -0.05, 0.035), bound(-0.16 * surge, -0.05, 0.05))
    hang(J.paunch, qHull, size, qHull.act(jiggle))

    let qNeck = qChest * turn(V(bound(m.neck.x, -0.42, 0.42), bound(m.neck.y, -0.4, 0.4), m.neck.z))
    hang(J.neck, qNeck)
    let qHead = qNeck * turn(V(bound(m.head.x, -0.46, 0.54), bound(m.head.y, -0.42, 0.42), bound(m.head.z, -0.34, 0.34)))
    hang(J.head, qHead)
    let gape = bound(m.gape, -0.12, 1.15)
    let qJaw = qHead * turn(V(0.36 * gape + 0.10 * bound(-nod, 0, 0.5), 0, 0))
    hang(J.jaw, qJaw)
    hang(J.tongue, qJaw * turn(V(-0.24 * m.lick, 0, 0)))
    hang(J.nose, qHead * turn(V(-0.13 * m.sniff, 0, 0)), V(1 + 0.05 * m.sniff, 1 + 0.05 * m.sniff, 1),
      qHead.act(V(0, 0.011, 0.004)) * m.sniff)

    // The mane swings from the skull. It floats up as the animal drops.
    let flare = bound(m.flare, -0.3, 1.2)
    let qMane = qHead * turn(V(bound(-0.42 * nodLate + 0.10 * surge, -0.24, 0.24), -0.20 * sway, -0.22 * list))
    hang(J.mane, qMane, V(1 + 0.05 * flare, 1 + 0.035 * flare, 1 + 0.05 * flare))

    // Tail base cancels a rearing back, so the fluke skims the ground.
    let level = bound(-(m.pitch < -0.7 || m.pitch > 0.7 ? 0 : m.pitch) - 0.42 * max(0, m.rear), -0.2, 0.62)
    let droop = -0.9 * riseLate
    let qTail = qRump * turn(V(0.9 * level + 0.55 * m.tail.x + 0.5 * droop, 0.6 * m.tail.y - 0.2 * sway, -0.6 * m.roll))
    hang(J.tail, qTail)
    let qStem = qTail * turn(V(0.45 * m.tail.x + 0.4 * m.tail.z + 0.5 * droop, 0.55 * m.tail.y - 0.25 * sway, 0))
    hang(J.stem, qStem)
    hang(J.fringe, qStem * turn(V(0.7 * m.tail.z + 0.8 * droop, 0.3 * m.tail.y, 0)))

    // Nothing sinks into the arena.
    var raise = -Float.infinity
    for (j, p) in soles { raise = max(raise, m.ground.y + 0.004 - carry(out[j], p / 768).y) }
    if raise > 0 && m.foreAir * m.hindAir < 0.98 || m.slack > 0.5 && raise > 0 {
      for j in 0...J.fringe { out[j].columns.3.y += raise }
    }

    for s: Float in [1, -1] {
      let base = s > 0 ? J.left : J.mirror
      let nearby = s * m.near > 0
      let puff = 0.13 * flare - 1.15 * riseLate * alive
      let qRuff = qMane * turn(V(bound(-0.35 * nodLate, -0.2, 0.2), bound(-0.35 * sway - s * 0.10 * flare, -0.3, 0.3),
        bound(-0.45 * list, -0.2, 0.2) + s * bound(puff, -0.10, 0.38)))
      hang(base + J.ruff, qRuff)
      hang(base + J.lock, qRuff * turn(V(bound(-0.6 * nodLate - 0.3 * surge, -0.32, 0.32), bound(-0.4 * sway, -0.3, 0.3),
        bound(-0.5 * list, -0.25, 0.25) + s * bound(0.5 * puff - 0.5 * rise, -0.10, 0.34))))
      let qCheek = qHead * turn(V(bound(-0.45 * nod, -0.18, 0.18), bound(-0.2 * sway - s * 0.10 * flare, -0.2, 0.2),
        s * bound(0.07 * flare - 0.7 * rise, -0.12, 0.26)))
      hang(base + J.cheek, qCheek, V(repeating: 1 + 0.045 * flare))
      hang(base + J.tuft, qCheek * turn(V(bound(-0.5 * nodLate, -0.25, 0.25), 0, s * bound(-0.9 * riseLate, -0.14, 0.24))))
      hang(base + J.fluke, qStem * turn(V(0.25 * m.tail.z + 0.5 * droop, s * bound(m.fan, -0.2, 0.3), s * 0.35 * droop)))

      flipper(&out, joints, m, s, base + J.arm, J.chest, nearby ? m.nearHand : m.farHand, m.foreAir, qChest, true)
      flipper(&out, joints, m, s, base + J.thigh, J.rump, nearby ? m.nearFoot : m.farFoot, m.hindAir, qRump, false)
    }
    return out
  }

  // Underside of the paddles, relative to nothing but the bind pose.
  private static let palmSole = [V(600, 71, 821), V(745, 18, 735), V(960, 0, 545), V(1015, 8, 480), V(560, 150, 480), V(828, 28, 560)]
  private static let footSole = [V(560, 50, -364), V(797, 40, -127), V(540, 78, -338), V(900, 118, -95), V(470, 114, -250), V(690, 60, -240)]

  // A planted paddle never turns or moves with the body. The short upper
  // limb aims from its socket to the wrist and gives way like blubber.
  private static func flipper(
    _ out: inout [M], _ joints: [RescueJoint], _ m: Motion, _ s: Float, _ first: Int, _ root: Int,
    _ step: V, _ air: Float, _ body: Q, _ fore: Bool
  ) {
    let shoulder = joints[first].pivot, wrist = joints[first + 1].pivot
    let socket = carry(out[root], shoulder)
    let offset = V(step.x * s, step.y + (fore ? 0.07 : 0.03) * air, step.z)
    let planted = wrist + m.ground + offset
    let loose = carry(out[root], wrist) + body.act(offset)
    var target = planted + (loose - planted) * air

    // Digits trail the wrist on the way up and slap flat on the way down.
    let up = max(0, step.y) * (1 - air)
    let hang = bound(1.6 * up + (fore ? 0.30 : 0.14) * air - 0.35 * m.claw * min(1, 6 * up + air), -0.2, 0.7)
    let level = Q(angle: 0, axis: right)
    let free = body * Q(angle: -s * hang, axis: ahead)
    let grip = simd_slerp(level * Q(angle: -s * hang, axis: ahead), free, air)

    let bone = wrist - shoulder
    let rest = length(bone)
    var reach = target - socket
    let far = max(0.001, length(reach))
    let span = bound(far / rest, 0.62, 1.46)
    reach *= span * rest / far
    target = socket + reach

    // Digits first, then keep every part of the sole out of the floor.
    let press = 1.1 * up * (1 - m.slack) + 0.24 * air - 0.22 * max(0, m.claw) * air
    let curl = grip * Q(angle: -s * bound(press, -0.25, 0.4), axis: ahead)
    let tip = joints[first + 2].pivot
    let knuckle = grip.act(tip - wrist)
    var low = Float.infinity
    for p in fore ? palmSole : footSole {
      let q = V(p.x * s, p.y, p.z) / 768
      low = min(low, min(grip.act(q - wrist).y, (knuckle + curl.act(q - tip)).y) + target.y)
    }
    let sink = max(0, m.ground.y - low)
    target.y += sink

    let along = target - socket
    let stretch = max(0.001, length(along)) / rest
    let axis = body.act(bone / rest)
    let aim = Q(from: axis, to: along / max(0.001, length(along))) * body
    // Stretch down the limb, and thin it only half as much.
    let n = bone / rest
    let thin = 1 / max(0.5, stretch).squareRoot()
    let mix = 1 + 0.5 * (thin - 1)
    let scale = simd_float3x3(diagonal: V(repeating: mix))
      + simd_float3x3(columns: (n * n.x, n * n.y, n * n.z)) * (stretch - mix)
    let r = simd_float3x3(aim) * scale
    out[first] = M(columns: (SIMD4(r.columns.0, 0), SIMD4(r.columns.1, 0), SIMD4(r.columns.2, 0),
      SIMD4(socket - r * shoulder, 1)))
    out[first + 1] = place(target, grip, wrist)
    out[first + 2] = place(carry(out[first + 1], tip), curl, tip)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 343, joints.count == J.count, joints[J.head].name == "Head",
      joints[J.left + J.arm].name == "LArm", joints[J.count - 1].name == "RToes"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let entry: Float? = event.inBattle && beat == nil
      ? (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 200) - 57) : nil
    let moment = Moment(tick: event.tick, beat: beat, entry: entry, cheer: cheer,
      proud: !hero && event.inBattle && event.finish?.won == false)

    func stage(_ e: Moment) -> (Pose, V) {
      var p = Pose(position: .zero, yaw: 0)
      e.beat?.apply(&p, actor: side)
      let along = SIMD2<Float>(0.8, -0.6) * side
      return (p, V(dot(p.position, SIMD2(along.y, -along.x)), 0, dot(p.position, along)))
    }
    let (set, lane) = stage(moment)
    let before = moment.earlier(4), past = moment.earlier(9)
    let (setA, laneA) = stage(before), (setZ, laneZ) = stage(past)
    // A shove quick enough to drag the flippers has to lift them instead.
    let skid = smooth(distance(lane, stage(moment.earlier(2)).1), 0.012, 0.07)
    var m = compose(moment, side, set, lane, skid)
    let a = compose(before, side, setA, laneA)
    let z = compose(past, side, setZ, laneZ)

    // Flippers leave the floor while MoveFinish springs the whole animal.
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    m.foreAir = max(m.foreAir, smooth(spring, 0, 0.12))
    m.hindAir = max(m.hindAir, smooth(spring, 0, 0.12))
    var result = skin(joints, m, a, z)

    // Take the stage's own bend, turn and travel back out. Keep its scale,
    // and the rise into the ball once a fainted Walrein is recalled.
    var lift = set.lift
    if let b = beat, b.knockout, b.side != side { lift *= 1 - smooth(b.impact, 33, 45) }
    let undo = Q(angle: -(set.tilt + 0.12 * (crouch - spring)), axis: right) * Q(angle: -set.yaw, axis: up)
    var back = M(undo)
    back.columns.3 = SIMD4(undo.act(-(lane + up * lift)), 1)
    for i in result.indices { result[i] = back * result[i] }
    return result
  }
}
