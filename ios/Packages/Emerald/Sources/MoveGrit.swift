import simd

// The last reserves of strength. Struggle barely clears the ground,
// Reversal turns a low brace into a rising blow, Revenge drives back a
// stored impact, and Endeavor pulls the two energy fronts into one.
private struct Comeback {
  let move: BattleBeat.Move
  let stumble: Float
  let t, h, sign, clock, plant, wind, run, cast, hit, back: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    sign = beat.side
    clock = beat.running
    t = beat.missed ? smooth(beat.age, 0, 89) * 200 : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    h = edge - move.contactLead
    let send = smooth(edge, 0, move.contactLead)
    cast = send
    plant = smooth(t, 7, 51) * (1 - smooth(t, 77, 129)) * (1 - send)
    wind = smooth(t, 39, 128) * (1 - send)
    let approach = smooth(t, move == .struggle ? 71 : 117, 187)
    run = approach + (1 - approach) * send
    hit = send * (1 - smooth(h, 4, 14))
    back = smooth(h, move == .struggle ? 4 : 9, 27)
    stumble = beat.missed ? 0 : sin(.pi * smooth(h, 6, 23))
  }

  var user: Pose {
    let leap = sin(.pi * run)
    let rise = 4 * back * (1 - back)
    let swing = sin(.pi * smooth(h, 1, 13))
    let land = sin(.pi * smooth(h, 22, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .struggle:
      let skid = sin(clock * 0.41) * leap
      p.position = V2(
        sign * (0.19 * skid - 0.14 * hit + 0.17 * rise),
        (1.31 * run + 0.27 * hit - 0.11 * plant) * (1 - back))
      // One knee gives way on the retreat. The uneven landing is a
      // consequence of the collision, never a second damage event.
      let catchFoot = 0.28 * stumble
      p.position.x -= sign * catchFoot
      p.position.y -= 0.11 * stumble
      p.tilt = 0.23 * plant + 0.14 * wind + 0.31 * hit - 0.39 * rise + 0.23 * land + catchFoot
      p.yaw = sign * (0.29 * skid - 0.31 * hit + 0.39 * rise + 0.17 * stumble)
      p.lift = 0.11 * abs(skid) + 0.17 * hit + 0.23 * rise * (1 - stumble)
      p.action.x = 0.29 * plant + 0.21 * land + 0.21 * stumble
      p.action.z = sign * (0.31 * skid - 0.29 * swing + 0.17 * land)
    case .reversal:
      p.position = V2(
        sign * (-0.24 * leap + 0.16 * hit), (1.09 * run + 0.46 * hit - 0.23 * plant) * (1 - back))
      p.tilt = 0.36 * plant + 0.29 * wind - 0.31 * hit - 0.19 * swing + 0.19 * land
      p.yaw = sign * (-0.89 * wind + 0.76 * hit + 0.47 * swing)
      p.lift = 0.13 * leap + 0.26 * hit + 0.36 * swing + 0.21 * rise
      p.action.x = 0.29 * plant + 0.23 * wind + 0.17 * land
      p.action.z = sign * (-0.27 * wind + 0.31 * hit)
    case .revenge:
      let tension = sin(clock * 0.51) * wind
      p.position = V2(
        sign * (0.19 * leap - 0.14 * hit), (1.14 * run + 0.43 * hit - 0.27 * plant) * (1 - back))
      p.tilt = -0.23 * plant - 0.13 * wind + 0.39 * hit + 0.13 * land
      p.yaw = sign * (0.61 * wind + 0.069 * tension - 0.53 * hit - 0.31 * swing)
      p.lift = 0.17 * leap + 0.11 * hit + 0.21 * rise
      p.action.x = 0.23 * plant + 0.11 * wind + 0.21 * land
      p.action.z = sign * (0.19 * wind - 0.24 * hit)
    default:
      p.position.y = (1.21 * run + 0.37 * hit - 0.16 * plant) * (1 - back)
      p.tilt = 0.21 * plant - 0.19 * wind + 0.29 * hit + 0.19 * land
      p.lift = 0.19 * leap + 0.09 * hit + 0.21 * rise
      p.yaw = sign * (0.23 * wind - 0.36 * hit + 0.17 * rise)
      p.action.x = 0.23 * plant + 0.19 * land
    }
    return p
  }

  var victim: Pose {
    let shock = smooth(h, 0, 3) * (1 - smooth(h, 5, 14))
    let skid = smooth(h, 2, 14) - smooth(h, 17, 30)
    let lift = sin(.pi * smooth(h, 0, 17))
    let land = sin(.pi * smooth(h, 13, 23))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .struggle:
      p.position = V2(0.11 * sign * skid, -0.19 * skid)
      p.lift = 0.13 * lift
      p.tilt = -0.24 * shock + 0.11 * land
      p.yaw = sign * 0.21 * shock
    case .reversal:
      p.position = V2(-0.21 * sign * lift, -0.43 * skid)
      p.lift = 0.61 * lift + 0.19 * land
      p.tilt = -0.47 * lift + 0.29 * land
      p.yaw = -0.43 * sign * shock
      p.action.z = -0.29 * sign * lift
    case .revenge:
      p.position = V2(0.13 * sign * lift, -0.71 * skid)
      p.lift = 0.27 * lift + 0.11 * land
      p.tilt = -0.43 * shock + 0.19 * land
      p.yaw = sign * 0.37 * lift
    default:
      p.position.y = -0.43 * skid
      p.lift = 0.19 * lift + 0.13 * land
      p.tilt = -0.29 * shock + 0.13 * land
      p.yaw = sign * (-0.19 * shock + 0.11 * land)
    }
    p.action.x = 0.17 * shock + 0.19 * land
    if h >= 0 { p.flash = 0.33 * (1 - smooth(h, 1, 8)) }
    return p
  }
}

extension BattleBeat {
  func poseComeback(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Comeback(self)
    applyStrike(&p, casting ? k.user : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func comeback(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Comeback(beat)
    let h = k.h
    guard h < 30, k.t > 8 || h >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let flank = side * k.sign
    let d = k.victim
    let mark = target + axis * (d.position.y - 0.39) + side * d.position.x - up * d.lift
    let arm = root + axis * 0.39 + up * 0.51
    let live = smooth(k.t, 8, 104) * (1 - smooth(h, 2, 11))
    let reverse = k.move == .reversal
    let stumble = k.move == .struggle
    let fury = k.move == .revenge
    let amber = C(1, 0.53, 0.039, 1)
    let rose = C(1, 0.071, 0.21, 1)
    let aqua = C(0.039, 0.79, 1, 1)
    let tint = fury ? rose : reverse || stumble ? amber : aqua
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, live * 0.56), C(arm, k.run * live))
      if stumble {
        // A breath, a skid and a loose shoulder. Keep Struggle visibly
        // smaller than a committed tackle.
        for sign: Float in [-1, 1] {
          let high = root + side * sign * 0.37 + up * (0.43 + 0.14 * k.wind)
          let trailing = high - axis * (0.19 + 0.43 * k.run) + side * sign * 0.19
          let p = (high + trailing) * 0.5 + up * 0.071
          strip([trailing, p, high], [.zero, up * 0.086, .zero], C(1, 0.86, 0.59, live), 1)
          if ground.sod {
            resolveSod(root + side * sign * 0.24, -axis, (k.t - 115 - 13 * sign) * 0.74, 0.59)
          }
        }
      } else if reverse {
        // Two arcs rake the grass as the user ducks. They spring up
        // under the jaw at contact and follow through above the head.
        let swing = smooth(h, -5, 7)
        let floor = V(root.x, 0.061, root.z)
        for sign: Float in [-1, 1] {
          var path = [V]()
          var width = [V]()
          for j in 0...28 {
            let f = Float(j) / 28
            let a = sign * (4.13 * f - 0.91 + k.run * 1.13)
            let radial = axis * cos(a) + side * sin(a)
            let start = floor + radial * (0.71 + 0.23 * f) + up * (0.069 + 0.23 * sin(.pi * f))
            let turn = (f - 0.5) * 2.29
            let n = axis * cos(turn) + up * sin(turn)
            let end = mark + n * (0.71 + 0.29 * f) + side * sign * 0.29 + up * 0.44
            let p = start + (end - start) * swing
            path.append(p)
            width.append((up * 0.47 + radial * (1 - swing) + n * swing) * (0.19 * sin(.pi * f)))
          }
          strip(path, width, C(1, 0.39, 0.029, live), 1)
          strip(path, width.map { $0 * 0.21 }, C(1, 0.89, 0.41, live), 2)
        }
      } else if fury {
        returnBlow(k, arm, mark, axis, flank, view, live)
      } else {
        // Squeeze a pair of tilted loops into one brilliant point.
        // The far loop stays in the gap until the confirmed hit.
        for sign: Float in [-1, 1] {
          let base = sign < 0 ? arm : arm + (mark - arm) * (0.36 + 0.39 * k.run)
          let point = base + (mark - base) * k.cast
          let radius = (0.41 + 0.17 * k.wind - 0.29 * k.cast) * live
          let tint = sign < 0 ? aqua : amber
          let plane = normalize(side + axis * (0.67 * sign))
          for i in 0..<2 {
            let phase = Float(i) * Float.pi + sign * k.clock * 0.11
            var path = [V]()
            var widths = [V]()
            for j in 0...19 {
              let f = Float(j) / 19
              let a = phase + f * 2.89
              let n = plane * cos(a) + up * sin(a)
              path.append(point + n * radius)
              widths.append((n + axis * 0.41) * (0.089 * sin(.pi * f)))
            }
            strip(path, widths, C(tint.x, tint.y, tint.z, live), 1)
            arcLight(path[path.count - 1], view, 0.31, C(tint.x, tint.y, tint.z, live))
          }
        }
      }
    }
    guard h >= 0 else { return }
    let force: Float = stumble ? 0.61 : reverse ? 1.16 : fury ? 1.21 : 0.91
    let dir = normalize(axis + up * (reverse ? 0.83 : 0.17))
    let wave = smooth(h, 0, 17)
    let heat = 1 - smooth(h, 8, 23)
    let front = mark + axis * (1.23 * wave)
    let bank = side * (wave * 1.06)
    let heel = V(root.x, 0.084, root.z) - flank * 0.17
    let third = stumble ? C(heel, k.stumble * 0.69) : C(front + bank, 0.81 * heat)
    bend(dir, C(front, force * heat), C(front - bank, 0.81 * heat), third)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, force), tint: tint))
    arcLight(mark, view, force, C(tint.x, tint.y, tint.z, 1.29 * (1 - smooth(h, 0, 7))))
    if ground.sod { resolveSod(mark, axis, (h - 9) * 1.49, force * 0.81) }
    if stumble {
      if ground.sod { resolveSod(heel, axis, (h - 11) * 1.26, 0.68) }
      // The shoulder jerks back. Leave a few short-lived streaks of
      // displaced air at the actual breakaway point, then heel scuffs.
      let peel = smooth(h, 1, 12)
      let effort = sin(.pi * peel)
      if effort > 0 {
        let first = vertices.count
        for i in -1...1 {
          let n = Float(i)
          let away = -axis * (0.82 - 0.16 * n) + up * (0.34 + 0.31 * n) - flank * 0.14
          let edge = mark + away * (peel + 0.17) + view * 0.19
          let start = mark + away * (peel * peel)
          let mid = (start + edge) * 0.5 + up * (0.077 * effort)
          let shaft = (up + flank * (0.37 * n)) * (0.073 * effort)
          strip([start, mid, edge], [.zero, shaft, .zero], C(1, 0.82, 0.45, effort), 1)
        }
        anchorPlates(from: first, at: mark)
      }
      if k.stumble > 0 {
        for foot: Float in [-1, 1] {
          let toe = heel + flank * (0.18 * foot)
          let tread = axis * (0.59 + 0.14 * foot) * k.stumble
          let lift = up * (0.13 * k.stumble)
          let bow = toe + tread * 0.52 + lift
          let dust = C(ground.top + V(0.37, 0.19, 0.13), k.stumble * 0.79)
          strip([toe, bow, toe + tread], [.zero, flank * 0.12 + lift, .zero], dust, 0)
        }
      }
    } else if !fury && !reverse {
      for i in 0..<10 {
        let n = Float(i)
        let tone = i.isMultiple(of: 2) ? amber : aqua
        let a = n * 0.628319 + wave * 1.23
        let normal = up * cos(a) + side * sin(a)
        let point = mark + normal * (0.24 + wave) + axis * (0.23 + 0.61 * wave)
        strip(
          [mark, point - axis * 0.27, point], [.zero, normal * 0.14, .zero],
          C(tone.x, tone.y, tone.z, heat), 1)
      }
    }
    burst(mark, dir, view, h * (stumble ? 1.61 : 1.27), force * 0.93)
  }

  // Six facets catch the blow as a shield. Show a hairline fracture
  // under pressure, then turn the plates outwards as they spring clear.
  private mutating func returnBlow(
    _ k: Comeback, _ start: V, _ mark: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let brace = start + axis * 0.17 + side * 0.11
    let end = brace + (mark - brace) * k.cast
    let lock = smooth(k.t, 51, 130)
    let kick = smooth(k.h, 0, 11)
    let dark = C(0.14, 0.019, 0.19, live)
    let edge = C(1, 0.13, 0.36, live)
    let pale = C(1, 0.81, 0.29, live)
    let hub = 0.49 - 0.21 * lock
    for i in 0..<6 {
      let a = Float(i) * 1.047 + k.clock * 0.027 + kick * 1.13
      let n = side * cos(a) + up * sin(a)
      let tangent = up * cos(a) - side * sin(a)
      let inner = end + n * ((hub - 0.21) + 0.91 * kick)
      let seat = inner + n * 0.37 + axis * (0.39 * kick)
      let outer = seat + n * 0.19
      let lip = seat + axis * (0.11 - 0.13 * kick)
      let across = tangent * 0.21
      quad(inner, seat - across, outer, lip, dark, edge)
      quad(inner, lip, outer, seat + across, dark, C(0.59, 0.041, 0.29, live))
      let line = [inner, lip - tangent * 0.041, lip + n * 0.087, outer]
      strip(line, [.zero, across * 0.19, across * 0.089, .zero], pale, 1)
      if lock > 0.13 {
        let cut = lip + across * (0.31 + 0.061 * sin(k.clock * 0.46))
        let trail = outer - axis * (0.51 * k.cast)
        strip([inner, cut, trail], [.zero, tangent * (0.071 * lock), .zero], edge, 1)
      }
    }
    arcLight(end, view, 0.51, C(1, 0.11, 0.16, live))
  }
}
