import simd

// The shell meets the chest seven display ticks after the HP write. Before
// that edge the outer stones can spin up indefinitely without crossing guard.
private let rollHit: Float = 7
private let rollRadius: Float = 0.58
private let rollReach: Float = 2.6 - 0.43 - rollRadius

private func rollArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// Local x is the fighter's left, y is distance down the lane. Sample from
// either clock so thrown turf can stay where a plate actually struck it.
private struct Rollout {
  let pose: Pose
  let lane: V2
  let height, angle, bank, shell, grip: Float

  init(_ age: Float, _ hit: Float, _ side: Float, missed: Bool = false) {
    let clock = MoveTimeline(age: age, hit: hit)
    let ready = 1 - smooth(age, 208, 245)
    let coil = clock.envelope(.announce, 3, 23, 26, 44) * (1 - smooth(hit, 0, 4))
    let wrap = smooth(age, 23, 45) * (1 - smooth(age, 241, 262))
    let run = smooth(age, 38, 96) * ready
    let wind = (age - 92) * 0.077
    let carve = rollArc(age, 35, 108) + 0.42 * run * sin(wind)
    let tuck = wrap + (1 - wrap) * smooth(hit, 0, 2.5)
    let u = min(1, max(0, hit / rollHit))
    // Keep speed through the last frame, then give the stone two ticks
    // to bite before it kicks back off the defender.
    let drive = u * u * (2 - u)
    let crush = missed ? 0 : clock.envelope(.hit, rollHit, 9, 9, 13)
    let back = min(1, max(0, (hit - 9) / 18))
    let leap = rollArc(hit, 9, 27)
    let catchFoot = clock.envelope(.hit, 24, 27, 28, 36)
    let roll = tuck * (1 - smooth(hit, 19, 27))
    let waiting = (0.73 + 0.086 * sin(wind * 1.74)) * run - 0.15 * coil
    let rush = waiting + (rollReach - waiting) * drive
    // Carry horizontal velocity through touchdown. The last quarter tile
    // goes into the dirt under the heels as the knees take the weight.
    let slide = 0.34 * back * (1 - smooth(hit, 26, 34))
    let reach = rush * (1 - back) + 0.077 * crush + slide - 0.048 * catchFoot
    let bend = carve * (1 - drive)
    lane = V2(side * (0.18 * leap - 0.39 * bend), reach)

    // Drop onto one shoulder. The body makes a full turn, then the outer
    // crust keeps grinding while the rider faces back down the lane.
    let turn = smooth(age, 31, 92) * ready
    let rollIn = 2 * Float.pi * turn + 0.12 * run * cos(wind * 1.74)
    let spin = rollIn + (rush - waiting) / rollRadius
    let unwind = smooth(hit, 9, 25)
    let tilt = (spin + 0.23 * crush) * (1 - unwind) + 0.046 * catchFoot - 0.054 * coil
    let grind = max(0, age - 66) * smooth(age, 66, 92)
    angle = spin + 0.14 * (grind + max(0, hit) * wrap)
    bank = -side * (0.29 * bend + 0.12 * coil)
    shell = tuck
    let hop = 0.17 * rollArc(age, 24, 49) + 0.078 * rollArc(age, 49, 65)
    let air = hop * (1 - drive) + 0.54 * leap
    grip = smooth(tuck, 0.42, 1) * (1 - smooth(air, 0, 0.15)) * (1 - smooth(hit, 7, 10))
    height = rollRadius + air + 0.012 * grip * (1 - cos(10 * angle))

    // Metal pitches about the sole before yaw. VoltorbRig undoes that
    // pitch and rolls around the shell center itself. Share the offset
    // between those pivots and tuck more tightly through inversion so
    // both the skinned shell and a sole-pivoted body stay inside the rock.
    var p = Pose(position: lane, yaw: side * (0.21 * coil - 0.25 * bend + 0.36 * leap))
    let inverted = 0.5 * (1 - cos(tilt))
    let tuckScale = (missed ? 0.46 : 0.54) + 0.12 * smooth(inverted, 0, 0.58) - 0.083 * leap
    p.scale = 1 - tuckScale * roll
    p.tilt = tilt
    p.action.x = 0.21 * coil + 0.09 * roll + 0.11 * crush + 0.22 * catchFoot
    p.action.y = 0.31 * leap
    p.action.z = bank * 0.27 - side * 0.056 * catchFoot
    p.flash = missed ? 0 : 0.16 * crush + 0.09 * rollArc(age, 31, 52) * (1 - drive)
    let pivot = 0.61 * p.scale
    let orbit = pivot * (0.58 + 0.26 * leap)
    let pitch = sin(tilt)
    p.position -= V2(sin(p.yaw), cos(p.yaw)) * (orbit * pitch * roll)
    // Give long bodies clearance on the quarter turns. Donphan's trunk
    // reaches 1.505 tiles ahead of the bind origin before compression.
    let clearance = 0.112 * pitch * pitch + (missed ? 0.15 : 0)
    p.lift = air + roll * max(0, height - air - pivot + 1.76 * pivot * inverted + clearance)
    p.lift += 0.061 * coil + 0.106 * rollArc(hit, 19, 26) + 0.081 * catchFoot
    pose = p
  }
}

extension BattleBeat {
  func poseRicochet(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard move.rawValue == "rollout" else { return false }
    let h = missed ? -1 : impact
    let motion: Pose
    if casting {
      // On a dodge BattleInk skips contact moves and apply() blends the
      // pitch back from frame 97. Complete the tumble before that blend.
      let age = missed ? min(performanceAge, 65) : performanceAge
      let time = missed ? min(37, max(0, (performanceAge - 65) * 1.23)) : h
      motion = Rollout(age, time, side, missed: missed).pose
    } else {
      guard h >= rollHit else { return true }
      motion = rolledBack(h - rollHit)
      if knockout {
        p.flash += smooth(h, 32, 61)
        p.lift += 0.57 * smooth(h, 33, 78)
        p.scale *= 1 - smooth(h, 50, 78)
      }
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.lift += motion.lift
    p.scale *= motion.scale
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.action += motion.action
    p.flash += motion.flash
    return true
  }

  // Catch the leading edge low, lift off the heels, then skid one foot
  // farther than the other. A smaller second hop squares the stance.
  fileprivate func rolledBack(_ t: Float) -> Pose {
    let snap = smooth(t, 0, 2) * (1 - smooth(t, 3, 8))
    let rise = rollArc(t, 1, 13)
    let u = min(1, max(0, t / 14))
    let skid = u * (2 - u) - smooth(t, 16, 29)
    let catchFoot = smooth(t, 10, 14) * (1 - smooth(t, 15, 21))
    let hop = rollArc(t, 16, 28)
    let ripple = sin(1.56 * t) * snap
    var p = Pose(
      position: V2(-side * 0.14, -0.47) * skid, yaw: side * (0.35 * rise - 0.17 * catchFoot))
    p.tilt = -0.19 * snap - 0.24 * rise + 0.11 * catchFoot - 0.05 * hop
    p.lift = 0.37 * rise + 0.119 * snap + 0.085 * catchFoot + 0.11 * hop
    p.action.x = 0.24 * snap + 0.23 * catchFoot + 0.11 * rollArc(t, 25, 30)
    p.action.z = side * (0.19 * rise + 0.056 * ripple - 0.075 * catchFoot)
    p.flash = 0.38 * snap
    return p
  }
}

extension BattleInk {
  mutating func drawRicochet(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard beat.move.rawValue == "rollout" else { return false }
    let h = beat.impact
    guard !beat.missed, h < 37 else { return true }
    let t = h - rollHit
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let age = beat.performanceAge
    let sample = Rollout(age, h, beat.side)
    let body = sample.pose
    let base = root - axis * body.position.y - left * body.position.x - up * body.lift
    func track(_ step: Rollout) -> V {
      base + axis * step.lane.y + left * step.lane.x
    }
    // Undo the translation and local +Y socket that BattleInk rotated
    // with the target. Neither the light nor the loose rock follows it.
    let recoil = beat.rolledBack(t)
    let facing = axis * cos(recoil.yaw) + left * sin(recoil.yaw)
    let mark =
      target + axis * recoil.position.y + left * recoil.position.x
      + facing * (0.52 * sin(recoil.tilt)) - up * (recoil.lift + 0.52 * cos(recoil.tilt))
    let spot = base + axis * (rollReach + rollRadius) + up * rollRadius
    let foot = track(sample)
    let ochre = C(1, 0.42, 0.074, 1)
    let kick = smooth(t, 0, 12)
    let weight = smooth(h, 23, 27) * (1 - smooth(h, 28, 36))
    let crush = smooth(t, 0, 1) * (1 - smooth(t, 3, 15))
    let wave = spot + axis * (1.34 * kick) - up * (0.38 * kick)
    let skid = smooth(t, 9, 13) * (1 - smooth(t, 14, 22))
    let heel = mark - axis * recoil.position.y - left * recoil.position.x
    let force = sample.grip * (0.49 + 0.31 * smooth(h, 0, 7))
    if force + crush + weight + skid > 0 {
      bend(
        axis, C(foot + axis * 0.11, force + 0.51 * weight),
        C(wave, 0.89 * crush), C(heel, 0.62 * skid))
      illuminate(Impact(tint: ochre))
    }
    if t >= 0 && t < 27 {
      let drive = normalize(axis + up * 0.24 - left * (0.13 * beat.side))
      illuminate(Impact(source: C(spot, t + 1), impulse: C(drive, 1.13), tint: ochre))
    }

    if sample.shell > 0 && t < 2 {
      let contact = sample.shell * (1 - smooth(t, 0, 2))
      rollShadow(foot, 0.49, contact * (0.39 + 0.29 * sample.grip))
    }
    rollCuttings(beat, base, mark, axis, left, view)
    if sample.shell > 0 && t < 28 {
      // Freeze the wheel on the exact fracture frame, even when an early
      // HP write caught the rider loading up behind its mark.
      let wheel = t > 0 ? Rollout(age, rollHit, beat.side) : sample
      let center = track(wheel) + up * wheel.height
      rollStones(wheel, center, axis, left, view, t)
    }
    if t >= 0 && t < 13 { rollSplit(spot, axis, left, t) }
    return true
  }

  private mutating func rollShadow(_ point: V, _ size: Float, _ strength: Float) {
    guard strength > 0.002 else { return }
    let p = V(point.x, 0.021, point.z)
    let dark = C(0.078, 0.041, 0.046, strength)
    var last = p + V(size, 0, 0)
    for i in 1...10 {
      let a = Float(i) * .pi / 5
      let next = p + V(cos(a), 0, sin(a)) * size
      quad(p, p, last, next, dark, .zero)
      last = next
    }
  }

  private struct RollStone {
    let center: V
    let rim, crown: [V]
    let sole, peak: V
    let grain, hot: Float
  }

  // A row of interlocking keystones between two offset shoulders. Leave
  // both poles open so the tumbling fighter shows through on the bank.
  private mutating func rollStones(
    _ wheel: Rollout, _ hub: V, _ axis: V, _ left: V, _ view: V, _ time: Float
  ) {
    let up = V(0, 1, 0)
    let forward = axis * cos(wheel.pose.yaw) + left * sin(wheel.pose.yaw)
    let axle = cross(up, forward)
    let normal = up * cos(wheel.bank) - axle * sin(wheel.bank)
    let edge = axle * cos(wheel.bank) + up * sin(wheel.bank)
    var stones = [RollStone]()
    stones.reserveCapacity(26)
    for i in 0..<26 {
      let k = Float(i)
      let row: Float = i < 10 ? 0 : i < 18 ? -1 : 1
      let angle = wheel.angle + (row == 0 ? k * .pi / 5 : (k - 9.5) * .pi / 4 + row * 0.14)
      let radial = normal * cos(angle) + forward * sin(angle)
      let tangent = forward * cos(angle) - normal * sin(angle)
      let latitude = row * 0.69 + 0.042 * cos(3.1 * k)
      let out = radial * cos(latitude) + edge * sin(latitude)
      let across = edge * cos(latitude) - radial * sin(latitude)
      let grain = sin(4.7 * k + 0.18)
      let join = smooth(wheel.shell, 0.12 + 0.10 * grain, 0.88 + 0.11 * grain)
      let loose = max(0, time - 1.15 * (1 - dot(out, axis)))
      let chip = 1 - (0.32 + 0.15 * grain) * smooth(loose, 0, 8)
      let size = join * chip * (1 - smooth(loose, 12 + 3 * grain, 22 + 2 * grain))
      guard size > 0.01 else { continue }

      // Pull the rocks up by their inner edges. On the break carry some
      // tangential speed into the throw, then lose most of it on the skip.
      var center = hub + out * (0.477 + 0.012 * grain)
      let ground = V(center.x, 0.03, center.z) + axle * (0.17 * row)
      center = ground + (center - ground) * join + up * (0.61 * join * (1 - join))
      let spin = normalize(across + tangent * (0.79 * grain))
      let spinRate: Float = 0.19 + 0.13 * cos(2.41 * k)
      let eject = row == 0 ? (i.isMultiple(of: 2) ? Float(1) : -1) : row
      let velocity = out * 0.045 + tangent * 0.042 + left * (0.023 * eject) + axis * 0.021
      let vy = 0.073 + 0.028 * grain + velocity.y * 0.52
      let fall = (vy + sqrt(max(0, vy * vy + 0.043 * (center.y - 0.14)))) / 0.0215
      let fly = min(fall, loose)
      let bounce = min(5, loose - fly)
      let move = fly * (1 - 0.019 * fly) + 0.33 * bounce * (1 - bounce * 0.10)
      let turn = simd_quatf(angle: move * spinRate + (1 - join) * 1.7, axis: spin)
      center.x += velocity.x * move
      center.z += velocity.z * move
      center.y += fly * (vy - 0.01075 * fly)
      let x = turn.act(tangent) * ((row == 0 ? 0.181 : 0.169) * size)
      let y = turn.act(across) * ((row == 0 ? 0.237 : 0.201) * size)
      let z = turn.act(out) * (0.09 * size)
      let tip = z * (1.23 + 0.12 * grain) + x * (0.22 * grain)
      let base = -z * 1.48
      var rim = [V]()
      var crown = [V]()
      rim.reserveCapacity(6)
      crown.reserveCapacity(6)
      var low = min(tip.y, base.y)
      for j in 0..<6 {
        let fault = sin(3.34 * k + Float(j) * 2.41)
        let a = Float(j) * .pi / 3 + 0.12 * grain + 0.13 * fault
        let lip = (x * cos(a) + y * sin(a)) * (1 + 0.09 * fault)
        let top = lip * (0.78 + 0.13 * sin(k + Float(j))) + z * (0.77 + 0.14 * fault)
        rim.append(lip)
        crown.append(top)
        low = min(low, lip.y, top.y)
      }
      // Support the actual lowest rotated corner, including during the
      // short second flight. A resting chip shrinks down into its shadow.
      let floor = 0.019 - low
      center.y += (floor - 0.14) * smooth(fly, fall - 2, fall)
      center.y = max(floor, center.y) + 0.068 * rollArc(bounce, 0, 5)
      let shade = size * (1 - smooth(center.y, 0.10, 0.40))
      rollShadow(center, 0.245 * size, 0.51 * shade)
      let glint = smooth(dot(out, axis), 0.18, 0.97)
      let heat = (0.30 + 0.38 * glint + 0.32 * smooth(time, -3, 0)) * (1 - smooth(time, 3, 14))
      stones.append(
        RollStone(
          center: center, rim: rim, crown: crown, sole: base, peak: tip,
          grain: grain, hot: heat))
    }
    // Ink tests the meadow depth without writing its own. Paint only the
    // outward faces and put the near shoulder over the far one.
    stones.sort { dot($0.center - $1.center, view) < 0 }
    for stone in stones { rollFacets(stone, view) }
    // Trace the quartz running through opposite shoulder stones. The
    // tails flare out from the turning surface, tapering into the grass.
    let power = smooth(wheel.shell, 0.58, 1) * (1 - smooth(time, 0, 3))
    guard power > 0 else { return }
    for sign: Float in [-1, 1] {
      for phase: Float in [0, .pi] {
        var prior: (V, V, V)?
        for j in 0...14 {
          let f = Float(j) / 14
          let a = wheel.angle + phase + sign * 0.14 + .pi / 8 - (1 - f) * 2.49
          let ray = normal * cos(a) + forward * sin(a)
          let lat = sign * (0.91 - 0.22 * f)
          let out = ray * cos(lat) + edge * sin(lat)
          let across = edge * cos(lat) - ray * sin(lat)
          let size = 0.58 + 0.132 * (1 - f) * (1 - f)
          let pos = hub + out * size
          let face = smooth(dot(view, out), -0.04, 0.17) * smooth(pos.y, 0.068, 0.19)
          let w = power * face * f * (1 - f) * (0.05 + 0.145 * f)
          let ridge = pos + out * (0.53 * w)
          if let (lo, mid, hi) = prior {
            let amber = C(1, 0.39, 0.033, power * 0.73)
            let lit = C(1, 0.93, 0.57, power * 0.94)
            quad(lo, pos - across * w, ridge, mid, amber, lit)
            quad(mid, ridge, pos + across * w, hi, lit, amber)
          }
          prior = (pos - across * w, ridge, pos + across * w)
        }
      }
    }
  }

  private mutating func rollFacets(_ stone: RollStone, _ view: V) {
    let sun = V(-0.57, 0.77, 0.29)
    let p = stone.center
    let mineral = V(0.44, 0.37, 0.27) + V(0.061, 0.012, -0.074) * stone.grain
    let coal = V(0.12, 0.096, 0.128)
    let ember = V(0.87, 0.42, 0.034) * stone.hot
    let vein = C(V(0.44, 0.26, 0.12) + V(0.56, 0.60, 0.31) * stone.hot, 1)
    for j in 0..<6 {
      let next = (j + 1) % 6
      let a = stone.rim[j]
      let b = stone.rim[next]
      let c = stone.crown[next]
      let d = stone.crown[j]
      let inner = normalize(cross(a - b, stone.sole - b))
      if dot(inner, view) > 0 {
        let lit = max(0, dot(sun, inner))
        let color = coal + mineral * (0.48 * lit)
        quad(p + b, p + a, p + stone.sole, p + stone.sole, C(color + ember * 0.57, 1), C(coal, 1))
      }
      let bevel = normalize(cross(b - a, d - a))
      if dot(bevel, view) > 0 {
        let wall = coal + mineral * (0.16 + 0.71 * max(0, dot(bevel, sun)))
        quad(p + a, p + b, p + c, p + d, C(coal + ember, 1), C(wall, 1))
        let start = p + a + (d - a) * (0.42 + 0.13 * stone.grain)
        let end = p + b + (c - b) * 0.59
        quad(start, end, end + (c - b) * 0.09, start + (d - a) * 0.15, vein, vein)
      }
      let n = normalize(cross(c - d, stone.peak - d))
      if dot(n, view) > 0 {
        let light = max(0, dot(n, sun))
        let edge = powf(1 - min(1, dot(n, view)), 4)
        let face = coal + mineral * (0.38 + light) + V(0.17, 0.16, 0.12) * edge
        quad(p + d, p + c, p + stone.peak, p + stone.peak, C(face * 0.90, 1), C(face, 1))
      }
    }
  }

  // Each bite tears out a dark wedge and peels the green lip back over
  // it. Cross the frozen announcement edge when looking up older prints.
  private mutating func rollCuttings(
    _ beat: BattleBeat, _ base: V, _ mark: V, _ axis: V, _ left: V, _ view: V
  ) {
    let age = beat.performanceAge
    let h = beat.impact
    let now = age + max(0, h)
    let last = Int(floor(now / 3))
    for i in (last - 7)...last {
      let stamp = Float(i * 3)
      guard stamp > 22, stamp <= age + rollHit else { continue }
      let past = Rollout(min(stamp, age), stamp - age, beat.side)
      let force = past.grip * (0.71 + 0.29 * smooth(stamp - age, 0, rollHit))
      guard force > 0.05 else { continue }
      let foot = base + left * past.lane.x + axis * past.lane.y
      let forward = axis * cos(past.pose.yaw) + left * sin(past.pose.yaw)
      let limit = stamp <= age ? min(15, 262 - stamp) : 18
      rollDivot(foot, forward, view, now - stamp, force, Float(i), limit)
    }
    if h > 19 {
      let skid = beat.rolledBack(12)
      let heel = mark - axis * skid.position.y - left * skid.position.x
      rollDivot(heel, axis, view, h - 19, 0.83, 4, 17)
    }
    if h > 27 {
      let land = Rollout(age, 27, beat.side).lane
      let heel = base + axis * land.y + left * land.x
      rollDivot(heel, -axis, view, h - 27, 0.62, 9, 10)
    }
  }

  private mutating func rollDivot(
    _ foot: V, _ forward: V, _ view: V, _ t: Float, _ force: Float, _ seed: Float, _ limit: Float
  ) {
    guard t < limit else { return }
    let up = V(0, 1, 0)
    let side = cross(up, forward)
    let duration = min(limit, 9 + 11 * force)
    let envelope = smooth(t, 0, 2) * (1 - smooth(t, duration * 0.32, duration))
    // The stage stretches the lane behind a rushing body. Once kicked
    // out, the clods should fall near the print that released them.
    let first = vertices.count
    let dark = C(ground.shade, envelope * 0.84)
    let loam = C(ground.clay, envelope * 0.91)
    for sign: Float in [-1, 1] {
      let lane = side * sign
      let root = foot + up * 0.018 + lane * (0.07 * force)
      let tip = root + lane * (0.23 * force) - forward * (0.16 * force)
      let fold = tip + up * (0.085 * envelope * force)
      if envelope > 0 {
        let front = root + forward * (0.138 * force)
        let back = root - forward * (0.19 * force)
        quad(front, back, tip, tip, dark, loam)
        quad(front, fold, tip + lane * (0.09 * force), front, loam, dark)
      }
      for j in 0..<3 {
        let k = 7 * seed + Float(j) * 2.4 + sign
        let span = min(duration - 1.4, (10 + 4 * sin(k)) * force + 3)
        let u = (t - Float(j) * 0.65) / span
        guard u > 0 && u < 1 else { continue }
        let arc = 4 * u * (1 - u)
        let throwDir = lane * (0.25 + 0.14 * cos(k)) - forward * (0.29 + 0.18 * sin(k * 2.3))
        let radius = (0.034 + 0.034 * force) * arc
        let rise = max(1.62 * radius, arc * force * (0.33 + 0.23 * sin(k)))
        let pos = root + throwDir * (force * u) + up * rise
        let angle = 9.2 * u + k
        let x = (up * cos(angle) + forward * sin(angle)) * radius
        let y = (forward * cos(angle) - up * sin(angle)) * radius
        let z = lane * (0.61 * radius)
        if j == 1 && ground.sod {
          // A bent blade with a raised spine catches light as it tumbles.
          let a = pos - x * 1.28
          let b = pos + x * 1.45 + y * 0.64
          let m = pos + y * 0.24
          let leaf = C(0.19, 0.38, 0.041, 1)
          let light = C(0.82, 0.89, 0.21, 1)
          quad(a, pos - z * 0.44, b, m, leaf, light)
          quad(a, m, b, pos + z * 0.44, light, leaf)
        } else {
          let light = ground.sod ? C(0.94, 0.64, 0.26, 1) : C(ground.rim, 1)
          let shade = C(ground.clay * 0.59, 1)
          // Show the near face of each opposed pair on a tumbling clod.
          for a: Float in [-1, 1] {
            for b: Float in [-1, 1] {
              let normal = x * a + y * (b / 0.68) + z / (0.61 * 0.61)
              let face: Float = dot(normal, view) > 0 ? 1 : -1
              let top = normal.y * face > 0 ? light : loam
              vertices.append(Vertex(position: pos + x * (a * face), color: shade))
              vertices.append(Vertex(position: pos + y * (b * 0.68 * face), color: shade))
              vertices.append(Vertex(position: pos + z * face, color: top))
            }
          }
        }
      }
    }
    anchorPlates(from: first, at: foot)
  }

  // Split the seam at the nose into two curling fans. The raised spine
  // travels faster than the trailing edges and continues past the check.
  private mutating func rollSplit(_ spot: V, _ axis: V, _ left: V, _ t: Float) {
    let up = V(0, 1, 0)
    for i in 0..<13 {
      let k = Float(i)
      let u = (t + 0.75) / (9.8 + 2.6 * cos(3.32 * k))
      guard u < 1 else { continue }
      let theta = k * (2 * .pi / 13)
      let ray = left * cos(theta) + up * sin(theta)
      let rim = left * sin(theta) - up * cos(theta)
      let radius = min(0.91 + 0.28 * sin(k * 3.7), 0.49 / max(0.1, -ray.y))
      let sweep = u * (2 - u)
      let alpha = 1 - smooth(u, 0.28, 1)
      let hot = C(1, 0.98, 0.76, alpha)
      let gold = C(1, 0.55, 0.064, alpha)
      let rust = C(0.84, 0.183, 0.028, alpha)
      var prior: (V, V, V)?
      for j in 0...6 {
        let f = Float(j) / 6
        let stretch = 0.17 + 0.83 * sweep
        let a = stretch * (u * u + f * (1 - u * u))
        let bow = (0.55 + 0.28 * cos(4 * k)) * a * a - 0.22 * a
        let p = spot + ray * (radius * a) + axis * bow
        let w = 0.083 * sin(f * .pi) * alpha
        let fold = p - axis * (w * 0.78)
        if let (lo, mid, hi) = prior {
          quad(lo, p - rim * w, fold, mid, rust, gold)
          quad(mid, fold, p + rim * w, hi, hot, gold)
        }
        prior = (p - rim * w, fold, p + rim * w)
      }
    }
  }
}
