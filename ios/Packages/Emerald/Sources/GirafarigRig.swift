import simd

// Regular #203 on the 34 joint bind from skin203. Two animals share this body.
// The front one is a mild, slightly vague giraffe. The one on the tail never
// sleeps, watches the rear, and does the biting. Choreography is in lane
// coordinates (+X camera side, +Z opponent), then mirrored for the ally.
enum GirafarigRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }
  private static func phase(_ t: Float, _ start: Float, _ end: Float) -> Float {
    min(1, max(0, (t - start) / (end - start)))
  }
  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }
  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Foot {
    var at = V.zero       // Lane offset of the print. y is clearance.
    var spin: Float = 0   // Which way the print faces.
    var free: Float = 0   // Carried by the body instead of the ground.
    var tuck = V.zero     // Where it is carried, from the bind stance.
    var curl: Float = 0   // Fetlock, toe down.
  }

  private enum Style { case tail, kick, stomp, neck, charge, dart }

  private struct Stance {
    var track = V.zero
    var heading: Float = 0
    // Near fore, far fore, near hind, far hind.
    var foot = Array(repeating: Foot(), count: 4)
    var shift = V(0, -0.016, 0)
    // World pitch, turn and roll of each mass. Zero is the bind.
    var hips = V.zero
    var ribs = V.zero
    var throat = V(-0.03, 0, 0)
    var face = V(0.05, 0.03, 0)
    var gape: Float = 0
    var chew: Float = 0
    var nose: Float = 0
    var pin: Float = 0
    var hark = SIMD2<Float>.zero   // Near and far ear.
    // The stalk against the rump, then the skull at the end of it.
    var tail = V(0.02, 0, 0)
    var peer = V(0, 0, 0)
    // A world direction for the skull, and how firmly it holds it. It looks
    // backward at rest, so negative yaw brings it round to the camera.
    var gaze = V.zero
    var stare: Float = 0
    var grin: Float = 0
    var stretch: Float = 0
    var fold: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      // One lap is about ten seconds. Every event starts and ends at zero.
      let t = Float(tick % 620)
      let breath = sin(t * 2 * .pi / 124)
      let sigh = sin(t * 2 * .pi / 124 - 0.9)
      shift.y += 0.0045 * breath
      ribs.x -= 0.011 * breath
      throat.x -= 0.013 * sigh
      face.x += 0.017 * sigh
      tail.x += 0.03 * sigh

      // Cud. A sideways grind with a pause to swallow.
      let cud = (pulse(t, 26, 38, 118, 130) + pulse(t, 452, 464, 540, 552)) * quiet
      chew = cud * sin(t * 2 * .pi / 23)
      gape += cud * (0.045 + 0.045 * cos(t * 2 * .pi / 23))
      face.z += 0.018 * chew
      throat.x -= 0.03 * pulse(t, 129, 137, 139, 152) * quiet

      // Rest one hind hoof on its toe while the hips drop to that side.
      let ease = pulse(t, 60, 92, 236, 262) * quiet
      foot[2].at = V(0, 0.034, 0.062) * ease
      foot[2].at.y += 0.045 * (arc(phase(t, 60, 92)) + arc(phase(t, 236, 262))) * quiet
      foot[2].curl = 0.52 * ease
      shift += V(-0.026, -0.006, 0) * ease
      hips += V(0, 0.03, -0.052) * ease
      ribs.z += 0.02 * ease

      // The tail stands its own watch: a look to camera, a look away, then
      // two snaps at a fly. The front head only notices the second.
      let peek = pulse(t, 132, 152, 196, 210) * quiet
      let sweep = pulse(t, 208, 224, 252, 268) * quiet
      let lock = pulse(t, 262, 272, 306, 324) * quiet
      let first = pulse(t, 280, 284, 286, 292) * quiet
      let second = pulse(t, 297, 302, 304, 314) * quiet
      tail += V(0.10, -0.50, 0) * peek + V(0.16, 0.52, 0) * sweep + V(0.30, 0.12, 0) * lock
      peer += V(-0.05, -0.25, 0.10) * peek + V(0.02, 0.45, -0.14) * sweep
      gaze = V(0.02, -1.22, 0.16)
      stare = 0.9 * peek
      peer += V(0.20, 0.10, -0.16) * lock
      tail += V(-0.34, 0.16, 0) * first + V(-0.40, -0.34, 0) * second
      stretch += 0.05 * first + 0.09 * second
      let part = pulse(t, 272, 280, 281, 284) + pulse(t, 291, 297, 298, 301)
      grin += 0.62 * part * quiet
      let glance = pulse(t, 303, 317, 344, 372) * quiet
      throat += V(-0.09, 0.30, -0.05) * glance
      face += V(0.04, 0.62, 0.09) * glance
      tail += V(-0.05, -0.22, 0) * pulse(t, 322, 336, 350, 366) * quiet
      hark += SIMD2(0.8, 0.5) * pulse(t, 299, 303, 330, 350) * quiet

      // Reach down with the forefeet apart, sniff, come up unhurried. While
      // that head is low the other one keeps the lookout.
      let graze = pulse(t, 372, 410, 432, 462) * quiet
      let sniff = pulse(t, 408, 413, 414, 420) + pulse(t, 420, 425, 426, 433)
      throat.x += 1.16 * graze
      face.x += (0.50 + 0.05 * sniff) * graze
      ribs.x += 0.085 * graze
      shift += V(0, -0.045, -0.02) * graze
      nose = sniff * quiet
      let part0 = smooth(t, 366, 386) * (1 - smooth(t, 444, 464)) * quiet
      foot[0].at = V(0.052, 0, 0.085) * part0
      foot[0].at.y = 0.075 * (arc(phase(t, 366, 386)) + arc(phase(t, 444, 464))) * quiet
      tail += V(0.40, 0, 0) * graze
      tail.y += 0.42 * sin((t - 372) * 2 * .pi / 90) * graze
      peer += V(-0.30, 0, 0) * graze
      peer.y += 0.36 * sin((t - 380) * 2 * .pi / 90) * graze

      // An impatient forehoof before the lap closes.
      let paw = pulse(t, 556, 566, 568, 575) * quiet
      foot[1].at += V(0, 0.16, 0.06) * paw
      foot[1].curl += 0.7 * paw
      shift += V(0.018, 0, -0.012) * pulse(t, 548, 560, 570, 592) * quiet
      throat.x -= 0.07 * pulse(t, 552, 566, 572, 598) * quiet
      hark.x += quiet * (pulse(t, 10, 14, 16, 26) - 0.7 * pulse(t, 168, 172, 175, 186))
      hark.y += quiet * (pulse(t, 84, 88, 90, 101) + 0.8 * pulse(t, 500, 504, 506, 516))
    }

    mutating func coil(_ w: Float) {
      shift += V(0, -0.082, -0.07) * w
      hips.x -= 0.09 * w
      ribs.x += 0.05 * w
      throat.x -= 0.15 * w
      face.x += 0.16 * w
      pin += 0.45 * w
      tail.x += 0.20 * w
    }

    // Four separate departures and landings. The body can change direction
    // in the air and each hoof takes its new facing with it.
    mutating func bound(
      to end: V, _ u: Float, height: Float, stride: Float, facing: Float? = nil
    ) {
      guard u > 0 else { return }
      let fly = arc(u)
      track += (end - track) * smooth(u, 0, 1)
      track.y = max(track.y * (1 - smooth(u, 0, 1)), height * fly)
      let from = heading
      if let facing { heading += (facing - from) * smooth(u, 0.08, 0.92) }
      let backward = cos(from) < 0
      for i in 0..<4 {
        let fore = (i < 2) != backward
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = (fore ? 0.03 : 0.15) + lead * 0.027
        let a = phase(u, delay, delay + 0.81)
        let swing = arc(a)
        foot[i].at += (end - foot[i].at) * smooth(a, 0, 1)
        foot[i].at.y += (height + (fore ? 0.15 : 0.09) * abs(stride)) * swing
        foot[i].at.z += ((fore ? 0.16 : -0.10) * stride + 0.045 * lead) * swing
        foot[i].curl += (fore ? 0.95 : 0.55) * swing * min(1, abs(stride) + 0.3)
        if let facing { foot[i].spin += (facing - foot[i].spin) * smooth(a, 0, 1) }
      }
      let rock = sin(2 * .pi * u) * min(1, abs(stride)) * (stride * cos(from) < 0 ? -1 : 1)
      hips.x -= 0.15 * rock
      ribs.x -= 0.13 * rock
      throat.x += 0.15 * rock
      face.x -= 0.09 * rock
    }

    // Stand on the hind legs. The rump sinks between the hocks as the chest
    // climbs, and the forefeet fold up under it.
    mutating func rear(_ w: Float, paddle: Float = 0) {
      hips.x -= 0.66 * w
      ribs.x -= 0.74 * w
      shift += V(0, 0.115, -0.21) * w
      throat.x -= 0.30 * w
      face.x += 0.06 * w
      tail.x -= 0.10 * w
      for i in 0..<2 {
        let beat = sin(paddle + (i == 0 ? 0 : 2.6))
        foot[i].free = max(foot[i].free, smooth(w, 0.02, 0.35))
        foot[i].tuck += V(0, 0.27 + 0.07 * beat, 0.05 + 0.09 * beat) * w
        foot[i].curl += (0.85 - 0.25 * beat) * w
      }
    }

    private static func style(_ move: BattleBeat.Move) -> Style {
      switch move {
      case .bite, .astonish, .pursuit, .faintAttack, .knockOff, .furyCutter, .falseSwipe, .fakeOut:
        return .tail
      case .doubleKick, .lowKick, .brickBreak, .skyUppercut, .counter, .armThrust, .focusPunch:
        return .kick
      case .strength, .rockSmash, .bide, .outrage: return .stomp
      case .tackle, .doubleEdge, .facade, .rollout, .flail: return .charge
      case .quickAttack, .rapidSpin, .aerialAce, .wingAttack: return .dart
      default:
        switch move.rawValue {
        case "crunch", "thief", "beat up", "snatch", "super fang", "hyper fang", "covet": return .tail
        case "stomp", "body slam", "mega punch", "slam": return .stomp
        case "mega kick", "jump kick", "hi jump kick", "triple kick", "reversal": return .kick
        case "take down", "return", "frustration", "secret power", "endeavor": return .charge
        case "agility", "extremespeed": return .dart
        default: return .neck
        }
      }
    }

    // Frames from the HP write to the visible blow in each effect.
    private static func reaction(_ move: BattleBeat.Move) -> Float {
      switch move {
      case .headbutt, .vitalThrow, .spark: return 6
      case .facade, .pursuit, .furyCutter, .lowKick, .focusPunch, .doubleKick: return 7
      case .rockSmash, .bide: return 8
      case .scratch, .cut: return 3
      default: return 4
      }
    }

    mutating func fight(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let late = b.move == .tackle && b.side < 0 && !b.missed
      let h: Float = b.missed ? -1 : b.impact
      let delay = Self.reaction(b.move)
      // The opponent's Tackle clock holds contact back five frames.
      let drive = late ? phase(b.contact ?? 0, 0, 5) : phase(h, 0, delay)
      let before = wait * (1 - smooth(drive, 0, 1))
      var out: Float = delay + 6, home: Float = 32
      var face0: Float? = nil
      switch Self.style(b.move) {
      case .tail:
        // Swap ends. Over the shoulder the giraffe looks rather sorry while
        // the tail arches up like a scorpion and lets its teeth show.
        let load = pulse(t, 4, 24, 34, 50) * before
        let set = smooth(t, 62, 92) * before
        let boo = b.move == .astonish
        let chatter = sin(t * 0.55) * set
        coil(0.8 * load)
        tail += V(0.18, 0.25, 0) * load
        grin += 0.12 * load
        bound(to: V(0.02, 0, 0.40), phase(t, 38, 80), height: 0.17, stride: 0.75, facing: 2.86)
        bound(to: V(0.02, 0, boo ? 0.86 : 1.16), drive, height: 0.06, stride: 0.45, facing: 2.95)
        // Sit back on the haunches first so that the tail can spring over.
        hips.x += 0.07 * set
        shift.y -= 0.05 * set
        shift.x += 0.025 * sin(t * 0.11) * set
        throat += V(-0.10, -0.52, 0.05) * set
        face += V(0.05, -1.10, -0.10) * set
        tail += V(0.62, 0.10 * sin(t * 0.13), 0) * set
        peer += V(0.12 + 0.03 * chatter, 0.13 * sin(t * 0.13 - 0.7), 0.13 * sin(t * 0.08)) * set
        grin += (0.50 + 0.10 * chatter) * set
        hark += SIMD2(0.7, 0.7) * set

        let lash = smooth(drive, 0.15, 1) * (1 - smooth(h, delay + 9, delay + 17))
        let tug = pulse(h, delay, delay + 1, delay + 7, delay + 11) * (boo ? 0 : 1)
        let shake = sin((h - delay) * 1.35) * tug
        tail += V(-0.55, 0, 0) * lash
        stretch += 0.27 * lash
        peer += V(0.28, 0, 0) * lash
        hips.x += 0.15 * lash
        shift += V(0, -0.02, -0.03) * lash
        grin += (boo ? 0.95 : 1.05) * pulse(drive, 0, 0.45, 0.62, boo ? 40 : 1.0)
        if boo { grin += 0.95 * pulse(h, 0, 3, 11, 17); peer.z += 0.25 * sin(h * 1.7) * pulse(h, 3, 5, 9, 13) }
        tail += V(0.16 * abs(shake), 0.30 * shake, 0)
        peer += V(-0.10, 0.34 * shake, 0.42 * shake)
        hips.y += 0.05 * shake
        throat += V(-0.16, -0.36, 0) * lash
        face += V(0.12, -0.55, 0.05 * shake) * lash
        pin += 1.1 * lash
        // It lets go chewing, thoroughly pleased with itself.
        let gloat = pulse(h, delay + 11, delay + 15, 33, 37)
        grin += 0.18 * (0.5 + 0.5 * sin(h * 1.2)) * gloat
        tail.x += 0.22 * gloat
        out = delay + 10
        home = 34
        face0 = 0

      case .kick:
        // Turn the rump to them, look back for the range, then let both
        // hind hooves go. A second kick follows when the move has one.
        let double = b.move == .doubleKick
        let set = smooth(t, 58, 86) * before
        coil(0.8 * pulse(t, 4, 22, 32, 48) * before)
        bound(to: V(0, 0, 0.55), phase(t, 36, 78), height: 0.16, stride: 0.7, facing: 2.92)
        throat += V(0.05, -0.42, 0) * set
        face += V(0.05, -0.95, 0) * set
        shift += V(0, -0.045, 0.05 * sin(t * 0.17)) * set
        tail += V(0.42, 0.18 * sin(t * 0.17), 0) * set
        grin += 0.30 * set
        let high = double && !b.knockout ? phase(h, 13, 19) : 0
        let one = drive * (1 - smooth(h, delay + 1, delay + 6))
        let two = smooth(high, 0, 1) * (1 - smooth(h, 20, 26))
        let blow = max(smooth(one, 0, 1), two)
        bound(to: V(0, 0, 0.98), drive, height: 0.02, stride: 0.2)
        // Weight tips over the wrists and the withers become the hinge.
        hips.x += 0.52 * blow
        ribs.x += 0.42 * blow
        shift += V(0, 0.02, 0.10) * blow
        throat.x += 0.34 * blow - 0.25 * pulse(h, delay + 2, delay + 8, delay + 9, delay + 16)
        face += V(-0.12, -0.45, 0) * blow
        tail += V(0.30, 0, 0) * blow
        grin += 0.55 * blow
        pin += 1.2 * blow
        for i in 2..<4 {
          let hold = smooth(blow, 0.02, 0.4)
          foot[i].free = max(foot[i].free, hold)
          foot[i].tuck += V(0, 0.30, -0.40 - (i == 2 ? 0.05 : 0)) * blow
          foot[i].curl += 1.15 * blow
        }
        out = (double && !b.knockout ? 19 : delay) + 5
        home = out + 12
        face0 = 0

      case .stomp:
        // Trot up tall, rise, paw the air, and come down with everything.
        let up = pulse(t, 64, 92, 400, 401) * before
        let slam = smooth(drive, 0.35, 1) * (1 - smooth(h, delay + 3, delay + 14))
        let sweep = arc(phase(drive, 0, 1))
        coil(pulse(t, 6, 24, 32, 48) * before + 0.9 * pulse(t, 52, 62, 64, 82) * before)
        bound(to: V(0, 0, 0.62), phase(t, 32, 66), height: 0.13, stride: 0.9)
        bound(to: V(0, 0, 1.20), drive, height: 0.05, stride: 0.6)
        rear(up + 0.35 * sweep, paddle: t * 0.24)
        ribs.x += 0.20 * slam
        hips.x += 0.10 * slam
        shift += V(0, -0.11, 0.09) * slam
        throat.x += 0.42 * slam
        face.x += 0.12 * slam
        pin += 0.9 * up + 1.2 * slam
        gape += 0.16 * up
        tail += V(-0.15, 0.15 * sin(t * 0.2), 0) * up + V(0.45, 0, 0) * slam
        grin += 0.2 * up + 0.7 * pulse(h, 0, delay, delay + 5, delay + 14)

      case .neck:
        // Bull giraffes fight with the neck. Swing it out over the far
        // shoulder and bring the two bony knobs round through the target.
        let set = smooth(t, 30, 74) * before
        let sway = sin((t - 60) * 0.09) * set
        coil(0.7 * pulse(t, 4, 20, 30, 46) * before)
        bound(to: V(-0.05, 0, 0.62), phase(t, 40, 84), height: 0.12, stride: 0.8)
        bound(to: V(0.02, 0, 1.14), drive, height: 0.05, stride: 0.5)
        foot[0].at.x += 0.07 * smooth(t, 50, 82) * wait
        shift += V(0.05, -0.05, -0.05) * set
        ribs += V(-0.09, -0.20, 0.15) * set
        hips.y += 0.08 * set
        throat += V(-0.40, -0.46, 0.60 + 0.07 * sway) * set
        face += V(0.12, 0.02, 0.62 + 0.10 * sway) * set
        let blow = smooth(drive, 0, 1) * (1 - smooth(h, delay + 3, delay + 14))
        let through = pulse(h, delay - 1, delay + 5, delay + 7, delay + 17)
        shift += V(-0.03, -0.05, 0.08) * blow
        ribs += V(0.12, 0.14, -0.08) * blow
        throat += V(1.02, 0.10, -0.10) * blow + V(-0.16, 0.54, -0.40) * through
        face += V(0.74, 0.05, -0.10) * blow + V(-0.10, 0.36, -0.34) * through
        pin += 0.6 * set + 1.1 * blow
        tail += V(0.24, -0.40, 0) * set + V(0.20, 0.65, 0) * blow
        peer += V(0, -0.25, 0.1) * set
        grin += 0.5 * pulse(h, delay, delay + 3, delay + 6, delay + 13)

      case .charge, .dart:
        // Long loose canter strides. The neck is a counterweight: forward as
        // the hind legs drive, back over the shoulders at the collision.
        let dart = Self.style(b.move) == .dart
        let start: Float = dart ? 70 : 84
        let end: Float = dart ? 118 : 178
        let run = phase(t, start, end)
        let set = smooth(t, start, end) * before
        coil(pulse(t, 6, start * 0.6, start - 4, start + 16) * before)
        if dart {
          bound(to: V(-0.24, 0, 0.42), phase(t, start, start + 24), height: 0.10, stride: 1.05)
          bound(to: V(0.03, 0, 0.80), phase(t, start + 25, end), height: 0.10, stride: 1.05)
        } else {
          bound(to: V(0.06, 0, 0.42), phase(t, 84, 130), height: 0.15, stride: 1.0)
          bound(to: V(0, 0, 0.82), phase(t, 132, 178), height: 0.17, stride: 1.1)
        }
        bound(to: V(0.03, 0, 1.18), drive, height: 0.06, stride: 0.6)
        let blow = smooth(drive, 0, 1) * (1 - smooth(h, delay + 2, delay + 12))
        throat.x += 0.30 * set + 0.10 * arc(run) * before
        face.x += 0.18 * set
        ribs += V(0.03, -0.22, -0.12) * blow + V(0, 0.12, 0.05) * set
        shift += V(0.03, -0.05, 0.09) * blow
        throat += V(0.30, 0.22, 0.22) * blow - V(0.36, 0, 0) * pulse(h, delay + 1, delay + 7, delay + 8, delay + 17)
        face += V(0.30, 0.10, 0.10) * blow
        pin += 0.8 * set + 1.2 * blow
        // The tail trails behind, delighted to be along.
        tail += V(-0.18, 0.22 * sin(t * 0.21), 0) * set + V(0.55, 0, 0) * blow
        peer.x += 0.16 * set
        grin += (0.22 + 0.10 * sin(t * 0.42)) * set + 0.35 * blow
      }
      let spring = phase(h, out, home)
      let land = pulse(h, home - 3, home + 1, home + 1, 37)
      bound(to: .zero, spring, height: 0.17, stride: -0.7, facing: face0)
      coil(0.6 * land)
      if h < 0 {
        // Return even without a damage event.
        let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
        bound(to: .zero, abort, height: 0.13, stride: -0.55, facing: face0)
      }
    }

    // Both minds on one thought. The forehead comes down to level the two
    // horns at the target while the tail rises behind it like a second eye.
    mutating func think(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let own = b.targetsSelf
      let hold = b.status ? pulse(a, 14, 62, 150, 206) : smooth(a, 12, 58) * (1 - smooth(b.impact, 0, 7))
      let gather = hold * w
      let send = (b.status ? (own ? 0 : pulse(a, 80, 98, 120, 160)) : pulse(b.impact, 0, 4, 11, 29)) * w
      let hum = sin(a * 0.145)
      shift += V(0, -0.045, -0.035) * gather + V(0, -0.01, 0.085) * send
      hips.x -= 0.02 * gather
      ribs.x += 0.05 * gather + 0.07 * send
      if own {
        // Shields and calm: straight-necked, eyes level, very still.
        throat.x -= 0.20 * gather
        face.x += (0.20 + 0.025 * hum) * gather
        tail.x += 0.10 * gather
        peer.x += 0.10 * gather
      } else {
        throat.x += (-0.10 + 0.02 * hum) * gather + 0.36 * send
        face.x += (0.50 + 0.03 * hum) * gather + 0.20 * send
        tail += V(0.62 + 0.03 * hum, 0, 0) * gather + V(-0.20, 0, 0) * send
        peer += V(0.35, 0.05 * hum, 0) * gather
        grin += 0.09 * gather + 0.42 * send
      }
      tail.y += 0.16 * sin(a * 0.145 - 0.6) * gather
      peer.z += 0.12 * sin(a * 0.145 - 1.2) * gather
      hark += SIMD2(0.55, 0.55) * gather
      pin += 0.7 * send
      gape += 0.05 * send
    }

    // A thin, wavering bleat from one end and a bark from the other.
    mutating func shout(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let menace = b.move == .leer || b.move == .attract || b.move.rawValue == "scary face"
      let load = pulse(a, 8, 38, 50, 74) * w
      let voice = pulse(a, 62, 84, 150, 196) * w
      let wobble = sin(a * 0.72) * voice
      coil(0.55 * load)
      shift += V(0, -0.03, 0.05) * voice
      if menace {
        // Lean round to present the tail's idea of a friendly expression.
        hips.y -= 0.16 * voice
        shift.x -= 0.03 * voice
        throat += V(0.10, 0.12, 0) * voice
        face += V(0.10, -0.10, -0.12) * voice
        tail += V(0.42, -0.60, 0) * voice
        gaze = V(0.04, -1.95 + 0.05 * sin(a * 0.2), 0.20)
        stare = voice
        grin += 0.16 * voice
      } else {
        throat.x += -0.26 * load + 0.22 * voice
        face.x += 0.10 * load - 0.30 * voice + 0.02 * wobble
        face.z += 0.025 * wobble
        gape += (0.34 + 0.05 * sin(a * 0.72)) * voice
        tail += V(0.66, 0.10 * sin(a * 0.3), 0) * voice
        peer += V(0.24 + 0.05 * wobble, 0, 0) * voice
        let bark = max(0, sin((a - 84) * 0.36)) * voice
        grin += 0.12 * load + (0.20 + 0.62 * bark) * voice
      }
      pin += 0.65 * voice
      nose += voice
    }

    // Weather and wishes. Neck to full height, chin up, tail looking too.
    mutating func beckon(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let look = pulse(a, 18, 66, 148, 200) * w
      let call = pulse(a, 78, 96, 126, 156) * w
      coil(0.5 * pulse(a, 4, 20, 24, 46) * w)
      ribs.x -= 0.09 * look
      hips.x -= 0.03 * look
      throat.x -= 0.24 * look
      face += V(-0.52 - 0.05 * sin(a * 0.12), 0.05 * sin(a * 0.07), 0.06 * sin(a * 0.09)) * look
      gape += 0.20 * call
      tail += V(0.34, 0.24 * sin(a * 0.09), 0) * look
      peer += V(0.62, 0.20 * sin(a * 0.09 - 0.6), 0) * look
      grin += 0.24 * call
      hark += SIMD2(0.6, 0.6) * look
    }

    // Three frames of hang time, then both forehooves through the turf.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let h = b.impact
      if b.move == .magnitude {
        for (n, at) in [Float(28), 55, 84].enumerated() {
          let power = 0.55 + 0.22 * Float(n)
          let lift = pulse(a, at - 17, at - 7, at - 4, at) * w
          let thud = pulse(a, at - 2, at + 1, at + 3, at + 12) * w
          for i in 0..<2 where n == 2 || i == n {
            foot[i].at += V(0, 0.27, 0.05) * (lift * power)
            foot[i].curl += 0.9 * lift
          }
          shift += V(0, 0.01, -0.05) * (lift * power) + V(0, -0.07, 0.03) * (thud * power)
          ribs.x += power * (0.12 * thud - 0.10 * lift)
          throat.x += power * (0.24 * thud - 0.18 * lift)
          tail.x += power * (0.35 * thud - 0.1 * lift)
          grin += 0.35 * thud * power
        }
      } else {
        let load = pulse(a, 4, 18, 20, 32) * w
        let up = pulse(a, 21, 42, 45, 54) * w
        let slam = pulse(a, 50, 55, 59, 84) * w
        coil(load)
        rear(0.92 * up, paddle: a * 0.2)
        shift += V(0, -0.10, 0.05) * slam
        ribs.x += 0.16 * slam
        throat.x += 0.40 * slam
        face.x += 0.12 * slam
        tail += V(-0.1, 0, 0) * up + V(0.55, 0, 0) * slam
        grin += 0.6 * slam
      }
      // The shock on the HP write rolls through a braced stance.
      let hold = smooth(a, 60, 96) * (1 - smooth(h, 26, 37)) * w
      let jolt = pulse(h, 0, 4, 6, 19) * w
      shift += V(0, -0.03, 0) * hold + V(0, -0.075, 0.05) * jolt
      ribs.x += 0.04 * hold + 0.09 * jolt
      throat.x += 0.08 * hold + 0.30 * jolt
      pin += 0.7 * hold
      tail.x += 0.15 * hold + 0.25 * jolt
      grin += 0.5 * jolt
    }

    // Down like a camel, neck laid round to the flank. Only one of them is
    // asleep. The other keeps one slow, contented watch over the rump.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let knees = pulse(b.age, 14, 42, end - 44, end - 14) * w
      let rump = pulse(b.age, 30, 66, end - 60, end - 28) * w
      let sleep = pulse(b.age, 52, 92, end - 74, end - 40) * w
      let snore = sin(b.age * 0.07) * sleep
      kneel(knees, rump)
      ribs.x -= 0.010 * snore
      throat += V(0.34 - 0.02 * snore, 0.95, -0.42) * sleep
      face += V(0.62 - 0.02 * snore, 1.75, 0.10) * sleep
      pin += 0.45 * sleep
      tail += V(0.42, 0.40 * sin(b.age * 0.045), 0) * sleep
      peer += V(-0.10, 0.5 * sin(b.age * 0.045 - 0.7), 0.10) * sleep
      let yawn = pulse(b.age, end - 104, end - 94, end - 88, end - 76) * w
      grin += 0.75 * yawn
      peer.x += 0.3 * yawn
    }

    mutating func kneel(_ front: Float, _ back: Float) {
      let mid = 0.5 * (front + back)
      shift += V(0, -0.555 * mid, -0.02 * front)
      let slope = 0.42 * (front - back)
      hips.x += slope
      ribs.x += slope
      throat.x -= 0.6 * slope
      fold = max(fold, front)
      for i in 0..<4 {
        let v = i < 2 ? front : back
        foot[i].at += V((i.isMultiple(of: 2) ? 1 : -1) * (i < 2 ? 0.0 : 0.07), 0, i < 2 ? -0.05 : 0.30) * v
        if i < 2 { foot[i].curl += 2.6 * v }
      }
    }

    mutating func sniffAround(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let low = pulse(a, 14, 48, 140, 184) * w
      let whiff = pow(max(0, sin(a * 0.30)), 2) * low
      throat += V(0.72, 0.26 * sin(a * 0.055), 0) * low
      face += V(0.10 - 0.09 * whiff, 0.20 * sin(a * 0.055 - 0.5), 0) * low
      shift += V(0, -0.045, 0.03) * low
      nose += whiff
      hark += SIMD2(0.7, 0.4) * low
      tail += V(0.45, 0.45 * sin(a * 0.055 + 1.5), 0) * low
      peer.y += 0.4 * sin(a * 0.055 + 0.8) * low
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // The tail saw it coming. It leans out first and hauls the rest.
        let warn = pulse(b.age, 36, 50, 58, 80)
        let slip = pulse(b.age, 49, 85, 96, 138)
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        track.y = 0.11 * (arc(hop) + arc(back))
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<4 {
          let late = Float(3 - i) * 0.05
          let u = phase(hop, late, late + 0.8), v = phase(back, late, late + 0.8)
          foot[i].at = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].at.y = 0.17 * (arc(u) + arc(v))
          foot[i].curl = 0.6 * (arc(u) + arc(v))
        }
        let side: Float = far.x < 0 ? -1 : 1
        tail += V(0.1, -0.55 * side, 0) * warn
        grin += 0.6 * warn + 0.35 * slip
        throat += V(-0.20, 0, 0.32 * side) * slip
        face += V(0.10, -0.30 * side, 0) * slip
        pin += 0.6 * slip
        hark += SIMD2(0.8, 0.8) * warn
        return
      }
      let t = h - Self.reaction(b.move) * (b.ranged ? 0.3 : 1)
      let brace = smooth(b.performanceAge, 32, 101) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 13) * ease
      let whip = pulse(t, 2, 8, 9, 19) * ease
      let sag = pulse(t, 9, 16, 18, 27) * ease
      shift += V(0, -0.04, -0.035) * brace + V(-0.02, -0.065, -0.05) * blow
      shift.y -= 0.04 * press + 0.07 * sag
      hips += V(-0.05, 0.05, 0) * brace + V(0.05, 0.13, -0.07) * blow
      ribs += V(0.03, -0.04, 0) * brace + V(-0.14, -0.17, 0.10) * blow + V(0.09, 0.05, -0.04) * sag
      // The long neck arrives at every pose after the shoulders do.
      throat += V(-0.12, 0, 0) * brace + V(0.26, -0.12, 0) * blow
      throat += V(-0.52, 0.20, 0.16) * whip + V(0.36, -0.10, -0.08) * sag
      face += V(0.13, 0, 0) * brace + V(0.32, 0, 0) * blow
      face += V(-0.34, 0.30, 0.26) * whip + V(0.20, -0.18, -0.12) * sag
      throat += V(-0.10, 0.12, 0) * press
      face += V(0.16, 0.20, 0.10) * press
      gape += 0.30 * blow + 0.10 * press
      pin += 0.45 * brace + 1.2 * max(blow, whip) + 0.6 * press
      hark += SIMD2(0.5, 0.5) * brace
      // Teeth clench on impact, then it snarls back past the haunch.
      tail += V(0.24, -0.10, 0) * brace + V(-0.65, -0.25, 0) * blow + V(0.36, -0.45, 0) * sag
      peer += V(0, -0.2, 0.35) * blow
      gaze = V(0.06, -2.0, 0.18)
      stare = sag * (b.knockout ? 0 : 1)
      grin += (0.10 * brace + 0.62 * sag) * (b.knockout ? 0 : 1)
      track = moved
      if !b.status && h >= 0 {
        // Sample the shove at touchdown. Skitter to those prints, hold them
        // through the sag, then walk back in diagonal pairs.
        let start = Self.reaction(b.move) * (b.ranged ? 0.3 : 1)
        let contact = min(20, start + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let skid = phase(h, start + 1, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        for i in 0..<4 {
          let fore = i < 2, first = i == 0 || i == 3
          let u = phase(skid, fore ? 0 : 0.18, fore ? 0.8 : 1)
          let v = phase(home, first ? 0 : 0.34, first ? 0.66 : 1)
          foot[i].at = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].at.y = ((fore ? 0.15 : 0.08) * arc(u) + 0.08 * arc(v)) * hop
          foot[i].curl = (0.7 * arc(u) + 0.5 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.04 * arc(skid) * hop + air
        for i in 0..<4 { foot[i].at.y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Knees, then hips, then the slow fall of the neck. The tail stays up a
    // beat too long, looks round for somebody to blame, and drops.
    mutating func faint(_ t: Float) {
      let knees = smooth(t, 6, 16)
      let rump = smooth(t, 10, 22)
      let topple = smooth(t, 13, 27)
      let neck = smooth(t, 12, 30) + 0.05 * pulse(t, 29, 32, 32, 37)
      let last = smooth(t, 27, 37) + 0.08 * pulse(t, 36, 39, 39, 44)
      let settle = max(knees, rump)
      shift += (V(0, -0.016, 0) - shift) * settle
      hips += (V.zero - hips) * settle
      ribs += (V.zero - ribs) * settle
      kneel(knees * (1 - topple), rump * (1 - topple))
      shift += V(-0.10, -0.60, 0) * topple
      hips += V(0, 0.05, 1.20) * topple
      ribs += V(0, -0.05, 1.16) * topple
      throat += (V(0.36, 0.10, 1.56) - throat) * min(1.04, neck)
      face += (V(0.40, 0.24, 1.60) - face) * min(1.04, neck)
      gape += (0.10 - gape) * neck
      chew *= 1 - knees
      pin += (0.9 - pin) * neck
      hark *= 1 - knees
      nose *= 1 - knees
      for i in 0..<4 {
        foot[i].free = max(foot[i].free, smooth(topple, 0, 0.42))
        foot[i].tuck = V(0, i < 2 ? 0.10 : 0.07, (i < 2 ? 0.12 : 0.10) * (i.isMultiple(of: 2) ? 1.3 : -0.5)) * topple
        foot[i].curl += (0.45 - foot[i].curl) * topple
      }
      let baffled = pulse(t, 9, 16, 25, 33)
      tail += (V(0.45, 0.16 * sin(t * 0.5), -0.75 * topple) - tail) * baffled
      peer += (V(0.05, 0.55 * sin(t * 0.42), 0) - peer) * baffled
      grin *= 1 - smooth(t, 0, 6)
      tail += (V(-0.35, 0.75, 0) - tail) * last
      peer += (V(-0.10, 0, 0.15) - peer) * last
      grin += 0.20 * smooth(t, 34, 40)
      stretch *= 1 - knees
    }

    mutating func celebrate(_ t: Float, _ w: Float, prance: Bool) {
      let clack = max(0, sin((t - 26) * 0.52))
      if prance {
        coil(0.8 * pulse(t, 0, 9, 10, 18) * w)
        let up = pulse(t, 11, 25, 34, 46) * w
        rear(up, paddle: t * 0.34)
        face.x -= 0.18 * up
        let land = pulse(t, 42, 47, 48, 60) * w
        shift.y -= 0.06 * land
        throat.x += 0.22 * land
      } else {
        // Two short, proud steps on the spot over a fallen opponent.
        for i in 0..<2 {
          let at = Float(12 + 15 * i)
          let step = pulse(t, at, at + 6, at + 8, at + 14) * w
          foot[i].at.y += 0.17 * step
          foot[i].curl += 0.8 * step
        }
        let tall = pulse(t, 4, 18, 48, 64) * w
        throat.x -= 0.13 * tall
        face.x += 0.02 * tall
      }
      // The two heads turn round and look at one another.
      let meet = pulse(t, prance ? 50 : 34, prance ? 60 : 46, 74, 92) * w
      throat += V(-0.10, 0.50, -0.08) * meet
      face += V(0.02, 1.05, 0.10 + 0.05 * sin(t * 0.3)) * meet
      hips.y -= 0.10 * meet
      tail += V(0.50, -0.55, 0) * meet
      gaze = V(0.20, -1.95, 0.12 * sin(t * 0.35))
      stare = max(stare, meet)
      gape += 0.18 * meet * (0.5 + 0.5 * sin(t * 0.4))
      let glee = pulse(t, 8, 18, 70, 88) * w
      tail += V(0.25, 0.30 * sin(t * 0.26), 0) * glee * (1 - meet)
      grin += (0.12 + 0.50 * clack) * glee
      hark += SIMD2(0.7, 0.7) * glee
    }

    // Unfold neck first. The tail wakes last and tests its teeth.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -20, -1)
      shift.y -= 0.06 * folded
      throat += V(0.55, 0.30, 0) * folded
      face.x += 0.50 * folded
      tail += V(-0.55, 0.30, 0) * folded
      for i in 0..<4 {
        foot[i].at.y += (i < 2 ? 0.17 : 0.12) * folded
        foot[i].at.z += (i < 2 ? -0.05 : 0.08) * folded
        foot[i].curl += 0.8 * folded
      }
      let land = pulse(t, -4, 1, 2, settle)
      coil(0.9 * land)
      throat.x += 0.34 * land
      let wake = pulse(t, 2, 9, 15, 32)
      tail += V(0.35, 0.25, 0) * wake
      grin += 0.75 * pulse(t, 6, 10, 12, 16)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // The performance at this frame, or as it was a few frames ago. The neck,
  // stalk and ears follow through on the difference between the two.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var dissolve: Float = 0
    var submerged = false
  }

  private static func sample(_ event: Encounter, hero: Bool, lag: Float) -> Sample {
    let actor: Float = hero ? 1 : -1
    var shot = event.inBattle ? event.shot : nil
    if let b = shot, lag > 0 {
      if let c = b.contact, c >= lag {
        shot?.contact = c - lag
      } else {
        shot?.contact = nil
        shot?.age = max(0, b.age - (lag - (b.contact ?? 0)))
      }
    }
    let finish = hero ? event.finish?.cheer ?? 0 : 0
    let cheer = finish > 0 ? max(0.001, finish - lag) : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1, motion: Float = 1, dissolve: Float = 0
    var busy = pulse(cheer, 0, 9, 74, 94)
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        dissolve = smooth(b.impact, 31, 44)
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.dissolve = dissolve
    let moved = lane(root.position, actor) * motion
    out.yaw = root.yaw * motion
    if let b = shot {
      if b.side == actor {
        out.yaw = 0
        act(&out, b, weight, moved)
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 34
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), prance: false)
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 11 : 15) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, prance: true)
      // The finish shot turns and hops the root by itself. Keep the turn,
      // because it faces the camera, and undo the hop.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    out.yaw -= actor * out.stance.heading
    return out
  }

  private static func act(_ out: inout Sample, _ b: BattleBeat, _ w: Float, _ moved: V) {
    // Lean over four planted hooves, however far the move would slide them.
    func lean() {
      let far = length(moved)
      out.stance.track = moved * (0.13 / max(0.13, far))
    }
    switch b.move {
    case .dig, .dive, .fly:
      out.submerged = true
      let cut = smooth(b.performanceAge, 6, 30) * w
      out.stance.throat.x += 0.45 * cut
      out.stance.pin += cut
    case .rest: out.stance.rest(b, w)
    case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow, .mudSlap, .sandAttack, .mudSport:
      out.stance.quake(b, w)
    case .growl, .roar, .howl, .screech, .supersonic, .leer, .taunt, .attract, .yawn:
      lean()
      out.stance.shout(b, w)
    case .rainDance, .sunnyDay, .hail, .sandstorm, .cosmicPower, .recover, .weatherBall, .futureSight:
      out.stance.beckon(b, w)
    default:
      switch b.move.rawValue {
      case "odor sleuth", "foresight", "camouflage", "mimic": out.stance.sniffAround(b, w)
      case "swagger", "scary face", "uproar", "metal sound", "charm":
        lean()
        out.stance.shout(b, w)
      case "wish", "morning sun", "moonlight", "refresh", "heal bell": out.stance.beckon(b, w)
      default:
        if b.ranged {
          lean()
          out.stance.think(b, w)
        } else {
          out.stance.fight(b, w)
        }
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 34, joints[11].name == "Tail3", joints[13].name == "UpperBeak",
      joints[19].name == "LHand", joints[22].name == "Head", joints[30].name == "RHand",
      joints[31].name == "Grin", joints[33].name == "LowerFangs"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 7)
    let mirror = V(near, 1, 1)
    var frame = matrix_identity_float4x4
    if !now.submerged {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * mirror * V(1, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      frame = transform(
        unpitch * Q(angle: now.yaw - root.yaw, axis: up), .zero,
        unpitch.act(offset - up * (root.lift * (1 - now.dissolve))))
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }
  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Intersection of two reach spheres, opened toward the pole and held off
  // the grass when the joint is folded low.
  private static func hinge(
    _ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V, floor: Float = -.infinity
  ) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    var axis = radial / max(0.0001, length(radial))
    let along = (u * u - v * v + d * d) / (2 * d)
    let center = a + line * along
    let radius = sqrt(max(0, u * u - along * along))
    if center.y + axis.y * radius < floor {
      let vertical = up - line * line.y
      let slope = max(0.0001, length(vertical))
      let high = vertical / slope
      let side = cross(line, high)
      let rise = min(1, max(-1, (floor - center.y) / max(0.0001, radius * slope)))
      axis = high * rise + side * (sqrt(1 - rise * rise) * (dot(side, pole) < 0 ? -1 : 1))
    }
    return center + axis * radius
  }

  // How far the horn sticks out below the fetlock at this angle. Any hoof
  // that is turned over is carried at least this high.
  private static func depth(_ q: Q, _ sole: Float) -> Float {
    var low: Float = 0
    for x in [Float(-0.07), 0.07] {
      for z in [Float(-0.075), 0.135] { low = max(low, -q.act(V(x, -sole, z)).y) }
    }
    return low
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ slide: V = .zero) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, (parent < 0 ? pivot : point(m[parent], pivot)) + slide)
    }
    attach(0, hips)
    attach(14, simd_slerp(hips, ribs, 0.35))
    attach(15, ribs)
    let level = Q(angle: -now.yaw, axis: up)

    // Settle the body on the shortest planted leg first. Lifted feet let go
    // of that limit gradually, then reach for their own targets.
    struct Leg {
      var ankle, socket: V
      var hoof: Q
      var total: Float
      var loose: Bool
    }
    var center = p.shift * mirror + up * p.track.y
    var legs = [Leg]()
    legs.reserveCapacity(4)
    for i in 0..<4 {
      let f = p.foot[i]
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near, fore = i < 2
      let limb = fore ? (s > 0 ? 17 : 28) : (s > 0 ? 1 : 5)
      let end = limb + (fore ? 2 : 3)
      let base = j[end].pivot
      let spin = Q(angle: near * f.spin, axis: up)
      let print = V(base.x + s * 0.012, 0, base.z + (fore ? 0.004 + 0.048 * lead : -0.004 - 0.055 * lead))
      let travel = (f.at - p.track) * mirror * V(1, 0, 1)
      var ankle = now.submerged ? print + travel : level.act(spin.act(print) + travel)
      if fore {
        // The shoulder blade slides after the hoof instead of locking out.
        let reach = min(0.45, max(-0.45, ankle.z - print.z)) * (1 - f.free)
        attach(limb - 1, ribs * turn(V(-0.42 * reach - 0.5 * f.tuck.y * f.free, 0, 0)))
      }
      let height = max(0, f.at.y)
      let low = fore ? p.fold : 0
      ankle.y = base.y + height - 0.055 * low
      let socket = point(m[j[limb].parent], j[limb].pivot)
      var hoof = (now.submerged ? Q(angle: 0, axis: up) : level * spin) * turn(V(f.curl, 0.05 * s, 0))
      if f.free > 0 {
        let body = fore ? m[15] : m[0]
        let carried = point(body, V(base.x, base.y, base.z) + f.tuck * mirror)
        let q = (fore ? ribs : hips) * turn(V(f.curl, 0, 0))
        ankle += (carried + center - ankle) * f.free
        hoof = simd_slerp(hoof, q, f.free)
      }
      if !now.submerged && (f.curl != 0 || f.free > 0) {
        // Rock up over the toe. Keep the tip of the horn on the turf.
        ankle.y = max(ankle.y, depth(hoof, base.y))
      }
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.002
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let run = min(length(flat), total * 0.985)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run) + 7 * height + 3 * f.free
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      legs.append(Leg(ankle: ankle, socket: socket, hoof: hoof, total: total, loose: height > 0 || f.free > 0))
    }

    for i in 0..<4 {
      let fore = i < 2
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let limb = fore ? (s > 0 ? 17 : 28) : (s > 0 ? 1 : 5)
      func aim(_ link: Int, _ start: V, _ target: V) {
        let u = j[link + 1].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(target - start)), j[link].pivot, start)
      }
      let leg = legs[i]
      let start = leg.socket
      var end = leg.ankle - center
      let far = length(end - start), most = leg.total * 0.996
      if far > most { end = start + (end - start) * (most / far) }
      let upper = length(j[limb + 1].pivot - j[limb].pivot)
      let lower = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let body = fore ? ribs : hips
      let limp = p.foot[i].free
      if fore {
        // A horse's knee. It breaks forward and the cannon folds behind it.
        let pole = simd_slerp(level * Q(angle: near * p.foot[i].spin, axis: up), body, limp)
          .act(V(s * 0.06, 0, 1))
        let knee = hinge(start, end, upper, lower, pole, floor: 0.085 - limp - center.y)
        aim(limb, start, knee)
        aim(limb + 1, knee, end)
        attach(limb + 2, leg.hoof)
      } else {
        // Solve a virtual hip to hock link, then open it at the stifle.
        let cannon = length(j[limb + 3].pivot - j[limb + 2].pivot)
        let d = length(end - start)
        let virtual = min(upper + lower - 0.002, max(d - cannon + 0.004, 0.126 + 0.455 * d))
        let side = body.act(right)
        let hock = hinge(start, end, virtual, cannon, body.act(V(s * 0.07, 0, -1)), floor: 0.09 - limp - center.y)
        let knee = hinge(start, hock, upper, lower, cross(hock - start, side) + side * (s * 0.04))
        aim(limb, start, knee)
        aim(limb + 1, knee, hock)
        aim(limb + 2, hock, end)
        attach(limb + 3, leg.hoof)
      }
    }

    // A tall neck keeps moving after the withers stop. Each vertebra looks
    // further back in time. Skip that across a change of ends.
    let calm = 1 - smooth(abs(now.yaw - later.yaw), 0.15, 0.6)
    let lagged = (late.stance.throat - p.throat) * (0.45 * calm)
    let throat = p.throat + lagged
    let face = p.face + (late.stance.face - p.face) * (0.25 * calm)
    let neck = turn(throat * angles)
    attach(20, simd_slerp(ribs, neck, 0.5))
    attach(21, neck)
    let head = turn(face * angles)
    attach(22, head)
    let sink = ((p.shift.y + p.track.y) - (late.stance.shift.y + late.stance.track.y)) / 3
    let bounce = min(0.5, max(-0.5, -sink * 9))
    let gape = min(0.62, max(0, p.gape))
    attach(23, head * turn(V(gape - 0.10, 0.10 * p.chew * near, 0.05 * p.chew * near)))
    attach(25, head * turn(V(-0.10 * p.nose, 0, 0)))
    for (ear, s) in [(24, Float(1)), (26, Float(-1))] {
      let hark = s == near ? p.hark.x : p.hark.y
      let pin = min(1.5, max(0, p.pin)) - 0.5 * bounce
      attach(ear, head * turn(V(0.30 * hark - 0.10 * pin, s * (0.52 * pin - 0.42 * hark), s * (0.16 * hark - 0.34 * pin))))
    }

    // Stalk. Three links, each a little later than the last. Then keep the
    // skull's round cheek out of the ground.
    let whip = later.stance.tail - p.tail
    var sway = V.zero
    if calm > 0 { sway = V(whip.x, whip.y, 0) * calm + V(1.1 * bounce, near * 0.5 * (later.yaw - now.yaw), 0) * calm }
    let dir = normalize(j[11].pivot - j[9].pivot)
    let jaws = min(1.15, max(0, p.grin))
    let skullCenter = V(0, 1.332, -0.812)
    let watch = turn(p.gaze * angles)
    var raise: Float = 0
    for _ in 0..<7 {
      let a = p.tail + V(raise, 0, 0)
      let q1 = hips * turn((a * 0.42 + sway * 0.05) * angles)
      let q2 = hips * turn((a * 0.75 + sway * 0.18) * angles)
      let q3 = hips * turn((a + sway * 0.34) * angles)
      attach(9, q1)
      attach(10, q2, q1.act(dir) * (0.45 * p.stretch))
      let loose = q3 * turn((p.peer + sway * 0.12) * angles)
      attach(11, simd_slerp(loose, watch, min(1, max(0, p.stare))), q2.act(dir) * (0.55 * p.stretch))
      let y = point(m[11], skullCenter).y + center.y
      let need = 0.15 + 0.05 * jaws - y
      if need <= 0 || now.submerged { break }
      raise += need * 2.2
    }
    let skull = Q(m[11])
    attach(12, skull * turn(V(-0.50 * jaws, 0, 0)))
    attach(13, skull * turn(V(0.46 * jaws, 0, 0)))
    // The flat grin folds away behind the fangs as soon as the jaws part.
    func shell(_ i: Int, _ size: Float) {
      let from = m[j[i].parent], pivot = j[i].pivot
      var scale = matrix_identity_float4x4
      for c in 0..<3 { scale[c][c] = size }
      scale.columns.3 = SIMD4(pivot * (1 - size), 1)
      m[i] = from * scale
    }
    let part = smooth(jaws, 0.015, 0.075)
    shell(31, 1 - 0.94 * part)
    shell(32, 0.86 + 0.14 * part)
    shell(33, 0.86 + 0.14 * part)

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
