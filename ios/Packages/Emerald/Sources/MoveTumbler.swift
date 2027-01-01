import simd

// Encounter and PairEffects start another beat for each cartridge swing.
// The last few inches of travel belong to the blink, even on a late result.
private struct Tumbler {
  let move: BattleBeat.Move
  let t, h, hold, stride, preparation: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    let hit = beat.missed ? -1 : beat.impact
    let age = beat.missed ? beat.age * 2.2 : beat.age
    let edge = min(200, age)
    let crossing: Float = 3 + (3 * (1 - smooth(edge, 110, 190))).rounded()
    h = hit - crossing
    let close = min(1, max(0, hit / crossing))
    t = edge + (214 - edge) * close
    // With animations disabled the result can arrive before the first
    // step. Spend the whole crossing on the lunge and omit the deep crouch.
    preparation = smooth(edge, 66, 114)
    stride = close + (smooth(t, 114, 198) - close) * preparation
    hold = 1 - smooth(age, 221, 262) * (1 - close)
  }

  func pulse(_ x: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(x, a, b) * (1 - smooth(x, c, d))
  }

  var caster: Pose {
    var p = Pose(position: .zero, yaw: 0)
    let stay = hold * (1 - smooth(h, 4, 26))
    switch move {
    case .barrage:
      // Cup low, pop the seed up, then nod it out of the toss.
      let cup = pulse(t, 26, 87, 93, 132)
      let toss = MoveSculpt.arc(t, 96, 162)
      let nod = pulse(t, 126, 161, 164, 196)
      let kick = pulse(t, 155, 174, 177, 211)
      p.position = V2(0.09 * cup, 0.16 * nod - 0.085 * kick) * stay
      p.tilt = (0.21 * cup - 0.24 * toss + 0.29 * nod - 0.09 * kick) * stay
      p.action.x = (0.26 * cup + 0.14 * kick) * stay
      p.action.y = (0.76 * toss + 0.22 * nod) * stay
      p.lift = 0.19 * toss * stay
    case .boneRush:
      // Cross-step under the raised club. Brake the hips before the head
      // comes down, then spring off the planted front foot to get home.
      let load = pulse(t, 12, 91, 104, 144) * stay * (0.27 + 0.73 * preparation)
      let bound = MoveSculpt.arc(t, 115, 191) * stay * (0.44 + 0.56 * preparation)
      let step = stride * hold * (1 - smooth(h, 6, 27))
      let chop = smooth(t, 171, 214) * stay
      let plant = smooth(t, 176, 199) * hold * (1 - smooth(h, 3, 11))
      let back = MoveSculpt.arc(h, 7, 25)
      p.position = V2(0.19 * bound - 0.08 * chop, 0.98 * step - 0.14 * load)
      p.yaw = -0.53 * load - 0.36 * bound + 0.49 * chop - 0.16 * back
      p.tilt = 0.19 * load - 0.23 * bound + 0.33 * chop - 0.21 * back
      p.action.x = 0.21 * load + 0.27 * plant + 0.13 * pulse(h, 20, 25, 26, 30)
      p.action.y = 0.84 * chop + 0.40 * bound
      p.action.z = 0.18 * bound - 0.19 * chop
      p.lift = 0.32 * bound + 0.21 * back
    case .bonemerang:
      // Sidearm throw. Keep the shoulder open for the returning grip.
      let wind = pulse(t, 13, 96, 106, 149) * stay
      let sling = smooth(t, 102, 161) * stay
      let receive = pulse(h, 6, 16, 17, 23)
      let catchBack = pulse(h, 16, 21, 22, 30)
      p.position = V2(0.17 * wind - 0.13 * sling, 0.23 * sling - 0.13 * catchBack)
      p.yaw = -0.94 * wind + 0.82 * sling - 0.69 * receive - 0.51 * catchBack
      p.tilt = -0.11 * wind + 0.18 * sling - 0.24 * catchBack
      p.action.x = 0.15 * wind + 0.19 * catchBack
      p.action.y = 0.63 * sling + 0.34 * receive
      p.action.z = 0.17 * wind - 0.19 * sling + 0.21 * catchBack
    case .rockBlast:
      // Match the scoop, lift and 78...118 cast in Graveler and Golem.
      // Hips keep sliding after release until the heels take the load.
      let set = smooth(t, 4, 32) * stay
      let thrust = pulse(t, 78, 115, 119, 151) * stay
      let buck = pulse(t, 115, 146, 151, 191) * stay
      let skid = smooth(t, 119, 181) * hold * (1 - smooth(h, 5, 28))
      let sink = smooth(t, 163, 188) * hold * (1 - smooth(h, 1, 12))
      p.position.y = (0.18 * thrust - 0.26 * skid) * (0.73 + 0.27 * preparation)
      p.tilt = 0.16 * set - 0.44 * buck - 0.15 * thrust
      p.action.x = 0.29 * set - 0.23 * thrust - 0.18 * buck + 0.09 * sink
      p.action.y = 0.92 * thrust + 0.41 * buck
      p.lift = 0.15 * buck
    default: break
    }
    p.lift = max(p.lift, MoveSculpt.footing(p))
    return p
  }

  var receiver: Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard h >= 0 else { return p }
    let snap = pulse(h, -1, 2, 3, 10)
    let check = pulse(h, 0, 7, 10, 26)
    switch move {
    case .barrage:
      let shake = sin(0.56 * h) * pulse(h, 3, 7, 9, 19)
      p.position.y = -0.13 * check
      p.tilt = -0.21 * snap + 0.09 * shake
      p.yaw = 0.22 * snap - 0.14 * shake
      p.action.x = 0.12 * snap
      p.flash = 0.17 * snap
    case .boneRush:
      let fold = pulse(h, 0, 4, 6, 14)
      let rebound = MoveSculpt.arc(h, 7, 19)
      p.position = V2(0.17 * check, -0.24 * check)
      p.tilt = 0.24 * fold - 0.18 * rebound
      p.action.x = 0.38 * fold + 0.14 * pulse(h, 16, 20, 21, 27)
      p.action.z = 0.29 * fold - 0.10 * rebound
      p.lift = 0.16 * rebound
      p.flash = 0.28 * snap
    case .bonemerang:
      let turn = pulse(h, 0, 5, 6, 17)
      let right = pulse(h, 11, 17, 18, 27)
      p.position = V2(-0.25 * turn, -0.17 * check)
      p.yaw = -0.61 * turn + 0.16 * right
      p.tilt = -0.17 * snap + 0.08 * right
      p.action.z = -0.26 * turn + 0.09 * right
      p.flash = 0.22 * snap
    case .rockBlast:
      let u = min(1, h / 13)
      let brace = pulse(h, 10, 14, 16, 24)
      p.position.y = -0.46 * u * (2 - u) * (1 - smooth(h, 16, 30))
      p.tilt = -0.31 * check + 0.32 * brace
      p.action.x = 0.24 * snap + 0.29 * brace
      p.lift = 0.89 * u * (1 - u)
      p.flash = 0.34 * snap
    default: break
    }
    p.lift = max(p.lift, MoveSculpt.footing(p))
    return p
  }
}

extension BattleBeat {
  func poseTumbler(_ p: inout Pose, forward: V2, casting: Bool) {
    let swing = Tumbler(self)
    applyStrike(&p, casting ? swing.caster : swing.receiver, forward, casting, impact)
  }
}

extension BattleInk {
  mutating func drawTumbler(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let m = Tumbler(beat)
    func between(_ a: V, _ b: V, _ u: Float) -> V { a + (b - a) * u }
    let t = m.t
    let h = m.h
    guard !beat.missed, h < 27, m.hold > 0 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let actor = m.caster
    let victim = m.receiver
    // Remove the footwork from both sockets. A detached shot must not
    // inherit either the launcher's recoil or the receiver's slide.
    let base = root - axis * actor.position.y - across * actor.position.x - up * actor.lift
    let facing = axis * cos(victim.yaw) - across * sin(victim.yaw)
    let pitch = up * (cos(victim.tilt) - 1) - facing * sin(victim.tilt)
    let chest =
      target + axis * victim.position.y + across * victim.position.x
      - up * victim.lift - pitch * 0.52
    let mark = chest - axis * (beat.side > 0 ? 0.55 : 0.39) + up * (beat.side > 0 ? 0.07 : 0.18)
    let after = max(0, h)
    var sculpt = MoveSculpt(view)
    switch beat.move {
    case .barrage:
      // A lacquered nut with a pale equator. Flatten it along the lane,
      // ricochet wide and let the last little hop die on the turf.
      let size = smooth(t, 63, 98) * (1 - smooth(h, 17, 24)) * m.hold
      guard size > 0.01 else { return }
      let pop = smooth(t, 89, 149)
      let u = max(0, (t - 149) / 65)
      let start = base + axis * (0.39 + 0.19 * pop) + across * (0.24 * (1 - pop))
      let lift = 0.41 + 0.48 * pop + 0.42 * MoveSculpt.arc(t, 89, 149)
      let finish = mark + up * 0.14
      var center = between(start + up * lift, finish, u)
      center.y += 0.86 * u * (1 - u)
      let down = min(1, after / 14)
      let skip = -axis * 0.49 - across * 0.54
      let roll = min(1, max(0, (after - 14) / 8))
      center += skip * (down + 0.32 * roll * (2 - roll))
      center.y += 0.83 * down * (1 - down) - (finish.y - base.y - 0.13 * size) * down * down
      center.y += 0.13 * MoveSculpt.arc(h, 14, 22)
      let press = m.pulse(h, -2, 0, 1, 4)
      let spin = pop * 2.9 + u * 4.95 - down * 5.1 - roll * 1.6
      let bounce = m.pulse(h, 13, 14, 14, 16)
      let r = 0.149 * size
      let pole =
        up * (cos(spin) * (1 - 0.29 * bounce))
        + axis * (sin(spin) * (1 - 0.36 * press))
      let shell = MoveSculpt.Skin(
        V(0.21, 0.038, 0.018), V(0.95, 0.39, 0.086), V(1, 0.79, 0.28), 0.32)
      let band = MoveSculpt.Skin(V(0.44, 0.21, 0.06), V(1, 0.87, 0.51), V(1, 0.91, 0.65))
      let rings: [Float] = [-1, -0.76, -0.41, -0.09, 0.09, 0.41, 0.76, 1]
      let profile = rings.map { center + pole * ($0 * r * 1.18) }
      let wrap: (Float) -> MoveSculpt.Skin = { abs($0 - 0.5) < 0.08 ? band : shell }
      sculpt.loft(profile, across, 10, skin: wrap) { f in
        let y = rings[Int((f * 7).rounded())]
        let width = r * (1 - 0.16 * y) * sqrt(max(0, 1 - y * y))
        return V2(width * (1 + 0.17 * press), width * (1 + 0.12 * press))
      }
      if h >= 0 {
        illuminate(
          Impact(
            source: C(finish, h + 1), impulse: C(axis, 0.21),
            tint: C(1, 0.54, 0.12, 1)))
        // Two curled flakes shear off opposite edges of the pale seam.
        for sign: Float in [-1, 1] {
          let v = min(1, after / (11 + sign * 2))
          let ray = normalize(across * sign - axis * 0.57)
          var flake = finish + ray * (0.09 + 0.4 * v)
          flake.y += 0.82 * v * (1 - v) - (finish.y - base.y) * v * v
          let rib = (up * cos(6 * v) + ray * sin(6 * v)) * (0.077 * (1 - smooth(v, 0.63, 1)))
          sculpt.loft(
            [flake - rib, flake + up * (0.24 * length(rib)), flake + rib],
            cross(ray, up), 4, band, hard: true
          ) { f in
            V2(0.51, 0.19) * length(rib) * (1 - abs(f - 0.5) * 1.7)
          }
        }
      }
      if h >= 12 {
        let turf = V(finish.x, base.y, finish.z) + skip
        bend(
          normalize(skip), C(turf, 0.32 * m.pulse(h, 12, 14, 14, 20)),
          C(turf + skip * 0.32, 0.14 * m.pulse(h, 21, 22, 22, 24)))
        tumblerDivot(&sculpt, turf, normalize(skip), h - 14, 0.63)
      }

    case .boneRush:
      let size = smooth(t, 54, 103) * (1 - smooth(h, 9, 19)) * m.hold
      guard size > 0.01 else { return }
      let cut = powf(max(0, (t - 146) / 68), 1.7)
      let recoil = MoveSculpt.arc(h, 3, 14)
      let drive = m.pulse(h, 0, 3, 3, 9)
      let grip = root + axis * 0.35 + up * 0.57 + across * 0.19
      let end = mark + up * 0.23
      let dir = normalize(end - grip + up * 0.001)
      let high = normalize(up + across * 0.44 - axis * 0.38)
      let reach = between(high, dir, cut) + up * (0.42 * recoil - 0.29 * drive)
      let sweep = normalize(reach - across * (0.37 * smooth(h, 0, 6)))
      let club = size * (0.77 + (length(end - grip) - 0.77) * cut * (1 - smooth(h, 0, 6)))
      let wrist = simd_quatf(angle: 0.93 * cut + 0.46 * drive, axis: sweep)
      let wide = wrist.act(normalize(cross(sweep, across)))
      let first = vertices.count
      tumblerBone(&sculpt, grip, sweep, wide, club, size, thrown: false)
      sculpt.paint(&self)
      // Keep the grip and striking head together as the stage widens the stance.
      for i in first..<vertices.count {
        let d = min(club, max(0, dot(vertices[i].position - grip, sweep)))
        let point = grip + sweep * d
        vertices[i].brush.w = -100 - BattleStage.lane(V2(point.x, point.z))
      }
      if h >= 0 {
        let plant = V(end.x, base.y, end.z)
        bend(axis, C(plant, 0.51 * m.pulse(h, 0, 3, 5, 13)))
        tumblerDivot(&sculpt, plant, axis, h - 2, 1)
        illuminate(
          Impact(
            source: C(end, h + 1), impulse: C(normalize(axis - up), 0.38),
            tint: C(0.97, 0.76, 0.36, 1)))
      }

    case .bonemerang:
      let size = smooth(t, 38, 77) * (1 - smooth(h, 19, 26)) * m.hold
      guard size > 0.01 else { return }
      let u = max(0, (t - 136) / 78)
      let back = min(1, after / 17)
      let socket = root + axis * 0.37 + up * 0.63 + across * 0.43
      let away = base + axis * 0.52 + up * 0.74 + across * 0.37
      let start = between(socket, away, smooth(t, 103, 136))
      // Lead with the far knuckle. Bank over the other shoulder on the way
      // home, braking both the spin and travel into the frame-17 catch.
      let strike = mark - axis * 0.26 + up * 0.08
      let out = between(start, strike, u) + (across * 0.44 + up * 0.39) * sin(.pi * u)
      let home = between(away, socket, smooth(h, 10, 17))
      let glide = back + 0.85 * back * back * (1 - back)
      let center = between(out, home, glide) + (up * 0.48 - across * 0.71) * sin(.pi * glide)
      let angle = -0.86 + 0.86 * smooth(t, 66, 136) + 3 * Float.pi * u + 8.47 * glide
      let bank = -beat.side * (0.49 + 0.54 * sin(.pi * glide))
      let plane = across * cos(bank) + up * sin(bank)
      let long = axis * cos(angle) + plane * sin(angle)
      let wide = plane * cos(angle) - axis * sin(angle)
      let first = vertices.count
      tumblerBone(
        &sculpt, center - long * (0.34 * size), long, wide, 0.68 * size, size, thrown: true)
      sculpt.paint(&self)
      anchorPlates(from: first, at: center)
      if h >= 0 {
        illuminate(
          Impact(
            source: C(mark, h + 1), impulse: C(normalize(axis - across), 0.34),
            tint: C(1, 0.86, 0.58, 1)))
      }

    case .rockBlast:
      let size = smooth(t, 14, 36) * (1 - smooth(h, 16, 26)) * m.hold
      guard size > 0.01 else { return }
      let u = max(0, (t - 118) / 96)
      let release = base + axis * 0.79 + up * 0.71
      let feed = smooth(t, 28, 75)
      let cast = smooth(t, 78, 118)
      let pickup = base + axis * 0.56 + across * 0.18 + up * (0.24 + 0.83 * feed)
      let stone = between(pickup, release, cast)
      let center = between(stone, mark, u) + up * (1.71 * u * (1 - u))
      // Three interlocking strata part along the baked-in bedding planes.
      // Each one has its own ballistic arc, spin and landing.
      let spin = simd_quatf(angle: 0.68 * feed + 3.76 * u, axis: normalize(across + axis * 0.43))
      let shale = MoveSculpt.Skin(V(0.082, 0.047, 0.041), V(0.51, 0.31, 0.18), V(0.89, 0.57, 0.32))
      let seam = MoveSculpt.Skin(V(0.16, 0.081, 0.047), V(0.78, 0.53, 0.31), V(0.97, 0.75, 0.5))
      var fronts = [C](repeating: .zero, count: 3)
      let normal = spin.act(up)
      let order = dot(normal, view) > 0 ? [-1, 0, 1] : [1, 0, -1]
      for i in order {
        let k = Float(i)
        let land = 14 + 4 * k
        let v = min(1, after / land)
        let flight = across * (0.66 * k + 0.12) - axis * (0.69 - 0.28 * k)
        let offset = normal * (0.139 * k * (h < 0 ? size : 1))
        let fall = simd_quatf(angle: v * (4.2 + k * 2.7), axis: normalize(axis + across * k))
        let q = fall * spin
        let radius = (0.246 - 0.043 * abs(k) + 0.011 * k) * size
        let dy = q.act(up) * (size * 0.07)
        let rim = q.act(axis)
        let depth = q.act(across)
        let clearance = abs(dy.y) + radius * length(V2(rim.y, depth.y * 0.8))
        var p = center + offset + flight * v
        let drop = p.y - base.y - clearance
        p.y += (1.04 + 0.68 * k) * v * (1 - v) - drop * v * v
        p.y += 0.071 * MoveSculpt.arc(h, land, land + 4)
        // Bevel the broken faces and leave a narrow vein across the core.
        let skew = rim * (0.045 * k * size)
        let path = [p - dy, p - dy * 0.66, p + dy * 0.66, p + dy + skew]
        sculpt.loft(
          path, rim, 6, hard: true,
          skin: { f in
            i == 0 && f > 0.5 && f < 1 ? seam : shale
          },
          { f in
            let r = radius * (1 - k * (f - 0.5) * 0.38)
            return V2(r, r * 0.8) * (f == 0 || f == 1 ? 0.84 : 1)
          })
        let first = vertices.count
        sculpt.paint(&self)
        anchorPlates(from: first, at: p - offset * (1 - smooth(h, 0, 5)))
        let foot = V(p.x, base.y, p.z)
        fronts[i + 1] = C(foot, 0.44 * m.pulse(h, land - 1, land, land + 1, land + 7))
      }
      for i in -1...1 {
        let front = fronts[i + 1]
        let foot = V(front.x, front.y, front.z)
        let ray = normalize(across * Float(i) - axis)
        tumblerDivot(&sculpt, foot, ray, h - 14 - 4 * Float(i), i == 0 ? 1 : 0.77)
      }
      if h >= 0 {
        illuminate(
          Impact(source: C(mark, h + 1), impulse: C(axis, 0.62), tint: C(0.84, 0.44, 0.19, 1)))
        let foot = V(mark.x, base.y, mark.z)
        if h < 9 {
          bend(axis, C(foot, 0.61 * (1 - smooth(h, 3, 9))))
        } else {
          bend(-axis, fronts[0], fronts[1], fronts[2])
        }
      } else if feed > 0 {
        bend(-axis, C(base, 0.43 * m.pulse(t, 103, 126, 135, 174)))
      }
    default: return
    }
    sculpt.paint(&self)
  }

  // A pair of torn wedges, with the original surface still on one face.
  private func tumblerDivot(
    _ sculpt: inout MoveSculpt, _ foot: V, _ direction: V, _ age: Float, _ force: Float
  ) {
    guard age > 0 && age < 10 else { return }
    let up = V(0, 1, 0)
    let side = cross(direction, up)
    let soil = MoveSculpt.Skin(ground.shade, ground.clay, ground.rim)
    let cap = MoveSculpt.Skin(ground.rim, ground.top, ground.top * 1.4)
    for sign: Float in [-1, 1] {
      let v = min(1, age / (8.5 + 1.5 * sign))
      let ray = normalize(direction + side * (sign * 1.29))
      let lift = force * v * (1 - v)
      let p = foot + ray * (force * (0.12 + 0.4 * v)) + up * (lift * (0.81 + 0.21 * sign))
      let r = force * 0.069 * (1 - smooth(v, 0.58, 1))
      let ridge = (ray * cos(5 * v) + up * sin(5 * v)) * r
      let edge = cross(ray, up) * (0.69 * r)
      let cut = p + (ray * sin(5 * v) - up * cos(5 * v)) * r
      let a = p - ridge - edge
      let b = p - ridge + edge
      let c = p + ridge
      sculpt.face(a, b, c, cap)
      sculpt.face(a, b, cut, soil)
      sculpt.face(b, c, cut, soil)
      sculpt.face(c, a, cut, soil)
    }
  }

  private func tumblerBone(
    _ sculpt: inout MoveSculpt, _ heel: V, _ along: V, _ wide: V, _ span: Float, _ size: Float,
    thrown: Bool
  ) {
    let ivory = MoveSculpt.Skin(V(0.31, 0.195, 0.109), V(0.97, 0.86, 0.62), V(1, 0.95, 0.82), 0.09)
    let thin = cross(along, wide)
    let tip = heel + along * span
    let bow: Float = thrown ? 0.135 : 0.039
    let path = (0...4).map { i -> V in
      let f = Float(i) / 4
      return heel + along * (span * f) + wide * (size * bow * 4 * f * (1 - f))
    }
    sculpt.loft(path, wide, 8, ivory) { f in
      let r = (0.054 + 0.055 * abs(f - 0.5)) * size
      return V2(r * (thrown ? 1.09 : 1.21), r)
    }
    for end in [heel, tip] {
      let scale = size * (thrown ? 0.89 : (end == tip ? 1.26 : 0.91))
      for sign: Float in [-1, 1] {
        sculpt.ball(
          end + wide * (0.064 * sign * scale), wide * (0.079 * scale),
          along * (0.102 * scale), thin * (0.092 * scale), ivory, 7, 4)
      }
    }
  }
}
