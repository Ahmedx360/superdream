import simd

// Regular #344 (BPEE 319). The belly is the ballast. The wheel indexes in
// eighth turns above it and the two free cannons can hold a line of fire
// while the clay turns underneath. All distances are in battle tiles.
enum ClaydolRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func place(_ p: V, _ q: Q, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(p), 1)
    return m
  }

  private struct Cannon {
    // Orbit from the lateral, height above bind zero, radius. Aim is
    // independent: azimuth towards the opponent, elevation, barrel stroke.
    var orbit: V
    var aim: V
    var plant: Float = 0
    var drop: Float = 0

    mutating func pose(_ w: Float, _ position: V, _ direction: V) {
      orbit += (position - orbit) * w
      aim += (direction - aim) * w
    }
  }

  private struct Doll {
    // Positive X, yaw and roll are authored towards the camera-side arm.
    var shift = V.zero
    var belly = V.zero
    var wheel = V.zero
    var crown = V.zero
    var tuck: Float = 0
    var lead: Cannon
    var far: Cannon
    var focus: Float = 0
    var shut: Float = 0
    var smile: Float = 0
    var sight = V2.zero
    var sweep: Float = 0
    var ripple: Float = 0
    var ram: Float = 0
    var down: Float = 0
    var bounce: Float = 0
    var recall: Float = 0
    let watch: Float
    let time: Float

    init(_ tick: Int, _ quiet: Float, _ hero: Bool) {
      // Follow a sound with the pupils, pass it to the next pair of eyes,
      // look a second time and let the vessel unwind under the wheel.
      let frame = tick + (hero ? 0 : 101)
      let t = Float(frame % 474)
      time = Float(frame) / 60
      watch = quiet
      let check = pulse(t, 57, 69, 108, 129)
      let glance = pulse(t, 248, 258, 291, 317)
      let step = pulse(t, 68, 94, 160, 199) - pulse(t, 260, 279, 358, 403)
      let catchUp = pulse(t, 86, 94, 95, 110) - pulse(t, 268, 279, 281, 296)
      let inspect = pulse(t, 101, 135, 143, 178)
      let lift = sin(2.18 * time)
      let drift = sin(1.09 * time - 0.57)
      let lag = sin(2.18 * time - 1.13)
      let energy = 0.26 + 0.74 * quiet
      shift = V(0.056 * drift, 0.073 * lift, 0.044 * lag) * energy
      shift += V(0.052, -0.091, 0.078) * (inspect * quiet)
      shift.y += 0.222
      belly = V(0.043 * lag, -0.16 * drift, 0.069 * drift) * energy
      belly.y -= 0.25 * step * quiet
      wheel = V(0.042 - 0.034 * lift, 0.1 * drift, -0.057 * drift) * energy
      wheel.y += (step * 1.025 + 0.117 * catchUp) * quiet
      wheel.x += (0.132 * inspect - 0.085 * glance) * quiet
      wheel.z += (0.106 * check - 0.09 * glance) * quiet
      crown = V(-0.045 * lag, 0, -0.11 * catchUp * quiet)
      sight = V2(0.91 * (check - glance) - 0.39 * step, -0.54 * inspect + 0.47 * glance) * quiet
      tuck = -0.17 * lag * energy
      // Open the pair across the viewing diagonal on each side. The
      // back of the ally and the front of the opponent face the lens.
      let fan: Float = hero ? 1 : -1
      let patrol = (0.21 * drift + 0.16 * step) * quiet + 0.52 * fan
      let trail = sin(2.18 * time - 2.06) * energy
      lead = Cannon(orbit: V(0.12 + patrol, 0.51 + 0.065 * trail, 0.8),
                    aim: V(0.78 + 0.58 * patrol, -0.36 + 0.16 * lag * energy, 0))
      far = Cannon(orbit: V(0.09 - patrol, 0.56 - 0.054 * lag * energy, 0.78),
                   aim: V(0.53 - 0.55 * patrol, -0.19 - 0.2 * trail, 0))
      lead.pose(inspect * quiet, V(0.35 + 0.45 * fan, 0.67, 0.89), V(1.63, -0.51, 0.019))
      far.pose(glance * quiet, V(0.28 - 0.42 * fan, 0.82, 0.97), V(1.27, 0.32, 0.014))
    }

    mutating func emerge(_ t: Float, _ end: Float) {
      let folded = 1 - smooth(t, 3, end - 4)
      let spread = pulse(t, 6, 15, 16, end)
      let sink = pulse(t, 14, end - 5, end - 4, end)
      shift.y -= 0.125 * sink
      belly += V(0.29, -1.73, -0.18) * folded
      wheel += V(-0.16, 2.84, 0.21) * folded + V(0.09, -0.23, 0.05) * sink
      crown.y -= 0.073 * folded
      shut = folded
      tuck += folded
      lead.pose(folded, V(1.12, 0.4, 0.72), V(1.96, -1.14, -0.047))
      far.pose(folded, V(1.12, 0.4, 0.72), V(1.96, -1.14, -0.047))
      lead.pose(spread, V(-0.49, 0.99, 1.04), V(-0.23, 0.85, 0.037))
      far.pose(spread, V(0.29, 0.86, 1.04), V(0.77, 0.69, 0.037))
    }

    // Close the backs of the sockets in succession, draw the two bores
    // together around the knot, then pull it apart like a pair of calipers.
    mutating func psychic(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let draw = pulse(t, 4, 37, 44, 63) * live
      let snap = pulse(t, 44, 62, 69, 97) * live
      let hold = smooth(t, 71, 115) * live
      let pinch = pulse(h, 0, 4, 5, 12)
      let tear = pulse(h, 4, 11, 12, 23)
      let trail = pulse(h, 13, 21, 23, 36)
      let sway = sin((t + max(0, h) - 86) * 0.115) * hold
      shift += V(-0.04, -0.117, -0.075) * draw + V(0, 0.096, 0.051) * snap
      shift.y += 0.076 * hold - 0.088 * pinch - 0.109 * trail
      belly += V(-0.18, -0.72, 0.14) * draw + V(0.24, 0.43, -0.14) * snap
      belly += V(-0.11, 0.19, 0.13 * sway) * hold + V(0.19, -0.47, 0.08) * pinch
      belly += V(-0.24, 0.45, -0.18) * tear + V(0.12, -0.14, 0.09) * trail
      wheel += V(0.09, 1.52, -0.18) * draw + V(-0.1, -1.23, 0.12) * snap
      wheel += V(0.16, -0.16, -0.22 * sway) * hold
      wheel.y += 1.23 * pinch - 1.21 * tear + 0.35 * trail
      crown += V(-0.13, -0.073, 0.06) * draw + V(0.13, 0.046, -0.1) * snap
      crown.y += 0.042 * hold - 0.081 * pinch
      tuck += snap + 0.66 * hold
      focus = max(snap, hold, pinch)
      sweep = smooth(t, 12, 52) * live
      ripple = smooth(t, 12, 52)
      shut = 0.77 * draw + 0.42 * tear
      sight.y -= 0.63 * hold
      lead.pose(draw, V(-0.74, 0.72, 0.97), V(-0.61, 0.82, -0.049))
      far.pose(draw, V(-0.33, 0.47, 0.8), V(0.07, -0.83, -0.045))
      lead.pose(snap, V(1.19, 0.57, 0.91), V(2.09, 0.01, 0.05))
      far.pose(snap, V(1.19, 0.57, 0.91), V(2.09, 0.01, 0.05))
      let reach: Float = b.side > 0 ? 1.24 : 0.89
      lead.pose(hold, V(reach, 0.66 + 0.24 * sway, 1.12), V(1.92, -0.16 - 0.29 * sway, 0))
      let counter: Float = b.side > 0 ? -0.29 : 0.89
      far.pose(hold, V(counter, 0.66 - 0.24 * sway, 1.04), V(1.92, -0.16 + 0.29 * sway, 0))
      lead.pose(pinch, V(1.27, 0.53, 0.87), V(2.04, -0.19, 0.051))
      far.pose(pinch, V(1.27, 0.53, 0.87), V(2.04, -0.19, 0.051))
      lead.pose(tear, V(-0.42, 0.89, 1.08), V(-0.9, 0.81, -0.053))
      far.pose(tear, V(0.02, 0.33, 0.99), V(-0.47, -0.71, -0.053))
      lead.pose(trail, V(-0.58, 0.28, 0.83), V(-0.64, -0.72, 0))
      far.pose(trail, V(0.57, 0.77, 0.96), V(1.25, 0.31, 0))
    }

    // The two pistons strike on MoveQuake's frame 54. Magnitude tests
    // each in turn on 28 and 55, then brings both down together on 84.
    mutating func quake(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let fault = b.move == .earthquake
      let wait = weight * (1 - smooth(h, 0, 5))
      let lift = pulse(t, 20, 36, 40, 54) * wait
      let coil = pulse(t, 1, 17, 20, 33) * wait
      let strike = pulse(h, 0, 4, 7, 16)
      let echo = fault ? 0 : pulse(h, 7, 11, 13, 19)
      let release = pulse(h, 9, 19, 20, 31)
      let settle = pulse(h, 23, 29, 30, 37)
      var pound: Float = 0
      var cant: Float = 0
      if fault {
        pound = pulse(t, 42, 54, 59, 76) * wait
        shift.y += 0.32 * lift - 0.139 * coil
        belly += V(-0.24, -0.63, 0.26) * lift + V(0.17, 0.4, -0.13) * coil
        wheel.y += 1.6 * lift - 0.38 * coil
        lead.pose(lift, V(0.51 * b.side, 0.96, 1.05), V(0.45 * b.side, 0.95, -0.04))
        far.pose(lift, V(-0.44 * b.side, 1.11, 1.08), V(-0.32 * b.side, 1.19, -0.04))
        lead.plant = pulse(t, 37, 54, 60, 79) * wait
        far.plant = pulse(t, 42, 54, 60, 74) * wait
      } else {
        let first = pulse(t, 15, 28, 30, 42) * wait
        let second = pulse(t, 39, 55, 58, 71) * wait
        let both = pulse(t, 66, 84, 88, 102) * wait
        cant = first - second
        pound = 0.6 * first + 0.8 * second + both
        lead.plant = first + both
        far.plant = max(second, both)
        lead.pose(second, V(-0.31, 0.97, 1.09), V(-0.3, 0.87, -0.045))
        far.pose(first, V(0.08, 0.95, 1.04), V(0.73, 0.73, -0.03))
      }
      let hold = smooth(t, fault ? 56 : 90, fault ? 91 : 119) * wait
      let shake = sin(0.29 * (t + max(0, h))) * hold
      let crush = max(pound, strike, echo)
      shift.y += 0.05 * hold - 0.163 * crush + 0.13 * release - 0.109 * settle
      shift.x += 0.084 * cant
      belly += V(0.21, 0.34, -0.28 * cant) * crush + V(-0.16, -0.38, 0.15) * release
      belly.z += 0.057 * shake
      wheel += V(0.084, -1.11, 0.2 * cant) * crush + V(-0.12, 0.41, -0.09) * release
      wheel.y += 0.17 * shake
      crown.y -= 0.09 * crush + 0.018 * shake
      tuck += lift + release
      focus = max(lift, hold)
      shut = 0.89 * crush
      lead.pose(hold, V(0.47, 0.44 + 0.039 * shake, 0.84), V(1.04, -1.16, 0.02))
      far.pose(hold, V(-0.17, 0.48 - 0.039 * shake, 0.83), V(-0.21, -1.02, 0.02))
      lead.plant = min(1, lead.plant + strike)
      far.plant = min(1, far.plant + (fault ? strike : echo))
      lead.pose(release, V(0.09, 0.87, 1.02), V(0.43, 0.58, -0.045))
      far.pose(release, V(-0.42, 0.78, 1.01), V(-0.83, 0.41, -0.045))
    }

    // A flying pile driver. Orbit the leading sphere from behind the
    // wheel to dead ahead. It travels on its own after the body brakes.
    mutating func charge(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let hook = b.move == .tackle && b.side < 0
      let wind = pulse(t, 8, 64, 78, 134) * weight * (1 - smooth(h, 0, 6))
      let approach = smooth(t, 88, hook ? 196 : 179) * weight
      let advance = approach * (1 - smooth(h, 1, 15))
      let commit = hook ? smooth(b.contact ?? 0, 0, 5) : smooth(h, 0, b.move == .tackle ? 2 : 4)
      let drive = commit * (1 - smooth(h, 4, 14))
      let brake = pulse(h, 3, 10, 12, 22)
      let returnArc = pulse(h, 9, 19, 20, 31)
      let catchUp = pulse(h, 23, 29, 30, 37)
      // The foe gets five closing frames after confirmation. The ally's
      // spark is immediate, so leave only the barrel extension in reserve.
      let ready = (hook ? 0.36 : b.move == .tackle ? 0.94 : 0.82) * approach
      let send = (ready + (1 - ready) * commit) * (1 - smooth(h, 4, 16))
      ram = send
      shift += V(-0.081, -0.118, -0.129) * wind + V(0, 0.164, 0) * advance
      shift.y += 0.14 * returnArc - 0.124 * catchUp
      belly += V(-0.19, 0.91, 0.24) * wind + V(0.24, -0.66, -0.18) * send
      belly += V(-0.26, -0.49, 0.27) * brake + V(0.13, 0.44, -0.17) * returnArc
      wheel += V(0.18, -1.68, -0.14) * wind + V(-0.14, 1.46, 0.13) * send
      wheel += V(0.12, -0.79, -0.18) * brake + V(-0.08, -0.54, 0.16) * returnArc
      crown.x -= 0.16 * advance - 0.28 * brake + 0.08 * catchUp
      tuck += advance - 0.67 * brake
      focus = max(wind, advance, drive)
      shut = 0.66 * brake
      lead.pose(wind, V(-1.08, 0.77, 1.02), V(-0.91, 0.65, -0.05))
      far.pose(wind, V(0.94, 0.47, 0.91), V(1.86, -0.26, 0.017))
      lead.pose(advance, V(0.91, 0.56, 0.87), V(1.94, -0.31, -0.042))
      far.pose(max(advance, drive), V(-0.96, 0.46, 0.9), V(-1.17, 0.09, 0.017))
      lead.pose(brake, V(0.51, 0.85, 1.06), V(1.04, 0.78, -0.057))
      far.pose(brake, V(0.38, 0.31, 0.81), V(0.93, -0.64, 0))
      lead.pose(returnArc, V(-0.46, 0.64, 0.89), V(-0.58, -0.24, 0))
      far.pose(returnArc, V(0.54, 0.76, 1.01), V(1.38, 0.34, -0.013))
    }

    // Keep the stage's burrow or rolling shell. Spin the vessel inside
    // it, with the eye wheel counter-rotating on the same spindle. Finish
    // any interrupted revolution on recovery without unwinding backwards.
    mutating func spin(_ b: BattleBeat, _ weight: Float) {
      let drill = b.move == .dig
      let t = b.performanceAge, h = b.impact
      let load = pulse(t, 2, 19, 23, 41) * weight * (1 - smooth(h, 0, 5))
      let turn = smooth(t, 23, drill ? 62 : 98)
      let flight = smooth(t, 24, 47) * weight * (1 - smooth(h, 6, 18))
      let angle = 2 * Float.pi * (turn + (1 - turn) * smooth(h, 0, 24))
      let breach = pulse(h, 2, 7, 8, 16)
      let brake = pulse(h, 10, 18, 19, 31)
      shift.y -= 0.15 * load + 0.13 * flight
      belly += V(0.15, -0.58, 0.24) * load + V(-0.12, 0.73, -0.22) * brake
      belly.y += angle
      wheel.y += 0.59 * load - 2 * angle - 0.88 * brake
      crown.y -= 0.057 * flight
      tuck += flight
      shut = flight * (1 - breach)
      focus = breach
      let pitch: Float = drill ? -1.48 : -0.17
      lead.pose(flight, V(0.19, 0.42, 0.76), V(0.26, pitch, drill ? 0.041 : -0.069))
      far.pose(flight, V(-0.19, 0.42, 0.76), V(-0.26, pitch, drill ? 0.041 : -0.069))
      lead.pose(breach, V(0.77, 1.01, 1.07), V(1.12, 0.69, 0.03))
      far.pose(breach, V(-0.53, 0.77, 0.98), V(-0.82, 0.39, 0.03))
    }

    mutating func stone(_ b: BattleBeat, _ live: Float) {
      let slide = b.move == .rockSlide
      let tomb = b.move == .rockTomb
      let t = b.performanceAge, h = b.impact
      let draw = pulse(t, 6, 33, 41, 66) * live
      let raise = pulse(t, 38, 80, tomb ? 119 : 94, tomb ? 157 : 138) * live
      let cast = pulse(t, tomb ? 116 : 87, tomb ? 149 : 109, 179, 222) * live
      let chop = pulse(h, 0, slide ? 6 : 4, 8, 19)
      let recovery = pulse(h, 10, 19, 20, 34)
      let pull = max(cast, chop)
      shift.y += -0.141 * draw + 0.131 * raise - 0.154 * chop + 0.081 * recovery
      belly += V(0.15, -0.28, -0.07) * draw + V(-0.23, 0.72, 0.18) * raise
      belly += V(0.21, -0.53, -0.21) * pull + V(-0.12, 0.29, 0.12) * recovery
      wheel += V(-0.084, -1.47, -0.06) * raise + V(0.11, 1.29, 0.13) * pull
      crown += V(0.08, 0.043, 0.11) * raise - V(0.17, 0.075, 0.13) * chop
      sight.y += 0.91 * raise - 0.57 * pull
      focus = pull
      shut = 0.41 * draw + 0.57 * chop
      lead.pose(draw, V(0.48, 0.39, 0.82), V(0.62, -1.31, 0.03))
      far.pose(draw, V(-0.23, 0.34, 0.77), V(-0.16, -1.18, 0.026))
      lead.pose(raise, V(-0.57, 1.31, 1.14), V(0.71, 1.26, 0.035))
      far.pose(raise, V(0.67, 0.95, 1.03), V(1.74, 0.81, 0.028))
      lead.pose(pull, V(0.95, 0.42, 0.96), V(1.91, -0.55, 0.055))
      far.pose(pull, V(-0.36, 0.8, 1.04), V(-0.42, 0.21, -0.034))
      far.pose(chop, V(0.73, 0.37, 0.86), V(1.34, -0.91, 0.039))
      lead.pose(recovery, V(0.17, 0.78, 0.99), V(0.51, 0.56, -0.057))
    }

    // Lock the cannons face to face to set a screen, or draw a broad
    // circle around the body with them to raise a sandstorm.
    mutating func ward(_ b: BattleBeat, _ live: Float) {
      let t = b.age
      let wind = b.move == .sandstorm
      let load = pulse(t, 6, 31, 34, 58) * live
      let seal = pulse(t, 28, 66, 76, 102) * live
      let guardUp = pulse(t, 71, 99, 147, 201) * live
      let arc = pulse(t, 52, 97, 102, 149) * live
      let release = pulse(t, 143, 167, 171, 206) * live
      shift.y += 0.087 * guardUp - 0.14 * load - 0.093 * release
      belly += V(0.21, 0.57, -0.16) * load + V(-0.12, -0.51, 0.12) * seal
      wheel.y += -1.31 * load + 1.29 * seal + (wind ? 2.42 : 0.75) * arc
      crown.y += 0.049 * seal - 0.062 * release
      shut = max(0.55 * load, 0.92 * seal, 0.4 * release)
      focus = guardUp
      lead.pose(load, V(-0.3, 0.39, 0.81), V(-0.68, -1.05, -0.043))
      far.pose(load, V(-0.3, 0.39, 0.81), V(-0.68, -1.05, -0.043))
      lead.pose(seal, V(1.14, 0.68, 1.02), V(2.98, 0, 0.038))
      far.pose(seal, V(1.14, 0.68, 1.02), V(2.98, 0, 0.038))
      if wind {
        belly.z += 0.2 * arc
        lead.pose(guardUp, V(1.05 - 1.96 * arc, 0.46 + 0.63 * arc, 1.09), V(-0.78, 0.62, 0.022))
        far.pose(guardUp, V(-0.94 + 1.89 * arc, 1.14 - 0.7 * arc, 1.07), V(1.15, -0.49, 0.022))
      } else {
        lead.pose(guardUp, V(0.64, 1.15, 1.08), V(1.86, 0.84, 0.017))
        far.pose(guardUp, V(0.68, 0.37, 0.81), V(1.95, -0.69, 0.017))
      }
      lead.pose(release, V(0.22, 0.43, 0.83), V(0.03, -0.66, -0.036))
      far.pose(release, V(0.24, 0.87, 1), V(0.65, 0.57, -0.031))
    }

    mutating func volley(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let draw = pulse(t, 5, 43, 46, 63) * live
      let lock = smooth(t, 39, 65) * live
      let first = pulse(t, 52, 62, 64, 78) * live
      let next = pulse(t, 75, 83, 85, 105) * live
      let kick = pulse(h, 0, 5, 7, 16)
      let dip = pulse(h, 9, 17, 18, 32)
      let spread = max(first, next, kick)
      shift.y += 0.09 * lock - 0.129 * draw - 0.1 * dip
      shift.z -= 0.083 * spread
      belly += V(0.16, -0.55, 0.18) * draw - V(0.21, 0, 0) * spread
      belly.y += 0.41 * (first - next) + 0.19 * dip
      wheel.y += 1.3 * draw - 0.81 * first + 0.83 * next - 0.53 * kick
      crown.x -= 0.18 * spread
      focus = lock
      shut = 0.51 * draw + 0.44 * kick
      lead.pose(draw, V(-0.49, 0.59, 0.95), V(-0.11, 0.48, -0.04))
      far.pose(draw, V(0.29, 0.45, 0.83), V(0.31, -0.72, -0.04))
      lead.pose(lock, V(0.93, 0.48, 0.91), V(1.91, -0.14, 0.04))
      far.pose(lock, V(0.79, 0.66, 1.03), V(1.96, -0.24, 0.04))
      lead.pose(max(first, kick), V(0.39, 0.73, 0.86), V(1.59, 0.41, -0.071))
      far.pose(max(next, kick), V(0.28, 0.78, 0.94), V(1.38, 0.57, -0.071))
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float) {
      guard !b.targetsSelf else { return }
      let t = b.performanceAge, h = b.impact
      if b.missed {
        let slip = pulse(b.age, 45, 83, 94, 134)
        let peek = pulse(b.age, 76, 98, 102, 139)
        shift.y += 0.118 * slip
        belly += V(-0.09, 0.59, -0.34) * slip
        wheel += V(0.13, -1.69, 0.21) * peek
        lead.pose(slip, V(-0.93, 0.47, 0.89), V(-0.87, -0.44, -0.019))
        far.pose(peek, V(0.66, 0.87, 1.08), V(1.63, 0.53, 0.03))
        focus = peek
        return
      }
      // The HP edge starts several incoming projectiles' final flight.
      let delay: Float
      switch b.move {
      case .bite, .thunderShock, .earthquake: delay = 4
      case .rockSlide, .armThrust, .spark, .flameWheel: delay = 6
      case .poisonSting, .rollout, .doubleKick, .focusPunch, .dig: delay = 7
      case .rockSmash, .bide: delay = 8
      case .mudSlap, .leafBlade, .magnitude: delay = 3
      case .fireBlast: delay = 5
      default: delay = 0
      }
      let hit = h - delay
      let wait = weight * (1 - smooth(hit, 0, 6))
      let stone = b.move == .rockSlide || b.move == .rockTomb
      let pressure = min(1, b.pressure) * wait
      let brace = max(pressure, smooth(t, 53, 115) * wait * (b.status ? 0 : 1))
      let wrench = sin(0.37 * time * 60) * pressure
      shift.y += (stone ? -0.109 : 0.06) * brace - 0.066 * pressure
      belly += V(0.17, -0.43, 0.11) * brace
      wheel += V(stone ? -0.22 : -0.086, 0.47, -0.09) * brace
      wheel.y += 0.129 * wrench
      sight.y += stone ? 0.85 * brace : -0.41 * brace
      focus = brace
      shut = 0.41 * pressure
      lead.pose(brace, V(0.88, 0.91, 1.07), V(1.49, 0.71 + 0.17 * wrench, -0.018))
      far.pose(brace, V(0.93, 0.46, 0.79), V(1.98, -0.23, -0.031))
      guard h >= 0 else { return }
      let strike = pulse(hit, 0, 4, 5, 14)
      let spin = pulse(hit, 2, 8, 9, 18)
      let sag = pulse(hit, 8, 15, 16, 26)
      let straighten = pulse(hit, 15, 22, 23, 33) * (1 - smooth(h, 30, 37))
      shift.y += (stone ? -0.18 : 0.067) * strike - 0.15 * sag + 0.073 * straighten
      shift.z -= 0.092 * strike
      belly += V(stone ? 0.26 : -0.38, -0.67, -0.32) * strike
      belly += V(0.24, 0.46, 0.18) * sag - V(0.085, 0.21, 0.08) * straighten
      wheel += V(stone ? 0.09 : -0.15, 1.44, 0.19) * spin
      wheel += V(0.12, -0.81, -0.15) * sag + V(-0.09, 0.21, 0.061) * straighten
      crown += V(0.23, -0.083, 0.14) * spin - V(0.21, 0.009, 0.16) * sag
      shut = max(shut, pulse(hit, 0, 2, 8, 18))
      tuck += 0.93 * strike - 0.37 * sag
      lead.pose(spin, V(-0.73, 1.18, 1.12), V(-1.05, 1.01, -0.06))
      far.pose(strike, V(0.52, 0.18, 1.07), V(0.45, -1.04, -0.06))
      far.pose(spin, V(-0.48, 0.43, 0.94), V(-1.24, 0.17, 0))
      lead.pose(sag, V(-0.19, 0.28, 0.88), V(-0.26, -1.12, 0.02))
      far.pose(sag, V(0.18, 0.76, 0.98), V(1.36, 0.58, 0))
      if b.knockout {
        // One orbit fails, the vessel falls on its low foot, the other
        // orb skips past it and the last eye closes. Release to recall.
        let crash = min(1, max(0, (h - 12) / 14))
        let skip = min(1, max(0, (h - 26) / 7))
        let tip = smooth(h, 12, 29)
        down = crash * crash
        bounce = 0.173 * skip * (1 - skip)
        recall = smooth(h, 33, 42)
        shift += (V(0.083, shift.y, 0.031) - shift) * smooth(h, 10, 23)
        belly += (V(0.53, -0.47, -0.46) - belly) * tip
        belly.z -= 0.092 * pulse(h, 22, 26, 27, 34)
        wheel += (V(0.16, 1.79, -0.114) - wheel) * smooth(h, 11, 32)
        crown += (V(0.22, -0.093, 0.09) - crown) * tip
        tuck *= 1 - tip
        shut = max(shut, smooth(h, 12, 22))
        lead.drop = smooth(h, 9, 23)
        far.drop = smooth(h, 15, 30)
        lead.pose(lead.drop, V(-0.26, 0.2, 0.93), V(0.36, 0.027, -0.05))
        far.pose(far.drop, V(0.67, 0.2, 0.88), V(1.53, -0.13, -0.045))
      }
    }

    mutating func salute(_ t: Float, _ w: Float, _ facing: Float) {
      let dip = pulse(t, 0, 9, 10, 19) * w
      let rise = pulse(t, 8, 23, 32, 49) * w
      let fan = pulse(t, 12, 29, 37, 56) * w
      let bow = pulse(t, 36, 48, 53, 69) * w
      let recover = pulse(t, 52, 64, 66, 79) * w
      shift.y += 0.125 * rise - 0.108 * dip - 0.163 * bow + 0.04 * recover
      belly += V(0.19, 0.37, 0.13) * dip + V(-0.23, -0.71, -0.18) * rise
      belly += V(0.33, 0.37, 0.11) * bow - V(0.1, 0.09, 0.05) * recover
      wheel += V(-0.071, -0.59, 0.13) * dip + V(0.12, 2.28, 0.21) * rise
      wheel += V(0.17, -1.18, -0.18) * bow + V(-0.081, 0.37, 0.12) * recover
      crown.y += 0.058 * fan - 0.081 * bow
      tuck += rise
      lead.pose(dip, V(0.74, 0.43, 0.79), V(1.18, -0.87, -0.041))
      far.pose(dip, V(0.74, 0.43, 0.79), V(1.18, -0.87, -0.041))
      lead.pose(rise, V(0.51 * facing, 1.41, 1.14), V(0.38 * facing, 1.25, 0.05))
      far.pose(fan, V(-0.48 * facing, 1.28, 1.12), V(-0.28 * facing, 1.01, 0.05))
      lead.pose(bow, V(0.94, 0.54, 0.96), V(2.47, -0.39, 0))
      far.pose(bow, V(0.94, 0.54, 0.96), V(2.47, -0.39, 0))
      smile = max(fan, bow)
      shut = max(shut, bow, 0.38 * dip)
    }
  }

  private enum Travel { case stage, cast, stamp, ram }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 319, joints.count == 33, joints[0].name == "Vessel",
      joints[1].name == "EyeWheel", joints[8].name == "RBore", joints[32].name == "Seed7"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer: Float = hero ? event.finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 62, 79)
    var weight: Float = 0
    var win: Float = 0
    if let b = beat {
      b.apply(&stage, actor: side)
      let rock = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if b.side == side || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 14) * weight * (1 - smooth(b.impact, 21, 37)))
      }
      if b.knockout && b.side == side {
        win = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.47
        busy = max(busy, pulse(win, 0, 9, 63, 79))
      } else if b.knockout {
        busy = max(busy, smooth(b.impact, 0, 8))
      }
    }
    var doll = Doll(event.tick, 1 - busy, hero)
    var travel = Travel.stage
    if let b = beat {
      if b.side == side {
        let live = weight * (1 - smooth(b.impact, 0, 12))
        travel = .cast
        switch b.move.rawValue {
        case "confusion", "psychic", "psybeam", "psywave", "extrasensory":
          doll.psychic(b, live)
        case "earthquake", "magnitude":
          travel = .stamp
          doll.quake(b, weight)
        case "rollout", "rapid spin", "dig":
          doll.spin(b, weight)
        case "rock throw", "rock tomb", "rock slide", "ancient power", "ancientpower":
          doll.stone(b, live)
        case "light screen", "reflect", "cosmic power", "sandstorm":
          doll.ward(b, live)
        default:
          if b.targetsSelf || b.move == .block {
            if b.move == .defenseCurl { travel = .stage }
            doll.ward(b, live)
          } else if b.ranged {
            doll.volley(b, live)
          } else {
            travel = .ram
            doll.charge(b, weight)
          }
        }
        if win > 0 { doll.salute(win, 1 - smooth(cheer, 0, 8), side) }
      } else {
        doll.receive(b, weight)
      }
    } else if event.inBattle && cheer == 0 {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      let end: Float = hero ? 34 : 33
      if t >= 0 && t < end { doll.emerge(t, end) }
    }
    if cheer > 0 {
      doll.salute(cheer, 1, -1)
      // MoveFinish supplies the victory hop and turn towards the trainer.
      let up = sin(.pi * smooth(cheer, 13, 39))
      let low = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (low - up)
    }
    // Only cancel components that this performance replaces. Preserve the
    // scene's turn to the trainer, scale, flash and ordinary knockback.
    var cancel = stage
    if travel == .stage { cancel.yaw = 0 }
    if travel != .ram && travel != .stamp {
      cancel.position = .zero
      cancel.lift *= doll.down * (1 - doll.recall)
    }
    if let b = beat {
      if b.side != side && b.knockout && b.impact > 12 {
        // Some hits run a return step even after a faint. Re-sample the
        // landing mark on the same shot so skipped frames give the same
        // result and the fallen cannons stay there until recall.
        var landing = b
        landing.contact = (b.contact ?? 0) - b.impact + 23
        var end = Pose(position: .zero, yaw: 0)
        landing.apply(&end, actor: side)
        let stop = smooth(b.impact, 12, 23)
        cancel.position = (stage.position - end.position) * stop
        cancel.yaw = stage.yaw * stop
      } else if b.side == side && (b.move == .rockThrow || b.move == .rockTomb) {
        // The stage heave freezes at the HP write. Coast back on the
        // independent clock before the next announcement takes over.
        let settle = smooth(b.impact, 7, 33)
        cancel.position = stage.position * settle
        cancel.lift = stage.lift * settle
      } else if b.side != side && !b.missed {
        // Damage can arrive during the last frames of a timeout. Retain
        // the exact amount of guard already released at the splice.
        let fade = (1 - weight) * (1 - smooth(b.impact, 0, 7))
        cancel.position = stage.position * fade
        cancel.lift = stage.lift * fade
      }
    }
    let axis = V2(0.8, -0.6) * side
    let across = dot(cancel.position, V2(axis.y, -axis.x))
    let step = V(across, 0, dot(cancel.position, axis))
    let origin = (travel == .stamp ? .zero : step) + up * cancel.lift
    let undo = Q(angle: -cancel.tilt, axis: right) * Q(angle: -cancel.yaw, axis: up)
    return solve(joints, doll, side, undo, origin, step)
  }

  // The feet are open hexagonal cups. Seat their top edges inside the
  // belly before swinging them. Support is taken from the actual lower
  // contour of the pot and the two rotated toes, including on a bank.
  private static func solve(
    _ j: [RescueJoint], _ d: Doll, _ side: Float, _ undo: Q, _ origin: V, _ step: V
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let near = -side
    let pivot = j[0].pivot
    let body = Q(angle: d.belly.y * near, axis: up) * Q(angle: d.belly.x, axis: right)
      * Q(angle: d.belly.z * near, axis: front)
    let vertical = body.inverse.act(up)
    var support = j.surface.low(m, 0...0, up: vertical)
    for i in [3, 6] {
      let s: Float = i == 3 ? 1 : -1
      let p = j[i].pivot
      let tip = Q(angle: 0.19 * d.tuck, axis: right)
        * Q(angle: 0.097 * s * d.tuck, axis: front)
      let seat = p + up * ((12 + 14 * abs(d.tuck)) / 768)
      m[i] = place(p, tip, at: seat)
      support = min(support, j.surface.low(m, i...i, up: vertical, or: support))
    }

    // Work in a level frame, so a stage lean about the turf cannot swing
    // the whole wheel through the other fighter. Keep the caller's launch
    // and recoil except for the cannon run and the two ground strikes.
    var travel = d.shift * V(near, 1, 1)
    let base = pivot.y - dot(vertical, pivot) + support
    travel.y += (-base - travel.y) * d.down + d.bounce
    travel.y = max(travel.y, (1 - d.down) * 0.052 - base)
    let mark: Float = side > 0 ? 2.07 : 2.30
    travel += (V(0, 0.12, mark - 1.27) - travel) * d.ram
    let middle = travel + pivot
    m[0] = place(pivot, undo * body, at: undo.act(middle - origin))
    for i in [3, 6] { m[i] = m[0] * m[i] }

    // Keep the two open neck rings nested on the high side of every
    // tilt. Spin below the nod so the through-axis never precesses.
    let nod = Q(angle: d.wheel.x, axis: right) * Q(angle: d.wheel.z * near, axis: front)
    let rotor = body * nod * Q(angle: d.wheel.y * near, axis: up)
    let sink = max(0, 0.312 * length(cross(nod.act(up), up)) - 0.015)
    let neck = middle + body.act(j[1].pivot - pivot - up * sink)
    m[1] = place(j[1].pivot, undo * rotor, at: undo.act(neck - origin))
    let point = Q(angle: d.crown.x, axis: right) * Q(angle: d.crown.z * near, axis: front)
    // The transition from the collar to the rigid cap is only 43 grid
    // units long. Stop short of folding that bevel during a hard landing.
    m[2] = m[1] * place(j[2].pivot, point, at: j[2].pivot + up * max(-0.061, d.crown.y))
    let hub = neck + rotor.act(up * (311 / 768))
    for i in [4, 7] {
      let s: Float = i == 4 ? 1 : -1
      let leading = s == near
      var arm = leading ? d.lead : d.far
      let drive: Float = leading ? d.ram : 0
      arm.pose(arm.plant, V(0.17, 0.37, 0.81), V(0, -.pi / 2, 0.036))
      arm.pose(drive, V(.pi / 2, 0.4, 0.87), V(.pi / 2, 0, 0.043))
      let q = Q(angle: -s * arm.aim.x, axis: up) * Q(angle: s * arm.aim.y, axis: front)
      let ray = q.act(right * s)
      let reach = 274 / Float(768) + arm.aim.z
      let az = arm.orbit.x
      let radial = V(s * cos(az), 0, sin(az))
      var center = travel + radial * arm.orbit.z + up * arm.orbit.y
      // Clear the wheel on the way past the cheek, even on a hard bank.
      let separation = center - hub
      let along = dot(separation, radial)
      let disc = 0.975 * 0.975 - length_squared(separation) + along * along
      center += radial * max(0, sqrt(max(0, disc)) - along)
      // Lock to the same target socket used in BattleInk. A ground
      // stroke holds XZ against the small tremors in the stage pose.
      center += (V(0, 0.52, mark - reach) - center) * drive
      let foot = V(s * 0.95, reach, 0.39) - step
      center += (foot - center) * arm.plant
      let floor = max(158 / Float(768), -ray.y * reach + 0.043 * abs(cos(arm.aim.y)))
      center.y = max(center.y, floor + 0.035 * (1 - arm.plant))
      if arm.drop > 0 {
        // Exact support of the sphere's low ten-sided latitude.
        let local = q.inverse.act(up)
        let base = max(158 * local.y, 128 * local.y + 93 * abs(local.z))
        let rim = max(base, 137 * local.y + 79 * abs(local.x))
        let land = rim / 768
        center.y += (land - center.y) * arm.drop
      }
      m[i] = place(j[i].pivot, undo * q, at: undo.act(center - origin))
      m[i + 1] = m[i]
      m[i + 1].columns.3 += SIMD4(undo.act(ray * arm.aim.z), 0)
    }
    lenses(j, d, rotor, near, &m)
    return m
  }

  private static func lenses(
    _ j: [RescueJoint], _ d: Doll, _ rotor: Q, _ near: Float, _ m: inout [M]
  ) {
    // The pupil is paint. Carry just the center pole sideways for gaze.
    // A blink rolls the rim and white brow down onto a shallow curved
    // crease. Retract the pink dome in depth as well as in height.
    let t = d.time * 60
    let cycle = t.truncatingRemainder(dividingBy: 347)
    for k in 0..<8 {
      let i = 9 + 3 * k
      let pivot = j[i].pivot
      let normal = normalize(V(pivot.x, 0, pivot.z))
      let tangent = cross(up, normal)
      let view = rotor.act(normal)
      let phase = Float(near > 0 ? k : (8 - k) % 8)
      let a = cycle - 2.5 * phase
      let blink = pulse(a, 28, 32, 34, 41) + pulse(cycle, 228, 232, 235, 243)
      // Keep a rear lookout during the cast. The other six eyes close
      // around the two poles, readable even from behind the partner.
      let look = max(smooth(view.z, 0.33, 0.96), 0.86 * smooth(-view.z, 0.44, 0.95))
      let offAxis = 1 - smooth(abs(view.z), 0.55, 0.98)
      let lock = smooth(d.ripple, phase * 0.087, phase * 0.087 + 0.37)
      let narrow = (0.28 + 0.19 * offAxis) * d.focus + 0.37 * d.smile
      let iris = d.sweep * lock * (1 - look)
      let close = min(1, max(d.shut, d.watch * blink, narrow, iris))
      let delta = normal * (24 / Float(768)) + up * ((-17 + 47 * d.smile) / 768)
      var fold = matrix_identity_float4x4
      for axis in 0..<3 {
        let loss = up * (0.987 * up[axis]) + normal * (0.994 * normal[axis])
        fold[axis] -= SIMD4(loss * close, 0)
      }
      fold.columns.3 = SIMD4(pivot, 1) - fold * SIMD4(pivot, 0)
      m[i] = m[1] * fold
      fold.columns.3 += SIMD4(delta * close, 0)
      m[i + 1] = m[1] * fold
      let pan = near * d.sight.x - 0.6 * view.x * d.focus
      let aim = tangent * (0.046 * pan) + up * (0.034 * d.sight.y)
      fold.columns.3 += SIMD4(aim * (1 - close), 0)
      m[i + 2] = m[1] * fold
    }
  }
}
