import simd

// Normal form, BPEE 385. One continuous skin from the point of the
// forelock through the mask and both puffs to the last ring of the tail.
enum CastformRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func frame(_ pivot: V, _ target: V, _ q: Q, _ scale: V) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(target - q.act(pivot * scale), 1)
    return m
  }

  private static func pulse(_ t: Float, _ start: Float, _ peak: Float, _ hold: Float, _ end: Float)
    -> Float
  {
    smooth(t, start, peak) * (1 - smooth(t, hold, end))
  }

  private struct Flight {
    let near: Float
    let clock: Float
    let quiet: Float
    var shift = V(0, 0.31, 0)
    var tilt = V(-0.065, 0, 0)
    var level: Float = 0
    var squash: Float = 0
    var dent: Float = 0
    var swell: Float = 0
    var curl: Float = 0
    var flick: Float = 0
    var rudder: Float = 0
    var tail: Float = 0
    var spread: Float = 0
    var scull: Float = 0
    var lids: Float = 0
    var wink: Float = 0
    var gaze: Float = 0
    var grin: Float = 0
    var breath: Float = 0
    var jet: Float = 0
    var ripple: Float = 0
    var impulse: Float = -1

    init(_ tick: Int, _ near: Float, _ quiet: Float) {
      self.near = near
      self.quiet = quiet
      clock = Float(tick) + (near < 0 ? 53 : 0)
      // Drift over the mark, spot a change in the air, then chase it up
      // and sideways. The eyes get there before the head and the puffs
      // scull in opposition. Keep some buoyancy during a held announcement.
      let t = clock.truncatingRemainder(dividingBy: 358)
      let look = pulse(t, 47, 57, 99, 124) - 0.64 * pulse(t, 183, 193, 215, 235)
      let tip = pulse(t, 53, 79, 92, 134) - 0.63 * pulse(t, 190, 213, 224, 255)
      let dip = pulse(t, 83, 100, 103, 122)
      let rise = pulse(t, 102, 133, 140, 182)
      let catchAir = pulse(t, 145, 165, 169, 192)
      let tide = clock * 0.053
      let bob = sin(tide) + 0.22 * sin(2 * tide - 0.7)
      let drift = sin(clock * 0.027)
      let lag = cos(tide - 0.54)
      let air = 0.18 + 0.82 * quiet
      shift += V(0.057 * drift, 0.064 * bob, 0.034 * lag) * air
      shift += V(0.091 * tip, 0.117 * rise - 0.073 * dip, 0.064 * rise) * quiet
      tilt += V(-0.046 * lag, 0.081 * drift, -0.078 * sin(tide - 0.91)) * air
      tilt += V(0.18 * dip - 0.15 * tip, 0.37 * tip, -0.31 * tip + 0.18 * catchAir) * quiet
      squash = (0.023 * bob + 0.11 * dip - 0.055 * rise + 0.04 * catchAir) * quiet
      gaze = (0.067 * look - 0.038 * tip) * quiet
      curl = (0.34 * lag + 0.66 * look - 0.68 * catchAir) * quiet
      flick = (0.4 * drift - 0.81 * tip + 0.66 * catchAir) * quiet
      scull = (0.54 * sin(tide - 0.81) - 0.62 * tip) * quiet
      spread = (0.52 * dip - 0.43 * rise + 0.25 * lag) * quiet
      rudder = (-0.65 * tip + 0.41 * rise) * quiet
      tail = (0.34 * bob - 0.76 * dip + 0.71 * rise) * quiet
      grin = (0.48 * rise + 0.16 * lag) * quiet
      // Follow the closed tile chosen by Encounter.expression for #385.
      let blink = Float((tick + 385 * 13) % 174)
      lids = (1 - smooth(blink, 5, 9) + smooth(blink, 171, 174)) * quiet
    }

    mutating func arrive(_ t: Float, _ end: Float) {
      let turn = 1 - smooth(t, 0, end - 1)
      let catchAir = pulse(t, end - 9, end - 1, end, end + 7)
      let open = pulse(t, 4, 13, 16, end + 5)
      tilt += V(-0.44, 1.68, -0.71) * turn + V(0.29, -0.22, 0.21) * catchAir
      shift.y -= 0.16 * catchAir
      squash += 0.18 * catchAir - 0.09 * open
      spread += 0.89 * catchAir - 0.51 * turn
      curl += 1.22 * open - 0.81 * catchAir
      flick -= open
      tail += 0.82 * turn - 0.65 * catchAir
      lids += turn + 0.47 * catchAir
      grin += 0.8 * open
    }

    // Tackle is a compressed drop hurled forehead first. Use the actual
    // battle lane, including the foe's extra five ticks before impact.
    mutating func strike(_ b: BattleBeat, _ stage: Pose, _ weight: Float) {
      let t = b.performanceAge
      let h = b.impact
      let hold = weight * (1 - b.finish)
      let ready = smooth(t, 88, 166) * weight
      let drive = smooth(b.contact ?? 0, 0, 9 - ready * (near < 0 ? 6 : 4))
      let cock = pulse(t, 20, 71, 90, 120) * hold * (1 - drive)
      let launch = pulse(t, 87, 125, 138, 175) * hold * (1 - drive)
      let sight = smooth(t, 116, 178) * hold * (1 - drive)
      let slam = pulse(h, 0, 4, 5, 12)
      let recoil = pulse(h, 5, 14, 16, 28)
      let catchAir = pulse(h, 19, 28, 29, 37)
      let eddy = sin(clock * 0.132) * sight
      if b.move == .tackle && !b.missed {
        let axis = SIMD2<Float>(0.8, -0.6) * b.side
        let along = dot(stage.position, axis)
        let across = dot(stage.position, SIMD2(axis.y, -axis.x))
        let approach = (near < 0 ? 1.60 : 1.35) * smooth(t, 92, near < 0 ? 177 : 196)
        let wait = (approach - 0.24 * cock) * weight
        let reach = (wait + (1.96 - wait) * drive) * (1 - b.finish)
        let lane = V(-across * drive, 0, reach - along)
        let local = Q(angle: -stage.yaw, axis: up).act(lane)
        shift += local * V(near, 1, 1)
        shift.y += 0.29 * drive * (1 - drive) * (1 - ready)
      }
      shift += V(0.097 * cock - 0.14 * recoil, -0.15 * cock + 0.073 * launch, 0)
      shift.y -= 0.17 * drive * (1 - b.finish) + 0.098 * catchAir
      tilt += V(-0.31, 0.48, -0.41) * cock + V(0.29, -0.26, 0.46) * launch
      tilt += V(0.25, 0, 0.14) * sight + V(0.32, -0.14, -0.12) * slam
      tilt.z += 0.067 * eddy
      tilt += V(-0.48, 0.39, 0.52) * recoil + V(0.24, -0.16, -0.21) * catchAir
      squash += 0.16 * cock - 0.074 * recoil + 0.11 * catchAir
      dent += 0.19 * slam - 0.13 * launch - 0.074 * sight
      spread += cock - 0.86 * launch + 1.03 * slam
      scull += 0.93 * cock - 1.15 * recoil
      curl += 0.98 * cock - 0.74 * (launch + sight) + 0.92 * recoil
      flick += -0.8 * cock + 0.7 * launch - recoil
      tail += 0.79 * cock - 0.87 * launch + 1.08 * recoil
      rudder += launch - 0.7 * catchAir + 0.44 * eddy
      lids += 0.47 * cock + 0.28 * sight + 0.96 * slam
      wink += 0.33 * cock
      grin -= 0.61 * sight
      impulse = h
    }

    // Draw the cloud into a bead for Water Gun. Ember climbs and spits
    // three distinct sparks, with the recoil walking through the forelock.
    mutating func element(_ b: BattleBeat, _ weight: Float) {
      let fire = b.move == .ember
      let h = b.impact
      let t = b.age + max(0, h)
      let hold = weight * (1 - smooth(h, 3, 18))
      let fill = pulse(t, 4, 41, 46, 62) * hold
      let spit = fire ? pulse(t, 54, 58, 67, 73) * hold : 0
      let pop = spit * (0.5 + 0.5 * cos((t - 58) * .pi / 2))
      let press = smooth(t, 47, 64) * hold
      // The announcement clock can almost stop during a long HP wait.
      // Keep feeding the stream on the display clock through that hold.
      let sustain = smooth(t, 89, 122)
      let surge = fire ? 0 : press * (sin((t - 63) * 0.31) * (1 - sustain)
        + sin(clock * 0.19) * sustain)
      let kick = fire ? pop : pulse(t, 59, 72, 73, 95) * hold
      let release = pulse(h, 8, 20, 21, 36)
      let sputter = fire ? pulse(t, 69, 81, 83, 111) * hold : 0
      jet = fire ? pulse(b.age, 3, 24, 77, 97) * hold :
        smooth(b.age, 3, 24) * weight * (1 - smooth(h, 8, 18))
      shift.y += 0.084 * fill + 0.16 * release - 0.13 * sputter
      // Roll the underside up behind the mouth as the jet drops low.
      tilt += V(fire ? 0.28 : 0.19, 0.21, -0.19) * fill
      tilt.x += fire ? 0.13 * spit - 0.12 * kick : 0.12 * press + 0.04 * kick
      tilt += V(0, -0.12 * pop, 0.27 * sputter + 0.09 * surge)
      tilt += V(-0.28, 0.23, 0.32) * release
      swell += 0.077 * fill + 0.021 * surge
      squash += 0.14 * fill + 0.077 * kick + 0.073 * press - 0.08 * release
      dent -= 0.078 * pop
      curl += 1.12 * fill - 0.73 * press + 0.97 * sputter + 0.61 * surge
      flick += 0.68 * fill - 0.92 * sputter + release
      spread += 1.03 * press - 0.82 * fill + 0.38 * surge
      scull += 0.66 * fill - 0.76 * sputter + 0.38 * kick
      tail += 0.41 * press - 0.52 * kick + 0.13 * fill
      rudder += 0.97 * fill - 0.74 * release + 0.35 * surge
      breath += 0.79 * press + 0.54 * pop + 0.19 * surge
      grin -= 0.82 * fill + 0.27 * press
      lids += 0.31 * fill + 0.46 * kick + 0.18 * press
      wink += 0.23 * press
      ripple = spit
      impulse = h - 7
    }

    // Raise the curl like a lightning rod and feed the successive strokes.
    // Thunder Wave fans out in three forks before the final squeeze.
    mutating func storm(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let wave = b.move == .thunderWave
      let hold = weight * (1 - smooth(h, 0, 9))
      let coil = pulse(t, 5, 32, 36, 52) * hold
      let rise = pulse(t, 29, 57, wave ? 146 : 219, wave ? 178 : 261) * hold
      var pulseTrain: Float = 0
      if wave {
        for i in 0..<3 {
          let u = t - Float(i) * 19
          pulseTrain += pulse(u, 39, 45, 48, 58)
        }
      } else if b.move == .thunderbolt {
        pulseTrain = 0.61 * pulse(t, 91, 112, 115, 137) + 0.74 * pulse(t, 138, 154, 157, 173)
        pulseTrain += 0.88 * pulse(t, 176, 188, 191, 204) + pulse(t, 207, 216, 218, 229)
      }
      let push = pulseTrain * hold
      // Thunder Shock already pitches and drives the whole actor forward
      // on frames 0...4. Let the curl finish that turn after the charge.
      let snap: Float = b.move == .thunderShock ? 7 : 4
      let fire = wave ? pulse(t, 144, 155, 158, 173) * hold : pulse(h, 0, snap, snap + 2, 16)
      let echo = wave ? pulse(t, 161, 176, 179, 208) * weight : pulse(h, 7, 16, 19, 35)
      if b.move == .thunderShock {
        level = 0.67 * weight
        shift.z -= 0.08 * pulse(h, 0, 4, 4, 9)
      }
      shift.y += 0.19 * rise - 0.15 * coil - 0.15 * fire - 0.067 * push
      tilt += V(0.29, 0.46, -0.24) * coil + V(-0.39, -0.16, 0.23) * rise
      tilt += V(0.36, 0.13, -0.29) * push + V(0.56, -0.24, -0.29) * fire
      tilt += V(-0.22, 0.11, 0.34) * echo
      curl += 1.66 * rise - 0.87 * coil - 0.94 * push - 1.2 * fire
      flick += 0.85 * coil - 0.72 * push + 0.68 * echo
      spread += 0.81 * coil - 0.76 * rise + 1.08 * fire
      scull += 0.64 * push - 0.79 * echo
      squash += 0.15 * coil - 0.105 * rise + 0.091 * push + 0.19 * fire
      tail += 0.89 * coil - 0.73 * rise + 0.74 * push
      rudder -= 0.66 * coil + 0.79 * echo
      lids += 0.54 * coil + 0.25 * push + 0.72 * fire
      breath += 0.44 * rise + 0.43 * fire
      ripple = 0.55 * rise
      impulse = wave ? t - 155 : h
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let hold = weight * (1 - smooth(h, 0, 15))
      let gust = b.move == .gust
      let draw = pulse(t, 6, gust ? 24 : 43, gust ? 27 : 47, gust ? 43 : 74) * hold
      let sail = pulse(t, 23, 46, 65, 106) * hold
      let scoop = pulse(t, 45, 59, 61, 79) + 0.78 * pulse(t, 75, 87, 90, 107)
      let force = b.status || b.move == .absorb || b.move == .rockTomb || b.move == .rockThrow
        ? b.force : smooth(t, 35, 82)
      let call = force * hold
      let glare = b.move == .leer ? call : 0
      let blow = gust ? scoop * hold : call - glare
      let note = b.move == .growl || b.move == .roar ? sin(t * 0.19) * call : 0
      let spring = pulse(h, 4, 13, 16, 34)
      let restore = b.move == .absorb ? b.restore : 0
      shift.y += -0.13 * draw + 0.07 * sail - 0.13 * glare + 0.18 * restore
      shift.z += 0.084 * blow + 0.16 * glare - 0.09 * spring
      tilt += V(0.23, 0.42, -0.27) * draw + V(-0.27, -0.16, 0.32) * sail
      tilt += V(gust ? 0.33 : -0.08, -0.13, -0.29) * blow + V(0.13, 0.24, 0.22) * glare
      tilt += V(-0.21, 0.25, 0.2) * spring
      squash += 0.16 * draw - 0.06 * sail + 0.09 * blow + 0.039 * note
      swell += 0.088 * restore
      spread += 0.76 * blow + 0.45 * note - 0.49 * sail
      scull += 0.82 * draw - 0.62 * call
      curl += 0.85 * sail - 0.91 * blow + 0.47 * note + 0.86 * restore
      flick += 0.87 * draw - 0.62 * sail - 0.76 * spring
      rudder -= 0.93 * sail - 0.82 * blow
      tail += 0.82 * draw - 0.92 * blow + 0.86 * spring
      lids += 0.23 * draw + 0.44 * glare + 0.69 * restore
      gaze -= 0.05 * glare
      breath += 0.88 * blow + 0.24 * note
      grin += 0.8 * restore - 0.99 * glare
      impulse = h
    }

    mutating func react(_ b: BattleBeat, _ weight: Float) {
      if b.missed {
        let slip = pulse(b.age, 48, 76, 87, 119)
        let peek = pulse(b.age, 89, 107, 113, 142)
        tilt += V(-0.17, -0.54, 0.63) * slip + V(0.09, 0.37, -0.28) * peek
        shift.y += 0.13 * peek
        scull += slip
        curl += peek - slip
        rudder -= slip
        wink += 0.88 * peek
        grin += peek
        return
      }
      if b.targetsSelf { return }
      let h = b.impact
      var delay: Float = 0
      var small: Float = 0
      switch b.move {
      case .ember:
        small = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
        delay = 10
      case .thunderbolt:
        small = pulse(h, 2, 5, 6, 11) - pulse(h, 9, 11, 12, 17)
        delay = 16
      case .doubleKick, .armThrust:
        let kicks = b.move == .doubleKick
        delay = kicks ? 7 : 6
        if !b.knockout {
          small = pulse(h, delay, delay + 2, delay + 3, delay + 7)
          if !kicks { small -= pulse(h, 12, 14, 15, 19) }
          delay = kicks ? 19 : 20
        }
      case .waterGun, .scratch: delay = 2
      case .mudSlap, .cut: delay = 3
      case .thunderShock, .bite, .peck: delay = 4
      case .spark: delay = 6
      case .lowKick, .poisonSting: delay = 7
      case .rockSmash, .bide: delay = 8
      case .vitalThrow: delay = 22
      default: break
      }
      let brace = smooth(b.performanceAge, 49, 126) * weight * (1 - smooth(h, 0, 8))
      let press = min(1, b.pressure) * weight * (1 - smooth(h, 0, 13))
      let tremor = sin(clock * 0.52) * press
      // Fit the last rebound into the display frames left after a multi-hit
      // move. A knockout keeps its longer collapse instead.
      let span: Float = b.knockout ? 28 : 34
      let t = (h - delay) * max(1, span / (37 - delay))
      let slap = pulse(t, 0, 3, 4, 9) + 0.58 * abs(small)
      let toss = pulse(t, 1, 7, 8, 16)
      let drag = pulse(t, 4, 10, 11, 19)
      let sink = pulse(t, 9, 17, 18, 26)
      let faint = b.knockout ? smooth(t, 8, 29) : 0
      let rebound = pulse(t, 18, 24, 25, 34) * (1 - faint)
      shift.y += -0.09 * brace + 0.085 * toss - 0.15 * sink + 0.06 * rebound
      shift.z -= 0.085 * slap
      tilt += V(0.14, 0.19, -0.22) * brace + V(-0.17, 0, 0.14) * press
      tilt += V(-0.49, 0.39, 0.47) * toss + V(0.29, -0.29, -0.34) * sink
      tilt += V(-0.16, -0.26, 0.24) * small + V(-0.12, 0.12, 0.17) * rebound
      squash += 0.081 * brace - 0.07 * toss + 0.14 * sink + 0.055 * press
      dent += 0.22 * slap - 0.081 * drag
      spread += 0.84 * brace + 0.97 * slap - 0.86 * drag + 0.21 * tremor
      scull += 1.11 * toss - 0.93 * sink + 0.64 * small
      curl += 0.67 * brace + 1.18 * slap - 0.97 * drag + 0.69 * sink
      flick -= 0.91 * toss - 0.73 * sink + 0.29 * tremor
      tail += 0.53 * brace - 1.01 * toss + 1.05 * sink
      rudder += 1.03 * drag - 0.72 * rebound + 0.51 * small
      lids += 0.19 * brace + 0.53 * press + 0.95 * slap + 0.74 * toss
      grin -= 0.53 * brace + 0.94 * slap + 0.56 * press
      impulse = t
      // Lose buoyancy. Roll onto one lobe while the point folds behind
      // the head, then let the scene's knockout lift take the drop away.
      if b.knockout {
        let wilt = smooth(t, 13, 33)
        shift.y -= 0.32 * faint
        tilt += V(0.27, 0.28, -0.84) * faint
        squash += 0.17 * faint
        spread += 0.59 * faint
        scull -= 0.92 * faint
        curl -= 1.12 * wilt
        flick += 1.27 * wilt
        tail -= 0.99 * wilt
        lids += faint
        grin -= faint
      }
    }

    mutating func celebrate(_ t: Float, staged: Bool, hold: Bool) {
      // Corkscrew up, float with the chin high, then answer the trainer
      // with a wink and two flicks. MoveFinish already lifts the ally.
      let dip = pulse(t, 0, 10, 11, 17)
      let jump = sin(.pi * smooth(t, 13, 39))
      let bow = pulse(t, 29, 41, 42, 52)
      let proud = hold ? smooth(t, 42, 54) : pulse(t, 42, 54, 64, 79)
      let toss = pulse(t, 43, 51, 51, 58) + 0.69 * pulse(t, 57, 62, 63, 70)
      shift.y += (staged ? 0.05 : 0.32) * jump - 0.14 * dip - 0.12 * bow + 0.09 * proud
      shift.x += 0.13 * jump - 0.073 * bow
      tilt += V(0.29, -0.47, -0.25) * dip + V(-0.36, 0, 0.49) * jump
      tilt.y += 2 * .pi * smooth(t, 11, 41)
      tilt += V(0.39, 0.19, -0.41) * bow + V(-0.17, -0.21, 0.32) * proud
      squash += 0.16 * dip - 0.09 * jump + 0.14 * bow
      spread += dip - jump + 0.82 * bow + 0.47 * toss
      scull += 1.19 * jump - 0.84 * toss
      curl += 1.26 * jump - 0.77 * bow + 0.93 * toss
      flick -= jump - bow + 0.84 * toss
      tail += 0.81 * dip - 0.82 * jump + 0.74 * toss
      rudder += 1.18 * jump - 0.94 * bow + 0.55 * proud
      grin += 1.24 * jump + 1.07 * proud
      wink += 1.14 * pulse(t, 48, 52, 56, 62)
      lids += 0.61 * dip + 0.42 * bow
      impulse = t - 39
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 385, joints.count == 19, joints[0].name == "Castform",
      joints[6].name == "Curl6", joints[11].name == "Wake4", joints[18].name == "Smile"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    let foeWon = !hero && finish?.won == false
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 0
    var victory: Float = foeWon && beat == nil ? 80 : cheer
    var busy: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1 :
        b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 40, end)
      busy = smooth(b.age, 0, 29) * weight * (1 - smooth(b.impact, 17, 37))
      if b.knockout {
        if b.side != side {
          busy = max(busy, smooth(b.impact, 0, 6))
        } else if cheer == 0 {
          victory = (b.impact - (b.move == .absorb ? 79 : 35)) * 1.5
        }
      }
    }
    busy = max(busy, pulse(victory, 0, 10, 57, 79))
    var flight = Flight(event.tick, near, 1 - busy)
    if let b = beat {
      if b.side != side {
        flight.react(b, weight)
        // The last Growl wave can still be pushing when the text clears.
        // Ease off its remaining pitch and travel with the pressure pose.
        if b.status && !b.missed {
          flight.level = 1 - weight
          flight.shift.z -= dot(stage.position, SIMD2(0.8, -0.6) * side) * flight.level
        }
      } else if !b.ranged {
        flight.strike(b, stage, weight)
      } else {
        switch b.move {
        case .ember, .waterGun: flight.element(b, weight)
        case .thunderbolt, .thunderShock, .thunderWave: flight.storm(b, weight)
        default: flight.cast(b, weight)
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      let end: Float = hero ? 27 : 25
      if t >= 0 && t < end + 7 { flight.arrive(t, end) }
    }
    if victory > 0 { flight.celebrate(victory, staged: cheer > 0, hold: foeWon) }
    return skin(joints, flight, stage, beat?.move == .ember)
  }

  private static func skin(_ joints: [RescueJoint], _ f: Flight, _ stage: Pose, _ fire: Bool) -> [M] {
    let near = f.near
    let pivot = joints[0].pivot
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    // Counter the scene's rotation about the ground at the centre of the
    // drop, retaining its attitude and lift. Conserve volume as it flattens.
    let height = 1 - min(0.23, max(-0.15, f.squash))
    let depth = 1 - min(0.23, max(-0.15, f.dent))
    let size = V(1 / sqrt(height * depth), height / sqrt(depth), depth / sqrt(height)) * (1 + f.swell)
    let shift = f.shift * V(near, 1, 1)
    let center = Q(angle: -stage.tilt, axis: right).act(pivot + shift)
    let level = Q(angle: -stage.tilt * f.level, axis: right)
    out[0] = frame(pivot, center, level * turn(f.tilt * V(1, near, near)), size)
    func bone(_ i: Int, _ a: V, _ delta: V = .zero, _ scale: V = V(repeating: 1)) {
      let j = joints[i]
      out[i] = out[j.parent] * frame(j.pivot, j.pivot + delta, turn(a), scale)
    }

    // The curl turns through ninety degrees. Transfer the lateral swing
    // from bank to yaw as its tangent changes from vertical to rearward.
    // A compressive wave arrives at the point after the head has stopped.
    func wave(_ delay: Float) -> Float {
      let t = f.impulse - delay
      return pulse(t, 0, 4, 4, 9) - 0.69 * pulse(t, 5, 11, 11, 19)
    }
    let curl = min(1.72, max(-1.16, f.curl))
    for i in 1...6 {
      let u = Float(i - 1) / 5
      let breeze = sin(f.clock * 0.062 - u * 2.56) * f.quiet
      let kick = wave(u * 8)
      let flutter = sin(f.clock * 0.51 - u * 3.2) * f.ripple
      let bend = 0.18 * curl + 0.064 * breeze + 0.19 * kick + 0.057 * flutter
      let swing = near * (0.19 * f.flick + 0.093 * breeze - 0.11 * kick)
      let pitch = (i == 1 ? 0.48 : 1) * max(-0.21, min(0.35, bend))
      bone(i, V(pitch, swing * u, swing * (1 - u)))
    }
    let lag = V(-0.19 * f.tilt.x, -0.13 * f.rudder, -0.23 * f.tilt.z)
    bone(7, lag * V(1, near, near))
    for i in 8...11 {
      let u = Float(i - 8)
      let wake = wave(3 + 2.4 * u)
      let drag = f.quiet * sin(0.071 * f.clock - 0.75 * u)
      let pitch = 0.24 * f.tail + 0.12 * drag - 0.26 * wake
      let yaw = near * (0.33 * f.rudder - 0.17 * drag + 0.18 * wake)
      bone(i, V(pitch, yaw, 0) * (i == 8 ? 0.46 : 1))
    }
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let lead = s * near
      let sweep = min(1.2, max(-1.2, f.scull * lead))
      let flare = min(1.2, max(-0.95, f.spread))
      let billow = 0.085 * flare + 0.055 * sweep
      bone(12 + i, V(0.19 * sweep, s * 0.11 * flare, s * (0.15 * flare - 0.06 * sweep)),
        V(s * 0.012 * flare, -0.009 * sweep, 0), V(1 + billow, 1 - 0.58 * billow, 1 + billow))
      // The existing expression driver still chooses the atlas cells.
      // Squeeze the socket, lift each cheek and shape the smile underneath.
      let wink = lead > 0 ? f.wink : 0
      let close = min(1, max(0, f.lids + wink))
      let look = near * f.gaze
      let lid = joints[14 + i].pivot
      let aim = Q(angle: look, axis: up).act(lid - pivot) - (lid - pivot)
      let squeeze = min(0.89, 0.56 * close + 0.33 * smooth(wink, 0.54, 1))
      bone(14 + i, V(0, look, 0.073 * s * close), aim + V(0, -0.009, 0.003) * close,
        V(1, 1 - squeeze, 1))
      let grin = min(1, max(-1, f.grin))
      bone(16 + i, V(0, 0, s * 0.11 * grin),
        V(s * 0.008 * grin, 0.015 * grin, 0.008 * f.breath))
    }
    let open = min(1, f.breath)
    bone(18, V(0.073 * open, 0, 0), V(0, -0.012 * open, 0.009 * open),
      V(1 - 0.17 * open, 1 + 0.19 * open, 1))

    // MoveElement emits from the banked lip before scene pitch and yaw.
    // Solve for that point on the posed mouth instead of leaving a gap
    // between the bead and this much shorter face.
    if f.jet > 0 {
      let y = (fire ? Float(0.475) : 0.448) * (1 - stage.action.x)
      let z = (fire ? Float(0.291) : 0.617) * (1 + 0.31 * stage.action.x)
      let socket = Q(angle: stage.action.z, axis: forward).act(V(0, y, z))
      let lip = out[18] * SIMD4<Float>(V(0, 284, 215) / 768, 1)
      let offset = (SIMD4(socket, 1) - lip) * f.jet
      for i in out.indices { out[i].columns.3 += offset }
    }
    return out
  }
}
