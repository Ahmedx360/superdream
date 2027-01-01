import simd

// The approach can stop on any cartridge frame. Only the last sliding
// step, the grip and the throw spend ticks from the 38-frame recovery.
private let sweepHit: Float = 7
private let grip: Float = 6
private let releaseGrip: Float = 10
private let slam: Float = 22
private let gripSpan: Float = 1.05
private let hipTurn: Float = 0.89
private let hipStep = V2(0.13, -0.29)

private func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
  let u = min(1, max(0, (t - a) / (b - a)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseScuffle(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let motion: Pose
    switch move.rawValue {
    case "low kick": motion = casting ? sweepStep(h) : tripped(h)
    case "vital throw": motion = casting ? clinch(h) : thrown(h)
    default: return false
    }
    // Each fighter has its own +Z forward, +X left. Mirror the lead
    // foot so the open side of the exchange faces the battle lens.
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.lift += motion.lift
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.action += motion.action
    p.flash += motion.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  // Cross-step, show the outside of the hip, then skate on the far
  // heel. The toe cuts across the line before the shoulders unwind.
  fileprivate func sweepStep(_ h: Float) -> Pose {
    let t = performanceAge
    let cue = MoveTimeline(age: t, hit: h)
    let step = smooth(t, 19, 53) * (1 - smooth(t, 217, 263))
    let set = cue.envelope(.announce, 3, 17, 21, 36)
    let skip = arc(t, 19, 53)
    let sink = cue.envelope(.announce, 47, 54, 56, 69)
    let ready = step * (1 + 0.09 * sin((t - 53) * 0.129))
    let slide = smooth(h, 0, sweepHit)
    let wind = 1 - slide
    let slice = smooth(h, 1, 9)
    let check = smooth(h, sweepHit, 12)
    let back = smooth(h, 12, 30)
    let hop = arc(h, 12, 30)
    let plant = cue.envelope(.hit, 27, 30, 31, 37)
    let low = slide * (1 - smooth(h, 11, 19))
    let coil = (0.21 * set + 0.11 * ready + 0.13 * sink) * wind
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (1.16 * step - 0.12 * set) * wind + (1.93 - 0.19 * check) * slide * (1 - back)
    p.position.x = side * ((0.13 * skip - 0.07 * step) * wind - 0.16 * arc(h, 0, 10))
    p.position.x += side * (0.12 * check * (1 - back) + 0.14 * hop)
    let chamber = (0.29 * set - 0.83 * ready) * (1 - slice)
    p.yaw = side * (chamber + (0.71 * slice + 0.51 * check) * (1 - smooth(h, 11, 25)) - 0.18 * hop)
    p.tilt = 0.55 * coil - 0.43 * low + 0.12 * hop + 0.09 * plant
    p.action.x = coil + 0.14 * low + 0.19 * plant
    p.action.y = smooth(h, 1, 6) * (1 - smooth(h, 9, 15))
    p.action.z = side * (0.07 * ready * wind - 0.15 * low + 0.09 * hop)
    // Machop's loaded sole runs from z = -0.135 to +0.225.
    p.lift = max(0.23 * p.tilt, -0.14 * p.tilt) + 0.21 * abs(p.action.z)
    p.lift += 0.145 * skip * wind + 0.21 * hop
    return p
  }

  fileprivate func tripped(_ h: Float) -> Pose {
    let t = h - sweepHit
    let slip = smooth(t, 0, 5) * (1 - smooth(t, 12, 26))
    let slide = min(1, max(0, t / 11))
    let skid = slide * (2 - slide) * (1 - smooth(t, 15, 28))
    let snap = smooth(t, 0, 2) * (1 - smooth(t, 3, 9))
    let tip = smooth(t, 1, 6) * (1 - smooth(t, 7, 13))
    let buckle = smooth(t, 8, 11) * (1 - smooth(t, 12, 19))
    let spring = arc(t, 14, 27)
    // Feet first, chest lagging behind. Catch on the other side and
    // take one short corrective hop back across the scuff.
    var p = Pose(position: V2(-side * 0.36 * slip, -0.39 * skid), yaw: -side * 0.54 * slip)
    p.yaw += side * (0.23 * buckle + 0.11 * spring)
    p.tilt = 0.34 * tip - 0.16 * buckle + 0.10 * spring
    p.action.x = 0.13 * snap + 0.27 * buckle + 0.12 * arc(t, 24, 30)
    p.action.z = side * (-0.31 * tip + 0.14 * buckle)
    p.lift = 0.226 * arc(t, 0, 11) + 0.10 * buckle + 0.134 * spring
    p.flash = 0.38 * snap
    return p
  }

  // Makuhita settles on the second step. Turn the grip around the
  // near hip, straighten under the load, then follow it down with both palms.
  fileprivate func clinch(_ h: Float) -> Pose {
    let t = performanceAge
    let cue = MoveTimeline(age: t, hit: h)
    let step = smooth(t, 27, 67) * (1 - smooth(t, 211, 263))
    let roll = arc(t, 27, 67)
    let bow = cue.envelope(.announce, 3, 23, 25, 46)
    let stamp = cue.envelope(.announce, 59, 67, 71, 88)
    let lock = smooth(h, 0, grip)
    let load = smooth(h, grip, releaseGrip)
    let turn = smooth(h, releaseGrip, 16)
    let follow = smooth(h, 13, 19) * (1 - smooth(h, 21, 27))
    let back = smooth(h, 19, 32)
    let hop = arc(h, 19, 32)
    let land = cue.envelope(.hit, 29, 32, 33, 37)
    let wait = (step + 0.18 * stamp) * (1 - lock)
    let sway = sin((t - 67) * 0.107) * wait
    let drop = lock * (1 - turn)
    let drive = arc(h, releaseGrip, 16)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (1.04 * step - 0.14 * bow) * (1 - lock)
    p.position.y += ((2.6 - gripSpan) * lock + hipStep.y * load + 0.13 * turn) * (1 - back)
    p.position.x = side * ((0.24 * roll - 0.08 * bow) * (1 - lock) + hipStep.x * load * (1 - back))
    p.yaw = side * (0.33 * wait + 0.07 * sway - 0.42 * bow * (1 - lock))
    p.yaw += side * (-hipTurn * load + 1.51 * turn) * (1 - smooth(h, 18, 30))
    p.tilt = (0.18 * bow + 0.11 * stamp) * (1 - lock) + 0.09 * wait
    p.tilt += 0.10 * drop - 0.19 * drive + 0.29 * follow - 0.10 * hop + 0.07 * land
    p.action.x = (0.19 * bow + 0.13 * stamp) * (1 - lock) + 0.12 * wait + 0.018 * sway
    p.action.x += 0.16 * drop + 0.13 * load * (1 - turn) + 0.18 * follow + 0.19 * land + 0.056 * hop
    p.action.y = lock * (1 - smooth(h, 15, 21))
    p.action.z = side * (0.093 * roll * (1 - lock) + 0.092 * load * (1 - turn) - 0.07 * drive)
    // Transfer support between the toe pad and the heel as the hips turn.
    p.lift = max(0.17 * p.tilt, -0.25 * p.tilt) + 0.43 * abs(p.action.z)
    p.lift += 0.13 * roll * (1 - lock) + 0.17 * hop
    return p
  }

  fileprivate func thrown(_ h: Float) -> Pose {
    let load = smooth(h, grip, releaseGrip)
    let travel = smooth(h, releaseGrip, slam + 2)
    let fly = arc(h, releaseGrip, slam)
    let settle = smooth(h, slam + 6, 37)
    let shock = smooth(h, slam, slam + 2) * (1 - smooth(h, slam + 2, slam + 7))
    let skid = smooth(h, slam, slam + 5)
    let bounce = arc(h, slam + 2, slam + 8)
    let catchStep = arc(h, slam + 8, 37)
    // Rotate both roots about the braced foot until release. The hips
    // rise first and the shoulders roll back across the top of the arc.
    let pull = hipTurn * load
    let reach = gripSpan * (1 - cos(pull)) - hipStep.y * load
    let across = gripSpan * sin(pull) - hipStep.x * load
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = reach * (1 - travel) - (0.32 * travel + 0.19 * skid) * (1 - settle)
    p.position.x = side * (across * (1 - travel) - 0.24 * travel * (1 - settle))
    p.yaw = side * (1.47 * fly * fly - pull * (1 - travel) + 0.42 * travel * (1 - settle))
    p.tilt = -0.11 * load * (1 - travel) - 0.98 * fly + 0.14 * shock - 0.18 * bounce
    p.action.z = side * (0.35 * fly - 0.14 * shock)
    p.action.x = 0.16 * load * (1 - travel) + 0.31 * shock + 0.17 * arc(h, 28, 34)
    p.lift = 0.084 * load * (1 - travel) + 0.71 * fly
    p.lift += 0.09 * shock + 0.15 * bounce + 0.075 * catchStep + 0.012 * arc(h, 28, 34)
    p.flash = 0.17 * arc(h, grip, 12) + 0.46 * shock
    return p
  }
}

// Evaluate in the same order as Field. The dex extremities take compression
// and bank, while BattleInk's supplied y = 0.52 socket only takes tilt/yaw.
extension Pose {
  fileprivate func scuffleOffset(
    _ axis: BattleInk.V, _ socket: BattleInk.V = .zero, deformed: Bool = false
  ) -> BattleInk.V {
    typealias V = BattleInk.V
    var local = socket
    if deformed {
      let wide = 1 + 0.31 * action.x
      local *= V(wide, 1 - action.x, wide)
      local = simd_quatf(angle: action.z, axis: V(0, 0, 1)).act(local)
    }
    let pitch = simd_quatf(angle: tilt, axis: V(1, 0, 0))
    let turn = simd_quatf(angle: yaw, axis: V(0, 1, 0))
    let p = turn.act(pitch.act(local))
    let up = V(0, 1, 0)
    return axis * (position.y + p.z) + cross(up, axis) * (position.x + p.x) + up * (lift + p.y)
  }
}

extension BattleInk {
  mutating func drawScuffle(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "low kick":
      if !beat.missed { lowSweep(beat, root, target, axis, view) }
    case "vital throw":
      if !beat.missed { hipThrow(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // A bevel with a dark underside and a narrow sunlit ridge. Its cross
  // section turns with the limb, even as the lens crosses the attack axis.
  private mutating func scuffleEdge(
    _ count: Int, _ power: Float, _ dye: C, _ light: C, _ section: (Float) -> (V, V, V)
  ) {
    guard power > 0.001 else { return }
    let shade = dye * C(0.54, 0.31, 0.38, power)
    let face = dye * C(1, 1, 1, power)
    let edge = light * C(1, 1, 1, power)
    var last: (V, V, V)?
    for i in 0...count {
      let f = Float(i) / Float(count)
      let (p, width, ridge) = section(f)
      let taper = sin(.pi * f) * (0.53 + f)
      let a = p - width * taper
      let b = p + ridge * taper
      let c = p + width * taper
      if let (lo, mid, hi) = last {
        quad(lo, a, b, mid, shade, face)
        quad(mid, b, c, hi, edge, face)
      }
      last = (a, b, c)
    }
  }

  private mutating func lowSweep(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    guard h < 37 else { return }
    let up = V(0, 1, 0)
    let far = cross(up, axis) * beat.side
    let base = root - beat.sweepStep(h).scuffleOffset(axis)
    let t = beat.performanceAge + max(0, h)
    let launch = arc(t, 16, 36) * (1 - smooth(h, 0, 4))
    let plant = arc(t, 49, 73) * (1 - smooth(h, 0, 4))
    let scrape = arc(h, 0, 11)
    let land = arc(h, 28, 37)
    let amber = C(1, 0.48, 0.046, 1)
    let pearl = C(1, 0.98, 0.71, 1)
    if beat.performanceAge >= 19 { scuff(base, -axis, t - 19, 0.68) }
    // The first step brakes on the far heel. Comb a short curl through
    // the thatch in the opposite direction to the coming sweep.
    let heel = base + axis * 1.21 + far * 0.16
    if beat.performanceAge >= 53 { scuff(heel, -far, t - 53, 0.78) }
    if plant > 0 {
      let wind = smooth(t, 49, 67)
      scuffleEdge(14, 0.76 * plant, C(0.79, 0.45, 0.11, 1), pearl) { f in
        let a = 0.39 - 2.38 * wind + (1 - f) * 2.04 * plant
        let ray = far * sin(a) + axis * cos(a)
        let p = heel + ray * (0.43 + 0.17 * (1 - f)) + up * (0.086 + 0.08 * (1 - f))
        return (p, up * 0.042 + ray * 0.068, ray * 0.031 - up * 0.013)
      }
    }
    if launch > 0 || plant > 0 || scrape > 0 || land > 0 {
      illuminate(Impact(tint: amber))
      bend(
        axis, C(root + axis * 0.22, 0.37 * launch + 0.58 * scrape),
        C(base, 0.37 * land), C(heel, 0.46 * plant))
    }
    guard h >= 0 else { return }

    // Machop's toe joint is at (±.181, .043, .149). Follow the front
    // edge of the pad, then let the sheared air run on past the ankle.
    let pad = V(-beat.side * 0.186, 0.031, 0.257)
    func toe(_ tick: Float) -> V {
      base + beat.sweepStep(tick).scuffleOffset(axis, pad, deformed: true)
    }
    let mark = target - beat.tripped(h).scuffleOffset(-axis, up * 0.52)
    // The compressed leading edge reaches past the toe to catch
    // even Torchic's tucked talons.
    let ankle = mark - axis * 0.14 - far * 0.11 + up * 0.18
    let spot = ankle + (toe(sweepHit) - ankle) * 0.33
    let dt = h - sweepHit
    let force = normalize(axis * 0.66 + far)
    if h > 0 && dt < 10 {
      let start = max(0, h - 6)
      let end = min(sweepHit + 4, h)
      let power = smooth(h, 0, 2) * (1 - smooth(dt, 2, 10))
      scuffleEdge(20, power, C(1, 0.29, 0.027, 1), pearl) { f in
        let tick = start + f * (end - start)
        let pass = max(0, (tick - sweepHit) / 4)
        let foot = toe(min(tick, sweepHit))
        let slide = smooth(tick, 0, sweepHit)
        let p = foot + (spot - foot) * smooth(tick, sweepHit - 2, sweepHit)
        let run = force * (1.24 * pass) + (up * 0.24 - axis * 0.42) * (pass * pass)
        let normal = far * (1 - slide) - axis * slide
        // Lie almost flat during the skid. Open the bevel only as
        // the pitching sole makes room for its underside.
        let height = min(0.063 + 0.045 * slide, 0.88 * (p.y + run.y - 0.02))
        let w = up * height + normal * (0.16 - 0.18 * pass)
        return (p + run, w, -normal * 0.094 + up * 0.04)
      }
    }

    // Loosen three successive tufts along the skid. Each flies from
    // its own stationary mark as the heel retreats.
    for tick: Float in [2, 5, 8] where h > tick && h < tick + 15 {
      let dir = normalize(far * (tick * 0.15) - axis * (1 - tick * 0.12))
      scuff(toe(tick), dir, h - tick, 0.58 + tick * 0.054)
    }
    let catchFoot = mark + beat.tripped(sweepHit + 11).scuffleOffset(-axis)
    scuff(catchFoot, force, dt - 11, 0.87)
    guard dt >= 0 && dt < 23 else { return }
    let impulse = normalize(force + up * 0.16)
    illuminate(Impact(source: C(spot, dt + 1), impulse: C(impulse, 0.88), tint: amber))
    let wave = smooth(dt, 0, 13)
    bend(
      force, C(spot + force * (1.32 * wave), 0.86 * (1 - wave)),
      C(catchFoot + force * (0.68 * smooth(dt, 11, 22)), 0.54 * arc(dt, 10, 22)))

    // Short hot chips glance off at ankle height. Stagger the first
    // ground collision, retaining horizontal speed for one smaller skip.
    for i in 0..<16 {
      let k = Float(i)
      let a = 1.16 * sin(k * 3.71)
      let dir = force * cos(a) + cross(up, force) * sin(a)
      let u = (dt + 0.6) / (8 + 6 * abs(sin(4.47 * k)))
      guard u < 1.5 else { continue }
      let speed = 0.58 + 0.71 * abs(cos(k * 5.13))
      let height = 0.09 + 0.36 * abs(sin(k * 2.22))
      let y = max(0, spot.y - 0.062) * max(0, 1 - u)
      let rise = arc(u, 0, 1) + 0.22 * arc(u, 1, 1.5)
      let p = V(spot.x, 0.062 + y + height * rise, spot.z) + dir * (speed * u)
      let slope = u < 1 ? 1 - 2 * u : 0.44 * (5 - 4 * u)
      let long = normalize(dir * speed + up * (height * 4 * slope))
      let size = (1 - smooth(u, 0.07, 1.5)) * (0.62 + 0.38 * abs(sin(k)))
      let span = min(0.22 * size, (p.y - 0.02) / max(0.01, abs(long.y)))
      scuffleShard(p, long * span, 0.039 * size, view, amber, pearl)
    }
  }

  private mutating func hipThrow(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    guard h < 37 else { return }
    let up = V(0, 1, 0)
    let far = cross(up, axis) * beat.side
    let t = beat.performanceAge + max(0, h)
    let body = beat.clinch(h)
    let base = root - body.scuffleOffset(axis)
    let red = C(0.96, 0.082, 0.035, 1)
    let gold = C(1, 0.69, 0.16, 1)
    let stamp = base + axis * 1.04 + far * 0.32
    let weight = arc(t, 58, 81) * (1 - smooth(h, 0, grip))
    if h < 0 && weight > 0 {
      illuminate(Impact(tint: red))
      bend(axis, C(stamp, 0.55 * weight))
    }
    if beat.performanceAge >= 67 { scuff(stamp, far, t - 67, 0.91) }

    let socket = up * 0.52
    let mark =
      target - beat.thrown(h).scuffleOffset(-axis, socket)
      - up * (beat.knockout ? 0.57 * smooth(h, 33, 78) : 0)
    let lock = smooth(h, 0, grip)
    let pull = smooth(h, grip, releaseGrip)
    let front = axis * cos(body.yaw) + cross(up, axis) * sin(body.yaw)
    let turn = cross(up, front) * beat.side
    let wrap = beat.timeline.envelope(.announce, 15, 40, 60, 83) * (1 - lock) + lock
    let hold = wrap * (1 - smooth(h, releaseGrip, 14))
    // Trace both open palms around the ribs. The staggered hooks close
    // high and low, then peel off on opposite sides of the lifted body.
    for hand: Float in [-1, 1] {
      if hold > 0 {
        let palm = V(0.532 * hand * beat.side, 0.712, 0.304)
        let wrist = base + body.scuffleOffset(axis, palm, deformed: true)
        let side = turn * hand
        let center = wrist + (target - wrist) * lock
        scuffleEdge(16, hold, red, gold) { f in
          let angle = (f - 0.52) * (1.83 + 1.13 * lock)
          let reach = side * cos(angle) + front * sin(angle)
          let radius = 0.38 + 0.11 * lock - 0.085 * pull
          let rim = center + reach * radius - side * (0.24 * (1 - lock))
          let tip = rim + up * (hand * (0.07 + 0.21 * (f - 0.5)) + 0.11 * pull)
          let p = wrist + (tip - wrist) * smooth(f, 0, 0.52)
          let width = 0.049 + 0.038 * lock
          return (p, (up - reach * (hand * 0.42)) * width, reach * (width * 0.67))
        }
      }
      // Re-sample the actual throw. The two creases cross at the apex,
      // with the lower hem overtaking the higher just before the drop.
      let lag = hand > 0 ? Float(0) : 1
      let tail = max(releaseGrip, h - 7 - lag)
      let head = min(slam, h)
      if tail < head {
        let power = smooth(h, releaseGrip, 13) * (1 - smooth(h, slam, slam + 5))
        scuffleEdge(20, power, red, C(1, 0.88, 0.47, 1)) { f in
          let tick = tail + f * (head - tail)
          let u = (tick - releaseGrip) / (slam - releaseGrip)
          let center = mark + beat.thrown(tick).scuffleOffset(-axis, socket)
          let a = u * 3.32 - 0.21 + 0.13 * lag
          let roll = far * cos(a) + up * sin(a)
          let edge = up * cos(a) - far * sin(a)
          let p = center + roll * (hand * (0.45 + 0.12 * sin(.pi * u))) - axis * (0.16 * (1 - f))
          return (p, edge * (hand * 0.089), roll * (hand * 0.058) + axis * 0.026)
        }
      }
    }

    guard h >= 0 else { return }
    let foot = base + beat.clinch(releaseGrip).scuffleOffset(axis)
    scuff(foot, -axis, h - releaseGrip, 0.96)
    if h < slam {
      if h >= grip {
        let seam = mark - axis * (gripSpan - 0.57) + up * 0.58
        illuminate(Impact(source: C(seam, h - grip + 1), impulse: C(axis, 0.43), tint: red))
      } else {
        illuminate(Impact(tint: red))
      }
      let heave = arc(h, 7, 16)
      let brace = arc(h, 0, 10)
      let push = normalize(axis + (front - axis) * lock)
      bend(
        push, C(root + front * 0.22, 0.46 * brace), C(foot, 0.76 * heave),
        C(stamp, 0.55 * weight))
      return
    }
    // The feet strike at the bottom of the parabola. Keep this light
    // and all subsequent soil motion there through the skid and bounce.
    let dt = h - slam
    let drop = mark + beat.thrown(slam).scuffleOffset(-axis)
    let soil = V(drop.x, 0.03, drop.z)
    let impulse = normalize(axis * 0.26 - up)
    illuminate(Impact(source: C(soil + up * 0.09, dt + 1), impulse: C(impulse, 1.16), tint: gold))
    let wave = smooth(dt, 0, 14)
    let crest = soil + axis * (1.32 * wave)
    let spread = far * (0.31 + 0.67 * wave)
    bend(
      axis, C(crest, 0.93 * (1 - wave)), C(crest + spread, 0.59 * arc(dt, 0, 14)),
      C(crest - spread, 0.59 * arc(dt, 0, 14)))
    scuff(soil, axis, dt, 1.28)
    scuff(soil, -axis, dt, 1.11)

    // Bite a broken crown out of the floor. Broad plates hinge up on
    // their outer edges, shed a spinning clod, then flatten outwards.
    for i in 0..<11 {
      let k = Float(i)
      let angle = (k + 0.12 * sin(k * 4)) * (2 * .pi / 11)
      let outward = axis * cos(angle) + far * sin(angle)
      let along = cross(up, outward)
      let u = (dt + 1) / (10 + 5 * abs(cos(k * 2.39)))
      guard u < 1 else { continue }
      let open = u * (2 - u)
      let span = 0.89 + 0.27 * sin(k * 5.74)
      let rise = arc(u, 0, 1)
      let radius = 0.22 + span * open
      let high = 0.25 + 0.23 * abs(cos(k * 4.9))
      let heel = soil + outward * radius
      let tip = heel - outward * (0.23 * rise) + up * (high * rise)
      let hot = C(1, 0.91, 0.54, 1)
      let width = along * (radius * (0.20 + 0.06 * cos(k * 4.47)))
      let ridge = (heel + tip) * 0.5 + outward * (0.068 * rise)
      let fade = 1 - smooth(u, 0.42, 1)
      quad(
        heel - width, heel + width, tip + width * 0.17, ridge,
        C(0.59, 0.10, 0.018, fade), C(1, 0.58, 0.054, fade))
      quad(
        heel - width, ridge, tip + width * 0.17, tip - width * 0.45,
        C(1, 0.74, 0.16, fade), C(1, 0.94, 0.65, fade))
      let spin = k + 7 * u
      let chunk = heel + up * (0.063 + (high + 0.21) * rise) + outward * (0.24 * u)
      let long = outward * cos(spin) + up * sin(spin)
      scuffleShard(chunk, long * (0.105 * rise), 0.063 * rise, view, C(0.39, 0.14, 0.035, 1), hot)
    }
  }

  // The ridge of each cutting turns into the sun once per tumble.
  private mutating func scuff(_ origin: V, _ direction: V, _ t: Float, _ force: Float) {
    guard t > 0 && t < 15 else { return }
    let up = V(0, 1, 0)
    let ground = V(origin.x, 0.035, origin.z)
    for i in 0..<8 {
      let k = Float(i)
      let a = 1.42 * sin(k * 2.32)
      let ray = direction * cos(a) + cross(up, direction) * sin(a)
      let u = t / (10 + 5 * abs(sin(k * 3.93)))
      guard u < 1 else { continue }
      let flight = arc(u, 0, 1) * force
      let rise = flight * (0.12 + 0.19 * abs(cos(k * 4.2)))
      let p = ground + ray * (0.16 + u * force * (0.73 + 0.25 * sin(k))) + up * rise
      let spin = k + u * (8 + 3 * cos(k))
      let blade = (ray * cos(spin) + up * sin(spin)) * (0.087 * flight)
      let w = cross(ray, up) * (0.027 * flight)
      let fold = (up * cos(spin) - ray * sin(spin)) * (0.023 * flight)
      let shade = C(0.21, 0.24, 0.029, 1)
      let light = C(0.78 + 0.18 * cos(spin), 0.83, 0.17, 1)
      quad(p - blade, p + w, p + blade, p + fold, shade, light)
      quad(p - blade, p + fold, p + blade, p - w, light, shade)
    }
  }

  // Ink reads depth without writing it. Emit only the visible faces of
  // each pointed solid so the back side can't paint over its lit facets.
  private mutating func scuffleShard(
    _ p: V, _ span: V, _ width: Float, _ view: V, _ dark: C, _ light: C
  ) {
    guard width > 0.001, length_squared(span) > 1e-6 else { return }
    let size = length(span)
    let axis = span / size
    let across = normalize(cross(axis, abs(axis.y) < 0.96 ? V(0, 1, 0) : V(1, 0, 0)))
    let top = cross(axis, across)
    var a = across
    for b in [top, -across, -top, across] {
      let normal = (a + b) * 0.707107
      let sun = max(0, dot(normal, V(0.38, 0.81, -0.45)))
      let face = dark + (light - dark) * (0.2 + 0.8 * sun)
      for sign: Float in [-1, 1] {
        let end = span * sign
        let n = normal + axis * (0.707107 * width * sign / size)
        if dot(n, view) > 0 {
          vertices.append(Vertex(position: p + a * width, color: face))
          vertices.append(Vertex(position: p + b * width, color: face))
          vertices.append(Vertex(position: p + end, color: sign > 0 ? light : dark))
        }
      }
      a = b
    }
  }
}
