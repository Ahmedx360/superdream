import simd

// National and Emerald 171. A light with a fish behind it. On land it sits on
// its keel with both pectorals set down like oars and the tail held clear.
// Everything it means to do shows first in the rod: the two lamps hang from
// springy links that remember where the head was a few ticks ago.
// The skeleton is authored in skin171.mjs.
enum LanturnRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private enum J {
    static let hull = 0, belly = 1, head = 2, jaw = 3, loin = 4, stem = 5, wrist = 6
    static let sail = 7, fluke = 10, rod = 13, lure = 18, twig = 19, spark = 21
    // Offsets within a side: gill, arm, palm, tip.
    static func side(_ s: Float) -> Int { s > 0 ? 22 : 26 }
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  private struct Motion {
    let near: Float
    // World offsets run along the actor's own facing. Positive pitch and nod
    // put the nose down, positive arch lifts the tail, positive bend carries
    // it to the actor's left. `near` marks the flank toward the camera.
    var shift = V.zero
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var squash: Float = 0, swell: Float = 0
    var nod: Float = 0, turn: Float = 0, cock: Float = 0
    var gape: Float = 0.05, gill: Float = 0
    var bend: Float = 0, arch: Float = 0, flick: Float = 0, spread: Float = 0
    // Fins: raise, sweep back, feather, and the same raise split near/far.
    var flap: Float = 0, sweep: Float = 0, feather: Float = 0, paddle: Float = 0
    var prop: Float = 1
    // Rod: positive cast throws the lamp at the opponent, negative cocks it
    // over the back. Curl tightens the hoop. Limp hands it to gravity.
    var cast: Float = 0, sway: Float = 0, curl: Float = 0, limp: Float = 0
    var hum: Float = 0

    // Breathe. Dip the lamp twice like bait, stare at it, snap, miss, and
    // look around to see whether anybody noticed.
    mutating func idle(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 40 : 263)
      let t = whole - 520 * (whole / 520).rounded(.down)
      let sip = pulse(t, 14, 34, 40, 62) + 0.8 * pulse(t, 78, 98, 103, 124)
        + 0.85 * pulse(t, 352, 372, 378, 398) + 0.9 * pulse(t, 440, 460, 466, 490)
      let vent = pulse(t, 38, 52, 60, 84) + 0.8 * pulse(t, 101, 114, 121, 143)
        + 0.85 * pulse(t, 376, 389, 397, 420) + 0.9 * pulse(t, 464, 478, 487, 510)
      let gaze = pulse(t, 128, 152, 226, 233)
      let dip = pulse(t, 148, 158, 160, 171) + 0.85 * pulse(t, 178, 187, 189, 201)
      let coil = pulse(t, 206, 226, 230, 236)
      let snap = pulse(t, 231, 236, 238, 248)
      let bounce = arc(t, 236, 254)
      let guilty = pulse(t, 262, 278, 296, 308) - pulse(t, 304, 322, 338, 354)
      let shuffle = pulse(t, 398, 408, 411, 422), other = pulse(t, 415, 425, 428, 440)
      let swish = pulse(t, 4, 27, 32, 58) - 0.9 * pulse(t, 44, 72, 78, 108) + 0.55 * pulse(t, 96, 122, 128, 158)
        + 0.5 * pulse(t, 340, 362, 368, 392) - 0.7 * pulse(t, 428, 452, 458, 484) + 0.4 * pulse(t, 476, 496, 502, 519)
      let slap = pulse(t, 238, 246, 249, 262)
      swell += w * (0.055 * sip - 0.022 * vent)
      gill += w * (0.85 * vent - 0.15 * sip + 0.4 * snap)
      gape += w * (0.1 * sip + 0.12 * dip + 0.75 * pulse(t, 224, 232, 234, 238) + 0.18 * abs(guilty) * pulse(t, 262, 270, 280, 300))
      squash += w * (0.014 * vent + 0.055 * coil - 0.03 * bounce + 0.045 * pulse(t, 251, 256, 258, 270))
      nod += w * (-0.03 * sip - 0.17 * gaze + 0.05 * dip + 0.1 * coil - 0.2 * snap + 0.05 * abs(guilty))
      cock += w * near * (0.1 * gaze * (t < 175 ? smooth(t, 128, 170) : 1 - 2 * smooth(t, 175, 200)))
      turn += w * near * 0.27 * guilty
      yaw += w * near * (0.05 * guilty + 0.045 * (shuffle - other))
      roll += w * near * 0.036 * (shuffle - other)
      shift.y += w * 0.075 * bounce
      shift.z += w * (0.06 * bounce - 0.03 * coil)
      pitch += w * (-0.05 * bounce + 0.03 * coil)
      cast += w * (0.38 * dip - 0.1 * gaze - 0.14 * coil + 0.34 * snap)
      curl += w * (0.16 * gaze + 0.2 * dip)
      bend += w * near * (0.24 * swish + 0.2 * coil - 0.16 * snap)
      arch += w * (0.05 * sip + 0.11 * coil - 0.13 * slap)
      flick += w * (0.3 * coil - 0.4 * slap)
      paddle += w * 0.3 * (shuffle - other)
      sweep += w * (0.1 * swish - 0.18 * coil + 0.26 * bounce)
      spread += w * 0.3 * bounce
    }

    // Hold a loaded pose through a slow message without freezing.
    mutating func wait(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 0 : 57)
      let t = whole - 138 * (whole / 138).rounded(.down)
      let out = pulse(t, 5, 30, 35, 62), back = pulse(t, 60, 88, 94, 126)
      let gasp = pulse(t, 92, 104, 107, 121)
      bend += w * near * 0.13 * (out - back)
      sway += w * near * 0.12 * (back - out)
      gill += w * 0.6 * gasp
      swell += w * 0.02 * (out - gasp)
      paddle += w * 0.08 * (out - back)
    }

    // Out of the ball with every fin open and the rod streaming upward. The
    // keel lands first, the lamps last, and they nearly hit it in the face.
    mutating func arrive(_ t: Float, _ end: Float) {
      let open = pulse(t, -27, -13, -4, 4)
      let land = pulse(t, -4, 1, 3, end)
      shift.y += 0.33 * (1 - smooth(t, -18, -1))
      pitch += -0.24 * open + 0.06 * land
      arch += 0.3 * open - 0.16 * land
      squash += 0.15 * land - 0.05 * open
      prop -= open
      flap += 0.85 * open + 0.25 * land
      cast += -0.7 * open + 0.42 * land
      gape += 0.5 * open + 0.2 * land
      spread += 0.6 * open
      gill += 0.6 * land
    }

    // Tail wound to one side, rod laid back out of harm's way, then one kick
    // sends it sledding on the wet keel to butt with the brow.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let load = pulse(t, 20, 68, 84, 108) * hold
      let kick = pulse(t, 88, 101, 104, 119) * hold
      let back = pulse(t, 103, 119, 123, 142) * hold
      let slide = smooth(t, 94, 168)
      let sled = pulse(t, 98, 126, 300, 340) * hold
      let fire = smooth(b.contact ?? 0, 0, 5)
      let hit = pulse(h, 0, 2, 5, 13), hop = arc(h, 7, 26), flop = pulse(h, 23, 27, 29, 38)
      let stay = 1 - smooth(h, 7, 28)
      let approach = (0.42 * slide - 0.17 * load) * w
      let travel = approach + (0.83 - approach) * fire + 0.1 * hit
      shift.z += travel * stay - lane.z
      shift.x += near * (0.05 * load - 0.07 * hop) - lane.x * (b.missed ? 0 : 1)
      shift.y += 0.04 * sled + 0.2 * hop
      pitch += -0.11 * load + 0.09 * sled + 0.13 * hit - 0.2 * hop
      yaw += near * (0.2 * load - 0.1 * sled + 0.13 * hop)
      roll += near * (0.06 * load - 0.08 * hop)
      squash += 0.085 * load - 0.05 * sled + 0.07 * hit + 0.1 * flop
      nod += -0.06 * load + 0.2 * sled + 0.14 * hit - 0.16 * hop
      bend += near * (0.55 * load - 0.7 * kick + 0.5 * back)
      arch += 0.08 * load + 0.05 * sled + 0.27 * hit - 0.1 * flop
      spread += 0.5 * kick + 0.4 * back
      prop -= 0.85 * sled + hop
      flap += 0.1 * sled + 0.55 * hop + 0.2 * hit
      sweep += -0.32 * load + 0.72 * sled - 0.35 * hit
      cast += -0.24 * load - 0.6 * sled - 0.45 * hit + 0.3 * hop
      curl -= 0.2 * sled
      gape += 0.1 * load + 0.4 * hop
      gill += 0.6 * load + 0.3 * hop
    }

    // Spark. The stage already owns the dash, so ride it: live lamps are
    // carried out in front and pressed home before the brow arrives.
    mutating func jolt(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let charge = pulse(t, 8, 50, 112, 150) * hold
      let run = pulse(t, 96, 124, 300, 340) * hold
      let hit = pulse(h, 0, 5, 9, 20), after = pulse(h, 9, 15, 20, 34)
      let snap = sin((t + max(0, h)) * 0.92)
      yaw += stage.yaw
      pitch += 0.45 * stage.tilt - 0.08 * charge + 0.12 * hit
      shift.y += stage.lift
      squash += 0.07 * charge + 0.07 * hit
      nod += -0.06 * charge + 0.16 * run + 0.1 * hit
      cast += -0.5 * charge + 0.12 * run + 0.42 * hit - 0.3 * after
      curl += 0.25 * charge - 0.25 * hit
      hum += 0.6 * charge + 1.2 * hit
      bend += near * (0.3 * charge - 0.32 * run + 0.12 * snap * run)
      arch += 0.12 * charge + 0.24 * hit
      spread += 0.5 * charge + 0.5 * hit
      prop -= 0.8 * run + 0.6 * min(1, 3 * stage.lift)
      flap += 0.2 * charge + 0.45 * hit
      sweep += 0.6 * run - 0.3 * hit
      gape += 0.28 * hit + 0.08 * charge
      gill += 0.5 * charge
    }

    // The thunder moves. Brace on both oars, cock the rod like an angler,
    // feed it with three pulls that rise from the tail, then crack it.
    mutating func discharge(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 5))
      let call = b.move == .thunder
      let set = pulse(t, 6, 40, 300, 340) * hold
      let one = pulse(t, 88, 108, 114, 132) * hold, two = pulse(t, 134, 151, 156, 172) * hold
      let three = pulse(t, 172, 186, 300, 340) * hold
      let pull = 0.45 * one + 0.7 * two + three
      let crack = pulse(h, -1, 3, 6, 17), whip = pulse(h, 11, 17, 20, 31), sit = pulse(h, 6, 11, 14, 26)
      let time = t + max(0, h)
      let surge = sin(time * 0.31 - 0.9) * set
      yaw += 0.6 * stage.yaw + near * (0.09 * pull - 0.12 * crack)
      shift.y += 0.6 * stage.lift + 0.06 * arc(h, 0, 15)
      shift.z += -0.06 * set - 0.05 * pull + 0.17 * crack
      pitch += -0.06 * set - (call ? 0.1 : 0.05) * pull + 0.15 * crack - 0.05 * whip
      squash += 0.045 * set + 0.03 * pull + 0.012 * surge - 0.05 * crack + 0.08 * sit
      nod += -0.09 * set - (call ? 0.2 : 0.11) * pull + 0.3 * crack - 0.1 * whip
      cast += -0.66 * set - 0.55 * pull + 1.15 * crack - 0.4 * whip
      curl += 0.12 * set + 0.2 * pull - 0.6 * crack + 0.2 * whip
      hum += 0.5 * set + 0.9 * pull + 1.5 * crack + 0.4 * whip
      sway += near * 0.13 * surge
      arch += 0.12 * set + 0.13 * pull - 0.22 * crack + 0.08 * whip
      bend += near * (0.2 * one - 0.24 * two + 0.3 * three - 0.42 * crack + 0.12 * surge)
      flick += 0.35 * pull - 0.5 * crack
      spread += 0.4 * set + 0.5 * crack
      sweep += -0.24 * set + 0.3 * crack
      gape += 0.05 * set + 0.1 * pull + 0.52 * crack
      gill += 0.4 * set + 0.5 * pull + 0.5 * crack
      swell += 0.03 * pull - 0.03 * crack
    }

    // Confuse Ray and its kin. The body goes still and the lamp swings like
    // a watch, wider each time. The head follows it a moment too late.
    mutating func dazzle(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let still = pulse(t, 8, 40, 176, 212) * w
      let grow = 0.45 + 0.55 * smooth(t, 34, 120)
      let swing = sin((t - 24) * 0.115), late = sin((t - 24) * 0.115 - 0.75)
      let loom = pulse(t, 82, 106, 142, 178) * w
      let sound = b.move == .supersonic || b.move == .screech || b.move == .growl || b.move == .roar
      let cry = sound ? max(loom, b.force * w) : 0.3 * loom
      yaw += stage.yaw
      pitch += 0.4 * stage.tilt
      shift.y += 0.5 * stage.lift
      shift.z += 0.09 * loom
      nod += 0.1 * still - 0.08 * loom - 0.12 * cry
      turn += near * 0.13 * late * grow * still
      cock += near * 0.1 * late * grow * still
      sway += near * (sound ? 0.25 : 0.62) * swing * grow * still
      cast += 0.16 * still + 0.2 * loom + 0.1 * abs(late) * still
      curl += 0.12 * still - 0.2 * loom
      hum += (sound ? 0.9 : 0.35) * loom + 0.6 * cry
      bend -= near * 0.2 * late * grow * still
      arch += 0.1 * still
      spread += 0.35 * loom
      squash += 0.035 * still
      sweep -= 0.12 * still + 0.15 * loom
      gape += 0.06 * still + 0.66 * cry
      gill += 0.4 * loom + 0.4 * cry
      swell += 0.03 * still - 0.03 * cry
    }

    // Water leaves from the pouch. Fill, clamp the gills, tip the rod out of
    // the stream and let the recoil shove the keel back.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let force: Float = b.move == .hydroPump || b.move == .hyperBeam || b.move == .hydroCannon ? 1 : 0.76
      let start: Float = b.move == .waterPulse ? 52 : 60
      let hold = w * (1 - smooth(h, 0, 7))
      let sip = pulse(t, 5, 17, 20, 31) * hold
      let fill = pulse(t, 15, start - 15, start - 11, start + 1) * hold
      let push = (smooth(t, start - 11, start + 4) * hold + smooth(h, 0, 7)) * (1 - smooth(h, 11, 24))
      let burst = pulse(t, start - 2, start + 3, start + 5, start + 18) * hold
      let time = t + max(0, h)
      let beat = (0.6 * sin((time - start) * 0.41) + 0.4 * sin((time - start) * 0.67)) * push
      let relief = arc(h, 13, 29), cough = pulse(h, 20, 25, 26, 35)
      yaw += stage.yaw * (1 - push) + near * 0.11 * fill
      shift.z += 0.05 * sip - 0.09 * fill - (0.18 + 0.09 * force) * push - 0.02 * beat - 0.03 * burst
      pitch += 0.05 * sip - 0.1 * fill + 0.03 * push - 0.01 * beat - 0.06 * relief
      nod += 0.08 * sip - 0.2 * fill + 0.14 * push + 0.016 * beat - 0.1 * relief + 0.1 * cough
      gape += 0.1 * sip + 0.22 * fill + (0.5 + 0.16 * force) * push + 0.03 * beat + 0.34 * cough
      swell += 0.15 * force * fill - 0.06 * push + 0.018 * beat
      gill += -0.2 * fill + 0.85 * push + 0.22 * beat + 0.5 * cough
      squash += 0.05 * sip - 0.02 * fill + 0.055 * push + 0.017 * beat
      cast += 0.12 * sip - 0.3 * fill - 0.62 * push - 0.07 * beat + 0.35 * relief
      curl += 0.12 * fill - 0.15 * push
      hum += 0.45 * push
      bend += near * (0.24 * fill + 0.07 * beat)
      arch += 0.12 * fill - 0.06 * push + 0.024 * beat + 0.13 * relief
      spread += 0.5 * push
      flick += 0.2 * fill - 0.25 * push
      sweep += 0.12 * fill - 0.42 * push
      paddle += 0.05 * beat
    }

    // In its element. A wave runs from the shoulders out through the fluke,
    // the pectorals bank like wings and the rod trails over the back.
    mutating func swim(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let dip = pulse(t, 3, 23, 27, 46) * hold
      let ride = smooth(t, 24, 62) * hold
      let send = pulse(h, 0, 4, 7, 17), hop = arc(h, 12, 28), land = pulse(h, 25, 29, 30, 38)
      let stroke = sin((t - 24) * 0.165) * ride, late = sin((t - 24) * 0.165 - 1.1) * ride
      yaw += stage.yaw - near * 0.07 * late
      pitch += 0.8 * stage.tilt * ride + 0.1 * dip + 0.09 * send - 0.12 * hop
      roll += 0.6 * stage.action.z - near * 0.1 * late
      shift.y += stage.lift + 0.12 * ride * smooth(t, 30, 74) + 0.1 * hop
      shift.z -= 0.14 * ride
      squash += 0.1 * dip - 0.04 * ride + 0.1 * land
      nod += 0.12 * dip - 0.1 * ride + 0.16 * send
      turn += near * 0.09 * late
      bend += near * (0.4 * stroke + 0.3 * send)
      arch += -0.12 * ride + 0.2 * send + 0.06 * land
      flick += 0.2 * late
      spread += 0.45 * ride + 0.4 * send
      prop -= ride + hop
      flap += 0.28 * ride + 0.22 * late + 0.4 * send
      sweep += 0.36 * ride - 0.55 * send - 0.3 * dip
      paddle += 0.3 * stroke
      feather += 0.25 * stroke
      cast += -0.4 * ride + 0.75 * send - 0.25 * hop
      sway -= near * 0.2 * stroke
      gape += 0.13 * dip + 0.1 * ride + 0.46 * send
      gill += 0.4 * ride + 0.4 * send
      if !b.ranged { shift.z -= 0.36 * lane.z }
    }

    // Weather. Hold the lamp up as a beacon, sweep the sky once each way and
    // call until something up there answers.
    mutating func beacon(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 12))
      let rise = pulse(t, 8, 42, 142, 182) * hold
      let left = pulse(t, 38, 58, 63, 84) * hold, other = pulse(t, 72, 92, 97, 116) * hold
      let call = pulse(t, 104, 122, 140, 166) * hold
      let hit = pulse(h, 0, 4, 7, 20)
      yaw += stage.yaw + near * 0.12 * (left - other)
      shift.y += 0.5 * stage.lift * call
      pitch -= 0.13 * rise + 0.09 * call - 0.08 * hit
      nod -= 0.16 * rise + 0.13 * call - 0.18 * hit
      roll += near * 0.05 * (left - other)
      cast += -0.3 * rise - 0.1 * call + 0.5 * hit
      curl -= 0.45 * rise + 0.15 * call
      sway += near * 0.42 * (left - other)
      hum += 0.3 * rise + 0.9 * call + 0.6 * hit
      bend += near * 0.24 * (other - left)
      arch += 0.1 * rise + 0.14 * call
      flick += 0.3 * call
      spread += 0.3 * rise + 0.4 * call
      sweep += -0.1 * rise + 0.25 * call
      gape += 0.07 * rise + 0.6 * call + 0.25 * hit
      gill += 0.6 * call
      swell += 0.05 * rise - 0.04 * call
      squash += 0.03 * rise
    }

    // Rest, Yawn, Amnesia. The lamp sinks until it lies on the snout.
    mutating func doze(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let draw = pulse(t, 8, 48, 72, 96) * w, blow = pulse(t, 76, 94, 102, 130) * w
      let sleep = (b.move == .rest ? pulse(t, 100, 140, 172, 206) : 0.55 * pulse(t, 112, 146, 160, 196)) * w
      let snore = pulse(t, 141, 156, 159, 175) * sleep
      yaw += stage.yaw
      pitch += -0.08 * draw + 0.03 * blow
      nod += -0.2 * draw + 0.1 * blow + 0.17 * sleep - 0.05 * snore
      gape += 0.9 * draw + 0.25 * blow + 0.06 * sleep + 0.14 * snore
      swell += 0.11 * draw - 0.04 * blow + 0.05 * snore
      gill += 0.85 * blow + 0.5 * snore
      squash += -0.035 * draw + 0.05 * blow + 0.09 * sleep - 0.02 * snore
      roll += near * 0.05 * sleep
      arch += 0.14 * draw - 0.12 * sleep
      bend += near * (0.15 * draw + 0.42 * sleep)
      flap += 0.3 * draw
      prop -= 0.5 * draw
      sweep += -0.2 * draw + 0.3 * sleep
      cast += -0.45 * draw + 0.2 * blow + 0.22 * sleep
      curl += 0.3 * draw + 0.15 * sleep
      limp += 0.55 * sleep
    }

    // Protect and the hardening moves: chin down, fins shut along the keel,
    // tail wrapped to the near side, lamps tucked against the brow.
    mutating func shield(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let shut = max(pulse(t, 14, 38, 148, 192), b.force * 0.9) * w, brace = pulse(t, 60, 72, 78, 96) * w
      yaw += stage.yaw - near * 0.1 * shut
      squash += 0.1 * shut + 0.03 * brace
      nod += 0.17 * shut
      sweep += 0.6 * shut
      arch -= 0.05 * shut
      bend += near * (0.6 * shut + 0.06 * brace)
      cast += -0.18 * shut
      curl += 0.75 * shut
      hum += 0.5 * brace + 0.3 * shut
      gape -= 0.04 * shut
      gill -= 0.2 * shut
      swell += 0.04 * shut
    }

    // Belly drum of a fish out of water, tail and brow in turns.
    mutating func thrash(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      yaw += stage.yaw
      for (i, at) in [Float(34), 66, 98, 130].enumerated() {
        let f = t - at, foot: Float = i % 2 == 0 ? 1 : -1, power = (0.6 + 0.13 * Float(i)) * hold
        let raise = pulse(f, -20, -7, -4, 0) * power, slap = pulse(f, -3, 1, 3, 14) * power
        arch += 0.34 * raise - 0.18 * slap
        flick += 0.6 * raise - 0.7 * slap
        bend += near * foot * (0.42 * raise - 0.3 * slap)
        roll += near * foot * (0.12 * raise - 0.16 * slap)
        yaw += near * foot * 0.13 * slap
        shift.y += 0.17 * power * arc(f, 0, 15)
        squash += 0.03 * raise + 0.11 * slap
        nod += 0.08 * raise - 0.17 * slap
        gape += 0.12 * raise + 0.4 * slap
        cast += -0.2 * raise + 0.38 * slap
        prop -= 0.6 * slap
        flap += 0.6 * slap
        paddle += 0.4 * foot * slap
      }
      let hit = pulse(h, 0, 3, 6, 16), hop = arc(h, 8, 26)
      shift.y += 0.8 * stage.lift + 0.12 * hop
      bend -= near * 0.6 * hit
      arch += 0.2 * hit
      pitch += 0.12 * hit - 0.12 * hop
      cast += 0.5 * hit - 0.3 * hop
      gape += 0.4 * hit
      squash += 0.07 * hit
      if !b.ranged { shift.z -= 0.3 * lane.z }
    }

    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let draw = pulse(t, 5, 33, 41, 63) * hold
      let show = max(b.force, pulse(t, 38, 71, 112, 168)) * hold
      let hit = pulse(h, 0, 4, 7, 17), power = min(1, show + hit), back = arc(h, 10, 28)
      yaw += stage.yaw
      pitch += 0.45 * stage.tilt
      roll += 0.6 * stage.action.z
      squash += 0.4 * max(0, stage.action.x) * w + 0.05 * draw
      shift.y += 0.8 * stage.lift
      nod += 0.12 * draw - 0.14 * show + 0.2 * hit
      cast += -0.42 * draw - 0.2 * show + 0.75 * hit - 0.25 * back
      curl += 0.25 * draw - 0.25 * hit
      hum += 0.6 * show + 0.6 * hit
      bend += near * (0.3 * draw - 0.3 * hit)
      arch += 0.1 * draw + 0.14 * power
      spread += 0.4 * power
      flick += 0.25 * draw - 0.3 * hit
      prop -= 0.8 * min(1, 3 * stage.lift)
      flap += 0.35 * back
      sweep += -0.2 * draw + 0.25 * power
      gape += 0.1 * draw + 0.4 * power
      gill += 0.4 * draw + 0.5 * power
      swell += 0.05 * draw - 0.02 * power
      if !b.ranged { shift.z -= 0.36 * lane.z }
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      yaw += stage.yaw
      if b.missed {
        // Roll the round hull aside on one oar and rock back upright.
        let slip = arc(t, 48, 95), stare = pulse(t, 74, 91, 104, 138), sit = pulse(t, 91, 96, 98, 112)
        roll += near * 0.25 * slip
        shift.y += 0.8 * stage.lift
        bend -= near * 0.4 * slip
        paddle -= 0.6 * slip
        prop -= 0.8 * slip
        flap += 0.3 * slip
        sway += near * 0.3 * slip
        turn -= near * 0.2 * stare
        gape += 0.18 * stare
        squash += 0.08 * sit
        arch += 0.12 * slip
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 6))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let shock = max(min(1, 3.4 * stage.flash), 0.55) * smooth(h, 0, 2) * (1 - smooth(h, 9, 23))
      let tossed = min(1, stage.lift * 3.6) * smooth(h, 0, 5) * (1 - smooth(h, 26, 36))
      let wobble = pulse(h, 5, 9, 10, 15) - 0.6 * pulse(h, 12, 16, 17, 23) + 0.3 * pulse(h, 20, 24, 25, 31)
      let flop = pulse(h, 25, 30, 31, 38)
      let tremble = sin((t + max(0, h)) * 0.53) * strain
      shift.y += 0.85 * stage.lift
      pitch += 0.03 * brace + 0.5 * stage.tilt - 0.13 * shock + 0.06 * flop
      yaw += near * 0.12 * shock
      roll += 0.5 * stage.action.z + near * (0.1 * shock - 0.05 * wobble + 0.025 * tremble)
      squash += 0.06 * brace + 0.05 * strain + 0.06 * shock + 0.045 * wobble + 0.1 * flop
      swell += 0.05 * wobble - 0.05 * shock
      nod += 0.12 * brace - 0.27 * shock + 0.14 * wobble + 0.08 * strain
      cock += near * (0.11 * shock - 0.08 * wobble)
      gape += 0.1 * strain + 0.6 * shock + 0.2 * tossed
      gill += 0.7 * shock + 0.4 * strain
      bend += near * (0.2 * brace - 0.36 * shock + 0.25 * wobble)
      arch += 0.03 * brace + 0.26 * shock - 0.12 * wobble + 0.12 * tossed
      spread += 0.5 * shock
      prop -= 0.9 * max(shock, tossed)
      flap += 0.7 * shock - 0.2 * wobble + 0.35 * tossed
      sweep += 0.34 * brace - 0.3 * shock
      cast += -0.4 * brace - 0.35 * shock + 0.5 * wobble + 0.2 * flop
      curl += 0.5 * brace - 0.2 * shock
      sway += near * (0.4 * shock - 0.5 * wobble)
      hum += 0.5 * strain
      if b.knockout {
        // Over it goes. The tail beats twice, the second time for show, and
        // the lamp is the last thing to come to rest.
        let fall = smooth(h, 9, 28), keep = 1 - fall
        let beat = pulse(h, 25, 29, 30, 35) + 0.5 * pulse(h, 37, 42, 43, 50)
        let last = pulse(h, 31, 38, 42, 56)
        shift.y -= 0.85 * stage.lift * smooth(h, 16, 27) * (1 - smooth(h, 33, 45))
        pitch *= keep
        roll = roll * keep - near * (1.24 + 0.1 * pulse(h, 23, 28, 29, 38)) * fall
        yaw += near * 0.28 * fall
        nod = nod * keep - 0.05 * fall
        cock *= keep
        turn *= keep
        squash = squash * keep + 0.05 * pulse(h, 23, 27, 28, 36)
        swell *= keep
        arch = arch * keep - 0.2 * fall + 0.12 * beat
        bend = bend * keep - near * (0.1 - 0.4 * beat) * fall
        flick *= keep
        spread *= keep
        prop *= keep
        flap = flap * keep + (0.12 + 0.2 * beat) * fall
        sweep = sweep * keep + 0.5 * fall
        paddle *= keep
        cast *= keep
        curl *= keep
        sway *= keep
        hum = hum * keep + 0.5 * last * fall
        gape = gape * keep + (0.2 + 0.28 * last) * fall
        gill = gill * keep + 0.7 * last
        limp += fall
      }
    }

    // Leap, crack the rod at the top, belly flop, then hold the lamp high
    // and look from it to you.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let crouch = pulse(t, 0, 9, 11, 16), leap = arc(t, 13, 39), flop = pulse(t, 36, 40, 43, 54)
      let left = pulse(t, 46, 53, 55, 62), other = pulse(t, 57, 64, 66, 74)
      let proud = pulse(t, 42, 56, 68, 84), crack = pulse(t, 21, 27, 29, 38)
      shift.y += (staged ? 0.2 : 0.47) * leap
      pitch += 0.05 * crouch - 0.22 * leap
      yaw += near * (staged ? 0.1 : 0.3) * proud
      roll += near * (0.12 * leap + 0.05 * (left - other))
      squash += 0.12 * crouch - 0.05 * leap + 0.15 * flop
      nod += 0.1 * crouch - 0.14 * leap - 0.15 * proud
      cast += -0.55 * crouch - 0.4 * leap + 0.7 * crack + 0.2 * flop - 0.25 * proud
      curl += 0.2 * crouch - 0.35 * proud
      sway += near * 0.34 * (left - other)
      hum += 0.5 * crack + 0.5 * proud
      bend += near * (0.4 * (left - other) + 0.25 * leap)
      arch += 0.06 * crouch + 0.22 * leap - 0.08 * flop + 0.1 * proud
      flick += 0.4 * leap - 0.4 * flop
      spread += 0.5 * leap
      prop -= 1.2 * leap
      flap += 0.85 * leap + 0.2 * flop
      paddle += 0.35 * (left - other)
      gape += 0.45 * leap + 0.4 * proud
      gill += 0.4 * flop
      swell += 0.04 * proud
    }
  }

  // Skinned contact points on the center and the left: position on the 1/768
  // grid, then joint, weight. The right side mirrors X and moves the side
  // joints by four.
  private static let trunk: [[Float]] = [
    [97, 600, -520, 5, 0.55, 6, 0.45], [-4, 748, -522, 5, 0.54, 6, 0.46], [91, 700, -481, 5, 0.79, 6, 0.21],
    [21, 288, -135, 4, 1], [128, 340, -145, 4, 1], [1, 235, -27, 4, 0.91, 1, 0.06, 0, 0.03],
    [209, 388, -94, 4, 1], [103, 266, -32, 4, 0.92, 1, 0.05, 0, 0.03], [200, 303, 20, 4, 0.73, 1, 0.21, 0, 0.06],
    [2, 209, 83, 1, 0.47, 4, 0.42, 0, 0.11], [114, 242, 81, 1, 0.47, 4, 0.43, 0, 0.10],
    [280, 420, 17, 4, 0.74, 0, 0.16, 1, 0.10], [263, 641, -35, 4, 0.93, 0, 0.07],
    [212, 295, 133, 1, 0.65, 4, 0.19, 0, 0.16], [1, 218, 192, 1, 0.80, 0, 0.18, 4, 0.02],
    [1, 1007, 28, 4, 0.69, 0, 0.31], [285, 377, 130, 1, 0.45, 0, 0.35, 4, 0.20],
    [122, 249, 191, 1, 0.80, 0, 0.18, 4, 0.02], [312, 507, 73, 0, 0.49, 4, 0.47, 1, 0.04],
    [134, 943, 28, 4, 0.69, 0, 0.31], [0, 699, 918, 2, 1], [215, 851, 26, 4, 0.70, 0, 0.30],
    [-8, 803, 896, 2, 1], [1, 1052, 135, 0, 0.82, 4, 0.18], [218, 314, 245, 1, 0.77, 0, 0.23],
    [295, 651, 73, 0, 0.53, 4, 0.47], [328, 477, 185, 0, 0.81, 1, 0.16, 4, 0.03],
    [121, 1003, 134, 0, 0.81, 4, 0.19], [0, 901, 826, 2, 1], [32, 605, 873, 3, 1],
    [291, 390, 243, 1, 0.51, 0, 0.49], [0, 1087, 243, 0, 1], [0, 253, 297, 1, 0.82, 0, 0.18],
    [120, 280, 297, 1, 0.82, 0, 0.18], [210, 918, 129, 0, 0.79, 4, 0.21], [0, 972, 742, 2, 1],
    [125, 1039, 242, 0, 1], [62, 1084, 338, 0, 1], [280, 766, 128, 0, 0.79, 4, 0.21], [95, 842, 803, 2, 1],
    [116, 647, 826, 2, 1], [15, 1074, 545, 2, 0.55, 13, 0.23, 0, 0.22], [320, 618, 185, 0, 0.97, 4, 0.03],
    [88, 982, 671, 2, 1], [216, 949, 240, 0, 1], [344, 523, 328, 0, 0.90, 23, 0.06, 1, 0.04],
    [88, 1056, 466, 0, 0.64, 2, 0.36], [338, 499, 431, 0, 0.70, 2, 0.20, 1, 0.07, 23, 0.02],
    [151, 888, 709, 2, 1], [154, 1021, 381, 0, 0.95, 2, 0.05], [148, 989, 553, 2, 0.75, 0, 0.25],
    [276, 819, 241, 0, 1], [183, 664, 739, 2, 1], [187, 780, 705, 2, 1], [320, 658, 297, 0, 1],
    [196, 903, 607, 2, 0.93, 0, 0.07], [235, 924, 381, 0, 0.95, 2, 0.05], [223, 909, 504, 2, 0.53, 0, 0.47],
    [234, 687, 644, 2, 1], [234, 798, 606, 2, 0.93, 0, 0.07], [282, 789, 381, 0, 0.91, 2, 0.05, 22, 0.04],
  ]
  private static let fins: [[Float]] = [
    [747, 527, 381, 25, 1], [717, 489, 440, 25, 1], [717, 531, 312, 25, 1], [694, 453, 355, 25, 1],
    [664, 485, 278, 25, 0.75, 24, 0.25], [664, 425, 431, 25, 0.75, 24, 0.25],
    [623, 417, 345, 24, 0.85, 25, 0.15], [594, 456, 269, 24, 1],
  ]
  private static let tail: [[Float]] = [
    [-3, 1301, -1082, 9, 1], [-2, 1251, -969, 9, 1], [-1, 0, -1084, 12, 1], [4, 50, -982, 12, 1],
    [46, 137, -896, 12, 0.83, 11, 0.17], [3, 736, -539, 6, 0.57, 5, 0.43], [76, 256, -896, 11, 1],
    [3, 555, -531, 6, 0.52, 5, 0.48], [87, 651, -555, 6, 0.67, 5, 0.33], [17, 371, -1091, 10, 0.62, 11, 0.38],
    [-2, 652, -1146, 6, 1], [61, 402, -977, 10, 0.89, 11, 0.11],
  ]
  private static let lamps: [[Float]] = [
    [-8, 877, 1113, 18, 1], [-3, 1105, 988, 18, 0.84, 17, 0.16], [98, 900, 1059, 18, 1], [59, 978, 1138, 18, 1],
    [16, 856, 991, 18, 1], [114, 1014, 1013, 18, 1], [61, 945, 927, 18, 1], [2, 1314, 443, 21, 0.53, 20, 0.47],
    [0, 1327, 257, 21, 1], [0, 1241, 284, 21, 1], [0, 1380, 329, 21, 1], [68, 1329, 310, 21, 1],
    [40, 1248, 364, 21, 1],
  ]

  private static func delta(_ q: Q, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot) + shift, 1)
    return m
  }

  private static func stretch(_ size: V, _ pivot: V, _ shift: V = .zero) -> M {
    M(columns: (SIMD4(size.x, 0, 0, 0), SIMD4(0, size.y, 0, 0), SIMD4(0, 0, size.z, 0),
      SIMD4(pivot - size * pivot + shift, 1)))
  }

  // Lowest skinned point of a group once the hull has been turned.
  private static func depth(_ points: [[Float]], _ r: [M], _ turn: Q, _ keel: V, only side: Float = 0) -> Float {
    var low = Float.infinity
    for c in points {
      for s: Float in c[0] < 3 ? [1] : [1, -1] where side == 0 || s == side {
        let v = SIMD4(V(c[0] * s, c[1], c[2]) / 768, 1)
        var at = V.zero
        for k in stride(from: 3, to: c.count, by: 2) {
          let p = r[Int(c[k]) + (s < 0 && c[k] > 21 ? 4 : 0)] * v
          at += V(p.x, p.y, p.z) * c[k + 1]
        }
        low = min(low, turn.act(at - keel).y)
      }
    }
    return low
  }

  // trail[0] is now and every later sample is 3.4 ticks older. Long parts
  // read their own past, so a turn travels out along them and arrives late.
  private static func skin(_ joints: [RescueJoint], _ trail: [Motion], _ facing: Float, _ tilt: Float,
                           _ tick: Float) -> [M] {
    let m = trail[0], p = joints.map(\.pivot)
    func at(_ i: Int) -> Motion { trail[min(i, trail.count - 1)] }
    var r = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let keel = V(0, p[0].y, p[0].z)
    let turn = Q(angle: m.yaw - facing, axis: up) * Q(angle: m.pitch, axis: right) * Q(angle: m.roll, axis: forward)
    let down = 1 - smooth(abs(m.roll), 0.45, 0.95)  // still upright

    r[J.belly] = stretch(V(1 + 0.9 * m.swell + 0.5 * m.squash, 1 + 0.9 * m.swell, 1 + 0.45 * m.swell), p[J.belly],
      V(0, -0.05 * m.swell, 0.03 * m.swell))
    let look = Q(angle: soft(m.turn, 0.36), axis: up) * Q(angle: soft(m.nod, 0.36), axis: right)
      * Q(angle: soft(m.cock, 0.26), axis: forward)
    r[J.head] = delta(look, p[J.head])
    let mouth = 0.88 * soft(max(0, m.gape), 1.1)
    r[J.jaw] = r[J.head] * delta(Q(angle: mouth, axis: right), p[J.jaw], V(0, -0.004, -0.012) * m.gape)

    // The tail rides high enough to keep the fluke off the ground.
    func trunkTail(_ extra: Float) {
      var parent = r[J.hull]
      let share: [(Int, Float, Float, Float)] = [(J.loin, 0.24, 0.24, 0.10), (J.stem, 0.36, 0.34, 0.15), (J.wrist, 0.48, 0.42, 0.17)]
      for (i, (joint, side, rise, rest)) in share.enumerated() {
        let old = at(i), older = at(i + 1)
        let sway = soft(old.bend * side * 1.3 + 0.36 * (older.yaw - old.yaw), 0.5)
        let lift = rest * down + (old.arch + extra) * rise + 0.2 * (old.pitch - older.pitch)
          + 0.2 * (older.shift.y - old.shift.y)
        parent = parent * delta(Q(angle: sway, axis: up) * Q(angle: soft(lift, 0.62), axis: right), p[joint])
        r[joint] = parent
      }
      for (base, s) in [(J.sail, Float(1)), (J.fluke, Float(-1))] {
        var part = r[J.wrist]
        for k in 0..<3 {
          let old = at(3 + k), older = at(min(7, 4 + k)), g: Float = 0.12 + 0.07 * Float(k)
          let sway = soft(1.1 * g * (old.bend - 0.5 * m.bend) * 1.6 + 0.3 * (older.yaw - old.yaw), 0.42)
          let lift = g * old.flick + 0.5 * g * (old.arch - m.arch) + s * 0.16 * m.spread * (k == 0 ? 1 : 0.35)
            + 0.13 * (older.shift.y - old.shift.y)
          part = part * delta(Q(angle: sway, axis: up) * Q(angle: soft(lift, 0.5), axis: right), p[base + k])
          r[base + k] = part
        }
      }
    }
    trunkTail(0)
    // Volume moves sideways as the hull presses down.
    let high = 1 - min(0.25, max(-0.12, m.squash)), wide = 1 / sqrt(high)
    let size = V(wide, high, wide)
    var base = depth(trunk, r, turn, keel)
    var extra: Float = 0
    for _ in 0..<3 {
      let gap = depth(tail, r, turn, keel) - base - 0.018
      if gap >= 0 { break }
      extra -= gap * 1.25
      trunkTail(extra)
    }

    for s: Float in [1, -1] {
      let first = J.side(s), lead = s * m.near, late = at(1)
      r[first] = stretch(V(repeating: 1), p[first], V(s * 0.034, 0.002, 0.016) * soft(m.gill, 1.2))
      let own = m.paddle * lead
      let raise = m.flap + 0.7 * own - 0.16, stroke = m.sweep + 0.6 * own
      let hang = soft(late.flap - m.flap + 0.7 * (m.shift.y - late.shift.y) + 0.6 * (late.paddle - m.paddle) * lead, 0.5)
      let drag = soft(late.sweep - m.sweep + 0.4 * (m.shift.z - late.shift.z), 0.4)
      // A fin caught beneath a fallen hull folds under the belly and lies flat.
      let under = smooth(-s * m.roll, 0.42, 1.05)
      var fold: Float = 1.9
      func set(_ lift: Float) {
        let a = soft(lift, 1.15), open = 1 - under
        r[first + 1] = delta(Q(angle: s * (0.66 * a * open - fold * under), axis: forward) * Q(angle: s * (soft(0.8 * stroke, 0.85) * open + 5.2 * open * under), axis: up)
          * Q(angle: 0.3 * m.feather * s, axis: right), p[first + 1])
        r[first + 2] = r[first + 1] * delta(Q(angle: s * (0.32 * a + 0.6 * hang) * open, axis: forward)
          * Q(angle: s * (0.2 * stroke + 0.7 * drag), axis: up), p[first + 2])
        r[first + 3] = r[first + 2] * delta(Q(angle: s * (0.22 * a + 0.9 * hang) * open, axis: forward)
          * Q(angle: s * 0.8 * drag, axis: up), p[first + 3])
      }
      // Find the angle that sets this blade on the floor. The free stroke
      // may only go above it, and `prop` leans the weight onto it.
      var low: Float = -1.35, top: Float = 1.2
      for _ in 0..<7 {
        let mid = 0.5 * (low + top)
        set(mid)
        if depth(fins, r, turn, keel, only: s) > base { top = mid } else { low = mid }
      }
      let floor = max(top, -1.2), lean = min(1, max(0, m.prop)) * down * max(0, 1 - 2.2 * abs(own))
      let free = max(floor, raise + (floor - raise) * lean)
      set(free)
      if under > 0 {
        var small: Float = 1.2, large: Float = 2.6
        for _ in 0..<7 {
          fold = 0.5 * (small + large)
          set(free)
          if depth(fins, r, turn, keel, only: s) > base { large = fold } else { small = fold }
        }
        fold = large
        set(free)
        base += (min(base, depth(fins, r, turn, keel, only: s)) - base)
      }
    }

    rod(&r, p, trail, tick)
    // The lamps are glass. They keep their shape when the body squashes.
    for i in [J.lure, J.spark] {
      let at = r[i] * SIMD4(p[i], 1), neck = V(at.x, at.y, at.z)
      r[i] = delta(turn.inverse, neck) * stretch(1 / size, neck) * delta(turn, neck) * r[i]
    }
    // Links that would sink into the ground rest on it instead.
    if m.limp > 0.01 || m.nod + m.pitch > 0.4 {
      for _ in 0..<2 {
        let gap = depth(lamps, r, turn, keel) - base
        if gap >= 0 { break }
        let side = turn.inverse.act(up), k = -gap * 0.55
        for (i, share) in [(J.rod + 1, Float(0.25)), (J.rod + 2, 0.5), (J.rod + 3, 0.75), (J.rod + 4, 0.9), (J.lure, 1),
                           (J.twig, 0.4), (J.twig + 1, 0.8), (J.spark, 1)] {
          r[i].columns.3 += SIMD4(side * (k * share), 0)
        }
      }
    }

    let undo = Q(angle: -tilt, axis: right)
    // Yaw and rock about the keel. Its X and Z are the planted mark.
    let center = m.shift + V(keel.x, -base * high, keel.z)
    func column(_ v: V) -> SIMD4<Float> { SIMD4(undo.act(size * turn.act(v)), 0) }
    let origin = undo.act(center - size * turn.act(keel))
    let hull = M(columns: (column(right), column(up), column(forward), SIMD4(origin, 1)))
    return r.map { hull * $0 }
  }

  // Whippy links. The base obeys, the tip still believes the old heading.
  private static func rod(_ r: inout [M], _ p: [V], _ trail: [Motion], _ tick: Float) {
    let m = trail[0]
    func at(_ i: Int) -> Motion { trail[min(i, trail.count - 1)] }
    func lag(_ i: Int) -> V {
      let a = at(i), b = at(i + 1)
      let dip = soft((b.pitch + b.nod) - (a.pitch + a.nod), 0.3) + soft(1.15 * (a.shift.y - b.shift.y) - 0.9 * (a.shift.z - b.shift.z), 0.3)
      let yaw = soft((b.yaw + b.turn) - (a.yaw + a.turn), 0.3)
      let roll = soft((b.roll + b.cock) - (a.roll + a.cock) + 0.5 * (b.sway - a.sway), 0.3)
      return V(dip, yaw, roll)
    }
    func shiver(_ k: Int) -> Float { 0.035 * m.hum * sin(tick * 1.31 - 1.25 * Float(k)) * min(1, 0.3 * Float(k)) }
    // Gravity in head space, for a rod with nobody holding it.
    let fall = -m.roll * m.limp
    var parent = r[J.head]
    for k in 0..<5 {
      let old = at(k / 2), l = lag(k / 2 + (k > 2 ? 1 : 0)), t = Float(k)
      let bend = 0.24 * old.cast * (k == 0 ? 0.9 : 1.05) + 0.16 * old.curl * (k > 0 ? 1 : 0) + (0.35 + 0.16 * t) * l.x
        + 0.13 * m.limp * (k > 1 ? 1 : 0)
      let q = Q(angle: soft(0.22 * old.sway + (0.3 + 0.14 * t) * l.z + 0.2 * fall + shiver(k), 0.5), axis: forward)
        * Q(angle: soft((0.3 + 0.14 * t) * l.y, 0.4), axis: up) * Q(angle: soft(bend + shiver(k + 2), 0.55), axis: right)
      parent = parent * delta(q, p[J.rod + k])
      r[J.rod + k] = parent
    }
    // The heavy lamp hangs from its neck and evens out part of the swing.
    let l = lag(3), old = at(2)
    let level = -0.34 * (m.cast + 0.5 * m.curl) - 0.4 * (m.pitch + m.nod)
    r[J.lure] = parent * delta(Q(angle: soft(-0.36 * old.sway + 1.1 * l.z, 0.5), axis: forward)
      * Q(angle: soft(level + 1.2 * l.x, 0.6), axis: right), p[J.lure])
    // The small one answers the main hoop, always a beat behind it.
    parent = r[J.rod + 1]
    for k in 0..<3 {
      let i = k + 1, l = lag(i), a = at(i), b = at(min(7, i + 2))
      let q = Q(angle: soft(0.16 * a.sway + 0.9 * l.z + 0.22 * fall + shiver(k + 3), 0.5), axis: forward)
        * Q(angle: soft(0.8 * l.y, 0.4), axis: up)
        * Q(angle: soft(0.95 * l.x + 0.42 * (b.cast - a.cast) - 0.1 * a.cast - 0.14 * m.limp + shiver(k + 4), 0.55), axis: right)
      parent = parent * delta(q, p[J.twig + k])
      r[J.twig + k] = parent
    }
  }

  // Evaluate the whole performance some ticks ago. Age freezes on the
  // contact frame, so unwind the contact clock first and then the age.
  private static func sample(_ event: Encounter, _ species: Int32, _ back: Float) -> (Motion, Pose) {
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    var beat = event.inBattle ? event.shot : nil
    if back > 0, var b = beat {
      if let c = b.contact {
        b.contact = c >= back ? c - back : nil
        b.age -= max(0, back - c)
      } else {
        b.age -= back
      }
      beat = b
    }
    let applause: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let cheer = max(0, applause - back)
    let tick = Float(event.tick) - back
    var victory = cheer
    var m = Motion(near: -side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let along = SIMD2<Float>(0.8, -0.6) * side
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      busy = max(smooth(b.age, 0, 18) * w, smooth(b.contact ?? 0, 0, 3)) * (1 - smooth(b.impact, 21, 37))
      if !b.missed && !b.status {
        m.wait(tick, smooth(b.age, 115, 174) * w * (1 - smooth(b.impact, 0, 7)))
      }
      if b.side == side {
        switch b.move {
        case .thunderbolt, .thunderShock, .thunder, .shockWave, .thunderWave:
          m.discharge(b, stage, w)
        case .spark:
          m.jolt(b, stage, w)
        case .confuseRay, .supersonic, .hypnosis, .screech, .growl, .roar, .leer, .psychic, .confusion:
          m.dazzle(b, stage, w)
        case .hydroPump, .waterGun, .waterPulse, .iceBeam, .hyperBeam, .blizzard, .waterSpout, .hydroCannon:
          m.spout(b, stage, w)
        case .surf, .muddyWater, .waterfall, .dive:
          m.swim(b, stage, lane, w)
        case .rainDance, .sunnyDay, .hail, .sandstorm, .calmMind, .cosmicPower, .lightScreen, .reflect:
          m.beacon(b, stage, w)
        case .rest, .yawn, .amnesia, .recover:
          m.doze(b, stage, w)
        case .protect, .defenseCurl, .harden, .substitute, .counter, .bide:
          m.shield(b, stage, w)
        case .flail, .outrage:
          m.thrash(b, stage, lane, w)
        case .tackle, .headbutt, .facade, .strength, .pound, .rockSmash, .doubleEdge, .quickAttack:
          m.ram(b, lane, w)
        default:
          m.perform(b, stage, lane, w)
        }
        m.shift.y = (m.shift.y - stage.lift) / max(0.1, stage.scale)
        if b.knockout && (!hero || event.finish == nil) {
          victory = max(0, (b.impact - 35) * 1.5)
        }
      } else if !b.targetsSelf {
        m.react(b, stage, w)
        m.shift.y = (m.shift.y - stage.lift) / max(0.1, stage.scale)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        m.yaw += stage.yaw
        busy = 0
      }
    } else if event.inBattle {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57) - back
      let end: Float = hero ? 7 : 23
      if t >= -27 && t < end {
        m.arrive(t, end)
        busy = 1 - smooth(t, 0, end)
      }
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 60, 81))
    }
    if !hero && event.inBattle && event.finish?.won == false {
      // No cheer clock runs after a lost trainer battle. Keep the lamp up.
      let proud = beat.map { smooth($0.impact, 72, 88) } ?? 1
      m.cast -= 0.3 * proud
      m.curl -= 0.35 * proud
      m.nod -= 0.12 * proud
      m.gape += 0.24 * proud
      m.arch += 0.1 * proud
      busy = max(busy, 0.5 * proud)
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.3 : 0.22) * (1 - busy)
    return (m, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 171, joints.count == 30, joints[0].name == "Hull", joints[J.lure].name == "Lure",
      joints[J.spark].name == "Spark", joints[22].name == "LGill", joints[29].name == "RTip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let (now, stage) = sample(event, species, 0)
    var trail = [now]
    for i in 1..<8 { trail.append(sample(event, species, 3.4 * Float(i)).0) }
    // The stage turns and pitches the actor again in Field. Take both out,
    // and leave the finish camera's own turn toward the trainer alone.
    trail[0].shift = Q(angle: -stage.yaw, axis: up).act(now.shift)
    let cheer = event.ally.species == species && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, trail, stage.yaw, stage.tilt + 0.12 * (crouch - spring), Float(event.tick))
  }
}
