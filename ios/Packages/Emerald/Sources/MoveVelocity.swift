import simd

// The three short runs have very different lines of attack. Local X points
// across the lane and Y down it. Keep the same equations for the fighter
// and its wake so skipped frames and a reversed opponent cannot detach them.
private struct Velocity {
  let move: BattleBeat.Move
  let t: Float
  let h: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    let limit: Float = move == .machPunch ? 144 : 200
    // Leave room for the final three frames of travel. A shortened cartridge
    // animation can arrive early, so bridge from the pose actually on screen.
    let contact = beat.missed ? -1 : beat.contact ?? -1
    h = contact - move.contactLead
    let start = min(limit, beat.performanceAge)
    if beat.missed {
      t = limit * smooth(beat.age, 18, 96)
    } else {
      t = start + (limit + move.contactLead - start) * smooth(contact, 0, move.contactLead)
    }
  }

  // Brake on the outside foot, cut all the way across the lane, then
  // turn the last bound into a straight charge. No blink or scale trick.
  static func weave(_ t: Float) -> V2 {
    let feint = smooth(t, 57, 84)
    let cut = smooth(t, 108, 134)
    let dart = smooth(t, 181, 203)
    let plant = smooth(t, 134, 180)
    let x = 0.68 * feint - 1.34 * cut - 0.09 * plant + 0.75 * dart
    let y = -0.16 * smooth(t, 11, 52) + 0.58 * feint + 0.48 * cut - 0.12 * plant + 1.10 * dart
    return V2(x, y)
  }

  var drive: Float {
    switch move {
    case .machPunch: return smooth(t, 125, 147)
    case .extremeSpeed: return smooth(t, 181, 203)
    default: return smooth(t, 166, 203)
    }
  }

  var load: Float {
    switch move {
    case .machPunch: return smooth(t, 14, 83) * (1 - smooth(t, 119, 136))
    case .extremeSpeed: return smooth(t, 12, 50) * (1 - smooth(t, 56, 82))
    default: return smooth(t, 11, 111) * (1 - smooth(t, 142, 184))
    }
  }

  // Rest under the attacker's weight, rather than playing the outgoing arc
  // backwards. The recoiling electric tackle lands two feet in succession.
  var actor: Pose {
    var p = Pose(position: .zero, yaw: 0)
    let retreat = smooth(h, move == .voltTackle ? 2 : 6, 24)
    let arc = 4 * retreat * (1 - retreat)
    let seat = sin(.pi * smooth(h, 21, 34))
    let thrust = drive * (1 - retreat)
    let reach = sin(.pi * drive)
    switch move {
    case .machPunch:
      // Tuck the rear elbow, plant, then lead the shoulder. Counter-rotate
      // through the jab before stepping back, keeping the punch level.
      let wind = smooth(t, 46, 112) * (1 - smooth(t, 120, 144))
      let snap = smooth(t, 130, 147) * (1 - smooth(h, 3, 12))
      p.position = V2(0.095 * wind - 0.11 * snap, 1.59 * thrust - 0.16 * load)
      p.yaw = 0.58 * wind - 0.51 * snap + 0.18 * arc
      p.tilt = 0.14 * load + 0.23 * snap + 0.12 * seat
      p.lift = 0.075 * reach + 0.13 * arc
      p.action = SIMD4(0.29 * load + 0.12 * seat, 0.12 * snap, -0.17 * wind + 0.18 * snap, 0)
    case .extremeSpeed:
      let left = sin(.pi * smooth(t, 55, 85))
      let right = sin(.pi * smooth(t, 106, 135))
      let pivot = smooth(t, 124, 161) * (1 - smooth(t, 178, 192))
      let plant = smooth(t, 76, 89) * (1 - smooth(t, 102, 117))
      p.position = Self.weave(t) * (1 - retreat) + V2(0.46, -0.17) * arc
      p.yaw = 0.48 * left - 0.64 * right + 0.38 * reach - 0.32 * arc - 0.31 * plant + 0.33 * pivot
      p.lift = 0.13 * left + 0.18 * right + 0.21 * reach + 0.23 * arc
      p.tilt = 0.19 * load + 0.26 * (left + right) + 0.22 * thrust - 0.13 * arc
      p.tilt += 0.24 * pivot + 0.12 * seat
      p.action.x = 0.22 * load + 0.32 * pivot + 0.17 * seat + 0.21 * plant
      p.action.z = 0.27 * left - 0.30 * right + 0.28 * pivot - 0.15 * arc
    default:
      // A low three-beat gallop becomes a single airborne shoulder-check.
      let gather = smooth(t, 89, 148) * (1 - smooth(t, 154, 174))
      let hop = sin(.pi * smooth(t, 154, 175))
      let thrustUp = sin(.pi * smooth(t, 174, 203))
      p.position = V2(0.13 * reach - 0.17 * arc, -0.18 * load - 0.14 * gather + 1.91 * thrust)
      p.lift = 0.12 * hop + 0.31 * thrustUp + 0.12 * thrust + 0.39 * arc
      p.yaw = -0.18 * load - 0.23 * gather + 0.28 * thrust - 0.51 * arc
      p.tilt = 0.20 * load + 0.34 * thrust - 0.41 * arc + 0.19 * seat
      p.action.x = 0.21 * load + 0.22 * gather + 0.23 * seat
      p.action.z = -0.21 * arc
      p.flash = 0.06 * load + 0.10 * gather + 0.14 * thrust
    }
    return p
  }

  var victim: Pose {
    var p = Pose(position: .zero, yaw: 0)
    let brace = drive * (1 - smooth(h, 0, 5))
    let shock = smooth(h, 0, 4) * (1 - smooth(h, 4, 14))
    let travel = smooth(h, 1, 15)
    let rise = 4 * travel * (1 - travel)
    let reset = smooth(h, 16, 32)
    let step = sin(.pi * reset)
    let distance: Float = move == .machPunch ? 0.32 : move == .extremeSpeed ? 0.60 : 0.48
    let tremor = move == .voltTackle ? sin(h * 0.68) * shock : 0
    let twist: Float = move == .extremeSpeed ? 0.39 : -0.20
    p.position = V2(twist * 0.38 * rise, -distance * (1 - (1 - travel) * (1 - travel) - reset))
    p.lift = rise * (move == .voltTackle ? 0.33 : 0.16) + 0.11 * step
    p.tilt = 0.08 * brace - 0.34 * shock + 0.14 * step + 0.13 * tremor
    p.yaw = twist * rise + 0.12 * tremor
    p.action = SIMD4(0.13 * brace + 0.21 * shock + 0.14 * step, 0.15 * shock, twist * rise, 0)
    p.flash = (h >= 0 ? 0.38 * (1 - smooth(h, 2, 8)) : 0) + 0.11 * abs(tremor)
    return p
  }
}

extension BattleBeat {
  func poseVelocity(_ p: inout Pose, forward: V2, casting: Bool) {
    let run = Velocity(self)
    applyStrike(&p, casting ? run.actor : run.victim, forward, casting, run.h)
  }
}

extension BattleInk {
  mutating func velocity(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let run = Velocity(beat)
    guard run.h < 30 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    // Impact stays in the cleft where the bodies met. A burst that inherits
    // the victim's rebound would be visibly dragged up into the air.
    let victim = run.victim
    let offset = victim.position
    let mark = target + axis * (offset.y - 0.37) + side * offset.x - up * victim.lift
    switch beat.move {
    case .machPunch:
      pressureCuff(run, root, mark, axis, side, view)
    case .extremeSpeed:
      slipstream(run, root, mark, axis, side, view)
    default:
      lightningRun(run, root, mark, axis, side, view)
    }
  }

  // Sections of a conical shock front. The gap faces the ground. The deep
  // rear lip and thin advancing edge can pass behind the fighter separately.
  private mutating func bowShock(
    _ center: V, _ axis: V, _ side: V, radius: Float, length: Float, width: Float, color: C
  ) {
    guard color.w > 0.001 else { return }
    let up = cross(side, axis)
    for flank: Float in [-1, 1] {
      var points = [V]()
      var widths = [V]()
      for index in 0...18 {
        let f = Float(index) / 18
        let a = 0.14 + 2.20 * f
        let normal = up * cos(a) + side * (sin(a) * flank)
        let edge = max(0, sin(.pi * f))
        points.append(center + normal * radius - axis * (length * (1 - edge)))
        widths.append((normal - axis * 0.82) * (edge * width))
      }
      strip(points, widths, color, 1)
    }
  }

  // Inhale into one tight cuff at the shoulder. Release the opening cone
  // *through* the target, rather than stamping a fist over its silhouette.
  private mutating func pressureCuff(
    _ s: Velocity, _ root: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = s.h
    let wind = smooth(s.t, 47, 111) * (1 - smooth(h, 0, 6))
    let snap = smooth(s.t, 124, 143)
    let shoulder = root - side * 0.25 + up * 0.54
    let fist = shoulder + axis * (0.25 + 0.40 * s.drive) + side * (0.29 * s.drive)
    let tip = fist + (mark - fist) * smooth(s.t, 139, 147)
    let pearl = C(0.46, 0.89, 1, wind)
    if wind > 0 {
      let radius = 0.39 - 0.23 * wind + 0.13 * snap - 0.12 * s.drive
      bowShock(tip, axis, side, radius: radius, length: 0.18, width: 0.074, color: pearl)
      for i in 0..<4 {
        let angle = Float(i) * 1.57 + s.t * 0.036
        let n = side * cos(angle) + up * sin(angle)
        let end = tip + n * radius
        let base = end - axis * (0.43 + 0.92 * snap)
        let skirt = n * (0.15 + 0.21 * snap)
        strip(
          [base + skirt, base * 0.40 + end * 0.60 + skirt * 0.22, end],
          [.zero, n * (0.023 + 0.061 * snap), .zero], pearl, 1)
      }
    }
    let gust = snap * (1 - smooth(h, 0, 13))
    bend(axis, C(tip, gust), C(tip - axis * 0.60, 0.61 * gust))
    guard h >= 0 else { return }
    let remaining = max(0, 1 - h / 14)
    let release = 1 - remaining * remaining
    let wave = mark + axis * (1.13 * release)
    let ice = C(0.60, 0.91, 1, 1 - release)
    bowShock(
      wave, axis, side, radius: 0.17 + 0.62 * release, length: 0.45,
      width: 0.13 * (1 - release), color: ice)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(axis, 0.91), tint: C(0.58, 0.87, 1, 1)))
    burst(mark, axis, view, h * 1.32, 0.72)
  }

  // The displaced air follows the two planted turns, even during a dropped
  // frame. Sample the *actual* weave in reverse down the trail. Do not
  // animate along a straight line between the origin and the destination.
  private mutating func slipstream(
    _ s: Velocity, _ root: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let h = s.h
    let up = V(0, 1, 0)
    let retreat = s.actor
    let origin = root - axis * retreat.position.y - side * retreat.position.x - up * retreat.lift
    func station(_ t: Float) -> V {
      let at = Velocity.weave(t)
      return origin + axis * at.y + side * at.x
    }
    // Let the previous wake drain while the outside foot digs in.
    let brake = smooth(s.t, 136, 173) * (1 - smooth(s.t, 180, 191))
    let pull = smooth(s.t, 55, 73) * (1 - smooth(h, 2, 14)) * (1 - 0.76 * brake)
    if pull > 0 {
      for rail in -2...2 {
        let k = Float(rail)
        var points = [V]()
        var widths = [V]()
        let span = 56 + 6 * k
        let tailTime = s.t - span + span * smooth(h, 0, 16)
        for i in 0...24 {
          let f = Float(i) / 24
          let t = tailTime + (s.t - tailTime) * f
          let bank = side * (0.13 * k + 0.10 * sin(t * 0.094))
          let bound = sin(.pi * smooth(t, 181, 203))
          let high = 0.58 - abs(k) * 0.23 + 0.22 * bound + 0.065 * sin(t * 0.082)
          points.append(station(t) + bank + up * high)
          let motion = min(1, length(Velocity.weave(t + 4) - Velocity.weave(t - 4)) * 3)
          let width = (rail == 0 ? Float(0.115) : 0.047) * max(0, sin(f * .pi)) * motion
          widths.append((up + side * (0.4 * k)) * width)
        }
        let ice = rail == 0 ? C(0.24, 0.62, 1, pull) : C(0.69, 0.94, 1, pull * 0.84)
        strip(points, widths, ice, 1)
      }
      let front = station(s.t)
      let tail = station(s.t - 18)
      let delta = front - tail + axis * 0.03
      let direction = delta / max(0.03, length(delta))
      bend(direction, C(front, pull), C(tail, pull * 0.68), C(station(s.t - 36), pull * 0.32))
      for (t, sign) in [(Float(78), Float(1)), (Float(126), Float(-1))] {
        let turn = smooth(s.t, t, t + 28)
        let crest = sin(turn * .pi)
        let wind = axis * 0.6 + side * (0.8 * sign)
        let center = station(t + 6) + wind * (0.20 * turn) + up * 0.34
        bowShock(
          center, wind, cross(wind, up), radius: 0.18 + 0.43 * turn,
          length: 0.34, width: 0.087 * crest, color: C(0.48, 0.79, 1, crest))
      }
    }
    guard h >= 0 else { return }
    let direction = normalize(axis + side * 0.51)
    illuminate(
      Impact(source: C(mark, h + 1), impulse: C(direction, 1.28), tint: C(0.68, 0.85, 1, 1)))
    let remaining = max(0, 1 - h / 19)
    let open = 1 - remaining * remaining
    let through = mark + direction * (open * 1.56)
    let rim = cross(direction, up)
    bowShock(
      through, direction, rim, radius: 0.31 + 0.73 * open, length: 0.64,
      width: 0.17 * (1 - open), color: C(0.24, 0.64, 1, remaining))
    // The last diagonal cuts a pair of curling sheets out of the cone.
    // Their trailing ends clear the defender before the rims dissolve.
    for flank: Float in [-1, 1] where remaining > 0 {
      var points = [V]()
      var widths = [V]()
      for i in 0...18 {
        let f = Float(i) / 18
        let angle = 2.48 * f - 0.28 + 0.72 * open
        let normal = (rim * cos(angle) + up * sin(angle)) * flank
        let radius = (0.22 + 0.72 * open) * sin(.pi * f * 0.83)
        let along = -0.74 * remaining + f * (1.24 + 1.22 * open)
        points.append(mark + direction * along + normal * radius)
        widths.append(normal * (0.092 * sin(.pi * f) * remaining))
      }
      strip(points, widths, C(0.69, 0.93, 1, remaining), 2)
    }
    burst(mark, direction, view, h * 1.12, 0.98)
  }

  // A bright knee in a conductor. Keep the bloom at the few places where
  // charge is actually jumping gaps, leaving the bolt's fine branches sharp.
  mutating func arcLight(_ p: V, _ view: V, _ radius: Float, _ color: C) {
    guard color.w > 0.005 else { return }
    let horizontal = cross(V(0, 1, 0), view)
    let right = horizontal * (radius / max(0.001, length(horizontal)))
    let vertical = cross(view, right)
    func at(_ x: Float, _ y: Float) -> Vertex {
      Vertex(position: p + right * x + vertical * y, color: color, brush: C(x, y, 17, 1))
    }
    let a = at(-1, -1)
    let b = at(1, -1)
    let c = at(1, 1)
    let d = at(-1, 1)
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }

  // Lightning first connects the ground and body. As the fighter lifts,
  // those same branches stretch into the contrail. Discharge outward into
  // fixed points around the defender, then run the current back to earth.
  private mutating func lightningRun(
    _ s: Velocity, _ root: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = s.h
    let charge = smooth(s.t, 18, 121) * (1 - smooth(h, 0, 8))
    let gather = smooth(s.t, 72, 156)
    let rush = smooth(s.t, 154, 186)
    let gold = C(1, 0.63, 0.08, 1)
    let chest = root + up * 0.48
    if charge > 0 {
      let pose = s.actor
      let launch = root - axis * pose.position.y - side * pose.position.x
      // Fixed electrodes in the turf. Pull their ends up one at a time
      // into a gold shell with a single cold return conductor.
      for i in 0..<4 {
        let phase = Float(i) * .pi / 2
        let n = axis * sin(phase + 0.68) + side * cos(phase + 0.68)
        var foot = launch + n * 0.89 - axis * 0.21
        foot.y = 0.054
        let spin = phase + 0.42 + 1.62 * gather + 0.82 * rush
        let radial = side * cos(spin) + up * sin(spin)
        let spark = chest + radial * (0.49 - 0.16 * gather + 0.14 * rush) + axis * (0.39 * rush)
        let span = 0.42 + (1.10 + 0.22 * cos(phase)) * s.drive
        let tail = chest - axis * span + radial * 0.54
        let detach = smooth(s.t, 148 + Float(i) * 5, 180 + Float(i) * 4)
        let ground = foot + (tail - foot) * detach
        let pulse = 0.5 + 0.5 * sin(s.t * 0.12 - phase)
        var path = [ground]
        for j in 1...7 {
          let k = Float(j)
          let f = k / 8
          let tooth = 0.11 + 0.045 * rush
          let fork = up * sin(spin + 4.7 * k) + side * cos(5.3 * k + spin)
          let center = ground + (spark - ground) * f
          let bow = (n * (1 - rush) + radial * rush) * (sin(.pi * f) * 0.19)
          path.append(center + fork * tooth + bow)
        }
        path.append(spark)
        let w = charge * (0.012 + pulse * 0.016 + 0.009 * rush)
        filament(path, view, w, cold: i == 3, from: max(0, 1 - charge), to: 1)
        let fork = path[4] + n * 0.19 - axis * (0.30 + 0.10 * pulse)
        let split = [
          path[5], path[4], fork, fork + axis * 0.04 - up * 0.19, ground - up * (0.11 * detach),
        ]
        filament(split, view, w * 0.53, cold: i == 3, from: 1 - charge, to: 0.53 + pulse * 0.47)
        let color = i == 3 ? C(0.10, 0.40, 1, charge) : C(1, 0.46, 0.02, charge)
        arcLight(spark, view, 0.18 + 0.14 * pulse, color)
        if detach < 1 {
          arcLight(foot, view, 0.36, C(1, 0.42, 0, charge * (1 - detach) * pulse))
        }
      }
      let head = chest + axis * (0.26 + 0.22 * s.drive)
      bowShock(
        head, axis, side, radius: 0.46 + 0.11 * s.drive, length: 0.55,
        width: 0.18, color: C(1, 0.45, 0.01, 1.24 * charge * rush))
      bowShock(
        head + axis * 0.035, axis, side, radius: 0.44 + 0.11 * s.drive, length: 0.55,
        width: 0.043, color: C(1, 0.93, 0.46, charge * rush))
      illuminate(Impact(tint: C(1, 0.72, 0.16, 1 - 0.08 * charge)))
      bend(axis, C(root, charge * (0.32 + 0.68 * rush)), C(launch, charge * rush))
    }
    guard h >= 0 else { return }
    illuminate(Impact(source: C(mark, h + 1), impulse: C(axis, 1.32), tint: gold))
    let front = smooth(h, 0, 17)
    let level = 1 - smooth(h, 9, 23)
    for i in 0..<5 where level > 0 {
      let angle = 1.36 + Float(i) * 2.51327
      let outward = side * cos(angle) + axis * sin(angle)
      let rise = 0.16 + 0.87 * abs(cos(angle * 1.71))
      let elbow = mark + outward * 0.63 + up * rise
      var tip = mark + outward * (1.22 + 0.24 * sin(angle * 6))
      tip.y = 0.054
      let mid = elbow + (tip - elbow) * 0.54
      let off = cross(outward, up) * (0.11 + 0.07 * sin(h * 0.42 + angle))
      let path = [
        mark, mark + outward * 0.28 - off, elbow - off * 1.84,
        elbow - up * 0.27, elbow + outward * 0.25, mid - off,
        mid + off * 0.68 + up * 0.18, tip,
      ]
      let leap = smooth(h, Float(i % 3) * 1.37, 9 + Float(i % 2) * 2)
      let fade = smooth(h, 7 + Float(i % 3), 22)
      filament(path, view, (i == 0 ? 0.062 : 0.029) * level, cold: i % 3 == 1, from: fade, to: leap)
      let flare = smooth(leap, 0.88, 1) * level
      arcLight(tip, view, 0.30 + 0.28 * flare, C(1, 0.38, 0.03, flare))
      arcLight(elbow, view, 0.31, C(0.36, 0.58, 1, (1 - fade) * leap))
      // The return stroke crawls across the grass after the arc lands.
      let drain = smooth(h, 10 + Float(i % 2), 19)
      if drain > 0 {
        let toe = tip + outward * 0.24
        let end = toe + outward * 0.48
        filament(
          [tip, toe - off, toe + off * 0.6, end - outward * 0.17, end + off],
          view, 0.022 * level, cold: i % 3 == 1, from: smooth(h, 16, 23), to: drain)
      }
    }
    arcLight(mark + view * 0.25, view, 0.76, C(1, 0.67, 0.09, 1.14 * (1 - front)))
    let sweep = mark + axis * (1.63 * front)
    let flank = side * (1.17 * front)
    bend(axis, C(sweep, level), C(sweep + flank, level * 0.81), C(sweep - flank, level * 0.81))
    burst(mark, axis, view, h * 1.09, 1.10)
  }
}
