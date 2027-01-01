import simd

// National 362, BPEE 347, packed by skin362.mjs. A boulder with a temper.
// The ice never bends. Weight reads from how late it answers and how hard
// it stops. Jaws, brows, horns and a stack of painted lids do the acting.
enum GlalieRig {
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

  // In joint order behind each pupil. nil shows the open eye and its slit.
  private enum Lid: Int { case glare, narrow, happy, shut, worry, wince }

  private struct Skull {
    let near: Float          // local X toward the camera
    var center = V(0, 1.01, 0)
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var jaw: Float = 0, grind: Float = 0
    var brow: Float = 0, cock: Float = 0   // raise, and one side against the other
    var horn: Float = 0, spread: Float = 0 // sweep to the rear, and outward
    var gaze = SIMD2<Float>.zero
    var lid: Float = 0, wink: Float = 0
    var glare: Float = 0, worry: Float = 0, joy: Float = 0, pain: Float = 0
    var ground: Float = 0    // 1 rests the lowest corner on the turf
    var clear: Float = 0     // and this holds it above
    var own: Float = 0       // 1 replaces the stage's travel with center.z

    init(_ near: Float) {
      self.near = near
      yaw = 0.13 * near
    }

    // Jaws meet hard. The clack kicks the skull up and rings the horns.
    mutating func snap(_ t: Float, _ open: Float, _ weight: Float) {
      let gape = smooth(t, -13, -4) * (1 - smooth(t, -2, 0.5))
      let clack = pulse(t, -1, 1, 2, 9)
      jaw += open * gape * weight
      pitch += (-0.13 * gape + 0.11 * clack) * weight * open
      center.y += (0.02 * gape - 0.045 * clack) * weight * open
      horn += (0.35 * clack - 0.24 * pulse(t, 3, 8, 9, 16)) * weight * open
      brow += (0.35 * gape - 0.5 * clack) * weight * open
    }

    // It sinks slowly, notices, and hauls itself back up. The eyes always
    // leave first and the heavy shell turns after them.
    mutating func idle(_ tick: Int, _ w: Float) {
      let t = Float(tick % 604)
      let c = Float(tick % 151)
      let float = smooth(c, 0, 41) * (1 - smooth(c, 44, 151))
      let haul = pulse(c, -5, 9, 15, 41) + pulse(c, 144, 151, 152, 160)
      center.y += w * (0.082 * float - 0.034)
      pitch += w * (-0.062 * haul + 0.037 * pulse(c, 62, 116, 124, 149))
      horn += w * (0.19 * haul - 0.12 * pulse(c, 24, 47, 52, 88))
      roll += w * 0.026 * (pulse(t, 20, 88, 150, 212) - pulse(t, 390, 452, 505, 580))

      // A long suspicious look to one side, then a check of the other.
      let look = pulse(t, 66, 73, 139, 147), swing = pulse(t, 78, 118, 143, 186)
      let back = pulse(t, 162, 168, 193, 200)
      gaze.x += w * (0.072 * (look - 0.55 * swing) - 0.05 * back)
      yaw += w * 0.27 * swing
      cock += w * (0.62 * pulse(t, 104, 113, 137, 152))
      glare += w * pulse(t, 118, 122, 136, 140)

      // Three slow grinds of the teeth behind lowered brows.
      let sulk = pulse(t, 222, 240, 288, 304) * w
      grind += sulk * (pulse(t, 238, 246, 249, 256) - pulse(t, 253, 261, 264, 271)
        + 0.8 * pulse(t, 268, 276, 279, 288))
      brow -= 0.8 * sulk
      lid += 0.45 * sulk
      pitch += 0.075 * sulk

      // Two bites at the cold air.
      snap(t - 342, 0.62, w)
      snap(t - 360, 0.38, w)
      gaze.y += w * 0.03 * pulse(t, 322, 328, 338, 344)

      // Tips over like a dropped stone and rights itself a touch too far.
      let tip = pulse(t, 424, 476, 498, 530), over = pulse(t, 516, 536, 539, 566)
      roll += w * near * (0.21 * tip - 0.06 * over)
      cock -= w * 0.5 * tip
      brow += w * 0.42 * tip
      gaze.x -= w * near * 0.036 * pulse(t, 440, 447, 489, 495)
      center.y -= w * 0.03 * tip

      for start: Float in [48, 199, 398, 407, 571] {
        lid += w * pulse(t, start, start + 3, start + 4, start + 9)
      }
    }

    mutating func emerge(_ t: Float, _ land: Float) {
      let shut = 1 - smooth(t, land - 9, land - 3)
      let drop = pulse(t, land - 11, land, land + 1, land + 13)
      let check = pulse(t, land + 7, land + 17, land + 18, land + 31)
      pitch += 0.62 * shut + 0.12 * drop - 0.09 * check
      center.y -= 0.115 * drop - 0.05 * check
      lid += shut
      horn += -0.3 * shut + 0.7 * drop - 0.3 * check
      glare += pulse(t, land - 2, land + 1, land + 28, land + 35)
      brow -= 0.8 * drop
      snap(t - land - 8, 0.8, 1)
    }

    // Everything that connects follows one shape: haul back, hang there
    // straining for as long as the cartridge likes, then go on the hit.
    mutating func charge(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let bite = b.move == .bite, butt = b.move == .headbutt
      let quick = bite || butt || b.move == .facade
      let drive: Float = bite ? 4 : butt ? 6 : b.move == .facade ? 7 : 5
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let ready = w * (1 - hit)
      let wind = quick ? pulse(t, 5, 33, 40, 60) : pulse(t, 14, 74, 88, 122)
      let rush = (quick ? smooth(t, 46, 78) : smooth(t, 96, 160)) * ready
      let bound = quick ? arc(t, 44, 80) : arc(t, 94, 162)
      // Moves that leave the field keep the stage's route through it.
      let route = b.move == .dig || b.move == .dive || b.move == .fly
      let home = center
      own = max(own, route ? 0 : w)
      let after = h - drive
      let stay = hit * (1 - smooth(after, bite ? 9 : 2, bite ? 25 : 20))
      let spring = arc(after, bite ? 9 : 2, bite ? 25 : 20)
      let settle = pulse(after, 17, 24, 25, 33)
      let strain = sin(t * 0.31) * rush * (1 - smooth(t, 205, 240))

      center.z += -0.34 * wind * ready + 0.42 * rush + 1.26 * stay
      center.y += (0.10 * wind + 0.17 * bound) * ready + 0.27 * spring - 0.09 * settle
      center.x += near * (0.10 * wind * ready + 0.12 * spring)
      glare += rush + hit * (1 - smooth(after, 4, 7))
      brow -= 1.0 * rush + 0.7 * stay

      if bite {
        // Fall on the target jaws first, clamp, worry it twice, spit it out.
        let tug = pulse(after, 1, 5, 6, 11) - 0.8 * pulse(after, 6, 10, 11, 16)
        pitch += (-0.42 * wind - 0.13 * bound) * ready - 0.20 * rush + 0.23 * stay
        jaw += (0.34 * wind + 0.92 * smooth(t, 40, 66) * (1 - 0.06 * strain)) * ready
        jaw += 0.20 * stay + 0.7 * pulse(after, 9, 13, 14, 20)
        yaw += 0.34 * tug
        roll += 0.27 * tug + 0.13 * spring * near
        center.y += -0.10 * stay
        horn += 0.55 * rush * bound + 0.8 * pulse(after, -1, 1, 2, 7) - 0.4 * tug
        pitch -= 0.27 * spring
      } else if butt {
        // The black diamond in the brow is the hammer.
        let shiver = 0.022 * strain
        pitch += -0.55 * wind * ready + 0.41 * rush + shiver + 0.66 * stay
        pitch += 0.17 * pulse(after, -1, 1, 2, 6) - 0.62 * spring + 0.17 * settle
        jaw += 0.12 * wind * ready
        grind += 0.3 * strain
        lid += 0.45 * pulse(after, -2, 0, 3, 8)
        horn += -0.5 * rush + 1.2 * pulse(after, -1, 2, 3, 9) - 0.6 * pulse(after, 6, 12, 13, 21)
        roll += near * 0.18 * spring
        center.y += -0.11 * stay
      } else {
        // Swing the round flank in like a wrecking ball.
        let squeeze = b.move == .facade
          ? pulse(t, 2, 12, 13, 20) + pulse(t, 26, 36, 37, 44) + pulse(t, 50, 60, 61, 69) : 0
        pitch += (-0.31 * wind + 0.12 * squeeze) * ready + 0.16 * rush + 0.24 * stay - 0.42 * spring
        yaw += near * (0.46 * wind * ready + 0.30 * rush - 0.62 * stay + 0.25 * spring)
        roll += near * (-0.24 * wind * ready - 0.13 * rush + 0.31 * stay - 0.21 * spring)
        roll += 0.02 * strain
        jaw += 0.16 * rush + 0.3 * pulse(after, 0, 5, 6, 14)
        horn += 0.42 * bound * ready + 0.95 * pulse(after, -1, 2, 3, 10) - 0.45 * settle
        lid += 0.5 * squeeze * ready + 0.45 * pulse(after, -1, 1, 3, 9)
        center.y -= 0.06 * stay
      }
      if b.missed {
        // Nothing there. Plough past, look round for it, and slink back.
        let slip = pulse(b.age, 62, 91, 98, 137)
        center.z += 0.72 * slip
        center.x -= near * 0.25 * slip
        roll -= near * 0.34 * slip
        yaw += near * 0.55 * pulse(b.age, 84, 106, 111, 142)
        worry += pulse(b.age, 88, 92, 124, 128)
        horn += 0.5 * slip
      }
      if route { center = home }
    }

    // Comes down with all its weight. The bounce is short and dull.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let strike: Float = b.move == .earthquake ? 4 : 3
      let fall = smooth(h, 0, strike) * smooth(h, 0, strike)
      let up = smooth(t, 22, 66) * w * (1 - fall)
      let crouch = pulse(t, 3, 19, 22, 36) * w
      let seat = pulse(h, strike - 1.5, strike, 24, 36)
      let bounce = 0.13 * arc(h, strike, strike + 10) + 0.04 * arc(h, strike + 10, strike + 16)
      own = max(own, w)
      center.y += -0.12 * crouch + 0.52 * up + 0.012 * sin(t * 0.37) * up
      ground = max(ground, seat)
      clear += bounce
      pitch += 0.15 * crouch - 0.23 * up + 0.13 * pulse(h, 0, strike, 9, 22)
      roll += near * 0.11 * pulse(h, strike + 2, strike + 9, strike + 11, 30)
      jaw += 0.2 * up + 0.75 * pulse(h, 1, strike + 1, 11, 20)
      horn += -0.5 * up + 1.1 * pulse(h, strike - 1, strike + 2, strike + 3, strike + 11)
      spread += 0.5 * pulse(h, strike - 1, strike + 2, strike + 3, strike + 13)
      glare += up + pulse(h, 0, 1, 16, 20)
      brow -= 0.9 * up
    }

    // Tuck behind the crown. Eyes shut, slots inward, down on the turf.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let end: Float = b.move == .protect ? 146 : 158
      let tuck = pulse(t, 7, 46, end, end + 42) * w
      let ring = pulse(t, 84, 90, 91, 112) * w
      let peek = pulse(t, end - 26, end - 18, end - 6, end + 2) * w
      own = max(own, w)
      ground = max(ground, tuck)
      clear += 0.03 * ring
      pitch += 0.52 * tuck + 0.13 * ring - 0.07 * peek
      center.z -= 0.09 * tuck + 0.06 * ring
      lid += tuck * (1 - 0.6 * peek)
      brow -= 0.8 * tuck
      horn += -0.6 * tuck + 0.8 * ring
      grind += 0.25 * sin(t * 0.52) * pulse(t, 66, 84, 118, 134) * w
    }

    // The breath. Drawn in through the teeth, held, then the visor of the
    // jaw flies up and the recoil shoves the whole stone back.
    mutating func breathe(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let early = b.move == .iceBeam || b.move == .hyperBeam || b.move == .solarBeam
        || b.move == .hydroPump || b.move == .waterGun || b.move == .flamethrower
      let hold = w * (1 - smooth(h, 0, 6))
      let draw = pulse(t, 5, 40, 45, 58) * hold
      let pour = smooth(t, 46, early ? 58 : 84) * hold
      let burst = pulse(h, 0, 4, 11, 22)
      let spent = pulse(h, 16, 25, 27, 37)
      let shake = sin((t + max(0, h)) * 0.83) * max(0.4 * pour, burst)
      let sweep = b.move == .blizzard ? sin((t - 60) * 0.052) * pour : 0
      center.z += 0.05 * pour - 0.15 * draw - 0.13 * burst
      center.y += 0.085 * draw + 0.03 * pour - 0.07 * spent
      pitch += -0.36 * draw + 0.07 * pour - 0.13 * burst + 0.15 * spent
      yaw += 0.17 * sweep
      roll += 0.05 * sweep + 0.012 * shake
      jaw += 0.17 * draw + 0.66 * pour + 1.0 * burst + 0.22 * spent
      grind += 0.13 * shake
      brow += 0.55 * draw - 0.75 * pour - 0.6 * burst + 0.3 * spent
      lid += 0.45 * draw + 0.8 * spent
      glare += pour + burst
      horn += -0.35 * draw + 0.24 * pour + 0.75 * burst - 0.4 * spent + 0.05 * shake
      spread += 0.4 * burst
    }

    // Absolute zero needs no breath. It rises, goes utterly still with
    // the eyes wide, then one clap of the teeth freezes everything.
    mutating func absolute(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 5))
      let rise = smooth(t, 24, 98) * hold
      let gather = pulse(t, 4, 26, 32, 60) * hold
      let clap = pulse(h, 2, 5, 9, 21)
      let sag = pulse(h, 18, 27, 28, 37)
      center.y += -0.09 * gather + 0.27 * rise - 0.08 * clap - 0.07 * sag
      center.z += 0.13 * clap - 0.05 * rise
      pitch += 0.21 * gather - 0.24 * rise + 0.27 * clap + 0.10 * sag
      jaw += 0.85 * smooth(t, 62, 118) * hold + 0.5 * pulse(h, 0, 2, 3, 5)
      brow += 0.75 * rise - 1.3 * clap
      lid += pulse(t, 8, 18, 28, 44) * hold
      glare += clap
      spread += 0.75 * rise - 0.5 * clap
      horn += -0.3 * rise + 1.0 * clap - 0.4 * sag
      gaze.y += 0.02 * rise
    }

    // Weather, cries and glowers. Head back to call something down, or
    // lowered at the opponent to stare it out.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let force = b.status ? b.force : pulse(t, 48, 82, 210, 255) * (1 - smooth(h, 0, 8))
      let load = pulse(t, 6, 48, 56, 84) * w
      let out = force * w
      switch b.move {
      case .leer, .confuseRay, .hypnosis, .thunderWave, .block:
        let creep = pulse(t, 34, 92, 146, 196) * w
        center.z += 0.30 * creep - 0.10 * load
        center.y -= 0.06 * creep
        pitch += -0.12 * load + 0.24 * creep
        yaw += -near * 0.10 * creep
        roll += near * 0.13 * pulse(t, 84, 112, 134, 158) * w
        brow += 0.5 * load - 1.2 * creep
        glare += creep
        horn -= 0.4 * creep
        snap(t - 126, 0.45, w)
      case .rest, .recover, .yawn, .amnesia:
        let doze = pulse(t, 40, 90, 150, 196) * w
        jaw += 0.75 * pulse(t, 12, 38, 46, 62) * w
        pitch += -0.2 * pulse(t, 12, 38, 46, 66) * w + 0.17 * doze
        lid += smooth(t, 22, 40) * (1 - smooth(t, 160, 172)) * w
        center.y -= 0.1 * doze
        roll += 0.12 * near * doze
        horn += 0.2 * doze
      default:
        let bay = 0.5 + 0.5 * cos((t - 94) * 0.21)
        pitch += 0.19 * load - 0.43 * out
        center.y += -0.075 * load + 0.12 * out
        jaw += out * (0.52 + 0.26 * bay)
        lid += 0.7 * load * (1 - out)
        brow += -0.6 * load + 0.55 * out
        horn += -0.25 * load + 0.5 * out + 0.1 * bay * out
        roll += 0.05 * near * out
        glare += b.targetsSelf ? 0 : out
        let send = pulse(h, 0, 5, 7, 18)
        pitch += 0.38 * send
        jaw += 0.5 * send
        center.z += 0.12 * send
        horn += 0.6 * send
      }
    }

    mutating func defend(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Rolls aside round its own middle and grins about it.
        let slip = pulse(t, 45, 82, 96, 138)
        roll -= near * 0.62 * slip
        yaw += 0.22 * slip
        joy += pulse(t, 88, 92, 122, 126)
        horn += 0.3 * slip
        return
      }
      let brace = smooth(b.performanceAge, 54, 128) * w * (1 - smooth(h, 0, 4))
      let squash = b.pressure * w
      let tremble = sin((t + max(0, h)) * 0.71) * max(squash, 0.18 * brace)
      center.y -= 0.055 * brace
      center.z -= 0.06 * brace + 0.08 * squash
      pitch += 0.17 * brace - 0.17 * squash + 0.018 * tremble
      roll += 0.022 * tremble
      brow += -0.85 * brace + 0.5 * squash
      lid += 0.42 * brace + 0.2 * squash
      horn += -0.3 * brace + 0.35 * squash
      grind += 0.24 * tremble
      guard h >= 0 else { return }

      // Ice does not give. It goes over whole, dips on the far side of
      // the catch, and the horns are still ringing when it is level.
      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      let a = h - late
      let knock = pulse(a, 0, 2, 3, 9)
      let over = pulse(a, 0, 7, 8, 18), dip = pulse(a, 9, 17, 18, 27), level = pulse(a, 19, 26, 27, 36)
      center.z -= 0.13 * knock
      center.y += 0.05 * over - 0.13 * dip + 0.04 * level
      pitch += -0.58 * over + 0.29 * dip - 0.09 * level
      yaw += near * (-0.34 * over + 0.17 * dip)
      roll += near * (0.29 * over - 0.19 * dip + 0.07 * level)
      jaw += 0.62 * pulse(a, 1, 5, 7, 15) + 0.16 * dip
      let ring = sin(a * 1.15) * pulse(a, 0, 3, 4, 30)
      horn += 0.85 * knock + 0.34 * ring
      spread += 0.4 * ring
      brow += 0.6 * over - 0.7 * dip
      pain += pulse(a, -0.5, 0, 17, 19)
      lid += pulse(a, -0.5, 0.5, 13, 18)
      if b.knockout { faint(a) }
    }

    // The lift simply stops. Drop, thud, then topple until one cheek and
    // the tip of a horn prop it up, and rock there until the recall.
    mutating func faint(_ h: Float) {
      let give = smooth(h, 9, 13)
      let u = min(1, max(0, (h - 9) / 9))
      ground = give
      let height = 0.34 * (1 - u * u) + 0.075 * arc(h, 18, 25)
      let keel = smooth(h, 19, 38), rock = pulse(h, 36, 42, 43, 51)
      let limp = smooth(h, 12, 24)
      pitch += (0.12 * keel - 0.11 * rock - pitch) * limp
      yaw += (near * 0.30 - yaw) * limp
      roll += (-near * (1.33 * keel - 0.13 * rock) - roll) * limp
      center.x += (near * 0.60 * keel - center.x) * limp
      clear = height
      center.z *= 1 - limp
      horn += (0.7 * pulse(h, 17, 20, 21, 31) - horn) * limp
      spread *= 1 - limp
      grind *= 1 - limp
      jaw += (0.30 * keel - 0.06 * rock - jaw) * limp
      brow += (0.45 - brow) * limp
      lid = 1
      pain = 1 - smooth(h, 26, 27)
      glare = 0
      own = max(own, give * (1 - smooth(h, 50, 60)))
    }

    // One roll of the entire boulder, then three delighted chomps.
    mutating func triumph(_ t: Float, _ turn: Bool) {
      let dip = pulse(t, 0, 10, 12, 20), fly = arc(t, 13, 39), land = pulse(t, 36, 42, 43, 54)
      center.y += -0.12 * dip + (turn ? 0.05 : 0.30) * fly - 0.12 * land
      pitch += 0.26 * dip + 0.14 * land - 2 * .pi * smooth(t, 14, 40)
      jaw += 0.75 * fly
      horn += -0.5 * dip + 0.5 * fly + 0.9 * land
      spread += 0.4 * fly
      joy += pulse(t, 12, 13, 74, 76)
      brow += 0.8 * fly
      snap(t - 55, 0.85, 1)
      snap(t - 66, 0.62, 1)
      snap(t - 75, 0.35, 1)
    }

    func lid(_ s: Float) -> Lid? {
      let shut = lid + (s == near ? wink : 0)
      if shut > 0.68 { return pain > 0.5 ? .wince : joy > 0.5 ? .happy : .shut }
      if joy > 0.5 { return .happy }
      if shut > 0.26 { return .narrow }
      if glare > 0.5 { return .glare }
      return worry > 0.5 ? .worry : nil
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 347, joints.count == 24, joints[0].name == "Glalie",
      joints[3].name == "Chin", joints[4].name == "LBrow", joints[23].name == "RWince"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    var skull = Skull(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 68, 81)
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
        case .earthquake, .magnitude: skull.quake(b, w)
        case .protect, .defenseCurl, .harden: skull.shelter(b, w)
        case .iceBeam, .blizzard, .hyperBeam, .solarBeam, .waterPulse, .hydroPump, .waterGun,
             .surf, .shadowBall, .flamethrower, .dragonBreath, .weatherBall, .swift:
          skull.breathe(b, w)
        case .sheerCold: skull.absolute(b, w)
        default:
          if b.ranged { skull.call(b, w) } else { skull.charge(b, w) }
        }
        if b.knockout && cheer == 0 {
          let t = (b.impact - (b.move == .absorb ? 80 : 38)) * 1.55
          skull.triumph(t, false)
          busy = max(busy, pulse(t, 0, 4, 70, 81))
        }
      } else if !b.targetsSelf {
        skull.defend(b, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 4)) }
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 70 {
        skull.emerge(t, hero ? 27 : 25)
        busy = 1 - smooth(t, 46, 69)
      }
    }
    if cheer > 0 {
      // MoveFinish turns the partner to its trainer and springs it up.
      skull.triumph(cheer, true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      skull.pitch -= 0.13 * proud
      skull.glare += proud
    }
    skull.idle(event.tick, 1 - busy)
    return solve(joints, skull, stage)
  }

  private static func about(_ p: V, _ q: Q, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(p + shift - q.act(p), 1)
    return m
  }

  private static func solve(_ joints: [RescueJoint], _ s: Skull, _ stage: Pose) -> [M] {
    let pivot = joints[0].pivot
    let turn = Q(angle: s.yaw, axis: y) * Q(angle: s.pitch + 0.55 * stage.tilt * (1 - s.own), axis: x)
      * Q(angle: s.roll, axis: z)
    let down = turn.inverse.act(-y)
    let reach = joints.surface.reach(0...23, from: pivot, toward: down, or: pivot.y)

    // Field pitches a finished pose about the turf. Undo that lever, and
    // for a move with its own path the borrowed footwork and yaw as well.
    let along = V2(0.8, -0.6) * -s.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), stage.lift, dot(stage.position, along))
    var center = s.center
    center.y += (reach + 0.012 + s.clear - center.y) * s.ground
    center.y = max(center.y, reach - (1 - s.own) * max(0, stage.lift))
    let heading = Q(angle: -stage.yaw * s.own, axis: y)
    let level = Q(angle: -stage.tilt, axis: x)
    let place = heading.act(center - travel * s.own)
    let rotation = level * heading * turn
    var root = M(rotation)
    root.columns.3 = SIMD4(level.act(place) - rotation.act(pivot), 1)

    var out = Array(repeating: root, count: joints.count)
    // The two halves of the mouth are visors on a hinge deep in the skull.
    // They draw back as they part, to run inside the shell.
    let jaw = min(1.12, max(0, s.jaw))
    let slip = V(0.021 * max(-1.2, min(1.2, s.grind)), 0, 0)
    out[1] = root * about(joints[1].pivot, Q(angle: -0.120 * jaw, axis: x), V(0, 0, -0.066 * jaw))
    out[2] = root * about(joints[2].pivot, Q(angle: 0.132 * jaw, axis: x), V(0, 0, -0.058 * jaw) + slip)
    out[3] = root * about(joints[3].pivot, Q(angle: 0.10 * jaw, axis: x), V(0, -0.030 * jaw, 0.004 * jaw))

    for i in [4, 14] {
      let e: Float = i == 4 ? 1 : -1
      let raise = max(-1.3, min(1.1, s.brow + (e == s.near ? s.cock : -s.cock)))
      out[i] = root * about(joints[i].pivot, Q(angle: e * 0.075 * raise, axis: z),
                            V(0, 0.030 * raise, 0.010 * min(0, raise) * -1))
      let sweep = max(-1.3, min(1.3, s.horn)), fan = max(-1, min(1, s.spread))
      let flex = Q(angle: -0.075 * sweep, axis: x) * Q(angle: -e * 0.06 * fan, axis: z)
      let whip = Q(angle: -0.11 * sweep, axis: x) * Q(angle: -e * 0.085 * fan, axis: z)
      out[i + 1] = root * about(joints[i + 1].pivot, flex)
      out[i + 2] = out[i + 1] * about(joints[i + 2].pivot, whip)

      // Lids are parked SINK units inside the socket. Bring exactly one
      // out in front of the pupil. They swap like cels, never cross.
      let axis = V(30 * e, 4, 56) / 768
      let front = simd_normalize(axis)
      let lid = s.lid(e)
      let open = lid == nil
      let look = open ? simd_clamp(s.gaze, SIMD2(-0.09, -0.04), SIMD2(0.09, 0.04)) : .zero
      let float: V = open ? front * (0.0015 + 0.06 * abs(look.x)) : lid == .worry ? front * 0.011 : -axis
      out[i + 3] = root * about(joints[i + 3].pivot, Q(angle: look.x, axis: y) * Q(angle: -look.y, axis: x), float)
      if let lid {
        out[i + 4 + lid.rawValue] = root * about(.zero, Q(angle: 0, axis: y), axis + front * 0.0065)
      }
    }
    return out
  }
}
