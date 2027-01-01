import simd

// National 364 is Emerald 342. One closed hide on a spine that can rear off
// the belly, two whisker fans, two fins that prop the chest and three flukes.
// Fins are solved to marks on the floor whenever they carry weight. Fans,
// breast and flukes trail the head and rump by reading an earlier pose.
enum SealeoRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    // Sign of the side facing the opponent's outer flank. Mirrors the show.
    let near: Float
    var place = V.zero  // Travel. Fin marks come along.
    var sway = V.zero  // Weight shifted over marks that stay put.
    var air: Float = 0
    var owns = false  // Height replaces the stage's lift instead of adding.
    var yaw: Float = 0
    var pitch: Float = 0
    var bank: Float = 0
    var spin: Float = 0
    var squash: Float = 0
    var swell: Float = 0
    var rear: Float = 0  // Chest lifted off the floor.
    var turn: Float = 0  // Chest swung aside.
    var neck: Float = 0  // Positive bows.
    var nod: Float = 0
    var look: Float = 0
    var cock: Float = 0
    var gape: Float = 0
    var tongue: Float = 0
    var flare: Float = 0  // Whiskers swept forward.
    var spread: Float = 0
    var twitch: Float = 0
    var hump: Float = 0  // Rump raised.
    var tail: Float = 0
    var wag: Float = 0
    var splay: Float = 0
    var bob: Float = 0
    var coil: Float = 0  // Nose to flukes.
    // Left, right. Lift raises a free fin, sweep swings it toward the nose.
    var free = SIMD2<Float>(0, 0)
    var lift = SIMD2<Float>(0, 0)
    var sweep = SIMD2<Float>(0, 0)
    var curl = SIMD2<Float>(0, 0)
    var fan: Float = 0
    var slack: Float = 0

    // Raise, swing or flick one fin. `side` is in model space, +1 left.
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

    // Seven seconds: a curious look with two whisker twitches, a slap of the
    // near fin, then the circus habit. It props itself up, points its nose
    // at the sky and keeps an imaginary ball there with small quick saves.
    mutating func idle(_ tick: Int, _ w: Float) {
      let t = Float((tick + (near < 0 ? 211 : 0)) % 433)
      let breath = sin(Float(tick % 167) * (2 * .pi / 167))
      let peer = pulse(t, 14, 27, 71, 92)
      let back = pulse(t, 84, 97, 118, 137)
      let flicks = pulse(t, 35, 38, 39, 45) + 0.8 * pulse(t, 49, 52, 53, 60)
      let raise = pulse(t, 112, 123, 126, 132), slap = pulse(t, 129, 133, 134, 144)
      let crouch = pulse(t, 163, 181, 185, 199)
      let prop = pulse(t, 184, 217, 318, 347)
      let saves: [SIMD2<Float>] = [.init(222, 1), .init(241, -0.8), .init(257, 0.55), .init(276, -1.1), .init(297, 0.7)]
      var save: Float = 0
      for s in saves { save += s.y * pulse(t, s.x, s.x + 8, s.x + 11, s.x + 27) }
      let toss = pulse(t, 306, 313, 315, 322), hop = pulse(t, 313, 319, 321, 333)
      let watch = pulse(t, 312, 320, 334, 349)
      let drop = pulse(t, 340, 347, 349, 362)
      let shake = pulse(t, 360, 367, 379, 392) * sin((t - 360) * 0.62)
      let clap = pulse(t, 391, 396, 397, 403) + pulse(t, 404, 409, 410, 418)

      sway += w * V(near * (0.030 * peer - 0.042 * raise + 0.036 * save), 0, -0.05 * crouch + 0.02 * prop)
      rear += w * (0.022 * breath + 0.05 * peer - 0.075 * crouch + 0.29 * prop + 0.05 * toss - 0.07 * drop)
      neck += w * (-0.018 * breath - 0.06 * peer + 0.16 * crouch - 0.20 * prop - 0.10 * toss + 0.13 * drop)
      nod += w * (0.05 * peer - 0.08 * back + 0.12 * crouch - 0.22 * prop - 0.15 * toss + 0.13 * hop + 0.10 * drop)
      turn += w * near * (0.055 * peer - 0.05 * save)
      look += w * near * (0.37 * peer - 0.27 * back + 0.15 * save + 0.20 * shake)
      cock += w * near * (0.13 * peer - 0.07 * back - 0.21 * save - 0.10 * shake)
      bank += w * near * (0.022 * peer + 0.026 * save + 0.016 * raise)
      squash += w * (-0.012 * breath + 0.035 * crouch + 0.045 * drop + 0.012 * slap)
      gape += w * (0.10 * watch + 0.34 * hop + 0.22 * slap)
      tongue += w * 0.4 * watch
      twitch += w * (flicks - 0.6 * pulse(t, 141, 144, 145, 152))
      flare += w * (0.05 * breath + 0.24 * peer + 0.34 * prop - 0.35 * toss - 0.25 * drop)
      spread += w * (0.03 * breath + 0.10 * peer + 0.16 * prop + 0.22 * hop)
      fin(near, w * (raise + 0.02 * slap), lift: 0.30, sweep: 0.16, curl: 0.35)
      fan += w * (0.4 * slap + 0.3 * drop + 0.25 * abs(save))
      wag += w * near * (0.16 * back - 0.22 * save + 0.10 * peer)
      tail += w * (0.10 * prop + 0.34 * clap - 0.03 * breath)
      splay += w * (0.05 * breath - 0.30 * clap + 0.16 * prop)
      bob += w * (0.30 * breath + 0.9 * drop - 0.7 * hop)
    }

    // Longer cartridge scripts hold the loaded pose. Sway from fin to fin
    // like a seal that can hardly wait, without moving the marks or the jet.
    mutating func wait(_ tick: Int, _ w: Float, casting: Bool) {
      let t = Float((tick + (near < 0 ? 58 : 0)) % 149)
      let lean = pulse(t, 6, 31, 40, 69) - pulse(t, 73, 103, 111, 141)
      let puff = pulse(t, 46, 57, 60, 78)
      sway.x += 0.035 * lean * w
      twitch += pulse(t, 88, 91, 92, 99) * w
      flare += 0.14 * puff * w
      wag += 0.13 * lean * w
      splay += 0.12 * puff * w
      bob += 0.35 * puff * w
      if !casting {
        bank += 0.02 * lean * w
        look += 0.05 * lean * w
        rear += 0.022 * puff * w
        gape += 0.10 * puff * w
      }
    }

    // Out of the ball curled up, unrolling into a belly flop and a bark.
    mutating func arrive(_ t: Float, _ end: Float) {
      let tuck = 1 - smooth(t, -20, -4)
      let flop = pulse(t, -4, 0, 1, max(4, end * 0.55))
      let bark = pulse(t, -2, 4, max(5, end * 0.4), end)
      curlUp(tuck)
      yaw += near * 0.5 * tuck
      squash += 0.13 * flop
      rear += 0.30 * bark - 0.08 * flop
      neck -= 0.22 * bark
      nod -= 0.13 * bark
      gape += 0.85 * bark
      flare += 0.5 * bark - 0.5 * flop
      spread += 0.35 * bark
      fins(tuck, lift: 0.35, sweep: 0.5, curl: 0.4)
      bob += 0.9 * flop
    }

    // Nose to tail. Spheal never quite forgot how to roll.
    mutating func curlUp(_ w: Float) {
      coil += w
      flare -= 0.75 * w
      spread -= 0.35 * w
      fan -= 0.5 * w
    }

    // Galumph: hands plant, chest heaves over them, rump catches up. Then
    // rear to full height and come down with the whole breast. Headbutt
    // keeps low instead and snaps the neck.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let butt = b.move == .headbutt || b.move == .rockSmash || b.move == .facade
      let t = b.performanceAge
      let h = b.impact - (butt ? 6 : 0)
      let hold = w * (1 - smooth(h, 0, 8))
      let coil = pulse(t, 14, 46, 60, 82) * hold
      let go = smooth(t, butt ? 60 : 74, butt ? 112 : 150)
      let firstHop = arc(t, 76, 106) * hold, second = arc(t, 109, 143) * hold
      let dip = (pulse(t, 70, 77, 80, 92) + pulse(t, 102, 109, 111, 124) + pulse(t, 139, 146, 150, 165)) * hold
      let tower = smooth(t, 142, 180) * hold * (butt ? 0 : 1)
      let cock = smooth(t, 96, 138) * hold * (butt ? 1 : 0)
      let fire = smooth(b.contact ?? 0, 0, butt ? 6 : near > 0 ? 5 : 3)
      let hit = pulse(h, 0, 2, 5, 13)
      let bounce = arc(h, 7, butt ? 23 : 28)
      let land = pulse(h, butt ? 20 : 25, butt ? 24 : 29, butt ? 25 : 30, 37)
      let shrug = pulse(h, 23, 27, 31, 37) * sin(h * 0.9)
      let along = (0.47 * go - 0.15 * coil) * w
      let reach = along + (0.79 - along) * fire + (butt ? -0.03 : 0.10) * hit
      let stay = 1 - smooth(h, 7, butt ? 23 : 28)
      place.z += reach * stay - lane.z
      place.z += 0.22 * fire * stay
      place.x -= lane.x * (b.missed ? 0 : 1)
      air += 0.13 * firstHop + 0.17 * second + 0.20 * bounce
      yaw += near * (0.20 * coil - 0.10 * firstHop + 0.08 * second + 0.12 * bounce)
      rear += 0.11 * coil - 0.13 * dip + 0.15 * (firstHop + second) + 0.47 * tower - (butt ? 0.10 : 0.16) * hit
      rear += 0.20 * bounce - 0.09 * land
      hump += 0.17 * dip - 0.12 * (firstHop + second) + 0.13 * hit
      neck += 0.10 * coil + 0.10 * dip - 0.24 * tower - 0.36 * cock + 0.44 * (butt ? hit : 0.35 * hit)
      neck -= 0.17 * bounce
      nod += -0.12 * tower + 0.32 * cock + (butt ? 0.26 : -0.10) * hit - 0.12 * bounce + 0.12 * land
      look += near * (-0.14 * coil + 0.16 * shrug)
      self.cock += near * 0.12 * shrug
      sway.z -= 0.09 * coil + 0.06 * cock
      squash += 0.055 * coil + 0.045 * dip + 0.12 * hit + 0.09 * land - 0.035 * (firstHop + second)
      gape += 0.75 * tower + 0.40 * bounce + 0.18 * coil + (butt ? 0 : 0.2) * hit
      flare += -0.30 * coil - 0.40 * go * hold + 0.42 * tower - 0.75 * hit + 0.50 * bounce
      spread += 0.30 * tower + 0.35 * hit
      fins(tower, lift: 0.52, sweep: 0.30, curl: -0.25)
      fins(max(firstHop, second) * (1 - tower), lift: -0.26, sweep: 0.42, curl: -0.2)
      fins(hit * (butt ? 0.4 : 1), lift: -0.10, sweep: 0.62)
      fins(bounce, lift: 0.22, sweep: -0.16, curl: 0.3)
      tail += 0.22 * coil + 0.30 * dip - 0.12 * tower + 0.38 * hit
      splay += 0.25 * coil - 0.22 * (firstHop + second) + 0.30 * hit
      bob += -0.8 * dip + 1.4 * hit - 0.6 * bounce + 0.9 * land
    }

    mutating func roll(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge
      let h = b.missed ? min(37, max(0, (t - 65) * 1.23)) : b.impact
      let brace = pulse(t, 2, 18, 21, 38) * w * (1 - smooth(h, 0, 5))
      let tuck = min(1, (1 - stage.scale) / 0.46)
      let open = smooth(h, 10, 26)
      let toss = arc(h, 9, 27), crack = b.missed ? 0 : pulse(h, 7, 9, 10, 15)
      let plant = pulse(h, 24, 28, 29, 37)
      let run = smooth(t, 31, b.missed ? 65 : 92)
      let ball = max(tuck, smooth(t, 24, 40) * w) * (1 - open)
      curlUp(ball)
      spin += 2 * .pi * run + 1.1 * smooth(h, 0, 7) * (1 - open)
      rear += 0.17 * brace + 0.12 * toss - 0.08 * plant
      neck -= 0.13 * brace
      yaw -= near * 0.20 * brace
      air += (0.15 * arc(t, 24, 49) + 0.07 * arc(t, 49, 65)) * (1 - smooth(h, 0, 7)) + 0.36 * toss
      place.z += 0.30 * sin(stage.tilt) * tuck * stage.scale + 0.42 * smooth(h, 0, 6) * (1 - smooth(h, 9, 22))
      squash += 0.05 * brace + 0.10 * crack + 0.11 * plant
      gape += 0.42 * toss + 0.25 * brace
      flare -= 0.4 * brace
      fins(ball, lift: 0.50, sweep: 0.62, curl: 0.45)
      fins(toss, lift: 0.34, curl: -0.2)
      bob += plant
    }

    // The jet leaves a low fixed socket in front of the breast. Draw the
    // breath with the nose up, then tuck the chin until the open mouth is
    // down on that line, both hands set wide against the recoil.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let rings = b.move == .waterPulse
      let cold = b.move == .iceBeam || b.move == .blizzard || b.move == .sheerCold
      let storm = b.move == .blizzard || b.move == .muddyWater
      let fire: Float = rings ? 52 : cold ? 57 : b.move == .hydroPump ? 60 : 63
      let hold = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 2, 14, 17, 30) * hold
      let fill = pulse(t, 14, fire - 18, fire - 12, fire - 1) * hold
      let jet = (smooth(t, fire - 11, fire + 3) * hold + smooth(h, 0, 7) * w) * (1 - smooth(h, 11, 23))
      let slam = pulse(t, fire - 3, fire + 2, fire + 4, fire + 17) * hold
      let time = t + max(0, h)
      var kick = sin((time - fire) * (b.move == .hydroPump ? 0.46 : 0.31)) * jet
      if rings {
        kick = 0
        for i in 0..<3 {
          kick += pulse(t - 5 * Float(i), 52, 54, 54, 58) * hold * (0.75 + 0.125 * Float(i))
        }
      }
      let wash = storm ? sin((time - 88) * 0.14) * jet : 0
      let shiver = cold ? sin(time * 1.05) * (0.4 * fill + 0.6 * jet) : 0
      let ease = pulse(h, 13, 20, 23, 34), gulp = pulse(h, 22, 27, 28, 36)
      let aim = min(1, jet + 0.24 * fill)
      yaw += (1 - aim) * stage.yaw + 0.10 * wash
      sway.z += 0.05 * dip - 0.09 * fill - 0.05 * jet - 0.03 * slam - 0.012 * kick
      place.z -= 0.24 * jet
      rear += -0.05 * dip + 0.26 * fill - 0.10 * jet + 0.03 * slam + 0.10 * ease
      neck += 0.10 * dip - 0.27 * fill + 0.40 * jet - 0.03 * kick - 0.10 * ease
      nod += 0.08 * dip - 0.20 * fill + 0.17 * jet - 0.05 * slam + 0.015 * kick + 0.16 * gulp
      look += near * 0.14 * fill * (1 - jet) + 0.19 * wash
      cock += 0.012 * shiver
      hump += 0.10 * jet + 0.05 * slam
      squash += 0.03 * dip - 0.03 * fill + 0.045 * jet + 0.04 * slam + 0.03 * gulp
      swell += 0.035 * fill - 0.015 * jet
      gape += 0.42 * fill + 0.90 * jet + 0.06 * kick + 0.10 * ease
      tongue += 0.35 * fill - 0.65 * jet + 0.7 * gulp
      flare += -0.12 * dip + 0.45 * fill - 0.85 * jet - 0.12 * kick + 0.02 * shiver
      spread += 0.16 * fill + 0.26 * jet + 0.05 * kick
      twitch += 0.4 * shiver + pulse(h, 25, 28, 29, 35)
      fan += 0.5 * fill + 0.9 * jet
      tail += -0.10 * fill + 0.24 * slam + 0.10 * jet
      splay += 0.24 * jet + 0.10 * kick - 0.12 * fill
      bob += -0.5 * fill + 0.9 * slam + 0.35 * kick
    }

    // Rides its own wave: chest high and fins out like wings, banking as it
    // carves, then sends the crest home with a sweep of the flukes.
    mutating func surf(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 4, 24, 28, 46) * hold
      let ride = pulse(t, 26, 58, 74, 101) * hold
      let carve = pulse(t, 52, 73, 78, 96) * hold
      let send = pulse(t, 88, 99, 103, 122) * hold + pulse(h, 0, 4, 7, 17) * w
      let glide = smooth(t, 72, 104) * hold
      let hop = arc(h, 14, 30), land = pulse(h, 27, 31, 32, 37)
      yaw += stage.yaw + near * (0.16 * dip - 0.30 * ride + 0.52 * carve)
      bank += near * (0.09 * dip - 0.20 * ride + 0.38 * carve)
      air += 0.40 * ride + 0.16 * carve + 0.16 * hop
      pitch += 0.05 * dip - 0.17 * ride + 0.25 * carve + 0.10 * send - 0.08 * hop
      rear += -0.09 * dip + 0.33 * ride - 0.12 * carve + 0.12 * glide - 0.10 * send
      neck += 0.10 * dip - 0.15 * ride + 0.12 * send
      nod += 0.10 * dip - 0.05 * ride + 0.08 * carve + 0.08 * send
      look += near * (0.18 * ride - 0.22 * carve)
      hump += -0.15 * ride + 0.22 * send
      squash += 0.05 * dip + 0.07 * send + 0.07 * land
      gape += 0.62 * ride + 0.75 * send + 0.20 * glide
      flare += -0.5 * ride - 0.3 * carve + 0.45 * send
      spread += 0.22 * ride + 0.2 * send
      fins(ride, lift: 0.30, sweep: -0.12, curl: 0.12)
      fin(near, carve, lift: -0.36, sweep: 0.1, curl: -0.3)
      fin(-near, carve, lift: 0.42, sweep: -0.1, curl: 0.3)
      tail += 0.25 * ride - 0.42 * carve + 0.55 * send
      wag += near * (0.30 * ride - 0.55 * carve + 0.3 * send)
      splay += 0.35 * ride + 0.3 * send
      bob += -0.5 * dip + 0.7 * send + 0.8 * land
    }

    // Water moves done with the body: gather, arch through the air like a
    // porpoise and strike nose first with the fins laid back.
    mutating func breach(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let coil = pulse(t, 8, 36, 44, 62) * hold
      let leap = smooth(t, 48, 100) * hold
      let hit = pulse(h, 0, 3, 6, 15), back = arc(h, 9, 29), land = pulse(h, 26, 30, 31, 37)
      hump += 0.13 * coil + 0.10 * hit
      rear += -0.09 * coil + 0.26 * leap - 0.18 * hit + 0.16 * back
      neck += 0.12 * coil - 0.20 * leap + 0.22 * hit
      nod += 0.08 * coil - 0.04 * leap - 0.10 * back
      squash += 0.06 * coil + 0.07 * hit + 0.08 * land - 0.03 * leap
      gape += 0.3 * coil + 0.35 * leap + 0.35 * back
      flare += 0.2 * coil - 0.75 * leap - 0.3 * hit + 0.3 * back
      fins(leap, lift: -0.22, sweep: -0.55, curl: -0.1)
      fins(back, lift: 0.28, sweep: 0.1, curl: 0.2)
      tail += -0.20 * coil + 0.30 * leap + 0.35 * hit
      splay += -0.3 * leap + 0.35 * hit
      wag += near * 0.35 * sin((t + max(h, 0)) * 0.21) * leap
      bob += 0.9 * hit + 0.8 * land - 0.4 * coil
    }

    // Drops its whole weight from a full rear. Each stamp of a quake, and
    // the drumbeat that calls hail or rain, is hands first, then breast.
    mutating func stomp(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let call = b.status
      let hold = w * (1 - smooth(h, 0, 9))
      let marks: [Float] = call ? [42, 70, 101] : [56, 86]
      var tower: Float = 0, slam: Float = 0
      for (i, at) in marks.enumerated() {
        let big = call && i < 2 ? Float(0.62) : 1
        tower += big * pulse(t, at - 25, at - 9, at - 6, at) * hold
        slam += big * pulse(t, at - 3, at + 1, at + 3, at + 15) * hold
      }
      let sing = call ? pulse(t, 113, 131, 158, 183) * hold : pulse(h, 1, 7, 11, 25) * w
      let waver = sing * sin(t * 0.36)
      yaw += stage.yaw
      rear += 0.50 * tower - 0.11 * slam + 0.27 * sing
      neck += -0.16 * tower + 0.12 * slam - 0.30 * sing
      nod += 0.10 * tower + 0.10 * slam - 0.31 * sing + 0.03 * waver
      look += near * 0.08 * waver
      squash += -0.02 * tower + 0.12 * slam
      hump += 0.10 * slam
      gape += 0.25 * tower + 0.12 * slam + 0.86 * sing + 0.10 * waver
      tongue += 0.4 * sing
      flare += 0.32 * tower - 0.6 * slam + 0.42 * sing
      spread += 0.22 * tower + 0.35 * sing + 0.06 * waver
      fins(tower, lift: 0.40, sweep: 0.26, curl: -0.2)
      fan += 0.9 * slam + 0.4 * sing
      tail += -0.08 * tower + 0.50 * slam + 0.12 * sing
      splay += 0.35 * slam + 0.2 * sing
      bob += -0.5 * tower + 1.5 * slam + 0.3 * waver
    }

    // Everything else: voice, guard, sleep and tantrum.
    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let draw = pulse(t, 4, 32, 39, 61) * hold
      let show = max(b.force, pulse(t, 29, 68, 108, 171)) * hold
      let hit = pulse(h, 0, 5, 7, 15), kick = arc(h, 10, 29)
      yaw += stage.yaw
      bank += 0.5 * stage.action.z
      squash += 0.3 * max(0, stage.action.x) * w + 0.05 * b.landing
      switch b.move {
      case .defenseCurl, .protect, .harden:
        curlUp(0.42 * show)
        squash += 0.03 * show
        fins(show, lift: 0.20, sweep: 0.75, curl: 0.5)
        rear += 0.08 * draw
      case .rest, .yawn, .amnesia:
        // One enormous yawn, then the chin sinks on to its own breast.
        let yawn = pulse(t, 14, 48, 71, 96) * hold
        let doze = pulse(t, 88, 124, 165, 205) * hold
        let snore = doze * sin((t - 88) * 0.11)
        rear += 0.20 * yawn - 0.10 * doze + 0.02 * snore
        neck += -0.24 * yawn + 0.22 * doze - 0.02 * snore
        nod += -0.28 * yawn + 0.22 * doze
        cock += near * (0.08 * yawn + 0.15 * doze)
        gape += 1.05 * yawn + 0.10 * max(0, snore)
        tongue += 0.7 * yawn
        flare += 0.35 * yawn - 0.45 * doze + 0.10 * snore
        spread += 0.3 * yawn - 0.1 * doze
        fin(near, yawn, lift: 0.36, sweep: 0.1, curl: 0.4)
        squash += 0.05 * doze - 0.012 * snore
        splay += 0.3 * yawn - 0.15 * doze
      case .flail:
        let beats = sin((t - 24) * 0.27) * pulse(t, 22, 38, 118, 142) * hold
        let slap = pulse(h, 2, 7, 9, 18)
        fin(1, max(0, beats), lift: 0.72, sweep: 0.3, curl: -0.4)
        fin(-1, max(0, -beats), lift: 0.72, sweep: 0.3, curl: -0.4)
        bank += 0.10 * beats
        look -= 0.30 * beats
        cock += 0.14 * beats
        rear += 0.10 * abs(beats) - 0.12 * slap + 0.12 * kick
        gape += 0.55 * show + 0.3 * abs(beats)
        wag += 0.5 * beats
        tail += 0.3 * slap
        flare -= 0.4 * slap
        bob += beats
        place.z -= 0.3 * lane.z
      case .growl, .roar, .howl, .supersonic, .screech, .leer:
        // Arf, arf, arf. The chest pumps, the fins clap the floor.
        let voice = b.move != .leer
        var bark: Float = 0, gather: Float = 0
        if voice {
          for i in 0..<3 {
            let at = t - 24 * Float(i)
            bark += pulse(at, 57, 61, 65, 76) * hold
            gather += pulse(at, 46, 55, 56, 61) * hold
          }
        }
        rear += 0.09 * draw + 0.22 * show + 0.06 * bark - 0.06 * gather
        neck += 0.10 * draw - 0.20 * show - 0.11 * bark + 0.10 * gather
        nod += 0.10 * draw + (voice ? -0.06 : 0.22) * show - 0.13 * bark + 0.07 * gather
        gape += 0.12 * draw + (voice ? 0.14 : 0) * show + 0.86 * bark
        tongue += 0.45 * bark
        flare += -0.2 * draw + 0.24 * show + 0.32 * bark
        spread += 0.10 * show + 0.22 * bark
        squash += 0.025 * gather - 0.015 * bark
        fin(near, gather, lift: 0.26, sweep: 0.12, curl: 0.3)
        fan += 0.7 * bark
        tail += 0.30 * bark
        splay += 0.25 * bark
        bob += 0.8 * bark - 0.6 * gather
        if !voice { look += near * 0.10 * show }
      default:
        // Nose jab and fin swipe cover the contact moves taught by TM.
        let swing = pulse(t, 60, 92, 200, 260) * hold
        rear += 0.09 * draw + 0.24 * swing + 0.12 * show * (b.ranged ? 1 : 0) - 0.13 * hit + 0.12 * kick
        neck += 0.12 * draw - 0.14 * swing + 0.30 * hit - 0.12 * kick
        nod += 0.05 * draw + 0.12 * swing + 0.12 * hit
        look += near * (0.20 * swing - 0.28 * hit)
        turn += near * (0.10 * swing - 0.15 * hit)
        gape += 0.10 * draw + 0.40 * show + 0.45 * hit
        flare += -0.2 * draw + 0.2 * show - 0.5 * hit
        spread += 0.2 * hit
        fin(near, max(swing, hit), lift: 0.50 * swing - 0.10 * hit, sweep: -0.25 * swing + 0.85 * hit, curl: 0.3 * swing)
        fan += 0.4 * show
        tail += 0.2 * hit
        splay += 0.15 * show
        bob += 0.8 * hit
        if !b.ranged { place.z -= 0.35 * lane.z }
      }
    }

    // Seal weight: the blow travels through the breast into the fins, the
    // rump lifts, the fans fly forward, then hands catch and shove back.
    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        let duck = pulse(t, 47, 78, 94, 136)
        let smug = pulse(t, 100, 116, 126, 143)
        yaw += stage.yaw
        bank -= near * 0.12 * arc(t, 48, 95)
        rear -= 0.10 * duck
        neck += 0.18 * duck - 0.12 * smug
        look -= near * 0.30 * duck
        cock += near * (0.16 * duck - 0.18 * smug)
        squash += 0.05 * duck + 0.05 * pulse(t, 91, 96, 97, 109)
        gape += 0.42 * smug
        twitch += smug
        fins(arc(t, 48, 95), lift: 0.24, sweep: -0.1)
        tail += 0.3 * smug
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 7))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let crush = b.move == .rockTomb || b.move == .rockSlide || b.move == .pound || b.move == .earthquake
      let release = 1 - smooth(h, 27, 37)
      let shock = min(1, 3.6 * stage.flash) * smooth(h, 0, 2) * (1 - smooth(h, 25, 33))
      let tossed = min(1, stage.lift * 2.6) * smooth(h, 0, 9) * (1 - smooth(h, 25, 36))
      let whip = pulse(h, 4, 9, 11, 20)
      let settle = pulse(h, 15, 20, 21, 28)
      let shudder = sin((t + max(h, 0)) * 0.61) * strain
      let shake = pulse(h, 24, 28, 31, 37) * sin(h * 1.1)
      yaw += stage.yaw + near * (0.09 * brace + 0.15 * shock - 0.10 * settle)
      pitch += 0.55 * stage.tilt * release
      bank += 0.4 * stage.action.z * release + near * 0.08 * shock + 0.02 * shudder
      sway.z -= 0.06 * brace + 0.07 * strain
      rear += -0.06 * brace - 0.05 * strain + (crush ? -0.12 : 0.19) * shock - 0.07 * settle
      hump += 0.11 * whip + 0.05 * strain
      neck += 0.14 * brace + 0.13 * strain + (crush ? 0.26 : -0.26) * shock + 0.20 * whip - 0.08 * settle
      nod += 0.09 * brace + 0.08 * strain - (crush ? -0.10 : 0.25) * shock + 0.14 * whip
      look += near * (-0.10 * brace + 0.26 * shock) + 0.16 * shake
      cock += near * 0.13 * shock + 0.10 * shake + 0.04 * shudder
      squash += 0.03 * brace + 0.05 * strain + (crush ? 0.13 : 0.03) * shock + 0.07 * settle
      gape += 0.18 * strain + 0.66 * shock + 0.30 * tossed
      tongue += 0.5 * whip
      flare += -0.35 * brace - 0.35 * strain + 0.75 * shock - 0.35 * whip
      spread += -0.10 * brace + 0.30 * shock + 0.05 * shudder
      fan += 0.6 * brace + 0.8 * strain
      fins(max(shock * 0.8, tossed), lift: 0.38, sweep: 0.20, curl: 0.25)
      tail += 0.10 * brace + 0.34 * shock - 0.18 * whip + 0.2 * settle
      wag += near * 0.28 * shock
      splay += 0.18 * brace + 0.34 * shock
      bob += 1.3 * shock - 0.9 * whip + 0.5 * settle + 0.3 * shudder
      if b.knockout { faint(b.move == .vitalThrow ? h - 9 : h, stage) }
    }

    // It props itself on one fin, the fin slides out, the breast lands,
    // and the chin comes last. The fans settle a moment after that.
    mutating func faint(_ k: Float, _ stage: Pose) {
      let give = smooth(k, 9, 17)
      let fall = smooth(k, 14, 28)
      let chin = smooth(k, 20, 32)
      let thud = pulse(k, 25, 29, 30, 38), sigh = pulse(k, 31, 37, 38, 47)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      slack = fall
      to(&rear, 0.07 * (1 - fall) - 0.035 * fall, give)
      to(&neck, 0.02 + 0.27 * chin + 0.03 * thud, give)
      to(&nod, -0.20 * (1 - chin) - 0.05 * chin, give)
      to(&look, near * 0.24, fall)
      to(&cock, near * (0.06 + 0.17 * chin), give)
      to(&pitch, 0, fall)
      to(&bank, near * (0.05 * (1 - fall) + 0.095 * fall), give)
      to(&yaw, near * 0.36, fall)
      to(&squash, 0.105 * fall + 0.05 * thud - 0.02 * sigh, give)
      to(&hump, 0, fall)
      to(&gape, 0.42 * (1 - chin) + 0.13 * chin + 0.10 * sigh, give)
      to(&tongue, 0.35, chin)
      to(&flare, -0.42 + 0.25 * thud + 0.12 * sigh, chin)
      to(&spread, -0.20 + 0.15 * thud, chin)
      to(&tail, 0.18 * thud, fall)
      to(&wag, near * 0.22, fall)
      to(&splay, 0.20, fall)
      to(&bob, 1.1 * thud, give)
      for i in 0..<2 {
        // Free fins lie out flat on the floor where the slide left them.
        let lead: Float = (i == 0) == (near > 0) ? 1 : 0
        free[i] += (0 - free[i]) * give
        sweep[i] += ((lead > 0 ? -0.24 : 0.16) - sweep[i]) * fall
      }
      fan += (0.5 - fan) * fall
      place.y = 0
      air *= 1 - fall
    }

    // Rears, barks and drums both fins on the floor, then balances the
    // moment on its nose, blinking up at it.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let crouch = pulse(t, 0, 8, 10, 16)
      let leap = arc(t, 12, 36), flop = pulse(t, 33, 38, 39, 50)
      let high = pulse(t, 10, 21, 30, 40) + pulse(t, 44, 60, 118, 150)
      let nose = pulse(t, 52, 70, 112, 146)
      let bark = pulse(t, 14, 20, 30, 39) + pulse(t, 45, 49, 54, 62)
      let clapA = pulse(t, 44, 48, 49, 53) + pulse(t, 58, 62, 63, 67)
      let clapB = pulse(t, 51, 55, 56, 60) + pulse(t, 65, 69, 70, 75)
      let save = pulse(t, 78, 86, 89, 101) - pulse(t, 95, 104, 107, 122)
      air += (staged ? 0.12 : 0.34) * leap
      squash += 0.07 * crouch - 0.035 * leap + 0.11 * flop
      rear += -0.10 * crouch + 0.31 * high - 0.08 * flop
      neck += 0.14 * crouch - 0.20 * high - 0.10 * nose + 0.10 * flop
      nod += 0.10 * crouch - 0.05 * high - 0.34 * nose - 0.12 * bark
      look += near * (0.15 * save)
      cock += near * (-0.20 * save + 0.06 * bark)
      sway.x += near * 0.035 * save
      yaw += near * (staged ? 0.06 : 0.22) * leap
      gape += 0.95 * bark + 0.12 * nose
      tongue += 0.5 * bark
      flare += 0.35 * high + 0.25 * bark - 0.45 * flop
      spread += 0.20 * high + 0.18 * bark
      fins(leap, lift: 0.52, sweep: 0.12, curl: 0.3)
      fin(near, clapA, lift: 0.34, sweep: 0.2, curl: 0.35)
      fin(-near, clapB, lift: 0.34, sweep: 0.2, curl: 0.35)
      hump += 0.10 * flop
      tail += 0.30 * leap + 0.35 * flop + 0.22 * (clapA + clapB)
      splay += 0.35 * leap - 0.25 * (clapA - clapB)
      wag += near * -0.2 * save
      bob += 1.3 * flop - 0.7 * leap + 0.4 * (clapA + clapB)
    }
  }

  private static func delta(_ q: Q, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot) + shift, 1)
    return m
  }

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private static func soft(_ x: Float, _ low: Float, _ high: Float) -> Float {
    // Eases into each limit so stacked beats never meet a hard stop.
    x >= 0 ? high * tanh(x / high) : low * tanh(x / low)
  }

  private static func skin(_ joints: [RescueJoint], _ m: Motion, _ old: Motion, _ tilt: Float, lifted: Float)
    -> [M]
  {
    func pivot(_ i: Int) -> V { joints[i].pivot }
    let heading = Q(angle: m.yaw, axis: up)
    let body = heading * Q(angle: m.pitch + m.spin, axis: right) * Q(angle: m.bank, axis: forward)
    let high = 1 - min(0.24, max(-0.12, m.squash))
    let size = V(1 / sqrt(high), high, 1 / sqrt(high)) * (1 + m.swell)
    let home = V(m.place.x, 0, m.place.z)
    let lean = heading.act(m.sway)
    var root = matrix_identity_float4x4
    root.columns.0 = SIMD4(size * body.act(right), 0)
    root.columns.1 = SIMD4(size * body.act(up), 0)
    root.columns.2 = SIMD4(size * body.act(forward), 0)
    let core = pivot(0)
    root.columns.3 = SIMD4(home + lean + V(0, 0, core.z) - size * body.act(core), 1)
    var out = Array(repeating: root, count: joints.count)
    func hang(_ i: Int, _ q: Q, _ shift: V = .zero) {
      out[i] = out[joints[i].parent] * delta(q, pivot(i), shift)
    }

    // Soft tissue and fans answer the change since a few frames ago.
    let dragYaw = soft((m.yaw + m.turn + m.look) - (old.yaw + old.turn + old.look), -0.5, 0.5)
    let dragNod = soft((m.pitch - m.rear + m.neck + m.nod) - (old.pitch - old.rear + old.neck + old.nod), -0.5, 0.5)
    let dragAir = soft(m.air - old.air, -0.2, 0.2)
    let dragWag = soft((m.yaw + m.wag) - (old.yaw + old.wag), -0.5, 0.5)

    let rear = soft(m.rear, -0.52, 0.62)
    let coil = min(1, m.coil)
    hang(1, Q(angle: 0.6 * m.turn, axis: up) * Q(angle: 0.92 * coil - rear, axis: right))
    hang(2, Q(angle: 0.030 * m.bob - 0.25 * dragNod, axis: right) * Q(angle: -0.22 * dragYaw, axis: up),
      V(0, -0.030 * m.bob - 0.16 * dragAir, 0.012 * abs(m.bob)))
    let neck = soft(m.neck - 0.10 * rear, -0.46, 0.62), look = soft(m.look, -0.62, 0.62)
    hang(3, Q(angle: 0.4 * look + 0.4 * m.turn, axis: up) * Q(angle: neck + 0.76 * coil, axis: right)
      * Q(angle: 0.35 * m.cock, axis: forward))
    hang(4, Q(angle: 0.6 * look, axis: up) * Q(angle: soft(m.nod, -0.52, 0.56) + 0.56 * coil, axis: right)
      * Q(angle: 0.65 * m.cock, axis: forward))
    let gape = min(1.08, max(0, m.gape))
    hang(5, Q(angle: 0.52 * gape, axis: right), V(0, -0.012, -0.012) * gape)
    hang(6, Q(angle: -0.26 * m.tongue * min(1, gape * 2.5), axis: right))

    for s: Float in [1, -1] {
      let fan = s > 0 ? 7 : 13
      let sweep = soft(m.flare, -1.1, 0.8)
      let flick = m.twitch * (s == m.near ? 1 : -0.35)
      hang(fan, Q(angle: -s * 0.42 * sweep - 0.5 * dragYaw, axis: up)
        * Q(angle: s * (0.10 * flick + 0.35 * dragAir) - s * 0.12 * m.slack, axis: forward)
        * Q(angle: -0.45 * dragNod, axis: right))
      for i in 0..<5 {
        let k = Float(i) - 2
        let ripple = 0.055 * flick * sin(Float(i) * 1.3 + 0.6)
        let open = soft(m.spread, -0.45, 0.6) * k * -0.085
        let lag = 0.55 + 0.10 * abs(k)
        hang(fan + 1 + i, Q(angle: s * (open + ripple + 0.5 * dragAir), axis: forward)
          * Q(angle: -lag * dragYaw - s * 0.11 * sweep, axis: up) * Q(angle: -lag * dragNod, axis: right))
      }
    }

    hang(29, Q(angle: 0.35 * m.wag, axis: up) * Q(angle: soft(m.hump, -0.5, 0.4) - 1.0 * coil, axis: right))
    hang(30, Q(angle: 0.65 * m.wag - 0.5 * dragWag, axis: up) * Q(angle: m.tail * 0.55 - 0.88 * coil, axis: right))

    // Lay the hide on the floor. The lowest skinned point of the shell is
    // the contact, whichever way the animal is rolled, curled or leaning.
    let low = min(joints.surface.low(out, 0...4), joints.surface.low(out, 29...30))
    let height = max(0, m.air)
    let raise = height - low
    for i in out.indices { out[i].columns.3.y += raise }

    let aloft = smooth(m.owns ? height : height + lifted, 0.02, 0.42) * (1 - m.slack)
    for s: Float in [1, -1] { arm(&out, joints, m, s, heading, home, aloft) }
    var dip: Float = 0
    for (base, root) in [(31, V(0.14, 0, -1.04)), (33, V(-0.14, 0, -1.04)), (35, V(0, 0, -1.06))] {
      dip = min(dip, fluke(&out, joints, base, m, root, dragWag, dragAir))
    }
    // A tumbling ball rolls over its own flukes. They hold it off the floor.
    if m.coil > 0 { for i in out.indices { out[i].columns.3.y -= dip } }

    // Field.metal pitches the whole actor about the floor afterwards.
    // It also adds the stage's lift, which some moves have already spent.
    let undo = M(Q(angle: -tilt, axis: right))
    for i in out.indices {
      if m.owns { out[i].columns.3.y -= lifted }
      out[i] = undo * out[i]
    }
    return out
  }

  // Two bones from the shoulder to the knuckles. A planted hand keeps its
  // mark while the chest rides above it and the elbow gives. The fingers
  // stay flat on the floor. Loose fins swing with the chest instead.
  private static func arm(
    _ out: inout [M], _ joints: [RescueJoint], _ m: Motion, _ s: Float, _ heading: Q, _ home: V, _ aloft: Float
  ) {
    let a = s > 0 ? 19 : 24, i = s > 0 ? 0 : 1
    let shoulder = joints[a].pivot, elbow = joints[a + 1].pivot
    let knuckle = joints[a + 3].pivot
    let socket = at(out[1], shoulder)
    let l1 = distance(shoulder, elbow), l2 = distance(elbow, knuckle)
    let far = l1 + l2 - 0.006

    // Slack fins slide outward and lie down with the breast.
    var mark = home + heading.act(V(s * (0.985 + 0.05 * m.slack), 0, 0.40 + m.sweep[i] * m.slack))
    mark.y = 0.094
    let drop = socket.y - mark.y
    let across = sqrt(max(0.0025, far * far - drop * drop))
    var flat = V(mark.x - socket.x, 0, mark.z - socket.z)
    let span = length(flat)
    if span > across { flat *= across / span }
    let target = V(socket.x + flat.x, max(mark.y, socket.y - far), socket.z + flat.z)
    let line = target - socket
    let d = min(far, max(0.12, length(line)))
    let ray = normalize(line)
    // The elbow rises and trails a little aft, as a seal's does.
    var bow = heading.act(V(s * 0.25, 1, -0.45))
    bow = normalize(bow - ray * dot(bow, ray))
    let along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    let peak = sqrt(max(0, l1 * l1 - along * along))
    let bend = socket + ray * along + bow * peak
    let restA = normalize(elbow - shoulder), restB = normalize(knuckle - elbow)
    // Turn from the horizontal rest so the palm keeps facing the floor.
    func reach(_ v: V, _ rest: V) -> Q {
      let flatDir = normalize(V(v.x, 0, v.z) + heading.act(V(s, 0, 0)) * 1e-4)
      let side = heading.inverse.act(flatDir)
      let turn = Q(angle: atan2(-side.z * s, side.x * s) * 0.75, axis: up)
      let base = heading * turn
      return Q(from: base.act(rest), to: normalize(v)) * base
    }
    let armFloor = reach(bend - socket, restA)
    let handFloor = reach(socket + ray * d - bend, restB)
    let palmFloor = heading * Q(angle: -s * (0.10 + 0.3 * m.sweep[i] * m.slack), axis: up)

    let chest = Q(simd_float3x3(
      normalize(V(out[1].columns.0.x, out[1].columns.0.y, out[1].columns.0.z)),
      normalize(V(out[1].columns.1.x, out[1].columns.1.y, out[1].columns.1.z)),
      normalize(V(out[1].columns.2.x, out[1].columns.2.y, out[1].columns.2.z))))
    let lift = soft(m.lift[i] - 0.10, -0.75, 0.80), sweep = soft(m.sweep[i], -0.7, 0.72)
    let curl = soft(m.curl[i], -0.6, 0.6)
    let armFree = chest * Q(angle: -s * sweep, axis: up) * Q(angle: s * lift, axis: forward)
    let handFree = armFree * Q(angle: s * (0.7 * curl), axis: forward) * Q(angle: -s * 0.25 * sweep, axis: up)
    let palmFree = handFree * Q(angle: s * (0.5 * curl), axis: forward)

    let loose = max(aloft, smooth(m.free[i], 0.02, 0.85))
    let qa = simd_slerp(armFloor, armFree, loose)
    let qh = simd_slerp(handFloor, handFree, loose)
    let qp = simd_slerp(palmFloor, palmFree, loose)
    func set(_ j: Int, _ q: Q, _ p: V) {
      var r = M(q)
      r.columns.3 = SIMD4(p - q.act(joints[j].pivot), 1)
      out[j] = r
    }
    set(a, qa, socket)
    set(a + 1, qh, at(out[a], elbow))
    for k in 0..<3 {
      let f = Float(k) - 1
      var q = qp * Q(angle: -s * f * (-0.10 - 0.16 * m.fan), axis: up)
      let base = at(out[a + 1], joints[a + 2 + k].pivot)
      set(a + 2 + k, q, base)
      // A finger may touch the floor, never pass it.
      let z = joints[a + 2 + k].pivot.z
      let tip = at(out[a + 2 + k], V(s * 1.25, 0.31, z)).y
      let heel = at(out[a + 2 + k], V(s * 1.10, 0.272, z)).y
      let under: Float = min(tip, heel)
      if under < 0 {
        let pick: Float = s * min(0.7, -under / 0.17)
        q = Q(angle: pick, axis: heading.act(forward)) * q
        set(a + 2 + k, q, base)
      }
    }
  }

  // Outer flukes spread and trail. Every tip rests on the floor or above it.
  private static func fluke(
    _ out: inout [M], _ joints: [RescueJoint], _ base: Int, _ m: Motion, _ root: V, _ drag: Float, _ fall: Float
  ) -> Float {
    let s: Float = root.x > 0 ? 1 : root.x < 0 ? -1 : 0
    let splay = soft(m.splay - 0.5 * m.coil, -0.6, 0.6)
    let lift = -0.55 * m.coil + 0.10 * m.tail + (s == 0 ? 0.05 : 0.09) * splay - 0.5 * fall
    let q = Q(angle: -s * 0.55 * splay - 0.55 * drag, axis: up) * Q(angle: lift, axis: right)
    let trail = Q(angle: -s * 0.35 * splay - 0.75 * drag, axis: up) * Q(angle: 0.24 * m.tail - 0.45 * m.coil - 0.8 * fall, axis: right)
    let points: [(Int, V)] = s == 0
      ? [(0, V(0, 0.0, -1.44)), (1, V(0, 0.004, -1.52)), (1, V(0, 0.017, -1.598))]
      : [(0, V(s * 0.33, 0.045, -1.27)), (1, V(s * 0.45, 0.016, -1.42)), (1, V(s * 0.61, 0.045, -1.51))]
    var rise: Float = 0, low: Float = 0
    for _ in 0..<3 {
      // Positive pitch lowers the nose end, so it raises what lies behind.
      out[base] = out[30] * delta(Q(angle: rise, axis: right) * q, joints[base].pivot)
      out[base + 1] = out[base] * delta(trail, joints[base + 1].pivot)
      let y = points.map { at(out[base + $0.0], $0.1).y }.min()!
      low = y
      if m.air < 0.02 && m.tail < 0.05 || y < 0 { rise += max(-0.16, min(0.7, -y / 0.42)) } else { break }
      if abs(y) < 0.002 { break }
    }
    return low
  }

  private static func compose(
    _ hero: Bool, _ tick: Int, _ shot: BattleBeat?, _ stage: Pose, arrival: Float?, arrivalEnd: Float,
    cheer: Float, proud: Bool
  ) -> Motion {
    let side: Float = hero ? 1 : -1
    var m = Motion(near: -side)
    var busy: Float = 0
    var victory = cheer
    if let b = shot {
      let along = SIMD2<Float>(0.8, -0.6) * side
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      let commit = smooth(b.contact ?? 0, 0, 3)
      busy = max(smooth(b.age, 0, 18) * w, commit) * (1 - smooth(b.impact, 20, 37))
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
          m.breach(b, lane, w)
        case .earthquake, .magnitude, .hail, .rainDance, .rockTomb, .rockThrow, .rockSlide:
          m.stomp(b, stage, w)
          m.owns = true
        default:
          m.perform(b, stage, lane, w)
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
    // The winner keeps its chest up through the result page.
    if proud {
      let p = shot.map { smooth($0.impact, 67, 87) } ?? 1
      m.rear += 0.17 * p
      m.neck -= 0.12 * p
      m.flare += 0.25 * p
      m.spread += 0.15 * p
      m.yaw += 0.22 * p
      busy = max(busy, 0.45 * p)
    }
    m.idle(tick, 1 - busy)
    // A long animal sits back from its mark, so its whiskers clear the foe.
    m.place.z -= 0.22
    m.yaw += (hero ? -0.30 : 0.15) * (1 - busy)
    return m
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 342, joints.count == 37, joints[4].name == "Head", joints[7].name == "LFan",
      joints[19].name == "LArm", joints[36].name == "MFlukeTip"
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
    func pose(_ ago: Float) -> (Motion, Pose) {
      let (shot, raw) = beat(ago)
      var stage = raw
      // The flash arrives in one frame. That much blubber takes four to follow.
      if shot?.contact != nil {
        for k in 1...3 { stage.flash += beat(ago + Float(k)).1.flash }
        stage.flash *= 0.25
      }
      let m = compose(hero, max(0, event.tick - Int(ago)), shot, stage, arrival: arrival.map { $0 - ago },
        arrivalEnd: hero ? 7 : 23, cheer: cheer > 0 ? max(0.01, cheer - ago) : 0, proud: proud)
      return (m, stage)
    }
    var (m, stage) = pose(0)
    var (last, _) = pose(5)
    // Leave the stage's own turn and the finishing spring to the stage.
    m.yaw -= stage.yaw
    last.yaw -= stage.yaw
    let turn = Q(angle: -stage.yaw, axis: up)
    m.place = turn.act(m.place)
    let scale = max(0.1, stage.scale)
    m.air /= scale
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, m, last, stage.tilt + 0.12 * (crouch - spring), lifted: stage.lift / scale)
  }
}
