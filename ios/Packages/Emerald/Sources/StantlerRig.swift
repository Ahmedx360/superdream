import simd

// Regular #234 on the 49 joint bind from skin234. Written in attack-lane
// coordinates (+X toward the camera, +Z toward the opponent) and mirrored for
// the other side of the field. Stantler is a stag in the rut: it scents,
// chews, freezes, rakes the turf before it charges, hooks with its antlers,
// bugles, and bends the air with the two pearls turning in their forks.
enum StantlerRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  // Where skin234 parks the spare faces, back inside the skull.
  private static let eyeRest = V(0, 0, -85) / 768
  private static let mouthRest = V(0, 70, -25) / 768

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

  // Tiles of the eye sheet, in the order skin234 binds them.
  private enum Look: Int { case flinch, glare, alarm, trance, calm, shut, heavy, pleased }

  private struct Stance {
    // Body travel from the mark and the prints it leaves: near front, far
    // front, near rear, far rear. Hoof y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var heading: Float = 0
    var whirl: Float = 0
    var shift = V(0, -0.016, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V.zero
    var ribs = V(-0.01, 0, 0)
    var throat = V(-0.03, -0.02, 0)
    var face = V(0.03, 0.05, 0)
    // A foreleg taken off its print and carried by the chest, near and far,
    // and how far that hoof is struck out in front.
    var carry = SIMD2<Float>.zero
    var jab = SIMD2<Float>.zero
    // Tail lift and swing. Ears: near and far, up, and how far they turn back.
    var tail = V.zero
    var ears = SIMD2<Float>.zero
    var pin: Float = 0
    var gape: Float = 0
    var chew = SIMD2<Float>.zero
    var sniff: Float = 0
    var breath: Float = 0
    // Pearls: angle turned so far, and swell.
    var spin: Float = 0
    var glow: Float = 0
    var fall: Float = 0
    var look: Look?

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 1013)
      let cycle = Float(tick % 131) / 131
      let calm = 0.35 + 0.65 * quiet
      breath = smooth(cycle, 0, 0.40) * (1 - smooth(cycle, 0.50, 0.96)) * calm
      shift.y += 0.005 * breath
      ribs.x -= 0.012 * breath
      throat.x += 0.014 * breath

      let blink = (tick + 71) % 217
      if quiet > 0.3, blink < 7 || (24..<30).contains(blink) && tick % 434 > 217 {
        look = blink == 0 || blink == 6 || blink == 24 || blink == 29 ? .heavy : .shut
      }

      // Weight goes over to one side and back, and the far hind hoof rests.
      let lean = (pulse(t, 60, 110, 250, 300) - pulse(t, 420, 470, 660, 700)) * quiet
      shift += V(0.020 * lean, -0.004 * abs(lean), 0)
      hips.z -= 0.035 * lean
      let cock = pulse(t, 96, 118, 232, 250) * quiet
      paw[3] += V(0, 0.030, 0.05) * cock

      // Flies. One ear, then the other, then the tail.
      let near = (pulse(t, 24, 28, 29, 36) + pulse(t, 38, 42, 43, 52) + pulse(t, 452, 456, 457, 466)) * quiet
      let far = (pulse(t, 186, 190, 191, 199) + pulse(t, 330, 334, 335, 343) + pulse(t, 345, 349, 350, 360)) * quiet
      ears += SIMD2(near, far) * 0.8
      let switchTail = pulse(t, 262, 267, 268, 276) - pulse(t, 272, 279, 280, 290) + 0.6 * pulse(t, 287, 293, 294, 306)
        + pulse(t, 600, 605, 606, 614) - pulse(t, 610, 617, 618, 630)
      tail += V(0.16 * abs(switchTail), 0.55 * switchTail, 0) * quiet

      // Something on the wind. The nose goes up and works.
      let scent = pulse(t, 118, 146, 214, 240) * quiet
      throat += V(-0.12, -0.10, 0) * scent
      face += V(-0.30, -0.14, 0.04) * scent
      sniff += scent * max(0, sin((t - 146) * 0.62)) * (1 - 0.7 * pulse(t, 172, 178, 188, 194))
      ears += SIMD2(0.35, 0.35) * scent

      // Chewing it over, jaw going round the way a grazer's does.
      let cud = pulse(t, 306, 324, 404, 420) * quiet
      let grind = (t - 306) * 0.235
      chew += SIMD2(sin(grind), max(0, cos(grind))) * cud
      face += V(0.05 + 0.014 * cos(grind), 0.10, 0.02 * sin(grind)) * cud
      if cud > 0.6 && look == nil { look = .heavy }

      // It rakes the turf twice to show who owns it.
      let threat = pulse(t, 494, 520, 610, 640) * quiet
      menace(0.62 * threat)
      rake(t, from: 520, strokes: 2, threat)
      if threat > 0.5 && look == nil { look = .glare }

      // A shake that starts at the antlers and runs back along the neck.
      shake(t - 730, quiet)

      // Then it freezes: head high, tail flagged, nothing moves but an ear.
      let alarm = pulse(t, 858, 864, 930, 962) * quiet
      throat += V(-0.17, 0.05, 0) * alarm
      face += V(0.02, -0.24, 0) * alarm
      shift.y += 0.010 * alarm
      tail.x += 0.85 * alarm
      ears += SIMD2(0.75, 0.75 - 0.9 * pulse(t, 898, 903, 906, 914)) * alarm
      breath *= 1 - alarm
      if alarm > 0.5 && look == nil { look = .alarm }
    }

    mutating func menace(_ w: Float) {
      shift += V(0, -0.030, -0.035) * w
      ribs.x += 0.05 * w
      throat.x += 0.50 * w
      face.x += 0.62 * w
      pin += 0.5 * w
    }

    // Forehoof reaches, bites and drags back through the grass.
    mutating func rake(_ t: Float, from start: Float, strokes: Int, _ w: Float) {
      let u = (t - start) / 42
      guard u > 0, u < Float(strokes) else { return }
      let k = u - floor(u)
      let reach = smooth(k, 0, 0.36), drag = smooth(k, 0.42, 0.78), settle = smooth(k, 0.80, 1)
      paw[0].z += (0.19 * reach - 0.30 * drag + 0.11 * settle) * w
      paw[0].y += (0.17 * arc(phase(k, 0, 0.40)) + 0.05 * arc(phase(k, 0.78, 1))) * w
      let pull = pulse(k, 0.36, 0.46, 0.62, 0.84) * w
      shift += V(-0.018 * w, -0.014 * pull, -0.018 * pull)
      ribs.z -= 0.04 * pull
      face.x += 0.05 * pull
    }

    mutating func shake(_ t: Float, _ w: Float) {
      guard t > -8, t < 52 else { return }
      let a = pulse(t, -8, 3, 20, 48) * w
      face += V(0.12, 0.05 * sin(t * 0.72 + 0.6), 0.34 * sin(t * 0.72)) * a
      throat += V(0.08, 0, 0.13 * sin(t * 0.72 - 0.7)) * a
      ribs.z += 0.04 * sin(t * 0.72 - 1.4) * a
      ears += SIMD2(sin(t * 0.72 - 0.9), -sin(t * 0.72 - 0.9)) * 0.7 * a
      tail.y += 0.4 * sin(t * 0.72 - 2.4) * a
      if a > 0.4 { look = .shut }
    }

    mutating func crouch(_ w: Float) {
      shift += V(0, -0.105, -0.030) * w
      ribs.x += 0.05 * w
      hips.x -= 0.03 * w
      throat.x += 0.12 * w
      face.x += 0.03 * w
    }

    // Up on the hind legs, forelegs folded at the knee.
    mutating func rear(_ w: Float) {
      shift += V(0, -0.050, -0.115) * w
      hips.x -= 0.80 * w
      ribs.x -= 0.94 * w
      throat.x -= 0.62 * w
      face.x -= 0.10 * w
      carry += SIMD2(1, 1) * w
      tail.x += 0.10 * w
    }

    // One leap of a bounding run. Forehooves land first, the hind pair swing
    // through under them, and the back opens and closes over the top.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = fore ? 0.03 - 0.03 * lead : 0.15 + 0.03 * lead
        let a = phase(u, delay, delay + (fore ? 0.80 : 0.79))
        let swing = arc(a)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + (fore ? 0.20 : 0.13) * abs(stride)) * swing
        paw[i].z += ((fore ? 0.20 : -0.20) * stride + 0.03 * lead) * swing * (1 - 0.6 * a)
        // Knees tuck going up, then both forehooves reach for the landing.
        if fore { paw[i].z += 0.16 * stride * pulse(u, 0.34, 0.60, 0.70, 0.86) }
      }
      let power = max(-1, min(1, stride))
      let open = pulse(u, 0.02, 0.24, 0.40, 0.64) * power
      let gather = pulse(u, 0.50, 0.74, 0.82, 1) * power
      hips.x += -0.18 * open + 0.20 * gather
      ribs.x += -0.20 * open + 0.10 * gather
      throat.x += 0.12 * open - 0.12 * gather
      face.x += 0.10 * open - 0.08 * gather
      tail.x += 0.30 * abs(open)
    }

    // Stotting: straight up off four stiff legs, back arched, tail flagged.
    mutating func stot(_ u: Float, height: Float, to end: V? = nil) {
      guard u > 0, u < 1 || end != nil else { return }
      let air = arc(u)
      if let end { track += (end - track) * smooth(u, 0.05, 0.95) }
      track.y += height * air
      let held = smooth(u, 0.02, 0.22) * (1 - smooth(u, 0.74, 0.98))
      for i in 0..<4 {
        if let end { paw[i] += (end - paw[i]) * smooth(u, 0.05, 0.95) }
        paw[i].y += (height + (i < 2 ? 0.02 : 0.015)) * air
        paw[i].z += (i < 2 ? -0.05 : 0.06) * held
      }
      hips.x += 0.12 * held
      ribs.x -= 0.10 * held
      throat.x -= 0.14 * held
      face.x += 0.05 * held
      tail.x += 1.0 * held
      ears += SIMD2(0.4, 0.4) * held
    }

    // Carry a finished rear into the blow. An early hit only gets a short one.
    private func reared(_ t: Float, _ h: Float, _ from: Float, _ to: Float, fall: Float) -> Float {
      let up = smooth(t - max(0, h), from, to)
      return up * pulse(h, 0, 0.5, 1.5, fall) + 0.45 * (1 - up) * pulse(h, 0, 3, 3, max(6.5, fall))
    }

    // Its own move. The great hoof overhead copies what this one does: a
    // stamp, a harder one, then up on the hind legs and down with everything.
    mutating func trample(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let quit = b.missed ? smooth(b.age, 76, 104) : smooth(t, 214, 254)
      let before = wait * (1 - smooth(h, 0, 5)) * (1 - quit)
      menace(0.45 * pulse(t, 4, 20, 82, 98) * before)
      for (i, at) in [Float(38), 76].enumerated() {
        let power = (0.65 + 0.35 * Float(i)) * before
        let up = pulse(t, at - 24, at - 9, at - 6, at)
        let press = pulse(t, at - 2, at + 1, at + 4, at + 16)
        paw[i] += V(0, 0.25, 0.07) * (up * power)
        shift += V((i == 0 ? -0.024 : 0.024) * up, -0.030 * press, 0.012 * press) * power
        ribs += V(-0.07 * up + 0.05 * press, 0, (i == 0 ? -0.04 : 0.04) * up) * power
        throat.x += (0.16 * press - 0.08 * up) * power
        face.x += (0.12 * press - 0.04 * up) * power
        tail.x += 0.4 * press * power
      }
      crouch(0.8 * pulse(t, 86, 95, 97, 110) * before)
      let high = max((b.missed ? 0.8 * pulse(b.age, 44, 62, 66, 76) : smooth(t, 97, 136)) * before,
        reared(t, h, 97, 136, fall: 5.5))
      rear(high)
      jab += SIMD2(0.22 + 0.10 * sin(t * 0.19), 0.12 - 0.10 * sin(t * 0.19)) * high
      let down = pulse(h, 1.5, 5, 9, 25)
      let jar = pulse(h, 4, 6, 7, 16)
      shift += V(0, -0.060 * down - 0.030 * jar, 0.045 * down)
      ribs.x += 0.12 * down
      throat.x += 0.34 * down + 0.16 * jar
      face.x += 0.40 * down + 0.10 * jar
      // Grinding it in with the near forehoof.
      paw[0].x += 0.018 * sin((h - 7) * 0.8) * pulse(h, 7, 9, 13, 18)
      let proud = pulse(h, 20, 26, 29, 37)
      throat.x -= 0.14 * proud
      face.x -= 0.14 * proud
      tail.x += 0.7 * max(jar, proud)
      pin += 0.8 * max(high, down)
      gape += 0.24 * pulse(h, 1, 4, 8, 15)
      if max(high, down) > 0.2 || before > 0.5 && t > 14 { look = .glare }
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      if b.move == .stomp {
        trample(b, wait)
        return
      }
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let fright = b.move == .bite || b.move == .astonish
      var stamps = false, darts = false
      switch b.move {
      case .scratch, .cut, .pound, .rockSmash, .strength, .falseSwipe, .karateChop, .armThrust, .doubleKick,
        .lowKick, .focusPunch, .dragonClaw, .leafBlade, .brickBreak, .knockOff, .skyUppercut: stamps = true
      case .quickAttack, .pursuit, .furyCutter, .aerialAce, .wingAttack, .rapidSpin, .flail, .fakeOut,
        .faintAttack: darts = true
      default: break
      }
      var delay: Float = 4
      switch b.move {
      case .headbutt, .vitalThrow, .bodySlam: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let spring = phase(h, delay + (stamps ? 10 : 6), 31)
      let land = pulse(h, 27, 32, 33, 37)

      if fright {
        // Walk up placid as a cow. Then the whole face goes off at once.
        let one = phase(t, 34, 76), two = phase(t, 84, 126)
        bound(to: V(0, 0, 0.30), one, height: 0.02, stride: 0.45)
        bound(to: V(0, 0, 0.62), two, height: 0.02, stride: 0.45)
        let low = smooth(t, 110, 160) * before
        throat += V(0.34, 0.10, 0) * low
        face += V(0.20, 0.16, 0.12) * low
        ears -= SIMD2(0.3, 0.3) * low
        if low > 0.3 { look = .heavy }
        bound(to: V(0.02, 0, 0.98), drive, height: 0.06, stride: 0.5)
        let boo = pulse(h, 0, delay, delay + 7, delay + 16)
        shift += V(0, 0.01, 0.06) * boo
        ribs.x -= 0.14 * boo
        throat += V(0.16, 0, 0) * boo
        face += V(-0.24, 0.03 * sin(h * 1.7), 0.05 * sin(h * 2.1)) * boo
        gape += 0.42 * boo
        ears += SIMD2(1.1, 1.1) * boo
        tail.x += 1.1 * boo
        glow += 0.45 * boo
        spin += 5 * smooth(h, 0, 18)
        if boo > 0.3 { look = .trance }
      } else if darts {
        // Gone before the grass moves. Shoulder past and hook in passing.
        let quick = b.move == .quickAttack
        let run = quick ? phase(t, 80, 124) : phase(t, 42, 100)
        crouch(0.8 * pulse(t, quick ? 40 : 8, quick ? 62 : 28, quick ? 78 : 40, quick ? 92 : 56) * before)
        bound(to: V(0.24, 0, 0.66), run, height: 0.20, stride: 1.15)
        let poise = smooth(t, quick ? 116 : 94, quick ? 142 : 122) * before
        crouch(0.35 * poise)
        throat += V(0.52, 0.16, 0.06) * poise
        face += V(0.72, 0.26, 0.22) * poise
        pin += 0.8 * poise
        bound(to: V(0.10, 0, 1.14), drive, height: 0.07, stride: 0.6)
        let hook = pulse(h, 0, delay, delay + 2, delay + 13)
        ribs += V(0.03, -0.16, -0.10) * hook
        throat += V(0.40, -0.30, -0.10) * hook
        face += V(0.62, -0.46, -0.52) * hook
        paw[0].z += 0.05 * hook
        if poise > 0.3 || hook > 0.2 { look = .glare }
      } else if stamps {
        // Up on the hind legs and down with both hooves, near then far.
        let run = phase(t, 92, 150)
        let rise = smooth(t, 146, 184) * before
        rake(t, from: 24, strokes: 1, before)
        menace(0.6 * pulse(t, 12, 34, 78, 96) * before)
        crouch(0.7 * pulse(t, 78, 90, 92, 104) * before)
        bound(to: V(0, 0, 0.66), run, height: 0.17, stride: 0.9)
        crouch(0.8 * pulse(t, 136, 146, 148, 162) * before)
        bound(to: V(0.02, 0, 1.10), drive, height: 0.02, stride: 0.3)
        let high = max(rise, reared(t, h, 146, 184, fall: delay + 9))
        let one = pulse(h, 0, delay, delay + 3, delay + 9)
        let two = pulse(h, 2, delay + 3, delay + 5, delay + 11)
        rear(high)
        jab += SIMD2(0.25 * rise + one, 0.10 * rise + two)
        // Boxing at the air while it stands there.
        jab += SIMD2(sin(t * 0.21), -sin(t * 0.21)) * 0.14 * smooth(t, 176, 190) * before
        ribs += V(0.34, -0.10, 0) * one + V(0.10, 0.12, 0) * two
        throat.x += 0.44 * one
        face.x += 0.30 * high + 0.20 * one
        pin += 0.7 * high
        gape += 0.10 * rise + 0.24 * one
        if high > 0.2 { look = .glare }
      } else {
        // The charge. Rake, rake, drop the antlers, two leaps, and hook.
        let heavy = b.move == .headbutt || b.move == .bodySlam || b.move == .doubleEdge || b.move == .facade || b.move == .outrage
        let ready = pulse(t, 8, 26, 98, 114) * before
        rake(t, from: 14, strokes: 2, before)
        menace(ready)
        crouch(0.9 * pulse(t, 86, 98, 101, 112) * before)
        let charge = smooth(t, 98, 124) * before
        bound(to: V(0, 0, 0.32), phase(t, 102, 138), height: 0.16, stride: 1.05)
        bound(to: V(0, 0, 0.70), phase(t, 139, 176), height: 0.19, stride: 1.2)
        let hold = smooth(t, 176, 190) * before
        crouch(0.45 * hold)
        throat.x += 0.72 * charge
        face.x += 0.98 * charge
        pin += 0.8 * max(ready, charge)
        bound(to: V(0.02, 0, heavy ? 0.96 : 0.92), drive, height: 0.05, stride: 0.6)
        // Down through the blow, then up and out with everything it has.
        let hit = pulse(h, 0, delay, delay + 1, delay + 6)
        let toss = pulse(h, delay + 1, delay + 7, delay + 9, delay + 19)
        shift += V(0, -0.035, 0.08) * hit + V(0, 0.02, -0.03) * toss
        hips.x += 0.10 * hit - 0.16 * toss
        ribs += V(0.10, 0, 0) * hit + V(-0.24, 0.05, 0) * toss
        throat += V(0.82, 0, 0) * hit + V(-0.34, 0.06, 0) * toss
        face += V(1.12, 0, 0) * hit + V(-0.44, 0.10, 0.16) * toss
        paw[0].y += 0.13 * toss
        paw[1].y += 0.08 * toss
        gape += 0.25 * toss
        tail.x += 0.7 * toss
        if charge > 0.3 || ready > 0.4 { look = .glare }
        if hit > 0.3 { look = heavy ? .flinch : .glare }
      }
      stot(spring, height: 0.27, to: .zero)
      crouch(0.75 * land)
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.13, stride: -0.6)
        face += V(-0.10, -0.32, 0) * arc(abort)
        if b.missed && abort < 0.7 { look = .alarm }
      }
    }

    // Growl, Roar and Howl are a bugle: neck out, muzzle climbing with the
    // note, flanks pumping, and three grunts to finish it.
    mutating func bugle(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let draw = pulse(a, 8, 40, 54, 70) * w
      let call = pulse(a, 56, 80, end - 96, end - 66) * w
      let climb = smooth(a, 60, 130)
      let quiver = sin(a * 1.35)
      crouch(0.4 * draw)
      throat += V(0.22, 0, 0) * draw
      face += V(0.30, 0, 0) * draw
      breath += 1.5 * draw - 0.6 * call
      shift += V(0, 0.004, 0.035) * call
      ribs.x -= 0.07 * call
      throat.x += (0.30 - 0.26 * climb) * call
      face.x += (-0.34 - 0.34 * climb + 0.010 * quiver) * call
      gape += (0.30 + 0.12 * climb + 0.012 * quiver) * call
      paw[0].z += 0.07 * smooth(a, 50, 64) * (1 - smooth(a, end - 60, end - 40)) * w
      paw[0].y += 0.08 * (arc(phase(a, 50, 64)) + arc(phase(a, end - 60, end - 40))) * w
      for i in 0..<3 {
        let s = end - 74 + Float(i) * 12
        let grunt = pulse(a, s, s + 3, s + 4, s + 10) * w
        shift.z += 0.02 * grunt
        throat.x += 0.09 * grunt
        face.x -= 0.10 * grunt
        gape += 0.30 * grunt
        breath -= 0.7 * grunt
      }
      pin += 0.9 * call
      tail.x += 0.5 * call
      if call > 0.35 { look = .shut } else if draw > 0.4 { look = .glare }
    }

    // The pearls. Antlers tip toward the target, the pair wind up in their
    // forks, and the stag itself goes perfectly still behind the stare.
    mutating func bewitch(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration : 250
      let gather = pulse(a, 6, 44, end - 70, end - 30) * w * (1 - smooth(h, 1, 14))
      let gaze = pulse(a, 46, 70, end - 78, end - 48) * w * (1 - smooth(h, 1, 14))
      let shot = b.status ? 0 : pulse(h, 0, 3, 9, 26)
      let force = max(min(1, max(0, b.force)) * gaze, shot)
      shift += V(0, -0.028, -0.030) * gather
      ribs.x += 0.02 * gather
      throat += V(0.24, 0, 0) * gather
      face += V(0.34, 0, 0) * gather
      // A sway so slow it is hard to be sure of.
      let drift = sin((a - 46) * 0.052)
      throat.y += 0.07 * drift * gaze
      face += V(0, 0.10 * drift, 0.13 * drift) * gaze
      shift.x += 0.014 * drift * gaze
      spin += 11 * smooth(a, 20, end - 30) * w + 6 * smooth(h, 0, 24)
      glow += (0.16 * gather + 0.22 * gaze * (0.5 + 0.5 * sin(a * 0.105)) + 0.25 * force)
      // The release: a stamp and one short thrust of the antlers.
      let stamp = b.status ? pulse(a, 60, 70, 71, 78) * w : pulse(h, -1, 1.5, 2, 5)
      paw[0].y += 0.15 * stamp
      shift += V(0, -0.03, 0.07) * shot
      throat.x += 0.26 * shot
      face.x += 0.30 * shot
      ears += SIMD2(0.5, 0.5) * gaze - SIMD2(0.8, 0.8) * shot
      pin += 0.6 * shot
      tail.x += 0.35 * force
      if gaze > 0.12 || shot > 0.1 { look = .trance } else if gather > 0.4 { look = .shut }
    }

    // Quakes and rockfalls: rear, and bring the whole weight down once.
    mutating func pound(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let rake = pulse(a, 6, 20, 60, 74) * w
      menace(0.7 * rake)
      self.rake(a, from: 14, strokes: 1, rake)
      crouch(0.8 * pulse(a, 56, 68, 70, 82) * w)
      let high = pulse(a, 70, 98, 108, 117) * w
      rear(0.86 * high)
      jab += SIMD2(0.3, 0.15) * high
      gape += 0.20 * high
      let slam = pulse(a, 110, 118, 128, 160) * w
      shift += V(0, -0.075, 0.03) * slam
      ribs.x += 0.12 * slam
      throat.x += 0.44 * slam
      face.x += 0.42 * slam
      let hold = pulse(a, 126, 150, 216, 250) * w * (1 - smooth(h, 10, 26))
      menace(0.7 * hold)
      paw[0].x += 0.05 * smooth(a, 108, 118) * (1 - smooth(a, 232, 254)) * w
      paw[1].x -= 0.05 * smooth(a, 108, 118) * (1 - smooth(a, 232, 254)) * w
      paw[0].y += 0.05 * arc(phase(a, 232, 254)) * w
      paw[1].y += 0.05 * arc(phase(a, 236, 258)) * w
      glow += 0.3 * pulse(a, 84, 116, 180, 230) * w
      spin += 7 * smooth(a, 80, 230) * w
      pin += 0.8 * max(high, slam)
      if max(rake, high) > 0.3 || slam > 0.3 || hold > 0.3 { look = .glare }
    }

    // Weather is asked for: one leg folded, antlers offered to the sky.
    mutating func invoke(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end: Float = b.status ? b.statusDuration : 220
      let kneel = pulse(a, 8, 42, 58, 84) * w
      bow(kneel)
      let lift = pulse(a, 74, 108, end - 60, end - 30) * w * (1 - smooth(b.impact, 2, 12))
      shift += V(0, 0.010, -0.02) * lift
      ribs.x -= 0.12 * lift
      throat += V(-0.30, 0.05 * sin((a - 90) * 0.06), 0) * lift
      face += V(-0.62, 0.10 * sin((a - 90) * 0.06), 0.10 * sin((a - 90) * 0.06 - 0.5)) * lift
      let tap = pulse(a, 88, 100, end - 66, end - 50) * w
      let beat = sin((a - 94) * .pi / 15)
      paw[0].y += 0.15 * max(0, beat) * tap
      paw[1].y += 0.15 * max(0, -beat) * tap
      shift.x -= 0.022 * beat * tap
      ears += SIMD2(0.7, 0.7) * lift
      tail.x += 0.7 * lift
      gape += 0.13 * lift
      spin += 13 * smooth(a, 40, end - 20) * w
      glow += 0.30 * lift + 0.12 * lift * beat
      if kneel > 0.4 || lift > 0.4 { look = .shut }
    }

    // Near knee to the ground, the other hoof forward, crown held low.
    mutating func bow(_ w: Float) {
      shift += V(-0.015, -0.150, -0.060) * w
      hips.x += 0.15 * w
      ribs.x += 0.28 * w
      throat.x += 0.26 * w
      face.x += 0.36 * w
      paw[0] += V(0, 0.055, -0.20) * w
      paw[1].z += 0.17 * w
      pin += 0.25 * w
    }

    // Anything turned inward: it kneels, and the pearls turn slowly over a
    // face gone quiet, then the head comes up with the eyes open.
    mutating func compose(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let down = pulse(a, 8, 48, end - 88, end - 46) * w
      bow(0.9 * down)
      let hum = sin((a - 48) * 0.06)
      face += V(0.03 * hum, 0, 0) * down
      breath += 0.8 * max(0, hum) * down
      spin += 9 * smooth(a, 16, end - 30) * w
      glow += (0.26 + 0.12 * hum) * down
      ears -= SIMD2(0.35, 0.35) * down
      let risen = pulse(a, end - 62, end - 42, end - 30, end - 6) * w
      throat.x -= 0.14 * risen
      face.x -= 0.10 * risen
      ears += SIMD2(0.6, 0.6) * risen
      glow += 0.25 * risen
      if down > 0.35 { look = .shut } else if risen > 0.3 { look = .glare }
    }

    // Knees first, then the rump, then round goes the neck and the chin is
    // laid along the flank.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let knees = pulse(b.age, 8, 34, end - 40, end - 12) * w
      let rump = pulse(b.age, 26, 58, end - 52, end - 24) * w
      let sleep = pulse(b.age, 56, 96, end - 82, end - 50) * w
      let slow = sin(b.age * 0.062) * sleep
      shift += V(0, -0.17 * knees - 0.245 * rump, 0.02 * rump)
      hips.x += 0.26 * (knees - rump)
      ribs.x += 0.30 * (knees - rump)
      throat += V(0.52, 0.62, 0) * sleep
      face += V(0.34 + 0.02 * slow, 1.12, 0.10) * sleep
      breath += 0.7 * slow
      ears -= SIMD2(0.5, 0.5) * sleep
      tail.x -= 0.25 * rump
      fall = max(fall, 0.45 * knees + 0.55 * rump)
      if sleep > 0.25 { look = .shut } else if knees > 0.4 { look = .heavy }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Two stots, out and back, legs stiff, contempt in the tail.
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        crouch(0.6 * (pulse(b.age, 36, 46, 48, 56) + pulse(b.age, 82, 88, 91, 100) + pulse(b.age, 134, 140, 141, 145)))
        stot(hop, height: 0.24, to: far)
        if back > 0 { stot(back, height: 0.20, to: .zero) }
        track.x += moved.x - track.x
        let slip = pulse(b.age, 50, 66, 104, 138)
        face += V(-0.06, 0.24, 0) * slip
        if slip > 0.3 { look = .alarm }
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow, .bodySlam: delay = 6
      case .stomp: delay = 5
      case .bite, .thunderShock, .peck: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 14) * ease
      let toss = pulse(t, 1, 6, 9, 20) * ease
      // Antlers down to take it on the crown. It takes it anyway.
      menace(0.75 * brace * (b.ranged ? 0.4 : 1))
      crouch(0.35 * brace + 0.3 * press)
      shift += V(-0.02, -0.055, -0.05) * blow
      hips += V(0.12, 0.14, -0.07) * blow
      ribs += V(-0.20, -0.20, 0.13) * blow + V(0.06, 0.04, 0) * press
      throat += V(-0.34, 0.18, 0.10) * toss + V(0.10, 0, 0) * press
      face += V(-0.38, 0.36, 0.34) * toss + V(0.20, -0.14, 0.08) * press
      gape += 0.34 * toss
      ears += SIMD2(-0.6, 0.5) * toss
      pin += 0.8 * blow + 0.6 * press + 0.3 * brace
      tail += V(-0.2, 0.5, 0) * toss
      if !b.knockout { shake(t - 15, 0.8 * ease) }
      if h >= 0 && max(blow, toss) > 0.12 { look = .flinch } else if press > 0.35 { look = .alarm }
        else if brace > 0.4 { look = .glare }
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skip back to those
        // prints, hold them, then come home one diagonal at a time.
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
          paw[i].y = ((fore ? 0.17 : 0.08) * arc(u) + 0.10 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.045 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      let crushed = b.move == .stomp || b.move == .bodySlam
      if crushed && h >= 0 && !b.knockout {
        // Flat on the grass for as long as the weight is on it.
        let flat = pulse(t, -2.5, 1, 10, 16)
        shift += (V(0, -0.40, 0) - shift) * flat
        hips += (V(0.04, 0, 0) - hips) * flat
        ribs += (V(0.02, 0, 0) - ribs) * flat
        throat += (V(1.05, 0.12, 0) - throat) * flat
        face += (V(0.30, 0.20, 0.10) - face) * flat
        ears -= SIMD2(0.8, 0.8) * flat
        fall = max(fall, flat)
      }
      // Already pressed to the ground, so it goes down sooner.
      if b.knockout { collapse(crushed ? t + 9 : t) }
    }

    // Shot through the heart. It stands, the front knees go, it holds its
    // crown up for one more breath, the rump rolls and the neck is laid out.
    mutating func collapse(_ t: Float) {
      let stagger = pulse(t, 5, 10, 12, 18)
      let knees = smooth(t, 11, 20)
      let rump = smooth(t, 17, 30)
      let proud = pulse(t, 14, 20, 23, 31)
      let neck = smooth(t, 23, 36)
      let clear = smooth(t, 4, 14)
      shift += (V(0.025 * stagger, -0.02 - 0.20 * knees - 0.215 * rump, 0.03 * knees) - shift) * clear
      hips += (V(0.28 * (knees - rump), 0.05, -0.05 * stagger + 0.30 * rump) - hips) * clear
      ribs += (V(0.34 * (knees - rump), 0.02, 0.05 * stagger + 0.24 * rump) - ribs) * clear
      throat += (V(-0.20 * proud + 1.22 * neck, 0.16 * neck, 0.14 * neck) - throat) * clear
      face += (V(-0.34 * proud + 0.40 * neck, 0.10 * proud + 0.22 * neck, 0.12 * proud + 0.30 * neck) - face) * clear
      gape += (0.22 * proud - gape) * clear
      pin += (0.5 * neck - pin) * clear
      ears += (SIMD2(-0.7, -0.7) * neck - ears) * clear
      tail += (V(-0.30 * rump, 0.20 * rump, 0) - tail) * clear
      breath *= 1 - neck
      fall = max(fall, 0.5 * knees + 0.5 * rump)
      if t > 24 { look = .shut } else if t > 13 { look = .heavy }
    }

    // Over a beaten opponent it tosses its crown and rakes the ground. For
    // the trainer it stots, twice, and bugles from the landing.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        crouch(0.9 * pulse(t, 0, 7, 9, 15) * w)
        stot(phase(t, 12, 38), height: 0.40)
        crouch(0.8 * pulse(t, 35, 40, 41, 48) * w)
        stot(phase(t, 44, 60), height: 0.15)
        crouch(0.5 * pulse(t, 57, 61, 62, 69) * w)
        let call = smooth(t, 62, 74) * w
        ribs.x -= 0.08 * call
        throat.x -= 0.10 * call
        face += V(-0.44, 0.10, 0.06 * sin(t * 0.25)) * call
        gape += 0.36 * call
        paw[0] += V(0, 0.20, 0.10) * call
        shift += V(-0.03, 0, -0.02) * call
        tail.x += 0.9 * smooth(t, 58, 70) * w
        spin += 9 * smooth(t, 10, 90) * w
        glow += 0.3 * pulse(t, 14, 26, 60, 90) * w
        if t > 9 { look = .pleased }
      } else {
        let toss = (pulse(t, 2, 9, 11, 19) + 0.8 * pulse(t, 19, 25, 27, 36)) * w
        menace(0.5 * (pulse(t, -4, 3, 4, 9) + pulse(t, 13, 19, 20, 25)) * w)
        throat.x -= 0.26 * toss
        face += V(-0.42, 0.10, 0.12) * toss
        gape += 0.24 * toss
        tail.x += 0.7 * pulse(t, 0, 8, 46, 60) * w
        rake(t, from: 16, strokes: 1, w)
        if toss > 0.3 { look = .pleased }
      }
    }

    // Folded like a fawn in the light. The hooves reach, land and spread.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      shift.y -= 0.06 * folded
      ribs.x += 0.10 * folded
      throat.x += 0.50 * folded
      face.x += 0.46 * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.20 : 0.16) * folded
        paw[i].z += (i < 2 ? -0.06 : 0.12) * folded
      }
      crouch(1.0 * pulse(t, -5, 1, 2, settle))
      let proud = pulse(t, settle - 3, settle + 8, settle + 20, settle + 40)
      throat.x -= 0.16 * proud
      face += V(-0.16, 0.10, 0) * proud
      ears += SIMD2(0.7, 0.7) * proud
      tail.x += 0.8 * proud
      spin += 6 * smooth(t, -10, settle + 36)
      glow += 0.35 * pulse(t, -6, 4, 10, settle + 30)
      if t < 1 { look = .shut } else if proud > 0.4 { look = .glare }
      shake(t - settle - 44, 0.7)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // The performance as it stood some frames ago. Ears, tail and neck are
  // driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var owned = false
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
    var busy = smooth(cheer, 0, 9)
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
      } else if b.knockout {
        busy = max(busy, smooth(b.impact, 24, 34) * (1 - smooth(b.impact, 78, 90)))
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    // Moves own the prints, so keep the idle hoof apart until they are done.
    let idle = out.stance.paw
    out.stance.paw = Array(repeating: .zero, count: 4)
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Four planted hooves allow the
    // spine a quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.32 * tanh(root.yaw * motion / 0.32)
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .dig, .rollout, .dive, .fly:
          // The move throws the whole body about. Just fold up inside it.
          out.owned = true
          out.yaw = 0
          let ball = smooth(b.age, 24, 60) * weight
          out.stance.crouch(0.6 * ball)
          out.stance.throat.x += 0.45 * ball
          out.stance.face.x += 0.50 * ball
          out.stance.pin += 0.8 * ball
          if ball > 0.4 { out.stance.look = .shut }
        case .rest: out.stance.rest(b, weight)
        case _ where b.ranged || b.targetsSelf:
          out.stance.track = moved
          for i in 0..<4 { out.stance.paw[i] = moved * (b.targetsSelf ? 1 : i < 2 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .growl, .roar, .howl, .screech, .supersonic: out.stance.bugle(b, weight)
          case .rainDance, .sunnyDay, .hail, .sandstorm, .dragonDance, .swordsDance: out.stance.invoke(b, weight)
          case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow, .frenzyPlant: out.stance.pound(b, weight)
          case _ where b.targetsSelf: out.stance.compose(b, weight)
          default: out.stance.bewitch(b, weight)
          }
        default:
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          out.stance.celebrate(b.impact - (b.move == .absorb ? 68 : 30), 1 - smooth(cheer, 0, 8), jump: false)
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
      // The finish shot also turns and hops the root. Match it to undo it,
      // but keep its quarter turn to the camera for the closing pose.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * smooth(cheer, 4, 45) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
      out.stance.whirl += 1.38 * smooth(cheer, 13, 37)
    }
    for i in 0..<4 { out.stance.paw[i] += idle[i] }
    out.yaw -= actor * out.stance.heading
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 49, joints[6].name == "Head", joints[10].name == "Brush",
      joints[11].name == "LEar", joints[23].name == "REar", joints[35].name == "Flinch",
      joints[48].name == "BreathChin"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 9)
    if now.cast {
      // A shove carries the prints. Step them along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      for i in 0..<4 {
        let v = (now.stance.paw[i] - before.stance.paw[i]) * V(1, 0, 1)
        now.stance.paw[i].y = max(now.stance.paw[i].y, 0.06 * smooth(length(v), 0.002, 0.016))
      }
    }
    let frame: M
    if now.owned {
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let forward = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(forward.y, -forward.x)), 0, dot(root.position, forward))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw + near * now.stance.whirl - root.yaw, axis: up)
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V, _ size: V = V(1, 1, 1)) -> M {
    var m = M(q) * M(diagonal: SIMD4(size, 1))
    let p = m * SIMD4(from, 1)
    m.columns.3 = SIMD4(to - V(p.x, p.y, p.z), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Circle of intersection of the two reach spheres. Project the pole into
  // that circle, and slide a deep knee out around it above the grass.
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
      axis = high * rise + side * (sqrt(1 - rise * rise) * (dot(side, axis) < 0 ? -1 : 1))
    }
    return center + axis * radius
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, q = late.stance, r = later.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot), size)
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - q.track) / 4, v1 = (q.track - r.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 17))
    let rush = max(-1, min(1, v0.z * 13))
    let sink = v0.y + (p.shift.y - q.shift.y) / 4
    let bounce = max(-0.55, min(0.55, -sink * 12))
    let whip = (q.face - p.face) * angles
    let spun = near * max(-0.5, min(0.5, (q.whirl - p.whirl) * 0.7))

    let swell = max(-0.6, min(1.6, p.breath))
    attach(0, hips)
    let loin = simd_slerp(hips, ribs, 0.45)
    attach(1, loin)
    attach(2, loin * turn(V(0.05 * bounce, 0, 0)), V(1 + 0.040 * swell, 1 + 0.030 * swell, 1))
    attach(3, ribs)
    // Two links of neck, so it can bow without folding like a hose.
    let crest = turn(V(-0.05 * bounce + 0.03 * surge, 0, 0))
    attach(4, simd_slerp(ribs, throat, 0.58) * crest)
    attach(5, simd_slerp(throat, head, 0.22) * crest)
    attach(6, head)
    let gape = max(0, min(0.44, p.gape))
    attach(7, head * turn(V(0.80 * gape + 0.07 * p.chew.y, 0.10 * near * p.chew.x, 0)))
    m[7].columns.3 += m[6] * SIMD4(V(0.012 * near * p.chew.x, 0, 0), 0)
    attach(8, head * turn(V(-0.10 * p.sniff - 0.10 * gape, 0, 0)), V(repeating: 1 + 0.045 * p.sniff))

    // The brush swings late behind its dock.
    let dock = simd_slerp(hips, ribs, 0.1) * turn(V(
      max(-0.45, min(1.25, 0.72 * p.tail.x + 0.16 * bounce)), 0.55 * p.tail.y + 0.3 * near * spun, 0) * angles)
    attach(9, dock)
    let flick = V(0.34 * q.tail.x + 0.9 * (q.tail.x - p.tail.x) * 0.3 + 0.24 * bounce,
      0.5 * q.tail.y + 0.5 * (r.tail.y - q.tail.y), 0)
    attach(10, dock * turn(V(max(-0.4, min(0.7, flick.x)), max(-0.6, min(0.6, flick.y)), 0) * angles),
      V(1 + 0.10 * max(0, min(1, p.tail.x)), 1, 1))

    for (k, s) in [(11, Float(1)), (23, Float(-1))] {
      let mine = s == near
      // Up to listen, flat along the neck in a temper, always a beat late.
      let ear = mine ? p.ears.x : p.ears.y
      let was = mine ? q.ears.x : q.ears.y
      let raise = max(-0.5, min(0.95, 0.62 * ear - 0.22 * p.pin - 0.30 * bounce + 0.35 * s * whip.z))
      let back = max(-0.40, min(0.95, 0.72 * p.pin - 0.22 * ear + 0.30 * max(0, rush) + s * (0.45 * whip.y + 0.5 * spun)))
      let root = head * turn(V(0.25 * whip.x, s * back, s * raise))
      attach(k, root)
      attach(k + 1, root * turn(V(0.3 * whip.x - 0.12 * bounce, s * 0.35 * back,
        s * max(-0.5, min(0.5, 0.55 * (was - ear) + 0.12 * raise - 0.20 * bounce)))))
      attach(k + 2, head)
      // Pearls turn against each other and swell when they are working.
      let size = 1 + 0.55 * max(0, min(1, p.glow))
      attach(k + 3, head * Q(angle: -s * p.spin, axis: forward), V(repeating: size))
    }

    // One face in front, the rest behind the bone.
    let look = p.look ?? .calm
    func slide(_ i: Int, _ parent: Int, _ by: V) {
      m[i] = m[parent]
      m[i].columns.3 += m[parent] * SIMD4(by, 0)
    }
    for i in 0..<8 {
      let shown = i == look.rawValue, home = i == Look.calm.rawValue
      slide(35 + i, 6, shown == home ? .zero : shown ? -eyeRest : eyeRest)
    }
    let mouth = gape > 0.20 ? 1 : gape > 0.055 ? 2 : 0
    for i in 0..<3 {
      let shown = i == mouth, home = i == 0
      let by = shown == home ? .zero : shown ? -mouthRest : mouthRest
      slide(43 + 2 * i, 6, by)
      slide(44 + 2 * i, 7, by)
    }

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched cannons.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q, Float)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = (s > 0 ? 15 : 27) + (fore ? 1 : 4)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      let carry = fore ? min(1, max(0, i == 0 ? p.carry.x : p.carry.y)) : 0
      let jab = fore ? min(1.2, max(0, i == 0 ? p.jab.x : p.jab.y)) : 0
      if fore {
        // The shoulder blade slides with the hoof.
        let glide = min(0.5, max(-0.5, excursion.z)) * (1 - carry)
        attach(limb - 1, ribs * turn(V(-0.32 * glide - 0.24 * max(0, p.paw[i].y - p.track.y) - 0.35 * carry * jab, 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        base.x + s * (fore ? -0.010 + 0.030 * p.fall : 0.004 + 0.050 * p.fall),
        base.y,
        base.z + (fore ? 0.030 * lead * (1 - p.fall) : -0.010 - 0.034 * lead * (1 - p.fall)))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      // Lying down: forehooves fold back under the brisket, hind ones slip
      // forward beside the belly.
      ankle.z += p.fall * (fore ? 0.02 : 0.24)
      ankle.y -= 0.020 * p.fall
      // A lifted hoof hangs from the fetlock and flattens before it lands.
      let trail = ankle.z - base.z
      let pitch = min(3.0 * height, max(-1.2 * height, min(1.05, 2.4 * height)
        - 1.2 * trail * smooth(height, 0, 0.1)))
      var toe = turn(V(pitch * (1 - p.fall) + (fore ? 2.85 : 0.25) * p.fall, 0.02 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.002
      if carry > 0 {
        // Slung from the shoulder, knee high and hoof under it. A jab opens
        // the leg out along the line of the blow.
        let hang = V(-0.02 * s, -0.17, 0.17), out = V(-0.04 * s, -0.10 - 0.10 * jab, 0.50)
        let held = socket + center + ribs.act(hang) * (1 - min(1, jab)) + V(out.x, out.y, out.z) * min(1, jab)
        ankle += (held - ankle) * carry
        toe = simd_slerp(toe, turn(V(1.15 - 0.95 * min(1, jab), 0, 0)), carry)
      }
      let free = max(carry, smooth(height, 0, 0.02))
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.90)
      if free > 0 || length(flat) > total * 0.97 {
        ankle -= flat * (1 - span / max(length(flat), 0.00001))
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004)) * (1 - smooth(carry, 0, 0.35))
      feet.append((ankle, toe, carry))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 16 : 28
      let k = a + 3
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
      }
      var (wrist, hand, _) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      // A hoof folded under the chest cannot come closer than the bones let.
      var reach = wrist - center - arm
      if p.fall > 0 {
        // Couched: knee out in front on the grass, cannon folded back along
        // the ground beneath it, hoof tucked by the brisket.
        let bed = 0.055 + p.track.y - center.y
        let drop = min(upper * 0.96, max(0, arm.y - bed))
        let ahead = sqrt(upper * upper - drop * drop) - lower * 0.98
        reach += (V(s * 0.015, -drop, ahead) - reach) * p.fall
        // The toe swings through straight down as the fetlock turns over.
        reach.y += 0.11 * arc(p.fall)
      }
      let far = min(upper + lower - 0.001, max(upper - lower + 0.012, length(reach)))
      reach *= far / max(0.0001, length(reach))
      wrist = arm + reach + center
      // The knee of a foreleg is a wrist. It only ever breaks forward.
      let line = normalize(reach)
      let knee = hinge(
        arm, wrist - center, upper, lower,
        cross(line, right) + right * (s * 0.03), floor: 0.050 + p.track.y * p.fall - center.y)
      aim(a, a + 1, arm, knee)
      aim(a + 1, a + 2, knee, wrist - center)
      attach(a + 2, hand)

      // Hind leg. A virtual hip-to-hock link shortens with compression from
      // its length at the bind; the stifle opens forward of it and leaves
      // the shank to point down to the fetlock.
      let (landing, foot, _) = feet[i + 2]
      var heel = landing
      let hip = point(m[0], j[k].pivot)
      let room = 0.26 * (1 - p.fall)
      let fold = length(heel - center - hip)
      if fold < room, heel.y > j[k + 3].pivot.y {
        let level = length((heel - center - hip) * V(1, 0, 1))
        heel.y = max(j[k + 3].pivot.y, center.y + hip.y - sqrt(max(0, room * room - level * level)))
      }
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let stand = length(j[k + 3].pivot - j[k].pivot)
      let bent = length(j[k + 2].pivot - j[k].pivot) + 0.58 * (d - stand)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.004, max(cannon - d + 0.004, max(0.10, bent))))
      var hock = hinge(
        hip, heel - center, virtual, cannon, V(s * (0.03 + 0.2 * p.fall), 0, -1), floor: 0.075 - center.y)
      if p.fall > 0 {
        // Lying, the whole shank rests along the grass.
        let sole = heel - center
        let drop = 0.085 - heel.y
        let flat = yaw.act(V(s * 0.10, 0, -1))
        let lain = sole + normalize(flat) * sqrt(max(0, cannon * cannon - drop * drop)) + up * drop
        hock = sole + normalize(hock + (lain - hock) * p.fall - sole) * cannon
        let limit = thigh + shin - 0.004
        if length(hock - hip) > limit {
          hock = hinge(hip, sole, limit, cannon, hock - sole, floor: 0.065 - center.y)
        }
      }
      let bend = cross(hock - hip, right) + right * (s * (0.02 + 0.10 * p.fall))
      let stifle = hinge(hip, hock, thigh, shin, bend)
      aim(k, k + 1, hip, stifle)
      aim(k + 1, k + 2, stifle, hock)
      aim(k + 2, k + 3, hock, heel - center)
      attach(k + 3, foot)
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
