import simd

extension BattleBeat {
  // The chest, head, turf and visible wave all follow the same three
  // contacts. A self-inflicted HP change isn't a blow on the other side.
  var drumPress: Float {
    timeline.envelope(.announce, 33, 47, 49, 68)
      + timeline.envelope(.announce, 71, 84, 87, 105)
      + timeline.envelope(.announce, 112, 127, 132, 159)
  }

  var attentionForce: Float {
    switch move {
    case .bellyDrum: return drumPress
    case .followMe: return timeline.envelope(.announce, 33, 63, 130, 179)
    case .helpingHand:
      return timeline.envelope(.announce, 41, 59, 65, 84)
        + timeline.envelope(.announce, 86, 109, 116, 145)
    case .tailGlow: return timeline.envelope(.announce, 37, 114, 143, 202)
    default: return 0
    }
  }

  func poseAttention(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let push = attentionForce
    switch move {
    case .bellyDrum:
      let draw = t.envelope(.announce, 7, 27, 33, 45)
      let breath = t.envelope(.announce, 51, 70, 71, 83)
      let big = t.envelope(.announce, 87, 109, 113, 126)
      let recover = t.envelope(.announce, 131, 152, 162, 191)
      let pull = draw + breath + 1.33 * big
      p.tilt = -0.186 * pull + 0.21 * push - 0.123 * recover
      p.position -= forward * (0.044 * pull + 0.093 * push)
      p.action.x = 0.24 * push - 0.077 * pull
      p.yaw += 0.25 * draw - 0.29 * breath + 0.12 * big
      p.flash = 0.089 * push
    case .followMe:
      let wind = t.envelope(.announce, 3, 21, 24, 42)
      let left = t.envelope(.announce, 23, 53, 57, 88)
      let back = t.envelope(.announce, 63, 96, 101, 131)
      let perk = t.envelope(.announce, 105, 134, 141, 179)
      let sway = left - back + 0.39 * perk
      p.tilt = 0.16 * wind - 0.14 * push + 0.113 * back
      p.action.z = 0.16 * sway
      p.action.x = 0.24 * wind - 0.054 * perk
      p.yaw += 0.39 * sway
      p.position += V2(-forward.y, forward.x) * (0.12 * sway)
      p.lift += MoveSculpt.arc(age, 33, 71) * 0.19
    case .helpingHand:
      let spring = MoveSculpt.arc(age, 48, 80) + 1.37 * MoveSculpt.arc(age, 93, 134)
      let catchUp =
        t.envelope(.announce, 71, 81, 84, 99) + t.envelope(.announce, 123, 136, 141, 172)
      let lean = t.envelope(.announce, 21, 41, 52, 76) - t.envelope(.announce, 71, 91, 107, 138)
      p.lift += 0.19 * spring
      p.action.x = 0.24 * catchUp - 0.059 * push
      p.tilt = -0.13 * spring + 0.19 * catchUp
      p.yaw += 0.32 * lean
      p.action.z = 0.076 * lean
    case .tailGlow:
      let tuck = t.envelope(.announce, 6, 29, 36, 62)
      let swish = t.envelope(.announce, 38, 79, 95, 140)
      let display = t.envelope(.announce, 99, 132, 149, 209)
      p.yaw += -0.29 * tuck + 0.69 * swish - 0.17 * display
      p.action.x = 0.15 * tuck + 0.049 * swish - 0.071 * display
      p.action.z = 0.11 * swish - 0.076 * display
      p.tilt = -0.12 * tuck + 0.16 * push
      p.flash = 0.18 * display
    default: return
    }
    p.action.y = push
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawAttention(
    _ b: BattleBeat, _ root: V, _ tail: V, _ axis: V, _ view: V, _ fit: V2
  ) {
    let up = V(0, 1, 0)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let t = b.age
    switch b.move {
    case .followMe:
      let show = b.timeline.envelope(.announce, 19, 46, 137, 183)
      guard show > 0 else { return }
      let swing = -0.73 * sin(0.079 * (t - 21)) * show
      let pivot = root + up * (1.19 * fit.y + 0.11) + view * 0.24
      let finger = y * cos(swing) + x * sin(swing)
      let broad = cross(finger, view)
      let palm = pivot + finger * 0.16
      beckon(palm, finger, broad, view, show, pointing: true)
      let tip = palm + finger * (0.41 * show)
      sealGleam(tip, view, 0.091 * show)
      for sign: Float in [-1, 1] {
        let offset = x * (sign * (0.37 + 0.13 * abs(swing)))
        let glint = pivot + offset + y * 0.11
        let w = x * (0.029 * show)
        strip(
          [glint - y * 0.05, glint + offset * 0.28, glint + offset * 0.39 + y * 0.22],
          [.zero, w, .zero], C(1, 0.73, 0.13, show), 1)
      }
    case .helpingHand:
      let show = b.timeline.envelope(.announce, 19, 39, 122, 161)
      guard show > 0 else { return }
      let mid = root + up * (fit.y * 1.14 + 0.18) + view * 0.29
      let clap = b.attentionForce
      for sign: Float in [-1, 1] {
        let broad = x * sign
        let reach = mid + broad * (0.194 + 0.31 * (1 - clap))
        let palm = normalize(y + broad * (0.54 - 0.61 * clap))
        beckon(reach, palm, normalize(cross(palm, view)) * sign, view, show, pointing: false)
      }
      for start: Float in [58, 109] {
        let u = (t - start) / 33
        guard u > 0, u < 1 else { continue }
        for i in 0..<11 {
          let a = Float(i) * 2.39996
          let ray = x * cos(a) + y * sin(a)
          let tip = mid + ray * (u * 0.69 + 0.13) - up * (0.17 * u * u)
          let w = cross(view, ray) * (0.036 * (1 - u))
          let ink = i.isMultiple(of: 2) ? C(1, 0.78, 0.13, 1 - u) : C(1, 0.26, 0.14, 1 - u)
          strip([tip - ray * 0.23, tip, tip + ray * 0.091], [.zero, w, .zero], ink, 1)
        }
        sealGleam(mid, view, 0.26 * (1 - u))
      }
    case .bellyDrum:
      let here = root + up * (0.58 * fit.y) + view * (0.61 * fit.x)
      let foot = V(root.x, 0.039, root.z)
      for (start, weight): (Float, Float) in [(47, 0.66), (84, 0.81), (127, 1)] {
        let u = (t - start) / 39
        guard u >= 0, u < 1 else { continue }
        let strength = weight * (1 - u)
        let swell = 1 - (1 - u) * (1 - u)
        let forward = here + view * (0.16 * swell)
        for i in 0..<3 {
          var rim = [V]()
          var w = [V]()
          for j in 0...17 {
            let f = Float(j) / 17
            let a = Float(i) * 2.094395 + 1.92 * f + t * 0.053
            let radial = x * cos(a) + y * sin(a)
            rim.append(forward + radial * (0.14 + 0.73 * swell * weight))
            w.append(radial * (0.094 * strength * sin(.pi * f)))
          }
          strip(rim, w, C(1, 0.26 + 0.49 * u, 0.078, strength), 2)
        }
        sealGleam(forward, view, 0.26 * strength * strength)
        bend(axis, C(foot + axis * (0.89 * swell), 0.72 * strength))
      }
    case .tailGlow:
      // Each firefly spirals into the same moving patch of skin. Their
      // individual flicker gives way to one long, steady lantern.
      let glow = b.timeline.envelope(.announce, 43, 116, 148, 208)
      let source = tail + view * 0.047
      for i in 0..<11 {
        let n = Float(i)
        let u = (t - 16 - 5 * n) / 76
        guard u > 0, u < 1 else { continue }
        var flight = [V]()
        var w = [V]()
        for j in 0...8 {
          let f = Float(j) / 8
          let p = max(0, u - 0.13 * (1 - f))
          let a = n * 2.4 + p * 4.1
          let ray = x * cos(a) + y * sin(a)
          let r = (0.78 + 0.16 * cos(n)) * (1 - p)
          let point = source + ray * r + view * (sin(n + p * 8.2) * r * 0.46)
          flight.append(V(point.x, max(0.08, point.y), point.z))
          w.append(ray * (0.021 * f))
        }
        let pulse = (0.68 + 0.32 * sin(n + 19 * u)) * MoveSculpt.arc(u, 0, 1)
        strip(flight, w, C(0.55, 1, 0.21, pulse), 1)
        arcLight(flight[8], view, 0.119, C(0.67, 1, 0.21, pulse))
        sealGleam(flight[8], view, 0.056 * pulse)
      }
      arcLight(source, view, 0.76, C(0.45, 1, 0.081, 0.76 * glow))
      arcLight(source, view, 0.29, C(1, 0.91, 0.19, glow))
      sealGleam(source, view, 0.24 * glow)
    default: return
    }
  }

  // A cuff, palm and four separate fingers. Fold three into the palm for
  // a single pointing hand and leave them open for each cheering clap.
  private mutating func beckon(
    _ hub: V, _ up: V, _ along: V, _ view: V, _ amount: Float, pointing: Bool
  ) {
    var prop = MoveSculpt(view)
    let x = along * amount
    let y = up * amount
    let z = view * amount
    let silk = MoveSculpt.Skin(V(0.51, 0.27, 0.13), V(1, 0.93, 0.68), V(1, 1, 0.81), 0.22, amount)
    let cuff = MoveSculpt.Skin(
      V(0.37, 0.019, 0.03), V(1, 0.24, 0.081), V(1, 0.77, 0.24), 0.35, amount)
    prop.ball(hub, x * 0.151, y * 0.14, z * 0.074, silk)
    prop.loft([hub - y * 0.19, hub - y * 0.111], along, 10, cuff) { u in
      V2(0.131 + 0.014 * u, 0.091) * amount
    }
    let thumb = hub - x * 0.133 + z * 0.036
    prop.ball(thumb, x * 0.069 - y * 0.046, y * 0.11 + x * 0.051, z * 0.063, silk, 9, 6)
    for j in 0..<4 {
      let f = Float(j)
      let folded = pointing && j > 0
      let reach: Float = folded ? 0.067 : (pointing ? 0.19 : 0.139 - 0.017 * abs(f - 1))
      let finger = hub + x * ((f - 1.5) * 0.074)
      let center = finger + y * (folded ? 0.091 : reach + 0.041) + z * (folded ? 0.061 : 0)
      let tall = y * reach + x * ((f - 1.5) * (folded ? 0.005 : 0.019))
      prop.ball(center, x * 0.046, tall, z * 0.054, silk, 8, 6)
    }
    prop.paint(&self)
  }
}
