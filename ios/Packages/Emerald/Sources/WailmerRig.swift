import simd

// Regular 320 is Emerald 313. The skin is one continuous surface, including
// the backs of the teeth, the tongue and the root of each four-lobed paddle.
enum WailmerRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    let near: Float
    var shift = V.zero
    var pitch: Float = 0
    var yaw: Float = 0
    var bank: Float = 0
    var spin: Float = 0
    var squash: Float = 0
    var dent: Float = 0
    var swell: Float = 0
    var ripple: Float = 0
    var gape: Float = 0
    var tongue: Float = 0
    var squint: Float = 0
    var glance: Float = 0

    // Height at the socket, difference between the paddles, sweep aft,
    // pitch of the leading edge, wrist bend and trailing-edge lag.
    var lift: Float = -0.16
    var split: Float = 0
    var sweep: Float = 0
    var feather: Float = 0
    var bend: Float = -0.08
    var trail: Float = 0
    var slack: Float = 0

    // Inspect the other fighter, paddle once with the far fin, then gulp
    // air and bounce on the belly. The second, much smaller bounce lets
    // the tips slap down after the torso has already changed direction.
    mutating func idle(_ tick: Int, _ w: Float) {
      let t = Float((tick + (near < 0 ? 117 : 0)) % 339)
      let look = pulse(t, 11, 19, 74, 97) - 0.53 * pulse(t, 103, 110, 131, 151)
      let lean = pulse(t, 17, 53, 67, 111)
      let scoop = pulse(t, 57, 73, 77, 104)
      let drift = pulse(t, 81, 112, 128, 174)
      let draw = pulse(t, 146, 186, 191, 214)
      let duck = pulse(t, 185, 205, 207, 214)
      let jump = arc(t, 211, 246)
      let pat = arc(t, 251, 265)
      let catchUp = pulse(t, 220, 237, 243, 257)
      let land = pulse(t, 242, 248, 249, 256) + 0.42 * pulse(t, 263, 267, 268, 279)
      let wag = pulse(t, 263, 277, 281, 300) - 0.43 * pulse(t, 284, 298, 302, 327)
      let breath = sin(Float(tick % 174) * (2 * .pi / 174))
      let list = near * (0.13 * lean - 0.093 * drift + 0.048 * wag)
      let nod = -0.084 * lean + 0.068 * drift - 0.103 * draw + 0.16 * duck
      bank += w * (list - near * 0.147 * jump)
      pitch += w * (nod - 0.18 * jump + 0.134 * catchUp + 0.035 * breath)
      yaw += w * near * (0.31 * lean - 0.15 * drift + 0.27 * jump - 0.11 * pat)
      shift += w * V(-list, 0.28 * jump + 0.062 * pat, nod * 0.9 + 0.037 * breath)
      squash += w * (0.103 * duck - 0.054 * jump + 0.142 * land - 0.029 * pat - 0.021 * breath)
      swell += w * (0.039 * draw + 0.009 * breath)
      ripple += w * (0.22 * breath + 0.47 * scoop - 0.79 * jump + land)
      gape += w * (0.054 + 0.036 * breath + 0.17 * lean + 0.53 * draw + 0.32 * jump)
      tongue += w * (0.42 * draw + 0.63 * catchUp)
      glance += w * near * (look + 0.39 * draw)
      squint += w * (0.28 * drift + 0.37 * duck + 0.54 * land - 0.21 * lean)
      lift += w * (0.13 * breath + 0.36 * draw - 0.42 * jump + 0.75 * catchUp - 0.20 * pat)
      split += w * (0.27 * lean - 0.49 * scoop + 0.19 * drift + 0.27 * wag)
      sweep += w * (0.05 * scoop - 0.081 * draw + 0.11 * jump)
      feather += w * (0.094 * draw - 0.14 * catchUp + 0.11 * wag)
      bend += w * (0.19 * scoop - 0.27 * draw + 0.44 * jump - 0.36 * catchUp + 0.28 * land)
      trail += w * (0.36 * lean - 0.53 * scoop + 0.71 * jump - 0.65 * land)
    }

    // The ROM can hold the announcement for several seconds. Keep the
    // chin on target while the leading fin sculls and the other catches
    // up. Only these small balancing motions run on the display clock.
    mutating func wait(_ tick: Int, _ w: Float, casting: Bool) {
      let t = Float((tick + (near < 0 ? 46 : 0)) % 137)
      let pull = pulse(t, 4, 25, 29, 54)
      let flick = pulse(t, 22, 39, 43, 61)
      let catchUp = pulse(t, 49, 85, 91, 126)
      let flutter = pulse(t, 87, 93, 94, 108) - 0.6 * pulse(t, 99, 105, 106, 119)
      let heave = (pull - 0.6 * catchUp) * w
      split += 0.21 * heave
      lift += 0.085 * (flick - catchUp) * w
      bend += 0.13 * (flick - pull + flutter) * w
      trail += 0.37 * (catchUp - flick + flutter) * w
      ripple += 0.44 * heave
      if !casting {
        bank -= near * 0.036 * heave
        squash += 0.021 * heave
        squint += 0.24 * flutter * w
        gape += 0.16 * catchUp * w
      }
    }

    mutating func arrive(_ t: Float, _ end: Float) {
      let unfurl = smooth(t, -20, -3)
      let thump = pulse(t, -3, 1, 2, end)
      let spread = pulse(t, -14, -3, 0, end)
      pitch += 0.46 * (1 - unfurl) - 0.14 * spread + 0.12 * thump
      yaw += near * (0.74 * (1 - unfurl) - 0.26 * spread)
      squash += 0.18 * thump - 0.062 * spread
      lift += 0.82 * spread - 0.35 * (1 - unfurl)
      bend += 0.39 * thump - 0.33 * spread
      gape += 0.63 * spread
      ripple -= 0.86 * thump
    }

    // Load on the back of the barrel, push off with both fins, then let
    // the broad forehead take the blow. Reserve the last gap for contact.
    mutating func ram(_ b: BattleBeat, _ lane: V, _ w: Float) {
      let butt = b.move == .headbutt
      let t = b.performanceAge
      let h = b.impact - (butt ? 6 : 0)
      let hold = w * (1 - smooth(h, 0, 9))
      let load = (butt ? pulse(t, 5, 24, 28, 51) : pulse(t, 16, 71, 84, 112)) * hold
      let launch = smooth(t, butt ? 26 : 89, butt ? 61 : 165)
      let soar = arc(t, 99, 169) * hold * (butt ? 0 : 1)
      let ready = launch * hold
      let fire = smooth(b.contact ?? 0, 0, butt ? 6 : near > 0 ? 5 : 3)
      let hit = pulse(h, 0, 2, 4, 10)
      let rebound = arc(h, 6, butt ? 21 : 29)
      let drop = butt ? pulse(h, 19, 22, 23, 30) : pulse(h, 26, 30, 31, 37)
      let approach = (0.49 * launch - 0.18 * load) * w
      let reach = approach + (0.91 - approach) * fire + 0.195 * hit
      let stay = 1 - smooth(h, 6, butt ? 21 : 29)
      shift.z += reach * stay - lane.z
      shift.x += near * (0.107 * load - 0.15 * rebound) - lane.x * (b.missed ? 0 : 1)
      shift.y += 0.43 * soar + 0.27 * rebound + 0.12 * fire * (1 - fire)
      yaw += near * (0.34 * load - 0.23 * soar + 0.26 * rebound)
      pitch += -0.23 * load - 0.16 * soar + (butt ? 0.29 : 0.19) * ready
      pitch += 0.23 * hit - 0.31 * rebound + 0.126 * drop
      bank += near * (0.12 * load - 0.19 * soar + 0.15 * hit - 0.11 * rebound)
      squash += 0.153 * load - 0.072 * soar - 0.077 * hit + 0.159 * drop
      dent += 0.169 * hit - 0.061 * soar - 0.08 * rebound
      ripple += -load + 0.59 * soar - hit + pulse(h, 4, 8, 9, 17)
      lift += 0.69 * load - 0.40 * soar + 0.18 * ready + 0.74 * hit - 0.26 * rebound
      split += 0.24 * soar - 0.29 * rebound
      sweep += 0.148 * ready - 0.108 * hit
      bend += -0.33 * load + 0.38 * soar - 0.43 * hit + 0.36 * drop
      trail += 0.9 * ready - 0.65 * hit
      squint += 0.32 * ready + 0.69 * hit + 0.29 * drop
      gape += 0.38 * load + 0.52 * rebound
    }

    // Match the crown of the Rollout shell. Field's pivot is on the
    // floor, so remove the orbit of that pivot while spinning at the core.
    mutating func roll(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge
      let h = b.missed ? min(37, max(0, (t - 65) * 1.23)) : b.impact
      let coil = pulse(t, 3, 23, 26, 44) * w * (1 - smooth(h, 0, 5))
      let tuck = min(1, (1 - stage.scale) / 0.46)
      let toss = arc(h, 9, 27)
      let crack = b.missed ? 0 : pulse(h, 7, 9, 9, 14)
      let plant = pulse(h, 24, 28, 29, 37)
      let run = smooth(t, 31, b.missed ? 65 : 92)
      let drive = smooth(h, 0, 7)
      let unwind = smooth(h, 9, 27)
      spin += (2 * .pi * run + 1.14 * drive) * (1 - unwind)
      pitch += 0.29 * crack - 0.17 * coil + 0.091 * plant
      bank += near * (0.136 * coil + 0.19 * toss) * (1 - tuck)
      yaw -= 0.22 * near * coil
      let air = 0.17 * arc(t, 24, 49) + 0.078 * arc(t, 49, 65)
      shift.y += air * (1 - drive) + 0.42 * toss
      shift.z += 0.36 * sin(stage.tilt) * tuck * stage.scale
      squash += 0.137 * coil + 0.163 * plant
      dent += 0.131 * crack
      lift -= 0.42 * tuck
      sweep += 0.13 * tuck
      bend -= 0.58 * tuck
      feather += 0.095 * tuck
      trail += 0.94 * tuck
      squint += 0.51 * tuck
      gape += 0.36 * toss
    }

    // Water Gun and Hydro Pump issue from the low aquatic socket in
    // BattleInk. Tip forward over the pleats, part the teeth and collapse
    // the throat on the stream. Water Pulse expels three separate rings.
    mutating func spout(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let h = b.impact
      let pump = b.move == .hydroPump
      let rings = b.move == .waterPulse
      let ice = b.move == .iceBeam || b.move == .blizzard
      let fire: Float = rings ? 52 : ice ? 57 : pump ? 60 : 63
      let wait = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 2, 17, 19, 32) * wait
      let fill = pulse(t, 14, fire - 17, fire - 13, fire) * wait
      let push = smooth(t, fire - 14, fire + 4) * wait
      let jet = (push + smooth(h, 0, 7)) * (1 - smooth(h, 11, 23))
      let aim = min(1, jet + 0.24 * fill)
      let slam = pulse(t, fire - 3, fire + 2, fire + 4, fire + 16) * wait
      let time = t + max(0, h)
      var kick = (pump ? cos((time - 60) * 0.46) : sin((time - 63) * 0.31)) * jet
      if rings {
        kick = 0
        for i in 0..<3 {
          let a = t - 5 * Float(i)
          kick += pulse(a, 52, 54, 54, 58) * wait * (0.75 + 0.125 * Float(i))
        }
      }
      let ram = pulse(h, 0, 4, 6, 12)
      let back = arc(h, 14, 30)
      let gulp = pulse(h, 21, 26, 27, 35)
      let force: Float = pump ? 1 : rings ? 0.86 : 0.77
      let wash = b.move == .blizzard ? sin((time - 88) * 0.14) * jet : 0
      pitch += 0.139 * dip - 0.22 * fill - 0.25 * back + 0.115 * gulp
      pitch += (ice ? 0.315 : 0.536) * jet + 0.017 * slam - 0.009 * kick
      bank += near * (0.141 * fill - 0.12 * back + 0.18 * wash)
      yaw += (1 - aim) * (stage.yaw + near * 0.125 * fill) + 0.19 * wash
      shift.z += 0.093 * dip - 0.156 * fill - 0.275 * jet - 0.015 * kick
      shift.y += 0.166 * back
      squash += 0.108 * dip - 0.08 * fill + (ice ? 0.165 : 0.269) * jet + 0.11 * gulp
      dent += 0.196 * jet + 0.023 * slam + 0.022 * kick
      swell += 0.072 * force * fill - 0.04 * jet
      ripple += 0.36 * dip + 0.83 * fill - slam - 0.49 * kick + 0.57 * back
      lift += -0.27 * dip + 0.74 * fill - 0.16 * jet + 0.081 * kick + 0.33 * back
      split += 0.12 * fill + 0.41 * wash
      sweep += -0.105 * fill + 0.12 * jet
      bend += -0.37 * fill + 0.27 * slam + 0.094 * kick - 0.31 * back
      feather -= 0.116 * fill + 0.074 * jet
      trail += 0.64 * fill - 0.75 * jet + 0.36 * kick
      gape += 0.62 * fill + (0.94 + 0.06 * force) * jet + 0.04 * kick + 0.15 * ram
      tongue += 0.48 * fill - 0.89 * jet + gulp
      squint += 0.31 * dip - 0.18 * fill + 0.27 * jet + 0.19 * ram + 0.43 * gulp
    }

    mutating func surf(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let h = b.impact
      let hold = w * (1 - smooth(h, 0, 7))
      let dip = pulse(t, 4, 26, 29, 48) * hold
      let ride = pulse(t, 23, 61, 66, 97) * hold
      let cut = pulse(t, 51, 77, 79, 95) * hold
      let slap = pulse(t, 88, 98, 100, 116) * hold
      let sail = smooth(t, 70, 102) * hold
      let send = pulse(h, 0, 4, 6, 15)
      let hop = arc(h, 13, 29)
      let land = pulse(h, 26, 30, 31, 37)
      let rudder = near * (0.19 * dip - 0.32 * ride + 0.52 * cut - 0.13 * send)
      yaw += stage.yaw + rudder
      pitch += 0.19 * dip - 0.36 * ride + 0.42 * cut + 0.13 * slap + 0.23 * send - 0.25 * hop
      bank += near * (0.13 * dip - 0.37 * ride + 0.50 * cut - 0.08 * sail + 0.18 * hop)
      shift.y += 0.59 * ride + 0.29 * cut + 0.21 * hop
      shift.z -= 0.16 * ride + 0.12 * send
      squash += 0.16 * dip - 0.085 * ride + 0.19 * slap + 0.083 * send + 0.12 * land
      ripple += -0.91 * dip + ride - 0.73 * slap + 0.53 * hop
      lift += 0.52 * dip - 0.15 * ride + 0.64 * slap + 0.36 * hop
      split += 0.58 * ride - 0.68 * cut + 0.29 * sail - 0.43 * send
      bend += -0.45 * dip + 0.28 * ride - 0.33 * slap + 0.38 * send
      feather += 0.137 * ride - 0.158 * cut
      trail += ride - cut + 0.76 * slap
      gape += 0.26 * dip + 0.86 * ride + 0.18 * sail + 0.66 * send
      tongue += ride - 0.61 * cut
      squint += 0.42 * dip - 0.18 * ride + 0.58 * slap
    }

    // A rain call is three flipper slaps and a breach. Earthquake saves
    // the entire animal for one belly flop at the fault's first stamp.
    mutating func breach(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let rain = b.move == .rainDance
      let t = b.age
      let h = b.impact
      let hold = w * (1 - smooth(h, 0, 9))
      let prep = pulse(t, 2, 15, 17, rain ? 24 : 32) * hold
      let first = rain ? arc(t, 16, 32) * hold : 0
      let second = rain ? arc(t, 40, 62) * hold : 0
      let jump = (rain ? arc(t, 70, 99) : arc(t, 24, 54)) * hold
      let drop = (rain ? pulse(t, 95, 102, 105, 120) : pulse(t, 50, 56, 59, 74)) * hold
      let drum = rain ? (0.68 * pulse(t, 29, 34, 35, 43) + pulse(t, 59, 65, 67, 75)) * hold : 0
      let call = rain ? pulse(t, 110, 132, 139, 161) * hold : pulse(h, 0, 5, 7, 17)
      let pat = rain ? arc(t, 153, 174) * hold : arc(h, 14, 29)
      let reach = rain ? smooth(t, 79, 97) : smooth(t, 35, 52)
      let beat = first + second
      shift.y += 0.17 * first + 0.29 * second + (rain ? 0.57 : 0.72) * jump + 0.12 * pat
      pitch += 0.17 * prep + (0.68 * reach - 0.39) * jump + 0.14 * drop - 0.24 * call
      bank += near * (0.24 * (first - second) + 0.24 * jump - 0.083 * drop)
      yaw += stage.yaw + near * 0.29 * jump
      squash += 0.163 * prep + 0.12 * drum - 0.084 * jump + 0.23 * drop - 0.042 * call
      swell += 0.052 * call
      ripple += -0.68 * prep + jump - drop
      lift += 0.31 * prep + 0.26 * beat + (1.13 * reach - 0.27) * jump + 0.62 * drop - 0.31 * call
      split += 0.55 * (first - second)
      bend += -0.34 * prep - 0.41 * drum + 0.49 * jump - 0.45 * drop
      trail += first - second + jump - 0.57 * drop
      gape += 0.34 * beat + 0.73 * jump + 0.88 * call
      squint += 0.31 * drum + 0.64 * drop + 0.32 * prep
    }

    mutating func perform(_ b: BattleBeat, _ stage: Pose, _ lane: V, _ w: Float) {
      let t = b.age
      let h = b.impact
      let hold = w * (1 - smooth(h, 0, 13))
      let fold = b.move == .defenseCurl || b.move == .protect
      let flail = b.move == .flail
      let call = b.move == .growl || b.move == .roar || b.move == .supersonic
      let draw = pulse(t, 4, 32, 39, 61) * hold
      let show = max(b.force, pulse(t, 29, 68, 108, 171)) * hold
      let hit = pulse(h, 0, 5, 7, 15)
      let power = min(1, show + hit)
      let kick = arc(h, 10, 29)
      let press = max(0, stage.action.x) * w
      yaw += stage.yaw
      pitch += 0.76 * stage.tilt + 0.126 * draw - 0.15 * kick
      bank += stage.action.z + near * (0.17 * draw - 0.09 * hit)
      squash += 0.47 * press + 0.08 * draw + 0.081 * b.landing
      swell += (fold ? 0.066 : 0.027) * power
      ripple += draw - 0.71 * hit
      squint += 0.43 * draw + 0.26 * power
      if fold {
        lift -= 0.43 * power
        sweep += 0.121 * power
        bend -= 0.52 * power
        feather += 0.12 * power
        trail += 0.65 * power
      } else if flail {
        let whip = (arc(t, 17, 43) - arc(t, 48, 69) + arc(t, 96, 119)) * hold
        let slap = pulse(h, 3, 8, 10, 18)
        split += 0.76 * whip - 0.67 * slap
        lift += 0.32 * power + 0.27 * slap
        bend -= 0.55 * abs(whip) + 0.38 * slap
        trail += whip + 0.82 * slap
        gape += 0.66 * abs(whip) + 0.72 * slap
        shift.z -= 0.39 * lane.z
      } else {
        var voice: Float = 0
        if call {
          for i in 0..<3 {
            voice += pulse(t - 24 * Float(i), 53, 60, 64, 76) * hold
          }
        }
        gape += 0.17 * draw + (call ? 0.47 : 0.66) * power + 0.49 * voice
        tongue += 0.42 * power + 0.63 * voice
        squash -= 0.059 * voice
        pitch -= 0.083 * voice
        lift += 0.58 * draw - 0.14 * power + 0.35 * kick
        split += 0.31 * power
        bend += 0.26 * voice - 0.35 * draw + 0.36 * hit
        if !b.ranged { shift.z -= 0.39 * lane.z }
      }
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age
      let h = b.impact
      if b.missed {
        let sidestep = pulse(t, 49, 85, 96, 138)
        let slip = arc(t, 48, 95)
        pitch -= 0.21 * sidestep
        yaw += stage.yaw
        bank -= near * 0.24 * slip
        split += 0.62 * slip - 0.31 * sidestep
        bend += 0.46 * slip
        gape += 0.38 * sidestep
        squash += 0.127 * pulse(t, 91, 96, 97, 109)
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 7))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let crush = b.move == .rockTomb || b.move == .pound || b.move == .earthquake
      // Use the actual flash and lift envelopes: Rollout hits at seven,
      // a wave needs time to cross, and repeated blows arrive separately.
      let shock = min(1, 3.6 * stage.flash) * smooth(h, 0, 2) * (1 - smooth(h, 27, 33))
      let tossed = min(1, stage.lift * 4) * smooth(h, 0, 6) * (1 - smooth(h, 25, 36))
      let release = 1 - smooth(h, 27, 37)
      let catchUp = pulse(h, 12, 17, 18, 24)
      let land = pulse(h, 30, 35, 35, 37)
      let shudder = sin((t + max(h, 0)) * 0.56) * strain
      let rear = pulse(h, 4, 9, 11, 19)
      pitch += 0.12 * brace + 0.71 * stage.tilt * release + (crush ? 0.16 : -0.18) * shock
      pitch += 0.082 * catchUp - 0.086 * strain
      yaw += stage.yaw + near * (0.16 * brace + 0.24 * shock - 0.16 * catchUp)
      bank += 0.65 * stage.action.z * release + near * (0.17 * shock - 0.11 * catchUp + 0.067 * shudder)
      squash += 0.073 * brace + 0.109 * strain + (crush ? 0.18 : -0.042) * shock
      squash += 0.127 * catchUp + 0.096 * land
      dent += (crush ? 0.04 : 0.187) * shock - 0.07 * rear
      ripple += 0.37 * shudder - 0.91 * shock + rear - 0.59 * catchUp
      lift += 0.33 * brace - 0.29 * shock + 0.78 * rear - 0.33 * catchUp + 0.23 * land
      split += 0.39 * shock + 0.21 * shudder - 0.19 * tossed
      bend += -0.25 * brace + 0.51 * shock - 0.43 * rear + 0.26 * catchUp
      trail += -0.61 * shock + 0.83 * rear - 0.49 * tossed
      gape += 0.32 * strain + 0.74 * shock + 0.36 * tossed
      tongue += 0.78 * rear
      squint += 0.27 * brace + 0.4 * strain + 0.59 * shock + 0.25 * tossed
      if b.knockout {
        // The near paddle fails to catch the roll. One last shudder,
        // then the far paddle sags and all breathing stops before recall.
        let k = b.move == .vitalThrow ? h - 9 : h
        let fall = smooth(k, 10, 29)
        slack = fall
        shift.y -= stage.lift * smooth(k, 17, 27) * (1 - smooth(k, 33, 45))
        let tip = pulse(k, 21, 28, 29, 36)
        let sigh = pulse(k, 27, 34, 35, 46)
        yaw += (near * (near < 0 ? 1.16 : 0.77) - yaw) * fall
        pitch += (0.201 + 0.103 * tip - pitch) * fall
        bank += (-near * (0.265 + 0.061 * tip) - bank) * fall
        squash += (0.227 + 0.059 * tip - squash) * fall
        dent *= 1 - fall
        ripple *= 1 - fall
        shift.x += near * 0.21 * fall
        lift += (-0.93 + 0.22 * tip - lift) * fall
        split += (-0.11 + 0.11 * sigh - split) * fall
        bend += (-0.23 - 0.14 * sigh - bend) * fall
        gape += (0.23 + 0.39 * sigh - gape) * fall
        squint += (0.17 - squint) * fall
      }
    }

    mutating func celebrate(_ t: Float, staged: Bool) {
      let squeeze = pulse(t, 0, 10, 11, 15)
      let leap = arc(t, 13, 39)
      let flap = pulse(t, 17, 29, 33, 43)
      let pat = arc(t, 44, 59)
      let slap = pulse(t, 36, 40, 41, 48) + 0.48 * pulse(t, 56, 60, 61, 68)
      let grin = pulse(t, 10, 22, 49, 76)
      let wave = pulse(t, 38, 49, 53, 72)
      shift.y += (staged ? 0.18 : 0.46) * leap + 0.13 * pat
      yaw += near * (0.32 * squeeze + (staged ? 0.19 : 0.62) * grin - 0.31 * pat)
      bank += near * (0.29 * leap - 0.14 * flap - 0.16 * pat)
      pitch += 0.15 * squeeze - 0.35 * leap + 0.21 * flap - 0.19 * wave
      squash += 0.171 * squeeze - 0.079 * leap + 0.185 * slap - 0.063 * pat
      swell += 0.043 * grin
      ripple += -squeeze + 0.89 * leap - slap + 0.77 * pat
      lift += 0.39 * squeeze - 0.54 * leap + 1.03 * flap + 0.41 * wave
      split += 0.41 * wave + 0.21 * leap
      bend += -0.26 * squeeze + 0.49 * leap - 0.35 * flap + 0.37 * slap
      trail += -0.67 * leap + 0.85 * flap - 0.74 * pat
      gape += 0.83 * grin + 0.29 * pat - 0.35 * slap
      tongue += 0.83 * leap + 0.69 * pat
      squint += 0.42 * squeeze + 0.47 * slap - 0.13 * grin
    }
  }

  private static func delta(_ q: Q, _ pivot: V, _ shift: V = .zero) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(pivot - q.act(pivot) + shift, 1)
    return m
  }

  private static func skin(_ joints: [RescueJoint], _ m: Motion, _ tilt: Float) -> [M] {
    let pivot = joints[0].pivot
    let bank = max(-0.34, min(0.34, m.bank))
    let pitch = max(-0.398, min(0.55, m.pitch))
    let heading = Q(angle: m.yaw, axis: up)
    let turn = heading * Q(angle: pitch + m.spin, axis: right) * Q(angle: bank, axis: forward)
    // Compress normal to the ground only after the roll. Let the sides
    // take the displaced volume. The intake itself changes volume.
    let high = 1 - min(0.29, max(-0.14, m.squash))
    let deep = 1 - m.dent
    let size = V(1 / sqrt(high * deep), high / sqrt(deep), deep / sqrt(high)) * (1 + m.swell)
    let bottom = joints.surface.reach(
      0...3, from: pivot, toward: turn.inverse.act(-up), or: pivot.y)
    let center = m.shift + up * (size.y * bottom)
    let undo = Q(angle: -tilt, axis: right)
    func column(_ v: V) -> SIMD4<Float> { SIMD4(undo.act(size * turn.act(v)), 0) }
    let origin = undo.act(center - size * turn.act(pivot))
    let body = M(columns: (column(right), column(up), column(forward), SIMD4(origin, 1)))
    var result = Array(repeating: body, count: joints.count)
    func offset(_ joint: Int, _ amount: V) {
      result[joint].columns.3 += body * SIMD4(amount / 768, 0)
    }

    // Displacements in packed units. Keep a little daylight between the
    // lips, and pull the buried ends of the tooth strip clear of the hinge.
    let gap = min(1, max(0, m.gape))
    offset(1, V(0, -27 - 238 * gap, 21 * gap))
    result[2] = result[1] * delta(Q(angle: -0.23 * m.tongue, axis: right), joints[2].pivot)
    offset(3, V(0, 14 + 52 * gap, -7 * gap))
    offset(10, V(-21 * m.bank, 38 * m.ripple, 43 * m.ripple))
    for s: Float in [1, -1] {
      let i = s > 0 ? 0 : 1
      offset(4 + i, V(-128 * s, 84, -68))
      offset(8 + i, V(s * (44 * gap + 24 * m.ripple), -19 * gap, 38 * gap + 22 * m.ripple))

      // Tilt the little eye bead on its local tangent plane. UV expression
      // changes (blink, focus and shut) remain entirely with Encounter.
      let eye = 6 + i
      let tangent = normalize(V(0.4 * s, -0.81, 1.05))
      let focus = min(0.53, max(-0.24, m.squint + 0.11 * s * m.glance))
      let aim = V(s * 1.24, -0.13, -0.57) * (s * 12 * m.glance)
      var lid = matrix_identity_float4x4
      let d = SIMD4(tangent * (focus / 0.35), 0)
      lid.columns.0 -= d * tangent.x
      lid.columns.1 -= d * tangent.y
      lid.columns.2 -= d * tangent.z
      lid.columns.3 += d * dot(tangent, joints[eye].pivot) + SIMD4(aim / (0.35 * 768), 0)
      result[eye] = body * lid
      paddle(&result, joints, m, s, bank, pitch)
    }
    return result
  }

  private static func paddle(
    _ result: inout [M], _ joints: [RescueJoint], _ m: Motion, _ s: Float,
    _ bank: Float, _ pitch: Float
  ) {
    let first = s > 0 ? 11 : 17
    let lead = s * m.near
    let hinge = normalize(V(0.22 * s, 0, 1))
    let span = normalize(V(s, 0, -0.22))
    // The low paddle feathers up as the weight rolls onto that side.
    let floor = max(0, -s * bank) + 0.27 * max(0, -pitch)
    let low = -0.69 + 0.93 * floor
    let rise = max(low - (low + 0.94) * m.slack, min(0.88, m.lift + lead * m.split))
    let sweep = min(0.17, max(-0.136, m.sweep - 0.066 * lead * m.split))
    let shoulder = Q(angle: s * rise, axis: hinge) * Q(angle: s * sweep, axis: up)
    let cup = max(-0.59, min(0.57, m.bend - 0.22 * lead * m.split + 0.64 * floor * (1 - m.slack)))
    let twist = m.feather + 0.093 * lead * m.split
    let wrist = Q(angle: s * cup, axis: hinge) * Q(angle: s * twist, axis: span)
    // As the barrel goes slack the whole socket settles over the flank.
    // Lowering just the blade here would fold its underside into the rib.
    let sag = V(s * 0.135, -0.295, 0) * m.slack
    result[first] = result[0] * delta(shoulder, joints[first].pivot, sag)
    result[first + 1] = result[first] * delta(wrist, joints[first + 1].pivot)
    for i in 0..<4 {
      let j = first + 2 + i
      let edge = Float(i) / 3
      let drag = m.trail * (0.34 * edge - 0.09) + 0.45 * cup - 0.084 * rise
      let fan = (edge - 0.5) * (0.144 * m.gape + 0.087 * abs(m.split))
      let curl = Q(angle: s * drag, axis: hinge) * Q(angle: s * fan, axis: up)
      result[j] = result[first + 1] * delta(curl, joints[j].pivot)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 313, joints.count == 23, joints[0].name == "Barrel",
      joints[3].name == "Crown", joints[11].name == "LArm", joints[22].name == "RRay3"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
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
      let commit = smooth(b.contact ?? 0, 0, 3)
      busy = max(smooth(b.age, 0, 18) * w, commit) * (1 - smooth(b.impact, 20, 37))
      if !b.missed && !b.status && b.move != .rollout {
        let hold = smooth(b.age, 115, 174) * w * (1 - smooth(b.impact, 0, 7))
        m.wait(event.tick, hold, casting: b.side == side && b.ranged)
      }
      if b.side == side {
        // Replace the sole-pivot clearance of land animals with the
        // barrel's own support. Retain authored stage travel and recall.
        switch b.move {
        case .tackle, .headbutt:
          m.ram(b, lane, w)
        case .rollout:
          m.roll(b, stage, w)
        case .hydroPump, .waterGun, .waterPulse, .iceBeam, .blizzard, .hyperBeam:
          m.spout(b, stage, w)
        case .surf:
          m.surf(b, stage, w)
        case .rainDance, .earthquake:
          m.breach(b, stage, w)
        default:
          m.perform(b, stage, lane, w)
          m.shift.y += stage.lift
        }
        m.shift.y = (m.shift.y - stage.lift) / max(0.1, stage.scale)
        if b.knockout && (!hero || event.finish == nil) {
          victory = max(0, (b.impact - 35) * 1.5)
          busy = max(busy, pulse(b.impact, 16, 24, 42, 51))
        }
      } else if !b.targetsSelf {
        m.react(b, stage, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        m.yaw += stage.yaw
        busy = 0
      }
    } else if event.inBattle {
      let t = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
      let end: Float = hero ? 7 : 23
      if t >= -27 && t < end {
        m.arrive(t, end)
        busy = 1 - smooth(t, 0, end)
      }
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 58, 80))
    }
    // A lost trainer battle has no ally cheer clock. Hold the winner's
    // head up through the result page, even on a restore after the KO.
    if !hero && event.inBattle && event.finish?.won == false {
      let proud = beat.map { smooth($0.impact, 67, 87) } ?? 1
      m.lift += 0.36 * proud
      m.split += 0.29 * proud
      m.pitch -= 0.15 * proud
      m.gape += 0.37 * proud
      m.yaw += 0.32 * proud
      busy = max(busy, 0.52 * proud)
    }
    m.idle(event.tick, 1 - busy)
    m.yaw += (hero ? -0.38 : 0.17) * (1 - busy)
    // Counter the extra pitch applied about y=0 in Field.metal. Leave
    // MoveFinish's turn toward the trainer and its spring on the stage.
    m.yaw -= stage.yaw
    m.shift = Q(angle: -stage.yaw, axis: up).act(m.shift)
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    return skin(joints, m, stage.tilt + 0.12 * (crouch - spring))
  }
}
