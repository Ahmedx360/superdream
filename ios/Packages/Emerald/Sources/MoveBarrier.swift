import simd

private func vault(_ t: Float, _ takeoff: Float, _ land: Float) -> Float {
  let u = min(1, max(0, (t - takeoff) / (land - takeoff)))
  return 4 * u * (1 - u)
}

// The prayer, leading palm and second palm line up with the guard in
// MedititeRig. Keep the feet down when the canopy pushes back on the arms.
private struct Ward {
  let age, set, reach, lock, give, brace, rise, release: Float

  init(_ beat: BattleBeat) {
    let t = beat.age
    age = t
    set = beat.timeline.envelope(.announce, 5, 35, 40, 63)
    reach = beat.timeline.envelope(.announce, 37, 65, 140, 189)
    lock = beat.timeline.envelope(.announce, 68, 86, 87, 104)
    give = beat.timeline.envelope(.announce, 86, 94, 96, 119)
    brace = beat.timeline.envelope(.announce, 97, 116, 123, 150)
    rise = smooth(t, 25, 52)
    release = smooth(t, 145, 191)
  }

  var pose: Pose {
    let breathe = sin((age - 102) * 0.11) * reach
    let open = vault(age, 148, 188)
    var p = Pose(position: .zero, yaw: -0.24 * set + 0.19 * reach - 0.24 * lock)
    p.yaw += 0.028 * breathe - 0.13 * open
    p.position.y = -0.095 * set + 0.12 * reach + 0.046 * lock - 0.105 * give
    p.position.x = 0.042 * set - 0.055 * reach + 0.031 * give
    p.tilt = 0.13 * set - 0.078 * reach + 0.14 * lock - 0.098 * give + 0.073 * open
    p.action.x = 0.20 * set + 0.057 * reach + 0.14 * give + 0.018 * breathe
    p.action.y = 0.62 * reach + 0.36 * lock - 0.22 * give
    p.action.z = 0.064 * set - 0.058 * reach + 0.071 * lock
    // Return the load through the opposite shoulder as the catches seat.
    p.yaw += 0.13 * brace
    p.position.y += 0.068 * brace
    p.tilt += 0.11 * brace
    p.action.y += 0.27 * brace
    p.action.z -= 0.055 * brace
    let foot = p.tilt < 0 ? Float(0.59) : 0.34
    p.lift = (0.32 * abs(sin(p.action.z)) + foot * abs(sin(p.tilt))) * (1 + 0.31 * p.action.x)
    p.flash = 0.21 * vault(age, 82, 100)
    return p
  }
}

// Samples before zero run back into the announcement. Samples after zero
// keep its exact last stance and carry the loose end of the swing through it.
// X is bind left, Z forward. Mirror X, bank and yaw together at the stage.
private struct Flail {
  let age, hit, faintLift, side: Float
  static let blow: Float = 8

  init(_ beat: BattleBeat) {
    side = beat.side
    age = beat.performanceAge
    hit = beat.missed ? 0 : max(0, beat.impact)
    faintLift = beat.knockout ? 0.57 * smooth(hit, 33, 78) : 0
  }

  func swing(_ h: Float) -> Pose {
    let a = age + min(0, h)
    let clock = MoveTimeline(age: a, hit: h)
    let load = clock.envelope(.announce, 3, 16, 18, 31)
    let left = smooth(a, 17, 43)
    let right = smooth(a, 48, 69)
    let first = vault(a, 17, 43)
    let second = vault(a, 48, 69)
    let slap = clock.envelope(.announce, 39, 43, 46, 54)
    let catchFin = clock.envelope(.announce, 65, 69, 72, 84)
    let wait = smooth(a, 73, 92)
    let shake = wait * sin((a - 85) * 0.18) * (1 - smooth(a, 93, 133))
    // The last wobble goes too far. Catch it low and wind across the
    // planted foot instead of oscillating in place until the HP write.
    let topple = clock.envelope(.announce, 126, 153, 157, 184)
    let gather = smooth(a, 156, 197)
    // On a long announcement the loaded tail kicks out once more. Rock
    // back onto the same fin so the last lunge can cut in at any point.
    let kick = vault(a, 96, 119)
    let drag = clock.envelope(.announce, 114, 119, 122, 138)
    let whip = clock.envelope(.announce, 96, 113, 118, 138)
    let t = h - Self.blow
    let u = min(1, max(0, h / Self.blow))
    let strike = u * u * (2 - u)
    let turn = smooth(h, 1, 10)
    let prepare = (1 - smooth(a, 211, 262)) * (1 - strike)
    let fly = vault(h, 0, Self.blow)
    let stop = clock.envelope(.hit, 8, 10, 11, 15)
    let back = vault(t, 5, 21)
    let stay = 1 - smooth(t, 5, 21)
    let skid = clock.envelope(.hit, 23, 29, 30, 36)
    let stumble = vault(h, 19, 30)
    let righting = vault(h, 30, 36)

    // Two unequal bounds. The head and tail exchange places in the air,
    // then the belly catches on the grass a beat before each reversal.
    let advance = 0.20 * left + 0.32 * right - 0.11 * load - 0.041 * shake
    let sway = -0.26 * left + 0.52 * right - 0.11 * wait + 0.055 * shake
    let twist = 0.44 * load - 1.02 * left + 2.18 * right - 0.39 * wait + 0.16 * shake
    let rock = 0.13 * load - 0.21 * left + 0.40 * right - 0.29 * wait - 0.15 * catchFin
    let sink = 0.21 * load + 0.23 * slap + 0.27 * catchFin + 0.13 * wait + 0.035 * shake
    let bank = 0.29 * first - 0.37 * second - 0.095 * right + 0.072 * shake
    var p = Pose(position: .zero, yaw: twist * prepare)
    p.yaw += (-0.58 * topple + 0.24 * gather) * prepare
    p.position.x = sway * prepare + 0.13 * fly - 0.10 * strike * stay
    p.position.x += side * (0.11 * back - 0.12 * stumble)
    // On the far mark turn the long tail into depth on both catches.
    if side < 0 {
      let pivot = clock.envelope(.hit, 14, 21, 26, 35)
      p.position.x += 0.28 * gather * prepare + 0.30 * pivot
      p.yaw -= 0.68 * gather * prepare + 0.74 * pivot
    }
    // Keep the rebound over the inside foot until the camera pulls out.
    // The short second step takes the remaining distance back to the mark.
    let retreat = 0.38 * stay + 0.62 * (1 - smooth(h, 23, 35))
    p.position.y = advance * prepare + 1.47 * strike * retreat + 0.095 * stop
    p.position.y -= (0.11 * topple + 0.14 * gather) * prepare
    p.position.x -= (0.23 * kick + 0.12 * drag) * prepare
    p.yaw -= 1.33 * whip * prepare
    p.yaw += 0.65 * vault(h, 0, 10) - 0.84 * smooth(t, -3, 3) * stay + 0.41 * back + 0.17 * skid
    p.tilt = (rock - 0.19 * first + 0.22 * second + 0.056 * shake) * prepare
    p.tilt += 0.24 * strike * (1 - smooth(t, 0, 3)) - 0.26 * fly - 0.32 * back + 0.045 * skid
    p.action.x = sink * prepare + 0.075 * strike * stay + 0.18 * stop + 0.20 * skid
    p.action.y = (0.58 * first + 0.83 * second) * prepare + turn * stay
    p.action.z = bank * prepare + 0.38 * fly - 0.20 * stop - 0.25 * back + 0.094 * skid
    p.action.z += (0.32 * topple - 0.08 * gather) * prepare
    p.tilt += (0.21 * topple - 0.13 * gather) * prepare
    p.action.x += (0.14 * gather + 0.09 * topple) * prepare
    p.yaw += 0.29 * stumble - 0.12 * righting
    p.action.z += 0.18 * stumble - 0.094 * righting
    p.tilt += 0.19 * stumble - 0.065 * righting
    p.tilt += (0.32 * kick + 0.12 * drag) * prepare
    p.action.x += 0.11 * drag * prepare
    p.action.z += 0.29 * kick * prepare
    p.lift = (0.235 * first + 0.32 * second + 0.16 * kick) * prepare + 0.30 * fly + 0.26 * back
    p.lift += 0.09 * strike * (1 - smooth(t, 0, 2))
    // Support the low fins of the Feebas and Luvdisc battle binds. Field
    // widens the mesh before rolling it, then pitches about the root.
    let span = 1 + 0.31 * p.action.x
    let pitch = sin(p.tilt) * span
    let roll = abs(sin(p.action.z)) * cos(p.tilt) * span
    let low = (1 - p.action.x) * cos(p.action.z) * cos(p.tilt)
    let nose = max(0.30 * pitch, 0.67 * pitch + 0.05 * roll - 0.14 * low)
    let tail = max(-0.39 * pitch, -0.61 * pitch - 0.038 * low)
    p.lift += max(nose, tail, 0.36 * roll + 0.02 * pitch - 0.044 * low)
    return p
  }

  func recoil(_ h: Float) -> Pose {
    let t = h - Self.blow
    guard t > 0 else { return Pose(position: .zero, yaw: 0) }
    let fold = smooth(t, 0, 2) * (1 - smooth(t, 3, 7))
    let toss = vault(t, 2, 13)
    let plant = smooth(t, 10, 13) * (1 - smooth(t, 15, 21))
    let hop = vault(t, 16, 27)
    let u = min(1, t / 9)
    let slide = u * (2 - u) - smooth(t, 10, 23)
    let shudder = vault(t, 0, 5) - 0.63 * vault(t, 5, 12)
    var p = Pose(position: V2(-side * 0.12 * slide + 0.032 * shudder, -0.18 * slide), yaw: 0)
    p.tilt = 0.12 * fold - 0.32 * toss + 0.15 * plant - 0.09 * hop
    p.yaw = -0.24 * fold - 0.48 * toss + 0.18 * plant + 0.073 * shudder
    p.action.x = 0.22 * fold + 0.19 * plant + 0.11 * vault(t, 25, 29)
    p.action.z = 0.25 * toss - 0.092 * plant + 0.071 * shudder
    p.lift = 0.32 * toss + 0.13 * hop + 0.07 * fold + 0.096 * plant
    p.flash = 0.41 * fold + 0.095 * toss
    return p
  }

  // Match Field's spread, bank, pitch and yaw in that order. BattleInk's
  // target socket skips spread and bank, even on the frame of maximum fold.
  func offset(_ p: Pose, _ axis: BattleInk.V, _ flank: BattleInk.V, bind: BattleInk.V? = nil)
    -> BattleInk.V
  {
    typealias V = BattleInk.V
    var point = V(0, 0.52, 0)
    if let bind {
      let span = 1 + 0.31 * p.action.x
      point = bind * V(span, 1 - p.action.x, span)
      point = simd_quatf(angle: p.action.z, axis: V(0, 0, 1)).act(point)
    }
    let lean = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
    let turn = simd_quatf(angle: p.yaw, axis: V(0, 1, 0))
    let v = turn.act(lean.act(point))
    return axis * (p.position.y + v.z) + flank * (p.position.x + v.x) + V(0, p.lift + v.y, 0)
  }
}

extension BattleBeat {
  func poseBarrier(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let delta: Pose
    switch move.rawValue {
    case "protect":
      guard casting, !missed else { return true }
      delta = Ward(self).pose
    case "flail":
      if !casting && missed { return true }
      let f = Flail(self)
      delta = casting ? f.swing(f.hit) : f.recoil(f.hit)
      if !casting && knockout {
        p.flash += smooth(impact, 32, 61)
        p.lift += f.faintLift
        p.scale *= 1 - smooth(impact, 50, 78)
      }
    default: return false
    }
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * (side * delta.position.x)
    p.yaw += side * delta.yaw
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.action += delta.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += delta.flash
    return true
  }
}

extension BattleInk {
  mutating func drawBarrier(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let flank = cross(V(0, 1, 0), axis) * beat.side
    switch beat.move.rawValue {
    case "protect":
      if !beat.missed { protect(Ward(beat), root, axis, flank, view) }
    case "flail":
      if !beat.missed { flail(Flail(beat), root, target, axis, flank, view) }
    default: return false
    }
    return true
  }

  // Two pyramids share an equator. Present only the outward faces because
  // the ink pass tests scene depth but does not write its own depth.
  private mutating func facet(
    _ foot: V, _ waist: V, _ tip: V, _ wide: V, _ deep: V, _ view: V,
    _ shadow: C, _ body: C, _ edge: C
  ) {
    let ring = [wide, deep, -wide, -deep]
    let orientation: Float = dot(cross(wide, deep), tip - foot) < 0 ? -1 : 1
    for i in 0..<4 {
      let a = waist + ring[i]
      let b = waist + ring[(i + 1) % 4]
      let color = i == 0 || i == 3 ? edge : body
      let x = Vertex(position: a, color: color)
      let y = Vertex(position: b, color: i < 2 ? body : shadow)
      if dot(cross(b - a, tip - a), view) * orientation > 0 {
        vertices.append(x)
        vertices.append(y)
        vertices.append(Vertex(position: tip, color: edge))
      }
      if dot(cross(b - a, foot - a), view) * orientation < 0 {
        vertices.append(y)
        vertices.append(x)
        vertices.append(Vertex(position: foot, color: shadow))
      }
    }
  }

  // Eight glass leaves grow from a planted rim. The overlap travels around
  // the dome as the aperture closes. At the click, a dent runs from the cap
  // down to the lip, where it turns into an outward shove through the grass.
  private mutating func protect(_ w: Ward, _ root: V, _ axis: V, _ flank: V, _ view: V) {
    let t = w.age
    guard t > 18, t < 191 else { return }
    let up = V(0, 1, 0)
    let planted = w.pose.position
    let base = V(root.x, 0, root.z) - axis * planted.y - flank * planted.x
    let load = vault(t, 18, 57)
    let out = smooth(t, 105, 131)
    let sweep = smooth(t, 149, 185)
    let reach = 0.39 + 0.29 * w.rise + 0.63 * out - 0.82 * sweep
    let front = base + axis * reach + up * 0.13
    let press = vault(t, 105, 131)
    let brush = vault(t, 149, 191)
    let weight = 0.30 * load + 0.55 * press + 0.22 * brush
    let sides = 0.22 * vault(t, 24, 65) + 0.37 * vault(t, 111, 140) + 0.16 * brush
    if weight + sides > 0 {
      let spread = flank * (0.35 + 0.26 * w.rise + 0.38 * out - 0.45 * sweep)
      let rim = front - axis * (0.19 + 0.22 * out)
      illuminate(Impact(tint: C(0.065, 0.81, 0.57, 1)))
      bend(
        brush > 0 ? -axis : axis, C(front, weight), C(rim + spread, sides),
        C(rim - spread, sides))
    }

    // Follow the leading palm. The second push sets the convex face out
    // ahead of the body, then the opening petals curl in at the feet.
    let push = 0.09 * smooth(t, 36, 64) + 0.11 * w.brace
    let advance = axis * (push * (1 - smooth(t, 176, 191)))
    let center = base + advance
    let gleam = smooth(t, 52, 78) * (1 - smooth(t, 145, 173))
    let sweepAngle = (t - 86) * 0.052
    let curl = 0.18 * smooth(t, 144, 180)
    let twist = 0.31 * w.rise + 0.44 * smooth(t, 41, 90) - 0.12 * w.give + 0.86 * w.release
    let step = Float.pi / 4
    func radial(_ angle: Float) -> V { axis * cos(angle) + flank * sin(angle) }
    // Draw the far half first. Keep the central panes clear over the eyes.
    let order = (0..<8).sorted {
      dot(radial(Float($0) * step + twist), view) < dot(radial(Float($1) * step + twist), view)
    }
    for i in order {
      let angle = Float(i) * step
      let lag = 0.5 - 0.5 * cos(angle)
      let seed = smooth(t, 18 + 9 * lag, 38 + 9 * lag)
      let lift = smooth(t, 33 + 15 * lag, 82 + 4 * lag)
      let fold = smooth(t, 142 + 16 * lag, 175 + 12 * lag)
      let opacity = seed * (1 - smooth(t, 167 + 9 * lag, 182 + 9 * lag))
      guard opacity > 0.001 else { continue }
      let open = lift * (1 - fold)
      let height = 0.036 * seed + 0.964 * open
      let alpha = 1 - 0.74 * smooth(dot(radial(angle + twist), view), 0.28, 0.91)
      let scale = (0.51 + 0.49 * w.rise) * (1 + 0.11 * fold)
      let seam = angle + twist
      // A curved cross section with a folded bevel on the advancing edge.
      // The intermediate stations make a pointed arch as the leaf unfolds.
      func row(_ v: Float, rim: Float) -> [Vertex] {
        var line = [Vertex]()
        line.reserveCapacity(7)
        for k: Float in [-1, -0.92, -0.47, 0, 0.47, 0.92, 1] {
          let edge = abs(k)
          let u = height * v * (1 - 0.32 * (1 - open) * edge)
          let arc = -0.78 + 2.27 * u
          let a = seam + 0.389 * k + (u - 0.5) * (0.57 + 0.52 * fold)
          let dir = radial(a)
          let n = dir * cos(arc) + up * sin(arc)
          let wave = 1 - smooth(abs(t - 86 - 29 * (1 - u)), 0, 7)
          let caustic = 1 - smooth(abs(t - 126 - 12 * sin(a) + 10 * u), 0, 6)
          // A narrow reflection crosses the bevels on a bias. Keep the
          // opposite wall quiet so the palms show through the moving glass.
          let reflection = cos(a - sweepAngle + 1.65 * (u - 0.5))
          let glint = gleam * smooth(reflection, 0.88, 1) * vault(u, 0.06, 0.98)
          let grazing = 1 - smooth(abs(dot(n, view)), 0.02, 0.56)
          let bevel: Float = edge == 0.92 ? 1 : 0
          let ridge = (0.023 * bevel + 0.024 * rim) * min(1, cos(arc) * 4)
          let pulse = 0.079 * wave - 0.045 * w.give + 0.026 * sin(6 * u + t * 0.073)
          let hem = 1 - smooth(u, 0, 0.28)
          let r = (1.14 * cos(arc) - 0.10 * hem) * scale + 0.074 * v * fold
          let y = 0.865 + 1.11 * sin(arc) - 0.09 * w.give * u + 0.046 * hem
          let radius = axis * ((0.86 - curl) * cos(a)) + flank * ((0.925 - curl) * sin(a))
          // Anchor the hem at the original footprint as the shoulder
          // presses the upper part of the shield out into the lane.
          let p = center - advance * hem + radius * r + up * y + n * (ridge + pulse * u)
          let shine = 0.38 * grazing + 0.47 * wave + 0.33 * caustic + 0.69 * glint
          let glass = V(0.012, 0.39 + 0.42 * u, 0.42 + 0.25 * (1 - u))
          var color = glass + V(0.64, 0.48, 0.39) * shine
          var coverage = (0.12 + 0.45 * grazing + 0.26 * wave + 0.16 * caustic) * alpha
          coverage += 0.29 * glint
          if edge == 1 {
            color = V(0.008, 0.32, 0.32) + V(0.29, 0.61, 0.46) * shine
            coverage = 0.70 * alpha
          } else if bevel > 0 {
            color = V(0.30, 1, 0.70) + V(0.77, 0.14, 0.42) * shine
            coverage = (k > 0 ? 0.97 : 0.46) * (0.18 + 0.82 * alpha) + 0.52 * glint
          }
          if rim > 0 {
            color = V(0.71 + 0.29 * wave, 1, 0.66 + 0.25 * u)
            coverage = 0.94
          }
          line.append(Vertex(position: p, color: C(color, min(1, coverage) * opacity)))
        }
        return line
      }
      let count = 15
      var last = row(0, rim: 1)
      for j in 1...count {
        let v = 0.024 + 0.946 * Float(j - 1) / Float(count - 2)
        let next = j == count ? row(1, rim: 1) : row(v, rim: 0)
        for k in 0..<6 {
          vertices.append(contentsOf: [
            last[k], last[k + 1], next[k], next[k],
            last[k + 1], next[k + 1],
          ])
        }
        last = next
      }
      // Each moving tip carries a lozenge. At full closure their long axes
      // turn horizontal and the eight points seat around a single keystone.
      let point = last[3].position
      let arc = -0.78 + 2.27 * height
      let dir = radial(seam + (height - 0.5) * (0.57 + 0.52 * fold))
      let size = opacity * (0.044 + 0.024 * sin(.pi * open))
      let long = (up * cos(arc) - dir * sin(arc)) * (1.79 * size)
      let wide = cross(dir, up) * size
      let deep = (dir * cos(arc) + up * sin(arc)) * (0.64 * size)
      facet(
        point - long, point, point + long, wide, deep, view,
        C(0.01, 0.32, 0.25, opacity), C(0.63, 1, 0.32, opacity), C(1, 1, 0.82, opacity))

      // A catch rides down the convex face of each leaf with the pulse.
      // Its wings unfold into the neighboring bevels and fold back against
      // the pin before the leaf can open. Keep the latch below eye level.
      let engage = smooth(t, 86, 107)
      let unlock = smooth(t, 130 + 6 * lag, 145 + 7 * lag)
      let pin = smooth(t, 86, 93) * (1 - unlock)
      if pin > 0.001 {
        let v = 0.97 - 0.74 * engage + 0.13 * unlock
        let anchor = row(v, rim: 0)[3].position
        let extend = smooth(t, 92, 111) * (1 - unlock)
        let high = row(v + 0.12 * extend, rim: 0)
        let low = row(v + 0.058 * extend, rim: 0)
        let local = radial(seam + 0.57 * (v - 0.5))
        let normal = normalize(local + up * sin(2.27 * v - 0.78))
        let rail = cross(up, local)
        let stem = cross(normal, rail)
        let hub = anchor + normal * (0.042 * pin)
        let light = C(0.89, 1, 0.57, pin)
        let jade = C(0.012, 0.48, 0.36, 0.86 * pin)
        let flare = C(0.95, 1, 0.91, pin)
        if extend > 0.01 {
          for sign in [-1, 1] {
            let wing = high[3 + 2 * sign].position - anchor
            let elbow = low[3 + sign].position - anchor
            let ridge = hub + elbow * extend + normal * (0.035 * extend)
            let end = hub + wing * extend
            let bevel = stem * (0.031 * extend)
            quad(hub - bevel, ridge - bevel, ridge, hub, jade, light)
            quad(hub, ridge, ridge + bevel, hub + bevel, light, jade)
            vertices.append(Vertex(position: ridge - bevel, color: jade))
            vertices.append(Vertex(position: end, color: flare))
            vertices.append(Vertex(position: ridge + bevel, color: light))
          }
        }
        let key = stem * (0.102 * pin)
        facet(
          hub - key, hub, hub + key, rail * (0.056 * pin), normal * (0.038 * pin),
          view, jade, light, flare)
      }
    }
    let clasp = smooth(t, 77, 86) * (1 - smooth(t, 142, 156))
    if clasp > 0 {
      let pin = center + up * (1.99 - 0.09 * w.give + 0.082 * (1 - clasp))
      let long = up * (0.116 * clasp)
      let radius = (0.082 + 0.055 * w.lock) * clasp
      facet(
        pin - long, pin, pin + long, radial(twist) * radius,
        radial(twist + .pi / 2) * radius, view,
        C(0.06, 0.60, 0.53, clasp), C(0.88, 1, 0.39, clasp), C(1, 1, 0.93, clasp))
    }
  }

  private mutating func flail(
    _ f: Flail, _ root: V, _ target: V, _ axis: V, _ flank: V, _ view: V
  ) {
    let h = f.hit
    guard h < 37, h > 0 || (f.age > 16 && f.age < 138) else { return }
    let t = h - Flail.blow
    let up = V(0, 1, 0)
    let base = root - f.offset(f.swing(h), axis, flank, bind: .zero)
    let mark = target - f.offset(f.recoil(h), -axis, -flank) - up * f.faintLift
    let orange = C(1, 0.35, 0.046, 1)
    let nose = V(-0.03, 0.59, 0.63)
    // The marks in Encounter are 2.6 tiles apart. Rebuild the nose at
    // collision from the stationary mark so the flash stays behind.
    let contact = mark + f.offset(f.swing(Flail.blow), axis, flank, bind: nose) - axis * 2.6
    let impulse = normalize(axis - up * 0.24 - flank * 0.34)
    if t >= 0 && t < 28 {
      illuminate(Impact(source: C(contact, t + 1), impulse: C(impulse, 1.02), tint: orange))
    } else {
      illuminate(Impact(tint: orange))
    }

    func foot(_ p: Pose, _ origin: V, _ sign: Float) -> V {
      let pos = origin + (axis * p.position.y + flank * p.position.x) * sign
      return V(pos.x, 0.058, pos.z)
    }
    // Keep the gouges at their launch positions, even when the HP write
    // interrupts a spray of clippings.
    for land: Float in [43, 69, 119] where f.age >= land {
      let since = f.age - land + h
      guard since < 19 else { continue }
      let dir = normalize(-axis + flank * (land == 69 ? 1.6 : -1.4))
      let patch = foot(f.swing(land - f.age), base, 1) + dir * 0.21
      flailSod(since, patch, dir, view, land == 69 ? 1 : 0.76)
      bend(dir, C(patch + dir * (0.043 * since), 0.52 * vault(since, 0, 13)))
    }
    let rush = vault(h, 0, 14)
    if rush > 0 {
      let front = foot(f.swing(h), base, 1) + axis * (0.14 + 0.71 * smooth(h, 1, 14))
      bend(axis, C(front, 0.65 * rush), C(front - axis * 0.34 - flank * 0.46, 0.34 * rush))
    }
    if t >= 2 {
      let spin = normalize(flank - axis * 0.44)
      let heel = foot(f.swing(10), base, 1) + spin * 0.24
      flailSod(t - 2, heel, spin, view, 0.78)
    }
    if t >= 13 {
      let skid = foot(f.recoil(21), mark, -1)
      let dir = normalize(axis - flank * 0.36)
      flailSod(t - 13, skid, dir, view, 0.91)
      bend(dir, C(skid, 0.49 * vault(t, 13, 21)))
    }
    if t >= 21 {
      let heel = foot(f.swing(29), base, 1) - axis * 0.18
      flailSod(t - 21, heel, -axis, view, 0.46)
      bend(-axis, C(heel, 0.42 * vault(t, 21, 29)))
    }
    let throwHead = vault(f.age, 16, 54) + vault(f.age, 48, 82) + 0.79 * vault(f.age, 96, 132)
    let swing = throwHead * (1 - smooth(h, 0, 5)) + vault(h, 0, 16)
    let rebound = vault(t, 4, 20)
    let power = min(1, swing + 0.65 * rebound)
    if power > 0.001 {
      // The two edges run in opposite directions as the body whips round.
      // The short one tears loose early. The longer one ends at the nose.
      finWake(f, base, axis, flank, V(0, 0.72, -0.68), power, tail: true)
      finWake(f, base, axis, flank, nose, power, tail: false)
    }
    if t >= 0 { flailSnap(t, contact, axis, flank, view) }
  }

  private mutating func finWake(
    _ f: Flail, _ base: V, _ axis: V, _ flank: V, _ bind: V, _ power: Float, tail: Bool
  ) {
    let span = min(tail ? 9 : 13, f.hit + max(0, f.age - 3))
    let tip = tail ? V(-0.12, -0.10, -0.26) : V(-0.14, 0.25, 0.22)
    // Parameterize by actual travel. A planted pause between turns should
    // add neither width nor a stack of faces folded onto a single point.
    var path = [(pose: Pose, bind: V, point: V, travel: Float)]()
    var travel: Float = 0
    for j in 0...26 {
      let p = f.swing(f.hit - (1 - Float(j) / 26) * span)
      // The back fin also bends at its base before the torso banks.
      let wag = tail ? p.action.z : 0
      let socket = V(-bind.z * sin(wag) + bind.x, bind.y, bind.z * cos(wag))
      let point = base + f.offset(p, axis, flank, bind: socket)
      if let last = path.last {
        let stride = distance(last.point, point)
        guard stride > 0.001 else { continue }
        travel += stride
      }
      path.append((p, socket, point, travel))
    }
    guard travel > 0.015, path.count > 2 else { return }
    let strength = power * smooth(travel, 0.015, 0.53)
    var previous = [Vertex]()
    for (p, socket, point, d) in path {
      let u = d / travel
      let taper = 6.75 * u * u * (1 - u)
      let width = taper * strength
      let ridge = socket + (tip * 0.65 - V(0.11, 0, 0)) * width
      let edge = socket + tip * width
      let split = 0.17 + 0.27 * vault(u, 0.08, 0.79)
      let spur = edge + tip * (split * width)
      let lip = spur + (tip * 0.13 - V(0.031, 0, 0)) * width
      let fade = strength * smooth(u, 0, 0.56)
      let lo = C(0.56, 0.024, 0.034, 0.26 * fade)
      let mid = tail ? C(1, 0.34, 0.02, 0.77 * fade) : C(1, 0.17, 0.046, 0.89 * fade)
      let hi = C(1, 0.87, 0.34, fade)
      func sample(_ v: V, _ color: C) -> Vertex {
        let pt = base + f.offset(p, axis, flank, bind: v)
        return Vertex(position: pt, color: color)
      }
      let row = [
        Vertex(position: point, color: lo), sample(ridge, mid), sample(edge, hi),
        sample(spur, mid), sample(lip, C(1, 1, 0.86, fade)),
      ]
      if !previous.isEmpty {
        for i in [0, 1, 3] {
          if previous[i].position != previous[i + 1].position {
            vertices.append(contentsOf: [previous[i], previous[i + 1], row[i]])
          }
          if row[i].position != row[i + 1].position {
            vertices.append(contentsOf: [row[i], previous[i + 1], row[i + 1]])
          }
        }
      }
      previous = row
    }
  }

  // One off-center blow. A crown of compressed air opens across the line
  // of travel, breaks at the knuckles and sheds its hot tips under gravity.
  private mutating func flailSnap(_ t: Float, _ hit: V, _ axis: V, _ flank: V, _ view: V) {
    guard t < 19 else { return }
    let up = V(0, 1, 0)
    let along = normalize(axis + flank * 0.54)
    let normal = normalize(axis * 0.54 - flank)
    for i in 0..<15 {
      let k = Float(i)
      let a = 2.4 * k + 0.19
      let speed = 0.5 + 0.5 * sin(3.71 * k)
      let age = t - (i < 7 ? 0 : 0.19 * (k - 6))
      guard age >= 0 else { continue }
      let open = smooth(age, -1.5, 3.5)
      let tear = smooth(age, 2 + speed, 9)
      let fade = 1 - smooth(age, 6, 12 + 5 * speed)
      let radial = up * cos(a) + along * sin(a)
      let forward = 0.48 - 0.84 * sin(k * 5.13)
      let ray = normalize(radial + normal * forward)
      let tangent = along * cos(a) - up * sin(a)
      let across = cross(ray, tangent)
      let length = (0.65 + 0.56 * speed) * (0.28 + 0.72 * open)
      let throwOut = 0.072 * max(0, age - 4)
      let fall = 0.006 * age * age
      let pos = hit + ray * (length * (0.42 + 0.58 * tear) + throwOut) - up * fall
      let strength = fade * smooth(pos.y, 0.035, 0.22)
      guard strength > 0.001 else { continue }
      let roll = age * (0.11 + speed * 0.38)
      let side = tangent * cos(roll) + across * sin(roll)
      let size = (0.058 + 0.064 * speed) * strength * (1 - 0.64 * tear)
      let head = ray * (0.59 * length * (1 - tear) + 0.125 * tear) + side * size
      let heel = ray * ((0.40 * length + throwOut) * (1 - tear) + 0.09 * tear)
      let clearance = min(1, (pos.y - 0.024) / max(0.01, abs(head.y), abs(heel.y), size))
      let width = side * (size * clearance)
      let depth = cross(ray, width) * 0.76
      facet(
        pos - heel * clearance, pos, pos + head * clearance, width, depth, view,
        C(0.88, 0.068, 0.017, strength), C(1, 0.57, 0.018, strength), C(1, 1, 0.82, strength))
    }
  }

  private mutating func flailSod(_ t: Float, _ patch: V, _ dir: V, _ view: V, _ power: Float) {
    guard ground.sod else { return }
    let up = V(0, 1, 0)
    let across = cross(dir, up)
    for i in 0..<12 {
      let k = Float(i)
      let age = t - 1.6 * abs(sin(5.71 * k))
      let u = age / (power * (13 + 4 * cos(k)))
      guard u > 0, u < 1 else { continue }
      let fan = sin(2.4 * k)
      let soil = i.isMultiple(of: 3)
      let drift = u * (1.55 - 0.55 * u) * power
      let height = (soil ? 0.18 : 0.31 + 0.16 * fan) * power * (4 * u * (1 - u))
      let p =
        patch + dir * (drift * (0.72 + 0.36 * cos(2.4 * k)))
        + across * (fan * (0.16 + 0.48 * drift)) + up * height
      let roll = k + age * (0.38 + 0.27 * fan)
      let fade = smooth(u, 0, 0.14) * (1 - smooth(u, 0.61, 1))
      let size = min(p.y * 0.81, (soil ? 0.063 : 0.115) * power * fade)
      let stem = (dir * cos(roll) + up * sin(roll)) * size
      let wing = across * (size * (soil ? 0.69 : 0.29))
      let rib = (up * cos(roll) - dir * sin(roll)) * size * 0.32
      let dark = soil ? C(0.19, 0.063, 0.018, fade) : C(0.046, 0.22, 0.045, fade)
      let light = soil ? C(0.77, 0.45, 0.16, fade) : C(0.81, 0.94, 0.14, fade)
      facet(p - stem * 0.68, p, p + stem, wing, rib, view, dark, (dark + light) * 0.5, light)
    }
  }
}
