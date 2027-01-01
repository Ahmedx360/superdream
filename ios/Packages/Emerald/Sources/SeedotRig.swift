import simd

// National 273 is Emerald 298, on the 20 joint bind from skin273.mjs.
// Written in attack lane coordinates: +Z to the opponent, near is the flank
// that faces the camera. A Seedot is a hard nut under a loose cap, and its one
// great trick is to be an acorn. Feet in, cap down, not a twitch. Then an eye.
// The nut hardly deforms. The cap does the acting: it tips like a brow, jumps
// off its seat, screws round late and has to be put straight afterwards.
enum SeedotRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private enum Face: Int { case open = 0, half, shut }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // What a knocked nut does on its seat. Starts and ends at rest.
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
    var roll: Float = 0  // Somersault about the middle.
    var spin: Float = 0  // About its own long axis, whichever way that points.
    var sink: Float = 0  // Down between the feet, in world units.
    var squash: Float = 0
    var hat: Float = 0  // Cap off its seat, or pulled down over the eyes.
    var nod: Float = 0
    var tip: Float = 0
    var screw: Float = 0
    var stem = SIMD2<Float>(0, 0)  // Forward, sideways.
    var gaze = SIMD2<Float>(0, 0)  // Toward the camera, up.
    var smile: Float = 0  // Shut lids bowed up, or sagging.
    var kick = SIMD2<Float>(0, 0)  // Near foot, far foot, off the floor.
    var tap = SIMD2<Float>(0, 0)  // Toes up, heel down.
    var sit: Float = 0  // Feet out in front, soles showing.
    var tuck: Float = 0  // Feet inside. An acorn.
    var leap: Float = 0  // Feet leave with the nut, before it has any height.
    var paddle: Float = 0
    var limp: Float = 0
    var ride = false  // The stage keeps its own pitch and lift.
    var face = Face.open

    mutating func look(_ kind: Face, _ curve: Float = 0, when on: Bool) {
      guard on else { return }
      face = kind
      smile = curve
    }

    // The trick. d runs from Seedot to acorn.
    mutating func acorn(_ d: Float) {
      tuck += d
      sink += 0.118 * d
      hat -= 0.21 * d
      gaze *= 1 - d
    }

    // The cap comes off its seat, turns in the air and drops back on.
    mutating func pop(_ t: Float, _ w: Float) {
      let leap = arc(t, 0, 13)
      hat += (0.085 * leap + 0.022 * arc(t, 13, 20)) * w
      screw += near * 0.55 * smooth(t, 0, 12) * (1 - smooth(t, 26, 40)) * w
      tip += near * 0.07 * wobble(t - 11, 11, 30) * w
      squash += 0.035 * pulse(t, 11, 13, 14, 22) * w
    }

    // One stamp. The cap gets there last.
    mutating func stamp(_ t: Float, _ w: Float, far: Bool = false) {
      let lift = pulse(t, 0, 7, 9, 12), slam = pulse(t, 11, 13, 15, 27), s = far ? -near : near
      if far { kick.y += 0.085 * lift * w } else { kick.x += 0.085 * lift * w }
      bank -= s * (0.10 * lift - 0.05 * slam) * w
      sink += 0.022 * slam * w
      squash += 0.04 * slam * w
      hat += (0.05 * arc(t, 12, 22) - 0.012 * lift) * w
      tip -= s * 0.05 * wobble(t - 20, 10, 24) * w
    }

    // Nine seconds. It checks both ways, taps a toe, hears something and is an
    // acorn. Nobody there? One eye, then the feet, then it pretends nothing
    // happened and rocks on its heels.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float((tick + (near < 0 ? 263 : 0)) % 541)
      let hush = pulse(t, 216, 228, 348, 358)
      let breath = sin(Float(tick % 108) * (2 * .pi / 108)) * (1 - hush)
      squash -= 0.010 * breath * w
      hat += 0.005 * (1 + breath) * (1 - hush) * w
      stem.x += 0.03 * breath * w

      // Eyes first, nut second, cap third.
      let peekA = pulse(t, 24, 29, 62, 68), turnA = pulse(t, 38, 52, 66, 84)
      let peekB = pulse(t, 70, 76, 112, 118), turnB = pulse(t, 84, 100, 114, 134)
      gaze.x += (peekA - peekB) * w
      yaw += near * (0.26 * turnA - 0.30 * turnB) * w
      screw += near * (0.16 * pulse(t, 46, 62, 76, 94) - 0.18 * pulse(t, 94, 110, 124, 144) - 0.13 * turnA + 0.15 * turnB) * w
      tip += near * (0.05 * turnA - 0.06 * turnB) * w

      let wait = pulse(t, 146, 156, 200, 210)
      for at: Float in [158, 170, 182] { tap.x += pulse(t, at, at + 5, at + 6, at + 9) * w }
      // Settle over the far foot for all three taps. The brim follows four ticks late.
      let shift = 0.045 * wait
      bank += near * shift * w
      tip += near * (0.055 * pulse(t, 150, 160, 204, 210) - shift) * w
      gaze += SIMD2(-0.5, 0.5) * (wait * w)

      // Something moved.
      let start = pulse(t, 211, 214, 217, 224)
      hat += 0.055 * start * w
      air += 0.05 * arc(t, 211, 221) * w
      acorn(smooth(t, 218, 227) * (1 - smooth(t, 350, 355)) * w)
      squash += 0.05 * pulse(t, 225, 228, 229, 238) * w
      bank += 0.05 * wobble(t - 227, 13, 34) * w
      stem.y += 0.22 * wobble(t - 227, 9, 40) * w
      let peek = pulse(t, 292, 304, 342, 350)
      hat += 0.165 * peek * w
      tip -= near * 0.11 * peek * w
      nod -= 0.10 * peek * w
      gaze.x += (pulse(t, 306, 309, 318, 321) - pulse(t, 321, 324, 336, 340)) * w
      let hop = arc(t, 353, 369)
      air += 0.13 * hop * w
      pop(t - 353, w)
      sink += 0.035 * pulse(t, 367, 370, 372, 384) * w
      squash += (0.05 * pulse(t, 367, 370, 371, 382) - 0.05 * hop) * w

      let rock = pulse(t, 424, 446, 494, 520), lean = sin((t - 424) * 0.13) * rock
      pitch += 0.055 * lean * w
      nod -= (0.07 * rock + 0.05 * sin((t - 432) * 0.13) * rock) * w
      tap += SIMD2(repeating: 0.55 * max(0, -lean) * w)
      gaze.y += 0.8 * rock * w

      guard w > 0.6 else { return }
      look(.shut, when: t >= 220 && t < 352)
      look(.half, when: peek > 0.45 || (t >= 146 && t < 208))
      look(.shut, 1, when: t >= 376 && t < 408)
      for b: Float in [10, 69, 122, 140, 420, 470, 528] {
        look(.half, when: t >= b && t < b + 7)
        look(.shut, when: t >= b + 2 && t < b + 5)
      }
    }

    // Falls out of the ball like off a branch, lands on its point and only
    // then lets the feet out.
    mutating func arrive(_ t: Float, _ end: Float) {
      let nut = 1 - smooth(t, end * 0.35, end * 0.62), flat = pulse(t, -2, 1, 3, max(6, end * 0.5))
      acorn(nut)
      squash += 0.09 * flat
      bank += 0.10 * wobble(t, 12, 26)
      stem.y += 0.3 * wobble(t, 9, 26)
      hat += 0.05 * arc(t, 0, max(5, end * 0.35))
      pop(t - end * 0.45, 1)
      look(.shut, when: t < end * 0.5)
    }

    // Cap first. The nut is all forehead, so it winds the cap back like a
    // lid, bows and lets the feet do the rest. The dome lands exactly when
    // the damage does.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, delay = SeedotRig.delay(b, giving: true), h = b.impact - delay
      let land: Float = b.contact == nil ? -99 : h
      let runUp = max(4, (b.contact ?? 0) - land)
      let fire = b.contact.map { smooth($0, 0, runUp + 1) } ?? 0
      let live = w * (1 - smooth(fire, 0, 0.6))
      let glare = pulse(t, 6, 22, 40, 60) * live
      let coil = smooth(t, b.missed ? 40 : 92, b.missed ? 70 : 146) * live
      let throwIt = b.missed ? pulse(b.age, 74, 88, 98, 124) : 0
      let hold = coil * (1 - throwIt)
      let hit = pulse(land, 0, 2, 5, 14), back = arc(land, 3, 22), plop = pulse(land, 20, 23, 25, 37)
      let home = smooth(land, 3, 22)
      let flying = smooth(fire, 0, 0.5) * (1 - smooth(land, 1, 9))

      // Bide is the acorn trick with something very cross inside it.
      let bide = b.move == .bide ? pulse(t, 14, 26, 150, 168) * live : 0
      let whirl = b.move == .rapidSpin || b.move == .flail
      let wheel = b.move == .flameWheel || b.move == .bodySlam
      let flip = b.move == .headbutt || b.move == .doubleEdge || b.move == .facade

      let edge: Float = 0.80
      let short = lane.z > edge ? edge + 0.22 * tanh((lane.z - edge) / 0.22) : lane.z
      let wait = short * (1 - 0.25 * coil * (b.missed ? 0 : 1))
      let strike = wait + (SeedotRig.reach - wait) * fire
      if !b.missed { place.z += strike + (short - strike) * home - lane.z }
      place.x -= lane.x * (b.missed ? 0 : 1 - home)
      own = 1

      let cross = sin(b.age * 0.95) * (hold + bide * smooth(t, 40, 140))
      place.x += 0.005 * cross
      bank += 0.018 * cross
      acorn(bide)
      sink += 0.012 * glare + 0.075 * hold * (1 - bide)
      squash += 0.05 * hold - 0.06 * flying + 0.10 * hit + 0.08 * plop + 0.03 * wobble(land - 24, 10, 24)
      pitch += -0.05 * glare - 0.17 * hold + 0.92 * flying + 0.42 * throwIt - 0.30 * back - 0.08 * plop
      nod += 0.10 * glare + 0.13 * hold + 0.10 * throwIt + 0.06 * flying
      hat += -0.035 * hold - 0.035 * flying - 0.02 * hit + 0.06 * arc(land, 5, 22) + 0.03 * arc(b.age, 84, 104) * (b.missed ? 1 : 0)
      screw += near * (-0.75 * hold + 0.55 * smooth(land, 0, 4) * (1 - smooth(land, 44, 52)) - 0.75 * throwIt)
      air += 0.10 * sin(.pi * 0.74 * fire) * (1 - smooth(land, 0, 6)) + 0.30 * back + 0.07 * arc(b.age, 76, 98) * (b.missed ? 1 : 0)
      sink += 0.045 * plop
      if whirl { spin += near * (-0.5 * hold + 2 * .pi * fire) }
      if wheel { roll += 2 * .pi * fire }
      if flip { roll -= 2 * .pi * smooth(land, 4, 21) }

      // It lands with the cap askew and knocks it straight.
      let askew = pulse(land, 14, 22, 40, 45)
      tip += near * 0.13 * askew
      hat += 0.035 * arc(land, 40, 50)
      stem.x += -0.9 * hit + 0.35 * hold
      leap += flying
      paddle += (back + 0.5 * flying) * sin((b.contact ?? 0) * 0.9)

      look(.half, when: glare > 0.3)
      look(.open, when: hold > 0.3)
      look(.shut, when: bide > 0.5)
      look(.shut, when: fire > 0.45 && land < 12)
      look(.open, when: land >= 12)
      look(.half, when: land >= 24 && land < 46)
      look(.shut, when: throwIt > 0.4)
    }

    // Rollout. The stage already rolls its stone about the nut, so ride it
    // with everything pulled in and only climb out dizzy at the end.
    mutating func tumble(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let packed = smooth(1 - stage.scale, 0.04, 0.34)
      ride = true
      tuck += packed
      hat -= 0.21 * packed
      yaw += stage.yaw
      let h = b.impact, out = pulse(h, 25, 30, 33, 38)
      squash += 0.05 * out
      tip += near * 0.12 * out
      stem.y += 0.3 * wobble(h - 24, 8, 14)
      look(.shut, when: packed > 0.3)
      look(.half, when: h > 24)
    }

    // The stem is a barrel. Bow, brace the feet, one kick per shot.
    mutating func volley(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 8, 22))
      let load = pulse(t, 5, 22, 27, 36) * hold, aim = smooth(t, 27, 38) * hold
      let beat = (t + max(0, h)).truncatingRemainder(dividingBy: b.move == .bulletSeed ? 6 : 14)
      let shot = smooth(beat, 0, 1.6) * (1 - smooth(beat, 1.6, 6)) * smooth(t, 34, 38) * hold
      pitch += -0.18 * load + 0.62 * aim - 0.07 * shot
      nod += -0.06 * load + 0.16 * aim
      sink += 0.03 * load + 0.055 * aim
      squash += 0.04 * load + 0.045 * shot
      hat += 0.045 * load - 0.02 * aim + 0.03 * shot
      screw += near * (-0.7 * load + 0.09 * shot)
      stem.x -= 0.22 * shot
      place.z -= 0.014 * shot
      let done = pulse(h, 16, 22, 28, 37)
      stem.y += 0.25 * wobble(h - 14, 8, 24)
      look(.shut, when: load > 0.4)
      look(.open, when: aim > 0.4)
      look(.half, when: aim > 0.4 && shot > 0.35)
      look(.shut, 1, when: done > 0.4)
    }

    // Plants itself and drinks. Every gulp ratchets the cap a notch.
    mutating func drink(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact, slow = b.move == .absorb
      let last: Float = slow ? 24 : 16
      let hold = w * (1 - smooth(h, last, last + 18))
      let seat = smooth(t, 14, 34) * hold
      let pull = max(slow ? b.siphon : pulse(h, 0, 6, 16, 28), 0.35 * pulse(t, 40, 70, 210, 250) * hold)
      let time = t + max(0, h)
      let gulp = pow(0.5 + 0.5 * sin(time * 0.21), 2) * pull
      let rise = pow(0.5 + 0.5 * sin(time * 0.21 - 1.2), 2) * pull
      let top = pow(0.5 + 0.5 * sin(time * 0.21 - 2.1), 2) * pull
      let full = slow ? pulse(h, 34, 56, 92, 122) : pulse(h, 18, 24, 29, 37)
      sit += seat
      sink += 0.105 * seat
      pitch += -0.06 * seat + 0.05 * gulp - 0.05 * full
      squash += 0.05 * gulp - 0.045 * rise
      hat += 0.045 * rise + 0.03 * full
      screw += near * (0.30 * rise - 0.10 * gulp)
      nod += -0.10 * seat - 0.05 * full
      stem.x += 0.30 * top
      tap += SIMD2(0.35 * gulp, 0.35 * rise)
      bank += near * 0.05 * sin(time * 0.16) * full
      look(.half, when: seat > 0.4)
      look(.shut, -0.5, when: pull > 0.3 && gulp > 0.4)
      look(.shut, 1, when: full > 0.4)
    }

    // Face to the sun, then stem to the target. The feet skid.
    mutating func beam(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 12, 28))
      let gather = pulse(t, 6, 48, 74, 92) * hold
      let fire = smooth(t, 88, 97) * hold * (1 - smooth(h, 6, 16))
      let shudder = sin((t + max(0, h)) * 1.15) * fire
      pitch += -0.26 * gather + 0.58 * fire + 0.012 * shudder
      nod += -0.17 * gather + 0.12 * fire
      sink += -0.012 * gather + 0.07 * fire
      hat += 0.030 * gather + (0.018 + 0.010 * shudder) * fire
      screw += near * (0.5 * gather + 0.05 * shudder)
      bank += near * 0.05 * sin(t * 0.09) * gather
      stem.x += -0.12 * fire + 0.06 * shudder
      place.z += -0.05 * fire + 0.004 * shudder
      squash += 0.05 * fire - 0.03 * gather
      let spent = pulse(h, 14, 20, 28, 37)
      sink += 0.03 * spent
      tip += near * 0.08 * spent
      look(.shut, 0.8, when: gather > 0.35)
      look(.open, when: fire > 0.4)
      look(.half, when: spent > 0.4)
    }

    // Protect, Harden and the rest of the shelf: be an acorn, on purpose.
    mutating func shell(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let gulp = pulse(t, 6, 16, 19, 25) * w, down = smooth(t, 21, 29) * (1 - smooth(t, end - 48, end - 41)) * w
      let clench = pulse(t, 44, 56, 60, 72) + pulse(t, 78, 90, 94, 108)
      hat += 0.04 * gulp
      nod -= 0.08 * gulp
      sink -= 0.015 * gulp
      acorn(down)
      squash += (0.06 * pulse(t, 27, 30, 32, 42) + 0.045 * clench) * w
      screw += near * 0.38 * clench * down
      bank += (0.06 * wobble(t - 29, 12, 34) + 0.012 * sin(t * 1.1) * clench) * w
      stem.y += 0.25 * wobble(t - 29, 9, 36) * w
      air += 0.10 * arc(t, end - 46, end - 30) * w
      pop(t - end + 46, w)
      sink += 0.03 * pulse(t, end - 32, end - 29, end - 27, end - 16) * w
      look(.half, when: gulp > 0.4)
      look(.shut, when: down > 0.35)
      look(.open, when: t > end - 45)
    }

    // Hangs its head, sits down and saws wood.
    mutating func sleep(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let yawn = pulse(t, 8, 28, 40, 54) * w, doze = pulse(t, 48, 74, end - 44, end - 32) * w
      let snore = sin((t - 52) * 0.095) * doze, start = pulse(t, end - 40, end - 35, end - 30, end - 14) * w
      pitch += -0.16 * yawn + 0.13 * doze + 0.02 * snore
      nod += -0.10 * yawn + 0.14 * doze - 0.03 * snore
      bank += near * (0.09 * doze + 0.02 * snore)
      sit += doze
      sink += -0.012 * yawn + 0.105 * doze
      squash += -0.03 * yawn - 0.025 * snore
      hat += 0.03 * yawn + 0.022 * (snore + doze) + 0.05 * start
      stem += SIMD2(0.30 * doze, near * 0.12 * snore)
      air += 0.05 * arc(t, end - 38, end - 27) * w
      look(.half, when: yawn > 0.2)
      look(.shut, -0.9, when: yawn > 0.7 || doze > 0.35)
      look(.open, when: start > 0.3)
    }

    // Growl, Leer, Taunt. A very small stare from under a very low brim.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let t = b.age, show = pulse(t, 14, 36, 150, 186) * w
      nod += 0.13 * show
      pitch += 0.05 * show
      if b.move == .leer {
        let creep = pulse(t, 56, 96, 140, 176) * w
        pitch += 0.17 * creep
        sink += 0.05 * creep
        hat -= 0.020 * creep
        screw += near * 0.10 * sin(t * 0.12) * creep
      } else {
        for (i, at) in [Float(46), 70, 94, 118].enumerated() { stamp(t - at, w, far: i % 2 == 1) }
        place.z += 0.02 * show
      }
      look(.open, when: show > 0.25)
      look(.half, when: b.move == .leer ? t > 100 && t < 152 : show > 0.25 && t < 44)
    }

    // Weather, charm, courage. Cap back, face up, swaying foot to foot.
    mutating func bask(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let crouch = pulse(t, 6, 24, 30, 42) * w, open = pulse(t, 38, 60, end - 60, end - 32) * w
      let beat = (t - 40) * 0.105, sway = sin(beat) * open
      sink += 0.06 * crouch - 0.012 * open
      squash += 0.05 * crouch - 0.025 * open
      pitch -= 0.13 * open
      nod += 0.08 * crouch - 0.16 * open
      hat += 0.016 * open
      bank += near * 0.10 * sway
      tip += near * 0.08 * sin(beat - 0.8) * open
      place.x += near * -0.03 * sway
      stem.y += near * -0.20 * sin(beat - 1.4) * open
      kick += SIMD2(0.05 * max(0, -sway), 0.05 * max(0, sway))
      if [.attract, .swordsDance, .dragonDance, .howl].contains(b.move) {
        spin += near * 2 * .pi * smooth(t, 74, 108) * w
        air += 0.12 * arc(t, 76, 104) * w
        pop(t - 82, w)
      }
      if b.move == .flash { pop(t - 96, w) }
      look(.half, when: crouch > 0.4)
      look(.shut, 1, when: open > 0.45)
    }

    // Powders and jinxes: shakes them out from under the cap.
    mutating func dust(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let hold = pulse(t, 10, 28, end - 90, end - 60) * w
      let shake = sin(t * 0.62) * hold
      pitch += 0.20 * hold
      nod += 0.10 * hold
      hat += (0.030 + 0.018 * sin(t * 1.24)) * hold
      screw += 0.24 * shake
      bank += 0.035 * sin(t * 0.62 - 0.7) * hold
      sink += 0.035 * hold
      stem.y += 0.35 * sin(t * 0.62 - 1.2) * hold
      look(.half, when: hold > 0.3)
      look(.shut, 1, when: pulse(t, end - 74, end - 68, end - 34, end - 26) > 0.5)
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      if b.missed {
        yaw += 0.5 * stage.yaw
        let smug = pulse(t, 100, 110, 126, 143)
        sink += 0.055 * pulse(t, 34, 45, 47, 54)
        squash += 0.05 * pulse(t, 94, 97, 99, 110)
        tuck += pulse(t, 54, 64, 80, 91)
        pop(t - 88, 1)
        tip += near * 0.06 * smug
        gaze.x += 0.9 * smug
        look(.open, when: t > 36 && t < 100)
        look(.half, when: smug > 0.35)
        return
      }
      let h = b.impact - SeedotRig.delay(b, giving: false)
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
      // Half way to being an acorn already.
      sink += 0.045 * brace + 0.025 * strain + 0.04 * plop
      hat += -0.040 * brace - 0.02 * strain
      nod += 0.08 * brace - 0.10 * reel
      pitch += -0.05 * brace - 0.07 * strain
      squash += 0.03 * brace + 0.03 * strain + 0.10 * hit + 0.07 * plop
      if hurts {
        // The blow knocks the cap up and round, the landing knocks it down.
        hat += 0.085 * arc(h, 1, 20)
        screw += near * 1.5 * smooth(h, 1, 14) * (1 - smooth(h, 24, 37))
        tip -= near * 0.13 * pulse(h, 8, 18, 27, 33)
        stem.x += 0.7 * reel - 0.6 * hit
        stem.y += 0.3 * wobble(h - 22, 8, 16)
        paddle += reel * sin(h * 0.9)
      }
      yaw += near * 0.13 * reel
      tip += 0.04 * shudder
      place.x += 0.008 * shudder
      look(.half, when: brace > 0.5 || strain > 0.3)
      look(.shut, when: hurts && h >= 0 && h < 19)
      look(.half, when: hurts && h >= 19 && h < 37)
      if b.knockout { faint(b.impact) }
    }

    // Two steps of trying, and then gravity remembers what it is. Over on its
    // side, rolling on the brim until the roll runs out.
    mutating func faint(_ k: Float) {
      let give = smooth(k, 10, 18), fall = smooth(k, 21, 35) * smooth(k, 21, 35)
      let totter = pulse(k, 9, 13, 19, 28), thud = pulse(k, 33, 35, 36, 45)
      let rolling = smooth(k, 34, 48) + 0.32 * wobble(k - 46, 22, 34)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      own = max(own, give)
      to(&air, 0.05 * arc(k, 35, 42), give)
      to(&pitch, 0.07 * totter, give)
      to(&bank, near * (0.17 * sin((k - 9) * 0.55) * totter * (1 - fall) + 1.52 * fall), give)
      to(&yaw, near * 0.62 * fall, give)
      to(&spin, near * 0.42 * rolling, give)
      to(&roll, 0, give)
      to(&squash, 0.05 * thud, give)
      to(&sink, 0.02 * totter * (1 - fall), give)
      to(&nod, 0.10 * fall, give)
      to(&tip, near * 0.05 * fall, give)
      to(&hat, 0.05 * arc(k, 34, 42) - 0.012 * fall, give)
      to(&screw, near * 0.5 * smooth(k, 34, 44), give)
      to(&tuck, 0, give)
      to(&sit, 0, give)
      paddle *= 1 - give
      kick *= 1 - give
      stem = SIMD2(0, near * (0.45 * thud - 0.12 * fall))
      limp = fall
      look(.shut, when: k < 9 || k > 24)
      look(.half, when: k >= 9 && k <= 24)
      if k > 24 { smile = -0.9 * smooth(k, 34, 44) }
    }

    // Hop, spin with the cap going the other way, then a small tap dance.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let size: Float = staged ? 0.25 : 1
      let hopA = arc(t, 10, 30), hopB = arc(t, 42, 64), joy = pulse(t, 6, 16, 132, 150)
      let flat = pulse(t, 29, 32, 33, 42) + pulse(t, 63, 66, 67, 78)
      let ready = pulse(t, 0, 6, 8, 12) + pulse(t, 36, 40, 42, 45)
      air += 0.22 * size * hopA + 0.28 * hopB
      spin += near * 2 * .pi * smooth(t, 42, 65)
      sink += 0.05 * ready + 0.04 * flat
      squash += 0.05 * ready - 0.05 * (hopA + hopB) + 0.06 * flat
      paddle += (hopA + hopB) * sin(t * 0.8)
      pop(t - 20, 1)
      pop(t - 56, 1)
      for (i, at) in [Float(80), 92, 104, 116].enumerated() { stamp(t - at, 0.8, far: i % 2 == 1) }
      nod -= 0.09 * joy
      look(.shut, 1, when: joy > 0.3)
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

  // Where the nut is when the dome of the bowed cap meets the opponent.
  private static let reach: Float = 1.55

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
        if b.move == .rollout { m.own = 0 }
        switch b.move {
        case .absorb, .megaDrain, .gigaDrain: m.drink(b, w)
        case .rollout: m.tumble(b, stage, w)
        case .solarBeam, .hyperBeam, .overheat, .flamethrower, .iceBeam, .hydroPump, .frenzyPlant, .hydroCannon,
          .blastBurn: m.beam(b, w)
        case .toxic, .sandAttack, .stringShot, .supersonic, .confuseRay, .hypnosis, .thunderWave: m.dust(b, w)
        case .protect, .harden, .defenseCurl, .block, .substitute, .reflect, .lightScreen, .cosmicPower: m.shell(b, w)
        case .rest, .yawn, .amnesia, .recover, .calmMind, .meditate: m.sleep(b, w)
        case .growl, .leer, .roar, .screech, .taunt, .bulkUp, .focusEnergy, .curse: m.menace(b, w)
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
      // The other side won. Brim down, very pleased.
      let p = shot.map { smooth($0.impact, 67, 87) } ?? 1
      m.nod += 0.05 * p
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

  private struct Trace {
    var spot = V.zero  // In the lane, on the floor.
    var height: Float = 0
    var yaw: Float = 0
  }

  private static func skin(
    _ joints: [RescueJoint], _ m: Motion, _ old: Motion, _ trace: [Trace], _ tick: Int
  ) -> [M] {
    let now = trace[0], was = trace[4]
    let one = V(repeating: 1), still = Q(angle: 0, axis: up)
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let heading = Q(angle: m.yaw, axis: up)

    // Speed over the last four frames, in the body's own axes.
    let run = heading.inverse.act(now.spot - was.spot)
    let vx = soft(run.x, -0.3, 0.3), vz = soft(run.z, -0.3, 0.3)
    let fall = soft(was.height - now.height, -0.22, 0.22)
    let whirl = soft(m.yaw + m.spin - old.yaw - old.spin, -0.7, 0.7)
    let tumble = soft(m.roll - old.roll, -0.8, 0.8)
    let afoot = smooth(length(run), 0.012, 0.06) * (1 - smooth(now.height, 0.01, 0.05))
    let beat = Float(tick % 16) * (2 * .pi / 16)
    let tuck = min(1, max(0, m.tuck)), sit = min(1, max(0, m.sit)) * (1 - tuck)

    // A nut gives very little.
    let squash = soft(m.squash, -0.10, 0.16), high = 1 - squash, wide = 1 / sqrt(high)
    let pitch = m.pitch + 0.09 * afoot
    let lean = heading * Q(angle: m.bank + 0.10 * afoot * cos(beat), axis: forward) * Q(angle: pitch, axis: right)
    let over = max(smooth(abs(pitch), 0.5, 0.9), smooth(abs(m.bank), 0.3, 1.2))
    // Small leans turn over the ankles, big ones about the middle.
    let pivot = V(0, 0.10 + 0.42 * over, 0)
    let sink = soft(m.sink, -0.02, 0.150)
    out[0] = about(lean, V(wide, high, wide), pivot,
      V(m.place.x, now.height - sink + 0.010 * afoot * abs(sin(beat)), m.place.z))
      * about(Q(angle: m.roll, axis: right), one, V(0, 0.56, 0))
      * about(Q(angle: m.spin, axis: up), one, .zero)

    // The cap rides loose. It is late to turn, late to stop and late to land.
    let hat = soft(m.hat + 0.55 * max(0, fall) - 0.20 * max(0, -fall), -0.16, 0.10)
    let nod = soft(m.nod - 0.20 * vz, -0.24, 0.24), tip = soft(m.tip - 0.16 * vx, -0.22, 0.22)
    let turned = m.screw - 0.55 * whirl, snug = 1 + 0.045 * smooth(-hat, 0.08, 0.14)
    out[2] = out[0] * about(
      Q(angle: tip, axis: forward) * Q(angle: nod, axis: right) * Q(angle: turned, axis: up),
      V(snug, 1, snug), V(0, 0.63, 0), V(0, hat, 0))
    // Pulled right down, the rim keeps its place and the dome settles into it.
    out[3] = out[2] * about(still, V(1, 1 + 0.35 * fall - 0.25 * squash, 1), V(0, 0.84, 0))
    // Wood, but green. Each length follows the one below.
    let whip = SIMD2(m.stem.x - 0.9 * vz - 0.5 * tumble, m.stem.y - 0.9 * vx)
    let bend = Q(angle: soft(whip.x, -0.8, 0.8) / 3, axis: right) * Q(angle: soft(whip.y, -0.8, 0.8) / 3, axis: forward)
    let stretch = V(1 - 0.2 * fall, 1 + 0.4 * fall, 1 - 0.2 * fall)
    out[4] = out[3] * about(bend, stretch, joints[4].pivot)
    out[5] = out[4] * about(bend, one, joints[5].pivot)
    out[6] = out[5] * about(bend, one, joints[6].pivot)

    // The floor carries whatever is lowest. Feet are not part of this.
    let low = min(joints.surface.low(out, 0...0), joints.surface.low(out, 2...6))
    let rise = max(0, 0.004 - low)
    for i in 0..<7 { out[i].columns.3.y += rise }
    // The soft point underneath is all that has to give when it sits.
    let root = joints[1].pivot
    let base = at(out[0], root).y
    let nib = joints.surface.tip(1, toward: -up, or: root)
    let point = at(out[0], nib).y
    let press = point < 0.004 && base > 0.03 ? max(0.1, (base - 0.004) / (base - point)) : 1
    out[1] = out[0] * about(still, V(1, press, 1), root)

    // Feet. One holds its mark while the other steps to where the body is.
    let aloft = max(smooth(now.height, 0.015, 0.09), smooth(abs(pitch + m.roll), 0.75, 1.1), smooth(abs(m.bank), 0.22, 0.55), smooth(m.leap, 0, 0.12))
    for s: Float in [1, -1] {
      let i = s > 0 ? 7 : 9
      let ankle = joints[i].pivot, ball = joints[i + 1].pivot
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
      let toe = min(0.5, 4.5 * raise), tap = s == m.near ? m.tap.x : m.tap.y
      var reach = ground - to
      let far = length(reach)
      if far > 0.20 { reach *= 0.20 / far }
      let sole = to + reach
      // Sitting swings the feet out in front with the toes up.
      let splay = Q(angle: angle + s * 0.22 * sit, axis: up)
      let out1 = splay.act(V(s * 0.03, 0, 0.17)) * sit
      let flat = about(splay * Q(angle: 0.5 * toe - 0.85 * sit - 0.12 * tap, axis: right), one, ankle,
        V(sole.x - ankle.x, raise + 0.02 * toe, sole.z - ankle.z) + out1)
      let hang = out[0] * about(
        Q(angle: 0.6 * m.paddle * s + 0.25 * (1 - m.limp) - 0.35 * m.limp, axis: right), one, V(ankle.x, 0.16, 0),
        V(-s * 0.012, 0.030 - 0.06 * fall, 0))
      let inside = out[0] * about(still, V(repeating: 0.5), ankle, V(-s * 0.115, 0.13, 0))
      out[i] = blend(blend(flat, hang, aloft), inside, tuck)
      out[i + 1] = out[i] * about(
        Q(angle: (-0.6 * toe * (1 - aloft) - 0.38 * tap + 0.22 * aloft + 0.10 * sit) * (1 - tuck), axis: right), one, ball)
      // Measured on the sole itself, heel to toe.
      let under = joints.surface.low(out, i...(i + 1))
      let settled = (1 - aloft) * (1 - tuck) * (raise > 0.001 ? 0 : 1)
      if under < 0 || settled > 0 {
        let shift = under < 0 ? -under : -under * settled
        out[i].columns.3.y += shift
        out[i + 1].columns.3.y += shift
      }
    }

    // One cell of the eye sheet lies on the nut, the others wait inside it.
    let sunk = out[0] * about(still, V(repeating: 0.7), V(0, 0.55, 0))
    for k in 0..<3 {
      let i = 11 + 2 * k, on = k == m.face.rawValue
      let bow = 0.038 * soft(m.smile, -1, 1)
      out[i] = on ? out[0] : sunk
      out[i + 1] = on ? out[0] * about(still, one, .zero, V(0, bow, 0.10 * bow)) : sunk
    }
    // Pupils slide round the nut, so they never leave its surface.
    let glance = Q(angle: 0.115 * m.near * soft(m.gaze.x, -1, 1), axis: up)
    let raised = 0.022 * soft(m.gaze.y, -1, 1)
    let narrow = m.face == .half ? Float(0.80) : 1
    let pupil = m.face == .shut ? sunk
      : out[0] * about(glance, V(1.001, narrow, 1.001), V(0, 0.53, 0), V(0, raised, 0))
    out[17] = pupil
    out[18] = pupil
    // The ring under the brim turns with the cap. Tucked a hair inside the
    // nut, so no light shows between two circles of straight edges.
    out[19] = out[0] * about(Q(angle: turned, axis: up), V(0.984, 1, 0.984), .zero, V(0, -0.004, 0))
    return out
  }

  private static func blend(_ a: M, _ b: M, _ w: Float) -> M {
    if w <= 0 { return a }
    if w >= 1 { return b }
    return M(a.columns.0 + (b.columns.0 - a.columns.0) * w, a.columns.1 + (b.columns.1 - a.columns.1) * w,
      a.columns.2 + (b.columns.2 - a.columns.2) * w, a.columns.3 + (b.columns.3 - a.columns.3) * w)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 298, joints.count == 20, joints[2].name == "Cap", joints[6].name == "Stem3",
      joints[7].name == "LFoot", joints[11].name == "Open", joints[19].name == "Seat"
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
      let height = max(0, m.air + (m.ride ? 0 : stage.lift / scale * (1 - m.own))) + 0.28 * spring(then)
      return (m, stage, Trace(spot: lane + m.place, height: height, yaw: m.yaw))
    }
    let (m, stage, first) = pose(0)
    var trace = [first], old = m
    for k in 1...16 {
      let (past, _, mark) = pose(Float(k))
      if k == 4 { old = past }
      trace.append(mark)
    }
    var out = skin(joints, m, old, trace, max(0, event.tick))

    // Field.metal turns, tips and raises the whole actor afterwards.
    let tilt = (m.ride ? 0 : stage.tilt)
      + 0.12 * (sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52)) - spring(cheer))
    let undo = M(Q(angle: -tilt, axis: right) * Q(angle: -stage.yaw, axis: up))
    let raised = (m.ride ? 0 : stage.lift) / max(0.1, stage.scale) + 0.28 * spring(cheer)
    for i in out.indices {
      out[i].columns.3.y -= raised
      out[i] = undo * out[i]
    }
    return out
  }
}
