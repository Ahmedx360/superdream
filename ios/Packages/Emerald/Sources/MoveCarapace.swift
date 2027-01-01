import simd

extension BattleBeat {
  var carapaceForce: Float {
    switch move {
    case .withdraw: return timeline.envelope(.announce, 29, 63, 139, 187)
    case .acidArmor: return timeline.envelope(.announce, 30, 80, 111, 182)
    case .ironDefense: return timeline.envelope(.announce, 24, 70, 143, 198)
    case .sharpen:
      return timeline.envelope(.announce, 23, 49, 58, 78)
        + timeline.envelope(.announce, 78, 100, 126, 161)
    default: return 0
    }
  }

  func poseCarapace(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let armor = carapaceForce
    switch move {
    case .withdraw:
      let peek = t.envelope(.announce, 4, 24, 26, 41)
      let snap = t.envelope(.announce, 43, 57, 59, 73)
      let reopen = t.envelope(.announce, 158, 190, 192, 222)
      p.position -= forward * (0.12 * armor - 0.042 * peek - 0.031 * reopen)
      p.scale *= 1 - 0.36 * armor + 0.04 * snap
      p.tilt = -0.15 * peek + 0.21 * armor + 0.12 * snap - 0.077 * reopen
      p.yaw += -0.16 * peek + 0.32 * armor - 0.09 * reopen
      p.action.x = 0.24 * armor + 0.096 * snap - 0.04 * reopen
    case .acidArmor:
      let pool = t.envelope(.announce, 46, 87, 118, 163)
      let pour = t.envelope(.announce, 119, 155, 161, 193)
      let catchWeight = t.envelope(.announce, 168, 183, 187, 211)
      p.scale *= 1 - 0.46 * pool
      p.tilt = 0.19 * (armor - pool) - 0.21 * pour + 0.12 * catchWeight
      p.action.x = 0.19 * armor + 0.54 * pool - 0.105 * pour + 0.11 * catchWeight
      p.action.z = 0.13 * (armor - pool) - 0.095 * pour
      p.yaw += 0.48 * pool - 0.26 * pour
      p.flash = 0.12 * pour
    case .ironDefense:
      // Drive the three staggered courses into place from the feet up.
      let foot = t.envelope(.announce, 33, 48, 50, 66)
      let hip = t.envelope(.announce, 59, 73, 76, 92)
      let chest = t.envelope(.announce, 86, 100, 106, 129)
      let release = t.envelope(.announce, 149, 172, 177, 213)
      p.action.x = 0.16 * armor + 0.16 * foot + 0.1 * hip + 0.079 * chest - 0.075 * release
      p.position -= forward * (0.064 * armor - 0.028 * release)
      p.tilt = 0.18 * foot - 0.14 * hip - 0.09 * chest
      p.yaw += -0.123 * foot + 0.23 * hip - 0.16 * chest + 0.09 * release
      p.flash = 0.13 * t.envelope(.announce, 103, 123, 126, 153)
    case .sharpen:
      let pass = t.envelope(.announce, 18, 49, 55, 78)
      let back = t.envelope(.announce, 76, 101, 107, 137)
      let set = t.envelope(.announce, 105, 125, 129, 166)
      let follow = t.envelope(.announce, 114, 139, 142, 183)
      p.action.x = 0.14 * pass - 0.053 * back + 0.081 * set
      p.position += V2(-forward.y, forward.x) * (0.064 * (pass - back))
      p.yaw += 0.36 * pass - 0.42 * back + 0.115 * follow
      p.action.z = 0.16 * pass - 0.13 * back
      p.tilt = 0.1 * pass - 0.17 * back + 0.079 * set
      p.flash = 0.105 * set
    default: return
    }
    p.action.y = armor
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawCarapace(_ b: BattleBeat, _ root: V, _ fit: V2, _ axis: V, _ view: V) {
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let floor = V(root.x, 0.043, root.z)
    let t = b.age
    let first = vertices.count
    let facing = normalize(V(view.x, 0, view.z))
    let azimuth = atan2(dot(facing, side), dot(facing, axis))
    switch b.move {
    case .withdraw:
      // Each shield overlaps the next like scales on a tortoise. The
      // bright lip rolls under, closing the dark gap above the shoulders.
      let seal = b.timeline.envelope(.announce, 30, 69, 131, 178)
      let seat = b.timeline.envelope(.announce, 55, 68, 70, 87)
      let fade = b.timeline.envelope(.announce, 26, 48, 137, 179)
      guard fade > 0 else { return }
      var shell = MoveSculpt(view)
      let top = MoveSculpt.Skin(
        V(0.032, 0.079, 0.04), V(0.29, 0.62, 0.23), V(0.47, 0.72, 0.26), 0.18, fade)
      let edge = MoveSculpt.Skin(
        V(0.23, 0.12, 0.026), V(1, 0.69, 0.29), V(1, 0.91, 0.42), 0.38, fade)
      let lip = floor + up * (0.094 - 0.042 * seat)
      let sweep = smooth(t, 68, 132)
      let light = azimuth - 1.22 + 2.44 * sweep
      let height = 0.28 + seal * 0.56 - seat * 0.055
      var glint = lip
      for i in 0..<9 {
        let angle = Float(i) * 0.698132 + 0.46 * seal
        func point(_ u: Float, _ w: Float) -> V {
          let a = angle + (.pi / 9) * w - 0.39 * u
          let radial = axis * cos(a) + side * sin(a)
          let distance = 0.63 * fit.x * cos((.pi / 2) * u * seal)
          let bulge = 1 - 0.075 * abs(w) * (1 - u * u)
          let h = height * fit.y * sin((.pi / 2) * u) * bulge
          return lip + radial * (distance * bulge) + up * h
        }
        // Follow the folded surface, including the trough between scutes.
        let latitude = 0.39 + 0.27 * sin(.pi * sweep)
        let delta = light - angle + 0.39 * latitude
        let w = atan2(sin(delta), cos(delta)) * 9 / .pi
        if abs(w) <= 1 {
          glint = point(latitude, w) + view * 0.012
        }
        for j in 0..<6 {
          let u = Float(j) / 6
          let v = Float(j + 1) / 6
          let ridge = point(u, 0)
          let crown = point(v, 0)
          for sign: Float in [-1, 1] {
            let a = point(u, sign)
            let c = point(v, sign)
            let spec = smooth(sign * w, -0.7, 0.45) * (1 - smooth(sign * w, 0.45, 1.6))
            var skin = top
            let band = smooth(0.3 - abs(u + 0.083 - latitude), 0, 0.3)
            skin.lit += V(0.36, 0.32, 0.18) * (spec * band * seal)
            shell.face(a, ridge, c, skin)
            shell.face(ridge, crown, c, skin)
          }
        }
        let low = point(0, -1)
        let high = point(0, 1)
        shell.loft([low, point(0, 0), high], up, 6, edge) { _ in V2(0.066, 0.045) }
      }
      shell.paint(&self)
      let close = b.timeline.envelope(.announce, 48, 65, 71, 94)
      bend(axis, C(floor, 0.37 * close))
      sealGleam(glint, view, 0.123 * b.timeline.envelope(.announce, 71, 89, 98, 128))
      anchorPlates(from: first, at: floor)
    case .acidArmor:
      // An iridescent meniscus spreads past the feet. Beads fly out as
      // the body sinks and run back up the limbs to form a second skin.
      let flood = b.timeline.envelope(.announce, 25, 85, 115, 186)
      guard flood > 0 else { return }
      let set = smooth(t, 111, 178)
      let pool = b.timeline.envelope(.announce, 46, 87, 118, 163)
      let draw = b.timeline.envelope(.announce, 113, 149, 152, 181)
      let center = floor + up * (0.023 + 0.071 * flood)
      let acid = MoveSculpt.Skin(
        V(0.18, 0.025, 0.37), V(0.69, 0.42, 1), V(0.41, 1, 0.72), 0.63, 0.89 * flood)
      var liquid = MoveSculpt(view)
      // Pull the pool into a narrowing collar as the shoulders rise.
      let throat = center + up * (fit.y * (0.14 * pool + 0.73 * draw))
      let waist = center + (throat - center) * 0.34
      let spread = fit.x * flood
      liquid.loft([center, waist, throat], axis, 18, acid) { u in
        let radius = spread * (u == 0 ? 0.46 : u == 0.5 ? 0.265 : 0.19)
        return V2(repeating: radius)
      }
      for layer in 0..<2 {
        var line = [V]()
        var widths = [V]()
        for j in 0...36 {
          let a = Float(j) * .pi / 18
          let radial = axis * cos(a) + side * sin(a)
          let h = 0.052 * sin(a * 6 + t * 0.091)
          let size: Float = layer == 0 ? 0.8 : 0.48 + 0.19 * pool - 0.18 * draw
          let rim = center + radial * ((size + h) * flood * fit.x)
          line.append(rim)
          widths.append(radial * (0.027 * flood))
          if layer == 0 && j > 0 {
            let inner = C(0.21, 0.041, 0.39, 0.87 * flood)
            let outer = C(0.63, 0.41, 1, 0.85 * flood)
            quad(center, center, line[j - 1], rim, inner, outer)
          }
        }
        strip(line, widths, C(0.62, 1, 0.79, flood), 1)
      }
      for i in 0..<13 {
        let n = Float(i)
        let a = n * 2.4 + set * 1.16
        let r = 0.79 + 0.14 * cos(n * 1.83)
        let h = 0.22 + 0.16 * cos(n * 1.21)
        let rise = MoveSculpt.arc(t, 34 + n * 2, 93 + n * 2)
        let ray = axis * cos(a) + side * sin(a)
        let gather = smooth(t, 109 + n, 149 + n)
        let reach = r * flood * (1 - gather) + 0.22 * gather
        let climb = smooth(t, 123 + n, 159 + n)
        let drop = center + ray * (reach * fit.x) + up * (h * rise + (0.58 + h) * climb * fit.y)
        let radius = (0.058 + 0.031 * sin(n)) * (flood + 0.32 * draw)
        liquid.ball(
          drop, axis * radius, up * (radius * (1 + set * 1.47)), side * radius, acid, 8, 5)
      }
      liquid.paint(&self)
      anchorPlates(from: first, at: floor)
      bend(axis, C(floor, 0.52 * flood))
    case .ironDefense:
      var steel = MoveSculpt(view)
      var highlights = [(V, Float)]()
      for level in 0..<3 {
        let n = Float(level)
        let start = 19 + 26 * n
        let release = smooth(t, 143 - n * 5, 192 - n * 5)
        let lock = smooth(t, start, start + 29)
        let fade = smooth(t, start, start + 21) * (1 - release)
        guard fade > 0 else { continue }
        let dir: Float = level == 1 ? -1 : 1
        let rise = up * fit.y
        let seat = b.timeline.envelope(.announce, start + 19, start + 29, start + 30, start + 42)
        let y = 0.19 + n * 0.32 + 0.17 * (1 - lock) - 0.028 * seat
        let hub = floor + rise * (y + release * 0.12)
        let radius = (0.59 - 0.046 * n) * fit.x + 0.32 * (1 - lock) + 0.16 * release
        let time = t - n * 7
        let sweep = smooth(time, 88, 143)
        let power = b.timeline.envelope(
          .announce, 88 + n * 7, 104 + n * 7, 120 + n * 7, 143 + n * 7)
        let light = azimuth + 1.42 * (2 * sweep - 1)
        let gleam = axis * cos(light) + side * sin(light)
        highlights.append((hub + gleam * (radius + 0.061) + rise * 0.092, 0.106 * power))
        for j in 0..<7 {
          let a = Float(j) * (2 * .pi / 7) + dir * (0.92 * lock - 0.34 * release) + n * .pi / 7
          let ray = axis * cos(a) + side * sin(a)
          let mark = hub + ray * radius
          let halfWidth = 0.447 * fade
          func normal(_ u: Float) -> V {
            let angle = a + (2 * u - 1) * halfWidth
            return axis * cos(angle) + side * sin(angle)
          }
          let inlay = MoveSculpt.Skin(
            V(0.19, 0.092, 0.031), V(1, 0.61, 0.18), V(1, 0.79, 0.54), 0.43, fade)
          // Roll each plate around the course. Sample the moving reflection
          // across the bend so only a narrow part of a plate catches light.
          let rows = (0...4).map { hub + normal(Float($0) / 4) * radius }
          func reflection(_ u: Float) -> MoveSculpt.Skin {
            let shine = smooth(dot(normal(u), gleam), 0.91, 0.999) * power
            let lit = V(0.26, 0.46, 0.68) + V(0.72, 0.52, 0.32) * shine
            return MoveSculpt.Skin(
              V(0.04, 0.067, 0.13), lit, V(0.73, 0.92, 1), 0.45, 0.94 * fade)
          }
          steel.loft(rows, up, 8, skin: reflection) { u in
            V2((u == 0 || u == 1 ? 0.132 : 0.167) * fit.y, 0.056 * fade)
          }
          let rivet = mark + ray * (0.057 * fade) + rise * 0.035
          let r = 0.034 * fade * fit.y
          steel.ball(rivet, axis * r, up * r, side * r, inlay, 6, 4)
        }
      }
      steel.paint(&self)
      for (point, size) in highlights {
        sealGleam(point, view, size)
      }
      anchorPlates(from: first, at: floor)
      let step = MoveSculpt.arc(t, 37, 68) + MoveSculpt.arc(t, 68, 91) + MoveSculpt.arc(t, 93, 126)
      bend(axis, C(floor, step * 0.43))
    case .sharpen:
      let x = normalize(cross(up, view))
      let y = cross(view, x)
      for i in 0..<2 {
        let start: Float = i == 0 ? 25 : 76
        let grind = smooth(t, start - 2, start + 39)
        let show = b.timeline.envelope(.announce, start - 7, start + 14, start + 36, start + 64)
        guard show > 0 else { continue }
        let dir: Float = i == 0 ? 1 : -1
        let pivot = root + up * (0.68 * fit.y) + view * (0.58 * fit.x)
        let run = x * (dir * 0.39) + y * 0.48
        let cross = x * (dir * 0.41) - y * 0.35
        let blade = pivot + cross * 0.23
        // Grind against the convex bevel. The trailing edge cools behind the stone.
        func bevel(_ u: Float) -> V {
          let bow = 4 * u * (1 - u)
          return blade + run * (2 * u - 1) - cross * (0.12 * bow) + view * (0.079 * bow)
        }
        let point = bevel(grind)
        let path = (0...10).map { bevel(Float($0) / 10) }
        let widths = (0...10).map { j -> V in
          let u = Float(j) / 10
          return cross * (0.15 * 4 * u * (1 - u))
        }
        strip(path, widths, C(0.36, 0.74, 1, show * 0.84), 2)
        let contact = b.timeline.envelope(.announce, start, start + 13, start + 32, start + 45)
        let tail = max(0, grind - 0.39)
        strip(
          [bevel(tail), bevel((tail + grind) * 0.5), point],
          [.zero, cross * (0.093 * contact), .zero], C(1, 0.98, 0.81, contact), 1)
        var stone = MoveSculpt(view)
        let slate = MoveSculpt.Skin(
          V(0.041, 0.088, 0.19), V(0.34, 0.55, 0.73), V(0.63, 0.84, 1), 0.31, show)
        let leave = smooth(t, start + 34, start + 59)
        let tip = point + (run * 0.23 + cross * 0.31) * leave
        let spine = tip + cross * 0.21 - run * 0.077
        let nose = tip + cross * 0.43 - run * 0.16
        stone.loft([tip, spine, nose], run, 5, slate, hard: true) { u in
          let r: Float = u == 0.5 ? 0.1 : 0.016
          return V2(r * show, r * 0.71 * show)
        }
        stone.paint(&self)
        sealGleam(point, view, 0.147 * contact)
        for j in 0..<6 {
          let k = Float(j)
          let u = (t - start - k * 5) / 17
          guard u > 0 && u < 1 else { continue }
          let mark = bevel(smooth(start + k * 5, start - 2, start + 39))
          let ray = cross * (0.31 + k * 0.062) - run * (0.31 + 0.22 * sin(k * 5))
          let spark = mark + ray * u - up * (0.16 * u * u)
          let pen = (x * dir + y) * (0.021 * (1 - u))
          strip(
            [spark - ray * min(u, 0.34), spark, spark + ray * 0.056], [.zero, pen, .zero],
            C(1, 0.61, 0.14, show), 1)
        }
      }
      anchorPlates(from: first, at: root)
    default: return
    }
  }
}
