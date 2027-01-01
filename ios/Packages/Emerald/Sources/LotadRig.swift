import simd

// Regular #270, Emerald actor 295, on the 39 joint bind from skin270. All
// choreography is in attack-lane coordinates (+X camera side, +Z opponent)
// and mirrored for the player's side. Mirror the performance, never the bind.
// Lotad is a ferry with a blank stare: six stubby feet that patter in two
// sets of three, and a lily pad it balances like a full tray. The pad is the
// expressive part. It arrives late, rings after every stop, is pulled down
// like a cap brim to hide or sleep, and is what it hits you with.
enum LotadRig {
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

  // A struck tray: silent before the blow, then ringing down to nothing.
  private static func ring(_ t: Float, _ start: Float, _ rate: Float, _ fade: Float) -> Float {
    let a = t - start
    return a <= 0 ? 0 : sin(a * rate) * exp(-a * fade)
  }

  // Feet in order: near fore, far fore, near mid, far mid, near hind, far
  // hind. Near fore, far mid and near hind swing together.
  private static func tripod(_ i: Int) -> Bool { i == 0 || i == 3 || i == 4 }

  private struct Stance {
    // Body travel from the mark, and the prints it leaves. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 6)
    var heading: Float = 0
    var footing: [Float] = Array(repeating: 0, count: 6)
    var splay: Float = 0
    var shift = V(0, 0.052, 0)
    // Pitch, turn and bank. The body is in the world, the rest on the body.
    var body = V.zero
    var face = V.zero
    var rump = V.zero
    var squash: Float = 0
    var belly: Float = 0
    var pad = V.zero
    var spin: Float = 0
    // Edge of the pad: all round, over the eyes, at the slit, near minus far.
    // Positive droops, negative cups.
    var droop: Float = 0
    var brim: Float = 0
    var slit: Float = 0
    var list: Float = 0
    // Bill raised off the painted mouth, its tip, its corners and the eyes.
    var bill: Float = 0
    var tip: Float = 0
    var grin: Float = 0
    var pop: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 739)
      let clock = Float(tick)
      let calm = 0.45 + 0.55 * quiet
      // Slow, deep breaths. The pad rides them a moment behind.
      let breath = sin(clock * 0.062)
      squash = -0.014 * breath * calm
      belly = 0.045 * breath * calm
      droop = 0.022 * sin(clock * 0.062 - 0.9) * calm
      tip = 0.03 * sin(clock * 0.062 - 0.5) * calm
      guard quiet > 0 else { return }

      // The water in the tray runs to one side. It shuffles under it, first
      // one set of three feet, then the other, until the pad is level.
      let slop = pulse(t, 26, 50, 66, 92) * quiet
      let over = pulse(t, 74, 96, 108, 132) * quiet
      pad += V(0.03, 0, -0.115) * slop + V(-0.02, 0, 0.085) * over
      list += 0.10 * slop - 0.08 * over
      let side = 0.075 * (smooth(t, 44, 68) - smooth(t, 88, 112)) * quiet
      let going = phase(t, 44, 68), coming = phase(t, 88, 112)
      track.x += side
      body.z += -0.035 * slop + 0.045 * over
      for i in 0..<6 {
        let a = LotadRig.stride(going, 2, i), b = LotadRig.stride(coming, 2, i)
        paw[i].x += 0.075 * (a.x - b.x) * quiet
        paw[i].y += 0.042 * (a.y + b.y) * quiet
      }
      pad.z += 0.06 * LotadRig.ring(t, 112, 0.23, 0.035) * quiet

      // Something is odd. The whole ferry tips to look, thinks, forgets
      // what it was, and tips the other way in one go.
      let ask = pulse(t, 182, 204, 236, 246) * quiet
      let wonder = pulse(t, 238, 250, 284, 306) * quiet
      body += V(-0.05, 0.16, 0.135) * ask + V(-0.04, -0.12, -0.125) * wonder
      pad.z += (-0.07 * ask + 0.07 * wonder)
      pad.z += 0.07 * LotadRig.ring(t, 250, 0.26, 0.05) * quiet
      paw[1].y += 0.05 * LotadRig.arc(LotadRig.phase(t, 186, 202)) * quiet
      paw[0].y += 0.05 * LotadRig.arc(LotadRig.phase(t, 239, 252)) * quiet
      grin -= 0.25 * ask

      // A drip on the brim. It bounces, the eyes go wide, the head tips
      // back to look for the next one, and waits with the bill half open.
      let plop = LotadRig.ring(t, 356, 0.42, 0.085) * quiet
      brim += 0.55 * plop
      pad.x += 0.05 * plop
      squash += 0.05 * plop
      // Take the first drop through the six feet. Let the brim ring on its own.
      shift.y -= 0.018 * pulse(t, 356, 359, 359, 365) * quiet
      pop += 0.16 * pulse(t, 357, 361, 372, 396) * quiet
      let gaze = pulse(t, 376, 402, 446, 470) * quiet
      body.x -= 0.15 * gaze
      shift.z -= 0.02 * gaze
      brim -= 0.34 * gaze
      bill += 0.13 * gaze
      let second = LotadRig.ring(t, 438, 0.42, 0.10) * quiet
      brim += 0.34 * second
      bill += 0.07 * pulse(t, 438, 441, 444, 456) * quiet
      grin += 0.55 * pulse(t, 442, 456, 486, 512) * quiet

      // A wave of little stamps from front to back, and a wriggle to seat
      // the pad again. All six prints stay where they were.
      let settle = pulse(t, 556, 566, 640, 660) * quiet
      for beat in [Float(562), 600] {
        for i in 0..<6 {
          let start = beat + Float(i / 2) * 8 + Float(i % 2) * 4
          let u = phase(t, start, start + 11)
          paw[i].y += 0.058 * LotadRig.arc(u) * quiet
          body.z += (i % 2 == 0 ? 0.024 : -0.024) * LotadRig.arc(u) * quiet
          body.x += (Float(1 - i / 2) * -0.016) * LotadRig.arc(u) * quiet
        }
      }
      rump.y += 0.13 * sin((t - 556) * 0.36) * settle
      spin += 0.10 * sin((t - 562) * 0.36) * settle
      grin += 0.4 * settle
    }

    mutating func coil(_ w: Float) {
      squash += 0.17 * w
      shift.y -= 0.050 * w
      belly -= 0.10 * w
      splay += 0.035 * w
      droop += 0.10 * w
    }

    // Eight or more quick steps, never a run. Prints stay put under the
    // body while the other three feet catch up.
    mutating func patter(to end: V, _ u: Float, steps: Float, lift: Float) {
      guard u > 0 else { return }
      let from = track
      track += (end - from) * u
      let busy = LotadRig.pulse(u, 0, 0.12, 0.88, 1)
      for i in 0..<6 {
        let s = LotadRig.stride(u, steps, i)
        paw[i] += (end - paw[i]) * s.x
        paw[i].y += lift * s.y
      }
      let sway = sin(2 * .pi * u * steps) * busy
      body.z += 0.050 * sway
      pad.z -= 0.045 * sway
      shift.y += 0.010 * abs(sway)
    }

    // Everything leaves the ground, front feet first, hind feet last.
    mutating func hop(to end: V, _ u: Float, height: Float, rock: Float) {
      guard u > 0 else { return }
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * LotadRig.arc(u)
      for i in 0..<6 {
        let row: Float = 0.045 * Float(rock < 0 ? 2 - i / 2 : i / 2)
        let a = LotadRig.phase(u, row, row + 0.90)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + 0.035) * LotadRig.arc(a)
      }
      splay -= 0.03 * LotadRig.arc(u)
      body.x -= rock * sin(2 * .pi * u)
      droop += 0.24 * sin(2 * .pi * u) * min(1, height * 5)
    }

    // Contact is a scoop with the front of the pad, driven by all six feet.
    mutating func ram(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let heavy = b.move == .headbutt || b.move == .facade || b.move == .bodySlam || b.move == .doubleEdge
      let delay: Float = b.move == .facade ? 7 : b.move == .headbutt ? 6 : b.move == .pursuit ? 7 : 4
      let set = 1 - smooth(b.age, 211, 262)
      let struck = b.contact ?? 0
      let before = wait * (1 - smooth(b.missed ? -1 : struck, 0, 5)) * set
      let rush = b.move == .quickAttack
      let start: Float = rush ? 72 : 78, end: Float = rush ? 126 : 172

      // Back up three steps, tip the tray back, stamp, and go.
      let load = pulse(t, 6, 34, start - 6, start + 22) * before
      patter(to: V(0, 0, -0.16), phase(t, 10, 40), steps: 2, lift: 0.045)
      let stamp = (arc(phase(t, 46, 56)) + arc(phase(t, 58, 68))) * before
      paw[0].y += 0.075 * stamp
      body.z -= 0.05 * stamp
      coil(0.75 * load)
      body.x -= 0.10 * load
      pad.x -= 0.10 * load
      brim -= 0.28 * load
      patter(to: V(0, 0, heavy ? 0.36 : 0.46), phase(t, start, end), steps: rush ? 4 : 6, lift: 0.075)
      let charge = pulse(t, start, start + 16, end - 8, end + 10) * before
      let hold = smooth(t, end - 12, end + 8) * before
      body.x += 0.13 * charge + 0.10 * hold
      brim += 0.12 * charge - 0.10 * hold
      coil(0.55 * hold)
      shift.z += 0.012 * sin(t * 0.55) * hold

      // Into the target with the leading rim, then up and off it again.
      // The opponent's Tackle holds its damage back five frames.
      let early = b.move == .tackle && b.side < 0 && !b.missed
      let drive = early ? phase(b.contact ?? 0, 0, 5) : phase(h, 0, delay)
      hop(to: V(0, 0, heavy ? 0.76 : 0.73), drive, height: 0.07, rock: 0.05)
      let blow = smooth(drive, 0.2, 1) * (1 - smooth(h, delay + 2, delay + 10))
      body.x += 0.40 * blow
      pad.x += 0.17 * blow
      squash -= 0.05 * blow
      brim -= 0.26 * pulse(h, delay - 1, delay + 1, delay + 2, delay + 9)
      droop += 0.18 * LotadRig.ring(h, delay, 0.62, 0.12)
      grin -= 0.6 * max(hold, blow)
      let back = phase(h, delay + 4, 28)
      hop(to: .zero, back, height: 0.17, rock: -0.13)
      land(h, 28)
      retreat(b, h)
    }

    // Just a lily pad. Creeps up beneath its own brim, stops dead, and then
    // it is all eyes and bill.
    mutating func astonish(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let set = 1 - smooth(b.age, 211, 262)
      let before = wait * (1 - smooth(h, 0, 3)) * set
      let hide = smooth(t, 8, 34) * before
      let creep = max(phase(t, 44, 82) * 0.42, 0.42 * smooth(t, 81, 82) + 0.58 * phase(t, 104, 150))
      coil(1.15 * hide)
      brim += 0.70 * hide
      droop += 0.13 * hide
      pad.x += 0.05 * hide
      patter(to: V(0, 0, 0.70), creep, steps: 7, lift: 0.034)
      // A peep from under the brim halfway there.
      let peep = pulse(t, 86, 92, 98, 104) * before
      brim -= 0.52 * peep
      body.x -= 0.09 * peep

      hop(to: V(0, 0, 1.24), phase(h, 0, 5), height: 0.12, rock: -0.03)
      let boo = pulse(h, 0, 3, 11, 19)
      body.x -= 0.17 * boo
      shift.y += 0.055 * boo
      squash -= 0.13 * boo
      brim -= 0.62 * boo
      droop -= 0.22 * boo
      bill += 0.46 * boo
      tip += 0.22 * boo
      pop += 0.36 * boo
      let wave = sin(h * 0.95) * pulse(h, 3, 5, 11, 15)
      for i in 0..<2 {
        paw[i].y += (0.17 + (i == 0 ? 0.05 : -0.05) * wave) * pulse(h, 1, 4, 12, 17)
        paw[i].z += 0.05 * boo
      }
      pad.z += 0.07 * wave
      hop(to: .zero, phase(h, 11, 30), height: 0.13, rock: -0.10)
      land(h, 30)
      grin += 0.8 * pulse(h, 24, 29, 34, 37)
      retreat(b, h)
    }

    private mutating func land(_ h: Float, _ home: Float) {
      coil(0.75 * LotadRig.pulse(h, home - 3, home, home + 1, 37))
      let settle = 1 - smooth(h, 33, 37)
      pad.x += 0.10 * LotadRig.ring(h, home, 0.5, 0.12) * settle
    }

    // A miss or a silent result walks home. Never wait at the target.
    private mutating func retreat(_ b: BattleBeat, _ h: Float) {
      let abort = b.missed ? LotadRig.phase(b.age, 97, 143) : LotadRig.phase(b.age, 211, 262)
      guard abort > 0 && h < 0 else { return }
      patter(to: .zero, abort, steps: 5, lift: 0.06)
      let shake = sin(abort * 26) * LotadRig.pulse(abort, 0.1, 0.25, 0.55, 0.85)
      spin += 0.16 * shake
      body.z += 0.05 * shake
    }

    // Absorb and the two drains. The tray becomes a dish: rim up, face of it
    // turned to the target, and every gulp travels down through the body.
    mutating func drink(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let set = pulse(a, 10, 48, 400, 424) * w
      let pull = min(1, max(0, b.force)) * w
      let gulp = sin(a * 0.21)
      let swallow = sin(a * 0.21 - 1.1)
      coil(0.55 * set)
      splay += 0.03 * set
      droop -= 0.30 * set + (0.10 + 0.13 * gulp) * pull
      pad.x += 0.13 * set + 0.02 * gulp * pull
      body.x += 0.13 * set
      brim += 0.16 * set
      squash -= 0.055 * swallow * pull
      belly += 0.16 * swallow * pull
      bill += (0.05 + 0.05 * swallow) * pull
      for i in 0..<6 {
        let u = phase(a, 14 + Float(i) * 4, 26 + Float(i) * 4)
        paw[i].y += 0.05 * LotadRig.arc(u) * w
      }
      // Full up: a contented wobble once the light has arrived.
      let last: Float = b.move == .absorb ? 88 : 20
      let full = pulse(b.impact, last - 12, last, last + 16, last + 40) * w
      squash += 0.05 * LotadRig.ring(b.impact, last, 0.4, 0.05) * w
      grin += 1.0 * full
      body.z += 0.06 * sin(b.impact * 0.3) * full
    }

    // Growl, and everything that leaves by the bill or off the pad.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let growl = b.move == .growl || b.move == .supersonic || b.move == .screech || b.move == .roar
      let leaf = b.move == .magicalLeaf || b.move == .bulletSeed || b.move == .solarBeam || b.move == .swift
      let voice = min(1, max(0, b.force)) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 4, 9, 27)
      let load = pulse(a, 8, 38, 50, 74) * w
      let out = max(voice * (1 - 0.7 * load), shot)
      coil(0.75 * load)
      shift.z -= 0.05 * load
      body.x -= 0.13 * load
      belly += 0.30 * load - 0.12 * out
      brim += 0.10 * load
      let step = LotadRig.arc(phase(a, 62, 78)) * w
      paw[0].y += 0.075 * step
      paw[1].y += 0.060 * step
      shift.z += 0.055 * out
      if growl {
        // More of a quack. Bill flapping, tray rattling.
        let quack = max(0, sin(a * 0.44)) * out
        let rattle = sin(a * 0.88) * out
        body.x += 0.05 * out - 0.06 * quack
        bill += 0.10 * out + 0.26 * quack
        tip += 0.12 * quack
        brim -= 0.14 * out + 0.10 * quack
        droop += 0.045 * rattle
        pad.z += 0.022 * rattle
        grin -= 0.35 * out
      } else if leaf {
        // Tip the tray at them and let it go off the front edge.
        body.x += 0.19 * out
        pad.x += 0.14 * out
        droop -= 0.26 * load + 0.10 * out
        brim += 0.22 * out + 0.05 * sin(a * 0.7) * out
        grin -= 0.4 * out
      } else {
        let jet = sin(a * 0.9) * out
        body.x -= 0.07 * out
        bill += 0.33 * out + 0.018 * jet
        tip += 0.10 * out
        brim -= 0.36 * out
        droop -= 0.06 * out + 0.02 * jet
        pop += 0.08 * out
        shift.z += 0.006 * jet
      }
    }

    // Round on the spot on tripod feet, rolling the tray to every quarter
    // of the sky, then holding it up and waiting for what falls.
    mutating func dance(_ a: Float, _ end: Float, _ w: Float) {
      let go = phase(a, 18, 78), home = phase(a, end - 84, end - 30)
      let twirl = 2 * Float.pi
      heading = twirl * 0.5 * (go + home)
      let moving = pulse(a, 14, 26, 70, 86) + pulse(a, end - 88, end - 76, end - 38, end - 22)
      for i in 0..<6 {
        let s = LotadRig.stride(go, 4, i), r = LotadRig.stride(home, 4, i)
        footing[i] = twirl * 0.5 * (s.x + r.x)
        paw[i].y += 0.085 * (s.y + r.y) * w
      }
      let roll = a * 0.21
      pad += V(0.13 * cos(roll), 0, 0.13 * sin(roll)) * (moving * w)
      body += V(-0.05 * cos(roll), 0, -0.05 * sin(roll)) * (moving * w)
      shift.y += 0.022 * abs(sin(a * 0.21)) * moving * w
      let offer = pulse(a, 72, 94, end - 94, end - 78) * w
      body.x -= 0.16 * offer
      droop -= 0.30 * offer
      bill += 0.16 * offer
      grin += 0.8 * max(offer, 0.6 * moving * w)
      let drops = LotadRig.ring(a, 98, 0.42, 0.08) + LotadRig.ring(a, 112, 0.42, 0.08)
      brim += 0.20 * drops * offer
    }

    // Protect and its like. Flat to the ground, rim pulled down all round.
    mutating func shelter(_ a: Float, _ end: Float, _ w: Float) {
      let down = pulse(a, 10, 30, end - 52, end - 18) * w
      let brace = LotadRig.ring(a, 30, 0.5, 0.06) * w
      coil(1.25 * down)
      droop += 0.42 * down + 0.10 * brace
      brim += 0.22 * down
      slit += 0.10 * down
      squash += 0.05 * brace
      let peek = pulse(a, end - 84, end - 74, end - 62, end - 52) * w
      brim -= 0.60 * peek
      body.x -= 0.07 * peek
      pop += 0.12 * peek
    }

    // Down on its belly, brim over its eyes. The pad does the snoring.
    mutating func doze(_ a: Float, _ end: Float, _ w: Float) {
      let nod = LotadRig.arc(phase(a, 10, 30)) * w
      let down = pulse(a, 26, 58, end - 46, end - 12) * w
      let snore = sin((a - 58) * 0.115) * down
      body.x += 0.10 * nod
      coil(1.3 * down)
      splay += 0.05 * down
      brim += 0.72 * down + 0.09 * snore
      droop += 0.12 * down
      belly += 0.12 * snore
      squash -= 0.035 * snore
      body.z += 0.05 * down
      bill += 0.05 * max(0, snore)
      let wake = pulse(a, end - 42, end - 34, end - 26, end - 10) * w
      pop += 0.18 * wake
      brim -= 0.30 * wake
    }

    mutating func court(_ a: Float, _ end: Float, _ w: Float) {
      let on = pulse(a, 14, 36, end - 50, end - 18) * w
      let sway = sin((a - 14) * 0.13)
      body += V(-0.04, 0.10 * sway, 0.11 * sway) * on
      pad.z -= 0.13 * sway * on
      spin -= 0.24 * sway * on
      for i in 0..<6 {
        let lead = (i % 2 == 0) == (sway < 0)
        if lead { paw[i].y += 0.045 * sway * sway * on * (i / 2 == 1 ? 0 : 1) }
      }
      brim += 0.26 * pulse(a, 70, 80, 88, 100) * w
      grin += 1.0 * on
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Skitters sideways out from under its own pad, which catches up.
        let out = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<6 {
          let s = LotadRig.stride(out, 2, i), r = LotadRig.stride(back, 3, i)
          paw[i] = far * (s.x - r.x)
          paw[i].y = 0.085 * (s.y + r.y)
        }
        let lean: Float = far.x < 0 ? 1 : -1
        let dash = LotadRig.arc(out) - 0.7 * LotadRig.arc(back)
        body.z += 0.13 * lean * dash
        pad.z -= 0.15 * lean * dash
        coil(0.6 * pulse(b.age, 80, 88, 92, 104))
        pad.z += 0.11 * lean * LotadRig.ring(b.age, 84, 0.45, 0.10)
        pop += 0.22 * pulse(b.age, 46, 54, 80, 100)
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
      let ease = 1 - smooth(h, 29, 37)
      let brace = smooth(b.performanceAge, 40, 104) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let blow = pulse(t, 0, 4, 5, 13) * ease
      let stagger = pulse(t, 9, 15, 17, 27) * ease
      // Stares straight at it coming, sinking a little.
      coil(0.45 * brace + 0.55 * press + 0.7 * stagger)
      brim += 0.10 * brace
      body.x += 0.05 * press
      brim += 0.36 * press
      droop += 0.16 * press + 0.05 * sin(b.age * 0.8) * press
      // Squeezed front to back, and the pad snaps forward over its face.
      squash -= 0.10 * blow
      body += V(-0.27, 0.16, -0.13) * blow + V(0.11, -0.05, 0.08) * stagger
      face.x -= 0.03 * blow
      pad += V(0.09, 0, 0.09) * blow
      brim += 0.50 * pulse(t, 2, 6, 8, 15) * ease
      droop += 0.22 * LotadRig.ring(t, 1, 0.55, 0.09) * ease
      pad.z += 0.13 * LotadRig.ring(t, 3, 0.48, 0.08) * ease
      bill += 0.26 * blow
      grin -= 0.8 * max(blow, stagger, press)
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown, skid to those prints,
        // hold through the stagger, then patter home.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = LotadRig.lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        for i in 0..<6 {
          let row = Float(i / 2) * 0.10
          let u = phase(out, row, row + 0.8)
          let r = LotadRig.stride(home, 2, i)
          paw[i] = mark * (smooth(u, 0, 1) - r.x)
          paw[i].y = ((i < 2 ? 0.13 : 0.075) * LotadRig.arc(u) + 0.055 * r.y) * hop + air
        }
        track.y = 0.05 * LotadRig.arc(out) * hop + air
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Two sets of three feet disagree, then all six slide outwards. It lands
    // on its belly, and the pad wilts down over it in its own time.
    mutating func faint(_ t: Float) {
      let reel = pulse(t, 7, 11, 15, 20)
      let drop = smooth(t, 14, 24)
      let thud = LotadRig.ring(t, 24, 0.55, 0.13)
      let wilt = smooth(t, 23, 41)
      let keep = 1 - smooth(t, 8, 22)
      body *= keep
      body.z += 0.15 * sin((t - 7) * 0.5) * reel + 0.085 * drop + 0.03 * thud
      body.x += 0.045 * drop
      face *= keep
      pad *= keep
      pad += V(0.07, 0, 0.055) * wilt
      pad.x += 0.06 * thud
      for i in 0..<6 {
        paw[i].y += 0.05 * LotadRig.arc(phase(t, tripod(i) ? 7 : 11, tripod(i) ? 13 : 17))
      }
      shift.y += (-0.10 - shift.y) * drop
      squash += (0.23 - squash) * drop - 0.07 * thud
      belly *= keep
      splay += (0.17 - splay) * drop
      droop = droop * keep - 0.16 * pulse(t, 17, 21, 23, 27) + 0.20 * wilt + 0.13 * thud
      brim = brim * keep + 0.40 * wilt
      slit += 0.22 * wilt
      bill = bill * keep + 0.10 * drop
      tip *= keep
      grin = grin * keep - 0.7 * drop
    }

    // For the trainer it jumps clear of the ground and the pad spins like a
    // plate while the feet pedal. After a knockout, a patter on the spot.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      grin += 1.1 * smooth(t, 3, 12) * w
      if jump {
        let u = phase(t, 13, 39), fly = LotadRig.arc(u) * w
        coil(pulse(t, 0, 8, 11, 16) * w)
        track.y += 0.34 * fly
        spin += 2 * .pi * smooth(t, 12, 58)
        for i in 0..<6 {
          let pedal = sin(t * 0.62 + (tripod(i) ? 0 : .pi))
          paw[i].y += (0.34 + 0.02 * Float(i / 2) + 0.055 * pedal) * fly
          paw[i].z += 0.075 * cos(t * 0.62 + (tripod(i) ? 0 : .pi)) * fly
        }
        body.x -= 0.15 * fly
        droop += 0.20 * sin(2 * .pi * u) * w
        bill += 0.20 * fly
        pop += 0.10 * fly
        coil(0.85 * pulse(t, 36, 40, 41, 50) * w)
        droop += 0.14 * LotadRig.ring(t, 39, 0.5, 0.09) * w
      }
      let first: Float = jump ? 50 : 4, last: Float = jump ? 76 : 64
      let feet = phase(t, first, last)
      let on = pulse(t, first, first + 5, last - 6, last) * w
      let count: Float = jump ? 3 : 6
      for i in 0..<6 {
        paw[i].y += 0.075 * LotadRig.stride(feet, count, i).y * w
      }
      let sway = sin(2 * .pi * feet * count)
      body.z += 0.085 * sway * on
      pad.z -= 0.105 * sway * on
      shift.y += 0.020 * abs(sway) * on
      if !jump {
        body.x -= 0.08 * on
        bill += 0.13 * max(0, sin(t * 0.4)) * on
      }
    }

    // Floats down under the pad with its feet pedalling, sits down hard,
    // and the pad arrives a moment later.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let fall = 1 - smooth(t, -4, 1)
      droop -= 0.42 * fall
      shift.y += 0.04 * fall
      squash -= 0.10 * fall
      pop += 0.16 * fall
      splay += 0.03 * fall
      for i in 0..<6 {
        let pedal = sin(t * 0.7 + (tripod(i) ? 0 : .pi))
        paw[i].y += (0.055 + 0.045 * pedal) * fall
      }
      body.z += 0.07 * sin(t * 0.31) * fall
      let land = pulse(t, -2, 2, 4, settle + 7)
      coil(1.25 * land)
      droop += 0.46 * LotadRig.ring(t, 1, 0.36, 0.085)
      brim += 0.40 * pulse(t, 2, 6, 10, 19)
      pad.x += 0.08 * LotadRig.ring(t, 1, 0.36, 0.07)
      // Pushes the brim back up and has a look at where it is.
      let look = pulse(t, 20, 27, 44, 60)
      body.x -= 0.10 * look
      brim -= 0.22 * look
      pop += 0.14 * pulse(t, 20, 25, 34, 48)
      body.y += 0.15 * sin((t - 24) * 0.17) * look
    }
  }

  // Progress and lift of one foot in a walk of n double steps.
  private static func stride(_ u: Float, _ n: Float, _ i: Int) -> SIMD2<Float> {
    let x = min(1, max(0, u)) * n
    let k = min(n, x.rounded(.down))
    let f = x - k
    let swing = tripod(i) ? phase(f, 0, 0.52) : phase(f, 0.48, 1)
    return SIMD2((k + smooth(swing, 0, 1)) / n, arc(swing))
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The pad
  // and its edge follow the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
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
    var busy = pulse(cheer, 0, 9, 68, 81)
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
      if b.knockout && b.side == actor { busy = max(busy, smooth(b.impact, 20, 30)) }
    } else if event.inBattle && cheer == 0 {
      let t = entry(event, hero) - lag
      if entering(event, hero) { busy = max(busy, 1 - smooth(t, 52, 76)) }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    out.yaw = root.yaw * motion
    if let b = shot {
      if b.side == actor {
        out.yaw = 0
        let end = b.statusDuration
        switch b.move {
        case .rest: out.stance.doze(b.age, end, weight)
        case .rainDance, .sunnyDay, .swordsDance, .hail, .healBell:
          out.stance.dance(b.age, end, weight)
        case .protect, .harden, .defenseCurl, .substitute, .lightScreen, .reflect, .amnesia:
          out.stance.shelter(b.age, end, weight)
        case .attract, .refresh, .recover, .yawn: out.stance.court(b.age, end, weight)
        case .absorb, .megaDrain, .gigaDrain: out.stance.drink(b, weight)
        case .astonish:
          if b.missed || b.impact < 38 || b.knockout { out.stance.astonish(b, weight) }
        default:
          if b.ranged {
            // Lean over six locked feet, however far the move would slide.
            out.stance.track = moved * (0.10 / max(0.10, length(moved)))
            out.stance.call(b, weight)
          } else if b.missed || b.impact < 38 || b.knockout {
            out.stance.ram(b, weight)
          }
        }
        if b.knockout {
          let t = b.impact - (b.move == .absorb ? 68 : 36)
          if t > 0 { out.stance.celebrate(t, 1 - smooth(cheer, 0, 8), jump: false) }
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 && entering(event, hero) {
      out.stance.arrive(entry(event, hero) - lag, hero ? 9 : 14)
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

  private static func entry(_ event: Encounter, _ hero: Bool) -> Float {
    hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57
  }

  private static func entering(_ event: Encounter, _ hero: Bool) -> Bool {
    hero ? event.sending : (event.foeThrow ?? 0) >= 32
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 39, joints[7].name == "Leaf", joints[8].name == "Brim",
      joints[18].name == "LFore", joints[38].name == "RHindFoot"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 8)
    // Field tilts about ground zero after skinning. Undo that and solve on
    // a level floor. A dissolve keeps its own lift and scale.
    let root = now.root
    let track = now.stance.track * V(near, 0, 1)
    let ahead = SIMD2<Float>(0.8, -0.6) * -near
    let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
    let unpitch = Q(angle: -root.tilt, axis: right)
    let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
    let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
    var frame = M(level)
    frame.columns.3 = SIMD4(unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))), 1)
    return solve(joints, now, late, later, near, frame)
  }

  private static func around(_ m: M, _ pivot: V, _ shift: V = .zero) -> M {
    var m = m
    let p = m * SIMD4(pivot, 0)
    m.columns.3 = SIMD4(pivot + shift - V(p.x, p.y, p.z), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func scaled(_ s: V) -> M { M(diagonal: SIMD4(s, 1)) }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, old = late.stance, older = later.stance
    let angles = V(1, near, near)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func local(_ i: Int, _ l: M, _ shift: V = .zero) {
      let a = around(l, j[i].pivot, shift)
      m[i] = j[i].parent < 0 ? a : m[j[i].parent] * a
    }
    let squash = max(-0.24, min(0.34, p.squash))
    let volume = V(1 + 0.42 * squash, 1 - squash, 1 + 0.42 * squash)
    local(0, M(turn(p.body * angles)) * scaled(volume))
    local(1, M(turn(p.face * angles)))
    local(2, M(turn(p.rump * angles)))
    let belly = max(-0.3, min(0.4, p.belly))
    local(3, scaled(V(1 + 0.3 * belly, 1 + 0.5 * belly, 1 + 0.3 * belly)))

    // The pad stays behind when the body tips or stops, and swings through.
    func bounded(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }
    let drag: V = 0.45 * (old.body - p.body) + 0.25 * (older.body - old.body)
    let haste: V = 0.25 * (p.track - old.track)
    let gain: V = haste - 0.25 * (old.track - older.track)
    let sink: Float = haste.y + (p.shift.y - old.shift.y) / 4
    let pull: V = 1.1 * haste + 3 * gain
    let slide: V = V(-pull.z, 0, pull.x) * cos(p.heading)
    let tray = V(
      bounded(p.pad.x + drag.x + slide.x, 0.18), 0,
      bounded(p.pad.z + drag.z + slide.z, 0.18))
    local(4, M(turn(tray * angles)), V(0, 0.006 - bounded(1.1 * sink, 0.03), 0))
    let wheel: Float = bounded(p.heading - older.heading, 0.5)
    let swirl: Float = p.spin - 0.5 * wheel + 0.5 * (older.body.y - p.body.y)
    local(7, scaled(1 / volume) * M(Q(angle: near * swirl, axis: up)))

    // The unsupported edge. Each hinge bends about its own tangent, those
    // at the slit loosest of all.
    let flap = bounded(-9 * sink, 0.34)
    let wash = bounded(5.0 * gain.z + 0.5 * (p.body.x - old.body.x), 0.22)
    for i in 0..<15 {
      let id = i == 0 ? 8 : i <= 7 ? 10 + i : 18 + i
      let out = normalize((j[id].pivot - j[7].pivot) * V(1, 0, 1))
      var bend: Float = (p.droop - flap) * (1.03 - 0.18 * out.z)
      let ahead: Float = 0.5 + 0.5 * out.z
      bend += p.brim * ahead * ahead
      bend += p.slit * (1 - ahead) * (1 - ahead)
      bend += p.list * near * out.x
      bend += wash * out.z
      local(id, M(Q(angle: 0.95 * tanh(bend / 0.95), axis: cross(up, out))))
    }

    local(5, M(turn(V(-max(-0.05, p.bill), 0, 0))))
    local(6, M(turn(V(-p.tip, 0, 0))))
    let grin = max(-1, min(1.2, p.grin))
    for (eye, corner) in [(9, 10), (24, 25)] {
      let pop = 1 + max(-0.1, min(0.5, p.pop))
      local(eye, scaled(V(pop, pop, 1 + 0.5 * (pop - 1))), V(0, 0, 0.02 * (pop - 1)))
      local(corner, M(turn(V(-0.10 * grin, 0, 0))), V(0, 0.026 * grin, 0))
    }

    // Rest the belly on the ground. Never push it through.
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    var low: Float = 1
    for q in hull {
      let mix: Float = q.y < 0.14 ? 0.62 : 0
      let firm: Float = point(m[0], q).y
      let soft: Float = point(m[3], q).y
      low = min(low, firm + (soft - firm) * mix)
    }
    let need: Float = 0.010 - low - center.y
    let blend: Float = sqrt(need * need + 0.00006)
    center.y += 0.5 * (need + blend)

    let spread = max(-0.05, min(0.2, p.splay))
    for i in 0..<6 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let leg = (s > 0 ? 18 : 33) + 2 * (i / 2)
      let hip = j[leg].pivot, sole = j[leg + 1].pivot
      // The outer pairs were modelled a hair above the ground.
      let ground: Float = sole.y - soles[i / 2].x
      let away = V(s, 0, soles[i / 2].y) * spread
      let set = Q(angle: near * p.footing[i], axis: up)
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      let rest = set.act((sole + away) * V(1, 0, 1)) + excursion * V(near, 0, 1)
      let height = max(0, p.paw[i].y)
      var ankle = Q(angle: -now.yaw, axis: up).act(rest)
      let sprawl: Float = max(0, spread - 0.05) * 3.2
      ankle.y = ground + height + 0.038 * sprawl
      let socket = point(m[0], hip) + center
      // Stubs stretch a little, then the foot has to come along.
      let bind = length(sole - hip)
      var span = ankle - socket
      let reach = max(0.0001, length(span))
      let allowed = min(reach, 1.75 * bind)
      if reach > allowed { span *= allowed / reach; ankle = socket + span }
      let dangle = min(0.55, 2.4 * max(0, height - max(0, p.track.y)))
      let twist = near * p.footing[i] - now.yaw
      let foot = turn(V(dangle, twist, s * sprawl))
      let axis = (sole - hip) / bind
      let carry = Q(angle: twist * 0.5 + near * p.body.y * 0.5, axis: up)
      let aim = Q(from: carry.act(axis), to: normalize(span)) * carry
      let k = length(span) / bind
      let girth: Float = 1 / sqrt(max(0.72, min(1.5, k)))
      var stretch = scaled(V(repeating: girth))
      for c in 0..<3 {
        let along: Float = (k - girth) * axis[c]
        stretch[c] += SIMD4(axis * along, 0)
      }
      m[leg] = around(M(aim) * stretch, hip, socket - hip - center)
      m[leg + 1] = around(M(foot), sole, ankle - sole - center)
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }

  // Per pair of feet: clearance in the export, and which way they splay.
  private static let soles: [SIMD2<Float>] = [
    SIMD2(0.0234, 0.75), SIMD2(0, 0), SIMD2(0.0156, -0.9),
  ]

  // Underside of the body in bind space.
  private static let hull: [V] = [
    V(0, 0.026, -0.12), V(0, 0.028, 0.12), V(0, 0.044, -0.31), V(0, 0.083, 0.39),
    V(0.31, 0.062, -0.11), V(-0.31, 0.062, -0.11), V(0.31, 0.064, 0.11), V(-0.31, 0.064, 0.11),
    V(0.31, 0.08, -0.30), V(-0.31, 0.08, -0.30), V(0, 0.07, -0.45), V(0.30, 0.10, 0.30),
    V(-0.30, 0.10, 0.30), V(0, 0.19, 0.57), V(0, 0.19, -0.62), V(0.55, 0.22, 0), V(-0.55, 0.22, 0),
  ]
}
