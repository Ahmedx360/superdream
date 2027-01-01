import simd

// National 363 is Emerald 341. It is a ball, so it moves like one: any travel
// along the ground turns the body by exactly that arc, a hard hit leaves it
// rocking until the wobble dies, and nothing walks. Fins reach for their marks
// on the floor while the ball is upright and hang from it once it rolls over.
// Eyes and mouth are patches of skin. One pair of eyes is out at a time, the
// rest wait inside. ios/Tools/skin363.mjs builds all of it.
enum SphealRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)
  private static let radius: Float = 0.756

  private enum Eyes: Int { case open, focus, shut, happy, wince }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // What a ball does after it has been pushed. Starts at rest, ends at rest.
  private static func wobble(_ t: Float, _ period: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    return sin(2 * .pi * t / period) * (1 - t / life) * (1 - t / life)
  }

  private struct Motion {
    // Sign of the flank that faces the camera's side of the lane.
    let near: Float
    var place = V.zero  // Travel over the floor, in the lane's own frame.
    var air: Float = 0
    var owns = false  // Height replaces the stage's lift instead of adding.
    var grip: Float = 1  // How much of any travel turns the ball.
    var yaw: Float = 0
    var pitch: Float = 0  // Positive puts the nose down.
    var bank: Float = 0
    var squash: Float = 0
    var swell: Float = 0
    var gut: Float = 0  // Belly pushed out.
    var perk: Float = 0  // Ears up and forward.
    var flick: Float = 0  // Near ear only.
    var snout: Float = 0  // Muzzle lifted.
    var puff: Float = 0  // Cheeks full.
    var gape: Float = 0
    var tuck: Float = 0  // Tail folded forward over the back.
    var wag: Float = 0
    var splay: Float = 0
    var tense: Float = 0  // Fins free of the floor.
    var lift = SIMD2<Float>(0, 0)  // Left, right.
    var sweep = SIMD2<Float>(0, 0)
    var curl = SIMD2<Float>(0, 0)
    var free = SIMD2<Float>(0, 0)
    var limp: Float = 0
    var eyes = Eyes.open
    var wink = false

    mutating func fin(_ side: Float, _ w: Float, lift l: Float, sweep s: Float = 0, curl c: Float = 0) {
      let i = side > 0 ? 0 : 1
      free[i] = max(free[i], min(1, abs(w)))
      lift[i] += l * w
      sweep[i] += s * w
      curl[i] += c * w
    }

    mutating func fins(_ w: Float, lift l: Float, sweep s: Float = 0, curl c: Float = 0) {
      fin(1, w, lift: l, sweep: s, curl: c)
      fin(-1, w, lift: l, sweep: s, curl: c)
    }

    mutating func look(_ kind: Eyes, when on: Bool) { if on { eyes = kind } }

    // Quick hands: two beats up, one slap down on the turf.
    mutating func clap(_ t: Float, _ w: Float) {
      let a = pulse(t, 0, 4, 5, 8)
      let slap = pulse(t, 7, 9, 10, 15)
      fins(a * w, lift: 0.78, sweep: 0.10, curl: 0.35)
      squash += (0.045 * slap - 0.02 * a) * w
      air += 0.035 * arc(t, 9, 15) * w
      tuck += 0.10 * slap * w
    }

    // Eight seconds. It breathes, has a look round by rolling its whole self,
    // applauds nothing in particular, then leans back too far and has to
    // paddle at the air until it comes home again.
    mutating func idle(_ tick: Int, _ w: Float) {
      let t = Float((tick + (near < 0 ? 233 : 0)) % 487)
      let breath = sin(Float(tick % 141) * (2 * .pi / 141))
      let peerA = pulse(t, 22, 37, 74, 92), peerB = pulse(t, 84, 99, 128, 146)
      let sniff = pulse(t, 44, 47, 48, 52) + pulse(t, 53, 56, 57, 61) + pulse(t, 105, 108, 109, 114)
      let applause: [Float] = [168, 183, 198]
      let glad = pulse(t, 162, 170, 214, 224)
      let gather = pulse(t, 238, 250, 254, 264)
      let back = pulse(t, 255, 284, 307, 325)
      let panic = pulse(t, 286, 292, 306, 316)
      let paddle = panic * sin(t * 0.72)
      let sway = wobble(t - 318, 41, 118)
      let shake = pulse(t, 409, 415, 427, 438) * sin((t - 409) * 0.78)
      let yawn = pulse(t, 446, 456, 467, 478)

      squash += w * (0.014 * breath + 0.045 * gather - 0.03 * yawn)
      gut += w * (0.35 * breath + 0.6 * gather)
      place.x += w * near * (0.075 * peerA - 0.060 * peerB)
      yaw += w * near * (0.26 * peerA - 0.30 * peerB + 0.10 * shake)
      pitch += w * (0.05 * peerB)
      place.z += w * (0.05 * gather - 0.34 * back + 0.115 * sway)
      bank += w * near * (0.05 * shake + 0.07 * paddle)
      snout += w * (0.10 * sniff + 0.18 * yawn + 0.05 * back)
      puff += w * (0.25 * sniff)
      perk += w * (0.35 * peerA + 0.45 * peerB + 0.5 * glad - 0.4 * gather + 0.6 * back + 0.5 * shake)
      flick += w * (pulse(t, 62, 65, 66, 71) + 0.7 * pulse(t, 390, 393, 394, 400))
      wag += w * near * (0.22 * peerA - 0.20 * peerB + 0.35 * glad * sin(t * 0.52) - 0.3 * shake)
      tuck += w * (0.05 * breath + 0.30 * back)
      splay += w * (0.05 * breath + 0.3 * glad + 0.35 * back)
      for at in applause { clap(t - at, w) }
      fin(1, w * panic, lift: 0.55 + 0.42 * paddle, sweep: 0.35 * paddle, curl: -0.2 * paddle)
      fin(-1, w * panic, lift: 0.55 - 0.42 * paddle, sweep: -0.35 * paddle, curl: 0.2 * paddle)
      gape += w * (0.55 * glad + 0.75 * panic + 0.9 * yawn)
      guard w > 0.6 else { return }
      look(.happy, when: glad > 0.5 || yawn > 0.4)
      look(.wince, when: shake != 0 && t > 411 && t < 434)
      for b: Float in [8, 79, 150, 156, 232, 352, 398] { look(.shut, when: t >= b && t < b + 5) }
    }

    // A long cartridge script holds the loaded pose. Roll it from side to
    // side a little, never far enough to move the mouth off its line.
    mutating func wait(_ tick: Int, _ w: Float, casting: Bool) {
      let t = Float((tick + (near < 0 ? 61 : 0)) % 137)
      let lean = pulse(t, 5, 28, 36, 62) - pulse(t, 68, 94, 102, 130)
      let puffing = pulse(t, 40, 52, 56, 72)
      squash += 0.02 * puffing * w
      wag += 0.20 * lean * w
      flick += pulse(t, 84, 87, 88, 94) * w
      splay += 0.2 * puffing * w
      if !casting {
        place.x += 0.055 * lean * w
        perk += 0.3 * puffing * w
      }
    }

    // Out of the ball: it drops, flattens, bounces once and says hello.
    mutating func arrive(_ t: Float, _ end: Float) {
      let fall = 1 - smooth(t, -22, -3)
      let flat = pulse(t, -4, 0, 2, max(5, end * 0.45))
      let hop = arc(t, 3, max(8, end * 0.8))
      squash += 0.24 * flat - 0.10 * hop
      air += 0.16 * hop
      pitch -= 2.1 * fall
      gut += 1.2 * flat
      tuck += 0.7 * fall + 0.3 * flat
      fins(max(fall, hop), lift: 0.80, sweep: 0.1, curl: 0.3)
      perk += hop - flat
      gape += 0.9 * hop
      look(.shut, when: fall > 0.05)
      look(.happy, when: t >= 0)
    }

    // Rock back on the tail, let go, and roll the whole weight in forehead
    // first. The rebound turns it once over backwards before it lands.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let light = b.move == .headbutt || b.move == .rockSmash || b.move == .facade || b.move == .quickAttack
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 6))
      let nod = pulse(t, 8, 24, 27, 42) * hold
      let cock = smooth(t, 30, 76)
      let strain = pulse(t, 66, 90, 230, 262) * hold
      // A miss gets no contact. It lets go anyway and rolls to a stop short.
      let go = b.missed ? pulse(t, 104, 134, 150, 190) : 0
      let fire = smooth(b.contact ?? 0, 0, near > 0 ? 7 : 6)
      let hit = pulse(h, 0, 2, 5, 12)
      let back = arc(h, 6, 26), land = pulse(h, 24, 27, 28, 37)
      let settle = wobble(h - 27, 22, 34)
      let along = (0.06 * nod - (light ? 0.24 : 0.32) * cock * (1 - go) + 0.55 * go) * w
      let home = smooth(h, 6, 27)
      let reach = along + (0.86 - along) * fire
      place.z += reach * (1 - home) - lane.z + 0.07 * settle + 0.012 * strain * sin(t * 0.55)
      place.x -= lane.x * (b.missed ? 0 : 1)
      // The ground cannot supply all of this turn. The rest is in the air.
      pitch += (light ? 0.10 : -0.25) * fire * (1 - home)
      pitch -= 2 * .pi * smooth(h, 7, 25) * (light ? 0 : 1) * smooth(fire, 0.5, 1)
      air += (light ? 0.17 : 0.36) * back
      squash += 0.05 * nod + 0.05 * cock * hold * (1 - go) + 0.22 * hit - 0.07 * back + 0.15 * land
      gut += 0.9 * hit + 0.9 * land - 0.6 * back
      yaw += near * (0.16 * cock * (1 - go) * hold + 0.10 * back)
      tuck += 0.30 * cock * hold + 0.5 * fire * (1 - home) + 0.6 * back
      wag += near * 0.35 * strain * sin(t * 0.55)
      splay += 0.4 * hit + 0.3 * land
      perk += -0.5 * cock * hold - 0.9 * fire * (1 - home) + 0.6 * land
      fins(cock * hold, lift: 0.55 + 0.10 * strain * sin(t * 0.55), sweep: -0.30, curl: 0.25)
      fins(hit, lift: 0.40, sweep: 0.55)
      fins(back, lift: 0.75, sweep: -0.2, curl: 0.3)
      gape += 0.7 * back
      look(.focus, when: hold > 0.3 && t > 26)
      look(.wince, when: h >= 0 && h < 10)
      look(.happy, when: h >= 27 && h < 60)
    }

    // The move it was born for. A run on the spot like a wheel on ice, then
    // the wheel bites. Fins and tail stay folded the whole way.
    mutating func roll(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge
      let h = b.missed ? min(37, max(0, (t - 65) * 1.23)) : b.impact
      let brace = pulse(t, 2, 16, 20, 34) * w * (1 - smooth(h, 0, 5))
      let ball = max(min(1, (1 - stage.scale) / 0.46), smooth(t, 20, 36) * w) * (1 - smooth(h, 13, 27))
      let u = max(0, t - 24)
      let speed = min(u * u / 110, u - 27.5 * smooth(u, 0, 55)) * 0.20
      let open = smooth(h, 9, 27)
      let toss = arc(h, 8, 27), crack = b.missed ? 0 : pulse(h, 6, 8, 10, 15), plant = pulse(h, 25, 28, 29, 37)
      grip = 1 - smooth(t, 18, 30)
      // Finish on a whole number of turns, face up.
      let turns = 2 * Float.pi * 5
      let run = min(turns, speed + 7 * smooth(h, 0, 8))
      pitch += (run + (turns - run) * open) * w
      yaw -= near * 0.10 * brace
      place.z += -0.20 * brace + 0.38 * smooth(h, 0, 6) * (1 - smooth(h, 9, 23))
      air += 0.09 * arc(t, 22, 40) * (1 - smooth(h, 0, 6)) + 0.42 * toss
      squash += 0.07 * brace + 0.18 * crack - 0.05 * toss + 0.16 * plant
      tuck += 1.0 * ball
      splay -= 0.7 * ball
      perk -= 1.0 * ball
      gut += 0.9 * crack + plant
      fins(ball, lift: 0.10, sweep: 0.10, curl: -0.35)
      fins(toss, lift: 0.70, curl: 0.2)
      fins(brace, lift: 0.35, sweep: -0.2)
      gape += 0.8 * toss
      look(.focus, when: w > 0.3 && h < 0)
      look(.wince, when: h >= 0 && h < 11)
      look(.happy, when: h >= 11 && h < 60)
    }

    // Breath and water. It fills like a balloon, cheeks last, and rolls back
    // over its tail, then lets go from a mouth that stays on the jet's line
    // while the recoil shoves the rest of it.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let rings = b.move == .waterPulse
      let raw = b.move.rawValue
      let cold = [.iceBeam, .blizzard, .sheerCold].contains(b.move) || raw == "aurora beam" || raw == "powder snow"
      let storm = b.move == .blizzard || b.move == .muddyWater || raw == "powder snow"
      let fire: Float = rings ? 52 : cold ? 57 : b.move == .hydroPump ? 60 : 63
      let hold = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 2, 13, 16, 28) * hold
      let fill = pulse(t, 14, fire - 17, fire - 9, fire) * hold
      let jet = (smooth(t, fire - 5, fire + 2) * hold + smooth(h, 0, 5) * w) * (1 - smooth(h, 11, 22))
      let time = t + max(0, h)
      var kick = sin((time - fire) * (b.move == .hydroPump ? 0.50 : 0.33)) * jet
      if rings {
        kick = 0
        for i in 0..<3 {
          kick += pulse(t - 5 * Float(i), 51, 54, 54, 58) * hold * (0.75 + 0.125 * Float(i))
        }
      }
      let slam = pulse(t, fire - 3, fire + 2, fire + 4, fire + 18) * hold
      let wash = storm ? sin((time - 88) * 0.14) * jet : 0
      let shiver = cold ? sin(time * 1.1) * (0.5 * fill + 0.5 * jet) : 0
      let spent = pulse(h, 15, 21, 24, 36)
      grip = 1 - 0.8 * max(jet, fill)
      yaw += (1 - min(1, jet + 0.3 * fill)) * stage.yaw + 0.10 * wash + 0.012 * shiver
      place.z += 0.06 * dip - 0.16 * fill - 0.12 * jet - 0.05 * slam - 0.014 * kick
      pitch += 0.12 * dip - 0.40 * fill - 0.05 * jet - 0.10 * slam - 0.015 * kick + 0.10 * spent
      swell += 0.075 * fill - 0.02 * jet
      squash += 0.05 * dip - 0.05 * fill + 0.035 * jet + 0.05 * slam + 0.012 * kick + 0.07 * spent
      gut += 1.1 * fill - 0.6 * jet - 0.25 * kick + 0.5 * spent
      puff += 1.0 * fill + (rings ? 0.8 * kick : 0.25 * jet + 0.12 * kick)
      snout += 0.10 * fill + 0.24 * jet
      gape += jet * (1 + 0.08 * kick) + 0.35 * pulse(t, 12, 20, 26, 40) * hold + 0.4 * spent
      perk += 0.6 * fill - 0.9 * jet - 0.12 * kick
      tuck += 0.32 * fill + 0.10 * jet + 0.05 * kick
      splay += 0.4 * jet + 0.12 * kick
      fins(fill, lift: 0.52, sweep: -0.15, curl: 0.25)
      look(.focus, when: jet > 0.4 || dip > 0.5)
      look(.shut, when: fill > 0.55 && jet < 0.4)
      look(.happy, when: spent > 0.5)
    }

    // Belly on the crest, fins out for balance, tail for a rudder.
    mutating func surf(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 4, 22, 27, 44) * hold
      let ride = pulse(t, 26, 56, 78, 104) * hold
      let carve = pulse(t, 50, 72, 78, 97) * hold
      let send = pulse(t, 88, 99, 103, 122) * hold + pulse(h, 0, 4, 7, 17) * w
      let hop = arc(h, 14, 29), land = pulse(h, 27, 30, 31, 37)
      grip = 0
      yaw += stage.yaw + near * (0.14 * dip - 0.28 * ride + 0.50 * carve)
      bank += near * (0.10 * dip - 0.24 * ride + 0.46 * carve)
      air += 0.40 * ride + 0.16 * carve + 0.18 * hop + 0.02 * ride * sin(t * 0.31)
      pitch += 0.10 * dip - 0.22 * ride + 0.12 * carve + 0.34 * send - 0.15 * hop
      squash += 0.08 * dip - 0.03 * ride + 0.11 * send + 0.13 * land
      gut += 0.6 * dip - 0.4 * ride + 0.8 * send + 0.8 * land
      gape += 0.95 * ride + 0.6 * send
      perk += -0.8 * ride + 0.6 * send
      fins(ride, lift: 0.72, sweep: -0.15, curl: 0.15)
      fin(near, carve, lift: -0.40, sweep: 0.1, curl: -0.3)
      fin(-near, carve, lift: 0.36, sweep: -0.1, curl: 0.3)
      tuck += 0.18 * ride - 0.10 * carve + 0.40 * send
      wag += near * (0.35 * ride - 0.70 * carve + 0.3 * send)
      splay += 0.5 * ride + 0.3 * send
      look(.happy, when: ride > 0.35)
      look(.focus, when: send > 0.4)
    }

    // Dive, Waterfall, Dig: a bounce, one full somersault, nose first.
    mutating func breach(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let coil = pulse(t, 8, 34, 42, 58) * hold
      let leap = smooth(t, 48, 98) * hold
      let hit = pulse(h, 0, 3, 6, 15), back = arc(h, 9, 29), land = pulse(h, 26, 30, 31, 37)
      grip = 0
      pitch += 0.20 * coil + 2 * .pi * smooth(t, 50, 116) + 0.35 * hit - 0.25 * back
      squash += 0.15 * coil - 0.07 * leap + 0.15 * hit + 0.13 * land
      gut += 0.7 * coil + 0.8 * hit + 0.7 * land
      tuck += -0.05 * coil + 0.55 * leap + 0.3 * hit
      perk += 0.4 * coil - 0.9 * leap + 0.5 * back
      fins(max(leap, back), lift: 0.35, sweep: -0.55, curl: 0.1)
      gape += 0.6 * back
      look(.focus, when: hold > 0.3)
      look(.happy, when: h > 12)
    }

    // Weather and earth are called by bouncing. Each landing is flatter than
    // the last and the final one rings through it.
    mutating func stomp(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let call = b.status
      let hold = w * (1 - smooth(h, 0, 9))
      let marks: [Float] = call ? [42, 70, 101] : [56, 86]
      var hop: Float = 0, slam: Float = 0, dip: Float = 0
      for (i, at) in marks.enumerated() {
        let big = call && i < 2 ? Float(0.6) : 1
        let span: Float = big < 1 ? 19 : 24
        dip += big * pulse(t, at - span - 9, at - span - 2, at - span, at - span + 5) * hold
        hop += big * arc(t, at - span, at) * hold
        slam += big * pulse(t, at - 1, at + 2, at + 4, at + 17) * hold
      }
      let sing = call ? pulse(t, 113, 130, 158, 183) * hold : pulse(h, 1, 7, 11, 25) * w
      let ring = wobble(t - marks.last!, 13, 40) * hold
      let waver = sing * sin(t * 0.36)
      yaw += stage.yaw
      air += 0.44 * hop
      squash += 0.10 * dip - 0.08 * hop + 0.24 * slam + 0.05 * ring
      gut += 0.5 * dip - 0.5 * hop + 1.3 * slam + 0.6 * ring
      place.z -= 0.24 * sing
      perk += 0.9 * hop - 0.9 * slam + 0.6 * sing
      puff += 0.5 * hop
      gape += 0.4 * hop + sing + 0.08 * waver
      snout += 0.16 * sing + 0.02 * waver
      fins(hop, lift: 0.88, sweep: 0.1, curl: 0.3)
      fins(sing, lift: 0.55 + 0.12 * waver, curl: 0.2)
      tuck += 0.25 * hop + 0.45 * slam + 0.12 * sing
      splay += 0.4 * slam + 0.3 * sing
      wag += near * 0.3 * waver
      look(.focus, when: hop > 0.3 && !call)
      look(.wince, when: slam > 0.5)
      look(.happy, when: sing > 0.4)
    }

    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let draw = pulse(t, 4, 30, 38, 60) * hold
      let show = max(b.force, pulse(t, 29, 68, 108, 171)) * hold
      let hit = pulse(h, 0, 4, 7, 15), kick = arc(h, 10, 28), land = pulse(h, 26, 29, 30, 37)
      yaw += stage.yaw
      // The stage throws it at the target in a few frames. It slides more than it rolls.
      if !b.ranged && !b.status { grip = 1 - 0.65 * smooth(b.contact ?? 0, 0, 2) * (1 - smooth(h, 26, 37)) }
      bank += 0.5 * stage.action.z
      squash += 0.3 * max(0, stage.action.x) * w + 0.05 * b.landing
      if b.move.rawValue == "snore" || b.move.rawValue == "encore" {
        if b.move.rawValue == "snore" { sleep(t, hold) } else { applaud(t, show) }
        return
      }
      switch b.move {
      case .defenseCurl, .protect, .harden, .block:
        // Everything that sticks out goes in, and it settles like a stone.
        let shut = pulse(t, 24, 40, 150, 178) * hold
        pitch += 0.42 * shut + 0.10 * wobble(t - 40, 17, 60) * hold
        squash += 0.05 * draw + 0.05 * shut + 0.05 * wobble(t - 40, 12, 40) * hold
        tuck += 1.0 * shut
        splay -= 0.7 * shut
        perk -= shut
        fins(shut, lift: 0.28, sweep: 0.75, curl: -0.4)
        look(.shut, when: shut > 0.35)
      case .rest, .yawn, .amnesia, .recover:
        sleep(t, hold)
      case .flail:
        // Tips from flank to flank, slapping whatever is on that side.
        let beat = sin((t - 24) * 0.25) * pulse(t, 22, 38, 118, 142) * hold
        place.x += 0.30 * beat
        fin(1, max(0, beat) + 0.001, lift: -0.35, curl: -0.2)
        fin(-1, max(0, beat), lift: 1.0, sweep: 0.3, curl: 0.4)
        fin(-1, max(0, -beat), lift: -0.35, curl: -0.2)
        fin(1, max(0, -beat), lift: 1.0, sweep: 0.3, curl: 0.4)
        air += 0.05 * abs(beat) + 0.20 * kick
        squash += 0.17 * hit + 0.12 * land
        wag -= 0.6 * beat
        gape += 0.7 * abs(beat) + 0.5 * show
        place.z += 0.12 * hit - 0.3 * lane.z
        look(.wince, when: show > 0.2 || hit > 0.3)
      case .growl, .roar, .howl, .supersonic, .screech, .leer:
        // Three barks, each one lifting it off the turf.
        let voice = b.move != .leer
        var bark: Float = 0, gather: Float = 0, jump: Float = 0
        if voice {
          for i in 0..<3 {
            let at = t - 24 * Float(i)
            bark += pulse(at, 57, 61, 65, 76) * hold
            gather += pulse(at, 45, 55, 56, 60) * hold
            jump += arc(at, 58, 74) * hold
          }
        }
        place.z += (0.05 * draw - 0.16 * bark + 0.06 * gather)
        squash += 0.08 * gather - 0.045 * bark + 0.03 * draw
        air += 0.07 * jump
        gut += 0.8 * gather - 0.7 * bark
        puff += 0.6 * gather
        snout += 0.05 * draw + 0.18 * bark
        gape += 1.05 * bark
        perk += 0.6 * gather - 0.7 * bark + 0.3 * show
        fins(jump, lift: 0.75, curl: 0.35)
        tuck += 0.14 * bark
        splay += 0.35 * bark
        look(.shut, when: bark > 0.5)
        if !voice {
          pitch += 0.26 * show
          squash += 0.04 * show
          look(.focus, when: show > 0.2)
        }
      default:
        if b.status || b.targetsSelf {
          applaud(t, show)
          return
        }
        // Bite, slap and shove: a short hop with the whole front behind it.
        let swing = pulse(t, 60, 92, 200, 260) * hold
        place.z += -0.06 * draw - 0.16 * swing + 0.10 * hit
        pitch += (b.ranged ? -0.05 : 0.18) * hit
        air += 0.05 * arc(h, 0, 5) + 0.16 * kick
        squash += 0.04 * draw + 0.16 * hit - 0.04 * kick + 0.12 * land
        gut += 0.4 * swing + 0.8 * hit + 0.7 * land
        puff += 0.6 * swing * (b.ranged ? 1 : 0.3)
        snout += 0.12 * show + 0.12 * hit
        gape += (b.ranged ? 0.9 * show : 0.55 * swing) + 0.7 * hit
        perk += 0.3 * draw - 0.7 * hit + 0.6 * kick
        fin(near, max(swing, hit), lift: 0.75 * swing + 0.1 * hit, sweep: -0.3 * swing + 0.8 * hit, curl: 0.3 * swing)
        fins(kick, lift: 0.6, curl: 0.3)
        tuck += 0.2 * swing + 0.25 * hit
        splay += 0.3 * hit
        look(.focus, when: swing > 0.3 && hit < 0.2)
        look(.happy, when: h > 14)
        if !b.ranged { place.z -= 0.35 * lane.z }
      }
    }

    // Keels over a little further with every breath out.
    mutating func sleep(_ t: Float, _ hold: Float) {
      let yawn = pulse(t, 12, 40, 62, 82) * hold
      let doze = pulse(t, 78, 112, 170, 208) * hold
      let snore = doze * sin((t - 78) * 0.11)
      place.z -= 0.18 * yawn
      place.x += near * (0.24 * doze + 0.045 * snore)
      squash += -0.05 * yawn + 0.07 * doze - 0.03 * snore
      swell += 0.02 * snore
      gut += 0.8 * snore
      snout += 0.16 * yawn + 0.05 * snore
      gape += 1.05 * yawn + 0.35 * max(0, snore)
      perk += 0.4 * yawn - 0.7 * doze
      fin(near, yawn, lift: 0.8, sweep: 0.1, curl: 0.5)
      tuck += 0.10 * yawn
      wag += near * 0.3 * doze
      look(.happy, when: yawn > 0.4)
      look(.shut, when: doze > 0.2)
    }

    mutating func applaud(_ t: Float, _ show: Float) {
      for i in 0..<5 { clap(t - 58 - 15 * Float(i), min(1, 1.3 * show)) }
      place.z -= 0.07 * show
      gape += 0.75 * show
      perk += 0.6 * show
      wag += near * 0.35 * show * sin(t * 0.45)
      splay += 0.3 * show
      look(.happy, when: show > 0.3)
    }

    // Blubber takes the blow, then the ball rolls with it and rocks home.
    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      yaw += stage.yaw
      if b.missed {
        // One neat roll out of the way, flank over flank, and a wink.
        let dodge = arc(t, 46, 98), smug = pulse(t, 100, 114, 128, 144)
        bank -= near * 0.30 * pulse(t, 44, 66, 80, 100)
        squash += 0.09 * pulse(t, 36, 46, 47, 56) + 0.09 * pulse(t, 95, 99, 100, 112)
        fins(dodge, lift: 0.75, curl: 0.2)
        perk += smug
        gape += 0.7 * smug
        tuck += 0.2 * dodge
        wag += near * 0.3 * smug * sin(t * 0.5)
        look(.wince, when: dodge > 0.4)
        if smug > 0.35 {
          eyes = .open
          wink = true
        }
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 7))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let crush = b.move == .rockTomb || b.move == .rockSlide || b.move == .pound || b.move == .earthquake
      let release = 1 - smooth(h, 27, 37)
      let shock = min(1, 3.6 * stage.flash) * smooth(h, 0, 2) * (1 - smooth(h, 22, 32))
      let tossed = min(1, stage.lift * 2.6) * smooth(h, 0, 9) * (1 - smooth(h, 25, 36))
      let dent = pulse(h, 0, 3, 5, 13)
      let rock = b.knockout ? 0 : wobble(h - 9, 21, 62)
      let shudder = sin((t + max(h, 0)) * 0.62) * strain
      grip = 1 - 0.4 * tossed
      pitch += 0.4 * stage.tilt * release + 0.08 * brace - (crush ? 0 : 0.18) * shock
      place.z += -0.05 * brace - 0.06 * strain + 0.15 * rock
      bank += 0.4 * stage.action.z * release + near * 0.13 * shock + 0.03 * shudder
      yaw += near * 0.18 * shock
      squash += 0.05 * brace + 0.07 * strain + (crush ? 0.24 : 0.13) * dent - 0.05 * tossed
      squash += 0.05 * wobble(h - 5, 11, 34)
      gut += 0.3 * brace + 0.4 * shudder - 0.8 * dent + 0.9 * wobble(h - 5, 12, 40)
      snout += 0.12 * shock
      puff += 0.35 * brace
      gape += 0.30 * strain + 0.85 * shock
      perk += -0.7 * brace - 0.8 * strain + 0.9 * shock
      fins(max(0.9 * shock, tossed), lift: 0.80, sweep: 0.15, curl: 0.3)
      tuck += 0.12 * brace + 0.35 * shock + 0.10 * rock
      wag += near * (0.3 * shock - 0.3 * rock)
      splay += 0.4 * shock
      look(.focus, when: brace > 0.4)
      look(.wince, when: strain > 0.3 || h >= 0 && h < 24)
      if b.knockout { faint(b.move == .vitalThrow ? h - 9 : h) }
    }

    // It rolls over on to its flank, rocks once, and lets the fins go.
    mutating func faint(_ k: Float) {
      let give = smooth(k, 8, 15)
      let fall = smooth(k, 12, 27)
      let rock = 0.10 * wobble(k - 25, 13, 28)
      let thud = pulse(k, 23, 26, 27, 34), sigh = pulse(k, 30, 36, 38, 48)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      limp = fall
      place.x += near * (0.80 * fall + rock)
      to(&pitch, -0.30 * fall, give)
      to(&bank, 0, give)
      to(&yaw, near * 0.30, fall)
      to(&squash, 0.09 * fall + 0.07 * thud - 0.03 * sigh, give)
      to(&gut, 0.9 * thud - 0.4 * sigh, give)
      to(&gape, 0.55 * (1 - fall) + 0.42 * fall + 0.12 * sigh, give)
      to(&snout, 0, fall)
      to(&perk, -0.9 + 0.3 * thud, fall)
      to(&tuck, 0.10 * thud - 0.05, fall)
      to(&wag, near * -0.25, fall)
      to(&splay, -0.2 + 0.4 * thud, fall)
      for i in 0..<2 {
        free[i] = max(free[i], fall)
        lift[i] += (0.30 + 0.25 * thud - lift[i]) * fall
        sweep[i] += (0.15 - sweep[i]) * fall
        curl[i] += (-0.15 - curl[i]) * fall
      }
      air *= 1 - fall
      eyes = k < 14 ? .wince : .shut
      wink = false
    }

    // Two bounces, a forward roll on the spot, then applause for itself.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let size: Float = staged ? 0.35 : 1
      let hopA = arc(t, 10, 32), hopB = arc(t, 42, 66)
      let dip = pulse(t, 0, 7, 9, 14), flatA = pulse(t, 31, 34, 35, 43), flatB = pulse(t, 64, 67, 69, 80)
      let joy = pulse(t, 8, 18, 128, 150)
      air += 0.32 * size * hopA + 0.40 * hopB
      pitch += 2 * .pi * smooth(t, 43, 67)
      squash += 0.10 * dip + 0.17 * flatA + 0.20 * flatB - 0.06 * (hopA + hopB)
      gut += 0.9 * flatA + 1.1 * flatB - 0.5 * (hopA + hopB)
      place.z += 0.05 * wobble(t - 68, 24, 60)
      fins(max(hopA, hopB), lift: 0.90, sweep: 0.1, curl: 0.35)
      for at: Float in [84, 98, 112, 126] { clap(t - at, 1) }
      tuck += 0.4 * hopA + 0.8 * hopB + 0.25 * (flatA + flatB)
      wag += near * 0.4 * joy * (1 - hopB) * sin(t * 0.5)
      splay += 0.4 * joy
      perk += 0.7 * joy - 0.8 * hopB
      yaw += near * 0.12 * pulse(t, 74, 88, 124, 146)
      gape += 0.95 * joy * (1 - 0.6 * dip)
      look(.happy, when: joy > 0.3)
      if t > 134, t < 152 {
        eyes = .open
        wink = true
      }
    }
  }

  // ------------------------------------------------------------- the skin

  private static func delta(_ q: Q, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot) + shift, 1)
    return m
  }

  private static func scaled(_ s: V, _ pivot: V) -> M {
    var m = M(diagonal: SIMD4(s, 1))
    m.columns.3 = SIMD4(pivot - s * pivot, 1)
    return m
  }

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Eases into each limit so stacked beats never meet a hard stop.
  private static func soft(_ x: Float, _ low: Float, _ high: Float) -> Float {
    x >= 0 ? high * tanh(x / high) : low * tanh(x / low)
  }

  // Share of Crown and Belly at a direction. Repeated from skin363.mjs.
  private static func hide(_ n: V) -> SIMD2<Float> {
    let gut = 0.8 * smooth(dot(n, V(0, -0.55, 0.8352)), 0.80, 1)
    return SIMD2((1 - gut) * smooth(dot(n, V(0, 0.8, 0.6)), -0.5, 0.9), gut)
  }

  private static func skin(
    _ joints: [RescueJoint], _ m: Motion, _ old: Motion, travel: V, was: V, _ tilt: Float, lifted: Float
  ) -> [M] {
    let core = joints[0].pivot
    let heading = Q(angle: m.yaw, axis: up)
    let axis = heading.inverse
    let gone = axis.act(travel)
    let pitch = m.pitch + m.grip * gone.z / radius
    let body = heading * Q(angle: m.bank - m.grip * gone.x / radius, axis: forward) * Q(angle: pitch, axis: right)
    let before = Q(angle: old.yaw, axis: up).inverse.act(was)
    let spin = pitch - (old.pitch + old.grip * before.z / radius)
    let high = 1 - soft(m.squash, -0.16, 0.30)
    let size = V(1 / sqrt(high), high, 1 / sqrt(high)) * (1 + m.swell)

    var root = matrix_identity_float4x4
    root.columns.0 = SIMD4(size * body.act(right), 0)
    root.columns.1 = SIMD4(size * body.act(up), 0)
    root.columns.2 = SIMD4(size * body.act(forward), 0)
    root.columns.3 = SIMD4(V(m.place.x, core.y, m.place.z + core.z) - size * body.act(core), 1)
    var out = Array(repeating: root, count: joints.count)

    // The top half of a ball of fat arrives late, whichever half that is.
    let slip = V(soft(was.x - travel.x, -0.3, 0.3), 0, soft(was.z - travel.z, -0.3, 0.3))
    let fall = soft(old.air - m.air, -0.25, 0.25)
    let upright = max(0, body.act(up).y)
    var jelly = matrix_identity_float4x4
    jelly.columns.3 = SIMD4((slip * 0.32 + up * 0.20 * fall) * upright, 1)
    out[1] = jelly * root
    let gut = soft(m.gut, -1, 1.4)
    out[2] = root * scaled(V(repeating: 1) + V(0.05, 0.03, 0.06) * gut, core)
      * delta(Q(angle: 0, axis: up), core, V(0, -0.012, 0.020) * gut)

    func blend(_ n: V) -> M {
      let w = hide(n)
      return (1 - w.x - w.y) * out[0] + w.x * out[1] + w.y * out[2]
    }
    func hang(_ i: Int, _ base: M, _ q: Q, _ shift: V = .zero) { out[i] = base * delta(q, joints[i].pivot, shift) }

    // Muzzle, cheeks and ears.
    let nose = blend(normalize(joints[3].pivot - core))
    let snout = soft(m.snout, -0.2, 0.3), puff = soft(m.puff, -0.5, 1.2)
    hang(3, nose, Q(angle: -0.55 * snout - 0.10 * soft(spin, -0.5, 0.5), axis: right),
      V(0, 0.12 * snout, 0.012 * puff + 0.02 * snout))
    for s: Float in [1, -1] {
      let i = s > 0 ? 4 : 5
      out[i] = out[3] * scaled(V(1 + 0.16 * puff, 1 + 0.13 * puff, 1 + 0.15 * puff), joints[i].pivot + V(-0.05 * s, 0, 0))
      let e = s > 0 ? 7 : 9
      let perk = soft(m.perk, -1, 1), flick = s == m.near ? m.flick : 0
      // Laid flat, an ear follows the curve of the skull and rolls under it.
      let lag = soft(1.1 * spin * upright + 1.2 * fall, -0.5, 0.5) + 1.1 * smooth(-m.perk, 0.45, 1)
      hang(e, out[1], Q(angle: s * (-0.16 * perk + 0.30 * flick), axis: forward) * Q(angle: 0.14 * perk - 0.6 * lag, axis: right))
      hang(e + 1, out[e], Q(angle: s * (-0.12 * perk + 0.45 * flick), axis: forward) * Q(angle: 0.10 * perk - 0.8 * lag, axis: right))
    }

    // Eyes: one pair lies on the hide, four wait under it.
    let sunk = scaled(V(repeating: 0.8), core)
    for s in 0..<2 {
      let winking = m.wink && (s == 0) == (m.near > 0)
      let shown = winking ? Eyes.happy.rawValue : m.eyes.rawValue
      for k in 0..<5 {
        let i = 20 + 10 * s + 2 * k
        out[i] = k == shown ? out[0] : out[0] * sunk
        out[i + 1] = k == shown ? out[1] : out[1] * sunk
      }
    }

    // The mouth is a patch on the chin. Closing slides its lower lip up the
    // curve of the ball until the muzzle covers it.
    let gape = min(1.1, max(0, m.gape))
    if gape < 0.05 {
      out[6] = nose * sunk
    } else {
      let open = 0.22 + 0.78 * smooth(gape, 0.05, 1) + 0.06 * max(0, gape - 1)
      let top = core.y - 0.116, drop: Float = 0.245
      func depth(_ y: Float) -> Float { sqrt(max(0, radius * radius - (y - core.y) * (y - core.y))) }
      let slide = (depth(top - open * drop) - depth(top - drop)) / -drop
      var lip = matrix_identity_float4x4
      lip.columns.0.x = 0.70 + 0.30 * min(1, open)
      lip.columns.1 = SIMD4(0, open, slide, 0)
      lip.columns.3 = SIMD4(0, top - open * top, 0.012 * (1 - min(1, open)) - slide * top, 1)
      out[6] = blend(normalize(V(0, -0.33, 0.70))) * lip
    }

    // Tail. Whip follows the turn of the ball and the wag of an instant ago.
    let whip = soft(spin, -0.7, 0.7), late = soft((m.yaw + m.wag) - (old.yaw + old.wag), -0.6, 0.6)
    let splay = soft(m.splay, -0.8, 0.8)
    var tuck = soft(m.tuck, -0.4, 1.0)
    func tail() {
      hang(15, out[0], Q(angle: 0.35 * m.wag, axis: forward) * Q(angle: 0.52 * tuck - 0.25 * whip, axis: right))
      hang(16, out[15], Q(angle: 0.45 * m.wag - 0.4 * late, axis: forward) * Q(angle: 0.34 * tuck - 0.45 * whip - 0.7 * fall, axis: right))
      for s: Float in [1, -1] {
        hang(s > 0 ? 17 : 18, out[16], Q(angle: -s * 0.36 * splay - 0.3 * late, axis: forward)
          * Q(angle: -0.45 * whip - 0.9 * fall + 0.16 * tuck, axis: right))
      }
      hang(19, out[16], Q(angle: -0.3 * late, axis: forward) * Q(angle: -0.50 * whip - 0.9 * fall + 0.20 * tuck, axis: right))
    }
    tail()

    // The floor is wherever the ball is lowest once it has been squashed.
    var low = joints.surface.low(out, 0...2)
    // Leaning back it lifts its tail clear. Rolling, it goes over the tail.
    func below() -> Float { joints.surface.low(out, 15...19) }
    let height = max(0, m.air)
    for _ in 0..<5 {
      let miss = low - height - below()
      if miss <= 0.002 || tuck > 0.98 { break }
      tuck = min(1, tuck + min(0.3, miss * 1.3))
      tail()
    }
    low = min(low, below())
    // Nose down, the muzzle carries it. So do the ears for a moment.
    low = min(low, joints.surface.low(out, 3...10))
    for i in out.indices { out[i].columns.3.y += height - low }

    let aloft = max(smooth(m.owns ? height : height + lifted, 0.03, 0.30), smooth(abs(remainder(pitch, 2 * .pi)), 0.55, 1.0))
    for s: Float in [1, -1] { fin(&out, joints, m, s, heading, aloft, whip, fall) }
    // Flat on its flank it lies on the fin underneath, not through it.
    let under = joints.surface.low(out, 11...14)
    let prop = max(0, -under - 0.008)
    for i in out.indices { out[i].columns.3.y += prop }

    // Field.metal pitches the whole actor about the floor afterwards. It also
    // adds the stage's lift, which some moves have already spent.
    let undo = M(Q(angle: -tilt, axis: right))
    for i in out.indices {
      if m.owns { out[i].columns.3.y -= lifted }
      out[i] = undo * out[i]
    }
    return out
  }

  // A fin on the floor turns about its shoulder to keep its palm down where
  // it stood. In the air it hangs from the ball. It never goes through turf.
  private static func fin(
    _ out: inout [M], _ joints: [RescueJoint], _ m: Motion, _ s: Float, _ heading: Q, _ aloft: Float,
    _ whip: Float, _ fall: Float
  ) {
    let i = s > 0 ? 11 : 13, k = s > 0 ? 0 : 1
    let shoulder = joints[i].pivot, wrist = joints[i + 1].pivot
    let socket = at(out[0], shoulder)
    let b = out[0]
    let body = Q(simd_float3x3(
      normalize(V(b.columns.0.x, b.columns.0.y, b.columns.0.z)),
      normalize(V(b.columns.1.x, b.columns.1.y, b.columns.1.z)),
      normalize(V(b.columns.2.x, b.columns.2.y, b.columns.2.z))))
    let lift = soft(m.lift[k] + 0.8 * fall, -0.6, 1.25), sweep = soft(m.sweep[k] - 0.3 * whip, -0.8, 0.8)
    let curl = soft(m.curl[k] + 0.5 * fall, -0.6, 0.7)
    let loose = max(aloft, smooth(m.free[k], 0.02, 0.7))

    let rest = V(s * 0.735, 0.03, -0.11) - shoulder
    let mark = V(m.place.x, 0.03, m.place.z) + heading.act(V(s * 0.735, 0, -0.11))
    let floor = Q(from: normalize(heading.act(rest)), to: normalize(mark - socket)) * heading
    let hung = body * Q(angle: -s * sweep, axis: up) * Q(angle: s * lift, axis: forward)
    var arm = simd_slerp(floor, hung, loose)
    var palm = simd_slerp(floor, hung * Q(angle: s * curl, axis: forward) * Q(angle: -s * 0.4 * sweep, axis: up), loose)
    let hinge = arm.act(V(0, 0, 1))
    for _ in 0..<4 {
      var a = M(arm), h = M(palm)
      a.columns.3 = SIMD4(socket - arm.act(shoulder), 1)
      out[i] = a
      h.columns.3 = SIMD4(at(a, wrist) - palm.act(wrist), 1)
      out[i + 1] = h
      let low = joints.surface.low(out, i...(i + 1))
      // A resting palm also comes down to meet the turf.
      let gap = low < 0 ? low : low * (1 - loose) * (1 - aloft)
      if abs(gap) < 0.003 { break }
      let up = Q(angle: s * min(0.6, max(-0.25, -gap / 0.30)), axis: hinge)
      arm = up * arm
      palm = up * palm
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
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      let commit = smooth(b.contact ?? 0, 0, 3)
      busy = max(smooth(b.age, 0, 18) * w, commit) * (1 - smooth(b.impact, 24, 40))
      if !b.missed && !b.status && b.move != .rollout {
        m.wait(tick, smooth(b.age, 115, 174) * w * (1 - smooth(b.impact, 0, 7)), casting: b.side == side && b.ranged)
      }
      if b.side == side {
        switch b.move {
        case .tackle, .pound, .headbutt, .facade, .strength, .rockSmash, .quickAttack:
          m.ram(b, lane, w)
          m.owns = true
        case .rollout:
          m.roll(b, stage, w)
          m.owns = true
        case .waterGun, .hydroPump, .waterPulse, .waterSpout, .muddyWater, .iceBeam, .blizzard, .sheerCold,
             .hyperBeam:
          m.spout(b, stage, w)
        case .surf:
          m.surf(b, stage, w)
          m.owns = true
        case .dive, .waterfall, .dig:
          m.yaw += stage.yaw
          m.breach(b, w)
        case .earthquake, .magnitude, .hail, .rainDance, .rockTomb, .rockThrow, .rockSlide:
          m.stomp(b, stage, w)
          m.owns = true
        default:
          switch b.move.rawValue {
          case "ice ball":
            m.roll(b, stage, w)
            m.owns = true
          case "body slam", "double edge":
            m.ram(b, lane, w)
            m.owns = true
          case "aurora beam", "powder snow", "hydro cannon": m.spout(b, stage, w)
          default: m.perform(b, stage, lane, w)
          }
        }
        if b.knockout && (!hero || cheer == 0) {
          victory = max(0, (b.impact - 35) * 1.5)
          busy = max(busy, pulse(b.impact, 16, 24, 42, 51))
        }
      } else if !b.targetsSelf {
        m.react(b, stage, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        m.yaw += stage.yaw
        busy = 0
      }
    } else if let t = arrival, t >= -27, t < arrivalEnd {
      m.arrive(t, arrivalEnd)
      busy = 1 - smooth(t, 0, arrivalEnd)
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 128, 152))
    }
    // The winner sits back on its tail through the result page.
    if proud {
      let p = shot.map { smooth($0.impact, 67, 87) } ?? 1
      m.place.z -= 0.10 * p
      m.perk += 0.5 * p
      m.gape += 0.35 * p
      m.yaw += 0.20 * p
      busy = max(busy, 0.45 * p)
      if p > 0.6 { m.eyes = .happy }
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.34 : 0.20) * (1 - busy)
    return m
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 341, joints.count == 40, joints[3].name == "Muzzle", joints[11].name == "LFin",
      joints[15].name == "Tail", joints[39].name == "RWinceCrown"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let proud = !hero && event.inBattle && event.finish?.won == false
    let arrival: Float? = !event.inBattle ? nil
      : hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57

    func beat(_ ago: Float) -> (BattleBeat?, Pose) {
      var stage = Pose(position: .zero, yaw: 0)
      var shot = event.inBattle ? event.shot : nil
      if ago > 0, let b = shot {
        // Before contact the strike has not happened a few frames ago either.
        shot?.age = max(0, b.age - ago)
        if let c = b.contact { shot?.contact = c > ago ? c - ago : nil }
      }
      shot?.apply(&stage, actor: side)
      return (shot, stage)
    }
    let along = SIMD2<Float>(0.8, -0.6) * side
    func pose(_ ago: Float) -> (Motion, Pose, V) {
      let (shot, raw) = beat(ago)
      var stage = raw
      // The flash arrives in one frame. Fat takes four to follow.
      if shot?.contact != nil {
        for k in 1...3 { stage.flash += beat(ago + Float(k)).1.flash }
        stage.flash *= 0.25
      }
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let m = compose(hero, max(0, event.tick - Int(ago)), shot, stage, lane: lane,
        arrival: arrival.map { $0 - ago }, arrivalEnd: hero ? 7 : 23, cheer: cheer > 0 ? max(0.01, cheer - ago) : 0,
        proud: proud)
      return (m, stage, m.place + lane)
    }
    var (m, stage, travel) = pose(0)
    var (last, _, was) = pose(4)
    // Leave the stage's own turn and the finishing spring to the stage.
    m.yaw -= stage.yaw
    last.yaw -= stage.yaw
    let turn = Q(angle: -stage.yaw, axis: up)
    m.place = turn.act(m.place)
    travel = turn.act(travel)
    was = turn.act(was)
    let scale = max(0.1, stage.scale)
    m.air /= scale
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, m, last, travel: travel, was: was, stage.tilt + 0.12 * (crouch - spring), lifted: stage.lift / scale)
  }
}
