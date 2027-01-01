import simd

// Regular Slugma, packed by skin218.mjs. It has no legs and no skeleton. A
// sticky skirt creeps, a column of magma leans over it, and everything that
// hangs or burns off the head answers late. The skirt stays on the turf until
// the column has pulled it loose, front edge first and tail last.
enum SlugmaRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ roll: Float) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: roll, axis: z)
  }

  private static func frame(
    _ pivot: V, _ shift: V = .zero, _ q: Q = Q(angle: 0, axis: V(0, 1, 0)),
    scale: V = V(repeating: 1)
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

  private static func point(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Everything the performance depends on. Drips and flames need to know
  // where the head was a few frames ago, so the clocks can be wound back.
  private struct Cue {
    var tick: Int
    var beat: BattleBeat?
    var win: Float, emerge: Float
    let staged, gloat: Bool
    let side: Float

    func earlier(_ k: Float) -> Cue {
      var c = self
      c.tick = max(0, tick - Int(k))
      if let hit = beat?.contact {
        c.beat?.contact = hit >= k ? hit - k : nil
        if hit < k { c.beat?.age = max(0, (beat?.age ?? 0) + hit - k) }
      } else {
        c.beat?.age = max(0, (beat?.age ?? 0) - k)
      }
      if win > 0 { c.win = max(0.01, win - k) }
      if emerge > -90 { c.emerge = emerge - k }
      return c
    }
  }

  private enum Voice { case grin, round, shout }

  // Lateral cues are relative to the side the camera sees.
  private struct Motion {
    var time: Float = 0
    // Column
    var squash: Float = 0, melt: Float = 0, stretch: Float = 0
    var coil: Float = 0, reach: Float = 0, pitch: Float = 0, nod: Float = 0
    var twist: Float = 0, look: Float = 0, lean: Float = 0, cock: Float = 0
    var swell = SIMD4<Float>.zero
    var shock: Float = -90, blow: Float = 0
    // Face
    var gape: Float = 0, voice = Voice.shout, puff: Float = 0, grit: Float = 0
    var glare: Float = 0, droop: Float = 0, shut: Float = 0, wince: Float = 0
    var joy: Float = 0, wide: Float = 0
    // Fire
    var heat: Float = 0, flare: Float = 0, lay: Float = 0
    // Skirt
    var splash: Float = 0, pool: Float = 0, creep: Float = 0, ring: Float = -90
    var tether: Float = 0, wag: Float = 0, heel: Float = 0
    // Placement along the lane, when a strike owns it
    var owns = false, through = false
    var travel: Float = 0, slip: Float = 0

    // Eleven slow seconds. A bubble climbs the neck and lights the crest.
    // Something off to the side is worth a sniff. Then it holds still for
    // too long, starts to set, and has to shake itself molten again.
    init(_ tick: Int, _ idle: Float) {
      time = Float(tick) / 60
      let t = Float(tick % 660)
      let breath = sin(1.72 * time), after = sin(1.72 * time - 0.9)
      let peer = pulse(t, 196, 244, 316, 366)
      let sniff = pulse(t, 262, 269, 271, 279) + 0.7 * pulse(t, 282, 288, 290, 299)
      let set = pulse(t, 408, 502, 516, 528)
      let wake = pulse(t, 516, 527, 540, 578)
      rise(t - 66, 1, 0.8 * idle)
      let lit = pulse(t, 134, 146, 152, 196)
      squash = 0.022 * breath + (0.17 * set - 0.10 * wake - 0.05 * lit) * idle
      stretch = (0.055 * peer + 0.06 * wake + 0.03 * lit) * idle
      pitch = 0.030 * after + (0.10 * peer + 0.16 * set - 0.10 * wake) * idle
      nod = -0.024 * breath + (0.09 * sniff + 0.23 * set - 0.12 * lit) * idle
      reach = (0.30 * peer + 0.10 * sniff) * idle
      twist = 0.030 * sin(0.83 * time) + 0.36 * peer * idle
      look = (0.22 * peer - 0.10 * pulse(t, 398, 420, 440, 470)) * idle
      cock = 0.022 * after + (0.17 * peer - 0.08 * set) * idle
      lean = 0.028 * sin(0.83 * time - 0.6)
      if wake > 0 {
        let shake = sin((t - 516) * 0.72) * wake * idle
        twist += 0.16 * shake
        cock += 0.13 * shake
      }
      puff = 0.55 * sniff * idle
      heat = (0.75 * lit + 0.9 * wake - 0.95 * set) * idle
      flare = (0.55 * lit + 0.8 * wake - 0.35 * set) * idle
      lay = 0.4 * set * idle
      wide = (0.9 * wake + 0.35 * peer) * idle
      droop = max(set * 0.95, blink(t, 26), blink(t, 150), blink(t, 238), blink(t, 372), blink(t, 616)) * idle
      shut = max(shutter(t, 26), shutter(t, 150), shutter(t, 238), shutter(t, 372), shutter(t, 616),
                 pulse(t, 494, 500, 512, 518)) * idle
      joy = pulse(t, 552, 560, 596, 606) * idle
      creep = 0.75
      splash = 0.35 * pulse(t, 524, 534, 538, 562) * idle
      ring = idle > 0.5 ? t - 526 : -90
      wag = 0.10 * sin(0.83 * time - 1.7) + 0.32 * pulse(t, 330, 356, 362, 398) * idle
    }

    private func blink(_ t: Float, _ at: Float) -> Float { t >= at && t < at + 9 ? 1 : 0 }
    private func shutter(_ t: Float, _ at: Float) -> Float { t >= at + 2 && t < at + 7 ? 1 : 0 }

    // One lump of hot magma, squeezed up through the column to the head.
    mutating func rise(_ t: Float, _ speed: Float, _ amount: Float) {
      let a = t * speed
      swell += SIMD4(pulse(a, 0, 12, 16, 36), pulse(a, 16, 30, 34, 52),
                     pulse(a, 34, 47, 51, 68), pulse(a, 52, 66, 70, 92)) * amount
    }

    // The tail stays stuck to the start mark while the column pours down
    // the lane. The blow lands with the whole body strung out behind it,
    // then the stretched lava hauls the head home.
    mutating func strike(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let drive: Float
      switch b.move {
      case .pound, .bite: drive = 4
      case .headbutt, .armThrust: drive = 6
      case .facade: drive = 7
      case .rockSmash, .flail: drive = 8
      default: drive = 5
      }
      let snap = smooth(b.contact ?? 0, 0, drive)
      let k = b.contact.map { $0 - drive } ?? -1
      let wind = pulse(t, 14, 58, 80, 118) * w * (1 - snap)
      let pour = smooth(t, 88, 168) * w
      let surge = pour * (1 - snap)
      let hang = surge * sin((t - 90) * 0.105)
      let slam = snap * (1 - smooth(k, 3, 14))
      let bounce = pulse(k, 3, 11, 13, 24)
      let settle = pulse(k, 19, 25, 26, 35)
      let home = 1 - smooth(k, 5, 27)
      let start = -0.15 * wind + 0.60 * pour
      owns = true
      travel = (start * (1 - snap) + 1.08 * snap + 0.028 * hang) * home
      tether = 0.12 * wind + 0.40 * surge + 0.56 * snap * (1 - smooth(k, 6, 19)) - 0.10 * settle
      squash += 0.24 * wind - 0.05 * surge + 0.15 * slam - 0.10 * bounce + 0.19 * settle
      splash += 0.34 * wind + 0.95 * slam + 0.8 * settle
      ring = b.contact == nil ? ring : k + 2
      creep += 1.3 * surge
      heat += 0.35 * wind + 0.8 * surge + 1.05 * slam - 0.35 * settle
      flare += 0.6 * wind - 0.3 * surge + 0.9 * slam
      lay += 0.34 * surge - 0.55 * slam + 0.3 * bounce
      glare = max(glare, 1.4 * wind, 1.4 * surge)
      wince = max(wince, snap > 0.55 && k < 7 ? 1 : 0)
      shut = max(shut, pulse(k, 20, 22, 26, 29))
      grit = max(grit, surge, slam)
      gape += 0.85 * bounce
      wag += 0.5 * hang + 0.5 * bounce
      stretch += 0.10 * surge + 0.13 * slam - 0.07 * settle
      switch b.move {
      case .rockSmash, .strength, .pound, .armThrust, .karateChop, .scratch, .cut:
        // Swing the skull over the top like a ladle of slag.
        coil += 1.02 * wind + 0.66 * surge - 0.2 * slam
        stretch += 0.13 * wind + 0.12 * surge
        reach += 0.90 * slam - 0.35 * bounce
        pitch += -0.10 * surge + 0.30 * slam - 0.26 * bounce + 0.17 * settle
        nod += 0.24 * wind + 0.12 * surge + 0.20 * slam - 0.30 * bounce
        twist += 0.52 * wind + 0.60 * surge - 0.46 * slam + 0.16 * bounce
        cock += -0.16 * wind - 0.20 * surge + 0.24 * slam
        slip += 0.10 * surge - 0.05 * slam
      case .headbutt, .facade:
        // Chin tucked, crown first. Facade stamps twice before it goes.
        let stamp = b.move == .facade
          ? (pulse(t, 13, 22, 24, 33) + pulse(t, 38, 47, 49, 58)) * (1 - snap) : 0
        coil += 0.82 * wind + 0.10 * surge
        reach += 0.75 * surge + 1.10 * slam - 0.35 * bounce
        pitch += 0.16 * wind + 0.18 * surge + 0.30 * slam - 0.30 * bounce + 0.16 * settle
        nod += 0.30 * wind + 0.42 * surge + 0.40 * slam - 0.38 * bounce
        squash += 0.12 * stamp
        splash += 0.6 * stamp
        heat += 0.7 * stamp
        twist += 0.10 * hang
      default:
        // A plain body blow. The chest arrives first and the head whips past.
        coil += 0.95 * wind - 0.05 * surge
        reach += 0.72 * surge + 1.16 * slam - 0.42 * bounce
        pitch += 0.10 * wind + 0.07 * surge + 0.33 * slam - 0.32 * bounce + 0.18 * settle
        nod += 0.13 * wind - 0.06 * surge + 0.24 * slam - 0.28 * bounce
        twist += 0.24 * wind - 0.12 * surge - 0.20 * slam + 0.12 * bounce
        cock += 0.12 * wind - 0.14 * slam
      }
      if b.move == .bite {
        voice = .grin
        gape += surge
        grit = max(slam, 0.3 * surge)
      }
    }

    // Every fire move is the same animal: draw from the belly, hold it in
    // the cheeks with the eyes screwed up, then let go with the throat open.
    mutating func breathe(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let live = t + max(0, h)
      let hold = w * (1 - smooth(h, 0, 6))
      var draw: Float = 0, jet: Float = 0, stoke: Float = 0
      voice = .shout
      switch b.move {
      case .ember, .poisonSting, .waterGun, .mudSlap, .bulletSeed:
        draw = pulse(t, 5, 36, 44, 53) * w
        for i in 0..<3 {
          let a = 51 + 7 * Float(i)
          let spit = pulse(t, a, a + 3, a + 4, a + 9) * w
          jet += spit
          nod += 0.15 * spit
        }
        jet += pulse(h, 0, 3, 6, 15) * 0.5
        voice = .round
        rise(t - 2, 1.75, w)
      case .flamethrower, .fireSpin, .dragonBreath:
        // Three surges down the jet. A lump sets off for each of them.
        draw = pulse(t, 3, 38, 47, 58) * w
        let surge = pulse(live, 51, 64, 66, 88) + 0.74 * pulse(live, 90, 109, 113, 136)
          + pulse(live, 143, 158, 164, 187)
        jet = smooth(t, 49, 60) * hold * (0.66 + 0.34 * surge) + 1.1 * pulse(h, 0, 3, 8, 17)
        stoke = surge * hold
        rise(t, 1.55, w)
        rise(t - 60, 1.6, 0.8 * hold)
        rise(t - 108, 1.5, 0.9 * hold)
        if b.move == .fireSpin {
          twist += 0.22 * sin((live - 58) * 0.149) * smooth(t, 58, 84) * hold
          cock -= 0.18 * cos((live - 58) * 0.149) * smooth(t, 58, 84) * hold
        }
      case .overheat:
        draw = pulse(t, 3, 40, 48, 60) * w
        jet = 0.72 * smooth(t, 52, 65) * hold + 1.12 * pulse(h, 0, 3, 27, 35)
        stoke = smooth(t, 20, 60) * hold + pulse(h, 0, 3, 27, 35)
        rise(t, 1.5, w)
        rise(t - 72, 1.5, hold)
        rise(t - 124, 1.6, hold)
        rise(t - 166, 1.8, hold)
      default:
        // Beams, blasts and drains wait for the confirmed result.
        let drain = b.move == .absorb || b.move == .megaDrain || b.move == .gigaDrain
        draw = smooth(t, 8, 62) * hold
        let pump = (pulse(t, 72, 88, 92, 112) + pulse(t, 122, 138, 142, 162)) * hold
        jet = drain ? b.force * w : 1.15 * pulse(h, 0, 3, b.move == .hyperBeam ? 16 : 11, 21)
        stoke = 0.5 * draw + 0.4 * pump
        rise(t, 1.4, w)
        rise(t - 70, 1.4, 0.7 * hold)
        rise(t - 120, 1.4, 0.7 * hold)
        squash += 0.05 * pump
      }
      let spent = pulse(h, 17, 25, 27, 37)
      let open = min(1, jet)
      let buzz = sin(live * 1.37) * open
      coil += 0.92 * draw - 0.12 * jet
      squash += 0.13 * draw - 0.05 * jet + 0.15 * spent
      stretch += 0.05 * draw + 0.10 * jet
      reach += 0.62 * jet - 0.10 * draw
      pitch += -0.10 * draw + 0.06 * jet + 0.12 * spent
      nod += 0.20 * draw - 0.36 * open + 0.018 * buzz + 0.16 * spent
      cock += 0.05 * draw
      puff += 1.0 * draw * (1 - open) + 0.28 * open
      gape += open + 0.16 * spent
      heat += 0.35 * draw + 0.95 * open + 0.65 * stoke - 0.6 * spent
      flare += 0.5 * draw + 0.75 * open + 0.4 * stoke
      lay += 0.32 * open
      splash += 0.22 * draw + 0.42 * open
      tether += 0.08 * draw + 0.13 * open
      if draw > 0.55 { wince = max(wince, 1) }
      glare = max(glare, 1.2 * open, 0.9 * hold * smooth(t, 60, 72))
      droop = max(droop, spent * 1.2)
      if jet < 0.12 && t > 62 { grit = max(grit, hold) }
      blow = 0.02 * buzz
    }

    // Rear up and drop the chest. The rock comes up on the splash.
    mutating func heave(_ b: BattleBeat, _ w: Float) {
      let slide = b.move == .rockSlide
      let quake = b.move == .earthquake || b.move == .magnitude
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 5))
      let up = pulse(t, slide ? 4 : 18, slide ? 24 : 52, slide ? 34 : 62, slide ? 45 : 75) * w
      let down = pulse(t, slide ? 38 : 66, slide ? 46 : 75, slide ? 52 : 80, slide ? 70 : 104) * w
      let strain = smooth(t, slide ? 56 : 84, slide ? 95 : 118) * hold
      let push = pulse(h, 0, 4, 7, 18)
      let settle = pulse(h, 18, 26, 27, 36)
      stretch += 0.24 * up + 0.05 * strain
      coil += 0.55 * up + 0.34 * strain - 0.3 * push
      pitch += -0.16 * up + 0.30 * down + 0.26 * push - 0.06 * strain
      nod += -0.15 * up + 0.26 * down + 0.22 * push - 0.06 * strain
      heel += 0.9 * up
      squash += -0.10 * up + 0.34 * down + 0.16 * push + 0.13 * settle
      reach += 0.25 * down + 0.7 * push
      splash += 1.2 * down + 0.9 * push + 0.4 * settle
      ring = h >= 0 ? h : t - (slide ? 44 : 73)
      heat += 0.6 * up + 0.9 * down + 0.45 * strain + 0.8 * push
      flare += 0.7 * down + 0.35 * strain + 0.6 * push
      twist += 0.045 * sin(t * 0.27) * strain
      grit = max(grit, strain, down)
      glare = max(glare, 1.3 * strain, 1.2 * up)
      wince = max(wince, down > 0.7 ? 1 : 0, quake && push > 0.6 ? 1 : 0)
      gape += 0.9 * push + 0.25 * settle
      tether += 0.14 * push
    }

    mutating func perform(_ b: BattleBeat, _ w: Float) {
      let t = b.age * (215 / b.statusDuration)
      switch b.move {
      case .yawn:
        // The jaw hangs while the crest gutters, the big breath sags out at
        // 82 and a smaller one catches it by surprise.
        let tuck = pulse(t, 4, 34, 42, 60) * w
        let gulp = pulse(t, 36, 74, 82, 104) * w
        let sag = pulse(t, 80, 98, 104, 128) * w
        let echo = pulse(t, 108, 120, 124, 142) * w
        let nap = pulse(t, 136, 168, 174, 204) * w
        voice = .round
        coil += 0.25 * tuck + 0.62 * gulp - 0.2 * sag
        stretch += 0.17 * gulp - 0.08 * sag
        squash += 0.12 * tuck + 0.10 * sag + 0.17 * nap
        pitch += 0.12 * tuck - 0.12 * gulp + 0.10 * sag + 0.14 * nap
        nod += 0.12 * tuck - 0.42 * gulp + 0.10 * sag - 0.16 * echo + 0.28 * nap
        reach += 0.42 * sag
        cock += 0.12 * gulp - 0.16 * nap
        gape += gulp + 0.35 * sag + 0.5 * echo
        shut = max(shut, gulp > 0.45 || echo > 0.6 || nap > 0.55 ? 1 : 0)
        droop = max(droop, tuck, sag, nap, 0.8 * echo)
        heat += -0.45 * tuck + 0.4 * gulp - 0.7 * nap
        lay += 0.35 * nap - 0.2 * gulp
        wag += 0.5 * echo
      case .amnesia:
        // Forgets the question. Stares. The flames go out one side at a
        // time, then come back on with an idea that is not the answer.
        let think = pulse(t, 5, 31, 37, 57) * w
        let blank = pulse(t, 40, 58, 122, 134) * w
        let tilt = (pulse(t, 64, 78, 84, 98) - 0.9 * pulse(t, 86, 100, 106, 122)) * w
        let pop = pulse(t, 128, 139, 172, 200) * w
        cock += 0.12 * think + 0.34 * tilt - 0.10 * pop
        look += 0.20 * think + 0.12 * tilt
        coil += 0.35 * think
        stretch += 0.10 * pop - 0.02 * blank
        squash += 0.10 * think + 0.06 * blank + 0.12 * pulse(t, 118, 127, 129, 138) * w - 0.07 * pop
        nod += 0.10 * think - 0.05 * blank - 0.16 * pop
        droop = max(droop, 0.9 * think)
        wide += 0.45 * blank + 0.75 * pop
        joy = max(joy, pop)
        voice = .grin
        gape += 0.75 * pop
        heat += -0.95 * blank + 1.2 * pop
        flare += -0.3 * blank + 0.9 * pop
        splash += 0.5 * pulse(t, 134, 142, 146, 160) * w
        ring = t - 134
        wag += 0.7 * tilt
      case .harden, .defenseCurl, .block:
        // Let the outside cool to a crust. Creep stops dead, the flames lie
        // flat and the strain cracks out of the crest at the end.
        let set = pulse(t, 12, 58, 146, 182) * w
        let clench = pulse(t, 62, 74, 78, 94) + 0.8 * pulse(t, 104, 115, 119, 134)
        let crack = pulse(t, 150, 160, 166, 196) * w
        squash += 0.20 * set + 0.05 * clench * w - 0.10 * crack
        coil += 0.62 * set
        nod += 0.30 * set - 0.18 * crack
        pitch += 0.05 * set
        puff += 0.35 * set
        lay += 1.15 * set - 0.4 * crack
        heat += -0.55 * set + 1.0 * crack
        flare += -0.7 * set + crack
        creep *= 1 - 0.94 * set
        splash += -0.35 * set + 0.5 * crack
        cock += 0.012 * sin(t * 1.9) * clench * set
        twist += 0.016 * sin(t * 1.9 + 1) * clench * set
        grit = max(grit, set)
        glare = max(glare, set)
        wince = max(wince, clench * set > 0.55 ? 1 : 0)
      case .rest:
        // Slumps flat in its own warmth. Only the slow bubbles move.
        let nodOff = pulse(t, 3, 22, 26, 38) * w
        let sleep = pulse(t, 32, 62, 156, 188) * w
        let sigh = pulse(t, 78, 90, 93, 106) + 1.1 * pulse(t, 116, 130, 134, 150)
        let up = pulse(t, 172, 188, 192, 208) * w
        melt += 0.60 * sleep
        squash += 0.12 * nodOff + 0.05 * sleep - 0.05 * sigh * sleep - 0.08 * up
        nod += 0.30 * nodOff + 0.10 * sleep
        cock += 0.24 * sleep
        look += 0.25 * sleep
        reach += 0.55 * sleep
        puff += 0.5 * sigh * sleep
        swell += SIMD4(0.55, 0.4, 0.2, 0.05) * (sigh * sleep)
        droop = max(droop, nodOff, 0.9 * sleep)
        shut = max(shut, sleep > 0.4 ? 1 : 0)
        heat += -0.55 * sleep + 0.35 * sigh * sleep + 0.8 * up
        lay += 0.55 * sleep
        pool += 0.55 * sleep
        creep *= 1 - 0.6 * sleep
        wide += 0.6 * up
      case .sunnyDay:
        // Basks. Pours itself up into a tall column and opens every flame.
        let dip = pulse(t, 6, 34, 40, 58) * w
        let bask = pulse(t, 44, 82, 156, 194) * w
        let glow = pulse(t, 84, 98, 104, 122) + pulse(t, 124, 138, 144, 160)
        squash += 0.20 * dip - 0.06 * bask
        stretch += 0.24 * bask + 0.04 * glow * bask
        coil += 0.5 * dip + 0.22 * bask
        nod += 0.18 * dip - 0.48 * bask
        twist += 0.09 * sin(t * 0.066) * bask
        cock += 0.07 * sin(t * 0.066 - 0.8) * bask
        heat += 1.2 * bask + 0.5 * glow * bask
        flare += 1.0 * bask + 0.35 * glow * bask
        voice = .grin
        gape += 0.75 * bask
        shut = max(shut, dip > 0.6 ? 1 : 0)
        joy = max(joy, bask)
        splash += 0.35 * dip + 0.3 * glow * bask
        rise(t - 50, 1.4, w)
        rise(t - 92, 1.5, w)
      case .lightScreen, .reflect, .protect, .calmMind, .meditate, .cosmicPower:
        // Lean the whole front of the body into the pane, then let go.
        let gather = pulse(t, 5, 32, 38, 56) * w
        let hold = pulse(t, 40, 64, 144, 184) * w
        let knock = pulse(t, 84, 91, 93, 108) * w
        squash += 0.16 * gather + 0.05 * hold + 0.10 * knock
        coil += 0.78 * gather + 0.10 * hold
        reach += 0.42 * hold
        nod += 0.14 * gather - 0.10 * hold + 0.10 * knock
        pitch += -0.10 * knock
        heat += 0.4 * gather + 0.7 * hold + 0.5 * knock
        flare += 0.95 * hold
        splash += 0.6 * hold + 0.4 * knock
        ring = t - 88
        puff += 0.6 * gather
        shut = max(shut, gather > 0.6 ? 1 : 0)
        glare = max(glare, hold)
        grit = max(grit, hold)
        rise(t, 1.4, w)
      default:
        // Leers, growls and wide calls. Stand up tall over its own puddle
        // and gurgle. Quiet moves keep the lips shut.
        let quiet = b.move == .leer || b.move == .hypnosis || b.move == .confuseRay
        let gather = pulse(t, 8, 40, 52, 76) * w
        let call = b.force * w
        let gargle = sin(b.age * 0.33) * call
        squash += 0.18 * gather - 0.05 * call
        coil += 0.72 * gather + 0.12 * call
        stretch += 0.15 * call
        reach += 0.44 * call
        nod += 0.16 * gather - (quiet ? 0.02 : 0.30) * call + 0.03 * gargle
        pitch += quiet ? 0.12 * call : 0
        cock += (quiet ? 0.16 : 0.0) * call
        gape += quiet ? 0 : call * (0.88 + 0.12 * gargle)
        puff += 0.7 * gather
        heat += 0.3 * gather + 0.95 * call + 0.2 * gargle
        flare += 1.05 * call
        splash += 0.4 * call
        glare = max(glare, 1.3 * call)
        shut = max(shut, gather > 0.7 ? 1 : 0)
        grit = quiet ? max(grit, call) : grit
        if !quiet { rise(t - 16, 1.7, w) }
      }
    }

    mutating func react(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Lets the column flop aside. The skirt never leaves the mark.
        let slipAway = pulse(b.age, 48, 80, 94, 136)
        let back = pulse(b.age, 104, 124, 128, 146)
        lean += 0.34 * slipAway - 0.07 * back
        cock -= 0.24 * slipAway
        twist += 0.16 * slipAway
        coil += 0.30 * slipAway
        squash += 0.11 * slipAway
        wide += 0.9 * slipAway
        splash += 0.35 * back
        heat += 0.3 * back
        return
      }
      if b.move == .yawn {
        let t = b.age - 125
        let gulp = pulse(t, 9, 29, 33, 48)
        let dip = pulse(t, 34, 49, 51, 63) + 0.66 * pulse(t, 60, 68, 70, 83)
        voice = .round
        gape += 0.85 * gulp
        nod += -0.34 * gulp + 0.34 * dip
        pitch += 0.10 * dip
        coil += 0.3 * gulp
        squash += 0.13 * dip
        heat -= 0.6 * dip
        shut = max(shut, gulp > 0.5 || dip > 0.55 ? 1 : 0)
        droop = max(droop, pulse(t, 0, 10, 80, 90))
        return
      }
      let delay: Float
      switch b.move {
      case .poisonSting, .dig, .facade, .doubleKick: delay = 7
      case .bite, .earthquake: delay = 4
      case .magnitude: delay = 3
      case .flail, .rockSmash, .bide: delay = 8
      case .armThrust, .headbutt, .rollout: delay = 6
      case .strength, .fireBlast: delay = 5
      case .flamethrower, .iceBeam, .hyperBeam, .solarBeam: delay = 4
      case .fireSpin, .blizzard: delay = 5
      default: delay = 0
      }
      let t = b.impact - delay
      let wait = 1 - smooth(t, 0, 4)
      let brace = smooth(b.performanceAge, 58, 138) * w * wait
      let press = b.pressure * w * (1 - smooth(t, 0, 10))
      let fold = pulse(t, 0, 3, 4, 10)
      let whip = pulse(t, 2, 8, 9, 18)
      let after = pulse(t, 5, 12, 14, 23)
      let fall = pulse(t, 13, 20, 21, 29)
      let settle = pulse(t, 23, 30, 31, 38)
      let spark = b.move == .thunderbolt || b.move == .thunderShock || b.move == .spark
        || b.move == .thunder || b.move == .shockWave || b.move == .thunderWave
      let jolt = spark ? sin(t * 1.9) * pulse(t, 1, 4, 16, 24) : 0
      let live: Float = b.knockout ? 0 : 1
      // Sag behind the skirt, watch it come, then let the shock run up
      // the column. The head leaves last and comes back past upright.
      squash += 0.14 * brace + 0.16 * fold - 0.09 * whip + 0.17 * fall + 0.07 * settle * live
      coil += 0.62 * brace + 0.45 * press + 0.75 * whip - 0.32 * fall
      stretch += 0.11 * whip
      pitch += 0.05 * brace - 0.12 * fold - 0.24 * whip + 0.23 * fall - 0.09 * settle * live
      nod += 0.14 * brace + 0.30 * fold - 0.44 * whip + 0.28 * fall - 0.10 * settle * live
      twist += -0.10 * brace + 0.26 * after - 0.14 * fall + 0.05 * jolt
      cock += 0.24 * after - 0.17 * fall + 0.09 * settle * live + 0.10 * jolt
      lean += -0.16 * after + 0.07 * fall
      shock = t
      ring = t
      splash += 0.22 * brace + 0.85 * fold + 0.95 * fall
      tether -= 0.13 * whip - 0.04 * fall
      heat += 0.25 * brace - 0.55 * fold + 0.7 * whip - 0.4 * fall
      flare += 0.3 * brace - 0.6 * fold + 0.9 * whip
      lay += 0.3 * press
      glare = max(glare, brace)
      grit = max(grit, brace, press)
      droop = max(droop, 0.95 * press, pulse(t, 17, 20, 27, 33) * live)
      wince = max(wince, t >= 0 && t < 15 ? 1 : 0)
      gape += 0.75 * whip + 0.2 * jolt
      wag += 0.8 * after - 0.6 * fall
      if b.knockout {
        // The flames gutter, flare once more and go out as the column
        // loses its shape and spreads. The shrink belongs to BattleBeat.
        let gone = smooth(t, 13, 42)
        let last = pulse(t, 17, 23, 25, 34)
        melt = gone * 0.84 + 0.08 * smooth(t, 40, 74)
        pool += gone + 0.25 * smooth(t, 38, 74)
        squash -= 0.10 * fall
        heat += 1.3 * last - 1.5 * gone
        flare += 0.6 * last - 0.5 * gone
        lay += 0.75 * gone
        reach += 0.42 * gone
        nod += 0.12 * gone - 0.22 * last
        cock += 0.34 * gone
        look += 0.22 * gone
        gape += 0.35 * last
        creep *= 1 - gone
        droop = max(droop, t >= 15 ? 1 : 0)
        shut = max(shut, t >= 22 ? 1 : 0)
        splash += 0.55 * gone
      }
    }

    // Squat, erupt, land in its own splash and stay lit.
    mutating func victory(_ t: Float, gloat: Bool) {
      if gloat {
        let u = Float(Int(time * 60) % 168)
        let heave = pulse(u, 8, 26, 30, 44) + pulse(u, 46, 62, 66, 82)
        let toss = pulse(u, 88, 104, 126, 150)
        stretch += 0.09 * heave
        squash += 0.09 * pulse(u, 0, 10, 14, 26) + 0.10 * pulse(u, 36, 45, 47, 56)
        cock += 0.17 * toss
        nod += -0.12 * heave - 0.14 * toss
        joy = 1
        voice = .grin
        gape += 0.5 * heave + 0.6 * toss
        heat += 0.55 + 0.5 * heave
        flare += 0.5 + 0.4 * toss
        droop = 0
        shut = 0
        return
      }
      let squat = pulse(t, 0, 10, 13, 21)
      let burst = pulse(t, 13, 26, 29, 40)
      let land = pulse(t, 35, 42, 44, 54)
      let proud = pulse(t, 42, 56, 66, 80)
      let flick = pulse(t, 46, 52, 54, 60) - 0.9 * pulse(t, 56, 62, 64, 72)
      squash += 0.27 * squat - 0.10 * burst + 0.26 * land
      stretch += 0.27 * burst + 0.05 * proud
      coil += 0.45 * squat + 0.12 * proud
      nod += 0.20 * squat - 0.34 * burst + 0.16 * land - 0.13 * proud
      twist += 0.20 * burst - 0.08 * land
      cock += 0.20 * flick + 0.10 * proud
      gape += 0.95 * burst + 0.65 * proud
      voice = .grin
      joy = max(joy, burst > 0.2 || proud > 0.3 ? 1 : 0)
      shut = max(shut, squat > 0.6 || land > 0.6 ? 1 : 0)
      heat += -0.2 * squat + 1.5 * burst + 0.8 * proud
      flare += 1.1 * burst + 0.8 * proud
      splash += 0.4 * squat + 1.15 * land
      ring = t - 38
      wag += 0.8 * flick
      rise(t, 2.3, 0.9)
    }
  }

  // Lane placement. Field pitches the whole actor about its root, which
  // would drive this tail underground. Read the stage, keep where it wants
  // the body to be, and give the pitch to the neck instead.
  private struct Stand {
    var m: Motion
    var stage: Pose
    var world: M
    var chain: [M]
    var facing: Q
    var air: Float
  }

  private static func stand(_ joints: [RescueJoint], _ cue: Cue) -> Stand {
    let side = cue.side, near = -side
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 0, busy: Float = 0
    let attack = cue.beat?.side == side
    if let b = cue.beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 36, end)
      if attack || !b.targetsSelf {
        busy = smooth(b.age, 0, 25) * weight * (1 - smooth(b.impact, 22, 38))
        if b.knockout && !attack { busy = max(busy, smooth(b.impact, 0, 5)) }
      }
    }
    if cue.win > 0 { busy = max(busy, pulse(cue.win, 0, 8, 66, 80)) }
    if cue.emerge > -90 { busy = max(busy, 1 - smooth(cue.emerge, 30, 60)) }
    var m = Motion(cue.tick, 1 - busy)
    if let b = cue.beat {
      if !attack { m.react(b, weight) }
      else if b.move == .rollout || b.move == .dig || b.move == .fly || b.move == .dive
        || b.move == .waterfall || b.move == .surf || b.move == .rapidSpin || b.move == .flameWheel
      {
        // These stages carry the whole actor, some of them upside down.
        m.through = true
        let ball = smooth(b.age, 8, 40) * weight * (1 - smooth(b.impact, 16, 27))
        m.squash += 0.16 * ball
        m.coil += 0.95 * ball
        m.nod += 0.42 * ball
        m.tether -= 0.24 * ball
        m.lay += 0.9 * ball
        m.heat += 0.3 * ball
        m.grit = max(m.grit, ball)
        m.glare = max(m.glare, ball)
        let land = pulse(b.impact, 23, 28, 29, 37)
        m.squash += 0.18 * land
        m.splash += land
      } else if b.status { m.perform(b, weight) }
      else {
        switch b.move {
        case .rockThrow, .rockTomb, .rockSlide, .earthquake, .magnitude: m.heave(b, weight)
        default:
          if b.ranged { m.breathe(b, weight) } else { m.strike(b, weight) }
        }
      }
    }
    if cue.emerge > -90 {
      // Arrives as a falling ribbon, lands, and the splash closes over.
      let a = cue.emerge, end: Float = side > 0 ? 27 : 25
      let fall = pulse(a, 0, 12, end - 7, end + 1)
      let hit = pulse(a, end - 3, end + 2, end + 5, end + 19)
      let up = pulse(a, end + 9, end + 24, end + 28, end + 48)
      m.stretch += 0.26 * fall + 0.10 * up
      m.squash += -0.08 * fall + 0.36 * hit
      m.nod += 0.24 * fall + 0.20 * hit - 0.22 * up
      m.splash += 1.35 * hit
      m.ring = a - end
      m.heat += 0.3 * fall - 0.4 * hit + 1.2 * up
      m.flare += -0.3 * fall + 0.9 * up
      m.shut = max(m.shut, a < end + 9 ? 1 : 0)
      m.glare = max(m.glare, up)
      m.gape += 0.6 * up
      m.voice = .grin
    }
    if cue.win > 0 {
      m.victory(cue.win, gloat: cue.gloat)
      if cue.staged {
        // Added to the shared pose by the finish, after every rig has run.
        let c = cue.win
        let jump = sin(.pi * smooth(c, 13, 39))
        let dip = sin(.pi * smooth(c, 0, 15)) + 0.7 * sin(.pi * smooth(c, 37, 52))
        stage.tilt += 0.12 * (dip - jump)
        stage.lift += 0.28 * jump
      }
    }

    // Shared stages also lift a rigid actor to clear its own pitch and
    // bank. That part never leaves the ground here.
    let pad = 0.50 * abs(sin(stage.tilt)) + 0.24 * abs(stage.action.z)
    var air = max(0, stage.lift - pad)
    let forward = V2(0.8, -0.6) * side
    var lane = V(dot(stage.position, V2(forward.y, -forward.x)), 0, dot(stage.position, forward))
    if m.owns {
      lane = V(near * m.slip, 0, m.travel)
      air = 0
    }
    if cue.beat?.knockout == true && !attack { air *= 1 - smooth(cue.beat?.impact ?? 0, 20, 34) }
    if !attack || m.owns { m.pitch += 0.34 * max(-0.5, min(0.5, stage.tilt)) }
    else if !m.through { m.pitch += 0.30 * max(-0.5, min(0.5, stage.tilt)) }
    m.squash += 0.42 * max(0, stage.action.x) * (m.owns ? 0.3 : 1)
    let scale = max(0.12, stage.scale)
    air /= scale
    if m.through { air = 0 }
    let yaw = m.owns ? 0 : stage.yaw
    let world = m.through
      ? place(V(lane.x, stage.lift, lane.z), turn(0, stage.yaw, 0) * Q(angle: stage.tilt, axis: x), stage.scale)
      : place(lane, turn(0, yaw, 0), stage.scale)

    // Column. Lean each ring by its share so the bend stays round.
    let melt = min(0.92, max(0, m.melt))
    let height = max(0.17, min(1.4, (1 - m.squash) * (1 - 0.84 * melt)))
    let girth = 1 + 0.72 * (1 / sqrt(max(0.42, height)) - 1)
    let thin = 1 - 0.55 * max(0, m.stretch)
    let base: [(Float, Float, Float)] = [(0.10, 0.10, 0.10), (0.42, 0.40, 0.36), (0.80, 0.74, 0.70), (1, 1, 1)]
    let bow: [Float] = [-0.10, -0.62, -0.92, 0]
    let slide: [Float] = [0.10, 0.62, 0.86, 0]
    var chain = [M](), facing = Q(angle: 0, axis: y)
    var at = joints[10].pivot * V(1, height, 1) + V(0, air, -0.10 * m.tether)
    for i in 0..<4 {
      let j = joints[10 + i]
      let (p, w, r) = base[i]
      let q = turn(
        m.pitch * p + 0.62 * (m.coil * bow[i] + m.reach * slide[i]) + (i == 3 ? m.nod : 0),
        near * (m.twist * w + (i == 3 ? m.look : 0)),
        -near * (m.lean * [0.35, 1, 0.75, 0.2][i] + m.cock * r * (i == 3 ? 1 : 0.35)))
      // The shock climbs one ring every couple of frames.
      let s = m.shock - 1.8 * Float(i)
      let wave = pulse(s, 0, 3, 4, 9) - 0.55 * pulse(s, 6, 12, 13, 20) + 0.22 * pulse(s, 15, 21, 22, 29)
      let nudge = V(0, 0, -0.105 * wave * [0.4, 1, 0.8, 0.4][i] + (i == 3 ? m.blow : 0))
      let bulge = m.swell[i] * [0.10, 0.17, 0.21, 0.055][i]
      let ring = (i == 3 ? 1 + 0.30 * (girth - 1) + 0.24 * melt : girth * thin) + bulge
      let tall = i == 3 ? 1 - 0.30 * min(0.6, max(-0.3, m.squash)) - 0.66 * melt + 0.4 * bulge
        : height * (1 + m.stretch)
      chain.append(M(q).placed(at + nudge) * M(diagonal: SIMD4(ring, tall, ring, 1)).moved(-j.pivot))
      facing = q
      if i < 3 {
        let d = joints[11 + i].pivot - j.pivot
        at += q.act(V(d.x, d.y * height * (1 + 1.25 * m.stretch), d.z))
      }
    }
    // Keep the chin and both beads out of the turf when the column melts.
    var low: Float = 1
    for p in [V(0, 0.55, 0.78), V(0, 0.68, 0.84), V(0.21, 0.40, 0.62), V(-0.21, 0.40, 0.62), V(0, 0.60, 0.10)] {
      low = min(low, point(chain[3], p).y)
    }
    if low < 0.045 { chain[3].columns.3.y += 0.045 - low }
    return Stand(m: m, stage: stage, world: world, chain: chain, facing: facing, air: air)
  }

  private static func place(_ p: V, _ q: Q, _ scale: Float) -> M {
    M(q).placed(p) * M(diagonal: SIMD4(scale, scale, scale, 1))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 218, joints.count == 54, joints[0].name == "Slugma",
      joints[13].name == "Head", joints[23].name == "LLick", joints[53].name == "Chin4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let side: Float = event.ally.species == species ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = side > 0 ? finish?.cheer ?? 0 : 0
    let gloat = side < 0 && finish?.won == false && beat == nil
    var win = gloat ? 80 : cheer
    if cheer == 0, !gloat, let b = beat, b.knockout, b.side == side {
      win = max(0, (b.impact - (b.move == .absorb ? 80 : 36)) * 1.5)
    }
    var emerge: Float = -99
    if event.inBattle && beat == nil && win == 0 {
      emerge = side > 0 ? event.throwTime - 52 : event.foeThrow.map { Float($0) - 32 } ?? -99
      if emerge > 90 || emerge < 0 { emerge = -99 }
    }
    let cue = Cue(tick: event.tick, beat: beat, win: win, emerge: emerge,
                  staged: cheer > 0, gloat: gloat, side: side)
    return skin(joints, stand(joints, cue), stand(joints, cue.earlier(4)), stand(joints, cue.earlier(8)), -side)
  }

  private static func skin(
    _ joints: [RescueJoint], _ now: Stand, _ then: Stand, _ before: Stand, _ near: Float
  ) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let m = now.m, stage = now.stage, t = m.time
    // Undo the stage and stand on the lane instead.
    var base = matrix_identity_float4x4
    if !m.through && stage.scale > 0.02 {
      let forward = V2(0.8, -0.6) * -near
      let lane = V(dot(stage.position, V2(forward.y, -forward.x)), stage.lift, dot(stage.position, forward))
      let unpitch = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
      let undo = M(diagonal: SIMD4(V(repeating: 1 / stage.scale), 1)) * M(unpitch).moved(-lane)
      base = undo * now.world
    }

    // Skirt. Each lobe wells up and sinks in turn, tail to chin, which is
    // all the walking this animal does. Its rim never lifts by itself.
    let splash = m.splash
    let flat = 1 - 0.42 * m.pool
    func peel(_ grip: Float) -> Float {
      let a = now.air - grip
      return a > 0 ? a * a / (a + 0.7 * grip) : 0
    }
    let pace = 1.35 * t - 3.1 * (m.owns ? m.travel : 0)
    let still = 1 - smooth(now.air, 0.03, 0.14)
    out[0] = base * frame(.zero, V(0, peel(0.07), -0.2 * m.tether), scale: V(1 + 0.10 * m.pool, 1, 1 + 0.10 * m.pool))
    let grips: [Float] = [0.045, 0.21, 0.06, 0.10, 0.15, 0.06, 0.10, 0.15]
    let drags: [Float] = [0.05, 1, 0.02, 0.24, 0.62, 0.02, 0.24, 0.62]
    for i in 1...8 {
      let v = joints[i].pivot
      let ray = normalize(V(v.x, 0, v.z))
      let order = 2.5 * v.z + 0.35 * near * ray.x
      let swell = sin(pace - order) * m.creep * still
      let a = m.ring - 3 * (1 - ray.z)
      let wave = pulse(a, 0, 4, 5, 11) - 0.5 * pulse(a, 6, 12, 13, 21) + 0.2 * pulse(a, 14, 20, 21, 28)
      let flow = 0.018 * swell + 0.105 * splash + 0.040 * wave * min(1, abs(splash) + 0.3) + 0.19 * m.pool
      var shift = ray * (flow - 0.10 * (1 - still)) + V(0, peel(grips[i - 1]), -m.tether * drags[i - 1])
      if i == 2 { shift.x += near * 0.24 * m.wag }
      if i == 5 || i == 8 { shift.x += near * 0.08 * m.wag }
      if i == 1 || i == 3 || i == 6 {
        // Rearing drags the chin of the skirt back under the chest.
        shift.z -= 0.10 * m.heel
      }
      let puffed = max(0.35, (1 + 0.42 * swell + 0.30 * splash + 0.45 * wave * min(1, abs(splash))) * flat)
      out[i] = base * frame(v, shift, scale: V(1 + 0.05 * swell, puffed, 1 + 0.05 * swell))
    }
    let rump = joints[9].pivot
    let squat = (1 - m.squash) * (1 - 0.60 * min(0.92, m.melt))
    let hind = V(near * 0.13 * m.wag, 0.5 * now.air + 0.5 * peel(0.21) + rump.y * (squat - 1), -0.62 * m.tether)
    out[9] = base * frame(rump, hind, turn(-0.10 * m.tether, near * (0.10 * m.twist - 0.16 * m.wag), 0),
                          scale: V(1 - 0.18 * max(0, m.tether), max(0.3, squat * (1 + 0.10 * m.swell.x)), 1 + 0.10 * m.tether))
    for i in 0..<4 { out[10 + i] = base * now.chain[i] }

    func child(_ i: Int, _ q: Q = Q(angle: 0, axis: V(0, 1, 0)), _ delta: V = .zero, _ scale: V = V(repeating: 1)) {
      let j = joints[i]
      out[i] = out[j.parent] * frame(j.pivot, delta, q, scale: scale)
    }
    let gape = min(1, max(0, m.gape)), puff = min(1.1, max(0, m.puff))
    child(14, turn(-0.20 * gape + 0.05 * puff, 0, 0), V(0, 0.020 * gape, -0.02 * gape),
          V(1 + 0.13 * puff - 0.03 * gape, 1 + 0.07 * puff, 1 + 0.05 * puff))
    child(15, turn(0.62 * gape, 0, 0), V(0, -0.070 * gape - 0.012 * puff, 0.015 * gape + 0.02 * puff),
          V(1 + 0.05 * puff - 0.06 * gape, 1, 1))

    // How far a point on the head has traveled, seen from the head.
    let local = (Q(rotation(now.world)) * now.facing).inverse
    func trail(_ p: V, _ old: Stand) -> V {
      let d = point(old.world * old.chain[3], p) - point(now.world * now.chain[3], p)
      let v = local.act(d)
      return v / (1 + 1.6 * length(v))
    }
    let plumb = local.act(V(0, -1, 0))
    let wide = 1 + 0.10 * m.wide - (m.wince > 0.5 || m.shut > 0.5 ? 0.02 : 0)

    let mood = m.shut > 0.5 ? 4 : m.wince > 0.5 ? 5 : m.droop > 0.5 ? 3 : m.glare > 0.45 ? 2 : m.joy > 0.5 ? 1 : 0
    let speech = gape > 0.14 ? (m.voice == .grin ? 1 : m.voice == .round ? 2 : 3) : m.grit > 0.45 ? 4 : 0
    let inside = point(out[13], V(0, 0.80, 0.30))
    var hidden = M(diagonal: .zero)
    hidden.columns.3 = SIMD4(inside, 1)

    for (k, i) in [16, 24].enumerated() {
      let s: Float = k == 0 ? 1 : -1
      child(i, Q(angle: 0, axis: y), .zero, V(repeating: wide))
      for e in 0..<6 { out[32 + 2 * e + k] = e == mood ? out[i] : hidden }

      // Heavy beads on short strings. Hang plumb, swing late, stretch when
      // the lip is snatched away and flatten when it stops.
      let root = joints[i + 1].pivot
      let a = trail(root, then), b = trail(root, before)
      let hang = 0.62 * V(plumb.x, 0, plumb.z)
      func swing(_ d: V, _ gain: Float) -> Q {
        turn(max(-1.05, min(0.95, -gain * d.z - hang.z * 0.55)), 0, max(-0.9, min(0.9, gain * d.x + hang.x * 0.55)))
      }
      let jiggle = 0.045 * sin(1.72 * t + s * 0.6 - 1.5)
      let pull = max(-0.28, min(0.55, -1.5 * a.y))
      child(i + 1, swing(a, 2.6) * turn(jiggle, 0, s * 0.03), .zero, V(1 - 0.22 * pull, 1 + 0.75 * pull, 1 - 0.22 * pull))
      child(i + 2, swing(b - a, 2.2), .zero, V(repeating: 1 + 0.06 * sin(1.72 * t - 2.2)))

      // Flames lean away from where the head is going. Each tongue licks
      // on its own beat, and the tips run ahead of nothing.
      let c = joints[i + 3].pivot
      let u = trail(c, then), v = trail(c, before)
      let heat = max(-0.85, min(1.7, m.heat))
      let life = 0.55 + 0.45 * max(0, min(1.4, heat + 0.4))
      func lick(_ rate: Float, _ phase: Float) -> Float {
        let q = rate * t + phase + s * 1.1
        return (0.6 * sin(q) + 0.4 * sin(1.618 * q + 0.9 * sin(0.5 * q))) * life
      }
      let flare = max(-0.8, min(1.4, m.flare)), lay = m.lay
      let grow = 1 + 0.17 * heat
      child(i + 3, turn(1.1 * u.z - 0.30 * lay + 0.045 * lick(3.1, 0), 0, -s * (0.15 * flare - 0.10 * lay) - 0.9 * u.x),
            .zero, V(1, 1 + 0.10 * heat, 1))
      child(i + 4, turn(1.4 * v.z - 0.22 * lay + 0.13 * lick(5.3, 0.7), 0, s * (0.16 * flare) - 1.2 * v.x + 0.10 * lick(4.4, 2)),
            .zero, V(1, grow + 0.07 * lick(6.1, 1.2), 1))
      child(i + 5, turn(1.2 * v.z + 0.10 * lick(4.7, 2.4), -s * 0.24 * lay, -s * 0.24 * flare - 1.1 * v.x + 0.12 * lick(5.6, 3)),
            .zero, V(grow + 0.08 * lick(5.9, 0.4), 1, 1))
      child(i + 6, turn(1.5 * u.z - 0.30 * lay + 0.08 * lick(3.9, 1.6), 0, -s * 0.13 * flare - 1.3 * u.x + 0.07 * lick(4.2, 0.3)),
            .zero, V(1, grow, 1))
      child(i + 7, turn(1.6 * v.z - 0.14 * lay + 0.17 * lick(5.1, 0.9), 0, -s * 0.10 * flare - 1.5 * v.x + 0.15 * lick(5.7, 2.2)),
            .zero, V(1, grow + 0.10 * lick(6.7, 1.9), 1))
    }
    for e in 0..<5 {
      out[44 + 2 * e] = e == speech ? out[14] : hidden
      out[45 + 2 * e] = e == speech ? out[15] : hidden
    }
    return out
  }

  private static func rotation(_ m: M) -> simd_float3x3 {
    func axis(_ c: SIMD4<Float>) -> V {
      let v = V(c.x, c.y, c.z)
      return length(v) > 0 ? normalize(v) : v
    }
    return simd_float3x3(axis(m.columns.0), axis(m.columns.1), axis(m.columns.2))
  }
}

extension simd_float4x4 {
  // Move the origin of a rotation, before or after it applies.
  fileprivate func placed(_ p: SIMD3<Float>) -> simd_float4x4 {
    var m = self
    m.columns.3 = SIMD4(p, 1)
    return m
  }
  fileprivate func moved(_ p: SIMD3<Float>) -> simd_float4x4 {
    var m = self
    m.columns.3 = self * SIMD4(p, 1)
    return m
  }
}
