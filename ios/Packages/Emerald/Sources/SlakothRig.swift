import simd

// National 287 is Emerald 364, on the 58 joint bind from skin287.mjs.
// Written in attack lane coordinates: +Z to the opponent, near is the flank
// that faces the camera. A Slakoth lies on its belly and would like to stay
// there. It winds up slowly, lets its own weight do the hitting, and is on the
// floor again before the arms arrive. Pads and claws hold their marks on the
// turf and only move by dragging one limb after another.
enum SlakothRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  // Cells of the painted eye and mouth sheets, four to a row.
  private enum Eyes: Int { case lazy = 0, shut, stern, glad, wince, sad }
  private enum Mouth: Int { case flat = 0, smirk, wide, wobble, round }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // What a full belly does after a drop. Starts and ends at rest.
  private static func wobble(_ t: Float, _ period: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    return sin(2 * .pi * t / period) * (1 - t / life) * (1 - t / life)
  }

  private static func soft(_ x: Float, _ low: Float, _ high: Float) -> Float {
    x >= 0 ? high * tanh(x / high) : low * tanh(x / low)
  }

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> Q {
    Q(angle: yaw, axis: up) * Q(angle: pitch, axis: right) * Q(angle: bank, axis: forward)
  }

  // Wrist position off the floor mark, X outward. A planted hand (free 0)
  // keeps X and Z as its print and lies flat. A free one trails its forearm.
  private struct Hand {
    var at = V(0.99, 0.124, 0.80)
    var free: Float = 0
    var cock: Float = 0  // Claws up from the line of the forearm.
    var turn: Float = -0.12  // Outward.
    var fan: Float = 0
    var curl: Float = 0

    mutating func aim(_ p: V, cock c: Float = 0, turn y: Float = 0, curl k: Float = 0, _ w: Float) {
      at += (p - at) * w
      cock += (c - cock) * w
      turn += (y - turn) * w
      curl += (k - curl) * w
      free += (1 - free) * w
    }

    mutating func lay(_ x: Float, _ z: Float, turn y: Float = -0.12, _ w: Float) {
      at += (V(x, 0.124, z) - at) * w
      turn += (y - turn) * w
    }
  }

  private struct Motion {
    let near: Float
    var place = V.zero  // Added to the stage's own travel.
    var air: Float = 0
    var own: Float = 0  // How much of the stage's lift is replaced by air.
    var yaw: Float = 0
    var pitch: Float = -0.03  // Hips. Positive bows toward the opponent.
    var arch: Float = 0  // Spine, spread over belly and chest. Positive hunches.
    var twist: Float = 0
    var bank: Float = 0
    var sink: Float = 0.10
    var squash: Float = 0
    var breath: Float = 0
    // The head keeps its own level, whatever the back is doing.
    var nod: Float = -0.10
    var look: Float = 0
    var tip: Float = 0
    var jaw: Float = 0
    var sniff: Float = 0
    var perk: Float = 0  // Tufts up, or flat when negative.
    var lead = Hand()  // Near arm.
    var trail = Hand(at: V(0.90, 0.124, 0.87))
    var rake: Float = 0  // Near claws on a point of the lane.
    var mark = V.zero
    var seat: Float = 0  // Hind legs round to the front.
    var kick = SIMD2<Float>(0, 0)  // Near and far hind foot, off the floor.
    var flail: Float = 0  // Hind legs with no floor under them.
    var limp: Float = 0
    var eyes = Eyes.lazy
    var mouth = Mouth.flat

    mutating func show(_ e: Eyes, _ m: Mouth? = nil, when on: Bool) {
      guard on else { return }
      eyes = e
      if let m { mouth = m }
    }

    // Up on the haunches with the spine straight. The head stays level.
    mutating func rear(_ w: Float) {
      pitch -= 0.72 * w
      arch -= 0.34 * w
      sink -= 0.035 * w
    }

    // The whole mouth, then nothing for a while.
    mutating func gape(_ w: Float) {
      jaw += w
      nod -= 0.30 * w
      perk -= 0.5 * w
      show(.shut, .round, when: w > 0.22)
      show(.shut, .wide, when: w > 0.55)
    }

    // Twelve seconds of very little. It watches, loses the fight against its
    // own eyelids until the chin is on the floor, starts awake, sees to an
    // itch behind the cheek and yawns about it.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float((tick + (near < 0 ? 0 : 407)) % 720)
      let slow = Float(tick % 144) * (2 * .pi / 144)
      breath += (0.5 - 0.5 * cos(slow)) * w
      nod -= 0.018 * sin(slow - 0.5) * w

      let glance = pulse(t, 30, 58, 104, 136)
      look += near * 0.36 * glance * w
      tip += near * 0.07 * glance * w

      // Three losing rounds with sleep, each lower than the last.
      let a = pulse(t, 140, 172, 176, 188), b = pulse(t, 190, 224, 230, 242), c = pulse(t, 246, 296, 356, 363)
      let snore = sin((t - 296) * 0.105) * pulse(t, 296, 306, 346, 356)
      nod += (0.13 * a + 0.21 * b + 0.27 * c - 0.02 * snore) * w
      arch += (0.03 * a + 0.05 * b + 0.10 * c) * w
      tip -= near * (0.05 * b + 0.17 * c) * w
      sink += 0.03 * c * w
      perk -= 0.55 * c * w
      let start = pulse(t, 355, 361, 368, 392)
      nod -= 0.13 * start * w
      arch -= 0.08 * start * w
      // The chin comes up first. Let the flattened tufts catch up on the hold.
      perk += 0.9 * pulse(t, 356, 365, 370, 392) * w
      let blear = pulse(t, 366, 372, 398, 410)
      look += near * 0.10 * wobble(t - 368, 18, 40) * w

      // Weight onto the far elbow, then the claws come round to the cheek.
      let lean = pulse(t, 408, 432, 500, 526), raise = pulse(t, 414, 444, 494, 522)
      let rub = sin((t - 446) * 0.42) * pulse(t, 444, 450, 486, 494)
      bank -= near * 0.10 * lean * w
      place.x -= near * 0.045 * lean * w
      twist += near * 0.10 * lean * w
      tip += near * (0.25 * raise + 0.035 * rub) * w
      look -= near * 0.12 * raise * w
      nod += 0.04 * raise * w
      lead.aim(V(0.70, 0.50 + 0.040 * rub, 0.66 - 0.035 * rub), cock: 0.55 + 0.25 * rub, turn: -1.05, curl: 0.35, raise * w)
      kick.x += 0.035 * max(0, rub) * w
      perk += 0.18 * rub * w

      let fill = pulse(t, 560, 596, 622, 650)
      rear(0.24 * fill * w)
      tip += near * 0.10 * fill * w
      squash -= 0.04 * fill * w
      trail.at.z += 0.10 * fill * w
      trail.fan += 0.5 * fill * w
      lead.fan += 0.5 * fill * w
      let spent = pulse(t, 640, 668, 676, 704)
      nod += 0.09 * spent * w
      sink += 0.012 * spent * w
      for at: Float in [118, 402, 540] { sniff += (pulse(t, at, at + 3, at + 4, at + 8) + pulse(t, at + 9, at + 12, at + 13, at + 18)) * w }

      jaw += fill * w
      nod -= 0.30 * fill * w
      perk -= 0.5 * fill * w
      guard w > 0.6 else {
        return
      }
      show(.shut, .round, when: fill > 0.22)
      show(.shut, .wide, when: fill > 0.55)
      show(.shut, .flat, when: t >= 178 && t < 186 || t >= 222 && t < 236)
      show(.shut, .wobble, when: c > 0.45)
      show(.sad, .round, when: start > 0.3)
      show(.lazy, .wobble, when: blear > 0.5)
      show(.glad, .smirk, when: raise > 0.75)
      show(.lazy, .smirk, when: spent > 0.4)
      for b: Float in [20, 100, 134, 398, 536, 690] { show(.shut, when: t >= b && t < b + 5) }
    }

    // Falls out of the ball flat, limbs everywhere, and stays that way.
    mutating func arrive(_ t: Float, _ end: Float) {
      let fall = 1 - smooth(t, -14, -1), flat = pulse(t, -2, 1, 4, max(9, end * 0.8))
      for k in [\Motion.lead, \Motion.trail] {
        self[keyPath: k].aim(V(1.10, 0.62, 0.30), cock: 0.4, turn: 0.3, fall)
        self[keyPath: k].fan += 0.8 * flat
        self[keyPath: k].at.x += 0.10 * flat
      }
      flail += fall
      arch -= 0.20 * fall
      squash += 0.20 * flat + 0.06 * wobble(t - 4, 11, 26)
      sink += 0.02 * flat
      nod += -0.20 * fall + 0.20 * flat
      perk += 0.9 * fall - 0.5 * flat
      show(.shut, .flat, when: t <= -3)
      show(.wince, .wobble, when: t > -3 && t < end * 0.55)
    }

    // --------------------------------------------------------- attacks

    // One arm goes up as if to stretch. When the damage lands it simply
    // stops holding the arm up, and the rest of it follows the claws down.
    mutating func swipe(_ b: BattleBeat, _ lane: V, _ w: Float, both: Bool) {
      let c = Cue(b, w), edge: Float = 0.26
      let near = self.near
      approach(c, lane, edge: edge, strike: both ? 0.55 : 0.50, home: c.home)
      let hold = c.coil * (1 - c.swing)
      // Reach the top late: the paw drags behind the shoulder.
      let hang = smooth(c.t, b.missed ? 52 : 118, b.missed ? 74 : 168) * c.live * (1 - c.swing)
      let tremble = sin(b.age * 0.55) * hang
      rear(0.88 * hold * (1 - c.fire))
      twist += near * (both ? 0 : 0.42) * (0.8 * hold - 1.15 * c.follow)
      bank += near * (both ? 0 : 0.10) * (c.follow - hold)
      nod += -0.05 * hold + 0.17 * c.follow
      look -= near * 0.16 * hold
      tip += near * (0.10 * hold - 0.14 * c.follow)
      squash += -0.05 * hold + 0.13 * c.flop + 0.05 * wobble(c.land - 7, 11, 24)
      sink += 0.03 * c.flop
      arch += 0.20 * c.follow
      perk += 0.4 * hold - 0.8 * c.follow
      breath += 0.8 * hold

      let high = V(0.78, 1.70 + 0.02 * tremble, -0.12)
      lead.aim(V(0.74, 0.92, 0.30), cock: -0.35, turn: 0.1, curl: 0.3, hold)
      lead.aim(high, cock: 0.30 + 0.05 * tremble, turn: 0.1, curl: -0.2, hang)
      lead.fan += 0.5 * hang
      if both {
        trail.aim(V(0.74, 0.92, 0.30), cock: -0.35, turn: 0.1, curl: 0.3, hold)
        trail.aim(V(high.x, high.y - 0.03, high.z), cock: 0.30, turn: 0.1, curl: -0.2, hang)
        trail.aim(V(0.34, 0.60, 1.25), cock: -0.2, turn: -0.2, curl: 0.2, c.drop)
        trail.at += V(0.10, 0.34, 0.20) * arc(c.fire, 0, 1)
        trail.lay(0.62, 0.98, smooth(c.land, 1, 8) * (1 - c.home))
      } else {
        trail.lay(0.84, 0.74, hold)
      }
      if b.missed {
        lead.aim(V(0.20, 0.30, 0.98), cock: -0.4, turn: -0.5, curl: 0.4, c.swing)
      } else {
        // Down the front of the target, never through it.
        let through = smooth(c.land, 0, 6)
        let hit = V(near * 0.21, 0.66, 1.80), end = V(near * 0.02, 0.05, 1.62)
        mark = hit + (end - hit) * through - lane
        mark.z += 0.05 * arc(c.land, 0, 6)
        lead.aim(V(0.40, 0.70, 1.15), cock: -0.15, turn: -0.2, curl: 0.3, c.drop)
        lead.at += V(0.10, 0.34, 0.30) * arc(c.fire, 0, 1)
        rake = smooth(c.fire, 0.55, 1) * (1 - smooth(c.land, 6, 13))
        lead.free *= 1 - smooth(c.land, 6, 14)
        lead.lay(0.72, 1.0, smooth(c.land, 6, 13) * (1 - c.home))
      }
      show(.lazy, .round, when: hold > 0.3)
      show(.shut, .round, when: hang > 0.2 && hang < 0.8)
      show(.stern, .flat, when: hang >= 0.8)
      show(.stern, .wide, when: c.fire > 0.1 && c.land < 9)
      show(.shut, .flat, when: c.land >= 9 && c.land < 22)
      show(.lazy, .smirk, when: c.land >= 22 && c.land < 60)
    }

    // Everything else at close range is done lying down, only faster. Arms
    // back, belly on the turf, head first. A body slam gets some height.
    mutating func slide(_ b: BattleBeat, _ lane: V, _ w: Float, tall: Float) {
      let c = Cue(b, w), near = self.near
      approach(c, lane, edge: 0.62, strike: 1.13 - 0.06 * tall, home: smooth(c.land, 2, 17))
      let hold = c.coil * (1 - c.swing), dart = max(c.fire * (1 - smooth(c.land, 5, 13)), c.swing)
      let hit = pulse(c.land, 0, 2, 5, 13), back = arc(c.land, 3, 17), plop = pulse(c.land, 15, 18, 21, 34)
      let wiggle = sin(b.age * 0.34) * hold
      // Haunches up like a cat that has read about it.
      place.z -= 0.13 * hold * (1 - c.fire)
      pitch += 0.25 * hold * (1 - c.fire) - 0.14 * tall * dart + 0.06 * dart
      bank += 0.055 * wiggle
      place.x += 0.022 * wiggle
      sink += -0.075 * hold * (1 - c.fire) + 0.04 * plop
      arch += -0.10 * hold - 0.16 * dart - 0.20 * back
      squash += 0.05 * hold - 0.07 * dart + 0.16 * hit + 0.17 * plop + 0.05 * wobble(c.land - 18, 11, 24)
      nod += 0.05 * hold + 0.20 * dart * (1 - tall) - 0.38 * back + 0.13 * plop
      tip += near * 0.11 * back
      air += (0.07 + 0.56 * tall) * sin(.pi * 0.72 * c.fire) * (1 - smooth(c.land, 0, 5 + 3 * tall)) + 0.20 * back + 0.10 * arc(b.age, 76, 98) * (b.missed ? 1 : 0)
      perk += 0.5 * hold - 1.0 * dart + 0.9 * hit - 0.4 * plop
      flail += max(dart, back)
      for k in [\Motion.lead, \Motion.trail] {
        self[keyPath: k].lay(0.80, 0.66, hold)
        self[keyPath: k].aim(V(0.95 - 0.25 * tall, 0.36 + 0.30 * tall, -0.26 + 0.72 * tall), cock: 0.2, turn: 0.2 + 0.5 * (1 - tall), smooth(dart, 0.1, 0.8))
        self[keyPath: k].aim(V(1.12, 0.62, 0.42), cock: 0.5, turn: 0.3, back)
        // Land on the elbows, well short of whatever it just ran into.
        self[keyPath: k].lay(0.90, 0.52, smooth(c.land, 4, 14) * (1 - smooth(c.land, 24, 38)))
        self[keyPath: k].fan += 0.7 * max(back, plop)
      }
      show(.stern, .flat, when: hold > 0.3)
      show(.shut, .flat, when: dart > 0.35)
      show(.wince, .wobble, when: c.land >= 0 && c.land < 17)
      show(.shut, .flat, when: c.land >= 17 && c.land < 27)
      show(.lazy, .smirk, when: c.land >= 27 && c.land < 60)
    }

    // Gets as close as the stage says, but waits where it still has room.
    private mutating func approach(_ c: Cue, _ lane: V, edge: Float, strike: Float, home: Float) {
      own = 1
      guard !c.missed else {
        // The stage runs a miss right through the spot. Pull up in front of it.
        let far = edge + 0.12
        if lane.z > far { place.z += far + 0.20 * tanh((lane.z - far) / 0.20) - lane.z }
        return
      }
      let short = lane.z > edge ? edge + 0.15 * tanh((lane.z - edge) / 0.15) : lane.z
      let wait = short + (strike - short) * c.fire
      place.z += wait + (short - wait) * home - lane.z
      place.x -= lane.x * (1 - home)
    }

    // -------------------------------------------------- from a distance

    // Anything that has to come out of a Slakoth comes out as a yawn that
    // got out of hand.
    mutating func breathe(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 12, 28))
      let draw = pulse(t, 8, 56, 74, 92) * hold
      let blow = smooth(t, 86, 97) * hold * (1 - smooth(h, 8, 18))
      let shake = sin((t + max(0, h)) * 1.05) * blow
      rear(0.42 * draw + 0.34 * blow)
      nod += -0.30 * draw - 0.12 * blow + 0.012 * shake
      breath += 1.7 * draw
      squash += -0.05 * draw + 0.05 * blow
      arch += 0.07 * blow
      place.z += -0.07 * blow + 0.003 * shake
      sink += 0.02 * blow
      jaw += 0.35 * draw + 1.0 * blow + 0.06 * shake
      perk += 0.5 * draw - 0.9 * blow + 0.08 * shake
      lead.lay(0.90, 0.92, turn: 0.1, max(draw, blow))
      trail.lay(0.90, 0.86, turn: 0.1, max(draw, blow))
      lead.fan += 0.6 * blow
      trail.fan += 0.6 * blow
      let spent = pulse(h, 16, 22, 30, 38)
      nod += 0.18 * spent
      show(.shut, .round, when: draw > 0.3)
      show(.stern, .wide, when: blow > 0.35)
      show(.shut, .wobble, when: spent > 0.3)
    }

    // Both paws up, both paws down. The ground does the rest.
    mutating func thump(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact, hold = w * (1 - smooth(h, 14, 30))
      let drops: [Float] = [66, 118, 170, 222]
      for (i, at) in drops.enumerated() where h < 0 || t >= at {
        let lift = pulse(t, at - 38, at - 12, at - 7, at) * hold, land = pulse(t, at - 1, at + 1, at + 4, at + 15) * hold
        let size: Float = i == 0 ? 1 : 0.8
        rear(0.80 * lift * size)
        for k in [\Motion.lead, \Motion.trail] {
          self[keyPath: k].aim(V(0.66, 1.32, 0.02), cock: 0.3, turn: 0.05, lift * size)
          self[keyPath: k].lay(0.62, 0.98, turn: -0.3, land)
          self[keyPath: k].fan += 0.7 * land
        }
        squash += 0.15 * land + 0.04 * wobble(t - at - 4, 10, 22) * hold
        nod += -0.08 * lift + 0.16 * land
        perk += 0.6 * lift - 0.9 * land
        show(.lazy, .round, when: lift > 0.3)
        show(.wince, .flat, when: land > 0.3)
      }
    }

    // ------------------------------------------------------- lying about

    // On the marks of the breath that floats away from it.
    mutating func yawn(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let tuck = pulse(t, 4, 34, 40, 60) * w, fill = pulse(t, 38, 75, 84, 112) * w
      let after = pulse(t, 104, 122, 150, 200) * w
      nod += 0.20 * tuck
      arch += 0.08 * tuck
      rear(0.62 * fill)
      gape(1.25 * fill)
      nod += 0.10 * fill
      breath += 1.4 * fill
      tip += near * 0.08 * fill
      lead.aim(V(1.02, 0.86, 0.55), cock: 0.5, turn: 0.35, pulse(t, 46, 78, 90, 116) * w)
      lead.fan += fill
      trail.lay(0.82, 0.80, fill)
      nod += 0.24 * after
      sink += 0.02 * after
      tip -= near * 0.12 * after
      perk -= 0.5 * after
      let smack = pulse(t, 124, 128, 130, 134) + pulse(t, 138, 142, 144, 148)
      jaw += 0.25 * smack
      show(.shut, .flat, when: tuck > 0.4)
      show(.shut, .flat, when: after > 0.3)
      show(.shut, .round, when: smack > 0.4)
      show(.lazy, .smirk, when: t > 170 && after > 0.01)
    }

    // Folds its arms, puts its head on them and is gone.
    mutating func sleep(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let fold = pulse(t, 10, 40, end - 40, end - 14) * w, doze = pulse(t, 34, 66, end - 42, end - 24) * w
      let snore = sin((t - 66) * 0.10) * pulse(t, 60, 72, end - 52, end - 42) * w
      let wake = pulse(t, end - 36, end - 28, end - 22, end - 6) * w
      lead.lay(0.40, 0.86, turn: -0.95, fold)
      trail.lay(0.50, 0.98, turn: -1.05, fold)
      nod += 0.17 * doze - 0.05 * snore - 0.12 * wake
      tip += near * 0.20 * doze
      look += near * 0.16 * doze
      sink += 0.03 * doze
      squash += 0.05 * doze - 0.035 * snore
      breath += 0.7 * snore
      jaw += 0.12 * max(0, snore)
      perk += -0.7 * doze + 0.2 * snore + 0.8 * wake
      kick.x += 0.03 * pulse(t, 118, 122, 124, 130) * w
      show(.lazy, .round, when: fold > 0.3)
      show(.shut, .flat, when: doze > 0.3)
      show(.shut, .round, when: snore > 0.25)
      show(.lazy, .smirk, when: wake > 0.3)
    }

    // What was it doing? One claw to the temple while it tries to recall.
    mutating func forget(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let think = pulse(t, 12, 44, 124, 142) * w
      let cant = pulse(t, 67, 78, 80, 94) - 0.92 * pulse(t, 80, 94, 96, 110) + 0.65 * pulse(t, 96, 110, 113, 125)
      let pop = pulse(t, 128, 138, 152, 176) * w
      rear(0.40 * think + 0.52 * pop)
      let rub = sin(t * 0.36) * think
      lead.aim(V(0.74, 0.80 + 0.035 * rub, 0.58 - 0.03 * rub), cock: 0.60 + 0.2 * rub, turn: -0.95, curl: 0.35, think)
      lead.aim(V(0.98, 1.05, 0.40), cock: 0.5, turn: 0.2, pop)
      lead.fan += 0.8 * pop
      tip += near * (0.12 * think + 0.13 * cant * w)
      look += near * 0.12 * cant * w
      nod += -0.10 * think - 0.10 * pop
      perk += -0.3 * think + 1.0 * pop
      show(.lazy, .wobble, when: think > 0.3)
      show(.shut, .wobble, when: t >= 88 && t < 94)
      show(.glad, .wide, when: pop > 0.35)
    }

    // Chin down, both arms over the head. Come back later.
    mutating func hide(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end: Float = b.status ? b.statusDuration : 250, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let cover = pulse(t, 12, 32, end - 62, end - 36) * hold, peek = pulse(t, end - 96, end - 86, end - 74, end - 64) * hold
      nod += 0.22 * cover - 0.15 * peek
      arch += 0.12 * cover
      sink += 0.03 * cover
      squash += 0.09 * cover + 0.05 * wobble(t - 31, 11, 30) * w
      lead.aim(V(0.66, 0.80 + 0.08 * peek, 0.52), cock: 0.10, turn: -0.75, curl: 0.5, cover)
      trail.aim(V(0.62, 0.84, 0.44), cock: 0.10, turn: -0.75, curl: 0.5, cover)
      perk -= 0.9 * cover
      look += near * 0.12 * peek
      show(.wince, .flat, when: cover > 0.35)
      show(.lazy, .flat, when: peek > 0.45)
    }

    // A long complaint, with the flat of one paw for emphasis.
    mutating func moan(_ b: BattleBeat, _ w: Float) {
      let t = b.age, show = pulse(t, 14, 44, 152, 190) * w, quiet = b.move == .leer || b.move == .attract
      nod += -0.12 * show
      rear(0.22 * show)
      if quiet {
        let creep = pulse(t, 58, 100, 142, 180) * w
        look += near * 0.10 * creep
        tip += near * 0.20 * creep
        nod += 0.12 * creep
        self.show(b.move == .attract ? .glad : .stern, .smirk, when: creep > 0.3)
        return
      }
      for at: Float in [58, 88, 118] {
        let lift = pulse(t, at - 20, at - 7, at - 4, at) * w, slap = pulse(t, at - 1, at + 1, at + 4, at + 14) * w
        lead.aim(V(0.86, 0.56, 0.72), cock: 0.55, turn: 0, lift)
        lead.fan += 0.8 * slap
        squash += 0.045 * slap
        nod += 0.09 * slap
        perk += 0.5 * lift - 0.4 * slap
        sniff += slap
      }
      let voice = pulse(t, 60, 78, 128, 152) * w
      jaw += 0.75 * voice
      tip += near * 0.06 * sin(t * 0.11) * voice
      self.show(.stern, .flat, when: show > 0.3)
      self.show(.stern, .wide, when: voice > 0.4)
    }

    // Sits up for once. Arms out, face to the sky, claws spread.
    mutating func stretch(_ up: Float, _ sway: Float) {
      rear(1.05 * up)
      seat += up
      nod -= 0.14 * up
      breath += 1.2 * up
      squash -= 0.05 * up
      lead.aim(V(0.98, 1.34 + 0.05 * sway, 0.02), cock: 0.35, turn: 0.1, up)
      trail.aim(V(0.98, 1.30 - 0.05 * sway, 0.02), cock: 0.35, turn: 0.1, up)
      lead.fan += 0.9 * up
      trail.fan += 0.9 * up
      bank += near * 0.05 * sway * up
      tip -= near * 0.10 * sway * up
      perk += 0.5 * up
    }

    mutating func bask(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let gather = pulse(t, 6, 26, 32, 46) * w, open = pulse(t, 36, 70, end - 62, end - 30) * w
      sink += 0.02 * gather
      squash += 0.05 * gather
      nod += 0.10 * gather
      stretch(open, sin((t - 40) * 0.085))
      let flop = pulse(t, end - 34, end - 28, end - 24, end - 8) * w
      squash += 0.10 * flop
      nod += 0.08 * flop
      show(.shut, .flat, when: gather > 0.4)
      show(.shut, .round, when: open > 0.25)
      show(.glad, .smirk, when: open > 0.8)
    }

    // --------------------------------------------------------- receiving

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      if b.missed {
        // Rolls its weight out of the way and pretends that was the plan.
        let roll = pulse(t, 46, 66, 84, 106), smug = pulse(t, 98, 112, 126, 143)
        yaw += 0.4 * stage.yaw
        bank += near * 0.16 * roll
        own = 0.75
        sink += 0.02 * roll
        tip += near * (0.14 * roll - 0.10 * smug)
        for k in [\Motion.lead, \Motion.trail] { self[keyPath: k].fan += 0.6 * roll }
        perk += 0.6 * roll
        show(.sad, .round, when: t > 42 && t < 92)
        show(.lazy, .smirk, when: smug > 0.35)
        return
      }
      if b.move == .yawn {
        // Nobody catches one faster.
        let fill = pulse(t, 128, 154, 162, 178) * w, doze = pulse(t, 164, 182, 192, 212) * w
        rear(0.24 * fill)
        gape(fill)
        nod += 0.25 * doze
        show(.shut, .flat, when: doze > 0.3)
        return
      }
      let h = b.impact - SlakothRig.delay(b, giving: false)
      let live = 1 - smooth(h, 27, 37)
      own = 0.6
      yaw += 0.6 * stage.yaw
      pitch += 0.55 * stage.tilt * live
      bank += 0.4 * stage.action.z * live
      // It sees the blow coming and gets as far as closing its eyes.
      let brace = smooth(b.performanceAge, 60, 130) * w * (1 - smooth(h, 0, 4))
      let strain = b.pressure * w * (1 - smooth(h, 2, 20))
      let shudder = sin((t + max(0, h)) * 0.62) * strain
      let hurts = b.contact != nil && !b.status
      let hit = hurts ? pulse(h, 0, 2, 5, 14) : 0, reel = hurts ? pulse(h, 1, 6, 11, 23) : 0
      let plop = hurts && !b.knockout ? pulse(h, 19, 23, 26, 37) : 0
      nod += 0.10 * brace + 0.07 * strain - 0.42 * reel + 0.15 * plop
      arch += 0.06 * brace - 0.24 * reel
      sink += 0.015 * brace + 0.02 * plop
      squash += 0.05 * brace + 0.16 * hit + 0.13 * plop + (hurts ? 0.05 * wobble(h - 6, 11, 30) : 0)
      tip += near * 0.24 * reel + 0.05 * shudder
      look += near * 0.22 * reel
      place.x += 0.007 * shudder
      lead.aim(V(1.08, 0.62, 0.52), cock: 0.55, turn: 0.35, reel)
      trail.aim(V(1.02, 0.48, 0.64), cock: 0.45, turn: 0.25, 0.85 * reel)
      for k in [\Motion.lead, \Motion.trail] {
        self[keyPath: k].fan += 0.6 * plop
        self[keyPath: k].at.x -= 0.10 * brace * (1 - self[keyPath: k].free)
      }
      jaw += 0.55 * reel
      perk += -0.4 * brace + 1.0 * hit + 0.4 * reel - 0.5 * plop
      flail += reel
      show(.sad, .flat, when: brace > 0.3)
      show(.wince, .wobble, when: brace > 0.8)
      show(.sad, .wobble, when: strain > 0.3)
      show(.wince, .wide, when: hurts && h >= 0 && h < 16)
      show(.shut, .wobble, when: hurts && h >= 16 && h < 25)
      show(.sad, .flat, when: hurts && h >= 25 && h < 38)
      if b.knockout { faint(b.impact) }
    }

    // It has been waiting all day for an excuse. The arms go first, then the
    // chin, then it rolls a little onto the far flank and lets out the air.
    mutating func faint(_ k: Float) {
      let give = smooth(k, 10, 20), drop = smooth(k, 17, 27), settle = smooth(k, 28, 46)
      let sway = pulse(k, 9, 14, 17, 25)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      own = max(own, give)
      to(&air, 0, give)
      to(&pitch, -0.30 * sway + 0.01 * drop, give)
      to(&arch, -0.20 * sway + 0.05 * drop, give)
      to(&nod, -0.24 * sway + 0.20 * drop, give)
      to(&bank, near * (0.10 * sway - 0.09 * settle), give)
      to(&tip, near * (0.12 * sway - 0.46 * settle), give)
      to(&look, near * 0.24 * settle, give)
      to(&yaw, near * 0.16 * settle, give)
      let bounce = pulse(k, 25, 28, 30, 42)
      to(&squash, 0.10 * drop + 0.15 * bounce + 0.05 * wobble(k - 30, 12, 34) + 0.03 * settle, give)
      to(&sink, 0.10 + 0.035 * drop, give)
      to(&breath, -0.8 * settle, give)
      to(&jaw, 0.5 * sway + 0.35 * bounce, give)
      to(&perk, 0.8 * bounce - 0.9 * settle, give)
      to(&flail, 0, give)
      let up = pulse(k, 8, 15, 18, 27)
      lead.free *= 1 - give
      trail.free *= 1 - give
      lead.lay(1.14, 0.62, turn: 0.42, drop)
      trail.lay(0.92, 0.96, turn: -0.05, drop)
      lead.aim(V(0.98, 0.70, 0.52), cock: 0.4, turn: 0.2, up)
      trail.aim(V(0.94, 0.52, 0.66), cock: 0.4, turn: 0.2, 0.8 * up)
      lead.fan += 0.5 * drop
      trail.fan += 0.5 * drop
      limp = settle
      show(.wince, .wide, when: k < 15)
      show(.sad, .wobble, when: k >= 15 && k < 22)
      show(.shut, .wide, when: k >= 22 && k < 34)
      show(.shut, .wobble, when: k >= 34)
    }

    // Eighty frames of glory. Sits up, takes the applause as a stretch, and
    // is lying down again before it is over.
    mutating func celebrate(_ t: Float) {
      let gather = pulse(t, 0, 6, 8, 16), open = pulse(t, 8, 26, 50, 62)
      sink += 0.02 * gather
      squash += 0.08 * gather
      nod += 0.10 * gather
      stretch(open, sin((t - 14) * 0.26))
      nod -= 0.10 * open
      let flop = pulse(t, 58, 62, 65, 76)
      squash += 0.17 * flop + 0.05 * wobble(t - 63, 11, 26)
      nod += 0.10 * flop
      perk -= 0.6 * flop
      for k in [\Motion.lead, \Motion.trail] { self[keyPath: k].fan += 0.7 * flop }
      let bliss = smooth(t, 62, 74)
      nod += 0.10 * bliss
      tip -= near * 0.10 * bliss
      jaw += 0.5 * pulse(t, 20, 28, 42, 52)
      show(.shut, .round, when: gather > 0.3 || open > 0.2)
      show(.glad, .wide, when: open > 0.6)
      show(.glad, .smirk, when: t > 56)
    }
  }

  // The blow as the stage times it, in this animal's terms.
  private struct Cue {
    let t, land, fire, live, coil, swing, follow, flop, drop, home: Float
    let missed: Bool

    init(_ b: BattleBeat, _ w: Float) {
      missed = b.missed
      t = b.performanceAge
      let late = SlakothRig.delay(b, giving: true)
      land = b.contact == nil ? -99 : b.impact - late
      // The strike starts from the frozen pose, so it gets every frame there is.
      let runUp = max(3, (b.contact ?? 0) - land)
      let f = b.contact.map { smooth($0, 0, runUp + 0.5) } ?? 0
      fire = f
      live = w
      coil = smooth(t, b.missed ? 34 : 88, b.missed ? 70 : 150) * w * (1 - smooth(land, 6, 16))
      swing = b.missed ? pulse(b.age, 74, 86, 98, 126) : 0
      drop = max(f, 0)
      follow = max(f * (1 - smooth(land, 12, 26)), swing)
      flop = max(pulse(land, 3, 6, 9, 24), b.missed ? pulse(b.age, 84, 88, 94, 116) : 0)
      home = smooth(land, 13, 36)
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
    cheer: Float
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
        case .faintAttack where !b.missed: m.own = 0  // Its shadow carries the body.
        case .yawn: m.yawn(b, w)
        case .rest, .recover, .healBell, .refresh: m.sleep(b, w)
        case .amnesia, .calmMind, .meditate, .skillSwap, .painSplit: m.forget(b, w)
        case .protect, .harden, .defenseCurl, .block, .substitute, .bide, .reflect, .lightScreen, .counter: m.hide(b, w)
        case .growl, .leer, .roar, .howl, .screech, .taunt, .attract, .supersonic, .curse: m.moan(b, w)
        case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow, .mudSlap: m.thump(b, w)
        case .scratch, .cut, .pound, .furyCutter, .falseSwipe, .aerialAce, .karateChop, .brickBreak, .knockOff,
          .focusPunch, .armThrust, .dragonClaw, .fakeOut, .faintAttack, .astonish, .skyUppercut, .leafBlade:
          m.swipe(b, lane, w, both: false)
        case .rockSmash, .strength, .outrage, .flail: m.swipe(b, lane, w, both: true)
        default:
          if b.status || b.targetsSelf { m.bask(b, w) }
          else if b.ranged { m.breathe(b, w) }
          else { m.slide(b, lane, w, tall: b.move == .bodySlam || b.move == .stomp ? 1 : 0) }
        }
        if b.ranged || b.status {
          // Stays where it lies. The stage's bobbing would drag the claws.
          m.place -= lane
          m.yaw += 0.2 * stage.yaw
        }
        if b.knockout && (!hero || cheer == 0) { victory = max(0, b.impact - 38) }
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
      m.celebrate(victory)
      busy = max(busy, pulse(victory, 0, 8, 66, 84))
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.26 : 0.14) * (1 - busy)
    return m
  }

  // ------------------------------------------------------------- the skin

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private struct Trace {
    var spot = V.zero  // In the lane, on the floor.
    var height: Float = 0
    var yaw: Float = 0
  }

  // Underside of the trunk and rump, by joint.
  private static let trunk: [(Int, V)] = [
    (0, V(0, 0.140, -0.59)), (0, V(0.18, 0.243, -0.80)), (0, V(-0.18, 0.243, -0.80)), (0, V(0, 0.44, -0.913)), (0, V(0, 0.63, -0.914)),
    (0, V(0.30, 0.245, -0.87)), (0, V(-0.30, 0.245, -0.87)), (0, V(0.27, 0.176, -0.574)), (0, V(-0.27, 0.176, -0.574)),
    (1, V(0, 0.124, -0.339)), (1, V(0.216, 0.160, -0.335)), (1, V(-0.216, 0.160, -0.335)),
    (2, V(0, 0.126, -0.148)), (2, V(0, 0.143, 0.118)), (2, V(0.203, 0.171, 0.118)), (2, V(-0.203, 0.171, 0.118)), (2, V(0, 0.217, 0.375)),
  ]
  // Underside of the chin and cheeks, all on the head.
  private static let chin: [V] = [
    V(0, 0.268, 0.573), V(0, 0.285, 0.378), V(0.224, 0.299, 0.568), V(-0.224, 0.299, 0.568), V(0, 0.309, 0.758),
    V(0.21, 0.337, 0.738), V(-0.21, 0.337, 0.738), V(0.236, 0.319, 0.385), V(-0.236, 0.319, 0.385),
    V(0.42, 0.411, 0.407), V(-0.42, 0.411, 0.407), V(0.50, 0.55, 0.47), V(-0.50, 0.55, 0.47), V(0.40, 0.387, 0.573), V(-0.40, 0.387, 0.573),
  ]

  private static func bend(_ a: V, _ b: V, _ reach: V, _ pole: V, _ p: inout Q, _ q: inout Q) {
    let la = length(a), lb = length(b)
    let d = min(max(0.05, length(reach)), 0.997 * (la + lb))
    let axis = normalize(reach)
    var out = pole - axis * dot(axis, pole)
    out = length(out) > 0.001 ? normalize(out) : up
    let along = (la * la - lb * lb + d * d) / (2 * d)
    let knee = axis * along + out * sqrt(max(0, la * la - along * along))
    p = Q(from: normalize(p.act(a)), to: normalize(knee)) * p
    q = Q(from: normalize(q.act(b)), to: normalize(axis * d - knee)) * q
  }

  private static func skin(
    _ joints: [RescueJoint], _ m: Motion, _ old: Motion, _ trace: [Trace], _ tick: Int, slide: (Int, Int)
  ) -> [M] {
    let now = trace[0], was = trace[4]
    let one = V(repeating: 1), still = Q(angle: 0, axis: up)
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    var spin = Array(repeating: still, count: joints.count)
    // Every joint gets its own turn and swell in lane axes. Only its place
    // comes from the parent, so a squashed belly never shears an arm.
    func set(_ i: Int, _ q: Q, _ s: V = V(repeating: 1), _ shift: V = .zero) {
      let p = joints[i].pivot
      var w = M(q)
      w.columns.0 *= s.x
      w.columns.1 *= s.y
      w.columns.2 *= s.z
      let to = (joints[i].parent < 0 ? p : at(out[joints[i].parent], p)) + shift
      w.columns.3 = SIMD4(to - q.act(s * p), 1)
      spin[i] = q
      out[i] = w
    }

    let heading = Q(angle: m.yaw, axis: up)
    let run = heading.inverse.act(now.spot - was.spot)
    let vx = soft(run.x, -0.3, 0.3), vz = soft(run.z, -0.3, 0.3)
    let fall = soft(was.height - now.height, -0.22, 0.22)
    let crawl = smooth(length(run), 0.012, 0.06) * (1 - smooth(now.height, 0.01, 0.05))
    let gait = Float(tick % 20) * (2 * .pi / 20)

    // The spine. Dragging itself along, the shoulders swing over each arm.
    let pitch = soft(m.pitch, -1.15, 0.5), arch = soft(m.arch, -0.8, 0.6)
    let squash = soft(m.squash, -0.14, 0.30), high = 1 - squash, wide = 1 / sqrt(high)
    let puff = soft(m.breath, -1, 2)
    let sway = 0.13 * crawl * cos(gait)
    let hips = heading * turn(pitch, 0.6 * sway, m.bank)
    let belly = hips * turn(0.45 * arch, 0.4 * m.twist - 0.7 * sway, 0)
    let chest = belly * turn(0.55 * arch, 0.6 * m.twist - 0.6 * sway, 0.5 * sway)
    set(0, hips, V(wide, high, 1 + 0.4 * squash),
      V(m.place.x, now.height - soft(m.sink, -0.1, 0.16), m.place.z) + heading.act(joints[0].pivot) - joints[0].pivot)
    set(1, belly, V(wide + 0.030 * puff, high + 0.034 * puff, 1))
    set(2, chest, V(wide + 0.020 * puff, high + 0.030 * puff, 1))
    let low = trunk.map { at(out[$0.0], $0.1).y }.min()!
    let rise = max(0, 0.004 - low)
    for i in 0..<3 { out[i].columns.3.y += rise }

    // The head is heavy and late. It rests on the turf when it gets there.
    let headed = { (nod: Float) in
      heading * turn(nod - 0.25 * vz, m.look - 0.5 * sway, m.tip - 0.22 * vx)
    }
    let nod = m.nod + 0.22 * pitch + 0.7 * fall
    func chinHeight() -> Float { chin.map { at(out[4], $0).y }.min()! }
    var face = headed(nod)
    set(3, simd_slerp(chest, face, 0.45))
    set(4, face)
    let sunken = max(0, 0.004 - chinHeight())
    if sunken > 0 {
      // Some of it is a turn of the neck, the floor pushes up the rest.
      face = headed(nod - 0.14 * tanh(sunken * 1.2 / 0.14))
      set(3, simd_slerp(chest, face, 0.45))
      set(4, face)
      let lift = max(0, 0.004 - chinHeight())
      for i in 3...4 { out[i].columns.3.y += lift }
    }

    // The jaw slides down along the throat rather than swinging into it.
    let gape = soft(m.jaw, -0.1, 1.25)
    let room = max(0, chin.prefix(5).map { at(out[4], $0).y }.min()! - 0.004)
    let drop = min(0.105 * gape, room)
    set(5, face * Q(angle: 0.9 * drop, axis: right), V(1 - 0.5 * drop, 1, 1), face.act(V(0, -drop, -0.02 * gape)))
    let sniff = soft(m.sniff, -1, 1)
    set(6, face * Q(angle: -0.10 * sniff - 0.10 * gape, axis: right), V(1 + 0.05 * sniff, 1 - 0.05 * sniff, 1), face.act(V(0, 0.010 * sniff + 0.012 * gape, 0)))

    // Loose hair. Each tuft leans away from wherever the head just went.
    let perk = soft(m.perk, -1, 1.1)
    let dn = soft(m.nod - old.nod, -0.3, 0.3), dt = soft(m.tip - old.tip, -0.3, 0.3)
    let flopX = -0.75 * vz - 0.75 * dn - 0.22 * perk, flopZ = 0.7 * vx - 0.75 * dt
    set(7, face * turn(0.35 * flopX, 0, 0.35 * flopZ), V(1, 1 + 0.10 * perk + 0.5 * fall, 1))
    let tufts: [(V, Float)] = [(V(0, 0, 1), 1), (V(1, 0, 0.7), 1.2), (V(-1, 0, 0.7), 1.2), (V(0.6, 0, -1), 0.9), (V(-0.6, 0, -1), 0.9)]
    for (k, (out, loose)) in tufts.enumerated() {
      let droop = (-0.30 * perk + 0.55 * m.limp + 1.6 * -fall) * loose
      let flick = 0.020 * sin(Float(tick % 95) * (2 * .pi / 95) + Float(k) * 1.7)
      let hinge = normalize(cross(up, out))
      set(8 + k, face * turn(1.1 * flopX * loose + flick, 0, 1.1 * flopZ * loose) * Q(angle: droop, axis: hinge))
    }

    // Marks on the floor. A limb holds its print while the others move and
    // then goes to where the body is. Opposite corners go together.
    let aloft = smooth(now.height, 0.015, 0.09)
    func stand(_ x: Float, _ z: Float, _ late: Int) -> (spot: V, yaw: Float, raise: Float) {
      let u = (tick + late) % 20
      var held = u
      for k in stride(from: u, through: 0, by: -1) where trace[k].height > 0.02 { held = max(0, k - 1) }
      let mark = trace[held]
      func print(_ t: Trace) -> V {
        t.spot - now.spot + V(m.place.x, 0, m.place.z) + Q(angle: t.yaw, axis: up).act(V(x, 0, z))
      }
      let from = print(mark), to = print(now)
      let begin = min(Float(max(9, u - held)), 16)
      let step = smooth(Float(u), begin, 19.5)
      var reach = from + (to - from) * step - to
      let far = length(reach)
      if far > 0.30 { reach *= 0.30 / far }
      var angle = mark.yaw + (now.yaw - mark.yaw) * step
      angle = now.yaw + soft(angle - now.yaw, -0.45, 0.45)
      let raise = Float(u) > begin ? min(0.085, 0.45 * length(to - from)) * arc(Float(u), begin, 20) : 0
      return (to + reach, angle, raise)
    }

    for s: Float in [1, -1] {
      let near = s == m.near
      let hand = near ? m.lead : m.trail
      let i = s > 0 ? 13 : 21
      let p = (0..<8).map { joints[i + $0].pivot }
      let print = stand(s * hand.at.x, hand.at.z, near ? 0 : 10)
      let free = smooth(hand.free, 0, 1), loose = max(free, aloft)
      let lifted = V(m.place.x, now.height, m.place.z) + heading.act(V(s * hand.at.x, hand.at.y, hand.at.z))
      let laid = V(print.spot.x, 0.124 + print.raise, print.spot.z)
      let hang = lifted + V(0, 0.10 + 1.2 * fall, 0)
      var goal = laid + ((free > 0 ? lifted : hang) - laid) * (free > 0 ? max(free, aloft) : aloft)
      if free <= 0 && aloft > 0 { goal = laid + (hang - laid) * aloft }

      let flat = Q(angle: print.yaw + s * hand.turn, axis: up) * Q(angle: 5.0 * print.raise, axis: right)
      let upper = p[3] - p[1], lower = p[5] - p[3], tip = V(s * 1.350, 0.045, 1.040) - p[5]
      var arm = still, fore = still, wrist = still, blade = still
      // The shoulder blade follows the arm part of the way.
      let root = at(out[2], p[0])
      let toward = heading.inverse.act(goal - root)
      let shrug = soft(0.55 * (toward.y + 0.15), -0.12, 0.62), sweep = soft(0.35 * (toward.z - 0.5), -0.35, 0.2)
      blade = chest * turn(0, -s * sweep, s * shrug)
      set(i, blade)
      let shoulder = at(out[i], p[1])
      func solve(_ to: V) {
        let above = smooth(to.y, 0.55, 1.15)
        let pole = heading.act(V(s * (0.75 + 0.35 * above), 0.85 - 1.0 * above, -0.45 - 0.25 * above))
        arm = blade
        fore = blade
        bend(upper, lower, to - shoulder, pole, &arm, &fore)
        // The bind points the claws a little outward. Fold them from there.
        let across = normalize(fore.act(V(0.92, 0, -s * 0.39)))
        let trailing = Q(angle: -hand.cock, axis: across) * Q(angle: s * hand.turn, axis: normalize(fore.act(up))) * fore
        wrist = simd_slerp(flat, trailing, loose)
      }
      solve(goal)
      if near && m.rake > 0 {
        for _ in 0..<4 { solve(goal + (m.mark - wrist.act(tip) - goal) * m.rake) }
      }
      set(i + 1, arm)
      set(i + 2, simd_slerp(arm, fore, 0.5))
      set(i + 3, fore)
      set(i + 4, simd_slerp(fore, wrist, 0.5))
      set(i + 5, wrist)
      let fan = 0.16 * soft(hand.fan, -0.5, 1), curl = 0.6 * hand.curl * loose
      // Claws hinge across the paw, and never dig in.
      let hinge = normalize(V(0.92, 0, -s * 0.39))
      set(i + 6, wrist * Q(angle: s * fan, axis: up) * Q(angle: curl, axis: hinge))
      set(i + 7, wrist * Q(angle: -s * fan, axis: up) * Q(angle: curl, axis: hinge))
      var dig: Float = 0
      for (k, point) in [(6, V(s * 1.384, 0.026, 1.031)), (7, V(s * 1.335, 0.029, 1.053)), (5, V(s * 1.207, 0.021, 0.702)), (5, V(s * 1.14, 0.040, 0.866)), (3, V(s * 1.10, 0.052, 0.47))] {
        dig = max(dig, 0.002 - at(out[i + k], point).y)
      }
      if dig > 0 {
        solve(at(out[i + 5], p[5]) + V(0, dig, 0))
        set(i + 1, arm)
        set(i + 2, simd_slerp(arm, fore, 0.5))
        set(i + 3, fore)
        set(i + 4, simd_slerp(fore, wrist, 0.5))
        set(i + 5, wrist)
        set(i + 6, wrist * Q(angle: s * fan, axis: up) * Q(angle: curl, axis: hinge))
        set(i + 7, wrist * Q(angle: -s * fan, axis: up) * Q(angle: curl, axis: hinge))
      }
    }

    for s: Float in [1, -1] {
      let near = s == m.near
      let i = s > 0 ? 29 : 34
      let p = (0..<5).map { joints[i + $0].pivot }
      let seat = smooth(m.seat, 0, 1)
      let x = p[2].x + s * 0.06 * seat, z = p[2].z + 0.50 * seat
      let print = stand(x, z, near ? 10 : 0)
      let lift = print.raise + (near ? m.kick.x : m.kick.y) + 0.10 * arc(seat, 0, 1)
      let ground = V(print.spot.x, p[2].y + lift, print.spot.z)
      let paddle = 0.10 * soft(m.flail, 0, 1.2) * sin(Float(tick % 14) * (2 * .pi / 14) + (s > 0 ? 0 : .pi))
      let trailing = at(out[0], p[2] + V(0, 0.07 + paddle - 0.8 * fall, -0.05))
      let goal = ground + (trailing - ground) * aloft
      let flat = Q(angle: print.yaw - s * 1.15 * seat, axis: up) * Q(angle: -3.2 * lift, axis: right)
      let foot = simd_slerp(flat, hips * Q(angle: 0.5 + 2 * paddle, axis: right), aloft)
      var thigh = hips, shin = hips
      let hip = at(out[0], p[0])
      bend(p[1] - p[0], p[2] - p[1], goal - hip, heading.act(V(s, 0.75, 0.25 + 0.5 * seat)), &thigh, &shin)
      set(i, thigh)
      set(i + 1, shin)
      // A short leg gives a little before its pad leaves the print.
      let slip = goal - at(out[i + 1], p[2])
      let give = length(slip) > 0.09 ? slip * (0.09 / length(slip)) : slip
      set(i + 2, foot, one, give)
      let below = [V(s * 0.514, 0, -0.826), V(s * 0.783, 0.012, -0.94), V(s * 0.678, 0.016, -1.04), V(s * 0.647, 0.016, -0.742), V(s * 0.544, 0.012, -0.979)]
        .map { at(out[i + 2], $0).y }.min()!
      if below < 0 { out[i + 2].columns.3.y -= below }
      let curl = 0.35 * smooth(now.height, 0.09, 0.22) + 1.5 * (lift - print.raise)
      set(i + 3, foot * turn(0, s * 0.06 * crawl, 0) * Q(angle: -s * curl, axis: forward))
      set(i + 4, foot * Q(angle: -s * curl, axis: forward))
    }

    // One pair of eyes and one mouth lie on the head, the rest wait inside.
    // The game slides both sheets along their rows for blinks and shouts of
    // its own, so start from the cell that ends up on the wanted one.
    var sunk = out[4]
    let core = V(0, 0.62, 0.45)
    sunk.columns.0 *= 0.62
    sunk.columns.1 *= 0.62
    sunk.columns.2 *= 0.62
    sunk.columns.3 = SIMD4(at(out[4], core * 0.38), 1)
    func cell(_ want: Int, _ slid: Int) -> Int { want / 4 * 4 + (want % 4 - slid + 4) % 4 }
    let eyes = cell(m.eyes.rawValue, slide.0), mouth = cell(m.mouth.rawValue, slide.1)
    for (k, n) in [0, 1, 2, 3, 4, 5, 7].enumerated() { out[39 + k] = n == eyes ? out[4] : sunk }
    for (k, n) in [0, 1, 2, 3, 4, 6].enumerated() {
      out[46 + 2 * k] = n == mouth ? out[4] : sunk
      out[47 + 2 * k] = n == mouth ? out[5] : sunk
    }
    return out
  }

  // Cells the game moves each sheet along by this frame. Keep in step with
  // Encounter.expression and the Slakoth entries in SpeciesAppearance.
  private static func slide(_ event: Encounter, hero: Bool, _ species: Int32) -> (Int, Int) {
    guard event.inBattle, let b = event.shot else {
      let blink = (event.tick + Int(species) * 13) % (160 + Int(species) % 53)
      return ((2..<6).contains(blink) ? 1 : 0, 0)
    }
    if hero == (b.side > 0) {
      return (0, b.performanceAge >= 25 && b.impact < 8 && b.resolve < 0.8 ? 2 : 0)
    }
    return (b.impact >= 0 && (b.impact < 10 || b.knockout) ? 1 : 0, 0)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 364, joints.count == 58, joints[4].name == "Head", joints[8].name == "Quiff",
      joints[13].name == "LScapula", joints[34].name == "RThigh", joints[39].name == "Eyes0", joints[57].name == "Lip6"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let arrival: Float? = !event.inBattle ? nil
      : hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
    let along = SIMD2<Float>(0.8, -0.6) * side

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
        arrivalEnd: hero ? 8 : 24, cheer: then)
      let height = max(0, m.air + stage.lift / max(0.1, stage.scale) * (1 - m.own))
      return (m, stage, Trace(spot: lane + m.place, height: height, yaw: m.yaw))
    }
    let (m, stage, first) = pose(0)
    var trace = [first], old = m
    for k in 1...20 {
      let (past, _, mark) = pose(Float(k))
      if k == 4 { old = past }
      trace.append(mark)
    }
    var out = skin(joints, m, old, trace, max(0, event.tick), slide: slide(event, hero: hero, species))

    // Field.metal turns, tips and raises the whole actor afterwards. That
    // includes the trainer's victory hop, which this one sits out.
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let tilt = stage.tilt + 0.12 * (sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52)) - spring)
    let undo = M(Q(angle: -tilt, axis: right) * Q(angle: -stage.yaw, axis: up))
    let raised = stage.lift / max(0.1, stage.scale) + 0.28 * spring
    for i in out.indices {
      out[i].columns.3.y -= raised
      out[i] = undo * out[i]
    }
    return out
  }
}
