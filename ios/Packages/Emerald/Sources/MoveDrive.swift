import simd

// Shoulder, skull or turning flank. Read the weight transfer and the
// pressure wake from one path so neither keeps travelling after the hit.
private struct Drive {
  let move: BattleBeat.Move
  let check, brace: Float
  var skid: Float { smooth(h, 12, 17) * (1 - smooth(h, 21, 29)) }
  let t, h, sign, step, load, turn, cast, clash, back: Float

  init(_ beat: BattleBeat, lag: Float = 0) {
    move = beat.move
    sign = beat.side
    let age = beat.missed ? 200 * smooth(beat.age, 0, 89) : min(200, beat.performanceAge)
    let edge = (beat.missed ? beat.age - 89 : beat.contact ?? -1) - lag
    let send = smooth(edge, 0, move.contactLead)
    t = age - lag
    h = edge - move.contactLead
    cast = send
    let run: Float
    switch move {
    // A short gathering step under the lowered guard leaves room for
    // the head to snap forward on confirmation without a five-tick dash.
    case .skullBash: run = 0.51 * smooth(t, 142, 194)
    case .takeDown: run = smooth(t, 61, 198)
    case .thrash: run = smooth(t, 106, 196)
    default: run = smooth(t, 121, 198)
    }
    step = run + (1 - run) * send
    load = smooth(t, 3, 41) * (1 - smooth(t, 76, 144)) * (1 - send)
    turn = smooth(t, 37, 146) * (1 - send)
    clash = send * (1 - smooth(h, 3, 12))
    back = smooth(h, 8, 26)
    check = beat.missed ? 0 : smooth(h, 1, 7) * (1 - smooth(h, 10, 20))
    brace = beat.missed ? 0 : smooth(h, 12, 17) * (1 - smooth(h, 18, 22))
  }

  // Two tightening breaths, spent together on the short forward step.
  var breath: Float {
    let first = smooth(t, 24, 63) - smooth(t, 63, 103)
    let second = smooth(t, 101, 152) - smooth(t, 152, 198)
    return (0.68 * first + second) * (1 - cast)
  }

  var attacker: Pose {
    let stride = sin(.pi * step)
    let snap = sin(.pi * smooth(h, 0, 9))
    let follow = sin(.pi * smooth(h, 4, 17))
    let hop = 4 * back * (1 - back)
    let land = sin(.pi * smooth(h, 21, 31))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .skullBash:
      let tuck = smooth(t, 91, 191) * (1 - cast)
      let rebound = sin(.pi * smooth(h, 2, 20))
      p.position.y = (1.17 * step + 0.43 * clash - 0.24 * load + 0.13 * tuck) * (1 - back)
      p.position.y -= 0.22 * rebound
      p.tilt = 0.27 * load + 0.34 * turn + 0.41 * clash - 0.27 * follow
      p.lift = 0.10 * stride + 0.16 * clash + 0.29 * rebound + 0.06 * hop
      p.yaw = sign * (0.23 * load - 0.093 * turn)
      p.action.x = 0.29 * load + 0.24 * turn + 0.14 * tuck + 0.21 * land
    case .takeDown:
      let run = sin(6 * .pi * step) * stride
      // The shoulder stops first. Let the outside foot carry on past
      // the hips before the fighter has to plant it and turn back.
      // Both stances cross the inside foot, so the recoil turns into
      // the lane even when viewed past the near fighter's shoulder.
      let swivel = sign > 0 ? 0.56 * check : check
      p.position = V2(
        sign * (0.24 * stride - 0.13 * clash) + 0.21 * check,
        (1.27 * step + 0.31 * clash - 0.19 * load) * (1 - back) - 0.14 * swivel)
      p.tilt = 0.19 * load + 0.23 * turn + 0.34 * clash - 0.29 * follow - 0.19 * swivel
      p.yaw = sign * (0.26 * turn - 0.51 * clash + 0.11 * run - 0.32 * swivel)
      p.lift =
        0.11 * run * run + 0.13 * clash + 0.16 * follow + 0.13 * hop * (1 - smooth(h, 11, 17))
      p.action.x = 0.21 * load + 0.13 * land + 0.29 * brace
      p.action.z = sign * (0.11 * turn - 0.24 * clash - 0.18 * snap)
    case .thrash:
      // Plant on each reversal. The final coil always meets the same
      // shoulder, even when the message printer changes speed.
      let swing = smooth(t, 29, 77) - 2 * smooth(t, 77, 133) + 2 * smooth(t, 133, 194)
      let gust = swing * (1 - cast)
      let pivot = smooth(h, 3, 11) - smooth(h, 11, 24)
      p.position = V2(
        sign * (0.31 * gust + 0.13 * clash - 0.17 * snap - 0.32 * pivot),
        (1.24 * step + 0.33 * clash - 0.14 * load) * (1 - back))
      p.tilt = 0.17 * gust + 0.19 * clash - 0.14 * follow
      p.yaw = sign * (0.81 * gust - 0.71 * clash - 0.54 * follow + 0.23 * land)
      p.lift = 0.16 * turn * (1 - swing * swing) + 0.13 * hop
      p.action.x = 0.16 * load + 0.17 * pivot + 0.19 * land
      p.action.z = sign * (0.33 * gust - 0.24 * clash - 0.23 * pivot)
    default:
      let coil = breath
      p.position = V2(
        sign * (0.11 * coil - 0.16 * clash),
        (1.26 * step + 0.29 * clash - 0.16 * load) * (1 - back))
      p.tilt = 0.19 * load - 0.11 * turn + 0.16 * coil + 0.31 * clash - 0.17 * follow
      p.yaw = sign * (0.37 * turn + 0.21 * coil - 0.51 * clash + 0.23 * check)
      p.lift = 0.09 * stride + 0.14 * clash + 0.09 * hop
      p.action.x = 0.16 * load + 0.21 * coil + 0.14 * check + 0.13 * land
      p.action.z = sign * (0.16 * turn - 0.13 * clash)
    }
    return p
  }

  var victim: Pose {
    let push = smooth(h, 0, 4) * (1 - smooth(h, 4, 11))
    let skid = smooth(h, 0, 12) - smooth(h, 18, 30)
    let flight = sin(.pi * smooth(h, 0, 16))
    let thud = sin(.pi * smooth(h, 13, 24))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .skullBash:
      p.position.y = -0.69 * skid
      p.tilt = -0.49 * push + 0.23 * thud
      p.lift = 0.46 * flight + 0.09 * sin(.pi * smooth(h, 17, 24))
      p.action.x = 0.24 * push + 0.32 * thud
    case .takeDown:
      p.position = V2(sign * 0.21 * flight, -0.57 * skid)
      p.yaw = sign * 0.31 * push
      p.tilt = -0.36 * push + 0.17 * thud
      p.lift = 0.19 * sin(.pi * smooth(h, 0, 12))
      p.action.x = 0.19 * push + 0.25 * thud
    case .thrash:
      p.position = V2(sign * 0.41 * skid, -0.41 * skid)
      p.yaw = sign * (0.53 * push + 0.31 * flight - 0.24 * thud)
      p.tilt = -0.29 * push + 0.17 * flight
      p.lift = 0.29 * flight
      p.action.x = 0.21 * thud
      p.action.z = -sign * 0.33 * flight
    default:
      p.position = V2(sign * 0.13 * skid, -0.21 * skid)
      p.yaw = sign * 0.19 * push
      p.tilt = -0.21 * push + 0.13 * thud
      p.lift = 0.11 * sin(.pi * smooth(h, 0, 9))
      p.action.x = 0.16 * push
    }
    if h >= 0 { p.flash = 0.33 * (1 - smooth(h, 2, 9)) }
    return p
  }
}

extension BattleBeat {
  func poseDrive(_ p: inout Pose, forward: V2, casting: Bool) {
    let k = Drive(self)
    applyStrike(&p, casting ? k.attacker : k.victim, forward, casting, k.h)
  }
}

extension BattleInk {
  mutating func drive(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Drive(beat)
    let h = k.h
    guard h < 29, k.t > 9 || h >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let lateral = side * k.sign
    let d = k.victim
    let attacker = k.attacker
    let mark = target + axis * (d.position.y - 0.38) + side * d.position.x - up * d.lift
    let collar = root + axis * 0.31 + up * 0.61
    let hit = collar + (mark - collar) * k.cast
    let live = smooth(k.t, 9, 86) * (1 - smooth(h, 3, 13))
    let skull = k.move == .skullBash
    let tackle = k.move == .takeDown
    let spin = k.move == .thrash
    let tint = skull ? C(0.29, 0.64, 1, 1) : tackle ? C(1, 0.69, 0.19, 1) : C(1, 0.16, 0.046, 1)
    if live > 0 {
      illuminate(Impact(tint: tint))
      bend(axis, C(root, 0.81 * live), C(hit, live * k.step))
      if skull {
        browGuard(k, hit, axis, side, view, live)
      } else if tackle {
        for sign: Float in [-1, 1] {
          var path = [V]()
          var span = [V]()
          for j in 0...14 {
            let f = Float(j) / 14
            let earlier = Drive(beat, lag: 19 * (1 - f)).attacker
            let rise = up * (earlier.lift - attacker.lift + 0.13 + 0.31 * f)
            let delta = earlier.position - attacker.position
            let behind = axis * (delta.y - 0.76 * (1 - f))
            let bank = side * (delta.x + sign * (0.33 + 0.27 * sin(.pi * f)))
            path.append(root + rise + behind + bank)
            span.append((up + side * sign * 0.51) * (0.19 * sin(.pi * f)))
          }
          strip(path, span, C(1, 0.71, 0.27, live), 1)
          strip(path, span.map { $0 * 0.26 }, C(1, 0.96, 0.73, live), 2)
          let time = (k.t - 104 - 23 * sign) * 0.83
          let planted = Drive(beat, lag: max(0, time / 0.83)).attacker.position
          let track =
            root + side * (sign * 0.39 + planted.x - attacker.position.x)
            + axis * (planted.y - attacker.position.y)
          if ground.sod { resolveSod(track, -axis, time, 0.73) }
        }
      } else if spin {
        // Crossing shoulder-level strokes follow the alternating feints
        // but do not produce extra impacts.
        for i in 0..<3 {
          let n = Float(i)
          let hand: Float = i == 1 ? -1 : 1
          let swing = 2.094 * n - hand * attacker.yaw * k.sign - 1.41 * k.cast
          var points = [V]()
          var widths = [V]()
          for j in 0...21 {
            let f = Float(j) / 21
            let angle = swing + f * (3.41 - 1.13 * k.cast)
            let radial = lateral * sin(angle) + axis * cos(angle)
            let p = root + up * (0.59 + 0.38 * sin(angle + 2.11 * n))
            points.append(p + radial * (0.59 + 0.31 * f + 0.19 * k.cast))
            widths.append((up + radial * 0.36) * (0.19 * sin(.pi * f)))
          }
          strip(points, widths, i == 0 ? C(1, 0.69, 0.071, live) : C(1, 0.12, 0.039, live), 1)
          strip(points, widths.map { $0 * 0.19 }, C(1, 0.86, 0.16, live), 2)
        }
      } else {
        // A small move. Two hot beats draw the brow together, then the
        // marks flatten back into the slipstream.
        let pulse = k.breath
        for sign: Float in [-1, 1] {
          let start = hit + lateral * (0.11 * sign) + up * 0.19
          let end =
            start + lateral * (sign * 0.41) + up * (0.29 + 0.11 * pulse) - axis
            * (0.19 + 0.63 * k.step)
          let middle = (start + end) * 0.5 - axis * 0.16
          let width = up * (0.053 + 0.049 * pulse)
          strip([start, middle, end], [.zero, width, .zero], C(1, 0.19, 0.016, live), 1)
          arcLight(start, view, 0.21, C(1, 0.19, 0.016, live))
        }
      }
    }
    guard h >= 0 else { return }
    let force: Float = skull ? 1.23 : tackle ? 1.11 : spin ? 0.97 : 0.67
    let dir = normalize(
      axis + lateral * (spin ? -0.63 : tackle ? -0.24 : 0.04) + up * (skull ? 0.29 : 0.13))
    let stroke = smooth(h, 0, 17)
    let heat = 1 - smooth(h, 6, 21)
    let front = mark + dir * force * stroke
    let bank = side * (1.17 * stroke)
    let trail = C(front - bank, 0.81 * heat * (tackle ? 1 - smooth(h, 6, 12) : 1))
    // The grass first takes the pressure wave, then the landing.
    // Keep the scuff at the end of the throw as the target rights itself.
    let touchdown: Float = skull || spin ? 16 : tackle ? 12 : 9
    let settle = smooth(h, touchdown - 2, touchdown + 2) - smooth(h, touchdown + 2, 29)
    let throwDistance: Float = skull ? 0.69 : tackle ? 0.57 : spin ? 0.41 : 0.21
    let across: Float = spin ? -0.41 : skull || tackle ? 0 : -0.13
    let landing = mark + axis * (0.38 + throwDistance) + lateral * across
    let track = tackle && h > 12 ? C(root + lateral * 0.23, k.skid * 0.86) : trail
    let groundDir = normalize(axis + lateral * (spin ? -0.91 : tackle ? -0.24 : -0.09))
    let transfer = smooth(h, touchdown - 5, touchdown)
    let wake = normalize(dir + (groundDir - dir) * transfer)
    let load = 0.81 * heat * (1 - transfer) + settle * force
    bend(
      wake, C(front, force * heat), C(front + bank + (landing - front - bank) * transfer, load),
      track)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, force), tint: tint))
    if settle > 0 {
      driveScuff(landing, groundDir, smooth(h, touchdown - 2, 29), settle * force)
      if ground.sod && (skull || tackle || spin) {
        resolveSod(landing, groundDir, (h - touchdown + 1) * 1.67, force * 0.87)
      }
    }
    if spin {
      flankSweep(mark, axis, lateral, view, h)
    }
    if tackle || skull {
      if ground.sod {
        resolveSod(mark - axis * 0.53, -axis, (h - 4) * 1.13, force * 0.79)
      }
      if tackle { shoulderBreak(k, root, mark, axis, lateral, view) }
      for i in 0..<7 {
        let a = Float(i) * 0.8976
        let ray = side * cos(a) + up * sin(a)
        let travel = stroke * (1.06 + 0.38 * sin(a * 3))
        let p = mark + ray * travel + dir * (0.84 * stroke)
        let bend = (mark + p) * 0.5 + ray * 0.17
        strip(
          [mark, bend, p], [.zero, (axis + ray) * 0.11, .zero], C(tint.x, tint.y, tint.z, heat), 1)
      }
    }
    arcLight(mark, view, force, C(tint.x, tint.y, tint.z, 1.37 * (1 - smooth(h, 0, 8))))
    burst(mark, dir, view, h * (skull ? 1.16 : 1.37), force)
  }

  // A low curling lip of dirt. The tail stays at the first footprint.
  private mutating func driveScuff(_ foot: V, _ dir: V, _ travel: Float, _ weight: Float) {
    let up = V(0, 1, 0)
    let across = cross(dir, up)
    let origin = V(foot.x, 0.061, foot.z)
    let dust = C(ground.rim + V(0.34, 0.25, 0.13), 0.68 * weight)
    for hand: Float in [-1, 1] {
      let bank = across * hand
      let reach = 0.29 + travel * (0.77 + 0.16 * hand)
      var points = [V]()
      var widths = [V]()
      for j in 0...10 {
        let u = Float(j) / 10
        let crest = sin(.pi * u)
        let fan = bank * (0.17 + reach * u * (0.83 - 0.34 * u))
        let rise = up * (crest * weight * (0.06 + 0.19 * u))
        points.append(origin + dir * (u * reach) + fan + rise)
        widths.append((up + bank * 0.83) * (0.14 * crest * weight))
      }
      strip(points, widths, dust, 0)
    }
  }

  // The last turn cuts across the contact plane and unspools along
  // the defender's sideways flight. Let the trailing edge catch up.
  private mutating func flankSweep(_ mark: V, _ axis: V, _ side: V, _ view: V, _ h: Float) {
    let swing = smooth(h, 0, 12)
    let fade = smooth(h, 0, 3) - smooth(h, 8, 17)
    guard fade > 0 else { return }
    let up = V(0, 1, 0)
    var points = [V]()
    var widths = [V]()
    for j in 0...18 {
      let u = Float(j) / 18
      let a = 0.47 + 2.61 * swing - (1 - u) * (1.74 - swing)
      let rim = axis * sin(a) + side * cos(a)
      let centre = mark - axis * 0.27 + view * 0.13
      points.append(centre + rim * (0.65 + 0.39 * swing) - up * (0.33 * cos(a)))
      widths.append((up + rim * 0.49) * (0.16 * sin(.pi * u)))
    }
    strip(points, widths, C(1, 0.19, 0.038, fade), 1)
    strip(points, widths.map { $0 * 0.24 }, C(1, 0.81, 0.29, fade), 2)
  }

  // Fold the rush back over the checked shoulder, then scrape the
  // returning foot along the track. There is still just one hit cue.
  private mutating func shoulderBreak(
    _ k: Drive, _ root: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    guard k.h > 1 else { return }
    let first = vertices.count
    let up = V(0, 1, 0)
    let turn = smooth(k.h, 1, 16)
    if k.check > 0 {
      for sign: Float in [-1, 1] {
        var curl = [V]()
        var width = [V]()
        for j in 0...16 {
          let u = Float(j) / 16
          let v = u + (1 - u) * 0.79 * turn
          let angle = v * (0.89 + 1.81 * turn) + 0.36
          let wing = side * (sign * cos(angle)) + up * sin(angle)
          let ring = wing * (0.39 + turn * (0.44 + 0.17 * sign))
          let behind = axis * (turn * (0.18 + 1.22 * v))
          curl.append(mark + ring - behind + view * 0.16)
          width.append((wing + axis * 0.33) * (0.119 * sin(.pi * u)))
        }
        strip(curl, width, C(1, 0.47, 0.08, k.check), 1)
        strip(curl, width.map { 0.33 * $0 }, C(1, 0.96, 0.63, k.check), 2)
      }
      anchorPlates(from: first, at: mark)
    }
    let skid = k.skid
    guard skid > 0 else { return }
    let foot = V(root.x, 0.092, root.z) + side * 0.23
    let scratch = axis + side * 0.15
    let dust = C(ground.rim + V(0.35, 0.26, 0.09), skid * 0.61)
    for offset: Float in [0, 0.18] {
      let point = foot + side * offset
      let end = point + scratch * (0.29 + 0.59 * turn - offset)
      let heel = point + scratch * 0.31 + up * (0.083 * skid)
      strip([point, heel, end], [.zero, (side + up) * 0.12, .zero], dust, 0)
    }
    if ground.sod {
      resolveSod(foot, axis, (k.h - 15) * 1.52, 0.82)
    }
  }

  // Seven separate plates ratchet together over the forehead and release
  // on recoil. The fore edge is bright, the back remains translucent.
  private mutating func browGuard(
    _ k: Drive, _ head: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let centre = head + up * 0.13
    let cobalt = V(0.073, 0.19, 0.64)
    let ink = V(0.019, 0.043, 0.21)
    let blue = V(0.29, 0.73, 1)
    let silver = V(0.87, 0.96, 1)
    for i in 0..<7 {
      let n = Float(i) - 3
      let lock = smooth(k.t, 19 + 13 * abs(n), 109 + 19 * abs(n))
      let angle = 0.39 * n
      let radial = side * sin(angle) + up * cos(angle)
      let across = side * cos(angle) - up * sin(angle)
      let spread = 0.26 + 0.31 * (1 - lock) + 0.19 * smooth(k.h, 3, 13)
      let end = centre + radial * (0.45 * spread) - axis * (0.17 * (1 - lock))
      let mid = centre + radial * spread - axis * 0.23
      let base = centre + radial * spread * 1.21 - axis * 0.59
      let width = across * live * 0.081
      let depth = radial * live * 0.071
      knuckleFaces(
        [
          Bevel(base, width * 0.13, depth * 0.19, ink),
          Bevel((base + mid) * 0.5, width * 0.86, depth * 0.84, cobalt),
          Bevel(mid, width, depth, blue),
          Bevel((mid + end) * 0.5 + radial * 0.031, width * 0.79, depth * 1.19, ink),
          Bevel(end, width * 0.43, depth * 0.69, silver),
        ], view, live)
      strip([base, mid + depth, end], [.zero, width * 0.39, .zero], C(0.51, 0.87, 1, live), 1)
      let gleam = sin(.pi * lock)
      if gleam > 0.01 { arcLight(mid + depth, view, 0.43, C(0.28, 0.83, 1, live * gleam)) }
    }
  }
}
