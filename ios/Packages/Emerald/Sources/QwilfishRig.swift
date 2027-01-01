import simd

// National and BPEE 211, packed by skin211.mjs. A bad-tempered balloon.
// Breath is everything. A gulp floats it, a leak sinks it, and any scare
// or blow goes through the hide first, then the quills, then the paddle.
enum QwilfishRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Rubber. Starts at full stretch and rings down to nothing by the end.
  private static func ring(_ t: Float, _ span: Float) -> Float {
    guard t > 0, t < span else { return 0 }
    let left = 1 - t / span
    return cos(t * 0.62) * left * left
  }

  // Both in joint order.
  private enum Lid: Int { case wince, wide, sleep, narrow, happy }
  private enum Lips: Int { case grin, roar, whistle, gasp }

  private struct Fish {
    let near: Float          // local X toward the camera
    var center = V(0, 0.86, 0.10)
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var puff: Float = -0.12  // -1 is an empty skin, 1 a tight ball
    var squash: Float = 0, press: Float = 0  // flattened downward, and from the front
    var flop: Float = 0      // and across, when it is lying on a cheek
    var slosh = V.zero       // the water inside, late for every turn
    var cheek: Float = 0
    var quill: Float = 0.62  // 0 slack, 1 on end
    var rake: Float = 0      // and swept toward the nose
    var ripple = [Float](repeating: 0, count: 6)
    var stem: Float = 0, paddle: Float = 0, tip: Float = 0
    var droop: Float = 0, fan: Float = 0
    var kiss: Float = 0
    var lips: Lips? = nil
    var blink: Float = 0, squint: Float = 0, shock: Float = 0
    var joy: Float = 0, pain: Float = 0
    var ground: Float = 0, clear: Float = 0  // rests on the lowest point, or above it
    var full: Float = 0      // 1 refuses to be shrunk by the stage
    var own: Float = 0       // 1 replaces the stage's travel with center
    var pin: Float = 0       // 1 holds the lips where the move draws its jet
    var spout = V(0, 0.448, 0.617)

    init(_ near: Float) {
      self.near = near
      yaw = 0.16 * near
    }

    // One sculling stroke. The stalk pulls and the paddle follows through,
    // which shoves the round body the other way.
    mutating func kick(_ t: Float, _ s: Float, _ w: Float) {
      func beat(_ t: Float) -> Float { pulse(t, 0, 7, 8, 18) - 0.55 * pulse(t, 12, 21, 23, 37) }
      stem += 0.42 * s * w * beat(t)
      paddle += 0.50 * s * w * beat(t - 3)
      tip += 0.46 * s * w * beat(t - 6)
      fan += 0.5 * w * abs(beat(t - 5))
      yaw -= 0.075 * s * w * beat(t - 2)
      center.z += 0.030 * w * pulse(t, 4, 14, 18, 46)
      slosh.x += 0.018 * s * w * beat(t - 7)
    }
    mutating func paddle(_ t: Float, every n: Float, _ w: Float) {
      guard w > 0.001, t >= 0 else { return }
      let k = (t / n).rounded(.down)
      for i in 0...3 where k >= Float(i) {
        let beat = k - Float(i)
        kick(t - beat * n, Int(beat) & 1 == 0 ? 1 : -1, w)
      }
    }
    // Bristles from the brow back to the heels.
    mutating func shiver(_ t: Float, _ w: Float) {
      let late: [Float] = [0, 8, 18, 10, 3, 16]
      for i in 0..<6 {
        let u = t - late[i]
        ripple[i] += w * (pulse(u, 0, 4, 5, 13) - 0.4 * pulse(u, 9, 16, 17, 27))
      }
    }

    mutating func idle(_ tick: Int, _ w: Float) {
      // Two different breaths, one deep and one shallow. The gulp comes
      // first and lifts it, then the air goes and so does the height.
      let t = Float(tick % 692), c = Float(tick % 173)
      let deep: Float = (tick / 173) & 1 == 0 ? 1 : 0.6
      let full = smooth(c, 6, 33) * (1 - smooth(c, 88, 130)) * deep
      let float = smooth(c, 22, 78) * (1 - smooth(c, 104, 171)) * deep
      puff += w * (0.52 * full - 0.12)
      cheek += w * (0.8 * pulse(c, 8, 19, 22, 38) + 0.3 * pulse(c, 82, 94, 104, 124)) * deep
      center.y += w * (0.125 * float - 0.055)
      pitch += w * (-0.085 * pulse(c, 14, 34, 52, 86) + 0.07 * pulse(c, 100, 124, 136, 166)) * deep
      slosh.y += w * (0.020 * pulse(c, 28, 44, 48, 74) - 0.022 * pulse(c, 108, 128, 134, 160))
      quill += w * 0.22 * (full - 0.4)
      if w > 0.4 {
        if c > 5 && c < 26 { lips = .whistle }
        kiss += w * (0.5 * pulse(c, 2, 7, 18, 27) + 0.8 * pulse(c, 84, 92, 108, 122))
      }

      // It strokes only when it has begun to drift.
      kick(c - 47, 1, 0.8 * w)
      kick(c - 61, -1, w)
      kick(c - 139, tick % 346 < 173 ? 1 : -1, 0.62 * w)
      droop += w * 0.14 * pulse(c, 82, 112, 126, 150)

      // Eyes you from the side, bristles at you, turns back unimpressed.
      let stare = pulse(t, 66, 92, 146, 176)
      yaw += w * near * 0.40 * stare
      roll += w * near * 0.075 * stare
      squint += w * pulse(t, 78, 82, 158, 163)
      shiver(t - 112, 0.62 * w)
      shiver(t - 131, 0.38 * w)

      // Hiccups itself up to full size, and has to sit there deflating.
      let hic = t - 404
      let pop = pulse(hic, 0, 5, 22, 88)
      puff += w * (1.05 * pop + 0.20 * ring(hic - 4, 34))
      quill += w * (0.62 * pop + 0.3 * ring(hic - 5, 30))
      center.y += w * (0.13 * pulse(hic, 1, 11, 30, 92) - 0.05 * pulse(hic, -14, -4, -2, 3))
      center.z -= w * 0.09 * pulse(hic, 0, 7, 16, 60)
      pitch -= w * 0.20 * pulse(hic, 0, 6, 11, 34)
      shock += w * pulse(hic, -1, 0, 26, 29)
      if w > 0.4 {
        if hic >= 0 && hic < 14 { lips = .gasp }
        if hic > 32 && hic < 82 {
          lips = .whistle
          kiss += w * (0.7 + 0.22 * sin(hic * 1.7))
        }
      }
      yaw -= w * near * 0.16 * pulse(hic, 34, 52, 78, 104)
      stem += w * 0.10 * sin(hic * 0.8) * pulse(hic, 32, 42, 70, 86)
      squint += w * pulse(hic, 36, 38, 84, 88)

      // Rattles every quill at once like a warning, late in the cycle.
      let rattle = pulse(t, 604, 612, 636, 650) * w
      quill += rattle * (0.4 + 0.24 * sin(t * 1.55))
      puff += 0.3 * rattle
      squint += rattle

      for start: Float in [38, 196, 209, 318, 507, 588] {
        blink += w * pulse(t, start, start + 3, start + 4, start + 9)
      }
    }

    // Falls out of the light as an empty skin, and goes off like an airbag
    // when it touches the turf.
    mutating func emerge(_ t: Float, _ land: Float) {
      let a = t - land
      let slack = 1 - smooth(a, 0, 5)
      let hit = pulse(a, -2, 1, 2, 9)
      let full = pulse(a, 0, 5, 16, 42)
      puff += -0.85 * slack + 1.25 * full + 0.25 * ring(a - 5, 30)
      quill += -0.95 * slack + 0.75 * full + 0.35 * ring(a - 6, 28)
      squash += 0.20 * hit
      ground = max(ground, 1 - smooth(a, 3, 12))
      clear += 0.55 * (1 - smooth(a, -16, 0)) + 0.16 * arc(a, 3, 24)
      center.y += 0.17 * arc(a, 4, 30)
      pitch += 0.34 * slack - 0.24 * pulse(a, 1, 8, 12, 27)
      roll += near * (0.3 * slack - 0.10 * pulse(a, 8, 17, 20, 34))
      stem += 0.4 * slack
      paddle += 0.5 * slack - 0.35 * pulse(a, 2, 9, 11, 22)
      droop -= 0.4 * slack - 0.35 * hit
      blink += slack
      squint += pulse(a, 14, 17, 36, 42)
      let left = 1 - smooth(t, 50, 69)
      shiver(a - 13, 0.6 * left)
      if a >= 2 && a < 17 { lips = .roar }
      kick(a - 6, 1, 0.9 * left)
      kick(a - 19, -1, 0.7 * left)
    }

    // Slim down, dart in, and only then blow up in the target's face.
    mutating func charge(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let quick = b.move == .bite || b.move == .headbutt || b.move == .facade
      let drive: Float = b.move == .bite ? 4 : b.move == .headbutt ? 6 : b.move == .facade ? 7 : 5
      let wheel: Bool
      switch b.move {
      case .rollout, .facade, .doubleEdge, .outrage, .strength, .rapidSpin, .flail: wheel = true
      default: wheel = false
      }
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let ready = w * (1 - hit)
      let wind = (quick ? pulse(t, 3, 30, 38, 56) : pulse(t, 14, 70, 86, 116)) * ready
      let dash = quick ? smooth(t, 44, 78) : smooth(t, 96, 158)
      let rush = dash * ready
      let after = h - drive
      let stay = hit * (1 - smooth(after, 4, 25))
      let bounce = arc(after, 4, 27)
      own = max(own, w)
      center.z += -0.36 * wind + 0.50 * rush + 1.12 * stay
      center.x += near * (0.13 * wind + 0.10 * arc(after, 4, 30))
      squint += wind + rush

      if wheel {
        // Fill up, tip over and bowl along the turf on its own quills.
        let fill = quick ? smooth(t, 4, 34) : smooth(t, 18, 78)
        puff += 1.1 * fill * ready + 0.15 * rush + 0.75 * stay
        quill += 0.55 * fill * ready + 0.6 * stay
        ground = max(ground, rush * (1 - smooth(t, quick ? 72 : 146, quick ? 90 : 170)))
        clear += 0.02 + 0.10 * arc(t, quick ? 44 : 96, quick ? 60 : 120)
        center.y += -0.06 * wind + 0.10 * hit * (1 - smooth(after, 0, 6))
        // Whole turns, so the wait and the way home need no unwinding.
        pitch += -0.35 * wind + 4 * .pi * dash + 2 * .pi * hit
        full = max(full, w)
        droop -= 0.5 * rush
        stem += 0.10 * wind
        cheek += 0.8 * fill * ready
        blink += 0.6 * pulse(t, quick ? 46 : 98, quick ? 52 : 106, quick ? 70 : 144, quick ? 76 : 152)
      } else {
        // Wrung out thin, quills flat along the hide and the tail cocked.
        let thin = max(wind, rush)
        puff -= 0.72 * thin
        quill -= 0.95 * thin
        rake -= 0.3 * rush
        center.y += (-0.10 * wind + 0.09 * arc(t, quick ? 44 : 94, quick ? 80 : 162)) * ready
        center.y -= 0.03 * rush
        pitch += -0.22 * wind + 0.13 * rush
        yaw += near * (0.34 * wind - 0.10 * rush)
        roll -= near * 0.16 * wind
        stem += near * 0.62 * wind
        paddle += near * 0.5 * wind
        tip += near * 0.4 * wind
        // Fast strokes carry it in. Short ones hold it there, straining.
        let go: Float = quick ? 42 : 94
        paddle(t - go, every: 11, 0.95 * rush * (1 - 0.45 * smooth(t, go + 60, go + 90)))
        if b.contact != nil && !b.missed {
          let bang = smooth(h, 0.5, drive)
          puff += (1.35 * bang * (1 - smooth(after, 13, 34)))
          quill += (0.75 * bang * (1 - smooth(after, 14, 32)))
          if h > 1 && h < drive + 9 { lips = .roar }
        }
        if b.move == .headbutt {
          pitch += 0.34 * stay
          rake += 0.7 * stay
        }
      }

      // The ball gives against whatever it hit, then throws itself off.
      let dent = pulse(after, -2, 0, 1, 5)
      press += 0.25 * dent - 0.16 * pulse(after, 3, 7, 9, 15)
      puff += 0.14 * ring(after - 2, 30)
      quill += 0.22 * ring(after - 1, 26)
      slosh.z += 0.05 * dent - 0.05 * pulse(after, 4, 9, 11, 19)
      center.y += 0.30 * bounce - 0.06 * pulse(after, 21, 27, 28, 33)
      pitch -= 0.55 * pulse(after, 3, 11, 13, 28)
      roll += near * 0.30 * pulse(after, 4, 13, 15, 29)
      droop -= 0.45 * pulse(after, 2, 9, 11, 24)
      stem -= near * 0.45 * pulse(after, 0, 5, 7, 17)
      paddle += near * 0.5 * pulse(after, 5, 13, 14, 25)
      squint += hit * (1 - smooth(after, 26, 30))

      if b.missed {
        // Blows up over nothing, drifts past, and leaks its way home.
        let a = b.age
        let slip = pulse(a, 62, 90, 97, 138)
        let boom = pulse(a, 74, 80, 92, 128)
        center.z += 0.62 * slip
        center.x -= near * 0.22 * slip
        puff += 1.25 * boom + 0.2 * ring(a - 80, 30)
        quill += 1.0 * boom
        roll -= near * 0.30 * pulse(a, 70, 90, 98, 130)
        yaw += near * 0.55 * pulse(a, 88, 108, 112, 142)
        shock += pulse(a, 86, 87, 116, 119)
        if a > 98 && a < 128 { lips = .whistle; kiss += 0.8 }
        paddle(a - 104, every: 13, pulse(a, 104, 110, 128, 143))
      }
    }

    // Take on far too much water, then hose it out until the skin hangs
    // loose. The tail has to swim against its own jet.
    mutating func hose(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 1, 9))
      let sip = pulse(t, 3, 34, 42, 54) * hold
      let pour = smooth(t, 44, 56) * hold
      let gone = smooth(t, 52, 215)
      let burst = pulse(h, 0, 3, 5, 12)
      let empty = pulse(h, 4, 11, 16, 34)
      pin = max(pin, smooth(t, 8, 40) * w * (1 - smooth(h, 8, 22)))
      puff += 1.45 * sip + pour * (1.15 - 1.05 * gone) + 0.35 * burst - 0.7 * empty
      puff += 0.12 * ring(t - 47, 34) * hold
      quill += 0.5 * sip + pour * (0.5 - 0.35 * gone) + 0.5 * burst - 0.7 * empty
      cheek += 1.1 * sip + pour * (0.9 + 0.22 * sin(t * 0.9)) + burst
      squash += 0.05 * sip
      pitch += -0.16 * sip + 0.05 * pour - 0.12 * burst + 0.15 * empty
      roll += near * 0.07 * pulse(t, 10, 26, 30, 46) * hold + 0.012 * sin(t * 1.3) * pour
      center.z -= 0.05 * sip + 0.05 * burst
      slosh.y -= 0.045 * sip
      slosh.z -= 0.035 * pour
      kiss += 0.35 * sip + 1.05 * pour + 0.9 * burst + 0.4 * empty
      squint += pour + burst
      blink += 0.55 * pulse(h, 10, 14, 19, 26) * w
      droop += 0.35 * empty
      if hold > 0.2 && t > 8 && t < 42 { lips = .gasp } else if pour + burst > 0.2 { lips = .whistle }
      else if empty > 0.4 { lips = .gasp }
      paddle(t - 48, every: 15, 0.72 * pour)
    }

    // Sights down its quills, then one hard spit with every spine behind it.
    mutating func needle(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 7))
      let load = pulse(t, 8, 42, 48, 84) * hold
      let aim = smooth(t, 50, 96) * hold
      let spit = pulse(h, 0, 4, 6, 18), rock = pulse(h, 9, 18, 20, 32)
      pin = max(pin, smooth(t, 40, 92) * w * (1 - smooth(h, 8, 24)))
      spout = V(0, 0.52, 0.56)
      puff += 0.95 * load + 0.85 * aim - 0.55 * spit + 0.10 * ring(h - 4, 26)
      quill += 0.35 * load + 0.5 * aim + 0.7 * spit - 0.4 * rock
      rake += -0.55 * load + 0.9 * aim + 0.55 * spit - 0.3 * rock
      if t > 90 { quill += 0.10 * sin(t * 1.4) * aim }
      shiver(t - 58, 0.6 * w)
      cheek += 0.6 * load + 1.0 * aim - 0.6 * spit
      pitch += -0.24 * load + 0.03 * aim + 0.18 * spit - 0.15 * rock
      yaw += near * 0.30 * load
      roll -= near * 0.12 * load
      center.z += -0.10 * load + 0.10 * spit - 0.05 * rock
      press -= 0.10 * spit
      kiss += 0.4 * aim + 1.3 * spit
      squint += load + aim + spit
      stem += near * (0.35 * load - 0.45 * spit + 0.25 * rock)
      paddle += near * (0.35 * load - 0.5 * pulse(h, 3, 8, 10, 21))
      if aim + spit > 0.3 { lips = .whistle }
      paddle(t - 100, every: 27, 0.35 * aim)
    }

    // All twelve out, eyes screwed shut, tail folded in behind.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let end: Float = b.move == .protect ? 146 : 158
      let tuck = pulse(t, 14, 40, end, end + 40) * w
      let gulp = pulse(t, 2, 11, 13, 22) * w
      let ping = t - 86
      own = max(own, tuck)
      center.y += -0.07 * gulp + 0.05 * tuck
      center.z -= 0.08 * tuck
      puff += -0.35 * gulp + 1.35 * tuck + 0.20 * ring(t - 38, 32) * w + 0.16 * ring(ping, 34) * w
      quill += -0.3 * gulp + 0.72 * tuck + 0.4 * ring(t - 40, 30) * w + 0.35 * ring(ping, 30) * w
      press += 0.09 * pulse(ping, 0, 2, 3, 10) * w
      pitch += 0.10 * tuck - 0.10 * pulse(ping, 0, 4, 6, 20) * w
      stem += near * 0.75 * tuck
      paddle += near * 0.85 * tuck
      tip += near * 0.55 * tuck
      cheek += 0.8 * tuck
      let peek = pulse(t, end - 24, end - 20, end - 4, end) * w
      if peek > 0.5 { shock += 1 } else { pain += tuck; blink += 1.2 * tuck }
      if gulp > 0.2 { lips = .gasp }
    }

    // Wind down on to the grass and go flat, breathing in a snore.
    mutating func doze(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let down = pulse(t, 34, 78, 158, 198) * w
      let yawn = pulse(t, 8, 26, 38, 52) * w
      let snore = pulse(t, 84, 104, 108, 128) + pulse(t, 130, 146, 148, 162)
      let wake = pulse(t, 164, 172, 176, 194) * w
      ground = max(ground, down)
      own = max(own, down)
      puff += 0.7 * yawn - 0.72 * down + 0.45 * snore * down + 0.7 * wake
      quill += 0.3 * yawn - 0.75 * down + 0.10 * snore * down + 0.7 * wake
      squash += 0.09 * down * (1 - 0.6 * snore)
      pitch += -0.24 * yawn + 0.06 * down
      roll += near * 0.17 * down
      stem += near * 0.30 * down
      paddle += near * 0.35 * down
      droop += 0.25 * down
      blink += max(yawn, smooth(t, 28, 38) * (1 - smooth(t, 166, 170)) * w)
      kiss += 0.7 * snore * down
      if yawn > 0.35 { lips = .roar } else if snore * down > 0.3 { lips = .whistle }
    }

    // Threats and cries. Bigger every time it draws breath.
    mutating func bluster(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 6, 40, 52, 78) * w
      let out = (b.status ? b.force : pulse(t, 48, 82, 210, 255) * (1 - smooth(h, 0, 8))) * w
      switch b.move {
      case .leer, .confuseRay, .hypnosis, .thunderWave, .block:
        // Slides broadside to look as large as it can, one eye on you.
        let creep = pulse(t, 34, 88, 146, 196) * w
        center.z += -0.10 * load + 0.26 * creep
        yaw += near * (0.72 * creep - 0.15 * load)
        roll += near * 0.10 * creep
        pitch += 0.10 * creep
        puff += -0.25 * load + 0.75 * creep
        quill += -0.3 * load + 0.42 * creep
        squint += max(load, creep)
        shiver(t - 92, 0.7 * w)
        shiver(t - 114, 0.7 * w)
        shiver(t - 136, 0.5 * w)
        paddle(t - 40, every: 29, 0.45 * creep)
      default:
        let gap: Float = b.move == .screech || b.move == .supersonic ? 17 : 27
        let u = max(0, t - 70)
        let k = u.truncatingRemainder(dividingBy: gap)
        let bark = (t > 70 ? pulse(k, 0, 5, 9, gap - 3) : 0) * out
        center.y += -0.07 * load + 0.09 * out
        center.z += -0.10 * load + 0.09 * bark
        puff += 0.95 * load + 0.55 * out + 0.4 * bark
        quill += 0.2 * load + 0.35 * out + 0.35 * bark
        rake += 0.35 * bark
        pitch += 0.15 * load - 0.15 * out - 0.13 * bark
        press -= 0.07 * bark
        cheek += load
        droop -= 0.3 * bark
        squint += pulse(t, 18, 26, 172, 190) * w
        let send = pulse(h, 0, 5, 7, 18)
        puff -= 0.5 * send
        quill += 0.5 * send
        center.z += 0.16 * send
        if t > 66 && out > 0.25 || send > 0.3 { lips = .roar } else if load > 0.3 { lips = .whistle }
        paddle(t - 58, every: 24, 0.45 * out)
      }
    }

    // Weather and waves. It corkscrews up through the water it is calling.
    mutating func dance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let out = (b.status ? b.force : pulse(t, 44, 84, 210, 255) * (1 - smooth(h, 0, 10))) * w
      let dip = pulse(t, 4, 30, 36, 56) * w
      let spin = smooth(t, 36, 112)
      own = max(own, max(dip, out))
      center.y += -0.14 * dip + 0.34 * out - 0.05 * pulse(t, 118, 128, 130, 142) * out
      yaw += near * 2 * .pi * (spin < 1 ? spin : 0)
      roll -= near * 0.30 * pulse(t, 40, 62, 84, 114) * w
      pitch += 0.20 * dip - 0.34 * out
      puff += -0.5 * dip + 0.95 * out + 0.15 * ring(t - 112, 36) * w
      quill += -0.6 * dip + 0.45 * out + 0.4 * ring(t - 112, 30) * w
      stem += near * 0.55 * pulse(t, 38, 54, 82, 112) * w
      paddle += near * 0.5 * pulse(t, 42, 60, 86, 116) * w
      paddle(t - 116, every: 19, 0.6 * out)
      kiss += 0.8 * out
      joy += pulse(t, 112, 114, 158, 162) * w
      if out > 0.4 && t > 104 { lips = .whistle } else if dip > 0.3 { lips = .gasp }
      let slam = pulse(h, 0, 5, 7, 20)
      center.y -= 0.24 * slam
      pitch += 0.42 * slam
      puff -= 0.4 * slam
    }

    // Drops as a full ball. The turf takes the weight and hands it back.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let strike: Float = b.move == .earthquake ? 4 : 3
      let fall = smooth(h, 0, strike) * smooth(h, 0, strike)
      let up = smooth(t, 22, 66) * w * (1 - fall)
      own = max(own, w)
      center.y += -0.10 * pulse(t, 3, 19, 22, 36) * w + 0.50 * up
      ground = max(ground, pulse(h, strike - 1.5, strike, 22, 36))
      clear += 0.20 * arc(h, strike + 1, strike + 14) + 0.06 * arc(h, strike + 14, strike + 21)
      puff += 1.15 * up + 0.95 * pulse(h, 0, 1, 14, 34)
      squash += 0.24 * pulse(h, strike - 1, strike + 1, strike + 2, strike + 7)
      quill += 0.5 * up + 0.4 * ring(h - strike, 28)
      pitch += -0.2 * up + 0.12 * pulse(h, 0, strike, 9, 22)
      squint += up
      blink += pulse(h, 0, 1, 10, 14)
      cheek += up
      paddle(t - 40, every: 21, 0.6 * up)
    }

    mutating func defend(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Lets all its air out at once and drops under the blow.
        let duck = pulse(t, 44, 66, 90, 128)
        puff -= 0.85 * duck
        quill -= 0.8 * duck
        center.y -= 0.16 * duck
        roll -= near * 0.42 * pulse(t, 46, 74, 88, 126)
        yaw += 0.20 * duck
        kick(t - 47, near, 1.2)
        kick(t - 60, -near, 0.9)
        shock += pulse(t, 42, 43, 84, 86)
        joy += pulse(t, 96, 98, 132, 136)
        if t > 44 && t < 66 { lips = .whistle; kiss += 0.8 } else if t > 94 && t < 134 { lips = .grin }
        return
      }
      // Seeing it coming is enough to blow it up.
      let brace = smooth(b.performanceAge, 62, 96) * w * (1 - smooth(h, 0, 3))
      let squeeze = b.pressure * w * (1 - smooth(h, 0, 3))
      puff += 0.85 * brace + 0.12 * ring(b.performanceAge - 92, 34) * brace
      quill += 0.5 * brace + 0.2 * squeeze
      center.z -= 0.06 * brace + 0.09 * squeeze
      pitch += 0.09 * brace - 0.13 * squeeze
      press += 0.10 * squeeze
      cheek += 0.7 * brace
      squint += brace
      pain += squeeze > 0.35 ? 1 : 0
      blink += squeeze > 0.35 ? 1 : 0
      if squeeze > 0.2 { quill += 0.12 * sin((t + max(0, h)) * 1.4) * squeeze }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      // Folds round the blow, shoots off it, and quivers all the way back.
      let a = h - late
      let still = 1 - smooth(h, 26, 37)
      let dent = pulse(a, 0, 2, 3, 8), off = pulse(a, 2, 10, 12, 27)
      let dip = pulse(a, 14, 22, 23, 33)
      press += 0.34 * dent - 0.15 * pulse(a, 5, 9, 10, 17)
      puff += (0.85 * (1 - smooth(h, 0, 12)) + 0.35 * pulse(a, 3, 7, 13, 30) + 0.24 * ring(a - 4, 32)) * still
      quill += (-0.9 * dent + 0.75 * pulse(a, 4, 8, 15, 30) + 0.35 * ring(a - 6, 28)) * still
      slosh.z += 0.07 * dent - 0.05 * off
      slosh.y += 0.03 * ring(a - 6, 28)
      center.z -= 0.17 * off
      center.y += 0.12 * off - 0.11 * dip
      pitch += -0.68 * off + 0.24 * dip
      yaw += near * (-0.40 * off + 0.15 * dip)
      roll += near * (0.46 * off - 0.20 * dip)
      droop += 0.45 * dent - 0.35 * off
      stem += near * (0.5 * off - 0.35 * dip)
      paddle += near * (0.55 * pulse(a, 6, 14, 15, 27) - 0.3 * dip)
      pain += pulse(a, -0.5, 0, 20, 22)
      blink += pulse(a, -0.5, 0.5, 18, 22)
      squint += pulse(a, 20, 23, 34, 37)
      if a >= 0 && a < 16 { lips = .gasp }
      if b.knockout { faint(a) }
    }

    // Punctured. It farts about on its own leak, drops, and lies there on
    // one side with the hide gone baggy.
    mutating func faint(_ h: Float) {
      let give = smooth(h, 8, 14), limp = smooth(h, 9, 22)
      let land: Float = 27
      let leak = pulse(h, 7, 11, 21, 28)
      let down = smooth(h, 15, land) * smooth(h, 15, land)
      let over = smooth(h, land - 9, land + 9)
      own = max(own, give * (1 - smooth(h, 50, 60)))
      ground = max(ground, give)
      clear = 0.62 * (1 - down) + 0.13 * arc(h, land, land + 11) + 0.035 * arc(h, land + 11, land + 17)
      let rock = 0.14 * ring(h - land - 3, 30)
      let whirl = sin((h - 7) * 0.40) * leak
      center.x += (near * (0.22 * over) + 0.13 * whirl - center.x) * limp
      center.z += (0.10 * sin(h * 0.45) * leak - 0.12 * over - center.z) * limp
      pitch += (-0.30 * leak + 0.10 * over - pitch) * limp
      yaw += (near * 0.34 + 0.50 * whirl - yaw) * limp
      roll += (-near * (1.62 * over + rock) + 0.35 * whirl - roll) * limp
      let hit = pulse(h, land - 1, land + 1, land + 2, land + 8)
      let sigh = pulse(h, land + 12, land + 18, land + 20, land + 30)
      puff += (0.55 - 1.45 * smooth(h, 9, 31) + 0.16 * hit + 0.14 * sigh - puff) * limp
      flop = 0.21 * over + 0.16 * hit - 0.07 * sigh
      squash *= 1 - limp
      press *= 1 - limp
      quill += (0.25 - 0.75 * smooth(h, 14, 34) + 0.4 * hit - quill) * limp
      rake *= 1 - limp
      slosh += (V(near * -0.045 * over, -0.02, 0) - slosh) * limp
      cheek *= 1 - limp
      stem += (0.34 * sin(h * 0.8) * leak + near * 0.10 * over - stem) * limp
      paddle += (0.40 * sin(h * 0.8 - 0.8) * leak - near * 0.22 * hit - paddle) * limp
      tip += (0.34 * sin(h * 0.8 - 1.6) * leak - tip) * limp
      droop += (0.15 * over - droop) * limp
      pain = h < land - 2 ? 1 : 0
      blink = 1
      squint = 0
      shock = 0
      joy = 0
      kiss = h > 8 && h < land ? 0.9 + 0.2 * sin(h * 1.9) : 0.5 * sigh
      lips = h < 7 ? .gasp : h < land || sigh > 0.4 ? .whistle : nil
    }

    // Somersault, then a proud slow swell with a fanfare up the quills.
    mutating func triumph(_ t: Float, _ staged: Bool) {
      let dip = pulse(t, 0, 10, 12, 20), fly = arc(t, 13, 39), land = pulse(t, 36, 42, 43, 54)
      let show = pulse(t, 46, 60, 70, 82)
      center.y += -0.13 * dip + (staged ? 0.06 : 0.32) * fly - 0.10 * land + 0.05 * show
      if t > 13 && t < 41 { pitch -= 2 * .pi * smooth(t, 14, 40) }
      pitch += 0.26 * dip + 0.10 * land - 0.16 * show
      puff += -0.6 * dip - 0.25 * fly + 0.2 * land + 1.15 * show + 0.16 * ring(t - 58, 26)
      quill += -0.6 * dip - 0.4 * fly + 0.45 * show
      squash += 0.07 * dip + 0.11 * land
      stem += near * (0.5 * dip - 0.4 * land)
      paddle += near * (0.4 * dip - 0.4 * land)
      droop -= 0.5 * fly
      shiver(t - 50, 0.8)
      shiver(t - 59, 0.6)
      joy += pulse(t, 12, 13, 76, 78)
      cheek += 0.4 * show
      if t > 14 && t < 78 { lips = t < 46 ? .roar : .grin }
      kick(t - 44, 1, 0.9)
      kick(t - 57, -1, 0.8)
      kick(t - 70, 1, 0.5)
    }

    var lid: Lid? {
      if blink > 0.62 { return pain > 0.5 ? .wince : joy > 0.5 ? .happy : .sleep }
      if joy > 0.5 { return .happy }
      if shock > 0.5 { return .wide }
      return blink > 0.24 || squint > 0.5 ? .narrow : nil
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 211, joints.count == 37, joints[0].name == "Qwilfish",
      joints[11].name == "LBrow", joints[23].name == "LWince", joints[36].name == "Gasp"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    var fish = Fish(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 68, 84)
    if let b = beat {
      b.apply(&stage, actor: side)
      let attack = b.side == side
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if attack || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 22) * w * (1 - smooth(b.impact, 21, 37)))
        busy = max(busy, smooth(b.impact, 0, 4) * (1 - smooth(b.impact, 21, 37)))
      }
      if attack {
        switch b.move {
        case .poisonSting, .bulletSeed, .mudSlap: fish.needle(b, w)
        case .waterGun, .hydroPump, .waterPulse, .iceBeam, .blizzard, .hyperBeam, .solarBeam,
             .hydroCannon, .shadowBall, .dragonBreath, .flamethrower, .weatherBall, .swift:
          fish.hose(b, w)
        case .protect, .defenseCurl, .harden, .lightScreen, .reflect, .substitute, .focusEnergy, .bulkUp:
          fish.shelter(b, w)
        case .rest, .recover, .yawn, .amnesia: fish.doze(b, w)
        case .earthquake, .magnitude: fish.quake(b, w)
        case .rainDance, .sunnyDay, .hail, .sandstorm, .surf, .muddyWater, .waterSpout, .twister, .swordsDance:
          fish.dance(b, w)
        default:
          if b.ranged { fish.bluster(b, w) } else { fish.charge(b, w) }
        }
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          fish.triumph(t, false)
          busy = max(busy, pulse(t, 0, 4, 70, 81))
        }
      } else if !b.targetsSelf {
        fish.defend(b, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 4)) }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 70 {
        fish.emerge(t, hero ? 27 : 25)
        busy = 1 - smooth(t, 46, 69)
      }
    }
    if cheer > 0 {
      // MoveFinish turns the partner to its trainer and springs it up.
      fish.triumph(cheer, true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      fish.pitch -= 0.10 * proud
      fish.puff += 0.35 * proud
      fish.squint += proud
      if proud > 0.6 && fish.lips == nil { fish.lips = .grin }
    }
    fish.idle(event.tick, 1 - busy)
    return solve(joints, fish, stage)
  }

  private static func shift(_ p: V) -> M {
    var m = matrix_identity_float4x4
    m.columns.3 = SIMD4(p, 1)
    return m
  }
  private static func about(_ p: V, _ m: M) -> M { shift(p) * m * shift(-p) }
  private static func scale(_ s: V) -> M { M(diagonal: SIMD4(s, 1)) }
  private static func apply(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private static let radius: Float = 0.606
  // Parked depth and facing of the lids, from skin211.mjs.
  private static let glance = V(0.4117, 0.1886, 0.8916)
  private static let sink: Float = 70.0 / 768, swallow: Float = 125.0 / 768

  private static func solve(_ joints: [RescueJoint], _ s: Fish, _ stage: Pose) -> [M] {
    let pivot = joints.map(\.pivot)
    let heart = pivot[0]
    var part = Array(repeating: matrix_identity_float4x4, count: joints.count)

    // First the shape, in its own frame. An empty skin is long and narrow.
    let puff = max(-1.15, min(1.5, s.puff))
    let squash = max(-0.2, min(0.3, s.squash)), press = max(-0.25, min(0.38, s.press))
    let flop = max(0, min(0.4, s.flop))
    let size = V((1 + 0.185 * puff) * (1 + 0.45 * squash + 0.36 * press) * (1 - flop),
                 (1 + 0.175 * puff) * (1 - squash) * (1 + 0.36 * press) * (1 + 0.36 * flop),
                 (1 + 0.100 * puff) * (1 + 0.45 * squash) * (1 - press) * (1 + 0.30 * flop))
    let hide = about(heart, scale(size))
    let slosh = simd_clamp(s.slosh, V(repeating: -0.09), V(repeating: 0.09))
    let sag = max(0, -puff) * 0.030
    part[0] = hide
    part[1] = hide * shift(-0.55 * slosh - V(0, 0.8 * sag, 0))
    part[2] = hide * shift(slosh + V(0, -0.012 * max(0, puff) - sag, 0))
    let cheek = max(-0.2, min(1.4, s.cheek))
    for i in 0...1 {
      let e: Float = i == 0 ? 1 : -1
      part[3 + i] = hide * shift(V(e * 0.050, -0.006, 0.030) * cheek + 0.4 * slosh)
    }

    // The tail keeps its size and leaves from wherever the hide now ends.
    // Lateral bends stay soft enough for the stalk not to pinch.
    func bend(_ a: Float, _ limit: Float) -> Float { limit * tanh(a / limit) }
    let droop = bend(s.droop, 0.7)
    let stalk = shift(apply(hide, pivot[6]))
      * M(Q(angle: bend(s.stem, 0.75), axis: y) * Q(angle: -0.5 * droop, axis: x)) * shift(-pivot[6])
    part[6] = stalk
    part[7] = stalk * about(pivot[7], M(Q(angle: bend(s.paddle, 0.75), axis: y) * Q(angle: -0.45 * droop, axis: x)))
    part[8] = part[7] * about(pivot[8], M(Q(angle: bend(s.tip, 0.7), axis: y)))
    let fan = max(-0.4, min(1, s.fan))
    for i in 0...1 {
      let e: Float = i == 0 ? 1 : -1
      part[9 + i] = part[7] * about(pivot[9 + i], M(Q(angle: bend(0.62 * s.tip, 0.6), axis: y)
        * Q(angle: e * 0.13 * fan, axis: x)))
    }

    // Quills hinge on the hide and lie down toward the tail.
    for i in 0..<12 {
      let k = 11 + i
      let foot = pivot[k]
      let end = joints.surface.end(k, from: foot)
      let stalk = end - foot
      let axis = length_squared(stalk) > 1e-8 ? normalize(stalk) : y
      let crown = smooth(foot.y, 660.0 / 768, 900.0 / 768), gut = 1 - smooth(foot.y, 60.0 / 768, 325.0 / 768)
      let seat = apply(part[1], foot) * crown + apply(part[2], foot) * gut + apply(part[0], foot) * (1 - crown - gut)
      let up = max(-0.55, min(1.55, s.quill + s.ripple[i / 2]))
      let lay = 0.72 * (1 - min(1.1, up)) - 0.42 * max(-1.2, min(1.4, s.rake))
      let across = cross(axis, -z)
      let hinge = length_squared(across) > 1e-8 ? normalize(across) : x
      let long = 0.80 + 0.20 * up
      // Stretch along the thorn only.
      let grow = long - 1
      let stretch = simd_float3x3(columns: (x + axis * (axis.x * grow), y + axis * (axis.y * grow), z + axis * (axis.z * grow)))
      let full = simd_float3x3(Q(angle: lay, axis: hinge)) * stretch
      part[k] = M(SIMD4(full.columns.0, 0), SIMD4(full.columns.1, 0), SIMD4(full.columns.2, 0), SIMD4(seat - full * foot, 1))
    }

    // Lips. Pursing pushes them out and draws them in at the corners.
    let kiss = max(0, min(1.5, s.kiss))
    let lip = hide * shift(V(0, 0, 0.055 * kiss)) * about(pivot[5], scale(V(1 - 0.17 * kiss, 1 - 0.02 * kiss, 1 + 0.22 * kiss)))
    part[5] = lip
    for i in 33..<37 { part[i] = lip }
    if let lips = s.lips {
      let gape: Float = lips == .roar ? 1.17 : lips == .gasp ? 1.10 : 1.035
      part[33 + lips.rawValue] = lip * shift(V(0, 0, 0.007)) * about(pivot[5], scale(V(gape, gape, 1.035))) * shift(V(0, 0, swallow))
    }
    for i in 23..<33 { part[i] = hide }
    if let lid = s.lid {
      for i in 0...1 {
        // Startled eyes open past their sockets. The cel carries enough hide.
        let pop: Float = lid == .wide ? 1.20 : 1
        part[23 + 5 * i + lid.rawValue] = hide * shift(glance * V(i == 0 ? 1 : -1, 1, 1) * (sink + 0.006))
          * about(pivot[23 + 5 * i] - glance * V(i == 0 ? 1 : -1, 1, 1) * sink, scale(V(pop, pop, 1)))
      }
    }

    // Now set the finished shape down. Its reach is measured, not guessed.
    let turn = Q(angle: s.yaw, axis: y) * Q(angle: s.pitch + 0.55 * stage.tilt * (1 - s.own), axis: x)
      * Q(angle: s.roll, axis: z)
    let down = turn.inverse.act(-y)
    var reach = radius * simd_length(size * down) + max(0, dot(slosh - V(0, sag, 0), down) * 0.8)
    let edge = -joints.surface.low(part, 6...22, up: -down, or: -dot(heart, down))
    reach = max(reach, edge - dot(heart, down))

    // Field pitches a finished pose about the turf. Undo that lever, and
    // for a move with its own path the borrowed footwork and yaw as well.
    let along = V2(0.8, -0.6) * -s.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), stage.lift, dot(stage.position, along))
    var center = s.center
    if s.pin > 0 {
      let mouth = turn.act(apply(lip, pivot[5] + V(0, 0, 0.12)) - heart)
      center += (s.spout - mouth - center) * s.pin
    }
    center.y += (reach + 0.008 + s.clear - center.y) * s.ground
    center.y = max(center.y, reach + 0.008 - (1 - s.own) * stage.lift)
    let heading = Q(angle: -stage.yaw * s.own, axis: y)
    let level = Q(angle: -stage.tilt, axis: x)
    let place = heading.act(center - travel * s.own)
    let rotation = level * heading * turn
    var root = M(rotation)
    root.columns.3 = SIMD4(level.act(place) - rotation.act(heart), 1)
    if s.full > 0, stage.scale > 0.2 {
      root = scale(V(repeating: 1 + (1 / stage.scale - 1) * s.full)) * root
    }
    return part.map { root * $0 }
  }
}
