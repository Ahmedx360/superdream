import simd

// Announcement time stops at the HP write. Finish the tunnel or the
// weight transfer from that exact sample, even on an early result.
private let breach: Float = 7
private let lowPress: Float = 5
private let highPress = lowPress + 4
private let shove = highPress + 4

private func boundArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  fileprivate var submergeFaintLift: Float {
    knockout && !missed ? 0.57 * smooth(impact, 33, 78) : 0
  }

  func poseSubmerge(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let delta: Pose
    switch move.rawValue {
    case "dig": delta = casting ? burrow(h) : uprooted(h)
    case "strength": delta = casting ? heave(h) : pushed(h)
    default: return false
    }
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.lift += delta.lift
    p.scale *= delta.scale
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.action += delta.action
    p.flash += delta.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += submergeFaintLift
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  // Give the dive room during the fast opening of the announcement.
  // Keep the miss on its own clock so the stumble meets the dodge.
  fileprivate var spadeTime: Float { missed ? performanceAge : performanceAge / 1.65 }

  // Two rakes on opposite feet. Spring over the lip, tuck the head
  // and turn the heels over it. The floor clips the diving silhouette.
  fileprivate func burrow(_ h: Float) -> Pose {
    let t = spadeTime
    let spade = MoveTimeline(age: t, hit: h)
    let first = spade.envelope(.announce, 2, 13, 15, 22)
    let second = spade.envelope(.announce, 16, 24, 25, 32)
    let rock = first - second
    var p = Pose(
      position: V2(side * 0.072 * rock, 0.12 * second - 0.083 * first),
      yaw: side * 0.29 * rock)
    p.action.x = 0.19 * first + 0.26 * second
    p.tilt = 0.18 * first + 0.24 * second
    p.action.z = -side * 0.094 * rock
    p.lift = p.tilt * 0.29 + abs(p.action.z) * 0.21
    if missed {
      // BattleBeat.apply blends the miss back to rest but doesn't blend scale.
      let stumble = timeline.envelope(.announce, 27, 76, 83, 127)
      p.position.y += 1.17 * stumble
      p.tilt += 0.36 * stumble
      p.lift += 0.23 * boundArc(t, 27, 76) + 0.115 * stumble
      return p
    }

    let dive = spade.envelope(.announce, 24, 40, 46, 57)
    let down = smooth(t, 32, 48)
    let age = performanceAge
    let tunnel = smooth(age, 74, 205)
    let retreat = smooth(age, 206, 235)
    let crawl = tunnel * (1 - retreat)
    let bend = sin(tunnel * 2 * .pi)
    let home = smooth(age, 230, 248)
    let hidden = smooth(t, 40, 49) * (1 - smooth(age, 230, 238))
    let settle = timeline.envelope(.announce, 247, 253, 254, 262)
    p.position.y += 0.59 * smooth(t, 25, 47) * (1 - home)
    p.position.y += 1.15 * crawl
    p.position.x += side * (0.36 * bend * (1 - retreat) - 0.12 * crawl)
    p.yaw += side * (0.22 * dive - 0.32 * boundArc(age, 235, 252))
    p.tilt += 1.77 * dive - 0.28 * boundArc(age, 235, 252) + 0.13 * settle
    p.action.x += 0.12 * dive + 0.18 * settle
    p.action.y = 0.76 * dive
    p.lift += 0.41 * boundArc(t, 25, 43) - 0.89 * down * (1 - smooth(age, 231, 241))
    // Once the tail clears, remove its ground shadow and let the lens
    // track the moving hummock instead of looking below the meadow.
    p.scale = 1 - hidden
    p.lift += 0.80 * timeline.envelope(.announce, 81, 101, 222, 230)
    p.lift += 0.22 * boundArc(age, 237, 252) + 0.04 * settle

    // Straighten below ground, then drive up through the near edge of
    // the opponent's stance. Carry the ascent into a long banking return.
    let dig = smooth(h, 0, 4)
    let rise = smooth(h, 3, 8.5)
    let out = smooth(h, 3, 5.75)
    let turn = smooth(h, 4, 10)
    let stay = 1 - smooth(h, 12, 31)
    let arc = boundArc(h, 9, 31)
    let land = smooth(h, 28, 31) * (1 - smooth(h, 32, 37))
    let thrust = dig * stay
    p.position.y = p.position.y * (1 - dig) + (1.74 + 0.15 * rise) * thrust
    p.position.x = p.position.x * (1 - dig) - side * (0.12 * thrust + 0.36 * arc)
    p.scale = p.scale * (1 - dig) + out
    p.lift = p.lift * (1 - dig) - 0.98 * dig * (1 - rise)
    p.lift += 0.32 * boundArc(h, 6, 17) + 0.28 * arc + 0.046 * land
    p.tilt =
      p.tilt * (1 - dig) + thrust * (0.38 - 0.76 * turn + 0.22 * smooth(h, 11, 19)) + 0.12 * land
    p.yaw = p.yaw * (1 - dig) + side * ((0.56 - 1.13 * turn) * thrust + 0.29 * arc)
    p.action *= 1 - dig
    p.action.x += 0.22 * dig * (1 - rise) + 0.21 * land
    p.action.y += 0.95 * rise * (1 - smooth(h, 10, 19))
    p.action.z += side * (0.16 * arc - 0.11 * thrust)
    return p
  }

  fileprivate func uprooted(_ h: Float) -> Pose {
    let t = h - breach
    let spring = boundArc(t, 0, 15)
    let snap = smooth(t, 0, 2) * (1 - smooth(t, 2, 7))
    let tip = smooth(t, 1, 6) * (1 - smooth(t, 8, 15))
    let catchFoot = smooth(t, 12, 15) * (1 - smooth(t, 16, 21))
    let step = boundArc(t, 17, 27)
    let travel = (smooth(t, 0, 13) + 0.13 * smooth(t, 13, 17)) * (1 - smooth(t, 17, 27))
    var p = Pose(position: V2(0.18 * side, -0.41) * travel, yaw: side * (0.49 * tip - 0.15 * step))
    p.lift = 0.61 * spring + 0.068 * catchFoot + 0.13 * step
    p.tilt = 0.15 * snap - 0.48 * tip + 0.16 * catchFoot - 0.08 * step
    p.action.x = 0.22 * snap + 0.27 * catchFoot + 0.11 * boundArc(t, 25, 30)
    p.action.z = side * (0.29 * spring - 0.076 * catchFoot)
    p.flash = 0.42 * snap
    return p
  }

  // Open the chest, then bring the load down into the planted leg.
  // The hands and hips must reach the bottom together at the HP edge.
  fileprivate var hoist: Float {
    missed
      ? timeline.envelope(.announce, 58, 83, 86, 113)
      : timeline.envelope(.announce, 61, 124, 134, 187)
  }
  fileprivate var braceLoad: Float {
    missed ? 0 : timeline.envelope(.announce, 134, 196, 211, 247)
  }

  // Wind over the back heel, plant the other foot and sink under the
  // weight. Drive low, roll across the hips, then square both shoulders.
  fileprivate func heave(_ h: Float) -> Pose {
    let t = performanceAge
    let set = timeline.envelope(.announce, 2, 21, 23, 38)
    let stride = smooth(t, 22, 55) * (1 - smooth(t, 211, 261))
    let stamp = timeline.envelope(.announce, 46, 55, 58, 71)
    let drive = smooth(h, 0, lowPress)
    let turn = smooth(h, lowPress, highPress)
    let push = smooth(h, highPress, shove)
    let delay = 1 - drive
    let check = boundArc(h, lowPress, highPress)
    let lock = 1 - smooth(h, shove + 3, 31)
    let lean = (0.21 * drive - 0.27 * turn + 0.36 * push) * lock
    let roll = (drive - 2 * turn + push) * lock
    let hop = boundArc(h, 16, 31)
    let land = smooth(h, 28, 31) * (1 - smooth(h, 32, 37))
    let sink = (0.22 * set + 0.19 * stride + 0.13 * stamp + 0.12 * braceLoad) * delay
    let wind = (0.29 * set - 0.53 * stride + 0.47 * hoist - 0.10 * braceLoad) * delay
    var p = Pose(position: .zero, yaw: side * (wind + 0.40 * roll - 0.19 * hop))
    p.position.y = (0.84 * stride - 0.16 * set + 0.11 * hoist - 0.12 * braceLoad) * delay
    p.position.y += (1.32 * drive + 0.12 * turn + 0.29 * push - 0.046 * check) * lock
    p.position.x = side * (0.22 * wind - 0.11 * roll + 0.19 * hop)
    p.tilt = 0.58 * sink + lean - 0.056 * check - 0.17 * hop + 0.11 * land - 0.22 * hoist * delay
    p.action.x = sink + 0.23 * max(0, roll) + 0.047 * check + 0.14 * push * lock + 0.21 * land
    p.action.x -= 0.13 * hoist * delay
    p.action.y = (drive - 0.09 * check) * lock
    p.action.z = side * (0.13 * roll - 0.13 * wind + 0.061 * hop)
    p.lift = max(0.27 * p.tilt, -0.22 * p.tilt) + 0.26 * abs(p.action.z)
    p.lift += 0.12 * boundArc(t, 22, 55) * delay + 0.036 * boundArc(h, 0, lowPress)
    p.lift += 0.105 * (turn - push) + 0.245 * hop
    return p
  }

  fileprivate func pushed(_ h: Float) -> Pose {
    let a = h - lowPress
    let b = h - highPress
    let t = h - shove
    let low = boundArc(a, 0, 5)
    let high = smooth(a, 1, 5) * (1 - smooth(t, 0, 4))
    let crush = smooth(t, 0, 1.5) * (1 - smooth(t, 2, 6))
    let fling = smooth(t, 1, 5) * (1 - smooth(t, 6, 10))
    let skate = min(1, max(0, t / 12))
    let carry = 0.12 * smooth(a, 0, 4) + 0.15 * smooth(b, 0, 4) + 0.54 * skate * (2 - skate)
    let land = smooth(t, 7, 10) * (1 - smooth(t, 11, 16))
    let back = boundArc(t, 12, 22)
    let twist = low - high
    var p = Pose(
      position: V2(side * (0.13 * twist - 0.084 * fling), -carry * (1 - smooth(t, 12, 22))),
      yaw: side * (-0.36 * twist + 0.22 * fling - 0.14 * back))
    p.tilt = 0.18 * low - 0.21 * high + 0.12 * crush - 0.42 * fling + 0.18 * land
    p.lift = 0.052 * low + 0.23 * high + 0.36 * boundArc(t, 0, 10) + 0.064 * land + 0.12 * back
    p.action.x = 0.17 * low + 0.12 * high + 0.29 * crush + 0.25 * land + 0.11 * boundArc(t, 19, 24)
    p.action.z = side * (0.18 * twist - 0.12 * fling)
    p.flash = 0.16 * low + 0.21 * boundArc(b, 0, 5) + 0.42 * crush
    return p
  }
}

// Local +X is the fighter's left. The renderer supplies a translated root
// and a pitched, yawed chest at y = .52, both including the .012 floor bias.
extension Pose {
  fileprivate func submergeOffset(_ axis: BattleInk.V, _ socket: BattleInk.V = .zero) -> BattleInk.V
  {
    typealias V = BattleInk.V
    let up = V(0, 1, 0)
    let pitch = simd_quatf(angle: tilt, axis: V(1, 0, 0))
    let turn = simd_quatf(angle: yaw, axis: up)
    let q = turn.act(pitch.act(socket * scale))
    return axis * (position.y + q.z) + cross(up, axis) * (position.x + q.x) + up * (lift + q.y)
  }
}

extension BattleInk {
  mutating func drawSubmerge(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "dig":
      if !beat.missed { excavate(beat, root, target, axis, view) }
    case "strength":
      if !beat.missed { strongArm(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // Ink reads scene depth but doesn't write it. Cull the rear facets of
  // each solid and draw overlapping volumes in order from far to near.
  private struct Rim {
    let p, x, y, dye: V

    init(_ p: V, _ x: V, _ y: V, _ dye: V) {
      self.p = p
      self.x = x
      self.y = y
      self.dye = dye
    }
  }

  private mutating func cutFaces(_ rings: [Rim], _ view: V, _ alpha: Float = 1, sides: Int = 6) {
    let sun = V(0.39, 0.83, -0.40)
    var x: Float = 1
    var y: Float = 0
    for i in 1...sides {
      let angle = 2 * Float.pi * Float(i % sides) / Float(sides)
      let u = cos(angle)
      let v = sin(angle)
      var lo = rings[0]
      var a = lo.p + lo.x * x + lo.y * y
      var b = lo.p + lo.x * u + lo.y * v
      for hi in rings.dropFirst() {
        let c = hi.p + hi.x * u + hi.y * v
        let d = hi.p + hi.x * x + hi.y * y
        defer {
          lo = hi
          a = d
          b = c
        }
        let n = cross(c - a, d - b)
        let sign: Float = dot(n, (a - lo.p) + (c - hi.p)) < 0 ? -1 : 1
        guard dot(n, view) * sign > 0, length_squared(n) > 1e-16 else { continue }
        let normal = normalize(n) * sign
        let light = 0.59 + 0.37 * max(0, dot(normal, sun)) + 0.12 * normal.y
        let from = C(lo.dye * light, alpha)
        let to = C(hi.dye * light, alpha)
        if a != b && c != d {
          quad(a, b, c, d, from, to)
        } else {
          vertices.append(Vertex(position: a, color: from))
          vertices.append(Vertex(position: c, color: to))
          vertices.append(
            a == b ? Vertex(position: d, color: to) : Vertex(position: b, color: from))
        }
      }
      x = u
      y = v
    }
  }

  // A plug of turf tears into irregular wedges. The cut soil faces in,
  // the grassy backs hinge on their outside edges. Pin each hinge to
  // the ground even when the slab is kicked almost upright.
  private mutating func digMouth(
    _ floor: V, _ axis: V, _ view: V, _ open: Float, _ kick: Float
  ) {
    guard open > 0.003 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let base = floor + up * 0.023
    let fade = smooth(open, 0, 0.31)
    let size = 0.50 * open
    let count = 15
    let edgeRays = (0..<count).map { i -> V in
      let k = Float(i)
      let a = (k + 0.14 * sin(k * 3.62)) * (2 * .pi / Float(count))
      return (axis * cos(a) + left * (0.89 * sin(a))) * (size * (1 + 0.12 * sin(k * 4.63)))
    }
    let pit = C(0.064, 0.027, 0.022, fade)
    let foot = C(0.22, 0.092, 0.039, fade)
    for i in 0..<count {
      vertices.append(Vertex(position: base, color: pit))
      vertices.append(Vertex(position: base + edgeRays[i], color: foot))
      vertices.append(Vertex(position: base + edgeRays[(i + 1) % count], color: foot))
    }
    let order = edgeRays.indices.sorted { dot(edgeRays[$0], view) < dot(edgeRays[$1], view) }
    for i in order {
      let k = Float(i)
      let a = edgeRays[i]
      let b = edgeRays[(i + 1) % count]
      let outward = (a + b) * 0.5
      let sun = 0.74 + 0.21 * sin(k * 5.1)
      // The leading bank folds away first. Keep the near lip below the emerging face.
      let leading = dot(normalize(outward), axis)
      let fold = kick * (0.78 + 0.22 * leading)
      let high = (0.071 + 0.087 * sun + fold * (0.21 + 0.15 * cos(4.4 * k))) * open
      let rise = up * high
      let split = 0.71 + 0.17 * kick
      let l = base + a * split
      let r = base + b * split
      let lip = base + outward * (0.91 + 0.41 * fold) + rise
      let w = (b - a) * (0.45 - 0.13 * kick)
      let rootL = base + a * 1.54
      let rootR = base + b * 1.54
      let seam = lip - rise * 0.23
      let loam = C(0.68 * sun, 0.28 * sun, 0.093, fade)
      let edge = C(0.91, 0.57, 0.19, fade)
      let grass = C(0.17 * sun, 0.37 * sun, 0.036, fade)
      let top = C(0.64 * sun, 0.76 * sun, 0.12, fade)
      if dot(up * (0.20 + 0.17 * kick) - normalize(outward), view) > 0 {
        quad(l, r, seam + w, seam - w, foot, loam)
        quad(seam - w, seam + w, lip + w, lip - w, loam, edge)
      }
      // Split the two ends back into the earth in the gaps between turves.
      if dot(w, view) > 0 {
        quad(r, rootR, lip + w, seam + w, foot, loam)
      } else {
        quad(rootL, l, seam - w, lip - w, foot, loam)
      }
      let crest = (lip + (rootL + rootR) * 0.5) * 0.5 + rise * 0.16 + w * (0.21 * sin(k * 4))
      quad(rootL, rootR, crest + w, crest - w, grass, top)
      quad(crest - w, crest + w, lip + w, lip - w, top, grass)
      for sign: Float in [-1, 1] {
        let stem = crest + w * (0.56 * sign)
        let tip = stem + up * (0.11 * open) + outward * (0.14 + 0.23 * kick) + w * sign * sun
        let rib = (stem + tip) * 0.5 + up * (0.036 * open)
        quad(stem - w * 0.22, stem + w * 0.22, tip, rib, grass, top)
      }
    }
  }

  // Short plough cuts open on either side of the buried root. The same
  // displaced sod piles against a braking heel during the press.
  private mutating func furrow(_ p: V, _ dir: V, _ view: V, _ weight: Float, _ span: Float) {
    guard weight > 0.004 else { return }
    let up = V(0, 1, 0)
    let side = cross(up, dir)
    let first: Float = dot(side, view) < 0 ? 1 : -1
    let fade = smooth(weight, 0, 0.42)
    for sign in [first, -first] {
      let out = side * sign
      let toe = p + out * (span * 0.43) + up * 0.012
      let lift = up * (weight * span * (0.88 + 0.12 * sign))
      let width = out * (span * 0.67)
      let long = dir * (span * (1.13 - 0.11 * sign))
      let ridge = toe - width * 0.29 + lift * 0.58 + long * (0.16 * sign)
      let soil = V(0.24, 0.088, 0.029)
      cutFaces(
        [
          Rim(toe - up * 0.011, .zero, .zero, soil),
          Rim(toe, width, long, soil),
          Rim(toe + lift * 0.28, width * 0.81, long * 0.89, V(0.62, 0.26, 0.073)),
          Rim(ridge, width * 0.63, long * 0.66, V(0.83, 0.42, 0.106)),
          Rim(ridge + lift * 0.063, width * 0.71, long * 0.64, V(0.26, 0.43, 0.046)),
          Rim(ridge + lift * 0.20, .zero, .zero, V(0.62, 0.75, 0.12)),
        ], view, fade, sides: 7)
      // Curl the torn edges back from the seam. The tips lag the lift.
      for i in -2...2 {
        let k = Float(i)
        let stem = ridge + lift * 0.14 + long * (0.19 * k)
        let tip = stem + width * (0.56 - 0.17 * weight) + lift * (0.31 + 0.10 * sin(k * 4))
        let fold = (stem + tip) * 0.5 + lift * 0.085
        let blade = long * 0.067
        let shade = C(0.14, 0.33, 0.023, fade)
        let lit = C(0.62, 0.79, 0.13, fade)
        quad(stem - blade, stem + blade, tip + long * (0.085 * k), fold, shade, lit)
      }
    }
  }

  // Ballistic spoil. Retain horizontal speed on the first bounce but
  // lose most of the spin. Gravity sets the height from each flight time.
  private mutating func sodFlight(
    _ floor: V, _ dir: V, _ view: V, _ t: Float, _ force: Float, count: Int
  ) {
    guard t > 0 && t < 30 else { return }
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i)
      let a = 1.23 * sin(2.65 * k + 0.43)
      let ray = dir * cos(a) + cross(up, dir) * sin(a)
      let slab = count >= 12 && i.isMultiple(of: 4)
      let life = (slab ? 10.5 + 1.9 * sin(k) : 13 + 4.1 * cos(4.31 * k)) * force
      let u = (t - Float(i % 3) * 0.69) / life
      guard u > 0 && u < 1.38 else { continue }
      let bounce = boundArc(u, 0, 1) + (slab ? 0.041 : 0.12) * boundArc(u, 1, 1.38)
      let height = life * life * 0.00284 * bounce
      let travel = min(u, 1) + 0.52 * max(0, u - 1)
      let fade = smooth(u, 0, 0.09) * (1 - smooth(u, 1, 1.38))
      let radius = (slab ? 0.107 : 0.044 + 0.029 * sin(4.7 * k + 1)) * force * fade
      guard radius > 0.001 else { continue }
      let distance = 0.21 + travel * force * (slab ? 0.62 : 0.86 + 0.31 * cos(k * 3.77))
      let spin = k + (slab ? 3.4 : 8.1) * travel
      let out = (ray * cos(spin) + up * sin(spin)) * radius
      let across = cross(up, ray) * (radius * (slab ? 1.29 : 0.84))
      let top = (up * cos(spin) - ray * sin(spin)) * radius
      let p = floor + ray * distance + up * (0.025 + height + 1.14 * radius)
      let cap = slab || i % 3 == 0 ? V(0.68, 0.83, 0.12) : V(0.94, 0.58, 0.25)
      cutFaces(
        [
          Rim(p - top, .zero, .zero, V(0.17, 0.058, 0.027)),
          Rim(p - top * 0.34, out, across, V(0.47, 0.18, 0.043)),
          Rim(p + top * 0.55, out * 0.81, across * 0.78, V(0.74, 0.39, 0.12)),
          Rim(p + top, .zero, .zero, cap),
        ], view, sides: 5)
    }
  }

  private mutating func excavate(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    guard h < 37 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let base = root - beat.burrow(h).submergeOffset(axis)
    let mark =
      target - beat.uprooted(h).submergeOffset(-axis, up * 0.52)
      - up * beat.submergeFaintLift
    let entry = base + axis * 0.63
    let exit = base + beat.burrow(4).submergeOffset(axis)
    let vent = V(exit.x, base.y, exit.z)
    let age = beat.performanceAge
    let t = beat.spadeTime + max(0, h)
    let rake = beat.timeline.envelope(.announce, 15, 48, 82, 120) * (1 - smooth(h, 0, 9))
    let dive = boundArc(t, 25, 59)
    let home = beat.timeline.envelope(.announce, 217, 231, 240, 256) * (1 - smooth(h, 0, 6))
    let creep = beat.timeline.envelope(.announce, 70, 89, 215, 235) * (1 - smooth(h, 0, 6))
    let tear = smooth(h, 0, 5) * (1 - smooth(h, 9, 23))
    let dt = h - breach
    let kick = boundArc(h, 3, 16)
    let glow = C(1, 0.54, 0.093, 1)
    let front = V(root.x, base.y + 0.074, root.z)
    let thump = boundArc(h, 29, 37)
    if dt < 0 && rake + home + creep + tear > 0 {
      illuminate(Impact(tint: C(0.44, 0.23, 0.054, 1)))
      bend(
        axis, C(entry, 0.46 * rake + 0.31 * home),
        C(front, 0.71 * creep), C(vent, 0.67 * tear))
    }

    digMouth(entry, axis, view, rake, dive)
    digMouth(base + axis * 0.24, axis, view, home, boundArc(age, 227, 248))
    // Five alternating spadefuls. The last clears the heels and drops
    // into the furrow after the body has already disappeared.
    for i in 0..<5 {
      let at = 12 + 9 * Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let flank = left * (beat.side * sign)
      let from = entry - axis * 0.17 + flank * 0.23
      if beat.spadeTime >= at {
        sodFlight(
          from, normalize(flank * 0.88 - axis), view, t - at, 0.77 + 0.072 * Float(i), count: 7)
      }
    }

    // Sample the curved tunnel at fixed stations. Its two banks heave
    // in sequence, then sink where they stood as the nose passes.
    for i in 0..<8 {
      let at = 76 + Float(i) * 15
      let elapsed = age - at + max(0, h)
      let weight = boundArc(elapsed, 0, 48) * (1 - smooth(h, 0, 7))
      guard weight > 0, age >= at else { continue }
      var sample = beat
      sample.age = at + 10
      let point = base + sample.burrow(-1).submergeOffset(axis)
      let dir = i.isMultiple(of: 2) ? left : -left
      let mound = V(point.x, base.y, point.z) + dir * 0.086
      furrow(mound, axis, view, weight * 0.77, 0.25)
      sodFlight(mound, dir, view, elapsed - 9, 0.69, count: 4)
    }
    let pressure = 0.66 + 0.14 * sin(age * 0.138) + 0.22 * smooth(age, 171, 200)
    let heading = normalize(axis + left * (beat.side * 0.81 * cos(6.28 * smooth(age, 74, 205))))
    furrow(front - up * 0.074, heading, view, creep * pressure, 0.36)
    digMouth(vent, axis, view, tear, kick)
    guard h >= 0 else { return }

    let drop = mark + beat.uprooted(breach + 15).submergeOffset(-axis)
    let feet = V(drop.x, base.y, drop.z)
    for sign: Float in [-1, 1] {
      sodFlight(vent, left * sign, view, h - 3.5 - sign * 0.55, 1.16, count: 12)
      sodFlight(base, left * sign, view, (h - 31) * 1.7, 0.41, count: 5)
    }
    sodFlight(feet, axis, view, dt - 15, 0.58, count: 8)
    guard dt >= 0 else { return }
    // A high, forward impulse strikes under the chin. The broken rim
    // keeps spreading along the floor independently of the rising body.
    let spot = mark - axis * 0.30 + up * 0.36
    let direction = normalize(up + axis * 0.44)
    let reach = smooth(dt, 0, 14)
    let crest = vent + axis * (0.42 + 1.17 * reach)
    let spread = left * (0.24 + 0.69 * reach)
    illuminate(Impact(source: C(spot, dt + 1), impulse: C(direction, 1.06), tint: glow))
    bend(
      axis, C(crest + spread, 0.79 * (1 - reach)), C(crest - spread, 0.79 * (1 - reach)),
      thump > 0 ? C(base, 0.38 * thump) : C(feet, 0.52 * boundArc(dt, 14, 23)))
    // Tapered shafts of amber caught between the separating clods.
    for i in 0..<8 {
      let k = Float(i)
      let u = (dt + 0.72) / (8 + 4 * sin(k * 4.29))
      guard u < 1 else { continue }
      let out = axis * cos(k * 2.4) + left * sin(k * 2.4)
      let slide = u * (2 - u)
      let thrust = direction * (0.66 + 0.33 * cos(3.17 * k)) + out * 0.64
      let p = spot + thrust * slide + out * 0.21
      let w = (1 - u) * (0.061 + 0.029 * sin(k))
      cutFaces(
        [
          Rim(p - thrust * (0.31 * (1 - u)), .zero, .zero, V(1, 0.32, 0.04)),
          Rim(p, out * w, cross(up, out) * w, V(1, 0.76, 0.14)),
          Rim(p + thrust * 0.25, .zero, .zero, V(1, 1, 0.85)),
        ], view, 1 - u * u, sides: 4)
    }
  }

  private mutating func strongArm(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    guard h < 37 else { return }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * beat.side
    let body = beat.heave(h)
    let base = root - body.submergeOffset(axis)
    let mark =
      target - beat.pushed(h).submergeOffset(-axis, up * 0.52)
      - up * beat.submergeFaintLift
    let t = beat.performanceAge + max(0, h)
    let stamp = beat.timeline.envelope(.announce, 43, 55, 58, 81) + 0.58 * beat.braceLoad
    let pressure = stamp * (1 - smooth(h, 0, lowPress))
    let brace = beat.timeline.envelope(.announce, 13, 57, 211, 256)
    let plant = base + axis * 0.99 - near * 0.21
    let gold = C(1, 0.47, 0.062, 1)
    if beat.performanceAge >= 55 { sodFlight(plant, -axis, view, t - 55, 0.82, count: 9) }
    furrow(plant, axis, view, pressure, 0.27)
    if h < lowPress && stamp > 0 {
      illuminate(Impact(tint: C(0.73, 0.22, 0.056, 1)))
      bend(-axis, C(plant, 0.59 * pressure))
    }
    if h >= 0 {
      // The drive leaves two staggered ruts. Stop adding cuts as the
      // caster springs back. The defender brakes through the last one.
      for i in 0..<5 {
        let at = 1 + Float(i) * 3
        let slip = boundArc(h - at, 0, 14)
        guard slip > 0 else { continue }
        let point = base + beat.heave(at).submergeOffset(axis)
        let step = near * (i.isMultiple(of: 2) ? 0.20 : -0.20)
        let heel = V(point.x, base.y, point.z) + step
        furrow(heel, axis, view, slip, 0.18)
        sodFlight(heel, -axis, view, h - at, 0.62, count: 5)
      }
      let catchPoint = mark + beat.pushed(shove + 10).submergeOffset(-axis)
      let skid = V(catchPoint.x, base.y, catchPoint.z)
      furrow(skid, axis, view, boundArc(h, 21, 34), 0.27)
      sodFlight(skid, axis, view, h - 23, 0.62, count: 10)
      sodFlight(base, -axis, view, (h - 31) * 1.6, 0.39, count: 7)
    }

    // The same three rib contacts drive the hands, light and pressure.
    // The first two are four ticks apart and on opposite diagonals.
    func contact(_ at: Float) -> V {
      let offset =
        at == lowPress
        ? near * 0.22 - up * 0.085
        : at == highPress ? up * 0.19 - near * 0.22 : .zero
      return mark + beat.pushed(at).submergeOffset(-axis, up * 0.52) - axis * 0.35 + offset
    }
    let together = smooth(h, highPress, shove)
    let release = smooth(h, 15, 23)
    let full = brace + (1 - brace) * smooth(h, 0, 4)
    let size = full * (1 - release)
    if size > 0.004 {
      let first: Float = dot(near, view) > 0 ? -1 : 1
      for sign in [first, -first] {
        let wing = near * sign
        let at = sign > 0 ? lowPress : highPress
        let load = smooth(h, at - 5, at)
        let open = boundArc(t, 16, 55) * (1 - smooth(h, 0, 4))
        let hoist = beat.hoist * (1 - smooth(h, 0, 5))
        let brace = beat.braceLoad * (1 - smooth(h, 0, 5))
        let width = 1 + 0.31 * body.action.x
        var socket = V(-beat.side * sign * 0.36 * width, 0.56 * (1 - body.action.x), 0.078)
        socket = simd_quatf(angle: body.action.z, axis: V(0, 0, 1)).act(socket)
        let shoulder = base + body.submergeOffset(axis, socket)
        let wind =
          wing * (0.21 + 0.12 * open - 0.08 * hoist)
          + axis * (0.29 - 0.29 * open + 0.26 * hoist - 0.14 * brace)
        let lift = 0.02 + 0.11 * open + 0.23 * hoist - 0.13 * sign * brace
        let ready = shoulder + (wind + up * lift) * size
        // Keep the first palm under the ribs while the second catches
        // the far shoulder. Both release from the same moving chest.
        let chest = mark + beat.pushed(min(h, shove)).submergeOffset(-axis, up * 0.52)
        let height: Float = sign > 0 ? -0.085 : 0.19
        let stop =
          chest - axis * 0.35 + wing * (0.22 + 0.096 * together)
          + up * (height * (1 - together))
        let heel = stop - axis * 0.092
        let extensionWeight = load * (1 - release)
        let palm = ready + (heel - ready) * extensionWeight
        let fan = wing * (0.14 * boundArc(h, at - 5, at))
        let pitch = sign * 0.19 * (1 - together) + 0.36 * open - 0.32 * hoist + sign * 0.23 * brace
        pressureHand(
          shoulder, palm + fan, axis, wing, view, size * (0.87 + 0.13 * load), extensionWeight,
          pitch)
      }
    }

    var waves = (C.zero, C.zero, C.zero)
    for at in [lowPress, highPress, shove] where h >= at {
      let dt = h - at
      let spot = contact(at)
      let sign: Float = at == lowPress ? 1 : at == highPress ? -1 : 0
      let power: Float = at == shove ? 1.11 : 0.59
      let dir = normalize(axis - near * (0.33 * sign) + up * (0.23 - 0.13 * sign))
      illuminate(Impact(source: C(spot, dt + 1), impulse: C(dir, power), tint: gold))
      let u = smooth(dt, 0, 13)
      let pulse = C(spot + dir * (1.42 * u), (1 - u) * power * 0.77)
      if at == lowPress { waves.0 = pulse }
      if at == highPress { waves.1 = pulse }
      if at == shove { waves.2 = pulse }
      pressBreak(spot, dir, view, dt, power)
    }
    if h >= lowPress {
      if h > 20 { waves.0 = C(mark + axis * 0.82, 0.57 * boundArc(h, 20, 30)) }
      if h > 28 { waves.1 = C(base, 0.39 * boundArc(h, 28, 37)) }
      bend(axis, waves.0, waves.1, waves.2)
    }
  }

  // Splay the fingers as the palms turn in. Fold the last phalanx
  // toward the load until the heel of the hand takes the pressure.
  private mutating func pressureHand(
    _ shoulder: V, _ p: V, _ axis: V, _ wing: V, _ view: V,
    _ size: Float, _ load: Float, _ pitch: Float
  ) {
    let up = V(0, 1, 0)
    let yaw = 0.81 - 0.52 * load
    let normal = axis * cos(yaw) - wing * sin(yaw)
    let span = wing * cos(yaw) + axis * sin(yaw)
    let x = (span * cos(pitch) - up * sin(pitch)) * size
    let y = (up * cos(pitch) + span * sin(pitch)) * size
    let z = normal * (size * (1 - 0.19 * load))
    let amber = V(1, 0.46, 0.037)
    let bronze = V(0.76, 0.16, 0.028)
    let red = V(0.43, 0.043, 0.032)
    let gold = V(1, 0.78, 0.22)
    let glint = V(1, 0.99, 0.72)
    let alpha = smooth(size, 0, 0.43)
    let wrist = p - y * 0.119 - z * 0.094
    let arm = wrist - shoulder
    // The cuff follows the forearm, not the turning palm. Keep its
    // sections perpendicular to the reach even at the widest backswing.
    if length_squared(arm) > 0.000001 {
      let aim = simd_quatf(from: axis, to: normalize(arm))
      let across = aim.act(wing) * size
      let high = aim.act(up) * size
      let elbow = shoulder + arm * 0.54 - high * 0.061
      cutFaces(
        [
          Rim(shoulder, .zero, .zero, red),
          Rim(shoulder + arm * 0.26, across * 0.094, high * 0.092, red),
          Rim(elbow, across * 0.146, high * 0.14, bronze),
          Rim(wrist - arm * 0.24, across * 0.166, high * 0.146, amber),
          Rim(wrist - arm * 0.19, across * 0.178, high * 0.154, glint),
          Rim(wrist - arm * 0.14, across * 0.18, high * 0.16, red),
          Rim(wrist, across * 0.172, high * 0.151, gold),
          Rim(wrist + arm * 0.12, .zero, .zero, amber),
        ], view, alpha, sides: 8)
    }

    cutFaces(
      [
        Rim(p - y * 0.194 - z * 0.055, .zero, .zero, bronze),
        Rim(p - y * 0.124, x * 0.151, z * 0.10, amber),
        Rim(p + y * 0.052, x * 0.232, z * 0.119, gold),
        Rim(p + y * 0.147, x * 0.214, z * 0.082, amber),
        Rim(p + y * 0.174, .zero, .zero, gold),
      ], view, alpha, sides: 8)
    let fingers = dot(x, view) > 0 ? [0, 1, 2, 3] : [3, 2, 1, 0]
    for i in fingers {
      let k = Float(i) - 1.5
      let length: Float = [0.237, 0.273, 0.24, 0.181][i]
      let hinge = p + x * (0.103 * k) + y * 0.128
      let fan = y + x * (k * (0.095 + 0.084 * load))
      let bend = 0.91 - 0.68 * load + 0.086 * k
      let joint = hinge + fan * (0.57 * length) + z * (0.053 * bend)
      let tip = joint + (fan * cos(bend) + z * sin(bend)) * (0.43 * length)
      let curl = z * cos(bend) - y * sin(bend)
      cutFaces(
        [
          Rim(hinge - y * 0.059, .zero, .zero, bronze),
          Rim(hinge, x * 0.057, z * 0.078, amber),
          Rim(joint, x * 0.052, z * 0.057, gold),
          Rim(tip, x * 0.044, curl * 0.046, glint),
          Rim(tip + fan * 0.034 + z * (0.026 * bend), .zero, .zero, gold),
        ], view, alpha)
    }
    let pad = p - x * 0.136 - y * 0.056
    let joint = pad - x * 0.103 + y * 0.084 + z * 0.055
    let tip = joint + y * 0.113 + z * 0.036 + x * (0.031 * load)
    cutFaces(
      [
        Rim(pad - y * 0.101, .zero, .zero, red),
        Rim(pad, x * 0.089, z * 0.104, bronze),
        Rim(joint, x * 0.074, z * 0.076, amber),
        Rim(tip, x * 0.052, z * 0.06, gold),
        Rim(tip + y * 0.046, .zero, .zero, glint),
      ], view, alpha)
  }

  // The compressed edge splits into chiselled wedges. They turn broadside
  // as they pass the ribs, stretching forward on the final double shove.
  private mutating func pressBreak(_ p: V, _ dir: V, _ view: V, _ t: Float, _ power: Float) {
    guard t < 15 else { return }
    let flank = normalize(cross(dir, V(0, 1, 0)))
    let top = cross(flank, dir)
    for i in 0..<12 {
      let k = Float(i)
      let u = (t + 0.8) / (11 + 3.9 * sin(k * 5.47))
      guard u < 1 else { continue }
      let angle = k * 0.523599 + 0.14 * power + u * 0.29
      let out = top * cos(angle) + flank * sin(angle)
      let spread = u * (2 - u)
      let width = cross(out, dir) * ((0.046 + 0.086 * spread) * power * (1 - u))
      let arm = (0.47 + 0.41 * abs(sin(k * 4.49))) * power
      let travel = out * (0.16 + arm * spread) + dir * (u * u * 1.18 * power)
      let hub = p + travel
      let tip = out * (1 - u) + dir * (0.22 + u)
      let rib = cross(tip, width) * 0.71
      let end = hub + tip * (0.24 * arm)
      if min(hub.y, end.y) < 0.09 { continue }
      cutFaces(
        [
          Rim(hub - tip * (0.29 * arm), .zero, .zero, V(0.87, 0.092, 0.024)),
          Rim(hub, width, rib, V(1, 0.58, 0.097)),
          Rim(end, .zero, .zero, V(1, 1, 0.84)),
        ], view, 1 - u * u, sides: 4)
    }
  }
}
