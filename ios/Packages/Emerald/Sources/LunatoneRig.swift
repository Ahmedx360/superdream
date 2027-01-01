import simd

// BPEE 348. Local +Z runs from the round back to the tips of the crescent.
// The stone precesses as a unit. Only the split beak and inset eyes articulate.
enum LunatoneRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Moon {
    let near: Float
    var center = V(0, 1.045, 0)
    var pitch: Float = -0.055
    var yaw: Float = -0.54
    var bank: Float = 0.17
    var gaze = SIMD2<Float>(0.063, -0.022)
    var iris: Float = 1
    var lid: Float = 0
    var glare: Float = 0
    var jaw: Float = 0
    var crown: Float = 0
    var strike: Float = 0
    var cast: Float = 0
    var ground: Float = 0
    var bounce: Float = 0

    // Nearly motionless at the high point. The eye darts first, the lower
    // horn traces a wider arc, then the crescent rights itself in two takes.
    mutating func watch(_ tick: Int, _ free: Float) {
      let t = Float(tick % 480)
      let orbit = t * (2 * .pi / 240)
      let drift = orbit - 0.32 * sin(orbit)
      let peek = pulse(t, 43, 83, 92, 147)
      let listen = pulse(t, 214, 277, 308, 383)
      let nod = pulse(t, 331, 366, 376, 416)
      let sweep = pulse(t, 392, 423, 425, 464)
      center.y += free * (0.081 * cos(drift) - 0.054 * peek + 0.05 * listen)
      center.x += near * free * (0.057 * sin(drift) - 0.11 * listen + 0.041 * sweep)
      center.z += free * (0.096 * peek - 0.096 * listen + 0.051 * nod)
      pitch += free * (0.105 * sin(drift - 0.6) + 0.28 * peek - 0.32 * listen + 0.18 * nod)
      yaw += free * (-0.26 * peek + 0.22 * listen - 0.12 * sweep)
      bank += free * (0.092 * cos(orbit + 0.5) - 0.18 * peek + 0.26 * listen - 0.12 * nod)
      let scan = pulse(t, 31, 37, 78, 96) - pulse(t, 197, 203, 249, 271)
      gaze.x += free * (0.057 * scan - 0.068 * sweep)
      gaze.y += free * (-0.045 * scan - 0.032 * nod)
      iris += free * (0.26 * peek - 0.32 * listen + 0.16 * nod)
      glare += free * (0.62 * listen + 0.23 * sweep)
      jaw += free * 0.037 * pulse(t, 258, 294, 302, 326)
      // Lead into the paired narrow / closed cells selected by Encounter.
      let period = 160 + 348 % 53
      let blink = Float((tick + 348 * 13) % period)
      let shut = smooth(blink, Float(period - 4), Float(period)) + 1 - smooth(blink, 5, 11)
      lid += free * (0.72 * shut + 0.17 * listen)
    }

    mutating func emerge(_ t: Float, _ span: Float) {
      let open = 1 - smooth(t, 3, span)
      let check = pulse(t, span - 12, span - 3, span, span + 7)
      pitch += -1.29 * open + 0.16 * check
      yaw += near * (0.82 * open - 0.12 * check)
      bank += 0.63 * open
      lid += 1 - smooth(t, 7, span - 5)
      iris += 0.37 * check
      jaw += 0.067 * check
      center.y -= 0.137 * check
    }

    // The announcement can slow almost to a stop. Keep following the
    // target on the display clock during that wait. Let the pupil lead
    // a correction, then tighten the beak before the next one.
    mutating func track(_ tick: Int, _ hold: Float) {
      let t = Float(tick % 157)
      let glance = pulse(t, 9, 14, 37, 51) - pulse(t, 92, 98, 107, 125)
      let adjust = pulse(t, 17, 43, 55, 86) - pulse(t, 100, 119, 122, 151)
      gaze.y += 0.037 * glance * hold
      pitch -= 0.052 * adjust * hold
      bank += 0.064 * adjust * hold
      center.y += 0.017 * adjust * hold
      lid += 0.14 * pulse(t, 56, 79, 87, 97) * hold
      jaw += 0.028 * pulse(t, 65, 81, 82, 92) * hold
    }

    // Sweep back over the round edge, dive with the lower point and check
    // short of the victim. Cartridge time can stall there indefinitely.
    mutating func tackle(_ b: BattleBeat, _ weight: Float) {
      // The miss clock ends at 145 even without the printed text lead.
      let t = b.missed ? 1.82 * b.age : b.performanceAge
      let h = b.impact
      let late = 1 - smooth(t, 94, 167) * weight
      let finish = smooth(b.contact ?? 0, 0, (near > 0 ? 5 : 2.5) + 5 * late)
      let ready = weight * (1 - finish)
      let pull = pulse(t, 12, 82, 91, 129) * ready
      let vault = pulse(t, 78, 127, 131, 179) * ready
      let glide = smooth(t, 94, 176) * weight * (1 - smooth(h, 2 + 5 * late, 5 + 5 * late))
      let aim = smooth(t, 125, 179) * ready
      let snap = finish * (1 - smooth(h, 5 + 3 * late, 18))
      let recoil = pulse(h, 6, 15, 16, 28)
      let settle = pulse(h, 16, 26, 27, 37)
      let miss = b.missed ? pulse(b.age, 56, 94, 97, 134) : 0
      let line = aim + snap
      // The reverse shot sits lower. Skim the middle of the lane there,
      // and give the near fighter more room to bank on the way back.
      let rise: Float = near > 0 ? 0.10 : 0.22
      let back: Float = near > 0 ? 0.12 : 0.28

      // BattleBeat's dodge is always toward the attacker's local -X.
      center.x += near * (0.18 * pull - 0.19 * vault + 0.14 * recoil) + 0.54 * miss
      center.y += -0.13 * pull + rise * vault - 0.11 * aim + 0.14 * recoil - 0.117 * settle
      center.z += -0.29 * pull + (near > 0 ? 1.31 : 1.21) * glide + back * recoil
      center.z += 0.35 * miss
      pitch += -0.91 * pull + 0.48 * vault + 0.031 * line - 0.54 * recoil + 0.25 * settle
      yaw += -0.26 * pull + 0.17 * vault + 0.54 * line + near * 0.31 * recoil + 0.38 * miss
      pitch += 0.41 * pulse(b.age, 93, 109, 111, 141) * miss
      bank += 0.44 * pull - 0.49 * vault - 0.046 * line + 0.37 * recoil - 0.15 * settle
      jaw += 0.074 * pull + 0.102 * vault + 0.065 * recoil
      crown += 0.027 * pulse(t, 59, 92, 108, 153) * ready
      glare += 0.62 * pull + line
      gaze.y += 0.08 * pull - 0.062 * vault
      iris += 0.28 * pull - 0.36 * line + 0.19 * recoil
      lid += 0.28 * line + 0.53 * pulse(h, 0, 3, 5, 11)
      // On a miss the clash stays dormant and the point carves past.
      strike = snap
    }

    // Turn the crescent into a cradle, sling the loop out of the split
    // beak, then squeeze it with the iris in time with MovePsyche.
    mutating func confusion(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let draw = pulse(t, 5, 28, 31, 49) * weight
      let open = pulse(t, 31, 47, 56, 95) * weight
      let pull = pulse(t, 77, 119, 219, 261) * weight
      let phase = (t + max(0, h) - 86) * 0.115
      let tug = sin(phase) * pull
      let breakaway = pulse(h, 0, 5, 6, 17)
      let dip = pulse(h, 7, 16, 17, 29)
      let lift = pulse(h, 17, 26, 27, 37)
      center.y += -0.116 * draw + 0.055 * pull - 0.156 * dip + 0.051 * lift
      center.x += near * (0.094 * draw + 0.045 * tug - 0.08 * breakaway)
      center.z += -0.138 * draw - 0.072 * pull - 0.14 * breakaway + 0.048 * dip
      pitch += -0.68 * draw + 0.42 * open - 0.23 * pull + 0.12 * tug
      pitch += -0.51 * breakaway + 0.38 * dip - 0.13 * lift
      yaw += -0.32 * draw + 0.44 * open + 0.22 * pull + near * (0.15 * tug - 0.23 * dip)
      bank += 0.34 * draw - 0.15 * open + 0.31 * pull - 0.32 * breakaway
      glare += draw + 0.67 * pull
      lid += 0.79 * draw + 0.12 * pull + 0.76 * dip
      iris += -0.43 * open + 0.24 * pull + 0.13 * tug - 0.45 * breakaway
      gaze.x += 0.045 * open + 0.052 * tug
      gaze.y += -0.043 * draw + 0.06 * cos(phase) * pull
      jaw += 0.143 * open + 0.043 * pull + 0.089 * breakaway
      crown += 0.033 * open + 0.016 * pull
      cast = open
    }

    mutating func stone(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      if b.move == .rockTomb {
        // Follow the four falling slabs with alternating tips. Stop on
        // the last raised stone until the HP write drops it.
        let gather = pulse(t, 14, 71, 84, 126) * weight
        let hang = smooth(t, 78, 133) * weight
        let last = smooth(t, 237, 289) * weight
        center.y += -0.097 * gather + 0.085 * hang
        center.z += 0.23 * (hang + pulse(h, 0, 10, 12, 32))
        pitch += -0.88 * gather - 0.35 * hang - 0.38 * last
        yaw -= 0.27 * gather
        bank += 0.26 * gather + 0.12 * hang
        gaze.y += 0.094 * hang
        lid += 0.51 * gather + 0.32 * last
        jaw += 0.064 * hang + 0.044 * last
        for i in 0..<4 {
          let a = t - 133 - Float(i) * 39
          let side: Float = i % 2 == 0 ? 1 : -1
          let drop = pulse(a, -24, -3, 0, 14) * weight
          pitch += 0.39 * drop
          bank += 0.23 * side * drop
          center.y -= 0.089 * drop
          gaze.y -= 0.151 * pulse(a, -27, -9, 0, 12) * weight
          iris -= 0.31 * drop
        }
      } else {
        // Make room for the boulder as it rises in front of the nose.
        let rake = pulse(t, 10, 41, 47, 73) * weight
        let cradle = pulse(t, 42, 79, 83, 113) * weight
        let heave = pulse(t, 83, 113, 118, 162) * weight
        let follow = pulse(t, 101, 138, 152, 211) * weight
        center.z += -0.26 * rake - 0.49 * cradle + 0.07 * heave
        // Keep the top horn behind the rising arc until it clears.
        center.z -= 0.52 * pulse(t, 79, 106, 107, 140) * weight
        center.y += -0.13 * rake + 0.063 * cradle - 0.096 * heave
        pitch += 0.46 * rake - 0.84 * cradle + 0.46 * heave - 0.16 * follow
        yaw += -0.38 * cradle + 0.27 * heave
        bank += 0.32 * rake - 0.28 * heave
        gaze.y += -0.06 * rake + 0.11 * heave - 0.043 * follow
        lid += 0.52 * cradle
        jaw += 0.114 * heave
        iris -= 0.37 * heave
      }
      let drop = pulse(h, 0, 6, 8, 20)
      let rock = pulse(h, 9, 19, 20, 36)
      center.y -= 0.133 * drop
      pitch += (b.move == .rockTomb ? 0.59 : 0.25) * drop - 0.19 * rock
      bank -= 0.19 * drop
      lid += 0.39 * drop
      glare += b.force * weight
    }

    mutating func focus(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      if b.move == .harden || b.move == .defenseCurl {
        // Edge-on eclipse, facets locked precisely at the metallic flash.
        let turn = pulse(t, 17, 78, 115, 172) * weight
        let lock = pulse(t, 76, 116, 140, 197) * weight
        let ring = pulse(t, 142, 166, 170, 205) * weight
        center.y += -0.105 * turn + 0.132 * lock - 0.087 * ring
        pitch += -0.48 * turn + 0.53 * lock - 0.15 * ring
        yaw += 1.24 * turn - 0.16 * ring
        bank -= 0.17 * turn
        lid += 0.97 * turn - 0.38 * lock
        iris -= 0.4 * lock
        glare += lock
      } else {
        let load = b.charging * weight
        let flare = (b.status ? b.force : pulse(t, 48, 90, 139, 198)) * weight
        let snap = pulse(b.impact, 0, 5, 7, 18)
        pitch += -0.37 * load + 0.27 * flare - 0.33 * snap
        yaw += 0.36 * flare - 0.18 * load
        bank += 0.28 * load - 0.21 * flare
        center.y += 0.079 * flare - 0.12 * load
        glare += flare
        lid += 0.46 * load
        iris -= 0.36 * flare
        jaw += (b.move == .leer ? 0 : 0.102) * flare
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Turn the blade flat to the passing blow and look back after it.
        let slip = pulse(t, 44, 81, 93, 132)
        let look = pulse(t, 74, 103, 109, 144)
        bank += 1.04 * slip - 0.31 * look
        pitch += -0.42 * slip + 0.56 * look
        yaw += 0.64 * slip - 0.24 * look
        lid += 0.48 * slip
        gaze.x -= 0.16 * look
        return
      }
      let brace = smooth(b.performanceAge, 55, 133) * weight
      let pressure = b.pressure * weight
      let drain = b.move == .absorb || b.move == .megaDrain || b.move == .gigaDrain
      let struggle = sin((t + max(0, h)) * 0.26) * (drain ? max(brace, pressure) : pressure)
      let twist = b.move == .confusion ? pulse(t, 76, 119, 220, 260) * weight : 0
      if !b.ranged {
        center.z += 0.24 * pulse(b.performanceAge, 15, 74, 98, 152) * weight
      }
      center.y -= 0.103 * brace + 0.023 * struggle
      pitch += 0.29 * brace - 0.39 * pressure + 0.091 * struggle
      bank += -0.19 * brace - 0.27 * pressure + 0.14 * struggle
      yaw += 0.28 * brace - 0.23 * pressure
      pitch += 0.51 * sin((t + max(0, h) - 86) * 0.115) * twist
      glare += 0.63 * brace
      iris += 0.19 * brace - 0.42 * pressure
      lid += 0.26 * brace + 0.53 * pressure
      jaw += 0.047 * pressure + 0.032 * twist

      // The glancing blow hits the beak, rocks the heavy disc past level
      // and leaves the split tips rattling through a second, smaller catch.
      let pinch = pulse(h, 0, 3, 4, 10)
      let toss = pulse(h, 0, 7, 8, 18)
      let catchWeight = pulse(h, 8, 17, 18, 28)
      let check = pulse(h, 18, 26, 27, 37)
      let bury = b.move == .rockTomb
      center.z -= 0.097 * pinch
      center.y += (bury ? -0.14 : 0.038) * toss - 0.14 * catchWeight + 0.036 * check
      pitch += (bury ? 0.63 : -0.76) * toss + 0.47 * catchWeight - 0.18 * check
      yaw += 0.52 * pinch - 0.35 * toss + 0.14 * catchWeight
      bank += -0.67 * toss + 0.41 * catchWeight - 0.15 * check
      jaw += 0.125 * pulse(h, 2, 8, 10, 18) + 0.037 * check
      crown += 0.038 * pinch
      iris += 0.37 * catchWeight - 0.21 * check
      lid += pulse(h, 0, 3, 8, 16) + 0.29 * pulse(h, 14, 18, 19, 26)
      gaze.y -= 0.069 * catchWeight

      if b.knockout {
        // Lose levitation. Fall onto the round back and rock there like
        // a bowl, with the two tips pointing up until the recall.
        let turn = smooth(h, 7, 24)
        let swing = smooth(h, 24, 33)
        let settle = smooth(h, 33, 42)
        ground = smooth(h, 9, 16)
        let u = max(0, min(1, (h - 25) / 7))
        bounce = 0.042 * 4 * u * (1 - u)
        let rock = -1.80 + 0.37 * swing - 0.21 * settle + 0.07 * smooth(h, 42, 52)
        pitch += (rock - pitch) * turn
        yaw += (-0.46 - yaw) * turn
        bank *= 1 - turn
        jaw += (0.051 + 0.063 * (swing - settle) - jaw) * turn
        lid = max(lid, smooth(h, 2, 8))
      }
    }

    // A low bow, then both horns raised as a chalice. The short response
    // to a KO also plays for opponents, who never receive MoveFinish.cheer.
    mutating func salute(_ t: Float, _ weight: Float) {
      let bow = pulse(t, 0, 11, 13, 23) * weight
      let loft = pulse(t, 11, 29, 35, 56) * weight
      let ring = pulse(t, 36, 52, 54, 67) * weight
      let nod = pulse(t, 50, 64, 66, 79) * weight
      center.y += -0.13 * bow + 0.11 * loft - 0.097 * ring + 0.058 * nod
      pitch += 0.53 * bow - 1.57 * loft + 0.29 * ring - 0.18 * nod
      bank += 0.24 * bow - 0.28 * loft + 0.31 * ring
      yaw += near * (-0.22 * bow + 0.37 * loft - 0.18 * ring)
      lid += 0.91 * bow + 0.68 * nod
      iris += 0.36 * loft
      jaw += 0.123 * loft + 0.063 * nod
      crown += 0.036 * pulse(t, 9, 18, 23, 37) * weight
      gaze.y += 0.072 * loft
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 348, joints.count == 9, joints[0].name == "Crescent",
      joints[2].name == "LowerBeak", joints[5].name == "LPupil", joints[8].name == "RPupil"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    var moon = Moon(near: -side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 9, 56, 79)
    var ownTravel = false
    if let b = beat {
      b.apply(&stage, actor: side)
      let attacking = b.side == side
      let rocks = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : rocks ? 382 : b.move == .absorb ? 426 : 264
      let weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 42, end - 1)
      let load = weight * (1 - smooth(b.impact, 0, 10))
      if attacking || !b.targetsSelf {
        let relax = 1 - smooth(b.impact, 18, 37)
        busy = max(busy, max(smooth(b.age, 0, 23) * weight, smooth(b.impact, 0, 5)) * relax)
        if !b.status && !b.missed {
          let hold = smooth(b.performanceAge, 165, 193) * (1 - smooth(b.contact ?? 0, 0, 2))
          moon.track(event.tick, hold * weight)
        }
      }
      if attacking {
        if !b.ranged {
          ownTravel = true
          moon.tackle(b, weight)
        } else if b.move == .confusion {
          moon.confusion(b, load)
        } else if rocks {
          moon.stone(b, load)
        } else {
          moon.focus(b, load)
        }
        if b.knockout {
          let answer = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.5
          moon.salute(answer, 1 - smooth(cheer, 0, 10))
          busy = max(busy, pulse(answer, 0, 8, 58, 79))
        }
      } else if !b.targetsSelf {
        moon.defend(b, load)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 5)) }
      }
    } else if event.inBattle && cheer == 0 {
      let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if entry >= 0 { moon.emerge(entry, hero ? 27 : 25) }
    }
    if event.inBattle, let finish = event.finish {
      if hero && finish.won {
        // MoveFinish turns the partner to face the trainer. Follow with
        // the near eye: a full head-on turn would hide both eyes.
        var marks = [species: stage]
        finish.stage(&marks, ally: species)
        if let pose = marks[species] {
          moon.yaw += 0.16 * (pose.yaw - stage.yaw)
          stage.yaw = pose.yaw
          stage.tilt = pose.tilt
          moon.center.y -= 0.61 * (pose.lift - stage.lift)
        }
        if cheer > 0 {
          moon.salute(cheer, 1)
          // Carry the high salute round in one complete revolution.
          // Finish the turn before the winner's text can wait on input.
          moon.pitch -= 2 * .pi * smooth(cheer, 29, 56)
          moon.yaw += 0.41 * pulse(cheer, 12, 26, 41, 58)
        }
      } else if !hero && !finish.won {
        let proud = beat.map { smooth($0.impact, 68, 88) } ?? 1
        moon.pitch -= 0.29 * proud
        moon.bank += 0.18 * proud
        moon.glare += 0.65 * proud
      }
    }
    moon.watch(event.tick, 1 - busy)
    return solve(joints, moon, stage, ownTravel, beat?.impact ?? -1)
  }

  private static func about(_ p: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(p - q.act(p), 1)
    return m
  }

  private static func solve(
    _ joints: [RescueJoint], _ moon: Moon, _ stage: Pose, _ ownTravel: Bool, _ h: Float
  ) -> [M] {
    let pivot = joints[0].pivot
    let upper = Q(angle: -moon.crown, axis: x)
    let lower = Q(angle: moon.jaw, axis: x)
    let turn = Q(angle: moon.yaw, axis: y) * Q(angle: moon.near * moon.bank, axis: z)
      * Q(angle: moon.pitch, axis: x)
    var center = moon.center
    // BattleInk anchors the Tackle flash relative to the victim 2.6 tiles
    // away. Aim the lower horn at that point.
    if moon.strike > 0 {
      let lowerHorn = joints.surface.tip(0, toward: z - 0.1 * y, or: pivot)
      let horn = turn.act(lowerHorn - pivot)
      let contact = V(0, 0.52, moon.near < 0 ? 2.07 : 2.30)
      center += (contact - horn - center) * moon.strike
    }
    if moon.cast > 0 {
      let hinge = joints[1].pivot
      let top = upper.act(joints.surface.tip(1, toward: z, or: hinge) - hinge)
      let bottom = lower.act(joints.surface.tip(2, toward: z, or: hinge) - hinge)
      let beak = turn.act(hinge + (top + bottom) * 0.5 - pivot)
      center += (V(0, 0.84, 0.54) - beak - center) * moon.cast
    }

    // Use the rolling radius while falling, then the support directly under the stone.
    center.y = max(center.y, 0.89)
    let along = V2(0.8, -0.6) * -moon.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), stage.lift, dot(stage.position, along))
    if moon.ground > 0 {
      let down = turn.inverse.act(-y)
      let radius = distance(joints.surface.end(0, from: pivot), pivot)
      let edge = joints.surface.reach(0...0, from: pivot, toward: down, or: pivot.y)
      let support = h < 24 ? max(radius, edge) : edge
      let fall = max(0, min(1, (h - 11) / 14))
      let recall = smooth(h, 35, 46)
      let height = support + 0.36 * (1 - fall * fall) + moon.bounce
      center.y += (height - stage.lift * (1 - recall) - center.y) * moon.ground
      // Advance by the arc swept along the back as it rolls.
      let roll = support * max(-0.23, min(0.15, moon.pitch + .pi / 2))
      let shift = Q(angle: moon.yaw, axis: y).act(z * roll) - travel
      let seated = smooth(h, 16, 25) * (1 - recall)
      center.x += (shift.x - center.x) * seated
      center.z += (shift.z - center.z) * seated
    }

    // Field applies pitch about the turf. Remove that lever and the
    // borrowed gait's yaw. Only the airborne charge replaces stage travel.
    // Encounter stores the two starting yaws rounded to milliradians.
    // Work on the exact attack axis for the tip and beak contacts.
    let heading = atan2(along.x, along.y) - (moon.near < 0 ? 2.215 : -0.927)
    let level = Q(angle: -stage.tilt, axis: x) * Q(angle: heading - stage.yaw, axis: y)
    if ownTravel { center -= travel }
    let rotation = level * turn
    var root = M(rotation)
    root.columns.3 = SIMD4(level.act(center) - rotation.act(pivot), 1)
    var result = Array(repeating: root, count: joints.count)
    result[1] = root * about(joints[1].pivot, upper)
    result[2] = root * about(joints[2].pivot, lower)
    for i in [3, 6] {
      let s: Float = i == 3 ? 1 : -1
      let rim = joints[i].pivot
      let shut = min(1, max(0, moon.lid))
      let open = 1 - shut
      let slant = min(1, moon.glare) * open
      // Flatten the cornea onto its sloping seat as the aperture closes.
      // A narrow lip survives at full closure, including on UV boundaries.
      var lid = M(diagonal: SIMD4(1 - 0.96 * shut, 1 - 0.88 * shut, 1, 1))
      lid.columns.2.x = -s * 0.067 * shut
      lid.columns.2.y = -0.19 * slant
      lid.columns.3 = SIMD4(rim, 1) - lid * SIMD4(rim, 0)
      let arch = 0.006 * shut
      lid.columns.3.y -= arch
      var corner = lid
      corner.columns.3.y += arch
      result[i] = root * lid
      result[i + 1] = root * corner

      // Roll the slit about the optical center underneath the dome.
      // Dilation is across the painted pupil only, about its front pole.
      let look = simd_clamp(moon.gaze * open, SIMD2(-0.10, -0.085), SIMD2(0.13, 0.085))
      let q = Q(angle: -s * look.x, axis: y) * Q(angle: s * look.y, axis: z)
      let width = min(1.38, max(0.55, moon.iris))
      var pupil = M(diagonal: SIMD4(1, 1, width, 1))
      pupil.columns.3.z = (1 - width) * (-146 / 768)
      result[i + 2] = result[i] * about(joints[i + 2].pivot, q) * pupil
    }
    return result
  }
}
