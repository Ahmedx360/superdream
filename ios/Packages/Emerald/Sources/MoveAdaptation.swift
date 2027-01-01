import simd

extension BattleBeat {
  var adaptationForce: Float {
    switch move {
    case .conversion: return timeline.envelope(.announce, 42, 89, 112, 167)
    case .conversion2: return timeline.envelope(.announce, 23, 51, 87, 141)
    case .psychUp: return timeline.envelope(.announce, 67, 113, 137, 179)
    case .camouflage: return timeline.envelope(.announce, 26, 72, 134, 191)
    case .recycle: return timeline.envelope(.announce, 29, 83, 128, 176)
    default: return 0
    }
  }

  func poseAdaptation(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let hold = adaptationForce
    switch move {
    case .conversion:
      // Collapse the orbit into a single point at the centre of the turn.
      let left = t.envelope(.announce, 6, 37, 41, 77)
      let right = t.envelope(.announce, 46, 83, 88, 126)
      let click = t.envelope(.announce, 96, 113, 116, 137)
      p.yaw += -0.34 * left + 0.57 * right - 0.16 * click
      p.action.x = 0.17 * left - 0.043 * right + 0.13 * click
      p.tilt = 0.14 * left - 0.17 * hold + 0.17 * click
      p.lift += 0.12 * hold
      p.flash = 0.31 * click
    case .conversion2:
      let load = t.envelope(.announce, 3, 19, 24, 34)
      let expand = t.envelope(.announce, 59, 84, 96, 151)
      let fold = t.envelope(.announce, 110, 134, 142, 178)
      p.position -= forward * (0.13 * hold - 0.11 * expand)
      p.action.x = 0.23 * load + 0.145 * fold
      p.action.z = 0.09 * hold - 0.13 * expand
      p.tilt = 0.19 * load - 0.19 * hold + 0.21 * expand - 0.055 * fold
      p.yaw += 0.52 * hold - 0.41 * expand
      p.flash = 0.21 * fold
    case .psychUp:
      let peer = t.envelope(.announce, 6, 33, 57, 92)
      let collect = t.envelope(.announce, 74, 106, 109, 129)
      let tall = t.envelope(.announce, 113, 144, 152, 186)
      p.position += forward * (0.147 * peer - 0.075 * collect)
      p.tilt = 0.2 * peer - 0.14 * collect - 0.14 * tall
      p.action.x = 0.11 * peer + 0.18 * collect - 0.096 * tall
      p.yaw += -0.16 * peer + 0.24 * tall
      p.flash = 0.15 * tall
    case .camouflage:
      let press = t.envelope(.announce, 16, 42, 50, 89)
      let twist = t.envelope(.announce, 61, 102, 131, 191)
      let up = t.envelope(.announce, 143, 172, 181, 208)
      p.tilt = 0.16 * press + 0.114 * hold - 0.13 * up
      p.yaw += 0.31 * press - 0.44 * twist
      p.action.x = 0.18 * press + 0.093 * hold - 0.041 * up
      p.action.z = 0.106 * twist
    case .recycle:
      let gather = t.envelope(.announce, 5, 33, 41, 64)
      let turn = t.envelope(.announce, 35, 79, 90, 151)
      let catchUp = t.envelope(.announce, 116, 143, 150, 182)
      let settle = t.envelope(.announce, 151, 168, 171, 198)
      p.yaw += -0.39 * gather + 0.59 * turn - 0.17 * catchUp
      p.tilt = 0.18 * gather - 0.19 * turn + 0.13 * catchUp
      p.action.x = 0.17 * gather - 0.048 * turn + 0.14 * settle
      p.lift += 0.13 * MoveSculpt.arc(age, 89, 161)
      p.flash = 0.14 * catchUp
    default: return
    }
    p.action.y = hold
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawAdaptation(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let t = b.age
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let chest = root + up * 0.66
    let mark = chest + view * 0.57
    switch b.move {
    case .conversion, .conversion2:
      // Conversion assembles a cube from six independent faces. The
      // defensive version hinges it apart into a shell around the caster.
      let outward = b.move == .conversion2
      let open = outward ? smooth(t, 48, 92) : 1 - smooth(t, 49, 110)
      let show = b.timeline.envelope(
        .announce, outward ? 18 : 29, outward ? 36 : 58,
        outward ? 103 : 116, outward ? 161 : 143)
      guard show > 0 else { return }
      let hub = outward ? mark - view * (open * 0.57) : mark
      let colors = [
        V(0.18, 0.73, 1), V(1, 0.29, 0.22), V(0.93, 0.76, 0.084),
        V(0.26, 0.94, 0.55), V(0.39, 0.31, 1), V(0.92, 0.29, 0.77),
      ]
      let turn = 0.66 + open * (outward ? 1.78 : -2.87)
      let q = simd_quatf(angle: turn, axis: normalize(axis + up * 1.26))
      let basis = [q.act(x), q.act(y), q.act(view)]
      var pieces = MoveSculpt(view)
      for i in 0..<6 {
        let n = Float(i)
        let face = basis[i / 2] * (i % 2 == 0 ? Float(1) : -1)
        let tangent = basis[(i / 2 + 1) % 3]
        let ray = axis * cos(turn + n * 1.047198) + side * sin(turn + n * 1.047198)
        let orbit = chest + ray * 0.79 + up * (sin(n * 2.31 + turn) * 0.38)
        let start = hub + face * (show * 0.183)
        let mid = start + (orbit - start) * open
        let trail = sin(.pi * open) * show
        if trail > 0.01 {
          let behind = mid + (orbit - start) * ((outward ? -0.32 : 0.32) * trail)
          let nib = tangent * (0.071 * trail)
          strip([behind, (behind + mid) * 0.5, mid], [.zero, nib, nib], C(colors[i], trail), 1)
        }
        let hinge = simd_quatf(angle: open * (0.97 + 0.41 * n), axis: tangent)
        let across = hinge.act(cross(face, tangent))
        let width = (0.179 + (outward ? 0.082 : -0.097) * open) * show
        let skin = MoveSculpt.Skin(colors[i] * 0.32, colors[i], V(0.73, 0.96, 1), 0.52, 0.93 * show)
        let rim = MoveSculpt.Skin(colors[i] * 0.64, V(0.81, 0.94, 1), V(1, 1, 1), 0.47, show)
        let half = [tangent, across, -tangent, -across]
        for j in 0..<4 {
          let a = half[j]
          let d = half[(j + 1) % 4]
          let left = mid + (a - d) * width
          let right = mid + (a + d) * width
          let inner = mid + a * (width * 0.83)
          pieces.face(mid, left, inner, skin)
          pieces.face(mid, inner, right, skin)
          pieces.face(left, inner, right, rim)
        }
      }
      pieces.paint(&self)
      let lock = outward ? MoveSculpt.arc(t, 24, 61) : MoveSculpt.arc(t, 96, 139)
      sealGleam(hub + y * (0.17 * show), view, 0.21 * lock)
    case .psychUp:
      // Read a reflection in the other lane. The reflection travels
      // home without striking the subject or displacing its feet.
      for i in 0..<3 {
        let start = 19 + Float(i) * 14
        let u = smooth(t, start + 18, start + 84)
        let show = b.timeline.envelope(.announce, start, start + 26, start + 83, start + 116)
        guard show > 0 else { continue }
        let center = target + (mark - target) * u + up * (0.29 * sin(.pi * u))
        let turn = u * .pi * 1.21 + Float(i) * 1.047198
        let orbit = 0.47 + 0.17 * cos(2 * .pi * u)
        for sign: Float in [-1, 1] {
          var line = [V]()
          var w = [V]()
          for k in 0...14 {
            let f = Float(k) / 14
            let a = turn + (f - 0.5) * 1.91
            let radial = (y * cos(a) + x * sin(a)) * sign
            line.append(center + radial * orbit + view * (0.16 * sin(a)))
            w.append(radial * (0.05 * show * sin(f * .pi)))
          }
          strip(line, w, C(0.82, 0.42 + 0.22 * u, 1, show), 1)
        }
      }
      sealGleam(mark, view, 0.16 * MoveSculpt.arc(t, 102, 156))
    case .camouflage:
      let floor = V(root.x, 0.034, root.z)
      for i in 0..<31 {
        let n = Float(i)
        let start = 25 + Float(i % 7) * 8
        let u = smooth(t, start, start + 83)
        let fade = b.timeline.envelope(.announce, start, start + 19, start + 81, start + 119)
        guard fade > 0 else { continue }
        let a = 2.39996 * n + 0.81 * u
        let ray = side * cos(a) + axis * sin(a)
        let across = cross(up, ray)
        let r = 0.96 - 0.52 * u
        let trunk = floor + ray * r + up * ((0.57 + 0.33 * sin(n * 1.83)) * u)
        let h = (0.118 + 0.041 * sin(n)) * fade
        let fold = up * (0.28 + 0.61 * u) - ray * (0.97 - 0.82 * u)
        let lip = across * h
        let base = trunk - lip
        let far = trunk + lip
        let high = trunk + fold * h
        let tip = trunk + fold * (h * (ground.sod ? 2.61 : 1.42))
        let ridge = high + ray * (0.53 * h)
        let dark = C(ground.rim, fade)
        let lit = C(ground.top, fade)
        if ground.sod {
          let bend = across * (0.89 * h * sin(n + u * 3.18))
          let point = tip + bend - up * (0.43 * h)
          let seam = high + bend * 0.31 + ray * (0.26 * h)
          let shoulder = high - ray * (0.13 * h)
          let shine = C(ground.top * 1.3, fade)
          quad(trunk, shoulder - lip * 0.69, seam, trunk, dark, lit)
          quad(trunk, seam, shoulder + lip * 0.72, trunk, lit, shine)
          quad(shoulder - lip * 0.69, seam, point, point, dark, lit)
          quad(seam, shoulder + lip * 0.72, point, point, lit, shine)
        } else {
          quad(base, ridge, tip - lip, tip - lip, dark, lit)
          quad(ridge, far, tip + lip, tip - lip, lit, C(ground.clay, fade))
        }
      }
      let gather = b.timeline.envelope(.announce, 27, 57, 86, 128)
      bend(-axis, C(floor, 0.51 * gather))
    case .recycle:
      let rise = smooth(t, 21, 96)
      let close = smooth(t, 113, 156)
      let show = b.timeline.envelope(.announce, 19, 46, 117, 162)
      guard show > 0 else { return }
      let center = mark + up * (0.84 * rise - 0.72 * close)
      let size = 0.47 * show
      for i in 0..<3 {
        let a = Float(i) * 2.094395 + t * 0.039
        var loop = [V]()
        var widths = [V]()
        for j in 0...18 {
          let f = Float(j) / 18
          let angle = a + f * 1.34
          let ray = x * cos(angle) + y * sin(angle)
          let r = size * (1 + 0.09 * sin(3 * angle))
          let point = center + ray * r + view * (show * 0.23 * sin(angle + t * 0.018))
          let roll = 0.47 * sin(3.84 * f + angle)
          let edge = (ray + view * roll) * ((0.13 + 0.09 * f) * size)
          if let p = loop.last, let w = widths.last {
            let crease = view * (0.095 * size)
            let mint = C(0.35, 0.88 - 0.27 * roll, 0.25, show)
            let shade = C(0.057, 0.49 + 0.26 * roll, 0.13, show)
            quad(p - w, point - edge, point + crease, p + crease, shade, mint)
            quad(p + crease, point + crease, point + edge, p + w, shade, mint)
          }
          loop.append(point)
          widths.append(edge)
        }
        let base = loop[18]
        let width = widths[18] * 1.91
        let point = base + cross(view, width) * 1.14
        let tip = C(0.54, 1, 0.23, show)
        quad(base - width, base, point, point, C(0.093, 0.62, 0.17, show), tip)
        quad(base, base + width, point, point, C(0.34, 0.97, 0.21, show), tip)
      }
      sealGleam(center, view, 0.16 * MoveSculpt.arc(t, 79, 141))
    default: return
    }
  }
}
