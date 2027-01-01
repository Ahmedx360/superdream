import simd

// Mawile offers the small face over one shoulder. The *back* of the skull
// faces the opponent. Directions below are absolute in the battle frame,
// mirrored at assembly, so the lure and the trap can sight independently.
enum MawileRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let f = min(1, max(0, (t - a) / (b - a)))
    return 4 * f * (1 - f)
  }

  // Arm directions from lateral in degrees (down, forward, palm roll).
  private struct Arm {
    var upper, lower: V
    var curl: Float
    mutating func aim(_ u: V, _ l: V, _ grip: Float, _ w: Float) {
      upper += (u - upper) * w
      lower += (l - lower) * w
      curl += (grip - curl) * w
    }
  }

  private enum Eye: Int { case open, aim, half, smile, asleep, wince }

  private struct Motion {
    // Displacements in the same grid as the mesh. The dex centers the long
    // hair, which puts the actual feet 624 units away from its origin.
    var shift = V.zero
    var belt = V(0, 149, 0), chest = V(0, 111, 0), face = V(-8, 69, 4)
    var bearing: Float = 160, roll: Float = 0, elevation: Float = 11
    var gape: Float = 17, flex: Float = 0, stem: Float = 0
    var sweep: Float = 0, flick: Float = 0, voice: Float = 0, restJaw: Float = 0
    var eye = Eye.open
    var front = Arm(upper: V(40, 12, 0), lower: V(0, 74, 23), curl: 0.53)
    var back = Arm(upper: V(39, -6, 0), lower: V(28, 30, 6), curl: 0.32)
    var skip: Float = 0, scissor: Float = 0, hem: Float = 0
    var travel = V.zero

    init(_ tick: Int, idle: Float) {
      // A slow exchange of weight, a faux curtsy and a double click.
      // The little face looks away just before the second, larger snap.
      let t = Float(tick % 421)
      let inhale = sin(Float(tick) * (2 * .pi / 147))
      let hip = sin(Float(tick) * (2 * .pi / 229))
      let trail = sin(Float(tick) * (2 * .pi / 147) - 0.89)
      let peek = pulse(t, 32, 67, 99, 134) * idle
      let dip = pulse(t, 54, 82, 87, 111) * idle
      let listen = pulse(t, 217, 254, 290, 331) * idle
      let show = pulse(t, 216, 245, 250, 259) + pulse(t, 259, 278, 281, 288)
      let click = pulse(t, 251, 257, 261, 271) + pulse(t, 282, 287, 290, 311)
      let answer = pulse(t, 287, 299, 304, 337) * idle
      let quiet = 0.22 + 0.78 * idle
      shift = V(17 * hip, 10 * inhale - 12, -9 * hip) * quiet
      shift += V(16, -25, 8) * dip
      belt.y += 4 * hip * quiet
      chest += V(3 * inhale, -6 * hip, 4 * hip) * quiet + V(8, -12, 5) * peek
      face += V(-3 * trail, 6 * hip, -4 * inhale) * quiet
      face += V(-8, -16, -6) * peek + V(9, 19, 9) * listen
      face += V(-8, -28, -7) * answer
      bearing += 5 * trail * quiet - 8 * peek + 14 * listen - 9 * answer
      elevation += 2.4 * trail * quiet + 6 * listen + 3 * dip - 5 * answer
      roll += -5 * hip * quiet + 8 * peek
      gape += 3.5 * inhale * quiet + idle * (13 * show - 20 * click)
      flex += idle * (4 * show - 5 * click) + 4 * answer
      sweep += 4 * trail * quiet + 11 * dip - 15 * answer
      flick += idle * (13 * click - 8 * show)
      hem = 2 * hip * quiet
      front.lower.x += 7 * trail * quiet
      back.upper.x += 6 * hip * quiet
      front.aim(V(30, 32, 4), V(-13, 87, 21), 0.19, peek)
      back.aim(V(37, -22, -6), V(29, -18, 0), 0.1, dip)
      back.aim(V(37, 20, 0), V(-1, 72, 19), 0.79, listen)
      voice = 0.63 * peek + 0.74 * answer
      let blink = max(pulse(t, 44, 47, 51, 55), pulse(t, 164, 167, 170, 174),
                      pulse(t, 296, 298, 301, 305))
      if idle * blink > 0.2 { eye = blink > 0.67 ? .asleep : .half }
      if dip > 0.75 { eye = .smile }
    }

    mutating func appear(_ t: Float) {
      // The ally release clock stops seven frames after touchdown.
      let uncurl = 1 - smooth(t, 4, 25)
      let flare = pulse(t, 6, 18, 20, 30)
      let set = pulse(t, 21, 27, 28, 33)
      let check = pulse(t, 26, 30, 31, 34)
      shift.y -= 52 * set
      face += V(21, 15, -14) * uncurl + V(-12, -10, 4) * flare
      chest.x += 14 * set
      bearing += 24 * uncurl - 10 * flare
      gape += 23 * flare - 16 * set + 7 * check
      elevation += 12 * flare - 6 * set
      sweep += 24 * flare - 15 * set + 10 * check
      skip += flare
      scissor += 0.55 * flare
      front.aim(V(20, -14, 5), V(-12, 19, 4), 0.08, flare)
      back.aim(V(13, 12, 0), V(9, -15, 0), 0.12, flare)
      if uncurl > 0.55 || set > 0.75 { eye = .asleep }
    }

    // Bite. Rock on the far hip, bound to the mark, hang open until
    // confirmed damage. The fang effect and prey pinch on impact + 4.
    mutating func bite(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let lock = smooth(h, 0, 4)
      let ready = weight * (1 - lock)
      let coil = pulse(t, 6, 38, 45, 61) * ready
      let bound = arc(t, 47, 89) * ready
      let sink = pulse(t, 80, 90, 91, 105) * ready
      let open = smooth(t, 42, 83) * ready
      let close = lock * (1 - smooth(h, 11, 18))
      let tug = pulse(h, 5, 10, 11, 16)
      let toss = pulse(h, 11, 17, 18, 25)
      let spring = arc(h, 11, 28)
      let land = pulse(h, 24, 29, 30, 37)
      let ring = pulse(h, 16, 21, 23, 29)
      let shake = sin(0.68 * (h - 4)) * pulse(h, 4, 6, 7, 14)

      // Replace stage drift during the crouch and the loaded wait with
      // two fixed footprints. A second push carries the closing plates.
      travel = V(0, 0, 0.54 * smooth(t, 47, 89) * ready)
      travel.z += 1.24 * lock * (1 - smooth(h, 11, 28))
      travel.y = 0.205 * bound + 0.075 * arc(h, 0, 4) + 0.23 * spring
      travel.x = 0.14 * bound - 0.085 * spring
      shift += V(-30, -62, -51) * coil + V(0, 10, 17) * bound
      shift += V(4, -39, 33) * open + V(0, -34, 0) * sink
      shift += V(12, -57, 67) * close + V(-29, 42, -95) * tug
      shift += V(0, -51, 6) * land
      belt.y += 15 * coil - 13 * open + 10 * tug
      chest += V(12, -15, -10) * coil + V(-9, 21, 9) * open
      chest += V(-19, 30, 16) * close + V(30, -27, -23) * tug
      face += V(-12, -17, 13) * coil + V(2, 10, -7) * open
      face += V(9, 19, 8) * close + V(-21, -19, -16) * tug
      face.x += -18 * toss + 11 * land
      bearing += -20 * coil + 20 * open + 20 * close + 11 * tug - 7 * toss
      roll += -17 * coil + 6 * open + 19 * tug + 4 * shake - 9 * toss
      elevation += 11 * coil + 3 * bound - 7 * open + 4 * close
      elevation += 9 * tug + 6 * toss - 6 * land
      gape += -13 * coil + 9 * bound + 27 * open + 15 * toss - 10 * land
      gape *= 1 - close
      flex += -4 * coil + 6 * bound - 4 * open + 2 * shake + 5 * tug - 7 * ring
      stem += 17 * open + 33 * close - 23 * tug
      skip = bound + spring
      scissor = bound - spring
      sweep += -14 * coil + 24 * bound - 8 * sink + 19 * close - 29 * tug + 13 * ring
      flick += 17 * bound - 16 * close + 22 * toss - 13 * land
      front.aim(V(46, 26, 0), V(-10, 96, 16), 0.84, coil)
      back.aim(V(38, 34, 0), V(2, 81, 24), 0.8, coil)
      let drive = min(1, open + close + 0.44 * bound)
      front.aim(V(32, 38, 5), V(3, 68, 12), 0.8, drive)
      back.aim(V(28, -13, -8), V(20, 33, -16), 0.23, drive)
      front.aim(V(11, 37, 0), V(-26, 48, 0), 0.17, toss)
      back.aim(V(25, 20, 0), V(-7, 2, 0), 0.08, spring)
      voice += 0.77 * toss + 0.35 * coil
      if coil + bound + open + close > 0.26 { eye = .aim }
      if tug > 0.61 || land > 0.76 { eye = .wince }
    }

    // Other contact moves lead with the shut black horn. Cut sweeps its
    // edge across the target, a body check drops the crown like a hammer.
    mutating func strike(_ b: BattleBeat, _ w: Float, _ stage: Pose) {
      let t = b.performanceAge, h = b.impact
      let slash = [.cut, .scratch, .furyCutter, .karateChop].contains(b.move)
      let speed = b.move == .quickAttack || b.move == .pursuit
      let start: Float = speed ? 64 : 101
      let end: Float = speed ? 127 : 173
      let duration: Float = b.move == .pound ? 4 : b.move == .pursuit ? 7 : slash ? 6 : 5
      let snap = smooth(b.contact ?? 0, 0, duration)
      let wait = w * (1 - snap)
      let load = pulse(t, 15, start - 19, start, start + 28) * wait
      let flying = arc(t, start, end) * wait
      let run = smooth(t, start, end) * wait
      let slam = snap * (1 - smooth(h, 7, 18))
      let backstep = pulse(h, 8, 16, 19, 27)
      let land = pulse(h, 23, 29, 30, 37)
      let wind = min(1, load + 0.76 * flying)
      let attack = run + slam
      let reach = smooth(t, start, end) * w * (1 - snap) + snap
      travel.z = (speed ? 1.24 : 1.05) * reach + (speed ? 0.15 : 0.32) * snap
      travel.z *= 1 - smooth(h, 8, 27)
      travel.x = (slash ? 0.25 : -0.13) * flying - 0.09 * backstep
      travel.y = (speed ? 0.095 : 0.28) * flying + 0.19 * arc(h, 8, 27)
      travel.y += 0.058 * arc(b.contact ?? 0, 0, duration)
      if b.move == .pound { travel.y = max(travel.y, stage.lift) }
      shift += V(27, -70, -36) * load + V(-19, -43, 66) * slam
      shift.y -= 53 * land
      chest += V(13, -20, 9) * wind + V(-19, 26, 15) * attack
      face += V(-13, -14, 13) * load + V(11, 17, -8) * attack
      face.x -= 12 * backstep
      bearing += (slash ? -34 : -10) * wind + (slash ? 8 : 19) * run
      bearing += (slash ? 34 : 20) * slam - 9 * backstep
      elevation += (slash ? 3 : 17) * wind + 9 * run + 4 * slam - 5 * land
      roll += (slash ? 43 : -14) * wind + (slash ? -36 : 10) * slam
      gape += 11 * wind + 13 * backstep - 10 * land
      gape *= 1 - min(1, 0.93 * run + slam)
      flex += -5 * wind + 6 * run - 7 * slam + 5 * backstep
      skip = flying + backstep
      scissor = flying - backstep
      sweep += 16 * flying - 12 * wind + 21 * slam - 14 * land
      flick += -13 * wind + 22 * backstep
      front.aim(V(55, 21, 3), V(-13, 84, 10), 0.95, wind)
      back.aim(V(26, -17, 0), V(6, 0, 0), 0.1, wind)
      front.aim(V(37, 24, 3), V(12, 34, 0), 0.8, attack)
      back.aim(V(14, 4, 0), V(-7, 13, 4), 0.27, attack)
      if wind + attack > 0.28 { eye = .aim }
      if slam > 0.7 { eye = .wince }
    }

    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let wind = pulse(t, 6, 36, 44, 74) * w
      let focus = max(b.force, pulse(t, 35, 68, 137, 190)) * w
      let exhale = pulse(t, 62, 77, 119, 161) * w
      let first = pulse(t, 63, 77, 79, 90)
      let second = b.move == .screech ? pulse(t, 81, 89, 92, 111) : pulse(t, 83, 97, 100, 125)
      let bark = (first + second) * w
      let shot = pulse(h, 0, 5, 7, 22)
      let rest = pulse(t, 148, 163, 166, 191) * w
      let release = max(exhale, shot)
      shift += V(-17, -44, -26) * wind
      face += V(-8, -16, 12) * wind
      gape -= 14 * wind
      sweep += -9 * wind + 8 * rest
      if b.targetsSelf || b.move == .block {
        // Harden: tuck the fingers, brace the skirt and bring the two
        // rows of teeth together like the halves of a shield.
        let seal = pulse(t, 51, 79, 147, 193) * w
        shift += V(11, -48, 19) * focus
        chest += V(9, 21, 8) * focus
        face += V(15, 16, -13) * focus
        bearing += 20 * focus
        roll += 36 * focus
        elevation += 9 * focus
        gape += 24 * focus
        gape *= 1 - seal
        flex += 4 * focus - 6 * seal
        front.aim(V(40, 33, 0), V(-10, 96, 16), 1, focus)
        back.aim(V(40, 32, 0), V(-8, 97, 16), 1, focus)
        if focus > 0.42 { eye = .aim }
        if seal > 0.85 { eye = .asleep }
      } else if b.move == .leer {
        // The lure takes the lead. Part the fringe and hold a sidelong stare.
        let fix = pulse(t, 82, 102, 151, 183) * w
        face += V(8, -31, -15) * focus + V(-13, -5, 7) * fix
        chest += V(8, -24, -12) * focus
        shift += V(27, -34, 31) * fix
        bearing += -14 * focus
        elevation += 16 * focus
        gape += 9 * focus - 17 * fix
        sweep += 18 * fix
        front.aim(V(48, 20, 0), V(-6, 81, 27), 0.42, focus)
        back.aim(V(37, -9, 0), V(17, 18, 0), 0.14, focus)
        if focus > 0.37 { eye = fix < 0.36 ? .half : .aim }
      } else {
        // The little jaw calls first. The big one answers on the two
        // pressure fronts, with the last upper tooth trailing the lip.
        let rattle = b.move == .screech ? sin((t - 76) * 0.63) * release : 0
        shift += V(0, 14, 42) * release + V(4, -21, 9) * bark
        chest += V(-10, 17, 6) * release
        face += V(-17, 8, -13) * release + V(7, 0, 5) * bark
        bearing += 19 * focus + 4 * release
        roll += -11 * first * w + 6 * second * w
        elevation += 13 * focus - 15 * release + 5 * rest
        gape += 19 * release + 11 * bark + 3 * rattle - 9 * rest
        flex += -4 * release + 5 * bark + 2 * rattle
        sweep += 19 * release + 9 * bark
        flick += 17 * (first - second) * w + 5 * rattle
        voice += 0.39 * focus + 0.54 * bark + 0.4 * shot
        front.aim(V(35, 10, 0), V(2, 26, 6), 0.12, release)
        back.aim(V(28, 0, 3), V(-6, 11, 0), 0.08, release)
        if focus > 0.32 { eye = .aim }
        if bark > 0.73 { eye = .wince }
      }
    }

    mutating func react(_ b: BattleBeat, _ w: Float, _ stage: Pose, _ hero: Bool) {
      if b.targetsSelf { return }
      let t = b.performanceAge
      if b.missed {
        let duck = pulse(b.age, 45, 80, 93, 139)
        shift += V(-29, -69, -24) * duck
        face += V(14, -24, -19) * duck
        bearing -= 22 * duck
        sweep += 28 * duck
        gape -= 12 * duck
        if duck > 0.6 { eye = .smile }
        return
      }
      let lag: Float
      switch b.move {
      case .bite: lag = 4
      case .poisonSting: lag = 7
      case .pursuit: lag = 7 + 3 * (1 - smooth(t, 32, 81))
      case .furyCutter: lag = 6 + 3 * (1 - smooth(t, 32, 69))
      case .scratch: lag = 10 * (1 - smooth(t, 94, 171))
      case .cut: lag = 6 * (1 - smooth(t, 70, 146))
      default: lag = 0
      }
      let h = b.impact - lag
      let brace = pulse(t, 52, 105, 199, 255) * w * (1 - smooth(h, 0, 5))
      let sting = pulse(h, 0, 4, 5, 14)
      let shock = pulse(h, 2, 8, 9, 18)
      let hang = pulse(h, 6, 12, 13, 20)
      let catchFoot = pulse(h, 11, 17, 18, 26)
      let bounce = pulse(h, 18, 24, 25, 33)
      let drag = min(1, b.pressure) * w * (1 - smooth(h, 0, 8))
      let buzz = sin(0.69 * t) * drag
      let fall = b.knockout ? smooth(h, 8, 28) : 0
      let slump = b.knockout ? smooth(h, 16, 36) : 0
      let thud = b.knockout ? pulse(h, 23, 28, 30, 37) : 0
      let block = max(brace * 0.65, drag)
      shift += V(0, -34, -21) * block + V(26, -26, -51) * sting
      shift += V(-19, -49, 28) * catchFoot * (1 - fall)
      chest += V(12, 14, 4) * block + V(24, -18, -18) * sting
      face += V(10, 13, -6) * block + V(-27, -18, 21) * shock
      face += V(17, 4, -9) * catchFoot + V(-3, 6, 4) * buzz
      bearing += 13 * brace + 26 * hang - 15 * catchFoot
      elevation += 5 * block + 15 * hang - 5 * catchFoot
      roll += 14 * block - 18 * shock + 9 * bounce
      gape += -12 * block + 22 * shock - 14 * catchFoot + 7 * bounce
      flex += -7 * sting + 9 * hang - 4 * catchFoot
      sweep += 24 * shock - 17 * catchFoot + 8 * bounce
      flick += -24 * hang + 16 * catchFoot
      voice += 0.78 * sting + 0.38 * drag
      skip = min(1, max(0, stage.lift * 6)) * (1 - fall)
      scissor = -shock + 0.53 * bounce
      front.aim(V(40, 29, 0), V(-5, 94, 13), 0.95, block)
      back.aim(V(39, 17, 0), V(-3, 80, 14), 0.88, block)
      front.aim(V(27, 31, 4), V(-9, 46, -11), 0.14, shock)
      back.aim(V(14, -13, 4), V(-31, -18, 0), 0.11, max(sting * 0.56, hang))
      if block > 0.37 || catchFoot > 0.4 { eye = .half }
      if sting > 0.18 || shock > 0.52 || drag > 0.86 { eye = .wince }
      if b.knockout {
        // The weight of the horn pulls the shoulders down last. The
        // actor's later recall lift and scale still belong to BattleBeat.
        shift += (V(36, -116, 34) - shift) * fall
        chest += (V(26, 139, 17) - chest) * fall
        face += (V(29, hero ? 122 : 78, 19) - face) * slump
        bearing += ((hero ? 194 : 145) - bearing) * fall
        restJaw = smooth(h, 19, 28)
        roll *= 1 - fall
        elevation += (1.5 - elevation) * fall
        gape += (2 - gape) * fall + 6 * thud
        flex *= 1 - fall
        sweep -= 18 * fall
        front.aim(V(28, 9, 4), V(14, 18, 0), 0.08, fall)
        back.aim(V(35, 8, 2), V(25, 23, 0), 0.08, fall)
        if h >= 6 { eye = .asleep }
      }
    }

    mutating func celebrate(_ t: Float, held: Bool) {
      let dip = pulse(t, 0, 10, 11, 18)
      let hop = arc(t, 13, 39)
      let spread = pulse(t, 10, 23, 28, 42)
      let land = pulse(t, 35, 43, 44, 54)
      let proud = smooth(t, 40, 55) * (held ? 1 : 1 - smooth(t, 64, 80))
      let clap = pulse(t, 44, 48, 50, 55) + pulse(t, 54, 58, 60, 67)
      shift.y -= 45 * dip + 39 * land
      back.aim(V(51, 7, 0), V(12, 42, 0), 0.55, dip)
      chest += V(11, 8, -9) * dip + V(-7, -18, 8) * spread
      face += V(-17, -18, -17) * spread + V(-7, -23, 13) * proud
      bearing += 16 * spread - 12 * proud
      elevation += 6 * spread - 4 * land + 10 * proud
      roll += 11 * hop - 9 * proud
      gape += -13 * dip + 25 * spread - 8 * land + 6 * proud
      gape *= 1 - clap
      flex += 6 * spread - 4 * clap
      sweep += 21 * spread - 19 * land + 9 * clap
      skip += hop
      scissor += 0.75 * hop
      front.aim(V(5, 26, 0), V(-42, 25, 12), 0.06, spread)
      back.aim(V(11, 11, 0), V(-39, 6, 8), 0.12, spread)
      front.aim(V(47, 20, 0), V(-12, 90, 27), 0.45, proud)
      back.aim(V(34, -14, 0), V(22, 27, 0), 0.13, proud)
      voice += 0.81 * spread + 0.3 * clap
      if dip > 0.65 { eye = .asleep }
      if max(proud, spread) > 0.4 { eye = .smile }
    }
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Map a rest pivot to its posed point using an absolute orientation.
  private static func frame(_ r: Q, _ pivot: V, _ to: V) -> M {
    var m = M(r)
    m.columns.3 = SIMD4(to - r.act(pivot), 1)
    return m
  }

  private static func arm(_ a: Arm, _ i: Int, _ s: Float, _ q: inout [Q]) {
    func aim(_ v: V) -> Q {
      q[15] * turn(V(v.z, -s * v.y, -s * v.x))
    }
    let upper = aim(a.upper), lower = aim(a.lower)
    q[i] = upper
    q[i + 1] = lower
    q[i + 2] = lower * turn(V(0, -s * 9, -s * 12 * a.curl))
    q[i + 3] = simd_slerp(upper, lower, 0.5)
    for k in [4, 6, 8] {
      let spread: Float = k == 4 ? 0 : k == 6 ? 1 : -1
      let curl = a.curl * (k == 4 ? 1 : 0.84)
      q[i + k] = q[i + 2] * turn(V(0, s * spread * (12 * curl - 6), -s * 37 * curl))
      q[i + k + 1] = q[i + k] * turn(V(0, 0, -s * 48 * curl))
    }
  }

  // Keep each foot and its cap together. Interpolate the actual skirt
  // rings between the belt and a planted frame, bulging on compression.
  private static func skirt(
    _ joints: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: Motion,
    _ belt: Q, _ root: V, _ ground: V, _ result: inout [M]
  ) {
    let stance = turn(V(0, near * 149, 0))
    let stride = s * near * min(m.skip, max(-m.skip, m.scissor))
    let shoe = i + 5
    let flat = joints[shoe].pivot
    let stretch = V(s * (14 + 21 * m.skip), 30 * m.skip + max(0, 37 * stride), 61 * stride)
    let heel = ground + stance.act(flat - V(0, 0, 624) / 768 + stretch / 768)
    let tip = 12 * m.skip + 4 * stride
    let foot = stance * turn(V(tip, s * 5, 0))
    let lifted = heel + y * (128 / 768 * sin(rad * tip))
    result[shoe] = frame(foot, flat, lifted)
    let toe = joints[shoe + 1].pivot
    let base = point(result[shoe], toe)
    result[shoe + 1] = frame(foot * turn(V(-8 * m.skip, 0, 0)), toe, base)
    let bottom = stance * turn(V(0, near * m.hem, -s * m.skip * 4))
    let bow = max(0, -m.shift.y)
    for k in i...i + 4 {
      let p = joints[k].pivot
      let f = (joints[0].pivot.y - p.y) / (joints[0].pivot.y - joints[i + 4].pivot.y)
      let a = root + belt.act(p - joints[0].pivot)
      let b = lifted + bottom.act(p - flat)
      let bend = stance.act(V(s * 0.17, 0, 0.46)) * (bow * 4 * f * (1 - f) / 768)
      result[k] = frame(simd_slerp(belt, bottom, f), p, a + (b - a) * f + bend)
    }
  }

  private static func pose(
    _ joints: [RescueJoint], _ m: Motion, _ near: Float, _ undo: Q, _ correction: V
  ) -> [M] {
    let mirror = V(1, near, near)
    let ground = V(0, 0, -0.49) + correction
    let root = ground + y * joints[0].pivot.y + m.shift * V(near, 1, 1) / 768
    var q = Array(repeating: Q(angle: 0, axis: y), count: joints.count)
    q[0] = turn(m.belt * mirror)
    q[15] = turn(m.chest * mirror)
    q[27] = turn(m.face * mirror)
    q[26] = simd_slerp(q[15], q[27], 0.54)
    q[37] = q[27] * turn(V(43 * min(1, m.voice), 0, 0))
    for s: Float in [1, -1] {
      arm(s == near ? m.back : m.front, s > 0 ? 16 : 44, s, &q)
      // Flat temple ribbons curl down outside the cheeks. The tips
      // reverse later than their roots as the weight changes direction.
      let i = s > 0 ? 38 : 41
      let drag = s * near
      let sweep = m.sweep * (0.75 + 0.25 * drag)
      let tuck: Float = drag < 0 ? 1 : 0
      q[i] = q[27] * turn(V(-6 + 15 * tuck, s * (3 + 18 * tuck), s * (-18 - 15 * tuck + 0.29 * sweep)))
      q[i + 1] = q[27] * turn(V(-5 + 18 * tuck, s * (17 * tuck - 12), s * (-60 + sweep + 5 * drag)))
      let curl = -86 + sweep + m.flick + 6 * drag
      q[i + 2] = q[27] * turn(V(-8 + 9 * tuck, -s * 17, s * curl))
    }

    // Twist through three small rings before the heavy jaws. Direct the
    // two plates around the same line, with a travelling bend to the tip.
    let axis = turn(V(0, m.bearing * near, 0)) * turn(V(0, 0, m.roll * near))
    let gap = max(0, m.gape)
    q[30] = axis * turn(V(0.46 * m.elevation + 0.2 * gap, 0, 0))
    q[28] = simd_slerp(q[27], q[30], 0.43)
    q[29] = simd_slerp(q[27], q[30], 0.79)
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    out[0] = frame(q[0], joints[0].pivot, root)
    skirt(joints, 1, 1, near, m, q[0], root, ground, &out)
    skirt(joints, 8, -1, near, m, q[0], root, ground, &out)
    for i in 15..<54 {
      let p = joints[i].pivot
      var to = point(out[joints[i].parent], p)
      if i == 28 { to += y * 0.018 }
      if i == 29 { to += y * 0.022 - q[29].act(z) * 0.029 }
      if i == 30 { to += axis.act(V(0, 18, -29 - m.stem)) / 768 }
      if i == 37 { to += q[27].act(z) * (0.014 * m.voice) }
      if i == 31 || i == 34 {
        // Once the roll and travelling bend die, the underside's lowest
        // point is (0,95,-660). Solve the hinge angle to lay that point
        // on the same plane as the feet, including during recall scaling.
        var pitch = m.elevation
        if m.restJaw > 0 {
          let heel = V(0, 95, -660) / 768 - p
          let h = (to.y - ground.y) / length(heel)
          let flat = atan2(-heel.y, -heel.z) - asin(min(1, max(0, h)))
          pitch += (flat / rad - pitch) * m.restJaw
        }
        if i == 34 { pitch += gap }
        q[i] = axis * turn(V(pitch, 0, 0))
        q[i + 1] = axis * turn(V(pitch + 0.57 * m.flex, 0, 0))
        q[i + 2] = axis * turn(V(pitch + m.flex, 0, 0))
      }
      out[i] = frame(q[i], p, to)
    }
    // Select one complete iris/lid pair. Inactive interiors retract into
    // the head. The shared socket rim never leaves the skull matrix.
    for i in 54..<60 {
      let p = joints[i].pivot
      let f: Float = i == 54 + m.eye.rawValue ? 1 : 0.78
      var local = M(diagonal: SIMD4(f, f, f, 1))
      local.columns.3 = SIMD4((1 - f) * p + z * (f * Float(6 * (i - 54)) / 768), 1)
      out[i] = out[27] * local
    }
    let level = M(undo)
    for i in out.indices { out[i] = level * out[i] }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[5].name == "LHem", joints[19].name == "LElbow",
          joints[34].name == "UpperBeak1", joints[59].name == "WinceEyes"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let held = !hero && event.finish?.won == false
    var w: Float = 0, busy: Float = held ? 1 : pulse(cheer, 0, 12, 56, 80)
    if let b = beat {
      let end: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : 263
      w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 49, end)
      if !b.targetsSelf || b.side == -near {
        let win = b.knockout && b.side == -near
        let action = win ? 1 - smooth(b.impact, 74, 89)
          : b.knockout ? 1 : 1 - smooth(b.impact, 17, 37)
        busy = max(busy, smooth(b.age, 0, 19) * w * action)
      }
    }
    var m = Motion(event.tick, idle: 1 - busy)
    // From the player's lower camera the two heads would coincide.
    // Open the silhouette toward the outside, then sight down the lane.
    if hero {
      var align: Float = 0
      if let b = beat, b.side > 0 && !b.ranged {
        let sight = smooth(b.performanceAge, 39, 75) * w
        align = max(sight, smooth(b.contact ?? 0, 0, 4)) * (1 - smooth(b.impact, 10, 24))
      }
      m.face.y += 34 - 17 * align
      m.bearing += 26 * (1 - align)
      m.chest.y += 11
    }
    var stage = Pose(position: .zero, yaw: 0)
    var correction = V.zero
    if let b = beat {
      b.apply(&stage, actor: -near)
      // Use the actual Encounter stance angles, including rounding.
      let facing: Float = hero ? 2.215 : -0.927
      let side = V2(cos(facing), -sin(facing))
      let forward = V2(sin(facing), cos(facing))
      let offset = V(dot(stage.position, side), stage.lift, dot(stage.position, forward))
      if b.side == -near {
        if b.move == .bite { m.bite(b, w) }
        else if b.ranged { m.cast(b, w * (1 - smooth(b.impact, 0, 9))) }
        else { m.strike(b, w, stage) }
        if b.missed {
          let trip = pulse(b.age, 77, 105, 108, 139)
          m.face += V(17, 12, 8) * trip
          m.gape += 11 * trip
          m.sweep -= 22 * trip
          m.travel.y += 0.13 * arc(b.age, 97, 144)
          if trip > 0.65 { m.eye = .half }
        } else if !b.ranged {
          // An unconfirmed reach unwinds without firing the bite.
          m.travel.y += 0.12 * arc(b.age, 214, 263) * (1 - smooth(b.impact, 0, 4))
        }
        if (b.move == .dig || b.move == .faintAttack) && !b.missed {
          // Burrow removes the mesh entirely before the breach.
          stage.tilt = 0
          stage.yaw = 0
        } else {
          correction = (m.travel * V(near, 1, 1) - offset) / max(0.01, stage.scale)
        }
        if b.knockout && (!hero || event.finish == nil) {
          let t = (b.impact - 35) * 1.48
          m.celebrate(t, held: held)
          correction.y += 0.19 * arc(t, 13, 39)
        }
      } else {
        m.react(b, w, stage, hero)
        if b.missed { correction.y = 0.12 * (arc(b.age, 49, 85) + arc(b.age, 96, 138)) - stage.lift }
        else if b.status { correction = -offset }
        else if stage.lift < 0 { correction.y = -stage.lift }
      }
    } else if event.inBattle {
      let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if entry >= 0 && entry < 34 { m.appear(entry) }
      if held { m.celebrate(81, held: true) }
    }
    if cheer > 0 {
      m.celebrate(cheer, held: false)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      // Finish the turn in the air, before either sole lands.
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39))
    }
    // Field.metal applies tilt, then yaw, after the skin. Cancel the move
    // deltas about the actor origin. Keep the actual victory camera turn.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    return pose(joints, m, near, undo, correction)
  }
}
