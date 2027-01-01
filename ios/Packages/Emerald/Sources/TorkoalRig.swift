import simd

// skin324 builds a rigid shell with a three-link extensible neck. Work in
// level battle space (+Z at the opponent) and solve the four pads separately.
enum TorkoalRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: up) * Q(angle: pitch, axis: right) * Q(angle: roll, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Stance {
    // travel moves the contact marks. shift carries the shell over them.
    var travel = V.zero
    var shift = V.zero
    var shell = V.zero
    var rise: Float = 0.36
    var draw: Float = 0
    var face = V(-0.16, 0, 0)
    var gape: Float = 0
    var squint: Float = 0
    var tail = V(0.085, 0, 0)
    var flick: Float = 0
    var pressure: Float = 0
    var draft: Float = 0
    var snort: Float = 0
    var curl: Float = 0
    var stride: Float = 0
    var tuck: Float = 0
    var stamp: Float = 0
    var down: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      // A long intake, two little snorts, then a suspicious look around
      // the rim. The tail gives a delayed flick when the chin comes back.
      let t = Float(tick % 382)
      let inhale = pulse(t, 6, 57, 62, 81)
      let puff = pulse(t, 62, 73, 75, 91) + 0.68 * pulse(t, 91, 98, 99, 117)
      let listen = pulse(t, 142, 184, 218, 267)
      let peek = pulse(t, 185, 205, 211, 232)
      let nod = pulse(t, 284, 333, 342, 363)
      let rouse = pulse(t, 345, 363, 364, 381)
      let breath = sin(Float(tick) * 0.038)
      shift = V(-0.028 * listen, 0.012 * breath + 0.017 * inhale - 0.026 * puff,
        -0.032 * inhale + 0.049 * peek) * quiet
      shell = V(0.046 * puff - 0.032 * inhale, 0.055 * listen, 0.045 * listen) * quiet
      rise += (0.066 * breath + 0.22 * inhale - 0.17 * puff + 0.31 * listen) * quiet
      rise -= (0.24 * nod + 0.15 * peek - 0.095 * rouse) * quiet
      draw = (0.19 * inhale + 0.13 * nod - 0.06 * peek) * quiet
      face += V(-0.18 * inhale + 0.21 * puff + 0.28 * nod - 0.14 * rouse,
        0.56 * listen - 0.24 * peek, -0.22 * listen + 0.31 * peek) * quiet
      squint = (puff + 0.45 * peek + 0.6 * nod) * quiet
      gape = (0.105 * inhale + 0.074 * rouse) * quiet
      snort = puff * quiet
      curl = (pulse(t, 71, 84, 86, 107) + 0.71 * pulse(t, 99, 112, 114, 132)) * quiet
      pressure = (0.22 * breath + 0.43 * inhale + 0.74 * puff - 0.36 * nod) * quiet
      draft = (0.65 * puff + 0.36 * peek) * quiet
      tail.y = (0.22 * sin(Float(tick) * 0.028) - 0.35 * listen + 0.25 * rouse) * quiet
      tail.x += (0.28 * puff - 0.32 * nod) * quiet
      flick = (pulse(t, 222, 235, 236, 249) - 0.63 * pulse(t, 244, 255, 257, 273)) * quiet
    }

    // Sink between splayed elbows. Only the soft neck shortens.
    mutating func compress(_ amount: Float) {
      shift += V(-0.015, -0.066, -0.062) * amount
      shell.x += 0.099 * amount
      draw += 0.29 * amount
      rise -= 0.20 * amount
      face.x += 0.18 * amount
      squint += 0.67 * amount
      tail.x += 0.23 * amount
    }

    // A low, two-step shell rush. Stop under the rim and wait for the
    // HP write before straightening the neck. Bite catches and pulls back.
    mutating func rush(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let bite = b.move == .bite
      let t = b.performanceAge * (bite ? 1.72 : b.move == .quickAttack ? 1.25 : 1)
      let close = smooth(b.contact ?? 0, 0, bite ? 4 : b.move == .tackle && b.side < 0 ? 5 : 3)
      let wind = weight * (1 - close)
      let coil = pulse(t, 13, 59, 64, 88) * wind
      let step = arc(t, 74, 109) * wind
      let jump = arc(t, 118, 158) * wind
      let set = smooth(t, 120, 158) * wind
      let hit = pulse(h, 0, 4, 6, 15)
      let yank = bite ? pulse(h, 5, 10, 12, 19) : 0
      let push = close * (1 - smooth(h, 9, 29))
      let back = arc(h, 9, 29)
      let catchStep = pulse(h, 24, 29, 30, 37)
      let approach = 0.36 * smooth(t, 74, 109) + 0.56 * smooth(t, 118, 158)
      travel.z = approach * wind + (bite ? 1.28 : 1.24) * push
      travel.y = 0.075 * step + 0.14 * jump + 0.14 * back
      travel.y += 0.069 * (4 * close * (1 - close)) + 0.105 * (4 * weight * (1 - weight))
      stride = step - jump + 0.7 * back
      tuck = 0.61 * jump + 0.72 * back
      compress(coil + 0.62 * pulse(t, 101, 110, 113, 125) * wind + 0.72 * catchStep)
      shift.z += 0.094 * hit - 0.084 * yank
      shell += V(0.09 * jump + 0.19 * hit - 0.13 * back,
        0.16 * coil - 0.14 * step + 0.12 * jump - 0.15 * hit, 0.094 * (jump - step))
      draw += 0.27 * (step + jump) + 0.30 * set + 0.19 * back - 0.11 * hit
      rise += 0.22 * jump - 0.14 * set - 0.20 * hit + 0.44 * yank + 0.28 * back
      face += V(0.20 * set + 0.20 * hit - 0.28 * yank, -0.22 * coil + 0.16 * hit, 0.19 * yank)
      gape += bite ? 0.59 * (set + 0.61 * jump) + 0.18 * back : 0.20 * hit
      tail.x += 0.29 * (step + jump) - 0.38 * hit + 0.24 * back
      tail.y += 0.42 * (step - jump) + 0.38 * yank
      pressure += 0.6 * coil + hit
      draft += 1.4 * (step + jump) + 0.83 * hit - 0.72 * back
      snort += pulse(h, 4, 9, 11, 17)
      curl += pulse(h, 10, 16, 17, 26)
    }

    // Body Slam leads with the heavy plastron. Rock back on the hind
    // pair, tuck all four pads for the vault and spread on the downswing.
    mutating func slam(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact, t = b.performanceAge
      let wait = weight * (1 - smooth(h, 0, 5))
      let wind = pulse(t, 12, 57, 66, 85) * wait
      let hop = arc(t, 76, 119) * wait
      let set = smooth(t, 99, 126) * wait
      let vault = arc(h, 0, 9)
      let fall = pulse(h, 5, 9, 11, 19)
      let back = arc(h, 13, 30)
      let caught = pulse(h, 26, 30, 31, 37)
      let launch = smooth(h, 0, 9)
      let run = 0.72 * smooth(t, 76, 119) * weight
      travel.z = (run + (1.31 - run) * launch) * (1 - smooth(h, 13, 30))
      travel.y = 0.13 * hop + 0.47 * vault + 0.19 * back + 0.42 * weight * (1 - weight)
      compress(wind + 0.65 * set + 0.92 * fall + 0.66 * caught)
      stride = -hop + 0.5 * back
      tuck = 0.51 * hop + vault + 0.59 * back
      shell += V(-0.22 * vault + 0.068 * fall, -0.16 * set + 0.21 * vault, -0.11 * vault)
      rise += 0.64 * vault + 0.27 * back
      draw += 0.34 * vault + 0.16 * fall
      face += V(-0.29 * vault + 0.29 * fall, 0.42 * vault, -0.15 * back)
      gape += 0.28 * vault
      tail.x += 0.36 * hop - 0.51 * vault + 0.22 * back
      flick += vault - fall
      pressure += 0.53 * set + 1.03 * fall
      draft += hop + 1.24 * vault - 0.68 * back
      snort += fall
      curl += pulse(h, 12, 18, 19, 28)
    }

    // Stoke the furnace, work the throat like a bellows, vent the charge.
    // Ember fires three coals at 56, 60, 64. Hold all four feet against
    // the thrust. Age can stop on any frame of the emission.
    mutating func breathe(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let t = b.age + max(0, h)
      let fire = b.move == .ember
      let furnace = b.move.rawValue == "overheat"
      let hold = weight * (1 - smooth(h, 0, 13))
      let load = pulse(t, 3, 28, 35, 52) * hold
      let fill = pulse(t, 15, 46, 49, 60) * hold
      let blast = pulse(t, 47, 56, furnace ? 131 : 75, furnace ? 182 : 106) * hold
      var kick = pulse(t, 55, 63, 66, 92)
      if fire {
        kick = 0
        for frame: Float in [56, 60, 64] {
          kick += pulse(t, frame - 2, frame, frame + 0.5, frame + 3)
        }
      }
      kick *= hold
      let empty = (furnace ? pulse(t, 136, 168, 183, 219) : pulse(t, 69, 86, 91, 125)) * hold
      let stop = pulse(h, 0, 5, 6, 17)
      let settle = pulse(h, 8, 18, 21, 34)
      compress(0.83 * load + 0.49 * empty + 0.45 * settle)
      shift.z += 0.08 * blast - 0.053 * kick - 0.09 * stop
      shell.x += -0.115 * fill + 0.095 * blast - 0.063 * kick
      rise += 0.64 * fill - 0.19 * blast + 0.11 * kick + 0.31 * stop
      face += V(-0.48 * fill + 0.14 * blast - 0.13 * kick - 0.29 * stop,
        0.25 * load - 0.17 * empty, 0.13 * fill - 0.11 * empty)
      draw += 0.18 * fill - 0.09 * blast + 0.10 * kick
      gape += 0.24 * fill + 0.46 * blast + 0.13 * kick + 0.17 * stop
      squint += blast
      tail.x += -0.41 * fill + 0.34 * blast + 0.17 * kick
      tail.y += 0.39 * load - 0.47 * empty
      pressure += 0.92 * fill + (furnace ? 1.6 : 0.83) * blast + 0.34 * kick
      draft += 1.06 * blast + 0.41 * kick - 0.31 * fill
      snort += empty + stop
      curl += pulse(furnace ? t - 84 : t, 87, 100, 103, 122) * hold + settle
      if furnace {
        // A sustained exhalation climbs from low at the opponent's
        // feet to a final roaring flare. Sag as the coals go cold.
        let heave = pulse(t, 79, 119, 126, 154) * hold
        rise += 0.44 * heave - 0.21 * empty
        face.x -= 0.28 * heave - 0.23 * empty
        tail.y += 0.59 * heave
        pressure -= 0.81 * empty
        draft += 0.37 * heave
      }
    }

    mutating func display(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let hold = weight * (1 - smooth(h, 0, 12))
      let gather = pulse(t, 8, 34, 39, 73) * hold
      let voice = max(b.force, pulse(t, 36, 76, 127, 183)) * hold
      let answer = pulse(h, 0, 7, 10, 28)
      compress(gather * 0.67)
      switch b.move.rawValue {
      case "bulk up":
        let set = pulse(t, 58, 74, 77, 96) * hold
        let swell = pulse(t, 75, 99, 120, 178) * hold
        compress(0.84 * set)
        shift.y += 0.044 * swell
        rise += 0.46 * swell
        face.x -= 0.31 * swell
        shell.y += 0.14 * set - 0.088 * swell
        pressure += 1.09 * swell
        snort += pulse(t, 115, 125, 129, 142) * hold
        curl += pulse(t, 126, 138, 140, 159) * hold
      case "defense curl", "harden", "bide", "block":
        // Withdraw until the cheeks are framed by the two forelegs.
        compress(voice * (1 - 0.55 * gather))
        draw += 0.22 * voice
        face.x += 0.37 * voice
        tail.x -= 0.69 * voice
        pressure -= 0.61 * voice
        stamp += pulse(t, 28, 47, 49, 67) * hold
        rise += 0.56 * answer
        gape += 0.43 * answer
        snort += answer
      case "attract":
        // A coy double tilt, then a puff through the nose.
        let turn = pulse(t, 79, 98, 110, 146) * hold
        face += V(-0.21 * voice, 0.47 * voice - 0.67 * turn, -0.48 * voice + 0.82 * turn)
        rise += 0.32 * voice
        tail.y += 0.62 * turn - 0.34 * voice
        snort += pulse(t, 107, 117, 119, 130) * hold
        curl += pulse(t, 116, 129, 130, 150) * hold
      case "sunny day", "howl", "rock throw", "rock tomb":
        let toss = b.move == .rockThrow || b.move == .rockTomb
        let drop = toss ? smooth(b.performanceAge, b.move == .rockThrow ? 72 : 105,
          b.move == .rockThrow ? 107 : 146) * voice : 0
        rise += 0.60 * voice - 0.80 * drop
        shell.x -= 0.092 * voice - 0.21 * drop
        face.x -= 0.79 * voice - 1.09 * drop
        gape += 0.48 * voice
        tail.x += 0.35 * drop - 0.29 * voice
        pressure += 1.14 * voice
        draft -= 0.51 * voice
      default:
        let glare = b.move == .leer
        let call = pulse(t, 63, 81, 85, 104) + 0.73 * pulse(t, 97, 115, 120, 146)
        let bark = call * voice
        shift.z += 0.069 * voice
        rise += glare ? -0.21 * voice : 0.40 * voice - 0.22 * bark
        face.x += glare ? 0.24 * voice : -0.27 * voice + 0.16 * bark
        face.y += 0.18 * voice - 0.32 * bark
        gape += glare ? 0 : 0.27 * voice + 0.32 * bark
        squint += voice
        tail.y += 0.33 * voice - 0.48 * bark
        pressure += bark
        snort += glare ? bark : answer
      }
      pressure += answer
      draft += 0.5 * answer
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      guard !b.targetsSelf else { return }
      let t = b.performanceAge, h = b.impact
      if b.missed {
        let sidestep = pulse(b.age, 49, 85, 96, 138)
        travel.x = -0.45 * sidestep
        travel.y = 0.11 * (arc(b.age, 49, 85) + arc(b.age, 96, 138))
        tuck = 6 * travel.y
        shell.y = -0.28 * sidestep
        face.y += 0.69 * sidestep
        compress(0.60 * sidestep)
        return
      }
      let guardUp = b.status ? 0 : smooth(t, 45, 115) * weight * (1 - smooth(h, 0, 6))
      let resist = min(1, b.pressure) * weight * (1 - smooth(h, 0, 8))
      compress(0.63 * guardUp + 0.51 * resist)
      draw += 0.15 * guardUp
      face.y -= 0.28 * guardUp + 0.33 * resist
      pressure += 0.44 * guardUp - 0.52 * resist

      // The neck recoils after the shell. Drag the tail through the
      // rebound, catch the near forefoot, and expel a last pair of jets.
      let delay: Float
      switch b.move {
      case .bite: delay = 4
      case .poisonSting, .lowKick: delay = 7
      case .ember, .waterGun: delay = 2
      default: delay = 0
      }
      let hit = pulse(h, delay, delay + 4, delay + 5, 17)
      let whip = pulse(h, delay + 1, delay + 7, delay + 8, 21)
      let echo = b.move == .doubleKick || b.move == .ember
        ? pulse(h, 10, 14, 15, 21) : 0
      let plant = pulse(h, 12, 18, 19, 25)
      let home = b.knockout ? 0 : arc(h, 19, 32)
      let settle = b.knockout ? 0 : pulse(h, 28, 32, 33, 37)
      let shove = smooth(h, delay, 16)
      travel.z = -0.32 * shove * (b.knockout ? 1 : 1 - smooth(h, 19, 32))
      travel.y = 0.128 * arc(h, delay, 16) + 0.08 * home
      shell += V(-0.20 * hit + 0.08 * plant, -0.17 * hit + 0.12 * echo, 0.105 * whip)
      shift.z -= 0.077 * hit
      face += V(-0.47 * whip + 0.19 * plant, 0.35 * whip - 0.29 * echo, -0.26 * hit)
      rise += 0.53 * whip + 0.17 * echo
      draw += 0.25 * hit - 0.058 * whip
      gape += 0.42 * hit + 0.21 * echo
      squint += hit + echo
      tail.x -= 0.45 * whip
      flick += whip - 0.68 * plant
      tuck += 0.61 * hit + 0.48 * home
      stride -= 0.58 * hit
      compress(0.78 * plant + 0.56 * settle)
      pressure += hit + echo
      draft -= 1.22 * hit - 0.52 * plant
      snort += plant
      curl += pulse(h, 17, 24, 25, 34)
      if b.knockout {
        // First lose the air in the stack, then let the long neck roll
        // onto the cheek. Remain down through the external recall/scale.
        down = smooth(h, 14, 33)
        let fall = smooth(h, 17, 32)
        let bounce = arc(h, 32, 40)
        shift += V(0.046, -0.084, 0.055) * down
        shell += V(0.081, 0.075, -0.088) * down
        rise = rise * (1 - fall) - 0.39 * fall + 0.087 * bounce
        face += V(0.34, 0.52, -0.72) * fall
        draw *= 1 - fall
        gape += 0.13 * down
        tail.x -= 0.77 * down
        tail.y += 0.45 * down
        snort += 0.43 * bounce
      }
    }

    mutating func salute(_ t: Float, _ strength: Float, jumping: Bool) {
      let bow = pulse(t, 0, 10, 12, 22) * strength
      let proud = pulse(t, 11, 27, 38, 57) * strength
      let land = pulse(t, 33, 41, 43, 54) * strength
      compress(bow + 0.77 * land)
      rise += 0.64 * proud
      shift.y += 0.028 * proud
      shell.x -= 0.105 * proud
      face += V(-0.57, 0.32, -0.18) * proud
      gape += 0.51 * proud
      pressure += 1.22 * proud
      draft -= 0.42 * proud
      snort += land
      curl += pulse(t, 42, 51, 52, 60) * strength
      tail.y += 0.51 * proud
      flick -= land
      if jumping {
        tuck += 0.86 * arc(t, 13, 39)
      } else {
        stamp += pulse(t, 12, 25, 28, 39) * strength
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 31, joints[0].name == "Carapace", joints[5].name == "Beak",
      joints[18].name == "RHindPad", joints[30].name == "RCurl"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = species == event.ally.species
    let actor: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var busy = pulse(cheer, 0, 8, 48, 71)
    if let b = beat {
      b.apply(&stage, actor: actor)
      let stone = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 40, end - 1)
      if b.side == actor || !b.targetsSelf {
        let last: Float = b.knockout ? 89 : 37
        let active = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 5))
        busy = max(busy, active * (1 - smooth(b.impact, last - 18, last)))
      }
    }
    var p = Stance(event.tick, 1 - busy)
    if let b = beat {
      if b.side != actor {
        p.defend(b, weight)
      } else {
        switch b.move.rawValue {
        case "ember", "overheat", "water gun": p.breathe(b, weight)
        case "body slam": p.slam(b, weight)
        case "attract", "sunny day", "bide": p.display(b, weight)
        default:
          if b.ranged { p.display(b, weight) } else { p.rush(b, weight) }
        }
        if b.knockout {
          p.salute(b.impact - 28, 1 - smooth(cheer, 0, 10), jumping: false)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 {
        p.tuck = 1 - smooth(t, -16, -1)
        p.draw += 0.43 * p.tuck
        p.compress(pulse(t, -5, 0, 1, hero ? 7 : 14))
      }
    }
    if !hero && event.inBattle && event.finish?.won == false {
      let proud = beat.map { smooth($0.impact, 63, 87) } ?? 1
      p.rise += 0.28 * proud
      p.face.x -= 0.16 * proud
      p.pressure += 0.61 * proud
    }
    if cheer > 0 {
      p.salute(cheer, 1, jumping: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
      // Complete the trainer turn between takeoff and touchdown.
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }

    // BattleBeat moves a common actor origin. Replace that path with the
    // tortoise's foot marks. Field applies tilt and yaw after the palette.
    // Keep MoveFinish lift, materialization and the final faint external.
    let yaw: Float = hero ? 2.215 : -0.927
    let x = dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let z = dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    let level = turn(-stage.tilt) * turn(0, -stage.yaw)
    var correction = p.travel - V(x, stage.lift, z)
    if let b = beat, b.knockout && b.side != actor {
      // Hold the landing mark through the collapse. Give back vertical
      // control first and only move off that mark once lifted clear.
      correction.y *= 1 - smooth(b.impact, 30, 36)
      correction *= 1 - smooth(b.impact, 37, 48)
    }
    var space = M(level)
    space.columns.3 = SIMD4(level.act(correction), 1)
    if beat?.move == .bulkUp {
      // Flex scales around the origin after skinning. Cancel that growth
      // at the pads and carry the expansion in the neck and stack instead.
      let k = 1 / stage.scale
      space = M(diagonal: SIMD4(k, k, k, 1)) * space
    }
    return solve(joints, p, -actor, Float(event.tick), space)
  }

  // Map a bind pivot to its solved position. Scale in local axes before
  // rotation, so telescoping one neck link cannot scale the next or the head.
  private static func place(_ pivot: V, _ point: V, _ q: Q, _ scale: V = V(repeating: 1)) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(point - q.act(pivot * scale), 1)
    return m
  }

  private static func solve(_ j: [RescueJoint], _ p: Stance, _ side: Float, _ tick: Float, _ space: M)
    -> [M]
  {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(side, 1, 1)
    let root = j[0].pivot
    let body = turn(p.shell.x, side * p.shell.y, side * p.shell.z)
    var center = root + p.shift * mirror
    func shell(_ v: V) -> V { center + body.act(v - root) }
    // The plastron clears the floor by only 64 packed units in the bind.
    for point in [V(0, 64, -204), V(0, 84, 14), V(0, 84, -423)] {
      center.y += max(0, 0.004 - shell(point / 768).y)
    }
    m[0] = place(root, center, body)

    // Keep the feet rigid through the stripe, including the twelve claws.
    // Roll the thick middle row outward as the distance to the shell closes.
    for i in stride(from: 11, through: 17, by: 2) {
      let knee = j[i].pivot, ankle = j[i + 1].pivot
      let s: Float = ankle.x < 0 ? -1 : 1
      let front: Float = i < 15 ? 1 : -1
      let lead = s * side * front
      let stomp = i < 15 && lead > 0 ? p.stamp : 0
      let swing = p.stride * lead
      let lift = 0.054 * abs(swing) + 0.075 * p.tuck + 0.086 * stomp
      let pitch = 0.24 * swing + front * 0.31 * p.tuck - 0.21 * stomp
      let pad = turn(pitch, s * (0.16 * p.tuck + 0.28 * stomp))
      let target = ankle + V(s * (0.047 * stomp - 0.024 * p.tuck), lift,
        0.083 * swing - 0.046 * front * p.tuck + 0.054 * stomp)
      let upper = shell(knee) - knee
      let lower = target - ankle
      let bend = max(0, lower.y - upper.y)
      let elbow = knee + 0.54 * upper + 0.46 * lower + V(0.39 * s, 0, -0.26 * front) * bend
      let roll = turn(0.37 * (p.shell.x + pitch), side * 0.41 * p.shell.y, -0.59 * s * bend)
      m[i] = place(knee, elbow, roll)
      m[i + 1] = place(ankle, target, pad)
    }

    // Roll a lifted S through the band, then level the face independently.
    let extensionZ = min(1.12, max(0.58, 1 - p.draw))
    let radius = 1 + 0.095 * p.draw + 0.047 * p.gape
    var point = shell(j[1].pivot)
    for i in 1...3 {
      // Shorten less at the roots of tight bends to keep an inside
      // radius under the rim and at the underside of the jaw.
      let bend: Float = i == 1 ? 0.56 : i == 2 ? 1.14 : 0.81
      let pitch = -p.rise * bend + (i == 1 ? 0.65 * p.shell.x : 0)
      let aim = i == 3 ? 0.6 * pitch + 0.4 * p.face.x : pitch
      let q = turn(aim, side * p.face.y * Float(i) * 0.26, side * p.face.z * Float(i) * 0.21)
      let scale = V(radius, radius, max(extensionZ, 0.54 + 0.42 * abs(aim)))
      m[i] = place(j[i].pivot, point, q, scale)
      point += q.act((j[i + 1].pivot - j[i].pivot) * scale)
    }
    let head = turn(p.face.x, side * p.face.y, side * p.face.z)
    let mouth = turn(min(0.64, p.gape))
    // The contact point rolls from the beak onto the lower cheek on KO.
    // Test the actual hinged lip and the two blended jowl corners.
    let cheek: Float = side > 0 ? 96 : -97
    for v in [V(0, 254, 885), V(53 * side, 263, 876), V(-1, 277, 935),
      V(cheek, 276, 837), V(87 * side, 282, 757)]
    {
      let w: Float = v.z == 837 ? 0.87 : v.z == 757 ? 0.38 : 1
      let hinge = v / 768 - j[5].pivot
      let chin = v / 768 + w * (mouth.act(hinge) - hinge)
      point.y = max(point.y, 0.002 - head.act(chin - j[4].pivot).y)
    }
    m[4] = place(j[4].pivot, point, head)
    m[5] = m[4] * place(j[5].pivot, j[5].pivot, mouth)
    for i in 6...7 {
      let eye = j[i].pivot
      let press = min(1, p.squint)
      let lid = turn(0.15 * press - 0.13 * p.down)
      m[i] = m[4] * place(eye, eye - up * (0.009 * press), lid, V(1, 1 - 0.25 * press, 1))
    }

    point = shell(j[8].pivot)
    for i in 8...10 {
      let u = Float(i - 8)
      let pitch = p.tail.x * (0.64 + 0.44 * u) + 0.14 * u * p.flick
      let yaw = p.tail.y * (0.52 + 0.53 * u) + 0.41 * u * p.flick
      let q = turn(pitch, side * yaw)
      m[i] = place(j[i].pivot, point, q)
      if i < 10 { point += q.act(j[i + 1].pivot - j[i].pivot) }
    }
    smoke(j, p, side, tick, &m)
    return m.map { space * $0 }
  }

  private static func smoke(_ j: [RescueJoint], _ p: Stance, _ side: Float, _ tick: Float, _ m: inout [M]) {
    func position(_ joint: Int, _ v: V) -> V {
      let a = m[joint] * SIMD4(v / 768, 1)
      return V(a.x, a.y, a.z)
    }
    // The funnel follows the vent. Above it the cloud rises vertically,
    // drifting against the charge. Stagger the rolls as hot air reaches
    // the cap. On a faint, shut the vent before the upper curls disperse.
    let vent = position(0, V(0, 802, -205))
    let heat = min(1.6, max(-0.8, p.pressure))
    let phase = tick * 0.057
    let width = 1 + 0.28 * heat
    let height = 1 + 0.22 * heat
    func puff(_ i: Int, _ x: Float, _ y: Float, _ z: Float, _ size: Float, _ stretch: V) {
      let wave = phase - 6.6 * y + 3 * x
      let flow = y * (1 + 0.10 * cos(wave))
      let drift = side * (0.105 * sin(wave) + 0.13 * p.shell.y)
      let trail = -0.37 - 0.59 * p.draft + 0.11 * cos(phase * 0.63 - 3 * y)
      let delta = V(x * width + drift * flow, flow * height, z * width + trail * flow)
      let fade = 1 - smooth(p.down, y * 1.2, 0.48 + y * 1.2)
      let r = size * width * (1 + 0.094 * sin(wave)) * fade
      let q = turn(-0.18 + 0.13 * cos(wave), wave * 0.32, 0.27 * sin(wave))
      let lift = up * (0.19 * p.down * y)
      m[i] = place(j[i].pivot, vent + delta + lift, q, stretch * max(0.001, 16 * r))
    }
    puff(19, 0, 0.028, 0, 0.059, V(1, 1.56, 1))
    puff(20, 0, 0.116, 0.009, 0.091, V(1, 1.29, 1.03))
    puff(21, 0, 0.224, 0, 0.151, V(1.06, 1, 1.22))
    puff(22, 0.138, 0.272, -0.028, 0.124, V(0.98, 1, 1.22))
    puff(23, -0.137, 0.24, 0.041, 0.108, V(1, 1.08, 1.17))
    puff(24, -0.035, 0.37, 0.012, 0.165, V(1.07, 0.94, 1.19))
    puff(25, 0.046, 0.35, -0.143, 0.13, V(1.05, 0.91, 1.17))
    puff(26, -0.115, 0.419, -0.108, 0.082, V(1.14, 1, 1.11))

    for i in [27, 29] {
      let s: Float = i == 27 ? 1 : -1
      let socket = position(4, V(s * 41, 301, 956))
      let direction = normalize(position(4, V(s * 87, 326, 1050)) - socket)
      let jet = min(1, p.snort)
      let curl = min(1, p.curl)
      let jetPoint = socket + direction * (0.089 * jet)
      var end = socket + direction * (0.188 + 0.032 * jet) + up * (0.081 * curl)
      // On the final exhale the cheek is on the ground. Let the detached
      // puff turn upward as it leaves the low nostril.
      end.y = max(end.y, 0.083 * curl + 0.002)
      m[i] = place(j[i].pivot, jetPoint, Q(from: forward, to: direction),
        V(0.046, 0.042, 0.117) * max(0.001, 38.4 * jet))
      m[i + 1] = place(j[i + 1].pivot, end, turn(0.27, s * 0.53),
        V(0.062, 0.071, 0.078) * max(0.001, 38.4 * curl))
    }
  }
}
