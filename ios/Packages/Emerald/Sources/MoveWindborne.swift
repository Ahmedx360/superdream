import simd

extension BattleBeat {
  // Duel clears the script ID on failure or immunity. Unclocked samples
  // (the stage probe and paired presentation) carry their own age.
  fileprivate var windborneBlocked: Bool { !missed && live > 0 && scriptMove == 0 }

  var windbornePressure: Float {
    guard !missed, !windborneBlocked else { return 0 }
    switch move {
    case .whirlwind: return timeline.envelope(.announce, 94, 113, 129, 198)
    case .smokescreen: return timeline.envelope(.announce, 84, 99, 137, 191)
    case .cottonSpore: return timeline.envelope(.announce, 155, 216, 263, 341)
    default: return 0
    }
  }

  func poseCrosswind(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let flank = V2(-forward.y, forward.x)
    if casting {
      // Wind across the back foot, then row through the whole shoulder.
      let wind = timeline.envelope(.announce, 12, 49, 51, 73)
      let row = timeline.envelope(.announce, 53, 72, 83, 132)
      let check = timeline.envelope(.announce, 96, 118, 121, 153)
      p.position += forward * (0.19 * row - 0.13 * wind) + flank * (0.075 * wind)
      p.yaw += 0.48 * wind - 0.36 * row + 0.10 * check
      p.tilt += 0.24 * wind + 0.29 * row - 0.09 * check
      p.action.x += 0.23 * wind + 0.08 * check
      p.action.y += force
    } else if pressure > 0 {
      // The low edge takes the feet, then the body drops into a skid.
      let flight = min(1, max(0, (age - 100) / 29))
      let land = timeline.envelope(.announce, 124, 132, 134, 152)
      let skid = timeline.envelope(.announce, 97, 137, 145, 198)
      p.position -= forward * (0.51 * skid) + flank * (0.135 * pressure)
      p.lift += 0.84 * flight * (1 - flight)
      p.yaw += 0.49 * pressure - 0.26 * land
      p.tilt += 0.28 * land - 0.37 * pressure
      p.action.x += 0.26 * land
    }
    return true
  }

  func poseSootScreen(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    if casting {
      let inhale = timeline.envelope(.announce, 13, 46, 49, 60)
      let kick = timeline.envelope(.announce, 61, 70, 72, 103)
      p.tilt += 0.32 * force - 0.18 * inhale - 0.22 * kick
      p.position += forward * (0.14 * force - 0.09 * inhale - 0.17 * kick)
      p.action.x += 0.14 * inhale + 0.12 * kick
      p.action.y += force
    } else {
      // Turn away, then peer around the other edge of the rising smoke.
      let peek = timeline.envelope(.announce, 117, 149, 155, 185) * pressure
      p.yaw += 0.62 * pressure - 1.04 * peek
      p.position += V2(-forward.y, forward.x) * (0.10 * pressure - 0.29 * peek)
      p.position -= forward * (0.11 * pressure)
      p.tilt += 0.29 * peek - 0.16 * pressure
      p.action.x += 0.18 * pressure
    }
    return true
  }

  func poseCottonDrift(_ p: inout Pose, _ forward: V2, _ casting: Bool) -> Bool {
    let flank = V2(-forward.y, forward.x)
    if casting {
      let dip = timeline.envelope(.announce, 16, 53, 56, 71)
      let spring = min(1, max(0, (age - 62) / 40))
      let set = timeline.envelope(.announce, 97, 106, 108, 134)
      p.lift += 0.55 * spring * (1 - spring)
      p.action.x += 0.25 * dip + 0.16 * set
      p.action.y += 0.63 * force
      p.tilt += 0.30 * dip - 0.22 * force + 0.26 * set
      p.yaw += 0.31 * force * sin((age - 79) * 0.083)
    } else {
      // Try to step out. The second foot never gets as high as the first.
      let pull = timeline.envelope(.announce, 173, 193, 196, 222)
      let drag = timeline.envelope(.announce, 231, 267, 269, 312)
      p.lift += pressure * (0.093 * pull + 0.031 * drag)
      p.position += flank * (pressure * (0.14 * pull - 0.08 * drag))
      p.yaw += pressure * (0.32 * pull - 0.21 * drag)
      p.tilt += pressure * (0.25 - 0.17 * pull - 0.08 * drag)
      p.action.x += pressure * (0.24 - 0.12 * pull)
    }
    return true
  }
}

extension BattleInk {
  // A breaking curl, running along the floor and folding back overhead.
  // Keep the core hollow so the receiver reads through the turn.
  mutating func crosswindCurl(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    guard !b.windborneBlocked else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let reach = dot(target - root, axis)
    let air = b.timeline.envelope(.announce, 61, 83, 113, 170)
    guard air > 0 else { return }
    let skid = b.timeline.envelope(.announce, 124, 133, 137, 162)
    let travel = smooth(b.age, 58, 106)
    let beyond = smooth(b.age, 100, 152)
    let front = root + axis * (0.28 + (reach - 0.34) * travel + 0.86 * beyond)
    let heel = root + axis * reach - across * 0.19
    bend(
      axis, C(front, 0.81 * air), C(front - axis * 0.54, 0.36 * air),
      C(heel + axis * (0.51 * beyond), b.missed ? 0 : 0.46 * skid))
    illuminate(Impact(source: .zero, impulse: .zero, tint: C(0.09, 0.32, 0.38, 1)))

    // Stagger the shoulders. The middle stroke scoops under the feet
    // while the outside edges bank up and over the lifted body.
    for i in -1...1 {
      let lane = Float(i)
      let t = b.age - 61 - abs(lane) * 8 - lane * 4
      guard t > 0, t < 84 else { continue }
      var points = [V]()
      var widths = [V]()
      for j in 0...24 {
        let u = Float(j) / 24
        let q = t - (1 - u) * 29
        let run = smooth(q, -5, 43)
        let curl = smooth(q, 30, 78)
        let angle = curl * (4.62 + lane * 0.43)
        let r = 0.42 + 0.13 * abs(lane)
        let along = 0.28 + (reach - 0.47) * run + r * sin(angle) + 0.42 * curl
        let high = 0.08 + 0.29 * (1 - run) + r * (1 - cos(angle))
        let offset = lane * (0.10 + 0.44 * run) + 0.22 * sin(q * 0.097)
        points.append(root + axis * along + up * high + across * offset)
        let normal = up * cos(angle) - axis * sin(angle) + across * (0.62 + lane * 0.27)
        let width = (0.09 + 0.062 * sin(.pi * curl)) * sin(.pi * u)
        widths.append(normal * (width * smooth(q, -5, 8)))
      }
      let weight = smooth(t, 0, 22) * (1 - smooth(t, 51, 84))
      let tint = i == 0 ? V(0.39, 0.81, 0.83) : V(0.73, 0.94, 0.85)
      strip(points, widths, C(tint, 0.61 * weight), 1)
    }

    // Torn blades trace the return flow after the bright crest has passed.
    guard ground.sod else { return }
    for i in 0..<6 {
      let k = Float(i)
      let side: Float = i.isMultiple(of: 2) ? -1 : 1
      let t = (b.age - 86 - k * 4) / (52 + k * 2)
      guard t > 0, t < 1 else { continue }
      let arc = sin(.pi * t)
      let spin = k * 2.4 + t * 8
      let run = reach - 1.17 + k * 0.19 + 1.34 * t + 0.31 * sin(t * 5)
      let h = 0.05 + arc * (0.45 + 0.32 * sin(k * 1.7))
      let center = root + axis * run + up * h + across * (side * (0.24 + 0.39 * t))
      let blade = (axis * cos(spin) + up * sin(spin)) * (0.095 * arc)
      let fold = (across + up * cos(spin)) * (0.032 * arc)
      let sun = V(0.86, 0.88, 0.27) * (0.78 + 0.22 * cos(spin))
      quad(
        center - blade, center - fold, center + blade, center + fold, C(ground.rim, arc),
        C(sun, arc))
    }
  }

  // One lobe in a rolling bank. The sunlit edge sits above the cool
  // underside. Both turn with the air rather than facing along the lane.
  mutating func vaporLobe(
    _ p: V, _ across: V, _ vertical: V, _ radius: V2, _ dark: V, _ light: V,
    _ weight: Float, _ phase: Float
  ) {
    guard weight > 0.004 else { return }
    let x = across * radius.x
    let y = vertical * radius.y
    func sheet(_ at: V, _ w: V, _ h: V, _ tint: C, _ seed: Float) {
      func edge(_ u: Float, _ v: Float) -> Vertex {
        Vertex(position: at + w * u + h * v, color: tint, brush: C(u, v, 11, seed))
      }
      let a = edge(-1, -1)
      let c = edge(1, 1)
      vertices.append(contentsOf: [a, edge(1, -1), c, c, edge(-1, 1), a])
    }
    sheet(p + y * 0.34, x * 0.92, y * 0.92, C(light, 0.77 * weight), phase)
    sheet(p, x, y, C(dark, weight), phase + 0.23)
  }

  // A short jet followed by two rolling shoulders. The advancing wall
  // splits at the target as it peeks out. A miss sails through the gap.
  mutating func sootScreen(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ x: V, _ y: V,
    _ cast: (mouth: V, rise: Float)
  ) {
    guard !b.windborneBlocked, b.age > 54, b.age < 196 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let jet = cast.mouth + axis * 0.06
    let stop =
      b.missed
      ? root + axis * 3.12 + up * 0.49 - across * 0.45
      : target - axis * (0.30 + 0.34 * cast.rise) + up * (0.03 + cast.rise)
    let life = b.timeline.envelope(.announce, 58, 85, 108, 148)
    let split = smooth(b.age, 100, 153)
    let shoulder = dot(x, across) < 0 ? -x : x
    if !b.missed && life > 0 {
      let point = jet + (stop - jet) * smooth(b.age, 56, 95)
      let foot = V(point.x, 0.06, point.z)
      let bank = shoulder * (0.24 + 0.47 * split)
      let press = life * smooth(b.age, 78, 104)
      bend(
        axis, C(foot, 0.36 * life * (1 - split)),
        C(foot + bank, 0.23 * press), C(foot - bank, 0.23 * press))
      illuminate(Impact(source: .zero, impulse: .zero, tint: C(0.06, 0.07, 0.12, 1)))
    }
    let ash = V(0.021, 0.022, 0.035)
    let pearl = V(0.41, 0.45, 0.58)
    for i in 0..<16 {
      let k = Float(i)
      let age = b.age - 54 - 1.61 * k
      let spread: Float = i.isMultiple(of: 2) ? -1 : 1
      let duration: Float = b.missed ? 65 : 129 - k * 1.1
      guard age > 0, age < duration else { continue }
      let power = smooth(age, 0, 4) * (1 - smooth(age, duration * 0.56, duration))
      let speed = 1 - pow(1 - min(1, age / (38 - 0.58 * k)), 1.7)
      let roll = smooth(age, 15, 58)
      let release = smooth(age, 47, duration)
      // The bottom of each roll spills outwards before lifting. Open
      // a sightline in projection as the defender turns back to peek.
      let phi = 3.83 * k + age * 0.071
      let turn = sin(phi)
      let drift = spread * (0.27 + 0.15 * cos(phi) + 0.43 * split)
      let rise = 0.24 * turn + 0.71 * release - 0.095 * (1 - split)
      let depth = 0.23 * cos(phi) + 0.12 - 0.24 * split
      let curl = up * rise + shoulder * drift - axis * depth
      let p = jet + (stop - jet) * speed + curl * roll
      let r = 0.092 + 0.16 * speed + roll * (0.20 + 0.067 * cos(2.91 * k))
      let shade = ash + (pearl - ash) * (0.07 + 0.22 * release + 0.09 * turn)
      let gleam = shade + (pearl - shade) * (0.51 + 0.22 * turn)
      let width = x + y * (0.19 * spread * roll * cos(phi))
      let opacity = power * (0.87 - 0.32 * split)
      vaporLobe(
        p, width, y, V2(r, r * (0.93 + 0.15 * roll)), shade, gleam, opacity, 2.32 * k + age * 0.019
      )
    }
  }

  // A seed hangs under a folded silk crown. Each one catches the updraft
  // at a different point, then loses forward speed and drapes down a flank.
  mutating func cottonDrift(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    guard !b.windborneBlocked else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let aim = b.missed ? root + axis * 2.9 + up * 0.53 - across * 0.38 : target
    let pull = b.timeline.envelope(.announce, 173, 193, 196, 222)
    let drag = b.timeline.envelope(.announce, 231, 267, 269, 312)
    if !b.missed {
      let lift = b.timeline.envelope(.announce, 62, 82, 108, 178)
      let settle = b.timeline.envelope(.announce, 162, 213, 252, 317)
      let stream = root + (aim - root) * smooth(b.age, 72, 184)
      let toe = V(aim.x, 0.05, aim.z)
      let bank = across * (0.32 + 0.21 * drag)
      bend(
        axis, C(stream.x, 0.06, stream.z, 0.16 * lift),
        C(toe + bank, 0.21 * settle), C(toe - bank, 0.15 * settle))
      illuminate(Impact(source: .zero, impulse: .zero, tint: C(0.42, 0.38, 0.14, 1)))
    }
    for i in 0..<7 {
      let k = Float(i)
      let t = b.age - 64 - k * 7
      let span: Float = b.missed ? 65 : 102 + 13 * sin(k * 3.7)
      let life: Float = b.missed ? 34 : 238 - 4 * k
      guard t > 0, t < life else { continue }
      let fly = min(1, t / span)
      let drift = 1 - pow(1 - fly, 1.65)
      let phase = k * 2.4 + t * 0.058
      let slip = smooth(t, span - 8, span + 67)
      let open = smooth(t, 0, 14)
      let scale = open * (1 - smooth(t, max(14, life - 45), life))
      let source = root + up * 0.65 + axis * 0.18
      // Spiral past the shoulder, then catch in the grass. The second
      // step tugs the silks sideways but barely lifts them.
      let angle = 2.4 * k + 0.58 * drift + 1.62 * slip
      let radius = 0.46 + 0.15 * slip + 0.066 * cos(phase)
      let radial = across * sin(angle) - axis * cos(angle)
      let catchPoint = aim + radial * radius
      let spread = (0.19 * sin(phase) + 0.21 * cos(k * 4)) * sin(.pi * fly)
      let loft = (0.53 + 0.15 * cos(k * 5)) * sin(.pi * drift)
      let tug = slip * (0.11 * pull + 0.049 * drag) * (1 + sin(k * 2))
      let sink = 0.18 - (0.59 + 0.055 * sin(k)) * slip + tug
      let center = source + (catchPoint - source) * drift + across * spread
      let flutter = 0.062 * sin(phase) * open * (1 - 0.72 * slip)
      let seed = center + up * max(0.062 - center.y, loft + sink + flutter)
      let stem = normalize(up + across * (0.47 * cos(phase)) - axis * (0.35 * (1 - fly)))
      let x = normalize(cross(axis, stem))
      let z = cross(stem, x)
      let r = scale * (0.105 + 0.024 * sin(k * 2))
      let crown = seed + stem * (1.24 * r)
      let cream = C(1, 0.97, 0.83, 0.98 * scale)
      let shade = C(0.59, 0.67, 0.54, 0.82 * scale)
      quad(
        seed - x * (0.22 * r), seed + x * (0.22 * r),
        crown + x * (0.09 * r), crown - x * (0.09 * r), C(0.49, 0.29, 0.09, scale), shade)
      for j in 0..<5 {
        let a = Float(j) * (2 * Float.pi / 5) + phase * 0.45
        let out = x * cos(a) + z * sin(a)
        let edge = (z * cos(a) - x * sin(a)) * (0.46 * r)
        let light = 0.5 + 0.5 * dot(out, V(-0.6, 0, -0.8))
        let rim = C(0.78 + 0.22 * light, 0.82 + 0.16 * light, 0.66, 0.91 * scale)
        let tuft = crown + out * (0.71 * r) + stem * (0.18 * r)
        let tip = tuft + (out * 0.42 - stem * 0.53) * r
        quad(crown, tuft - edge, tip, tuft + edge, cream, rim)
        quad(tip, tuft - edge, seed + stem * (0.54 * r), tuft + edge, rim, shade)
      }
    }
  }
}
