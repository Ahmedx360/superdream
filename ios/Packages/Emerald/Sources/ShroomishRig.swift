import simd

// National 285 is Emerald 306, on the 58 joint bind from skin285.mjs.
// Written in attack lane coordinates: +Z to the opponent, near is the flank
// that faces the camera. A Shroomish is a bag of spores with a bad temper and
// two feet it can barely see. It stamps, sulks, fills up and goes off. Weight
// sits low, so the cap always arrives after the feet and the hem after both.
// Feet hold their marks on the floor and only move by stepping or hopping.
enum ShroomishRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  // Cells of the face sheet and rows of the brow sheet.
  private enum Face: Int { case wince = 0, dizzy = 1, shut = 2, half = 4, open = 6, glad = 7 }
  private enum Brow: Int { case arch = 0, sad, angry, flat }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // What a full bag does after a knock. Starts and ends at rest.
  private static func wobble(_ t: Float, _ period: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    return sin(2 * .pi * t / period) * (1 - t / life) * (1 - t / life)
  }

  // Eases into each limit, so stacked beats never meet a hard stop.
  private static func soft(_ x: Float, _ low: Float, _ high: Float) -> Float {
    x >= 0 ? high * tanh(x / high) : low * tanh(x / low)
  }

  private struct Motion {
    let near: Float
    var place = V.zero  // Added to the stage's own travel.
    var air: Float = 0
    var own: Float = 0  // How much of the stage's lift is replaced by air.
    var yaw: Float = 0
    var pitch: Float = 0  // Positive bows toward the opponent.
    var bank: Float = 0
    var sink: Float = 0  // Hips down over the feet, in world units.
    var squash: Float = 0
    var nod: Float = 0  // Cap alone.
    var tip: Float = 0
    var puff: Float = 0  // Cap full of spores.
    var dent: Float = 0  // Cap flattened from the front.
    var flare: Float = 0  // Hem up, in radians.
    var curl: Float = 0
    var ripple: Float = 0  // One wave running round the hem.
    var phase: Float = 0
    var bloom: Float = 0  // Tuft open.
    var kick = SIMD2<Float>(0, 0)  // Near foot, far foot, off the floor.
    var paddle: Float = 0  // Feet when they have no floor.
    var limp: Float = 0
    var lip: Float = 0
    var scowl: Float = 0  // Brow line pushed down.
    var face = Face.open
    var brow = Brow.flat

    mutating func look(_ kind: Face, _ line: Brow? = nil, when on: Bool) {
      guard on else { return }
      face = kind
      if let line { brow = line }
    }

    // Crouch, swell, burst. Everything it knows comes out of the top.
    mutating func burst(_ t: Float, _ w: Float) {
      let gather = pulse(t, -15, -4, -2, 1), pop = pulse(t, -1, 2, 5, 18)
      sink += (0.045 * gather + 0.03 * pop) * w
      squash += (0.09 * gather + 0.05 * pop + 0.05 * wobble(t - 4, 11, 26)) * w
      puff += (0.75 * gather - 0.55 * pop) * w
      flare += (-0.22 * gather + 0.72 * pop) * w
      curl += (-0.30 * gather + 0.35 * pop) * w
      bloom += (-0.6 * gather + 1.2 * pop) * w
      air += 0.055 * arc(t, 0, 10) * w
      lip += (-0.5 * gather + 0.5 * pop) * w
      if w > 0.4 {
        look(.half, .angry, when: gather > 0.35)
        look(.shut, .arch, when: pop > 0.3)
      }
    }

    // One small foot, a lot of opinion.
    mutating func stamp(_ t: Float, _ w: Float) {
      let lift = pulse(t, 0, 7, 9, 12), slam = pulse(t, 11, 13, 15, 27)
      kick.x += 0.075 * lift * w
      // Roll over the planted foot. The scallops catch up after touchdown.
      bank += near * (0.075 * lift - 0.035 * slam) * w
      sink += 0.028 * slam * w
      squash += 0.05 * slam * w
      let hem = pulse(t, 12, 16, 17, 27)
      flare += (0.10 * lift + 0.26 * hem) * w
      curl += 0.2 * hem * w
      scowl += 0.8 * max(lift, slam) * w
    }

    // Nine seconds. Breath, a suspicious look to either side, two stamps at
    // nobody, then a tickle that builds into a sneeze and a dignified pause.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float((tick + (near < 0 ? 271 : 0)) % 541)
      let breath = sin(Float(tick % 108) * (2 * .pi / 108))
      squash += -0.016 * breath * w
      puff += 0.16 * breath * w
      flare += 0.05 * breath * w
      bloom += 0.10 * breath * w

      let lookA = pulse(t, 28, 40, 74, 88), lookB = pulse(t, 80, 94, 128, 144)
      yaw += near * (0.30 * lookA - 0.34 * lookB) * w
      nod += 0.05 * (lookA + lookB) * w
      tip += near * (0.07 * lookA - 0.08 * lookB) * w
      let squint = pulse(t, 50, 54, 70, 76) + pulse(t, 104, 108, 124, 130)

      let cross = pulse(t, 172, 184, 242, 262)
      stamp(t - 190, w)
      stamp(t - 213, w)
      sink += 0.012 * cross * w
      nod += 0.07 * cross * w

      // A wave started by the weight going from one foot to the other.
      let shift = pulse(t, 284, 304, 322, 346)
      bank += near * 0.05 * shift * w
      place.x += near * 0.022 * shift * w
      ripple += 0.24 * pulse(t, 286, 300, 340, 364) * w
      phase = (t - 286) * 0.135

      let tickle = pulse(t, 392, 428, 434, 440)
      let hitch = pulse(t, 398, 404, 406, 412) + 1.2 * pulse(t, 413, 420, 423, 429)
      pitch -= (0.10 * tickle + 0.06 * hitch) * w
      puff += (0.5 * tickle + 0.25 * hitch) * w
      sink -= 0.012 * hitch * w
      flare += 0.16 * hitch * w
      bloom -= 0.5 * tickle * w
      lip += 0.4 * hitch * w
      let sneeze = pulse(t, 436, 440, 443, 458)
      burst(t - 440, w)
      pitch += 0.27 * sneeze * w
      let dazed = pulse(t, 456, 464, 490, 504)
      tip += 0.08 * wobble(t - 456, 22, 50) * w

      guard w > 0.6 else { return }
      look(.half, .angry, when: squint > 0.5)
      look(.open, .angry, when: cross > 0.4)
      look(.half, .sad, when: tickle > 0.3 && hitch < 0.5)
      look(.shut, .sad, when: tickle > 0.3 && hitch >= 0.5)
      look(.wince, .angry, when: sneeze > 0.3)
      look(.open, .arch, when: dazed > 0.4)
      for b: Float in [12, 90, 150, 276, 350, 380, 476, 520] {
        look(.half, when: t >= b && t < b + 7)
        look(.shut, when: t >= b + 2 && t < b + 5)
      }
    }

    // Out of the ball it lands like a dropped cushion.
    mutating func arrive(_ t: Float, _ end: Float) {
      let fall = 1 - smooth(t, -14, -2), flat = pulse(t, -2, 1, 3, max(6, end * 0.6))
      squash += 0.20 * flat + 0.05 * wobble(t - 4, 10, 24)
      sink += 0.06 * flat
      flare += 0.55 * fall + 0.70 * flat
      curl += 0.3 * fall
      bloom += 0.5 * fall + 0.7 * flat
      paddle += fall * sin(t * 0.9)
      look(.wince, .angry, when: t > -3 && t < end * 0.5)
      look(.shut, .flat, when: t <= -3)
    }

    // Waddles up, digs in with the hem, then throws the whole cap forward.
    // The forehead lands exactly when the damage does, never earlier.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, delay = ShroomishRig.delay(b, giving: true), h = b.impact - delay
      let land: Float = b.contact == nil ? -99 : h
      // The leap starts from the frozen pose, so it gets every frame there is.
      let runUp = max(4, (b.contact ?? 0) - land)
      let fire = b.contact.map { smooth($0, 0, runUp + 1) } ?? 0
      let live = w * (1 - smooth(fire, 0, 0.7))
      let sulk = pulse(t, 6, 22, 30, 46) * live
      let coil = smooth(t, b.missed ? 40 : 96, b.missed ? 70 : 146) * live
      let throwIt = b.missed ? pulse(b.age, 74, 88, 98, 124) : 0
      let hit = pulse(land, 0, 2, 5, 13), back = arc(land, 3, 21), plop = pulse(land, 19, 22, 24, 36)
      let home = smooth(land, 3, 21)

      // Wait just out of reach. The stage walks some moves right up to it.
      let edge: Float = 0.80
      let short = lane.z > edge ? edge + 0.22 * tanh((lane.z - edge) / 0.22) : lane.z
      let wait = short * (1 - 0.25 * coil * (b.missed ? 0 : 1))
      let strike = wait + (1.46 - wait) * fire
      if !b.missed { place.z += strike + (short - strike) * home - lane.z }
      place.z += -0.10 * sulk
      place.x -= lane.x * (b.missed ? 0 : 1 - home)
      own = 1

      let shake = coil * (1 - throwIt) * sin(b.age * 0.9)
      place.x += 0.006 * shake
      sink += 0.03 * sulk + 0.060 * coil * (1 - throwIt)
      squash += 0.05 * sulk + 0.07 * coil * (1 - throwIt) - 0.10 * fire * (1 - smooth(land, 0, 3))
      pitch += -0.05 * sulk - 0.20 * coil * (1 - throwIt) + 0.62 * fire * (1 - smooth(land, 2, 11)) + 0.45 * throwIt
      pitch -= 0.42 * back - 0.10 * plop
      yaw += near * (0.14 * coil * (1 - throwIt) + 0.16 * back)
      air += 0.13 * sin(.pi * 0.72 * fire) * (1 - smooth(land, 0, 5)) + 0.30 * back + 0.08 * arc(b.age, 76, 98) * (b.missed ? 1 : 0)
      dent += 0.9 * hit
      squash += 0.13 * plop + 0.05 * wobble(land - 23, 10, 24)
      sink += 0.045 * plop
      flare += 0.05 * shake - 0.24 * coil * (1 - throwIt) + 0.50 * hit + 0.35 * back + 0.55 * plop + 0.3 * throwIt
      curl += -0.35 * coil * (1 - throwIt) + 0.3 * hit
      puff += 0.25 * coil - 0.3 * hit
      bloom += -0.5 * coil + 0.9 * hit + 0.3 * plop
      paddle += back * sin(land * 0.7)
      scowl += coil + 0.5 * sulk
      look(.half, .angry, when: sulk > 0.3)
      look(.open, .angry, when: coil > 0.3)
      look(.wince, .angry, when: fire > 0.35 && land < 12)
      look(.open, .arch, when: land >= 12 && land < 24)
      look(.half, .flat, when: land >= 24 && land < 60)
      look(.wince, .angry, when: throwIt > 0.3)
    }

    // Powder and pellets. Bag up, then one burst after another.
    mutating func puffs(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 8, 22))
      let fill = pulse(t, 6, 40, 46, 58) * hold
      let marks: [Float] = b.status ? [58, 84, 112] : [58, 84, 112, 140, 168, 196, 224]
      puff += 0.7 * fill
      sink += 0.03 * fill
      pitch += 0.17 * smooth(t, 44, 60) * (1 - smooth(t, 200, 245)) * hold * (b.status && t > 128 ? 1 - smooth(t, 128, 150) : 1)
      ripple += 0.10 * fill
      phase = t * 0.55
      tip += 0.045 * fill * sin(t * 0.62)
      look(.half, .angry, when: fill > 0.3)
      for at in marks where h < 0 || t - max(0, h) >= at { burst(t - at, hold) }
      let pleased = b.status ? pulse(t, 138, 152, 180, 200) * w : pulse(h, 10, 15, 28, 37)
      tip += near * 0.09 * pleased
      look(.glad, .arch, when: pleased > 0.5)
    }

    // Bullet Seed and anything else it has to spit: tuft down like a barrel,
    // one short recoil for each six frame shot.
    mutating func volley(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 8, 22))
      let swallow = pulse(t, 5, 24, 27, 37) * hold, aim = smooth(t, 27, 38) * hold
      let beat = (t + max(0, h)).truncatingRemainder(dividingBy: 6)
      let shot = smooth(beat, 0, 1.6) * (1 - smooth(beat, 1.6, 6)) * smooth(t, 34, 38) * hold
      pitch += -0.16 * swallow + 0.50 * aim - 0.07 * shot
      nod += 0.22 * aim
      sink += 0.03 * swallow + 0.035 * aim
      puff += 0.9 * swallow + 0.30 * aim - 0.45 * shot
      squash += 0.05 * swallow + 0.05 * shot
      bloom += -0.5 * swallow + 0.5 * aim + 0.7 * shot
      flare += 0.12 * swallow + 0.10 * aim + 0.16 * shot
      place.z -= 0.012 * shot
      look(.shut, .flat, when: swallow > 0.4)
      look(.open, .angry, when: aim > 0.4)
      look(.half, .arch, when: h > 18)
    }

    // Roots down through the hem and drinks. Each gulp climbs from the feet
    // through the cap and comes out as a wag of the tuft.
    mutating func drink(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact, slow = b.move == .absorb
      let last: Float = slow ? 24 : 16
      let hold = w * (1 - smooth(h, last, last + 18))
      let seat = smooth(t, 14, 42) * hold
      let pull = max(slow ? b.siphon : pulse(h, 0, 6, 16, 28), 0.35 * pulse(t, 40, 70, 210, 250) * hold)
      let time = t + max(0, h)
      let gulp = pow(0.5 + 0.5 * sin(time * 0.21), 2) * pull
      let rise = pow(0.5 + 0.5 * sin(time * 0.21 - 1.1), 2) * pull
      let top = pow(0.5 + 0.5 * sin(time * 0.21 - 2.2), 2) * pull
      let full = slow ? pulse(h, 34, 56, 92, 122) : pulse(h, 18, 24, 29, 37)
      sink += 0.05 * seat - 0.02 * rise
      pitch += 0.16 * seat - 0.10 * full
      flare += -0.14 * seat + 0.16 * gulp + 0.42 * full
      curl += -0.20 * seat - 0.2 * gulp
      squash += 0.05 * gulp - 0.05 * rise
      puff += 0.75 * rise + 0.9 * full
      bloom += 0.6 * top + 0.8 * full
      ripple += 0.12 * pull
      phase = time * 0.21
      lip += 0.6 * gulp
      air += 0.09 * arc(h, slow ? 40 : 20, slow ? 58 : 32)
      look(.open, .angry, when: seat > 0.4)
      look(.half, .flat, when: pull > 0.3)
      look(.shut, .flat, when: gulp > 0.55)
      look(.glad, .arch, when: full > 0.4)
    }

    // Sunlight goes in through an open tuft and a raised hem, held as long
    // as the script needs. Letting go shoves it back on its heels.
    mutating func beam(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 12, 28))
      let gather = pulse(t, 6, 48, 74, 92) * hold
      let fire = max(smooth(t, 88, 97) * hold, 0) * (1 - smooth(h, 6, 16))
      let shudder = sin((t + max(0, h)) * 1.15) * fire
      pitch += -0.24 * gather + 0.13 * fire
      sink += -0.02 * gather + 0.05 * fire
      puff += 0.9 * gather + 0.3 * fire + 0.08 * shudder
      bloom += 1.3 * gather + 0.4 * fire
      flare += 0.60 * gather + 0.12 * fire + 0.05 * shudder
      curl += 0.4 * gather - 0.2 * fire
      ripple += 0.12 * gather
      phase = t * 0.2
      dent += 0.20 * fire
      place.z += -0.05 * fire + 0.004 * shudder
      squash += 0.06 * fire
      let spent = pulse(h, 14, 20, 28, 37)
      sink += 0.03 * spent
      flare -= 0.2 * spent
      look(.shut, .flat, when: gather > 0.35)
      look(.open, .angry, when: fire > 0.4)
      look(.half, .sad, when: spent > 0.4)
    }

    // Pulls the cap down over its feet until there is only a lid.
    mutating func lid(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let gulp = pulse(t, 6, 18, 20, 28) * w, down = pulse(t, 22, 32, end - 60, end - 42) * w
      let peek = pulse(t, end - 96, end - 88, end - 74, end - 64) * w
      let out = pulse(t, end - 48, end - 40, end - 34, end - 14) * w
      sink += -0.02 * gulp + 0.105 * down - 0.03 * peek
      squash += -0.05 * gulp + 0.12 * down - 0.05 * peek + 0.05 * wobble(t - 31, 11, 34) * w
      flare += 0.25 * gulp - 0.34 * down + 0.40 * out
      curl += -0.32 * down
      puff += 0.5 * gulp + 0.35 * down
      bloom += -0.8 * down + 0.6 * out
      nod += 0.05 * down
      yaw += near * 0.10 * peek
      air += 0.05 * arc(t, end - 46, end - 34) * w
      look(.wince, .angry, when: down > 0.4)
      look(.half, .flat, when: peek > 0.4)
      look(.open, .arch, when: out > 0.3)
    }

    mutating func sleep(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let yawn = pulse(t, 8, 30, 44, 58) * w, doze = pulse(t, 52, 82, end - 46, end - 26) * w
      let snore = sin((t - 52) * 0.095) * doze
      let start = pulse(t, end - 36, end - 30, end - 26, end - 12) * w
      pitch += -0.15 * yawn + 0.10 * doze
      bank += near * (0.10 * doze + 0.02 * snore)
      nod += 0.10 * doze - 0.05 * snore
      sink += -0.02 * yawn + 0.055 * doze - 0.012 * snore - 0.02 * start
      squash += -0.05 * yawn + 0.06 * doze - 0.035 * snore
      puff += 0.4 * yawn + 0.55 * snore
      flare += 0.35 * yawn - 0.16 * doze + 0.10 * snore + 0.45 * start
      bloom += 0.5 * yawn - 0.5 * doze + 0.4 * max(0, snore)
      air += 0.05 * arc(t, end - 36, end - 25) * w
      look(.half, .sad, when: yawn > 0.2)
      look(.glad, .arch, when: yawn > 0.7)
      look(.shut, .flat, when: doze > 0.35)
      look(.open, .arch, when: start > 0.3)
    }

    // Growl, Leer, Taunt. It comes as close as it dares and stamps.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age, show = pulse(t, 14, 40, 150, 186) * w
      let loud = b.move != .leer
      pitch += 0.13 * show
      nod += 0.10 * show
      scowl += show
      if loud {
        for at: Float in [48, 74, 100] { stamp(t - at, w) }
        for at: Float in [62, 88, 114] {
          let huff = pulse(t, at - 8, at - 1, at, at + 4) * w, out = pulse(t, at - 1, at + 2, at + 6, at + 16) * w
          puff += 0.6 * huff - 0.4 * out
          flare += 0.18 * out
          bloom += 0.7 * out
          place.z += 0.02 * out
        }
      } else {
        let creep = pulse(t, 60, 96, 140, 176) * w
        pitch += 0.12 * creep
        sink += 0.05 * creep
        flare -= 0.15 * creep
        lip -= 0.7 * creep
      }
      look(.open, .angry, when: show > 0.25)
      look(.half, .angry, when: !loud && pulse(t, 100, 104, 140, 150) > 0.4)
    }

    // Weather, charm, courage: grows tall, opens up, turns with the light.
    mutating func bask(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let crouch = pulse(t, 6, 26, 32, 44) * w, open = pulse(t, 38, 62, end - 60, end - 32) * w
      let sway = sin((t - 38) * 0.105) * open
      let twirl = b.move == .attract || b.move == .swordsDance
      sink += 0.06 * crouch - 0.030 * open
      squash += 0.09 * crouch - 0.07 * open
      pitch -= 0.10 * open
      bank += near * 0.09 * sway
      tip += near * 0.09 * sin((t - 38) * 0.105 - 0.7) * open
      flare += -0.2 * crouch + 0.50 * open
      curl += 0.35 * open
      ripple += 0.22 * open
      phase = t * 0.105
      bloom += -0.5 * crouch + 1.0 * open
      puff += 0.3 * crouch + 0.35 * open
      if b.move == .flash { burst(t - 96, w) }
      if twirl { yaw += near * 0.28 * sin((t - 38) * 0.105 - 1.2) * open }
      look(.shut, .flat, when: crouch > 0.4)
      look(.glad, .arch, when: open > 0.45)
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      if b.missed {
        // Hops aside with the stage, then looks down the front it hasn't got.
        yaw += 0.5 * stage.yaw
        let duck = pulse(t, 34, 45, 47, 54), smug = pulse(t, 96, 110, 126, 143)
        sink += 0.05 * duck
        squash += 0.07 * duck + 0.09 * pulse(t, 94, 97, 99, 110)
        flare += 0.35 * arc(t, 48, 95) + 0.3 * pulse(t, 94, 97, 99, 112)
        tip += near * 0.10 * smug
        paddle += arc(t, 48, 95) * sin(t * 0.7)
        look(.open, .arch, when: t > 36 && t < 98)
        look(.half, .flat, when: smug > 0.35)
        return
      }
      let h = b.impact - ShroomishRig.delay(b, giving: false)
      let live = 1 - smooth(h, 27, 37)
      yaw += stage.yaw * 0.7
      pitch += stage.tilt * 0.8 * live
      bank += 0.4 * stage.action.z * live
      let brace = smooth(b.performanceAge, 34, 100) * w * (1 - smooth(h, 0, 4))
      let strain = b.pressure * w * (1 - smooth(h, 2, 20))
      let shudder = sin((t + max(0, h)) * 0.66) * strain
      let hurts = b.contact != nil && !b.status
      let hit = hurts ? pulse(h, 0, 2, 5, 14) : 0
      let reel = hurts ? pulse(h, 1, 6, 12, 26) : 0
      let plop = hurts && !b.knockout ? pulse(h, 21, 25, 27, 37) : 0
      sink += 0.045 * brace + 0.025 * strain + 0.04 * plop
      pitch += -0.07 * brace - 0.07 * strain
      squash += 0.05 * brace + 0.05 * strain + 0.05 * hit + 0.11 * plop + 0.05 * (hurts ? wobble(h - 5, 11, 32) : 0)
      puff += 0.35 * brace - 0.6 * hit
      dent += 1.0 * hit
      nod += -0.17 * reel + 0.10 * plop
      yaw += near * 0.13 * reel
      flare += -0.24 * brace - 0.12 * strain + 0.10 * shudder + 0.62 * reel + 0.38 * plop
      curl += -0.3 * brace + 0.4 * reel
      bloom += -0.4 * brace + 1.1 * hit + 0.4 * reel
      tip += 0.05 * shudder
      place.x += 0.008 * shudder
      paddle += reel * sin(h * 0.8)
      scowl += 0.6 * brace
      look(.open, .angry, when: brace > 0.3)
      look(.half, .sad, when: strain > 0.3)
      look(.wince, .sad, when: hurts && h >= 0 && h < 19)
      look(.half, .angry, when: hurts && h >= 19 && h < 38)
      if b.knockout { faint(b.impact) }
    }

    // Two steps of trying not to, then the bag lets go. It comes down round
    // its own feet in one long breath, hem flat on the turf, eyes spinning.
    mutating func faint(_ k: Float) {
      let give = smooth(k, 10, 18), fall = smooth(k, 22, 40)
      let totter = pulse(k, 9, 13, 21, 29), cough = pulse(k, 24, 27, 28, 38)
      let settle = wobble(k - 36, 14, 34)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      own = max(own, give)
      to(&air, 0, give)
      to(&pitch, 0.08 * totter - 0.17 * fall, give)
      to(&bank, near * (0.15 * sin((k - 9) * 0.55) * totter - 0.10 * fall), give)
      to(&yaw, near * 0.50 * fall, give)
      to(&squash, 0.04 * totter + 0.31 * fall + 0.05 * settle, give)
      to(&sink, 0.025 * totter + 0.14 * fall, give)
      to(&nod, -0.05 * fall, give)
      to(&tip, near * (0.12 * fall + 0.05 * settle), give)
      to(&puff, 0.5 * totter - 0.55 * cough - 0.50 * fall, give)
      to(&flare, 0.10 * totter + 0.55 * cough + 0.42 * fall, give)
      to(&curl, 0.30 * cough - 0.34 * fall, give)
      to(&bloom, 1.0 * cough - 0.65 * fall, give)
      to(&lip, 0.5 * cough - 0.5 * fall, give)
      dent *= 1 - give
      paddle *= 1 - give
      limp = fall
      face = k < 9 ? .wince : .dizzy
      brow = .sad
    }

    // Hop, hop, spin, and a burst of spores for the crowd.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let size: Float = staged ? 0.25 : 1
      let hopA = arc(t, 10, 30), hopB = arc(t, 42, 64)
      let flatA = pulse(t, 29, 32, 33, 42), flatB = pulse(t, 63, 66, 67, 78)
      let joy = pulse(t, 6, 16, 132, 150)
      air += 0.24 * size * hopA + 0.30 * hopB
      yaw += near * 2 * .pi * smooth(t, 42, 65)
      sink += 0.05 * (pulse(t, 0, 6, 8, 12) + pulse(t, 36, 40, 42, 45)) + 0.045 * (flatA + flatB)
      squash += 0.08 * pulse(t, 0, 6, 8, 12) - 0.05 * (hopA + hopB) + 0.12 * (flatA + flatB)
      flare += 0.35 * hopA + 0.55 * hopB + 0.5 * (flatA + flatB)
      paddle += (hopA + hopB) * sin(t * 0.8)
      for at: Float in [92, 118] { burst(t - at, 1) }
      let sway = sin((t - 70) * 0.2) * pulse(t, 70, 78, 132, 148)
      tip += 0.09 * sway
      bank += 0.05 * sway
      bloom += 0.4 * joy
      look(.glad, .arch, when: joy > 0.3)
    }
  }

  // Frames between the damage write and the visible blow, by move.
  private static func delay(_ b: BattleBeat, giving: Bool) -> Float {
    switch b.move {
    case .spark, .headbutt, .vitalThrow, .aerialAce: return 6
    case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: return 7
    case .rockSmash, .bide: return 8
    case .bite, .thunderShock, .peck, .leafBlade: return 4
    case .falseSwipe, .dragonClaw: return 5
    case .scratch, .cut: return 3
    case .waterGun, .thunderbolt: return 2
    default: return !giving || b.impact < (b.contact ?? 0) ? 0 : 4
    }
  }

  // ---------------------------------------------------------- the schedule

  private static func compose(
    _ hero: Bool, _ tick: Int, _ shot: BattleBeat?, _ stage: Pose, lane: V, arrival: Float?, arrivalEnd: Float,
    cheer: Float, proud: Bool
  ) -> Motion {
    let side: Float = hero ? 1 : -1
    var m = Motion(near: -side)
    var busy: Float = 0
    var victory = cheer
    if let b = shot {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 34, end)
      let span: Float = b.move == .absorb ? 118 : 30
      busy = max(smooth(b.age, 0, 14) * w, smooth(b.contact ?? 0, 0, 3)) * (1 - smooth(b.impact, span - 6, span + 7))
      if b.side == side {
        m.own = 1
        switch b.move {
        case .absorb, .megaDrain, .gigaDrain: m.drink(b, w)
        case .solarBeam, .hyperBeam, .overheat, .flamethrower, .iceBeam, .hydroPump: m.beam(b, w)
        case .toxic, .sandAttack, .stringShot, .sludgeBomb, .poisonSting, .supersonic, .confuseRay, .hypnosis:
          m.puffs(b, w)
        case .protect, .harden, .defenseCurl, .block, .substitute, .bide, .reflect, .lightScreen: m.lid(b, w)
        case .rest, .yawn, .amnesia, .recover: m.sleep(b, w)
        case .growl, .leer, .roar, .howl, .screech, .taunt, .bulkUp, .focusEnergy: m.menace(b, w)
        default:
          if b.status || b.targetsSelf { m.bask(b, w) }
          else if b.ranged { m.volley(b, w) }
          else { m.ram(b, lane, w) }
        }
        if b.ranged || b.status { m.yaw += 0.25 * stage.yaw }
        if b.knockout && (!hero || cheer == 0) {
          victory = max(0, (b.impact - 38) * 1.5)
        }
      } else if !b.targetsSelf {
        m.react(b, stage, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        busy = 0
      }
    } else if let t = arrival, t >= -30, t < arrivalEnd {
      m.arrive(t, arrivalEnd)
      busy = 1 - smooth(t, 2, arrivalEnd)
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 130, 152))
    }
    if proud {
      // The other side won. A long, satisfied sulk.
      let p = shot.map { smooth($0.impact, 67, 87) } ?? 1
      m.nod += 0.04 * p
      busy = max(busy, 0.3 * p)
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.30 : 0.16) * (1 - busy)
    return m
  }

  // ------------------------------------------------------------- the skin

  private static func about(_ q: Q, _ s: V, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.0 *= s.x
    m.columns.1 *= s.y
    m.columns.2 *= s.z
    m.columns.3 = SIMD4(pivot - q.act(s * pivot) + shift, 1)
    return m
  }

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Joint, height and radius of the shell, bottom to top.
  private static let rings: [(Int, Float, Float)] = [
    (0, 0.119, 0.13), (0, 0.19, 0.38), (0, 0.29, 0.49), (1, 0.42, 0.545), (1, 0.57, 0.52), (1, 0.73, 0.445),
    (2, 0.87, 0.32), (2, 0.95, 0.19), (3, 1.11, 0.125),
  ]
  private static let shell: [(Int, V)] = rings.flatMap { ring in
    (0..<12).map { i in
      let a = Float(i) * .pi / 6
      return (ring.0, V(ring.2 * sin(a), ring.1, ring.2 * cos(a)))
    }
  }
  private static let lobes: [(out: V, hinge: V)] = (0..<12).map { k in
    let a = (15 + 30 * Float(k)) * .pi / 180
    let out = V(sin(a), 0, cos(a))
    return (out, cross(out, up))
  }

  private struct Trace {
    var spot = V.zero  // In the lane, on the floor.
    var height: Float = 0
    var yaw: Float = 0
  }

  private static func skin(
    _ joints: [RescueJoint], _ m: Motion, _ old: Motion, _ trace: [Trace], _ tick: Int, slide: Int
  ) -> [M] {
    let now = trace[0], was = trace[4]
    let one = V(repeating: 1), still = Q(angle: 0, axis: up)
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let heading = Q(angle: m.yaw, axis: up)

    // Speed over the last four frames, in the body's own axes.
    let run = heading.inverse.act(now.spot - was.spot)
    let vx = soft(run.x, -0.3, 0.3), vz = soft(run.z, -0.3, 0.3)
    let fall = soft(was.height - now.height, -0.22, 0.22)
    let spin = soft(m.yaw - old.yaw, -0.6, 0.6)
    let afoot = smooth(length(run), 0.012, 0.06) * (1 - smooth(now.height, 0.01, 0.05))
    let beat = Float(tick % 16) * (2 * .pi / 16)

    let squash = soft(m.squash, -0.16, 0.38), high = 1 - squash, wide = 1 / sqrt(high)
    let pitch = m.pitch + 0.10 * afoot
    let turn = heading * Q(angle: m.bank + 0.085 * afoot * cos(beat), axis: forward) * Q(angle: pitch, axis: right)
    let tumbled = smooth(abs(pitch), 0.55, 1.0)
    // Small leans turn over the ankles, big ones about the middle.
    let pivot = V(0, 0.12 + 0.20 * tumbled, 0)
    out[0] = about(turn, V(wide, high, wide), pivot,
      V(m.place.x, now.height - soft(m.sink, -0.05, 0.135) + 0.012 * afoot * abs(sin(beat)), m.place.z))

    // The bag. Its top is late in every direction.
    let puff = soft(m.puff, -0.8, 1.2), dent = soft(m.dent, -0.3, 1)
    let nod = Q(angle: m.tip - 0.28 * vx, axis: forward) * Q(angle: m.nod - 0.42 * vz, axis: right)
    out[1] = out[0] * about(nod, V(1 + 0.055 * puff + 0.05 * dent, 1 + 0.030 * puff + 0.02 * dent, 1 + 0.055 * puff - 0.13 * dent),
      V(0, 0.30, -0.10 * dent), V(0, 0.10 * fall, 0))
    out[2] = out[1] * about(Q(angle: 0.7 * m.tip - 0.45 * vx, axis: forward) * Q(angle: 0.6 * m.nod - 0.65 * vz - 0.14 * dent, axis: right),
      V(1 + 0.05 * puff, 1 + 0.055 * puff - 0.45 * squash, 1 + 0.05 * puff), V(0, 0.70, 0), V(0, 0.16 * fall, 0))
    let bloom = soft(m.bloom, -0.7, 1.1)
    out[3] = out[2] * about(
      Q(angle: (0.9 + 2.6 * m.limp) * m.tip - 1.1 * vx - 0.25 * spin, axis: forward) * Q(angle: -1.3 * vz - 0.3 * dent, axis: right),
      V(1 + 0.30 * bloom, 1 - 0.12 * bloom + 0.6 * fall, 1 + 0.30 * bloom), joints[3].pivot)

    // The floor carries whatever is lowest. Feet are not part of this.
    let low = shell.map { at(out[$0.0], $0.1).y }.min()!
    let rise = max(0, 0.006 - low)
    for i in 0..<4 { out[i].columns.3.y += rise }

    // Scallops hang from the rim, lag behind it and lie along the turf.
    let flare = soft(m.flare + 1.7 * fall + 0.45 * abs(spin), -0.42, 1.05), curl = soft(m.curl + 1.6 * fall, -0.5, 0.6)
    var prop: Float = 0
    for k in 0..<12 {
      let (radial, hinge) = lobes[k]
      let a = 4 + 2 * k, swell = m.ripple * sin(Float(k) * .pi / 6 * 2 - m.phase)
      let drag = -0.85 * (radial.x * vx + radial.z * vz)
      var lift = flare + swell + drag
      var fold = curl + 0.8 * swell + 0.8 * drag
      let side = Q(angle: soft(-0.35 * spin, -0.2, 0.2), axis: up)
      for _ in 0..<6 {
        out[a] = out[0] * about(side * Q(angle: lift, axis: hinge), one, joints[a].pivot)
        out[a + 1] = out[a] * about(Q(angle: fold, axis: hinge), one, joints[a + 1].pivot)
        var gap = min(at(out[a + 1], radial * 0.735 + V(0, 0.183, 0)).y, at(out[a + 1], radial * 0.68 + V(0, 0.178, 0)).y)
        for s: Float in [-0.11, 0.11] {
          gap = min(gap, at(out[a], radial * 0.55 + hinge * s + V(0, 0.21, 0)).y,
            at(out[a + 1], radial * 0.64 + hinge * s + V(0, 0.185, 0)).y)
        }
        if gap > 0.008 { break }
        if lift > 1.5 {
          prop = max(prop, 0.008 - gap)
          break
        }
        lift += min(0.5, (0.012 - gap) * 2.6)
        fold += min(0.12, (0.012 - gap) * 0.7)
      }
    }
    if prop > 0 { for i in 0..<28 { out[i].columns.3.y += prop } }

    // Feet. One holds its mark while the other steps to where the body is.
    let aloft = max(smooth(now.height, 0.015, 0.09), smooth(abs(pitch), 0.6, 0.95))
    for s: Float in [1, -1] {
      let i = s > 0 ? 28 : 31
      let ankle = joints[i + 1].pivot, ball = joints[i + 2].pivot
      out[i] = out[0]
      let u = (tick + (s > 0 ? 0 : 8)) % 16
      var held = u
      for k in stride(from: u, through: 0, by: -1) where trace[k].height > 0.02 { held = max(0, k - 1) }
      let mark = trace[held]
      func print(_ t: Trace) -> V {
        t.spot - now.spot + V(m.place.x, 0, m.place.z) + Q(angle: t.yaw, axis: up).act(V(ankle.x, 0, ankle.z))
      }
      let from = print(mark), to = print(now)
      // Touched down late in the beat? Then the step starts late as well.
      let begin = Float(max(8, u - held))
      let step = smooth(Float(u), min(begin, 13), 15.5)
      let stepping = Float(u) > begin
      let ground = stepping ? from + (to - from) * step : from
      var angle = stepping ? mark.yaw + (now.yaw - mark.yaw) * step : mark.yaw
      angle = now.yaw + soft(angle - now.yaw, -0.45, 0.45)
      let raise = (stepping ? min(0.065, 0.55 * length(to - from)) * arc(Float(u), min(begin, 13), 16) : 0)
        + (s == m.near ? m.kick.x : m.kick.y)
      let toe = min(0.5, 4.5 * raise)
      // Too far behind and the ankle gives up its mark.
      var reach = ground - to
      let far = length(reach)
      if far > 0.22 { reach *= 0.22 / far }
      let sole = to + reach
      let flat = about(Q(angle: angle, axis: up) * Q(angle: 0.5 * toe, axis: right), one, ankle,
        V(sole.x - ankle.x, raise + 0.02 * toe, sole.z - ankle.z))
      let hang = out[0] * about(
        Q(angle: 0.55 * m.paddle * s + 0.22, axis: right), one, V(ankle.x, 0.15, 0),
        V(0, 0.045 - 0.08 * fall, 0))
      out[i + 1] = blend(flat, hang, aloft)
      let under = min(at(out[i + 1], V(ankle.x, 0.004, 0.13)).y, at(out[i + 1], V(ankle.x, 0.004, -0.13)).y)
      if under < 0 { out[i + 1].columns.3.y -= under }
      out[i + 2] = out[i + 1] * about(Q(angle: -0.6 * toe * (1 - aloft) + 0.25 * aloft, axis: right), one, ball)
    }

    // One face and one brow lie on the cap, the rest wait inside it. The game
    // slides the whole face sheet by rows for its own blinks, so start from
    // the row that ends up on the wanted one.
    let sunk = out[1] * about(still, V(repeating: 0.72), V(0, 0.50, 0))
    let want = m.face.rawValue
    let shown = ((want / 2 + slide) % 4) * 2 + want % 2
    for k in 0..<8 {
      let i = 34 + 2 * k
      out[i] = k == shown ? out[1] : sunk
      let lip = 0.020 * soft(m.lip, -1, 1)
      out[i + 1] = k == shown ? out[1] * about(still, one, .zero, V(0, lip, -0.23 * lip)) : sunk
    }
    for k in 0..<4 {
      let i = 50 + 2 * k
      let drop = -0.022 * soft(m.scowl, -1, 1)
      out[i] = k == m.brow.rawValue ? out[1] : sunk
      out[i + 1] = k == m.brow.rawValue ? out[1] * about(still, one, .zero, V(0, drop, -0.45 * drop)) : sunk
    }
    return out
  }

  private static func blend(_ a: M, _ b: M, _ w: Float) -> M {
    if w <= 0 { return a }
    if w >= 1 { return b }
    return M(a.columns.0 + (b.columns.0 - a.columns.0) * w, a.columns.1 + (b.columns.1 - a.columns.1) * w,
      a.columns.2 + (b.columns.2 - a.columns.2) * w, a.columns.3 + (b.columns.3 - a.columns.3) * w)
  }

  // Rows the game moves the face sheet up by this frame. Keep in step with
  // Encounter.expression and the Shroomish entry in SpeciesAppearance.
  private static func slide(_ event: Encounter, hero: Bool, _ species: Int32) -> Int {
    guard event.inBattle, let b = event.shot else {
      let blink = (event.tick + Int(species) * 13) % (160 + Int(species) % 53)
      return blink < 2 || blink == 6 ? 1 : blink < 6 ? 2 : 0
    }
    if hero == (b.side > 0) { return 0 }
    if b.impact >= 0 && (b.impact < 10 || b.knockout) { return 2 }
    return (0..<19).contains(b.impact) || b.pressure > 0.55 ? 1 : 0
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 306, joints.count == 58, joints[3].name == "Tuft", joints[4].name == "Hem0",
      joints[28].name == "LHip", joints[34].name == "Wince", joints[57].name == "FlatLine"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let proud = !hero && event.inBattle && event.finish?.won == false
    let arrival: Float? = !event.inBattle ? nil
      : hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
    let along = SIMD2<Float>(0.8, -0.6) * side

    func spring(_ c: Float) -> Float { sin(.pi * smooth(c, 13, 39)) }
    func pose(_ ago: Float) -> (Motion, Pose, Trace) {
      var stage = Pose(position: .zero, yaw: 0)
      var shot = event.inBattle ? event.shot : nil
      if ago > 0, let b = shot {
        if b.age < ago { shot = nil } else {
          shot?.age = b.age - ago
          if let c = b.contact { shot?.contact = c > ago ? c - ago : nil }
        }
      }
      shot?.apply(&stage, actor: side)
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let then = cheer > 0 ? max(0.01, cheer - ago) : 0
      let m = compose(hero, max(0, event.tick - Int(ago)), shot, stage, lane: lane, arrival: arrival.map { $0 - ago },
        arrivalEnd: hero ? 8 : 24, cheer: then, proud: proud)
      let scale = max(0.1, stage.scale)
      let height = max(0, m.air + stage.lift / scale * (1 - m.own)) + 0.28 * spring(then)
      return (m, stage, Trace(spot: lane + m.place, height: height, yaw: m.yaw))
    }
    let (m, stage, first) = pose(0)
    var trace = [first], old = m
    for k in 1...16 {
      let (past, _, mark) = pose(Float(k))
      if k == 4 { old = past }
      trace.append(mark)
    }
    var out = skin(joints, m, old, trace, max(0, event.tick), slide: slide(event, hero: hero, species))

    // Field.metal turns, tips and raises the whole actor afterwards.
    let tilt = stage.tilt
      + 0.12 * (sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52)) - spring(cheer))
    let undo = M(Q(angle: -tilt, axis: right) * Q(angle: -stage.yaw, axis: up))
    let raised = stage.lift / max(0.1, stage.scale) + 0.28 * spring(cheer)
    for i in out.indices {
      out[i].columns.3.y -= raised
      out[i] = undo * out[i]
    }
    return out
  }
}
