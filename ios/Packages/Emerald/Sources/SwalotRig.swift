import simd

// Regular Swalot, packed by skin317.mjs. The lower rings flow under a
// much firmer mask. The mouth is a folded pocket, not a painted line.
enum SwalotRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ roll: Float) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: roll, axis: z)
  }

  private static func frame(
    _ pivot: V, _ shift: V, _ q: Q, _ scale: V = V(repeating: 1)
  ) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(pivot + shift - q.act(pivot * scale), 1)
    return m
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // All lateral cues are relative to the visible hand. A held announcement
  // can keep breathing without advancing a bite or committing a strike.
  private struct Motion {
    let time, near: Float
    var squash: Float = 0, depth: Float = 0, chest: Float = 0
    var roll: Float = 0, pitch: Float = 0, twist: Float = 0
    var lean: Float = 0, reach: Float = 0, dome: Float = 0
    var gulp = SIMD4<Float>.zero
    var gape: Float = 0, purse: Float = 0, smile: Float = 0
    var shut: Float = 0, wink: Float = 0
    var spread: Float = 0, curl: Float = 0, whip: Float = 0
    var lift: Float = 0, sweep: Float = 0, lead: Float = 0, slap: Float = 0
    var grip: Float = 0, splash: Float = 0, limp: Float = 0
    var airborne: Float = 0, plant: Float = 0, retreat: Float = 0
    var support: Float = 0, hop: Float = 0, shoulderYaw: Float = 0, rippleTime: Float = -30

    init(_ tick: Int, _ near: Float, _ idle: Float) {
      self.near = near
      time = Float(tick) / 60
      let t = Float(tick % 489)
      let chin = pulse(t, 63, 103, 111, 139)
      let peek = pulse(t, 262, 293, 326, 368)
      let sniff = pulse(t, 285, 294, 295, 305) + 0.63 * pulse(t, 306, 313, 315, 328)
      let breath = sin(2.44 * time)
      let lag = sin(2.44 * time - 0.93)
      // A small taste, then a visible lump traveling all the way to the
      // apron. On the next breath one whisker finds something interesting.
      swallow(t - 111, 1.32, idle)
      let taste = pulse(t, 84, 103, 106, 116)
      squash = -0.026 * breath + (0.105 * pulse(t, 109, 126, 128, 151) - 0.059 * chin) * idle
      chest = 0.042 * lag
      lean = (0.043 * sin(1.39 * time) + 0.086 * peek) * idle
      pitch = 0.027 * lag + (-0.14 * chin + 0.067 * peek) * idle
      roll = -0.047 * lag - 0.135 * peek * idle
      twist = (0.064 * sin(1.39 * time - 1.1) + 0.21 * peek) * idle
      gape = (0.22 * taste + 0.073 * sniff) * idle
      purse = (0.58 * chin + 0.66 * sniff) * idle
      shut = max(pulse(t, 20, 24, 25, 33), pulse(t, 109, 115, 127, 138),
                 pulse(t, 341, 345, 346, 352), pulse(t, 357, 360, 361, 367)) * idle
      lift = 0.072 * lag + 0.28 * chin * idle
      lead = (0.56 * peek + 0.21 * sniff) * idle
      spread = 0.087 * breath + (0.32 * chin - 0.16 * peek) * idle
      curl = (0.54 * sniff - 0.34 * pulse(t, 112, 122, 126, 143)) * idle
    }

    mutating func swallow(_ t: Float, _ speed: Float, _ amount: Float) {
      let a = t * speed
      gulp += SIMD4(pulse(a, 0, 7, 10, 23), pulse(a, 7, 17, 20, 33),
                    pulse(a, 17, 28, 31, 46), pulse(a, 29, 42, 46, 63)) * amount
    }

    // Several move scripts add clearance for a rigid actor pitching over
    // a heel. The skirt stays level, so keep just the actual flight arcs.
    mutating func footing(_ b: BattleBeat, _ stage: Pose, _ attack: Bool) {
      let t = b.performanceAge, h = b.impact
      func arc(_ a: Float, _ start: Float, _ end: Float) -> Float {
        let u = min(1, max(0, (a - start) / (end - start)))
        return 4 * u * (1 - u)
      }
      var flight = stage.lift
      if !b.missed {
        if (b.status && b.move != .defenseCurl) || (attack && b.move == .poisonSting) {
          plant = 1
          flight = 0
        } else if b.move == .earthquake || b.move == .magnitude {
          let fault = b.move == .earthquake
          let strike: Float = fault ? 4 : 3
          let heave: Float = fault ? strike : 11
          if attack {
            let cast = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, strike))
            flight = fault ? 0.46 * arc(t, 24, 54) :
              0.0784 * arc(t, 15.76, 28) + 0.1675 * arc(t, 39.88, 55) + 0.29 * arc(t, 66, 84)
            flight = flight * cast + 0.16 * arc(h, heave + 3, 29)
            if !fault { flight += 0.15 * arc(h, 4, 11) }
          } else {
            let land: Float = fault ? 18 : 24
            flight = (fault ? 0.57 : 0.51) * arc(h, heave, land)
            if !fault { flight += 0.19 * arc(h, 3, 10) }
            flight += b.knockout ? 0.57 * smooth(h, 33, 78) : 0.125 * arc(h, land + 3, 34)
          }
        } else if attack {
          switch b.move {
          case .bite:
            flight = 0.205 * arc(t, 47, 89) * (1 - smooth(h, 0, 4))
            flight += 0.23 * pulse(h, 11, 18, 18, 28)
          case .headbutt:
            flight = 0.16 * arc(h, 0, 8) + 0.21 * arc(h, 9, 23)
          case .facade:
            let step = arc(t, 13, 26) + arc(t, 37, 50)
            flight = 0.107 * step * (1 - smooth(h, 0, 7))
            flight += 0.16 * arc(h, 0, 7) + 0.225 * arc(h, 12, 28)
          case .gigaDrain:
            flight = 0.23 * arc(t, 26, 51) * (1 - smooth(h, 0, 11))
          case .strength:
            flight = 0.12 * arc(t, 22, 55) * (1 - smooth(h, 0, 5)) + 0.245 * arc(h, 16, 31)
          case .hyperBeam, .iceBeam, .solarBeam:
            flight = 0
          default: break
          }
        }
      }
      airborne = smooth(flight, 0, 0.28)
      support = stage.lift - flight
    }

    mutating func strike(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let bite = b.move == .bite
      let pound = b.move == .pound
      let contact = b.contact ?? 0
      let drive: Float
      switch b.move {
      case .pound, .bite: drive = 4
      case .headbutt, .armThrust: drive = 6
      case .facade: drive = 7
      case .rockSmash, .flail: drive = 8
      default: drive = 5
      }
      let snap = smooth(contact, 0, drive)
      let wind = pulse(t, 12, bite ? 39 : 76, bite ? 46 : 90, bite ? 65 : 128) * w * (1 - snap)
      let rise = smooth(t, bite ? 46 : 89, bite ? 91 : 159) * w * (1 - snap)
      let push = snap * (1 - smooth(h, 5, 19))
      let slapBack = pulse(h, 5, 11, 12, 22)
      let rebound = pulse(h, 9, 18, 19, 28)
      let land = pulse(h, 23, 28, 30, 37)
      let throwHand = pound || b.move == .rockSmash || b.move == .armThrust
      // Wind the near hand up over the rim. The stage has already sprung
      // forward. Keep the broad foot behind the palm as it whips down.
      squash += 0.24 * wind - 0.11 * rise + 0.155 * push - 0.08 * rebound + 0.21 * land
      lean += -0.13 * wind + 0.12 * rise - 0.17 * push + 0.067 * rebound
      pitch += 0.14 * wind - 0.19 * rise + 0.27 * push - 0.15 * rebound + 0.13 * land
      twist += 0.32 * wind + 0.13 * rise - 0.46 * push + 0.18 * rebound
      reach += -0.14 * wind + 0.12 * rise + 0.28 * push - 0.14 * rebound
      depth += 0.17 * push
      dome += 0.13 * slapBack - 0.085 * land
      grip += 0.82 * wind + 0.59 * rise + 0.88 * push
      lift += 0.21 * wind - 0.32 * rise + 0.31 * rebound - 0.24 * land
      lead += throwHand ? 0.66 * wind + 1.37 * rise - 0.39 * slapBack : 0.49 * wind
      sweep += -0.53 * rise + 0.54 * push
      slap += throwHand ? push : 0
      shut = max(shut, 0.44 * wind, 0.81 * push, 0.55 * land)
      spread += 0.61 * wind - 0.22 * rise + 0.91 * push
      whip += 0.96 * rise - 1.08 * slapBack + 0.69 * rebound
      curl += 0.49 * wind - 0.43 * rise + 0.77 * push - 0.54 * land
      splash += 0.67 * wind + 0.86 * push + land
      rippleTime = h
      if pound {
        // BattleBeat yaws this leap the same way for the two actors.
        // Wind the shoulder around to the centreline while the face keeps
        // sight of the target. Start the turn before the four-tick drop.
        shoulderYaw = -near * (0.21 * rise + 0.55 * push)
        retreat += 0.12 * rise
      }
      if bite {
        gape += 0.99 * rise + 0.23 * rebound
        purse += 0.75 * push
        pitch -= 0.19 * push + 0.19 * slapBack
        reach -= 0.24 * slapBack
        swallow(h - 6, 2, 0.84)
      } else {
        gape += 0.19 * wind + 0.26 * rise + 0.36 * push
        purse += 0.33 * rise
      }
    }

    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 7))
      switch b.move {
      case .yawn:
        // A huge intake, a brief hang, purse at YawnBreath.blow (82),
        // then a smaller involuntary yawn and a chin-dropping gulp.
        let tuck = pulse(t, 4, 35, 42, 63) * w
        let draw = pulse(t, 34, 74, 79, 98) * w
        let blow = pulse(t, 78, 93, 100, 124) * w
        let echo = pulse(t, 101, 116, 119, 140) * w
        let nod = pulse(t, 128, 161, 169, 201) * w
        squash += 0.17 * tuck - 0.122 * draw + 0.11 * blow + 0.15 * nod
        chest += 0.18 * draw - 0.092 * blow
        reach += 0.21 * blow - 0.11 * draw + 0.075 * nod
        pitch += 0.13 * tuck - 0.23 * draw + 0.065 * blow + 0.18 * nod
        gape += draw + 0.22 * blow + 0.39 * echo
        shut = max(shut, 0.73 * tuck, draw, 0.43 * blow, 0.91 * nod)
        purse += 0.59 * tuck + blow
        lift += -0.24 * tuck + 0.84 * draw - 0.37 * blow + 0.28 * echo
        sweep += 0.55 * tuck - 0.48 * draw + 0.62 * blow
        spread += 0.93 * draw - 0.12 * blow
        curl += 0.64 * draw - 0.47 * blow + 0.51 * echo
        whip += 0.76 * blow - 0.46 * nod
        swallow(t - 127, 1, w)
      case .amnesia:
        let think = pulse(t, 5, 31, 37, 57) * w
        let blank = pulse(t, 38, 57, 106, 129) * w
        let first = pulse(t, 67, 78, 80, 94)
        let last = pulse(t, 96, 110, 113, 125)
        let cant = (first - 0.93 * pulse(t, 80, 94, 96, 110) + 0.65 * last) * w
        let pop = (0.63 * pulse(t, 128, 137, 140, 154) + pulse(t, 148, 160, 164, 186)) * w
        roll += -0.22 * think + 0.24 * cant
        twist += 0.29 * cant
        squash += 0.17 * think + 0.22 * pulse(t, 111, 125, 128, 139) * w - 0.16 * pop
        gape += 0.42 * blank + 0.52 * pop
        shut = max(shut, think, 0.8 * pop)
        wink += 0.98 * last * w
        pitch -= 0.17 * blank + 0.11 * pop
        lead += 0.94 * think + 0.71 * cant
        lift += 0.34 * blank + 0.87 * pop
        curl += 0.77 * cant + 0.7 * pop
        spread += 0.59 * blank
      case .protect:
        // Meet the ward with the belly. The pleats spread under the load
        // before the hands bounce back off its inside face.
        let set = pulse(t, 5, 32, 39, 62) * w
        let wall = pulse(t, 38, 67, 144, 185) * w
        let kick = pulse(t, 83, 91, 93, 109) * w
        squash += 0.17 * set + 0.09 * wall + 0.16 * kick
        chest += 0.26 * wall
        grip += set
        sweep += 0.57 * set + 0.81 * wall
        lift += 0.49 * wall + 0.47 * kick
        spread += 0.89 * wall
        purse += set + 0.51 * wall
        shut = max(shut, set, 0.46 * wall, kick)
        splash += 0.39 * wall + 0.65 * kick
        rippleTime = t - 85
      case .earthquake, .magnitude:
        let stamp = pulse(h, 0, 4, 5, 12) + 0.6 * pulse(h, 24, 29, 30, 37)
        squash += stamp * 0.15 - airborne * 0.12
        lift += 0.93 * airborne - 0.5 * stamp
        spread += 0.52 * airborne + 0.94 * stamp
        gape += 0.71 * stamp + 0.31 * airborne
        splash += stamp + 0.75 * hold * pulse(t, 49, 55, 59, 76)
        rippleTime = h - 3
      case .hyperBeam, .iceBeam, .solarBeam:
        // Reverse the swallow. A series of contractions climbs through
        // the diamonds into the gullet before the sustained discharge.
        let hot = b.move == .hyperBeam
        let load = smooth(t, 3, hot ? 62 : 49) * hold
        let charge = pulse(t, 34, 54, 56, 72) + pulse(t, 91, 106, 108, 121)
          + pulse(t, 149, 160, 162, 172)
        let jet = pulse(h, 0, 3, hot ? 14 : 10, 19)
        let spent = pulse(h, 16, 25, 28, 37)
        let pump = charge * hold
        gulp += SIMD4(pump, load - pump, pump, 0.54 * load)
        chest += 0.17 * load - 0.12 * jet
        squash += 0.092 * pump - 0.075 * jet + 0.19 * spent
        pitch += -0.16 * pump + 0.12 * jet + 0.19 * spent
        gape += 0.35 * pump + 0.93 * jet + 0.17 * spent
        purse += 0.58 * load
        spread += 0.54 * load + 0.99 * jet
        lift += 0.62 * pump - 0.51 * spent
        whip += 0.46 * jet
        shut = max(shut, 0.49 * load, 0.76 * spent)
        rippleTime = h
      default:
        let drain = b.move == .absorb || b.move == .gigaDrain || b.move == .megaDrain
        let collect = pulse(t, 9, 41, 47, 82) * hold
        let fill = max(smooth(t, 39, 98) * hold, b.force * hold)
        let spit = pulse(h, 0, 5, 7, 17)
        let catchUp = pulse(h, 7, 15, 17, 28)
        if b.targetsSelf {
          let seal = max(collect, b.force * w)
          squash += 0.19 * seal
          chest += 0.22 * seal
          grip += seal
          sweep += 0.84 * seal
          spread += 0.47 * seal
          curl += 0.86 * seal
          shut = max(shut, 0.79 * seal)
          purse += 0.72 * seal
          return
        }
        // Pull the pressure up from the belly, inflate the cheeks and fire
        // through pursed lips. A drain swallows the returning mass instead.
        let call = b.status ? b.force * w : 0
        squash += 0.15 * collect - 0.102 * fill + 0.14 * spit - 0.09 * catchUp
        chest += 0.21 * fill - 0.13 * spit
        pitch += 0.12 * collect - 0.12 * fill + 0.15 * spit - 0.17 * catchUp
        reach += -0.11 * fill + 0.24 * spit - 0.15 * catchUp
        purse += 0.72 * fill + 0.84 * spit - 0.58 * call
        gape += (drain ? 0.83 : 0.13) * fill + 0.67 * call + 0.54 * spit
        spread += 0.68 * fill + 0.69 * spit
        whip += 0.81 * spit - 0.45 * catchUp
        lift += 0.52 * fill - 0.35 * spit + 0.34 * catchUp
        sweep += 0.68 * collect - 0.35 * fill
        shut = max(shut, 0.52 * collect, 0.36 * fill, 0.88 * spit)
        rippleTime = h
        if drain { swallow(h - (b.move == .absorb ? 38 : 12), b.move == .absorb ? 1 : 2.6, 1) }
      }
    }

    mutating func react(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 48, 83, 95, 138)
        lean += 0.21 * slip
        twist -= 0.49 * slip
        roll += 0.22 * slip
        spread += 0.68 * slip
        wink += slip
        lead += 0.87 * slip
        return
      }
      if b.move == .yawn {
        let t = b.age - 125
        let draw = pulse(t, 9, 29, 32, 47)
        let nod = pulse(t, 34, 49, 51, 63) + 0.66 * pulse(t, 60, 68, 70, 83)
        gape += 0.81 * draw
        pitch += -0.18 * draw + 0.24 * nod
        shut = max(shut, pulse(t, 14, 31, 68, 83))
        lift -= 0.45 * nod
        squash += 0.11 * nod - 0.076 * draw
        curl -= 0.46 * nod
        return
      }
      // Let the shock cross the belly before it reaches the crown, hands
      // and whiskers. The toxin, teeth and ground wave have a flight delay.
      let delay: Float
      switch b.move {
      case .poisonSting, .dig, .facade, .doubleKick: delay = 7
      case .bite, .earthquake: delay = 4
      case .magnitude: delay = 3
      case .flail, .rockSmash, .bide: delay = 8
      case .armThrust, .headbutt: delay = 6
      case .strength: delay = 5
      case .iceBeam, .blizzard:
        let storm = b.move == .blizzard
        let ready = smooth(b.age, 40, storm ? 100 : 77) * (1 - smooth(b.age, 221, 263))
        delay = (storm ? 5 : 3) + (4 * (1 - ready)).rounded()
      case .hyperBeam, .solarBeam:
        let solar = b.move == .solarBeam
        let ready = smooth(b.age, solar ? 45 : 34, solar ? 91 : 77) * (1 - smooth(b.age, 218, 263))
        delay = (solar ? 4 : 3) + (4 * (1 - ready)).rounded()
      default: delay = 0
      }
      let t = b.impact - delay
      let brace = smooth(b.performanceAge, 61, 143) * w * (1 - smooth(t, 0, 5))
      let pressure = b.pressure * w * (1 - smooth(t, 0, 12))
      let dent = pulse(t, 0, 3, 4, 11)
      let tip = pulse(t, 1, 7, 8, 16)
      let lag = pulse(t, 3, 9, 11, 20)
      let fall = pulse(t, 9, 16, 17, 25)
      let settle = pulse(b.impact, 22, 29, 30, 37)
      let jolt = (b.move == .thunderbolt || b.move == .thunderShock || b.move == .spark)
        ? sin(t * 1.48) * pulse(t, 1, 5, 16, 24) : 0
      depth += 0.29 * dent + 0.12 * pressure
      chest -= 0.11 * dent
      squash += 0.088 * brace + 0.14 * dent - 0.115 * tip + 0.14 * fall + 0.10 * settle
      reach += 0.09 * brace - 0.24 * tip + 0.14 * fall - 0.082 * pressure
      pitch += 0.091 * brace - 0.31 * tip + 0.22 * fall - 0.13 * pressure
      lean += 0.15 * lag - 0.09 * fall + 0.045 * jolt
      roll += 0.17 * tip - 0.098 * fall + 0.052 * jolt
      twist += 0.26 * lag - 0.17 * fall
      shut = max(shut, 0.33 * brace, 0.64 * pressure, pulse(t, 0, 2, 9, 18))
      gape += 0.67 * tip + 0.29 * pressure
      lift += 0.34 * brace + 0.93 * lag - 0.43 * fall
      lead -= 0.46 * tip
      sweep += 0.74 * brace - 0.62 * lag
      grip += 0.84 * brace - 0.73 * lag
      spread += 0.84 * lag + 0.39 * pressure
      whip += 1.2 * tip - 0.74 * fall
      curl += -0.42 * dent + 0.82 * lag - 0.48 * fall + 0.35 * jolt
      splash += 0.89 * fall + 0.45 * settle
      rippleTime = t
      if b.knockout {
        // The rim pools first. A last air pocket escapes before the mask
        // folds down and the hands go slack. Leave the fade to BattleBeat.
        limp = smooth(t, 8, 29)
        let puff = pulse(t, 12, 20, 22, 31)
        squash += 0.57 * limp - 0.13 * fall - 0.11 * settle
        pitch += 0.29 * limp - 0.21 * fall
        lean += 0.23 * limp
        roll -= 0.22 * limp
        shut = max(shut, smooth(t, 0, 2))
        gape += 0.56 * puff + 0.13 * limp
        purse += 0.59 * puff
        lift -= 0.48 * limp
        spread += 0.4 * limp
        curl -= 0.75 * limp
        splash += 0.95 * limp
        dome -= 0.17 * limp
      }
    }

    mutating func victory(_ t: Float, staged: Bool, hold: Bool) {
      let gather = pulse(t, 0, 9, 11, 18)
      let leap = sin(.pi * smooth(t, 13, 39))
      let land = pulse(t, 34, 42, 44, 55)
      let proud = smooth(t, 41, 57) * (hold ? 1 : 1 - smooth(t, 62, 79))
      let twirl = pulse(t, 42, 48, 51, 58) + 0.76 * pulse(t, 56, 63, 65, 75)
      squash += 0.21 * gather - 0.14 * leap + 0.24 * land - 0.065 * proud
      pitch += 0.13 * gather - 0.26 * leap + 0.17 * land - 0.11 * proud
      lean += 0.11 * leap - 0.14 * proud
      roll += 0.16 * leap - 0.15 * proud
      twist += 0.39 * leap - 0.12 * land
      lift += 1.03 * leap + 0.35 * proud
      sweep += 0.53 * gather - 0.27 * leap
      lead += 0.81 * twirl
      gape += 0.89 * leap + 0.29 * twirl
      smile += leap + 0.91 * proud
      shut = max(shut, 0.71 * gather, 0.81 * land)
      wink += pulse(t, 51, 55, 59, 65)
      spread += 0.83 * leap + 0.64 * proud
      curl += 0.63 * leap - 0.75 * land + 0.89 * twirl
      whip += 0.75 * leap - 0.67 * land
      splash += land
      rippleTime = t - 39
      airborne = max(airborne, leap)
      if !staged { hop = 0.27 * leap }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 368, joints.count == 43, joints[0].name == "Swalot",
      joints[13].name == "Palate", joints[19].name == "LWhisker0", joints[42].name == "RSocket"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let side: Float = event.ally.species == species ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = side > 0 ? finish?.cheer ?? 0 : 0
    let foeWon = side < 0 && finish?.won == false
    var win: Float = foeWon && beat == nil ? 80 : cheer
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 0, busy: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1 :
        b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 36, end)
      if b.side == side || !b.targetsSelf {
        busy = smooth(b.age, 0, 25) * weight * (1 - smooth(b.impact, 15, 37))
      }
      if b.knockout {
        if b.side != side { busy = max(busy, smooth(b.impact, 0, 6)) }
        else if cheer == 0 { win = (b.impact - (b.move == .absorb ? 80 : 36)) * 1.5 }
      }
    }
    busy = max(busy, pulse(win, 0, 10, 60, 79))
    var m = Motion(event.tick, -side, 1 - busy)
    if let b = beat {
      let attack = b.side == side
      m.footing(b, stage, attack)
      // The default recoil switches action.x from anticipation straight
      // to full compression. Carry the last sample into the first dent.
      var press = stage.action.x
      if !attack && !b.missed && b.impact >= 0 && b.impact < 3
        && (b.move == .tackle || b.move == .quickAttack || b.move == .rockThrow)
      {
        let brace = 0.09 * b.launch
        press = brace + (press - brace) * smooth(b.impact, 0, 3)
      }
      m.squash += 0.49 * press
      m.roll += 0.41 * stage.action.z * m.near
      m.pitch += 0.42 * stage.tilt
      if !attack { m.react(b, weight) }
      else if b.ranged { m.cast(b, weight) }
      else {
        m.strike(b, weight)
        // This species spans nearly the whole lane. Reserve room for the
        // defender before sending the near arm past the leading edge.
        let distance = dot(stage.position, V2(0.8, -0.6) * side)
        m.retreat += max(0, distance - 0.76) * 0.64
        if b.move == .pound {
          m.shoulderYaw -= stage.yaw * m.slap
          // Even an early HP edge can freeze takeoff short of the mark.
          // Match the same palm reach on both sides of the 2.6-unit lane.
          m.retreat += (distance - 0.72 - m.retreat) * m.slap
        }
      }
    } else if event.inBattle && win == 0 {
      let age = side > 0 ? event.throwTime - 52 : Float(event.foeThrow ?? 0) - 32
      let end: Float = side > 0 ? 27 : 25
      let fall = pulse(age, 0, 13, 16, end)
      let thump = pulse(age, end - 6, end, end + 1, end + 9)
      m.squash += 0.22 * thump - 0.16 * fall
      m.lift += 0.82 * fall - 0.32 * thump
      m.spread += 0.74 * thump
      m.curl -= 0.64 * fall
      m.splash += thump
      m.airborne = fall
    }
    if win > 0 {
      m.victory(win, staged: cheer > 0, hold: foeWon)
      if cheer > 0 {
        let jump = sin(.pi * smooth(cheer, 13, 39))
        let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
        stage.tilt += 0.12 * (dip - jump)
      }
    }
    return skin(joints, m, stage)
  }

  private static func skin(_ joints: [RescueJoint], _ m: Motion, _ stage: Pose) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let n = m.near
    let height = max(0.39, min(1.23, 1 - m.squash))
    let radial = 1 / sqrt(max(0.57, height))
    let depth = max(0.67, 1 - m.depth)
    let gape = min(1, max(0, m.gape)), purse = min(1, max(0, m.purse))
    // Field applies tilt *after* skinning. Cancel it before adding bend
    // ring by ring. In a planted cast invert the stage's travel in local
    // space as well, fading the correction out by the shoulders.
    let untilt = Q(angle: -stage.tilt, axis: x)
    let forward = V2(0.8, -0.6) * -n
    let step = V(dot(stage.position, V2(forward.y, -forward.x)), 0, dot(stage.position, forward))
    let lock = turn(0, -stage.yaw * m.plant, 0)
    // Bulk Up scales the pose between skinning and tilt. Undo that scale
    // at the contact loop and on the compensating translation only.
    let inverseScale: Float = stage.scale > 0 ? 1 / stage.scale : 1
    let lockScale: Float = m.plant > 0 ? inverseScale : 1
    let offset = lock.act(-step * (m.plant * lockScale))
    let level = m.hop - m.support * inverseScale
    let base = frame(.zero, untilt.act(V(0, level, -m.retreat)), untilt, V(1, height, 1))
    let foot = base * frame(.zero, offset, lock, V(repeating: lockScale))
    // Press the 24 scallops into the turf. Their lower edge never travels
    // with the body's lateral sway. Gather it clear in flight.
    let pool = 1 + 0.19 * m.limp - 0.13 * m.airborne
    out[0] = foot * frame(.zero, .zero, turn(0, 0, 0), V(pool, 0.08 + 0.92 * m.airborne, pool))
    let shock = m.rippleTime
    func ripple(_ delay: Float) -> Float {
      let t = shock - delay
      return pulse(t, 0, 4, 5, 11) - 0.57 * pulse(t, 6, 12, 13, 21)
        + 0.24 * pulse(t, 13, 20, 21, 27)
    }
    for i in 1...6 {
      let v = joints[i].pivot
      let ray = normalize(V(v.x, 0, v.z))
      let wave = ripple(4 - 3 * ray.z + n * ray.x)
      let ripple = sin(2.44 * m.time - 1.6 * ray.z + n * ray.x)
      let flare = 0.095 * m.splash + 0.076 * m.gulp.w + 0.046 * wave + 0.012 * ripple
      let rim = ray * (flare + 0.18 * m.limp - 0.18 * m.airborne)
      let up = 0.037 * m.airborne + 0.013 * ripple - 0.019 * wave
      out[i] = foot * frame(v, rim + y * up, turn(0, 0, 0))
    }

    // Work in rest axes so the pressure front can pass *through* the
    // rings. Do not multiply the scale of one cross section into the next.
    let bend = V(n * m.lean, 0, m.reach)
    let angle = V(m.pitch, n * m.twist, n * m.roll)
    func ring(_ i: Int, _ travel: Float, _ rotate: Float, _ width: Float, _ length: Float,
              _ turnWeight: Float = 0) {
      let v = joints[i].pivot
      let a = angle * rotate
      let yaw = a.y + m.shoulderYaw * turnWeight - stage.yaw * m.plant * (1 - travel)
      let q = turn(a.x, yaw, a.z)
      let delta = bend * travel + offset * (1 - travel)
      out[i] = base * frame(v, delta, q, V(width, 1, length))
    }
    let basin = 1 + 0.82 * (radial - 1) + 0.107 * m.gulp.w + 0.035 * ripple(6)
    ring(7, 0.08, 0.025, basin, basin, 0.20)
    let belly = radial + 0.17 * m.gulp.z + 0.047 * ripple(2)
    ring(8, 0.29, 0.18, belly + 0.33 * m.depth, belly * (1 - 0.34 * m.depth), 0.71)
    let collar = radial + 0.15 * m.gulp.y + 0.46 * m.chest
    ring(9, 0.54, 0.41, collar + 0.53 * m.depth, collar * depth, 1)
    let throat = radial + 0.19 * m.gulp.x + 0.075 * m.gulp.y + m.chest
    ring(10, 0.79, 0.73, throat, throat * (1 - 0.63 * m.depth), 0.54)
    let mask = 1 + 0.66 * (radial - 1) + 0.44 * m.chest + 0.064 * gape
    ring(11, 1, 1, mask, mask * (1 - 0.38 * m.depth))

    func child(_ i: Int, _ q: Q, _ delta: V = .zero, _ scale: V = V(repeating: 1)) {
      let j = joints[i]
      out[i] = out[j.parent] * frame(j.pivot, delta, q, scale)
    }
    let dome = m.dome + 0.075 * ripple(3) + 0.048 * m.gulp.x + 0.066 * gape
    child(12, turn(-0.38 * dome, 0, 0), V(0, dome, -0.31 * dome))
    let lips = V(1 + 0.24 * gape - 0.13 * purse, 1, 1 + 0.075 * purse)
    child(13, turn(-0.235 * gape, 0, 0), .zero, lips)
    child(14, turn(0.56 * gape, 0, 0), .zero, lips)
    child(15, turn(-0.32 * gape, 0, 0), V(0, 0.016 * purse, 0.081 * purse))
    child(16, turn(0.23 * gape, 0, 0), V(0, -0.013 * purse, 0.065 * purse))

    for i in [17, 29] {
      let s: Float = i == 17 ? 1 : -1
      let lead = s == n ? m.lead : 0
      let phase = 2.44 * m.time + s * 0.73
      let corner = V(s * (0.079 * gape + 0.048 * m.smile), 0.086 * m.smile - 0.043 * gape, 0)
      child(i, turn(0, 0, 0), corner)
      // Squeeze the entire inset and dome into a crease. Lift the brow
      // clear of the advancing top lip as the mouth opens.
      let lid = i + 1
      let close = min(1, max(m.shut, s == n ? m.wink : 0))
      let normal = normalize(V(0.51 * s, 0.67, 0.56))
      let across = normalize(cross(V(-0.23 * s, 0.72, -0.66), normal))
      let axes = Q(simd_float3x3(across, cross(normal, across), normal))
      let pivot = joints[lid].pivot
      let squint = V(1 + 0.095 * close, 1 - 0.945 * close, 1 - 0.91 * close)
      let lidShift = V(0, 0.105, -0.035) * gape
      out[lid] = out[11] * frame(pivot, lidShift, axes, squint) * frame(pivot, .zero, axes.inverse)

      // Taper the hidden root inside the cheek, above the mouth lining.
      // Follow the same mix of palate and corner as the upper edge.
      let root = i + 2
      out[root] = out[13] * Float(0.89) + out[i] * Float(0.11)
      child(i == 17 ? 41 : 42, turn(0, 0, 0), V(0, 0.02, -0.024), V(repeating: 0.56))
      let fan = 0.12 + 0.52 * m.spread + 0.13 * lead
      let toss = m.whip
      for k in 1...4 {
        let f = Float(k)
        let drag = ripple(0.9 * f)
        let flutter = sin(phase - 0.73 * f) * (1 - m.limp)
        var angle = 0.072 * flutter + 0.23 * drag
        var pitch = -0.076 * flutter + 0.13 * drag
        switch k {
        case 1:
          angle += fan
          pitch -= 0.20 + 0.24 * toss
        case 2:
          angle += 0.46 * fan - 0.13 * m.curl
          pitch += 0.13 * toss - 0.24 * gape
        case 3:
          angle += 0.53 * m.curl - 0.34 * fan
          pitch += 0.43 * toss
        default:
          angle += 0.69 * m.curl + 0.24 * lead - 0.14 * fan
          pitch -= 0.18 * toss
        }
        child(root + k, turn(pitch, -s * (0.045 + 0.06 * toss), s * angle))
      }

      let arm = i + 7
      let slap = s == n ? m.slap : 0
      let raise = m.lift + lead - 0.33 * slap + 0.095 * sin(phase - 1.1)
      let forward = 0.19 + 0.44 * m.sweep + 0.29 * slap
      let slide = V(s * (0.042 + 0.055 * slap), 0.125 * raise, 0.23 * slap + 0.074 * m.sweep)
      child(arm, turn(0, -s * forward, s * (0.13 + 0.61 * raise)), slide)
      let grip = min(1, max(-0.46, m.grip - 0.17 * raise))
      child(arm + 1, turn(0.25 * raise, -0.18 * s * grip, s * (0.21 * raise - 0.33 * grip)))
      for k in 0...2 {
        let fan = Float(1 - k)
        let curl = 0.17 + 0.28 * grip + 0.077 * sin(phase - Float(k)) - 0.11 * raise
        child(arm + 2 + k, turn(fan * curl, -s * fan * (0.14 - 0.18 * grip), -s * curl))
      }
    }
    return out
  }
}
