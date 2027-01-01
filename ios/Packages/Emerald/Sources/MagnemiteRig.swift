import simd

// skin81 binds the hardware as rigid bodies. Only the eye and the two
// sliding edges of its socket have intermediate weights.
enum MagnemiteRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func about(_ pivot: V, _ rotation: Q, _ offset: V = .zero) -> M {
    var m = M(rotation)
    m.columns.3 = SIMD4(pivot - rotation.act(pivot) + offset, 1)
    return m
  }

  // Stage left/right are mirrored at the solve. Each horseshoe has its own
  // spindle turn, forward sweep and elevation, in that order.
  private struct Flight {
    var center = V(0, 0.81, 0)
    var shell = V.zero
    var lead = V.zero
    var trail = V.zero
    var gaze = V2.zero
    var pupil: Float = 1
    var lid: Float = 0
    var crown: Float = 0
    var screws = V2.zero
    var lock: Float = 0
    var down: Float = 0
    var bounce: Float = 0
    var recall: Float = 0

    mutating func aim(_ w: Float, _ angles: V, _ a: V, _ b: V) {
      shell += (angles - shell) * w
      aimForks(w, a, b)
    }

    init(_ tick: Int, _ free: Float, _ hero: Bool) {
      // Long coast, short magnetic catch. The forks tip just before
      // each lift. The loose crown and the screw heads follow it late.
      let t = Float(tick)
      let phase = t * (.pi * 2 / 119)
      let drift = sin(t * 0.026)
      let height = sin(phase) + 0.23 * sin(2 * phase - 0.72)
      let lag = sin(phase - 0.71)
      let thrust = cos(phase + 0.34) + 0.36 * cos(2 * phase)
      let scan = Float(tick % 383)
      let sight = pulse(scan, 34, 39, 66, 74) - 0.73 * pulse(scan, 78, 83, 93, 102)
      let inspect = pulse(scan, 40, 58, 67, 97)
      let flip = pulse(scan, 181, 195, 214, 233)
      let click = pulse(scan, 190, 195, 196, 202) - pulse(scan, 228, 234, 234, 243)
      let listen = pulse(scan, 172, 187, 211, 242)
      let track = free * (sight - 0.55 * listen)
      center.x = free * (0.065 * drift + 0.04 * inspect)
      center.y += 0.064 * height * (0.26 + 0.74 * free) - 0.068 * listen * free
      center.z = 0.032 * lag * free
      let yaw: Float = hero ? -0.22 : 0.16
      shell = V(-0.058 + 0.049 * lag, yaw + 0.087 * drift, -0.064 * drift)
      shell += V(-0.17, hero ? 0.24 : 0.38, -0.19) * inspect + V(0.18, -0.31, 0.25) * listen
      shell *= free
      lead = V(0.24 * lag, 0.14 + 0.09 * drift, 0.10 * thrust + 0.04)
      trail = V(-0.23 * height, 0.12 - 0.087 * drift, 0.085 * thrust - 0.05)
      lead += V(0.48, -0.18, 0.29) * inspect + V(0.05, 0.33, -0.14) * listen
      trail += V(1.36 * flip + 0.19 * click, 0.33 * listen, 0.29 * flip)
      if hero {
        trail.y -= 0.29 + 0.22 * inspect
        trail.z += 0.08
      }
      lead *= free
      trail *= free
      gaze = V2(0.18 * track, free * (0.07 * inspect - 0.091 * listen - 0.038 * height))
      pupil += free * (0.31 * inspect - 0.29 * flip)
      lid = free * (pulse(scan, 114, 117, 119, 124) + 0.29 * listen
        + pulse(scan, 288, 292, 294, 299) + 0.77 * pulse(scan, 301, 303, 304, 308))
      crown = (0.35 * lag + 1.68 * flip + 0.28 * click - 0.76 * inspect) * free
      screws = V2(0.18 * thrust - 0.42 * inspect, -0.24 * lag + 0.48 * click) * free
    }

    mutating func emerge(_ t: Float, _ span: Float) {
      let fold = 1 - smooth(t, 8, span - 3)
      let catchAir = pulse(t, span - 8, span, span, span + 7)
      aim(fold, V(0.43, 1.18, -0.42), V(1.24, -1.07, -0.46), V(-1.39, -0.92, -0.55))
      trail.z += 0.39 * pulse(t, 14, 21, 22, span + 5)
      center.y -= 0.17 * catchAir
      shell.x += 0.25 * catchAir
      lead.z += 0.28 * catchAir
      crown -= 2.8 * fold + 0.59 * catchAir
      lid += (1 - lid) * (1 - smooth(t, 10, 17))
    }

    mutating func swapSides() {
      center.x.negate()
      shell.y.negate()
      shell.z.negate()
      gaze.x.negate()
      screws = V2(screws.y, screws.x)
      swap(&lead, &trail)
    }

    // Wind against the right magnet, turn the whole ball through the
    // shoulder, then catch the rebound with the opposite pair of poles.
    mutating func ram(_ b: BattleBeat, _ hero: Bool, _ weight: Float) {
      // The same physical fork leads in both views. On the foe this
      // keeps the eye visible as it sights over the end caps.
      if !hero { swapSides() }
      let t = b.performanceAge
      let spark = b.move.rawValue == "spark"
      let approach = smooth(t, 93, 171) * weight
      // A result can arrive with the fork still pointing backwards.
      // Borrow from the return arc in that case. On the normal path the
      // foe has five ticks of approach before BattleBeat.impact reaches 0.
      let extra = (hero ? 8 : 6) * (1 - approach)
      let h = b.impact - extra * (1 - smooth(b.impact, 4 + extra, 34))
      let snap = smooth(b.contact ?? 0, 0, (hero ? 3 : 5) + extra)
      let setup = weight * (1 - snap)
      let gather = pulse(t, 7, 56, 79, 118) * setup
      let wind = pulse(t, 27, 86, 99, 151) * setup
      let run = smooth(t, 93, 171) * setup
      let rush = pulse(t, 87, 126, 132, 175) * setup
      let drive = snap * (1 - smooth(h, 6, 21))
      let kick = pulse(h, 0, 4, 5, 13)
      let brake = pulse(h, 7, 17, 19, 30)
      let settle = pulse(h, 20, 28, 29, 37)
      let load = gather + 0.43 * wind
      center += V(-0.07, -0.105, -0.21) * gather + V(0.11, 0.055, 0) * wind
      center += V(0.12, 0.17, 0) * rush + V(0.035, -0.13, hero ? 1.00 : 0.83) * run
      center += V(0.04, -0.11, hero ? 1.14 : 1.37) * drive
      center += V(0.08, 0.21, 0.18) * brake + V(-0.052, -0.12, -0.085) * settle
      aim(wind, V(-0.28, 0.71, 0.24), V(-1.31, -0.55, 0.46), V(0.91, 0.84, -0.21))
      aim(rush, V(0.29, -0.17, -0.43), V(-0.85, 0.29, 0.25), V(-0.52, -0.68, 0.07))
      let ready = run + drive
      aim(ready, V(0.12, -0.89, -0.11), V(0.11, 1.03, 0.075), V(0.54, -0.62, 0.23))
      // While waiting for HP, draw back along the lane and index the
      // opposite magnet by a quarter turn. Never creep into the target.
      let windBack = pulse(t, 148, 185, 193, 235) * setup
      let index = pulse(t, 186, 210, 227, 269) * run
      let check = pulse(t, 205, 210, 211, 219) * run
      lead.x -= 0.44 * windBack
      trail.x -= 1.39 * index + 0.18 * check
      trail.z += 0.21 * windBack - 0.32 * index
      shell.y += 0.069 * windBack
      shell.z += 0.17 * index
      center.z -= 0.11 * index
      center.y += 0.058 * windBack
      lock = smooth(snap, 0.76, 1) * (1 - smooth(h, 4, 10))
      shell += V(0.14, -0.12, -0.13) * kick
      trail += V(0.58, 0.69, -0.28) * kick
      lead.z += 0.16 * kick
      aim(brake, V(-0.36, 0.18, 0.38), V(0.71, 0.18, -0.26), V(-0.74, -0.32, 0.35))
      shell.x += 0.28 * settle
      lead.z += 0.24 * settle
      trail.z += 0.16 * settle
      gaze += V2(-0.14 * wind + 0.16 * ready, 0.06 * rush)
      lid = max(lid, 0.39 * gather + 0.26 * run + 0.64 * kick)
      pupil -= 0.29 * wind + 0.22 * ready
      crown += 1.79 * load - 1.34 * ready + 0.85 * brake + 0.76 * index
      screws += V2(-0.67 * wind + 0.93 * kick, 0.44 * rush - 0.79 * brake)
      if spark {
        let arc = sin(t * 0.67) * wind
        trail.x += 1.35 * wind + 0.27 * arc
        lead.x -= 0.31 * arc
        shell.z += 0.086 * arc
      }
      if b.missed {
        let skid = pulse(b.age, 89, 110, 113, 142)
        center += V(-0.26, 0.16, 0.29) * skid
        shell += V(0.23, -0.68, -0.39) * skid
        trail.z += 0.63 * skid
      }
      if !hero { swapSides() }
    }

    mutating func cast(_ b: BattleBeat, _ hero: Bool, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let charge = pulse(t, 4, 44, 49, 74) * weight
      let hold = smooth(t, 43, 73) * weight
      let release = pulse(h, 0, 4, 6, 15)
      let reset = pulse(h, 7, 16, 17, 32)
      let name = b.move.rawValue.filter { $0.isLetter }.lowercased()
      center += V(0.05, -0.15, -0.10) * charge + V(-0.04, 0.08, 0.07) * hold
      aim(charge, V(0.31, hero ? -0.21 : 0.37, -0.26), V(-0.78, -0.53, 0.38), V(0.61, -0.31, 0.57))
      crown += 2.07 * charge
      switch name {
      case "sonicboom", "supersonic", "metalsound", "screech", "growl", "howl":
        // One hard clap for SonicBoom. The softer calls alternate the
        // two tuning forks, following the three pressure fronts.
        let single = name == "sonicboom"
        var wave: Float = 0
        var alternate: Float = 0
        for i in 0..<(single ? 1 : 3) {
          let k = t - Float(i) * 24
          let clap = pulse(k, 48, 59, 60, 76) * weight
          wave += clap
          alternate += i == 1 ? -clap : clap
        }
        let ring = hold * sin((t - 58) * 0.54) * (1 - smooth(t, single ? 58 : 106, single ? 88 : 136))
        aim(hold, V(-0.13, hero ? -0.32 : 0.21, 0), V(0.91, 0.53, 0.13), V(1.33, 0.53, 0.13))
        lead += V(0.28 * ring, 0.59 * wave, 0.18 * alternate)
        trail += V(-0.28 * ring, 0.59 * wave, -0.18 * alternate)
        center.z -= 0.135 * wave
        shell.x += 0.33 * wave
        screws += V2(0.71, -0.71) * alternate
        pupil += 0.31 * wave
        lid = max(lid, 0.46 * wave)
      case "lockon", "leer":
        aim(hold, V(-0.04, 0, 0.14), V(0.57, 0.57, 0.29), V(-0.3, 0.62, -0.18))
        let focus = pulse(t, 76, 91, 134, 164) * weight
        pupil -= 0.49 * focus
        lid = max(lid, 0.36 * focus)
        center.z += 0.115 * focus
      default:
        // Twist the poles into alignment in two clicks, then kick them
        // apart on discharge. Thunder Wave sweeps the field side to side.
        let turn = smooth(t, 29, 62) * weight
        let field = name == "thunderwave" || name == "shockwave"
        let sweep = field ? sin((t - 73) * 0.086) * hold : 0
        let arc = sin(t * 0.72) * pulse(t, 58, 74, 117, 138) * weight
        aim(hold, V(-0.16, hero ? -0.34 : 0.19, 0.06), V(1.34, 0.88, 0.22), V(-1.78, 0.88, 0.22))
        lead.x += 0.75 * (turn - hold) + 0.13 * arc
        trail.x -= 0.71 * (turn - hold) + 0.13 * arc
        shell.y += 0.47 * sweep
        shell.z += 0.055 * arc - 0.18 * sweep
        center.y += 0.13 * hold - 0.12 * reset
        crown -= 2.63 * turn + 0.24 * arc
        screws += V2(0.74 * turn + 0.15 * arc, -0.88 * hold)
        lid = max(lid, 0.26 * hold + 0.17 * charge)
        pupil -= 0.31 * hold
      }
      // Lift the far fork clear of the shell in the reverse view.
      if hero { trail.z += 0.51 * hold }
      aim(release, V(-0.41, -0.13, -0.19), V(0.74, -0.19, 0.61), V(-0.86, -0.26, 0.44))
      center.z -= 0.17 * release
      shell.x += 0.23 * reset
      crown += 1.35 * reset
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ weight: Float) {
      let h = b.impact
      if b.missed {
        let cut = pulse(b.age, 48, 72, 86, 121)
        let look = pulse(b.age, 77, 94, 104, 142)
        aim(cut, V(-0.18, -0.48, 0.68), V(1.33, -0.54, -0.17), V(-0.86, 0.59, 0.53))
        gaze.x += 0.16 * look
        center.y += 0.11 * cut - 0.09 * look
        shell.z -= 0.26 * look
        return
      }
      let pressure = min(1, b.pressure) * weight
      let brace = b.targetsSelf ? 0 : smooth(b.performanceAge, 46, 107) * weight
      let guardUp = min(1, (b.ranged ? 0.38 : 0.76) * brace + 0.74 * pressure)
      aim(guardUp, V(0.16, 0.24, -0.17), V(1.12, 0.95, 0.16), V(0.38, 0.71, 0.42))
      center.y -= 0.13 * brace
      center.z -= 0.091 * pressure
      if b.status {
        // Growl's last front can still be pushing on the final tick.
        let lane = V2(0.8, -0.6) * -b.side
        center.z -= dot(stage.position, lane) * (1 - weight)
      }
      crown -= 0.78 * guardUp
      lid = max(lid, 0.23 * guardUp + 0.31 * pressure)
      let drain = b.move == .absorb ? pressure : 0
      let shake = sin(0.43 * (b.age + max(0, h))) * drain
      lead.x += 0.46 * shake
      trail.y -= 0.32 * shake
      shell.z -= 0.12 * shake
      pupil -= 0.35 * drain

      // Use the move's actual contact flashes, including the individual
      // hits of a combination. Sample a short history on the hit clock:
      // a one-frame flash has inertia in the shell, more in the forks.
      guard h >= 0 else { return }
      func shock(_ delay: Float) -> Float {
        guard h >= delay, h - delay < 30 else { return 0 }
        var past = b
        past.contact = (b.contact ?? 0) - delay
        var lag = Pose(position: .zero, yaw: 0)
        past.apply(&lag, actor: -b.side)
        return min(1, 3.4 * lag.flash)
      }
      let second = shock(2)
      let blow = 0.28 * min(1, 3.4 * stage.flash) + 0.44 * shock(1) + 0.28 * second
      let thump = blow * smooth(h, 0, 2) * (1 - smooth(h, 24, 32))
      let recoil = max(thump, pulse(h, 1, 7, 8, 15) * min(1, abs(stage.tilt) * 3.4))
      let swing = 0.12 * (second + shock(6)) + 0.23 * (shock(3) + shock(5)) + 0.30 * shock(4)
      let whip = swing * pulse(h, 2, 6, 24, 34)
      let catchAir = pulse(h, 11, 19, 20, 31)
      let righting = pulse(h, 19, 27, 28, 37)
      let pinned = b.move == .rockTomb
      let drop: Float = pinned ? -0.235 : 0.058
      let pitch: Float = pinned ? 0.42 : -0.39
      center += V(-0.05, drop, -0.077) * recoil + V(0.04, -0.18, 0.04) * catchAir
      shell += V(pitch, -0.38, 0.36) * recoil + V(0.24, 0.26, -0.31) * catchAir
      shell += V(-0.13, -0.07, 0.12) * righting
      if b.move == .vitalThrow {
        shell.x += 0.73 * stage.tilt
        shell.y -= 0.42 * b.side * stage.yaw
      }
      aimForks(recoil, V(-0.61, 0.71, -0.20), V(0.68, 0.67, 0.23))
      aimForks(whip, V(-1.86, -0.51, 0.45), V(1.14, -0.77, 0.63))
      lead.z += 0.28 * catchAir - 0.21 * righting
      trail.z -= 0.30 * catchAir - 0.17 * righting
      lid = max(lid, min(1, 1.45 * recoil + 0.21 * whip))
      pupil -= 0.38 * catchAir
      gaze += V2(0.12 * catchAir, 0.11 * righting)
      crown += 1.76 * whip - 1.16 * catchAir + 0.31 * righting
      screws += V2(1.09 * recoil - 0.61 * catchAir, -1.26 * whip + 0.33 * righting)
      if b.knockout {
        // The field cuts out. Let the crown run down, lose the near pole
        // first, thud onto the shell and take one short dead bounce.
        let slump = smooth(h, 11, 26)
        let fall = min(1, max(0, (h - 13) / 13))
        let hop = min(1, max(0, (h - 26) / 7))
        down = fall * fall
        bounce = 0.19 * hop * (1 - hop)
        recall = smooth(h, 33, 42)
        center.x += 0.10 * slump
        let nearYaw: Float = b.side > 0 ? 0.31 : -0.48
        aim(slump, V(-0.29, nearYaw, -0.25), V(0.03, 0.06, 0.19), V(-0.39, -0.02, -0.52))
        shell.z -= 0.083 * pulse(h, 20, 26, 26, 33)
        lid = max(lid, smooth(h, 10, 19))
        crown += (2.11 - crown) * smooth(h, 14, 32)
        screws += (V2(0.91, -1.29) - screws) * slump
      }
    }

    mutating func aimForks(_ w: Float, _ a: V, _ b: V) {
      lead += (a - lead) * w
      trail += (b - trail) * w
    }

    mutating func salute(_ t: Float, _ win: Float) {
      let dip = pulse(t, 0, 9, 10, 17) * win
      let fan = pulse(t, 9, 25, 39, 59) * win
      let salute = pulse(t, 16, 29, 40, 55) * win
      let bow = pulse(t, 39, 48, 50, 68) * win
      let reset = pulse(t, 51, 61, 63, 78) * win
      center.y += 0.13 * fan - 0.12 * dip - 0.18 * bow
      shell += V(0.32, 0.25, -0.19) * dip + V(-0.23, 0.24, 0.22) * fan
      shell += V(0.48, -0.33, -0.28) * bow - V(0.16, 0, -0.07) * reset
      lead += V(2.93, 0.34, 0.78) * fan
      trail += V(-2.77, 0.55, 0.94) * salute
      lead.z -= 0.17 * bow
      trail.z += 0.22 * reset
      crown += 2.65 * salute - 0.58 * reset
      screws += V2(1.18, -0.82) * fan
      pupil += 0.37 * salute
      lid = max(lid, bow)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 81, joints.count == 23, joints[0].name == "Shell",
      joints[4].name == "LMagnet", joints[8].name == "Pupil", joints[22].name == "Lower7"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 9, 55, 79)
    var weight: Float = 0
    var salute: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end - 1)
      let rest = smooth(b.impact, 19, 37)
      if b.side == side || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 19) * weight * (1 - rest))
      }
      if b.knockout {
        if b.side == side {
          salute = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.5
          busy = max(busy, pulse(salute, 0, 9, 55, 79))
        } else {
          busy = max(busy, smooth(b.impact, 0, 6))
        }
      }
    }
    var flight = Flight(event.tick, 1 - busy, hero)
    var ownTravel = false
    if let b = beat {
      if b.side != side {
        flight.react(b, stage, weight * (1 - smooth(b.impact, 0, 9)))
      } else {
        ownTravel = true
        if b.move == .tackle || b.move.rawValue == "spark" {
          flight.ram(b, hero, weight)
        } else {
          flight.cast(b, hero, weight * (1 - smooth(b.impact, 0, 13)))
        }
        if salute > 0 {
          // Also covers wild battles and a victorious opponent. The
          // trainer result, if it arrives, owns the longer second salute.
          flight.salute(salute, 1 - smooth(cheer, 0, 8))
        }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 { flight.emerge(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      flight.salute(cheer, 1)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    }
    return solve(joints, flight, stage, side, ownTravel)
  }

  private static func solve(
    _ j: [RescueJoint], _ f: Flight, _ stage: Pose, _ side: Float, _ ownTravel: Bool
  ) -> [M] {
    let near = -side
    let angles = f.shell * V(1, near, near)
    let body = Q(angle: angles.y, axis: up) * Q(angle: angles.x, axis: right)
      * Q(angle: angles.z, axis: forward)
    let pivot = j[0].pivot
    var center = f.center * V(near, 1, 1)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    var floor: Float = 327 / 768
    for i in 4...5 {
      let s: Float = i == 4 ? 1 : -1
      let a = s == near ? f.lead : f.trail
      let q = Q(angle: -s * a.y, axis: up) * Q(angle: s * a.z, axis: forward)
        * Q(angle: s * a.x, axis: right)
      // Seat the rounded bridge in the shell, including at full twist.
      let socket = j[i].pivot
      let seat = V(-s * 0.012, 0, 0)
      m[i] = about(socket, q, seat)
      let anchor = body.act(socket + seat - pivot)
      let fork = body * q
      if i == 5 && f.lock > 0 {
        // Meet BattleInk's contact plane between the two end caps.
        let reach = anchor + fork.act(V(s * 503 / 768, 0, 0))
        let mark = V(0, 0.52, side > 0 ? 2.07 : 2.30) - reach
        center += (mark - center) * f.lock
      }
      // Support of the bind-space fork box after undoing the baked
      // spindle cant. Even a hard bank must keep the tips off the turf.
      let tips = fork * Q(angle: i == 4 ? 0.2375 : -0.2346, axis: right)
      let vertical = tips.inverse.act(up)
      let extent = 185 * abs(vertical.y) + 47 * abs(vertical.z) + max(0, -503 * s * vertical.x)
      floor = max(floor, extent / 768 - anchor.y)
    }
    let crown = min(2.8, max(-2.8, f.crown))
    m[1] = about(j[1].pivot, Q(angle: crown, axis: up), up * (0.014 * crown))
    for i in 2...3 {
      let s: Float = i == 2 ? 1 : -1
      let axis = normalize(V(s * 83, -109.5, 109))
      let screw = s == near ? f.screws.x : f.screws.y
      let advance = axis * (0.008 * screw)
      m[i] = about(j[i].pivot, Q(angle: screw, axis: axis), advance)
      // On a downward hit a screw head can pass below both magnets.
      // Project the end disk and its threaded stem onto the ground normal.
      let y = body.act(axis).y
      let cap = 39 * sqrt(max(0, 1 - y * y)) + max(0, -83 * y)
      floor = max(floor, cap / 768 - body.act(j[i].pivot + advance - pivot).y)
    }
    // The pupil is ink on the dome. Roll the inner rings around its
    // optical center. Scale about the front surface, never the ball.
    let shut = min(1, max(0, f.lid))
    let gaze = f.gaze * (1 - shut)
    let sight = Q(angle: near * gaze.x, axis: up) * Q(angle: -gaze.y, axis: right)
    let radius = min(1.38, max(0.52, f.pupil))
    var dilate = M(diagonal: SIMD4(radius, radius, 1, 1))
    dilate.columns.3.y = (1 - radius) * pivot.y
    var lens = M(diagonal: SIMD4(1, 1 - 0.994 * shut, 1 - 0.95 * shut, 1))
    lens.columns.3.y = 0.994 * shut * pivot.y
    lens.columns.3.z = shut * (0.95 * j[6].pivot.z + (42 + 32 * (1 - shut)) / 768)
    m[6] = lens
    m[7] = lens
    m[7].columns.3.z -= 48 * shut / 768
    m[8] = lens * about(j[8].pivot, sight) * dilate
    for i in 9...22 {
      let arc = Float(i < 16 ? i - 8 : 15 - i) * 0.08 * shut
      m[i] = about(j[i].pivot, Q(angle: arc, axis: right))
    }

    // Field applies tilt about the ground. Undo that lever and, on
    // offense, replace the ground gait with the flight path above.
    let unpitch = Q(angle: -stage.tilt, axis: right)
    let level = unpitch * Q(angle: ownTravel ? -stage.yaw : 0, axis: up)
    center.y += (floor - center.y) * f.down + f.bounce
    center.y = max(center.y, floor + 0.032 * (1 - f.down))
    if ownTravel {
      let lane = V2(0.8, -0.6) * side
      center -= V(dot(stage.position, V2(lane.y, -lane.x)), stage.lift, dot(stage.position, lane))
    } else {
      center.y -= stage.lift * f.down * (1 - f.recall)
    }
    let rotation = level * body
    var root = M(rotation)
    root.columns.3 = SIMD4(level.act(center) - rotation.act(pivot), 1)
    m[0] = root
    for i in 1..<m.count { m[i] = root * m[i] }
    return m
  }
}
