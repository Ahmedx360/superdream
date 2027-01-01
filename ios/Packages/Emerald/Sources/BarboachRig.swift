import simd

// Regular 339 is Emerald 323. A loach is a spring: it hangs just clear of the
// ground, swims in bouts, sinks when it stops, and reads the mud with its
// barbels. The installed skin is authored in skin339.mjs. Height is measured
// from the real skinned underside, so a hover never drifts and whatever is
// lowest carries the weight once it settles.
enum BarboachRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private enum J {
    static let neck = 1, head = 2, lip = 3, jaw = 4, aft = 5, loin = 6, stem = 7, fan = 8, fanTip = 9
    static let sail = 10, sailTip = 11, keel = 12, keelTip = 13, rear = 14, rearTip = 15
    // Offsets within a side: 16... on its left, 24... on its right.
    static let gill = 0, prong = 1, prongTip = 2, barb = 3
    static func side(_ s: Float) -> Int { s > 0 ? 16 : 24 }
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    let near: Float
    // World offsets are along the actor's own facing. Positive pitch is nose
    // down. Bend curls head and tail toward the same side, ess to opposite
    // sides. Arch lifts the tail and rear lifts the head.
    var shift = V.zero
    var hover: Float = 0
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var spin: Float = 0  // whole turns, which nothing trails behind
    var squash: Float = 0
    var bend: Float = 0, ess: Float = 0, arch: Float = 0, rear: Float = 0
    var glide: Float = 0, rush: Float = 0, ripple: Float = 0
    var nod: Float = 0, turn: Float = 0, cock: Float = 0
    var gape: Float = 0, pout: Float = 0, puff: Float = 0
    var sail: Float = 0.12, fan: Float = 0, flick: Float = 0, tuck: Float = 0.1, flat: Float = 0
    // Barbels: reach forward and down, stand apart, curl, and the first and
    // last again as a difference that favors the one nearer the camera.
    var feel: Float = 0.2, splay: Float = 0.12, coil: Float = 0.1
    var feelSplit: Float = 0, coilSplit: Float = 0
    var quiver: Float = 0, limp: Float = 0

    // Swim a few strokes, let go and sink, taste the mud one barbel at a
    // time, blow the silt out of the gills, wriggle back up.
    mutating func idle(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 0 : 197)
      let t = whole - 509 * (whole / 509).rounded(.down)
      let first = pulse(t, 0, 26, 74, 113), kick = pulse(t, 312, 326, 352, 385), last = pulse(t, 395, 425, 478, 508)
      let down = pulse(t, 104, 158, 296, 324)
      let tapA = pulse(t, 166, 177, 180, 191), tapB = pulse(t, 188, 199, 202, 213)
      let tapC = pulse(t, 209, 217, 219, 228)
      let taste = pulse(t, 226, 240, 247, 259)
      let snort = pulse(t, 262, 270, 273, 287)
      let look = pulse(t, 405, 424, 447, 466)
      let sip = pulse(t, 38, 47, 50, 61) + 0.8 * pulse(t, 66, 75, 78, 90) + 0.8 * pulse(t, 432, 441, 444, 456)
      glide += w * (0.62 * first + 0.62 * last + 0.2)
      rush += w * 0.5 * kick
      hover += w * (0.085 + 0.045 * first + 0.06 * last + 0.09 * arc(t, 308, 372) - 0.085 * down)
      flat += w * down
      pitch += w * (0.055 * down - 0.05 * first - 0.17 * arc(t, 308, 356))
      nod += w * (0.17 * down + 0.05 * (tapA + tapB + tapC) - 0.1 * taste + 0.16 * snort)
      arch += w * (0.1 + 0.13 * down + 0.13 * snort)
      ess += w * near * (0.34 * down)
      bend += w * near * (0.3 * pulse(t, 303, 312, 314, 326) - 0.13 * look)
      turn += w * near * (0.17 * tapA - 0.19 * tapB + 0.12 * tapC + 0.27 * look)
      cock += w * near * 0.14 * look
      feel += w * (0.86 * down - 0.5 * taste - 0.16 * snort - 0.1 * first)
      feelSplit += w * 0.33 * (tapA - tapB + tapC)
      coil += w * (0.42 * taste - 0.22 * (tapA + tapB) + 0.16 * look)
      coilSplit += w * 0.3 * look
      splay += w * (0.21 * down + 0.13 * snort)
      gape += w * (0.36 * sip + 0.3 * taste + 0.62 * snort)
      pout += w * (0.42 * sip + 0.3 * snort)
      puff += w * (0.55 * pulse(t, 48, 57, 61, 78) + 0.5 * pulse(t, 442, 451, 455, 471) - 0.4 * taste + 1.05 * snort)
      sail += w * (0.42 * down - 0.3 * kick - 0.16 * look)
      fan += w * (0.4 * kick - 0.25 * down)
      flick += w * 0.3 * (pulse(t, 244, 252, 254, 263) - 0.7 * pulse(t, 254, 263, 265, 276))
    }

    // Hold for a slow message without freezing.
    mutating func wait(_ tick: Float, _ w: Float) {
      let whole = tick + (near < 0 ? 0 : 71)
      let t = whole - 163 * (whole / 163).rounded(.down)
      let gasp = pulse(t, 84, 95, 98, 111)
      glide += w * (0.24 + 0.3 * pulse(t, 8, 30, 58, 86))
      hover += w * 0.03 * pulse(t, 14, 44, 60, 104)
      gape += w * 0.24 * gasp
      puff += w * 0.5 * pulse(t, 97, 106, 110, 128)
      feelSplit += w * 0.12 * (pulse(t, 20, 42, 48, 74) - pulse(t, 104, 124, 129, 153))
    }

    // Out of the ball in a knot, spring open, then catch itself on the fan.
    mutating func arrive(_ t: Float, _ end: Float) {
      let knot = 1 - smooth(t, -22, -7), open = pulse(t, -15, -6, -4, 3), land = pulse(t, -3, 3, 5, end)
      hover += 0.12 + 0.3 * (1 - smooth(t, -20, 0)) - 0.09 * land
      bend += near * (1.55 * knot - 0.52 * open + 0.2 * land)
      roll += near * (0.5 * knot - 0.12 * open)
      arch += 0.34 * open - 0.14 * land
      rush += 0.7 * pulse(t, -7, 0, 6, end + 8)
      gape += 0.8 * open
      feel -= 0.55 * open - 0.3 * land
      splay += 0.5 * open
      sail += 0.6 * knot - 0.5 * open
      fan += 0.8 * open
      tuck += 0.7 * knot
    }

    // A fish's fast start. Wind the whole body into a C, let it snap
    // straight, ride the glide, and the target stops the snout dead while
    // the rest of the loach is still arriving.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let load = pulse(t, 20, 70, 86, 104) * hold
      let twitch = pulse(t, 66, 75, 77, 88) * hold
      let snap = pulse(t, 90, 104, 107, 124) * hold
      let dash = pulse(t, 97, 122, 176, 206) * hold
      let go = smooth(t, 94, 160)
      let fire = smooth(b.contact ?? 0, 0, 5)
      let hit = pulse(h, 0, 2, 4, 12), buckle = pulse(h, 2, 5, 7, 17)
      let back = arc(h, 7, 29), shake = pulse(h, 21, 26, 28, 37)
      let stay = 1 - smooth(h, 8, 30)
      let approach = (0.3 * go - 0.17 * load) * w
      let travel = approach + (0.55 - approach) * fire + 0.1 * hit
      shift.z += travel * stay - lane.z
      shift.x += near * (0.09 * load - 0.1 * back) - lane.x * (b.missed ? 0 : 1)
      hover += w * (0.1 + 0.05 * go) - 0.05 * load + 0.13 * dash * (1 - fire) + 0.2 * back
      pitch += 0.09 * load - 0.05 * snap + 0.05 * dash - 0.2 * back
      yaw += near * (0.42 * load - 0.17 * snap + 0.16 * back)
      roll += near * (0.13 * load - 0.24 * snap - 0.15 * back)
      bend += near * (1.3 * load + 0.2 * twitch - 0.72 * snap)
      ess += near * (0.75 * buckle - 0.35 * back)
      arch += 0.12 * load + 0.42 * buckle - 0.1 * back
      nod += 0.1 * load + 0.07 * dash + 0.22 * hit - 0.18 * back
      rush += 0.85 * dash * (1 - fire) + 0.35 * back + 0.5 * shake
      squash += 0.03 * load + 0.06 * hit
      gape += 0.2 * load + 0.5 * buckle
      pout += 0.7 * hit
      puff += 0.5 * load + 0.7 * buckle
      sail += -0.35 * load + 0.75 * dash - 0.6 * hit
      fan += 0.7 * snap + 0.3 * load
      flick += 0.4 * buckle
      tuck += 0.6 * load + 0.7 * dash
      feel += 0.12 * load - 0.42 * dash + 0.5 * hit
      splay += 0.25 * load - 0.14 * dash + 0.3 * buckle
      coil += 0.35 * load - 0.2 * dash + 0.3 * back
    }

    // Suck, swallow, aim. The jet leaves through those thick lips and
    // shoves the light body backward, so the tail has to swim against it.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let rings = b.move == .waterPulse
      let force: Float = b.move == .hydroPump || b.move == .hyperBeam ? 1 : 0.76
      let start: Float = rings ? 52 : b.move == .hydroPump ? 60 : 61
      let hold = w * (1 - smooth(h, 0, 7))
      let sip = pulse(t, 5, 17, 20, 30) * hold
      let fill = pulse(t, 15, start - 15, start - 11, start + 1) * hold
      let push = (smooth(t, start - 11, start + 4) * hold + smooth(h, 0, 7)) * (1 - smooth(h, 11, 24))
      let burst = pulse(t, start - 2, start + 3, start + 5, start + 18) * hold
      var beat: Float = 0
      if rings {
        for i in 0..<3 {
          let a = t - 5 * Float(i)
          beat += (0.8 + 0.12 * Float(i)) * pulse(a, 51, 54, 55, 60) * hold
        }
      } else {
        let time = t + max(0, h) - start
        beat = (0.6 * sin(time * 0.41) + 0.4 * sin(time * 0.67)) * push
      }
      let relief = arc(h, 12, 30), cough = pulse(h, 19, 24, 26, 35)
      yaw += stage.yaw * (1 - push) + near * 0.12 * fill
      shift.z += 0.06 * sip - 0.12 * fill - (0.15 + 0.08 * force) * push - 0.03 * burst
      hover += w * 0.1 + 0.07 * fill + 0.02 * beat + 0.05 * relief
      pitch += 0.09 * sip - 0.2 * fill + 0.06 * push - 0.012 * beat - 0.08 * relief
      rear += 0.62 * fill - 0.13 * push
      arch += 0.4 * fill - 0.13 * push + 0.2 * relief
      nod += 0.1 * sip + 0.04 * push + 0.02 * beat + 0.13 * cough
      bend += near * (0.22 * fill + 0.05 * beat)
      ess += near * 0.22 * push
      rush += 0.6 * push * force + 0.25 * relief
      gape += 0.4 * sip + 0.2 * fill + (0.85 + 0.2 * force) * push + 0.06 * beat + 0.6 * cough
      pout += 0.5 * sip + 1.05 * push + 0.15 * beat
      puff += 1.15 * fill - 0.5 * push + 0.14 * beat + 0.7 * cough
      sail += -0.4 * fill + 0.4 * push + 0.08 * beat
      fan += 0.5 * fill + 0.6 * push
      tuck += 0.45 * push
      feel += 0.1 * sip - 0.3 * fill - 0.38 * push - 0.05 * beat
      splay += 0.12 * fill + 0.55 * push
      coil += 0.35 * fill - 0.3 * push
    }

    // Earthquake is a breach: stand on the tail, jackknife, and slap the
    // whole length of the body down on the fault stamp. Magnitude drums the
    // tail three times on MoveQuake's own beats, harder every time.
    mutating func quake(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 6))
      yaw += stage.yaw
      if b.move == .earthquake {
        let load = pulse(t, 2, 18, 22, 31) * hold
        let jump = arc(t, 25, 54) * hold
        let rise = pulse(t, 22, 33, 38, 49) * hold
        let dive = pulse(t, 38, 47, 51, 57) * hold
        let slam = pulse(t, 51, 55, 58, 74) * hold
        let grind = smooth(t, 60, 82) * hold
        let shock = pulse(h, 0, 4, 6, 15), hop = arc(h, 7, 28), flop = pulse(h, 25, 29, 30, 37)
        hover += w * 0.08 * (1 - smooth(t, 0, 18)) + 0.66 * jump + 0.16 * hop
        shift.z += 0.14 * smooth(t, 25, 54) * hold
        pitch += 0.1 * load - 0.5 * rise + 0.2 * dive
        rear += -0.2 * load + 0.4 * rise - 0.35 * dive + 0.32 * slam + 0.2 * shock
        arch += 0.35 * load - 0.45 * rise + 0.85 * dive + 0.3 * slam + 0.3 * shock + 0.25 * hop
        bend += near * (0.45 * load - 0.2 * rise)
        ess += near * 0.42 * grind
        roll += near * 0.17 * jump
        ripple += 1.0 * grind + 0.5 * shock
        squash += 0.05 * load + 0.17 * slam + 0.08 * shock + 0.07 * flop
        nod += 0.1 * grind
        tuck += 0.7 * dive * (1 - slam)
        flat += load + 0.6 * dive + max(slam, grind) + 0.9 * shock
        gape += 0.6 * rise + 0.7 * slam + 0.5 * shock
        puff += 0.5 * load + 0.8 * slam
        sail += 0.4 * load - 0.5 * rise + 0.7 * slam + 0.2 * grind
        fan += 0.8 * rise + 0.5 * slam
        flick += 0.6 * dive - 0.5 * slam
        feel += 0.35 * load - 0.45 * rise + 0.5 * slam + 0.62 * grind
        splay += 0.35 * dive + 0.4 * slam + 0.25 * grind
        quiver += 1.2 * grind + 0.7 * shock
      } else {
        for (i, at) in [Float(28), 55, 84].enumerated() {
          let f = t - at
          let power = (0.62 + 0.2 * Float(i)) * hold
          let foot: Float = i == 0 ? 1 : i == 1 ? -1 : 0.3
          let raise = pulse(f, -21, -7, -4, 0) * power
          let strike = pulse(f, -3, 1, 2, 14) * power
          arch += 1.15 * raise - 0.42 * strike
          flick += 0.8 * raise - 0.9 * strike
          fan += 0.6 * raise + 0.5 * strike
          pitch += 0.07 * raise - 0.06 * strike
          hover += 0.13 * power * arc(f, 1, 13)
          squash += 0.06 * strike
          bend += b.side * foot * (0.42 * raise - 0.18 * strike)
          roll += b.side * foot * (0.12 * raise - 0.1 * strike)
          rear += 0.13 * strike
          gape += 0.15 * raise + 0.6 * strike
          sail += 0.3 * raise - 0.3 * strike
          splay += 0.2 * strike
        }
        let feelIt = smooth(t, 88, 106) * hold
        let shock = pulse(h, 0, 3, 5, 12) + pulse(h, 8, 11, 12, 22)
        flat += w * smooth(t, 2, 14) * (1 - smooth(h, 12, 30))
        feel += 0.7 * feelIt
        nod += 0.15 * feelIt
        quiver += 1.1 * feelIt + 0.8 * shock
        ripple += 0.5 * feelIt + 0.6 * shock
        hover += 0.12 * arc(h, 12, 27)
        gape += 0.4 * shock
        arch += 0.25 * shock
      }
    }

    // In its element. The stage carries Surf, Dive and Waterfall; the body
    // supplies the long eel wave that would actually make that journey.
    mutating func swim(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let ride = smooth(t, 22, 60) * hold
      let dip = pulse(t, 3, 21, 27, 44) * hold
      let send = pulse(h, 0, 4, 7, 17), hop = arc(h, 11, 29)
      let carve = pulse(t, 64, 88, 96, 122) - 0.8 * pulse(t, 112, 136, 146, 174)
      yaw += stage.yaw + near * 0.12 * carve * ride
      pitch += 0.8 * stage.tilt * ride + 0.12 * dip + 0.08 * send - 0.14 * hop
      roll += stage.action.z * 0.6 - near * 0.3 * carve * ride
      shift.y += stage.lift
      hover += w * 0.09 + 0.05 * ride + 0.12 * hop - 0.07 * dip
      shift.z -= 0.13 * ride
      bend += near * (0.75 * dip + 0.24 * carve * ride - 0.4 * send)
      ess += near * 0.4 * send
      rush += 0.95 * ride + 0.4 * hop
      arch += 0.1 * dip + 0.3 * send
      rear += 0.17 * ride - 0.2 * send
      sail += -0.15 * dip + 0.62 * ride - 0.7 * send
      fan += 0.5 * ride + 0.4 * send
      tuck += 0.75 * ride
      gape += 0.13 * dip + 0.1 * ride + 0.75 * send
      pout += 0.6 * send
      puff += 0.5 * dip + 0.3 * send
      feel -= 0.4 * ride - 0.45 * send
      splay += 0.2 * send - 0.1 * ride
      coil -= 0.25 * ride
      if !b.ranged { shift.z -= 0.3 * lane.z }
    }

    // The tail is the shovel. Lie broadside, sink the fan, and crack the
    // body like a towel so the mud flies off its edge at the opponent.
    mutating func sling(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let dig = pulse(t, 5, 35, 46, 59) * hold
      let whip = pulse(t, 46, 59, 63, 86) * hold
      let again = pulse(t, 78, 98, 103, 113) * hold
      let second = pulse(t, 104, 115, 119, 140) * hold
      let hit = pulse(h, 0, 4, 6, 18)
      let load = dig + 0.8 * again, throwIt = whip + 0.85 * second + 0.5 * hit
      yaw += stage.yaw + near * (0.55 * load - 0.42 * throwIt)
      hover += w * 0.08 - 0.08 * load + 0.12 * throwIt
      bend += near * (1.15 * throwIt - 0.95 * load)
      roll += near * (0.2 * load - 0.26 * throwIt)
      arch += 0.38 * throwIt - 0.12 * load
      pitch += 0.1 * throwIt - 0.05 * load
      flick += 0.9 * throwIt - 0.6 * load
      fan += 0.7 * load + 0.3 * throwIt
      tuck += 0.6 * load
      turn += near * 0.24 * load
      nod += 0.07 * load
      gape += 0.12 * load + 0.55 * throwIt
      puff += 0.45 * load
      sail += 0.4 * load - 0.4 * throwIt
      feel += 0.25 * load - 0.3 * throwIt
      splay += 0.3 * throwIt
      rush += 0.2 * throwIt
    }

    // Mud Sport is a bath. Sink in, roll one flank under and then the
    // other, wriggle it into every fold, shake off the extra.
    mutating func wallow(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age * (215 / b.statusDuration)
      let sink = pulse(t, 6, 34, 142, 164) * w
      let one = pulse(t, 34, 54, 62, 84) * w, two = pulse(t, 76, 97, 106, 128) * w
      let squirm = pulse(t, 30, 50, 122, 146) * w
      let shake = pulse(t, 150, 162, 176, 200) * w
      yaw += stage.yaw
      hover += 0.09 * w * (1 - sink) + 0.13 * arc(t, 150, 178) * w
      roll += near * (0.88 * one - 0.88 * two) + 0.09 * shake * sin(t * 0.62)
      flat += sink
      sail += 0.75 * sink - 0.4 * shake
      bend += near * (0.5 * one - 0.5 * two)
      ripple += 0.55 * squirm
      rush += 0.35 * squirm + 0.9 * shake
      squash += 0.05 * sink
      nod += 0.1 * sink
      gape += 0.42 * (one + two) + 0.35 * shake
      puff += 0.7 * pulse(t, 60, 72, 78, 92) * w + 0.6 * shake
      feel += 0.35 * sink
      splay += 0.45 * sink + 0.2 * shake
      coilSplit += 0.5 * (one - two)
      fan += 0.5 * shake
    }

    // Amnesia. One barbel asks, the other does not know. Then the small
    // brain lets go of everything at once and the whole fish sags.
    mutating func forget(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let think = pulse(t, 6, 32, 58, 84) * w
      let one = pulse(t, 67, 78, 80, 94) * w, two = pulse(t, 80, 94, 96, 110) * w
      let three = pulse(t, 96, 110, 113, 125) * w
      let blank = pulse(t, 121, 139, 160, 192) * w
      let start = arc(t, 160, 184) * w
      let cant = one - 0.92 * two + 0.65 * three
      yaw += stage.yaw
      hover += 0.09 * w * (1 - blank) + 0.15 * start
      cock += near * 0.24 * cant
      turn += near * (0.17 * think - 0.22 * cant)
      nod += 0.13 * think - 0.07 * (one + two + three) + 0.18 * blank - 0.2 * start
      bend += near * (0.42 * think + 0.2 * cant)
      ess += near * 0.24 * blank
      arch += 0.12 * think - 0.13 * blank + 0.25 * start
      glide += 0.35 * w * (1 - blank)
      rush += 0.5 * start
      gape += 0.1 * think + 0.75 * blank
      pout += 0.7 * think
      feel += 0.18 * think - 0.1 * blank
      feelSplit += 0.34 * cant
      coil += 0.9 * think - 0.45 * blank
      coilSplit += 0.7 * cant
      splay += 0.4 * blank + 0.2 * start
      limp += 0.8 * blank
      sail += 0.6 * blank - 0.5 * start
      flat += blank
    }

    // Rest and Yawn: down on the silt, curled round its own tail.
    mutating func doze(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let draw = pulse(t, 8, 48, 72, 96) * w
      let blow = pulse(t, 78, 96, 104, 131) * w
      let sleep = (b.move == .rest ? pulse(t, 98, 138, 172, 206) : 0.5 * pulse(t, 118, 150, 160, 196)) * w
      let snore = pulse(t, 141, 156, 159, 175) * sleep
      yaw += stage.yaw
      hover += w * (0.09 - 0.09 * sleep) + 0.05 * draw
      rear += 0.5 * draw - 0.12 * sleep
      pitch -= 0.08 * draw
      nod += -0.12 * draw + 0.16 * blow + 0.1 * sleep - 0.06 * snore
      gape += 1.35 * draw + 0.4 * blow + 0.35 * snore
      pout += 0.7 * blow + 0.3 * snore
      puff += 0.5 * draw + 0.8 * blow + 0.8 * snore
      bend += near * (0.16 * draw + 1.0 * sleep)
      arch += 0.25 * draw - 0.05 * sleep
      roll += near * 0.1 * sleep
      sail += -0.4 * draw + 0.95 * sleep
      fan += 0.4 * draw - 0.4 * sleep
      flat += sleep
      feel += -0.45 * draw + 0.35 * sleep
      splay += 0.35 * draw + 0.5 * sleep
      coil += 0.6 * draw + 0.2 * sleep
      limp += 0.9 * sleep
      glide += 0.25 * w * (1 - sleep)
    }

    // Rain Dance and foresight. The barbels go up like dowsing rods, the
    // body winds beneath them, and at the call everything points at the sky.
    mutating func divine(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 12))
      let rise = pulse(t, 6, 38, 139, 178) * hold
      let left = pulse(t, 28, 48, 51, 72) * hold, other = pulse(t, 54, 75, 78, 100) * hold
      let call = pulse(t, 96, 117, 130, 157) * hold
      let hit = pulse(h, 0, 4, 7, 20)
      yaw += stage.yaw + near * 0.2 * (left - other)
      hover += w * 0.08 + 0.12 * rise + 0.14 * call
      shift.y += 0.4 * stage.lift * call
      pitch -= 0.1 * rise + 0.3 * call
      rear += 0.13 * rise + 0.34 * call
      arch += 0.1 * rise - 0.2 * call
      roll += near * 0.22 * (left - other)
      bend += near * 0.62 * (left - other)
      glide += 0.3 * rise
      rush += 0.4 * call + 0.4 * hit
      feel -= 0.22 * rise + 0.1 * call - 0.5 * hit
      feelSplit += 0.2 * (left - other)
      splay += 0.1 * rise + 0.32 * call
      coil += 0.3 * rise - 0.35 * call
      quiver += 0.9 * call + 0.5 * rise + 0.6 * hit
      gape += 0.15 * rise + 0.95 * call + 0.4 * hit
      puff += 0.5 * rise
      sail -= 0.45 * rise
      fan += 0.7 * call
    }

    // Spark: hold everything rigid until it hums, then discharge.
    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let draw = pulse(t, 5, 33, 41, 63) * hold
      let show = max(b.force, pulse(t, 38, 71, 112, 168)) * hold
      let hit = pulse(h, 0, 4, 7, 17), power = min(1, show + hit), back = arc(h, 10, 28)
      yaw += stage.yaw
      pitch += 0.45 * stage.tilt
      roll += 0.6 * stage.action.z
      shift.y += 0.8 * stage.lift
      if !b.ranged { shift.z -= 0.3 * lane.z }
      if b.move == .protect || b.move == .defenseCurl || b.move == .harden {
        // A tight ring on the ground with the bolt marking outward.
        hover += 0.09 * w * (1 - power)
        bend += near * 1.95 * power
        roll -= near * 0.1 * power
        nod += 0.08 * power
        flat += power
        sail += (b.move == .harden ? -0.4 : 0.75) * power
        coil += 0.5 * power
        feel += 0.2 * power
        puff -= 0.4 * power
        squash += 0.02 * draw
        return
      }
      hover += w * 0.09 + 0.07 * back + 0.05 * power
      bend += near * (0.7 * draw - 0.3 * hit)
      ess += near * 0.3 * power
      rear += 0.1 * draw + 0.24 * power
      arch += 0.2 * draw + 0.28 * power
      nod += 0.12 * draw + 0.12 * hit
      gape += 0.12 * draw + 0.85 * power
      pout += 0.3 * power
      puff += 0.6 * draw + 0.3 * power
      sail -= 0.55 * power
      fan += 0.6 * power
      tuck += 0.25 * draw
      feel += 0.12 * draw + 0.2 * power
      splay += 0.4 * power
      coil += 0.4 * draw - 0.3 * power
      quiver += 0.9 * power
      rush += 0.35 * back + 0.25 * power
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let h = b.impact
      yaw += stage.yaw
      if b.missed {
        // Slippery. It corkscrews round the blow without giving ground,
        // then turns an eye back to see where that went.
        let t = b.age
        let slip = smooth(t, 50, 92), bow = arc(t, 46, 98), stare = pulse(t, 88, 101, 112, 140)
        spin -= near * 2 * .pi * slip
        hover += w * 0.08 + 0.17 * bow
        shift.y += 0.6 * stage.lift
        bend += near * 0.95 * bow
        rush += 0.4 * pulse(t, 78, 92, 104, 128)
        tuck += 0.9 * bow
        sail += 0.8 * bow - 0.3 * stare
        feel -= 0.4 * bow
        turn -= near * 0.3 * stare
        cock += near * 0.15 * stare
        gape += 0.3 * stare
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 6))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let shock = max(min(1, 3.4 * stage.flash), 0.55) * smooth(h, 0, 2) * (1 - smooth(h, 9, 23))
      let tossed = min(1, stage.lift * 3.6) * smooth(h, 0, 5) * (1 - smooth(h, 26, 36))
      // The jolt enters at the head and is still leaving through the tail
      // when the front half has already recovered.
      let lash = pulse(h, 4, 9, 11, 18) - 0.7 * pulse(h, 13, 19, 21, 29)
      shift.y += 0.85 * stage.lift
      hover += 0.06 * w * (1 - smooth(h, 0, 20)) - 0.03 * brace
      pitch += 0.04 * brace + 0.5 * stage.tilt - 0.17 * shock
      yaw += near * 0.16 * shock
      roll += 0.5 * stage.action.z + near * (0.24 * shock - 0.13 * lash)
      squash += 0.04 * shock
      nod += 0.13 * brace - 0.2 * shock + 0.1 * strain
      rear += 0.32 * shock - 0.1 * brace
      bend += near * (0.28 * brace + 0.62 * shock - 0.5 * lash)
      ess += near * (0.55 * lash - 0.2 * strain)
      arch += 0.15 * brace + 0.35 * shock
      rush += 0.55 * tossed + 0.5 * strain
      gape += 0.16 * strain + 0.95 * shock + 0.25 * tossed
      puff += 0.6 * shock + 0.5 * strain
      sail += 0.5 * brace - 0.75 * shock
      fan += 0.8 * shock
      tuck += 0.5 * brace + 0.3 * shock
      feel += 0.12 * brace + 0.3 * shock - 0.2 * tossed
      splay += 0.5 * shock - 0.06 * brace
      coil += 0.4 * brace - 0.3 * shock
      quiver += 0.6 * strain
      if b.knockout {
        // Over on one side, like any fish out of luck. Two flops, the
        // second one hardly worth it, then the barbels go down.
        let fall = smooth(h, 8, 25), keep = 1 - fall
        let one = pulse(h, 25, 30, 31, 37), two = 0.5 * pulse(h, 39, 44, 45, 52)
        let last = pulse(h, 36, 46, 49, 62)
        shift.y -= 0.85 * stage.lift * smooth(h, 14, 25) * (1 - smooth(h, 33, 45))
        hover = hover * keep + 0.17 * arc(h, 27, 38) + 0.06 * arc(h, 41, 51)
        pitch *= keep
        roll = roll * keep - near * 1.47 * fall
        yaw += near * 0.24 * fall
        nod *= keep
        rear *= keep
        arch = arch * keep
        rush *= keep
        ess = ess * keep
        squash *= keep
        // Lying down, a sideways curl is what lifts head and tail.
        bend = bend * keep + near * (0.07 + 0.95 * (one + two)) * fall
        sail = sail * keep + 0.75 * fall
        fan *= keep
        tuck = tuck * keep + 0.2 * fall
        gape = gape * keep + (0.3 + 0.5 * last + 0.5 * one) * fall
        puff = puff * keep + 0.8 * last
        feel = feel * keep + 0.25 * fall
        splay *= keep
        coil *= keep
        quiver *= keep
        limp += fall
      }
    }

    // A porpoise leap with one full barrel roll, and a wriggle it could not
    // hold in if it tried.
    mutating func celebrate(_ t: Float, staged: Bool) {
      let crouch = pulse(t, 0, 9, 11, 17), leap = arc(t, 13, 39)
      let splash = pulse(t, 36, 40, 42, 53)
      let wriggle = pulse(t, 42, 50, 66, 82), proud = pulse(t, 46, 57, 68, 82)
      hover += (staged ? 0.16 : 0.44) * leap + 0.07 * wriggle
      pitch += 0.08 * crouch - 0.34 * pulse(t, 11, 18, 21, 29) + 0.3 * pulse(t, 24, 32, 34, 41)
      spin += near * 2 * .pi * smooth(t, 14, 38)
      yaw += near * (staged ? 0.08 : 0.24) * proud
      bend += near * (0.8 * crouch - 0.3 * splash)
      arch += -0.42 * pulse(t, 17, 26, 28, 37) + 0.3 * splash
      rear += -0.25 * pulse(t, 22, 30, 32, 40) + 0.24 * splash + 0.3 * proud
      rush += 0.5 * leap + 0.9 * wriggle
      squash += 0.05 * splash
      gape += 0.6 * leap + 0.75 * proud
      sail += 0.6 * leap - 0.7 * proud
      fan += 0.6 * leap + 0.4 * proud
      tuck += 0.7 * crouch + 0.6 * leap
      feel -= 0.35 * leap + 0.05 * proud
      splay += 0.42 * proud
      coil += 0.75 * proud - 0.2 * leap
    }
  }

  // Outline of the tube, lips and fins on the 1/768 grid, then joint and
  // weight pairs. The right side mirrors X and moves joints 16... to 24...
  private static let contacts: [[Float]] = [
    [0, 103, -753, 8, 0.91, 9, 0.09], [0, 109, -662, 7, 0.39, 8, 0.61], [0, 134, -850, 8, 0.29, 9, 0.71],
    [0, 184, -562, 7, 0.57, 6, 0.43], [0, 204, -545, 6, 0.5, 7, 0.5], [0, 242, -945, 9, 1],
    [0, 356, -975, 9, 1], [0, 469, -945, 9, 1], [0, 508, -545, 6, 0.5, 7, 0.5],
    [0, 535, -563, 7, 0.58, 6, 0.42], [0, 577, -850, 8, 0.29, 9, 0.71], [0, 605, -659, 7, 0.42, 8, 0.58],
    [0, 613, -753, 8, 0.91, 9, 0.09], [0, 0, -346, 15, 1], [0, 17, -394, 15, 1], [0, 17, -299, 15, 1],
    [0, 63, -424, 14, 0.31, 15, 0.69], [0, 63, -269, 14, 0.31, 15, 0.69], [0, 124, -421, 14, 1],
    [0, 124, -271, 14, 1], [0, 210, -292, 5, 0.51, 6, 0.47, 0, 0.02], [0, 224, -400, 6, 0.5, 7, 0.19, 5, 0.31],
    [0, 0, -107, 13, 1], [0, 17, -154, 13, 1], [0, 17, -59, 13, 1], [0, 63, -184, 12, 0.31, 13, 0.69],
    [0, 63, -29, 12, 0.31, 13, 0.69], [0, 124, -182, 12, 1], [0, 124, -31, 12, 1],
    [0, 197, -161, 5, 0.5, 6, 0.27, 0, 0.23], [0, 197, -52, 5, 0.51, 6, 0.09, 0, 0.4],
    [0, 533, 50, 0, 0.5, 5, 0.43, 1, 0.07], [0, 533, 236, 0, 0.5, 5, 0.14, 1, 0.36], [0, 632, 16, 10, 1],
    [0, 632, 270, 10, 1], [0, 737, 17, 10, 0.39, 11, 0.61], [0, 738, 269, 10, 0.38, 11, 0.62],
    [0, 818, 67, 11, 1], [0, 818, 218, 11, 1], [0, 848, 143, 11, 1], [0, 171, 602, 1, 0.51, 2, 0.49],
    [0, 172, 323, 0, 0.5, 1, 0.5], [0, 173, 742, 2, 1], [0, 176, 9, 0, 0.5, 5, 0.5],
    [0, 184, -308, 5, 0.5, 6, 0.5], [0, 187, 805, 2, 1], [0, 192, -544, 6, 0.51, 7, 0.49],
    [0, 208, 879, 2, 0.23, 4, 0.77], [0, 212, 849, 2, 0.96, 4, 0.04], [0, 218, -682, 7, 1], [0, 225, 933, 4, 1],
    [0, 247, -733, 7, 1], [0, 252, 958, 4, 1], [0, 284, -764, 7, 1], [0, 291, 973, 2, 1], [0, 331, 975, 3, 1],
    [0, 350, 970, 3, 1], [0, 359, -781, 7, 1], [0, 385, 943, 2, 0.8, 3, 0.2], [0, 405, 909, 2, 1],
    [0, 431, -766, 7, 1], [0, 470, 878, 2, 1], [0, 471, -731, 7, 1], [0, 502, -673, 7, 1],
    [0, 527, -543, 6, 0.51, 7, 0.49], [0, 528, 806, 2, 1], [0, 536, -308, 5, 0.5, 6, 0.5],
    [0, 544, 9, 0, 0.5, 5, 0.5], [0, 548, 323, 0, 0.5, 1, 0.5], [0, 549, 620, 1, 0.45, 2, 0.55],
    [28, 326, 971, 3, 1], [30, 259, 957, 4, 1], [34, 244, -701, 7, 1], [36, 477, -695, 7, 1],
    [45, 292, 967, 2, 1], [59, 396, 899, 2, 1], [61, 240, -671, 7, 1], [65, 383, 922, 2, 0.91, 3, 0.09],
    [66, 215, -545, 6, 0.5, 7, 0.5], [66, 229, 848, 2, 0.97, 4, 0.03], [66, 505, -545, 6, 0.5, 7, 0.5],
    [67, 480, -665, 7, 1], [68, 222, 879, 2, 0.23, 4, 0.77], [68, 223, 865, 2, 0.62, 4, 0.38],
    [70, 208, -308, 5, 0.5, 6, 0.5], [70, 346, 951, 2, 0.06, 3, 0.94], [70, 512, -308, 5, 0.5, 6, 0.5],
    [72, 292, -722, 7, 1], [74, 239, 919, 4, 1], [75, 370, 937, 2, 0.55, 3, 0.45], [75, 428, -721, 7, 1],
    [76, 201, 9, 0, 0.5, 5, 0.5], [76, 519, 9, 0, 0.5, 5, 0.5], [78, 209, 805, 2, 1],
    [80, 296, 949, 2, 0.09, 3, 0.91], [80, 360, -734, 7, 1], [80, 382, 907, 2, 1], [81, 451, 865, 2, 1],
    [82, 522, 323, 0, 0.5, 1, 0.5], [83, 198, 323, 0, 0.5, 1, 0.5], [86, 198, 743, 2, 1],
    [88, 197, 603, 1, 0.51, 2, 0.49], [89, 366, 922, 2, 0.76, 3, 0.24], [91, 234, 878, 2, 0.25, 4, 0.75],
    [92, 520, 618, 1, 0.45, 2, 0.55], [96, 498, 795, 2, 1], [101, 288, -662, 7, 1],
    [102, 358, 912, 2, 0.9, 3, 0.1], [104, 432, -662, 7, 1], [106, 366, 877, 2, 1],
    [107, 255, 865, 2, 0.62, 4, 0.38], [108, 254, 879, 2, 0.23, 4, 0.77], [110, 159, 853, 17, 0.6, 18, 0.4],
    [111, 158, 867, 17, 0.6, 18, 0.4], [114, 260, 885, 2, 0.1, 4, 0.9], [116, 270, 847, 2, 1],
    [119, 278, -545, 6, 0.5, 7, 0.5], [119, 442, -545, 6, 0.5, 7, 0.5], [120, 361, -661, 7, 1],
    [122, 311, 900, 2, 1], [125, 323, 859, 2, 1], [127, 272, -308, 5, 0.5, 6, 0.5],
    [127, 448, -308, 5, 0.5, 6, 0.5], [132, 262, 805, 2, 0.85, 16, 0.15], [134, 396, 843, 2, 1],
    [135, 180, 853, 17, 0.6, 18, 0.4], [136, 179, 866, 17, 0.6, 18, 0.4], [136, 268, 9, 0, 0.5, 5, 0.5],
    [136, 452, 9, 0, 0.5, 5, 0.5], [139, 360, -545, 6, 0.5, 7, 0.5], [144, 110, 850, 18, 1],
    [144, 266, 323, 0, 0.5, 1, 0.5], [144, 453, 323, 0, 0.5, 1, 0.5], [147, 260, 745, 2, 0.53, 16, 0.47],
    [150, 264, 605, 1, 0.5, 2, 0.5], [150, 330, 818, 2, 0.89, 16, 0.11], [150, 360, -308, 5, 0.5, 6, 0.5],
    [156, 448, 614, 1, 0.47, 2, 0.53], [158, 429, 773, 2, 0.45, 16, 0.55], [159, 360, 9, 0, 0.5, 5, 0.5],
    [161, 201, 853, 17, 0.6, 18, 0.4], [162, 199, 867, 17, 0.6, 18, 0.4], [168, 360, 323, 0, 0.5, 1, 0.5],
    [171, 342, 755, 2, 0.45, 16, 0.55], [175, 354, 608, 1, 0.49, 2, 0.51], [202, 158, 850, 18, 1],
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

  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  // Joint, then its share of bend, ess and arch, then wave size and delay.
  // The wave grows and lags toward the tail; the head only answers it.
  private static let trunk: [(Int, Float, Float, Float, Float, Float)] = [
    (J.aft, 0.37, 0.3, 0.27, 0.19, 0.9), (J.loin, 0.45, -0.24, 0.36, 0.33, 1.9),
    (J.stem, 0.4, -0.42, 0.33, 0.38, 2.9), (J.fan, 0.17, -0.12, 0.13, 0.31, 3.7),
    (J.fanTip, 0.1, -0.1, 0.08, 0.25, 4.5),
  ]

  // trail[0] is now, each further sample is 3.4 ticks older. Long parts
  // read their own past, so a turn travels out along them and arrives late.
  private static func skin(_ joints: [RescueJoint], _ trail: [Motion], _ facing: Float, _ tilt: Float,
                           _ floor: Float, _ tick: Float) -> [M] {
    let m = trail[0]
    let p = joints.map(\.pivot)
    func old(_ i: Int) -> Motion { trail[min(i, trail.count - 1)] }
    var r = Array(repeating: matrix_identity_float4x4, count: joints.count)
    func wave(_ s: Motion, _ lag: Float) -> Float {
      s.glide * sin(tick * 0.135 - lag) + 1.15 * s.rush * sin(tick * 0.4 - lag)
    }
    // Turning up and down makes a second wave for grinding into the mud.
    func roller(_ s: Motion, _ lag: Float) -> Float { s.ripple * sin(tick * 0.47 - lag) }

    let keel = V(0, 0.4, 0.08)
    let turn = Q(angle: m.yaw - facing - 0.05 * wave(m, 1.7), axis: up) * Q(angle: m.pitch, axis: right)
      * Q(angle: m.roll + m.spin + 0.05 * wave(m, 2.4), axis: forward)

    var parent = matrix_identity_float4x4
    for (i, (joint, bend, ess, arch, size, lag)) in trunk.enumerated() {
      let a = old(i / 2), b = old(i / 2 + 1)
      let side = a.bend * bend + a.ess * ess + size * wave(a, lag) + 0.28 * (b.yaw - a.yaw)
      var lift = a.arch * arch + 0.26 * (a.pitch - b.pitch) + 0.3 * (b.shift.y + b.hover - a.shift.y - a.hover)
        + 0.62 * size * roller(a, lag)
      if joint == J.fan { lift += 0.3 * m.flick }
      if joint == J.fanTip { lift += 0.34 * old(2).flick }
      let q = Q(angle: soft(side, 0.82), axis: up) * Q(angle: soft(lift, 0.6), axis: right)
      parent = parent * delta(q, p[joint])
      r[joint] = parent
    }
    // The fan spreads against the water it pushes.
    let spread = 1 + 0.14 * soft(m.fan, 1)
    r[J.fan] = r[J.fan] * stretch(V(1, spread, 1), p[J.fan])
    r[J.fanTip] = r[J.fanTip] * stretch(V(1, spread, 1), p[J.fanTip])

    let answer = 0.12 * wave(m, 0.2)
    let neck = Q(angle: soft(-0.33 * m.bend + 0.22 * m.ess + 0.35 * m.turn - answer, 0.75), axis: up)
      * Q(angle: soft(-0.42 * m.rear + 0.35 * m.nod - 0.13 * m.arch + 0.09 * roller(m, 0), 0.5), axis: right)
      * Q(angle: 0.35 * m.cock, axis: forward)
    r[J.neck] = delta(neck, p[J.neck])
    let look = Q(angle: soft(-0.25 * m.bend - 0.16 * m.ess + 0.75 * m.turn + 0.7 * answer, 0.6), axis: up)
      * Q(angle: soft(-0.34 * m.rear + 0.75 * m.nod - 0.1 * m.arch, 0.5), axis: right)
      * Q(angle: 0.65 * soft(m.cock, 0.5), axis: forward)
    r[J.head] = r[J.neck] * delta(look, p[J.head])
    let gape = soft(max(0, m.gape), 1.5), pout = soft(m.pout, 1.2)
    r[J.lip] = r[J.head] * delta(Q(angle: -0.13 * gape, axis: right), p[J.lip], V(0, 0.012 * gape, 0.045 * pout))
    r[J.jaw] = r[J.head] * delta(Q(angle: 0.24 * gape, axis: right), p[J.jaw],
      V(0, -0.027 * gape, 0.036 * pout - 0.008 * gape))

    // Sail and keel fins fold back on their rays and lean away from turns.
    let past = old(2), older = old(3)
    func lean(_ a: Motion, _ b: Motion) -> Float { soft(0.5 * (b.roll - a.roll) + 0.35 * (b.yaw - a.yaw), 0.4) }
    let blown = m.sail + 0.55 * (past.pitch - m.pitch) + 0.5 * (m.shift.y + m.hover - past.shift.y - past.hover)
    r[J.sail] = delta(Q(angle: lean(m, past) - 0.12 * wave(m, 1.2), axis: forward)
      * Q(angle: -0.72 * soft(blown, 1.15), axis: right), p[J.sail])
    r[J.sailTip] = r[J.sail] * delta(Q(angle: 1.2 * lean(past, older) - 0.16 * wave(m, 2.1), axis: forward)
      * Q(angle: -0.34 * soft(past.sail, 1.1) - 0.1 * m.quiver * sin(tick * 0.9), axis: right), p[J.sailTip])
    // Resting, they lie down to opposite sides and prop the body like skids.
    let flat = min(1, max(0, m.flat)), prop = 1.42 * flat * m.near
    for (joint, tip, hold, lag, way) in [(J.keel, J.keelTip, r[J.aft], Float(1.4), Float(1)),
                                         (J.rear, J.rearTip, r[J.loin], 2.3, -1)] {
      let fold = Q(angle: soft(1.12 * m.tuck, 1.18) * (1 - 0.7 * flat), axis: right)
      r[joint] = hold * delta(Q(angle: (lean(m, past) + 0.17 * wave(m, lag)) * (1 - 0.8 * flat) + way * prop, axis: forward) * fold, p[joint])
      r[tip] = r[joint] * delta(Q(angle: (lean(past, older) + 0.2 * wave(m, lag + 0.8)) * (1 - 0.8 * flat), axis: forward)
        * Q(angle: 0.32 * soft(past.tuck, 1), axis: right), p[tip])
    }

    for s: Float in [1, -1] {
      let base = J.side(s)
      r[base + J.gill] = r[J.head] * stretch(V(repeating: 1), p[base], V(s * 0.052, 0, 0.012) * soft(m.puff, 1.2))
      // The forked whiskers trail from the jaw and flatten on the ground.
      let drag = 0.7 * (past.nod - m.nod) + 0.5 * (past.pitch - m.pitch)
      let sweep = soft(0.5 * m.tuck + drag - 0.3 * m.splay * (1 - flat) + 0.1 * wave(m, 0.4), 0.85) * (1 - flat) + 1.12 * flat
      r[base + J.prong] = r[J.jaw] * delta(Q(angle: s * (0.3 * m.splay + 0.42 * flat), axis: forward)
        * Q(angle: sweep, axis: right), p[base + J.prong])
      r[base + J.prongTip] = r[base + J.prong] * delta(Q(angle: 0.4 * sweep + 0.4 * drag, axis: right), p[base + J.prongTip])
    }

    let high = 1 - min(0.27, max(-0.12, m.squash)), wide = 1 / sqrt(high)
    let size = V(wide, high, wide)
    var low = Float.infinity
    for c in contacts {
      for s: Float in c[0] == 0 ? [1] : [1, -1] {
        let v = SIMD4(V(c[0] * s, c[1], c[2]) / 768, 1)
        var at = V.zero
        for k in stride(from: 3, to: c.count, by: 2) {
          let j = Int(c[k]) + (s < 0 && c[k] > 15 ? 8 : 0)
          let q = r[j] * v
          at += V(q.x, q.y, q.z) * c[k + 1]
        }
        low = min(low, turn.act(at - keel).y)
      }
    }
    let center = V(m.shift.x + keel.x, m.shift.y + max(0, m.hover) - low * high, m.shift.z + keel.z)
    func column(_ v: V) -> SIMD4<Float> { SIMD4(size * turn.act(v), 0) }
    let hull = M(columns: (column(right), column(up), column(forward), SIMD4(center - size * turn.act(keel), 1)))
    r = r.map { hull * $0 }
    for s: Float in [1, -1] { barbel(&r, p, trail, s, J.side(s) + J.barb, floor, tick) }
    // Field pitches the actor about its mark once more. Take that out.
    let undo = M(Q(angle: -tilt, axis: right))
    return r.map { undo * $0 }
  }

  // At rest the barbels stand up and back. Each link leans on what the
  // head was doing a moment earlier, so a nod runs out to the tip. A link
  // that would enter the ground is lifted until its far end lies on it.
  private static func barbel(_ r: inout [M], _ p: [V], _ trail: [Motion], _ s: Float, _ first: Int, _ floor: Float,
                             _ tick: Float) {
    var parent = r[J.head]
    for k in 0..<5 {
      let m = trail[min(k, trail.count - 1)], next = trail[min(k + 1, trail.count - 1)], lead = s * m.near
      let feel = m.feel + lead * m.feelSplit, coil = m.coil + lead * m.coilSplit
      let swing = soft((next.pitch + next.nod - next.rear * 0.76) - (m.pitch + m.nod - m.rear * 0.76)
        + 0.5 * (next.shift.z - m.shift.z), 0.3)
      let sway = soft(0.5 * (next.roll - m.roll) + 0.6 * ((m.yaw + m.turn) - (next.yaw + next.turn)), 0.3)
      let heave = soft(0.8 * (m.shift.y + m.hover - next.shift.y - next.hover), 0.22)
      let far = Float(k) / 4
      let hum = 0.035 * trail[0].quiver * sin(tick * 0.93 - Float(k) * 1.2 + (s > 0 ? 0 : 1.7)) * (0.3 + far)
      let drift = 0.03 * sin(tick * 0.047 - Float(k) * 0.55 + (s > 0 ? 0 : 2.1)) * (1 - 0.7 * m.limp)
      let front = (k == 0 ? 1.25 : 0.36) * feel - 0.3 * coil * (0.35 + far) + (k == 0 ? 0.55 : 0.26) * m.limp
        + swing + heave + hum + drift
      let out = (k == 0 ? 0.8 : 0.16) * m.splay + 0.24 * coil * far + (k == 0 ? 0.3 : 0.12) * m.limp
      let q = Q(angle: -s * soft(out, 0.95) + sway, axis: forward) * Q(angle: soft(front, k == 0 ? 1.9 : 0.62), axis: right)
      parent = parent * delta(q, p[first + k])
      let end = k < 4 ? p[first + k + 1] : V(s * 0.374, 1.12, 0.923)
      func world(_ v: V) -> V { let a = parent * SIMD4(v, 1); return V(a.x, a.y, a.z) }
      let root = world(p[first + k]), reach = world(end) - root
      let span = length(reach), rise = max(0, floor + 0.012 - root.y - reach.y)
      if rise > 0 {
        let level = max(1e-4, hypotf(reach.x, reach.z))
        let angle = asin(min(0.98, (reach.y + rise) / span)) - atan2f(reach.y, level)
        let axis = V(-reach.z / level, 0, reach.x / level)
        parent = delta(Q(angle: angle, axis: axis), root) * parent
      }
      r[first + k] = parent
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
        case .hydroPump, .waterGun, .waterPulse, .iceBeam, .hyperBeam, .blizzard, .waterSpout, .hydroCannon:
          m.spout(b, stage, w)
        case .earthquake, .magnitude:
          m.quake(b, stage, w)
        case .surf, .muddyWater, .waterfall, .dive:
          m.swim(b, stage, lane, w)
        case .mudSlap, .sandAttack:
          m.sling(b, stage, w)
        case .mudSport:
          m.wallow(b, stage, w)
        case .amnesia:
          m.forget(b, stage, w)
        case .rest, .yawn:
          m.doze(b, stage, w)
        case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .calmMind:
          m.divine(b, stage, w)
        case .tackle, .headbutt, .facade, .strength, .pound, .rockSmash:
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
      // No cheer clock exists after a lost trainer battle. Stay smug.
      let proud = beat.map { smooth($0.impact, 72, 88) } ?? 1
      m.rear += 0.26 * proud
      m.coil += 0.55 * proud
      m.splay += 0.3 * proud
      m.gape += 0.4 * proud
      m.sail -= 0.35 * proud
      m.glide += 0.3 * proud
      busy = max(busy, 0.5 * proud)
    }
    m.idle(tick, 1 - busy)
    m.yaw += (hero ? -0.34 : 0.24) * (1 - busy)
    return (m, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 323, joints.count == 32, joints[0].name == "Hull", joints[J.sail].name == "Sail",
      joints[16].name == "LGill", joints[24].name == "RGill", joints[31].name == "RBarb4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let (now, stage) = sample(event, species, 0)
    // The clock of a move vanishes with its last frame. Let the long parts
    // catch up before that, so nothing snaps when the idle takes over.
    var late: Float = 1
    if event.inBattle, let b = event.shot, !b.knockout {
      let done = b.missed ? smooth(b.age, 126, 143) : b.status ? smooth(b.age, b.statusDuration - 18, b.statusDuration - 2)
        : smooth(b.impact, 24, 36)
      late -= 0.95 * done
    }
    var trail = [now]
    for i in 1..<6 { trail.append(sample(event, species, 3.4 * late * Float(i)).0) }
    // Height of the ground as seen from a lifted actor. Diving may pass it.
    let floor = -stage.lift / max(0.1, stage.scale) + 8 * min(0, stage.lift)
    // The stage turns and pitches the actor again in Field. Take both out,
    // and leave MoveFinish's own turn toward the trainer alone.
    trail[0].shift = Q(angle: -stage.yaw, axis: up).act(now.shift)
    let cheer = event.ally.species == species && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, trail, stage.yaw, stage.tilt + 0.12 * (crouch - spring),
      floor - 0.28 * spring, Float(event.tick))
  }
}
