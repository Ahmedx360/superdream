import simd

// The announcement stops on the HP write. Keep the loaded pose at h = 0,
// then spend the first few display ticks closing the last gap. Both the
// actors and the ink sample this same motion, including after a skipped frame.
private struct FacadeMotion {
  let mask: Bool
  let side, age, h, contact: Float
  var time: Float { h - contact }
  var catchTime: Float { mask ? 11 : 14 }
  var landing: Float { mask ? 21 : 17 }

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "facade": mask = true
    case "headbutt": mask = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    h = beat.missed ? -1 : beat.impact
    contact = mask ? 7 : 6
  }

  // Three progressively harder squeezes, a shoulder feint on each release.
  // Keep the last foot down until the player actually gets a result.
  func squeeze(_ a: Float) -> Float {
    let c = MoveTimeline(age: a, hit: -1)
    return 0.68 * c.envelope(.announce, 6, 32, 37, 55)
      + 0.84 * c.envelope(.announce, 70, 93, 98, 113)
      + c.envelope(.announce, 130, 154, 159, 182)
  }

  func shoulder(_ a: Float, _ t: Float) -> Pose {
    let drive = smooth(t, -contact, 0)
    let wait = (1 - drive) * (1 - smooth(a, 211, 263))
    let pulse = squeeze(a) * wait
    let left = smooth(a, 37, 70)
    let right = smooth(a, 98, 130)
    let set = smooth(a, 159, 196)
    let step = (facadeArc(a, 37, 70) + facadeArc(a, 98, 130)) * wait
    let rock = (left - 1.76 * right + 1.55 * set) * wait
    let coil = smooth(a, 174, 200) * wait
    let sweep = smooth(t, -6, -1)
    let check = drive * (1 - smooth(t, 5, landing))
    let crush = smooth(t, 0, 3) * (1 - smooth(t, 4, 10))
    let kick = facadeArc(t, 5, landing)
    let land = smooth(t, 18, landing) * (1 - smooth(t, 22, 29))
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.19 * left + 0.21 * right - 0.08 * set) * wait - 0.075 * pulse
    p.position.y += 1.13 * check + 0.12 * crush - 0.075 * land
    p.position.x =
      side * (0.22 * rock + 0.046 * step - 0.16 * facadeArc(t, -7, 0) - 0.04 * check - 0.21 * kick)
    p.yaw =
      side * (0.64 * rock + 0.18 * pulse + 0.19 * coil - 1.08 * sweep * (1 - smooth(t, 5, landing)))
    p.yaw += side * (-0.21 * crush + 0.36 * kick)
    p.tilt = 0.12 * pulse - 0.032 * set * wait + 0.13 * check - 0.16 * kick + 0.075 * land
    p.action.x = 0.24 * pulse + (0.12 * set * wait + 0.062 * coil)
    p.action.x += 0.055 * check + 0.16 * crush + 0.19 * land
    p.action.y = 0.55 * step + 0.77 * check
    p.action.z = side * (0.088 * rock - 0.09 * check - 0.04 * crush + 0.11 * kick)
    p.flash = 0.29 * pulse + 0.11 * crush
    p.lift = support(p) + 0.107 * step + 0.085 * facadeArc(t, -contact, 0) + 0.225 * kick
    return p
  }

  // Two low strides off the haunches. The last plant at age 200
  // releases on the hit clock, with two ticks of follow-through.
  func charge(_ t: Float) -> Float {
    let u = min(1, max(0, 1 + t / contact))
    return u * (0.48 + 0.52 * u)
  }

  func ram(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let launch = charge(t)
    let wait = (1 - launch) * (1 - smooth(age, 211, 263))
    let bow = cue.envelope(.announce, 8, 66, 76, 121) * wait
    let rear = smooth(age, 76, 137) * wait
    let brace = smooth(age, 128, 166) * wait
    let first = facadeArc(age, 160, 183) * wait
    let second = facadeArc(age, 183, 200) * wait
    let run = min(1, max(0, (age - 160) / 40))
    let stride = run * run * wait
    let load = brace - 0.72 * first - 0.86 * second
    let push = facadeArc(t, -contact, 0)
    let butt = launch * (1 - smooth(t, 3, landing))
    let jam = cue.envelope(.hit, 0, 2, 3, 7)
    let recoil = facadeArc(t, 3, landing)
    let plant = cue.envelope(.hit, 14, landing, 18, 24)
    let nod = cue.envelope(.hit, 20, 23, 24, 30)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = 0.071 * bow - 0.31 * rear + 0.39 * stride
    p.position.y += 0.64 * butt + 0.105 * jam - 0.18 * recoil - 0.09 * plant
    p.yaw = side * (0.13 * bow - 0.09 * rear + 0.09 * brace + 0.105 * recoil - 0.073 * nod)
    p.tilt = 0.245 * bow - 0.145 * rear + 0.23 * brace + 0.08 * stride
    p.tilt += 0.29 * butt - 0.045 * jam - 0.27 * recoil + 0.16 * plant - 0.061 * nod
    p.action.x = 0.18 * bow + 0.07 * rear + 0.16 * load
    p.action.x += 0.245 * jam + 0.22 * plant + 0.06 * nod
    p.action.y = 0.16 * first + 0.24 * second + 0.29 * push
    p.action.z = side * (0.043 * bow - 0.046 * rear + 0.046 * brace + 0.071 * recoil)
    p.action.z += side * (0.085 * first - 0.072 * second)
    p.lift = support(p) + 0.046 * first + 0.035 * second + 0.039 * push + 0.15 * recoil
    return p
  }

  func attacker(_ t: Float) -> Pose { mask ? shoulder(age, t) : ram(t) }

  func defender(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let pinch = cue.envelope(.hit, 0, 2, 3, 8)
    let drop = catchTime
    let u = min(1, max(0, t / drop))
    let slide = u * (2 - u) - smooth(t, drop + 3, 27)
    let toss = facadeArc(t, 0, drop)
    let catchFoot = cue.envelope(.hit, drop - 3, drop, drop + 1, drop + 7)
    let hop = facadeArc(t, drop + 3, 27)
    var p = Pose(position: .zero, yaw: 0)
    if mask {
      // The near shoulder takes the blow. Turn across the skid, then
      // unwind over the opposite foot on the little correcting hop.
      let turn = cue.envelope(.hit, 0, 7, 10, 21)
      p.position = V2(side * (0.33 * slide + 0.094 * toss), -0.47 * slide)
      p.yaw = side * (0.72 * turn - 0.19 * hop)
      p.tilt = 0.08 * pinch - 0.26 * toss + 0.11 * catchFoot
      p.action.z = side * (-0.27 * toss + 0.115 * catchFoot)
      p.lift = 0.215 * toss
    } else {
      // A straight knock up, with a much smaller delayed head shake.
      let rattle = sin((t - 4) * 0.88) * cue.envelope(.hit, 3, 6, 10, 21)
      p.position.y = -0.59 * slide
      p.yaw = side * (0.11 * rattle - 0.12 * toss)
      p.tilt = -0.36 * toss - 0.09 * pinch + 0.17 * catchFoot - 0.07 * hop
      p.action.z = side * (0.058 * rattle + 0.054 * toss)
      p.lift = 0.36 * toss
    }
    p.action.x = 0.205 * pinch + 0.24 * catchFoot + 0.092 * facadeArc(t, 25, 30)
    // Field also wags rear geometry about Y. Allow the swept radius of
    // Sceptile's rear toes (.35, 0, -.67) as the hind leg catches the skid.
    let heel = 0.77 * hypotf(min(0, sin(p.tilt)), sin(p.action.z))
    p.lift = max(p.lift, support(p), heel * (1 + 0.31 * p.action.x)) + 0.116 * hop
    p.flash = 0.39 * pinch
    return p
  }

  // Field widens the footprint before bank and pitch. Pivot on the low
  // edge of the stance (Linoone's front pads end at z = .706).
  private func support(_ p: Pose) -> Float {
    let forward = sin(p.tilt)
    let lean = abs(sin(p.action.z)) * cos(p.tilt)
    let front = max(0.71 * forward + 0.19 * lean, 0.46 * forward + 0.74 * lean)
    return max(front, -0.59 * forward + 0.31 * lean) * (1 + 0.31 * p.action.x)
  }
}

private func facadeArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseFacade(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let m = FacadeMotion(self) else { return false }
    // BattleBeat.apply owns the dodge and eases the caster home. Throw
    // the windup past the vacated mark during the pass in BattleInk.update.
    let swing = missed ? -m.contact * (1 - smooth(age, 70, 96)) : m.time
    let pose = casting ? m.attacker(swing) : m.defender(m.time)
    p.position += V2(forward.y, -forward.x) * pose.position.x + forward * pose.position.y
    p.lift += pose.lift
    p.tilt += pose.tilt
    p.yaw += pose.yaw
    p.action += pose.action
    p.flash += pose.flash
    if !casting && knockout && !missed {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  mutating func drawFacade(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = FacadeMotion(beat) else { return false }
    guard !beat.missed, m.h < 37 else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * m.side
    let t = m.time
    let base = root - offset(m.attacker(t), axis)
    // Undo BattleInk.world(victim, [0,.52,0]). This socket takes tilt
    // and yaw but no skin or bank. Reconstruct the fixed mark, even on KO.
    let victim = m.defender(t)
    let yaw: Float = (beat.side > 0 ? -0.927 : 2.215) + victim.yaw
    let facing = V(sin(yaw), 0, cos(yaw))
    let spine = facing * sin(victim.tilt) + up * cos(victim.tilt)
    let faint: Float = beat.knockout ? 0.57 * smooth(m.h, 33, 78) : 0
    let mark = target - offset(victim, -axis) - spine * 0.52 - up * faint
    let hit = mark - axis * 0.68 + up * (m.mask ? 0.79 : 0.64)
    let lane = m.mask ? normalize(axis + near * 0.70) : axis
    let tint = m.mask ? C(1, 0.145, 0.078, 1) : C(1, 0.56, 0.086, 1)

    if t < 0 {
      let cue = MoveTimeline(age: m.age, hit: m.h)
      let load = m.mask ? m.squeeze(m.age) : cue.envelope(.announce, 8, 66, 76, 121)
      let brace = m.mask ? 0 : cue.envelope(.announce, 128, 160, 165, 183)
      let press = (0.43 * load + 0.32 * brace) * (1 - smooth(m.h, 0, 4))
      let leap = facadeArc(t, -m.contact, 0)
      let toes = root + axis * 0.53
      illuminate(Impact(tint: tint))
      bend(axis, C(toes, press), C(root + axis * 0.94, 0.55 * leap))
    } else {
      let landing = m.landing
      let catchTime = m.catchTime
      let plant = base + offset(m.attacker(landing), axis)
      let skid = mark + offset(m.defender(catchTime), -axis)
      let impulse = normalize(lane + up * (m.mask ? 0.13 : 0.42))
      let power: Float = m.mask ? 1.04 : 1.17
      illuminate(Impact(source: C(hit, t + 1), impulse: C(impulse, power), tint: tint))
      let advance = smooth(t, 0, 15)
      let wave = hit + lane * (1.54 * advance) - up * (0.58 * advance)
      let slide = smooth(t, catchTime, catchTime + 10)
      bend(
        lane, C(wave, 0.87 * (1 - advance)),
        C(skid + lane * (0.72 * slide), 0.61 * facadeArc(t, catchTime, catchTime + 10)),
        C(plant, 0.44 * facadeArc(t, landing, landing + 8)))
      cutTurf(skid, lane, view, t - catchTime, 1)
      cutTurf(plant, -axis, view, t - landing, 0.76)
    }
    if m.h > 0 && m.h < 9 {
      let foot = base + offset(m.attacker(-m.contact), axis)
      cutTurf(foot, -axis, view, m.h, m.mask ? 0.92 : 1.14)
    }
    if m.mask {
      masquerade(m, base, root, hit, axis, near, view)
    } else {
      brow(m, base, hit, axis, near, view)
    }
    return true
  }

  private func offset(_ p: Pose, _ axis: V) -> V {
    let up = V(0, 1, 0)
    return axis * p.position.y + cross(up, axis) * p.position.x + up * p.lift
  }

  // Ink reads scene depth without writing it. Keep just the outward
  // triangles and catch a crisp highlight from the same sun as Field.
  private mutating func facet(
    _ a: V, _ b: V, _ c: V, _ outside: V, _ view: V, _ dye: C
  ) {
    var n = cross(b - a, c - a)
    if dot(n, outside) < 0 { n = -n }
    guard dot(n, view) > 0, length_squared(n) > 1e-15 else { return }
    n = normalize(n)
    let sun = normalize(V(9, 19, -10))
    let light = 0.66 + 0.34 * max(0, dot(n, sun))
    let glint = powf(max(0, dot(2 * dot(n, sun) * n - sun, view)), 13)
    let rgb = V(dye.x, dye.y, dye.z) * light + V(0.55, 0.48, 0.34) * glint
    let color = C(rgb, dye.w)
    vertices.append(Vertex(position: a, color: color))
    vertices.append(Vertex(position: b, color: color))
    vertices.append(Vertex(position: c, color: color))
  }

  // A long tail with a rounded cap for sweat, a folded edge for grass.
  private mutating func spindle(
    _ p: V, _ long: V, _ width: V, _ depth: V, _ view: V, _ dark: C, _ light: C,
    drop: Bool = false
  ) {
    let count = drop ? 8 : 4
    var a = width
    for i in 1...count {
      let angle = Float(i % count) * (2 * .pi / Float(count))
      let b = width * cos(angle) + depth * sin(angle)
      let out = a + b
      facet(p + a, p + b, p - long, out, view, dark)
      if drop {
        let cap = p + long * 0.31
        let l = cap + a * 0.70, r = cap + b * 0.70
        facet(p + a, p + b, r, out, view, light)
        facet(r, l, p + a, out, view, light)
        facet(l, r, p + long * 0.43, long, view, C(1, 1, 1, 1))
      } else {
        facet(p + b, p + a, p + long, out, view, light)
      }
      a = b
    }
  }

  private mutating func cutTurf(_ foot: V, _ dir: V, _ view: V, _ t: Float, _ power: Float) {
    guard t > 0, t < 9 else { return }
    let up = V(0, 1, 0)
    let soil = V(foot.x, 0.032, foot.z)
    for i in 0..<9 {
      let k = Float(i)
      let u = t / (6 + 3 * abs(sin(3.71 * k)))
      guard u < 1 else { continue }
      let a = 1.28 * sin(2.4 * k)
      let ray = dir * cos(a) + cross(up, dir) * sin(a)
      let size = power * facadeArc(u, 0, 1)
      let p = soil + ray * (0.16 + power * u * (0.53 + 0.24 * cos(k)))
      let rise = 0.14 + 0.16 * abs(sin(k * 4.5))
      let spin = k + u * (6 + 4 * cos(k))
      let stalk = (ray * cos(spin) + up * sin(spin)) * size
      let fold = (up * cos(spin) - ray * sin(spin)) * size
      let clod = i % 3 == 0
      spindle(
        p + up * (size * rise), stalk * (clod ? 0.045 : 0.105),
        cross(ray, up) * (0.03 * size), fold * (clod ? 0.037 : 0.013), view,
        clod ? C(0.23, 0.074, 0.026, 1) : C(0.12, 0.34, 0.031, 1),
        clod ? C(0.63, 0.32, 0.09, 1) : C(0.79, 0.96, 0.19, 1))
    }
  }
}

extension BattleInk {
  private mutating func masquerade(
    _ m: FacadeMotion, _ base: V, _ root: V, _ hit: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = m.time
    guard t < 24 else { return }
    let up = V(0, 1, 0)
    // Sweat leaves the cheeks at the release of each squeeze. Keep flying
    // on display time if the HP write interrupts one of the three phrases.
    for i in 0..<3 {
      let release = 37 + Float(i) * 61
      guard m.age >= release else { continue }
      let dt = m.age - release + max(0, m.h)
      guard dt < 23 else { continue }
      let source = base + offset(m.shoulder(release, -m.contact), axis)
      for j in 0..<6 {
        let k = Float(j)
        let sign: Float = j % 2 == 0 ? 1 : -1
        let u = dt / (16 + 3 * Float(j / 2))
        guard u > 0 && u < 1 else { continue }
        let radial = near * sign + axis * (0.53 * cos(k * 2.2))
        let speed = radial * (0.49 + 0.13 * Float(i)) - axis * (0.37 + 0.1 * k)
        let start = source + up * 0.81 + radial * 0.32
        let height = 0.41 + 0.06 * k
        let p = start + speed * u + up * (height * facadeArc(u, 0, 1) - 0.70 * u)
        let dir = normalize(speed + up * (4 * height * (1 - 2 * u) - 0.70))
        let wide = normalize(cross(dir, axis))
        let size = smooth(u, 0, 0.13) * (1 - smooth(u, 0.69, 1)) * (0.051 + 0.016 * sin(k))
        let rim = cross(dir, wide)
        spindle(
          p, dir * (size * 2.32), wide * size, rim * size, view,
          C(0.19, 0.80, 1, 0.95), C(0.82, 1, 1, 1), drop: true)
      }
    }
    let drive = smooth(t, -m.contact, 0)
    let wait = 1 - drive
    let pulse = m.squeeze(m.age) * wait
    let form = 0.78 * smooth(m.age, 12, 44) * (1 - smooth(m.age, 210, 260)) * wait + drive
    guard form > 0 else { return }

    // Turn a lacquered smile out towards the near sideline. The shoulder
    // rolls the other way under it and punches through the central seam.
    let feint = smooth(m.age, 37, 70) - 1.82 * smooth(m.age, 98, 130)
    let roll = (feint + 1.48 * smooth(m.age, 159, 194)) * wait
    let reveal = smooth(t, -5, 0)
    let wind = 1.04 + 0.41 * roll - 0.68 * smooth(m.age, 174, 200)
    let show: Float = m.side > 0 ? 1.96 : 1.08
    let angle = wind + (show - wind) * reveal
    let facing = axis * cos(angle) + near * sin(angle)
    let across = near * cos(angle) - axis * sin(angle)
    let pitch = 0.09 + 0.23 * reveal
    let front = facing * cos(pitch) + up * sin(pitch)
    let crown = up * cos(pitch) - facing * sin(pitch)
    let tilt = 0.24 * roll - 0.14 * facadeArc(t, -7, 0)
    let x = across * cos(tilt) + crown * sin(tilt)
    let y = crown * cos(tilt) - across * sin(tilt)
    let lip = root + up * (0.80 - 0.16 * pulse) + axis * 0.57 + front * 0.46
    let join = base + offset(m.attacker(0), axis)
    let contact = hit + front * 0.34 + up * 0.12
    let nose = t >= 0 ? contact : lip + (root + (contact - join) - lip) * drive
    let wide = x * ((0.54 + 0.073 * pulse) * form)
    let high = y * ((1 - 0.22 * pulse) * form)
    let depth = front * form

    let cream = C(1, 0.92, 0.72, 1)
    let gold = C(1, 0.53, 0.053, 1)
    let red = C(0.92, 0.045, 0.02, 1)
    let plum = C(0.125, 0.014, 0.072, 1)
    // The grin and the two swept eye slits are recessed into the shell.
    // Split along the cheekbones and between the enamel panels. Each
    // fragment keeps the same front, vermilion reverse and gold cut edges.
    func profile(_ u: Float) -> [V] {
      let q = u * u
      let mid = nose + wide * u - depth * (0.31 * q)
      let smile = -0.294 + 0.235 * q
      let eye = 0.065 + 0.165 * q
      let slit = max(0, 1 - abs(abs(u) - 0.50) / 0.30)
      let arch = 0.39 + 0.083 * slit - 0.095 * q
      let recess = depth * 0.027
      return [
        mid - high * (0.45 - 0.29 * q) - depth * 0.14,
        mid + high * smile - depth * 0.064,
        mid + high * (smile + 0.107 * max(0, 1 - 1.56 * q)) - depth * 0.064,
        mid + high * (-0.043 + 0.045 * q) + depth * (0.047 * (1 - abs(u))),
        mid + high * eye - recess,
        mid + high * (eye + 0.126 * slit) - recess,
        mid + high * (arch - 0.047) - depth * 0.091,
        mid + high * arch - depth * 0.13,
      ]
    }
    let edges: [Float] = [-1, -0.8, -0.50, -0.2, 0, 0.2, 0.50, 0.8, 1]
    let profiles = edges.map(profile)
    // Far cheek first, so the near rim stays sharp in a grazing view.
    let split = smooth(t, -1, 1) * (1 - smooth(t, 2, 6))
    let edge = gold + (cream - gold) * split
    // Peel the two cheeks apart as rigid shells before the enamel breaks.
    let peel = smooth(t, 0, 5)
    for column in 0..<8 {
      let i = dot(x, view) > 0 ? column : 7 - column
      let u = (edges[i] + edges[i + 1]) * 0.5
      let sign: Float = u < 0 ? -1 : 1
      let hinge = simd_quatf(angle: -m.side * sign * 0.86 * peel, axis: y)
      let seam = nose + (x * (sign * 0.37) + front * 0.11) * peel
      let a = profiles[i], b = profiles[i + 1]
      // A thin moving reflection across the brow on each compression.
      let gleam = max(0, 1 - abs(1.08 * roll - u) * 3.2)
      let rim = gold + (C(1, 1, 0.91, 1) - gold) * gleam
      let colors = [red, plum, cream, abs(u) > 0.6 ? red : cream, plum, cream, rim]
      for top in [false, true] {
        let lo = top ? 3 : 0
        let hi = top ? 7 : 3
        let pivot = (a[lo] + a[hi] + b[lo] + b[hi]) * 0.25
        let k = Float(i) + (top ? 8 : 0)
        let f = max(0, t - 3) / (13 + 5 * abs(cos(3.41 * k)))
        guard f < 1 else { continue }
        let size = 1 - smooth(f, 0.48, 1)
        let throwDir = axis * (0.27 + 0.76 * cos(k * 4.4)) + near * (1.52 * u + 0.34)
        let height: Float = (top ? 0.56 : 0.18) + 0.33 * abs(sin(4.7 * k))
        let cheek = seam + hinge.act(pivot - nose)
        let rise = height * facadeArc(f, 0, 1) - (cheek.y - 0.063) * f
        let move = cheek + throwDir * f + up * rise
        let spin = normalize(axis * sin(k) + up * cos(k) + near * 0.66)
        let turn = simd_quatf(angle: (5 + 4 * sin(7.5 * k)) * f, axis: spin) * hinge
        let out = turn.act(front + across * (1.12 * u))
        let shell = turn.act(depth) * (0.052 * size)
        func piece(_ v: V) -> V { move + turn.act(v - pivot) * size }
        func wall(_ p: V, _ q: V, _ normal: V) {
          facet(p, q, p - shell, normal, view, edge)
          facet(q, q - shell, p - shell, normal, view, red)
        }
        var l = piece(a[lo]), r = piece(b[lo])
        if !top || f > 0 { wall(l, r, -turn.act(y)) }
        for row in lo..<hi {
          let nextL = piece(a[row + 1]), nextR = piece(b[row + 1])
          let dye = colors[row]
          facet(l, r, nextR, out, view, dye)
          facet(nextR, nextL, l, out, view, dye)
          facet(l - shell, r - shell, nextR - shell, -out, view, red)
          facet(nextR - shell, nextL - shell, l - shell, -out, view, red)
          if i == 0 || (i == 4 && peel > 0) || f > 0 { wall(l, nextL, -turn.act(x)) }
          if i == 7 || (i == 3 && peel > 0) || f > 0 { wall(r, nextR, turn.act(x)) }
          l = nextL
          r = nextR
        }
        if top || f > 0 { wall(l, r, turn.act(y)) }
      }
    }
  }
}

extension BattleInk {
  private mutating func brow(
    _ m: FacadeMotion, _ base: V, _ hit: V, _ axis: V, _ near: V, _ view: V
  ) {
    let t = m.time
    guard t < 28 else { return }
    let up = V(0, 1, 0)
    let hold = smooth(m.age, 5, 26) * (1 - smooth(m.age, 213, 260))
    let ram = m.charge(t)
    let form = hold + (1 - hold) * ram
    guard form > 0 else { return }

    // Linoone's head pivot is (0,.493,.876). Follow the sloping forehead
    // beyond it, taking Field's compression, bank, pitch and yaw in order.
    let p = m.ram(min(t, 0))
    let pitch = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
    let bank = simd_quatf(angle: p.action.z, axis: V(0, 0, 1))
    let yaw = simd_quatf(angle: p.yaw, axis: up)
    func world(_ q: V) -> V {
      let v = (yaw * pitch * bank).act(q)
      return cross(up, axis) * v.x + up * v.y + axis * v.z
    }
    let socket = V(0, 0.81 * (1 - p.action.x), 0.91 * (1 + 0.31 * p.action.x))
    let brow = base + offset(p, axis) + world(socket)
    let pole = brow + (hit - brow) * ram * ram
    let lift = world(up)
    let ahead = world(V(0, 0, 1))
    let flank = cross(ahead, lift) * m.side
    let amber = C(1, 0.40, 0.03, 1)
    let honey = C(1, 0.82, 0.21, 1)
    let white = C(1, 1, 0.83, 1)
    let bronze = C(0.61, 0.17, 0.021, 1)

    // Three ridges of packed air sit over the brow. The outer pair
    // trail the leading lip into the collision, then ripple past it.
    // Leave the bottom open where the expanding bow meets the sod.
    for i in 0..<3 {
      let k = Float(i)
      let lock = smooth(m.age, 12 + k * 52, 64 + k * 52)
      let load = (lock + (1 - lock) * ram) * form
      let dt = t - 1.35 * k
      let u = max(0, dt) / (11 + 1.4 * k)
      guard load > 0 && u < 1 else { continue }
      let open = u * (2 - u)
      let press = smooth(dt, -3, 1)
      let taper = load * (1 - smooth(u, 0.33, 1))
      let breath = sin(m.age * 0.048 - 1.25 * k) * (1 - ram)
      let span = 0.35 + 1.58 * load + 0.085 * press
      let radius = 0.16 + 0.103 * k + 0.035 * breath + open * (0.97 - 0.025 * k)
      let retreat = (0.19 * k + 0.21 * (1 - load) + 0.075 * breath) * (1 - press)
      let crest = pole - ahead * retreat + axis * (open * (0.32 + 0.37 * k))
      let normal = normalize(ahead + (axis - ahead) * press)
      let top = normalize(lift + (up - lift) * press)
      let lateral = normalize(flank + (near - flank) * press)
      let swell = (0.032 + 0.032 * ram + 0.031 * open) * (1 - 0.16 * k)
      var last: (V, V, V, V)?
      for j in 0...32 {
        let f = Float(j) / 32
        let a = (2 * f - 1) * span
        let ray = lateral * sin(a) + top * cos(a)
        let flare = 0.061 * cos(7 * a + k) * facadeArc(u, 0, 1)
        let rake = (0.29 + 0.055 * k) * sin(a) * sin(a) * (1 - press)
        let fold = normal * (0.096 * open * sin(5 * a + k) - rake)
        let c = crest + ray * (radius + flare) + fold
        let w = swell * taper * (1 - abs(2 * f - 1))
        let edge = c + ray * w
        let ridge = c + normal * (w * 1.4)
        let inside = c - ray * w
        let back = c - normal * (w * (2.2 + 2.8 * ram * (1 - press)))
        if let (e, r, l, b) = last {
          func face(_ start: V, _ end: V, _ next: V, _ prior: V, _ n: V, _ color: C) {
            facet(start, end, next, n, view, color)
            facet(next, prior, start, n, view, color)
          }
          let light = smooth(cos(3 * a + 2 * k - 0.069 * m.age), 0.48, 1)
          let gleam = honey + (white - honey) * max(light, 1 - abs(a))
          face(e, edge, ridge, r, ray + normal, gleam)
          face(r, ridge, inside, l, normal - ray, white)
          face(l, inside, back, b, -ray - normal, bronze)
          face(b, back, edge, e, ray - normal, amber)
        }
        last = (edge, ridge, inside, back)
      }
    }
    guard t >= 0 else { return }
    // Brass stars tumble away from the dent, edge-on between flashes.
    // Staggered trajectories and a short second hop after the first skip.
    for i in 0..<7 {
      let k = Float(i)
      let u = (t + 0.7 - 0.49 * k) / (12 + 5 * abs(cos(2.37 * k)))
      guard u > 0 && u < 1.38 else { continue }
      let a = 2.4 * k
      let ray = axis * cos(a) + near * sin(a)
      let speed = ray * (0.86 + 0.39 * cos(4.36 * k)) + axis * 0.43
      let height = 0.65 + 0.54 * cos(4.61 * k)
      let skip = facadeArc(u, 1, 1.38)
      let rise = height * (facadeArc(u, 0, 1) + 0.15 * skip)
      let size = (0.168 + 0.061 * cos(k * 2.26)) * smooth(u, 0, 0.17)
      let radius = size * (1 - smooth(u, 0.53, 1.38))
      let pos = hit + speed * (min(1, u) + 0.67 * max(0, u - 1))
      let y = max(radius + 0.016, 0.071 + (hit.y - 0.071) * max(0, 1 - u))
      let center = V(pos.x, y + rise, pos.z)
      let swivel = a + (3 + 1.8 * sin(k)) * u
      let n = near * cos(swivel) + axis * sin(swivel)
      let w = cross(up, n)
      let turn = a + u * (5.7 + 3 * cos(k))
      func corner(_ j: Int) -> V {
        let theta = turn + Float(j % 10) * (.pi / 5)
        let r = j % 2 == 0 ? radius : 0.46 * radius
        return center + (w * cos(theta) + up * sin(theta)) * r
      }
      let face = dot(n, view) > 0 ? n : -n
      let depth = face * (0.14 * radius)
      let peak = center + face * (0.43 * radius)
      var l = corner(0)
      for j in 1...10 {
        let r = corner(j)
        let outward = cross(r - l, n)
        facet(l - depth, r - depth, r + depth, outward, view, bronze)
        facet(r + depth, l + depth, l - depth, outward, view, amber)
        facet(l + depth, r + depth, peak, face, view, j % 2 == 0 ? honey : white)
        l = r
      }
    }
  }
}
