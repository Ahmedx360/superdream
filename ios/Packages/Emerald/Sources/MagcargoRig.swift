import simd

// National and Emerald 219, packed by skin219.mjs. A slug of magma carrying
// a cold stone shell. The foot never steps: it creeps on a pedal wave and
// sticks to the turf. The shell is the only rigid mass, so it always arrives
// late. Touch the animal and the eye stalks go in first.
// Author x, yaw and bank toward the near sideline, then reflect together.
enum MagcargoRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // First visible blow relative to the HP write.
  private static func delay(_ b: BattleBeat) -> Float {
    switch b.move {
    case .bite, .earthquake, .surf, .waterSpout, .muddyWater: return 4
    case .poisonSting, .dig, .facade, .doubleKick, .pursuit, .furyCutter: return 7
    case .armThrust, .headbutt: return 6
    case .flail, .rockSmash, .bide: return 8
    case .strength, .fireBlast, .blizzard, .weatherBall: return 5
    case .magnitude, .waterPulse, .iceBeam: return 3
    case .waterGun, .ember, .hydroPump: return 2
    default: return 0
    }
  }

  // Everything the choreography needs from the encounter, so that the same
  // performance can be sampled a few ticks ago for the hanging drops.
  private struct Clock {
    var tick: Int
    var beat: BattleBeat?
    var cheer: Float
    var foeWon: Bool
    var entrance: Float?   // ticks since the shell touched down

    func earlier(_ n: Float) -> Clock {
      var c = self
      c.tick -= Int(n)
      c.cheer = max(0, cheer - n)
      c.entrance = entrance.map { $0 - n }
      if var b = beat {
        // Age holds still while the HP bar runs, contact does not.
        let since = b.contact ?? 0
        if b.contact != nil, since >= n {
          b.contact = since - n
        } else {
          b.contact = nil
          b.age = max(0, b.age - (n - since))
        }
        c.beat = b
      }
      return c
    }
  }

  private struct Ooze {
    var hop: Float = 0         // clear air under the foot
    var hidden: Float = 0      // the shared pose has taken over completely
    var plant: Float = 0       // hold the foot mark against the shared pose
    var reach: Float = 9       // furthest the foot may slide at the foe
    var squash: Float = 0
    var swell: Float = 0       // breath in the mantle
    var sway = V.zero          // mantle over the planted rim
    var shell = V.zero         // pitch, yaw and bank of the stone
    var haul = V.zero          // and its slide along the back
    var spin: Float = 0
    var draw: Float = 0        // head into the shell
    var stretch: Float = 0
    var lean: Float = 0        // neck forward
    var face = V.zero          // skull, relative to level ground
    var gulp = SIMD3<Float>.zero  // a bulge climbing the neck
    var gape: Float = 0
    var purse: Float = 0
    var cheek: Float = 0
    var sniff: Float = 0
    var near: Float = 0        // eye stalks: -1 pulled in, 1 stretched
    var far: Float = 0
    var bow: Float = 0         // both stalks forward
    var splay: Float = 0
    var glance = SIMD2<Float>.zero  // near and far eye, outward
    var drip = SIMD2<Float>.zero    // slow stretch of a near and a far drop
    var flare: Float = 0
    var creep: Float = 0.25    // height of the pedal wave
    var pace: Float = 0        // extra distance the wave has run
    var shock: Float = -90
    var boil: Float = 0
    var shiver: Float = 0
    var limp: Float = 0

    // Withdraw the soft parts and pull the stone down over them.
    mutating func hide(_ w: Float) {
      draw += w
      near -= 0.62 * w
      far -= 0.62 * w
      bow += 0.18 * w
      squash += 0.15 * w
      shell.x += 0.16 * w
      haul += V(0, -0.035, 0.135) * w
      cheek -= 0.2 * w
    }

    init(_ tick: Int, _ quiet: Float) {
      let time = Float(tick) / 60
      let breath = sin(2.05 * time), lag = sin(2.05 * time - 0.85)
      swell = 0.030 * breath
      squash = -0.022 * breath
      shell = V(0.014 * lag, 0, 0.012 * sin(1.02 * time)) 
      haul.y = 0.010 * lag
      lean = 0.045 * lag
      face.x = -0.035 * breath
      near = 0.07 * sin(1.31 * time)
      far = 0.07 * sin(1.31 * time + 2.1)
      cheek = 0.12 * lag

      let t = Float(((tick % 648) + 648) % 648)
      // One eye goes wandering while the other keeps the foe. They argue
      // about it, then both come back.
      let roam = pulse(t, 34, 62, 118, 146)
      let other = pulse(t, 96, 121, 150, 178)
      glance = SIMD2(0.44 * roam - 0.20 * other, 0.40 * other - 0.16 * roam) * quiet
      near += (0.34 * roam - 0.22 * other) * quiet
      far += (0.34 * other - 0.16 * roam) * quiet
      face.z += (0.075 * roam - 0.085 * other) * quiet
      face.y += (0.10 * roam - 0.13 * other) * quiet
      // Stoop to taste the ground. It is hot. Of course it is.
      let stoop = pulse(t, 196, 246, 276, 306)
      let taste = pulse(t, 246, 254, 256, 264) + pulse(t, 264, 272, 274, 282)
      let recoil = pulse(t, 280, 290, 293, 318)
      lean += (0.46 * stoop - 0.20 * recoil) * quiet
      stretch += (0.17 * stoop + 0.05 * recoil) * quiet
      face += V(0.17 * stoop + 0.06 * taste - 0.19 * recoil, 0.16 * stoop, -0.05 * stoop) * quiet
      sniff += taste * quiet
      gape += (0.10 * taste + 0.24 * recoil) * quiet
      near -= (0.10 * stoop + 0.52 * pulse(t, 280, 286, 291, 330)) * quiet
      far -= (0.10 * stoop + 0.52 * pulse(t, 280, 286, 297, 344)) * quiet
      // Swallow it. The lump runs down the neck and the mantle takes it.
      let sink = t - 322
      gulp += V(pulse(sink, 24, 34, 38, 52), pulse(sink, 12, 22, 25, 38), pulse(sink, 0, 10, 14, 27))
        * (0.62 * quiet)
      swell += 0.05 * pulse(sink, 40, 50, 54, 72) * quiet
      // Hitch the shell up like a heavy pack. It thumps back into place.
      let crouch = pulse(t, 446, 466, 470, 480)
      let hitch = pulse(t, 470, 482, 486, 497)
      let thump = pulse(t, 491, 497, 499, 517)
      squash += (0.13 * crouch - 0.10 * hitch + 0.16 * thump) * quiet
      haul += V(0.016 * hitch, 0.074 * hitch - 0.012 * thump, -0.025 * crouch + 0.02 * hitch) * quiet
      shell += V(0.09 * crouch - 0.13 * hitch + 0.05 * thump, 0.03 * hitch, 0.075 * hitch - 0.04 * thump) * quiet
      lean += (0.12 * crouch + 0.06 * thump) * quiet
      face.x += (0.08 * crouch - 0.10 * hitch + 0.10 * thump) * quiet
      near -= 0.22 * thump * quiet
      far -= 0.22 * thump * quiet
      if quiet > 0.5 { shock = t - 496 }
      // Two drops fatten, sag on a thread and spring back up.
      drip = SIMD2(smooth(t, 330, 428) * (1 - smooth(t, 428, 437)) - 0.30 * pulse(t, 430, 438, 440, 456),
                   smooth(t, 540, 626) * (1 - smooth(t, 626, 635)) - 0.30 * pulse(t, 628, 636, 638, 647))
        * (0.8 * quiet)
      boil = 0.25
    }

    // A furnace works from the bottom. Squeeze the mantle, run the charge up
    // the neck, hold it in the cheeks and let the head kick back.
    mutating func breathe(_ b: BattleBeat, _ w: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let hold = w * (1 - smooth(h, 6, 22))
      func charge(_ start: Float, _ size: Float) {
        let s = t - start
        gulp += V(pulse(s, 0, 9, 11, 21), pulse(s, 7, 16, 18, 27), pulse(s, 14, 23, 25, 34)) * (size * hold)
      }
      func draught(_ in0: Float, _ in1: Float, _ out: Float) {
        let fill = pulse(t, in0, in1, out - 3, out + 4) * hold * (1 - smooth(h, 0, 5))
        plant = 1
        squash += 0.10 * pulse(t, in0, in0 + 14, in0 + 18, in1) * hold - 0.075 * fill
        swell += 0.085 * fill
        draw += 0.42 * fill
        lean -= 0.24 * fill
        face.x -= 0.24 * fill
        cheek += 1.0 * fill
        purse += 0.8 * fill
        bow += 0.20 * fill
        shell.x -= 0.10 * fill
        haul.z -= 0.03 * fill
        splay += 0.25 * fill
      }
      func blast(_ jet: Float, _ kick: Float) {
        stretch += 0.27 * jet - 0.05 * kick
        lean += 0.32 * jet - 0.13 * kick
        face.x += 0.03 * jet - 0.14 * kick
        gape += 0.92 * jet
        cheek += -0.55 * jet
        squash += 0.10 * jet + 0.05 * kick
        swell -= 0.05 * jet
        shell.x += 0.07 * jet - 0.13 * kick
        haul.z += -0.055 * kick
        bow -= 0.30 * jet
        splay += 0.32 * jet
        flare += 0.35 * jet + 0.25 * kick
        shiver += 0.6 * jet
      }
      switch b.move {
      case .ember, .waterGun, .mudSlap, .bulletSeed, .poisonSting:
        // Three separate spits, each with its own peck of the neck.
        draught(5, 40, 50)
        charge(18, 0.7)
        var spit: Float = 0, peck: Float = 0
        for start in [Float(50), 60, 70] {
          spit += pulse(t, start - 2, start + 2, start + 4, start + 9)
          peck += pulse(t, start + 3, start + 7, start + 8, start + 12)
        }
        blast(0.72 * spit * hold, 0.6 * peck * hold)
        stretch += 0.10 * pulse(t, 46, 54, 78, 100) * hold
        let look = smooth(t, 84, 112) * hold
        near += 0.3 * look
        far += 0.3 * look
        gape += 0.12 * look
      case .flamethrower, .fireSpin, .dragonBreath, .overheat, .twister, .hydroPump:
        draught(4, 40, 52)
        charge(16, 0.95)
        let hot = b.move == .overheat
        // The three surges of the sustained jet, throat before flame.
        let first = pulse(t, 49, 62, 66, 88), second = pulse(t, 90, 107, 113, 136)
        let last = pulse(t, 143, 157, 164, 187)
        for start in [Float(66), 119, 172] { charge(start, 0.8) }
        let open = smooth(t, 48, 60) * hold * (1 - 0.55 * smooth(t, 196, 240))
        let surge = (first + 0.74 * second + last) * hold
        let final = pulse(h, 0, 4, 8, 20)
        blast(0.62 * open + 0.22 * surge + 0.30 * final, 0.30 * pulse(h, 5, 12, 14, 28))
        let sweep = sin((t - 58) * 0.052) * open
        face.y += (hot ? 0.07 : 0.13) * sweep
        face.x += 0.05 * surge
        lean += 0.05 * surge
        if hot {
          // The whole animal boils over, then stands there empty.
          boil += 0.9 * open
          swell += 0.05 * surge
          shiver += 0.7 * open
          let spent = pulse(h, 14, 26, 30, 38)
          squash += 0.14 * spent
          near -= 0.4 * spent
          far -= 0.5 * spent
          lean += 0.2 * spent
        }
      default:
        // One big shot. Load until the HP edge, spend it all at once.
        let load = smooth(t, 30, 64) * hold * (1 - smooth(h, 0, 4))
        let tremble = sin(t * 0.61) * load
        draught(5, 38, 300)
        charge(12, 0.9)
        charge(44, 0.8)
        charge(76, 0.7)
        swell += 0.045 * load + 0.008 * tremble
        boil += 0.6 * load
        shiver += 0.55 * load
        flare += 0.22 * load
        near += 0.15 * load
        far += 0.15 * load
        let shot = pulse(h, 0, 4, 7, 17)
        blast(1.12 * shot, pulse(h, 5, 11, 13, 29))
        shock = max(shock, h - 4)
      }
    }

    // It cannot throw. It hoists the shell and drops it, and the ground
    // does the rest.
    mutating func heave(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      plant = 1
      let drop: Float
      let after: Float
      switch b.move {
      case .rockThrow: drop = smooth(t, 74, 84); after = t - 80
      case .rockTomb: drop = smooth(t, 108, 119); after = t - 115
      case .earthquake: drop = smooth(h, 0, 4); after = h - 4
      case .magnitude: drop = smooth(h, 0, 3); after = h - 3
      default: drop = smooth(h, 0, 5); after = h - 4
      }
      let sink = pulse(t, 6, 30, 36, 56) * w
      let raise = smooth(t, 34, b.move == .rockThrow ? 64 : 82) * w * (1 - drop)
      let strain = sin(t * 0.83) * raise
      let slam = drop * (1 - smooth(after, 5, 26)) * w
      let bounce = pulse(after, 4, 10, 12, 20) * w
      hide(0.30 * sink)
      squash += 0.24 * sink - 0.16 * raise + 0.34 * slam - 0.10 * bounce
      shell.x += 0.10 * sink - 0.46 * raise + 0.24 * slam - 0.08 * bounce
      haul += V(0, 0.075 * raise - 0.045 * slam + 0.03 * bounce, -0.06 * raise + 0.07 * slam)
      shell.z += 0.016 * strain
      lean += 0.20 * sink - 0.34 * raise + 0.30 * slam
      stretch += 0.13 * raise - 0.12 * slam
      face.x += -0.17 * raise + 0.21 * slam - 0.12 * bounce
      gape += 0.28 * raise + 0.36 * slam
      cheek += 0.5 * sink + 0.3 * raise - 0.4 * slam
      near += 0.20 * raise - 0.75 * slam
      far += 0.20 * raise - 0.75 * slam
      flare += 0.25 * sink + slam
      boil += 0.5 * raise + 0.6 * slam
      shiver += 0.5 * raise
      shock = max(shock, after)
    }

    // The door closes. Only two wary eyes under the rim.
    mutating func ward(_ b: BattleBeat, _ w: Float) {
      let k = b.statusDuration / 215
      let t = b.age / k
      plant = b.move == .defenseCurl ? 0 : 1
      let flinch = pulse(t, 2, 12, 15, 26) * w
      let shut = smooth(t, 14, 40) * (1 - smooth(t, 158, 196)) * w
      let clunk = pulse(t, 32, 39, 41, 56) * w
      let peep = pulse(t, 92, 106, 116, 124) * w
      let pop = pulse(t, 172, 188, 191, 208) * w
      squash -= 0.08 * flinch
      stretch += 0.10 * flinch
      hide(1.0 * shut)
      flare += -0.30 * shut + 0.65 * clunk
      squash += 0.13 * clunk
      haul.y -= 0.016 * clunk
      near += 0.55 * peep + 0.22 * pop
      far += 0.10 * peep + 0.30 * pop
      glance.x += 0.32 * peep
      stretch += 0.12 * pop
      gape += 0.18 * pop
      shock = max(shock, t - 38)
      if b.move == .harden || b.move == .protect || b.move == .bide {
        // A shiver runs down the stone as it sets.
        shell.z += 0.022 * sin(t * 1.3) * pulse(t, 52, 60, 66, 92) * w
        boil -= 0.25 * shut
      }
    }

    // Lose the shape entirely, simmer, and stand back up out of the pool.
    mutating func melt(_ b: BattleBeat, _ w: Float) {
      let t = b.age * (215 / b.statusDuration)
      plant = 1
      let sag = smooth(t, 8, 58) * (1 - smooth(t, 112, 150)) * w
      let bubble = pulse(t, 46, 66, 108, 132) * w
      let rise = pulse(t, 122, 152, 158, 192) * w
      squash += 0.62 * sag - 0.17 * rise
      flare += 1.15 * sag - 0.2 * rise
      lean += 0.62 * sag - 0.20 * rise
      stretch += -0.10 * sag + 0.20 * rise
      face.x += 0.14 * sag - 0.22 * rise
      near += -0.70 * sag + 0.42 * rise
      far += -0.55 * sag + 0.42 * rise
      shell.x += 0.07 * sag
      shell.z += 0.10 * sag * sin(t * 0.07)
      swell += 0.03 * bubble * sin(t * 0.34) + 0.05 * rise
      boil += 1.0 * bubble
      cheek += 0.5 * rise
      gape += 0.32 * rise
      creep += 0.35 * bubble
    }

    mutating func yawn(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      plant = 1
      let tuck = pulse(t, 4, 32, 40, 62) * w
      let draught = pulse(t, 36, 76, 84, 104) * w
      let blow = pulse(t, 82, 95, 104, 130) * w
      let nod = pulse(t, 126, 158, 168, 202) * w
      let jerk = pulse(t, 176, 184, 187, 200) * w
      squash += 0.13 * tuck - 0.12 * draught + 0.18 * nod
      swell += 0.09 * draught - 0.03 * blow
      lean += 0.15 * tuck - 0.36 * draught + 0.15 * blow + 0.42 * nod - 0.2 * jerk
      stretch += 0.24 * draught + 0.06 * blow - 0.05 * nod
      face += V(0.12 * tuck - 0.42 * draught + 0.02 * blow + 0.26 * nod, 0, 0.10 * draught)
      gape += 1.08 * draught + 0.42 * blow
      purse += 0.6 * blow
      // The stalks wilt as the jaw goes up.
      near += -0.30 * draught - 0.66 * nod + 0.4 * jerk
      far += -0.42 * draught - 0.50 * nod + 0.3 * jerk
      splay += 0.75 * draught
      bow += -0.22 * draught + 0.55 * nod
      shell.x += -0.12 * draught + 0.08 * nod
      gulp += V(pulse(t, 134, 142, 145, 156), pulse(t, 126, 134, 137, 148), pulse(t, 118, 126, 129, 140)) * w * 0.7
    }

    // Everything else it can say with a neck, two stalks and a hot belly.
    mutating func signal(_ b: BattleBeat, _ w: Float) {
      let k = b.status ? 215 / b.statusDuration : 1
      let t = b.age * k, h = b.impact
      plant = 1
      let hold = w * (1 - smooth(h, 8, 26))
      let crouch = pulse(t, 6, 28, 34, 54) * hold
      let stand = pulse(t, 40, 70, 150, 190) * hold
      squash += 0.17 * crouch - 0.09 * stand
      hide(0.35 * crouch)
      stretch += 0.17 * stand
      lean -= 0.13 * stand
      shell.x -= 0.10 * stand
      shock = max(shock, t - 52)
      switch b.move {
      case .sunnyDay:
        // Point both eyes at the sky and drink the light in.
        face.x -= 0.50 * stand
        near += 0.55 * stand
        far += 0.55 * stand
        splay += 0.45 * stand
        gape += 0.22 * stand + 0.25 * pulse(t, 96, 108, 128, 146) * hold
        swell += 0.05 * stand
        boil += 0.75 * stand
        flare += 0.3 * stand
      case .amnesia:
        // One eye asks the other. Neither has any idea.
        let ask = pulse(t, 58, 70, 88, 100) * hold, reply = pulse(t, 96, 108, 126, 138) * hold
        glance += SIMD2(-0.55 * ask, -0.55 * reply)
        near += 0.40 * ask - 0.38 * reply
        far += 0.40 * reply - 0.38 * ask
        face.z += 0.20 * ask - 0.20 * reply
        gape += 0.22 * pulse(t, 128, 138, 160, 176) * hold
        near += 0.3 * pulse(t, 140, 148, 160, 178) * hold
        far += 0.3 * pulse(t, 140, 148, 160, 178) * hold
      case .leer, .hypnosis, .confuseRay:
        lean += 0.36 * stand
        bow += 0.35 * stand
        near += 0.30 * stand
        far += 0.30 * stand
        face.x += 0.05 * stand
        face.y += 0.06 * sin(t * 0.11) * stand
      case .growl, .howl, .roar, .screech, .supersonic:
        let first = pulse(t, 64, 76, 92, 110) * hold, second = pulse(t, 108, 120, 140, 160) * hold
        gape += 0.85 * first + 1.0 * second
        face.x -= 0.10 * first + 0.24 * second
        stretch += 0.10 * second
        shiver += first + second
        cheek += 0.5 * crouch
        splay += 0.4 * second
      default:
        let call = max(b.force * hold, 0.55 * stand)
        near += 0.32 * call
        far += 0.32 * call
        splay += 0.25 * call
        gape += 0.30 * call + 0.55 * pulse(h, 0, 5, 9, 22)
        swell += 0.045 * call
        boil += 0.6 * call
        shiver += 0.4 * call
        lean += 0.40 * pulse(h, 0, 5, 9, 22)
      }
    }

    // Shut the head away and drive the stone in on a wave of magma.
    mutating func ram(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let c = b.contact ?? 0
      let drive = max(4, MagcargoRig.delay(b))
      let snap = smooth(c, 0, drive)
      let after = c - drive
      let hold = w * (1 - snap)
      let wind = pulse(t, 14, 58, 84, 112) * hold
      let surge = smooth(t, 88, 140) * hold
      let push = snap * (1 - smooth(after, 4, 15)) * w
      let recoil = pulse(after, 2, 8, 10, 21) * w
      let out = pulse(after, 9, 17, 20, 32) * w
      reach = 0.98
      hide(0.80 * wind + 0.92 * surge + 1.0 * push + 0.35 * recoil)
      squash += 0.16 * wind - 0.05 * surge - 0.07 * push + 0.20 * recoil
      sway.z += -0.13 * wind + 0.09 * surge + 0.15 * push - 0.10 * recoil
      shell += V(-0.30 * wind + 0.13 * surge + 0.36 * push - 0.30 * recoil,
                 0.12 * wind - 0.14 * push, 0.05 * sin(t * 0.21) * surge + 0.06 * recoil)
      haul += V(0, 0.02 * wind + 0.05 * push, -0.10 * wind + 0.06 * surge + 0.17 * push - 0.12 * recoil)
      flare += 0.45 * wind + 0.30 * surge + 0.55 * push + 0.55 * recoil
      creep += 1.5 * surge
      pace += 0.36 * max(0, min(t, 210) - 88)
      boil += 0.5 * surge
      // It comes back out to see whether that worked.
      stretch += 0.16 * out
      near += 0.36 * out
      far += 0.12 * out
      face += V(-0.08 * out, 0.10 * out, 0.12 * out)
      gape += 0.20 * out
      shock = max(shock, after)
    }

    // The neck is all muscle. Rear it, load it, crack it like a whip.
    mutating func lash(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let c = b.contact ?? 0
      let drive = max(4, MagcargoRig.delay(b))
      let snap = smooth(c, 0, drive)
      let after = c - drive
      let hold = w * (1 - snap)
      let wind = pulse(t, 14, 52, 74, 104) * hold
      let rear = smooth(t, 78, 128) * hold
      let push = snap * (1 - smooth(after, 4, 15)) * w
      let recoil = pulse(after, 3, 9, 12, 24) * w
      let bite = b.move == .bite || b.move == .astonish
      reach = 0.80
      squash += 0.17 * wind - 0.05 * rear + 0.15 * push + 0.09 * recoil
      sway.z += -0.08 * wind - 0.05 * rear + 0.13 * push
      draw += 0.30 * wind
      stretch += 0.24 * rear + 0.28 * push - 0.10 * recoil
      lean += 0.16 * wind - 0.56 * rear + 0.62 * push - 0.24 * recoil
      face += V(0.10 * wind - 0.30 * rear + (bite ? 0.02 : 0.30) * push - 0.22 * recoil,
                0.15 * wind + 0.12 * rear - 0.10 * push, 0.10 * rear - 0.10 * push)
      gape += (bite ? 1.0 : 0.2) * rear + (bite ? 0.12 : 0.1) * push + 0.18 * recoil
      near += 0.25 * wind + 0.12 * rear - 0.92 * push - 0.15 * recoil
      far += 0.25 * wind + 0.12 * rear - 0.92 * push - 0.3 * recoil
      cheek += 0.4 * wind - 0.4 * push
      shell += V(-0.08 * wind + 0.12 * rear - 0.16 * push + 0.13 * recoil, 0.10 * wind, 0)
      haul.z += 0.03 * rear - 0.05 * push + 0.05 * recoil
      flare += 0.4 * wind + 0.7 * push
      creep += 0.9 * smooth(t, 88, 120) * hold
      pace += 0.30 * max(0, min(t, 210) - 88)
      shock = max(shock, after)
    }

    // The stone rolls. The slug hangs on underneath and regrets it.
    mutating func wheel(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, c = b.contact ?? 0
      let h = b.impact
      reach = 0.98
      let tuck = smooth(t, 10, 42) * w * (1 - smooth(h, 14, 30))
      hide(tuck)
      let u = min(1, max(0, (t - 40) / 150))
      let wound = 6 * Float.pi * u * u * (3 - 2 * u)
      let turns = (wound / (2 * .pi)).rounded(.up)
      // Rollout already tumbles the whole actor inside its boulder.
      spin = b.move == .rollout ? 0 : wound + (2 * .pi * (turns + 1) - wound) * smooth(c, 0, 24)
      let rumble = sin(spin * 5) * smooth(u, 0.02, 0.2) * (1 - smooth(h, 6, 20))
      haul.y += 0.05 * tuck + 0.012 * rumble
      squash += 0.10 * tuck
      creep += 1.2 * tuck
      pace += 0.36 * max(0, min(t, 210) - 60)
      flare += 0.35 * tuck + 0.6 * pulse(h, 2, 8, 10, 24)
      let dizzy = pulse(h, 20, 27, 30, 38)
      face.z += 0.20 * dizzy
      near += 0.3 * dizzy
      far -= 0.4 * dizzy
      shock = max(shock, h - 6)
    }

    mutating func suffer(_ b: BattleBeat, _ w: Float) {
      guard !b.targetsSelf else { return }
      if b.missed {
        // Ooze out from under it and look back at the gap.
        let slip = pulse(b.age, 48, 83, 95, 138)
        sway.x += 0.10 * slip
        shell.z -= 0.17 * slip
        face += V(0, -0.34 * slip, 0.12 * slip)
        near -= 0.45 * slip
        far += 0.45 * slip
        lean += 0.10 * slip
        flare += 0.35 * slip
        creep += 0.8 * slip
        return
      }
      if b.move == .yawn {
        let t = b.age - 125
        let gapeWide = pulse(t, 9, 29, 34, 48), nod = smooth(t, 34, 62) * (1 - smooth(t, 74, 88))
        gape += 0.85 * gapeWide
        face.x += -0.24 * gapeWide + 0.24 * nod
        lean += -0.14 * gapeWide + 0.34 * nod
        near -= 0.25 * gapeWide + 0.6 * nod
        far -= 0.25 * gapeWide + 0.75 * nod
        squash += 0.13 * nod
        return
      }
      let t = b.impact - MagcargoRig.delay(b)
      let brace = b.status ? 0 : smooth(b.performanceAge, 56, 132) * w * (1 - smooth(t, 0, 4))
      let press = min(1, b.pressure) * w * (1 - smooth(t, 0, 10))
      hide(0.42 * brace + 0.24 * press)
      lean -= 0.10 * press
      glance.x += 0.10 * brace
      flare += 0.25 * brace + 0.2 * press
      shiver += 0.5 * press

      // Stalks first. Then the head is thrown back against the stone, and
      // the stone, which weighs more than all the rest, goes last.
      let jab = pulse(t, 0, 3, 5, 12)
      let whip = pulse(t, 1, 7, 9, 19)
      let swing = pulse(t, 4, 11, 13, 24)
      let land = pulse(t, 15, 21, 23, 33)
      let electric = b.move == .thunderbolt || b.move == .thunderShock || b.move == .thunder
        || b.move == .spark || b.move == .shockWave
      let cold = b.move == .waterGun || b.move == .hydroPump || b.move == .surf
        || b.move == .waterPulse || b.move == .waterSpout || b.move == .muddyWater
        || b.move == .blizzard || b.move == .iceBeam
      let hard: Float = cold ? 1.25 : 1
      near -= 1.05 * pulse(t, 0, 2, 16, 34)
      far -= 1.05 * pulse(t, 0, 2, 11, 27)
      squash += 0.19 * jab - 0.11 * whip + 0.20 * land
      sway.z -= (0.10 * jab + 0.06 * swing) * hard
      sway.x += 0.05 * swing
      lean += (-0.50 * whip + 0.24 * land) * hard
      stretch += 0.12 * whip - 0.10 * land
      face += V(-0.46 * whip + 0.24 * land, 0.26 * whip - 0.10 * land, 0.18 * whip) * hard
      gape += 0.70 * whip + 0.10 * land
      cheek += -0.4 * jab + 0.5 * land
      shell += V(0.12 * jab - 0.32 * swing + 0.13 * land, -0.10 * swing, 0.13 * swing - 0.06 * land) * hard
      haul += V(0.02 * swing, 0.035 * swing - 0.015 * land, 0.05 * jab - 0.06 * swing)
      flare += 0.5 * jab + 0.95 * land
      boil += 0.7 * whip
      shiver += (electric ? 2.4 : cold ? 1.5 : 0) * pulse(t, 1, 5, 14, 28)
      shock = max(shock, t < 15 ? t : t - 19)

      if b.knockout {
        // The heat goes out of it. The neck pours forward onto the chin, the
        // rim runs, and the shell loses its seat and rolls onto its side.
        let pour = smooth(t, 9, 27)
        let tumble = smooth(t, 11, 30)
        let clunk = pulse(t, 28, 32, 33, 41)
        limp = pour
        squash = squash * (1 - pour) + 0.72 * pour
        lean = lean * (1 - pour) + 0.88 * pour
        face = face * (1 - pour) + V(0.16, 0.12, 0.30) * pour
        stretch -= 0.02 * pour
        near = near * (1 - pour) - 0.55 * pour
        far = far * (1 - pour) - 0.30 * pour
        bow += 0.70 * pour
        splay += 0.5 * pour
        gape += 0.16 * pour + 0.22 * pulse(t, 14, 21, 24, 34)
        flare += 1.0 * pour
        draw *= 1 - pour
        shell += V(0.05, 0.12, 0.98) * tumble + V(0, 0, -0.085 * clunk)
        haul += V(0, -0.03, 0.03) * tumble
        boil *= 1 - pour
        creep *= 1 - pour
        if t > 30 { shock = t - 30 }
      }
    }

    mutating func rejoice(_ t: Float, jumping: Bool, hold: Bool) {
      let bow = pulse(t, 0, 9, 11, 19)
      let leap = arc(t, 13, 39)
      let land = pulse(t, 35, 42, 44, 56)
      let proud = smooth(t, 42, 58) * (hold ? 1 : 1 - smooth(t, 64, 80))
      hide(0.30 * bow)
      squash += 0.20 * bow - 0.17 * leap + 0.27 * land - 0.06 * proud
      stretch += 0.20 * leap + 0.13 * proud - 0.08 * land
      lean += -0.18 * leap + 0.15 * land - 0.13 * proud
      face += V(-0.32 * leap + 0.16 * land - 0.20 * proud, 0.08 * proud, 0.14 * proud)
      gape += 0.85 * leap + 0.42 * proud
      cheek += 0.6 * proud
      // The stone keeps going up after the slug has started down.
      haul.y += 0.10 * pulse(t, 22, 33, 35, 43) - 0.02 * land
      shell.x += 0.10 * bow - 0.22 * leap + 0.12 * land - 0.08 * proud
      // Wave the stalks, one and then the other.
      let wave = sin((t - 42) * 0.42) * proud
      near += 0.42 * leap - 0.5 * land + (0.25 + 0.36 * wave)
        * proud
      far += 0.42 * leap - 0.5 * land + (0.25 - 0.36 * wave) * proud
      splay += 0.40 * leap + 0.25 * proud
      flare += 0.3 * bow + 1.0 * land
      boil += 0.8 * proud + 0.5 * leap
      if !jumping { hop += 0.17 * leap }
      shock = max(shock, t - 38)
    }

    // Lands as a closed shell. Steam settles, then one eye, then the other.
    mutating func arrive(_ t: Float) {
      let shut = 1 - smooth(t, 6, 26)
      let thud = pulse(t, -2, 1, 3, 15)
      let rock = sin(t * 0.52) * pulse(t, 0, 3, 6, 24)
      hide(shut)
      squash += 0.24 * thud - 0.12 * (1 - smooth(t, -9, -1))
      flare += 0.95 * thud
      shell.x += 0.10 * rock
      shell.z += 0.05 * rock
      near -= 0.55 * (1 - smooth(t, 12, 22))
      far -= 0.55 * (1 - smooth(t, 21, 33))
      stretch += 0.14 * pulse(t, 18, 27, 30, 42)
      glance.x += 0.32 * pulse(t, 20, 26, 30, 40)
      shock = max(shock, t)
    }
  }

  // MARK: Performance

  private static func perform(_ c: Clock, _ actor: Float) -> (Ooze, Pose) {
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 0, busy: Float = 0
    var win: Float = c.foeWon && c.beat == nil ? 82 : c.cheer
    if let b = c.beat {
      b.apply(&stage, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      if b.side == actor || !b.targetsSelf {
        let last: Float = b.knockout && b.side != actor ? 200 : 37
        let active = max(smooth(b.age, 0, 24) * weight, smooth(b.impact, 0, 4))
        busy = active * (1 - smooth(b.impact, last - 20, last))
      }
      if b.knockout, b.side == actor, c.cheer == 0 {
        win = (b.impact - (b.move == .absorb ? 80 : 32)) * 1.42
      }
    }
    busy = max(busy, pulse(win, 0, 10, 62, 82))
    if let t = c.entrance { busy = max(busy, 1 - smooth(t, 30, 52)) }
    var o = Ooze(c.tick, 1 - busy)
    if let b = c.beat {
      if b.side != actor {
        o.suffer(b, weight)
        // Heavy, sticky and low. It is dragged more than it flies.
        let clear = max(0, stage.lift - 0.37 * abs(stage.tilt) - 0.2 * abs(stage.action.z))
        o.hop = b.missed ? 0 : 0.40 * clear
        if b.knockout {
          // Give the shared fade its lift back once the shell is down.
          o.hop *= 1 - smooth(b.impact, 20, 30)
          o.hop = max(o.hop, stage.lift * smooth(b.impact, 36, 46))
        }
      } else {
        switch b.move {
        case .ember, .waterGun, .mudSlap, .bulletSeed, .poisonSting, .flamethrower, .fireSpin,
             .dragonBreath, .overheat, .fireBlast, .hydroPump, .weatherBall, .hyperBeam, .solarBeam,
             .iceBeam, .shadowBall, .waterPulse, .swift, .twister, .sonicBoom:
          o.breathe(b, weight)
        case .rockThrow, .rockTomb, .rockSlide, .sandstorm, .earthquake, .magnitude, .sandAttack, .mudSport:
          o.heave(b, weight)
        case .harden, .defenseCurl, .protect, .reflect, .lightScreen, .block:
          o.ward(b, weight)
        case .recover, .rest: o.melt(b, weight)
        case .yawn: o.yawn(b, weight)
        case .rollout, .flameWheel, .rapidSpin: o.wheel(b, weight)
        case .headbutt, .bite, .pound, .astonish, .peck, .facade, .rockSmash, .scratch, .cut:
          o.lash(b, weight)
        default:
          if b.ranged { o.signal(b, weight) } else { o.ram(b, weight) }
        }
        o.hidden = smooth(1 - stage.scale, 0.02, 0.25)
        if !b.ranged {
          o.hop = 0.45 * max(0, stage.lift - 0.37 * abs(stage.tilt)) * pulse(b.impact, 6, 12, 18, 30)
        }
      }
    } else if let t = c.entrance, win == 0 {
      o.arrive(t)
    }
    if win > 0 {
      o.rejoice(win, jumping: c.cheer > 0, hold: c.foeWon)
    }
    if c.cheer > 0 {
      let jump = sin(.pi * smooth(c.cheer, 13, 39))
      let dip = sin(.pi * smooth(c.cheer, 0, 15)) + 0.7 * sin(.pi * smooth(c.cheer, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
      o.hop += 0.28 * jump
    }
    return (o, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 219, joints.count == 37, joints[0].name == "Magcargo", joints[11].name == "Shell",
      joints[15].name == "Head", joints[20].name == "LStalk", joints[36].name == "Blister2"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let actor: Float = event.ally.species == species ? 1 : -1
    let live = event.inBattle
    let beat = live ? event.shot : nil
    let cheer: Float = live && actor > 0 ? event.finish?.cheer ?? 0 : 0
    var clock = Clock(tick: event.tick, beat: beat, cheer: cheer,
                      foeWon: live && actor < 0 && event.finish?.won == false)
    if live && beat == nil && cheer == 0 {
      if actor > 0 { clock.entrance = event.throwTime - 79 }
      else if let t = event.foeThrow { clock.entrance = Float(t) - 57 }
      if let t = clock.entrance, t > 52 { clock.entrance = nil }
    }
    let (o, stage) = perform(clock, actor)
    let body = Spine(joints, o, stage, actor)
    // Where the skull was a moment ago decides where its drops hang now.
    let now = body.skullInField(stage, actor)
    func skull(_ n: Float) -> V {
      let (o, stage) = perform(clock.earlier(n), actor)
      return Spine(joints, o, stage, actor).skullInField(stage, actor)
    }
    let one = skull(4), two = skull(8), three = skull(13)
    let speed = 0.6 * (now - one) + 0.4 * (one - two)
    let brake = (now - one) - 0.8 * (two - three)
    return skin(joints, o, body, drag: -1.5 * speed - 0.9 * brake, actor, Float(event.tick), stage)
  }

  // MARK: Skeleton

  private static func place(_ pivot: V, _ point: V, _ q: Q, _ scale: V = V(repeating: 1)) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(point - q.act(pivot * scale), 1)
    return m
  }

  // Foot, mantle and neck solved in level space over the planted rim. The
  // renderer tilts and carries the result, so undo that on the way out.
  private struct Spine {
    let space: M
    let mantle: V, mantleTurn: Q
    var knots = [V](), turns = [Q]()
    let headScale: Float

    init(_ j: [RescueJoint], _ o: Ooze, _ stage: Pose, _ actor: Float) {
      let n = -actor
      let ahead = V2(0.8, -0.6) * actor
      let step = V(dot(stage.position, V2(ahead.y, -ahead.x)), 0, dot(stage.position, ahead))
      var want = step * (1 - o.plant)
      let limit = o.reach - 0.35
      if want.z > limit { want.z = limit + 0.35 * (1 - exp(-(want.z - limit) / 0.35)) }
      // Rollout and the dives shrink the actor inside their own effect.
      // Leave it exactly where they put it for as long as it is hidden.
      let free = o.hidden
      want += (step - want) * free
      let level = turn(V(-stage.tilt * (1 - free), 0, 0))
      let unyaw = turn(V(0, -stage.yaw * o.plant, 0))
      let back = turn(V(0, -stage.yaw, 0))
      let size: Float = stage.scale > 1 ? 1 / stage.scale : 1
      let shift = (back.act(want - step) + V(0, (o.hop - stage.lift) * (1 - free), 0)) / max(0.12, min(1, stage.scale))
      space = place(.zero, level.act(shift) * size, level * unyaw, V(repeating: size))

      let sag = 0.17 * o.squash
      mantle = j[9].pivot + V(n * o.sway.x, -sag, o.sway.z)
      mantleTurn = turn(V(0.05 * o.lean - 0.10 * o.sway.z, 0, n * 0.5 * o.sway.x))
      let draw = min(1, max(-0.2, o.draw))
      let length = max(0.40, 1 + o.stretch) * (1 - 0.56 * draw)
      headScale = 1 - 0.20 * draw
      var at = mantle + mantleTurn.act(j[12].pivot - j[9].pivot)
        + V(n * 0.3 * o.sway.x, -0.35 * sag, -0.13 * draw + 0.5 * o.sway.z)
      for i in 0..<3 {
        let f = Float(i)
        let q = turn(V(o.lean * (0.62 + 0.28 * f) + 0.09 * f * o.face.x,
                       n * o.face.y * (0.16 + 0.24 * f), n * o.face.z * (0.10 + 0.22 * f)))
        knots.append(at)
        turns.append(q)
        at += q.act((j[13 + i].pivot - j[12 + i].pivot) * length)
      }
      knots.append(at)
      turns.append(turn(V(o.face.x + 0.20 * o.lean, n * o.face.y, n * o.face.z)))
    }

    func skullInField(_ stage: Pose, _ actor: Float) -> V {
      let p = space * SIMD4(knots[3] + turns[3].act(V(0, 0, 0.24)), 1)
      let yaw: Float = actor > 0 ? 2.215 : -0.927
      let turned = turn(V(stage.tilt, yaw + stage.yaw, 0))
      return turned.act(V(p.x, p.y, p.z) * stage.scale) + V(stage.position.x, stage.lift, stage.position.y)
    }
  }

  private static func skin(
    _ j: [RescueJoint], _ o: Ooze, _ body: Spine, drag: V, _ actor: Float, _ tick: Float, _ stage: Pose
  ) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    let n = -actor
    func ripple(_ delay: Float) -> Float {
      let t = o.shock - delay
      return pulse(t, 0, 4, 5, 11) - 0.55 * pulse(t, 6, 12, 13, 21) + 0.22 * pulse(t, 13, 20, 21, 29)
    }
    let shake = sin(tick * 1.45) * 0.014 * min(2.5, o.shiver)

    // Distance to lift a soft bead so that it lies on the turf, not in it.
    let ground = body.space.inverse
    func rest(_ m: M, _ center: V, _ radius: Float) -> V {
      let y = (ground * (m * SIMD4(center, 1))).y + max(0, o.hop)
      let up = body.space.columns.1
      return V(up.x, up.y, up.z) * (max(0, radius - y) * (1 - o.hidden))
    }

    // The rim. On take-off it stays glued until the body has drawn it into
    // a skirt, so clear air opens under the middle of the foot last.
    out[0] = body.space
    let air = max(0, o.hop)
    let cling = min(0.085, 0.92 * air), gather = smooth(air, 0.02, 0.26)
    for i in 1...8 {
      let p = j[i].pivot
      let ray = normalize(V(p.x, 0, p.z))
      let phase = 0.043 * tick + 0.55 * o.pace - 3.1 * p.z
      let crest = max(0, sin(phase))
      let calm = (1 - gather) * (1 - o.limp)
      let lift = 0.040 * crest * crest * o.creep * calm
      let creep = 0.016 * sin(phase - 0.9) * min(1.6, 0.3 + o.creep) * calm
      let flare = 0.105 * o.flare + 0.10 * o.squash + 0.032 * ripple(3 - 2 * ray.z) - 0.15 * gather
      let slide = ray * max(-0.16, min(0.30, flare)) + forward * creep
      out[i] = body.space * place(p, p + slide + up * (max(0, lift + 0.012 * ripple(5)) - cling), Q(angle: 0, axis: up))
    }

    // Soft back. Volume leaves the height and goes into the sides.
    let tall = max(0.44, 1 - 0.62 * o.squash)
    let wide = 1 + 0.26 * o.squash + o.swell + 0.02 * ripple(2)
    let mantle = body.space * place(j[9].pivot, body.mantle, body.mantleTurn)
    out[9] = body.space * place(j[9].pivot, body.mantle, body.mantleTurn, V(wide, tall + o.swell, 1 + 0.6 * (wide - 1)))
    let rumpAt = j[10].pivot + V(0, 0.010 * ripple(6) + 0.5 * o.swell, 0)
    out[10] = mantle * place(j[10].pivot, rumpAt, Q(angle: 0, axis: up), V(wide, max(0.5, tall + o.swell), wide))

    // The stone. Spin it on its own axle, everything else on its seat.
    let seat = j[11].pivot
    let axle = V(0, 0.862, -0.452)
    var ride = o.haul
    ride.x *= n
    ride.y += 0.55 * o.swell + 0.012 * ripple(4) - 0.05 * o.squash
    let tip = turn(V(o.shell.x, n * o.shell.y, n * o.shell.z + 0.5 * shake))
    var stone = mantle * place(seat, seat + ride, tip)
    if o.limp > 0 {
      // Topple about the lower edge of the far face, not the middle.
      // The open side of the coil ends up turned to the camera.
      let edge = V(-n * 0.08 * smooth(o.shell.z, 0.05, 0.5), 0, 0)
      stone = mantle * place(seat + edge, seat + edge + ride, tip)
    }
    if o.limp > 0 {
      // Whatever corner of the coil comes down first carries the weight.
      var low: Float = 1
      for i in 0..<32 {
        let a = Float(i / 2) * (.pi / 8)
        let rim = axle + V(i % 2 == 0 ? 0.37 : -0.37, 0.63 * sin(a), 0.63 * cos(a))
        low = min(low, (ground * (stone * SIMD4(rim, 1))).y)
      }
      stone.columns.3 += body.space.columns.1 * max(0, 0.012 - low)
    }
    if o.spin != 0 { stone = stone * place(axle, axle, Q(angle: o.spin, axis: right)) }
    out[11] = stone

    // Neck. The bulge is applied last, so one ring never scales the next.
    let link = max(0.40, 1 + o.stretch) * (1 - 0.56 * min(1, max(0, o.draw)))
    let girth = 1 / sqrt(max(0.55, link))
    for i in 0..<3 {
      let fat = (0.35 + 0.65 * girth) * (1 + 0.26 * o.gulp[i] + (i == 0 ? 0.8 * o.swell : 0))
      out[12 + i] = body.space * place(j[12 + i].pivot, body.knots[i], body.turns[i],
                                       V(fat, 0.4 + 0.6 * min(1.4, link), fat))
    }
    let head = body.space
      * place(j[15].pivot, body.knots[3] + V(shake, 0, 0), body.turns[3], V(repeating: body.headScale))
    out[15] = head
    func child(_ i: Int, _ parent: M, _ delta: V, _ q: Q, _ scale: V = V(repeating: 1)) {
      out[i] = parent * place(j[i].pivot, j[i].pivot + delta, q, scale)
    }
    let gape = min(1.15, max(0, o.gape)), purse = min(1, max(0, o.purse))
    let puff = max(-0.6, min(1.2, o.cheek))
    child(16, head, V(0, 0.035 * gape + 0.012 * o.sniff, 0.020 * purse),
          turn(V(-0.24 * gape - 0.09 * o.sniff + 0.05 * purse, 0, 0)),
          V(1 - 0.06 * purse, 1, 1 + 0.03 * o.sniff))
    child(17, out[16], V(0, 0.010 * gape - 0.006 * purse, 0.030 * purse), turn(V(-0.16 * gape, 0, 0)))
    child(18, head, V(0, -0.035 * gape + 0.012 * purse, -0.02 * gape), turn(V(0.60 * gape - 0.10 * purse, 0, 0)))
    child(19, out[18], V(0, 0, 0.030 * purse), turn(V(0.10 * gape, 0, 0)))

    // Gravity and drag in the axes of the skull. Take yaw from the field.
    let yaw: Float = (actor > 0 ? 2.215 : -0.927) + stage.yaw * (1 - o.plant)
    let local = turn(V(0, -yaw, 0)).act(drag)
    let hang = body.turns[3].inverse.act(normalize(V(local.x, -1, local.z) + V(0, min(0, local.y * 0.4), 0)))
    let tow = V(max(-0.95, min(0.95, hang.x)), 0, max(-1.1, min(1.1, hang.z)))
    let pull = max(-0.28, min(0.75, 1.3 * local.y < 0 ? -1.3 * local.y : -0.7 * local.y))

    for (base, s) in [(20, Float(1)), (27, Float(-1))] {
      let isNear = s == n
      let ext = max(-1.12, min(0.95, isNear ? o.near : o.far))
      let gaze = isNear ? o.glance.x : o.glance.y
      let wobble = V(-0.28 * tow.z * 0.6, 0, 0.28 * tow.x * 0.6)
      // In: the stalk swallows its own tip. Out: it thins as it climbs.
      let grow = ext > 0 ? 0.55 * ext : 0.62 * ext
      child(base, head, V(-s * 0.018 * min(0, ext), 0.055 * ext, 0.035 * min(0, ext)),
            turn(V(0.45 * o.bow - 0.10 * max(0, ext), s * 0.35 * gaze, -s * 0.24 * o.splay) + wobble),
            V(1 - 0.10 * ext, 1 + grow, 1 - 0.10 * ext))
      // Recover a rigid eye from the stretched stalk before it looks.
      let tipPoint = out[base] * SIMD4(j[base + 1].pivot, 1)
      let eyeTurn = body.turns[3] * turn(V(0.55 * o.bow, s * 0.62 * gaze, -s * 0.30 * o.splay) + 1.6 * wobble)
      let shut = 1 + 0.10 * min(0, ext)
      let toLevel = Q(body.space * (1 / length(body.space.columns.0))).normalized
      let point = V(tipPoint.x, tipPoint.y, tipPoint.z)
      out[base + 1] = place(j[base + 1].pivot, point, toLevel * eyeTurn,
                            V(repeating: body.headScale * length(body.space.columns.0))
                              * V(shut, 1 + 0.26 * min(0, ext), shut))
      let cheek = V(s * (0.050 * puff + 0.012 * gape), 0.010 * puff - 0.008 * gape, 0.012 * puff)
      child(base + 2, head, cheek, Q(angle: 0, axis: up), V(1 + 0.10 * puff, 1 + 0.07 * puff, 1 + 0.07 * puff))

      // Two drops a side. Hang them from the moving lip or cheek and let the
      // lower half trail the upper. A stretch thins the thread, not the bead.
      let slow = isNear ? o.drip.x : o.drip.y
      for (k, i) in [base + 3, base + 5].enumerated() {
        let root = k == 0 ? 0.60 : 0.75 as Float
        let carry = head * (1 - root) + out[base + 2] * root
        let light: Float = k == 0 ? 1 : 0.8
        let idle = 0.05 * sin(0.041 * tick + s * 0.9 + Float(k) * 1.9) * (1 - o.limp)
        let q = turn(V(-tow.z * light + idle, 0, tow.x * light + 0.6 * idle))
        let long = max(-0.35, min(1.1, pull + (k == 0 ? 0.95 : 0.4) * slow + 0.10 * o.limp))
        child(i, carry, .zero, q, V(1 - 0.20 * long, 1 + long, 1 - 0.20 * long))
        let bead = out[i] * SIMD4(j[i + 1].pivot, 1)
        let lower = place(j[i + 1].pivot, .zero, turn(V(-0.42 * tow.z, 0, 0.42 * tow.x)),
                          V(1 + 0.06 * slow, 1 + 0.20 * long, 1 + 0.06 * slow))
        var m = carry * place(.zero, .zero, q) * lower
        // Keep the bead at the end of the thread.
        let at = m * SIMD4(j[i + 1].pivot, 1)
        m.columns.3 += SIMD4(bead.x - at.x, bead.y - at.y, bead.z - at.z, 0)
        let reach: Float = k == 0 ? 0.075 : 0.045, radius: Float = k == 0 ? 0.108 : 0.068
        m.columns.3 += SIMD4(rest(m, j[i + 1].pivot - V(0, reach, 0), radius), 0)
        out[i + 1] = m
      }
    }

    // Blisters fatten, burst and well up again, each to its own clock.
    for (k, period) in [Float(227), 311, 173].enumerated() {
      let i = 34 + k
      let rate = 1 + max(0, o.boil)
      let u = (tick + Float(k) * 91) / period
      let t = (u - u.rounded(.down)) * period
      let burst = period - 26
      let size = 0.66 + (0.52 + 0.10 * rate) * smooth(t, 0, burst) - 0.72 * smooth(t, burst, burst + 5)
        + 0.10 * smooth(t, burst + 5, period)
      let throb = 0.14 * max(0, o.boil) * sin(tick * 0.31 + Float(k) * 2.2)
      let g = max(0.35, (size + throb) * (1 - 0.35 * o.limp))
      let p = j[i].pivot
      let ray = normalize(V(p.x, 0, p.z))
      let ride = ray * (0.045 * o.flare + 0.10 * o.squash) - up * (0.10 * o.squash + 0.02 * gather)
      out[i] = out[9] * place(p, p + ride, Q(angle: 0, axis: up), V(g, g / max(0.6, tall), g))
      out[i].columns.3 += SIMD4(rest(out[i], p, 0.075 * g), 0)
    }
    return out
  }
}
