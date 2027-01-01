import simd

// The air time belongs to the wind-up. Release the last part of the arc
// only on the blink, then recover from the landing in normal display time.
private struct Jump {
  let move: BattleBeat.Move
  let missed: Bool
  let h, t, set, launch, land, hop, foot, turn, sign: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    missed = beat.missed
    sign = beat.side
    let age = beat.missed ? smooth(beat.age, 0, 86) * 200 : min(200, beat.performanceAge)
    let clock = beat.missed ? beat.age - 88 : beat.contact ?? -1
    h = clock - move.contactLead
    t = age
    let release = max(0, min(1, clock / move.contactLead))
    let drive = release * release
    let leap = smooth(t, 54, 198)
    set = smooth(t, 6, 45) * (1 - smooth(t, 54, 94)) * (1 - drive)
    launch = leap + (1 - leap) * drive
    land = drive
    foot = drive * (1 - smooth(h, 2, 13))
    turn = smooth(h, missed ? 9 : 3, 23)
    let flight = max(0, min(1, (h - 3) / 19))
    hop = 4 * flight * (1 - flight)
  }

  var attacker: Pose {
    let open = launch * (1 - land)
    let apex = sin(.pi * launch)
    let brake = smooth(h, 0, 3) * (1 - smooth(h, 3, 9))
    let settle = smooth(h, 21, 24) * (1 - smooth(h, 24, 31))
    let descend = smooth(t, 132, 200) * open
    var p = Pose(position: .zero, yaw: 0)
    if move == .bounce {
      // Stay aloft until the second-turn cue. Compress before springing back.
      let hang = sin(.pi * smooth(t, 38, 172))
      p.position.y = (1.34 * launch + 0.33 * foot - 0.17 * set) * (1 - turn)
      p.tilt = 0.27 * set - 0.21 * apex + 0.21 * open + 0.27 * foot - 0.17 * hop
      p.lift = 1.42 * open + 0.61 * apex - 0.46 * descend + 0.78 * hop
      p.yaw = sign * (0.41 * hang - 0.26 * foot)
      p.action.x = 0.32 * set + 0.14 * foot + 0.31 * brake + 0.24 * settle
      p.action.y = 0.31 * apex + 0.23 * hop
    } else if move == .jumpKick {
      let snap = sin(.pi * smooth(h, 0, 8))
      p.position = V2(
        sign * (0.19 * apex - 0.16 * foot), (1.14 * launch + 0.42 * foot - 0.14 * set) * (1 - turn))
      p.lift =
        0.53 * apex + 0.42 * open - 0.18 * descend + 0.15 * foot * (1 - smooth(h, 0, 3)) + 0.28
        * hop
      p.tilt = 0.19 * set - 0.23 * open - 0.37 * foot + 0.23 * brake
      p.yaw = sign * (0.29 * open - 0.24 * descend - 0.58 * foot - 0.16 * snap)
      p.action.x = 0.24 * set + 0.22 * brake + 0.17 * settle
      p.action.z = sign * (0.19 * open - 0.31 * foot)
    } else {
      // Tuck in and turn over the high knee before extending the hip.
      let twist = sin(.pi * smooth(t, 63, 175)) * (1 - land)
      p.position = V2(
        sign * (-0.31 * apex + 0.11 * foot), (1.03 * launch + 0.54 * foot - 0.19 * set) * (1 - turn)
      )
      p.lift =
        0.81 * apex + 0.98 * open - 0.34 * descend + 0.26 * foot * (1 - smooth(h, 0, 3)) + 0.43
        * hop
      p.tilt = 0.23 * set - 0.34 * twist - 0.16 * open + 0.19 * foot + 0.21 * brake
      p.yaw = sign * (-0.69 * twist + 0.57 * foot + 0.29 * brake)
      p.action.x = 0.26 * set + 0.28 * brake + 0.22 * settle
      p.action.y = 0.13 * twist + 0.19 * descend
      p.action.z = sign * (-0.31 * open + 0.39 * foot)
    }
    if missed {
      // The shared miss path supplies the sidestep and final recovery.
      // Carry the unchecked rotation into the turf instead of pushing off.
      let high = move == .hiJumpKick
      let skid = land * (1 - smooth(h, 5, 19))
      let fold = smooth(h, 0, 3) * (1 - smooth(h, 6, 16))
      p.lift *= 1 - land
      p.position.y += 0.22 * smooth(h, 0, 6) * (1 - smooth(h, 6, 18))
      p.action.x += 0.24 * fold
      p.tilt += (move == .jumpKick ? -0.38 : 0.45) * skid
      p.action.z += sign * (high ? 0.44 : -0.23) * skid
    }
    return p
  }

  var victim: Pose {
    let push = smooth(h, 0, 4) * (1 - smooth(h, 4, 11))
    let slide = smooth(h, 1, 14) - smooth(h, 18, 30)
    let land = smooth(h, 15, 18) * (1 - smooth(h, 18, 26))
    var p = Pose(position: .zero, yaw: 0)
    if move == .bounce {
      p.position.y = -0.21 * slide
      p.lift = 0.29 * sin(.pi * smooth(h, 5, 16))
      p.tilt = 0.26 * push - 0.19 * land
      p.action.x = 0.41 * push + 0.21 * land
    } else {
      let high = move == .hiJumpKick
      p.position = V2(sign * (high ? -0.34 : 0.17) * slide, -0.51 * slide)
      p.lift = (high ? 0.39 : 0.24) * sin(.pi * smooth(h, 1, 16))
      p.tilt = (high ? -0.39 : -0.27) * push + 0.21 * land
      p.yaw = sign * (high ? 0.49 : -0.31) * slide
      p.action.x = 0.13 * push + 0.21 * land
      p.action.z = sign * (high ? 0.26 : -0.21) * push
    }
    if h >= 0 { p.flash = 0.34 * (1 - smooth(h, 1, 7)) }
    return p
  }
}

extension BattleBeat {
  func poseJump(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Jump(self)
    applyStrike(&p, casting ? k.attacker : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func jump(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Jump(beat)
    let bounce = k.move == .bounce
    let high = k.move == .hiJumpKick
    let h = k.h
    guard h < 30, k.t > 17 || h >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let flank = side * k.sign
    let p = k.victim
    let mark = target + axis * (p.position.y - 0.36) + side * p.position.x - up * p.lift
    let hit = mark + up * (bounce ? 0.26 : high ? 0.14 : 0.035)
    let charge = smooth(k.t, bounce ? 45 : 74, 152)
    let glow = bounce ? C(0.28, 0.74, 1, 1) : high ? C(1, 0.17, 0.016, 1) : C(1, 0.57, 0.053, 1)
    let live = charge * (1 - smooth(h, 1, bounce ? 9 : 7))
    if h < 9 {
      let start = root - axis * k.attacker.position.y - side * k.attacker.position.x
      let home = V(start.x, 0.047, start.z)
      let foot = V(root.x, 0.046, root.z)
      let wake = smooth(k.t, 48, 109)
      let spill = 1 - smooth(k.t, 96, 146)
      let split = side * (0.14 + 0.47 * wake)
      let pressure = wake * spill * (high ? 1.14 : 0.93)
      bend(
        -axis, C(home + split, pressure), C(home - split, pressure),
        C(foot, 0.54 * live * k.land))
      illuminate(Impact(tint: glow))
      // The lift kicks out grass in two low, diverging fans. Fade the
      // dust before the arc meets its destination.
      if spill * wake > 0 {
        resolveSod(home, -axis, (k.t - 54) * 0.28, high ? 0.86 : 0.67)
        for sign: Float in [-1, 1] {
          let stream = normalize(side * sign - axis * 0.43)
          let from = home + stream * 0.26
          let end = home + stream * (0.27 + 0.79 * wake)
          let ridge = (from + end) * 0.5 + up * (0.21 * sin(.pi * wake))
          strip(
            [from, ridge, end], [.zero, up * 0.086, .zero], C(0.83, 0.79, 0.61, wake * spill), 1)
        }
      }
      if live > 0 && bounce {
        // A compressed underside ripples up the flank as a succession
        // of curved air pockets. The top stays open around the face.
        for ring in 0..<3 {
          let lift = Float(ring) * 0.18
          let stretch = 0.12 * k.launch + 0.34 * smooth(h, 0, 5)
          var points = [V]()
          var widths = [V]()
          for i in 0...21 {
            let f = Float(i) / 21
            let a = f * 4.17 + 0.29 + Float(ring) * 2.09 + beat.running * 0.041
            let radial = axis * cos(a) + side * sin(a)
            let radius = 0.26 + lift + stretch - 0.11 * k.land
            let hub = root + up * (0.065 + lift * (0.89 - 0.67 * k.land))
            points.append(hub + radial * radius)
            widths.append((up + radial * 0.31) * (0.086 * sin(.pi * f)))
          }
          strip(points, widths, C(0.29 + lift, 0.73, 1, live), 1)
        }
      } else if live > 0 {
        // Unfold across the camera-facing flank, then close the last gap
        // on the cartridge blink. Keep the striking surface fixed through recoil.
        let coil = smooth(k.t, 107, 198)
        let shoulder = root + up * (high ? 0.47 : 0.24) + flank * (high ? -0.32 : 0.31)
        let pivot = shoulder + axis * (0.19 + (high ? 0.32 : 0.46) * coil)
        let open = sin(.pi * k.land)
        let point = pivot + (hit - pivot) * k.land + flank * (open * (high ? -0.18 : 0.13))
        let draw = point - axis * (0.32 * smooth(h, 1, 7))
        let dir = normalize(axis + up * (high ? 0.18 - 0.68 * k.land : -0.28 + 0.17 * k.land))
        let x = normalize(cross(dir, up))
        let y = cross(x, dir)
        let size = live * (high ? 1.04 : 0.78)
        let hip = k.sign * (high ? 0.69 - 0.56 * k.land : -0.36 + 0.24 * k.land)
        let across = x * cos(hip) + y * sin(hip)
        let leg = y * cos(hip) - x * sin(hip)
        for i in 0..<4 {
          let angle = Float(i) * 1.570796 + 0.23
          let normal = across * cos(angle) + leg * sin(angle)
          let lead = draw + normal * (0.17 * size)
          let rise = up * (high ? 0.49 : 0.21) * k.land
          let tail = lead + normal * 0.27 - axis * (0.28 + 0.83 * k.land) + rise
          let bow = normal * 0.21 + rise * 0.51
          let thick = (normal + dir * 0.43) * 0.14
          var ribbon = [V]()
          var widths = [V]()
          for j in 0...14 {
            let f = Float(j) / 14
            ribbon.append(tail + (lead - tail) * f + bow * (4 * f * (1 - f)))
            widths.append(thick * sin(.pi * f))
          }
          strip(ribbon, widths, C(glow.x, glow.y, glow.z, live * coil), 1)
        }
        if high {
          // Two folded planes meet at the bright leading edge of the knee.
          let cap = draw - dir * (0.19 * size)
          let steel = V(0.062, 0.13, 0.36)
          let red = V(0.84, 0.085, 0.012)
          let gold = V(1, 0.61, 0.09)
          func band(_ back: Float, _ top: Float, _ radius: Float, _ color: V) -> Bevel {
            let center = cap + (leg * top - dir * back) * size
            return Bevel(center, across * (radius * size), dir * (radius * size), color)
          }
          knuckleFaces(
            [
              band(0.41, -0.53, 0.01, steel), band(0.36, -0.44, 0.14, steel),
              band(0.23, -0.29, 0.16, gold), band(0.19, -0.25, 0.16, red),
              band(0, -0.06, 0.19, red), band(0, 0.025, 0.19, gold),
              band(0.06, 0.13, 0.17, red), band(0.29, 0.25, 0.15, steel),
              band(0.56, 0.32, 0.01, steel),
            ], view, live)
        } else {
          // greave takes the toe as origin. Roll the toe up and anchor
          // the rear sole (0.65 back, 0.153 below) to the contact point.
          let toe = draw + (leg * 0.65 - dir * 0.153) * size
          greave(toe, across * size, -dir * size, leg * size, view, live)
        }
        arcLight(draw, view, 0.29, C(1, 0.53, 0.074, live))
      }
    }
    guard h >= 0, !beat.missed else { return }
    if h >= 20 {
      let plant = V(root.x, 0.042, root.z)
      let weight: Float = bounce ? 0.81 : high ? 0.7 : 0.57
      let press = smooth(h, 20, 23) * (1 - smooth(h, 23, 30))
      bend(-axis, C(plant, weight * press))
      resolveSod(plant, -axis, (h - 22) * 2.5, weight)
      return
    }
    let power: Float = bounce ? 1.01 : high ? 1.19 : 0.94
    let dir = normalize(axis * (bounce ? 0.19 : 1) - up * (bounce ? 1 : high ? 0.56 : 0.13))
    let wave = smooth(h, 0, 17)
    let fade = 1 - smooth(h, 5, 20)
    let crest = hit + axis * (0.87 * wave)
    let edge = side * (1.29 * wave)
    illuminate(Impact(source: C(hit, h + 1), impulse: C(dir, power), tint: glow))
    bend(axis, C(crest, power * fade), C(crest + edge, fade), C(crest - edge, fade))
    if bounce {
      let center = V(hit.x, 0.044, hit.z)
      // A nearly flat air cushion at contact. It lifts and expands along
      // the ground as the body rebounds.
      for i in 0..<6 {
        let phase = Float(i) * 1.047
        var path = [V]()
        var width = [V]()
        for j in 0...12 {
          let f = Float(j) / 12
          let a = phase + f + wave * 0.46
          let radial = side * sin(a) + axis * cos(a)
          let swell = sin(.pi * f) * sin(.pi * wave)
          let p = center + radial * (0.32 + 1.43 * wave) + up * (0.18 * swell)
          path.append(p)
          width.append((up - radial * 0.34) * (swell * 0.19))
        }
        strip(path, width, C(glow.x, glow.y, glow.z, fade), 1)
      }

    }
    resolveSod(hit, axis, h * 1.09, power)
    burst(hit, dir, view, h * (high ? 1.11 : 1.44), power * 0.91)
  }
}
