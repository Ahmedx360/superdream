import simd

// +Z down the bite line. Positive X in the choreography denotes the
// near forefoot. Reflect the performance across the spine for the ally.
enum TrapinchRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias Matrix = simd_float4x4
  private static let right = V(1, 0, 0), up = V(0, 1, 0), front = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    var travel = V.zero, shift = V.zero
    var body = V.zero, bib = V.zero, neck = V.zero, head = V.zero
    var breathe: Float = 0, reach: Float = 0
    // Negative values seat the opposing teeth. Above zero the mandible
    // swings about the corner of the mouth and the crown tips back.
    var mouth: Float = -0.65
    var blink: Float = 0, squint: Float = 0, cant: Float = 0
    var tuck: Float = 0, stride: Float = 0, fold: Float = 0
    var nearPaw = V.zero, farPaw = V.zero

    // A sand pit hunter listens with its chin. Stop over a vibration,
    // sample it twice with one pad, take a tiny test bite, then swivel
    // around to follow a second sound. The abdomen leads the inhale.
    init(_ tick: Int, _ free: Float) {
      let t = Float(tick % 451)
      let b = Float(tick % 143)
      let draw = pulse(b, 2, 49, 54, 119)
      let lift = pulse(b, 16, 66, 68, 139)
      let tip = pulse(t, 13, 70, 86, 129) * free
      let dip = pulse(t, 81, 125, 146, 181) * free
      let tap = (pulse(t, 87, 100, 103, 110) + 0.63 * pulse(t, 112, 121, 122, 128)) * free
      let catchPad = (pulse(t, 106, 111, 112, 118) + pulse(t, 125, 129, 130, 138)) * free
      let sniff = pulse(t, 145, 171, 178, 183) * free
      let clack = pulse(t, 178, 184, 188, 209) * free
      let bounce = pulse(t, 183, 191, 193, 218) * free
      let turn = pulse(t, 228, 262, 307, 360) * free
      let peer = pulse(t, 268, 298, 322, 341) * free
      let back = pulse(t, 326, 354, 360, 413) * free
      let drag = pulse(t, 340, 376, 383, 438) * free
      breathe = 0.86 * draw - 0.31
      shift = V(0.031 * tip - 0.046 * tap - 0.032 * turn, 0.017 * breathe, 0.012 * lift)
      shift += V(0, -0.039, 0.034) * dip + V(-0.013, -0.023, 0.016) * clack
      shift.y -= 0.017 * catchPad
      body = V(-0.018 * draw, 0.075 * tip - 0.11 * turn, -0.061 * tip + 0.063 * turn)
      bib = V(0.048 * dip, 0.04 * tip + 0.077 * back, 0.049 * tap)
      neck = V(0.062 - 0.064 * lift, 0.063, 0)
      neck += V(0.215, -0.11, 0.061) * dip + V(-0.13, 0.087, -0.11) * sniff
      neck += V(0.058, 0.102, -0.06) * tip + V(-0.049, -0.18, 0.096) * turn
      head = V(0.026 * draw, 0.074, -0.018)
      head += V(0.13, 0.17, -0.21) * tip + V(0.16, -0.083, 0.19) * dip
      head += V(0.084, -0.22, 0.22) * turn + V(-0.19, 0.34, -0.18) * back
      head.x += 0.16 * clack - 0.106 * bounce + 0.064 * catchPad + 0.087 * peer
      reach = 0.05 * peer - 0.028 * drag
      mouth += 0.24 * lift + 0.81 * sniff - 0.49 * clack + 0.17 * bounce
      mouth += 0.46 * peer - 0.21 * drag
      blink = free * (pulse(t, 43, 47, 49, 56) + pulse(t, 196, 199, 201, 208))
      blink += free * (pulse(t, 321, 325, 330, 338) + 0.78 * pulse(t, 339, 342, 343, 350))
      squint = 0.29 * dip + 0.23 * peer
      nearPaw = V(0.017, 0.075, 0.049) * tap
      farPaw = V(0, 0.045, -0.037) * drag
    }

    // Short backward scoop, bounding approach, a four-frame snap and
    // a sideways wrench. At the pause keep the jaw cocked and feet down
    // for as long as the cartridge needs. A miss snaps on empty air.
    mutating func bite(_ b: BattleBeat, _ long: Bool) {
      let t = b.performanceAge
      let h = b.impact
      let lock = smooth(h, 0, 4)
      let abort = b.missed ? b.resolve : smooth(b.age, 211, 263)
      let wait = (1 - abort) * (1 - lock)
      let coil = pulse(t, 4, 37, 43, 62) * wait
      let spring = arc(t, 47, 89) * wait
      let strideOut = smooth(t, 47, 89)
      let advance = strideOut * wait
      let set = pulse(t, 81, 90, 92, 108) * wait
      let gape = smooth(t, 48, 81) * wait
      let sight = smooth(t, 94, 141) * wait
      let close = lock * (1 - smooth(h, 11, 18))
      let shove = pulse(h, 0, 4, 5, 10)
      let wrench = pulse(h, 5, 10, 11, 16)
      let release = pulse(h, 11, 17, 18, 25)
      let returnArc = arc(h, 11, 28)
      let reset = (1 - lock) * 4 * abort * (1 - abort)
      let miss = b.missed ? pulse(t, 87, 95, 98, 119) : 0
      let stop = pulse(h, 25, 29, 30, 37) + (b.missed ? 0.46 * pulse(t, 129, 137, 138, 144) : 0)
      let punch = arc(h, 0, 4)
      let rush = lock * (1 - smooth(h, 11, 28))
      travel.z = (long ? 0.38 : 0.56) * advance + (long ? 0.99 : 1.33) * rush
      travel.x = 0.129 * spring - 0.093 * returnArc
      travel.y = 0.21 * spring + 0.092 * punch + 0.24 * returnArc + 0.143 * reset
      shift += V(-0.046, -0.074, -0.082) * coil + V(0.013, -0.057, 0.041) * set
      shift += V(0, -0.056, 0.079) * shove + V(-0.054, 0.02, -0.098) * wrench
      shift += V(0.015, -0.071, 0.052) * stop
      body += V(0.064, 0.192, 0.086) * coil + V(-0.061, -0.142, -0.117) * spring
      body += V(0.047, -0.08, -0.077) * shove + V(-0.09, 0.175, 0.078) * wrench
      bib.x += 0.078 * set - 0.055 * sight + 0.066 * stop
      neck += V(0.14, -0.096, -0.11) * coil + V(-0.097, 0.045, 0.11) * spring
      neck.x += 0.085 * sight + 0.151 * shove - 0.087 * release + 0.06 * stop
      head += V(0.115, -0.244, 0.17) * coil + V(0.051, 0.082, -0.127) * gape
      head += V(0.059, -0.114, 0.065) * sight + V(0.047, -0.083, -0.038) * shove
      head += V(-0.125, -0.43, -0.265) * wrench + V(-0.15, 0.19, 0.154) * release
      head += V(0.22, -0.34, -0.24) * miss + V(0.115, 0.047, 0.068) * stop
      reach += 0.035 * gape + 0.093 * shove - 0.05 * wrench
      mouth += -0.38 * coil + 1.19 * gape - 0.09 * sight + 0.19 * punch
      mouth += -0.56 * close + 0.87 * release - 1.45 * miss - 0.24 * stop
      squint += 0.36 * coil + 0.31 * sight + 0.38 * wrench
      blink = max(blink, 0.93 * shove, miss, 0.72 * stop)
      tuck += 0.85 * spring + 0.44 * punch + 0.76 * returnArc + 0.84 * reset
      stride += (2 * strideOut - 1) * spring + 0.62 * punch - 0.64 * returnArc
      nearPaw += V(0.02, 0.071, -0.074) * pulse(t, 19, 33, 34, 46) * wait
    }

    // Two opposed rakes lead into the stage's nose-first dive. Keep its
    // actual tunnel, clipping, scale and breach. Open on the way out.
    mutating func dig(_ b: BattleBeat) {
      let t = b.performanceAge, h = b.impact
      let wait = (1 - smooth(h, 0, 4)) * (b.missed ? 1 - b.resolve : 1)
      let left = pulse(t, 1, 10, 12, 20) * wait
      let right = pulse(t, 12, 21, 22, 30) * wait
      let dig = left + right
      let enter = pulse(t, 25, 39, 46, 59) * wait
      let emerge = pulse(h, 1, 6, 8, 13)
      let catchAir = arc(h, 9, 31)
      let land = pulse(h, 28, 31, 32, 37) + pulse(t, 248, 252, 253, 263) * wait
      let rake = left - right
      // Reach on the rise, sweep back just above the ground. Only the
      // moving pad travels, leaving the opposite front foot as a pivot.
      nearPaw += V(0.028, 0.119, 0.132 - 0.236 * smooth(t, 8, 16)) * left
      farPaw += V(0.028, 0.119, 0.132 - 0.236 * smooth(t, 19, 27)) * right
      shift.y -= 0.049 * dig + 0.076 * land
      body += V(0.07 * dig, -0.08 * rake, 0.114 * rake)
      neck.x += 0.156 * dig + 0.27 * enter - 0.24 * emerge + 0.109 * land
      head += V(0.14 * dig, -0.26 * rake, 0.157 * rake)
      head.x += 0.17 * enter - 0.23 * emerge + 0.155 * catchAir + 0.087 * land
      reach += 0.068 * emerge
      mouth += 0.35 * dig - 0.46 * enter + 1.06 * emerge - 0.29 * land
      blink = max(blink, enter, land)
      tuck += 0.88 * enter + 0.65 * emerge + 0.79 * catchAir
      stride += -0.64 * enter + 0.81 * emerge - 0.41 * catchAir
    }

    // Sand-Attack cuts a crescent with the lower lip. For the storm the
    // whole animal changes feet, then blows three gusts from that stance.
    mutating func sand(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let storm = b.move == .sandstorm
      let at: Float = storm || b.move == .mudSlap ? 53 : b.move == .mudSport ? 103 : 77
      let live = weight * (1 - smooth(b.impact, 0, 13))
      let wind = pulse(t, 3, at - 23, at - 18, at) * live
      let scoop = pulse(t, at - 35, at - 15, at - 11, at + 1) * live
      let kick = pulse(t, at - 13, at + 2, at + 6, at + 24) * live
      let spray = pulse(t, at - 4, at + 6, at + 15, at + 42) * live
      let recover = pulse(t, at + 12, at + 25, at + 29, at + 49) * live
      let hop = arc(t, at - 15, at + 10) * live
      var gust: Float = 0
      if storm {
        for t0: Float in [79, 99, 122] {
          gust += pulse(t, t0 - 9, t0, t0 + 3, t0 + 15) * live
        }
      }
      travel.y = (storm ? 0.141 : 0.07) * hop
      shift += V(-0.05, -0.066, 0.046) * scoop + V(0.046, 0.017, -0.037) * spray
      shift.y -= 0.035 * recover + 0.028 * gust
      body += V(0.047, -0.23, 0.076) * wind + V(-0.024, 0.21, -0.096) * kick
      neck += V(0.264, -0.137, -0.105) * scoop + V(-0.153, 0.155, 0.093) * kick
      head += V(0.116, -0.30, -0.215) * wind + V(0.231, 0, 0.104) * scoop
      head += V(-0.236, 0.31, 0.19) * spray + V(0.12, -0.29, -0.063) * recover
      head.x += 0.095 * gust
      reach += 0.046 * scoop + 0.044 * gust
      mouth += 0.48 * wind + 0.36 * scoop - 0.83 * kick + 0.99 * spray + 0.86 * gust
      blink = max(blink, 0.79 * scoop, 0.46 * gust)
      squint += 0.35 * spray
      nearPaw += V(0.048, 0.078, -0.089) * wind
      farPaw += V(0.025, 0.078, 0.116) * spray
      tuck += 0.55 * hop
      stride += 0.49 * hop
    }

    // Earthquake lands on all four at 54. Magnitude builds from two
    // smaller alternating stamps. Rock Slide throws with an upward crack
    // of the jaws before calling down the final stone.
    mutating func stamp(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let stones = b.move == .rockSlide
      let tremor = b.move == .magnitude
      let finish: Float = stones ? 6 : tremor ? 3 : 4
      let lock = smooth(h, 0, finish)
      let wait = weight * (1 - lock)
      let main: Float = tremor ? 84 : stones ? 46 : 54
      let start: Float = tremor ? 66 : stones ? 25 : 24
      let coil = pulse(t, start - 23, start - 6, start - 2, start + 8) * wait
      let leap = arc(t, start, main) * wait
      let sink = pulse(t, main - 4, main + 1, main + 4, main + 20) * wait
      let sign = tremor ? arc(t, 13, 28) - arc(t, 39, 55) : 0
      let stamp = tremor ? 0.54 * pulse(t, 25, 29, 30, 37) + 0.79 * pulse(t, 52, 56, 57, 65) : 0
      let raise = smooth(t, main + 4, main + 33) * wait
      let clap = pulse(h, 0, finish, finish + 2, finish + 9)
      let echo = tremor ? pulse(h, 7, 11, 13, 19) : 0
      let back: Float = stones ? 14 : tremor ? 14 : 7
      let hop = arc(h, back, 29)
      let land = pulse(h, 26, 29, 30, 37)
      let plant = sink + stamp * wait + 0.87 * clap + 0.81 * echo + 0.73 * land
      let step = sign * wait
      let retreat = 4 * weight * (1 - weight) * (1 - lock)
      // An early HP write can end the wind-up before takeoff. Carry
      // only the missing part of the step on a short hop to the strike.
      let forward = smooth(t, start, main) * weight
      let short = (1 - forward) * arc(h, 0, finish)
      travel.z = (stones ? 0.23 : 0.3) * (forward * (1 - lock) + lock)
        * (1 - smooth(h, back, 29))
      travel.y = (stones ? 0.306 : tremor ? 0.24 : 0.416) * leap + 0.143 * hop
      travel.y += 0.13 * retreat + 0.063 * short + (tremor ? 0.119 * arc(h, 4, 11) : 0)
      shift.y -= 0.077 * coil + 0.088 * plant
      shift.z += 0.064 * plant - 0.061 * coil
      body += V(0.051, -0.15, -0.075) * coil + V(-0.106, 0.14, 0.126) * leap
      body.z += 0.162 * step
      neck.x += 0.083 * coil - 0.135 * leap + 0.132 * plant - 0.145 * raise
      head.x += 0.135 * plant + 0.125 * step - (stones ? 0.32 : 0.13) * raise
      head.y += 0.17 * coil - 0.17 * leap - 0.26 * step
      nearPaw += V(0.037, 0.13, 0.058) * max(0, step)
      farPaw += V(0.044, 0.159, 0.071) * max(0, -step)
      mouth += -0.42 * coil + 0.82 * leap - 0.58 * plant + 1.05 * raise + 0.33 * hop
      blink = max(blink, plant)
      tuck += 0.92 * leap + 0.71 * hop + 0.57 * retreat
      stride += (smooth(t, start, main) * 1.84 - 1) * leap - 0.59 * hop
    }

    mutating func charge(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let rush = b.move == .quickAttack || b.move == .pursuit
      let at: Float = rush ? 55 : 87
      let end: Float = rush ? 121 : 166
      let lock = smooth(b.contact ?? 0, 0, 5)
      let wait = weight * (1 - lock)
      let coil = pulse(t, 6, at - 15, at - 3, at + 12) * wait
      let a = arc(t, at, at + 31) * wait
      let c = arc(t, at + 32, end) * wait
      let lead = smooth(t, at, at + 31)
      let trail = smooth(t, at + 32, end)
      let brace = lead * wait
      let strike = lock * (1 - smooth(h, 6, 16))
      let release = arc(h, 8, 29)
      let recover = pulse(h, 26, 30, 31, 37)
      let skip = 4 * weight * (1 - weight) * (1 - lock)
      travel.z = (0.37 * lead + 0.32 * trail) * wait + 1.23 * lock * (1 - smooth(h, 8, 29))
      travel.x = (rush ? 0.29 : -0.12) * (lead - trail) * wait
      travel.y = 0.098 * a + 0.14 * c + 0.21 * release + 0.116 * skip
      travel.y += 0.079 * arc(b.contact ?? 0, 0, 5)
      shift += V(-0.02, -0.072, -0.069) * coil + V(0.015, -0.051, 0.069) * strike
      shift.y -= 0.065 * recover
      body += V(0.036, 0.165, 0.12) * coil + V(-0.053, -0.117, -0.109) * c
      neck.x += 0.131 * brace + 0.21 * strike + 0.076 * recover
      head.x += 0.186 * coil + 0.235 * brace + 0.36 * strike - 0.185 * release
      head.y += 0.2 * (a - c) - 0.17 * strike
      reach += 0.073 * strike
      mouth -= 0.48 * (coil + brace + strike) - 0.66 * release
      blink = max(blink, strike, recover)
      tuck += 0.69 * (a + c + release + skip)
      stride += (lead * 2 - 1) * a + (trail * 2 - 1) * c - 0.76 * release
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge
      let live = weight * (1 - smooth(b.impact, 0, 16))
      let draw = pulse(t, 5, 44, 47, 72) * live
      let glare = b.move == .leer || b.move == .focusEnergy
      let shout = max(b.force, pulse(t, 46, 79, 134, 188)) * live
      let ring = pulse(b.impact, 0, 5, 7, 18)
      let cry = glare ? 0 : shout
      shift.y -= 0.055 * draw + 0.031 * ring
      shift.z += 0.062 * shout - 0.047 * draw
      neck.x += 0.12 * draw - 0.11 * cry
      head += V(0.16 * shout - 0.4 * cry, 0.28 * draw - 0.22 * ring, -0.15 * shout)
      reach += 0.058 * shout
      mouth += 1.02 * cry - 0.38 * (draw + ring)
      squint += (glare ? 0.55 : 0.14) * shout
      nearPaw += V(0.02, 0.105, 0.058) * draw
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ stage: V) {
      if b.targetsSelf { return }
      let t = b.age, h = b.impact
      if b.missed {
        let slip = pulse(t, 49, 85, 96, 138)
        let rise = arc(t, 49, 85), back = arc(t, 96, 138)
        travel = V(stage.x, 0.132 * rise + 0.078 * back, stage.z)
        shift.y -= 0.055 * pulse(t, 80, 86, 89, 104)
        body.z += 0.18 * slip
        neck.y -= 0.18 * slip
        head += V(-0.17, 0.34, -0.26) * slip
        mouth += 0.61 * slip
        tuck += 0.87 * rise + 0.54 * back
        return
      }
      let press = min(1, b.pressure) * weight * (1 - smooth(h, 3, 19))
      let grit = b.move == .sandAttack || b.move == .sandstorm || b.move == .mudSlap
      let quake = b.move == .earthquake || b.move == .magnitude
      let absorb = b.move == .absorb || b.move == .megaDrain || b.move == .gigaDrain
      let brace = smooth(t, 24, 97) * weight * (1 - smooth(h, 0, 7))
      let shake = sin(t * (grit ? 0.42 : 0.23)) * press
      shift += V(-0.014, -0.036, -0.035) * brace
      body.z -= 0.056 * shake
      neck.x += 0.069 * brace - 0.117 * press
      head += V(0.062, -0.103, -0.096) * brace + V(-0.14, 0.21, 0.115) * press
      head.y += 0.127 * shake
      blink = max(blink, (grit ? 1 : 0.37) * press)
      mouth += 0.44 * press - 0.33 * brace
      squint += 0.28 * brace
      if b.status || absorb {
        shift.z -= 0.057 * press
        nearPaw += V(0.026, 0.128, 0.057) * press
        if absorb { head.z += 0.095 * shake }
      }
      // The effect and the defender share a contact delay. A defender
      // bitten on four is hauled back on ten and only then thrown clear.
      let delay: Float
      switch b.move {
      case .bite, .earthquake, .thunderShock: delay = 4
      case .poisonSting, .dig, .doubleKick: delay = 7
      case .rockSlide, .spark: delay = 6
      case .mudSlap, .magnitude, .cut: delay = 3
      case .ember, .waterGun, .scratch: delay = 2
      default: delay = 0
      }
      let at = h - delay
      let end = 1 - smooth(h, 32, 37)
      let pinch = b.move == .bite ? pulse(h, 5, 10, 11, 16) : 0
      let second: Float
      switch b.move {
      case .doubleKick: second = b.knockout ? 0 : pulse(h, 19, 22, 23, 29)
      case .ember: second = 0.81 * pulse(h, 6, 9, 10, 16)
      case .magnitude: second = pulse(h, 11, 14, 15, 21)
      default: second = 0
      }
      let blow = pulse(at, 0, 3, 4, 10)
      let lag = pulse(at, 2, 7, 8, 15)
      let catchAt: Float = b.move == .bite ? 25 : quake || b.move == .dig ? 22 : 16
      let land = pulse(h, catchAt - 4, catchAt, catchAt + 1, catchAt + 8)
      let reset = b.knockout ? 0 : pulse(h, 28, 33, 33, 37)
      let down = b.knockout ? smooth(h, 10, 29) : 0
      if !b.status && !absorb {
        let carried = smooth(at, 0, 2) * (b.knockout ? 1 : end)
        travel = stage * carried
        travel.y = max(0, stage.y - 0.046 * land) * carried
        if b.knockout {
          // Stop on the far side of the skid instead of hopping back to
          // the original mark with the surviving defender's recovery.
          let stop = smooth(h, 12, 24)
          travel += (V(0.044, 0, -0.338) - travel) * stop
        }
        tuck += min(0.98, 5.3 * travel.y)
        stride -= 0.77 * tuck
      }
      shift += V(0.037, -0.048, -0.046) * blow + V(-0.056, 0.023, 0.061) * pinch
      shift.y -= (0.073 * land + 0.056 * reset) * (1 - down) + 0.108 * down
      body += V(-0.117, 0.158, 0.13) * blow + V(0.081, -0.12, -0.15) * second
      neck.x += -0.15 * lag + 0.097 * pinch + 0.102 * land * (1 - down)
      head += V(-0.21, 0.235, 0.27) * lag + V(-0.22, -0.38, -0.42) * second
      head += V(0.105, -0.174, -0.085) * land + V(0.066, 0.06, 0.081) * reset
      reach += 0.068 * pinch - 0.042 * blow
      mouth += 0.96 * lag + 0.69 * second - 0.41 * land
      blink = max(blink, pulse(at, 0, 2, 8, 19), second, down)
      cant += 0.18 * lag
      // Legs concertina outwards. The heavy chin hits last and rebounds
      // just once, leaving the lower jaw cracked open against the ground.
      if b.knockout {
        let rest = smooth(h, 14, 25)
        let pop = arc(h, 25, 33)
        fold = smooth(h, 12, 24)
        shift += (V(0.021, -0.112, 0.024) - shift) * rest
        body += (V(0.037, -0.076, -0.087) - body) * rest
        bib *= 1 - rest
        breathe *= 1 - rest
        neck += (V(0.313, 0.219, -0.055) - neck) * rest
        head += (V(0.217, 0.31, -0.357) - head) * rest - V(0.128, 0, -0.071) * pop
        nearPaw *= 1 - rest
        reach *= 1 - rest
        mouth += (-0.02 - mouth) * rest + 0.165 * pop
        blink = max(blink, smooth(at, 0, 2))
      }
    }

    mutating func victory(_ t: Float, _ weight: Float, turning: Bool) {
      let bow = pulse(t, 0, 10, 11, 18) * weight
      let hop = arc(t, 13, 39) * weight
      let boast = pulse(t, 14, 24, 31, 42) * weight
      let land = pulse(t, 35, 40, 42, 52) * weight
      let cock = pulse(t, 43, 54, 60, 78) * weight
      let second = pulse(t, 43, 49, 51, 55) * weight
      let snap = pulse(t, 51, 56, 58, 68) * weight
      if !turning { travel.y += 0.162 * hop }
      shift.y -= 0.069 * bow + 0.076 * land
      body += V(0.052, 0.127, 0.062) * bow + V(-0.139, -0.118, -0.137) * boast
      neck.x += 0.18 * bow - 0.139 * boast + 0.103 * land
      head += V(-0.246, 0.242, 0.157) * boast + V(-0.148, 0.31, -0.264) * cock
      head.x += 0.129 * land + 0.116 * snap
      mouth += 1.18 * boast - 0.37 * land + 0.91 * second - 0.45 * snap
      blink = max(blink, land, 0.68 * snap)
      nearPaw += V(0.035, 0.094, 0.086) * cock
      tuck += 0.91 * hop
      stride += 0.71 * hop
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 24, joints[0].name == "Abdomen", joints[5].name == "Mandible",
      joints[15].name == "RStar", joints[23].name == "RLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.inBattle && event.finish?.won == false
    var busy = max(pulse(cheer, 0, 9, 57, 79), won ? 1 : 0)
    var pose = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    if let b = shot {
      b.apply(&pose, actor: side)
      let rock = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end - 1)
      if b.side == side || !b.targetsSelf {
        let active = max(smooth(b.age, 0, 21) * weight, smooth(b.contact ?? 0, 0, 4))
        let fade = b.knockout ? (b.side == side ? smooth(b.impact, 70, 89) : 0) : smooth(b.impact, 26, 37)
        busy = max(busy, active * (1 - fade))
      }
    }
    let entering = shot == nil && event.inBattle && cheer == 0
      && (hero ? event.sending : (event.foeThrow ?? 0) >= 32)
    let touch = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
    let settle: Float = hero ? 7 : 15
    if entering { busy = 1 - smooth(touch, 1, settle) }
    var m = Motion(event.tick, 1 - busy)
    let axis = SIMD2<Float>(0.8, -0.6) * side
    var stage = V(dot(pose.position, SIMD2(axis.y, -axis.x)), pose.lift, dot(pose.position, axis))
    if let b = shot {
      if b.side == side {
        switch b.move {
        case .bite:
          let target = hero ? event.foe.species : event.ally.species
          m.bite(b, target == 288 || target == 337 || target == 332)
        case .sandAttack, .sandstorm, .mudSlap, .mudSport: m.sand(b, weight)
        case .earthquake, .magnitude, .rockSlide: m.stamp(b, weight)
        case .dig:
          m.dig(b)
          let diving = pulse(b.performanceAge, 25, 33, 246, 254) * (1 - smooth(b.impact, 25, 31))
          let keep = b.missed ? 1 - b.resolve : max(diving, pulse(b.impact, 0, 3, 25, 31))
          pose.tilt *= 1 - keep
          pose.yaw *= 1 - keep
          stage *= 1 - keep
        case .faintAttack where !b.missed:
          // The move carries the body into its shadow and out behind.
          pose.tilt = 0
          pose.yaw = 0
          stage = .zero
        default:
          if b.ranged { m.call(b, weight) } else { m.charge(b, weight) }
        }
        m.travel.x *= -side
        if b.knockout {
          m.victory((b.impact - 33) * 1.42, 1 - smooth(cheer, 0, 8), turning: false)
        }
      } else {
        // Retain the stage's final lift and shrink after the fall.
        if b.knockout { stage.y *= 1 - smooth(b.impact, 31, 36) }
        m.defend(b, weight, stage)
      }
    } else if entering {
      let drop = 1 - smooth(touch, -17, 0)
      let land = pulse(touch, -4, 1, 2, settle)
      m.tuck = drop
      m.neck.x += 0.24 * drop + 0.08 * land
      m.head += V(0.25, -0.17, 0.12) * drop
      m.blink = max(m.blink, land)
      m.mouth += 0.74 * drop - 0.43 * land
      m.shift.y -= 0.072 * land
    }
    if won {
      let hold = shot.map { smooth($0.impact, 68, 89) } ?? 1
      m.head += V(-0.216, 0.215, -0.166) * hold
      m.mouth += 0.42 * hold
    }
    if cheer > 0 {
      m.victory(cheer, 1, turning: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      pose.tilt += 0.12 * (dip - spring)
      // MoveFinish owns the lift. Turn only while all four feet are up.
      pose.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }
    // Field applies scale, pitch, lift and yaw after skinning. Work in
    // level stance space, replacing only the travel we have choreographed.
    let level = Q(angle: -pose.tilt, axis: right) * Q(angle: -pose.yaw, axis: up)
    let delta = level.act((m.travel - stage) / max(0.25, pose.scale))
    let world = transform(level, .zero, delta)
    return solve(joints, m, -side).map { world * $0 }
  }

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: front)
  }

  private static func transform(_ q: Q, _ pivot: V, _ target: V, _ scale: V = V(repeating: 1)) -> Matrix {
    var m = Matrix(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(target - q.act(pivot * scale), 1)
    return m
  }

  private static func point(_ m: Matrix, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func solve(_ j: [RescueJoint], _ m: Motion, _ near: Float) -> [Matrix] {
    let mirror = V(1, near, near)
    let shift = m.shift * V(near, 1, 1)
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    out[0] = transform(turn(m.body * mirror), j[0].pivot, j[0].pivot + shift)
    func joint(_ i: Int, _ angles: V, _ offset: V = .zero, _ scale: V = V(repeating: 1)) {
      let a = j[i].pivot
      out[i] = out[j[i].parent] * transform(turn(angles * mirror), a, a + offset, scale)
    }
    joint(1, m.bib)
    let gather = max(0, -shift.y - 0.037)
    joint(2, -m.body * 0.72, up * (gather - 0.018 * m.breathe),
      V(1 + 0.053 * m.breathe + 0.18 * m.fold, 1, 1 + 0.034 * m.breathe))
    joint(3, m.neck)
    let gape = max(0, min(0.72, m.mouth))
    let seal = max(0, min(1, -m.mouth)) * (50 / 768)
    joint(4, m.head - right * (0.51 * gape), front * m.reach)
    joint(5, right * gape)
    joint(6, .zero, -up * seal)
    joint(7, .zero, up * seal)

    for i in [8, 15] {
      let s: Float = i == 8 ? 1 : -1
      let lead = s * near
      let squeeze = min(1, max(m.blink, m.squint + lead * m.cant))
      // The decals are solid discs with separate raised stars. Squeeze
      // the painted sockets with them, tucking the glints inside on shut.
      let lid = i == 8 ? 22 : 23
      let inset = smooth(squeeze, 0.69, 0.84)
      let width = 1 + 0.09 * squeeze
      let height = 1 - 0.87 * squeeze
      let sink = up * (-0.009 * squeeze)
      joint(lid, .zero, sink, V(1, height, width))
      let depth = 0.004 + 0.019 * inset
      joint(i, .zero, sink - right * (s * depth), V(1 - 0.36 * inset, height, width))
      for root in [i + 1, i + 4] {
        let fore = root == i + 1
        out[root] = out[j[root].parent]
        let socket = point(out[root], j[root].pivot)
        let knee = j[root + 1].pivot
        let sole = j[root + 2].pivot
        let paw = fore ? (lead > 0 ? m.nearPaw : m.farPaw) : .zero
        let tuck = min(1, m.tuck) * (fore ? 0.91 + 0.09 * lead : 0.78 - 0.14 * lead)
        let pitch = 0.36 * tuck - 0.74 * paw.y - (fore ? 0.21 : -0.19) * m.stride
        let pad = turn(V(pitch, s * 0.28 * m.fold, 0))
        var target = sole + paw * V(s, 1, 1)
        target.x += s * (0.107 * m.fold - 0.028 * tuck)
        target.z += (fore ? 0.159 : -0.125) * m.stride + (fore ? 0.101 : -0.106) * m.fold
        if !fore { target.z -= 0.049 * tuck }
        target.y += 0.104 * abs(sin(pitch)) + 0.066 * tuck + 0.15 * m.fold * (1 - m.fold)
        // Solve from both ends. The outside of the curved leg bows out
        // under load, while the inside stays clear of the scalloped bib.
        let line = target - socket
        let ratio = 1 - knee.y / j[root].pivot.y
        let flex = min(0.144, max(0, j[root].pivot.y + line.y))
        let kneeOut = 0.048 + 0.241 * flex
        let bend = V(s * kneeOut, 0.02 * flex, (fore ? -0.17 : 0.19) * flex)
        let midway = socket + line * ratio + bend
        let swing = Q(from: normalize(sole - j[root].pivot), to: normalize(line))
        let angle = simd_slerp(swing, pad, 0.28)
        out[root + 1] = transform(angle, knee, midway)
        out[root + 2] = transform(pad, sole, target)
      }
    }
    return out
  }
}
