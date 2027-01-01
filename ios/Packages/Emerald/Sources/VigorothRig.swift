import simd

// The two claws on each forepaw are nearly as long as the forearm. Pose
// them in the attack lane, with the near arm leading on either camera.
enum VigorothRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: y) * Q(angle: v.x, axis: x) * Q(angle: v.z, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Azimuth from the side, elevation above horizontal, axial roll.
  private struct Arm {
    var upper: V
    var lower: V
    var paw: V
    var curl: Float
    var prop: Float = 0
    var thump: Float = 0

    mutating func aim(_ a: V, _ b: V, _ c: V, _ hook: Float, _ w: Float) {
      upper += (a - upper) * w
      lower += (b - lower) * w
      paw += (c - paw) * w
      curl += (hook - curl) * w
    }

    mutating func high(_ w: Float) {
      aim(V(-0.26, 0.57, 0.2), V(0.72, 1.22, 0.37), V(1.65, 0.81, 0.66), 0.18, w)
    }

    mutating func sweep(_ w: Float) {
      aim(V(0.1, -0.52, -0.19), V(2.02, -0.92, 0.12), V(2.32, -0.73, 0.22), 0.49, w)
    }

    mutating func drum(_ w: Float) {
      aim(V(0.46, -0.78, 0.1), V(2.47, 0.25, 0.22), V(2.62, 0.32, 0.2), 0.64, w)
    }
  }

  private struct Motion {
    // x, yaw and bank are mirrored in the solver. Travel is in actor axes.
    var hips: V
    var chest: V
    var gaze: V
    var travel = V.zero
    var lead: Arm
    var trail: Arm
    var jaw, blink, glance, tuft, wag, flick, ear: Float
    var tuck: Float = 0
    var stride: Float = 0
    var fall: Float = 0
    var stamp: Float = 0
    var rake: Float = 0
    var finishStroke: Float = 0
    var cut = false

    init(_ tick: Int, _ free: Float) {
      // Two quick transfers, a hang on the far leg, then a paw at the
      // ground. The hips break direction before the raised wrist catches up.
      let t = Float(tick % 144)
      let left = pulse(t, 0, 14, 18, 38) + pulse(t, 71, 84, 89, 101)
      let right = pulse(t, 26, 41, 53, 75) + pulse(t, 96, 112, 121, 143)
      let rock = (left - right) * free
      let lift = pulse(t, 6, 21, 24, 46) + pulse(t, 77, 92, 94, 110)
      let snatch = pulse(t, 32, 51, 56, 81)
      let tap = pulse(t, 96, 113, 116, 132) * free
      let sniff = pulse(t, 48, 53, 54, 63) + 0.68 * pulse(t, 61, 65, 66, 74)
      let pant = sin(Float(tick) * 0.139)
      let spring = (0.55 * (left + right) - 0.38 + 0.30 * pant) * free
      hips = V(0.059 * rock, -0.039 + 0.062 * spring - 0.077 * tap, -0.105 + 0.022 * rock)
      chest = V(0.18 - 0.108 * spring + 0.19 * tap, -0.12 + 0.22 * rock, -0.126 * rock)
      gaze = V(-0.055 - 0.085 * sniff * free, 0.024 + 0.09 * rock, 0.046 * rock)
      lead = Arm(upper: V(0.25, -0.71, 0), lower: V(1.33, 0.36, 0.16),
                 paw: V(1.88, 0.06, 0.46), curl: 0.64)
      trail = Arm(upper: V(-0.14, -0.18, 0.18), lower: V(0.9, 0.93, 0.31),
                  paw: V(1.64, 0.72, 0.42), curl: 0.46)
      lead.high(lift * free)
      trail.sweep(0.81 * snatch * free)
      lead.sweep(tap)
      lead.prop = tap
      hips.x += 0.068 * tap
      chest.z -= 0.27 * tap
      trail.high(tap)
      let drag = sin(Float(tick) * 0.139 - 1.29)
      lead.paw.y += 0.19 * drag * free
      trail.paw.y -= 0.23 * pant * free
      jaw = 0.21 + 0.082 * drag + 0.17 * lift * free
      blink = pulse(Float(tick % 197), 146, 149, 151, 156) * free
      glance = (pulse(t, 39, 43, 57, 65) - pulse(t, 83, 86, 91, 96)) * free
      ear = (pulse(t, 62, 65, 66, 72) - pulse(t, 68, 70, 71, 78)) * free
      tuft = 0.084 * drag + 0.21 * tap
      wag = (0.39 * (snatch - lift) + 0.18 * drag) * free
      flick = 0.14 * pant + (0.24 * sniff - 0.25 * tap) * free
    }

    // With no damage edge the raised paw never falls. MoveSlash stretches
    // the final stroke if the HP update interrupts the approach.
    mutating func slash(_ b: BattleBeat, _ weight: Float, _ near: Float) {
      cut = b.move == .cut
      let t = b.performanceAge, h = b.impact
      let extra = contactFrame(b) - (cut ? 3 : 2)
      let time = h - extra * (1 - smooth(h, 5 + extra, 33))
      let through = smooth(h, 0, extra + (cut ? 3 : 2))
      let load = pulse(t, 7, 49, 65, cut ? 92 : 108) * weight * (1 - through)
      let wind = smooth(t, 48, cut ? 118 : 153) * weight * (1 - through)
      let leap = smooth(t, cut ? 74 : 101, cut ? 142 : 168)
      let advance = leap * weight
      let flight = 4 * advance * (1 - advance) * (1 - through)
        + 2 * through * (1 - through) * (1 - advance)
      let lower = smooth(time, cut ? 3 : 2, cut ? 8 : 6)
      let stroke = through * (1 - smooth(time, 8, 21))
      let follow = lower * stroke
      let bound = arc(time, 8, 27)
      let land = pulse(h, 24, 28, 29, 36)
      let drive = (advance * (1 - through) + through) * (1 - smooth(time, 8, 27))
      // Bring the long arms to the same impact point as the shorter
      // rescue fighters. Land short, leaving space for the return bound.
      travel.z = (cut ? 0.93 : 0.86) * drive
      travel.x = near * (0.11 * flight - 0.09 * bound)
      travel.y = (cut ? 0.21 : 0.34) * flight + 0.23 * bound
      hips.y -= 0.103 * load + 0.117 * follow + 0.085 * land
      hips.z += -0.066 * load + 0.043 * follow
      chest += V(0.27, -0.18, 0.15) * load + V(-0.27, 0.58, 0.19) * wind
      chest += V(0.16, -0.34, -0.08) * stroke + V(0.19, -0.25, -0.14) * follow
      chest += V(-0.26, 0.32, 0.17) * bound + V(0.21, 0, 0) * land
      gaze += V(0.15, -0.14, -0.16) * wind + V(0.28, -0.09, 0.13) * follow
      lead.drum(load)
      lead.high(wind)
      let poised = smooth(t, cut ? 112 : 139, cut ? 144 : 171) * wind
      lead.aim(V(0.27, 0.01, 0), V(1.53, 0.67, 0.16), V(2.16, -0.38, 0.3), 0.34, poised)
      lead.aim(V(0.34, -0.29, 0.06), V(2.1, -0.31, 0.2), V(1.95, -0.5, 0.32), 0.08, stroke)
      lead.sweep(follow)
      lead.aim(V(0.26, -0.58, -0.1), V(1.44, 0.64, 0.33), V(1.69, 0.34, 0.35), 0.7, bound)
      trail.sweep(0.46 * wind)
      // Start the counter-swing on the approach and let the elbow trail
      // the strike by four frames. The back arm never has to cross the
      // entire torso in the two frames between confirmation and impact.
      let oppose = (smooth(t, 94, 168) * weight * (1 - through) + through)
        * (1 - smooth(time, 8, 21))
      let swing = smooth(time, 0, 6)
      trail.aim(V(-0.18 - 0.5 * swing, 0.13, 0), V(0.59 - swing, 0.36, 0.32),
                V(1.37 - swing, 0.09, 0.41), 0.5, oppose)
      rake = stroke
      finishStroke = lower
      tuck = flight + bound
      stride = flight - 0.68 * bound
      jaw += 0.17 * wind + 0.32 * stroke
      flick += 0.44 * flight - 0.42 * follow
      wag += 0.62 * wind - 0.72 * stroke
      tuft += 0.39 * follow - 0.22 * bound + 0.21 * land
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let hammer = b.move == .rockSmash || b.move == .pound
      let punch = b.move == .focusPunch || b.move == .armThrust
      let hit = max(3, contactFrame(b))
      let drive = smooth(b.contact ?? 0, 0, max(hit, (b.contact ?? 0) - h))
      let load = pulse(t, 6, 43, 49, 94) * weight * (1 - drive)
      let cock = smooth(t, 31, punch ? 76 : 108) * weight * (1 - drive)
      let blow = drive * (1 - smooth(h, hit + 3, hit + 14))
      let recoil = pulse(h, hit + 4, hit + 10, hit + 12, min(hit + 22, 37))
      let land = pulse(h, 23, 29, 30, 37)
      hips.y -= 0.107 * load + 0.046 * blow + 0.082 * land
      chest += V(0.18, 0.33, 0.18) * load + V(-0.19, 0.35, 0.12) * cock
      chest += V(hammer ? 0.36 : 0.21, -0.37, -0.12) * blow + V(-0.18, 0.31, 0.1) * recoil
      gaze += V(0.12 * blow, -0.19 * blow, -0.1 * cock)
      if hammer {
        lead.high(cock)
        trail.high(cock)
        lead.sweep(blow)
        trail.sweep(blow)
        lead.prop = max(lead.prop, blow)
        trail.prop = max(trail.prop, blow)
      } else if punch {
        lead.drum(0.92 * cock)
        lead.aim(V(1.08, -0.3, 0), V(2.07, -0.21, 0.46), V(2.17, -0.28, 0.52), 0.94, blow)
        trail.sweep(cock)
      } else {
        // A shoulder check. Sweep both paws back past the stripes and
        // use the opposite forearm to brake the turn.
        lead.aim(V(-0.29, -0.66, 0), V(0.15, 0.24, 0.1), V(0.53, 0.3, 0.1), 0.62, cock)
        lead.aim(V(-0.38, -0.41, 0), V(-0.61, -0.21, 0), V(-0.84, 0.17, 0), 0.37, blow)
        trail.sweep(blow)
        trail.drum(recoil)
      }
      tuck = smooth(travel.y, 0.025, 0.26)
      stride = tuck * (1 - 2 * smooth(h, hit, hit + 7))
      jaw += 0.32 * blow + 0.11 * load
      wag += 0.63 * cock - 0.61 * blow
      tuft += 0.5 * blow - 0.27 * recoil
    }

    mutating func display(_ b: BattleBeat, _ weight: Float) {
      let a = b.age
      let force = b.force * weight
      let load = pulse(a, 6, 45, 50, 82) * weight
      if b.move == .focusEnergy || b.move == .bulkUp {
        // Strike the bib in time with the three FocusBreath jets.
        for i in 0..<3 {
          let t = a - (46 + 24 * Float(i))
          let power = (0.56 + 0.22 * Float(i)) * weight
          let draw = pulse(t, -22, -8, -6, 3) * power
          let tap = pulse(t, -5, 3, 4, 15) * weight
          let beat = tap * (0.56 + 0.22 * Float(i))
          let side: Float = i == 1 ? -1 : 1
          if i == 1 {
            trail.high(draw)
            trail.drum(tap)
            trail.thump = tap
          } else {
            lead.high(draw)
            lead.drum(tap)
            lead.thump += tap
          }
          chest += V(0.15 * draw - 0.19 * beat, 0.26 * side * (draw - beat), -0.12 * side * draw)
          hips.y += 0.035 * beat - 0.078 * draw
          jaw += 0.27 * beat
          tuft -= 0.28 * beat
          flick += 0.32 * draw
        }
        let flex = pulse(a, 103, 129, 151, 192) * weight
        stamp = pulse(a, 96, 105, 106, 114) * weight
        lead.high(flex)
        trail.high(flex)
        chest.x -= 0.26 * flex
        gaze.x -= 0.29 * flex
        jaw += 0.42 * flex
        return
      }
      hips.y -= 0.085 * load
      chest += V(0.21, 0.26, -0.1) * load
      trail.drum(load)
      if b.move == .leer || b.move == .block {
        hips.y -= 0.057 * force
        gaze += V(0.11, 0.18, -0.22) * force
        chest += V(0.29, -0.17, 0.07) * force
        lead.sweep(force)
        trail.sweep(force)
        blink = max(blink, 0.47 * force)
        jaw *= 1 - force
      } else {
        let bark = pulse(a, 68, 78, 80, 94) + pulse(a, 89, 98, 101, 119)
        let cry = max(force, pulse(a, 49, 83, 100, 142) * weight)
        gaze.x -= (0.22 + 0.23 * bark) * cry
        chest += V(-0.24 + 0.17 * bark, 0.18, 0.04) * cry
        lead.high(cry)
        trail.aim(V(-0.32, 0.12, 0.1), V(0.58, 0.77, 0.44), V(1.22, 0.17, 0.41), 0.23, cry)
        jaw += (0.41 + 0.22 * bark) * cry
        ear += 0.78 * bark * cry
        tuft -= 0.28 * cry
        flick += 0.42 * cry
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        gaze.y += 0.37 * slip
        chest += V(-0.18, -0.46, 0.23) * slip
        lead.high(slip)
        trail.sweep(slip)
        let back = arc(b.age, 96, 138)
        travel.y += 0.089 * back
        tuck = arc(b.age, 49, 95) + 0.69 * back
        return
      }
      let h = b.impact
      let t = h - contactFrame(b)
      let recover = 1 - smooth(h, 26, 37)
      let brace = smooth(b.performanceAge, 36, 108) * weight * (1 - smooth(t, 0, 6))
      let pressure = b.pressure * weight * (1 - smooth(h, 6, 24))
      let shock = pulse(t, 0, 3, 5, 13)
      let thrown = pulse(t, 2, 7, 8, 17) * recover
      let catchFoot = pulse(t, 7, 13, 14, 24) * recover
      let land = pulse(h, 25, 30, 31, 37)
      let sway = pressure * sin(0.37 * b.age)
      hips.y -= 0.061 * brace + 0.093 * catchFoot + 0.061 * land
      chest += V(0.17, -0.21, 0.08) * brace + V(-0.17, 0.13, -0.19) * pressure
      chest += V(-0.48, 0.4, 0.28) * shock + V(0.14, -0.17, -0.12) * catchFoot
      gaze += V(-0.47, 0.34, 0.21) * thrown + V(0.16, 0.12, -0.19) * catchFoot
      gaze.z += 0.11 * sway
      lead.drum(0.72 * brace)
      trail.drum(0.86 * brace)
      lead.high(thrown)
      trail.aim(V(-0.71, 0.13, 0), V(-0.26, 0.43, 0.08), V(0.06, 0.17, 0.22), 0.12, thrown)
      lead.sweep(catchFoot)
      trail.sweep(0.83 * catchFoot)
      tuck = smooth(travel.y, 0.041, 0.22) * (1 - smooth(h, 28, 34))
      stride = -thrown
      jaw += 0.31 * shock + 0.16 * pressure
      blink = max(blink, 0.47 * pressure, pulse(t, 0, 2, 8, 16) * recover)
      tuft += 0.51 * shock - 0.4 * thrown + 0.32 * catchFoot
      wag -= 0.52 * shock
      ear -= 0.88 * thrown
      if (b.move == .doubleKick || b.move == .armThrust) && !b.knockout {
        let first = pulse(h, 6, 9, 10, 15)
        let second = b.move == .armThrust ? pulse(h, 12, 14, 15, 20) : 0
        chest += V(0.26 * first, 0.4 * (first - second), -0.21 * second)
        blink = max(blink, first, second)
        trail.sweep(first)
      }
      if b.knockout {
        // The near paw breaks the fall first. The second wrist folds,
        // the muzzle drops between them and the tail goes limp.
        fall = smooth(t, 7, 26)
        let slump = smooth(t, 15, 30)
        hips += (V(-0.052, -0.167, -0.12) - hips) * fall
        chest += (V(0.81, 0.08, -0.13) - chest) * fall
        gaze += (V(1.08, 0.16, -0.21) - gaze) * slump
        lead.sweep(fall)
        trail.sweep(slump)
        lead.prop = smooth(t, 7, 19)
        trail.prop = slump
        blink = max(blink, smooth(t, 0, 3))
        jaw *= 1 - slump
        tuft -= 0.38 * slump
        flick -= 0.65 * fall
        wag += 0.31 * fall
      }
    }

    mutating func celebrate(_ t: Float, _ w: Float, staged: Bool) {
      let crouch = (arc(t, 0, 14) + 0.79 * arc(t, 37, 52)) * w
      let jump = sin(.pi * smooth(t, 13, 39)) * w
      let crown = pulse(t, 9, 24, 33, 49) * w
      let first = pulse(t, 40, 49, 50, 59) * w
      let second = pulse(t, 51, 59, 60, 70) * w
      let beat = first - second
      hips.y -= 0.108 * crouch
      chest += V(0.19 * crouch - 0.34 * crown, 0.38 * beat, 0.18 * crown - 0.11 * beat)
      gaze += V(-0.53 * crown, -0.24 * beat, -0.09 * crown)
      lead.high(crown)
      trail.high(pulse(t, 14, 29, 37, 51) * w)
      lead.drum(first)
      trail.drum(second)
      lead.thump = first
      trail.thump = second
      // MoveFinish supplies the trainer victory jump. An individual
      // knockout can also be celebrated before either trainer returns.
      if !staged { travel.y += 0.21 * jump }
      tuck += jump
      stride += 0.68 * jump
      tuft += 0.23 * crouch - 0.38 * crown
      wag -= 0.71 * beat
      jaw += 0.45 * crown + 0.22 * (first + second)
      ear += beat
    }
  }

  private static func contactFrame(_ b: BattleBeat) -> Float {
    switch b.move {
    case .scratch, .cut:
      let cut = b.move == .cut
      let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
      let extra = (cut ? 6 : 10) * (1 - ready * (1 - smooth(b.age, 217, 262)))
      return (cut ? 3 : 2) + extra
    case .focusPunch, .lowKick, .poisonSting: return 7
    case .armThrust: return b.knockout ? 6 : 20
    case .doubleKick: return b.knockout ? 7 : 19
    case .vitalThrow: return 22
    case .rockSmash, .bide: return 8
    case .spark, .furyCutter: return 6
    case .pursuit: return 7
    case .bite: return 4
    default: return 0
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 49, joints[7].name == "Forelock", joints[26].name == "LIndex",
      joints[48].name == "RCuff"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let actor: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let arriving = hero ? event.sending : (event.foeThrow ?? 0) >= 32
    let arrival = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var busy = pulse(cheer, 0, 7, 63, 79)
    if let b = shot {
      b.apply(&root, actor: actor)
      let long = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : long ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end - 2)
      let rest: Float = b.knockout ? 89 : b.move == .absorb ? 132 : 37
      let active = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 5))
      let stay = b.knockout && b.side != actor ? 1 : 1 - smooth(b.impact, rest - 13, rest)
      if b.side == actor || !b.targetsSelf { busy = max(busy, active * stay) }
    } else if event.inBattle && arriving && cheer == 0 {
      // Unfold before starting the idle paw strike. The two compressions
      // would otherwise coincide on some send-out frames.
      busy = 1 - smooth(arrival, -3, hero ? 7 : 14)
    }
    let forward = SIMD2<Float>(0.8, -0.6) * actor
    let offset = V(dot(root.position, SIMD2(forward.y, -forward.x)), root.lift, dot(root.position, forward))
    var p = Motion(event.tick, 1 - busy)
    if let b = shot {
      let attack = b.side == actor
      let resolve = b.knockout && !attack ? 1 : 1 - smooth(b.impact, 27, 37)
      let returnWeight = b.missed ? 1 : weight + (1 - weight) * smooth(b.impact, 0, 6)
      p.travel = offset * (resolve * returnWeight)
      if b.status && !b.missed {
        // Breathe into a planted stance. Keep the small lift and tilt in
        // the shoulders instead of rocking the whole model off its heels.
        p.hips.z += min(0.085, max(-0.069, offset.z)) * weight
        p.chest.x += 0.46 * root.tilt * weight
        if b.move == .defenseCurl { root.yaw = 0 }
        p.chest.y += -actor * 0.54 * root.yaw * weight
        p.travel = .zero
      }
      if !attack {
        p.defend(b, weight)
      } else {
        if b.ranged {
          p.display(b, weight * resolve)
        } else if (b.move == .scratch || b.move == .cut) && !b.missed {
          p.slash(b, weight, -actor)
        } else {
          p.strike(b, weight)
        }
        if b.knockout {
          p.celebrate(b.impact - (b.move == .absorb ? 54 : 19), 1 - smooth(cheer, 0, 7), staged: false)
        }
      }
    } else if event.inBattle && arriving && cheer == 0 {
      let tuck = 1 - smooth(arrival, -18, 0)
      let stamp = pulse(arrival, -5, 1, 2, hero ? 7 : 14)
      p.hips.y -= 0.125 * stamp
      p.chest += V(0.31, -0.29, 0.12) * stamp + V(0.42, 0.42, -0.16) * tuck
      p.tuck = tuck
      p.lead.drum(tuck)
      p.trail.drum(tuck)
      p.tuft += 0.44 * stamp
    }
    if cheer > 0 {
      p.celebrate(cheer, 1, staged: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      root.tilt += 0.12 * (crouch - spring)
    }
    return solve(joints, p, -actor, root, offset)
  }

  // Rotate the two links onto the triangle whose third side is the
  // requested reach. A pole selects the outside of the knee or elbow.
  private static func bend(
    _ upper: V, _ lower: V, _ reach: V, _ pole: V, _ a: inout Q, _ b: inout Q
  ) {
    let d = max(0.001, length(reach))
    let axis = reach / d
    let out = normalize(pole - axis * dot(axis, pole))
    let along = (length_squared(upper) - length_squared(lower) + d * d) / (2 * d)
    let joint = axis * along + out * sqrt(max(0, length_squared(upper) - along * along))
    a = Q(from: normalize(a.act(upper)), to: normalize(joint)) * a
    b = Q(from: normalize(b.act(lower)), to: normalize(reach - joint)) * b
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Motion, _ near: Float, _ root: Pose, _ offset: V
  ) -> [simd_float4x4] {
    let mirror = V(1, near, near)
    let alive = 1 - p.fall
    var q = Array(repeating: Q(angle: 0, axis: y), count: j.count)
    q[0] = turn(V(0, p.chest.y * 0.24, p.chest.z * 0.18) * mirror)
    q[2] = turn(p.chest * mirror)
    q[1] = simd_slerp(q[0], q[2], 0.57)
    q[4] = turn(p.gaze * mirror)
    q[3] = simd_slerp(q[2], q[4], 0.57)
    q[5] = q[4] * Q(angle: min(0.79, p.jaw), axis: x)
    q[6] = q[4] * Q(angle: -0.29 * p.jaw, axis: x)
    q[7] = q[4] * turn(V(0.05 + 0.49 * p.tuft, 0, -0.08 * near * p.wag))
    q[8] = q[7] * turn(V(p.tuft, 0, near * (0.14 * p.wag + 0.13 * p.ear)))
    q[9] = q[2] * turn(V(-0.16 * p.jaw - 0.23 * p.tuft, 0, -0.27 * p.chest.z * near))
    q[10] = turn(V(0.08 - 0.55 * p.fall, near * 0.58 * p.wag, 0))
    q[11] = q[10] * turn(V(0.42 * p.flick, near * 0.43 * p.wag, 0))
    q[12] = q[11] * turn(V(0.76 * p.flick, 0, near * 0.39 * p.wag))

    // Work in a level frame. Cap the height of the hips against both
    // leg spans before solving either one, so both pads stay flat.
    var center = j[0].pivot + p.hips * V(near, 1, 1)
    var ankles = [V]()
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1
      let k = 17 + i * 18
      let stamp = s == near ? p.stamp : 0
      let step = s * near * p.stride
      let yaw = -0.59 * s
      let pitch = 0.21 * p.tuck - 0.13 * step
      q[k + 2] = turn(V(pitch, 0, 0)) * Q(angle: yaw, axis: y)
      var ankle = V(0.407 * s, j[k + 2].pivot.y, -0.012 + 0.073 * s * near)
      ankle.x -= s * 0.036 * p.tuck
      ankle.y += 0.115 * p.tuck + 0.044 * abs(step) + 0.108 * stamp
      ankle.z += 0.098 * step - 0.044 * stamp
      let hip = q[0].act(j[k].pivot - j[0].pivot)
      let flat = (ankle - center - hip) * V(1, 0, 1)
      let span = length(j[k + 1].pivot - j[k].pivot) + length(j[k + 2].pivot - j[k + 1].pivot)
      center.y = min(center.y, ankle.y - hip.y + sqrt(max(0, span * span - length_squared(flat) - 0.0001)))
      ankles.append(ankle)
    }

    let belt = center + q[0].act(j[1].pivot - j[0].pivot)
    let ribs = belt + q[1].act(j[2].pivot - j[1].pivot)
    for i in 0..<2 {
      let s: Float = i == 0 ? 1 : -1
      let k = 13 + 18 * i
      q[k] = q[4] * turn(V(-0.27 * p.ear * s * near, 0, s * (0.32 * p.fall - 0.18 * p.ear)))
      q[k + 1] = q[4] * turn(V(0.17 * p.tuft, -s * 0.21 * p.jaw, s * (0.27 * p.jaw - 0.31 * p.fall)))
      q[k + 2] = q[4]
      q[k + 3] = q[4]

      let leg = k + 4
      let hip = center + q[0].act(j[leg].pivot - j[0].pivot)
      var thigh = q[0], shin = q[0]
      bend(j[leg + 1].pivot - j[leg].pivot, j[leg + 2].pivot - j[leg + 1].pivot,
           ankles[i] - hip, V(s * (0.91 + 0.49 * p.fall), 0, 0.92), &thigh, &shin)
      q[leg] = thigh
      q[leg + 1] = shin
      q[leg + 3] = simd_slerp(thigh, shin, 0.5)
      q[leg + 4] = simd_slerp(shin, q[leg + 2], 0.5)

      let arm = s == near ? p.lead : p.trail
      let a = k + 10
      let shrug = 0.26 * arm.upper.y + 0.12 * arm.lower.y
      q[a - 1] = q[2] * turn(V(0, -s * 0.17 * arm.upper.x, s * shrug))
      let clavicle = ribs + q[2].act(j[a - 1].pivot - j[2].pivot)
      let shoulder = clavicle + q[a - 1].act(j[a].pivot - j[a - 1].pivot)
      poseArm(j, a, s, arm, shoulder, ribs, p, s == near ? p.rake : 0, &q)
    }

    // Field applies pitch about the ground, then yaw. Remove those two
    // transforms after solving, leaving camera staging and KO scale intact.
    let level = turn(V(root.tilt, root.yaw, 0)).inverse
    let shift = (p.travel - offset) / max(0.001, root.scale)
    var result = [simd_float4x4]()
    result.reserveCapacity(j.count)
    for (i, joint) in j.enumerated() {
      let pivot = joint.pivot
      var world = simd_float4x4(level * q[i])
      var target = level.act(center + shift)
      if joint.parent >= 0 {
        let parent = result[joint.parent]
        let v = parent * SIMD4(pivot, 1)
        target = V(v.x, v.y, v.z)
      }
      // Close the fur rim and the whites onto the same lash line.
      // The tiny separate black ellipsoids retreat just before closure.
      let shut = 0.9999 * p.blink
      if i == 15 || i == 33 {
        // Also flatten the depth onto the sloping socket. Otherwise the
        // white polygon is still visible edge-on from above and below.
        let side: Float = i == 15 ? 1 : -1
        let plane = smooth(shut, 0.61, 1)
        world.columns.0 += (world.columns.1 * 0.19 - world.columns.2 * 0.67) * (side * plane)
        world.columns.1 *= 1 - shut
        world.columns.2 *= 1 - 0.9999 * plane
      } else if i == 16 || i == 34 {
        let side: Float = i == 16 ? 1 : -1
        let look = (near * 0.012 * p.glance - side * 0.004) * alive
        let back = 0.048 * smooth(shut, 0.66, 0.97)
        let delta = V(look, 0.014 * alive * (1 - shut), -0.55 * side * look - back)
        target += (level * q[4]).act(delta)
        world.columns.1 *= 1 - shut
      }
      world.columns.3 = SIMD4(target, 1) - world * SIMD4(pivot, 0)
      result.append(world)
    }
    return result
  }

  private static func poseArm(
    _ j: [RescueJoint], _ a: Int, _ s: Float, _ arm: Arm, _ shoulder: V, _ ribs: V,
    _ p: Motion, _ rake: Float, _ q: inout [Q]
  ) {
    let upper = j[a + 1].pivot - j[a].pivot
    let fore = j[a + 2].pivot - j[a + 1].pivot
    let wrist = j[a + 2].pivot
    let knuckle = (j[a + 3].pivot + j[a + 4].pivot) * 0.5
    func aim(_ v: V, _ shaft: V) -> Q {
      let frame = turn(V(0, -s * v.x, s * v.y)) * Q(angle: s * v.z, axis: x)
      return frame * Q(from: normalize(shaft), to: s * x)
    }
    var bicep = aim(arm.upper, upper)
    var forearm = aim(arm.lower, fore)
    let plant = arm.prop
    let paw = arm.paw + (V(1.32, -1.04, 0.02) - arm.paw) * plant
    var hand = aim(paw, knuckle - wrist)
    if arm.thump > 0 {
      // The back edge of the paw strikes just outside the chest tuft.
      // Carry the target with the turning ribs and point the hooks away.
      let target = ribs + q[2].act(V(s * 0.36, 1.015, 0.393) - j[2].pivot)
      var tuck = bicep, fold = forearm
      bend(upper, fore, target - shoulder, V(s, -0.76, -0.17), &tuck, &fold)
      bicep = simd_slerp(bicep, tuck, arm.thump)
      forearm = simd_slerp(forearm, fold, arm.thump)
      hand = simd_slerp(hand, q[2] * aim(V(2.5, 0.32, 0.2), knuckle - wrist), arm.thump)
    }
    let index = V(747 * s, 204, 436) / 768
    let middle = V(788 * s, 204, 365) / 768
    let axes = aim(paw, x * s)
    func claw(_ id: Int, _ tip: V, _ spread: Float) -> (Q, V) {
      let curl = arm.curl + (0.34 - arm.curl) * plant
      let hook = -s * (0.59 + 0.08 * spread) * curl
      let fan = -s * spread * (0.13 - 0.19 * curl)
      let hinge = axes * turn(V(0, fan, hook)) * axes.inverse
      let rotation = hinge * hand
      let base = j[id].pivot
      return (rotation, hand.act(base - wrist) + rotation.act(tip - base))
    }
    let (finger, first) = claw(a + 3, index, 1)
    let (other, second) = claw(a + 4, middle, -1)
    var level = Q(angle: 0, axis: y)
    if rake > 0 || plant > 0 {
      // Roll the paw across the two unequal tips before solving the arm.
      // Blend *from* FK so the elbow cannot jump to a new pole on entry.
      let across = normalize(first - second)
      let flat = Q(from: across, to: normalize(across * V(1, 0, 1)))
      level = simd_slerp(level, flat, plant)
      let edge = level.act((first + second) * 0.5)
      let hit = V(s * 0.21, p.cut ? 0.60 : 0.68, p.cut ? 1.94 : 1.84)
      let end = V(s * (p.cut ? 0.03 : 0.32), 0.084, p.cut ? 2.26 : 2.12)
      let swipe = hit + (end - hit) * p.finishStroke - p.travel
      let brace = V(s * 0.54, 0.003, 0.65 + 0.18 * p.fall)
      let target = (rake > 0 ? swipe : brace) - shoulder - edge
      var a = bicep, b = forearm
      bend(upper, fore, target, V(s, 0.37, -0.52), &a, &b)
      bicep = simd_slerp(bicep, a, max(plant, rake))
      forearm = simd_slerp(forearm, b, max(plant, rake))
    }

    q[a] = bicep
    q[a + 1] = forearm
    q[a + 2] = level * hand
    q[a + 3] = level * finger
    q[a + 4] = level * other
    q[a + 5] = simd_slerp(q[a - 1], bicep, 0.5)
    q[a + 6] = simd_slerp(bicep, forearm, 0.5)
    q[a + 7] = simd_slerp(forearm, q[a + 2], 0.5)
  }
}
