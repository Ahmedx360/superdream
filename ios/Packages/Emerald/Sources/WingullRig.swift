import simd

// The bind is already in flight, +Z through the bill. Elevations are
// absolute along the span: the elbow can lead a lifting wrist while the
// primaries are still finishing the *previous* stroke.
enum WingullRig {
  private typealias V = SIMD3<Float>
  private typealias Span = SIMD4<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0), up = V(0, 1, 0), forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: up) * Q(angle: v.x, axis: right) * Q(angle: v.z, axis: forward)
  }

  private static func about(_ pivot: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot), 1)
    return m
  }

  private struct Wing {
    var rise = Span(0.19, 0.08, -0.12, -0.22)
    var sweep = Span(-0.09, 0.24, 0.08, -0.21)
    var twist: Float = -0.09
    var tips: Float = 0

    mutating func shape(_ w: Float, _ r: Span, _ a: Span, _ incidence: Float, _ ends: Float) {
      rise += (r - rise) * w
      sweep += (a - sweep) * w
      twist += (incidence - twist) * w
      tips += (ends - tips) * w
    }

    // Nearest the body the leading edge stays firm. Reverse the pitch
    // outboard on the recovery stroke to slice back up edge first.
    mutating func beat(_ t: Float, _ strength: Float) {
      let high = pulse(t, 0, 10, 12, 23) * strength
      let low = pulse(t, 12, 23, 25, 40) * strength
      let curl = pulse(t, 0, 6, 7, 15) * strength
      rise += Span(0.57, 0.68, 0.23, -0.12) * high
      rise -= Span(0.56, 0.52, 0.14, -0.18) * low
      rise.z += 0.67 * pulse(t, 8, 15, 16, 24) * strength
      rise.w += 0.94 * pulse(t, 9, 18, 19, 28) * strength
      rise.z -= 0.38 * pulse(t, 19, 27, 28, 39) * strength
      rise.w -= 0.65 * pulse(t, 22, 29, 31, 42) * strength
      sweep += Span(-0.11, 0.15, -0.43, -0.65) * curl
      sweep += Span(0.11, 0.06, 0.19, 0.27) * low
      twist += 0.47 * curl - 0.26 * low
      tips += 0.38 * curl + 0.26 * low - 0.23 * high
    }

    mutating func brake(_ w: Float) {
      shape(w, Span(0.64, 0.96, 0.57, 0.21), Span(0.12, 0.44, 0.26, -0.16), -0.51, 0.29)
    }

    // From the ally's rear three-quarter view a forward brake would
    // hide the open bill. Sweep that wrist back as the far wing cups.
    mutating func rake(_ w: Float) {
      sweep += (Span(-0.24, -0.35, -0.62, -0.93) - sweep) * w
      rise -= Span(0.24, 0.35, 0.42, 0.28) * w
    }

    mutating func fold(_ w: Float) {
      shape(w, Span(0.44, 0.05, -0.46, -0.51), Span(-0.25, -0.58, -0.94, -1.30), 0.22, -0.16)
    }
  }

  // X displacement, yaw and roll are authored toward the camera-side
  // wing. Mirror these, not time, on the opposite side of the field.
  private struct Flight {
    var center = V(0, 0.71, 0)
    var body = V.zero
    var head = V.zero
    var rudder = V.zero
    var fan: Float = 0.11
    var gape: Float = 0
    var crest: Float = 0
    var tuck: Float = 0.66
    var paddle: Float = 0
    var near = Wing(), far = Wing()
    var mouth = V.zero
    var lock: Float = 0
    var useTip = false
    var echo: Float = 0
    var poles = (V.zero, V.zero)
    var down: Float = 0
    var bounce: Float = 0

    init(_ tick: Int, _ hero: Bool, _ free: Float) {
      // Two economical pumps, a long coast, then one asymmetric trim.
      // The body sinks as the elbows fold and rides up AFTER the stroke.
      let t = Float((tick + (hero ? 0 : 83)) % 266)
      let drift = Float(tick) * 0.032 + (hero ? 0 : 1.71)
      let trim = pulse(t, 111, 156, 163, 214)
      // Let the rump follow the shoulders into the bank, catching up before they level.
      let tailTrim = pulse(t, 118, 163, 163, 214)
      let rock = sin(drift)
      let look = pulse(t, 64, 76, 94, 115) - 0.64 * pulse(t, 167, 181, 192, 224)
      let dip = pulse(t, 73, 87, 92, 108)
      let bob = pulse(t, 90, 96, 98, 106) + 0.53 * pulse(t, 103, 109, 111, 119)
      center += V(0.064 * rock, 0.041 * sin(drift - 0.86), 0.048 * cos(drift)) * free
      body += V(0.058 * rock, 0.19 * trim - 0.077 * rock, -0.16 * trim + 0.081 * rock) * free
      head += V(0.24 * dip - 0.05 * rock, 0.26 * look, 0.14 * look) * free
      head -= body * V(0.58, 0.74, 0.62)
      gape = 0.25 * bob * free
      crest = (0.24 * dip - 0.21 * bob + 0.088 * rock) * free
      rudder = V(-0.13 * rock, -0.31 * tailTrim + 0.16 * rock, 0.11 * look) * free
      fan += 0.16 * trim * free
      paddle = (0.19 * look + 0.28 * pulse(t, 194, 204, 208, 227)) * free
      near.rise += Span(-0.05, -0.06, 0.10, 0.28) * (trim * free)
      far.rise += Span(0.12, 0.19, 0.09, -0.18) * (trim * free)
      near.sweep.w += 0.11 * rock * free
      far.sweep.w -= 0.13 * rock * free
      for start: Float in [4, 42, 212] {
        let u = t - start, power = free * (start == 42 ? 0.69 : 1)
        near.beat(u, power)
        far.beat(u - (start == 212 ? 4 : 1.3), power)
        let load = pulse(u, 0, 13, 15, 25) * power
        let lift = pulse(u, 15, 28, 31, 49) * power
        center.y += 0.123 * lift - 0.079 * load
        body.x += 0.10 * load - 0.11 * lift
        head.x += 0.072 * lift - 0.083 * load
        rudder.x += 0.27 * lift - 0.19 * load
        tuck += 0.19 * lift - 0.18 * load
        crest -= 0.28 * lift
      }
    }

    mutating func emerge(_ age: Float, _ span: Float) {
      let folded = 1 - smooth(age, 2, span * 0.58)
      let open = pulse(age, 3, 15, 17, span)
      let check = pulse(age, 16, 24, 25, span + 6)
      near.fold(folded)
      far.fold(folded)
      near.brake(open)
      far.brake(open * 0.81)
      body += V(0.19, -0.59, -0.41) * folded + V(-0.24, 0.16, 0.21) * open
      head.x += 0.12 * check
      near.rise -= Span(0.46, 0.42, 0.22, -0.12) * check
      far.rise -= Span(0.42, 0.39, 0.17, -0.09) * check
      center.y -= 0.085 * check
      gape += 0.33 * open
      tuck -= 0.61 * open
      fan += 0.25 * open
    }

    // Match the pressure bead in MoveElement, including its baked
    // compression and bank. Pin the gap *between* the two moving jaws.
    mutating func water(_ b: BattleBeat, _ stage: Pose, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let fill = pulse(t, 4, 38, 43, 64) * live * (1 - smooth(h, 0, 10))
      let flow = smooth(b.age, 18, 53) * live * (1 - smooth(h, 9, 17))
      let jet = smooth(t, 49, 63) * flow
      let recoil = pulse(t, 61, 71, 73, 92) * flow
      let gulp = pulse(h, 12, 21, 22, 34)
      let ripple = sin((t - 63) * 0.31) * jet
      near.brake(fill)
      far.brake(fill)
      let lift = Span(0.26, 0.46, 0.22, 0.04) + Span(0.12, 0.22, 0.35, 0.48) * recoil
      let backsweep = Span(-0.17, -0.04, -0.43, -0.79)
      near.shape(jet, lift, backsweep, -0.26, 0.20)
      far.shape(jet, lift, backsweep, -0.28, 0.23)
      if b.side > 0 { near.rake(min(1, fill + 0.95 * flow)) }
      near.rise.w += 0.13 * ripple
      far.rise.z -= 0.077 * ripple
      near.beat((h - 5) * 1.38, 0.52)
      far.beat((h - 6) * 1.38, 0.52)
      body.x += 0.14 * fill + 0.18 * jet - 0.13 * recoil - 0.23 * gulp
      head.x += -0.26 * fill - 0.11 * jet + 0.17 * recoil + 0.16 * gulp
      center.y += 0.10 * gulp
      gape += 0.35 * flow + 0.11 * jet + 0.024 * ripple
      crest += 0.29 * fill - 0.41 * recoil + 0.26 * gulp
      tuck -= 0.57 * fill + 0.34 * recoil
      rudder.x += 0.33 * fill - 0.31 * jet + 0.23 * recoil
      fan += 0.23 * jet
      let lip = V(0, 0.448 * (1 - stage.action.x), 0.617 * (1 + 0.31 * stage.action.x))
      mouth = turn(V(stage.tilt, stage.yaw, stage.action.z)).act(lip)
      lock = smooth(b.age, 12, 38) * live * (1 - smooth(h, 10, 20))
    }


    // Supersonic leaves two rings on each cry. Meet MoveMagnetic's
    // launch points with the wings, changing which wrist leads each pair.
    mutating func call(_ b: BattleBeat, _ hero: Bool, _ live: Float) {
      let t = b.age
      let sonic = b.move == .supersonic
      let draw = pulse(t, 4, 33, 39, 57) * live
      let sing = pulse(t, 39, 57, 112, 155) * live
      let nod = pulse(t, 119, 139, 143, 169) * live
      var cry: Float = 0, trail: Float = 0, lean: Float = 0
      for i in 0..<3 {
        let u = t - Float(59 + 24 * i)
        let out = pulse(u, -9, 0, 2, 12) * live
        let back = pulse(u, 0, 8, 10, 20) * live
        cry += out * (i == 1 ? 0.79 : 1)
        trail += back
        lean += (i == 1 ? -1 : 1) * (out - 0.56 * back)
      }
      center.y += 0.09 * sing - 0.14 * draw - 0.13 * nod
      body += V(0.21, -0.13, 0.12) * draw + V(-0.29, 0.08, -0.13) * sing
      body += V(0.15 * cry + 0.17 * nod, -0.13 * lean, 0.21 * lean)
      head += V(-0.14 * cry + 0.10 * trail, 0.14 * lean, -0.13 * lean)
      gape += 0.16 * sing + 0.50 * cry + 0.13 * trail
      crest += 0.43 * draw - 0.31 * trail
      tuck -= 0.48 * sing
      paddle += 0.28 * lean
      fan += 0.20 * sing
      rudder += V(0.31 * draw + 0.16 * trail, 0.27 * lean, -0.13 * lean)
      near.fold(draw)
      far.fold(draw)
      near.brake(sing)
      far.brake(sing)
      near.beat(t - 115, 0.72 * live)
      far.beat(t - 118, 0.63 * live)
      if !sonic {
        mouth = V(0, 0.54, hero ? 0.39 : 0.72)
        lock = pulse(t, 37, 57, 113, 149) * live
        if hero { near.rake(sing) }
        near.rise += Span(-0.08, -0.24, -0.47, -0.25) * lean
        far.rise += Span(0.08, 0.24, 0.47, 0.25) * lean
        return
      }
      let first = hero ? (V(-0.75, 0.73, 0.48), V(0.91, 0.82, 0.15))
        : (V(0.96, 0.73, 0.09), V(-0.72, 0.65, 0.50))
      let second = hero ? (V(-0.42, 0.70, 0.71), V(0.76, 1.23, 0.23))
        : (V(0.75, 0.70, 0.37), V(-0.57, 0.93, 0.67))
      let third = hero ? (V(-0.40, 0.93, 0.72), V(0.85, 1.02, 0.30))
        : (V(0.74, 0.93, 0.39), V(-0.58, 0.70, 0.66))
      let two = smooth(t, 64, 83), three = smooth(t, 88, 107)
      func path(_ a: V, _ b: V, _ c: V) -> V {
        a + (b - a) * two + (c - b) * three
      }
      poles = (path(first.0, second.0, third.0), path(first.1, second.1, third.1))
      echo = pulse(t, 46, 59, 109, 124) * live
      center.z += (0.10 + 0.19 * two) * echo
      near.sweep += Span(0, 0.11, 0.55, 0.78) * echo
      far.sweep += Span(0, 0.13, 0.21, 0.39) * echo
    }

    mutating func gust(_ b: BattleBeat, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let hold = live * (1 - smooth(h, 0, 25))
      let sit = pulse(t, 4, 21, 23, 36) * hold
      let gather = pulse(t, 20, 43, 45, 61) * hold
      let scoop = pulse(t, 45, 59, 61, 77) * hold
      let flick = pulse(t, 74, 87, 90, 103) * hold
      let wind = scoop + 0.69 * flick
      near.fold(sit)
      far.fold(sit)
      near.brake(gather)
      far.brake(gather)
      near.beat(t - 60, 0.75 * hold)
      far.beat(t - 62, 0.75 * hold)
      let blow = Span(-0.43, -0.63, -0.38, 0.23)
      let cup = Span(0.19, 0.57, 0.91, 0.94)
      near.shape(wind, blow, cup, -0.61, 0.34)
      far.shape(wind, blow, cup, -0.61, 0.34)
      let follow = pulse(t, 58, 66, 67, 76) * hold
      near.rise.w -= 0.63 * follow
      far.rise.w -= 0.57 * follow
      center.y += 0.07 * gather - 0.16 * sit
      body.x += 0.23 * sit - 0.31 * gather + 0.32 * wind
      head.x += 0.18 * gather - 0.23 * wind
      gape += 0.31 * wind
      fan += 0.24 * gather
      tuck += 0.38 * gather - 0.61 * wind
      rudder.x -= 0.42 * wind
      crest -= 0.45 * follow
    }

    // A fishing stoop for Peck, a low skimming pass for Quick Attack.
    // Spend only the last bill length on confirmation, except when an
    // early HP write cuts the approach short. No contact on timeout.
    mutating func dive(_ b: BattleBeat, _ hero: Bool, _ live: Float) {
      let peck = b.move == .peck, quick = b.move == .quickAttack
      let age = b.performanceAge, hit = b.impact
      let load = quick ? smooth(age, 63, 126) : smooth(age, 72, 163)
      let set = peck ? smooth(age, 26, 73) * (1 - smooth(age, 225, 263)) : load * live
      let extra = ((peck ? 7 : 8) * (1 - set)).rounded()
      let touch: Float = (peck ? 4 : 3) + extra
      let t = hit - touch
      let dive = smooth(hit, 0, touch)
      let poised = live * (1 - dive)
      let cock = pulse(age, 5, peck ? 24 : 45, peck ? 30 : 55, peck ? 52 : 86) * poised
      let climb = pulse(age, 27, 57, 61, 86) * poised
      let advance = (peck ? set : load) * poised
      let reach = dive * (1 - smooth(t, 2, 19))
      let pull = pulse(t, 0, 9, 11, 24)
      let recover = pulse(hit, 18, 28, 29, 37)
      let skid = b.missed ? pulse(b.age, 63, 91, 96, 143) : 0
      let line: Float = peck ? 2.155 : hero ? 2.07 : 2.30
      let cant: Float = quick ? -1 : 1
      center.x += cant * (0.22 * climb + 0.10 * advance - 0.24 * pull) + 0.37 * skid
      // The bill lock below already blends out the approach. Fading it
      // here too would pull the bird back on the first frame of the dive.
      let run = (peck ? set : load) * live * (1 - smooth(t, 0, 2))
      center.z += (line - (peck ? 1.01 : 0.76)) * run - 0.19 * cock
      center.y += (peck ? 0.31 : -0.13) * advance + 0.30 * climb
      center.y += 0.23 * pull - 0.15 * cock - 0.12 * recover
      body += V(0.21, -0.31, 0.26) * cock + V(-0.30, 0.19, -0.32) * climb
      body += V(peck ? 0.31 : 0.049, -0.13, 0.24 * cant) * advance
      body += V(peck ? 0.32 : 0.13, 0.04, -0.10) * reach
      body += V(-0.41, 0.54, 0.38) * pull + V(0.17, -0.13, -0.18) * recover
      body += V(-0.19, -0.50, 0.43) * skid
      head += V(0.17, 0.13, 0.11) * climb + V(0.03, 0.13, -0.19 * cant) * advance
      head += V(-0.11, -0.04, 0.08) * reach + V(0.21, -0.21, -0.11) * pull
      gape += 0.27 * cock + 0.32 * pull
      fan += 0.21 * climb + 0.26 * pull - 0.12 * reach
      rudder += V(0.22, 0.24, -0.26) * climb + V(-0.31, -0.39, 0.21) * pull
      tuck += 0.39 * (advance + reach) - 0.69 * pull
      crest -= 0.38 * (advance + reach) - 0.41 * pull
      near.brake(cock)
      far.brake(cock)
      near.beat(age - 30, 0.84 * poised)
      far.beat(age - 33, 0.78 * poised)
      near.fold(0.67 * advance + reach)
      far.fold(0.43 * advance + reach)
      near.brake(pull)
      far.brake(pull * 0.67)
      near.rise.w -= 0.39 * recover
      far.rise.z -= 0.29 * recover
      near.fold(skid)
      far.brake(skid)
      useTip = true
      mouth = V(0, peck ? 0.54 : 0.52, line)
      lock = reach
    }


    mutating func react(_ b: BattleBeat, _ stage: Pose, _ live: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let slip = pulse(b.age, 46, 76, 86, 128)
        let check = pulse(b.age, 82, 103, 108, 140)
        body += V(-0.16, -0.47, 0.49) * slip + V(0.21, 0.35, -0.21) * check
        head += V(0.22, 0.26, -0.21) * slip
        near.fold(slip)
        far.brake(slip)
        near.brake(check)
        center.y += 0.19 * slip - 0.11 * check
        fan += 0.27 * check
        rudder.y += 0.46 * slip
        return
      }
      let h = b.impact
      let watch = smooth(b.performanceAge, 21, b.ranged ? 76 : 112) * live
      let guardUp = watch * (1 - smooth(h, 0, 10))
      let pressure = min(1, b.pressure) * live * (1 - smooth(h, 0, 9))
      let tremble = pressure * sin((b.age + max(h, 0)) * 0.46)
      // Hunch over the .52 chest socket and show the inside of the
      // near wing to the incoming spray. The other one checks the roll.
      center.y -= (b.status ? 0.08 : 0.18) * guardUp
      center.z -= 0.052 * guardUp + 0.10 * pressure
      body += V(0.086, 0.19, -0.13) * guardUp + V(-0.21, -0.16, 0.24) * pressure
      head += V(-0.085, -0.18, 0.07) * guardUp
      head.y += 0.097 * tremble
      near.shape(guardUp, Span(0.26, 0.12, 0.27, 0.35), Span(0.18, 0.57, 0.89, 1.12), -0.58, 0.15)
      far.fold(0.62 * guardUp)
      near.brake(pressure)
      far.rise.w -= 0.29 * tremble
      tuck -= 0.45 * guardUp
      fan += 0.19 * guardUp
      crest -= 0.34 * pressure
      if b.status {
        body.x += 0.59 * stage.tilt * live
        body.z += 0.62 * stage.action.z * live
        paddle += 0.22 * tremble
        return
      }
      guard h >= 0 else { return }
      // Read actual hit flashes (including late hits and volleys). A
      // jolt travels from breast to neck, through wrist and finally tail.
      func blow(_ lag: Float) -> Float {
        let t = h - lag
        guard t >= 0, t < 30 else { return 0 }
        var p = Pose(position: .zero, yaw: 0)
        var past = b
        past.contact = (b.contact ?? 0) - lag
        past.apply(&p, actor: -b.side)
        return min(1, 3.1 * p.flash)
      }
      let end = 1 - smooth(h, 28, 37)
      let early = 0.16 * blow(1) + 0.28 * blow(2) + 0.28 * blow(3)
      let four = blow(4), five = blow(5)
      let slap = (early + 0.19 * four + 0.09 * five) * end
      let late = 0.24 * blow(6) + 0.22 * blow(7) + 0.16 * blow(8) + 0.08 * blow(9)
      let throwBack = (0.11 * four + 0.19 * five + late) * end
      let pin = b.move == .rockTomb
      let sink = pulse(h, 10, 17, 19, 28)
      let lift = pulse(h, 19, 28, 29, 37)
      let shock = b.move == .thunderShock || b.move == .thunderbolt || b.move == .spark
      let rattle = shock ? sin(h * 1.59) * max(slap, throwBack) : 0
      body.x += (pin ? 0.31 : -0.32) * slap + 0.48 * stage.tilt * end
      body.y += 0.37 * slap - 0.23 * sink
      body.z += 0.39 * slap - 0.31 * sink + 0.13 * rattle
      center += V(-0.06, pin ? -0.19 : 0.064, -0.11) * slap
      center.y += 0.04 * lift - 0.19 * sink
      head += V(-0.19, 0.14, -0.18) * throwBack + V(0.21, -0.09, 0.13) * sink
      head.y += 0.10 * rattle
      gape += 0.48 * slap + 0.13 * throwBack
      crest += 0.61 * slap - 0.46 * throwBack
      near.brake(throwBack)
      far.shape(throwBack, Span(0.27, 0.45, 0.92, 1.04), Span(-0.14, -0.24, -0.47, -0.51), 0.49, 0.43)
      near.fold(0.76 * sink)
      far.brake(0.75 * sink)
      near.rise.w += 0.21 * rattle
      far.rise.w -= 0.23 * rattle
      near.rise += Span(-0.38, -0.32, -0.07, 0.19) * lift
      far.rise += Span(-0.34, -0.29, 0.02, 0.29) * lift
      rudder += V(0.58, 0.53, -0.31) * throwBack - V(0.29, 0.24, -0.15) * lift
      fan += 0.24 * throwBack
      tuck -= 0.65 * throwBack
      paddle += 0.49 * slap - 0.38 * sink
      if b.knockout { fall(h) }
    }

    mutating func fall(_ h: Float) {
      // Lose the near wing first. Throw both feet aft to skid on the
      // belly; a single dead bounce, then let the last long tip settle.
      let crumple = pulse(h, 8, 16, 18, 26)
      let sink = min(1, max(0, (h - 13) / 14))
      let settle = smooth(h, 15, 27)
      let hop = min(1, max(0, (h - 27) / 7))
      down = sink * sink
      bounce = 0.16 * hop * (1 - hop)
      center.x += (0.14 - center.x) * settle
      body.z -= 0.39 * crumple
      body += (V(0, -0.34, 0) - body) * settle
      head += (V(0.128, 0.14, -0.09) - head) * settle
      tuck += (1.12 - tuck) * settle
      paddle *= 1 - settle
      near.fold(crumple)
      let slack = Span(0.015, -0.11, -0.15, -0.097)
      near.shape(settle, slack, Span(-0.23, -0.36, -0.61, -0.94), 0.07, -0.14)
      far.shape(settle, slack, Span(0.10, 0.21, -0.07, -0.26), -0.05, 0.06)
      far.rise.w += 0.58 * pulse(h, 21, 27, 28, 37)
      rudder += (V(0.045, -0.13, 0.07) - rudder) * settle
      rudder.x += 0.38 * pulse(h, 23, 29, 30, 39)
      crest += 0.39 * crumple - 0.35 * settle
      gape += (0.14 - gape) * settle
    }

    mutating func celebrate(_ t: Float, _ weight: Float, _ spring: Bool) {
      // Fold to one side, fan both notches high, give a two-part
      // laughing call, then look back over the low shoulder.
      let bow = pulse(t, 0, 10, 12, 22) * weight
      let fanOut = pulse(t, 9, 26, 33, 49) * weight
      let cry = (pulse(t, 17, 23, 25, 34) + pulse(t, 32, 38, 40, 49)) * weight
      let bank = pulse(t, 36, 51, 54, 73) * weight
      let nod = pulse(t, 49, 59, 61, 78) * weight
      center.y += (spring ? 0.07 : 0.29) * fanOut - 0.19 * bow
      center.x += 0.17 * bank
      body += V(0.24, -0.21, -0.16) * bow + V(-0.34, 0.21, 0.17) * fanOut
      body += V(0.11, -0.46, -0.39) * bank
      head += V(-0.19, 0.13, -0.17) * cry + V(0.19, 0.28, 0.13) * nod
      near.fold(bow)
      far.fold(0.65 * bow)
      near.brake(fanOut)
      far.brake(fanOut)
      near.rise += Span(0.07, 0.09, 0.31, 0.46) * cry
      far.rise += Span(0.04, 0.15, 0.31, 0.39) * cry
      near.fold(0.83 * bank)
      far.beat(t - 37, 0.80 * weight)
      tuck += 0.42 * bank - 0.68 * fanOut
      paddle += 0.48 * cry
      fan += 0.29 * fanOut
      rudder += V(0.32, 0.39, 0.13) * bank + V(-0.22, 0, 0) * cry
      gape += 0.60 * cry
      crest += 0.36 * bow - 0.37 * cry
    }
  }


  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 309, joints.count == 27, joints[0].name == "Wingull",
      joints[3].name == "Mandible", joints[11].name == "LShoulder",
      joints[26].name == "RTrailingTip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = hero ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 12, 57, 79)
    var live: Float = 0, salute: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : stone ? 382 : b.move == .absorb ? 426 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 33, end - 1)
      if b.side == side || !b.targetsSelf {
        busy = max(busy, live * smooth(b.age, 0, 23) * (1 - smooth(b.impact, 18, 37)))
      }
      if b.knockout && b.side == side {
        // Wild battles and a winning foe do not receive a cheer clock.
        let start: Float = b.move == .absorb ? 78 : 33
        salute = (b.impact - start) * 1.41
        busy = max(busy, pulse(salute, 0, 12, 57, 79))
      }
    }

    let faint = beat?.knockout == true && beat?.side != side ? smooth(beat?.impact ?? 0, 8, 24) : 0
    var f = Flight(event.tick, hero, (1 - 0.83 * busy) * (1 - faint))
    var replaceTravel = false
    if let b = beat {
      if b.side != side {
        f.react(b, stage, live)
      } else {
        switch b.move {
        case .waterGun: f.water(b, stage, live)
        case .supersonic, .growl:
          replaceTravel = b.move == .supersonic
          f.call(b, hero, live)
        case .gust: f.gust(b, live)
        default:
          if b.ranged {
            let cast = live * (1 - smooth(b.impact, 0, 17))
            let cry = max(b.force, pulse(b.age, 23, 63, 87, 132)) * cast
            f.near.brake(cry)
            f.far.brake(cry)
            f.body.x += 0.19 * b.charging * cast - 0.21 * cry
            f.head.y += 0.14 * cry
            f.gape += 0.39 * cry
            f.fan += 0.15 * cry
          } else {
            replaceTravel = true
            f.dive(b, hero, live)
          }
        }
        if salute > 0 {
          f.celebrate(salute, 1 - smooth(cheer, 0, 10), false)
        }
      }
    } else if event.inBattle && finish == nil {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 { f.emerge(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      f.celebrate(cheer, 1, true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    }
    let axis = V2(0.8, -0.6) * side
    let travel = V(dot(stage.position, V2(axis.y, -axis.x)), stage.lift, dot(stage.position, axis))
    if !hero && finish?.won == false {
      // No opponent cheer timer. Keep the proud glide after the last
      // laughing call, including when resuming on the loss message.
      let proud = beat.map { smooth($0.impact, 73, 89) } ?? 1
      f.body.x -= 0.14 * proud
      f.head.y += 0.16 * proud
      f.fan += 0.14 * proud
      f.near.rise += Span(0.22, 0.24, 0.17, -0.04) * proud
      f.far.rise += Span(0.27, 0.31, 0.23, 0.04) * proud
    }
    if !replaceTravel {
      let release = beat?.knockout == true ? smooth(beat?.impact ?? 0, 32, 44) : 0
      if f.down > 0 {
        // Stop at the skid. The stage's later lift belongs to recall.
        f.center.z -= (0.32 + travel.z + f.center.z) * f.down
        f.center.x += side * travel.x * f.down
        f.bounce -= travel.y * f.down * (1 - release)
      } else if beat?.status == true {
        f.center.z -= travel.z * (1 - live)
        f.center.x += side * travel.x * (1 - live)
      }
    }
    return solve(joints, f, stage, side, replaceTravel ? travel : .zero)
  }

  private static func solve(
    _ j: [RescueJoint], _ f: Flight, _ stage: Pose, _ side: Float, _ replace: V
  ) -> [M] {
    let near = -side
    let mirror = V(1, near, near)
    let pivot = j[0].pivot
    var center = f.center * V(near, 1, 1)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let body = turn(f.body * mirror)
    func link(_ i: Int, _ q: Q) {
      m[i] = m[j[i].parent] * about(j[i].pivot, q)
    }
    func offset(_ i: Int, _ v: V) -> V {
      let p = m[i] * SIMD4(v, 1)
      return body.act(V(p.x, p.y, p.z) - pivot)
    }
    link(1, turn(f.head * mirror))
    let gape = min(0.73, max(0, f.gape))
    link(2, Q(angle: -0.17 * gape, axis: right))
    link(3, Q(angle: 0.83 * gape, axis: right))
    link(4, Q(angle: -0.35 * gape, axis: right))
    link(5, turn(f.rudder * mirror))
    link(6, Q(angle: 0.076 + 0.23 * f.fan, axis: right))
    if f.lock > 0 {
      let tip = offset(2, V(0, 78, 396) / 768)
      let upper = offset(2, V(0, 81, 390) / 768)
      let lower = offset(3, V(0, 109, 365) / 768)
      let bill = f.useTip ? tip : (upper + lower) * 0.5
      center += (f.mouth - bill - center) * f.lock
    }

    // Lower bound for the two wing rails in the level frame. Check
    // both sides of the notch, not just a single distal joint.
    var floor: Float = 102 / 768
    for base in [7, 17] {
      let s: Float = base == 7 ? 1 : -1
      let leading = s == near
      let w = leading ? f.near : f.far
      let step = (leading ? 1 : -1) * f.paddle
      link(base, turn(V(f.crest + 0.16 * step, -s * 0.14 * f.fan, -s * 0.26 * f.crest)))
      let tuck = min(1.14, max(-0.26, f.tuck + step))
      link(base + 1, turn(V(tuck, -s * 0.23 * tuck, s * (0.09 - 0.11 * tuck))))
      link(base + 2, turn(V(0.56 * tuck + 0.28 * step, s * 0.14, -s * 0.19 * step)))
      link(base + 3, turn(V(-0.14 * f.fan, -s * f.fan, s * 0.28 * f.rudder.z)))
      let arm = base + 4
      var last = Q(angle: 0, axis: up)
      for k in 0..<4 {
        let pitch = w.twist * (0.24 + 0.29 * Float(k))
        let rise = k == 2 ? w.rise.z + 0.22 * (w.rise.w - w.rise.z) : w.rise[k]
        let q = Q(angle: -s * w.sweep[k], axis: up) * Q(angle: s * rise, axis: forward)
          * Q(angle: pitch, axis: right)
        link(arm + k, last.inverse * q)
        last = q
      }
      for k in 4...5 {
        let edge: Float = k == 4 ? 1 : -1
        let tip = w.tips * (1 - 0.39 * edge)
        link(arm + k, turn(V(-0.26 * tip, -s * edge * f.fan * 0.36, s * tip)))
      }
      if f.echo > 0 {
        // Swing the entire chain about the socket. Keep its curvature
        // and length as the source of each ring crosses the blue bar.
        let pole = leading ? f.poles.0 : f.poles.1
        let root = j[arm].pivot
        let target = body.inverse.act(pole - center) + pivot - root
        let reach = min(860, max(550, 134 + 768 * length(target)))
        let p = m[arm + (reach > 725 ? 3 : 2)] * SIMD4(V(s * reach, 116, -5) / 768, 1)
        let aim = Q(from: normalize(V(p.x, p.y, p.z) - root), to: normalize(target))
        let swing = about(root, simd_slerp(Q(angle: 0, axis: up), aim, f.echo))
        for i in arm...arm + 5 { m[i] = swing * m[i] }
      }
      for k in 1...4 {
        let v = j[arm + k].pivot
        let point = V(v.x, v.y, pivot.z)
        let half = (k <= 2 ? Float(102) : 129) / 768
        let y = offset(arm + k - 1, point).y
        let edge = offset(arm + k - 1, point + forward * half).y
        floor = max(floor, 0.052 + abs(edge - y) - y)
      }
      for k in 4...5 {
        let tip = V(s * 979, 116, k == 4 ? 107 : -117)
        floor = max(floor, 0.025 - offset(arm + k, tip / 768).y)
      }
    }

    // Field.metal applies stage tilt at ground level. Undo its long
    // lever on our airborne pivot, preserving recoil, recall and scale.
    center.y += (102 / 768 - center.y) * f.down
    center.y = max(center.y, floor + 0.036 * (1 - f.down)) + f.bounce
    let level = turn(V(stage.tilt, stage.yaw, 0)).inverse
    let rotation = level * body
    var root = M(rotation)
    root.columns.3 = SIMD4(level.act(center - replace) - rotation.act(pivot), 1)
    m[0] = root
    for i in 1..<m.count { m[i] = root * m[i] }
    return m
  }
}
