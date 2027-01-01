import simd

// A scoop under the chin, a heel grinding a pit, and a low stalking bound.
// The announcement can end anywhere in the load. Only the hit clock drives
// the last throw, the collapse of the rim, or the bite.
extension BattleBeat {
  fileprivate var claySkid: Float { 0.27 * timeline.envelope(.hit, 6, 14, 18, 36) }

  func poseMudShot(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    var q = Pose(position: .zero, yaw: 0)
    let h = impact
    if casting {
      let load = timeline.envelope(.announce, 14, 85, 113, 163)
      let scoop = timeline.envelope(.announce, 95, 155, 163, 198)
      let cock = smooth(age, 145, 197)
      let hold = (1 - smooth(h, 0, 5)) * (1 - smooth(age, 216, 258))
      let pitch = timeline.envelope(.hit, 0, 4, 6, 15)
      let kick = timeline.envelope(.hit, 4, 10, 11, 27)
      q.position.y = (0.17 * scoop - 0.13 * cock) * hold + 0.21 * pitch - 0.09 * kick
      q.tilt = (0.18 * load + 0.33 * scoop - 0.17 * cock) * hold + 0.27 * pitch - 0.12 * kick
      q.yaw = (0.36 * load - 0.23 * scoop) * hold + 0.12 * pitch
      q.lift = max(0, q.tilt) * 0.26 + 0.064 * kick
      q.action.x = (0.26 * load + 0.21 * scoop) * hold
      q.action.y = cock * hold * 0.32 + 0.66 * pitch
    } else {
      let smack = timeline.envelope(.hit, 6, 9, 10, 18)
      let brace = timeline.envelope(.hit, 12, 17, 20, 31)
      q.position.y = -claySkid
      q.yaw = -0.28 * smack + 0.12 * brace
      q.tilt = -0.24 * smack + 0.13 * brace
      q.action.x = 0.31 * brace
      q.flash = 0.17 * smack
    }
    applyStrike(&p, q, forward, casting, h)
  }

  func poseSandTomb(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    var q = Pose(position: .zero, yaw: 0)
    let h = impact
    if casting {
      let rear = timeline.envelope(.announce, 7, 55, 61, 79)
      let plant = timeline.envelope(.announce, 62, 80, 86, 121)
      let grind = smooth(age, 79, 192)
      let hold = (1 - smooth(h, 0, 11)) * (1 - smooth(age, 213, 257))
      let lock = timeline.envelope(.hit, 0, 6, 9, 27)
      q.lift = 0.19 * rear * hold
      q.position.y = (0.19 * plant - 0.08 * rear) * hold
      q.position.x = -0.12 * grind * hold
      q.yaw = (0.51 * rear - 0.59 * grind) * hold + 0.19 * lock
      q.tilt = (0.26 * plant - 0.13 * rear + 0.12 * grind) * hold + 0.18 * lock
      q.action.x = (0.39 * plant + 0.14 * grind) * hold + 0.28 * lock
      q.action.z = -0.18 * grind * hold
    } else {
      // One foot slips around the bowl. Catch the weight on the other,
      // then wrench free vertically as the last lip slumps.
      let slip = timeline.envelope(.hit, 0, 8, 13, 27)
      let sink = timeline.envelope(.hit, 3, 11, 15, 21)
      let free = timeline.envelope(.hit, 16, 22, 23, 30)
      let land = timeline.envelope(.hit, 25, 30, 31, 37)
      q.position.x = 0.17 * slip - 0.06 * free
      q.position.y = -0.12 * sink
      q.yaw = 0.52 * slip - 0.17 * free
      q.tilt = 0.21 * sink - 0.14 * free + 0.11 * land
      q.action.x = 0.46 * sink + 0.19 * land
      q.action.z = 0.21 * slip
      q.lift = 0.16 * free
    }
    applyStrike(&p, q, forward, casting, h)
  }

  func poseLeechLife(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    var q = Pose(position: .zero, yaw: 0)
    let h = impact
    let pinch = timeline.envelope(.hit, 0, 3, 5, 10)
    let draw = timeline.envelope(.hit, 4, 12, 13, 19)
    if casting {
      let creep = smooth(age, 15, 109)
      let tuck = timeline.envelope(.announce, 55, 145, 164, 191)
      let bound = smooth(age, 167, 201)
      let stay = (1 - smooth(h, 6, 26)) * (1 - smooth(age, 211, 259))
      // The small leading drop arrives first. Don't open the chest
      // until the heavier one disappears into it.
      let sip = timeline.envelope(.hit, 15, 17, 18, 21)
      let gulp = timeline.envelope(.hit, 21, 24, 26, 36)
      q.position.y = (0.34 * creep + 0.82 * bound) * stay + 0.16 * pinch - 0.11 * gulp
      q.position.x = -0.19 * creep * (1 - bound) * stay
      q.yaw = (0.31 * creep - 0.39 * bound) * stay - 0.22 * pinch
      q.tilt = (0.28 * tuck + 0.13 * bound) * stay + 0.24 * pinch - 0.16 * draw - 0.21 * gulp
      q.lift = 0.67 * bound * (1 - bound) * stay + 0.074 * pinch + 0.11 * gulp
      q.action.x = 0.32 * tuck * stay + 0.23 * pinch + 0.13 * sip
      q.action.y = 0.38 * draw + 0.62 * gulp
      q.flash = 0.09 * sip + 0.23 * gulp
    } else {
      let slack = timeline.envelope(.hit, 13, 19, 23, 36)
      q.position.y = 0.23 * draw - 0.09 * slack
      q.yaw = -0.23 * pinch + 0.14 * draw
      q.tilt = -0.17 * pinch + 0.21 * draw + 0.13 * slack
      q.lift = 0.08 * draw
      q.action.x = 0.19 * pinch + 0.33 * slack
      q.flash = 0.16 * pinch
    }
    applyStrike(&p, q, forward, casting, h)
  }
}

extension BattleInk {
  // Six longitudinal facets. Stretch along the throw, flatten on the floor.
  private mutating func wetClay(_ center: V, _ axis: V, _ view: V, _ size: V) {
    guard size.y > 0.001 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let tail = center - axis * size.z
    let nose = center + axis * (0.68 * size.z)
    let shade = C(0.13, 0.053, 0.028, 1)
    for i in 0..<6 {
      let a = Float(i) * .pi / 3
      let b = a + .pi / 3
      let edge = across * (size.x * cos(a)) + up * (size.y * sin(a))
      let next = across * (size.x * cos(b)) + up * (size.y * sin(b))
      let rim = center + edge
      let end = center + next
      let normal = cross(axis, next - edge)
      let key = max(0, sin((a + b) * 0.5))
      let color = C(0.21 + 0.23 * key, 0.082 + 0.14 * key, 0.036 + 0.061 * key, 1)
      let slope = dot(normal, edge)
      if dot(normal * size.z - axis * slope, view) > 0 {
        vertices.append(Vertex(position: tail, color: shade))
        vertices.append(Vertex(position: rim, color: color))
        vertices.append(Vertex(position: end, color: color))
      }
      if dot(normal * (0.68 * size.z) + axis * slope, view) > 0 {
        let gloss = i == 1 ? C(0.84, 0.56, 0.29, 1) : color
        vertices.append(Vertex(position: rim, color: gloss))
        vertices.append(Vertex(position: end, color: gloss))
        vertices.append(Vertex(position: nose, color: shade))
      }
    }
  }

  mutating func castMudShot(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let h = beat.impact
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let load = smooth(beat.age, 98, 155) * (1 - smooth(beat.age, 216, 258))
    let lift = smooth(beat.age, 145, 197)
    let mark = target - axis * (0.24 + beat.claySkid) + view * 0.14
    if h < 6 {
      let start = V(root.x, 0.068, root.z) + axis * (0.65 - 0.27 * lift) + up * (0.45 * lift)
      let u = max(0, h / 6)
      let t = min(1, u * (0.67 + 0.33 * u))
      let ball = start + (mark - start) * t + up * (0.75 * t * (1 - t))
      let mass = max(load, smooth(h, 0, 2))
      wetClay(ball, axis, view, V(0.18, 0.073 + 0.092 * lift, 0.22 + 0.21 * t) * mass)
      bend(axis, C(ball, mass * 0.48))
    }
    guard h >= 6, h < 36 else { return }
    // Most of the weight sheets straight down. Two smaller lobes skid
    // past the ankles, leaving long tapered tracks instead of a spray.
    for i in -1...1 {
      let k = Float(i)
      let u = min(1, (h - 6) / (i == 0 ? 7 : 10 + 2 * k))
      let drag = smooth(h, 13 + k, 23 + k)
      let fade = 1 - smooth(h, 23 + k * 2, 36)
      let reach = i == 0 ? -0.12 : 0.41 + 0.14 * k
      let path = axis * reach + across * (k * 0.42)
      let point = mark + path * (u + 0.48 * drag)
      let y = mark.y * (1 - u * u) + 0.047 * u * u + 0.53 * abs(k) * u * (1 - u)
      let foot = V(point.x, y, point.z)
      let radius: Float = i == 0 ? 0.18 : 0.083 * smooth(h, 6, 9)
      let size = V(
        1 + 0.31 * u, 1 - 0.78 * u * u,
        0.86 + 1.4 * drag + (i == 0 ? 1.42 * (1 - smooth(h, 6, 8)) : 0))
      wetClay(foot, axis, view, size * (radius * fade))
      if i == 0 { bend(axis, C(foot, 0.69 * fade)) }
    }
  }

  mutating func windSandTomb(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    let h = beat.impact
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(root.x, 0.04, root.z) + axis * 0.28
    let center = V(target.x, 0.042, target.z)
    let stamp = beat.timeline.envelope(.announce, 69, 80, 87, 118) * (1 - smooth(h, 0, 6))
    let close = smooth(h, 0, 10)
    let fall = smooth(h, 13, 29)
    let load = smooth(beat.age, 76, 173)
    let weight = max(load, close) * (1 - fall) * (1 - smooth(beat.age, 215, 260))
    guard weight > 0 || stamp > 0 else { return }
    bend(axis, C(foot, stamp), C(center, 0.68 * weight))
    // A broken dune with a long windward slope and steep lee. The three
    // crests feed in from the plant, overtaking one another as the pit shuts.
    for i in 0..<3 {
      let k = Float(i)
      let travel = max(smooth(beat.age, 76 + 19 * k, 132 + 22 * k), close)
      let strength = max(stamp * (i == 0 ? 1 : 0), weight * travel)
      guard strength > 0.003 else { continue }
      let hub = foot + (center - foot) * travel
      let spin = beat.running * 0.046 + 1.58 * close + k * 2.1
      let span = (0.16 + 0.76 * travel - 0.23 * load - 0.34 * close + 0.19 * fall)
      let base = C(0.43, 0.21, 0.061, strength)
      let sun = C(0.97, 0.73, 0.32, strength)
      let lee = C(0.69, 0.39, 0.12, strength)
      var outer = hub
      var ridge = hub
      var inner = hub
      for j in 0...9 {
        let t = Float(j) / 9
        let angle = spin + (1.34 + 0.29 * k) * t
        let radial = axis * cos(angle) + across * sin(angle)
        let crest = 4 * t * (1 - t) * strength
        let width = (0.12 + 0.13 * close) * crest
        let height = (0.09 + 0.036 * k + 0.32 * close) * crest * (0.6 + t)
        let line = hub + radial * (span + 0.17 * (1 - t))
        let a = line + radial * width
        let b = line + up * height
        let c = line - radial * (width * 0.51)
        if j > 0 {
          quad(outer, a, b, ridge, base, sun)
          quad(ridge, b, c, inner, lee, base)
        }
        outer = a
        ridge = b
        inner = c
      }
    }
  }

  mutating func drawLeechLife(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V, _ vertical: V
  ) {
    let h = beat.impact
    let mouth = root + axis * 0.32 + V(0, 0.53, 0) + view * 0.18
    let bite = target - axis * 0.23 + view * 0.24
    let open = smooth(beat.age, 156, 192) * (1 - smooth(beat.age, 211, 255))
    let snap = smooth(h, 0, 3)
    let grip = max(open, snap) * (1 - smooth(h, 7, 13))
    if grip > 0.001 {
      // Opposed, hooked tips close on a single point on the skin.
      let jaw = mouth + (bite - mouth) * snap
      let ivory = C(0.94, 0.93, 0.64, grip)
      for sign: Float in [-1, 1] {
        let out = vertical * sign
        let hinge = mouth + out * (0.093 * grip)
        let elbow = jaw + out * ((0.235 - 0.13 * snap) * grip) + axis * (0.17 - 0.29 * snap)
        let tip = jaw + axis * (0.31 * (1 - snap)) + out * (0.14 * (1 - snap))
        let edge = out * (0.047 * grip)
        quad(hinge, hinge + edge, elbow + edge, elbow, C(0.27, 0.36, 0.11, grip), ivory)
        quad(elbow, elbow + edge, tip, tip, ivory, ivory)
      }
    }
    guard h > 3, h < 23 else { return }
    // Both drops ride the same sagging thread. Draw it in behind the
    // second one so the release is visible at the victim first.
    let heavy = smooth(h, 10, 23)
    func thread(_ t: Float) -> V {
      let sag = 4 * t * (1 - t)
      return bite + (mouth - bite) * t - vertical * (0.15 * sag) + right * (0.05 * sag)
    }
    let tension = smooth(h, 3, 6) * (1 - smooth(h, 19, 23))
    var line = [V]()
    for j in 0...8 { line.append(thread(heavy + (1 - heavy) * Float(j) / 8)) }
    strip(
      line, Array(repeating: vertical * 0.018, count: line.count), C(0.52, 0.86, 0.21, tension), 1)
    for i in 0...1 {
      let t = i == 0 ? smooth(h, 5, 17) : heavy
      let swell = smooth(h, i == 0 ? 3 : 7, i == 0 ? 6 : 11) * (1 - smooth(t, 0.81, 1))
      guard swell > 0 else { continue }
      let radius = (i == 0 ? 0.065 : 0.104) * swell
      let bead = thread(t)
      let wing = right * radius
      let crown = vertical * radius
      let seed = C(0.96, 1, 0.55, 1)
      let rind = C(0.46, 0.81, 0.092, 1)
      quad(bead - wing, bead + crown, bead + wing, bead - crown, seed, rind)
      strip(
        [thread(max(0, t - 0.2)), bead, thread(min(1, t + 0.05))],
        [.zero, crown * 1.3, .zero], C(0.58, 1, 0.22, 0.65 * swell), 2)
    }
  }
}
