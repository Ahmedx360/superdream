import simd

// The script can wait at the lip of contact. Keep the loose snow moving
// on display ticks, but release the packed core only on the real HP edge.
private struct RimeDrift {
  let t, h, live: Float
  let clock: MoveTimeline
  let missed: Bool
  var held: Float { 1 - smooth(t, 216, 262) }
  var breath: Float { held * (1 - smooth(h, 0, 12)) }
  var close: Float { smooth(h, 0, 5) }

  init(_ b: BattleBeat) {
    t = b.performanceAge
    live = b.running
    missed = b.missed
    // On a dodge, finish the roll before apply blends back to idle.
    h = b.missed ? min(37, max(0, (t - 65) * 1.23)) : b.impact
    clock = MoveTimeline(age: t, hit: h)
  }

  func arc(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // The first dip and intake follow Spheal's breath. Tip the chin up to
  // loft the flakes, take a shorter breath, then shake out the last dust.
  func powder(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      let dip = clock.envelope(.announce, 2, 13, 16, 30) * breath
      let fill = clock.envelope(.announce, 15, 40, 48, 58) * breath
      let puff = clock.envelope(.announce, 49, 60, 71, 113) * breath
      let sip = clock.envelope(.announce, 98, 118, 123, 137) * breath
      let blow = smooth(t, 122, 140) * breath
      let nod = clock.envelope(.hit, 0, 5, 6, 15)
      let settle = clock.envelope(.hit, 17, 24, 25, 35)
      p.position.y = -0.12 * fill + 0.13 * puff - 0.06 * sip + 0.08 * blow - 0.09 * nod
      p.tilt = 0.18 * dip - 0.16 * fill - 0.09 * puff + 0.14 * sip - 0.11 * blow
      p.tilt += 0.18 * nod - 0.06 * settle
      p.yaw = 0.15 * fill - 0.18 * puff + 0.12 * blow
      p.action.x = 0.21 * dip + 0.12 * sip + 0.15 * nod
      p.action.y = 0.52 * fill + 0.78 * puff + 0.65 * blow
      p.lift = 0.06 * arc(t, 48, 82) * breath
    } else {
      let squint = smooth(t, 93, 149) * breath
      let tuck = clock.envelope(.hit, 4, 8, 11, 24)
      let shake = sin((h - 10) * 0.71) * clock.envelope(.hit, 10, 14, 16, 31)
      p.position.y = -0.06 * squint - 0.15 * tuck
      p.tilt = -0.095 * squint + 0.23 * tuck - 0.08 * arc(h, 17, 31)
      p.action.x = 0.09 * squint + 0.25 * tuck
      p.action.z = 0.075 * shake
      p.yaw = -0.14 * squint + 0.23 * shake
      p.flash = 0.20 * clock.envelope(.hit, 4, 6, 7, 13)
    }
    return p
  }

  func draught(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      // Open one shoulder, step across, then screw the heel down.
      let turn = clock.envelope(.announce, 5, 41, 48, 72) * breath
      let step = arc(t, 43, 71) * breath
      let plant = clock.envelope(.announce, 64, 72, 75, 93) * breath
      let push = smooth(t, 55, 78) * breath
      let sweep = smooth(t, 94, 184) * push
      let cut = clock.envelope(.hit, 0, 4, 5, 16)
      let reset = arc(h, 10, 27)
      p.position = V2(0.15 * turn - 0.11 * push, -0.16 * turn + 0.20 * push + 0.07 * cut)
      p.tilt = -0.13 * turn + 0.16 * push + 0.11 * cut - 0.10 * reset
      p.yaw = 0.47 * turn - 0.32 * push + 0.49 * sweep - 0.24 * cut
      p.action.x = 0.14 * turn + 0.22 * plant + 0.09 * push + 0.12 * arc(h, 24, 33)
      p.action.y = 0.53 * push + 0.32 * cut
      p.action.z = 0.12 * turn - 0.17 * push + 0.15 * sweep
      p.lift = 0.12 * step + 0.067 * reset
    } else {
      // Lean into the front. Feet go first, shoulders lag behind,
      // then one planted foot arrests the slide and turns the body.
      let lean = smooth(t, 86, 161) * held * (1 - smooth(h, 5, 13))
      let slip = clock.envelope(.hit, 5, 14, 17, 35)
      let catchFoot = clock.envelope(.hit, 12, 16, 18, 26)
      p.position = V2(0.16 * slip, 0.074 * lean - 0.40 * slip)
      p.tilt = 0.18 * lean + 0.18 * arc(h, 5, 14) - 0.22 * catchFoot
      p.yaw = 0.11 * lean - 0.41 * slip + 0.15 * catchFoot
      p.action.z = -0.10 * lean + 0.22 * slip
      p.action.x = 0.08 * lean + 0.23 * catchFoot
      p.lift = 0.05 * arc(h, 6, 14) + 0.085 * arc(h, 20, 33)
      p.flash = 0.17 * clock.envelope(.hit, 5, 7, 8, 14)
    }
    return p
  }

  var shell: Float {
    let pack = smooth(t, 24, 68) * held
    return (pack + (1 - pack) * smooth(h, 0, 4)) * (1 - smooth(h, 9, 20))
  }

  func wheel(_ casting: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if casting {
      let crouch = clock.envelope(.announce, 2, 26, 36, 68) * breath
      let edge = arc(t, 36, 199) * held * (1 - smooth(h, 0, 6))
      let run = smooth(t, 53, 211) * held
      let u = min(1, max(0, h / 6))
      let bite = missed ? 0 : clock.envelope(.hit, 6, 8, 9, 12)
      let back = min(1, max(0, (h - 9) / 18))
      let toss = 4 * back * (1 - back)
      let land = clock.envelope(.hit, 24, 28, 29, 37)
      let lead = 0.96 * run - 0.19 * crouch
      let drive = u * (1 - run + run * u)
      let roll = lead + (1.61 - lead) * drive
      p.position.y = roll * (1 - back) + 0.07 * bite - 0.085 * land
      p.position.x = -0.26 * edge + 0.18 * toss
      // Fold the snout and tail inside the inscribed sphere before it closes.
      p.scale = 1 - 0.68 * shell
      p.tilt = 0.19 * crouch + 0.13 * shell - 0.36 * toss + 0.14 * land
      p.yaw = -0.28 * edge + 0.37 * toss
      p.action.x = 0.24 * crouch + 0.14 * shell + 0.16 * bite + 0.21 * land
      p.action.y = 0.39 * toss
      p.action.z = -0.22 * edge + 0.12 * toss
      p.lift = 0.32 * shell + 0.10 * arc(t, 23, 66) * breath + 0.41 * toss
    } else {
      let jolt = clock.envelope(.hit, 6, 8, 9, 14)
      let fly = arc(h, 7, 19)
      let skid = clock.envelope(.hit, 6, 16, 20, 36)
      let land = clock.envelope(.hit, 16, 20, 21, 27)
      p.position = V2(-0.09, -0.46) * skid
      p.lift = 0.24 * fly + 0.08 * arc(h, 23, 34)
      p.tilt = -0.26 * fly + 0.15 * land
      p.yaw = 0.30 * skid - 0.13 * land
      p.action.x = 0.25 * jolt + 0.20 * land
      p.action.z = 0.16 * fly
      p.flash = 0.31 * jolt
    }
    return p
  }
}

extension BattleBeat {
  func poseRimeDrift(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let cue = RimeDrift(self)
    let step: Pose
    switch move {
    case .powderSnow: step = cue.powder(casting)
    case .icyWind: step = cue.draught(casting)
    case .iceBall: step = cue.wheel(casting)
    default: return false
    }
    let cross = V2(-forward.y, forward.x) * side
    p.position += forward * step.position.y + cross * step.position.x
    p.tilt += step.tilt
    p.yaw += side * step.yaw
    p.action += SIMD4(step.action.x, step.action.y, side * step.action.z, 0)
    p.lift += step.lift + 0.34 * abs(sin(step.tilt)) * step.scale + 0.14 * abs(step.action.z)
    p.scale *= step.scale
    p.flash += step.flash
    if knockout && !casting && impact >= 0 {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  // Three diameters in one tilted plane. The plane nods independently
  // of the spin, so flakes narrow edge-on as they settle in depth.
  private mutating func rimeStar(
    _ p: V, _ view: V, _ phase: Float, _ size: Float, _ alpha: Float, settle: Float = 0
  ) {
    let right = normalize(cross(V(0, 1, 0), view))
    let flutter = 1.22 * sin(phase * 0.71)
    let tilt = flutter * (1 - settle) - acos(view.y) * settle
    let normal = simd_quatf(angle: tilt, axis: right).act(view)
    let vertical = cross(normal, right)
    let white = C(0.97, 1, 1, alpha)
    let blue = C(0.51, 0.84, 1, alpha * 0.85)
    for i in 0..<3 {
      let a = phase + Float(i) * .pi / 3
      let ray = (right * cos(a) + vertical * sin(a)) * size
      let width = cross(normal, ray) * 0.16
      quad(p - ray, p - width, p + ray, p + width, blue, white)
    }
  }

  mutating func rimePowder(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let c = RimeDrift(b)
    guard c.h < 34 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let mouth = root + up * 0.70 + axis * 0.39
    let seed = c.clock.envelope(.announce, 25, 46, 53, 66) * c.breath
    if seed > 0 {
      rimeStar(mouth + axis * 0.10, view, c.live * 0.06, 0.086 * seed, seed)
    }
    let flow = smooth(c.t, 51, 64) * c.held
    let reach = smooth(c.t, 53, 143) * c.held
    let force = flow + (1 - flow) * c.close
    guard force > 0 else { return }
    // Stagger the two exhalations. The fine grains carry on through
    // the pause, but the large plates crest in separate folds.
    let lull = c.clock.envelope(.announce, 102, 118, 123, 148) * (1 - c.close)
    let drift = c.live - max(0, c.h - 25)
    // Use fewer, larger crystals. A shallow curl of vapour binds each
    // breath together, folding under the chin when the defender ducks.
    let mist = force * (1 - 0.86 * lull) * (1 - smooth(c.h, 4, 17))
    if mist > 0.01 {
      let top = 0.87 * reach + (1 - 0.87 * reach) * c.close
      let start = top * (0.16 + 0.63 * c.close)
      let right = normalize(cross(up, view))
      var wisp = [V]()
      var span = [V]()
      for j in 0...12 {
        let s = Float(j) / 12
        let u = start + s * (top - start)
        let curl = 6.8 * u - 0.094 * drift
        let r = sin(.pi * s) * mist
        let wave = up * (0.32 + 0.084 * sin(curl)) + across * (0.14 * cos(curl))
        let crest = mouth + (target - mouth) * u + wave * (4 * u * (1 - u))
        wisp.append(crest + up * (0.18 * u) - axis * (0.20 * c.close))
        span.append((up + 0.26 * right * cos(curl)) * ((0.061 + 0.14 * u) * r))
      }
      strip(wisp, span, C(0.46, 0.84, 1, 0.42 * mist), 1)
    }
    for i in 0..<23 {
      let n = Float(i)
      let seed = n * 2.39996
      let plate = i % 4 == 0
      let phase = n * 0.618 + drift * (plate ? 0.012 : 0.018)
      let u = phase - floor(phase)
      let fade = smooth(u, 0, 0.13) * (1 - smooth(u, 0.80, 1))
      let alpha = fade * force * (1 - smooth(c.h, 14 + n * 0.25, 33))
      guard alpha > 0.015 else { continue }
      let travel = (0.12 + 0.88 * reach) * u
      let catchUp = smooth(c.h, 0, 7 + 4 * cos(seed))
      let along = travel + (0.93 + 0.24 * cos(seed) - travel) * catchUp
      let curl = seed + u * 4.2 + 0.025 * drift
      let spread = (0.08 + 0.47 * along) * sin(curl)
      let loft = (0.32 + 0.31 * cos(seed)) * sin(.pi * along)
      var point = mouth + (target - axis * 0.067 - mouth) * along + across * spread
      point.y += loft + 0.30 * along + 0.24 * along * cos(curl)
      point.y += 0.31 * catchUp * sin(seed)
      let fall = smooth(c.h, 7 + 3 * sin(seed), 23 + 6 * cos(seed))
      point.y += (0.04 - point.y) * fall
      if plate {
        let spin = seed + (c.live - max(0, c.h - 23)) * 0.047
        let size = 0.089 + 0.05 * u + 0.056 * c.arc(c.h, 2, 14)
        let weight = alpha * (1 - lull)
        arcLight(point, view, size * 1.32, C(0.29, 0.74, 1, 0.27 * weight))
        rimeStar(point, view, spin, size, weight, settle: smooth(fall, 0.53, 1))
      } else {
        let r = (0.012 + 0.011 * u) * (1 - 0.38 * lull)
        let x = normalize(cross(up, view)) * r
        let y = up * r
        quad(
          point - x, point + y, point + x, point - y,
          C(0.82, 0.93, 1, alpha), C(0.59, 0.82, 1, alpha * 0.63))
      }
    }
    if c.h > 9 && !c.missed {
      let dust = c.clock.envelope(.hit, 9, 19, 20, 33)
      bend(axis, C(V(target.x, 0, target.z), 0.22 * dust))
    }
  }

  mutating func rimeWind(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    let c = RimeDrift(b)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let feed = smooth(c.t, 48, 76) * c.held
    let power = (feed + (1 - feed) * c.close) * (1 - smooth(c.h, 8, 24))
    guard power > 0 else { return }
    let from = V(root.x, 0, root.z) + axis * 0.33
    let toe = V(target.x, 0, target.z)
    let span = dot(toe - from, axis)
    let reach = smooth(c.t, 60, 169) * c.held
    let front = (span - 0.52) * reach
    let run = front + (span - front) * c.close + 0.71 * smooth(c.h, 5, 15)
    let release = smooth(c.h, 3, 21)
    let frontPoint = from + axis * run
    let wake = max(0, run - 1.55 * (1 - release))
    let sweep = sin(c.live * 0.055)
    bend(
      axis, C(frontPoint, 0.68 * power),
      C(from + axis * (0.5 * (run + wake)) + across * (0.22 * sweep), 0.39 * power))

    // A shallow fan of ground frost travels under the higher, slower curl.
    // Draw the widths across the grass so it stays broad looking up the lane.
    for bank in [-1, 1] {
      let side = Float(bank)
      var floorPath = [V]()
      var spread = [V]()
      for j in 0...12 {
        let u = Float(j) / 12
        let drift = sin(5 * u - c.live * 0.09 + side)
        let x = wake + (run - wake) * u
        let z = side * (0.08 + 0.28 * u * u) + 0.09 * drift
        floorPath.append(from + axis * x + across * z + up * (0.056 + 0.022 * drift))
        spread.append(across * ((0.18 + 0.19 * u) * sin(.pi * u)))
      }
      strip(floorPath, spread, C(0.25, 0.68, 0.98, 0.27 * power * smooth(run, 0, 0.5)), 1)
    }

    // The outer streams bank around the ankles while the middle one
    // crests above them. Advect the sleet along the same rolling front.
    for lane in -1...1 {
      let k = Float(lane)
      let high = 1 - abs(k)
      let wave = c.live * (0.094 + 0.013 * k) + k * 2.1
      let head = run + 0.13 * sin(wave) - 0.14 * high
      let length = min(max(0, head + 0.22), 1.56 + 0.28 * k)
      let flow = power * smooth(length, 0, 0.43)
      guard flow > 0 else { continue }
      var points = [V]()
      var widths = [V]()
      for j in 0...18 {
        let u = Float(j) / 18
        let crest = smooth(u, 0.58, 1)
        let curl = crest * (3.7 + 0.57 * k + 0.31 * sin(wave))
        let ripple = sin(wave - 7 * u)
        let bank = 0.14 + 0.10 * high + 0.035 * k
        let y = 0.12 + 0.13 * high + 0.043 * ripple + bank * (1 - cos(curl))
        let x = head - length * (1 - smooth(u, 0, 0.78)) * (1 - 0.84 * release)
        let z = k * (0.21 + 0.19 * u + 0.14 * crest) + 0.13 * ripple + 0.11 * sweep
        points.append(from + axis * (x + bank * sin(curl)) + across * z + up * y)
        let normal = up * cos(curl) - axis * sin(curl) + across * (0.47 * k + 0.28 * ripple)
        widths.append(normal * ((0.063 + 0.024 * high) * sin(.pi * u) * flow))
      }
      strip(points, widths, C(0.40, 0.81, 1, (0.51 + 0.12 * high) * flow), 1)
      for i in 0..<3 {
        let phase = (0.031 + 0.005 * k) * c.live + Float(i) / 3 + 0.32 * k
        let u = phase - floor(phase)
        let j = Int(u * 18)
        let d = points[j + 1] - points[j]
        let p = points[j] + d * (18 * u - Float(j)) + up * 0.042
        let tip = d * (0.72 * sin(.pi * u))
        let w = widths[j] * 0.32
        quad(p - tip, p - w, p + tip, p + w, C(0.27, 0.63, 0.93, flow * 0.4), C(0.9, 1, 1, flow))
      }
    }
  }

  mutating func rimeWheel(_ b: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    let c = RimeDrift(b)
    let up = V(0, 1, 0)
    let axle = cross(up, axis)
    let pack = c.shell
    let s = c.h - 6
    let bite = c.missed ? 0 : c.clock.envelope(.hit, 6, 8, 9, 12)
    let travel = c.wheel(true).position
    let ground = V(root.x, 0, root.z)
    let origin = ground + axle * (travel.x * b.side) - axis * travel.y
    let mark = origin + up * 0.49 + axis * 2.15
    let split = smooth(s, 1, 10)
    let ice = pack * (1 - smooth(s, 3, 13))
    if ice > 0.001 {
      // Pin the ice to the takeoff point as the fighter springs back out.
      let pin = c.missed ? 0 : smooth(s, 2, 4)
      let center = ground + (origin + axis * 1.61 - ground) * pin
      let radius: Float = s >= 0 ? 0.55 : 0.55 * smooth(pack, 0, 0.92)
      let hub = center + axis * 0.05 + up * (0.55 - 0.038 * bite)
      let first = vertices.count
      let drive = smooth(c.t, 43, 172)
      let turn = min(1, max(0, c.h / 6))
      let spin = 0.066 * max(0, c.live - 10) * drive + 1.21 * turn * turn
      // Latitude bands alternate by half a cut. Use the same corners
      // for the glass skin and the submerged blue fracture planes.
      func ring(_ j: Int, _ k: Int) -> V {
        if abs(k) == 3 { return axle * (Float(k.signum()) * radius) }
        let a = spin + Float(2 * j + k) * .pi / 10
        let latitude = Float(k) * .pi / 6
        let rim = up * (cos(a) * (1 - 0.075 * bite)) + axis * (sin(a) * (1 - 0.13 * bite))
        return (rim * cos(latitude) + axle * (sin(latitude) * (1 + 0.09 * bite))) * radius
      }
      let sun = normalize(up - axis * 0.41 + view * 0.42)
      let halfLight = normalize(up + view * 1.8)
      for j in 0..<10 {
        for k in -3...2 {
          let a = ring(j, k)
          let d = ring(j, k + 1)
          let corners = [a, ring(j + 1, k), d, ring(j - 1, k + 1)]
          for i in 0...1 {
            if (k == -3 && i == 0) || (k == 2 && i == 1) { continue }
            let x = corners[i * 2]
            let y = corners[i * 2 + 1]
            let z = corners[2 - i * 2]
            let n = normalize(cross(y - x, z - x))
            let normal = dot(n, x) < 0 ? -n : n
            let facing = dot(normal, view)
            guard facing > 0 else { continue }
            let light = max(0, dot(normal, sun))
            let gleam = pow(max(0, dot(normal, halfLight)), 22)
            let rim = (1 - facing) * (1 - facing)
            let tint = V(0.075, 0.31, 0.59) + V(0.47, 0.49, 0.38) * light
            let shine = gleam * 0.65 + rim * 0.39 + bite * max(0, dot(normal, axis)) * 0.36
            let color = C(tint + V(repeating: shine), (0.51 + 0.31 * rim) * ice)
            let plate = hub + normal * (split * 0.29) + up * (0.13 * split)
            let edge = C(0.81, 0.97, 1, (0.72 + 0.22 * bite) * ice)
            if (j + k + i) % 3 == 0 {
              let deep = C(0.09, 0.49, 0.85, 0.46 * ice)
              vertices.append(Vertex(position: plate + x * 0.94, color: deep))
              vertices.append(Vertex(position: plate + y * 0.76, color: edge))
              vertices.append(Vertex(position: plate + z * 0.89, color: deep))
              let fork = plate + (x + y + z) / 3
              let cut = (z - y) * (0.022 + 0.025 * bite)
              quad(plate + x, fork - cut, plate + (y + z) * 0.5, fork + cut, edge, deep)
            }
            vertices.append(Vertex(position: plate + x, color: color))
            vertices.append(Vertex(position: plate + y, color: (j + i) % 4 == 0 ? edge : color))
            vertices.append(Vertex(position: plate + z, color: color))
          }
        }
      }
      anchorPlates(from: first, at: center)
    }

    // The two ridges of packed snow bow out behind the wheel. On braking
    // the wake catches up and squeezes out to either side of the tread.
    let snow = smooth(c.t, 42, 92) * c.held * (1 - smooth(s, 1, 9))
    if snow > 0 {
      let brake = smooth(s, -2, 6)
      let tread = ground + (origin + axis * 1.61 - ground) * brake
      // The crouch compresses snow, but leaves no track behind the
      // starting mark. Loose chips follow the same tread as the ridges.
      let advance = max(0, dot(tread - origin, axis))
      let shear = smooth(advance, 0, 0.41)
      let wake = min(advance, 0.58) * (1 - 0.72 * brake)
      bend(axis, C(tread, snow * (0.38 * shear + 0.44 * bite)))
      for side: Float in [-1, 1] {
        var path = [V]()
        var widths = [V]()
        for j in 0...12 {
          let u = Float(j) / 12
          let lag = (1 - u) * wake
          let fan = 0.16 + 0.27 * (1 - u * u) * shear + 0.31 * brake
          let bank = axle * (side * fan - b.side * 0.21 * lag * lag)
          let rise = 0.055 + 0.13 * u * u + 0.05 * sin(.pi * u)
          path.append(tread - axis * lag + bank + up * rise)
          widths.append((up + axle * side) * (0.079 * sin(.pi * u) * snow))
        }
        strip(path, widths, C(0.55, 0.87, 1, snow * 0.63 * shear), 1)
        for i in 0..<4 {
          let phase = c.live * 0.064 + Float(i) * 0.25 + side * 0.07
          let u = phase - floor(phase)
          let spread = 0.13 + 0.48 * u
          let drift = wake * (0.46 + Float(i) * 0.18) * u
          let hop = (0.09 + Float(i) * 0.035) * 4 * u * (1 - u)
          let out = axle * (side * spread) - axis * drift
          let point = tread + out + up * (0.033 + hop)
          let cut = 0.03 * sin(.pi * u) * snow
          let ray = out * (cut / spread)
          let chip = up * cut
          quad(
            point - ray, point - chip, point + ray, point + chip,
            C(0.24, 0.50, 0.68, snow), C(0.93, 1, 1, snow))
        }
      }
    }
    guard !c.missed, s >= 0, s < 24 else { return }
    if s < 11 {
      illuminate(Impact(source: C(mark, s + 1), impulse: C(axis, 0.46), tint: C(0.48, 0.84, 1, 1)))
    }
    for i in 0..<7 {
      let n = Float(i)
      let a = 2.40 * n
      let u = min(1, s / (14 + n * 1.5))
      let out = axle * cos(a) + axis * (0.42 * sin(a))
      let height = 0.49 * (1 - u) + (0.66 + 0.34 * sin(a)) * 4 * u * (1 - u)
      let point = mark + out * (0.22 + 0.73 * u) + up * (height - 0.49)
      let size = 0.125 * (1 - smooth(u, 0.58, 1))
      let ray = (axis * sin(a + s * 0.41) + up * cos(a + s * 0.41)) * size
      let cut = (axle + cross(view, ray) * 5) * (size * 0.46)
      quad(
        point - ray, point - cut, point + ray, point + cut, C(0.21, 0.61, 0.95, 0.78),
        C(0.98, 1, 1, 1))
    }
  }
}
