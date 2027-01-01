import simd

// The announcement can stall just short of contact. Keep the moving parts
// alive on running, reserving the last stretch of the lane for the HP edge.
private struct AuraFold {
  let age, tick, side, hit, hold: Float
  let miss: Bool

  init(_ beat: BattleBeat) {
    miss = beat.missed
    age = miss ? beat.performanceAge * 2.2 : beat.performanceAge
    tick = beat.running
    side = beat.side
    hit = miss ? -1 : beat.impact
    hold = miss ? 1 : 1 - smooth(age, 218, 262)
  }

  var blow: Float { hit - 3 }
  var close: Float { smooth(hit, 0, 3) }
  var wind: Float { hold * (1 - close) }
  var fade: Float { miss ? 1 - smooth(age, 222, 266) : hold + (1 - hold) * close }
  func load(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d)) * wind
  }
  func recoil(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(blow, a, b) * (1 - smooth(blow, c, d))
  }
  func arc(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  // A heavy breech. Seat the rear foot, sight over the charge, then let
  // the kick run through the shoulder before the feet slide backwards.
  var trigger: Float { smooth(age, 169, 184) * wind + close }
  func cannon(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      let set = load(8, 46, 57, 98)
      let aim = load(42, 132, 169, 185)
      let drive = load(147, 169, 171, 181)
      let kick = trigger * (1 - smooth(hit, 1, 14))
      let slide = trigger * (1 - smooth(hit, 10, 32))
      let step = arc(hit, 10, 27)
      let catchFoot = recoil(19, 24, 25, 33)
      p.position.y = -0.11 * set + 0.09 * drive - 0.29 * slide
      p.position.x = side * (0.08 * set - 0.06 * slide)
      p.yaw = side * (0.26 * set - 0.09 * aim + 0.16 * kick)
      p.tilt = 0.17 * set - 0.11 * aim + 0.23 * drive - 0.30 * kick + 0.13 * catchFoot
      p.action.x = 0.21 * set + 0.09 * aim + 0.17 * kick + 0.14 * catchFoot
      p.action.y = 0.46 * aim + 0.39 * drive
      p.lift = 0.095 * step
    } else {
      let snap = recoil(0, 3, 4, 12)
      let skid = recoil(0, 9, 14, 34)
      let lock = recoil(7, 10, 12, 19)
      let tremor = lock * sin(blow * 1.46)
      p.position.y = -0.39 * skid
      p.tilt = -0.35 * snap + 0.11 * lock
      p.yaw = side * (0.19 * skid + 0.053 * tremor)
      p.action.x = 0.23 * lock + 0.09 * snap
      p.action.z = side * (0.14 * snap - 0.07 * tremor)
      p.lift = 0.16 * arc(blow, 0, 10)
      p.flash = 0.43 * snap
    }
    return p
  }

  // Draw in, rise with the orbit, fold all five points into one pinch.
  var fold: Float { smooth(age, 132, 199) * (1 - close) + close }
  func hidden(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      let curl = load(4, 39, 50, 82)
      let float = load(48, 107, 145, 194)
      let turn = load(60, 135, 142, 182)
      let press = load(153, 190, 203, 239) + close * (1 - smooth(blow, 2, 15))
      let rock = recoil(6, 15, 16, 32)
      p.lift = float * (0.25 + 0.023 * sin(tick * 0.11))
      p.position.y = -0.06 * curl + 0.15 * press - 0.056 * rock
      p.tilt = 0.24 * curl - 0.18 * float + 0.19 * press - 0.11 * rock
      p.yaw = side * (0.36 * turn - 0.16 * press)
      p.action.z = side * (0.12 * turn - 0.08 * press)
      p.action.x = 0.21 * curl + 0.17 * press
      p.action.y = 0.49 * float
    } else {
      let pinch = recoil(0, 3, 4, 9)
      let rise = arc(blow, 4, 20)
      let land = recoil(16, 21, 22, 32)
      p.position.y = -0.18 * recoil(3, 13, 19, 34)
      p.tilt = 0.16 * pinch - 0.22 * rise + 0.12 * land
      p.action.x = 0.29 * pinch + 0.19 * land
      p.action.y = 0.27 * rise
      p.lift = 0.24 * rise
      p.flash = 0.27 * pinch
    }
    return p
  }

  // A single off-centre heel tap sends a pleat through the floor.
  var tap: Float { smooth(age, 92, 113) * (1 - close) + close }
  func secret(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      let back = load(3, 42, 71, 113)
      let toe = load(38, 83, 88, 113)
      let plant = load(91, 113, 119, 152)
      let lean = tap * hold * (1 - smooth(hit, 4, 24))
      let reset = arc(hit, 5, 23)
      p.position.x = side * (0.14 * back - 0.07 * lean)
      p.position.y = -0.08 * back + 0.16 * lean
      p.yaw = side * (0.32 * back - 0.24 * lean)
      p.tilt = -0.19 * toe + 0.23 * plant + 0.06 * lean
      p.action.z = side * (-0.17 * toe + 0.09 * lean)
      p.action.x = 0.21 * plant + 0.10 * recoil(16, 20, 21, 29)
      p.lift = 0.11 * toe + 0.064 * reset
    } else {
      let trip = recoil(0, 5, 6, 17)
      let catchFoot = recoil(8, 13, 15, 27)
      let right = recoil(14, 21, 22, 34)
      p.position.x = side * (0.21 * trip + 0.09 * catchFoot)
      p.position.y = -0.15 * recoil(1, 11, 15, 32)
      p.yaw = side * (0.35 * trip - 0.14 * right)
      p.action.z = side * (-0.25 * trip + 0.12 * right)
      p.tilt = -0.15 * trip + 0.18 * catchFoot
      p.action.x = 0.17 * catchFoot
      p.lift = 0.14 * arc(blow, 0, 12)
      p.flash = 0.18 * trip
    }
    return p
  }
}

extension BattleBeat {
  func poseAuraFold(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let cue = AuraFold(self)
    var pose: Pose
    switch move {
    case .zapCannon: pose = cue.cannon(casting)
    case .hiddenPower: pose = cue.hidden(casting)
    case .secretPower: pose = cue.secret(casting)
    default: return false
    }
    let heel = max(0.34 * pose.tilt, -0.42 * pose.tilt) + 0.24 * abs(pose.action.z)
    pose.lift = max(pose.lift, heel)
    applyStrike(&p, pose, forward, casting, cue.blow)
    return true
  }
}

extension BattleInk {
  // A closed bipyramid, bright at the crown and dark beneath the equator.
  private mutating func auraSeed(_ at: V, _ pole: V, _ a: V, _ b: V, _ tint: V, _ alpha: Float) {
    guard alpha > 0.005 else { return }
    let tip = Vertex(position: at + pole, color: C(1, 0.99, 0.84, alpha))
    let foot = Vertex(position: at - pole, color: C(tint * 0.43, alpha))
    var prev = Vertex(position: at + a, color: C(tint, alpha))
    for i in 1...8 {
      let t = Float(i) * (.pi / 4)
      let edge = at + a * cos(t) + b * sin(t)
      let next = Vertex(position: edge, color: C(tint * (0.84 + 0.16 * cos(t)), alpha))
      vertices.append(contentsOf: [prev, next, tip, next, prev, foot])
      prev = next
    }
  }

  mutating func drawAuraFold(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let cue = AuraFold(beat)
    guard cue.fade > 0.005 else { return }
    let up = V(0, 1, 0)
    let across = cross(up, axis)
    // The defender dodges sideways. Shoot down the original, empty lane.
    let mark = cue.miss ? root + axis * 3.56 + up * 0.46 : target
    // Strike the near cheek of the volume so the closing facets remain
    // visible even when the defender stands between the camera and caster.
    let cheek = cue.miss ? mark : mark - axis * 0.19 + view * 0.31
    switch beat.move {
    case .zapCannon: auraCannon(cue, root, cheek, axis, across, up, view)
    case .hiddenPower: auraOrbit(cue, root, cheek, axis, across, view)
    case .secretPower: auraPleat(cue, root, mark, axis, across, up)
    default: break
    }
  }

  private mutating func auraCannon(
    _ q: AuraFold, _ root: V, _ mark: V, _ axis: V, _ across: V, _ up: V, _ view: V
  ) {
    let charge = max(smooth(q.age, 33, 151), q.close)
    guard charge > 0.005, q.blow < 29 else { return }
    let gold = V(1, 0.68, 0.045)
    let violet = V(0.31, 0.28, 1)
    let muzzle = root + axis * (0.44 + 0.32 * charge) + up * 0.68
    let shot = smooth(q.age, 175, q.miss ? 243 : 207)
    let flight = q.miss ? shot : q.close + (1 - q.close) * 0.64 * shot
    let center = muzzle + (mark - muzzle) * flight
    let kick = q.recoil(0, 2, 3, 11)
    let lock = q.recoil(7, 10, 12, 21)
    let weight = charge * q.fade * (1 - smooth(q.blow, 2, 10))
    let radius = (0.08 + 0.26 * charge + 0.17 * kick) * weight
    if radius > 0.001 {
      let first = vertices.count
      let roll = q.tick * 0.079
      let pole = up * cos(roll) + across * sin(roll)
      auraSeed(center, pole * radius, axis * radius, cross(pole, axis) * radius, gold, weight)
      arcLight(center + view * radius, view, radius * 1.91, C(1, 0.74, 0.23, 0.83 * weight))
      // Three opposed pairs of bands spin up around the core. They pull
      // back into a muzzle flare during the short crossing.
      for i in 0..<6 {
        let angle = roll + Float(i) * .pi / 3
        var points = [V]()
        var widths = [V]()
        let warm = i.isMultiple(of: 2)
        for j in 0...12 {
          let u = Float(j) / 12
          let tilt = angle + (0.86 + charge) * (u - 0.5)
          let radial = up * cos(tilt) + across * sin(tilt)
          let tangent = across * cos(tilt) - up * sin(tilt)
          let burr: Float = j.isMultiple(of: 2) ? -0.084 : 0.048
          let rise = sin(.pi * u)
          let band = radial * (radius * (1.45 + burr) * rise)
          let tail = 0.68 * sin(.pi * flight) * (1 - u) * (1 - u)
          points.append(center + axis * ((u - 0.5) * radius * 2.85 - tail) + band)
          widths.append((tangent - radial * 0.3) * (0.057 * rise * weight))
        }
        strip(points, widths, C(warm ? gold : V(0.49, 0.81, 1), weight), 1)
      }
      anchorPlates(from: first, at: center)
    }
    if q.miss || q.blow < 0 {
      let rush = sin(.pi * flight) * q.fade
      if rush > 0 { bend(axis, C(center.x, 0.064, center.z, 0.47 * rush)) }
      return
    }
    // The first discharge jumps from the cheek to points on the grass.
    // A second, colder snap returns up the same paths as the muscles lock.
    let spread = smooth(q.blow, 0, 9)
    let ring = smooth(q.blow, 4, 26)
    let foot = V(mark.x, 0.076, mark.z)
    let lateral = across * (1.63 * ring)
    let push = 0.94 * sin(.pi * ring)
    bend(axis, C(foot, kick), C(foot - lateral, push), C(foot + lateral, push))
    illuminate(Impact(source: C(mark, q.blow + 1), impulse: C(axis, 1.02), tint: C(gold, 1)))
    let hot = max(kick, 0.74 * lock)
    let color = gold + (V(0.39, 0.72, 1) - gold) * lock
    arcLight(mark, view, 0.66, C(color, hot))
    for i in 0..<7 {
      let n = Float(i)
      let angle = n * (2 * .pi / 7) + 0.22
      let ray = axis * cos(angle) + across * sin(angle)
      let reach = 0.83 + 0.49 * Self.spark(n)
      let p = foot + ray * reach
      let height = mark + up * (0.48 * Self.spark(n, 2))
      lightning(
        height, p, view: view, width: 0.061, power: hot,
        beat: n * 1.4, reach: spread, forks: 2, ragged: 0.19, body: color, glow: violet)
      let glint = q.recoil(4, 7, 9, 19) + 0.48 * q.recoil(12, 16, 17, 27)
      if glint > 0 {
        let trail = p + ray * (ring * 0.82)
        lightning(
          p, trail, view: view, width: 0.028, power: glint,
          beat: n, forks: 1, body: gold, glow: violet)
        sealGleam(trail, view, 0.16 * glint)
      }
    }
  }

  private mutating func auraOrbit(
    _ q: AuraFold, _ root: V, _ mark: V, _ axis: V, _ across: V, _ view: V
  ) {
    guard q.blow < 24 else { return }
    let up = V(0, 1, 0)
    let gather = root + up * 0.55
    let travel = q.miss ? smooth(q.age, 134, 242) : q.fold * 0.67 + q.close * 0.33
    let center = gather + (mark - gather) * travel
    let turn = q.tick * 0.049 + 1.2 * q.fold
    let spread = 1 - q.close
    let alpha = q.fade * (1 - smooth(q.blow, 3, 14))
    // One tilted orbit turns edge-on. The beads close together at the
    // blink, leaving a single pearl which stretches as the body springs up.
    let first = vertices.count
    if spread > 0.001 {
      for i in 0..<5 {
        let start = Float(i) * 10 + 12
        let show = max(smooth(q.age, start, start + 34), q.close)
        guard show > 0.005 else { continue }
        let theta = turn + Float(i) * (2 * .pi / 5)
        let roll = 0.45 + 1.12 * q.fold
        let plane = axis * cos(roll) + up * sin(roll)
        let radial = across * cos(theta) + plane * sin(theta)
        let r = (0.39 + 0.27 * show - 0.46 * q.fold) * spread
        let at = center + radial * r
        let size = (0.044 + 0.041 * show) * spread
        let tint = V(0.55 + 0.32 * sin(theta), 0.72 + 0.24 * cos(theta), 1)
        auraSeed(
          at, radial * (size * 1.55), cross(across, plane) * size,
          (across * sin(theta) - plane * cos(theta)) * size, tint, show * alpha)
        // Each gem cuts its own short orbit. These converge on the
        // same axis as the tilted wheel folds towards the target.
        var facet = [V]()
        var span = [V]()
        for j in 0...8 {
          let u = Float(j) / 8
          let a = theta - (1 - u) * 1.24
          let ray = across * cos(a) + plane * sin(a)
          let fall = (1 - u) * q.fold * spread
          facet.append(center + ray * (r + 0.11 * fall) - axis * (0.53 * fall))
          span.append(ray * (0.052 * sin(.pi * u) * spread))
        }
        strip(facet, span, C(tint, show * alpha * 0.84), 1)
        sealGleam(at, view, size * (1 + 0.83 * cos(theta)))
      }
    }
    if q.close > 0, alpha > 0 {
      let width = 0.14 * q.close * (1 - smooth(q.blow, 1, 10))
      let height = 0.15 + 0.29 * smooth(q.blow, 1, 9)
      auraSeed(center, up * height, axis * width, across * width, V(0.72, 0.58, 1), alpha * q.close)
    }
    if q.blow >= 0 {
      // The five original facets spring out of the pinch like an iris
      // opening. Keep the central space clear when the defender rises.
      let spread = smooth(q.blow, 0, 11)
      let release = smooth(q.blow, 10, 24)
      let light = q.recoil(0, 3, 6, 14)
      let foot = V(center.x, 0.081, center.z)
      let fan = across * (0.17 + 0.61 * spread)
      bend(axis, C(foot, light), C(foot + fan, light * 0.68), C(foot - fan, light * 0.68))
      arcLight(center, view, 0.42, C(0.57, 0.34, 0.91, 0.63 * light))
      illuminate(
        Impact(source: C(center, q.blow + 1), impulse: C(up, 0.47), tint: C(0.4, 0.29, 0.69, 1)))
      for i in 0..<5 {
        let a = turn + Float(i) * (2 * .pi / 5) + 0.36 * spread
        let ray = across * cos(a) + up * sin(a)
        let tangent = up * cos(a) - across * sin(a)
        let reach = (0.22 + 0.61 * spread) * (1 + 0.18 * release)
        let tip = center + ray * reach + up * (0.16 * spread + 0.24 * release)
        let p = tip + view * 0.11
        let size = 0.105 * spread * (1 - release)
        let tint = V(0.49 + 0.29 * cos(a), 0.72 + 0.23 * sin(a), 1)
        auraSeed(p, ray * (size * 1.75), axis * size, tangent * size, tint, 1 - release)
        let origin = center + (p - center) * (0.16 + 0.75 * spread)
        let mid = (p + origin) * 0.5 + tangent * (0.14 * light)
        strip([origin, mid, p], [.zero, tangent * (0.11 * light), .zero], C(tint, light), 1)
        sealGleam(p, view, size * 1.43)
      }
    }
    anchorPlates(from: first, at: center)
  }

  private mutating func auraPleat(
    _ q: AuraFold, _ root: V, _ mark: V, _ axis: V, _ across: V, _ up: V
  ) {
    guard q.tap > 0.001, q.blow < 24 else { return }
    let start = V(root.x, 0.026, root.z) + axis * 0.30
    let end = V(mark.x, 0.026, mark.z)
    let run = smooth(q.age, 102, q.miss ? 239 : 204)
    let travel = q.miss ? run : run * 0.80 * (1 - q.close) + q.close
    let front = start + (end - start) * travel
    let strength = q.tap * q.fade * (1 - smooth(q.blow, 5, 24))
    let fan = across * (0.12 + 0.34 * travel)
    bend(axis, C(front, strength), C(front + fan, 0.68 * strength), C(front - fan, 0.68 * strength))
    // Successive blades curl back down behind the leading edge. A hard
    // floor rocks short wedges on their hinges instead of growing grass.
    for i in 0...10 {
      let u = Float(i) * 0.1
      let lag = travel - u
      guard lag >= 0, lag < 0.32 else { continue }
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let base = start + (end - start) * u + across * (sign * 0.115)
      let wave = i == 10 ? q.recoil(0, 3, 6, 18) : q.arc(lag, 0, 0.32)
      let height = wave * (i == 10 ? 0.68 : 0.39) * strength
      guard height > 0.002 else { continue }
      let width: Float = ground.sod ? 0.105 : 0.15
      let reach = ground.sod ? height : height * 0.64
      let shoulder = base + up * reach * 0.64 + across * (sign * reach * 0.29)
      let tip = shoulder + axis * (reach * (ground.sod ? 0.71 : 0.24)) + up * reach * 0.36
      let edge = across * width
      let fold = axis * (width * 0.6)
      let shade = C(ground.rim, strength)
      let light = C(ground.top, strength)
      quad(base - edge, base + fold, shoulder + fold, shoulder - edge, shade, light)
      quad(base + fold, base + edge, shoulder + edge, shoulder + fold, shade, light)
      let glint = C(ground.top * 0.56 + V(repeating: 0.42), strength)
      quad(shoulder - edge, shoulder + fold, tip, tip - edge * 0.08, light, glint)
      quad(shoulder + fold, shoulder + edge, tip + edge * 0.08, tip, light, glint)
    }
    // Both sides of the seam stand upright on the tap. The last hinge
    // opens under the feet, throwing turf or polished chips outwards.
    let kick = q.recoil(0, 5, 9, 23)
    if q.blow >= 0 {
      let tint = ground.top * 0.63 + ground.vein * 0.29
      illuminate(Impact(source: C(end, q.blow + 1), impulse: C(up, 0.55), tint: C(tint, 1)))
    }
    let first = vertices.count
    for sign: Float in [-1, 1] {
      let side = across * sign
      if ground.sod, q.blow > 0 {
        resolveSod(end + side * 0.17, side, q.blow, 0.88)
      }
      for i in 0..<5 {
        let f = Float(i) / 4
        let wave = q.arc(q.blow - f * 3, 0, 20)
        let reach = 0.22 * strength * (1 - f) + wave * 0.76
        let dir = side * cos(1.31 * f) - axis * sin(1.31 * f)
        let low = front + side * (0.13 + f * 0.24) - axis * (0.58 * f)
        let cut = low + dir * (0.17 * reach) + up * (0.54 * reach)
        let size = (ground.sod ? 0.13 : 0.21) * strength
        let span = cross(dir, up) * size
        let tip = cut + dir * (0.36 * reach) + up * (ground.sod ? reach * 0.55 : 0.13 * reach)
        let high = C(ground.top + V(0.13, 0.24, 0.06), strength)
        let dark = C(ground.shade, strength)
        let pin = V(low.x, 0.02, low.z)
        quad(pin - span, pin + span, cut + span * 0.72, cut - span * 0.72, dark, high)
        quad(cut - span * 0.72, cut + span * 0.72, tip + span * 0.1, tip - span * 0.1, high, dark)
        let gold = C(ground.vein, 0.46 * strength + 0.44 * kick)
        strip([pin, cut, tip], [.zero, span * 0.48, .zero], gold, 1)
      }
    }
    anchorPlates(from: first, at: front)
  }
}
