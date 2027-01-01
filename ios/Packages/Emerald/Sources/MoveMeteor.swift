import simd

extension BattleBeat {
  // The bearing swing in the long-arm rig extends over six ticks. Match
  // that exact stroke on the public model, including the opposite arm when
  // the camera is on the other side of the field.
  struct MeteorMash {
    let age, h, raise, load, chamber, fire, pull, side: Float

    init(_ b: BattleBeat) {
      side = b.side
      age = b.missed ? 200 * smooth(b.age, 0, 91) : min(200, b.performanceAge)
      let contact = b.missed ? b.age - 89 : b.contact ?? -1
      h = contact - b.move.contactLead
      let start = smooth(age, 12, 83)
      let step = smooth(age, 64, 162)
      let release = smooth(contact, 0, b.move.contactLead)
      let weight = b.missed ? 1 - b.resolve : 1
      raise = (step + (1 - step) * release) * weight
      load = start * (1 - step) * weight
      chamber = smooth(age, 47, 121) * (1 - release) * weight
      fire = release * (1 - smooth(h, 4, 16)) * weight
      pull = smooth(h, 8, 28)
    }

    var attacker: Pose {
      let retreat = 4 * pull * (1 - pull)
      let lift = sin(.pi * raise)
      let brace = smooth(age, 151, 196) * chamber
      let close = sin(.pi * smooth(h, 21, 30))
      var p = Pose(position: .zero, yaw: 0)
      p.position = V2(
        (0.21 * chamber - 0.19 * fire) * side,
        (0.84 * raise + 0.42 * fire - 0.14 * load - 0.14 * brace) * (1 - pull))
      p.lift = 0.18 * lift + 0.10 * fire + 0.20 * retreat
      p.tilt = 0.21 * load - 0.11 * chamber - 0.12 * brace + 0.23 * fire + 0.13 * close
      p.yaw = (-0.39 * chamber + 0.34 * fire - 0.11 * retreat) * side
      p.action.x = 0.22 * load + 0.10 * brace + 0.13 * close
      p.action.z = 0.16 * side * (chamber - fire)
      return p
    }

    var victim: Pose {
      let kick = smooth(h, 0, 5) * (1 - smooth(h, 5, 16))
      let throwTime = smooth(h, 2, 17)
      let launch = 4 * throwTime * (1 - throwTime)
      let land = sin(.pi * smooth(h, 14, 25))
      let slide = 1 - powf(1 - throwTime, 2) - smooth(h, 17, 30)
      var p = Pose(position: V2(0.16 * side * launch, -0.63 * slide), yaw: side * 0.31 * kick)
      p.lift = 0.38 * launch + 0.10 * land
      p.tilt = -0.41 * kick + 0.22 * land
      p.action.z = -0.27 * side * launch
      p.action.x = 0.16 * chamber + 0.19 * kick + 0.16 * land
      p.flash = h < 0 ? 0 : 0.42 * (1 - smooth(h, 3, 11))
      return p
    }
  }
}

extension BattleInk {
  // Pentagonal steel points with a blue back, warm bevel and a polished
  // central ridge. Two full faces per point keep the star legible edge-on.
  mutating func meteorStar(
    _ center: V, _ normal: V, _ view: V, _ radius: Float, _ turn: Float
  ) {
    guard radius > 0.002 else { return }
    let across = normalize(cross(normal, V(0, 1, 0)))
    let high = cross(across, normal)
    let sun = normalize(V(-0.35, 0.84, 0.43))
    let top = center + normal * (0.42 * radius)
    let back = center - normal * (0.28 * radius)
    func edge(_ index: Int) -> V {
      let angle = turn + Float(index % 10) * 0.6283185
      let ray = high * cos(angle) + across * sin(angle)
      return center + ray * (radius * (index.isMultiple(of: 2) ? 1 : 0.54))
    }
    for i in 0..<10 {
      let a = edge(i)
      let b = edge(i + 1)
      for face in 0...1 {
        let apex = face == 0 ? top : back
        let n = normalize(cross(a - apex, b - apex)) * (face == 0 ? 1 : -1)
        guard dot(n, view) > 0 else { continue }
        let angle = max(0, dot(n, sun))
        let reflection = powf(max(0, dot(view, 2 * n * dot(n, sun) - sun)), 15)
        let metallic = V(0.14, 0.073, 0.04) + V(0.81, 0.53, 0.14) * angle
        let color = C(metallic + V(repeating: reflection), 1)
        let lip = C(1, 0.87, 0.44, 1)
        let tip = C(0.94, 0.59, 0.15, 1)
        let bevel = a + (b - a) * 0.17
        vertices.append(contentsOf: [
          Vertex(position: apex, color: lip), Vertex(position: a, color: tip),
          Vertex(position: bevel, color: lip), Vertex(position: apex, color: lip),
          Vertex(position: bevel, color: color), Vertex(position: b, color: color),
        ])
      }
    }
  }

  mutating func meteorMash(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ cuff: V?
  ) {
    let k = BattleBeat.MeteorMash(beat)
    let h = k.h
    guard k.age > 13, h < 31 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up) * k.side
    let victim = k.victim
    let mark =
      target + axis * (victim.position.y - 0.44)
      + side * (k.side * victim.position.x) + up * (0.15 - victim.lift)
    let swing = smooth(h, -6, 0)
    let brace = smooth(k.age, 151, 196)
    let lock = smooth(k.age, 97, 169)
    let front = normalize(view * 0.79 + axis * 0.26)
    let across = normalize(cross(front, up))
    let high = cross(across, front)
    let shine = smooth(k.age, 13, 78) * (1 - smooth(h, 0, 6))
    if shine > 0 {
      // Follow the actual wrist through the first half of the stroke. On
      // shorter rigs lift the bearing clear of the brow as the elbow folds.
      let reach = 0.16 + 0.29 * k.chamber
      let height = 0.64 + 0.53 * k.chamber + 0.21 * brace
      let hand = cuff ?? (root + side * 0.44 + axis * reach + up * height)
      let drive = cuff == nil ? swing : smooth(h, -4, 0)
      let arch = 4 * swing * (1 - swing)
      let star = hand + (mark - hand) * drive + up * (0.17 * arch)
      let turn = -2.36 + 2.58 * smooth(k.age, 25, 157) - 0.38 * brace + 0.31 * swing
      let radius = (0.15 + 0.31 * lock + 0.045 * brace + 0.07 * arch) * shine

      // Five cold filaments wind around the fist, then seat in the bevels
      // one by one. The far half of each orbit passes behind the gold.
      for i in 0..<5 {
        let n = Float(i)
        let seat = smooth(k.age, 85 + 8 * n, 137 + 8 * n)
        let phase = turn + n * 1.256637 - 3.75 * (1 - seat)
        let orbit = radius + (0.48 + 0.10 * sin(n * 4)) * (1 - seat)
        let heat = shine * (1 - smooth(k.age, 140 + 8 * n, 161 + 8 * n))
        guard heat > 0 else { continue }
        var points = [V]()
        var widths = [V]()
        for j in 0...9 {
          let t = Float(j) / 9
          let a = phase - (1 - t) * (1.21 - 0.62 * seat)
          let radial = high * cos(a) + across * sin(a)
          let depth = (0.36 * sin(a + turn) - 0.19 * (1 - t)) * (1 - seat)
          points.append(star + radial * (orbit + 0.09 * (1 - t)) + front * depth)
          widths.append(radial * (0.043 * sin(t * .pi) * heat))
        }
        strip(points, widths, C(0.33, 0.62, 1, heat), 1)
        let tint = V(0.33, 0.65, 1) + V(0.67, 0.14, -0.65) * seat
        arcLight(points[9], view, 0.22 + 0.17 * seat, C(tint, heat * (1 + seat)))
      }

      // Pull three unequal wakes off the rim. Their roots stay high while
      // the hammer drops, then the tails run into the point of contact.
      let trail = smooth(h, -6, -2) * (1 - smooth(h, 0, 6))
      if trail > 0 {
        for i in -1...1 {
          let n = Float(i)
          let rim = up * (0.32 * n) + side * (0.31 - 0.57 * n * n)
          let span = (1.54 + 0.32 * n) * trail
          var path = [V]()
          var widths = [V]()
          for j in 0...10 {
            let t = Float(j) / 10
            let lag = 1 - t
            let bow = up * (0.46 * lag + 0.23 * sin(.pi * lag)) - side * (n * lag * 0.29)
            path.append(star + rim * trail - axis * (lag * span) + bow * trail)
            widths.append(high * (0.105 * trail * sin(t * .pi)))
          }
          strip(path, widths, C(0.27, 0.52, 1, 0.89 * trail), 1)
          strip(path, widths.map { $0 * 0.28 }, C(1, 0.87, 0.52, trail), 2)
        }
      }
      meteorStar(star, front, view, radius, turn)
      let glint = sin(.pi * smooth(k.age, 165, 199)) * shine
      let tip = high * cos(turn) + across * sin(turn)
      arcLight(star + tip * radius, view, 0.42, C(1, 0.86, 0.45, glint))
      arcLight(star + view * 0.19, view, 0.55, C(1, 0.55, 0.07, 0.53 * shine))
      bend(axis, C(star, 0.48 * shine), C(root, 0.81 * k.raise))
      illuminate(Impact(tint: C(1, 0.71, 0.25, 1 - 0.11 * shine)))
    }
    guard h >= 0 else { return }
    let dir = normalize(axis + up * 0.26 - side * 0.16)
    let light = C(1, 0.72, 0.32, 1)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, 1.41), tint: light))
    let fade = 1 - smooth(h, 12, 28)
    let out = smooth(h, 0, 19)
    let frontEdge = mark + axis * (1.83 * out)
    let flank = side * (1.23 * out)
    bend(
      axis, C(frontEdge, fade), C(frontEdge - flank, fade * 0.73), C(frontEdge + flank, fade * 0.73)
    )
    let hot = 1 - smooth(h, 1, 11)
    arcLight(mark + view * 0.15, view, 1.02, C(1, 0.57, 0.12, 1.26 * hot))
    meteorBreak(mark, axis, side, view, h)
  }

  private mutating func meteorBreak(_ mark: V, _ axis: V, _ side: V, _ view: V, _ h: Float) {
    let up = V(0, 1, 0)
    let right = normalize(cross(view, up))
    let high = cross(right, view)
    // Strike a five-point impression through the target. Each point
    // opens into a separate swept plate as the pressure front overtakes it.
    if h < 15 {
      let t = h / 15
      let wave = t * (2 - t)
      let power = (1 - t) * (1 - t)
      for i in 0..<5 {
        let angle = 0.15 + Float(i) * 1.256637
        let ray = high * cos(angle) + right * sin(angle)
        let tangent = right * cos(angle) - high * sin(angle)
        let peak = mark + ray * (0.87 + 0.43 * wave)
        strip(
          [mark, mark + ray * (0.36 + 0.51 * wave), peak],
          [.zero, tangent * (0.19 * power), .zero], C(1, 0.76, 0.27, 1.4 * power), 1)
        var edge = [V]()
        var widths = [V]()
        for j in 0...12 {
          let u = Float(j) / 12
          let a = angle + (u - 0.5) * (1.22 - 0.49 * wave) + 0.25 * wave
          let radial = up * cos(a) + side * sin(a)
          let r = 0.36 + 0.78 * wave + 0.12 * sin(u * .pi)
          edge.append(mark + radial * r + axis * (0.64 * wave - 0.19 * u))
          widths.append((radial + axis * 0.67) * (0.125 * sin(u * .pi) * power))
        }
        strip(edge, widths, C(1, 0.71, 0.24, 1.23 * power), 1)
      }
    }

    // Drag shortens both the flight and the incandescent tail. The dense
    // pieces skip once on the turf, shedding most of their spin and speed.
    for i in 0..<15 {
      let n = Float(i)
      let solid = i.isMultiple(of: 3)
      let age = h - Float(i % 4)
      let life = solid ? Float(27) : 16 + Float(i % 7)
      guard age > 0, age < life else { continue }
      let a = solid ? 0.15 + Float(i / 3) * 1.256637 : n * 2.39996 + 0.39
      let radial = high * cos(a) + right * sin(a)
      let speed: Float = solid ? 0.113 : 0.17
      var v = radial * speed + axis * (0.055 + 0.048 * cos(n * 1.64))
      v.y = 0.032 + 0.76 * v.y
      let gravity: Float = 0.0056
      let floor: Float = solid ? 0.072 : 0.025
      let drop = max(0, mark.y - floor)
      let strike = (v.y + sqrt(v.y * v.y + 4 * gravity * drop)) / (2 * gravity)
      let bounce = (2 * gravity * strike - v.y) * 0.31
      func position(_ time: Float) -> V {
        let t = min(time, strike)
        let skip = time - t
        let travel = 10 * (1 - exp(-0.1 * (t + 0.32 * skip)))
        let lift = t * (v.y - gravity * t) + max(0, skip * (bounce - gravity * skip))
        return mark + V(v.x, 0, v.z) * travel + up * lift
      }
      let fade = (1 - smooth(age, life - 10, life)) * (1 - smooth(age, strike, strike + 7))
      guard fade > 0 else { continue }
      let head = position(age)
      let tail = position(max(0, age - 4))
      let mid = position(max(0, age - 1.6))
      let width = cross(head - tail, view)
      let heat = fade * (1 - smooth(age, 4, life))
      let tint = V(1, 0.31, 0.055) + V(0, 0.51, 0.38) * heat
      strip([tail, mid, head], [.zero, width * 0.15, .zero], C(tint, heat), 2)
      if solid {
        let spin = 3.3 * (1 - exp(-0.1 * min(age, strike))) + 0.045 * max(0, age - strike)
        let normal = normalize(view + radial * (0.72 * sin(spin + a)))
        meteorStar(head, normal, view, 0.119 * fade * smooth(age, 0, 4), a + spin)
      }
      arcLight(head, view, solid ? 0.25 : 0.14, C(tint, heat))
    }
  }
}
