import simd

// National 382 is Emerald 404. An enormous animal that flies the way it
// swims. Two pectoral wings carry the weight, the back rolls through the
// stroke and four ribbons trail the fluke. It hangs clear of the field until
// a move, or a faint, puts the belly or the wing claws on the ground.
// Author x, yaw and bank toward the near sideline, then reflect together.
enum KyogreRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  // The export spans 4.9 field units. Fit the trunk to one stance lane and
  // hang it a little behind the mark, so the chin stops short of the foe.
  private static let fit: Float = 0.76
  private static let hang = V(0, 0.865, -0.27)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // First visible blow relative to the HP write.
  private static func delay(_ b: BattleBeat) -> Float {
    switch b.move {
    case .bite, .surf, .waterSpout, .muddyWater: return 4
    case .pursuit, .furyCutter, .poisonSting, .facade, .doubleKick: return 7
    case .headbutt: return 6
    case .flail, .rockSmash: return 8
    case .waterPulse, .iceBeam: return 3
    case .weatherBall, .blizzard, .sheerCold: return 5
    case .waterGun, .ember, .hydroPump: return 2
    default: return 0
    }
  }

  private struct Swim {
    var shift = V.zero
    var angle = V.zero     // pitch, yaw and bank of the whole animal
    var arch: Float = 0    // chest lifts away from the hips
    var coil: Float = 0    // chest swings toward the near side of the hips
    var nod: Float = 0     // chin down
    var look: Float = 0    // chin toward the near side
    var jaw: Float = 0
    var throat: Float = 0
    var ribs: Float = 0
    var fluke: Float = 0   // tail up
    var lash: Float = 0    // tail toward the near side
    var lift: Float = 0.10 // both wings up
    var split: Float = 0   // near wing up, far wing down
    var sweep: Float = 0.06
    var feather: Float = 0 // leading edges up
    var row: Float = 0     // near wing reaches ahead, far wing pulls
    var curl: Float = -0.05
    var splay: Float = 0
    var crest: Float = 0
    var ribbon: Float = 0
    var land: Float = 0    // body weight on the field
    var press: Float = 0   // wing claws on the field

    /// Less of everything it does by itself.
    mutating func fade(_ w: Float) {
      lift = 0.10 + (lift - 0.10) * w
      sweep = 0.06 + (sweep - 0.06) * w
      curl = -0.05 + (curl + 0.05) * w
      arch *= w; coil *= w; nod *= w; look *= w; jaw *= w; throat *= w; ribs *= w
      fluke *= w; lash *= w; split *= w; feather *= w; row *= w; splay *= w; crest *= w; ribbon *= w
    }

    // One stroke lasts two and a half seconds: a long reach up, a firm press
    // down, then a glide on flat wings. The trunk rises on the press.
    mutating func cruise(_ tick: Int, _ w: Float, _ free: Float) {
      let t = Float(tick % 151)
      let raise = pulse(t, 3, 57, 66, 94)
      let press = pulse(t, 74, 101, 108, 146)
      let heave = pulse(t, 79, 111, 119, 151)
      lift += (0.39 * raise - 0.23 * press) * w
      feather += (0.17 * raise - 0.25 * press) * w
      sweep += (0.13 * press - 0.07 * raise) * w
      curl += (0.18 * press - 0.17 * raise) * w
      splay += (0.16 * press - 0.05 * raise) * w
      shift.y += (0.085 * heave - 0.047 * raise) * w
      angle.x += (0.032 * raise - 0.049 * heave) * w
      arch += (0.065 * heave - 0.036 * raise) * w
      fluke += (0.115 * raise - 0.145 * press) * w
      ribs += (0.021 * raise - 0.009 * press) * w
      throat += 0.05 * raise * w

      // It studies the opponent past one shoulder, banks across its own
      // lane on that wing, then settles square and lets out a low call.
      let p = Float(tick % 677)
      let watch = pulse(p, 28, 61, 109, 148)
      let bank = pulse(p, 87, 157, 183, 262)
      let back = pulse(p, 209, 283, 304, 381)
      let hush = pulse(p, 398, 441, 453, 478)
      let call = pulse(p, 462, 483, 521, 563)
      let shake = pulse(p, 549, 561, 566, 580) - pulse(p, 566, 580, 585, 603)
      shift.x += (0.13 * bank - 0.10 * back) * free
      shift.y += (0.055 * bank - 0.031 * back + 0.042 * call) * free
      angle.y += (0.17 * watch + 0.14 * bank - 0.19 * back) * free
      angle.z += (-0.21 * bank + 0.19 * back + 0.055 * shake) * free
      look += (0.22 * watch - 0.17 * bank + 0.13 * back + 0.07 * shake) * free
      coil += (0.11 * bank - 0.13 * back) * free
      lash += (-0.17 * bank + 0.21 * back + 0.09 * shake) * free
      split += (-0.12 * bank + 0.13 * back) * free
      nod += (0.09 * hush - 0.14 * call) * free
      arch += (0.13 * call - 0.05 * hush) * free
      throat += (0.52 * hush - 0.10 * call) * free
      jaw += (0.24 * call + 0.03 * watch) * free
      crest += (0.41 * watch + 0.68 * call) * free
      ribbon += 0.25 * call * free
    }

    // Draw a sea's worth of water in through the teeth, pin the trunk between
    // the wings, then let the recoil travel back through the spine.
    mutating func jet(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let ice = b.move == .iceBeam
      let rings = b.move == .waterPulse
      let beam = b.move == .hyperBeam || b.move == .solarBeam
      let fire: Float = rings ? 52 : ice ? 57 : beam ? 96 : 60
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let sink = pulse(a, 1, 15, 18, 31) * hold
      let fill = pulse(a, 11, fire - 14, fire - 9, fire + 1) * hold
      let snap = pulse(a, fire - 5, fire + 2, fire + 5, fire + 19) * hold
      let flow = max(smooth(a, fire - 6, fire + 5) * live, commit) * (1 - smooth(h, 12, 23))
      let clock = a + max(0, h)
      var kick = sin((clock - fire) * (ice ? 0.32 : 0.46)) * flow
      if rings {
        kick = 0
        for i in 0..<3 {
          let t = a - 52 - 5 * Float(i)
          kick += pulse(t, 0, 2, 2, 6) * hold * (0.9 + 0.25 * Float(i))
        }
      }
      let force: Float = rings ? 0.75 : ice ? 0.85 : 1
      let back = pulse(h, 13, 21, 24, 36)
      let gulp = pulse(h, 17, 24, 26, 36)
      shift.y += -0.07 * sink + 0.10 * fill - 0.05 * flow + 0.075 * back
      shift.z += -0.17 * fill + 0.13 * snap - 0.022 * kick - 0.10 * back
      angle.x += 0.10 * sink - 0.25 * fill + 0.17 * flow - 0.016 * kick - 0.13 * back
      angle.y += 0.10 * fill - 0.05 * back
      angle.z += -0.10 * fill + 0.055 * back
      arch += 0.29 * fill - 0.16 * flow + 0.13 * back - 0.06 * sink
      nod += -0.13 * fill + 0.10 * snap + 0.02 * kick
      throat += (1.05 * fill - 0.36 * flow + 0.13 * kick + 0.42 * gulp) * force
      ribs += 0.052 * fill - 0.025 * flow
      jaw += (0.24 * fill + (rings ? 0.37 : 0.47) * flow + 0.03 * kick) * (1 - 0.8 * gulp)
      lift += -0.12 * sink + 0.43 * fill + 0.21 * flow + 0.022 * kick - 0.21 * back
      sweep += 0.25 * fill - 0.31 * flow + 0.13 * back
      feather += 0.21 * fill + 0.47 * flow - 0.14 * back
      curl += -0.18 * fill + 0.16 * flow
      splay += 0.36 * flow - 0.08 * fill
      fluke += -0.20 * fill + 0.21 * flow + 0.022 * kick - 0.17 * back
      crest += -0.44 * fill + 0.86 * flow
      ribbon += -0.21 * fill + 0.49 * flow - 0.21 * back
    }

    // Settle onto both wings, tuck the chin and heave the whole back. The
    // claws stay planted while the column stands on the blowhole.
    mutating func spout(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let sink = max(smooth(a, 3, 32) * live, commit) * (1 - smooth(h, 9, 23))
      let fill = pulse(a, 8, 33, 38, 49) * hold
      let heave = pulse(a, 37, 47, 53, 73) * hold
      let flow = max(smooth(a, 42, 57) * live, commit) * (1 - smooth(h, 9, 20))
      let strain = sin(0.18 * (a + max(0, h) - 70)) * flow
      let rise = pulse(h, 10, 20, 25, 37)
      land += 0.93 * sink
      press += smooth(sink, 0.55, 1)
      shift.y += 0.12 * heave + 0.19 * rise
      angle.x += 0.075 * fill - 0.035 * heave + 0.011 * strain - 0.23 * rise
      arch += -0.21 * fill + 0.17 * heave + 0.05 * flow + 0.018 * strain + 0.19 * rise
      nod += 0.21 * fill + 0.13 * flow - 0.24 * heave + 0.013 * strain - 0.20 * rise
      throat += 0.84 * fill - 0.24 * flow
      ribs += 0.088 * fill - 0.047 * heave - 0.018 * flow + 0.013 * strain
      jaw += 0.19 * fill + 0.055 * flow + 0.43 * rise
      lift += -0.25 * sink + 0.15 * fill + 0.37 * rise
      sweep += -0.12 * sink + 0.11 * rise
      feather += 0.12 * fill - 0.09 * flow
      curl += -0.14 * sink + 0.10 * strain
      splay += 0.47 * flow - 0.1 * fill
      fluke += 0.25 * fill + 0.24 * heave + 0.16 * flow + 0.03 * strain - 0.23 * rise
      ribbon += 0.63 * flow - 0.33 * fill
      crest += -0.66 * fill + flow + 0.4 * rise
    }

    // Carve up the back of the swell on one wing, hang on the lip, then roll
    // over it and drive the crest at the other side.
    mutating func surf(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let dip = pulse(a, 2, 23, 27, 46) * hold
      let climb = pulse(a, 23, 56, 63, 88) * hold
      let carve = pulse(a, 54, 80, 85, 109) * hold
      let ride = max(smooth(a, 84, 113) * live, commit) * (1 - smooth(h, 9, 23))
      let sway = sin((a - 87) * 0.115) * smooth(a, 90, 126) * hold
      let send = pulse(h, 0, 5, 7, 17)
      let soar = pulse(h, 12, 22, 24, 37)
      shift.y += -0.14 * dip + 0.38 * climb + 0.17 * carve + 0.18 * ride - 0.12 * send + 0.19 * soar
      shift.z += -0.13 * dip + 0.12 * carve + 0.05 * ride + 0.13 * send
      shift.x += 0.10 * climb - 0.12 * carve + 0.04 * sway
      angle.x += 0.17 * dip - 0.37 * climb + 0.24 * carve + 0.11 * ride + 0.17 * send - 0.26 * soar
      angle.y += 0.21 * climb - 0.23 * carve + 0.05 * sway
      angle.z += 0.17 * dip - 0.52 * climb + 0.45 * carve + 0.13 * sway - 0.11 * soar
      arch += -0.16 * dip + 0.22 * climb - 0.12 * carve + 0.07 * ride - 0.13 * send + 0.21 * soar
      coil += -0.13 * dip + 0.19 * climb - 0.18 * carve + 0.05 * sway
      look += 0.11 * climb - 0.14 * carve
      lift += 0.36 * dip - 0.11 * climb + 0.31 * carve + 0.14 * ride - 0.42 * send + 0.31 * soar
      split += -0.18 * climb + 0.22 * carve + 0.11 * sway
      row += 0.29 * climb - 0.24 * carve
      sweep += 0.19 * dip + 0.11 * ride + 0.22 * send
      feather += 0.26 * climb - 0.12 * send
      curl += -0.15 * dip + 0.15 * climb + 0.21 * send
      splay += 0.31 * ride + 0.12 * climb
      fluke += 0.28 * dip - 0.25 * climb + 0.19 * carve + 0.31 * send - 0.22 * soar
      lash += 0.23 * climb - 0.28 * carve - 0.07 * sway
      ribbon += 0.27 * climb + 0.21 * ride + 0.29 * send
      jaw += 0.10 * climb + 0.15 * ride + 0.31 * send
      crest += 0.6 * ride - 0.45 * dip
      throat += 0.34 * dip
    }

    // Both wings go up, come down flat and stop dead. Nothing moves while
    // the frost runs out from under them except a slow tightening.
    // In the staged storm the head, lower jaw and each fin follow the
    // same launch as the jet. Propagate the recoil back down the tail.
    mutating func blizzard(_ t: Float) {
      let inhale = pulse(t, -289, -209, -192, -158)
      let hold = pulse(t, -194, -154, -79, -32)
      let push = pulse(t, -179, -158, -151, -113)
      let recover = pulse(t, -94, -33, -21, 33)
      let stroke = sin((t + 182) * 0.112) * hold
      throat += 0.69 * inhale + 0.28 * hold
      jaw += 0.15 * inhale + 0.49 * hold + 0.082 * push
      arch += 0.19 * inhale - 0.14 * push + 0.091 * recover
      nod += 0.11 * inhale - 0.15 * push - 0.05 * hold + 0.04 * stroke
      lift += 0.67 * inhale - 0.53 * push - 0.19 * hold + 0.26 * recover
      sweep += 0.22 * inhale - 0.14 * push - 0.21 * hold
      curl += -0.27 * inhale + 0.32 * push - 0.12 * recover
      split += 0.16 * stroke
      fluke += -0.21 * inhale + 0.51 * push + 0.086 * stroke
      lash += 0.12 * stroke + 0.081 * push
      feather += 0.25 * inhale - 0.11 * push + 0.084 * hold
      splay += 0.56 * push + 0.39 * hold
      crest += 0.34 * inhale + 0.81 * hold
      ribbon += 0.67 * push + 0.19 * hold
    }

    mutating func freeze(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let storm = b.move == .blizzard
      let hail = b.move == .hail
      let mark: Float = storm ? 60 : hail ? 42 : 55
      let commit = b.status ? 0 : smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let reach = pulse(a, 5, mark - 21, mark - 15, mark - 2) * hold
      let slam = pulse(a, mark - 14, mark, mark + 5, mark + 22) * hold
      let still = max(smooth(a, mark - 3, mark + 21) * live, commit) * (1 - smooth(h, 7, 18))
      let draw = smooth(a, mark + 15, mark + 82) * hold
      let gust = storm ? sin((a + max(0, h) - 88) * 0.14) * still : 0
      let snap = pulse(h, 1, 5, 8, 17)
      let burst = pulse(h, 8, 17, 21, 35)
      shift.y += 0.24 * reach - 0.21 * slam - 0.10 * still + 0.05 * draw - 0.05 * snap + 0.18 * burst
      shift.z += -0.10 * reach + 0.06 * slam - 0.05 * draw + 0.11 * snap - 0.09 * burst
      angle.x += -0.29 * reach + 0.18 * slam + 0.06 * still - 0.07 * draw + 0.20 * snap - 0.20 * burst
      angle.z += 0.15 * gust
      angle.y += 0.18 * gust
      arch += 0.27 * reach - 0.21 * slam + 0.11 * draw - 0.15 * snap + 0.23 * burst
      nod += -0.15 * reach + 0.18 * slam + 0.05 * still + 0.09 * snap - 0.12 * burst
      jaw += 0.13 * reach + 0.09 * draw + 0.21 * still * (storm ? 1.4 : 0.25) + 0.35 * burst - 0.12 * snap
      throat += 0.58 * reach + 0.28 * draw - 0.28 * snap
      lift += 0.73 * reach - 0.47 * slam - 0.17 * still + 0.20 * draw - 0.40 * snap + 0.41 * burst
      curl += -0.34 * reach + 0.31 * slam - 0.12 * draw + 0.19 * snap
      sweep += 0.15 * reach - 0.12 * still - 0.15 * burst
      feather += 0.25 * reach - 0.16 * slam + 0.14 * still
      split += 0.24 * gust
      press += smooth(slam, 0.55, 1)
      splay += 0.26 * slam + 0.41 * still + 0.13 * draw
      fluke += -0.21 * reach + 0.35 * slam + 0.09 * still + 0.24 * snap - 0.20 * burst
      lash -= 0.24 * gust
      ribbon += -0.18 * reach + 0.54 * slam + 0.18 * still + 0.24 * burst
      crest += 0.42 * reach + 0.72 * still
    }

    // Two strokes to climb, then the chest opens and it calls to the sky.
    // The same breath, shorter and level, serves every shout and glare.
    mutating func call(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      if b.move == .rainDance || b.move == .sunnyDay {
        let first = pulse(a, 7, 23, 26, 39) * live
        let beat = pulse(a, 25, 38, 41, 56) * live
        let second = pulse(a, 43, 61, 65, 78) * live
        let throwUp = pulse(a, 64, 80, 86, 109) * live
        let roar = pulse(a, 78, 98, 143, 176) * live
        let swell = sin((a - 98) * 0.21) * roar
        let fall = pulse(a, 150, 171, 176, 200) * live
        shift.y += -0.06 * first + 0.11 * beat - 0.04 * second + 0.24 * throwUp + 0.27 * roar - 0.05 * fall
        shift.z += 0.05 * beat - 0.09 * roar
        angle.x += 0.05 * first - 0.07 * beat - 0.13 * throwUp - 0.47 * roar + 0.12 * fall
        angle.z += (0.09 * first - 0.09 * second) + 0.045 * swell
        arch += 0.13 * beat + 0.40 * roar + 0.02 * swell - 0.13 * fall
        nod += 0.09 * second - 0.31 * roar + 0.12 * fall
        jaw += 0.12 * throwUp + 0.52 * roar + 0.035 * swell
        throat += 0.61 * second + 0.33 * throwUp + 0.17 * swell - 0.15 * roar
        lift += 0.41 * first - 0.32 * beat + 0.55 * second - 0.40 * throwUp + 0.32 * roar - 0.18 * fall
        curl += -0.22 * first + 0.21 * beat - 0.27 * second + 0.27 * throwUp - 0.10 * roar
        sweep += 0.13 * throwUp - 0.24 * roar
        feather += 0.19 * first - 0.18 * beat + 0.22 * second - 0.21 * throwUp + 0.43 * roar
        splay += 0.45 * roar + 0.16 * throwUp
        fluke += 0.13 * first - 0.17 * beat + 0.15 * second - 0.26 * throwUp - 0.16 * roar + 0.14 * fall
        ribbon += 0.23 * throwUp + 0.54 * roar + 0.05 * swell
        crest += roar + 0.35 * second
        return
      }
      let glare = b.move == .leer
      let hold = live * (1 - smooth(h, 4, 21))
      let draw = pulse(a, 8, 45, 53, 70) * hold
      let show = pulse(a, 56, 74, 129, 175) * hold
      let voice = glare || b.targetsSelf ? 0
        : (pulse(a, 60, 69, 76, 90) + 1.15 * pulse(a, 84, 95, 124, 151)) * hold
      let shake = sin((a - 69) * 0.62) * voice
      shift.y += 0.07 * draw - 0.05 * show
      shift.z += -0.16 * draw + 0.10 * show + 0.05 * voice
      angle.x += -0.19 * draw + 0.09 * show
      angle.y += 0.12 * draw
      angle.z += -0.11 * draw + 0.05 * show
      arch += 0.21 * draw - 0.08 * show + 0.05 * voice
      nod += -0.08 * draw + (glare ? 0.13 : -0.07) * show + 0.012 * shake
      jaw += 0.05 * draw + (glare ? 0.09 : 0.06) * show + 0.42 * voice + 0.02 * shake
      throat += 0.68 * draw - 0.19 * voice + 0.09 * shake
      lift += 0.27 * draw + 0.23 * show + 0.09 * voice
      sweep += 0.17 * draw - 0.27 * show
      feather += 0.31 * show
      splay += 0.32 * show
      fluke += -0.13 * draw + 0.12 * show
      crest += -0.24 * draw + show
      ribbon += 0.32 * show + 0.12 * voice
    }

    // Wings close over the red lines and open again with each wave of calm.
    mutating func focus(_ a: Float, _ live: Float) {
      let bow = pulse(a, 5, 39, 47, 73) * live
      let open = pulse(a, 53, 83, 150, 186) * live
      let ring = (pulse(a, 82, 91, 93, 111) + pulse(a, 106, 115, 117, 135)
        + 1.2 * pulse(a, 130, 141, 145, 166)) * live
      shift.y += -0.13 * bow + 0.17 * open + 0.035 * ring
      angle.x += 0.13 * bow - 0.085 * open
      arch += -0.23 * bow + 0.12 * open + 0.035 * ring
      nod += 0.21 * bow - 0.045 * open
      lift += -0.44 * bow + 0.21 * open + 0.12 * ring
      curl += -0.41 * bow + 0.10 * ring
      sweep += -0.22 * bow - 0.05 * open
      feather += -0.21 * bow + 0.23 * open
      splay += -0.16 * bow + 0.35 * open + 0.13 * ring
      fluke += -0.31 * bow + 0.06 * open + 0.07 * ring
      throat += 0.29 * bow + 0.14 * ring
      ribs += 0.027 * ring
      crest += -0.5 * bow + 0.75 * open
      ribbon += -0.28 * bow + 0.42 * open + 0.18 * ring
    }

    // Lower the trunk, drape both wings and sleep on them. The ribs keep the
    // three sighs of the cartridge effect before the wings push off again.
    mutating func rest(_ a: Float, _ live: Float) {
      let nodOff = pulse(a, 3, 21, 25, 41) * live
      let sleep = pulse(a, 21, 50, 158, 188) * live
      let thud = pulse(a, 48, 53, 55, 68) * live
      var sigh: Float = 0
      for i in 0..<4 {
        let t = Float(68 + 20 * i)
        sigh += pulse(a, t - 13, t - 2, t + 1, t + 13) * live
      }
      let wake = pulse(a, 157, 178, 184, 206) * live
      land += sleep
      press += sleep
      angle.x += 0.11 * nodOff - 0.13 * wake
      angle.z += -0.045 * sleep
      nod += 0.21 * nodOff + 0.09 * sleep - 0.17 * wake
      look += 0.15 * sleep
      arch += -0.05 * sleep + 0.02 * sigh + 0.17 * wake
      ribs += 0.027 * sigh - 0.022 * thud
      throat += 0.17 * sigh
      jaw += 0.045 * sigh + 0.23 * wake
      lift += -0.24 * sleep + 0.18 * thud + 0.34 * wake
      sweep += 0.24 * sleep
      curl += -0.08 * sleep
      fluke += 0.12 * nodOff - 0.07 * sleep + 0.13 * thud
      lash += 0.31 * sleep
      crest += -0.93 * sleep + 0.61 * wake
      ribbon += -0.17 * sleep + 0.29 * thud
    }

    // One breach. The stage drops with the fault, so meet it belly first,
    // then let the wings slap down behind the trunk.
    mutating func quake(_ a: Float, _ h: Float, _ live: Float) {
      let hold = live * (1 - smooth(h, 0, 8))
      let load = pulse(a, 2, 15, 18, 31) * hold
      let leap = arc(a, 21, 55) * hold
      let flop = pulse(a, 47, 56, 67, 101) * hold
      let crush = pulse(a, 55, 58, 60, 72) * hold
      let grind = pulse(a, 63, 86, 118, 171) * hold
      let shove = sin(a * 0.41) * grind
      let heave = pulse(h, 0, 5, 8, 20)
      let rise = pulse(h, 11, 21, 25, 37)
      land += max(flop, 0.9 * grind)
      press += smooth(max(flop, grind), 0.6, 1)
      shift.y += -0.11 * load + 0.63 * leap + 0.12 * rise
      angle.x += 0.13 * load - 0.43 * leap * (1 - 1.8 * smooth(a, 33, 54)) - 0.12 * heave
      arch += -0.13 * load + 0.24 * leap - 0.14 * crush + 0.18 * heave + 0.12 * rise
      nod += 0.10 * crush - 0.13 * heave + 0.02 * shove
      lift += -0.31 * load + 0.66 * leap - 0.29 * flop + 0.20 * heave + 0.31 * rise
      curl += 0.16 * load - 0.22 * leap
      splay += 0.42 * max(flop, grind)
      split += 0.05 * shove
      fluke += 0.16 * load - 0.23 * leap + 0.38 * crush + 0.24 * heave
      lash += 0.14 * shove
      ribs += -0.048 * crush
      jaw += 0.21 * leap + 0.13 * crush + 0.35 * heave
      crest += 0.6 * leap + 0.5 * heave
      ribbon += 0.36 * leap + 0.44 * crush
    }

    // Weight first. Fold back over the tail, whip the fluke down for the
    // launch and arrive behind the forehead with both wings swept.
    mutating func ram(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let quick = b.move == .headbutt || b.move == .quickAttack || b.move == .pursuit
      let d = delay(b)
      let t = h - d
      let run = smooth(h, 0, max(4, d))
      let ready = live * (1 - run)
      let load = (quick ? pulse(a, 3, 24, 29, 49) : pulse(a, 5, 61, 79, 113)) * ready
      let beat = (quick ? pulse(a, 27, 45, 49, 72) : pulse(a, 84, 114, 124, 157)) * ready
      let dash = smooth(a, quick ? 37 : 104, quick ? 77 : 159) * ready
      let hit = run * (1 - smooth(t, 3, 13))
      let buck = pulse(t, 3, 11, 13, 25)
      let glide = pulse(t, 13, 22, 24, 35)
      shift.y += -0.05 * load + 0.11 * beat - 0.09 * dash + 0.13 * buck
      shift.z += -0.20 * load + 0.07 * dash + 0.10 * hit - 0.12 * buck
      shift.x += 0.09 * load - 0.06 * buck
      angle.x += -0.18 * load + 0.16 * dash + 0.23 * hit - 0.31 * buck + 0.12 * glide
      angle.y += 0.24 * load - 0.13 * beat - 0.05 * hit + 0.16 * buck
      angle.z += -0.18 * load + 0.17 * beat + 0.12 * hit - 0.20 * buck + 0.09 * glide
      arch += 0.20 * load - 0.09 * dash - 0.21 * hit + 0.28 * buck
      nod += -0.12 * load + 0.20 * dash + 0.13 * hit - 0.15 * buck
      coil += 0.17 * load - 0.09 * beat
      lift += 0.62 * load - 0.44 * beat + 0.08 * dash + 0.35 * hit + 0.33 * buck
      sweep += -0.12 * load + 0.33 * beat + 0.52 * dash + 0.30 * hit - 0.22 * buck
      feather += 0.21 * load - 0.29 * beat + 0.41 * buck
      curl += -0.25 * load + 0.26 * beat - 0.17 * hit
      splay += -0.17 * dash + 0.38 * buck
      fluke += 0.32 * load - 0.43 * beat + 0.12 * dash + 0.36 * hit - 0.25 * buck
      lash += -0.19 * load + 0.12 * buck
      jaw += 0.13 * load + 0.33 * buck
      if b.move == .bite { jaw += 0.62 * dash - 0.05 * hit }
      crest += -0.72 * dash - 0.3 * hit + 0.8 * buck
      ribbon += 0.41 * beat + 0.30 * hit
    }

    // Wind the sky up with one wing, then sweep the other through on release.
    mutating func conjure(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 6)
      let hold = live * (1 - commit)
      let gather = pulse(a, 5, 38, 47, 72) * hold
      let ready = smooth(a, 53, 88) * hold
      let hum = sin(a * 0.19) * ready
      let cast = pulse(h, 0, 6, 9, 21)
      let back = pulse(h, 13, 22, 25, 37)
      shift.y += 0.08 * gather + 0.14 * ready - 0.09 * cast + 0.07 * back
      shift.z += -0.13 * gather + 0.13 * cast - 0.08 * back
      angle.x += -0.17 * gather - 0.13 * ready + 0.23 * cast - 0.10 * back
      angle.y += 0.16 * gather - 0.13 * cast
      angle.z += -0.22 * gather + 0.04 * hum + 0.18 * cast
      arch += 0.17 * gather + 0.16 * ready - 0.17 * cast + 0.13 * back
      nod += -0.08 * ready + 0.15 * cast
      coil += 0.10 * gather - 0.08 * cast
      lift += 0.22 * gather + 0.43 * ready + 0.03 * hum - 0.46 * cast + 0.14 * back
      split += 0.29 * gather - 0.13 * cast
      sweep += 0.10 * gather - 0.13 * ready + 0.23 * cast
      feather += 0.31 * ready - 0.22 * cast
      curl += -0.16 * ready + 0.25 * cast
      splay += 0.35 * ready + 0.16 * cast
      fluke += -0.16 * ready + 0.31 * cast - 0.16 * back
      jaw += 0.11 * ready + 0.41 * cast
      throat += 0.41 * gather + 0.21 * ready - 0.28 * cast
      crest += 0.9 * ready + 0.35 * cast
      ribbon += 0.32 * ready + 0.32 * cast
    }

    mutating func evade(_ a: Float) {
      // Stand on the far wing and let the blow pass under the belly.
      let tip = pulse(a, 43, 82, 93, 128)
      let catchUp = pulse(a, 96, 119, 123, 144)
      shift.y += 0.25 * tip - 0.06 * catchUp
      angle += V(-0.11, 0.13, -0.68) * tip + V(0.09, -0.08, 0.17) * catchUp
      arch += 0.16 * tip
      coil += 0.21 * tip - 0.08 * catchUp
      look += 0.17 * tip
      lift += 0.19 * tip - 0.31 * catchUp
      split += -0.20 * tip + 0.09 * catchUp
      feather += 0.25 * tip
      fluke += 0.22 * tip - 0.12 * catchUp
      lash += -0.32 * tip + 0.14 * catchUp
      ribbon += 0.33 * tip
      crest -= 0.4 * tip
    }

    // Mass absorbs a blow in order: the chest stops, the wings fly on past
    // it, and the fluke arrives several frames later.
    mutating func receive(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      if b.missed { evade(a); return }
      if b.targetsSelf { return }
      let t = h - delay(b)
      let brace = smooth(a, 35, 92) * live * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * live * (1 - smooth(h, 4, 21))
      let above: Bool
      switch b.move {
      case .rockTomb, .rockSlide, .rockThrow, .waterSpout, .thunder, .pound, .weatherBall, .leafBlade, .karateChop:
        above = true
      default: above = false
      }
      let low = b.move == .earthquake || b.move == .magnitude || b.move == .dig || b.move == .lowKick
      var jolt = pulse(t, 0, 5, 6, 16)
      var side = jolt
      if b.move == .waterPulse || b.move == .ember || b.move == .doubleKick || b.move == .bulletSeed {
        let gap: Float = b.move == .doubleKick ? 12 : 5
        let first = pulse(t, 0, 4, 4, 10)
        let second = pulse(t - gap, 0, 4, 5, 14)
        jolt = 0.8 * first + second
        side = first - second
      }
      let shock = b.move == .thunderbolt || b.move == .thunderShock || b.move == .spark || b.move == .thunder
        || b.move == .shockWave || b.move == .thunderWave
      let buzz = shock ? sin((t + a) * 1.9) * max(pulse(t, 0, 3, 13, 24), 0.6 * strain) : 0
      let reel = pulse(t, 4, 12, 13, 24)
      let gather = pulse(t, 14, 23, 25, 35)
      let push: Float = above ? 0.24 : low ? -0.29 : -0.21
      shift.y += -0.05 * brace + (above ? -0.23 : low ? 0.18 : 0.04) * jolt + 0.05 * reel - 0.07 * gather
      shift.z += -0.05 * brace - 0.11 * jolt - 0.05 * strain
      angle.x += 0.07 * brace + push * jolt - 0.10 * reel + 0.11 * gather - 0.09 * strain
      angle.y += 0.08 * brace - 0.22 * side + 0.09 * gather
      angle.z += -0.07 * brace + 0.29 * side - 0.16 * reel + 0.03 * buzz
      arch += -0.12 * brace + (above ? -0.21 : 0.27) * jolt - 0.10 * reel + 0.11 * gather + 0.03 * buzz
      nod += 0.13 * brace + (above ? 0.22 : -0.21) * jolt + 0.14 * reel + 0.07 * strain
      look += -0.19 * side + 0.13 * reel
      coil += 0.14 * side - 0.09 * reel
      jaw += 0.36 * jolt + 0.12 * reel + 0.15 * strain + 0.05 * abs(buzz)
      throat += 0.16 * brace - 0.25 * jolt
      ribs += -0.045 * jolt + 0.02 * reel
      lift += 0.12 * brace + (above ? 0.42 : 0.21) * jolt + 0.32 * reel - 0.27 * gather + 0.10 * buzz
      split += 0.24 * side - 0.12 * reel
      sweep += -0.22 * brace - 0.27 * jolt + 0.16 * reel - 0.10 * strain
      feather += 0.26 * brace + 0.25 * reel - 0.21 * gather
      curl += -0.13 * brace - 0.21 * jolt + 0.16 * gather
      splay += 0.29 * jolt + 0.08 * brace
      fluke += 0.08 * brace + 0.31 * jolt - 0.22 * reel + 0.12 * gather + 0.05 * buzz
      lash += 0.25 * side - 0.14 * reel
      crest += -0.64 * brace - 0.9 * jolt + 0.42 * gather - 0.3 * strain
      ribbon += 0.42 * jolt - 0.14 * reel
      if b.knockout {
        // One wing gives out before the other. The trunk falls with real
        // acceleration, lands, and only then do wings and tail lie down.
        let u = min(1, max(0, (h - 9) / 13))
        let drop = u * u
        let stall = pulse(h, 5, 12, 14, 23)
        let thud = pulse(h, 21, 24, 25, 33)
        let limp = smooth(h, 21, 32)
        let gone = smooth(h, 7, 20)
        shift *= 1 - 0.8 * gone
        angle *= 1 - 0.85 * gone
        arch *= 1 - gone
        nod *= 1 - gone
        lift *= 1 - gone
        curl *= 1 - gone
        sweep *= 1 - gone
        splay *= 1 - gone
        fluke *= 1 - gone
        jaw *= 1 - gone
        land += drop
        press += limp
        angle += V(0.07, 0.13, -0.17) * gone + V(0.09, 0, -0.18) * stall
        nod += 0.09 * gone
        look += 0.16 * limp
        lift += 0.47 * stall + 0.23 * thud - 0.27 * limp
        split -= 0.24 * stall
        curl += 0.19 * stall - 0.06 * limp
        sweep += 0.27 * limp
        fluke += 0.34 * stall + 0.17 * thud - 0.09 * limp
        lash += 0.25 * limp
        ribs -= 0.05 * thud
        jaw += 0.21 * stall + 0.13 * limp
        throat -= 0.21 * limp
        crest += -1.05 * gone
        ribbon += 0.33 * stall - 0.21 * limp
      }
    }

    // Dive, breach with the wings thrown wide, then hold the crest of the
    // jump on a roar and fall back into the ordinary stroke.
    mutating func breach(_ t: Float, _ staged: Bool, _ proud: Float) {
      let dip = pulse(t, 0, 11, 13, 25)
      let leap = pulse(t, 12, 27, 33, 53)
      let roar = max(pulse(t, 24, 37, 51, 68), proud)
      let ring = sin(t * 0.57) * pulse(t, 33, 39, 49, 60)
      let glide = pulse(t, 49, 62, 65, 80)
      shift.y += -0.20 * dip + (staged ? 0.17 : 0.45) * leap + 0.07 * proud - 0.07 * glide
      shift.z += -0.10 * dip + 0.07 * leap
      angle.x += 0.23 * dip - 0.38 * leap - 0.09 * roar + 0.11 * glide
      angle.y += 0.10 * dip + 0.12 * roar
      angle.z += 0.12 * dip - 0.20 * leap + 0.09 * glide
      arch += -0.20 * dip + 0.27 * leap + 0.17 * roar - 0.09 * glide
      nod += 0.11 * dip - 0.18 * roar + 0.015 * ring
      jaw += 0.09 * leap + (0.45 - 0.22 * proud) * roar + 0.03 * ring
      throat += 0.62 * dip - 0.12 * roar + 0.13 * ring
      lift += 0.53 * dip - 0.31 * pulse(t, 13, 23, 25, 36) + 0.36 * roar - 0.18 * glide
      curl += -0.26 * dip + 0.18 * leap
      sweep += 0.19 * dip - 0.21 * roar
      feather += 0.19 * dip + 0.37 * roar
      splay += 0.43 * roar
      fluke += 0.31 * dip - 0.32 * leap + 0.17 * glide
      crest += -0.4 * dip + roar
      ribbon += 0.27 * leap + 0.36 * roar
    }

    init(_ tick: Int, _ side: Float, _ beat: BattleBeat?, _ cheer: Float, _ won: Bool,
         _ arrival: Float, lag: Int) {
      // The far samples replay the same performance late. Bring them home
      // before the beat retires, while the endless stroke stays staggered.
      let end: Float = beat?.knockout == true ? 89 : 37
      let hit = beat?.impact ?? -1
      let offset = Float(lag) * (1 - smooth(hit, end - 14, end))
      let cheerTime = cheer - Float(lag) * (1 - smooth(cheer, 64, 80))
      var busy = pulse(cheerTime, 0, 11, 57, 78)
      let h = hit - offset
      var age = max(0, (beat?.age ?? 0) - max(0, offset - max(0, hit)))
      let proud: Float = won ? (beat == nil ? 1 : smooth(h, 65, 86)) : 0
      let winTime = (h - 30) * 1.42
      var live: Float = 0
      if let b = beat {
        let limit: Float = b.status ? b.statusDuration - 1 :
          b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
        let stop: Float = b.missed ? 144 : limit
        age += (b.age - age) * smooth(b.age, stop - 18, stop)
        live = 1 - smooth(age, b.missed ? 97 : stop - 43, stop)
        let fallen = b.knockout && b.side != side
        let rest = fallen ? 0 : smooth(h, 15, 31)
        busy = max(busy, smooth(age, 0, 31) * live * (1 - rest))
        if fallen { busy = max(busy, smooth(h, 0, 9)) }
        if b.knockout && b.side == side { busy = max(busy, pulse(winTime, 0, 11, 57, 78)) }
        if b.targetsSelf && b.side != side { busy = 0 }
      }
      let flying: Float
      if let b = beat, b.knockout, b.side != side { flying = 1 - smooth(h, 0, 13) }
      else if let b = beat, b.side == side, b.move == .rest { flying = 1 - busy }
      else { flying = 1 - 0.84 * busy }
      cruise(tick + (side > 0 ? 0 : 211) + 677 * 151 - lag, flying, 1 - max(busy, 0.8 * proud))
      if let b = beat {
        if b.side != side {
          receive(b, age, h, live)
        } else {
          switch b.move {
          case .hydroPump, .waterGun, .waterPulse, .iceBeam, .hyperBeam, .solarBeam: jet(b, age, h, live)
          case .waterSpout: spout(age, h, live)
          case .surf, .muddyWater: surf(age, h, live)
          case .blizzard where b.staged && b.own != nil:
            if let t = b.own { blizzard(t - Float(lag)) }
          case .sheerCold, .hail, .blizzard: freeze(b, age, h, live)
          case .calmMind, .meditate, .protect, .amnesia, .cosmicPower, .recover, .lightScreen, .reflect:
            focus(age, live)
          case .rest: rest(age, live)
          case .earthquake, .magnitude: quake(age, h, live)
          default:
            if b.status { call(b, age, h, live) }
            else if b.ranged { conjure(age, h, live) }
            else { ram(b, age + (b.performanceAge - b.age), h, live) }
          }
        }
        if b.knockout && b.side == side && cheerTime <= 0 { breach(winTime, false, proud) }
      } else if won {
        breach(90, false, 1)
      } else if arrival >= 0 && arrival < 46 {
        // The partner's release clock parks at 34, so finish there too.
        let t = arrival - Float(lag) * (1 - smooth(arrival, 21, 34))
        let furl = 1 - smooth(t, 4, 17)
        let snap = pulse(t, 9, 19, 21, 34)
        shift.y += 0.10 * furl
        angle += V(0.33, 0.42, -0.36) * furl + V(-0.19, -0.05, 0.09) * snap
        arch += -0.27 * furl + 0.22 * snap
        nod += 0.31 * furl - 0.15 * snap
        lift += -0.62 * furl + 0.45 * snap
        curl += -0.45 * furl
        sweep += 0.39 * furl - 0.17 * snap
        feather += 0.35 * snap
        splay += 0.42 * snap
        fluke += -0.41 * furl + 0.13 * snap
        jaw += 0.37 * snap
        crest += -0.9 * furl + snap
        ribbon += -0.31 * furl + 0.44 * snap
      }
      if cheerTime > 0 { breach(cheerTime, true, 0) }
      jaw = min(0.60, max(0, jaw))
      throat = min(1.1, max(-0.35, throat))
      lift = min(0.95, max(-0.75, lift))
      splay = min(0.6, max(-0.2, splay))
      crest = min(1.2, max(-1.1, crest))
      arch = min(0.62, max(-0.45, arch))
      land = min(1, land)
      press = min(1, press)
    }
  }

  // Put a real bind point where the existing effect starts or lands. The
  // stage still owns lane travel, yaw and lift. Work in its pitched frame.
  private static func aim(_ stage: Pose, _ b: BattleBeat) -> (point: V, target: V, weight: V)? {
    let h = b.impact
    let press = 1 - stage.action.x, spread = 1 + 0.31 * stage.action.x
    let mouth = V(0, 0.385, 1.91)
    let local: V
    let point: V
    var weight: Float
    switch b.move {
    case .hydroPump, .waterGun:
      let gun = b.move == .waterGun
      weight = smooth(b.age, 19, 54) * (1 - smooth(b.age, 221, 263))
      weight = max(weight, smooth(h, 0, 2)) * (1 - smooth(h, 13, 28))
      local = V(0, (gun ? 0.448 : 0.47) * press, 0.70 * spread)
      point = mouth
    case .iceBeam:
      let near = b.side > 0
      weight = max(smooth(b.age, 17, 52) * (1 - smooth(b.age, 221, 263)), smooth(h, 0, 2)) * (1 - smooth(h, 12, 27))
      local = V(0, (near ? 0.73 : 0.58) * press, (near ? 0.51 : 0.78) * spread - 0.03)
      point = mouth
    case .waterPulse:
      weight = max(smooth(b.age, 14, 47) * (1 - smooth(b.age, 68, 96)), 0) * (1 - smooth(h, 0, 9))
      local = V(0, 0.81 * press, (b.side > 0 ? 0.79 : 1.36) * spread)
      point = mouth
    case .waterSpout:
      weight = max(smooth(b.age, 7, 37) * (1 - smooth(b.age, 221, 263)), smooth(h, 0, 3)) * (1 - smooth(h, 9, 26))
      let place = turn(V(stage.tilt, 0, stage.action.z)).act(V(0, 0.76 * press, 0.24 * spread))
      return (V(0, 0.93, 0.98), place, V(weight, 0, weight))
    case _ where !b.ranged && !b.missed:
      let d = delay(b)
      weight = pulse(h, 0, max(3, d), d + 2, d + 11)
      guard weight > 0 else { return nil }
      // Stop the brow against the target. Undo the sideways travel too.
      let axis = V2(0.8, -0.6) * b.side
      let reach: Float = b.side > 0 ? 2.14 : 2.25
      let side = -dot(stage.position, V2(axis.y, -axis.x))
      let goal = V(side, 0.66 - stage.lift, reach - dot(stage.position, axis))
      return (V(0, 0.60, 1.86), Q(angle: -stage.yaw, axis: up).act(goal), V(repeating: weight))
    default: return nil
    }
    guard weight > 0 else { return nil }
    return (point, turn(V(stage.tilt, 0, stage.action.z)).act(local), V(repeating: weight))
  }

  // Weighted landmarks on the belly, chin and tail stock.
  private static let keel: [(joint: Int, point: V)] = [
    (33, V(0, 0.36, 1.95)), (33, V(0, 0.22, 1.85)), (42, V(0, 0.17, 1.74)), (32, V(0, 0.07, 1.36)), (31, V(0, 0.02, 1.03)), (22, V(0, 0.002, 0.70)),
    (3, V(0, 0.02, 0.36)), (7, V(0, 0.12, -0.04)), (8, V(0, 0.22, -0.52)), (21, V(0, 0.32, -1.15)),
    (32, V(0.40, 0.25, 1.36)), (32, V(-0.40, 0.25, 1.36)), (22, V(0.40, 0.2, 0.7)), (22, V(-0.40, 0.2, 0.7)),
  ]

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    let result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 404, joints.count == 45, joints[33].name.hasPrefix("Jaw"),
      joints[24].name.hasPrefix("LArm"), joints[42].name == "Throat", joints[44].name == "RCrestTip"
    else { return result }
    let ally = event.ally.species == species
    let side: Float = ally ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = ally ? finish?.cheer ?? 0 : 0
    let won = !ally && finish?.won == false
    let arrival = ally ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    var stage = Pose(position: .zero, yaw: 0)
    beat?.apply(&stage, actor: side)
    if cheer > 0 {
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      stage.lift += 0.28 * spring
    }
    func sample(_ lag: Int) -> Swim {
      Swim(event.tick, side, beat, cheer, won, event.inBattle ? arrival : -1, lag: lag)
    }
    return skeleton(joints, stage, beat, side: side, sample)
  }

  /// A scene of its own: the slow stroke, `leap` 0 to 80 for the breach, and additions to any part.
  /// In place, facing +z. Whoever calls it moves and turns the whole animal.
  struct Scene {
    var clock: Float = 0, leap: Float = -1
    var stroke: Float = 1                 // how much of the ordinary stroke is left
    var arch: Float = 0, nod: Float = 0, look: Float = 0, jaw: Float = 0, throat: Float = 0
    var lift: Float = 0, curl: Float = 0, sweep: Float = 0, splay: Float = 0
    var fluke: Float = 0, lash: Float = 0, crest: Float = 0, ribbon: Float = 0, coil: Float = 0
  }
  static func scene(_ joints: [RescueJoint], _ s: (Float) -> Scene) -> [simd_float4x4] {
    guard joints.count == 45 else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    return skeleton(joints, Pose(position: .zero, yaw: 0), nil, side: -1) { lag in
      let c = s(Float(lag))
      var w = Swim(Int(c.clock.rounded()), -1, nil, 0, false, -1, lag: 0)
      if c.stroke < 1 { w.fade(c.stroke) }
      if c.leap >= 0 { w.breach(c.leap, false, 0) }
      w.shift = .zero
      w.angle = .zero
      w.arch += c.arch; w.nod += c.nod; w.look += c.look; w.jaw += c.jaw; w.throat += c.throat
      w.lift += c.lift; w.curl += c.curl; w.sweep += c.sweep; w.splay += c.splay
      w.fluke += c.fluke; w.lash += c.lash; w.crest += c.crest; w.ribbon += c.ribbon; w.coil += c.coil
      w.jaw = min(0.62, max(0, w.jaw))
      (w.land, w.press) = (0, 0)
      return w
    }
  }

  private static func skeleton(_ joints: [RescueJoint], _ stage: Pose, _ beat: BattleBeat?, side: Float, _ sample: (Int) -> Swim)
    -> [simd_float4x4]
  {
    var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let near = -side
    // Chest, wrist and hips, claws and fluke, then the ends of the ribbons.
    let now = sample(0), mid = sample(4), late = sample(8), last = sample(13)

    func pose(_ i: Int, _ angles: V, _ offset: V = .zero, scale: V = V(repeating: 1)) {
      let p = joints[i].pivot
      let q = turn(angles)
      var frame = M(q)
      frame.columns.0 *= scale.x
      frame.columns.1 *= scale.y
      frame.columns.2 *= scale.z
      frame.columns.3 = SIMD4(p + offset - q.act(p * scale), 1)
      result[i] = joints[i].parent < 0 ? frame : result[joints[i].parent] * frame
    }
    func at(_ i: Int, _ p: V) -> V {
      let q = result[i] * SIMD4(p, 1)
      return V(q.x, q.y, q.z)
    }

    // Root carries the fit and flight. Extra stage pitch turns the animal
    // around its own center, never around a pivot down on the grass.
    let hit = beat?.impact ?? -1
    let pitch = 0.28 * stage.tilt * (1 - smooth(hit, 23, 37)) * (1 - now.land)
    let body = turn(now.angle * V(1, near, near) + V(pitch, 0, 0))
    let core = joints[0].pivot
    let breath = 1 + now.ribs
    var place = hang + now.shift * V(near, 1, 1)
    func root() {
      var frame = M(body)
      for k in 0..<3 { frame[k] *= fit }
      frame.columns.3 = SIMD4(place - body.act(core * fit), 1)
      result[0] = frame
    }
    root()
    pose(1, .zero)
    pose(2, .zero)
    pose(3, .zero)
    let bend = near * now.coil
    pose(4, V(0.22 * now.arch, -0.30 * bend, 0))
    pose(22, V(-0.36 * now.arch, 0.34 * bend, 0), scale: V(breath, breath, 1))
    pose(31, V(-0.34 * now.arch + 0.42 * now.nod, 0.33 * bend + 0.42 * near * now.look, 0),
         scale: V(1 / breath, 1 / breath, 1))
    pose(32, V(-0.21 * now.arch + 0.58 * now.nod, 0.58 * near * now.look, -0.20 * near * now.angle.z))
    pose(33, V(now.jaw, 0, 0))
    let fill = now.throat
    pose(42, .zero, V(0, -0.115 * max(0, fill) + 0.05 * max(0, -fill), -0.012 * fill),
         scale: V(1 + 0.23 * fill, 1 + 0.12 * fill, 1 + 0.07 * fill))
    // The stock swings after the hips, the fluke after the stock.
    pose(7, V(0.30 * mid.fluke, -0.40 * near * mid.lash, 0.10 * near * (now.angle.z - mid.angle.z)))
    pose(8, V(0.44 * late.fluke, -0.50 * near * late.lash, 0.22 * near * (now.angle.z - late.angle.z)))
    pose(21, V(0.52 * last.fluke, -0.55 * near * last.lash, 0))

    if let b = beat, b.side == side {
      if let mark = aim(stage, b) {
        let head = b.move == .waterSpout ? 31 : 32
        place += (mark.target - at(head, mark.point)) * mark.weight
      }
      if !b.ranged && !b.missed {
        // Several lunges carry a small fighter past the mark. A brow this
        // long gets there first, so hold the rest of the trunk back.
        let axis = V2(0.8, -0.6) * b.side
        let ahead = Q(angle: -stage.yaw, axis: up).act(forward)
        let brow = at(32, V(0, 0.60, 1.86)) + place - (hang + now.shift * V(near, 1, 1))
        let reach = dot(brow, ahead) + dot(stage.position, axis) - (b.side > 0 ? 2.16 : 2.27)
        place -= ahead * (max(0, reach) * (1 - smooth(hit, 14, 26)))
      }
      let old = result[0].columns.3
      root()
      let move = result[0].columns.3 - old
      for i in [1, 2, 3, 4, 22, 31, 32, 33, 42, 7, 8, 21] { result[i].columns.3 += move }
    }

    // Find the field under the whole keel. Landing brings the lowest point
    // down onto it, flight only ever pushes away from it. A fainted actor
    // fades upward at the end, so leave that part of the lift alone.
    let soul = beat?.knockout == true && beat?.side != side ? 0.57 * smooth(hit, 33, 78) : 0
    let field = -(stage.lift - min(stage.lift, soul)) / max(0.2, stage.scale)
    let bottom = keel.map { at($0.joint, $0.point).y }.min() ?? 0
    let gap = field + 0.012 - bottom
    let raise = gap * now.land + max(0, gap + 0.075) * (1 - now.land)
    place.y += raise
    for i in [0, 1, 2, 3, 4, 22, 31, 32, 33, 42, 7, 8, 21] { result[i].columns.3.y += raise }

    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let lead = s * near
      // Crests lie back in a dive and stand in a threat.
      pose(5 + k, V(-0.24 * now.crest - 0.05, 0, -0.10 * s * now.crest))
      pose(43 + k, V(-0.27 * mid.crest - 0.35 * (mid.crest - late.crest), 0,
                     -0.09 * s * mid.crest + 0.17 * near * (now.angle.z - late.angle.z)))

      // Pectoral: shoulder, elbow, wrist and four claws. Each segment reads
      // an older sample, so the blade bends against its own water.
      let i = 23 + 11 * k
      let rise = now.lift + lead * now.split
      let elbow = mid.lift + lead * mid.split
      let wrist = late.lift + lead * late.split
      let lagging = last.lift + lead * last.split
      let pull = now.sweep - lead * now.row
      let pullMid = mid.sweep - lead * mid.row
      func wing(_ extra: Float) {
        pose(i, V(-0.10 * now.feather, 0.16 * s * pull, 0.22 * s * (rise + extra)))
        pose(i + 1, V(-0.34 * now.feather, 0.46 * s * pull, s * (0.58 * rise + 0.72 * extra)))
        pose(i + 2, V(-0.30 * mid.feather, 0.43 * s * pullMid,
                      s * (0.40 * elbow + 0.34 * mid.curl + 0.40 * (elbow - rise) - 0.42 * extra)))
        pose(i + 3, V(-0.16 * late.feather, 0.18 * s * late.sweep,
                      s * (0.25 * wrist + 0.52 * late.curl + 0.42 * (wrist - elbow) - 0.40 * extra)))
        let fan: [Float] = [-1, -0.34, 0.34, 1]
        for f in 0..<4 {
          let flick = 0.44 * (lagging - wrist) + 0.30 * last.curl
          pose(i + 4 + f, V(-0.05 * fan[f] * late.splay, 0.23 * s * fan[f] * late.splay,
                            s * (flick * (1 + 0.16 * fan[f]) - 0.10 * extra)))
        }
      }
      wing(0)
      // Keep each claw out of the turf, or on it when the wing is a prop.
      func clearance() -> Float {
        var low = Float.infinity
        for (f, x, z) in [(Float(0), Float(2.40), Float(1.33)), (1, 2.45, 0.96), (2, 2.43, 0.55), (3, 2.33, 0.17)] {
          low = min(low, at(i + 4 + Int(f), V(s * x, 0.41, z)).y)
        }
        for z: Float in [0.36, 1.18] { low = min(low, at(i + 2, V(s * 1.45, 0.39, z)).y) }
        return low - field
      }
      var extra: Float = 0
      for _ in 0..<4 {
        let gap = clearance() - 0.024
        let step = -gap * now.press + max(0, 0.04 - gap) * (1 - now.press)
        extra = min(0.9, max(-0.9, extra + 0.78 * step))
        wing(extra)
      }

      // Two ribbons share a root on each side. The outer pair has farther
      // to travel and folds later than the inner pair.
      let r = 9 + 6 * k
      let open = mid.ribbon, trail = last.ribbon
      let whip = last.fluke - mid.fluke
      let wag = near * (last.lash - mid.lash)
      let roll = near * (now.angle.z - last.angle.z)
      pose(r, V(0.20 * late.fluke, s * -0.16 * open - 0.3 * near * late.lash, s * 0.16 * open + 0.2 * roll))
      pose(r + 1, V(0.24 * whip, s * -0.13 * open, s * 0.16 * late.lift + 0.3 * roll))
      pose(r + 2, V(0.30 * last.fluke + 0.45 * whip, s * -0.11 * trail - 0.45 * wag, s * 0.12 * trail))
      pose(r + 3, V(0.28 * last.fluke + 0.70 * whip, s * 0.13 * trail - 0.65 * wag, 0))
      pose(r + 4, V(0.24 * last.fluke + 0.38 * whip - 0.10 * open, s * -0.09 * open - 0.4 * wag, 0.15 * roll))
      pose(r + 5, V(0.30 * last.fluke + 0.62 * whip - 0.07 * trail, s * 0.06 * trail - 0.55 * wag, 0))
      // Let the ends lie on the grass instead of through it.
      for (a, b, x) in [(r + 2, r + 3, Float(0.86)), (r + 4, r + 5, 0.42)] {
        let tip = at(b, V(s * x, 0.44, -1.93)).y - field
        if tip < 0.02 {
          let up = min(0.7, 0.66 * (0.02 - tip) / fit)
          result[a] = result[a] * hinge(joints[a].pivot, up)
          let bind = joints[b].pivot
          let base = b == r + 3 ? V(0.28 * last.fluke + 0.70 * whip, s * 0.13 * trail - 0.65 * wag, 0)
            : V(0.30 * last.fluke + 0.62 * whip - 0.07 * trail, s * 0.06 * trail - 0.55 * wag, 0)
          pose(b, base)
          result[b] = result[b] * hinge(bind, up)
        }
      }
    }
    // Field applies this pitch about the grass. The pose already has it.
    let level = M(Q(angle: -stage.tilt, axis: right))
    for i in result.indices { result[i] = level * result[i] }
    return result
  }

  private static func hinge(_ p: V, _ angle: Float) -> M {
    let q = Q(angle: angle, axis: right)
    var m = M(q)
    m.columns.3 = SIMD4(p - q.act(p), 1)
    return m
  }
}
