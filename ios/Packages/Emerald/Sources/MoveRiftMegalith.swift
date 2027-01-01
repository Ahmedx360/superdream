import simd

// Age stops on the cartridge result. Keep the exact wind-up at that splice,
// including on a shortened swing, and let the hit clock finish the travel.
private struct RiftCue {
  let a, h: Float
  let falls: Bool

  init(_ beat: BattleBeat) {
    a = beat.performanceAge
    h = beat.missed ? -1 : beat.impact
    falls = beat.knockout && h >= 0
  }

  var hold: Float { (1 - smooth(a, 216, 262)) * (1 - smooth(h, 4, 33)) }
  var breakOpen: Float { smooth(h, 0, 6) }
  var drive: Float { smooth(h, 0, 4) }
  var raiseStone: Float { smooth(a, 48, 145) * (1 - smooth(a, 164, 197)) * hold }
  var castStone: Float { smooth(a, 166, 199) * hold }
  var stoneStep: Float { 0.23 * castStone - 0.08 * raiseStone - 0.09 * arc(4, 28) }
  var push: Float { 0.32 * smooth(h, 4, 13) * (1 - smooth(h, 17, 36)) }

  func arc(_ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (h - start) / (end - start)))
    return 4 * u * (1 - u)
  }
}

extension BattleBeat {
  func poseGreatRift(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let c = RiftCue(self)
    if casting {
      // Screw the planted foot into the floor, wrench the shoulders across
      // it, then pull the two banks apart with a second, slower effort.
      let wind = timeline.envelope(.announce, 6, 51, 60, 78) * c.hold
      let plant = timeline.envelope(.announce, 61, 78, 81, 109) * c.hold
      let twist = smooth(c.a, 56, 82) * c.hold
      let pry = smooth(c.a, 105, 198) * c.hold
      let give = c.arc(5, 24)
      p.position += forward * (0.19 * twist - 0.14 * wind - 0.24 * pry)
      p.lift += 0.084 * timeline.envelope(.announce, 48, 63, 65, 76) * c.hold
      p.yaw += 0.48 * wind - 0.38 * twist + 0.49 * pry
      p.action.x = 0.19 * wind + 0.32 * plant + 0.09 * twist + 0.12 * give
      p.action.z = -0.12 * wind + 0.13 * plant - 0.08 * pry
      p.tilt += 0.16 * twist + 0.11 * plant - 0.31 * pry + 0.21 * give
    } else {
      let listen = timeline.envelope(.announce, 82, 113, 136, 175) * c.hold
      let brace = smooth(c.a, 137, 195) * c.hold
      let slip = c.arc(1, 17)
      let land = timeline.envelope(.hit, 13, 18, 19, 32)
      p.yaw += 0.29 * listen - 0.17 * brace
      p.action.z = 0.09 * listen - 0.12 * brace + 0.36 * slip
      p.action.x = 0.19 * brace + 0.21 * land
      p.tilt += 0.11 * listen - 0.24 * slip + 0.15 * land
      p.lift += 0.25 * slip
      p.flash = 0.22 * c.arc(1, 10)
      if c.falls {
        // The near lip closes over the last of the silhouette.
        let drop = smooth(c.h, 10, 28)
        p.lift -= 0.46 * drop
        p.scale *= 1 - drop
      }
    }
    return true
  }

  func poseMegalith(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let c = RiftCue(self)
    if casting {
      let bow = timeline.envelope(.announce, 9, 43, 56, 111) * c.hold
      let raise = c.raiseStone
      let cast = c.castStone
      let recoil = c.arc(4, 28)
      p.position += forward * c.stoneStep
      p.tilt += 0.19 * bow - 0.22 * raise + 0.28 * cast - 0.13 * recoil
      p.action.x = 0.18 * bow + 0.17 * cast
      p.action.y = 0.57 * raise
      p.lift += 0.13 * raise
      p.yaw += -0.23 * raise + 0.17 * cast
    } else {
      let look = smooth(c.a, 63, 151) * c.hold
      let buckle = timeline.envelope(.hit, 4, 7, 9, 16)
      let catchStep = timeline.envelope(.hit, 15, 20, 21, 32)
      p.position -= forward * c.push
      p.action.x = 0.08 * look + 0.29 * buckle + 0.18 * catchStep
      p.tilt -= 0.14 * look + 0.24 * c.arc(4, 17) - 0.16 * catchStep
      p.lift += 0.15 * c.arc(7, 19)
      p.flash = 0.29 * buckle
      if c.falls {
        p.flash += smooth(c.h, 32, 59)
        p.lift += 0.39 * smooth(c.h, 34, 73)
        p.scale *= 1 - smooth(c.h, 48, 77)
      }
    }
    return true
  }
}

extension BattleInk {
  // Ink receives the tilted chest. Undo the defender's performance on a
  // unit stance so planted geometry doesn't follow the recoil or the fall.
  private func riftFoot(_ beat: BattleBeat, _ target: V, _ axis: V) -> V {
    var stance = Pose(position: .zero, yaw: atan2f(-axis.x, -axis.z))
    beat.apply(&stance, actor: -beat.side)
    let reach = 0.52 * stance.scale * sin(stance.tilt)
    let offset = V2(sin(stance.yaw), cos(stance.yaw)) * reach + stance.position
    return V(target.x - offset.x, 0.028, target.z - offset.y)
  }

  mutating func drawGreatRift(_ beat: BattleBeat, _ target: V, _ axis: V) {
    let c = RiftCue(beat)
    guard !beat.missed, c.h < 37, c.a > 74 || c.h > 0 else { return }
    let up = V(0, 1, 0)
    let line = normalize(axis * 0.69 + cross(axis, up) * 0.72)
    let across = cross(line, up)
    let mark = riftFoot(beat, target, axis)
    // Two fractures race in from opposite ends. Leave a bridge under the
    // feet until contact. Offset successive strata to suggest a sheer drop
    // without putting any of the dark throat below the depth-tested floor.
    let teeth: [Float] = [
      0, -0.09, 0.17, 0.03, -0.16, 0.11, -0.06, 0, 0.13,
      -0.14, 0.07, 0.18, -0.08, 0.12, 0,
    ]
    let seal = 1 - smooth(c.h, c.falls ? 26 : 16, 37)
    let stress = (1 - smooth(c.a, 217, 262)) * seal
    let open = c.breakOpen
    let black = V(0.009, 0.006, 0.019)
    var previous = [V]()
    var row = [V]()
    previous.reserveCapacity(10)
    row.reserveCapacity(10)
    for i in teeth.indices {
      let x = Float(i - 7)
      let d = abs(x)
      let start = 74 + (7 - d) * 13 + (x > 0 ? 21 : 0)
      let hair = smooth(c.a, start, start + 12) * smooth(d, 1, 2)
      let spread = smooth(c.a, start + 16, start + 73)
      let join = smooth(c.h, 0, 3 + d * 0.45)
      let alive = max(hair, join) * stress * min(1, 7 - d)
      let width = alive * (0.021 + 0.19 * spread + 0.49 * open) * (1 - d * 0.083)
      let center = mark + line * (x * 0.42) + across * teeth[i]
      row.removeAll(keepingCapacity: true)
      for sign: Float in [-1, 1] {
        let bank = across * sign
        let high = width * (0.39 + sign * 0.13 + teeth[i])
        let edge = center + bank * width + up * high
        let foot = center + bank * (width * 0.48)
        let seam = foot + (edge - foot) * 0.63
        row += [
          foot, seam, edge, edge + bank * (width * 0.085) + up * (0.021 * alive),
          center + bank * (width * 1.43),
        ]
      }
      if !previous.isEmpty && (width > 0 || previous[0] != previous[5]) {
        let pit = C(black, 1)
        quad(previous[0], row[0], row[5], previous[5], pit, pit)
        for j in [0, 5] {
          let light: Float = (i + j).isMultiple(of: 3) ? 0.71 : 1
          let cut = C(ground.clay * light, 1)
          let rim = C(ground.rim, 1)
          quad(previous[j], row[j], row[j + 1], previous[j + 1], pit, C(ground.shade, 1))
          quad(previous[j + 1], row[j + 1], row[j + 2], previous[j + 2], C(ground.shade, 1), cut)
          quad(previous[j + 2], row[j + 2], row[j + 3], previous[j + 3], cut, rim)
          quad(
            previous[j + 3], row[j + 3], row[j + 4], previous[j + 4], C(ground.top * light, 1), rim)
        }
      }
      swap(&previous, &row)
    }
    let front = 2.6 - 2.14 * smooth(c.a, 74, 164)
    let pressure = stress * max(open, smooth(c.a, 74, 94)) * (0.43 + 0.56 * open)
    bend(across, C(mark - line * front, pressure), C(mark + line * front, pressure))
    if c.h >= 0 && c.h < 16 {
      illuminate(
        Impact(
          source: C(mark, c.h + 1), impulse: C(up, 0.84 * c.arc(0, 16)), tint: C(ground.vein, 1)))
    }
  }

  mutating func drawMegalith(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let c = RiftCue(beat)
    guard !beat.missed, c.h < 35 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let mark = riftFoot(beat, target, axis)
    let gap = max(1.65, dot(mark - root, axis) + c.stoneStep)
    let release = smooth(c.a, 165, 202)
    let swing = release * release * (1 - c.drive) * 0.78 + c.drive
    let fade = (1 - smooth(c.a, 216, 262)) * (1 - smooth(c.h, 20, 35))
    let ring = smooth(c.a, 112, 165) * (1 - smooth(c.h, 4, 13))
    // The smaller stones stay vertical as counterweights. As the keystone
    // turns end-on and shoots forward they sink back into their sockets.
    let far = dot(side, view) > 0 ? -1 : 1
    for i in [far, 0, -far] {
      let k = Float(i)
      let main = i == 0
      let start: Float = main ? 69 : 48 + k * 12
      // A four-frame swing can reach the blink before the first stone
      // emerges. Bring just the striking stone through the floor then.
      let rise = max(smooth(c.a, start, start + 84), main ? c.drive : 0)
      let sink = main ? smooth(c.h, 7, 31) : max(smooth(c.a, 159 + k * 6, 207), smooth(c.h, 0, 14))
      let size = fade * (1 - sink)
      guard rise * size > 0.001 else { continue }
      let height: Float = main ? 0.76 : 0.52
      let kick = main ? c.arc(4, 23) : 0
      let angle: Float = main ? 1.46 * swing - 0.54 * kick : -0.12 * rise
      let long = up * cos(angle) + axis * sin(angle)
      let face = axis * cos(angle) - up * sin(angle)
      let arm = height * size * rise
      let loft = height * rise + (main ? 0.48 : 0.33) * smooth(rise, 0.47, 1)
      let y = loft * (main ? 1 - 0.51 * swing + 0.19 * kick : 1)
      let back = main ? gap * 0.59 : gap * 0.48
      let travel = main ? (back - arm - 0.32) * swing - 0.36 * kick : 0
      let base = mark + axis * (travel - back) + side * (0.67 * k)
      let center = base + up * (max(arm * cos(angle), y * size))
      let radius: Float = (main ? 0.245 : 0.158) * size * smooth(rise, 0, 0.19)
      let shadow = C(ground.shade, 0.52 * rise * size)
      let x = side * radius
      let z = axis * (radius * cos(angle) + arm * sin(angle))
      quad(base - x, base + z, base + x, base - z, shadow, shadow)
      // Chisel the top to a narrower, oblique crown. Draw only the visible
      // facets. A single inlaid band catches light as the stones align.
      let low = center - long * arm
      let high = center + long * arm + side * (radius * 0.18)
      let stone = V(0.19, 0.16, 0.24) + ground.clay * 0.22
      let opacity = smooth(rise, 0, 0.16)
      let gold = C(V(0.94, 0.67, 0.31) * (0.41 + 0.59 * ring), opacity)
      var last = face * radius
      for j in 1...6 {
        let t = Float(j) * (.pi / 3)
        let next = (face * cos(t) + side * sin(t)) * radius
        let normal = normalize(next + last)
        let light = 0.68 + 0.42 * dot(normal, normalize(up + side - axis))
        let cap = C(stone * 1.42, opacity)
        let l = low + last
        let r = low + next
        let a = high + last * 0.71
        let b = high + next * 0.71
        if dot(normal, view) > -0.04 {
          let u = l + (a - l) * 0.71
          let v = r + (b - r) * 0.71
          let w = (a - l) * 0.046
          let q = (b - r) * 0.046
          let lit = C(stone * light, opacity)
          quad(l, r, v, u, C(stone * 0.29, opacity), lit)
          quad(u, v, v + q, u + w, gold, gold)
          quad(u + w, v + q, b, a, lit, C(stone * (light + 0.28), opacity))
        }
        let top = dot(long, view) > 0
        let color = top ? cap : C(stone * 0.31, opacity)
        vertices.append(Vertex(position: top ? a : l, color: color))
        vertices.append(Vertex(position: top ? b : r, color: color))
        vertices.append(Vertex(position: top ? high : low, color: color))
        last = next
      }
    }
    let pulse = c.arc(4, 17)
    if pulse > 0 {
      let source = mark + up * 0.67 - axis * 0.32
      illuminate(
        Impact(
          source: C(source, c.h - 3), impulse: C(axis, pulse * 0.67),
          tint: C(0.94, 0.67, 0.31, 1)))
      bend(axis, C(mark, 0.56 * pulse))
    }
  }
}
