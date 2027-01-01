import simd

// Regular #97 (cartridge species 97, pack 97) on the fifty-seven joint
// skeleton that skin97 builds. Written in attack-lane coordinates (+X camera
// side, +Z opponent) and mirrored between the sides, so the pendulum is always
// in the hand the camera can see.
// Hypno is a stage hypnotist with a sleep problem. Everything it does starts
// from the ring: the eyes follow it, the head follows the eyes, and now and
// then the act works on the performer. It creeps on tiptoe, never runs, and
// the cord is a real weight that answers whatever the hand has just done.
enum HypnoRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)
  // One unit of the export, which skin97 enlarges.
  private static let grid: Float = 1.3 / 768
  private static let cord: Float = 352 * grid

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

  // Swing angles that put the ring on a level circle under the hand.
  private static func circle(_ tilt: Float, _ at: Float) -> SIMD2<Float> {
    let d = V(sin(tilt) * cos(at), -cos(tilt), sin(tilt) * sin(at))
    return SIMD2(atan2(d.x, -d.y), asin(max(-1, min(1, d.z))))
  }

  private enum Look { case sly, heavy, shut, glare, wide, trance, pleased, wince }

  // Limb directions in the chest frame, +X outward, and what the hand does:
  // three fingers together, the index alone, the thumb across.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var curl: Float = 0.25
    var point: Float = 0.18
    var thumb: Float = 0.15

    // The cord hand, out where both of them can see it.
    static let present = Arm(upper: V(0.66, -0.30, 0.66), fore: V(0.26, 0.48, 0.84), palm: V(-0.10, -1, 0.25), wrist: 0.10, curl: 1.15, point: 0.62, thumb: 0.85)
    static let offer = Arm(upper: V(0.44, 0.10, 0.90), fore: V(0.14, 0.40, 0.92), palm: V(0, -1, 0.1), wrist: 0.10, curl: 1.15, point: 0.62, thumb: 0.85)
    static let tuck = Arm(upper: V(0.58, -0.66, -0.46), fore: V(0.52, 0.10, 0.85), palm: V(-0.5, -0.9, 0), wrist: 0.05, curl: 1.3, point: 0.80, thumb: 0.9)
    static let cocked = Arm(upper: V(0.80, 0.34, -0.42), fore: V(0.36, 0.92, -0.10), palm: V(0, 0.1, 1), wrist: -0.10, curl: 1.3, point: 0.80, thumb: 0.9)
    static let lashed = Arm(upper: V(0.20, 0.06, 0.98), fore: V(-0.12, -0.06, 0.99), palm: V(-0.2, -1, 0), wrist: 0.25, curl: 1.2, point: 0.70, thumb: 0.9)
    static let lasso = Arm(upper: V(0.46, 0.86, 0.16), fore: V(0.10, 0.96, 0.24), palm: V(0, 0.2, 1), wrist: 0.55, curl: 1.2, point: 0.66, thumb: 0.9)
    // The other hand never stops talking.
    static let beckon = Arm(upper: V(0.70, -0.66, 0.24), fore: V(0.28, 0.60, 0.74), palm: V(-0.2, -0.50, 0.85), wrist: -0.05, curl: 0.30, point: 0.12, thumb: 0.05)
    static let weave = Arm(upper: V(0.56, -0.20, 0.80), fore: V(0.10, 0.62, 0.78), palm: V(-0.2, -0.55, 0.85), wrist: -0.20, curl: 0.12, point: 0.05, thumb: 0)
    static let temple = Arm(upper: V(0.84, 0.10, 0.54), fore: V(-0.52, 0.82, -0.10), palm: V(-0.75, -0.40, -0.4), wrist: 0.10, curl: 1.35, point: 0.10, thumb: 0.7)
    static let push = Arm(upper: V(0.30, -0.04, 0.95), fore: V(0.02, 0.12, 0.99), palm: V(0, -0.5, 0.9), wrist: -0.95, curl: 0.05, point: 0.02, thumb: 0)
    static let drawn = Arm(upper: V(0.72, -0.44, -0.54), fore: V(0.24, 0.34, 0.90), palm: V(-0.5, -0.8, 0.2), wrist: -0.10, curl: 0.35, point: 0.3, thumb: 0.2)
    static let fist = Arm(upper: V(0.70, -0.42, -0.58), fore: V(0.20, 0.26, 0.94), palm: V(-0.7, -0.7, 0), wrist: 0.05, curl: 1.45, point: 1.45, thumb: 1.0)
    static let jab = Arm(upper: V(0.12, 0.03, 0.99), fore: V(-0.06, 0.04, 1.0), palm: V(-0.2, -1, 0), wrist: 0, curl: 1.45, point: 1.45, thumb: 1.0)
    static let hammer = Arm(upper: V(0.50, 0.84, -0.20), fore: V(0.24, 0.90, -0.36), palm: V(-0.4, 0.2, 0.9), wrist: -0.1, curl: 1.45, point: 1.45, thumb: 1.0)
    static let ward = Arm(upper: V(0.54, -0.12, 0.83), fore: V(-0.30, 0.80, 0.52), palm: V(-0.1, -0.4, 0.9), wrist: -0.25, curl: 0.05, point: 0.02, thumb: 0)
    static let knee = Arm(upper: V(0.74, -0.62, 0.26), fore: V(0.40, -0.48, 0.78), palm: V(0, 0.9, 0.4), wrist: 0.05, curl: 0.55, point: 0.85, thumb: 0.8)
    static let limp = Arm(upper: V(0.34, -0.93, 0.10), fore: V(0.18, -0.94, 0.28), palm: V(-0.8, 0, -0.5), wrist: 0.35, curl: 0.55, point: 0.45, thumb: 0.2)
    static let flung = Arm(upper: V(0.90, 0.22, 0.36), fore: V(0.72, 0.42, 0.55), palm: V(0, -0.8, 0.5), wrist: -0.3, curl: 0.15, point: 0.1, thumb: 0)
    static let creep = Arm(upper: V(0.72, -0.40, 0.56), fore: V(0.06, 0.46, 0.88), palm: V(0, -1, 0.3), wrist: 0.65, curl: 0.55, point: 0.4, thumb: 0.2)
    static let wide = Arm(upper: V(0.92, 0.26, 0.30), fore: V(0.72, 0.62, 0.30), palm: V(-0.1, 0.4, 0.9), wrist: -0.25, curl: 0.1, point: 0.05, thumb: 0)
    static let bow = Arm(upper: V(0.40, -0.70, 0.58), fore: V(-0.80, -0.06, 0.55), palm: V(-0.2, -0.2, -0.9), wrist: 0.15, curl: 0.3, point: 0.25, thumb: 0.2)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
      curl += (b.curl - curl) * w
      point += (b.point - point) * w
      thumb += (b.thumb - thumb) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    // Heel up on the ball of the foot, or toes up on the heel if negative.
    var heel: [Float] = [0, 0]
    var knee: Float = 0
    var shift = V(0, -0.034, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.02, 0.10, 0)
    var ribs = V(0.12, 0.12, 0)
    var face = V(0.05, 0.06, 0)
    var arm = [Arm.present, Arm.beckon]
    // Tips the whole figure: pitch, unused, bank.
    var lean = V.zero
    var breath: Float = 0
    var sniff: Float = 0
    // Back and out, near ear then far.
    var ear = [SIMD2<Float>.zero, SIMD2<Float>.zero]
    var fluff: Float = 0
    // The ring: sideways and ahead, whole turns included, and how far the
    // mind rather than the weight is moving it.
    var swing = SIMD2<Float>.zero
    var held: Float = 0
    var spin: Float = 0
    var look = Look.sly
    var gaze: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 912)
      let calm = 0.3 + 0.7 * quiet
      // Twelve true swings to the round. It nods off over the eighth, and
      // the ring runs down with it.
      let doze = pulse(t, 520, 596, 640, 650) * quiet
      let beat = t * (2 * .pi / 76)
      let wide = 0.34 * (1 - 0.72 * doze)
      swing += SIMD2(wide * sin(beat), 0.05 * cos(beat)) * quiet
      spin += 0.30 * sin(t * (2 * .pi / 304)) * quiet
      // The eyes lead, the head comes a little after, the hips not at all.
      gaze = sin(beat + 0.15) * quiet
      face += V(0.03 * abs(sin(beat)), 0.10 * sin(beat - 0.45), -0.025 * sin(beat - 0.7)) * quiet * (1 - doze)
      ribs.z -= 0.012 * sin(beat - 1.1) * quiet
      let sigh = Float(tick % 152) / 152
      breath += (smooth(sigh, 0, 0.36) * (1 - smooth(sigh, 0.46, 0.94))) * calm
      ribs.x -= 0.022 * breath
      shift.y += 0.005 * breath

      // Fingers of the free hand run one after another, calling someone in.
      for at in [Float(60), 96, 330, 366] {
        let call = pulse(t, at, at + 9, at + 13, at + 26) * quiet
        arm[1].curl += 0.75 * pulse(t, at + 5, at + 15, at + 17, at + 30) * quiet
        arm[1].point += 0.65 * call
        arm[1].fore += V(-0.05, 0.10, -0.10) * call
      }
      // Something smells of dreams, off to the camera's side.
      let nosing = pulse(t, 196, 214, 270, 288) * quiet
      face += V(-0.20, 0.34, 0.10) * nosing
      ribs += V(-0.04, 0.10, 0) * nosing
      for at in [Float(214), 226, 238, 256] { sniff += pulse(t, at, at + 3, at + 4, at + 9) * quiet }
      ear[0] += SIMD2(-0.22, 0.10) * nosing
      if nosing > 0.5 { gaze = 1 }

      // The catch: ring round the finger once, for the love of it.
      let flourish = smooth(t, 416, 446) * quiet
      swing.x += 2 * .pi * (t < 456 ? flourish : 0)
      arm[0].fore += V(0.05, 0.16, 0) * pulse(t, 408, 420, 436, 460) * quiet
      ribs.z -= 0.05 * pulse(t, 410, 422, 440, 466) * quiet
      if quiet > 0.5, t > 450, t < 486 { look = .pleased }

      // Its own best customer.
      face += V(0.42, 0, 0.12) * doze
      ribs += V(0.12, 0, 0.04) * doze
      shift.y -= 0.030 * doze
      arm[0].fore.y -= 0.34 * doze
      arm[1].pull(.limp, 0.75 * doze)
      for i in 0..<2 { ear[i] += SIMD2(0.34, 0.26) * doze }
      let start = pulse(t, 640, 645, 650, 676) * quiet
      face += V(-0.24, 0, -0.06) * start
      ribs.x -= 0.10 * start
      shift.y += 0.022 * start
      arm[1].fore.y += 0.35 * start
      for i in 0..<2 { ear[i] -= SIMD2(0.20, 0.16) * start }
      fluff += 0.7 * start
      if quiet > 0.5 {
        if t > 566, t < 584 { look = .heavy }
        if t >= 584, t < 644 { look = .shut }
        if t >= 644, t < 672 { look = .wide }
      }
      // Shifts its weight, and taps one foot as if someone were late.
      let settle = pulse(t, 700, 730, 850, 884) * quiet
      shift.x -= 0.030 * settle
      hips.z += 0.035 * settle
      ribs.z -= 0.02 * settle
      for at in [Float(752), 772, 792] { heel[1] -= 0.26 * pulse(t, at, at + 5, at + 7, at + 11) * quiet }

      let blink = tick % 187
      if look == .sly {
        if (blink > 150 && blink < 154) || (blink > 157 && blink < 161) { look = .heavy }
        if blink >= 154 && blink <= 157 { look = .shut }
      }
    }

    private func phase(_ t: Float, _ a: Float, _ b: Float) -> Float { HypnoRig.phase(t, a, b) }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func crouch(_ w: Float) {
      shift += V(0, -0.085, -0.030) * w
      hips.x += 0.10 * w
      ribs.x += 0.20 * w
      face.x -= 0.02 * w
    }

    // A villain's tiptoe. High knees, every step placed ball first and held,
    // the shoulders level while the legs do all the work.
    mutating func sneak(to end: V, _ u: Float, lift: Float = 0.13, first: Int = 1) {
      guard u > 0 else { return }
      let start = track
      let going = end - start
      let count = max(2, min(6, Int((length(going) / 0.26).rounded(.up))))
      let n = Float(count)
      track += going * (0.35 * smooth(u, 0.02, 0.98) + 0.65 * u)
      let from = foot
      let tiptoe = arc(u) * min(1, length(going) * 2)
      for i in 0..<2 {
        for k in 0..<count where (k % 2 == 0) == (i == first) {
          let a = phase(u, Float(k) / n, min(1, (Float(k) + 1.04) / n))
          guard a > 0 else { continue }
          let mark = start + going * min(1, Float(k + 1) / max(1, n - 1))
          let last = k < 2 ? from[i] : start + going * min(1, Float(k - 1) / max(1, n - 1))
          foot[i] = last + (mark - last) * smooth(a, 0.12, 0.80)
          foot[i].y += lift * smooth(a, 0.02, 0.42) * (1 - smooth(a, 0.66, 1))
          let push = pulse(a, 0, 0.16, 0.40, 0.72)
          heel[i] += 0.75 * push * min(1, lift * 9)
          let s: Float = i == 0 ? 1 : -1
          shift.x -= 0.030 * s * arc(a)
          hips += V(0, 0.09 * s, 0.05 * s) * arc(a)
          face.z -= 0.03 * s * arc(a)
          track.y += 0.012 * arc(a)
        }
        heel[i] += 0.30 * tiptoe * (1 - smooth(foot[i].y, 0, 0.05))
      }
      shift.y += 0.010 * tiptoe
    }

    // Both feet off the ground.
    mutating func leap(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      let start = track
      track += (end - start) * smooth(u, 0, 1)
      track.y += height * arc(u)
      for i in 0..<2 {
        let a = phase(u, i == 0 ? 0 : 0.10, i == 0 ? 0.90 : 1)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.03) * arc(a)
        heel[i] += 0.7 * pulse(a, 0, 0.2, 0.5, 0.9)
      }
    }

    // Everything that touches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      var delay: Float = 4
      switch b.move {
      case .headbutt, .aerialAce, .doubleEdge, .fakeOut: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash: delay = 8
      case .falseSwipe, .strength: delay = 5
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 7, delay + 18))
      let home = phase(h, delay + 9, 35)
      let settle = pulse(h, 30, 34, 35, 38)
      let jar = pulse(h, delay, delay + 1.5, delay + 2.5, delay + 8)
      let creeping = pulse(t, 78, 96, 144, 164) * before
      // Hands up like a cat burglar while the feet are working.
      arm[1].pull(.creep, 0.9 * creeping)
      face.x -= 0.06 * creeping
      if wait > 0.5, h < 0, t > 30 { look = t < 76 ? .pleased : t < 146 ? .sly : .glare }
      if t >= 76 { gaze = -1 }

      switch b.move {
      case .tackle, .quickAttack, .doubleEdge, .outrage, .rapidSpin, .flail, .rollout, .facade, .bodySlam, .stomp:
        // Creeps right up, folds down as if it had dropped off, and comes
        // out of it shoulder first with the ring streaming behind.
        let quick = b.move == .quickAttack
        let walk = quick ? phase(t, 40, 88) : phase(t, 84, 148)
        let coil = smooth(t, quick ? 80 : 140, quick ? 104 : 182) * before
        crouch(0.6 * pulse(t, 6, 24, quick ? 30 : 60, quick ? 46 : 88) * before)
        sneak(to: V(0, 0, 0.92), walk)
        crouch(1.35 * coil)
        arm[0].pull(.tuck, max(coil, strike))
        arm[1].pull(.drawn, max(coil, strike))
        hips.y += 0.22 * coil
        ribs += V(0.10, 0.46, 0) * coil
        face += V(0.10, -0.40, 0.10) * coil
        for i in 0..<2 { ear[i] += SIMD2(0.55, 0.05) * max(coil, strike) }
        leap(to: V(0, 0, 1.36), drive, height: 0.13)
        hips.y += 0.34 * strike
        ribs += V(0.20, 0.72, 0.10) * strike
        face += V(0.10, -0.52, 0.12) * strike
        shift += V(0, -0.045, 0.10) * strike
        lean.x += 0.10 * pulse(h, 0, delay, delay + 2, delay + 9)
        crouch(0.6 * jar)
        fluff += 0.8 * jar
        if h >= 0, h < delay + 5 { look = .wince }
      case .headbutt, .bite, .astonish, .peck:
        // All that skull. It bows to them, sights along the nose, and the
        // bow becomes the blow.
        let walk = phase(t, 84, 150)
        let greet = pulse(t, 10, 36, 52, 80) * before
        let draw = smooth(t, 130, 176) * before
        arm[1].pull(.bow, greet)
        ribs.x += 0.30 * greet
        face.x += 0.26 * greet
        shift.y -= 0.030 * greet
        sneak(to: V(0, 0, 1.12), walk)
        crouch(0.6 * draw)
        arm[0].pull(.tuck, 0.9 * max(draw, strike))
        arm[1].pull(.drawn, max(draw, strike))
        ribs.x -= 0.46 * draw
        face.x -= 0.52 * draw
        for i in 0..<2 { ear[i] += SIMD2(0.60, 0) * max(draw, strike) }
        sneak(to: V(0, 0, 1.40), drive, lift: 0.05, first: 0)
        ribs.x += 0.48 * strike
        face.x += 0.66 * strike
        shift += V(0, -0.050, 0.12) * strike
        fluff += 0.9 * jar
        if h >= 0, h < delay + 6 { look = .shut }
      case .lowKick, .doubleKick:
        // Watches the ring. You watch the ring. Nobody is watching its foot.
        let walk = phase(t, 84, 146)
        let draw = smooth(t, 140, 176) * before
        sneak(to: V(0, 0, 1.08), walk)
        arm[0].pull(.lasso, 0.8 * max(draw, strike))
        swing.x += 0.40 * sin((t - 130) * 0.13) * draw
        foot[0] += V(0.04, 0.13, -0.26) * draw
        heel[0] += 0.60 * draw
        shift += V(-0.10, -0.03, 0) * draw
        hips += V(0.12, 0.26, 0.08) * draw
        track.z += 0.18 * drive * (1 - home)
        let kick = snap * (1 - smooth(h, delay + 5, delay + 14))
        foot[0] += V(-0.10, b.move == .lowKick ? 0.10 : 0.22, 0.36) * kick
        heel[0] -= 0.75 * kick
        shift += V(-0.10, -0.02, -0.03) * kick
        hips += V(-0.24, -0.34, 0.06) * kick
        ribs += V(-0.30, 0.20, 0.04) * kick
        arm[1].pull(.flung, kick)
        if h >= 0, h < delay + 14 { look = .sly }
      case .strength, .vitalThrow, .counter, .bide, .armThrust, .fakeOut:
        // Both palms. The shove goes in before the hands arrive.
        let walk = phase(t, 84, 150)
        let draw = smooth(t, 138, 178) * before
        crouch(0.5 * pulse(t, 8, 40, 70, 92) * before)
        sneak(to: V(0, 0, 1.08), walk)
        arms(.drawn, draw)
        crouch(0.8 * draw)
        ribs.x -= 0.10 * draw
        sneak(to: V(0, 0, 1.34), drive, lift: 0.05, first: 0)
        arms(.push, strike)
        ribs.x += 0.20 * strike
        shift += V(0, -0.050, 0.10) * strike
        face.x -= 0.12 * strike
        lean.x += 0.05 * strike
      case .focusPunch, .rockSmash, .brickBreak, .skyUppercut, .shadowPunch, .karateChop:
        // Holds the ring up for you to look at. The other fist is the trick.
        let walk = phase(t, 84, 148)
        let over = b.move == .rockSmash || b.move == .brickBreak || b.move == .karateChop
        let uppercut = b.move == .skyUppercut
        let show = smooth(t, 14, 50) * before
        let load = smooth(t, 132, 176) * before
        arm[0].pull(.offer, 0.9 * show * (1 - load))
        swing.x += 0.55 * sin((t - 20) * (2 * .pi / 52)) * show * (1 - load)
        gaze = sin((t - 20) * (2 * .pi / 52))
        sneak(to: V(0, 0, 1.06), walk)
        arm[1].pull(over ? .hammer : .fist, load)
        arm[0].pull(.offer, load)
        hips.y -= 0.20 * load
        ribs += V(over ? -0.16 : 0.06, -0.62, 0) * load
        face.y += 0.42 * load
        crouch(0.7 * load)
        if uppercut { crouch(0.8 * load) }
        sneak(to: V(0, 0, 1.34), drive, lift: 0.05, first: 1)
        arm[1].pull(.jab, strike)
        if over { arm[1].upper.y -= 0.10 * strike; arm[1].fore.y -= 0.40 * strike }
        if uppercut { arm[1].upper.y += 0.55 * strike; arm[1].fore.y += 1.2 * strike }
        arm[0].pull(.tuck, strike)
        hips.y += 0.38 * strike
        ribs += V(uppercut ? -0.16 : over ? 0.34 : 0.16, 0.86, 0) * strike
        face += V(0, -0.56, 0) * strike
        shift += V(0, uppercut ? 0.01 : -0.050, 0.10) * strike
        heel[1] += 0.45 * strike
      default:
        // Pound, and anything with an edge: the ring itself. Two turns
        // beside the ear, the second quicker, a hush, and it is cast like a line.
        let walk = phase(t, 78, 150)
        let raise = smooth(t, 18, 56) * before
        let whirl = 4 * .pi * smooth(t, 34, 182) * phase(t, 34, 182)
        arm[0].pull(.cocked, raise)
        ribs += V(-0.04, 0.44, 0) * raise
        hips.y += 0.12 * raise
        face += V(0.03, -0.30, 0.05) * raise
        crouch(0.4 * pulse(t, 4, 18, 24, 48) * before)
        sneak(to: V(0, 0, 0.96), walk)
        crouch(0.7 * smooth(t, 150, 180) * before)
        // The hand makes the small circle that keeps the large one going.
        arm[0].fore += V(0.05 * cos(whirl), 0, -0.13 * sin(whirl)) * raise
        if h < 0 {
          swing.y -= whirl * wait
        } else {
          swing.y -= (whirl - 4 * .pi) * (1 - snap) - 0.50 * .pi * snap * (1 - smooth(h, delay + 2, delay + 14))
        }
        held = max(held, 0.85 * max(raise * smooth(t, 34, 60), strike))
        sneak(to: V(0, 0, b.move == .falseSwipe ? 1.10 : 1.20), drive, lift: 0.05, first: 0)
        arm[0].pull(.lashed, strike)
        arm[1].pull(.drawn, 0.8 * max(raise, strike))
        hips.y -= 0.30 * strike
        ribs += V(0.22, -0.66, 0) * strike
        face += V(0.05, 0.42, 0) * strike
        shift += V(0, -0.050, 0.10) * strike
        heel[1] += 0.40 * strike
        fluff += 0.4 * jar
      }
      if h >= delay + 12, h < 36 { look = .pleased }
      sneak(to: .zero, home, lift: 0.09, first: 0)
      crouch(0.4 * settle)
      // Nobody there. Two blinks at the ring, as if that were to blame.
      let abort = b.missed ? phase(b.age, 99, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        sneak(to: .zero, abort, first: 0)
        let puzzled = pulse(abort, 0, 0.16, 0.55, 0.9)
        face += V(0.22, 0.24, 0.16) * puzzled
        arm[0].pull(.present, puzzled)
        look = abort < 0.5 ? .wide : .heavy
      }
    }

    // Faint Attack. The stage takes the body into its shadow and out behind.
    mutating func ambush(_ b: BattleBeat) {
      let t = b.age, h = b.missed ? -1 : b.impact - 5
      let live = 1 - smooth(h, -5, -2)
      let creepy = pulse(t, 4, 22, 46, 64) * live
      let step = sin((t - 8) * 0.17) * pulse(t, 8, 16, 42, 52) * live
      foot[0].y += 0.10 * max(0, step)
      foot[1].y += 0.10 * max(0, -step)
      heel[0] += 0.5 * max(0, step)
      heel[1] += 0.5 * max(0, -step)
      arm[1].pull(.creep, creepy)
      face += V(-0.05, 0.40, 0.18) * creepy
      let sink = pulse(t, 48, 70, 236, 256) * live
      arms(.wide, sink)
      let hit = pulse(h, -2, 0, 9, 24)
      arm[0].pull(.cocked, pulse(h, -5, -3, -2, 0))
      arm[0].pull(.lashed, hit)
      swing.y += 1.4 * hit
      ribs += V(0.22, -0.66, 0) * hit
      face += V(0, 0.45, 0) * hit
      crouch(0.7 * hit)
      look = h > 2 ? .pleased : creepy > 0.4 ? .pleased : .glare
      let back = arc(phase(h, 20, 30))
      for i in 0..<2 { foot[i].y += 0.04 * back }
    }

    // Lets the ring fall. When it stops dead, so does the ground.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, 4))
      for (i, at) in [Float(34), 66, 98].enumerated() {
        let k = i % 2
        let side: Float = k == 0 ? 1 : -1
        let power = (0.65 + 0.18 * Float(i)) * ready * w
        let lift = pulse(t, at - 24, at - 9, at - 6, at) * power
        let slam = pulse(t, at - 2, at + 1, at + 4, at + 20) * power
        foot[k] += V(0, 0.22, 0.05) * lift
        heel[k] += 0.35 * lift
        shift += V(-0.10 * side * lift, 0.012 * lift - 0.070 * slam, 0)
        hips.z += 0.10 * side * lift
        ribs.z += 0.06 * side * lift
        arms(.wide, 0.8 * lift)
        ribs.x += 0.20 * slam
        face.x += 0.14 * slam
        fluff += 0.6 * slam
      }
      let hold = smooth(t, 108, 130) * ready * w
      arm[0].pull(.lasso, hold)
      arm[1].pull(.push, 0.8 * hold)
      crouch(0.7 * hold)
      let jump = arc(phase(h, -1, 4)) * w, land = pulse(h, 3, 6, 14, 31) * w
      for i in 0..<2 { foot[i].y += 0.13 * jump; heel[i] += 0.4 * jump }
      track.y += 0.13 * jump
      crouch(1.1 * land)
      arms(.knee, land)
      ribs.x += 0.20 * land
      look = h >= 0 && h < 14 ? .wince : hold > 0.3 ? .trance : .glare
      fluff += land
    }

    // Weather and anything else that has to be called down. The ring goes
    // round overhead on the end of its cord until the sky goes round too.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration - 57 : 194
      let load = pulse(a, 6, 30, 40, 66) * w
      let raise = pulse(a, 38, 76, end - 14, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      crouch(0.8 * load)
      arm[0].pull(.lasso, raise)
      arm[1].pull(.wide, raise)
      // Gathers way for a turn, then keeps an even time.
      let run = max(0, a - 48)
      let at = 0.150 * run * run / (run + 26)
      swing += circle(1.86 * raise, at) * smooth(raise, 0, 0.5)
      held = max(held, smooth(raise, 0.1, 0.6))
      arm[0].fore += V(0.10 * cos(at + 2.2), 0, 0.10 * sin(at + 2.2)) * raise
      hips += V(0, 0.05 * cos(at), 0.03 * sin(at)) * raise
      ribs += V(-0.22, 0.05 * cos(at), 0.03 * sin(at)) * raise
      face += V(-0.40, 0.04 * cos(at), 0) * raise
      for i in 0..<2 { heel[i] += 0.22 * raise; ear[i] += SIMD2(0.18, 0.12) * raise }
      arm[0].pull(.lashed, drop)
      arm[1].pull(.push, drop)
      swing.y += 1.1 * drop
      ribs.x += 0.22 * drop
      crouch(0.7 * drop)
      if raise > 0.4 { look = .trance } else if drop > 0.3 { look = .glare }
    }

    // Psychic, Confusion, Future Sight. Two fingers to the temple, and the
    // ring stops obeying the ground.
    mutating func mesmer(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let gone = 1 - smooth(h, 0, 5)
      let think = pulse(a, 14, 50, 214, 250) * w * gone
      let rise = pulse(a, 44, 100, 214, 250) * w * gone
      let hit = pulse(h, 0, 4, 12, 30)
      arm[1].pull(.temple, think)
      arm[0].pull(.offer, think)
      arm[0].upper.y -= 0.10 * think
      // Up past level, pointing at them, drawing a slow ring in the air.
      let at = max(0, a - 60) * 0.085
      swing += SIMD2(0.36 * cos(at), 1.42 + 0.30 * sin(at)) * rise
      spin += at * 0.8 * rise
      held = max(held, rise, hit)
      ribs += V(0.06, 0.04 * sin(at), 0) * think
      face += V(0.12, 0.08, -0.12) * think
      shift.y -= 0.020 * think
      // A tremor in the free fingers as the pressure climbs.
      arm[1].point += 0.06 * sin(a * 0.9) * rise
      fluff += 0.45 * rise
      for i in 0..<2 { ear[i] += SIMD2(0.30, 0.18) * rise }
      arm[0].pull(.push, hit)
      arm[1].pull(.push, hit)
      swing.y += 1.65 * hit
      ribs.x += 0.20 * hit
      shift += V(0, -0.035, 0.06) * hit
      fluff += hit
      if think > 0.25 { look = rise > 0.3 ? .trance : .shut }
      if hit > 0.15 { look = .trance }
    }

    // Hypnosis. The whole act: everything else goes still so that one thing
    // can move, and the body leans away from every swing to feed it.
    mutating func hypnotize(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let on = pulse(a, 8, 38, 164, 200) * w
      let deep = pulse(a, 34, 72, 150, 168) * w
      let beat = max(0, a - 30) * (2 * .pi / 58)
      let wave = sin(beat)
      arm[0].pull(.offer, on)
      arm[1].pull(.weave, on)
      swing.x += 0.82 * wave * deep
      held = max(held, 0.7 * deep)
      hips += V(0, 0, -0.045 * wave) * deep
      ribs += V(0.10, 0.05 * wave, 0.055 * wave) * deep
      shift.x -= 0.024 * wave * deep
      face += V(-0.04, 0.10 * sin(beat - 0.4), -0.08 * sin(beat - 0.6)) * deep
      shift.z += 0.045 * on
      // The other hand strokes the air down, finger by finger.
      let stroke = sin(beat * 0.5)
      arm[1].fore += V(0.24 * stroke, -0.18 * cos(beat * 0.5), 0) * deep
      arm[1].curl += 0.30 + 0.30 * sin(beat - 1.2) * deep
      arm[1].point += 0.25 * max(0, sin(beat - 0.4)) * deep
      for i in 0..<2 { ear[i] += SIMD2(0.22, 0.16) * deep }
      look = deep > 0.35 ? .trance : on > 0.4 ? .sly : look
      // One turn round the finger and the ring is still. Sweet dreams.
      let flourish = smooth(a, 160, 188) * w
      swing.x += 2 * .pi * (a < 194 ? flourish : 0)
      if a > 168, a < 200 { look = .pleased }
      face.z += 0.12 * pulse(a, 168, 180, 190, 206) * w
    }

    // Nerves: stares, noises and smells.
    mutating func unsettle(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let out = max(b.force * w, 0)
      switch b.move {
      case .growl, .screech, .roar, .supersonic, .howl, .healBell:
        let inhale = pulse(a, 14, 56, 62, 76) * w
        arms(.drawn, 0.7 * inhale)
        ribs.x -= 0.24 * inhale
        face.x -= 0.28 * inhale
        breath += 1.4 * inhale
        crouch(0.5 * out)
        arm[0].pull(.tuck, out)
        arm[1].pull(.weave, out)
        ribs.x += 0.16 * out
        // Hummed down the nose. It buzzes to the tips of the ears.
        let buzz = sin(a * 1.05) * out
        face += V(-0.08 + 0.018 * buzz, 0, 0) * out
        sniff += 0.45 * buzz
        for i in 0..<2 { ear[i] += SIMD2(0.35 + 0.10 * buzz, 0.30) * out }
        fluff += (0.7 + 0.25 * buzz) * out
        look = inhale > 0.3 ? .shut : out > 0.2 ? .wince : look
      case .yawn:
        // Not acting.
        let open = pulse(a, 24, 88, 118, 168) * w
        arm[1].pull(.wide, 0.9 * open)
        arm[1].fore += V(-0.5, 0.45, 0) * open
        arm[0].fore.y -= 0.25 * open
        ribs += V(-0.26, 0, 0.08) * open
        face += V(-0.46, 0, -0.16) * open
        shift.y += 0.022 * open
        for i in 0..<2 { heel[i] += 0.25 * open; ear[i] += SIMD2(0.50, 0.30) * open }
        breath += 1.5 * open
        let after = pulse(a, 140, 170, 186, 210) * w
        face.x += 0.30 * after
        look = open > 0.25 ? .wince : after > 0.2 ? .heavy : look
      default:
        // Leans in until the nose is all there is, head over on one side.
        let lean = pulse(a, 18, 58, b.statusDuration - 58, b.statusDuration - 28) * w
        crouch(0.5 * lean)
        ribs += V(0.20, 0, 0.05) * lean
        shift.z += 0.07 * lean
        face += V(-0.16, 0.05, 0.38) * lean
        arm[0].pull(.offer, 0.8 * lean)
        arm[1].pull(.beckon, lean)
        for at in [Float(78), 98, 118] {
          arm[1].point += 1.0 * pulse(a, at, at + 7, at + 9, at + 18) * lean
          arm[1].curl += 0.9 * lean / 3
        }
        look = out > 0.2 ? (b.move == .attract ? .pleased : b.move == .confuseRay || b.move == .thunderWave ? .trance : .glare) : look
        gaze = -1
      }
    }

    // Holds itself.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute, .block, .refresh:
        // The ring held up dead still between them, one palm behind it.
        let lock = pulse(a, 10, 38, end - 54, end - 22) * w
        let ring = pulse(a, 34, 40, 44, 62) * w
        crouch(0.6 * lock)
        arm[0].pull(.offer, lock)
        arm[0].upper += V(-0.20, 0.16, 0) * lock
        arm[1].pull(.ward, lock)
        ribs.x -= 0.04 * lock
        face += V(0.12, 0, 0) * lock
        held = max(held, lock)
        // It turns on its cord like a tossed coin and slows.
        spin += 14 * (1 - exp(-max(0, a - 36) * 0.022)) * lock
        fluff += 0.9 * ring + 0.35 * lock
        for i in 0..<2 { ear[i] += SIMD2(0.24, 0) * lock }
        look = lock > 0.35 ? (a < 70 ? .trance : .glare) : look
      case .swordsDance, .dragonDance, .bulkUp, .focusEnergy, .mudSport:
        // Vaudeville. A step to each side, the ring twirled on the outside
        // hand's beat, ears flat.
        let on = pulse(a, 10, 26, end - 54, end - 24) * w
        for k in 0..<6 {
          let at = 28 + 21 * Float(k)
          let i = k % 2, s: Float = i == 0 ? 1 : -1
          let go = pulse(a, at - 7, at, at + 12, at + 19) * on
          foot[i] += V(0.10 * s, 0.10, 0.04) * go
          heel[i] -= 0.45 * go
          shift += V(-0.05 * s, -0.02 * pulse(a, at, at + 3, at + 5, at + 10), 0) * go
          hips.z += 0.08 * s * go
          ribs += V(-0.05, 0.16 * s, -0.10 * s) * go
          face += V(-0.06, -0.10 * s, 0.14 * s) * go
          arm[1 - i].pull(i == 0 ? .wide : .lasso, 0.8 * go)
        }
        swing.y -= 6 * .pi * phase(a, 26, 152) * (a < 153 ? on : 0)
        held = max(held, on)
        look = .pleased
      default:
        // Meditate, Calm Mind, Amnesia, Recover. Folds up in the air with
        // its hands on its knees, and the ring goes round it by itself.
        let sit = pulse(a, 18, 66, end - 78, end - 30) * w
        let bob = sin(max(0, a - 50) * 0.062) * sit
        crouch(0.8 * pulse(a, 2, 16, 20, 36) * w + 0.7 * pulse(a, end - 40, end - 30, end - 26, end - 8) * w)
        track.y += (0.30 + 0.022 * bob) * sit
        knee += 2.4 * sit
        foot[0] += V(-0.17, 0.50 + 0.022 * bob, 0.17) * sit
        foot[1] += V(0.17, 0.46 + 0.022 * bob, 0.21) * sit
        for i in 0..<2 { heel[i] += 0.35 * sit }
        hips.x -= 0.05 * sit
        hips.y -= 0.10 * sit
        ribs += V(-0.13 - 0.02 * bob, -0.12, 0) * sit
        face += V(0.02, -0.06, 0) * sit
        arm[0].pull(.present, sit)
        arm[1].pull(.knee, sit)
        swing += circle(1.05 * sit, max(0, a - 40) * 0.10) * sit
        held = max(held, sit)
        for i in 0..<2 { ear[i] += SIMD2(0.10, 0.22) * sit }
        fluff += 0.35 * sit
        look = sit > 0.3 ? (b.move == .amnesia ? .wide : .shut) : look
        if a > end - 66, a < end - 44 { look = .trance }
      }
    }

    // Anything sent down the lane.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      let on = b.status ? min(1, max(0, b.force)) : pulse(a, 66, 94, 196, 250) * (b.impact < 0 ? 1 : 0)
      let out = max(on * w * (1 - 0.7 * load), shot)
      switch b.move {
      case .absorb, .megaDrain, .gigaDrain:
        // Eats it through the nose, like a dream.
        let pull = b.move == .absorb ? b.force * w : out
        let gulp = b.move == .absorb ? b.restore * w : smooth(b.impact, 2, 10) * (1 - smooth(b.impact, 14, 30))
        crouch(0.5 * load)
        arm[1].pull(.push, pull * (1 - gulp))
        arm[0].pull(.offer, 0.8 * pull)
        ribs.x += 0.18 * pull
        face.x -= 0.16 * pull
        sniff += (0.5 + 0.5 * sin(a * 0.42)) * pull
        arm[1].pull(.drawn, gulp)
        ribs.x -= 0.36 * gulp
        face.x -= 0.34 * gulp
        breath += 1.7 * gulp
        fluff += 0.8 * gulp
        look = gulp > 0.3 ? .pleased : pull > 0.25 ? .trance : look
      default:
        // Rolls it up between the palms, then both go forward together.
        crouch(0.8 * load)
        arm[0].pull(.tuck, load)
        arm[1].pull(.drawn, load)
        hips.y += 0.12 * load
        ribs += V(0.05, -0.30, 0) * load
        face.y += 0.22 * load
        arm[1].pull(.push, out)
        arm[0].pull(.tuck, 0.8 * out)
        hips.y += 0.16 * out
        ribs += V(0.12, 0.46, 0) * out
        face += V(0.02, -0.34, 0) * out
        shift += V(0, -0.045, 0.05) * out
        heel[1] += 0.25 * out
        let strain = sin(a * 0.83) * out
        arm[1].fore.y += 0.012 * strain
        arm[1].curl += 0.10 * strain
        lean.x -= 0.035 * shot
        fluff += 0.6 * out
        for i in 0..<2 { ear[i] += SIMD2(0.42, 0.05) * out }
        look = out > 0.2 ? .glare : load > 0.3 ? .sly : look
      }
    }

    // Sleeps on its feet with the ring still in its hand, and it is good at it.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let drift = pulse(b.age, 10, 30, 40, 60) * w
      let sleep = pulse(b.age, 40, 84, end - 66, end - 40) * w
      let slow = sin((b.age - 46) * 0.062)
      swing.x += 0.5 * sin(b.age * 0.10) * drift
      gaze = sin(b.age * 0.10)
      arm[0].pull(.limp, 0.55 * sleep)
      arm[0].point += 0.2 * sleep
      arm[1].pull(.limp, sleep)
      shift.y -= 0.050 * sleep
      ribs += V(0.26 - 0.035 * slow, 0, 0.05) * sleep
      face += V(0.52 - 0.03 * slow, 0.05, 0.18) * sleep
      breath += (0.5 + 0.9 * slow) * sleep
      for i in 0..<2 { ear[i] += SIMD2(0.40 + 0.04 * slow, 0.36) * sleep }
      let nod = pulse(b.age, 116, 134, 136, 146) * w
      lean.x += 0.07 * nod
      face.x -= 0.20 * pulse(b.age, 136, 142, 144, 160) * w
      look = sleep > 0.7 ? .shut : sleep > 0.15 || drift > 0.6 ? .heavy : look
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Sways out from under it like something on a string.
        let out = phase(b.age, 47, 84), back = phase(b.age, 97, 140)
        let slip = pulse(b.age, 47, 76, 100, 134)
        track = moved
        track.y = 0
        let s: Float = moved.x < 0 ? -1 : 1
        for i in 0..<2 {
          let lead = (i == 0) == (s > 0)
          let u = lead ? phase(out, 0, 0.60) : phase(out, 0.36, 1)
          let v = lead ? phase(back, 0.36, 1) : phase(back, 0, 0.60)
          foot[i] = V(s * 0.50, 0, 0) * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.12 * (arc(u) + arc(v))
          heel[i] += 0.5 * (arc(u) + arc(v))
        }
        hips.z -= 0.12 * s * (arc(out) - arc(back))
        ribs += V(-0.18, 0.12, -0.26 * s) * slip
        face += V(-0.10, -0.24, -0.16 * s) * slip
        arm[1].pull(.wide, 0.8 * slip)
        shift.y -= 0.045 * slip
        look = b.age > 44 && b.age < 82 ? .wide : b.age >= 82 && b.age < 132 ? .pleased : look
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow, .aerialAce: delay = 6
      case .bite, .thunderShock, .peck, .leafBlade: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .falseSwipe, .dragonClaw, .faintAttack: delay = 5
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 2.5, 6, 16) * ease
      // Holds the ring up between them, and looks round it.
      arm[1].pull(.ward, 0.55 * brace)
      ribs.x -= 0.05 * brace
      face += V(0.02, 0.05, 0.10) * brace
      crouch(0.35 * brace)
      if brace > 0.4 { look = .sly; gaze = -1 }
      arms(.ward, 0.75 * press)
      ribs.x -= 0.12 * press
      face += V(0.20, 0.25, 0) * press
      fluff += 0.4 * press
      for i in 0..<2 { ear[i] += SIMD2(0.45, 0.15) * max(press, blow) }
      if press > 0.25 { look = .wince }
      // Top-heavy: the head is knocked back first and arrives home last.
      ribs += V(-0.34, 0.34, 0.05) * blow
      hips.x -= 0.10 * blow
      face += V(-0.42, 0.36, 0.20) * pulse(t, 1, 4, 8, 20) * ease
      face += V(0.24, -0.10, -0.10) * pulse(t, 14, 20, 21, 31) * ease
      shift += V(0, -0.045, -0.05) * blow
      arm[0].pull(.flung, 0.8 * blow)
      arm[0].curl += 0.9 * blow
      arm[1].pull(.flung, blow)
      let after = pulse(t, 10, 15, 18, 30) * ease
      arm[1].fore += V(-0.4, -0.5, 0.4) * after
      arm[0].fore += V(0, -0.35, 0.1) * after
      breath -= 0.9 * blow
      fluff += 1.2 * pulse(t, 0, 3, 6, 20) * ease
      if t >= 0, t < 17 { look = .wince } else if t >= 17, h < 36 { look = .heavy }
      track = moved
      track.y = 0
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Stagger back to those
        // prints, stand on them, then walk home one foot at a time.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side) * 0.8
        let step = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        track = mark * (smooth(out, 0, 1) - smooth(home, 0, 1))
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.30 : 0, i == 0 ? 1 : 0.66)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.060 * arc(u) + 0.075 * arc(v)) * step
          heel[i] += (0.35 * arc(v) - 0.25 * arc(u)) * step
        }
        // Only a real throw takes it off the ground.
        let air = max(0, lift - 0.24) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.015 * arc(out) * step + air
        for i in 0..<2 { foot[i].y += air }
      }
      if b.knockout { faint(t) }
    }

    // Out like a light. The eyes go, then the knees, and it sits down hard
    // with its feet out in front, folds over its own stomach, and the hand
    // with the ring in it is the last thing to come to rest.
    mutating func faint(_ t: Float) {
      let daze = pulse(t, 7, 13, 17, 24)
      ribs.z += 0.09 * daze
      face += V(-0.10, 0, -0.24) * daze
      let u = phase(t, 15, 29)
      let down = u * u * (1.6 - 0.6 * u)
      let bounce = arc(phase(t, 29, 36)) + 0.25 * arc(phase(t, 36, 41))
      let done = smooth(t, 12, 27)
      shift.y += (-0.405 - shift.y) * down + 0.030 * bounce
      shift.z -= 0.155 * down
      hips += (V(-0.20, 0.10, 0.02) - hips) * done
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        let k = phase(t, 17 + 2 * Float(i), 29 + 2 * Float(i))
        foot[i] += V(0.05 * s, 0.05 * arc(k), 0.20) * smooth(k, 0, 1)
        heel[i] -= 0.90 * smooth(k, 0.2, 1) - 0.14 * bounce
      }
      knee += 0.55 * down
      // Bends back with the drop, then the head's own weight takes it over.
      let fold = smooth(t, 27, 44)
      ribs += (V(-0.10, 0.06, 0.02) - ribs) * done
      ribs += V(0.52, 0.06, 0.10) * fold - V(0.06, 0, 0) * bounce
      face += (V(-0.22, 0.05, 0.04) - face) * done
      face += V(1.02, 0.04, 0.22) * fold
      arms(.limp, done)
      let drop = Arm(upper: V(0.70, -0.58, 0.32), fore: V(0.46, -0.12, 0.85), palm: V(0, -1, 0.2), wrist: 0.1, curl: 0.45, point: 0.4, thumb: 0.5)
      arm[0].pull(drop, smooth(t, 24, 38))
      arm[1].pull(drop, smooth(t, 24, 40))
      arm[0].upper.y += 0.55 * arc(phase(t, 16, 32))
      arm[1].upper.y += 0.70 * arc(phase(t, 16, 34))
      fluff = 1.0 * pulse(t, 24, 30, 34, 52)
      for i in 0..<2 { ear[i] = SIMD2(0.30, 0.34) * done - SIMD2(0.5, 0.1) * pulse(t, 27, 30, 32, 42) }
      breath -= 0.6 * fold
      held = 0
      look = t < 5 ? .wince : t < 10 ? .wide : t < 17 ? .heavy : .shut
    }

    // Beside a beaten opponent it wishes them good night. For the trainer it
    // does the one with the hat, without the hat.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let on = pulse(t, 3, 12, 66, 82) * w
        // Up on its toes, round goes the ring, and a turn underneath it.
        let run = max(0, t - 6)
        arm[0].pull(.lasso, on)
        arm[1].pull(.wide, on)
        swing += circle(1.86 * on, run * 0.225)
        held = max(held, on)
        for k in 0..<4 {
          let at = 12 + 13 * Float(k)
          let i = k % 2, s: Float = i == 0 ? 1 : -1
          let go = pulse(t, at - 6, at, at + 7, at + 13) * w
          foot[i] += V(0.11 * s, 0.13, 0.08) * go
          heel[i] -= 0.55 * go
          heel[1 - i] += 0.30 * go
          shift.x -= 0.055 * s * go
          hips.z += 0.09 * s * go
          ribs += V(-0.04, 0.10 * s, -0.12 * s) * go
          face.z += 0.18 * s * go
          shift.y -= 0.030 * pulse(t, at + 8, at + 11, at + 12, at + 17) * w
          fluff += 0.5 * go
        }
        ribs.x -= 0.12 * on
        face.x -= 0.18 * on
        // Snatched out of the air, and a bow.
        let bow = pulse(t, 66, 76, 90, 104) * w
        arm[1].pull(.bow, bow)
        ribs.x += 0.34 * bow
        face.x += 0.22 * bow
        shift.y -= 0.030 * bow
        for i in 0..<2 { ear[i] += SIMD2(0.10, 0.24) * on }
        if t > 4, t < 98 { look = .pleased }
      } else {
        let hush = pulse(t, 8, 22, 46, 58) * w
        // One finger along the nose.
        arm[1].pull(.temple, hush)
        arm[1].fore += V(-0.35, -0.20, 0.42) * hush
        face += V(0.08, -0.10, 0.20) * hush
        ribs.x += 0.05 * hush
        swing.x += 0.34 * sin((t - 8) * 0.12) * hush
        let wave = pulse(t, 48, 58, 78, 90) * w
        arm[1].pull(.beckon, wave)
        arm[1].curl += 0.5 * (0.5 + 0.5 * sin((t - 50) * 0.42)) * wave
        arm[1].point += 0.5 * (0.5 + 0.5 * sin((t - 53) * 0.42)) * wave
        if w > 0.5, t > 6, t < 88 { look = .pleased }
      }
    }

    // Comes down asleep, lands awake.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let air = 1 - smooth(t, -14, 0)
      arm[0].pull(.wide, 0.9 * air)
      arm[0].curl += 0.8 * air
      arm[1].pull(.flung, air)
      for i in 0..<2 { heel[i] += 0.55 * air; ear[i] -= SIMD2(0.45, 0) * air }
      let land = pulse(t, -2, 3, 6, 24)
      crouch(1.25 * land)
      arm[1].pull(.knee, 0.8 * land)
      face.x += 0.22 * land
      fluff += 1.2 * pulse(t, -3, 2, 6, 28)
      // Checks the ring is still on the end, then remembers you.
      let see = pulse(t, settle + 12, settle + 24, settle + 40, settle + 56)
      arm[0].fore += V(-0.20, 0.30, -0.25) * see
      face += V(0.14, 0.26, 0.06) * see
      if t < 6 { look = .shut } else if t < settle + 12 { look = .heavy } else if see > 0.2 { gaze = 1; look = .sly }
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The cord,
  // ruff and ears are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
    var cast = false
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
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 84, 104)
    var fadeLift: Float = 0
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
        fadeLift = smooth(b.impact, 31, 44)
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Two planted feet allow the hips a
    // quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.40 * tanh(root.yaw * motion / 0.40)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
          out.stance.arms(.wide, smooth(b.age, 16, 44) * weight)
        } else if b.move == .faintAttack && !b.missed {
          out.submerged = true
          out.stance.ambush(b)
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .earthquake || b.move == .magnitude {
          out.yaw = 0
          out.stance.quake(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.stance.track = moved
          for i in 0..<2 { out.stance.foot[i] = moved * (i == 0 ? 0.7 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .thunder, .shockWave, .blizzard, .sheerCold, .rockSlide,
            .twister, .surf, .muddyWater, .waterSpout, .cosmicPower:
            out.stance.summon(b, weight)
          case .psychic, .confusion, .futureSight:
            out.stance.mesmer(b, weight)
          case .hypnosis:
            out.stance.hypnotize(b, weight)
          case .howl, .healBell:
            out.stance.unsettle(b, weight)
          case _ where b.targetsSelf:
            out.stance.gatherSelf(b, weight)
          case _ where b.status:
            out.stance.unsettle(b, weight)
          default:
            out.stance.project(b, weight)
          }
        } else {
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 30
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 10 : 14) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot also turns and hops the root. Match it to undo it.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    return out
  }

  // Joints as skin97 lays them out. The right limbs follow fifteen later.
  private static let ear = 10, limb = 12, leg = 21, far = 15, link = 40, ring = 45, eyes = 46

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 57, joints[7].name == "Head", joints[13].name == "LArm", joints[36].name == "RThigh",
      joints[45].name == "Ring", joints[56].name == "Wince"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    if now.cast {
      // A shove carries the leading foot. Step it along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      let v = (now.stance.foot[0] - before.stance.foot[0]) * V(1, 0, 1)
      now.stance.foot[0].y += 0.05 * smooth(length(v), 0.002, 0.016)
    }
    // Where a damped weight on a cord would be: the hand's own past, each
    // moment counted by how much of it is still in the swing. The short
    // memory is the top of the cord, the long one the ring.
    let hand = reach(joints, now.stance)
    var slow = hand * Self.memory[0].0, quick = hand * Self.memory[0].1
    for k in 1..<Self.memory.count {
      let past = k == 1 ? late : sample(event, hero: hero, lag: 4 * Float(k))
      let p = reach(joints, past.stance)
      slow += p * Self.memory[k].0
      quick += p * Self.memory[k].1
    }
    let frame: M
    if now.submerged {
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, slow - hand, quick - hand, near, frame)
  }

  // Impulse response of the ring and of the first link, every fourth frame.
  private static let memory: [(Float, Float)] = {
    func ring(_ t: Float, _ speed: Float, _ loss: Float) -> Float {
      let own = speed * sqrt(1 - loss * loss)
      return exp(-loss * speed * t) * sin(own * t)
    }
    var list = [(Float, Float)]()
    for k in 0..<17 {
      let t = Float(4 * k), fade = 1 - smooth(t, 44, 68)
      list.append((ring(t, 0.095, 0.42) * fade, ring(t, 0.21, 0.70) * fade))
    }
    // The present is where a link that has not yet noticed still is.
    list[0].1 = 0.05
    let a = list.reduce(0) { $0 + $1.0 }, b = list.reduce(0) { $0 + $1.1 }
    return list.map { ($0.0 / a, $0.1 / b) }
  }()

  // Rough place of the cord hand in the lane. Only its differences matter.
  private static func reach(_ j: [RescueJoint], _ p: Stance) -> V {
    let a = p.arm[0]
    let ribs = turn(p.ribs)
    let shoulder = j[limb + 1].pivot - j[3].pivot
    let arm = normalize(a.upper) * 0.352 + normalize(a.fore) * 0.62
    return p.track + p.shift + j[3].pivot + ribs.act(V(abs(shoulder.x), shoulder.y, shoulder.z) + arm)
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

  // Circle of intersection of the two reach spheres, on the pole's side.
  private static func hinge(_ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    let along = (u * u - v * v + d * d) / (2 * d)
    let radius = sqrt(max(0, u * u - along * along))
    return a + line * along + radial / max(0.0001, length(radial)) * radius
  }

  // Frame of a limb from its direction and the way the palm faces.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(x.y, -x.x, 0.01) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (x, y, cross(x, y))))
  }

  private static func nearer(_ q: Q) -> Q { q.real < 0 ? Q(vector: -q.vector) : q }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ slow: V, _ quick: V, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, old = late.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let head = turn(p.face * angles)
    let none = Q(angle: 0, axis: up)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    func swell(_ i: Int, _ s: V) {
      let c = j[i].pivot
      m[i] = m[i] * transform(none, .zero, c) * M(diagonal: SIMD4(s, 1)) * transform(none, c, .zero)
    }

    // Loose parts answer the air they move through and the jolts under them.
    let v = (p.track + p.shift - old.track - old.shift) / 4
    let fall = max(-0.8, min(1.2, -v.y * 15))
    let rush = max(-0.8, min(0.8, v.z * 11))
    let twist = max(-0.7, min(0.7, (old.ribs.y - p.ribs.y) * near))
    let nod = max(-0.6, min(0.6, old.face.x - p.face.x))
    let roll = max(-0.5, min(0.5, (old.face.z - p.face.z) * near))
    let shake = max(-0.6, min(0.6, (old.face.y - p.face.y) * near))

    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.50))
    attach(2, simd_slerp(hips, ribs, 0.50) * Q(angle: 0.10 * fall, axis: right))
    attach(3, ribs)
    let breath = max(-1.2, min(1.9, p.breath))
    swell(2, V(1 + 0.022 * breath, 1, 1 + 0.050 * breath))
    m[2].columns.3 += SIMD4(ribs.act(V(0, 0.004, 0.007) * breath - V(0, 0.012 * fall, 0)), 0)
    // The ruff lifts off the chest in front and flares behind.
    let fluff = max(-0.4, min(1.8, p.fluff)) + 0.10 * breath
    attach(4, ribs * turn(V(-0.10 * fluff - 0.22 * fall - 0.16 * rush, 0.22 * twist, 0)))
    attach(5, ribs * turn(V(0.10 * fluff + 0.24 * fall - 0.20 * rush, 0.22 * twist, 0)))
    let bloom = 1 + 0.050 * max(0, fluff) + 0.05 * max(0, fall)
    swell(4, V(bloom, 1, bloom))
    swell(5, V(bloom, 1, bloom))
    attach(6, simd_slerp(ribs, head, 0.45))
    attach(7, head)
    // A nose that long has opinions of its own.
    let wag = turn(V(-0.10 * p.sniff + 0.18 * nod, 0.16 * shake, 0))
    attach(8, head * wag)
    attach(9, head * wag * turn(V(-0.16 * p.sniff + 0.26 * nod - 0.05 * fall, 0.24 * shake, 0)))
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? ear : ear + far
      let e = p.ear[i], g = old.ear[i]
      let back = -e.x + 0.45 * nod - 0.30 * max(0, fall) - 0.25 * max(0, rush)
      let base = head * Q(angle: -s * e.y + 0.3 * roll, axis: forward) * Q(angle: back, axis: right)
      attach(k, base)
      attach(k + 1, base * turn(V(0.6 * (e.x - g.x) + 0.30 * nod - 0.10 * e.x, 0.2 * shake, -s * 0.12 * e.y + 0.4 * roll)))
    }

    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched shins.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    var feet = [(ankle: V, stand: Q, toes: Q)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? leg : leg + far
      let base = j[k + 2].pivot
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      let print = V(base.x + s * 0.012, 0, base.z + (i == 0 ? 0.050 : -0.040))
      let height = max(0, p.foot[i].y)
      let level = Q(angle: 0.16 * s - now.yaw * (1 - smooth(height, 0, 0.1)), axis: up)
      let pitch = max(-1.3, min(1.1, p.heel[i]))
      let stand = level * Q(angle: pitch, axis: right)
      // Up on the ball of the foot, or back on the heel.
      let pad = V(0, -base.y, pitch > 0 ? 122 * grid : -56 * grid)
      let ground = yaw.act(print + excursion * V(near, 0, 1))
      let ankle = ground + level.act(pad * V(1, 0, 1)) - stand.act(pad) + up * height
      let bend = pitch > 0 ? pitch * (1 - 0.75 * smooth(height, 0.01, 0.10)) : 0.15 * pitch
      let toes = stand * Q(angle: -bend, axis: right)
      let socket = point(m[0], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(base - j[k + 1].pivot) - 0.002
      var goal = ankle
      let away = (goal - socket - center) * V(1, 0, 1)
      if length(away) > total * 0.94 { goal -= away * (1 - total * 0.94 / length(away)) }
      let run = length((goal - socket - center) * V(1, 0, 1))
      let cap = goal.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((goal, stand, toes))
    }

    // Arms, in the chest frame. The forearm trails the shoulder by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? limb : limb + far
      let side = V(s, 1, 1)
      var a = p.arm[i]
      let before = old.arm[i]
      a.fore += (before.fore - a.fore) * 0.28
      a.palm += (before.palm - a.palm) * 0.25
      a.fore.y += 0.18 * fall
      let restUpper = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restFore = normalize(j[k + 3].pivot - j[k + 2].pivot)
      let upper = normalize(a.upper * side)
      let fore = normalize(a.fore * side)
      let palm = a.palm * side
      attach(k, ribs * simd_slerp(none, Q(from: restUpper, to: upper), 0.24))
      let plain = Q(from: restUpper, to: upper)
      let roll = grip(fore, palm) * grip(restFore, V(0, -1, 0)).inverse
      let bend = Q(from: normalize(plain.act(restFore)), to: fore) * plain
      // Carry some of the forearm's roll into the upper arm.
      let share = simd_slerp(none, nearer(bend.inverse * roll), 0.42)
      attach(k + 1, ribs * plain * share)
      attach(k + 2, ribs * nearer(simd_slerp(bend * share, roll, 0.55)))
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - fore, normalize(palm)) * 0.7))
      let wrist = ribs * roll * Q(angle: -s * (a.wrist - lag), axis: forward)
      attach(k + 3, wrist)
      func flex(_ x: Float) -> Q { Q(angle: -s * x, axis: forward) }
      attach(k + 4, wrist * Q(angle: s * a.thumb, axis: up) * Q(angle: 0.30 * a.thumb, axis: right))
      attach(k + 5, wrist * flex(a.point))
      attach(k + 6, wrist * flex(a.point * 1.9))
      attach(k + 7, wrist * flex(a.curl))
      attach(k + 8, wrist * flex(a.curl * 1.95))
    }

    // Legs. Knees over the toes, or out to the sides for the lotus.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? leg : leg + far
      let hip = point(m[0], j[k].pivot)
      let target = feet[i].ankle - center
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.05, min(thigh + shin - 0.001, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let knee = hinge(hip, end, thigh, shin, hips.act(V(s * (0.16 + p.knee), 0, 1)))
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(feet[i].stand, j[k + 2].pivot, target)
      attach(k + 3, feet[i].toes)
    }

    // One look is out on the face. The rest are folded to nothing.
    let shown: [Int]
    switch p.look {
    case .sly:
      // Each eye's own copy, so a glance to one side is a glance for both.
      let g = p.gaze * near
      shown = [g > 0.30 ? 2 : 0, g < -0.30 ? 3 : 1]
    case .heavy: shown = [4]
    case .shut: shown = [5]
    case .glare: shown = [6]
    case .wide: shown = [7]
    case .trance: shown = [8]
    case .pleased: shown = [9]
    case .wince: shown = [10]
    }
    let parked = V(0, 185, 160) / 768
    var folded = M(diagonal: SIMD4(0, 0, 0, 1))
    folded.columns.3 = SIMD4(point(m[7], j[eyes].pivot), 1)
    for k in 0..<11 {
      if shown.contains(k) {
        attach(eyes + k, head)
        if k > 1 { m[eyes + k] = m[eyes + k] * transform(none, .zero, parked) }
      } else {
        m[eyes + k] = folded
      }
    }

    // Tip the finished figure on the edge of its soles.
    var base = frame
    if length_squared(p.lean) > 0 {
      let print = (p.foot[0] + p.foot[1]) * 0.5 - p.track
      let edge = V(
        near * print.x + (p.lean.z * near < 0 ? 0.28 : -0.28) * smooth(abs(p.lean.z), 0, 0.02), max(0, p.track.y),
        print.z + (p.lean.x < 0 ? -0.12 : 0.26) * smooth(abs(p.lean.x), 0, 0.02))
      base = frame * transform(turn(p.lean * angles), edge, edge)
    }
    base = base * transform(none, .zero, center)
    for i in 0..<link { m[i] = base * m[i] }
    for i in eyes..<j.count { m[i] = base * m[i] }

    // The cord hangs in the room, not from the body: from wherever the pad
    // of the index finger has got to, straight down unless swung or willed.
    let tip = near > 0 ? limb + 6 : limb + 6 + far
    let pad = j[tip].pivot + V(near * 52, -30, 0) * grid
    var top = point(m[tip], pad)
    let room = simd_quatf(simd_float3x3(columns: (
      V(frame.columns.0.x, frame.columns.0.y, frame.columns.0.z),
      V(frame.columns.1.x, frame.columns.1.y, frame.columns.1.z),
      V(frame.columns.2.x, frame.columns.2.y, frame.columns.2.z))))
    let swung = Q(angle: near * p.swing.x, axis: forward) * Q(angle: -p.swing.y, axis: right)
    let down = swung.act(V(0, -1, 0))
    let free = 1 - max(0, min(1, p.held))
    let piece = length(j[link + 1].pivot - j[link].pivot)
    let floor = -point(frame, .zero).y
    for k in 0..<6 {
      let u = Float(k) / 5
      // The top feels the hand first, the ring last.
      let drag = (quick + (slow - quick) * u) * V(near, 1, 1) * free
      let hang = normalize(down * cord + drag)
      let facing = Q(angle: near * (0.35 + p.spin) * (0.3 + 0.7 * u), axis: up)
      var q = Q(from: down, to: hang) * swung * facing
      // Never through the floor: the end lies down on it.
      let low = top.y + floor + room.act(hang).y * (k == 5 ? 104 * grid : piece)
      if low < 0.012 {
        let long = k == 5 ? 104 * grid : piece
        let sink = max(-1, min(0.95, (0.012 - top.y - floor) / long))
        let level = V(hang.x, 0, hang.z)
        let side = length(level) > 0.05 ? normalize(level) : V(near * 0.3, 0, 0.954)
        let laid = normalize(side * sqrt(max(0.02, 1 - sink * sink)) + up * sink)
        q = Q(from: down, to: laid) * swung * facing
      }
      let at = link + k
      m[at] = transform(room * q, j[at].pivot, top)
      if k < 5 { top = point(m[at], j[at + 1].pivot) }
    }
    return m
  }
}
