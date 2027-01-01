import simd

extension BattleBeat {
  var squallForce: Float {
    switch move {
    case .mist: return timeline.envelope(.announce, 33, 74, 92, 145)
    case .haze: return timeline.envelope(.announce, 35, 57, 83, 140)
    case .waterSport:
      return timeline.envelope(.announce, 29, 50, 54, 73)
        + timeline.envelope(.announce, 74, 93, 102, 137)
    default: return 0
    }
  }

  func poseSquall(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let flow = squallForce
    switch move {
    case .mist:
      // Gather a cool breath, then stand into the still air.
      let scoop = t.envelope(.announce, 6, 31, 34, 59)
      let sink = t.envelope(.announce, 113, 146, 149, 177)
      p.action.x = 0.117 * scoop - 0.053 * flow + 0.081 * sink
      p.tilt = 0.14 * scoop - 0.116 * flow + 0.042 * sink
      p.yaw += 0.32 * scoop - 0.19 * flow + 0.07 * sink
      p.lift += 0.07 * t.envelope(.announce, 47, 88, 95, 141)
    case .haze:
      let up = t.envelope(.announce, 3, 30, 36, 51)
      let drop = t.envelope(.announce, 39, 54, 55, 84)
      let settle = t.envelope(.announce, 121, 148, 159, 198)
      p.tilt = -0.24 * up + 0.18 * flow + 0.096 * drop - 0.072 * settle
      p.position += forward * (-0.066 * up + 0.141 * flow + 0.046 * drop)
      p.action.x = -0.038 * up + 0.106 * flow + 0.14 * drop
      p.yaw += 0.23 * up - 0.104 * flow
    case .waterSport:
      // Two paddling strokes. The body crosses over as the first sheet
      // of water breaks. The second stroke pulls the feet off the floor.
      let wind = t.envelope(.announce, 4, 24, 30, 45)
      let toss = t.envelope(.announce, 32, 54, 57, 88)
      let load = t.envelope(.announce, 54, 73, 77, 88)
      let hang = MoveSculpt.arc(age, 82, 123)
      let land = t.envelope(.announce, 117, 125, 126, 155)
      let trail = t.envelope(.announce, 77, 103, 118, 167)
      let flick = toss - trail
      p.position += V2(-forward.y, forward.x) * (0.13 * flick)
      p.yaw += 0.42 * wind - 0.59 * flick
      p.tilt = 0.17 * wind - 0.16 * toss + 0.14 * load - 0.26 * hang + 0.24 * land
      p.action.x = 0.14 * wind + 0.21 * load + 0.24 * land
      p.action.z = 0.15 * flick
      p.lift += 0.27 * hang
    default: return
    }
    p.action.y = flow
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawSquall(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let side = cross(axis, up)
    let floor = V(root.x, 0.034, root.z)
    let t = b.age
    switch b.move {
    case .mist:
      // Condense low to the grass. A narrow band of rime climbs out of
      // each cool eddy, shedding glints as it evaporates.
      for i in 0..<5 {
        let start = 18 + Float(i) * 11
        let u = (t - start) / 124
        guard u > 0, u < 1 else { continue }
        let air = MoveSculpt.arc(u, 0, 1)
        var path = [V]()
        var widths = [V]()
        for j in 0...16 {
          let f = Float(j) / 16
          let angle = Float(i) * 2.399 + u * 2.86 + f * 1.11
          let ray = side * cos(angle) + axis * sin(angle)
          let p = floor + ray * (0.39 + 0.37 * air)
          let h = (0.06 + 0.27 * f + 0.91 * u) * smooth(u, 0, 0.31)
          let mark = p + up * h
          path.append(mark)
          widths.append(up * (sin(.pi * f) * 0.062 * air))
          if j.isMultiple(of: 4) {
            let a = (0.063 + 0.18 * f) * air
            sculptPuff(mark, x, y, 0.22 + 0.19 * air, V(0.49, 0.93, 1), a, u)
          }
        }
        strip(path, widths, C(0.67, 1, 0.97, 0.69 * air), 1)
        let flake = MoveSculpt.arc(u, 0.38, 0.94)
        sealGleam(path[14] + up * (0.13 * flake), view, 0.066 * flake)
      }
      let waft = b.timeline.envelope(.announce, 23, 65, 84, 153)
      bend(side, C(floor, 0.22 * waft))
    case .haze:
      // An advancing cold front swallows the floating flecks on *both*
      // sides. The mist follows the pressure wave, leaving clear air.
      let u = (t - 39) / 161
      guard u > 0, u < 1 else { return }
      let start = floor - axis * 0.57
      let delta = V(target.x, floor.y, target.z) + axis * 0.72 - start
      let travel = 1 - (1 - u) * (1 - u)
      let front = start + delta * travel
      let fill = smooth(u, 0, 0.12) * (1 - smooth(u, 0.69, 1))
      for i in 0..<21 {
        let n = Float(i)
        let spread = sin(n * 1.49) * (0.34 + 0.71 * travel)
        let run = travel - 0.31 * (1 - cos(n * 2.39)) - 0.04 * spread * spread
        guard run > 0 else { continue }
        let p = start + delta * run + side * spread
        let rise = 0.16 + 0.09 * cos(n + u * 8) + 0.16 * u
        let face = fill * smooth(run, 0, 0.11)
        let shade = V(0.12, 0.14, 0.44) + V(0.48, 0.58, 0.53) * (0.5 + 0.5 * cos(n * 2.39))
        sculptPuff(p + up * rise, x, y, 0.31 + 0.17 * u, shade, 0.48 * face, u)
      }
      for i in 0..<18 {
        let f = Float(i % 6) * 0.14 + 0.17
        let dy = sin(Float(i) * 7.4)
        let fall = smooth(travel, f - 0.095, f + 0.084)
        let p = start + delta * f + side * (dy * 0.81) + up * ((1 - fall) * (0.59 + 0.23 * dy))
        let mark = x * (0.031 * fill * (1 - fall))
        let tint = C(0.58, 0.74, 1, fill)
        quad(p - mark, p + up * length(mark) * 2, p + mark, p - up * length(mark) * 2, tint, tint)
      }
      let n = side * travel
      var edge = [V]()
      var widths = [V]()
      for j in -10...10 {
        let f = Float(j) / 10
        edge.append(front + n * f - axis * (0.56 * f * f))
        widths.append(axis * (0.047 * (1 - f * f)))
      }
      strip(edge, widths, C(0.55, 0.78, 1, fill), 2)
      bend(
        axis, C(front, fill * 0.51), C(front - n * 0.64, fill * 0.33),
        C(front + n * 0.64, fill * 0.33))
    case .waterSport:
      // The first scoop passes behind the shoulder. The return stroke
      // goes over the head and breaks into drops in front of the feet.
      var water = MoveSculpt(view)
      let pool =
        floor - side
        * (0.13
          * (b.timeline.envelope(.announce, 32, 54, 57, 88)
            - b.timeline.envelope(.announce, 77, 103, 118, 167)))
      let across = axis * 0.74 + side * 0.67
      let depth = cross(across, up)
      let drop = MoveSculpt.Skin(V(0.008, 0.21, 0.72), V(0.21, 0.93, 1), V(0.94, 1, 1), 0.90)
      for i in 0..<2 {
        let bank = across * (i == 0 ? Float(1) : -1)
        let u = i == 0 ? (t - 27) / 59 : (t - 73) / 75
        guard u > 0, u < 1.47 else { continue }
        let apex: Float = i == 0 ? 1.29 : 1.75
        let tip: Float = i == 0 ? -0.48 : 0.48
        let origin = pool - bank * 0.60 + up * 0.053
        // The lip runs ahead as the sheet stretches and thins. Give
        // each rib its own trajectory but weld the edges until breakup.
        func point(_ v: Float, _ k: Float) -> V {
          let f = min(1, max(0, v - 0.064 * k + 0.031 * sin(k * 6.7)))
          let air = 4 * f * (1 - f)
          let arc = air * (apex - 0.15 * k * k + 0.052 * cos(k * 6.2))
          let rise = tip * air + k * (0.09 + 0.30 * f + 0.11 * air)
          let span = 1.34 + 0.14 * air - k * k * 0.078
          return origin + bank * (span * f) + up * arc + depth * rise
        }
        for j in 0..<12 {
          let k = Float(j) / 6 - 1
          let next = Float(j + 1) / 6 - 1
          var a = point(u, k)
          var c = point(u, next)
          for row in 1...9 {
            let lip = row == 1
            let f = Float(row) / 9
            let v = u - f * (0.22 + 0.16 * (1 - k * k))
            let heel = point(v, k)
            let edge = point(u - f * (0.22 + 0.16 * (1 - next * next)), next)
            let life = smooth(v, 0, 0.13) * (1 - smooth(u, 0.83, 1.22))
            let skin =
              lip
              ? MoveSculpt.Skin(V(0.14, 0.68, 1), V(0.95, 1, 1), V(1, 1, 1), 1, life)
              : drop.fade((1 - f) * life * 0.68)
            water.face(a, c, edge, skin)
            water.face(a, edge, heel, skin)
            a = heel
            c = edge
          }
        }
        for j in 0..<8 {
          let k = Float(j) / 3.5 - 1
          let delay = 0.064 * k - 0.031 * sin(k * 6.7)
          let a = u - delay
          guard a > 0 else { continue }
          let thrown = min(a, 1)
          let breakaway = depth * (k * 0.15) + bank * (0.15 * cos(k * 8.7)) + up * 0.091
          let bead = point(u, k) + breakaway * (4 * thrown * (1 - thrown))
          let bounce = max(0, a - 1) / (0.27 + 0.06 * k)
          guard bounce < 1 else { continue }
          let scatter = bank * (0.18 * bounce) + depth * (k * 0.16 * bounce)
          let rebound = up * (bounce * (1 - bounce) * (0.64 + 0.26 * sin(k * 8.4)))
          let r = (0.029 + 0.016 * cos(k * 12)) * smooth(a, 0, 0.14) * (1 - bounce)
          water.ball(bead + scatter + rebound, x * r, y * (r * 1.50), view * r, drop, 7, 4)
        }
        let spread = smooth(u, 0.94, 1.44)
        if spread > 0 && spread < 1 {
          let mark = origin + bank * 1.31
          var wave = [V]()
          var w = [V]()
          for k in 0...28 {
            let angle = Float(k) * .pi / 14
            let dir = depth * cos(angle) + bank * (sin(angle) * 0.67)
            let curl = 0.06 * sin(angle * 5) * (1 - spread)
            wave.append(mark + dir * (0.22 + curl + 0.36 * spread))
            w.append(dir * (0.052 * smooth(spread, 0, 0.13) * (1 - spread)))
          }
          strip(wave, w, C(0.54, 0.92, 1, 0.84 * (1 - spread)), 1)
        }
      }
      water.paint(&self)
      let first = b.timeline.envelope(.announce, 85, 92, 109, 131)
      let late = b.timeline.envelope(.announce, 147, 155, 169, 196)
      bend(across, C(pool + across * 0.86, first * 0.61), C(pool - across * 0.91, late * 0.64))
    default: return
    }
  }
}
