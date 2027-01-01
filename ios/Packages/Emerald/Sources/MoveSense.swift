import simd

private struct Sense {
  let move: BattleBeat.Move
  let t, h, clock, sign, load, wind, step, cast, hold, back: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    sign = beat.side
    clock = beat.running
    t = beat.missed ? 200 * smooth(beat.age, 0, 87) : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    h = edge - move.contactLead
    let send = smooth(edge, 0, move.contactLead)
    cast = send
    load = smooth(t, 6, 57) * (1 - smooth(t, 69, 131)) * (1 - send)
    wind = smooth(t, 59, 134) * (1 - send)
    let drive = smooth(t, 76, 183)
    step = drive + (1 - drive) * send
    hold = send * (1 - smooth(h, 3, move == .constrict ? 17 : 13))
    back = smooth(h, move == .constrict ? 13 : 9, 27)
  }
  var actor: Pose {
    let skip = sin(.pi * step)
    let bounce = 4 * back * (1 - back)
    let turn = sin(.pi * smooth(h, 0, 12))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .lick:
      p.position.y = (1.12 * step + 0.42 * hold - 0.11 * load) * (1 - back)
      p.tilt = -0.16 * wind + 0.27 * hold - 0.31 * turn
      p.lift = 0.13 * skip + 0.13 * bounce
      p.yaw = sign * (0.23 * wind - 0.27 * turn)
    case .constrict:
      p.position = V2(
        sign * (0.26 * skip - 0.12 * hold), (1.21 * step + 0.36 * hold - 0.17 * load) * (1 - back))
      p.tilt = 0.16 * load + 0.19 * hold - 0.27 * turn
      p.lift = 0.11 * skip + 0.09 * turn + 0.17 * bounce
      p.yaw = sign * (-0.39 * wind + 0.69 * hold - 0.39 * turn)
      p.action.z = sign * 0.19 * turn
    default:
      p.position = V2(sign * (-0.19 * skip + 0.13 * hold), (1.22 * step + 0.36 * hold) * (1 - back))
      p.tilt = 0.13 * load - 0.16 * wind + 0.26 * hold
      p.yaw = sign * (-0.53 * wind + 0.71 * hold - 0.26 * turn)
      p.lift = 0.29 * skip + 0.11 * hold + 0.19 * bounce
      p.action.z = sign * (-0.14 * wind + 0.23 * hold)
    }
    p.action.x = 0.17 * load + 0.13 * sin(.pi * smooth(h, 20, 30))
    return p
  }
  var target: Pose {
    let push = smooth(h, 0, 4) * (1 - smooth(h, 5, 13))
    let shake = sin(0.93 * h) * push
    let skip = sin(.pi * smooth(h, 1, 14))
    let damp = smooth(h, 3, 12) - smooth(h, 17, 29)
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .lick:
      p.position.y = -0.19 * damp
      p.lift = 0.11 * skip
      p.tilt = -0.23 * push
      p.yaw = sign * (0.17 * shake - 0.29 * skip)
      p.action.z = 0.13 * shake
    case .constrict:
      p.position.y = 0.21 * push - 0.16 * damp
      p.lift = 0.16 * skip
      p.yaw = sign * (0.49 * push - 0.19 * damp)
      p.tilt = 0.19 * push
      p.action.x = 0.21 * push + 0.09 * skip
    default:
      p.position = V2(sign * (0.19 * push - 0.17 * damp), -0.31 * damp)
      p.lift = 0.21 * skip
      p.tilt = -0.31 * push + 0.11 * damp
      p.yaw = sign * (0.69 * push - 0.43 * damp)
      p.action.z = sign * 0.23 * skip
    }
    if h >= 0 { p.flash = 0.29 * (1 - smooth(h, 0, 8)) }
    return p
  }
}
extension BattleBeat {
  func poseSense(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Sense(self)
    applyStrike(&p, casting ? k.actor : k.target, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func sense(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, mouth: V? = nil
  ) {
    let k = Sense(beat)
    let h = k.h
    guard h < 27, k.t > 9 || h >= 0 else { return }
    let d = k.target
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let mark = target + axis * (d.position.y - 0.37) + side * d.position.x - up * d.lift
    let load = smooth(k.t, 9, 114)
    let live = load * (1 - smooth(h, 8, 19))
    let wrap = k.move == .constrict
    let lick = k.move == .lick
    let hue = lick ? C(1, 0.23, 0.46, 1) : wrap ? C(0.37, 0.93, 0.29, 1) : C(1, 0.93, 0.61, 1)
    if live > 0 {
      illuminate(Impact(tint: hue))
      bend(axis, C(root, 0.41 * live), C(mark, k.cast * 0.61))
      if let mouth {
        // The tongue starts at the same lip sockets as the voice effects.
        // Curl the tip, unroll it into the hit, then pull the tip up the
        // cheek and back without dragging the lip along the stage stretch.
        let lick = sin(.pi * smooth(h, 0, 14))
        let reach = (0.36 * k.step + 0.64 * k.cast) * (1 - smooth(h, 8, 18))
        let end = target - axis * 0.36 + up * (0.57 * lick - 0.18)
        let aim = mouth + (end - mouth) * reach
        let curl = sin(.pi * smooth(k.t, 0, 199)) * (1 - k.cast)
        var tongue = [Bevel]()
        var trace = [V]()
        var width = [V]()
        for j in 0...18 {
          let f = Float(j) / 18
          let w = sin(.pi * f)
          let extensionLength = 0.31 * live * (1 - reach)
          let p = mouth + (aim - mouth) * f + axis * (extensionLength * f + 0.34 * w * curl)
          let drop = w * (0.11 + 0.091 * k.step)
          let point = p - up * (drop + 0.23 * curl * f) + side * (w * 0.086 * sin(k.clock * 0.13))
          let cap = 1 - smooth(f, 0.81, 1)
          let radius = live * cap * (0.081 + 0.069 * f)
          let color = V(0.69 + 0.31 * f, 0.049 + 0.23 * f, 0.14 + 0.39 * f)
          tongue.append(Bevel(point, side * radius, up * (radius * 0.51), color))
          trace.append(point + up * radius * 0.49)
          width.append(side * radius * 0.16)
        }
        knuckleFaces(tongue, view, live)
        strip(trace, width, C(1, 0.69, 0.79, live), 1)
      } else if wrap {
        // Thread two springy vines past the shoulder; the tips circle
        // the captured body and unwind in the opposite order.
        let unroll = 1 - smooth(h, 11, 19)
        for sign: Float in [-1, 1] {
          let start = root + up * 0.39 + side * (0.27 * sign)
          let grip = (0.31 * k.step + 0.69 * k.cast) * unroll
          let radius = (0.61 - 0.13 * k.hold) * live
          let move = start + (target - start) * grip
          var coil = [Bevel]()
          for j in 0...34 {
            let f = Float(j) / 34
            let around = smooth(f, 0, 0.27)
            let angle = sign * 1.57 + f * (3.29 + 4.76 * grip) + 0.031 * k.clock
            let n = axis * cos(angle) + side * sin(angle)
            let wide = n * radius * around
            let p = start + (move - start) * around + wide + up * (f - 0.5) * 0.71
            let r = 0.081 * live * (1 - smooth(f, 0.79, 1))
            let color = V(0.051, 0.36, 0.21) + V(0.67, 0.51, 0.019) * f
            coil.append(Bevel(p, n * r, up * r, color))
            if (j + 2).isMultiple(of: 7) {
              let vein = p + n * 0.24 + up * 0.091
              quad(
                p, p + n * 0.11 + up * 0.14, vein, p + n * 0.11 - up * 0.04,
                C(0.071, 0.41, 0.16, live), C(0.71, 0.91, 0.23, live))
            }
          }
          knuckleFaces(coil, view, live)
        }
      } else {
        // A bracing slap. Keep the gloved fingers at cheek height;
        // shattered salt crystals tumble up through the recoil.
        let travel = sin(.pi * smooth(h, 0, 9))
        let high = root + up * 0.73 + axis * 0.47 + side * 0.47 * k.sign
        let end = mark - side * (0.63 * k.sign * travel)
        let palm = high + (end - high) * k.cast
        let tilt = normalize(axis - side * (0.17 + 0.49 * k.cast) * k.sign)
        chop(palm, up, tilt, view, live)
        let trail = high + up * 0.17 - axis * 0.19
        strip(
          [trail, (trail + palm) * 0.5 + up * 0.19, palm], [.zero, up * 0.16, .zero],
          C(1, 0.73, 0.33, live), 1)
      }
    }
    guard h >= 0 else { return }
    let force: Float = lick ? 0.41 : wrap ? 0.46 : 0.87
    let dir = normalize(axis + up * (lick ? 0.51 : 0.13))
    let fade = 1 - smooth(h, 6, 21)
    let out = smooth(h, 1, 17)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, force), tint: hue))
    bend(axis, C(mark + axis * out, fade * force))
    arcLight(mark, view, 0.57, C(hue.x, hue.y, hue.z, 1 - smooth(h, 1, 8)))
    if wrap {
      let wave = sin(.pi * smooth(h, 0, 17))
      for sign: Float in [-1, 1] {
        let base = target + side * sign * 0.51
        let tip = base + side * sign * (0.29 * wave)
        strip(
          [tip + up * 0.29, base, tip - up * 0.29], [.zero, axis * 0.19, .zero],
          C(0.53, 1, 0.13, wave), 1)
      }
    } else {
      for i in 0..<(lick ? 5 : 13) {
        let n = Float(i)
        let t = h - 0.53 * n
        if t < 0 { continue }
        let ray = side * sin(n * 2.399) + axis * cos(n * 2.399)
        let p = mark + ray * (0.14 + t * 0.053) + up * (t * (0.13 - 0.0062 * t))
        if p.y < 0.029 { continue }
        let r = (0.031 + 0.021 * abs(sin(n))) * fade
        let x = ray * r
        let y = cross(ray, up) * r
        let v = up * r
        let color = lick ? V(0.89, 0.34, 0.69) : V(0.61, 0.83, 1)
        let white = V(1, 0.98, 0.93)
        knuckleFaces(
          [
            Bevel(p - v, x * 0.39, y * 0.44, color),
            Bevel(p, x, y, white), Bevel(p + 1.41 * v, x * 0.13, y * 0.16, white),
          ], view, fade)
      }
      if !lick { burst(mark, dir, view, h * 1.53, 0.81) }
    }
  }
}
