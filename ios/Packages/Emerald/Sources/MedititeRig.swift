import simd

// Regular Asanan, skin307. Choreography uses the settled bind's 1/768
// units and degrees. +Z faces the opponent. The leading side faces camera.
enum MedititeRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180

  private static func turn(_ a: V) -> Q {
    Q(angle: rad * a.y, axis: y) * Q(angle: rad * a.x, axis: x) * Q(angle: rad * a.z, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Hand {
    // Wrist in chest bind space. Heading from lateral, elevation, palm roll.
    var wrist, aim: V
    var grip: Float
    init(_ wrist: V, _ aim: V, _ grip: Float) {
      self.wrist = wrist
      self.aim = aim
      self.grip = grip
    }

    mutating func reach(_ weight: Float, _ goal: Hand) {
      wrist += (goal.wrist - wrist) * weight
      aim += (goal.aim - aim) * weight
      grip += (goal.grip - grip) * weight
    }

    static let prayer = Hand(V(37, 418, 112), V(90, 75, -90), -0.47)
    static let open = Hand(V(241, 427, 14), V(29, 18, -137), -0.14)
    static let ward = Hand(V(145, 489, 143), V(93, 65, -27), -0.25)
    static let loose = Hand(V(212, 395, -83), V(-18, -53, -12), 0.08)
  }

  private struct Leg {
    // Turn and cant the knee's flexion plane as the legs fold. The feet
    // thread past one another at different heights in the floating seat.
    var plane: V
    var bend, ankle, toe: Float

    mutating func fold(_ w: Float, _ other: Leg) {
      plane += (other.plane - plane) * w
      bend += (other.bend - bend) * w
      ankle += (other.ankle - ankle) * w
      toe += (other.toe - toe) * w
    }
    static let trail = Leg(plane: V(14, 19, 17), bend: 28, ankle: 40, toe: 14)
    static let tuck = Leg(plane: V(-27, 42, -11), bend: 57, ankle: 23, toe: -14)
    static let bent = Leg(plane: V(26, 8, 32), bend: 61, ankle: 12, toe: 5)
  }

  private struct Motion {
    var root = V(0, 432, 0)
    var belt = V.zero, chest = V.zero, look = V.zero
    var ear: Float = 0, sweep: Float = 0, crest: Float = 0
    var shut: Float = 0, voice: Float = 0
    var lead = Hand(V(187, 432, 87), V(74, 21, -134), 0.18)
    var rear = Hand(V(205, 411, 60), V(57, 8, -142), 0.24)
    var high = Leg(plane: V(-24, 60, -55), bend: 55, ankle: 76, toe: 8)
    var low = Leg(plane: V(-2, 75, -22), bend: 54, ankle: 74, toe: 2)

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 424)
      // A counted breath, suspension at the top, a deliberate salute and
      // one short checking glance. Let the ears and knot settle separately.
      let draw = pulse(t, 4, 84, 104, 175)
      let breathe = pulse(t, 195, 260, 268, 367)
      let lift = (draw + 0.81 * breathe) * (0.36 + 0.64 * quiet)
      let join = pulse(t, 201, 249, 280, 342) * quiet
      let head = pulse(t, 243, 275, 281, 328) * quiet
      let check = pulse(t, 360, 379, 391, 419) * quiet
      let lag = (pulse(t, 16, 103, 110, 196) + pulse(t, 213, 284, 291, 393)) * quiet
      let drift = (draw - breathe) * quiet
      root += V(14 * drift, 65 * lift - 12 * head, -14 * lag)
      belt = V(-4 * lift, 6 + 5 * drift, 4 * drift)
      chest = V(3 - 9 * lift + 12 * head, -10 + 12 * join + 6 * drift, -5 * drift)
      look = V(-6 + 8 * lag + 14 * head - 4 * check, 4 * drift + 17 * check, 7 * check - 4 * lag)
      ear = 6 * lift - 10 * lag + 10 * pulse(t, 366, 375, 375, 392) * quiet
      sweep = 6 * drift - 9 * check
      crest = 10 * (lag - lift) - 8 * check
      shut = max(pulse(t, 106, 110, 112, 119), pulse(t, 382, 385, 387, 391))
      shut = max(shut, pulse(t, 232, 245, 297, 312)) * quiet
      high.plane.z -= 4 * lag
      high.toe -= 16 * lift
      low.ankle += 7 * lag
      lead.wrist += V(14 * lift, 34 * lag, 16 * check)
      rear.wrist += V(12 * lag, 29 * lift, 13 * lag)
      lead.aim.y += 11 * lift - 6 * lag
      rear.aim.z += 17 * lift
      lead.reach(join, .prayer)
      rear.reach(pulse(t, 208, 249, 280, 331) * quiet, .prayer)
    }

    // Close the space between the thumbs around the rising knot, send it
    // from both hands, then steer it with just the upper hand. A late HP
    // write breaks the hold without restarting the initial throw.
    mutating func confusion(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let gather = pulse(t, 6, 39, 45, 66) * weight
      let cast = pulse(t, 43, 62, 71, 103) * weight
      let hold = pulse(t, 74, 111, 215, 260) * weight
      let pull = sin((t + max(h, 0) - 86) * 0.115) * hold
      let snap = pulse(h, 0, 5, 7, 17)
      let catchUp = pulse(h, 9, 16, 18, 32)
      root.y += 44 * hold - 32 * gather - 62 * catchUp
      root.z += 102 * gather + 54 * cast - 51 * snap
      belt += V(6 * cast, 16 * gather - 12 * cast, -6 * pull)
      chest += V(8 * gather + 19 * cast - 14 * snap, 10 * gather - 16 * hold, 9 * pull)
      look += V(18 * gather - 9 * cast - 12 * snap + 17 * catchUp, 10 * pull, -8 * pull)
      let ball = Hand(V(75, 517, 156), V(97, 22, -88), 0.36)
      lead.reach(gather, ball)
      rear.reach(gather, ball)
      let push = Hand(V(116, 503, 163), V(86, 54, 0), -0.54)
      lead.reach(cast, push)
      rear.reach(cast, push)
      lead.reach(hold, Hand(V(133 + 31 * pull, 516, 134), V(92, 53, -41 + pull * 24), 0.42))
      rear.reach(hold, Hand(V(188, 392, 25), V(61, 7, -171), 0.57))
      lead.reach(snap, Hand(V(94, 438, 132), V(74, -18, -19), 1))
      rear.reach(snap, .open)
      high.fold(0.66 * cast, .tuck)
      low.plane.z += 9 * cast
      low.fold(0.54 * snap, .trail)
      ear += 12 * cast - 14 * snap
      sweep += 16 * gather - 13 * cast + 9 * pull
      crest += 19 * snap - 14 * catchUp
      shut = max(shut, gather, hold * 0.53)
      voice = max(cast, snap)
    }

    // Light Screen fans out from the brow. Reflect catches on one palm
    // and turns it back through the other. Also used for the guard moves.
    mutating func guardMove(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      if b.move.rawValue == "detect" {
        // Look past the leading palm, then slip the head off the line.
        let watch = pulse(t, 8, 27, 39, 56) * weight
        let parry = pulse(t, 40, 53, 71, 129) * weight
        lead.reach(watch, .prayer)
        lead.reach(parry, .ward)
        rear.reach(parry, .loose)
        root += V(-93, 37, -44) * parry
        chest += V(-12, -27, 16) * parry
        look += V(6, 19, -9) * watch + V(0, 13, 6) * parry
        ear += 15 * watch
        sweep -= 12 * parry
        shut = max(shut, 0.51 * watch)
        return
      }
      let screen = b.move.rawValue == "light screen"
      let set = pulse(t, 5, 36, 40, 65) * weight
      let block = pulse(t, 38, 65, 139, 192) * weight
      let fan = pulse(t, 64, 101, 136, 185) * weight
      let turn = pulse(t, 53, 78, 88, 123) * weight
      lead.reach(set, .prayer)
      rear.reach(set, .prayer)
      lead.reach(block, .ward)
      rear.reach(block, Hand(V(72, 445, 135), V(101, 48, -36), -0.34))
      if screen {
        let spread = Hand(V(223, 516, 91), V(39, 27, -34), -0.48)
        lead.reach(fan, spread)
        rear.reach(fan, spread)
        root.y += 89 * fan
        look.x -= 19 * turn
        ear += 12 * fan
      } else {
        lead.reach(turn, Hand(V(180, 447, 112), V(85, 66, -8), -0.42))
        rear.reach(fan, .ward)
        chest.y += 28 * turn - 19 * block
        high.fold(0.57 * turn, .tuck)
        root.x += 42 * turn
        look.z -= 12 * turn
      }
      root.y -= 54 * set
      chest.x += 15 * set - 7 * block
      sweep -= 12 * block
      shut = max(shut, set, 0.44 * block)
    }

    // The cartridge's Bide is two intakes and a three-part counter. On
    // storage turns the hands stay cupped and release never fires.
    mutating func focus(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let meditate = b.move.rawValue == "meditate" || b.move.rawValue == "calm mind"
      let bide = b.move == .bide
      var draw = pulse(t, 6, 39, 44, 71)
      var thrust = pulse(t, 44, 52, 54, 67)
      if bide {
        draw += pulse(t, 49, 86, 93, 125)
        thrust = 0
      } else if !meditate {
        draw += pulse(t, 51, 65, 68, 76) + pulse(t, 77, 89, 92, 100)
        thrust += pulse(t, 68, 76, 78, 88) + pulse(t, 92, 100, 102, 112)
      }
      draw *= weight
      thrust *= weight
      let lock = pulse(t, 14, 90, 151, 208) * weight
      let seal = min(1, draw * 0.72 + lock)
      let burst = pulse(h, 0, 8, 10, 16)
      let palm = pulse(h, 8, 12, 13, 20)
      let finish = pulse(h, 13, 17, 18, 27)
      let catchUp = pulse(h, 21, 28, 29, 37)
      let curl = Hand(V(163, 427, 84), V(110, 47, -107), 0.92)
      lead.reach(seal, bide || meditate ? .prayer : curl)
      rear.reach(seal, bide || meditate ? .prayer : curl)
      let spread = Hand(V(246, 479, 25), V(42, 38, -94), 0.85)
      lead.reach(thrust, spread)
      rear.reach(thrust, spread)
      let fire = Hand(V(98, 467, 153), V(93, 33, 0), -0.4)
      lead.reach(max(burst, finish), fire)
      rear.reach(max(palm, finish), fire)
      low.fold(0.82 * burst, .trail)
      high.fold(0.79 * palm, .tuck)
      root.y += (meditate ? 98 : 23) * lock - 71 * draw + 26 * thrust - 53 * catchUp
      root.z += 98 * burst + 112 * palm + 161 * finish
      chest.x += 15 * draw - 18 * thrust + 18 * finish
      chest.y += 15 * lock - 33 * burst + 24 * palm
      look.x += 16 * draw - 21 * thrust + 12 * catchUp
      sweep += 16 * thrust + 13 * finish
      crest -= 15 * draw - 19 * burst
      shut = max(shut, seal)
      voice = max(thrust, burst, palm, finish)
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let t = b.performanceAge
      let h = b.impact
      let fast = b.move == .quickAttack
      let focus = b.move.rawValue == "focus punch"
      let kick = b.move == .doubleKick
      let contact = b.contact ?? 0
      let snap = smooth(contact, 0, kick ? 7 : b.move == .pound ? 4 : 5)
      let coil = pulse(
        t, 4, fast || kick ? 24 : 59, fast || kick ? 29 : 81, fast || kick ? 57 : 123)
      let ready = coil * weight * (1 - snap)
      let guardUp = smooth(t, fast || kick ? 27 : 74, fast || kick ? 67 : 153) * weight * (1 - snap)
      let last: Float = kick && !b.knockout ? 19 : 7
      let retreat = pulse(h, last, last + 8, last + 9, last + 18)
      let settle = pulse(h, last + 11, last + 15, last + 16, 37)
      let chamber = Hand(V(224, 443, -103), V(44, 27, -52), 0.97)
      lead.reach(ready, focus ? .prayer : chamber)
      rear.reach(ready, focus ? .prayer : .ward)
      lead.reach(guardUp, chamber)
      rear.reach(guardUp, .ward)
      chest += V(14, 38, 11) * ready + V(-9, 45, 6) * guardUp
      belt.y += 23 * ready + 31 * guardUp
      look += V(14, -6, -11) * ready + V(2, 8, 5) * guardUp
      shut = max(shut, (focus ? 1 : 0.41) * ready)
      root.y -= 78 * ready + 41 * guardUp + 64 * settle
      root.z -= 54 * ready + 47 * retreat
      ear += 11 * ready - 13 * retreat
      low.fold(guardUp, .trail)
      high.fold(guardUp, .tuck)
      if focus {
        // Keep one hand sighting along the strike while the other curls
        // slowly closed. Hold the last coil for the damage confirmation.
        let lock = smooth(t, 81, 128) * guardUp
        rear.reach(lock, Hand(V(93, 495, 158), V(71, 42, -7), -0.43))
        lead.grip += (0.17 + 0.83 * smooth(t, 99, 164) - lead.grip) * lock
        ear += 13 * lock
        crest -= 17 * lock
        root.y += 51 * lock
      }

      if kick {
        // Counter's low spark is always on local -X, then +X, even when
        // the reverse camera makes that the rear leg. The stage supplies
        // both arcs. Put the actual white toe through each contact point.
        let first = pulse(h, 0, 7, 8, 14)
        let swap = b.knockout ? 0 : pulse(h, 7, 12, 13, 19)
        let second = b.knockout ? 0 : pulse(h, 13, 19, 20, 27)
        let both = first + second
        let leadHigh = b.side < 0
        let down = Leg(plane: V(-64, 3, 0), bend: 4, ankle: 55, toe: -10)
        let up = Leg(plane: V(-64, -14, 0), bend: 4, ankle: 55, toe: -10)
        // Open the hip on the return so the white shoes pass clear.
        let open = pulse(h, 8, 11, 12, 14)
        high.fold(first, leadHigh ? .bent : down)
        low.fold(first, leadHigh ? down : .bent)
        high.fold(swap, .tuck)
        low.fold(swap, .tuck)
        high.fold(second, leadHigh ? up : .bent)
        low.fold(second, leadHigh ? .bent : up)
        high.plane.z += 28 * open
        low.plane.z += 24 * open
        belt *= 1 - both
        // The outer toes are slightly asymmetric. Register the tips to
        // the two sparks at (-.11,.41,2.15) and (.11,.66,2.15).
        let footLine = -b.side * (2 * first + second)
        root.x = root.x * (1 - both) + footLine
        root.y += (339.5 - root.y) * first + (354.5 - root.y) * second
        root.z += (-116 - root.z) * first + (-211 - root.z) * second
        chest += V(-31 * both, 29 * (first - second) * b.side, -14 * both)
        look.x += 9 * both
        lead.reach(both, .loose)
        rear.reach(both, .open)
        voice = both
        sweep -= 22 * both
      } else {
        let hit = snap * (1 - smooth(h, 5, 17))
        let follow = pulse(h, 4, 9, 10, 20)
        let punch = Hand(V(171, 530, 142), V(57, 8, -38), 1)
        lead.reach(hit, punch)
        rear.reach(hit, Hand(V(202, 429, -89), V(35, 31, -62), 0.93))
        low.fold(hit, .trail)
        high.fold(hit, .tuck)
        chest += V(10, -32, -9) * hit + V(7, -15, 5) * follow
        belt += V(14, -24, -8) * hit
        root.y += (361 - root.y) * hit
        // Aim the knuckles from the moving mark, including early hits.
        let advance = dot(stage.position, V2(0.8, -0.6) * b.side)
        root.z += min(480, (1.79 - advance) * 768) * hit
        look += V(-8, -14, 6) * hit + V(11, 2, 7) * follow
        sweep += 18 * hit - 11 * follow
        crest += 24 * hit - 14 * follow
        voice = hit
      }
      // The cartridge may retire an unanswered approach at full travel.
      // Glide back to the mark without manufacturing a strike.
      if !b.missed {
        let fade = (1 - weight) * (1 - snap)
        root.z -= 768 * dot(stage.position, V2(0.8, -0.6) * b.side) * fade
        root.y -= 768 * stage.lift * fade
      }
      lead.reach(retreat, .ward)
      rear.reach(retreat, .open)
      chest.x += 17 * settle
      look.z -= 12 * retreat
      crest += 13 * settle
    }

    mutating func react(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let h = b.impact
      let t = b.age
      if b.missed {
        let slip = pulse(t, 43, 81, 93, 138)
        let check = pulse(t, 88, 109, 111, 144)
        chest += V(-8, 36, 24) * slip
        look += V(0, -24, -15) * slip
        lead.reach(slip, .ward)
        rear.reach(slip, .loose)
        low.fold(slip, .trail)
        root.y -= 24 * check
        sweep += 17 * slip
        return
      }
      if b.targetsSelf { return }
      let pull = b.move == .confusion ? pulse(t, 76, 119, 220, 260) : 0
      let brace = b.ranged ? min(1, b.pressure + pull) : smooth(b.performanceAge, 53, 129)
      let defend = brace * weight * (1 - smooth(h, 0, 6))
      lead.reach(defend, .ward)
      rear.reach(defend, Hand(V(79, 437, 143), V(129, 35, -82), 0.52))
      chest += V(11, -14, -6) * defend
      look.x += 9 * defend
      root.y -= 51 * defend
      shut = max(shut, 0.49 * defend)
      if b.move == .absorb || b.move == .confusion {
        let shake = sin((t + max(0, h)) * 0.32) * defend
        low.fold(defend, .trail)
        sweep += 18 * defend
        look += V(-14, 7 * shake, -6) * defend
        rear.wrist.x += 31 * shake
      }

      // Follow the impact offsets of the individual stage effects. The
      // second kick disappears when the first one knocks its target out.
      var delay: Float = 0
      var checks: Float = 0
      switch b.move {
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { checks = pulse(h, 7, 10, 11, 19) }
      case .bide:
        delay = 16
        checks = pulse(h, 8, 10, 10, 14) - pulse(h, 12, 14, 14, 18)
      case .bite: delay = 4
      case .poisonSting: delay = 7
      case .mudSlap: delay = 3
      case .peck: delay = 4 + (7 * (1 - smooth(t, 26, 73) * (1 - smooth(t, 225, 263)))).rounded()
      case .ember:
        delay = 10
        checks = pulse(h, 2, 4, 4, 9) - pulse(h, 6, 8, 8, 13)
      case .bulletSeed:
        let start = min(5, max(54, ceilf(t / 6) * 6) - t)
        delay = start + 12
        checks = pulse(h - start, 0, 2, 2, 6) - pulse(h - start, 6, 8, 8, 12)
      case .scratch, .cut:
        let cut = b.move == .cut
        let load = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - load * (1 - smooth(t, 217, 262)))
      default: break
      }
      let u = h - delay
      let shock = pulse(u, 0, 3, 4, 12)
      let scatter = pulse(u, 2, 7, 8, min(19, 36 - delay))
      let recover = pulse(u, 7, 12, 13, min(27, 37 - delay))
      let fall = b.move == .pound || b.move == .rockTomb
      root += V(-39, fall ? -43 : 26, -63) * shock
      root.y -= 58 * abs(checks) + 50 * recover
      belt += V(7 * scatter, -23 * shock, 11 * checks)
      chest += V(fall ? 28 : -21, 27, 11) * shock + V(19, -8, -9) * recover
      chest += V(8 * abs(checks), 17 * checks, -10 * checks)
      look += V(fall ? 36 : -28, 23, -15) * scatter + V(21, -7, 7) * recover
      ear += 23 * scatter - 14 * recover
      sweep -= 24 * shock - 16 * recover
      crest += 27 * shock - 17 * scatter
      lead.reach(scatter, Hand(V(244, 392, -68), V(10, -18, -72), -0.37))
      rear.reach(scatter, .loose)
      lead.reach(recover, .loose)
      rear.reach(recover, .ward)
      high.fold(scatter, .tuck)
      low.fold(scatter, .trail)
      shut = max(shut, pulse(u, 0, 2, 8, 14), abs(checks))
      voice = max(shock, abs(checks))

      if b.knockout {
        // Lose levitation. Unwind into a three-point seat, then let the
        // chin and ear tips fall through. Release into the recall lift.
        let spread = smooth(u, 3, 13)
        let drop = smooth(u, 7, 17)
        let wilt = smooth(u, 12, 22)
        let nod = pulse(u, 16, 21, 22, 31)
        // At y=61 the bottom of the trousers (281) just touches.
        // Solve the two leg lengths for level feet at ankle height 52.
        let shin = -acos((9 - 155 * cos(116 * rad)) / 135) / rad
        let seat = Leg(
          plane: V((shin - 116) / 2, 34, 0), bend: (shin + 116) / 2, ankle: -shin, toe: 0)
        high.fold(spread, seat)
        low.fold(spread, seat)
        belt *= 1 - spread
        root += (V(0, 61, -63) - root) * drop
        // The stage would normally hop back to its mark. Keep this
        // landing fixed in world space until the recall takes over.
        let pin = 1 - smooth(h, 33, 48)
        root.y -= stage.lift * 768 * drop * pin
        if u > 12 && pin > 0 {
          var sample = b
          sample.contact = (b.contact ?? h) + 17 - u
          var rest = Pose(position: .zero, yaw: 0)
          sample.apply(&rest, actor: -b.side)
          let delta = (rest.position - stage.position) * (768 * smooth(u, 12, 17) * pin)
          root.x += dot(delta, V2(0.6, 0.8))
          root.z += dot(delta, V2(-0.8, 0.6)) * b.side
        }
        chest += (V(26 + 10 * nod, -8, -8) - chest) * drop
        look += (V(50 + 12 * nod, 8, -16) - look) * wilt
        lead.reach(drop, Hand(V(218, 446, -15), V(20, -29, -26), 0.04))
        rear.reach(drop, Hand(V(196, 408, 7), V(34, -40, -31), 0.14))
        ear += (-19 - ear) * wilt
        crest -= 21 * nod
        shut = max(shut, smooth(u, 1, 5))
        voice *= 1 - drop
      }
    }

    mutating func appear(_ t: Float) {
      // Encounter clamps releaseFrame at 149. The ally's entry clock
      // therefore stays at 34 for the rest of the battle.
      let folded = 1 - smooth(t, 8, 24)
      let flare = pulse(t, 9, 21, 23, 34)
      let check = pulse(t, 18, 25, 26, 34)
      lead.reach(folded, .prayer)
      rear.reach(folded, .prayer)
      lead.reach(flare, .open)
      rear.reach(flare, .open)
      root.y -= 91 * check
      chest.x += 18 * folded - 11 * flare
      look.x += 33 * folded + 13 * check
      sweep += 21 * folded - 14 * flare
      ear += 14 * check
      shut = max(shut, folded)
    }

    mutating func celebrate(_ t: Float, _ held: Bool) {
      let dip = pulse(t, 0, 10, 12, 21)
      let rise = pulse(t, 11, 23, 28, 43)
      let bow = pulse(t, 34, 49, 57, 77)
      let seal = held ? smooth(t, 33, 48) : pulse(t, 34, 48, 61, 80)
      root.y += 61 * rise - 53 * dip - 57 * bow
      belt.y -= 39 * rise
      chest += V(16 * dip - 18 * rise + 17 * bow, -31 * rise, -11 * rise)
      look += V(18 * dip - 19 * rise + 28 * bow, 12 * rise, 11 * rise)
      lead.reach(dip, .prayer)
      rear.reach(dip, .prayer)
      lead.reach(rise, Hand(V(251, 535, 4), V(23, 38, -127), -0.49))
      rear.reach(rise, .open)
      high.fold(rise, .tuck)
      low.fold(rise, .trail)
      lead.reach(seal, .prayer)
      rear.reach(seal, .prayer)
      ear += 18 * rise - 12 * bow
      crest += 21 * rise - 19 * bow
      shut = max(shut, seal)
      voice = max(voice, rise)
    }
  }

  // A single analytic bend plane keeps the little five-sided elbows round
  // through the transition from prayer to full extension. Never stretch a
  // link to reach a target outside the shoulder's radius.
  private static func arm(
    _ joints: [RescueJoint], _ i: Int, _ s: Float, _ hand: Hand, _ q: inout [Q]
  ) {
    let shoulder = joints[i].pivot
    let upper = joints[i + 1].pivot - shoulder
    let lower = joints[i + 3].pivot - joints[i + 1].pivot
    let a = length(upper)
    let b = length(lower)
    let reach = hand.wrist * V(s, 1, 1) / 768 - shoulder
    let d = min(a + b - 0.0001, max(abs(a - b) + 0.001, length(reach)))
    let ray = normalize(reach)
    let side = normalize(cross(s * ray, V(-0.72 * s, 1, 0.26)))
    let up = cross(side, s * ray)
    let frame = Q(simd_float3x3(s * ray, up, side))
    let first = acos(min(1, (a * a + d * d - b * b) / (2 * a * d)))
    let second = acos(min(1, (b * b + d * d - a * a) / (2 * b * d)))
    let bind = Q(angle: -s * 1.08, axis: y) * Q(angle: -s * 0.54, axis: z)
    let humerus = frame * Q(angle: -s * first, axis: z)
    let forearm = frame * Q(angle: s * second, axis: z)
    let aim = hand.aim * rad
    let point = Q(angle: -s * aim.x, axis: y) * Q(angle: s * aim.y, axis: z)
    let palm = point * Q(angle: aim.z, axis: x)
    let torso = q[2]
    // Preserve the baked roll, especially at the white wrist band.
    let axis = bind.act(s * x)
    // Supinate from the shoulder into the forearm before turning the
    // palm up. A wrist-only roll would go through 180 degrees in idle.
    let twist = aim.z - 0.46
    let upperRoll = humerus * Q(angle: 0.35 * twist, axis: x)
    let lowerRoll = forearm * Q(angle: 0.75 * twist, axis: x)
    q[i] = torso * upperRoll * bind.inverse * Q(from: normalize(upper), to: axis)
    q[i + 1] = torso * lowerRoll * bind.inverse * Q(from: normalize(lower), to: axis)
    q[i + 2] = simd_slerp(q[i], q[i + 1], 0.5)
    q[i + 3] = torso * palm * bind.inverse
    q[i + 4] = simd_slerp(q[i + 1], q[i + 3], 0.5)
    // The thumb opposes two already hooked fingertips. Unroll both into
    // the salute. In the strike tuck the outside digit into the palm first.
    let curl = hand.grip
    q[i + 5] = torso * palm * turn(V(37 * curl, s * 24 * curl, -s * 18 * curl)) * bind.inverse
    q[i + 6] = torso * palm * turn(V(0, -s * 9 * curl, -s * 65 * curl)) * bind.inverse
    q[i + 7] = torso * palm * turn(V(0, s * 7 * curl, -s * 78 * curl)) * bind.inverse
    q[i + 8] = simd_slerp(torso, q[i], 0.5)
  }

  private static func leg(_ i: Int, _ s: Float, _ l: Leg, _ q: inout [Q]) {
    let swivel = Q(angle: s * l.plane.y * rad, axis: y)
    let cant = Q(angle: s * l.plane.z * rad, axis: z)
    let mid = q[0] * swivel * cant * Q(angle: l.plane.x * rad, axis: x)
    q[i] = mid * Q(angle: -l.bend * rad, axis: x)
    q[i + 1] = mid * Q(angle: l.bend * rad, axis: x)
    q[i + 2] = mid
    q[i + 3] = q[i + 1] * Q(angle: l.ankle * rad, axis: x)
    q[i + 4] = q[i + 3] * Q(angle: l.toe * rad, axis: x)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 41, joints[7].name == "ClosedLid", joints[19].name == "LHand",
      joints[40].name == "RShoulder"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    let mirror = V(1, near, near)
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let held = !hero && event.finish?.won == false
    var weight: Float = 0
    var busy = held && beat == nil ? 1 : pulse(cheer, 0, 11, 52, 80)
    if let b = beat {
      let end: Float =
        b.status
        ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 40, end)
      if !b.targetsSelf || b.side == -near {
        let recover = b.knockout && b.side == near ? 1 : 1 - smooth(b.impact, 20, 37)
        busy = max(busy, smooth(b.age, 0, 21) * weight * recover)
      }
    }
    var m = Motion(event.tick, 1 - busy)
    var undo = Q(angle: 0, axis: y)
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: -near)
      if b.side == -near {
        // The stage owns travel and lift. Aim wrists and feet in the
        // pre-turn battle frame, including the yaw of the second kick.
        undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
        let active = weight * (1 - smooth(b.impact, 0, 10))
        // Some dojo move names are not in every BattleBeat build.
        switch b.move.rawValue {
        case "confusion", "psychic": m.confusion(b, active)
        case "bide", "focus energy", "bulk up", "meditate", "calm mind": m.focus(b, active)
        case "light screen", "reflect", "detect", "protect": m.guardMove(b, active)
        case "focus punch": m.strike(b, weight, stage)
        default:
          if b.ranged { m.guardMove(b, active) } else { m.strike(b, weight, stage) }
        }
        if b.knockout && (!hero || event.finish == nil) {
          let t = (b.impact - 34) * 1.48
          m.celebrate(t, held)
          m.root.y += 134 * sin(.pi * smooth(t, 13, 39))
        }
      } else {
        m.react(b, weight, stage)
        if b.knockout {
          let pin = smooth(b.impact, 7, 16)
          undo = Q(angle: -stage.tilt * pin, axis: x) * Q(angle: -stage.yaw * pin, axis: y)
        }
      }
    } else if event.inBattle {
      if held { m.celebrate(81, true) }
      let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      m.appear(entry)
    }
    if cheer > 0 { m.celebrate(cheer, false) }

    var q = Array(repeating: Q(angle: 0, axis: y), count: joints.count)
    q[0] = turn(m.belt * mirror)
    q[2] = turn(m.chest * mirror)
    q[1] = simd_slerp(q[0], q[2], 0.45)
    q[3] = turn(m.look * mirror)
    q[4] = q[3] * turn(V(m.crest, 0, -m.sweep * near))
    q[5] = q[4] * turn(V(m.crest * 0.68, 0, -0.42 * m.sweep * near))
    for i in 6...8 { q[i] = q[3] }
    for i in [9, 25] {
      let s: Float = i == 9 ? 1 : -1
      let lead = s == near
      let flap = V(0, -s * m.sweep, s * m.ear + near * m.sweep * 0.51)
      q[i] = q[3] * turn(flap)
      q[i + 1] = q[i] * turn(0.43 * flap + V(m.crest * 0.55, 0, 0))
      leg(i + 2, s, lead ? m.high : m.low, &q)
      arm(joints, i + 7, s, lead ? m.lead : m.rear, &q)
    }

    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    let root = undo.act(m.root * V(near, 1, 1) / 768)
    // Step the original atlas cells just as the rescue eye driver does.
    // The displaced points are inside the cutouts. No rim vertex moves.
    let eye = m.shut > 0.68 ? 7 : m.shut > 0.27 ? 6 : -1
    for (i, joint) in joints.enumerated() {
      let r = undo * q[i]
      var base = i == 0 ? SIMD4(root, 1) : result[joint.parent] * SIMD4(joint.pivot, 1)
      if i == eye || (i == 8 && m.voice > 0.5) {
        base += SIMD4(r.act(z * (i == 7 ? 9 : 6) / 768), 0)
      }
      var mat = simd_float4x4(r)
      mat.columns.3 = base - SIMD4(r.act(joint.pivot), 0)
      result.append(mat)
    }
    return result
  }
}
