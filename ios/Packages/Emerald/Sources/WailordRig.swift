import simd

// National 321 is Emerald 314. Fourteen metres of whale lying on its belly.
// Nothing here is quick to start or to stop: the barrel moves first, the head
// and hips answer, and paddles, stem and flukes arrive after that. The pleats
// fill with water, the vent on the crown lets it out again, and when it does
// leave the ground the landing travels all the way to the tail.
// Author x, yaw and bank toward the near sideline, then reflect together.
enum WailordRig {
  private typealias V = SIMD3<Float>
  private typealias V2 = SIMD2<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  // The export spans 4.9 field units between two fighters 2.6 apart. Keep it
  // the largest animal on the field but park the nose short of the foe.
  private static let fit: Float = 0.74
  private static let berth: Float = -0.36

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Height of a thrown weight, zero outside its flight.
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

  private struct Whale {
    var shift = V.zero
    var hover: Float = 0   // clear of the ground
    var angle = V.zero     // pitch, yaw and bank of the whole animal
    var spin: Float = 0    // corkscrew about the long axis
    var arch: Float = 0    // head and tail up, belly low
    var coil: Float = 0    // chest swings toward the near side of the hips
    var nod: Float = 0     // crown down
    var gape: Float = 0
    var throat: Float = 0  // pleats full
    var lick: Float = 0
    var vent: Float = 0
    var ribs: Float = 0
    var squash: Float = 0
    var tail: Float = 0    // stem and flukes up
    var lash: Float = 0    // flukes toward the near side
    var lift: Float = -0.10
    var split: Float = 0   // near paddles up, far paddles down
    var sweep: Float = 0.10
    var feather: Float = 0
    var curl: Float = -0.06
    var rudder: Float = 0  // small ivory fins on the rump

    // One breath takes three and a half seconds. Fill, hold, then blow. The
    // weight sinks back into the turf only after the air has left.
    mutating func breathe(_ tick: Int, _ w: Float) {
      let t = Float(tick % 211)
      let fill = pulse(t, 4, 73, 88, 121)
      let blow = pulse(t, 91, 97, 103, 124)
      let sink = pulse(t, 101, 127, 136, 187)
      ribs += (0.026 * fill - 0.012 * sink) * w
      throat += (0.17 * fill - 0.07 * sink) * w
      arch += (0.040 * fill - 0.018 * sink) * w
      squash += (-0.010 * fill + 0.026 * sink) * w
      vent += blow * w
      nod += (0.035 * blow - 0.02 * fill) * w
      lift += (0.12 * fill - 0.10 * sink) * w
      curl += (-0.07 * fill + 0.09 * sink) * w
      tail += (0.07 * fill - 0.05 * sink) * w
      rudder += (0.10 * fill - 0.06 * sink) * w
    }

    // Between breaths it sizes up the foe, leans over to pat the ground with
    // one paddle, claps the flukes down and sings a long low note.
    mutating func idle(_ tick: Int, _ w: Float) {
      let t = Float(tick % 787)
      let look = pulse(t, 26, 73, 128, 176)
      let lean = pulse(t, 141, 196, 268, 322)
      let pat = pulse(t, 203, 219, 222, 230) + 0.8 * pulse(t, 233, 246, 249, 256)
      let slap = pulse(t, 228, 231, 233, 247) + 0.7 * pulse(t, 254, 257, 259, 274)
      let raise = pulse(t, 341, 404, 421, 433)
      let clap = pulse(t, 429, 435, 438, 462)
      let ring = pulse(t, 436, 443, 446, 470)
      let draw = pulse(t, 498, 549, 556, 580)
      let song = pulse(t, 561, 586, 652, 690)
      let hum = sin((t - 561) * 0.29) * song
      angle.y += (0.11 * look - 0.07 * lean) * w
      coil += (0.16 * look - 0.12 * lean + 0.05 * song) * w
      nod += (0.05 * look + 0.05 * raise - 0.17 * song - 0.03 * clap) * w
      angle.z += (-0.045 * look + 0.105 * lean - 0.015 * slap) * w
      shift.x += (-0.07 * lean + 0.03 * look) * w
      split += (-0.10 * lean + 0.50 * pat - 0.24 * slap) * w
      curl += (0.13 * pat + 0.22 * slap - 0.13 * raise) * w
      tail += (0.16 * lean + 0.62 * raise - 0.38 * clap + 0.12 * song) * w
      lash += (-0.16 * look + 0.20 * lean) * w
      arch += (0.05 * raise - 0.05 * clap + 0.10 * song - 0.04 * draw) * w
      squash += (0.045 * ring + 0.012 * slap + 0.02 * draw) * w
      throat += (0.12 * ring + 0.62 * draw + 0.14 * song + 0.10 * hum) * w
      gape += (0.33 * song + 0.03 * hum + 0.05 * draw) * w
      lift += (0.16 * raise + 0.22 * song - 0.18 * clap) * w
      sweep += (-0.13 * song + 0.10 * draw) * w
      feather += 0.17 * song * w
      rudder += (0.35 * raise - 0.30 * clap + 0.18 * song) * w
      vent += 0.7 * pulse(t, 655, 662, 668, 690) * w
    }

    // Swallow a pool's worth, lock the paddles against the ground, then let
    // the pleats squeeze it out. The recoil runs back to the flukes.
    mutating func jet(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let ice = b.move == .iceBeam
      let rings = b.move == .waterPulse
      let beam = b.move == .hyperBeam || b.move == .solarBeam
      let fire: Float = rings ? 52 : ice ? 57 : beam ? 96 : 60
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let gulp = pulse(a, 1, 14, 19, 34) * hold
      let fill = pulse(a, 12, fire - 13, fire - 8, fire + 2) * hold
      let snap = pulse(a, fire - 5, fire + 2, fire + 6, fire + 24) * hold
      let flow = max(smooth(a, fire - 7, fire + 4) * live, commit) * (1 - smooth(h, 12, 25))
      let clock = a + max(0, h)
      var kick = sin((clock - fire) * (ice ? 0.29 : 0.42)) * flow
      if rings {
        kick = 0
        for i in 0..<3 {
          let t = a - 52 - 5 * Float(i)
          kick += pulse(t, 0, 2, 2, 6) * hold * (0.9 + 0.25 * Float(i))
        }
      }
      let force: Float = rings ? 0.75 : ice ? 0.8 : 1
      let back = pulse(h, 14, 22, 25, 37)
      let swallow = pulse(h, 18, 25, 27, 37)
      shift.z += -0.10 * gulp - 0.23 * fill - 0.26 * flow - 0.018 * kick - 0.12 * back
      angle.x += 0.02 * gulp - 0.07 * fill
      angle.y += 0.06 * fill - 0.04 * back
      angle.z += -0.05 * fill + 0.03 * back
      arch += -0.06 * gulp + 0.25 * fill - 0.07 * flow + 0.12 * back
      nod += 0.05 * gulp - 0.12 * fill - 0.07 * flow + 0.012 * kick - 0.06 * back
      gape += 0.55 * gulp + 0.30 * fill + (rings ? 0.62 : 0.80) * flow + 0.03 * kick - 0.2 * swallow
      throat += (0.45 * gulp + 1.12 * fill - 0.24 * flow + 0.11 * kick + 0.45 * swallow) * force
      lick += 0.4 * gulp - 0.6 * flow + 0.5 * swallow
      ribs += 0.040 * fill - 0.018 * flow
      squash += 0.055 * gulp - 0.02 * fill + 0.05 * snap + 0.030 * flow + 0.006 * kick
      lift += 0.12 * gulp + 0.38 * fill - 0.30 * snap - 0.20 * flow + 0.25 * back
      sweep += 0.17 * fill - 0.30 * flow + 0.10 * back
      feather += 0.13 * fill + 0.23 * flow
      curl += -0.20 * fill + 0.20 * snap + 0.13 * flow + 0.02 * kick
      tail += 0.22 * gulp - 0.16 * fill + 0.48 * snap + 0.23 * flow + 0.03 * kick - 0.20 * back
      rudder += -0.18 * fill + 0.40 * flow
      vent += 0.55 * swallow
    }

    // The whole animal is the pump. Hump down over a full belly, then arch
    // from nose to flukes and hold the column up on the crown.
    mutating func spout(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let back = max(smooth(a, 2, 36) * live, commit) * (1 - smooth(h, 12, 32))
      let load = pulse(a, 5, 31, 37, 47) * hold
      let heave = pulse(a, 36, 47, 54, 78) * hold
      let flow = max(smooth(a, 41, 56) * live, commit) * (1 - smooth(h, 8, 21))
      let clock = a + max(0, h)
      let strain = sin(0.21 * (clock - 60)) * flow
      let shake = sin(0.77 * clock) * flow
      let rise = pulse(h, 10, 20, 25, 37)
      shift.z -= 0.62 * back
      angle.x += 0.05 * load - 0.05 * heave - 0.02 * flow
      arch += -0.27 * load + 0.38 * heave + 0.17 * flow + 0.02 * strain + 0.12 * rise
      nod += 0.22 * load - 0.10 * heave + 0.05 * flow + 0.008 * shake
      throat += 1.15 * load - 0.30 * heave - 0.26 * flow + 0.06 * strain
      ribs += 0.052 * load - 0.030 * flow + 0.010 * strain
      squash += 0.10 * load - 0.05 * heave + 0.045 * flow + 0.012 * strain
      vent += 0.3 * load + 1.5 * heave + 1.2 * flow + 0.10 * shake
      gape += 0.08 * load + 0.35 * rise
      lift += -0.30 * load + 0.62 * heave + 0.26 * flow + 0.03 * strain
      sweep += 0.23 * load - 0.32 * heave - 0.16 * flow
      feather += 0.21 * flow
      curl += 0.17 * load - 0.22 * heave + 0.04 * strain
      tail += -0.42 * load + 0.70 * heave + 0.42 * flow + 0.04 * strain - 0.12 * rise
      rudder += -0.25 * load + 0.50 * flow
    }

    // It does not ride the swell so much as push one along. Shoulder down
    // into the trough, heel up the face, hang, then fall with the crest.
    mutating func surf(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let dip = pulse(a, 2, 25, 30, 51) * hold
      let climb = pulse(a, 25, 60, 68, 92) * hold
      let carve = pulse(a, 57, 85, 90, 114) * hold
      let ride = max(smooth(a, 88, 118) * live, commit) * (1 - smooth(h, 9, 24))
      let sway = sin((a - 92) * 0.105) * smooth(a, 96, 132) * hold
      let send = pulse(h, 0, 5, 8, 19)
      let settle = pulse(h, 18, 26, 28, 37)
      hover += 0.34 * climb + 0.24 * carve + 0.17 * ride + 0.03 * sway - 0.05 * send
      shift.x += 0.10 * climb - 0.10 * carve + 0.04 * sway
      shift.z += -0.16 * dip - 0.16 * ride + 0.18 * send
      angle.x += 0.10 * dip - 0.24 * climb + 0.15 * carve + 0.04 * ride + 0.11 * send
      angle.y += 0.13 * climb - 0.14 * carve + 0.04 * sway
      angle.z += 0.11 * dip - 0.33 * climb + 0.30 * carve + 0.09 * sway
      arch += -0.14 * dip + 0.25 * climb - 0.10 * carve + 0.10 * ride - 0.17 * send + 0.10 * settle
      coil += -0.12 * dip + 0.18 * climb - 0.17 * carve + 0.05 * sway
      gape += 0.10 * climb + 0.16 * ride + 0.42 * send
      throat += 0.55 * dip + 0.10 * ride
      squash += 0.07 * dip + 0.06 * settle
      lift += 0.30 * dip - 0.20 * climb + 0.42 * carve + 0.18 * ride - 0.46 * send
      split += -0.25 * climb + 0.30 * carve + 0.12 * sway
      sweep += 0.15 * dip + 0.22 * climb - 0.18 * carve + 0.24 * send
      feather += 0.22 * climb - 0.14 * send
      curl += -0.17 * dip + 0.18 * climb + 0.24 * send
      tail += 0.28 * dip - 0.36 * climb + 0.40 * carve + 0.10 * ride + 0.42 * send - 0.15 * settle
      lash += 0.20 * climb - 0.24 * carve - 0.07 * sway
      rudder += 0.25 * climb + 0.2 * send
      vent += 0.8 * send
    }

    // Cold comes off the belly. One long inhale, a slam, then stillness while
    // the frost runs outward from under the pleats.
    mutating func freeze(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let storm = b.move == .blizzard
      let mark: Float = storm ? 60 : b.move == .hail ? 42 : 55
      let commit = b.status ? 0 : smooth(h, 0, 4)
      let hold = live * (1 - commit)
      let reach = pulse(a, 4, mark - 19, mark - 14, mark - 3) * hold
      let slam = pulse(a, mark - 12, mark, mark + 5, mark + 25) * hold
      let still = max(smooth(a, mark - 3, mark + 22) * live, commit) * (1 - smooth(h, 7, 20))
      let draw = smooth(a, mark + 15, mark + 84) * hold
      let gust = storm ? sin((a + max(0, h) - 88) * 0.13) * still : 0
      let snap = pulse(h, 1, 5, 8, 18)
      let ease = pulse(h, 9, 19, 23, 36)
      shift.z += -0.16 * reach - 0.10 * still + 0.10 * snap
      angle.x += -0.17 * reach + 0.04 * slam + 0.06 * snap
      angle.y += 0.10 * gust
      angle.z += 0.06 * gust
      arch += 0.36 * reach - 0.15 * slam + 0.06 * draw - 0.09 * snap + 0.13 * ease
      coil += 0.14 * gust
      nod += -0.12 * reach + 0.10 * slam + 0.02 * still
      gape += 0.20 * reach + (storm ? 0.52 : 0.09) * still + 0.12 * draw + 0.24 * ease
      throat += 0.85 * reach - 0.20 * slam + 0.38 * draw - 0.42 * snap
      squash += 0.10 * slam + 0.025 * still + 0.05 * snap
      lift += 0.60 * reach - 0.50 * slam - 0.12 * still + 0.16 * draw - 0.24 * snap + 0.26 * ease
      curl += -0.26 * reach + 0.34 * slam - 0.10 * draw
      sweep += 0.13 * reach - 0.20 * still
      split += 0.18 * gust
      tail += -0.20 * reach + 0.62 * slam + 0.12 * still + 0.24 * snap - 0.12 * ease
      lash -= 0.18 * gust
      rudder += 0.30 * still
      vent += 0.45 * slam + 0.6 * ease
    }

    // A whale song carries because the whole barrel is behind it. Rain gets
    // two slow slaps of the flukes first and then the long call upward.
    mutating func call(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      if b.move == .rainDance || b.move == .sunnyDay {
        let first = pulse(a, 6, 27, 30, 37) * live
        let one = pulse(a, 33, 38, 41, 56) * live
        let second = pulse(a, 44, 62, 65, 72) * live
        let two = pulse(a, 68, 73, 77, 95) * live
        let roar = pulse(a, 82, 107, 146, 181) * live
        let swell = sin((a - 107) * 0.19) * roar
        let fall = pulse(a, 158, 178, 183, 204) * live
        shift.z += -0.17 * roar
        angle.x += 0.05 * first + 0.06 * second - 0.21 * roar
        angle.z += 0.07 * first - 0.08 * second + 0.025 * swell
        arch += 0.07 * first + 0.08 * second + 0.36 * roar + 0.02 * swell - 0.07 * fall
        nod += 0.05 * first + 0.06 * second - 0.23 * roar + 0.05 * fall
        gape += 0.62 * roar + 0.04 * swell
        throat += 0.35 * first + 0.72 * second + 0.10 * two - 0.08 * roar + 0.16 * swell
        squash += 0.055 * one + 0.075 * two + 0.06 * fall
        lift += 0.20 * first - 0.22 * one + 0.26 * second - 0.30 * two + 0.44 * roar - 0.15 * fall
        split += 0.18 * first - 0.20 * second
        curl += -0.10 * first + 0.18 * one - 0.14 * second + 0.23 * two - 0.10 * roar
        sweep -= 0.23 * roar
        feather += 0.27 * roar
        tail += 0.72 * first - 0.34 * one + 0.84 * second - 0.40 * two + 0.17 * roar
        rudder += 0.3 * first + 0.3 * second + 0.34 * roar
        vent += 0.8 * one + two + 0.35 * roar
        return
      }
      let glare = b.move == .leer
      let hold = live * (1 - smooth(h, 4, 21))
      let draw = pulse(a, 6, 47, 55, 72) * hold
      let show = pulse(a, 57, 77, 131, 177) * hold
      let voice = glare || b.targetsSelf ? 0
        : (0.9 * pulse(a, 58, 68, 76, 91) + pulse(a, 84, 96, 126, 154)) * hold
      let shake = sin((a - 68) * 0.51) * voice
      shift.z += -0.17 * draw + 0.09 * show
      angle.x += -0.06 * draw + 0.02 * show
      angle.y += 0.08 * draw
      angle.z += -0.05 * draw + 0.03 * show
      arch += 0.19 * draw + 0.05 * show + 0.06 * voice
      nod += -0.05 * draw + (glare ? 0.17 : -0.05) * show - 0.05 * voice + 0.007 * shake
      gape += 0.06 * draw + 0.05 * show + 0.66 * voice + 0.02 * shake
      throat += 0.92 * draw - 0.16 * voice + 0.09 * shake
      ribs += 0.03 * draw + 0.006 * shake
      squash += 0.03 * draw + 0.03 * show
      lift += 0.24 * draw + 0.30 * show
      sweep += 0.16 * draw - 0.26 * show
      feather += 0.21 * show
      curl += -0.16 * draw
      tail += -0.10 * draw + 0.32 * show + 0.08 * voice
      rudder += 0.4 * show
      vent += 0.35 * voice
    }

    // Eyes nearly shut, paddles folded in, three slow pulses under the skin.
    mutating func focus(_ a: Float, _ live: Float) {
      let bow = pulse(a, 4, 41, 49, 76) * live
      let open = pulse(a, 55, 88, 152, 188) * live
      let ring = (pulse(a, 82, 92, 94, 113) + pulse(a, 106, 116, 118, 137)
        + 1.2 * pulse(a, 130, 142, 146, 168)) * live
      angle.z += 0.05 * bow - 0.03 * open
      arch += -0.17 * bow + 0.10 * open + 0.03 * ring
      nod += 0.13 * bow - 0.03 * open
      throat += 0.30 * bow + 0.24 * ring
      ribs += 0.022 * ring
      squash += 0.055 * bow - 0.018 * ring
      lift += -0.38 * bow + 0.20 * open + 0.12 * ring
      sweep += 0.42 * bow - 0.08 * open
      curl += -0.22 * bow + 0.09 * ring
      feather += 0.18 * open
      tail += -0.34 * bow + 0.15 * open + 0.10 * ring
      lash += 0.20 * bow
      rudder += -0.3 * bow + 0.25 * open
      vent += 0.5 * ring
    }

    // Roll a little onto one flank and let everything hang.
    mutating func rest(_ a: Float, _ live: Float) {
      let droop = pulse(a, 3, 24, 29, 47) * live
      let sleep = pulse(a, 24, 58, 158, 190) * live
      let thud = pulse(a, 52, 58, 60, 78) * live
      var sigh: Float = 0
      for i in 0..<4 {
        let t = Float(70 + 20 * i)
        sigh += pulse(a, t - 13, t - 2, t + 1, t + 13) * live
      }
      let wake = pulse(a, 160, 182, 187, 208) * live
      angle.z += 0.15 * sleep
      nod += 0.10 * droop + 0.09 * sleep - 0.10 * wake
      arch += -0.05 * droop - 0.07 * sleep + 0.14 * wake
      coil += 0.14 * sleep
      ribs += 0.024 * sigh
      throat += 0.20 * sigh + 0.12 * thud
      squash += 0.075 * sleep + 0.05 * thud - 0.015 * sigh
      gape += 0.05 * sigh + 0.40 * wake
      lift += -0.52 * sleep + 0.12 * thud + 0.35 * wake
      sweep += 0.22 * sleep
      curl += -0.16 * sleep
      tail += 0.12 * droop - 0.62 * sleep + 0.12 * thud + 0.42 * wake
      lash += 0.34 * sleep
      rudder += -0.42 * sleep
      vent += 0.45 * sigh + 0.7 * wake
    }

    // The belly flop. Rear on the rump, clear the ground by a head and come
    // down flat. Jelly runs from the pleats to the flukes and back.
    mutating func quake(_ a: Float, _ h: Float, _ live: Float) {
      let hold = live * (1 - smooth(h, 0, 8))
      let load = pulse(a, 1, 15, 19, 30) * hold
      let leap = arc(a, 23, 55) * hold
      let climb = pulse(a, 20, 31, 35, 50) * hold
      let flat = pulse(a, 38, 52, 58, 78) * hold
      let crush = pulse(a, 53, 57, 60, 75) * hold
      let grind = pulse(a, 62, 87, 119, 172) * hold
      let jelly = sin((a - 57) * 0.55) * pulse(a, 57, 62, 66, 108) * hold
      let shove = sin(a * 0.37) * grind
      let heave = pulse(h, 0, 5, 9, 21)
      hover += 0.62 * leap
      shift.z += -0.13 * load + 0.09 * leap
      angle.x += 0.07 * load - 0.27 * climb
      angle.z += -0.07 * climb + 0.02 * shove
      arch += -0.24 * load + 0.33 * climb + 0.11 * flat - 0.17 * crush + 0.06 * jelly + 0.15 * heave
      nod += 0.11 * load - 0.10 * climb + 0.09 * crush - 0.05 * heave
      gape += 0.24 * climb + 0.20 * crush + 0.35 * heave
      throat += 0.38 * load - 0.10 * climb + 0.62 * crush + 0.22 * jelly
      squash += 0.10 * load - 0.055 * climb + 0.19 * crush + 0.055 * jelly + 0.02 * grind
      lift += -0.30 * load + 0.55 * climb + 0.55 * flat - 0.72 * crush + 0.20 * heave
      split += 0.05 * shove
      curl += 0.17 * load - 0.26 * climb + 0.40 * crush + 0.10 * jelly
      tail += 0.34 * load - 0.45 * climb + 0.38 * flat - 0.42 * crush + 0.16 * jelly + 0.28 * heave
      lash += 0.12 * shove
      rudder += 0.5 * climb - 0.5 * crush
      vent += 1.3 * crush + 0.5 * heave
    }

    // Weight first: the hips gather, the flukes slam to launch, and a very
    // large forehead arrives. The body keeps coming after the nose stops.
    mutating func ram(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let quick = b.move == .headbutt || b.move == .pursuit || b.move == .astonish || b.move == .quickAttack
      let climb = b.move == .waterfall || b.move == .dive || b.move == .strength
      let d = delay(b)
      let t = h - d
      let run = smooth(h, 0, max(4, d))
      let ready = live * (1 - run)
      let load = (quick ? pulse(a, 2, 25, 31, 50) : pulse(a, 4, 58, 80, 110)) * ready
      let beat = (quick ? pulse(a, 33, 44, 49, 70) : pulse(a, 88, 109, 118, 150)) * ready
      let dash = smooth(a, quick ? 39 : 101, quick ? 77 : 158) * ready
      let soar = arc(a, quick ? 40 : 100, quick ? 82 : 166) * ready
      let hit = run * (1 - smooth(t, 3, 14))
      let pile = pulse(t, 0, 4, 6, 15)
      let bounce = arc(t, 5, 25) * (h >= 0 ? 1 : 0)
      let land = pulse(t, 22, 26, 28, 39)
      hover += (climb ? 0.42 : 0.22) * soar + 0.10 * dash + 0.13 * run * (1 - smooth(t, 0, 9)) + 0.15 * bounce
      shift.z += -0.24 * load + 0.10 * hit - 0.10 * bounce
      shift.x += 0.07 * load
      angle.x += -0.05 * load - 0.10 * beat + 0.07 * dash + 0.10 * hit - 0.13 * bounce + 0.04 * land
      angle.y += 0.15 * load - 0.07 * beat + 0.09 * bounce
      angle.z += -0.10 * load + 0.09 * beat + 0.06 * hit - 0.10 * bounce
      arch += -0.17 * load + 0.24 * beat - 0.04 * dash - 0.21 * pile + 0.20 * bounce - 0.07 * land
      nod += 0.10 * load + 0.15 * dash + 0.09 * hit - 0.10 * bounce
      coil += 0.13 * load - 0.07 * beat
      gape += 0.05 * load + 0.35 * bounce
      if b.move == .astonish || b.move == .bite { gape += 0.95 * dash + 0.55 * hit; nod -= 0.16 * dash }
      throat += 0.36 * load - 0.10 * dash + 0.50 * pile + 0.26 * land
      squash += 0.08 * load - 0.03 * dash + 0.11 * pile + 0.10 * land
      lift += 0.42 * load - 0.52 * beat - 0.10 * dash + 0.40 * pile + 0.24 * bounce - 0.26 * land
      sweep += -0.17 * load + 0.38 * beat + 0.45 * dash - 0.52 * pile
      feather += 0.17 * load - 0.24 * beat + 0.25 * bounce
      curl += -0.20 * load + 0.27 * beat + 0.18 * land
      tail += 0.60 * load - 0.72 * beat + 0.10 * dash + 0.62 * pile - 0.28 * bounce - 0.14 * land
      lash += -0.12 * load + 0.10 * bounce
      rudder += -0.3 * load + 0.5 * dash
      vent += 0.9 * pile + 0.4 * land
      if b.move == .rollout {
        // A torpedo roll, two and a half turns that finish belly down.
        spin += 4 * .pi * smooth(a, 34, 100) * live
        hover += 0.15 * pulse(a, 28, 44, 90, 104) * ready
        lift += (-0.75 - lift) * pulse(a, 30, 45, 88, 103) * ready
        sweep += 0.6 * pulse(a, 30, 45, 88, 103) * ready
      }
    }

    // Anything else thrown from range rides on the same deep chest swing.
    mutating func conjure(_ a: Float, _ h: Float, _ live: Float) {
      let commit = smooth(h, 0, 6)
      let hold = live * (1 - commit)
      let gather = pulse(a, 4, 40, 50, 76) * hold
      let ready = smooth(a, 55, 91) * hold
      let hum = sin(a * 0.17) * ready
      let cast = pulse(h, 0, 6, 10, 23)
      let back = pulse(h, 14, 23, 26, 37)
      shift.z += -0.18 * gather - 0.08 * ready + 0.15 * cast
      angle.x += -0.05 * gather - 0.05 * ready + 0.06 * cast
      angle.y += 0.09 * gather - 0.07 * cast
      angle.z += -0.08 * gather + 0.02 * hum + 0.06 * cast
      arch += 0.14 * gather + 0.20 * ready - 0.15 * cast + 0.10 * back
      nod += -0.06 * ready + 0.11 * cast
      coil += 0.10 * gather - 0.08 * cast
      gape += 0.12 * ready + 0.55 * cast
      throat += 0.62 * gather + 0.30 * ready + 0.07 * hum - 0.35 * cast
      squash += 0.04 * gather + 0.06 * cast
      lift += 0.20 * gather + 0.38 * ready + 0.04 * hum - 0.48 * cast + 0.12 * back
      split += 0.18 * gather
      sweep += 0.10 * gather - 0.14 * ready + 0.24 * cast
      feather += 0.24 * ready - 0.20 * cast
      curl += -0.14 * ready + 0.26 * cast
      tail += -0.13 * gather + 0.20 * ready + 0.45 * cast - 0.16 * back
      rudder += 0.3 * ready
      vent += 0.9 * cast
    }

    mutating func evade(_ a: Float) {
      // Too long to hop aside. Roll the near flank up and let it slide by,
      // then thump back down and rock once.
      let tip = pulse(a, 42, 80, 92, 122)
      let thud = pulse(a, 114, 121, 124, 142)
      hover += 0.13 * arc(a, 44, 116)
      angle += V(-0.05, 0.10, -0.36) * tip + V(0.02, -0.03, 0.06) * thud
      coil += 0.24 * tip - 0.07 * thud
      arch += 0.12 * tip
      squash += 0.085 * thud
      throat += 0.24 * tip + 0.35 * thud
      gape += 0.18 * tip
      lift += 0.24 * tip - 0.32 * thud
      split += -0.22 * tip
      sweep += 0.18 * tip
      tail += 0.30 * tip - 0.28 * thud
      lash += -0.36 * tip + 0.16 * thud
      vent += 0.8 * thud
    }

    // A blow has to cross a lot of blubber. The hide dents and ripples, the
    // chest gives, the hips follow, and the flukes finish some time later.
    mutating func receive(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      if b.missed { evade(a); return }
      if b.targetsSelf { return }
      let t = h - delay(b)
      let brace = smooth(a, 33, 94) * live * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * live * (1 - smooth(h, 4, 21))
      let above: Bool
      switch b.move {
      case .rockTomb, .rockSlide, .rockThrow, .waterSpout, .thunder, .pound, .weatherBall, .leafBlade, .karateChop:
        above = true
      default: above = false
      }
      let low = b.move == .earthquake || b.move == .magnitude || b.move == .dig || b.move == .lowKick
      var jolt = pulse(t, 0, 5, 7, 18)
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
      let jelly = sin(t * 0.62) * pulse(t, 0, 4, 7, 33)
      let reel = pulse(t, 5, 14, 16, 28)
      let gather = pulse(t, 16, 25, 27, 37)
      hover += low ? 0.17 * arc(t, 0, 19) : 0.03 * jolt
      shift.z += -0.07 * brace - 0.13 * jolt - 0.05 * reel - 0.05 * strain
      angle.x += 0.02 * brace + (above ? 0.05 : low ? -0.10 : -0.07) * jolt - 0.03 * reel - 0.03 * strain
      angle.y += 0.05 * brace - 0.10 * side + 0.05 * gather
      angle.z += -0.03 * brace + 0.12 * side - 0.10 * reel + 0.012 * buzz
      arch += -0.09 * brace + (above ? -0.17 : 0.25) * jolt - 0.09 * reel + 0.05 * gather + 0.012 * buzz
      nod += 0.09 * brace + (above ? 0.15 : -0.10) * jolt + 0.08 * reel + 0.04 * strain
      coil += 0.14 * side - 0.11 * reel
      gape += 0.42 * jolt + 0.14 * reel + 0.16 * strain + 0.04 * abs(buzz)
      throat += 0.18 * brace + 0.34 * jolt + 0.42 * jelly
      ribs += 0.014 * jelly
      squash += 0.045 * brace + (above ? 0.15 : 0.03) * jolt + 0.05 * jelly + 0.05 * gather + 0.03 * strain
      lift += 0.10 * brace + (above ? 0.35 : 0.20) * jolt + 0.28 * reel - 0.24 * gather + 0.06 * buzz
      split += 0.22 * side - 0.12 * reel
      sweep += -0.18 * brace - 0.26 * jolt + 0.15 * reel
      feather += 0.15 * brace + 0.18 * reel
      curl += -0.12 * brace - 0.18 * jolt + 0.18 * gather
      tail += -0.08 * brace + 0.36 * jolt - 0.24 * reel + 0.15 * gather + 0.04 * buzz
      lash += 0.22 * side - 0.17 * reel
      rudder += 0.4 * jolt - 0.2 * reel
      vent += 0.8 * jolt
      if b.knockout {
        // It heaves up once, stalls, and rolls onto the far flank. The barrel
        // lands, then the jaw, the paddles, and the flukes last of all.
        let gone = smooth(h, 5, 18)
        let rear = pulse(h, 3, 13, 15, 26)
        let thud = pulse(h, 22, 26, 28, 41)
        let limp = smooth(h, 20, 36)
        let u = min(1, max(0, (h - 14) / 12))
        let fall = u * u
        let wobble = sin((h - 26) * 0.55) * pulse(h, 26, 29, 31, 52)
        shift *= 1 - 0.6 * gone
        hover *= 1 - gone
        angle *= 1 - gone
        arch *= 1 - gone
        coil *= 1 - gone
        nod *= 1 - gone
        gape *= 1 - gone
        throat *= 1 - gone
        squash *= 1 - gone
        lift *= 1 - gone
        split *= 1 - gone
        curl *= 1 - gone
        sweep *= 1 - gone
        tail *= 1 - gone
        lash *= 1 - gone
        angle += V(-0.10 * rear, 0.10 * fall, 0.08 * rear - 0.40 * fall - 0.035 * wobble)
        arch += 0.31 * rear - 0.12 * limp + 0.04 * wobble
        nod += -0.12 * rear + 0.06 * limp + 0.06 * thud
        gape += 0.45 * rear + 0.12 * thud + 0.16 * limp
        throat += -0.1 * rear + 0.7 * thud + 0.3 * wobble - 0.15 * limp
        squash += -0.03 * rear + 0.12 * thud + 0.055 * limp + 0.03 * wobble
        lift += 0.42 * rear + 0.16 * thud - 0.38 * limp
        curl += -0.2 * rear + 0.2 * thud - 0.12 * limp
        sweep += 0.20 * limp
        tail += 0.42 * rear + 0.24 * thud - 0.62 * limp
        lash += 0.36 * limp
        rudder += 0.4 * rear - 0.45 * limp
        vent += thud
      }
    }

    // Breach for the win: coil, throw most of fourteen metres at the sky,
    // splash down and blow a proud plume.
    mutating func breach(_ t: Float, _ staged: Bool, _ proud: Float) {
      let dip = pulse(t, 0, 11, 13, 21)
      let leap = arc(t, 14, 40)
      let climb = pulse(t, 13, 23, 26, 36)
      let flop = pulse(t, 38, 42, 44, 55)
      let jelly = sin((t - 42) * 0.6) * pulse(t, 41, 45, 48, 72)
      let cheer = max(pulse(t, 46, 57, 64, 79), proud)
      hover += (staged ? 0.16 : 0.42) * leap
      shift.z += -0.10 * dip - 0.09 * cheer
      angle.x += 0.06 * dip - 0.24 * climb - 0.08 * cheer
      angle.y += 0.06 * dip + 0.09 * cheer
      angle.z += 0.05 * dip - 0.16 * climb + 0.05 * cheer
      arch += -0.23 * dip + 0.34 * climb - 0.13 * flop + 0.05 * jelly + 0.24 * cheer
      nod += 0.10 * dip - 0.10 * climb + 0.06 * flop - 0.12 * cheer
      gape += 0.42 * climb + (0.52 - 0.30 * proud) * cheer
      throat += 0.6 * dip + 0.45 * flop + 0.22 * jelly + 0.12 * cheer
      squash += 0.10 * dip - 0.045 * climb + 0.14 * flop + 0.04 * jelly
      lift += -0.26 * dip + 0.62 * climb - 0.50 * flop + 0.38 * cheer
      split += 0.16 * cheer
      curl += 0.16 * dip - 0.24 * climb + 0.34 * flop
      sweep += 0.17 * dip - 0.20 * climb - 0.14 * cheer
      tail += -0.30 * dip + 0.10 * climb + 0.40 * flop + 0.46 * cheer
      rudder += 0.5 * climb + 0.4 * cheer
      vent += 1.2 * flop + 0.8 * cheer
    }

    init(_ tick: Int, _ side: Float, _ beat: BattleBeat?, _ cheer: Float, _ won: Bool,
         _ arrival: Float, lag: Int) {
      // The tail replays the trunk late. Bring it home before the beat ends,
      // so nothing snaps when the event is cleared.
      let end: Float = beat?.knockout == true ? 89 : 37
      let hit = beat?.impact ?? -1
      let offset = Float(lag) * (1 - smooth(hit, end - 15, end))
      let cheerTime = cheer - Float(lag) * (1 - smooth(cheer, 64, 80))
      var busy = pulse(cheerTime, 0, 11, 60, 79)
      let h = hit - offset
      var age = max(0, (beat?.age ?? 0) - max(0, offset - max(0, hit)))
      let proud: Float = won ? (beat == nil ? 1 : smooth(h, 65, 86)) : 0
      let winTime = (h - 28) * 1.40
      var live: Float = 0
      if let b = beat {
        let limit: Float = b.status ? b.statusDuration - 1 :
          b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
        let stop: Float = b.missed ? 144 : limit
        age += (b.age - age) * smooth(b.age, stop - 18, stop)
        live = 1 - smooth(age, b.missed ? 97 : stop - 43, stop)
        let fallen = b.knockout && b.side != side
        let rest = fallen ? 0 : smooth(h, 15, 32)
        busy = max(busy, smooth(age, 0, 31) * live * (1 - rest))
        if fallen { busy = max(busy, smooth(h, 0, 9)) }
        if b.knockout && b.side == side { busy = max(busy, pulse(winTime, 0, 11, 60, 79)) }
        if b.targetsSelf && b.side != side { busy = 0 }
      }
      let phase = tick + (side > 0 ? 0 : 263) + 166057 - lag
      let fainting = beat.map { $0.knockout && $0.side != side } ?? false
      breathe(phase, fainting ? 1 - smooth(h, 0, 13) : 1 - 0.75 * busy)
      idle(phase, 1 - max(busy, 0.85 * proud))
      if let b = beat {
        if b.side != side {
          receive(b, age, h, live)
        } else {
          switch b.move {
          case .hydroPump, .waterGun, .waterPulse, .iceBeam, .hyperBeam, .solarBeam, .hydroCannon:
            jet(b, age, h, live)
          case .waterSpout: spout(age, h, live)
          case .surf, .muddyWater: surf(age, h, live)
          case .sheerCold, .hail, .blizzard: freeze(b, age, h, live)
          case .calmMind, .meditate, .protect, .amnesia, .cosmicPower, .recover, .lightScreen,
            .reflect, .defenseCurl, .substitute, .harden:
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
        // It appears nose high, drops the last hand's width and the ground
        // takes the weight. The release clock parks at 34, so finish there.
        let t = arrival - Float(lag) * (1 - smooth(arrival, 21, 34))
        let hang = 1 - smooth(t, 3, 12)
        let drop = 1 - min(1, max(0, t / 13))
        let thud = pulse(t, 11, 15, 17, 27)
        let bob = sin((t - 15) * 0.62) * pulse(t, 14, 18, 20, 34)
        let greet = pulse(t, 14, 23, 25, 34)
        hover += 0.42 * (1 - (1 - drop) * (1 - drop))
        angle += V(-0.17, 0.16, -0.10) * hang
        arch += 0.24 * hang - 0.13 * thud + 0.15 * greet
        nod += -0.08 * hang + 0.08 * thud - 0.09 * greet
        squash += 0.17 * thud + 0.045 * bob - 0.03 * hang
        throat += 0.5 * thud + 0.2 * bob
        gape += 0.45 * greet
        lift += 0.45 * hang - 0.55 * thud + 0.32 * greet
        curl += -0.2 * hang + 0.35 * thud
        tail += -0.35 * hang + 0.42 * thud + 0.28 * greet
        rudder += 0.4 * hang - 0.4 * thud
        vent += 1.3 * thud
      }
      if cheerTime > 0 { breach(cheerTime, true, 0) }
      gape = min(1, max(0, gape))
      throat = min(1.2, max(-0.45, throat))
      lick = min(0.8, max(-0.6, lick))
      vent = min(1.6, max(0, vent))
      squash = min(0.24, max(-0.10, squash))
      arch = min(0.50, max(-0.36, arch))
      tail = min(1.0, max(-0.75, tail))
      lift = min(0.95, max(-0.95, lift))
      hover = max(0, hover)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 314, joints.count == 31, joints[0].name == "Barrel", joints[6].name == "Vent",
      joints[15].name == "LFore", joints[30].name == "RFinTip"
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
    func sample(_ lag: Int) -> Whale {
      Whale(event.tick, side, beat, cheer, won, event.inBattle ? arrival : -1, lag: lag)
    }
    // Trunk, then hips and fore paddles, then stem and hind, then the ends.
    let now = sample(0), mid = sample(4), late = sample(9), last = sample(14)
    let hit = beat?.impact ?? -1
    let acting = beat.map { $0.side == side } ?? false

    // Trunk order matters to the solvers below. Each parent precedes its child.
    var place = V(near * now.shift.x, 0, berth + now.shift.z)
    var dip: Float = 0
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
    let twist = near * (now.angle.z - mid.angle.z)
    func trunk() {
      // Squash in field space after the roll, so weight always spreads
      // sideways along the ground whichever way up the animal lies.
      let wave = turn(V(now.angle.x + 0.45 * dip, near * now.angle.y, near * now.angle.z + near * now.spin))
      let flat = 1 - now.squash, wide = 1 / sqrt(max(0.6, flat))
      let size = V(wide * (1 + now.ribs), flat * (1 + now.ribs), 1 + 0.35 * (wide - 1)) * fit
      let core = joints[0].pivot
      let heading = Q(angle: near * now.angle.y, axis: up)
      func column(_ v: V) -> SIMD4<Float> {
        SIMD4(heading.act(size * heading.inverse.act(wave.act(v))), 0)
      }
      let c = column(core)
      result[0] = M(columns: (column(right), column(up), column(forward),
                              SIMD4(place - V(c.x, c.y, c.z), 1)))
      let bend = near * now.coil, open = now.gape
      pose(1, V(-0.55 * now.arch - 0.07 * open + 0.6 * dip, 0.42 * bend, 0), scale: V(1 + 0.6 * now.ribs, 1 + 0.6 * now.ribs, 1))
      pose(2, V(-0.32 * now.arch + 0.55 * now.nod - 0.16 * open, 0.36 * bend, 0))
      pose(3, V(-0.24 * now.arch + 0.46 * now.nod + 0.37 * open, 0.32 * bend, 0))
      let fill = 0.75 * now.throat + 0.25 * mid.throat
      pose(4, .zero, V(0, -0.055 * max(0, fill) + 0.05 * max(0, -fill), 0.02 * fill),
           scale: V(1 + 0.15 * fill, 1 + 0.10 * fill, 1 + 0.055 * fill))
      pose(5, V(-0.22 * now.lick - 0.10 * open, 0, 0), V(0, 0.02 * now.lick - 0.05 * open, 0))
      pose(6, .zero, V(0, 0.026 * now.vent, 0), scale: V(1 + 0.16 * now.vent, 1, 1 + 0.10 * now.vent))
      pose(7, .zero, V(0, 0.55 * max(0, now.squash) * 0.2, 0),
           scale: V(1 + 0.5 * now.squash + 0.05 * (mid.throat - now.throat), 1, 1 + 0.2 * now.squash))
      pose(8, V(0.24 * now.arch + 0.24 * mid.arch - 0.42 * dip, -0.34 * near * mid.coil - 0.12 * near * mid.lash, -0.5 * twist))
    }

    // Fainted actors fade upward at the end. Keep that part of the lift, and
    // the arcs of moves that carry the animal under or over the field, but
    // do not let a small fighter's hop pick up a whale.
    let soul = beat?.knockout == true && !acting ? 0.57 * smooth(hit, 33, 78) : 0
    var carried: Float = 0.30
    if acting, let b = beat {
      switch b.move {
      case .dive, .dig, .fly, .waterfall, .strength, .surf, .muddyWater: carried = 1
      default: break
      }
    }
    if stage.lift < 0 || cheer > 0 { carried = 1 }
    let grain = max(0.2, stage.scale)
    let ground = -(stage.lift - min(max(0, stage.lift), soul)) * (1 - carried) / grain
    func settle() {
      place.y = 0
      trunk()
      let bottom = joints.surface.low(result, 0...8)
      // Let the hide sink into the grass by a blade or two.
      let raise = ground + now.hover - 0.012 - bottom
      place.y += raise
      for i in 0...8 { result[i].columns.3.y += raise }
    }
    settle()

    if acting, let b = beat {
      // The jets leave from a socket inside the head. Dip or raise the nose
      // until that line runs out between the open lips.
      let press = 1 - stage.action.x
      var height: Float = 0, weight: Float = 0
      let until = 1 - smooth(b.age, 221, 263)
      switch b.move {
      case .hydroPump, .waterGun:
        height = (b.move == .waterGun ? 0.448 : 0.47) * press
        weight = max(smooth(b.age, 24, 56) * until, smooth(hit, 0, 2)) * (1 - smooth(hit, 13, 30))
      case .iceBeam:
        height = (b.side > 0 ? 0.73 : 0.58) * press
        weight = max(smooth(b.age, 22, 54) * until, smooth(hit, 0, 2)) * (1 - smooth(hit, 12, 29))
      case .waterPulse:
        height = 0.81 * press
        weight = smooth(b.age, 18, 48) * (1 - smooth(b.age, 72, 104)) * (1 - smooth(hit, 0, 9))
      default: break
      }
      if weight > 0 {
        for _ in 0..<4 {
          let lips = 0.5 * (at(2, V(0, 0.98, 2.42)) + at(3, V(0, 0.94, 2.41)))
          dip = min(0.26, max(-0.30, dip + 0.55 * weight * (lips.y - height) / 1.6))
          settle()
        }
      }
      if !b.ranged && !b.missed {
        // Several lunges carry a small fighter past the mark. This brow gets
        // there first, so hold the rest of the trunk back and stop on it.
        let axis = V2(0.8, -0.6) * b.side
        let level = Q(angle: -stage.yaw, axis: up)
        let ahead = level.act(forward)
        let brow = level.inverse.act(at(2, V(0, 1.12, 2.36)))
        let run = dot(stage.position, axis)
        let goal: Float = b.side > 0 ? 2.20 : 2.30
        let reach = brow.z * grain + run - goal
        let d = delay(b)
        let strike = pulse(hit, 0, max(3, d), d + 3, d + 15)
        let hold = max(0, reach) * (1 - smooth(hit, d + 6, 34))
        let move = (hold + min(0, reach) * strike) / grain
        place -= ahead * move
        for i in 0...8 { result[i].columns.3 -= SIMD4(ahead * move, 0) }
      }
    }

    // Stem, stock and flukes: a whip that starts at the hips.
    let roll = near * (now.angle.z - late.angle.z)
    pose(9, V(0.46 * mid.tail + 0.22 * (now.arch - mid.arch), -0.30 * near * mid.lash, 0.25 * roll))
    pose(10, V(0.48 * late.tail + 0.30 * (mid.tail - late.tail), -0.36 * near * late.lash, 0.35 * roll))
    let snap = late.tail - last.tail
    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      // The crescent cups against its own motion and opens on the glide.
      pose(11 + 2 * k, V(0.30 * last.tail - 0.55 * snap, -0.22 * near * last.lash, -0.42 * s * snap + 0.06 * s * last.lift))
      pose(12 + 2 * k, V(0.18 * last.tail - 0.75 * snap, 0, -0.62 * s * snap - 0.10 * s * last.tail))
    }

    let field = ground + 0.02
    for k in 0...1 {
      let s: Float = k == 0 ? 1 : -1
      let lead = s * near
      for pair in 0...1 {
        // The hind pair rows a third of a stroke after the fore pair.
        let i = 15 + 6 * k + 3 * pair
        let a = pair == 0 ? now : mid, b = pair == 0 ? mid : late, c = pair == 0 ? late : last
        let gain: Float = pair == 0 ? 1 : 0.86
        let rise = gain * (a.lift + lead * a.split)
        let blade = gain * (b.lift + lead * b.split)
        let tip = gain * (c.lift + lead * c.split)
        // On the low side of a roll the paddle folds up against the ground.
        func paddle(_ extra: Float) {
          pose(i, V(-0.30 * a.feather, s * 0.62 * a.sweep, s * (0.62 * rise + 0.6 * extra)))
          pose(i + 1, V(-0.34 * b.feather, s * 0.42 * b.sweep,
                        s * (0.34 * blade + 0.42 * b.curl + 0.55 * (blade - rise) + 0.5 * extra)))
          pose(i + 2, V(-0.18 * c.feather, s * 0.20 * c.sweep,
                        s * (0.22 * tip + 0.60 * c.curl + 0.60 * (tip - blade) + 0.25 * extra)))
        }
        paddle(0)
        var extra: Float = 0
        for _ in 0..<4 {
          let z = joints[i + 2].pivot.z
          let low = min(at(i + 2, V(s * 1.66, 0.80, z)).y, at(i + 1, V(s * 1.32, 0.79, z)).y)
          let gap = field - low
          if gap <= 0.001 { break }
          extra = min(1.3, extra + 1.05 * gap / fit)
          paddle(extra)
        }
      }
      let f = 27 + 2 * k
      let flick = mid.rudder - late.rudder
      pose(f, V(0.34 * mid.rudder, s * 0.10 * mid.rudder, s * (0.16 * mid.rudder + 0.15 * lead * mid.lash)))
      pose(f + 1, V(0.30 * late.rudder + 0.5 * flick, 0, s * 0.18 * late.rudder))
      let toe = at(f + 1, V(s * 0.84, 0.58, -1.94)).y
      if toe < field {
        pose(f, V(0.34 * mid.rudder + min(1.1, 1.7 * (field - toe)), s * 0.10 * mid.rudder, s * 0.16 * mid.rudder))
        pose(f + 1, V(0.30 * late.rudder + 0.5 * flick, 0, s * 0.18 * late.rudder))
      }
    }
    // Field applies this pitch about the grass. The pose already has it.
    let level = M(Q(angle: -stage.tilt, axis: right))
    for i in result.indices { result[i] = level * result[i] }
    return result
  }
}
