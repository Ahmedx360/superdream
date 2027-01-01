import simd

// Xatu's bind faces +Z. Compose in the attack lane, with positive lateral
// displacements, banks and turns on the camera side, then mirror once.
enum XatuRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ angles: V) -> Q {
    Q(angle: angles.y, axis: y) * Q(angle: angles.x, axis: x) * Q(angle: angles.z, axis: z)
  }

  private static func place(_ pivot: V, _ q: Q, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // These cues travel after the HP edge. Match the extra approach time
  // in MoveGale, MoveSoar, MoveFeather and MoveFlurry on short announcements.
  private static func delay(_ b: BattleBeat) -> Float {
    let t = b.performanceAge
    switch b.move {
    case .peck:
      let ready = smooth(t, 26, 73) * (1 - smooth(t, 225, 263))
      return 4 + (7 * (1 - ready)).rounded()
    case .fly:
      let ready = smooth(t, 27, 69) * (1 - smooth(t, 215, 262))
      return 8 + (5 * (1 - ready)).rounded()
    case .wingAttack, .aerialAce:
      let ace = b.move == .aerialAce
      let ready = smooth(t, 20, ace ? 68 : 88) * (1 - smooth(t, 216, 263))
      return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
    case .pursuit, .furyCutter:
      let hunt = b.move == .pursuit
      let ready = smooth(t, 32, hunt ? 81 : 69) * (1 - smooth(b.age, 211, 262))
      return (hunt ? 7 : 6) + 3 * (1 - ready)
    case .scratch, .cut:
      let cut = b.move == .cut
      let ready = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready)
    case .leafBlade, .karateChop:
      let leaf = b.move == .leafBlade
      let wind = 1 - smooth(b.age, leaf ? 221 : 220, 263)
      let ready = smooth(t, leaf ? 103 : 96, leaf ? 170 : 165) * wind * wind
      return (leaf ? 3 : 4) + (3 * (1 - ready)).rounded()
    case .bite: return 4
    case .poisonSting, .facade, .futureSight: return 7
    case .headbutt: return 6
    case .psychic: return 8
    default: return 0
    }
  }

  private struct Motion {
    var travel = V.zero
    var shift = V.zero
    var body = V.zero
    var nod = V.zero
    var look = V(0.10, 0, 0)
    var blink: Float = 0
    var focus: Float = 0
    // Lift, forward sweep, turn of the striped edge. Split adds to the
    // near wing and subtracts from the far one. Bend trails the shoulder.
    var wings = V.zero, split = V.zero
    var bend: Float = 0
    var crest = V.zero
    var trail: Float = 0
    var train: Float = 0
    var tuck: Float = 0
    var step: Float = 0
    var fall: Float = 0
    var lock: Float = 0
    var mark = V(0, 0.54, 2.155)
    var blade: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 481)
      // A long watch, a snap to the horizon and a slower return. Keep
      // the bill level as the weight rolls over the supporting ankle.
      let sight = pulse(t, 53, 61, 112, 127)
      let check = pulse(t, 116, 124, 140, 162)
      let cant = pulse(t, 76, 89, 104, 119)
      let peer = pulse(t, 250, 270, 293, 318)
      let transfer = pulse(t, 226, 251, 301, 337)
      let settle = pulse(t, 308, 320, 324, 353)
      let rustle = pulse(t, 375, 391, 393, 427)
      let shake = pulse(t, 388, 397, 404, 421) * sin((t - 388) * 0.56)
      let breath = sin(Float(tick) * 0.035)
      let drift = sin(Float(tick) * 0.035 - 0.87)
      shift = V(-0.071 * transfer, -0.011 + 0.009 * breath - 0.038 * settle, 0.018 * peer) * quiet
      body = V(0.016 * drift + 0.066 * peer, 0.109 * sight, 0.049 * transfer) * quiet
      nod = V(0.11 * peer - 0.037 * breath, 0.11 * sight, -0.076 * cant) * quiet
      look += V(-0.17 * sight + 0.115 * check, 0.64 * sight - 0.29 * check, -0.42 * cant) * quiet
      look += V(0.30 * peer - 0.11 * settle, -0.44 * peer, 0.26 * peer + 0.068 * shake) * quiet
      let shut = pulse(t, 46, 50, 53, 59) + pulse(t, 172, 177, 184, 193)
      blink = (shut + pulse(t, 298, 301, 303, 309) + 0.78 * pulse(t, 311, 314, 314, 319)) * quiet
      focus = (0.35 * cant + 0.29 * peer) * quiet
      step = pulse(t, 251, 272, 288, 317) * quiet
      wings = V(0.29 * rustle, 0.09 * rustle, 0.08 * shake) * quiet
      split.x = (0.086 * transfer + 0.12 * rustle + 0.082 * shake) * quiet
      bend = (0.16 * settle - 0.21 * rustle + 0.17 * shake) * quiet
      let after = pulse(t, 65, 86, 125, 155) - pulse(t, 139, 154, 159, 193)
      crest = V(0.045 * drift + 0.15 * rustle, 0.18 * after, 0.10 * peer) * quiet
      trail = (0.14 * cant - 0.12 * settle + 0.15 * shake) * quiet
      train = (0.047 * transfer - 0.036 * settle) * quiet
    }

    mutating func emerge(_ t: Float, _ end: Float) {
      let open = pulse(t, 0, 10, end - 4, end + 14)
      let land = pulse(t, end - 6, end + 2, end + 4, end + 16)
      let settle = pulse(t, end + 4, end + 15, end + 19, end + 36)
      wings += V(1.83, -0.15, -0.26) * open + V(0.24, 0.25, 0) * land
      split.x += 0.25 * open
      bend += 0.27 * land - 0.14 * settle
      tuck += pulse(t, 0, 9, end - 10, end)
      shift.y -= 0.076 * land
      body += V(0.12, 0.46, -0.12) * open + V(0.069, 0, 0) * land
      nod.x += 0.12 * land
      look += V(0.32, 0.23, 0) * open - V(0.21, 0.28, 0.21) * settle
      blink = max(blink, open * (1 - smooth(t, 10, 21)))
      crest.x += 0.34 * open
      trail += 0.26 * land - 0.17 * settle
    }

    mutating func mind(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let free = live * (1 - smooth(h, 0, 12))
      let gather = pulse(t, 5, 37, 40, 63) * free
      let send = pulse(t, 40, 63, 67, 96) * free
      let catchUp = pulse(h, 9, 17, 19, 32)
      shift.y -= 0.072 * gather
      body += V(0.11, -0.23, 0.05) * gather
      look.x += 0.32 * gather
      blink = max(blink, gather)
      crest.x += 0.21 * gather
      if b.move == .futureSight {
        // Look back over one shoulder. The far wing opens a beat later,
        // exposing the second face. Seal the vision even without damage.
        let turn = pulse(t, 39, 71, 81, 115) * free
        let fan = pulse(t, 61, 98, 114, 153) * free
        let seal = pulse(t, 116, 134, 136, 158) * free
        let float = pulse(t, 42, 78, 122, 158) * free
        let first = pulse(h, 3, 7, 8, 13)
        let last = pulse(h, 10, 15, 17, 28)
        travel += V(0.061, 0.24, 0.14) * float
        tuck += 0.86 * float
        body += V(-0.14, 0.46, -0.12) * turn + V(0.17, -0.16, 0.07) * seal
        nod += V(-0.16, 0.28, 0) * turn
        look += V(-0.42, 1.21, -0.26) * turn + V(-0.18, -0.27, 0.09) * fan
        look += V(0.38, -0.17, 0.19) * seal + V(0.13, 0.28, -0.31) * first
        look += V(0.26, -0.35, 0.22) * last
        wings += V(0.95, -0.23, 0.07) * turn + V(1.63, 0.15, -0.13) * fan
        split += V(0.75, 0.08, -0.14) * turn - V(0.31, 0, 0) * fan
        bend += 0.34 * seal - 0.26 * turn
        wings.x += 0.41 * first + 0.59 * last
        split.x += 0.36 * (last - first)
        blink = max(blink, seal)
        crest += V(0.24, -0.27, 0.22) * turn
        trail += 0.37 * fan - 0.18 * seal
        return
      }
      let pull = pulse(t, 74, 111, 216, 260) * free
      let hold = smooth(t, 43, 77) * live * (1 - smooth(h, 8, 31))
      let sway = sin((t + max(0, h) - 86) * 0.115) * pull
      let confusion = b.move == .confusion
      let cut = pulse(h, 0, confusion ? 5 : 8, 9, 18)
      travel += V(0, 0.21, 0.32) * hold + V(0, 0.057, 0.07) * send
      travel.y += 0.052 * pull - 0.088 * cut + 0.092 * catchUp
      tuck += hold
      body += V(-0.14, 0.24, 0.08) * send + V(0.22, -0.14, -0.08) * cut
      body.z += 0.065 * sway
      nod.x += 0.22 * cut - 0.13 * catchUp
      look += V(-0.27, 0, 0) * send + V(0.41, 0.08, 0) * cut - V(0.15, 0, 0) * catchUp
      look.z += confusion ? 0.62 * sway : 0.11 * sway
      wings += V(1.42, 0.18, -0.13) * hold + V(0.78, -0.23, -0.16) * send
      wings += V(-0.68, 0.52, 0.18) * cut + V(0.61, -0.12, 0) * catchUp
      split += V(confusion ? 0.68 : 0.37, 0.18, 0.17) * sway
      bend += -0.33 * send + 0.42 * cut - 0.24 * catchUp
      focus += 0.47 * pull + 0.69 * cut
      crest += V(0.37, 0, 0.32) * hold
      trail += 0.24 * send - 0.38 * cut + 0.15 * catchUp
    }

    mutating func ward(_ b: BattleBeat, _ live: Float) {
      let t = b.age
      let mirror = b.move == .reflect
      let gather = pulse(t, 5, 35, 40, 62) * live
      let offer = pulse(t, 38, 63, 66, 89) * live
      let fan = pulse(t, 63, 99, 137, 185) * live
      let strike = pulse(t, 87, 107, 109, 124) * live
      let recoil = pulse(t, 108, 118, 120, 146) * live
      shift.y -= 0.069 * gather + 0.043 * recoil
      body += V(0.11, 0.19, 0.04) * gather + V(-0.08, -0.17, 0.03) * offer
      nod.x += 0.15 * offer - 0.11 * recoil
      look += V(0.29, 0, 0) * gather - V(0.27, 0.17, 0.16) * offer
      blink = max(blink, gather)
      if b.move == .protect {
        // Arch the coverts over the head, then yield under the canopy.
        let arch = pulse(t, 37, 65, 140, 188) * live
        let give = pulse(t, 86, 94, 96, 119) * live
        wings += V(2.31, 0.10, -0.27) * arch - V(0.41, -0.09, 0) * give
        bend += 0.46 * arch - 0.39 * give
        shift.y -= 0.073 * give
        look.x += 0.25 * give
        focus += 0.49 * arch
      } else if mirror {
        body.y += 0.47 * offer - 0.42 * strike
        wings += V(0.94, 0.16, 0) * offer + V(0.89, 0, -0.16) * fan
        split += V(-0.74, -0.16, 0) * offer + V(0.43, 0.18, -0.15) * fan
        wings += V(0.31, 0.48, 0.14) * strike + V(0.56, -0.12, 0) * recoil
        look.y += 0.45 * offer - 0.31 * strike
        bend += -0.26 * strike + 0.32 * recoil
      } else {
        wings += V(0.86, 0.26, -0.08) * offer + V(1.78, 0.16, -0.14) * fan
        split.x += 0.63 * offer
        wings.x -= 0.22 * strike
        bend += 0.31 * strike - 0.17 * recoil
        look.x -= 0.12 * fan
      }
      crest += V(0.16, 0, 0.24) * fan
      trail += 0.24 * offer - 0.13 * recoil
    }

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      switch b.move {
      case .psychic, .futureSight, .confusion:
        mind(b, live)
      case .reflect, .lightScreen, .protect:
        ward(b, live)
      case .leer:
        // Inspect with one eye. Part the mantle just as the glint
        // crosses the lane, fixing all four eyes on the opponent.
        let cant = pulse(t, 13, 49, 56, 82) * live
        let stare = pulse(t, 56, 90, 145, 201) * live
        let dart = pulse(t, 94, 106, 112, 138) * live
        shift.y -= 0.034 * cant + 0.047 * stare
        body += V(-0.04, 0.22, -0.06) * cant + V(0.12, 0, 0) * stare
        nod.x += 0.18 * stare + 0.14 * dart
        look += V(-0.12, 0.51, -0.29) * cant + V(0.13, 0, 0) * dart
        focus += 0.48 * cant + 0.39 * stare - 0.35 * dart
        wings += V(0.63, 0.11, -0.04) * stare + V(0.49, -0.19, 0.08) * dart
        bend -= 0.24 * dart
        crest.z += 0.31 * stare
        trail += 0.17 * dart
      case .gust:
        let free = live * (1 - smooth(h, 0, 19))
        let load = pulse(t, 3, 24, 26, 41) * free
        let raise = pulse(t, 24, 45, 47, 62) * free
        let sweep = pulse(t, 45, 59, 61, 79) * free
        let flick = pulse(t, 75, 87, 90, 107) * free
        let hold = smooth(t, 58, 77) * live * (1 - smooth(h, 8, 31))
        let brake = pulse(h, 0, 8, 11, 28)
        let drift = sin((t - 87) * 0.17) * hold
        shift.y -= 0.078 * load + 0.057 * pulse(h, 24, 31, 32, 37)
        travel += V(0, 0.31, -0.08) * raise + V(0, 0.16, 0.27) * hold
        travel.y += 0.14 * sweep + 0.043 * drift + 0.11 * brake
        tuck += raise + sweep + hold
        body.x += 0.12 * load - 0.17 * raise + 0.31 * sweep + 0.21 * flick
        look.x += 0.16 * load - 0.12 * raise + 0.14 * sweep
        wings += V(2.37, -0.17, -0.36) * raise + V(0.68, 0.68, 0.29) * sweep
        wings += V(1.51, 0, -0.08) * hold + V(-0.93, 0.43, 0.25) * flick
        wings.x += 0.25 * drift + 0.49 * brake
        bend += -0.32 * raise + 0.55 * sweep + 0.41 * flick - 0.22 * brake
        crest.x += 0.43 * sweep + 0.26 * hold
        trail += 0.38 * flick - 0.25 * brake
      default:
        // A throat call rocks the bill in two short notes.
        let prep = pulse(t, 12, 49, 52, 77) * live * (1 - smooth(h, 0, 8))
        let send = pulse(t, 54, 83, 145, 201) * live * (1 - smooth(h, 1, 17))
        let hit = pulse(h, 0, 5, 8, 26)
        let force = max(send, hit)
        let notes = pulse(t, 69, 79, 83, 94) + pulse(t, 92, 105, 112, 135)
        let call = notes * send
        shift.y -= 0.07 * prep
        body += V(0.09, -0.18, 0) * prep + V(0.16, 0.19, -0.08) * force
        nod.x += 0.29 * force
        look += V(0.17, 0.17, -0.29) * prep - V(0.53, 0.17, 0) * call
        look.x += 0.16 * hit
        focus += 0.28 * force
        wings += V(0.67, 0.21, -0.03) * force + V(0.48, -0.26, 0.12) * call
        split.x += 0.28 * force
        crest.z += 0.26 * force
        trail += 0.28 * hit - 0.18 * call
      }
    }

    mutating func strike(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge
      let fly = b.move == .fly
      let chase = b.move == .pursuit
      let rushIn = b.move == .tackle || b.move == .quickAttack
      let runningStart = b.move == .tackle && b.side < 0
      let h = runningStart ? b.contact ?? -1 : b.impact
      let ace = b.move == .aerialAce
      let feather = ace || b.move == .wingAttack
      let arrival = runningStart ? 5 : max(4, delay(b))
      let u = h - arrival
      let close = smooth(h, 0, arrival)
      let free = live * (1 - close)
      let sight = pulse(t, 2, 11, 14, 26) * free
      let load = pulse(t, 11, 26, 29, 44) * free
      let spring = pulse(t, 23, 39, 42, 58) * free
      let flight = smooth(t, 30, 64) * free
      let set = smooth(t, 54, 83) * free
      let wheel = (t - 86) * 0.073
      let bank = sin(wheel) * set
      let pump = cos(2 * wheel) * set
      let back = pulse(h, arrival + (feather ? 8 : 1), arrival + (feather ? 13 : 9),
                       feather ? 22 : 18, 30)
      let land = pulse(h, 26, 31, 32, 37)
      let rush = close * (1 - smooth(u, 2, 14))
      let vault = sin(.pi * close)
      shift.y -= 0.078 * load + 0.069 * land
      shift.z -= 0.047 * load
      body += V(0.13, -0.24, 0) * load + V(-0.15, 0.31, 0.11) * spring
      look += V(0.19, 0.28, -0.31) * sight + V(0.14, -0.22, 0) * load
      wings += V(1.94, -0.21, -0.23) * spring
      bend += -0.36 * spring + 0.26 * flight - 0.19 * set + 0.21 * land
      crest += V(0.37, 0.11, 0.17) * flight
      trail += 0.37 * spring - 0.24 * set + 0.34 * back - 0.21 * land
      train += 0.13 * spring - 0.16 * back
      tuck += flight + 0.47 * spring + rush + back + 0.68 * vault
      focus += 0.41 * set + 0.61 * rush
      travel.y += 0.18 * spring + 0.26 * vault
      if feather {
        // Show the bars edge-on in the feint. Wing Attack trades the
        // lead seven ticks later. Ace continues through the far shoulder.
        let cross = smooth(u, 1, 7)
        let first = close - cross
        let second = cross * (1 - smooth(u, 9, 21))
        let swing = ace ? first : first - second
        travel += (ace ? V(-0.64, 0.81, 0.47) : V(-0.22, 0.37, 0.51)) * flight
        travel += V(0.13, 0.08, 0.06) * bank
        travel += V(-0.46, 0.26, 1.06) * first
        travel += (ace ? V(-1.14, 0.32, 2.42) : V(0.52, 0.26, 1.24)) * second
        travel.y += 0.19 * pulse(u, 0, 3, 4, 7)
        body += V(0.17, 0.29, 0.21) * flight + V(0, -0.24, -0.21) * swing
        body.x += 0.48 * first + (ace ? 0.55 : 0.48) * second
        body.y += (ace ? 0.87 : 0) * second
        wings += V(1.57, -0.09, -0.05) * flight + V(1.32, 0.16, 0) * (first + second * (1 - back))
        split += V(-0.15, 0.13, 0.08) * set + V(-0.14, 0.43, 0.12) * (swing * (1 - back))
        look.x += 0.28 * flight + 0.36 * (first + second)
        tuck += second
        let lead = pulse(h, 0, arrival, arrival, arrival + 3)
        let follow = ace ? 0 : pulse(u, 4, 7, 7, 12)
        lock = lead + follow
        blade = follow > 0 ? -1 : 1
        // MoveFeather's two flash locations, in the level 2.6-unit lane.
        mark = ace ? V(0.158, 0.540, 2.304)
          : follow > 0 ? V(-0.308, 0.534, 2.488) : V(0.214, 0.551, 2.259)
      } else if rushIn {
        // Slip sideways behind the raised near wing. The foe has five
        // extra ticks of approach between the HP write and the flash.
        let dash = smooth(t, 73, b.move == .quickAttack ? 123 : 158) * free
        travel += V(0.21, 0.29, 0.35) * flight + V(-0.42, -0.052, 0.51) * dash
        travel += V(-0.22, 0.28, 0.82) * rush
        body += V(0.21, 0.48, -0.15) * flight + V(0.41, -0.52, -0.12) * dash
        body += V(0.94, -0.33, -0.29) * rush
        look += V(0.23, -0.16, 0.09) * flight + V(0.61, 0.14, 0.11) * rush
        wings += V(1.13, -0.19, -0.12) * flight + V(0.67, -0.29, 0.07) * rush
        split.x += 0.39 * flight - 0.37 * rush
        crest.x += 0.39 * rush
        mark = V(0, 0.52, b.side > 0 ? 2.07 : 2.30)
        lock = close * (1 - smooth(u, 0, 7))
      } else {
        // Pursuit skims the turf on a crooked approach. Fly banks above
        // the mark. Peck checks the descent until the bill can strike.
        let height: Float = fly ? 0.93 : chase ? 0.25 : 0.42
        travel += V(chase ? -0.43 : 0.14, height, chase ? 0.66 : 0.45) * flight
        travel += V(-0.13, -0.087, 0.13) * set
        travel += V(0.29, 0.06, -0.12) * bank * (fly ? 1 : 0.29)
        body += V(chase ? 0.46 : 0.29, chase ? 0.32 : -0.13, 0.17) * flight
        body.z += (fly ? 0.34 : 0.09) * bank
        look.x += (fly ? 0.58 : 0.28) * flight
        wings += V(chase ? 0.73 : 1.47, -0.28, -0.17) * flight
        wings.x += (fly ? 0.27 : 0.18) * pump
        split.x += (fly ? 0.36 : -0.23) * bank
        travel += V(chase ? 0.24 : 0, 0.28, chase ? 0.89 : 0.66) * rush
        body += V(chase ? 0.94 : 1.11, chase ? 0.15 : 0, fly ? -0.19 : -0.04) * rush
        nod.x += 0.17 * rush
        look += V(chase ? 0.53 : 0.89, chase ? -0.08 : 0, 0.08) * rush
        wings += V(fly ? 1.21 : 0.89, -0.44, -0.27) * rush
        split.x -= 0.24 * rush
        bend -= 0.31 * rush
        crest.x += 0.39 * rush
        if fly { mark = V(0, 0.65, 2.18) }
        if chase { mark = V(0.375, 0.844, 2.385) }
        lock = close * (1 - smooth(u, 0, 7))
      }
      // Pull out, fan the primaries to brake, then take the weight.
      travel += V(-0.14, 0.25, 0) * back
      body += V(-0.24, 0.32, 0.14) * back + V(0.13, 0, 0) * land
      nod.x += 0.19 * land
      wings += V(1.58, 0.17, -0.16) * back + V(0.28, 0.13, 0) * land
      look += V(-0.19, -0.23, -0.08) * back + V(0.24, 0, 0.11) * land
    }

    mutating func evade(_ b: BattleBeat, _ casting: Bool) {
      let t = b.age
      let coil = pulse(t, 17, 43, 45, 64)
      let slip = pulse(t, 49, 85, 96, 138)
      let check = pulse(t, 92, 107, 111, 140)
      let drive = pulse(t, 50, 90, 95, 133)
      if casting {
        shift.y -= 0.068 * coil
        travel += V(-0.36, 0.28, 1.06) * drive
        body += V(0.74, -0.26, 0.22) * drive + V(-0.34, 0.57, -0.24) * check
        look += V(0.53, 0, 0) * drive + V(-0.23, 0.71, 0.27) * check
        wings += V(0.68, -0.31, 0) * drive + V(1.41, 0.26, -0.23) * check
        split.x += 0.49 * check
        tuck += drive
      } else {
        // BattleBeat carries the sidestep. Keep one eye on the pass.
        travel.y += 0.11 * slip
        body += V(-0.18, 0.47, -0.27) * slip
        look += V(0.23, -0.42, 0.31) * slip
        wings += V(0.74, -0.08, 0) * slip
        split.x -= 0.61 * slip
        tuck += slip
      }
      crest.z += 0.29 * slip
      trail -= 0.26 * check
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ live: Float) {
      let t = b.age, h = b.impact
      let lag = delay(b)
      // Leave enough frames for a complete landing after late contact.
      let u = (h - lag) * 37 / (37 - lag)
      let guardUp = smooth(t, 21, 79) * live * (1 - smooth(u, 0, 7))
      let ward = guardUp * (b.status ? 0.42 : 1)
      let strain = min(1, b.pressure + (b.status ? abs(stage.tilt) * 2 : 0))
        * live * (1 - smooth(u, 0, 9))
      let lift = smooth(stage.lift, 0, 0.19) * (1 - smooth(h, 26, 37))
      shift += V(-0.024, -0.045, -0.026) * ward
      body += V(0.067, 0.24, 0.059) * ward - V(0.22, 0, 0.17) * strain
      body.x += 0.51 * stage.tilt * (b.status ? live : 1)
      look += V(0.08, -0.16, -0.19) * ward + V(-0.26, 0.18, 0.17) * strain
      wings += V(0.45, 0.24, 0.09) * ward + V(0.47, -0.19, -0.16) * strain
      split.x += 0.31 * ward
      tuck += 0.85 * lift
      focus += 0.39 * ward + 0.45 * strain
      if b.move == .psychic || b.move == .confusion {
        let pull = pulse(t, 79, 118, 216, 260) * (1 - smooth(u, 0, 5))
        let swing = sin((t + max(h, 0) - 86) * 0.115) * pull
        wings.x += 0.71 * pull
        body += V(-0.16 * pull, 0.38 * swing, -0.19 * swing)
        look.z += 0.42 * swing
        trail += 0.29 * swing
      }
      guard b.contact != nil else { return }
      let hit = pulse(u, 0, 3, 4, 12)
      let loose = pulse(u, 2, 8, 10, 21)
      let catchUp = pulse(u, 9, 17, 18, 28)
      let settle = pulse(u, 21, 28, 29, 37)
      let shock = sin(u * 1.42) * pulse(u, 0, 3, 6, 14)
      let double = b.move == .futureSight || b.move == .wingAttack
      let second = double ? pulse(h - lag, 7, 10, 11, 17) : 0
      shift.y -= 0.043 * catchUp + 0.064 * settle
      body += V(-0.29, -0.31, 0.21) * hit + V(0.16, 0.19, -0.11) * catchUp
      body += V(-0.32, 0.33, -0.19) * second
      nod.x += 0.26 * hit - 0.31 * loose + 0.19 * settle
      look += V(-0.54, 0.51, -0.44) * loose + V(0.31, -0.29, 0.11) * catchUp
      look += V(0.13, -0.47, 0.56) * second
      wings += V(1.21, -0.22, -0.18) * loose + V(0.41, 0.26, 0.16) * catchUp
      split.x += 0.49 * loose - 0.32 * second
      bend += -0.29 * hit + 0.23 * catchUp
      crest += V(0.13, 0.28, 0.33) * hit
      trail += -0.26 * loose + 0.42 * catchUp + 0.085 * shock
      train += 0.19 * loose - 0.09 * catchUp
      blink = max(blink, smooth(u, 0, 2) * (b.knockout ? 1 : 1 - smooth(u, 9, 19)), second)
      if b.knockout {
        // The far wing gives first. Pitch onto the front of the mantle,
        // drop the bill, then let both streamers spill over the shoulders.
        fall = smooth(u, 11, 32)
        let slump = smooth(u, 18, 35)
        let buckle = pulse(u, 15, 23, 24, 34)
        body += V(1.39, -0.31, 0.18) * fall
        nod.x += 0.25 * slump
        look += V(1.43, -0.52, 0.36) * slump
        wings += V(0.92, 0.06, 0.16) * fall
        split.x += 0.39 * buckle + 0.25 * fall
        crest += V(-0.26, -0.09, 0.54) * slump
        trail += 0.31 * buckle - 0.11 * slump
        tuck += smooth(u, 9, 18)
      }
    }

    mutating func salute(_ t: Float, _ weight: Float, _ held: Float, staged: Bool) {
      // A silent sun salute. Unveil both faces, hold the wings dead
      // level for the turn, then refold them in order, near one last.
      let bow = pulse(t, 0, 10, 12, 22) * weight
      let rise = pulse(t, 11, 23, 25, 38) * weight
      let land = pulse(t, 34, 42, 44, 54) * weight
      let sun = pulse(t, 22, 36, 52, 75) * weight
      let rest = pulse(t, 45, 55, 63, 80) * weight + held
      let fold = pulse(t, 52, 62, 63, 73) * weight
      if !staged { travel.y += 0.26 * sin(.pi * smooth(t, 13, 39)) * weight }
      shift.y -= 0.074 * bow + 0.064 * land
      tuck += pulse(t, 13, 23, 29, 39) * weight
      body += V(0.11, 0.18, 0) * bow - V(0.13, 0.21, 0) * rise
      body.x += 0.12 * land - 0.055 * rest
      nod.x += 0.18 * bow - 0.14 * rise
      look += V(0.41, 0, 0) * bow - V(0.57, 0, 0) * rise
      look += V(-0.14, 0.29, -0.18) * rest + V(0.17, 0, 0) * land
      wings += V(2.24, -0.19, -0.23) * rise + V(1.49, 0.04, -0.17) * sun
      wings.x += 0.31 * rest
      split.x += 0.37 * fold + 0.15 * rest
      bend += -0.38 * rise + 0.24 * land - 0.14 * fold
      crest += V(0.23, 0, 0.43) * sun
      trail += 0.31 * rise - 0.21 * land
      blink = max(blink, bow, 0.89 * rise)
    }
  }

  // Each striped wing is a curved, double-skinned panel wrapped around
  // the belly. Unroll the chord before lifting it. Flex at the elbow,
  // wrist and the last dark bar with increasing delay.
  private static func wing(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: Motion, _ out: inout [M]
  ) {
    let a = m.wings + (s == near ? m.split : -m.split)
    let open = max(0, min(2.42, a.x))
    let high = smooth(open, 0.88, 2.18)
    let clear = smooth(open, 0, 0.82)
    let sweep = max(-0.65, min(0.95 - 0.76 * high, a.y)) * clear
    // Keep the leading edge below the cheek. Above the horizon it
    // rolls outwards and the wrist completes the last part of the lift.
    let spread = Q(angle: -s * sweep, axis: y) * Q(angle: s * (open - 0.57 * high), axis: z)
    let unwind = Q(angle: s * (0.83 * high - 0.53 * clear), axis: y)
    let p = j[i].pivot
    let socket = p - V(18 * s, 21 + 30 * high, 6) * (clear / 768)
    out[i] = out[0] * place(p, spread * unwind, at: socket)
    let bend = m.bend * smooth(open, 0, 0.48)
    for k in 1...3 {
      let pivot = j[i + k].pivot
      let f = Float(k) / 6
      let twist: Float = k == 1 ? 0.39 : k == 2 ? 0.31 : 0.08
      let q = turn(V(a.z * clear, -0.13 * s * sweep, s * bend) * f
        + V(0, -s * twist, s * twist * 0.86) * high)
      out[i + k] = out[i + k - 1] * place(pivot, q, at: pivot)
    }
    // In the static export even the uppermost point floats just above
    // the shoulder. Seat only the coverts while folded, fading the inset
    // through the elbow weights so the two front edges still meet.
    out[i].columns.3 -= out[0] * SIMD4(V(12 * s, 9, 4) * ((1 - clear) / 768), 0)
  }

  private static func streamers(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: Motion,
    _ body: Q, _ head: Q, _ out: inout [M]
  ) {
    // The roots are embedded in the skull. Keep the long red vanes
    // trailing the back even during the sudden over-shoulder look.
    let p = j[i].pivot
    let center = V(0, 1251, 58) / 768
    let scalp = simd_slerp(body, head, 0.50)
    let root = point(out[3], center) + scalp.act(p - center)
    let spread = 0.085 + m.crest.z
    let skew = m.crest.y * near
    let mantle = j[0].pivot
    let seat = mantle + body.inverse.act(root - point(out[0], mantle))
    let clearance = 0.20 + 2.75 * (seat.z + 0.13) + max(0, 1.44 - seat.y)
    let lay = max(clearance, 0.16 + m.crest.x + 0.26 * m.nod.x)
    let rake = turn(V(lay, skew, s * spread * 0.61))
    out[i] = place(p, body * rake, at: root)
    for k in 1...2 {
      let f: Float = k == 1 ? 0.63 : 0.37
      let pivot = j[i + k].pivot
      let q = turn(V(m.trail - 0.73 * lay, -1.3 * skew, s * spread * 0.17) * f)
      out[i + k] = out[i + k - 1] * place(pivot, q, at: pivot)
    }
  }

  private static func eye(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: Motion, _ out: inout [M]
  ) {
    let close = min(1, max(m.blink, m.focus * (s == near ? 1 : 0.82)))
    for k in stride(from: i, through: i + 4, by: 2) {
      let a = j[k].pivot, b = j[k + 1].pivot
      let crease = (a + b) * 0.5 - y * (k == i + 2 ? 0.014 : 0.007)
      let half = (a - b) * 0.035
      out[k] = out[3]
      out[k + 1] = out[3]
      out[k].columns.3 += out[3] * SIMD4((crease + half - a) * close, 0)
      out[k + 1].columns.3 += out[3] * SIMD4((crease - half - b) * close, 0)
    }
  }

  // Keep the ankle on its original mark while the mantle pivots above
  // it. Fold the two opposing claws independently only once airborne.
  private static func foot(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: Motion, _ body: Q, _ out: inout [M]
  ) {
    let p = j[i].pivot
    let lead = s == near
    let step = lead ? m.step : 0
    let tuck = min(1, max(0, m.tuck))
    let perch = m.travel + p + V(0, 0.084, -0.042) * step
    let up = point(out[0], V(119 * s, lead ? 78 : 84, lead ? 61 : 53) / 768)
    var target = perch + (up - perch) * tuck
    let pitch = 0.083 * tuck + 0.11 * step
    let grip = tuck + step
    let frame = simd_slerp(Q(angle: 0, axis: y), body, tuck)
    let q = frame * turn(V(pitch, s * (0.092 + 0.045 * grip + 0.34 * m.fall), 0))
    let toe = j[i + 1].pivot, heel = j[i + 2].pivot
    let curl = Q(angle: 0.24 * grip, axis: x)
    let spur = Q(angle: -0.32 * grip, axis: x)
    let front = toe + curl.act(j.surface.end(i + 1, from: toe) - toe)
    let rear = heel + spur.act(j.surface.end(i + 2, from: heel) - heel)
    let drop = max(-q.act(front - p).y, -q.act(rear - p).y)
    let clearance = min(0.063 * tuck, max(0, m.travel.y * 0.55))
    target.y = max(target.y, drop + clearance)
    out[i] = place(p, q, at: target)
    out[i + 1] = out[i] * place(toe, curl, at: toe)
    out[i + 2] = out[i] * place(heel, spur, at: heel)
  }

  private static func solve(
    _ j: [RescueJoint], _ motion: Motion, _ near: Float, _ stage: Pose, _ replaceTravel: Bool
  ) -> [M] {
    var m = motion
    let mirror = V(1, near, near)
    m.travel.x *= near
    m.shift.x *= near
    let body = turn(m.body * mirror)
    let neck = turn(m.nod * mirror)
    let head = turn(m.look * mirror)
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    out[0] = place(j[0].pivot, body, at: j[0].pivot + m.shift + m.travel)
    // Only seven grid units separate the black lining from the stripes.
    // Flare the rim away from the lining as the cloth trails the turn.
    let flare = 1 + 0.39 * abs(m.train) + 0.038 * m.tuck
    var hem = M(turn(V(m.train * 0.21, 0, -0.06 * m.body.z * near)))
    hem.columns.0 *= flare
    hem.columns.2 *= flare
    hem.columns.3 += SIMD4(j[1].pivot - point(hem, j[1].pivot), 0)
    out[1] = out[0] * hem
    out[2] = out[0] * place(j[2].pivot, neck, at: j[2].pivot)
    out[3] = place(j[3].pivot, head, at: point(out[2], j[3].pivot))
    for i in [4, 20] {
      let s: Float = i == 4 ? 1 : -1
      wing(j, i, s, near, m, &out)
      streamers(j, i + 4, s, near, m, body, head, &out)
      eye(j, i + 10, s, near, m, &out)
    }

    // Align the actual bill or striped corner with the effect. Never
    // stretch a wing to reach the flash. Solve the feet after the shift.
    var delta = V.zero
    if m.lock > 0 {
      let tip: V
      if m.blade == 0 {
        tip = point(out[3], j.surface.end(3, from: j[3].pivot))
      } else {
        let left = m.blade * near > 0
        let i = left ? 4 : 20
        let corner = j.surface.end(i + 3, from: j[i + 3].pivot)
        let socket = point(out[i], j[i].pivot)
        let ray = point(out[i + 3], corner) - socket
        let aim = m.mark * V(near, 1, 1) - socket
        let guide =
          length_squared(ray) > 1e-8 && length_squared(aim) > 1e-8
          ? Q(from: normalize(ray), to: normalize(aim)) : Q(angle: 0, axis: y)
        let q = simd_slerp(Q(angle: 0, axis: y), guide, m.lock)
        let sweep = place(socket, q, at: socket)
        for k in i...i + 3 { out[k] = sweep * out[k] }
        tip = point(out[i + 3], corner)
      }
      delta = (m.mark * V(near, 1, 1) - tip) * m.lock
    }
    // The dark wing bars can touch down ahead of the green skirt. Sample
    // the lower hull in its own articulated frames, including the KO bow.
    var low = j.surface.low(out, 3...3)
    for sample in j.surface[1] {
      let toe: Float = sample.point.z > j[1].pivot.z ? 0.069 * (1 - m.fall) : 0
      low = min(low, sample.posed(out).y - toe)
    }
    for start in [4, 20] {
      low = min(low, j.surface.low(out, (start + 3)...(start + 6), or: low))
    }
    m.travel += delta
    delta.y = max(delta.y, 0.006 - low)
    for i in out.indices { out[i].columns.3 += SIMD4(delta, 0) }
    foot(j, 11, 1, near, m, body, &out)
    foot(j, 27, -1, near, m, body, &out)

    // Field pitches about the floor after skinning. Undo that transform
    // for the level solve. Retain defender knockback and the recall scale.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    var offset = V.zero
    if replaceTravel && stage.scale > 0 {
      let axis = V2(0.8, -0.6) * -near
      offset = V(dot(stage.position, V2(axis.y, -axis.x)), stage.lift,
                 dot(stage.position, axis)) / stage.scale
    }
    let level = place(offset, undo, at: .zero)
    for i in out.indices { out[i] = level * out[i] }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 178, joints.count == 36, joints[0].name == "Mantle",
      joints[3].name == "Oracle", joints[4].name == "LCoverts", joints[11].name == "LAnkle",
      joints[20].name == "RCoverts", joints[35].name == "RLower2"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = hero ? finish?.cheer ?? 0 : 0
    let won = !hero && finish?.won == false
    var stage = Pose(position: .zero, yaw: 0)
    var live: Float = 0
    var busy = pulse(cheer, 0, 11, 55, 80)
    var replaceTravel = false
    if let b = beat {
      b.apply(&stage, actor: side)
      let rock = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end - 1)
      let engage = max(smooth(b.age, 0, 16) * live, smooth(b.impact, 0, 4))
      let release = b.knockout ? smooth(b.impact, 70, 89) : smooth(b.impact, 20, 37)
      if b.side == side || !b.targetsSelf { busy = max(busy, engage * (1 - release)) }
      replaceTravel = b.side == side || b.targetsSelf || (b.status && !b.missed)
    }
    var m = Motion(event.tick, 1 - busy)
    if let b = beat {
      let casting = b.side == side
      if casting && (b.move == .dig || (b.move == .faintAttack && !b.missed)) {
        // Preserve the stage's underground path, including zero scale.
        replaceTravel = false
        m.tuck = smooth(abs(stage.tilt), 0.14, 0.67)
        m.wings.x += 0.84 * pulse(b.impact, 5, 10, 13, 27)
      } else if casting && b.ranged {
        m.cast(b, live)
      } else if b.missed {
        if casting || !b.targetsSelf { m.evade(b, casting) }
      } else if casting {
        m.strike(b, live)
      } else if !b.targetsSelf {
        m.react(b, stage, live)
      }
      if casting && b.knockout && !b.missed {
        let t = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.5
        let hold = won ? smooth(t, 53, 79) : 0
        m.salute(t, (1 - hold) * (1 - smooth(cheer, 0, 8)), hold, staged: false)
      }
    } else if won {
      m.salute(0, 0, 1, staged: false)
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 { m.emerge(t, hero ? 27 : 25) }
    }
    if cheer > 0 {
      m.salute(cheer, 1, 0, staged: true)
      let turn = smooth(cheer, 13, 39)
      let spring = sin(.pi * turn)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - turn) + 0.22 * spring
    }
    return solve(joints, m, -side, stage, replaceTravel)
  }
}
