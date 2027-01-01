import simd

// Regular #37, Emerald species 37, on the 60 joint bind from skin37. All
// choreography is in attack-lane coordinates (+X camera side, +Z opponent)
// and mirrored for the player's side. Vulpix is a small, vain fox. It hunts
// with a stiff-legged pounce, stokes its fire through six tails that open one
// after another, and folds up under them to sleep.
enum VulpixRig {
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

  // Cells of Eye1, by row.
  private enum Look: Int { case content, glare, narrow, delight, shut, worry, wince }

  private struct Stance {
    // Body travel from the mark, and the prints it leaves behind. Near
    // front, far front, near rear, far rear. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var heading: Float = 0
    var shift = V(0, -0.009, 0)
    // World pitch, bank and turn of each mass, not deltas from a parent.
    var hips = V.zero
    var ribs = V.zero
    var throat = V(0.05, 0, 0)
    var face = V(-0.02, 0.07, 0)
    var gape: Float = 0
    // Nil leaves the game's own blink and scowl alone.
    var look: Look?
    var pin: Float = 0
    var listen: Float = 0
    var fall: Float = 0
    // Tails: 1 is the open fan of the bind. Lift is towards the zenith,
    // sway towards the camera, hook rolls the ends in. The wave is a
    // separate lift for each of the six, counted from the camera side.
    var fan: Float = 0.62
    var lift: Float = -0.10
    var sway: Float = 0
    var hook: Float = 0.03
    var wave = Array(repeating: Float(0), count: 6)

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 607)
      let breath = sin(Float(tick) * 0.061)
      let exhale = sin(Float(tick) * 0.061 - 0.9)
      let rest = 0.4 + 0.6 * quiet
      // One ear, then the other, then the head goes over to have a look.
      let hear = pulse(t, 48, 62, 96, 122) * quiet
      let tilt = pulse(t, 66, 78, 100, 116) * quiet
      // Vanity. Lift the near paw, wet it twice, flick the curls back.
      let groom = pulse(t, 168, 200, 262, 288) * quiet
      let lick = (pulse(t, 203, 210, 212, 221) + pulse(t, 223, 230, 232, 241)
        + pulse(t, 243, 250, 252, 260)) * quiet
      let toss = pulse(t, 276, 288, 291, 312) * quiet
      let settle = pulse(t, 290, 306, 308, 326) * quiet
      // The fan opens tail by tail, holds for a beat and closes again.
      let show = pulse(t, 306, 340, 402, 446) * quiet
      // Two dainty steps on the spot from too much heat in the belly.
      let prance = pulse(t, 470, 482, 536, 552) * quiet
      let beat = sin((t - 474) * 0.31) * prance

      shift += V(-0.034 * groom, 0.007 * breath * rest - 0.012 * groom, 0.014 * hear - 0.02 * groom)
      shift.y += 0.010 * show - 0.018 * settle + 0.008 * abs(beat)
      shift.x += 0.022 * beat
      hips += V(0.02 * groom, -0.05 * groom, 0.035 * beat)
      ribs += V(-0.02 * breath * rest - 0.04 * show, 0.06 * hear, 0.05 * groom - 0.03 * beat)
      throat += V(0.03 * exhale * rest - 0.10 * hear + 0.22 * groom - 0.10 * show, 0.10 * hear, 0)
      face += V(0.018 * exhale * rest, 0, 0)
      face += V(-0.06, 0.34, 0) * hear + V(0.02, 0, 0.27) * tilt
      face += V(0.36, 0.10, 0.13) * groom + V(-0.13, 0, 0.04) * lick
      face += V(-0.34, -0.20, -0.20) * toss + V(-0.12, 0.10, 0.05) * show
      face.z += 0.05 * beat
      listen = quiet * (pulse(t, 34, 41, 44, 60) - pulse(t, 44, 52, 57, 72))
      listen -= 0.8 * quiet * pulse(t, 420, 426, 428, 446)
      pin = 0.35 * groom - 0.12 * hear + 0.5 * toss
      if groom > 0.6 { look = .shut }
      if show > 0.72 || prance > 0.7 { look = .delight }
      gape = 0.20 * pulse(t, 492, 500, 512, 522) * quiet

      paw[0] = V(-0.030, 0.150 + 0.022 * lick, 0.075 - 0.018 * lick) * groom
      paw[0].y += 0.05 * max(0, beat)
      paw[1].y += 0.05 * max(0, -beat)
      paw[3].y += 0.025 * max(0, beat)
      paw[2].y += 0.025 * max(0, -beat)

      fan += rest * 0.035 * exhale + 0.44 * show - 0.16 * groom + 0.10 * prance
      lift += rest * 0.030 * breath + 0.13 * show - 0.09 * groom
      sway += quiet * (0.09 * sin(Float(tick) * 0.027) - 0.16 * hear) + 0.24 * beat
      hook += 0.05 * show
      for k in 0..<6 {
        let d = Float(k) * 7
        let open = pulse(t, 306 + d, 322 + d, 326 + d, 350 + d)
        let shut = pulse(t, 402 + d, 416 + d, 420 + d, 440 + d)
        // Between displays only one or two ends stir at any time.
        let stir = max(0, sin(Float(tick) * 0.037 - Float(k) * 1.9)) * 0.06
        wave[k] = quiet * (0.27 * open - 0.12 * shut + stir)
      }
    }

    mutating func coil(_ w: Float) {
      shift += V(-0.010, -0.062, -0.060) * w
      hips += V(-0.10, 0.06, 0) * w
      ribs += V(0.13, -0.08, -0.04) * w
      throat.x += 0.10 * w
      face.x -= 0.16 * w
      pin += 0.35 * w
      lift += 0.16 * w
      fan -= 0.22 * w
    }

    // Each foot has its own departure and landing. A wait at the far end
    // leaves four stationary prints, and a new bound can start from any
    // intermediate sample of the previous one.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      let blend = smooth(u, 0, 1)
      track += (end - track) * blend
      track.y += height * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = (fore ? 0.03 : 0.15) + lead * (fore ? -0.03 : 0.025)
        let a = phase(u, delay, delay + 0.82)
        let swing = arc(a)
        let extent: Float = fore ? 0.12 : -0.095
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + (fore ? 0.095 : 0.06) * abs(stride)) * swing
        paw[i].z += (extent * stride + 0.03 * lead) * swing
      }
      let rock = sin(2 * .pi * u) * min(1, abs(stride)) * (stride < 0 ? -1 : 1)
      hips.x -= 0.20 * rock
      ribs.x -= 0.17 * rock
      throat.x -= 0.08 * rock
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let rush = b.move == .quickAttack
      let ram = b.move == .headbutt || b.move == .facade || b.move == .rockSmash
      let scamper = b.move == .tackle && b.side < 0
      let delay: Float = b.move == .facade ? 7 : b.move == .rockSmash ? 8 : ram ? 6 : 4
      let snap = smooth(h, 0, delay)
      let before = wait * (1 - snap)
      let drive = phase(h, 0, delay)
      let release: Float = ram ? delay + 4 : 8
      let home: Float = 28
      let spring = phase(h, release, home)
      let land = pulse(h, home - 4, home + 1, home + 2, 37)

      let start: Float = ram ? 26 : rush ? 84 : scamper ? 87 : 102
      let end: Float = ram ? 68 : rush ? 131 : scamper ? 193 : 176
      let hold = smooth(t, start, end) * before
      // Rump up, elbows down, and the whole back end shimmies.
      let stalk = pulse(t, 5, start * 0.55, start - 4, start + 12) * before
      let shimmy = sin(b.age * 0.52) * pulse(t, start * 0.5, start * 0.7, start - 8, start + 2) * before
      coil(0.75 * stalk)
      shift.y -= 0.03 * stalk
      hips += V(0.20 * stalk, 0.13 * shimmy, 0.06 * shimmy)
      sway -= 0.30 * shimmy
      if scamper {
        bound(to: V(0.16, 0, 0.55), phase(t, 87, 138), height: 0.13, stride: 1.1)
        bound(to: V(-0.02, 0, 1.0), phase(t, 139, 193), height: 0.15, stride: 1.15)
      } else if rush {
        // A streak with one sideways kink in the middle of it.
        bound(to: V(0.30, 0, 0.52), phase(t, 84, 107), height: 0.07, stride: 1.1)
        bound(to: V(0, 0, 1.08), phase(t, 107, 131), height: 0.08, stride: 1.2)
        ribs.y -= 0.35 * pulse(t, 96, 106, 109, 122) * before
        face.y -= 0.20 * pulse(t, 96, 106, 109, 122) * before
      } else {
        bound(to: V(0, 0, ram ? 0.30 : 0.92), phase(t, start, end), height: ram ? 0.08 : 0.30, stride: 1)
      }
      // The answer can take a while. Hold low, tail ends flicking.
      let tense = hold * (0.5 + 0.5 * sin(t * 0.13))
      coil(0.55 * hold)
      sway += 0.12 * sin(b.age * 0.21) * hold
      hook += 0.05 * tense
      look = hold > 0.4 ? .glare : look

      // The opponent's Tackle clock holds contact back five frames.
      let shove = scamper && !b.missed ? phase(b.contact ?? 0, 0, 5) : drive
      let pounce = !ram && !rush
      bound(to: V(0.03, 0, ram ? 1.30 : 1.43), shove, height: pounce ? 0.26 : 0.07, stride: 0.6)
      let smash = (scamper ? shove : snap) * (1 - smooth(h, delay + 2, delay + 10))
      if pounce {
        // Mousing dive. The back arches over and the brow comes down first.
        let dive = arc(shove)
        hips.x += 0.34 * dive
        ribs.x += 0.42 * smash
        throat.x += 0.30 * smash
        face.x += 0.26 * smash
        lift += 0.5 * dive
      } else {
        ribs += V(0.12, -0.22, -0.16) * smash
        throat.x += (ram ? 0.42 : 0.22) * smash
        face += V(ram ? 0.50 : 0.16, ram ? 0 : -0.30, 0.15) * smash
      }
      shift.z += 0.05 * smash
      pin += 0.6 * hold + 1.0 * smash
      if smash > 0.3 { look = .wince }

      bound(to: .zero, spring, height: 0.27, stride: -0.8)
      let recoil = arc(spring)
      throat.x -= 0.16 * recoil
      fan += 0.45 * recoil
      lift += 0.25 * recoil
      coil(0.9 * land)
      // Shake the curls straight after the landing.
      if h > home { face.z += 0.16 * sin((h - home) * 1.4) * (1 - smooth(h, home, 37)) }
      // Come home even when there is no damage event.
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.12, stride: -0.6)
        face.y += 0.36 * arc(abort)
        if abort > 0.1 { look = b.missed ? .worry : look }
      }
    }

    // Fire. The tails open in order as the heat climbs through them, the
    // throat takes it, and every surge of flame shoves the body back.
    mutating func blaze(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let live = w * (1 - smooth(h, 14, 27))
      if b.move == .ember {
        // Three little coals, spat one by one off the tip of the nose.
        let draw = pulse(a, 6, 34, 42, 55) * live
        coil(0.6 * draw)
        face.x -= 0.24 * draw
        stoke(a, 8, 5, 46, 0.30 * live)
        fan += 0.42 * pulse(a, 10, 40, 70, 96) * live
        var spit: Float = 0
        for i in 0..<3 {
          let s = 55 + Float(i) * 5
          spit += pulse(a, s, s + 2, s + 2, s + 6)
        }
        let reach = pulse(a, 50, 58, 74, 100) * live
        shift += V(0, -0.01, 0.055) * reach + V(0, 0.008, -0.02) * spit * live
        ribs.x += 0.08 * reach
        throat.x += 0.20 * reach - 0.05 * spit * live
        face.x += 0.02 * reach - 0.12 * spit * live
        gape += (0.16 * reach + 0.16 * min(1, spit)) * live
        pin += 0.5 * reach
        let proud = pulse(h, 6, 12, 18, 30) * w
        throat.x -= 0.15 * proud
        lift += 0.12 * proud
        return
      }
      if b.move == .fireSpin {
        // Wind away, whirl the tails round in a ring, then breathe into it.
        let wind = pulse(a, 3, 34, 40, 58) * live
        let whirl = pulse(a, 38, 58, 150, 200) * live
        let round = (a - 38) * 0.17
        coil(0.7 * wind)
        hips.y -= 0.22 * wind
        ribs.y += 0.26 * wind
        face.y += 0.38 * wind
        sway += 0.70 * wind + 0.44 * cos(round) * whirl
        lift += 0.10 * whirl + 0.26 * sin(round) * whirl
        fan += 0.30 * whirl
        hips += V(0.03 * sin(round), 0.08 * cos(round), 0.05 * cos(round)) * whirl
        ribs.y -= 0.06 * cos(round - 0.6) * whirl
        shift += V(0.014 * cos(round), -0.02, 0.05) * whirl
        throat += V(0.16, 0, 0) * whirl
        face += V(-0.04 + 0.05 * sin(round), 0.10 * cos(round - 0.8), 0.10 * sin(round - 0.8)) * whirl
        gape += 0.40 * whirl
        pin += 0.6 * whirl
        return
      }
      let grand = b.move != .flamethrower
      let fill = pulse(a, 16, 44, 50, 62) * live
      let flow = smooth(a, 50, 62) * (1 - smooth(a, 222, 260)) * live
      let surge = (pulse(a, 51, 64, 66, 88) + 0.74 * pulse(a, 90, 109, 113, 136)
        + pulse(a, 143, 158, 164, 187)) * live
      let blast = pulse(h, 0, 4, 8, 20) * w
      let shiver = sin(a * 1.9) * flow
      stoke(a, 12, 6, 60, (grand ? 0.38 : 0.30) * live)
      coil(0.3 * pulse(a, 3, 20, 26, 44) * live)
      shift += V(0, 0.022, -0.035) * fill + V(0, -0.035, 0.045) * flow
      shift += V(0, -0.008, -0.034) * surge + V(0, -0.02, -0.05) * blast
      hips.x += -0.06 * fill + 0.03 * flow
      ribs += V(-0.20, 0, 0) * fill + V(0.09, 0, 0) * flow + V(-0.05, 0, 0) * surge
      throat.x += -0.26 * fill + 0.20 * flow - 0.05 * surge
      face.x += -0.24 * fill - 0.05 * flow - 0.06 * surge
      face.z += 0.012 * shiver
      gape += 0.40 * flow + 0.13 * surge + 0.16 * blast + 0.015 * shiver
      pin += 0.35 * fill + 0.75 * flow + 0.3 * surge
      fan += 0.46 * max(fill, flow) + 0.12 * surge
      lift += 0.08 * fill + 0.06 * surge
      // Paws dig in one after the other as the recoil builds.
      paw[0].z -= 0.035 * smooth(a, 64, 74) * flow
      paw[1].z -= 0.030 * smooth(a, 108, 118) * flow
      if fill > 0.5 { look = .shut }
      if grand && blast > 0.3 { look = .wince }
    }

    // Light the tails in order from the camera side.
    mutating func stoke(_ a: Float, _ start: Float, _ step: Float, _ hold: Float, _ w: Float) {
      for k in 0..<6 {
        let s = start + Float(k) * step
        wave[k] += w * (pulse(a, s, s + 9, s + 12, s + 26) + 0.45 * pulse(a, s, s + 14, s + hold, s + hold + 50))
      }
    }

    // Growl, Roar, Howl and the stares. Too small to be frightening, so it
    // stamps and yaps, hair on end, a yap for each ring of sound.
    mutating func yap(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let name = b.move.rawValue
      if b.move == .howl {
        let sit = pulse(a, 12, 48, 176, 218) * w
        let call = pulse(a, 62, 88, 156, 184) * w
        let swell = pulse(a, 96, 118, 124, 150) * w
        self.sit(sit, a, 14, 180)
        throat.x -= 0.34 * call + 0.04 * swell
        face.x -= 0.50 * call + 0.09 * swell
        face.z += 0.10 * swell
        gape += 0.24 * call + 0.14 * swell + 0.015 * sin(a * 0.43) * call
        pin += 0.9 * call
        lift += 0.16 * call
        stoke(a, 66, 6, 60, 0.20 * w)
        if call > 0.35 { look = .shut }
        return
      }
      let stare = b.move == .leer || name == "scary face"
      let brace = pulse(a, 8, 36, 168, 206) * w
      coil(0.55 * brace)
      ribs.x -= 0.10 * brace
      fan += 0.50 * brace
      lift += 0.06 * brace
      pin += 0.45 * brace
      if stare {
        shift.z += 0.05 * brace
        throat.x += 0.22 * brace
        face += V(-0.10, 0, 0.16 * sin((a - 40) * 0.05)) * brace
        sway += 0.35 * sin(a * 0.12) * brace
        if brace > 0.4 { look = .glare }
        return
      }
      for i in 0..<3 {
        let s = 58 + Float(i) * 24
        let bark = pulse(a, s, s + 4, s + 9, s + 17) * w
        let hop = arc(phase(a, s - 5, s + 6)) * w
        let stamp = i == 1 ? 1 : 0
        shift += V(0, 0.022, -0.02) * hop + V(0, -0.028, 0.055) * bark
        paw[stamp].y += 0.085 * hop
        paw[stamp].z += 0.05 * hop
        ribs.x -= 0.12 * hop - 0.05 * bark
        throat.x -= 0.10 * hop - 0.12 * bark
        face += V(-0.20, (i == 1 ? -0.08 : 0.08), i == 1 ? 0.09 : -0.09) * bark
        gape += (b.move == .roar ? 0.50 : 0.36) * bark
        lift += 0.22 * bark
        hook -= 0.03 * bark
        for k in 0..<6 { wave[k] += 0.10 * pulse(a, s + Float(k), s + 5 + Float(k), s + 7 + Float(k), s + 18 + Float(k)) * w }
      }
    }

    // Confuse Ray and Hypnosis. The tails draw the figure and the eyes
    // follow it. The rest of the body is not allowed to move at all.
    mutating func beguile(_ b: BattleBeat, _ w: Float) {
      let a = b.age * (215 / b.statusDuration)
      let scoop = pulse(a, 5, 34, 44, 62) * w
      let send = pulse(a, 58, 70, 76, 100) * w
      let charm = pulse(a, 78, 104, 150, 188) * w
      let round = (a - 70) * 0.115
      coil(0.55 * scoop)
      face += V(0.16, 0.30, 0.10) * scoop + V(-0.24, -0.12, -0.05) * send
      shift += V(0, 0.012, 0.05) * send
      paw[0] += V(0, 0.10, 0.09) * (pulse(a, 48, 62, 68, 84) * w)
      fan += 0.44 * max(scoop, max(send, charm))
      sway += 0.50 * scoop - 0.35 * send + 0.42 * sin(round) * charm
      lift += 0.12 * cos(round) * charm
      face += V(0.07 * cos(round), 0.17 * sin(round), 0.13 * sin(round - 0.5)) * charm
      for k in 0..<6 { wave[k] += 0.16 * sin(round * 2 - Float(k) * 0.9) * charm }
      if charm + send > 0.4 { look = .narrow }
      if scoop > 0.5 { look = .shut }
    }

    // Sunny Day, Protect, Safeguard and the rest. Sit up tall and open the
    // whole fan behind the head like a screen.
    mutating func bask(_ b: BattleBeat, _ w: Float) {
      let end = b.status ? b.statusDuration : 214
      let a = b.age * (215 / end)
      let sit = pulse(a, 10, 44, 164, 204) * w
      let glow = pulse(a, 48, 82, 146, 180) * w
      self.sit(sit, a, 12, 168)
      throat.x -= 0.10 * glow
      face.x -= 0.16 * glow + 0.02 * sin(a * 0.08) * glow
      fan += 0.52 * glow
      lift += 0.20 * glow
      hook += 0.03 * sin(a * 0.10) * glow
      stoke(a, 40, 8, 60, 0.26 * w)
      if glow > 0.35 { look = .shut }
    }

    // Haunches down between the hocks with the forelegs straight.
    mutating func sit(_ w: Float, _ a: Float, _ down: Float, _ rise: Float) {
      shift += V(0, -0.125, -0.02) * w
      hips += V(-0.50, 0, 0) * w
      ribs += V(-0.44, 0, 0) * w
      throat.x -= 0.10 * w
      face.x -= 0.02 * w
      lift += 0.30 * w
      hook += 0.02 * w
      for i in 2..<4 {
        let late = Float(i - 2) * 6
        paw[i].z += 0.115 * w
        paw[i].y += 0.045 * (arc(phase(a, down + late, down + 24 + late)) + arc(phase(a, rise + late, rise + 24 + late)))
      }
    }

    mutating func dig(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let first = pulse(a, 2, 9, 11, 17) * w, second = pulse(a, 11, 18, 20, 26) * w
      let third = pulse(a, 20, 27, 29, 36) * w
      let scrape = first + second + third
      shift += V(0, -0.06, 0.02) * scrape
      hips.x += 0.12 * scrape
      ribs.x += 0.20 * scrape
      throat.x += 0.24 * scrape
      paw[0] += V(0, 0.07, 0.11) * (arc(phase(a, 2, 11)) + arc(phase(a, 20, 29))) * w - V(0, 0, 0.09) * second
      paw[1] += V(0, 0.07, 0.11) * arc(phase(a, 11, 20)) * w - V(0, 0, 0.09) * (first + third)
      pin += 0.7 * w
      fan -= 0.4 * smooth(a, 20, 40) * w
      gape += 0.30 * pulse(b.impact, 0, 3, 9, 20)
    }

    // Walk the ground flat, lie down, and pull the tails over as a quilt.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let lie = pulse(b.age, 24, 66, end - 58, end - 14) * w
      let wrap = pulse(b.age, 46, 92, end - 70, end - 24) * w
      let snore = sin(b.age * 0.07) * lie
      let knead = pulse(b.age, 4, 10, 26, 34) * w
      paw[0].y += 0.05 * max(0, sin(b.age * 0.6)) * knead
      paw[1].y += 0.05 * max(0, -sin(b.age * 0.6)) * knead
      face += V(0.22, 0.2, 0) * knead
      shift += V(0, -0.265 + 0.007 * snore, -0.01) * lie
      hips += V(0.02, 0.10, 0.05) * lie
      ribs += V(0.04 - 0.02 * snore, 0.18, 0) * lie
      throat += V(0.62, 0.45, 0) * lie
      face += V(0.18 - 0.02 * snore, 0.62, 0.16) * lie
      pin += 0.35 * lie
      fall = max(fall, 0.85 * lie)
      gape = 0
      if lie > 0.3 { look = .shut }
      fan -= 0.12 * wrap
      lift -= 0.16 * wrap - 0.02 * snore
      sway += 1.85 * wrap
      hook -= 0.02 * wrap
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Skip sideways off the outside pair, tails flung the other way.
        let slip = pulse(b.age, 49, 85, 96, 138)
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        track.y = 0.15 * (arc(hop) + arc(back))
        for i in 0..<4 {
          let late = Float(i) * 0.05
          let u = phase(hop, late, late + 0.8), v = phase(back, late, late + 0.8)
          // The full dodge is 0.52 tiles across the lane.
          let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.19 * (arc(u) + arc(v))
        }
        ribs += V(0.04, 0.12, -0.12) * slip
        face += V(-0.08, -0.30, 0.10) * slip
        sway += 0.55 * slip
        fan += 0.35 * slip
        if slip > 0.8 { look = .delight }
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow: delay = 6
      case .bite, .thunderShock, .peck: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 32, 101) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 13) * ease
      let toss = pulse(t, 2, 8, 9, 19) * ease
      let shake = pulse(t, 14, 18, 24, 31) * ease * (b.knockout ? 0 : 1)
      shift += V(0.01, -0.035, -0.035) * brace + V(-0.03, -0.035, -0.035) * blow
      shift.y -= 0.035 * press + 0.03 * shake
      hips += V(-0.05, 0.06, 0) * brace + V(0.10, 0.20, -0.08) * blow
      ribs += V(0.09, -0.07, 0) * brace + V(-0.22, -0.22, 0.15) * blow + V(-0.06, 0.08, -0.05) * press
      throat += V(0.08, 0, 0) * brace + V(-0.30, 0.22, 0) * toss
      face += V(-0.02, 0.05, 0) * brace + V(-0.20, 0.40, 0.32) * toss + V(0.14, -0.14, 0.13) * press
      face += V(0.10, 0.10 * sin(t * 0.8), 0.24 * sin(t * 1.25)) * shake
      gape += 0.34 * blow + 0.10 * press
      pin += 0.40 * brace + 1.0 * max(blow, toss) + 0.7 * press
      fan += 0.16 * brace - 0.42 * blow + 0.5 * toss - 0.2 * press
      self.lift += 0.06 * brace - 0.30 * blow + 0.35 * toss - 0.18 * press
      sway += -0.12 * brace - 0.5 * toss + 0.3 * sin(t * 0.7) * shake
      if h >= 0 && max(blow, toss) > 0.12 { look = .wince } else if press > 0.35 { look = .worry }
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skitter back to those
        // prints, hold them, then step home in diagonal pairs.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        for i in 0..<4 {
          let fore = i < 2
          let first = i == 0 || i == 3
          let u = phase(out, fore ? 0 : 0.18, fore ? 0.8 : 1)
          let v = phase(home, first ? 0 : 0.34, first ? 0.66 : 1)
          paw[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = ((fore ? 0.14 : 0.075) * arc(u) + 0.06 * arc(v)) * hop
        }
        // A throw really takes all four paws off the ground.
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.05 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Forelegs fold, the chin follows, the rump tips over last. Then the
    // fan wilts one tail at a time, from the camera side.
    mutating func faint(_ t: Float) {
      let knees = smooth(t, 5, 15)
      let rump = smooth(t, 9, 22)
      let chin = smooth(t, 7, 19) + 0.10 * pulse(t, 17, 21, 21, 27)
      fall = 0.45 * knees + 0.55 * rump
      shift += (V(0.03 * rump, -0.12 * knees - 0.145 * rump, 0.02) - shift) * knees
      hips += (V(0.22 * (knees - rump), 0.10, -0.26 * rump) - hips) * knees
      ribs += (V(0.24 * (knees - rump) + 0.03, 0.02, -0.16 * rump) - ribs) * knees
      throat += (V(0.72, 0.16, -0.08) - throat) * min(1, chin)
      face += (V(0.16, 0.34, -0.30) - face) * min(1, chin)
      gape += (0.02 + 0.14 * pulse(t, 14, 18, 19, 26) - gape) * knees
      if t > 12 { look = .shut }
      pin += (1.35 - pin) * knees
      listen = 0
      fan += (0.72 - fan) * knees
      sway += (0.12 - sway) * knees
      hook += (-0.06 - hook) * knees
      self.lift += (0.05 - self.lift) * knees
      for k in 0..<6 {
        let s = 9 + Float(k) * 2.2
        wave[k] += (-1.05 + 0.14 * pulse(t, s + 8, s + 11, s + 11, s + 16) - wave[k]) * smooth(t, s, s + 11)
      }
    }

    // After a knockout, sit and open the fan. When the trainer wins, a
    // pronk and a twirl of the tails first.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let u = phase(t, 13, 39)
        let air = arc(u) * w
        coil(pulse(t, 0, 9, 10, 17) * w)
        track.y += 0.36 * air
        // Stiff legs and an arched back, all four off together.
        for i in 0..<4 {
          paw[i].y += (0.36 + (i < 2 ? 0.05 : 0.03)) * air
          paw[i].z += (i < 2 ? 0.05 : -0.05) * air
        }
        let rise = pulse(t, 11, 21, 28, 41) * w
        hips.x -= 0.10 * rise
        ribs.x -= 0.20 * rise
        throat.x -= 0.12 * rise
        face += V(-0.16, 0.10, 0.14) * rise
        gape += 0.42 * rise
        fan += 0.56 * rise
        lift += 0.30 * rise
        coil(0.8 * pulse(t, 35, 40, 41, 50) * w)
      }
      let s: Float = jump ? 44 : 4
      let sat = pulse(t, s, s + 18, jump ? 200 : 46, jump ? 230 : 62) * w
      sit(sat, t, s, jump ? 200 : 44)
      let display = smooth(t, s + 8, s + 26) * sat
      fan += 0.52 * display
      lift += 0.10 * display
      for k in 0..<6 {
        let d = s + 6 + Float(k) * 3.5
        wave[k] += 0.34 * pulse(t, d, d + 8, d + 10, d + 22) * w
      }
      throat.x -= 0.06 * display
      face += V(-0.12, 0.20, 0.16) * display
      let yip = pulse(t, s + 20, s + 24, s + 27, s + 34) * w
      gape += 0.34 * yip
      face.x -= 0.10 * yip
      if w > 0.5 && t > (jump ? 9 : s + 8) && (jump || sat > 0.5) { look = .delight }
      listen += 0.5 * yip
    }

    // Out of the ball in a bundle, nose under the tails, which burst open
    // a moment after the paws are down.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -17, 0)
      shift.y -= 0.05 * folded
      hips.x += 0.25 * folded
      ribs.x += 0.20 * folded
      throat.x += 0.40 * folded
      face.x += 0.45 * folded
      fan -= 0.55 * folded
      lift += 0.75 * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.13 : 0.09) * folded
        paw[i].z += (i < 2 ? -0.07 : 0.08) * folded
      }
      coil(1.1 * pulse(t, -4, 1, 2, settle))
      if t < 1 { look = .shut }
      let burst = pulse(t, 2, 9, 16, 40)
      fan += 0.55 * burst
      lift += 0.10 * burst
      for k in 0..<6 { wave[k] += 0.25 * pulse(t, 2 + Float(k), 8 + Float(k), 10 + Float(k), 24 + Float(k)) }
      let shake = pulse(t, 8, 12, 24, 34)
      face.z += 0.20 * sin(t * 1.1) * shake
      ribs.z += 0.05 * sin(t * 1.1 - 0.9) * shake
      let yip = pulse(t, 32, 36, 41, 50)
      gape += 0.32 * yip
      face.x -= 0.14 * yip
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The
  // tails, curls and ears are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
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
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 60, 78)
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
    out.yaw = root.yaw * motion
    if let b = shot {
      if b.move == .tailWhip {
        let whip = BattleBeat.TailWhip(b)
        out.yaw = 0
        if b.side == actor {
          // Keep the paws in the solver. The fan already samples each
          // successive curl further back in time.
          let hip = actor * whip.sweep(0)
          out.stance.shift += V(0.052 * hip, -0.046 * whip.dip, 0)
          out.stance.hips.y += 0.29 * hip
          out.stance.ribs.y -= 0.12 * hip
          out.stance.sway -= 0.63 * actor * whip.sweep(4)
          out.stance.lift += 0.24 * whip.dip
          out.stance.fan += 0.32 * max(0, whip.sweep(7))
        } else {
          out.stance.face += V(0.18 * whip.tuck, -0.27 * actor * whip.watch, 0.12 * whip.watch)
          out.stance.pin += 0.57 * whip.tuck
          if whip.watch > 0.5 { out.stance.look = .worry }
        }
      } else if b.side == actor {
        let fire = b.move == .ember || b.move == .flamethrower || b.move == .fireSpin
          || b.move == .fireBlast || b.move == .overheat || b.move == .weatherBall
        let voice = b.move == .howl || b.move == .roar || b.move == .growl || b.move == .leer
          || b.move == .screech
        if b.move == .dig {
          out.submerged = true
          out.stance.dig(b, weight)
        } else if b.move == .faintAttack && !b.missed {
          // The move carries the body into its shadow and out behind.
          out.submerged = true
        } else if b.ranged {
          // Lean over four locked paws, however far the move would slide.
          let lean = length(moved)
          out.stance.track = moved * (0.10 / max(0.10, lean))
          out.yaw *= 0.6
          if fire {
            out.stance.blaze(b, weight)
          } else if voice {
            out.stance.yap(b, weight)
          } else if b.move == .rest {
            out.stance.rest(b, weight)
          } else if b.move == .confuseRay || b.move == .hypnosis {
            out.stance.beguile(b, weight)
          } else if b.targetsSelf {
            out.stance.bask(b, weight)
          } else {
            out.stance.blaze(b, weight)
          }
        } else if b.targetsSelf {
          out.stance.bask(b, weight)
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
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 9 : 14) }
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
    out.yaw -= actor * out.stance.heading
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[4].name == "Head", joints[10].name == "LTailA1",
      joints[34].name == "LThigh", joints[49].name == "RHand", joints[59].name == "Chin"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 9)
    let mirror = V(near, 1, 1)
    let frame: M
    if now.submerged {
      // The burrow owns the body from the plunge to the breach.
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * mirror * V(1, 0, 1)
      let forward = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(forward.y, -forward.x)), 0, dot(root.position, forward))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame, slide(event, hero: hero, species))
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

  // Circle of intersection of the two reach spheres. Project the pole into
  // that circle, and slide a deep elbow out around it above the grass.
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
      axis = high * rise + side * (sqrt(1 - rise * rise) * (side.x * pole.x < 0 ? -1 : 1))
    }
    return center + axis * radius
  }

  // How far the game itself slides the eye and mouth sheets this frame, in
  // cells. Keep in step with Encounter.expression and the Eye1 layout.
  private static func slide(_ event: Encounter, hero: Bool, _ species: Int32)
    -> (column: Int, row: Int, open: Bool)
  {
    guard event.inBattle, let b = event.shot else {
      let blink = (event.tick + Int(species) * 13) % (160 + Int(species) % 53)
      return (0, blink < 2 || blink == 6 ? 1 : blink < 6 ? 2 : 0, false)
    }
    if hero == (b.side > 0) {
      let focus = b.performanceAge >= 20 && b.impact < 14 && b.resolve < 0.88
      return (focus ? 1 : 0, 0, b.move != .tailWhip && b.performanceAge >= 25 && b.impact < 8 && b.resolve < 0.8)
    }
    if b.impact >= 0 && (b.impact < 10 || b.knockout) { return (0, 2, false) }
    return (0, (0..<19).contains(b.impact) || b.pressure > 0.55 ? 1 : 0, false)
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M,
    _ slide: (column: Int, row: Int, open: Bool)
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles + V(p.throat.x * 0.35, 0, 0))
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, ribs)
    attach(3, simd_slerp(ribs, throat, 0.6))
    attach(4, head)

    // Speed lays the tails and ears back, a landing throws them up again.
    let velocity = (p.track - late.stance.track) / 4
    let rush = min(1.2, max(-1.2, velocity.z * 13))
    let sink = velocity.y + (p.shift.y - late.stance.shift.y) / 4
    let bounce = min(0.5, max(-0.5, -sink * 11))
    let whip = late.stance.face - p.face
    let yaw = Q(angle: -now.yaw, axis: up)

    // Face. Undo whatever cell the game has picked, then show our own.
    let gape = max(0, min(0.62, p.gape))
    let part = gape > 0.05
    attach(5, head * turn(V(0.85 * gape, 0, 0)))
    let hidden = M(diagonal: SIMD4(repeating: 0))
    let inside = point(m[4], V(0, 0.80, 0.55))
    var none = hidden
    none.columns.3 = SIMD4(inside, 1)
    var layer = 0
    if let look = p.look {
      layer = (look.rawValue + slide.column) % 2 + 2 * ((look.rawValue / 2 - slide.row + 4) % 4)
    }
    for i in 0..<8 { m[50 + i] = i == layer ? m[4] : none }
    // The first mouth is closed and turns into a call when slid. The spare
    // is a yowl which turns into a set jaw, laid a hair below the first.
    let spare = part != slide.open
    var proud = matrix_identity_float4x4
    proud.columns.3 = SIMD4(0, -0.004, 0.001, 1)
    m[58] = spare ? m[4] * proud : none
    m[59] = spare ? m[5] * proud : none

    let flop = head * turn(V(0.10 * bounce + 0.05 * rush, 0, 0) + whip * angles * 0.16)
    attach(6, flop)
    attach(7, head * turn(V(-0.10 * bounce - 0.07 * rush, 0, 0) + whip * angles * V(0.20, 0.16, 0.22)))
    for (i, s) in [(8, Float(1)), (9, Float(-1))] {
      // Swivel towards a sound one at a time, fold flat back in a fight.
      let pin = max(-0.2, min(1.5, p.pin)) + 0.25 * max(0, rush) - 0.4 * bounce
      let twitch = max(0, s * near * p.listen)
      attach(i, head * turn(V(-0.34 * pin - 0.10 * twitch, s * (0.30 * twitch - 0.38 * pin),
        -s * (0.26 * pin + 0.10 * twitch) + near * 0.10 * whip.z)))
    }

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched forearms.
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = fore ? (s > 0 ? 39 : 47) : (s > 0 ? 34 : 42)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        // The shoulder blade slides with the paw instead of locking out.
        let glide = min(0.5, max(-0.5, excursion.z))
        attach(limb - 1, ribs * turn(V(-0.35 * glide, 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        s * (abs(base.x) + (fore ? -0.004 + 0.07 * p.fall : 0.05 * p.fall)),
        base.y, base.z + (fore ? 0.012 * lead - 0.010 : -0.026 * lead))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      if now.submerged { ankle = rest }
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      ankle.z += p.fall * (fore ? 0.10 : 0.14)
      // Toes hang as the wrist folds under, and reach before touchdown.
      let trail = ankle.z - base.z
      let pitch = min(2.6 * height, max(-1.6 * height, 0.5 * height + (fore ? 0.4 : 0.7) * height
        - 1.5 * trail * smooth(height, 0, 0.1)))
      let toe = turn(V(pitch, 0.07 * s - (now.submerged ? 0 : now.yaw) * (1 - smooth(height, 0, 0.1)), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.004
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.88)
      if height > 0 || length(flat) > total * 0.97 {
        ankle -= flat * (1 - span / max(length(flat), 0.00001))
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.00001))
      feet.append((ankle, toe))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 39 : 47
      let k = s > 0 ? 34 : 42
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) -> Q {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
        return q
      }
      let (wrist, hand) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      let elbow = hinge(
        arm, wrist - center, upper, lower, V(s * (0.12 + 1.5 * p.fall), 0, -1),
        floor: 0.09 - center.y)
      _ = aim(a, a + 1, arm, elbow)
      _ = aim(a + 1, a + 2, elbow, wrist - center)
      attach(a + 2, hand)

      // Digitigrade hind leg. First solve a virtual hip-to-hock link that
      // shortens with compression, then open that triangle forward to
      // recover the stifle and leave the long metatarsal pointing down.
      let (heel, foot) = feet[i + 2]
      let hip = point(m[0], j[k].pivot)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.012, 0.09 + 0.46 * d))
      let hock = hinge(hip, heel - center, virtual, cannon, V(s * 0.09, 0, -1))
      let bend = cross(hock - hip, right) + right * (s * (0.05 + 0.14 * p.fall))
      let knee = hinge(hip, hock, thigh, shin, bend)
      _ = aim(k, k + 1, hip, knee)
      _ = aim(k + 1, k + 2, knee, hock)
      _ = aim(k + 2, k + 3, hock, heel - center)
      attach(k + 3, foot)
    }

    // Six chains of four links out of one root. Every link samples further
    // back in time, so a turn or a stop rolls out along each tail, and
    // neighbours are a frame or two apart.
    for side in 0..<2 {
      let s: Float = side == 0 ? 1 : -1
      for row in 0..<3 {
        let base = 10 + 12 * side + 4 * row
        let order = s == near ? 2 - row : 3 + row
        let axis = normalize(cross(j[base + 3].pivot - j[base].pivot, up))
        var link = hips
        for i in 0..<4 {
          let old = min(1, Float(i) * 0.24 + Float(order) * 0.045)
          func past(_ f: (Stance) -> Float) -> Float {
            let a = f(p), b = f(late.stance), c = f(later.stance)
            return a + (b - a) * min(1, 2 * old) + (c - b) * max(0, 2 * old - 1)
          }
          let lift = past { $0.lift + $0.wave[order] }
          let swing = -near * past(\.sway) - (now.yaw - late.yaw) * 0.35
          let close = 1 - past(\.fan) + 0.45 * max(0, rush)
          let reach: Float = [0.62, 0.20, 0.12, 0.06][i]
          let raise = lift * reach * 1.25 + past(\.hook) * (i == 0 ? 0 : 1)
            + bounce * (0.10 + 0.07 * Float(i)) - (i == 0 ? 0.30 * max(0, rush) : 0)
          var bend = Q(angle: raise, axis: axis)
          if i == 0 {
            let narrow = s * close * [0.10, 0.30, 0.52][row]
            bend = Q(angle: swing * 0.62 + narrow, axis: up)
              * Q(angle: s * close * [0.02, 0.10, 0.17][row], axis: forward) * bend
          } else {
            bend = Q(angle: swing * 0.16, axis: up) * bend
          }
          link = link * bend
          attach(base + i, link)
          if i < 3 {
            // Lay a drooping tail along the turf rather than through it.
            let start = point(m[base + i], j[base + i].pivot)
            let drop = link.act(j[base + i + 1].pivot - j[base + i].pivot)
            let need = [0.13, 0.19, 0.20][i] - (start.y + center.y)
            if drop.y < need {
              let span = length(drop)
              let flat = max(0.0001, hypotf(drop.x, drop.z))
              let rise = min(0.85 * span, need)
              let run = sqrt(span * span - rise * rise)
              let level = V(drop.x * run / flat, rise, drop.z * run / flat)
              link = Q(from: drop / span, to: level / span) * link
              attach(base + i, link)
            }
          }
        }
      }
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
