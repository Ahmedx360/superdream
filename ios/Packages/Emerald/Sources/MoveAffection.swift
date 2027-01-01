import simd

// Return opens like a flower; Frustration tightens a thorny knot until
// it snaps. The feints reach to one side and swipe back. Only the actual
// cartridge result page can say whether an item changed hands.
private struct Affection {
  let move: BattleBeat.Move
  let t, h, sign, clock, set, wind, step, stroke, hold, back: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    sign = beat.side
    clock = beat.running
    let age = beat.missed ? 200 * smooth(beat.age, 0, 89) : min(200, beat.performanceAge)
    t = age
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    h = edge - move.contactLead
    let rush = smooth(edge, 0, move.contactLead)
    stroke = rush
    set = smooth(age, 8, 54) * (1 - smooth(age, 75, 133)) * (1 - rush)
    wind = smooth(age, 46, 157) * (1 - rush)
    let moveIn = smooth(age, move == .thief ? 114 : 91, 184)
    step = moveIn + (1 - moveIn) * rush
    hold = rush * (1 - smooth(h, 3, 12))
    back = smooth(h, move == .thief ? 4 : 8, 26)
  }

  var user: Pose {
    let leap = sin(.pi * step)
    let hop = 4 * back * (1 - back)
    let snap = sin(.pi * smooth(h, 0, 11))
    let plant = sin(.pi * smooth(h, 20, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .thief:
      p.position = V2(
        sign * (-0.53 * leap + 0.14 * hold + 0.36 * hop),
        (1.29 * step + 0.29 * hold - 0.16 * set) * (1 - back))
      p.yaw = sign * (0.49 * leap - 0.43 * hold - 0.79 * snap + 0.23 * hop)
      p.tilt = 0.24 * set + 0.29 * wind + 0.21 * hold - 0.31 * hop
      p.lift = 0.14 * leap + 0.27 * hop
      p.action.z = sign * (-0.29 * leap + 0.19 * hold)
    case .covet:
      let nod = sin(t * 0.14) * set
      p.position = V2(sign * (0.26 * leap - 0.14 * hold), (1.23 * step + 0.33 * hold) * (1 - back))
      p.tilt = 0.09 * nod - 0.16 * wind + 0.27 * hold - 0.21 * hop
      p.yaw = sign * (0.33 * wind - 0.57 * hold + 0.21 * hop)
      p.lift = 0.13 * abs(nod) + 0.24 * leap + 0.21 * hop
      p.action.z = sign * (0.19 * nod - 0.13 * hold)
    case .frustration:
      let shake = sin(clock * 0.83) * wind
      p.position = V2(
        sign * (0.061 * shake - 0.14 * hold), (1.13 * step + 0.46 * hold - 0.21 * set) * (1 - back))
      p.tilt = 0.27 * set - 0.14 * wind + 0.37 * hold + 0.19 * snap
      p.yaw = sign * (-0.43 * wind + 0.49 * hold + 0.14 * shake)
      p.lift = 0.24 * leap + 0.16 * hold + 0.17 * hop
      p.action.z = sign * (0.13 * shake - 0.23 * hold)
    default:
      p.position = V2(
        sign * (0.17 * leap - 0.11 * hold), (1.16 * step + 0.41 * hold - 0.17 * set) * (1 - back))
      p.tilt = 0.23 * set - 0.21 * wind + 0.31 * hold - 0.21 * snap
      p.yaw = sign * (0.37 * wind - 0.53 * hold)
      p.lift = 0.41 * leap + 0.13 * hold + 0.26 * hop
      p.action.y = 0.19 * leap + 0.17 * hop
      p.action.z = sign * (0.16 * leap - 0.16 * hold)
    }
    p.action.x = 0.19 * set + 0.16 * plant
    return p
  }

  var victim: Pose {
    let hit = smooth(h, 0, 4) * (1 - smooth(h, 5, 13))
    let slide = smooth(h, 0, 11) - smooth(h, 17, 30)
    let flight = sin(.pi * smooth(h, 0, 16))
    let landing = sin(.pi * smooth(h, 14, 25))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .thief:
      p.position = V2(-0.29 * sign * slide, -0.14 * slide)
      p.yaw = sign * (0.67 * hit - 0.19 * landing)
      p.lift = 0.19 * landing
      p.tilt = 0.21 * flight - 0.19 * landing
      p.action.z = sign * 0.31 * hit
    case .covet:
      p.position = V2(0.17 * sign * flight, -0.21 * slide)
      p.tilt = -0.31 * hit + 0.13 * landing
      p.lift = 0.21 * flight
      p.yaw = -sign * 0.29 * hit
    case .frustration:
      p.position = V2(-0.21 * sign * flight, -0.56 * slide)
      p.tilt = -0.43 * hit + 0.21 * landing
      p.yaw = -sign * 0.39 * flight
      p.lift = 0.19 * flight + 0.11 * landing
    default:
      p.position.y = -0.51 * slide
      p.tilt = -0.31 * hit + 0.19 * landing
      p.yaw = sign * 0.21 * flight
      p.lift = 0.37 * flight + 0.16 * landing
    }
    p.action.x = 0.19 * hit + 0.16 * landing
    if h >= 0 { p.flash = 0.31 * (1 - smooth(h, 0, 9)) }
    return p
  }
}

extension BattleBeat {
  func poseAffection(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Affection(self)
    applyStrike(&p, casting ? k.user : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func affection(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Affection(beat)
    let h = k.h
    guard h < 30, k.t > 6 || h >= 0 else { return }
    let shy = k.move == .covet
    let steal = k.move == .thief
    let dark = k.move == .frustration
    let d = k.victim
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let side = across * k.sign
    let hit = target + axis * (d.position.y - 0.39) + across * d.position.x - up * d.lift
    let heart = root + up * 0.71 + axis * 0.49
    let mark = heart + (hit - heart) * k.stroke
    let load = smooth(k.t, 6, 99)
    let live = load * (1 - smooth(h, 1, 10))
    let dusk = C(0.43, 0.23, 1, 1)
    let red = C(1, 0.11, 0.029, 1)
    let peach = C(1, 0.41, 0.23, 1)
    let pink = C(1, 0.19, 0.51, 1)
    let tint = steal ? dusk : dark ? red : shy ? pink : peach
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, 0.53 * live), C(mark, k.step * live))
      if dark {
        // Serrated hoops lock at the centre. The radius shrinks and
        // winding speed increases into the last step.
        for i in 0..<3 {
          let z = Float(i)
          let spin = k.clock * 0.061 + z * 2.094 + k.step * 1.73
          let out = side * cos(spin) + axis * sin(spin)
          let slope = normalize(up + axis * (0.34 * sin(spin)))
          var path = [V]()
          var span = [V]()
          for j in 0...22 {
            let f = Float(j) / 22
            let a = f * 5.81 + k.clock * 0.13
            let n = out * cos(a) + slope * sin(a)
            let radius = 0.73 - k.step * 0.26 - k.stroke * 0.16
            let thorn: Float = j.isMultiple(of: 3) ? 0.19 : 0
            path.append(mark + n * ((radius + thorn) * live))
            span.append(n * (0.14 + 0.31 * thorn) * sin(.pi * f))
            if thorn > 0 {
              let along = cross(out, slope) * (0.071 * live)
              let side = cross(along, n)
              let base = mark + n * ((radius - 0.057) * live)
              let end = mark + n * ((radius + 0.13) * live)
              knuckleFaces(
                [
                  Bevel(base, along, side, V(0.21, 0.019, 0.13)),
                  Bevel(end, along * 0.84, side, V(0.93, 0.063, 0.024)),
                  Bevel(end + n * 0.13, along * 0.04, side * 0.07, V(1, 0.71, 0.23)),
                ], view, live)
            }
          }
          strip(path, span, C(0.39, 0.043, 0.19, live), 1)
          strip(path, span.map { $0 * 0.29 }, C(1, 0.24, 0.047, live), 2)
        }
        arcLight(mark, view, 0.51, C(1, 0.23, 0.029, live))
      } else if steal {
        // Bend the three streaks around the outside shoulder.
        let end = root + up * 0.56 + side * 0.33
        let turn = smooth(k.t, 67, 169)
        for i in 0..<3 {
          let n = Float(i) - 1
          var path = [V]()
          var width = [V]()
          for j in 0...15 {
            let f = Float(j) / 15
            let u = 1 - f
            let arc = side * (0.51 * sin(.pi * u) - 0.49 * u)
            let rise = up * (n * (0.13 + 0.11 * u) + 0.21 * sin(.pi * f))
            let p = end - axis * ((0.69 + 0.53 * turn) * u) + rise + arc
            path.append(p)
            width.append((up - side * 0.33) * (0.173 * sin(.pi * f)))
          }
          strip(path, width, C(0.14, 0.053, 0.41, live), 1)
          strip(path, width.map { $0 * 0.29 }, C(0.61, 0.34, 1, live), 2)
        }
        arcLight(end, view, 0.39, C(0.49, 0.29, 1, live))
      } else {
        let pulse = 0.5 - 0.5 * cos(k.clock * 0.19)
        let theta = sin(k.clock * 0.11) * 0.33
        let tilt = normalize(view + axis * theta)
        let p = mark + up * ((shy ? 0.29 : 0.13) * k.wind)
        let scale = (shy ? 0.31 : 0.43) * live * (1 + 0.16 * pulse)
        charm(p, tilt, view, scale, live)
        if !shy {
          let right = normalize(cross(tilt, up))
          let top = cross(right, tilt)
          for i in 0..<6 {
            let phase = Float(i) * 1.047 + k.clock * 0.054
            let n = right * cos(phase) + top * sin(phase)
            let leaf = p + n * scale * 1.61
            let tangent = right * sin(phase) - top * cos(phase)
            petal(leaf, n, tangent, view, 0.18 * live, live, i)
          }
        }
      }
    }
    guard h >= 0 else { return }
    let dir =
      steal || shy
      ? normalize(axis + side * (steal ? 0.81 : -0.47))
      : normalize(axis + up * (dark ? 0.06 : 0.29))
    let force: Float = steal || shy ? 0.71 : 1.11
    let push = smooth(h, 0, 16)
    let heat = 1 - smooth(h, 6, 25)
    let front = hit + dir * (1.23 * push)
    let edge = across * (0.94 * push)
    bend(dir, C(front, heat * force), C(front - edge, 0.71 * heat), C(front + edge, 0.71 * heat))
    illuminate(Impact(source: C(hit, h + 1), impulse: C(dir, force), tint: tint))
    arcLight(hit, view, force, C(tint.x, tint.y, tint.z, 1.23 * (1 - smooth(h, 0, 7))))
    if shy || steal {
      let swipe = smooth(h, 0, 7)
      let out = 1 - smooth(h, 4, 14)
      let normal = normalize(side + up * (steal ? 0.43 : -0.31))
      for i in 0..<2 {
        let n = Float(i) * 0.16
        let start = hit - normal * 0.53 + up * n
        let end = start + normal * (1.39 * swipe) - axis * 0.31
        let arc = (start + end) * 0.5 + axis * 0.23
        strip([start, arc, end], [.zero, up * 0.13, .zero], C(tint.x, tint.y, tint.z, out), 1)
        arcLight(end, view, 0.27, C(1, 0.89, 0.63, out))
      }
      burst(hit, dir, view, h * 1.61, 0.71)
    } else {
      for i in 0..<17 {
        let n = Float(i)
        let t = h - 0.27 * n
        if t < 0 { continue }
        let a = 2.39996 * n + 0.053 * t
        let radial = axis * cos(a) + side * sin(a)
        let speed = 0.031 + 0.057 * abs(cos(n * 1.69))
        let rise = (0.087 + 0.061 * sin(n * 4.31)) * t
        let end = hit + radial * (0.29 + speed * t) + up * (rise - 0.0047 * t * t)
        if end.y < 0.041 { continue }
        let length = 0.13 + 0.059 * sin(a)
        let normal = normalize(radial + up * (0.67 * sin(t * 0.27)))
        let edge = cross(radial, up)
        if dark {
          let tip = end + normal * length
          let rear = end - normal * length
          let barb = end + edge * 0.069
          quad(
            rear, barb, tip, end - edge * 0.063, C(0.39, 0.044, 0.14, heat), C(1, 0.23, 0.021, heat)
          )
          strip(
            [rear - normal * 0.34, barb, tip], [.zero, edge * 0.061, .zero],
            C(1, 0.37, 0.039, heat), 2)
        } else {
          petal(end, normal, edge, view, length * heat, heat, i)
        }
      }
      burst(hit, dir, view, h * 1.29, 0.86)
    }
  }

  // Two rounded cheeks narrow into a single point. The volume lets the
  // highlight travel across the heart as it nods toward the opponent.
  private mutating func charm(_ p: V, _ normal: V, _ view: V, _ r: Float, _ live: Float) {
    guard r > 0.003 else { return }
    let side = normalize(cross(normal, V(0, 1, 0)))
    let up = cross(side, normal)
    for sign: Float in [-1, 1] {
      let x = side * (r * sign)
      let y = up * r
      let z = normal * r
      knuckleFaces(
        [
          Bevel(p - y, x * 0.019, z * 0.021, V(0.67, 0.019, 0.21)),
          Bevel(p + x * 0.29 - y * 0.51, x * 0.36, z * 0.31, V(0.91, 0.037, 0.16)),
          Bevel(p + x * 0.41, x * 0.57, z * 0.49, V(1, 0.081, 0.29)),
          Bevel(p + x * 0.47 + y * 0.34, x * 0.51, z * 0.46, V(1, 0.19, 0.39)),
          Bevel(p + x * 0.49 + y * 0.63, x * 0.43, z * 0.31, V(1, 0.37, 0.53)),
          Bevel(p + x * 0.47 + y * 0.81, x * 0.24, z * 0.21, V(1, 0.69, 0.71)),
          Bevel(p + x * 0.47 + y * 0.86, x * 0.029, z * 0.019, V(1, 0.89, 0.81)),
        ], view, live)
    }
    arcLight(
      p - side * (r * 0.43) + up * (r * 0.43) + normal * (r * 0.43), view, r * 0.53,
      C(1, 0.67, 0.69, live))
  }
  private mutating func petal(
    _ p: V, _ n: V, _ tangent: V, _ view: V, _ size: Float, _ live: Float, _ index: Int
  ) {
    let x = tangent * size
    let y = n * size
    let z = cross(x, n)
    let rose = index.isMultiple(of: 3) ? V(1, 0.23, 0.39) : V(1, 0.61, 0.31)
    let pearl = V(1, 0.97, 0.79)
    knuckleFaces(
      [
        Bevel(p - y, x * 0.081, z * 0.061, rose),
        Bevel(p - y * 0.19, x * 0.51, z * 0.14, rose),
        Bevel(p + y * 0.39 + z * 0.21, x * 0.63, z * 0.17, pearl),
        Bevel(p + y * 0.91 + z * 0.61, x * 0.14, z * 0.089, pearl),
      ], view, live)
  }
}
