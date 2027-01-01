import simd

extension BattleBeat {
  // The rigs read force independently of the root transform.
  var rootingForce: Float {
    guard !missed else { return 0 }
    switch move {
    case .growth:
      return 0.48 * timeline.envelope(.announce, 36, 59, 76, 104)
        + timeline.envelope(.announce, 86, 113, 139, 193)
    case .ingrain: return timeline.envelope(.announce, 31, 46, 129, 192)
    case .synthesis: return timeline.envelope(.announce, 36, 99, 134, 200)
    case .aromatherapy:
      return timeline.envelope(.announce, 48, 78, 88, 128)
        + 0.78 * timeline.envelope(.announce, 121, 147, 156, 204)
    default: return 0
    }
  }

  func poseRooting(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard casting else { return true }
    let t = timeline
    let open = rootingForce
    switch move {
    case .growth:
      // Each shoot takes a little more space. Keep the first gain through
      // the second crouch, then ease out of the enlarged silhouette.
      let tuck = t.envelope(.announce, 5, 32, 35, 51)
      let catchUp = t.envelope(.announce, 65, 82, 86, 102)
      let stem = t.envelope(.announce, 36, 55, 151, 201)
      let crown = t.envelope(.announce, 87, 107, 130, 184)
      p.scale *= 1 + 0.073 * stem + 0.106 * crown
      p.action.x = 0.195 * tuck + 0.104 * catchUp - 0.062 * open
      p.tilt = 0.145 * tuck + 0.086 * catchUp - 0.118 * open
      p.yaw += 0.13 * stem - 0.23 * crown
      p.action.y = open
    case .ingrain:
      // Pull up short, drive down, then twist against the fixed feet.
      let wind = t.envelope(.announce, 4, 29, 32, 44)
      let plant = t.envelope(.announce, 34, 46, 48, 66)
      let bind = t.envelope(.announce, 52, 81, 87, 117)
      let set = t.envelope(.announce, 89, 111, 119, 146)
      p.action.x = 0.157 * open + 0.138 * plant - 0.051 * wind + 0.062 * set
      p.tilt = -0.102 * wind + 0.145 * plant + 0.052 * bind - 0.043 * set
      p.yaw += 0.218 * wind - 0.18 * bind + 0.078 * set
      p.flash = 0.105 * t.envelope(.announce, 126, 143, 147, 169)
    case .synthesis:
      // Follow the light up. The last ray folds into the chest before
      // the weight comes back onto the toes.
      let dip = t.envelope(.announce, 6, 35, 38, 65)
      let float = t.envelope(.announce, 45, 109, 123, 176)
      let fold = t.envelope(.announce, 122, 146, 149, 167)
      let land = t.envelope(.announce, 168, 180, 182, 207)
      let breathe = t.envelope(.announce, 193, 210, 213, 240)
      p.position += forward * (0.059 * dip - 0.071 * float + 0.036 * land)
      p.lift += 0.176 * float
      p.tilt = 0.105 * dip - 0.206 * open + 0.188 * fold + 0.084 * land - 0.045 * breathe
      p.action.x = 0.138 * dip - 0.045 * float + 0.122 * fold + 0.166 * land
      p.action.y = open
      p.flash = 0.085 * float + 0.174 * fold + 0.076 * breathe
    case .aromatherapy:
      // Two passes across the party, breathing in at the change of foot.
      let inhale = t.envelope(.announce, 6, 43, 47, 74)
      let turn = t.envelope(.announce, 48, 93, 106, 148)
      let back = t.envelope(.announce, 114, 166, 175, 229)
      let gather = t.envelope(.announce, 94, 115, 118, 141)
      let bow = t.envelope(.announce, 178, 203, 208, 249)
      let sway = turn - 0.84 * back
      p.position += V2(-forward.y, forward.x) * (0.085 * sway)
      p.yaw += 0.21 * inhale - 0.39 * sway - 0.06 * bow
      p.tilt = 0.13 * inhale - 0.116 * open + 0.075 * gather + 0.103 * bow
      p.action.x = 0.126 * inhale + 0.088 * gather + 0.069 * bow
      p.action.y = open
      p.action.z = 0.076 * sway
    default: return false
    }
    p.lift += (0.31 * abs(sin(p.tilt)) + 0.46 * abs(sin(p.action.z))) * p.scale
    return true
  }
}

extension BattleInk {
  mutating func rooting(_ b: BattleBeat, _ root: V, _ axis: V, _ right: V, _ vertical: V) {
    let up = V(0, 1, 0)
    let across = V(-axis.z, 0, axis.x)
    let t = b.timeline
    let floor = V(root.x, 0.026, root.z)
    switch b.move {
    case .growth:
      for i in 0...1 {
        let start: Float = i == 0 ? 34 : 84
        let ink = t.envelope(.announce, start, start + 13, start + 53, start + 91)
        guard ink > 0 else { continue }
        // The growing tip hooks inward, then straightens under the weight of the leaves.
        let side = right * (i == 0 ? -b.side : b.side)
        let rise = smooth(t.age, start, start + 29)
        let spread = smooth(t.age, start + 15, start + 40)
        let settle = smooth(t.age, start + 37, start + 61)
        let foot = floor + side * 0.27
        let height: Float = i == 0 ? 0.65 : 0.87
        var tip = foot
        var width = side * (0.029 * ink)
        var tint = C(0.16, 0.49, 0.08, ink)
        for j in 1...9 {
          let u = Float(j) / 9
          let hook = u * u * u * (0.22 - 0.29 * spread + 0.04 * settle)
          let reach = 0.37 * sin(1.72 * u) - hook
          let y = height * u - 0.045 * settle * u * u
          let next = foot + (side * reach + up * y) * rise
          let w = side * ((0.029 - 0.016 * u) * ink)
          let light = max(0, 1 - abs(u - rise * 1.26) * 4)
          let color = C(0.24, 0.71, 0.1, ink) + C(0.52, 0.27, 0.17, 0) * light
          quad(tip - width, tip + width, next + w, next - w, tint, color)
          tip = next
          width = w
          tint = color
        }
        for sign: Float in [-1, 1] {
          let delay: Float = sign > 0 ? 0 : 7
          let open = smooth(t.age, start + 13 + delay, start + 37 + delay)
          let angle = (sign > 0 ? Float(1.3) : 0.81) * open + 0.15 * settle
          let length = (sign > 0 ? Float(0.32) : 0.25) * rise
          let blade = up * cos(angle) + side * (sign * sin(angle))
          let edge = side * cos(angle) - up * (sign * sin(angle))
          leaflet(tip, blade * length, edge * (0.094 * open), ink)
        }
      }
    case .ingrain:
      // The tips duck under the turf in succession. A single vein of
      // light travels back along the exposed knuckles to the plant.
      let hold = t.envelope(.announce, 40, 55, 148, 192)
      guard hold > 0 else { return }
      for i in 0..<4 {
        let start = 41 + Float(i) * 11
        let run = smooth(t.age, start, start + 34)
        guard run > 0 else { continue }
        let dir = across * (i < 2 ? Float(0.84) : -0.84) + axis * (i % 2 == 0 ? 0.54 : -0.54)
        let normal = cross(up, dir)
        var last = floor + dir * 0.15 + up * 0.135
        var width = normal * (0.055 * hold)
        var lastRidge = last + up * (0.032 * hold)
        // Keep laid bark still while the growing end seeks the soil.
        var lastBark = C(0.46, 0.24, 0.09, hold)
        let shade = C(0.62, 0.66, 0.51, 1)
        for j in 1...10 {
          let u = min(Float(j) / 10, run)
          let bend = sin(9 * u) * 0.063
          let height = 0.135 * (1 - smooth(u, 0, 0.28)) + 0.083 * sin(.pi * u)
          let next =
            floor + dir * (0.15 + 0.72 * u) + normal * bend + up
            * (height - 0.04 * smooth(u, 0.8, 1))
          let w = normal * ((0.055 - 0.042 * u) * hold)
          let arrival = 140 + Float(i) * 2 - 35 * u
          let pulse = t.envelope(.announce, arrival - 12, arrival, arrival + 2, arrival + 16)
          let bark = C(0.46, 0.24, 0.09, hold) + C(0.37, 0.62, 0.13, 0) * pulse
          let ridge = next + up * (0.032 * hold * (1 - u))
          quad(last - width, lastRidge, ridge, next - w, lastBark, bark)
          quad(lastRidge, last + width, next + w, ridge, lastBark * shade, bark * shade)
          // A finer root peels away from the knuckle and bites in after the main root.
          if j == 5 && u >= 0.5 {
            let fork = smooth(t.age, start + 19, start + 41)
            let out = normal * (i % 2 == 0 ? Float(1) : -1)
            let joint = next + (dir * 0.14 + out * 0.16 - up * 0.031) * fork
            let toe = joint + (dir * 0.05 + out * 0.15 - up * 0.105) * fork
            let edge = (dir - out) * (0.021 * hold * fork)
            let amber = C(0.69, 0.4, 0.14, hold) + C(0.25, 0.48, 0.17, 0) * pulse
            quad(next - edge, next + edge, joint + edge * 0.6, joint - edge * 0.6, bark, amber)
            quad(joint - edge * 0.6, joint + edge * 0.6, toe, toe, amber, bark)
          }
          if u >= run { break }
          lastBark = bark
          lastRidge = ridge
          last = next
          width = w
        }
      }
      let press = t.envelope(.announce, 41, 49, 55, 84)
      bend(axis, C(floor + axis * (0.62 * smooth(t.age, 41, 84)), 0.33 * press))
    case .synthesis:
      let heart = root + up * 0.59 + cross(right, vertical) * 0.49
      // Open a cup under the sun. The outer rays land on the blades and
      // travel down their veins as the caster folds forward.
      let heal = t.envelope(.announce, 62, 102, 178, 220)
      guard t.age >= 40 && t.age < 220 else { return }
      for i in -1...1 {
        let sign = Float(i)
        let end = 131 + sign * 12
        let open = t.envelope(.announce, 69 + sign * 6, 102 + sign * 6, 151, 207)
        let angle = open * 1.22 + 0.14
        let blade = vertical * cos(angle) + right * (sign * sin(angle))
        let edge = right * cos(angle) - vertical * (sign * sin(angle))
        let leaf = blade * (0.36 * heal)
        if i != 0 {
          leaflet(heart, leaf, edge * (0.107 * heal), heal)
        }
        let sun = t.envelope(.announce, end - 79, end - 49, end - 4, end + 12)
        guard sun > 0 else { continue }
        let catchPoint = i == 0 ? heart : heart + leaf
        let source = heart + vertical * (0.92 - 0.12 * abs(sign)) + right * (sign * 0.59 - 0.24)
        func sunlight(_ age: Float) -> V {
          let fall = smooth(age, end - 67, end - 16)
          let draw = smooth(age, end - 16, end + 2)
          let bow = right * (0.09 * sin(.pi * fall))
          return source + (catchPoint - source) * fall + bow + (heart - catchPoint) * draw
        }
        var path = [V]()
        var widths = [V]()
        for j in 0...8 {
          let u = Float(j) / 8
          path.append(sunlight(t.age + 12 - 29 * (1 - u)))
          let turn = smooth(t.age + 29 * u, end - 6, end + 8)
          let plane = right * (1 - 0.78 * abs(sign) * turn) - vertical * (sign * turn)
          widths.append(plane * ((0.012 + 0.062 * sin(.pi * u)) * sun))
        }
        strip(path, widths, C(1, 0.78, 0.24, sun), 2)
      }
    case .aromatherapy:
      for i in 0...1 {
        let start: Float = i == 0 ? 52 : 122
        let scent = t.envelope(.announce, start, start + 22, start + 73, start + 119)
        guard scent > 0 else { continue }
        let side = right * (i == 0 ? b.side : -b.side)
        let head = smooth(t.age, start, start + 103)
        let tail = smooth(t.age, start + 33, start + 125)
        let origin = root + up * 0.51 + cross(right, vertical) * 0.38
        // The second breath passes beneath the first. Keep the silk broad
        // through the upright part of the curl, narrowing into the calyx.
        var path = [V]()
        var widths = [V]()
        for j in 0...12 {
          let fraction = Float(j) / 12
          let u = tail + (head - tail) * fraction
          let curl = 2 * Float.pi * u
          let drift = side * (0.19 + 0.99 * u + 0.098 * sin(curl))
          let crest: Float = i == 0 ? 0.24 : 0.14
          let rise = vertical * (0.39 * u + crest * (1 - cos(curl)))
          path.append(origin + drift + rise - axis * (0.18 * u))
          let dx = 0.99 + 0.616 * cos(curl)
          let dy = 0.39 + 2 * Float.pi * crest * sin(curl)
          let normal = normalize(vertical * dx - side * dy)
          widths.append(normal * (0.047 * sin(.pi * fraction)))
        }
        strip(path, widths, C(0.98, 0.57, 0.76, 0.74 * scent), 1)
        let center = path[12]
        let bloom = smooth(t.age, start + 12, start + 40)
        let sepals = (side * -0.13 - vertical * 0.09) * scent
        leaflet(center, sepals, vertical * (0.045 * scent), scent)
        for j in 0..<5 {
          let delay = Float(j) * 2
          let unfurl = smooth(t.age, start + 10 + delay, start + 35 + delay)
          let angle = Float.pi * 0.5 + Float(j - 2) * 1.257 * (0.1 + 0.9 * unfurl) + head * 1.35
          let radial = side * cos(angle) + vertical * sin(angle)
          let tangent = vertical * cos(angle) - side * sin(angle)
          let direction = radial * ((0.094 + 0.048 * unfurl) * scent)
          let width = tangent * ((0.018 + 0.034 * unfurl) * scent)
          let middle = center + direction * 0.61
          let pink = C(1, 0.48, 0.69, scent)
          let rim = C(1, 0.9, 0.84, scent)
          quad(center, center, middle + width, middle - width, pink, rim)
          let end = center + direction
          quad(middle - width, middle + width, end + width * 0.41, end - width * 0.41, rim, pink)
        }
        let pollen = right * (0.038 * bloom * scent)
        let crown = vertical * (0.038 * bloom * scent)
        quad(
          center - pollen, center - crown, center + pollen, center + crown,
          C(1, 0.53, 0.08, scent), C(1, 0.94, 0.36, scent))
      }
    default: break
    }
  }

  private mutating func leaflet(_ base: V, _ blade: V, _ width: V, _ alpha: Float) {
    let mid = base + blade * 0.46
    let rib = mid + width * 0.28
    let end = base + blade
    let green = C(0.13, 0.59, 0.27, alpha)
    let tip = C(0.88, 1, 0.37, alpha)
    let a = Vertex(position: base, color: green)
    let b = Vertex(position: rib, color: tip)
    let c = Vertex(position: end, color: tip)
    let lo = Vertex(position: mid - width, color: green)
    let hi = Vertex(position: mid + width, color: C(0.54, 0.89, 0.18, alpha))
    vertices.append(contentsOf: [a, lo, b, lo, c, b, a, b, hi, b, c, hi])
  }
}
