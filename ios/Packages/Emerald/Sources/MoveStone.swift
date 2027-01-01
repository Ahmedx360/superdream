import simd

extension BattleInk {
  // A broken column with three offset strata and a pitched cap. Surface
  // normals follow the tumbling volume, including fractured mineral edges.
  private mutating func crag(
    _ p: V, radius: Float, height: Float, rotation: simd_quatf,
    view: V, seed: Float, heat: Float
  ) {
    guard radius > 0.002 else { return }
    let sun = V(-0.57, 0.77, 0.29)
    func corner(_ i: Int, _ level: Int) -> V {
      let k = Float(i % 7)
      let j = Float(level)
      let a = 0.897598 * k + 0.11 * j + seed
      let width: Float = [0.67, 1.0, 0.84, 0.55][level]
      let r = radius * width * (1 + 0.15 * cos(seed + k * 5.1))
      let rise: Float = [-1, -0.23, 0.58, 0.92][level]
      let y = height * (rise + 0.17 * sin(a + seed) + 0.07 * cos(k * 3 + j))
      return p + rotation.act(V(cos(a) * r, y, sin(a) * r))
    }
    let cap = p + rotation.act(V(0, height * 1.06, 0))
    let floor = p - rotation.act(V(0, height, 0))
    for i in 0..<7 {
      var a = corner(i, 0)
      var b = corner(i + 1, 0)
      let base = C(0.12, 0.075, 0.085, 1)
      if dot(rotation.act(V(0, -1, 0)), view) > 0 { quad(a, b, floor, floor, base, base) }
      for j in 1...3 {
        let c = corner(i + 1, j)
        let d = corner(i, j)
        let n = normalize(cross(d - a, b - a))
        // The ink pass reads scene depth but never writes it. Cull hidden
        // faces here to prevent the far side painting over the near side.
        if dot(n, view) < -0.1 {
          a = d
          b = c
          continue
        }
        let key = max(0, dot(sun, n))
        let grain = 0.025 * cos(Float(i * 3 + j) + seed)
        let level = Float(j) * 0.032 + grain
        let ochre = V(0.19, 0.115, 0.11) + V(0.57, 0.43, 0.26) * key + V(repeating: level)
        let top = ochre + V(0.28, 0.12, 0.011) * heat
        quad(a, b, c, d, C(ochre * 0.84, 1), C(top, 1))
        if j == 2 {
          let shift = n * (0.004 * radius)
          let x = a + (d - a) * 0.69 + shift
          let y = b + (c - b) * 0.53 + shift
          let edge = C(0.99, 0.62, 0.21, 0.23 + heat * 0.72)
          quad(x, y, y + (c - b) * 0.055, x + (d - a) * 0.036, edge, edge)
        }
        a = d
        b = c
      }
      let n = normalize(cross(cap - a, b - a))
      if dot(n, view) < 0 { continue }
      let lit = max(0, dot(n, sun))
      let tint = V(0.34, 0.22, 0.16) + V(0.50, 0.39, 0.21) * lit
      quad(a, b, cap, cap, C(tint, 1), C(tint * 1.1, 1))
    }
  }

  // Ground contact shadows and broken concentric cracks, all in tile space.
  private mutating func fissure(_ center: V, _ radius: Float, _ weight: Float) {
    guard weight > 0 && radius > 0 else { return }
    let shadow = C(0.09, 0.045, 0.035, 0.73 * weight)
    let clear = C(0.18, 0.13, 0.07, 0)
    for i in 0..<11 {
      let a = Float(i) * 0.57119867
      let dir = V(cos(a), 0, sin(a))
      let next = V(cos(a + 0.57119867), 0, sin(a + 0.57119867))
      quad(center, center, center + next * radius, center + dir * radius, shadow, clear)
      let start = center + dir * radius * 0.21
      let mid = center + dir * radius * 0.55 + next * (0.15 * radius)
      let end = center + dir * radius * (1 + 0.2 * cos(a * 5))
      let w = V(-dir.z, 0, dir.x) * radius * 0.043
      quad(start - w, start + w, mid + w * 0.4, mid - w * 0.4, shadow, shadow)
      quad(mid - w * 0.4, mid + w * 0.4, end, end, shadow, clear)
    }
  }

  private mutating func gravel(_ center: V, _ t: Float, _ force: Float) {
    guard t > 0 && t < 42 else { return }
    for i in 0..<16 {
      let k = Float(i)
      let a = k * 2.4
      let time = t / (25 + 12 * abs(sin(k * 1.37)))
      guard time < 1 else { continue }
      let arc = 4 * time * (1 - time)
      let out = V(cos(a), 0, sin(a))
      let distance = (0.26 + time * (0.67 + 0.26 * sin(k))) * force
      let p = center + out * distance + V(0, arc * force * (0.18 + 0.43 * abs(sin(a))), 0)
      let size = (0.061 + 0.028 * sin(k * 3.84)) * (1 - time) * force
      let edge = V(-out.z, 0, out.x) * size
      let span = (out * sin(t * 0.29 + k) + V(0, cos(t * 0.29 + k), 0)) * size
      let shade = C(0.15, 0.083, 0.065, 1)
      let sun = C(0.86, 0.66, 0.41, 1)
      quad(p - span, p + edge, p + span, p - edge, shade, sun)
      quad(p - span, p + edge, p + out * size, p - edge, sun, shade)
    }
  }

  // A dark core under eight overlapping plates. The same pieces that
  // turn through the throw shear off on contact and skip on the ground.
  private mutating func thrownRock(
    _ center: V, _ axis: V, _ view: V, _ size: Float, _ angle: Float, _ hit: Float
  ) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    // Keep loose plates on the same rigid body through the long lane.
    let first = vertices.count
    let tumble = normalize(side + up * 0.29 - axis * 0.13)
    let rotation = simd_quatf(angle: angle, axis: tumble)
    let core = size * (1 - smooth(hit, 0, 5))
    let crack = smooth(hit, 0, 2) * (1 - smooth(hit, 3, 8))
    if core > 0 {
      crag(
        center, radius: 0.32 * core, height: 0.34 * core,
        rotation: rotation, view: view, seed: 2.17, heat: crack)
    }
    var stone = MoveSculpt(view)
    for i in 0..<8 {
      let k = Float(i)
      let a = 2.4 * k
      let y = (k - 3.5) * 0.24
      let out = rotation.act(normalize(V(cos(a), y, sin(a))))
      let launch = center + out * ((0.22 + 0.045 * sin(a)) * size)
      let delay = 1.25 * (1 - dot(out, axis))
      let age = max(0, hit - delay)
      let life = 12 + 4 * sin(2 * a)
      let f = min(1, age / life)
      let bounce = MoveSculpt.arc(age, life, life + 5)
      let energy = size * (1 - smooth(age, life - 1, life + 6))
      guard energy > 0 else { continue }
      let kick = side * (0.53 * sin(a)) - axis * (0.19 + 0.28 * cos(a))
      var p = launch + kick * (f * (1.63 - 0.63 * f) + 0.11 * smooth(age, life, life + 5))
      p.y += f * (0.096 - launch.y + (0.76 + 0.39 * y) * (1 - f)) + 0.093 * bounce
      let turn = simd_quatf(angle: (0.24 + 0.12 * y) * age, axis: tumble)
      let pole = turn.act(out)
      let tangent = turn.act(rotation.act(V(-sin(a), 0, cos(a))))
      let across = cross(pole, tangent)
      let r = energy * (0.173 + 0.026 * cos(3.17 * k)) * (1 - 0.54 * f)
      let shade = V(0.063, 0.028, 0.034)
      let ochre = V(0.29, 0.17, 0.098) + V(repeating: 0.052 * sin(a))
      let rim = V(0.82, 0.54, 0.27)
      let flint = MoveSculpt.Skin(shade, ochre, rim * 0.29)
      let seam = MoveSculpt.Skin(shade + rim * crack, ochre + rim * (0.33 + crack), rim)
      let tip = p + (pole * 0.89 + tangent * 0.24) * r
      let root = p - pole * r
      var prior = p + tangent * r
      for j in 1...6 {
        let b = Float(j) * .pi / 3
        let lip = tangent * cos(b) + across * (sin(b) * 0.84)
        let next = p + (lip + pole * (0.22 * sin(2 * b))) * r
        stone.face(prior, next, tip, flint, solid: true)
        stone.face(next, prior, root, seam, solid: true)
        prior = next
      }
    }
    stone.paint(&self)
    anchorPlates(from: first, at: center)
  }

  mutating func stone(_ beat: BattleBeat, _ caster: V, _ target: V, _ axis: V, _ view: V) {
    let t = beat.performanceAge
    let hit = beat.impact
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let tomb = beat.move == .rockTomb
    let amber = C(1, 0.39, 0.055, 1)
    var chest = target
    if !tomb, hit >= 0 {
      // Debris leaves the impact point before the defender reels away.
      var recoil = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
      beat.apply(&recoil, actor: -beat.side)
      let facing = V(sin(recoil.yaw), 0, cos(recoil.yaw))
      chest -= V(recoil.position.x, recoil.lift, recoil.position.y)
      chest -= facing * (0.52 * recoil.scale * sin(recoil.tilt))
      chest.y += 0.52 * (1 - recoil.scale * cos(recoil.tilt))
    }
    let mark = V(chest.x, 0.039, chest.z)
    let scroll = t + max(0, hit)
    let opening = tomb ? smooth(t, 46, 151) : smooth(t, 44, 91)
    if opening > 0 && opening < 1 {
      // Extract small stones before the main rock rises.
      let origin = tomb ? mark : caster + axis * 0.47
      spiral(
        origin + up * 0.24, axis: up, progress: opening, radius: tomb ? 0.91 : 0.49,
        pitch: 0.18, tint: C(1, 0.56, 0.15, 0.71), count: 2)
      for i in 0..<11 {
        let k = Float(i)
        let a = k * 2.4 + opening
        let out = V(cos(a), 0, sin(a))
        let pos = origin + out * (0.72 - 0.32 * opening) + up * (opening * (0.67 + 0.45 * sin(k)))
        let r = 0.064 * sin(opening * .pi)
        let edge = cross(out, up) * r
        quad(
          pos - up * r, pos + edge, pos + up * r, pos - edge, C(0.22, 0.14, 0.09, 1),
          C(0.95, 0.67, 0.34, 1))
      }
    }

    if hit >= 0 {
      let radius: Float = tomb ? 1.21 : 0.64
      fissure(mark, radius * smooth(hit, 0, 9), 1 - smooth(hit, 16, tomb ? 50 : 39))
    }
    let face = chest + up * 0.18 - axis * 0.21
    let end: V
    if tomb {
      // The two back slabs are taller. Keep the face framed between the
      // shorter pair in front, even when this attack comes from the ally.
      let toward = normalize(V(view.x, 0, view.z))
      let across = cross(up, toward)
      // Drop the cap behind the head so it frames either side through the blink.
      end = target + up * 0.56 - toward * 0.42
      let remain = 1 - smooth(hit, 11, 48)
      for i in 0..<4 {
        let s: Float = i % 2 == 0 ? -1 : 1
        let back = i < 2
        // Set the rear corners wide, then close the opening with the low pair.
        let offset = across * (s * (back ? 0.89 : 0.65)) + toward * (back ? -0.57 : 0.36)
        let out = normalize(offset)
        let base = mark + offset
        let elapsed = scroll - (133 + Float(i) * 39)
        let fall = min(1, max(0, (elapsed + 44) / 44))
        guard fall > 0 && remain > 0 else { continue }
        let r: Float = back ? 0.39 : 0.29
        let height: Float = back ? 0.83 : 0.40
        let sink = height * (0.72 - 0.27 * smooth(elapsed, 0, 6))
        let pos = base + up * (sink + 2.03 * (1 - fall * fall)) + out * ((1 - fall) * 0.65)
        let size = remain * smooth(fall, 0, 0.47)
        let tilt = -0.29 + 1.27 * (1 - fall) + 0.56 * (1 - remain)
        let rotation = simd_quatf(angle: tilt, axis: cross(up, out))
        fissure(base, r * 1.77, size)
        crag(
          pos - up * (height * (1 - remain)), radius: r * size, height: height * size,
          rotation: rotation, view: view, seed: Float(i) * 1.47, heat: 1 - smooth(elapsed, 0, 32))
        gravel(base, elapsed, 0.68)
        if elapsed >= 0 && elapsed < 32 && hit < 0 {
          illuminate(Impact(source: C(base, elapsed + 1), impulse: C(-out, 0.59), tint: amber))
          bend(-out, C(base, 0.74 * (1 - smooth(elapsed, 2, 31))))
        }
      }
    } else {
      end = face - axis * 0.24
    }

    if tomb {
      let arrival = smooth(t, 254, 296)
      let rise = smooth(t, 230, 263)
      if rise > 0 && hit < 8 {
        let falling = end + up * ((1 - arrival * arrival) * 1.88)
        let r = 0.47 * rise * (1 - smooth(hit, 0, 8))
        let spin = simd_quatf(angle: scroll * 0.075, axis: flank)
        crag(
          falling, radius: r, height: r * 1.07, rotation: spin,
          view: view, seed: 0.91, heat: 0.27 + 0.59 * arrival)
      }
    } else if t > 37, hit < 25 {
      // Carry speed through the last frame. Easing the toss into a
      // stop parks the boulder over the face before the HP edge.
      let rise = smooth(t, 37, 87)
      let travel = min(1, max(0, (t - 94) / 78))
      let arrival = travel + (1 - travel) * smooth(hit, 0, 3)
      let from = caster + axis * 0.63 + up * (0.86 * rise)
      let arc = up * (0.73 * 4 * arrival * (1 - arrival))
      let thrown = from + (end - from) * arrival + arc
      thrownRock(thrown, axis, view, rise, t * 0.057 + 2.1 * arrival, hit)
    }

    guard hit >= 0 else { return }
    let strike = normalize(axis - up * (tomb ? 2.2 : 0.19))
    let energy: Float = tomb ? 1.17 : 0.91
    let u = smooth(hit, 1, 34)
    if hit < 39 {
      illuminate(Impact(source: C(face, hit + 1), impulse: C(strike, energy), tint: amber))
      bend(axis, C(mark + axis * (1.32 * u), sin(.pi * u)))
      burst(tomb ? face : end, strike, view, hit, tomb ? energy : 0.62)
      if tomb {
        spiral(
          mark + up * 0.12, axis: up, progress: u, radius: 0.35 + 1.32 * u, pitch: 0.12,
          tint: C(1, 0.60, 0.17, 0.78), count: 3)
      }
    }
    gravel(mark, hit, tomb ? energy : 0.59)

  }
}
