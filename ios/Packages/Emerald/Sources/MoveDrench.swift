import simd

// Keep the last stretch of open water for the HP edge. An early result
// needs a longer crossing, but the splash and both bodies share its end.
private struct Drench {
  let pump: Bool
  let side, age, hit, hold, crossing, clocked, strain: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "hydro pump": pump = true
    case "surf": pump = false
    default: return nil
    }
    side = beat.side
    // Leave the first part of the line to the actors. Compress only the
    // planned approach, keeping Surf's ripe age (150) and recovery intact.
    let a = beat.performanceAge
    let compact = !pump && beat.planned && !beat.missed && a < 150
    age = compact ? max(0, (a - 48) * (150 / 102)) : a
    clocked = beat.running
    strain = beat.strain
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    hold = 1 - smooth(age, 225, 263)
    let ready = smooth(age, 43, pump ? 94 : 132) * hold
    crossing = (pump ? 2 : 3) + (4 * (1 - ready)).rounded()
  }

  var time: Float { clocked }
  var crash: Float { hit - crossing }
  var rush: Float { smooth(hit, 0, crossing) }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }

  func arc(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  // x is the rig's local +X, y is travel towards the other fighter.
  // Pivot over the loaded paw before leaving the ground. Field applies
  // compression and bank before pitch, and widens the pads on the downbeat.
  func supported(_ p: Pose, _ air: Float) -> Pose {
    var body = p
    let tilt = sin(p.tilt)
    let heel = max(0.34 * tilt, -0.42 * tilt) + 0.24 * abs(sin(p.action.z))
    body.lift = max(air, heel * (1 + 0.31 * p.action.x))
    return body
  }

  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let wait = hold * (1 - rush)
    if pump {
      // Draw low, open the throat and plant. Each pressure maximum at
      // the muzzle kicks the shoulder back before it travels down the jet.
      let dip = clock.envelope(.announce, 3, 22, 24, 40) * wait
      let fill = clock.envelope(.announce, 18, 46, 48, 62) * wait
      let set = clock.envelope(.announce, 47, 56, 57, 66) * wait
      let drive = smooth(age, 54, 67) * wait + rush * (1 - smooth(crash, 8, 17))
      let kick = clock.envelope(.announce, 56, 64, 64, 81) * wait
      let skid = smooth(age, 55, 86) * wait + rush * (1 - smooth(hit, 16, 30))
      let pulse = cos(pumpPhase) * drive
      let thrust = clock.envelope(.hit, 0, crossing, crossing + 1, crossing + 8)
      let release = clock.envelope(.hit, 10, 16, 17, 24)
      let step = arc(hit, 16, 30)
      let land = clock.envelope(.hit, 28, 31, 32, 37)
      p.position.y = -0.15 * fill + 0.105 * set - 0.284 * skid - 0.018 * pulse
      p.position.y += -0.064 * kick + 0.068 * thrust - 0.07 * release
      p.position.x = side * (0.064 * dip - 0.044 * skid + 0.053 * step)
      p.tilt = 0.132 * dip - 0.167 * fill + 0.076 * set - 0.128 * kick
      p.tilt += 0.043 * drive - 0.024 * pulse + 0.065 * thrust - 0.14 * release + 0.104 * land
      p.yaw = side * (0.24 * dip - 0.09 * fill + 0.03 * pulse - 0.134 * step)
      p.action.x = 0.19 * dip + 0.124 * set + 0.094 * drive + 0.033 * pulse + 0.16 * land
      p.action.y = 0.66 * fill + 0.23 * drive
      p.action.z = side * (0.07 * fill - 0.055 * kick + 0.031 * pulse - 0.087 * step)
      p.flash = 0.11 * set + 0.085 * thrust
      return supported(p, 0.129 * step)
    }

    // Sink into the trough, bank up the back, then push the crest away
    // with both feet. The little hop on the return clears the backwash.
    let low = clock.envelope(.announce, 4, 26, 29, 48) * wait
    let ride = clock.envelope(.announce, 23, 61, 66, 97) * wait
    let carve = clock.envelope(.announce, 51, 77, 79, 95) * wait
    let plant = clock.envelope(.announce, 88, 98, 100, 116) * wait
    let glide = smooth(age, 28, 83) * wait + rush * (1 - smooth(hit, 12, 29))
    let sway = sin((time - 87) * 0.115) * glide
    let heave = clock.envelope(.hit, 0, crossing, crossing + 1, 15)
    let hop = arc(hit, 13, 29)
    let catchFoot = clock.envelope(.hit, 26, 29, 30, 37)
    let dismount = smooth(age, 66, 98) * wait + rush * (1 - smooth(hit, 12, 29))
    p.position = V2(
      0.11 * low - 0.17 * ride + 0.084 * carve + 0.042 * sway,
      -0.13 * low + 0.31 * glide + 0.079 * carve + 0.16 * heave - 0.42 * dismount)
    p.position.x *= side
    p.tilt = 0.16 * low - 0.18 * ride + 0.235 * carve + 0.10 * plant
    p.tilt += 0.041 * glide + 0.114 * heave - 0.14 * hop + 0.09 * catchFoot
    p.yaw = side * (-0.43 * low + 0.49 * ride - 0.27 * carve + 0.08 * sway - 0.19 * heave)
    p.action.x = 0.24 * low + 0.21 * plant + 0.054 * glide + 0.14 * heave + 0.12 * catchFoot
    p.action.y = 0.74 * ride + 0.32 * carve
    p.action.z = side * (-0.085 * low + 0.21 * ride - 0.205 * carve + 0.047 * sway - 0.11 * heave)
    return supported(p, 0.32 * ride + 0.14 * carve + 0.10 * hop)
  }

  var pumpPhase: Float { (time - 60) * 0.46 }

  func receiver(_ h: Float) -> Pose {
    let t = h - crossing
    let blows = MoveTimeline(age: age, hit: t)
    let brace = smooth(age, 54, 109) * hold * (1 - smooth(t, 0, 5))
    let home = knockout ? 0 : smooth(h, 24, 35)
    let step = 4 * home * (1 - home)
    let heel = knockout ? 0 : arc(h, 33, 37)
    var p = Pose(position: .zero, yaw: 0)
    var air: Float
    if pump {
      // Chest catches first. A second ram turns the shoulders while the
      // back pads are still dragging. Let the forefeet slap down last.
      let snap = blows.envelope(.hit, 0, 2, 3, 8)
      let ram = blows.envelope(.hit, 5, 8, 9, 16)
      let skid = min(1, max(0, t / 17))
      let stop = blows.envelope(.hit, 13, 17, 18, 23)
      let push = 0.51 * skid * (2 - skid) + 0.155 * smooth(t, 5, 13)
      p.position = V2(0.117 * ram - 0.055 * snap, -push * (1 - home))
      p.tilt = -0.298 * snap - 0.236 * ram + 0.14 * stop
      p.yaw = -0.117 * snap + 0.29 * ram - 0.082 * stop
      p.action.x = 0.201 * snap + 0.095 * ram + 0.192 * stop
      p.action.z = 0.11 * snap - 0.153 * ram
      p.flash = 0.41 * snap + 0.21 * ram
      air = 0.151 * arc(t, 0, 10)
    } else {
      // Fold over the lip, roll sideways off the foam, land with the
      // falling sheet. The outside foot stays swept out during the slide.
      let tuck = blows.envelope(.hit, 0, 2, 2, 6)
      let roll = arc(t, 2, 16)
      let drop = blows.envelope(.hit, 13, 16, 17, 22)
      let ride = min(1, max(0, (t - 1) / 17))
      let push = ride * (1.25 - 0.57 * ride) + 0.056 * smooth(t, 15, 19)
      p.position = V2(-0.214 * roll - 0.109 * drop, -push * (1 - home))
      p.tilt = 0.164 * tuck - 0.37 * roll + 0.135 * drop
      p.yaw = -0.15 * tuck + 0.44 * roll + 0.125 * drop
      p.action.x = 0.235 * tuck + 0.26 * drop
      p.action.z = 0.28 * roll - 0.077 * drop
      p.flash = 0.39 * tuck + 0.093 * drop
      air = 0.48 * roll + 0.076 * tuck
    }
    p.position.x *= side
    p.yaw = side * (p.yaw - 0.147 * step)
    p.action.z *= side
    p.tilt += (pump ? 0.046 : -0.073) * brace - 0.092 * step + 0.07 * heel
    p.action.x += 0.092 * brace + 0.116 * heel
    p = supported(p, air + 0.133 * step)
    if knockout {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseDrench(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let water = Drench(self) else { return false }
    if missed && !casting { return true }
    let d = casting ? water.caster() : water.receiver(water.hit)
    p.position += V2(forward.y, -forward.x) * d.position.x + forward * d.position.y
    p.lift += d.lift
    p.tilt += d.tilt
    p.yaw += d.yaw
    p.action += d.action
    p.flash += d.flash
    p.scale *= d.scale
    return true
  }
}

private struct DrenchLight {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  let view, halfway: V

  init(_ view: V) {
    self.view = view
    let sum = view + V(0.387, 0.816, -0.43)
    halfway = length_squared(sum) > 0.0001 ? normalize(sum) : V(0, 1, 0)
  }

  // Dark water seen head-on, a band of green under the surface and an
  // almost white sky at grazing angles. Foam catches light on both sides.
  func shade(_ normal: V, _ stream: Float, _ foam: Float, _ alpha: Float) -> C {
    let rim = 1 - smooth(abs(dot(normal, view)), 0, 0.63)
    let sky = smooth(normal.y, -0.12, 0.93)
    let gleam = smooth(dot(normal, halfway), 0.91, 0.993)
    let blue = V(0.004, 0.057, 0.41) + V(0.016, 0.315, 0.44) * stream
    let surface = V(0.038, 0.26, 0.22) * sky + V(0.06, 0.36, 0.18) * max(rim, -normal.y)
    let white = V(0.64, 0.94, 1) + V(0.36, 0.06, 0) * sky
    let water = blue + surface
    let color = water + (white - water) * foam + V(0.85, 0.67, 0.31) * gleam
    return C(simd_min(color, V(repeating: 1)), alpha)
  }
}

extension BattleInk {
  mutating func drawDrench(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Drench(beat) else { return false }
    guard !beat.missed, m.hit < 37, m.hit > 0 || (m.age > 5 && m.hold > 0) else { return true }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let light = DrenchLight(view)
    let cast = m.caster()
    let base = root - axis * cast.position.y - flank * cast.position.x - up * cast.lift

    // BattleInk.update supplies the pitched, uncompressed .52 socket.
    // Undo that exact transform, including Encounter's rounded facing, so
    // the impact light and each detached parcel stay where they were born.
    func offset(_ p: Pose) -> V {
      let yaw = (beat.side > 0 ? -0.927 : 2.215) + p.yaw
      let chest = V(sin(yaw), 0, cos(yaw)) * sin(p.tilt) + up * cos(p.tilt)
      let delta = -axis * p.position.y - flank * p.position.x + up * p.lift
      return delta + chest * (0.52 * p.scale)
    }
    let foot = target - offset(m.receiver(m.hit))
    let reach = axis * (m.side > 0 ? 0.53 : 0.30)
    let mark = foot + offset(m.receiver(m.crossing)) - reach
    let tint = m.pump ? C(0.036, 0.52, 1, 1) : C(0.012, 0.71, 0.86, 1)
    if m.crash >= 0 {
      let dir = normalize(axis - up * (m.pump ? 0.16 : 0.81))
      illuminate(
        Impact(source: C(mark, m.crash + 1), impulse: C(dir, m.pump ? 1.17 : 1.31), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    if m.pump {
      // The aquatic lip used by Water Gun, widened through the intake.
      // Root already contains the skid, the weight shift and the lift.
      let lip = V(0, 0.448 * (1 - cast.action.x), 0.617 * (1 + 0.31 * cast.action.x))
      let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
      let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
      let yaw = simd_quatf(angle: (m.side > 0 ? 2.215 : -0.927) + cast.yaw, axis: up)
      let mouth = root + (yaw * pitch * bank).act(lip)
      let second = foot + offset(m.receiver(m.crossing + 6)) - reach
      hydroPump(m, mouth, target - reach, mark, second, axis, light)
    } else {
      surf(m, base, mark, axis, light)
    }
    return true
  }

  // Ink tests against the actors but does not write depth. Keep the near
  // skin of each volume. The poles of a droplet have only one triangle.
  private mutating func wetFace(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ view: V, both: Bool = false) {
    guard b.position != c.position else { return }
    let n = cross(b.position - a.position, c.position - a.position)
    guard both || dot(n, view) > 0 else { return }
    vertices.append(a)
    vertices.append(b)
    vertices.append(c)
  }

  // Connect cross sections in a frame perpendicular to the flow.
  private mutating func waterSkin(
    _ direction: V, _ light: DrenchLight, rows: Int, sides: Int,
    sample: (Float, Float, V) -> Vertex
  ) {
    let z = normalize(direction)
    let x = normalize(cross(abs(z.y) < 0.96 ? V(0, 1, 0) : V(1, 0, 0), z))
    let y = cross(z, x)
    let circle = (0..<sides).map { j -> (Float, V) in
      let a = Float(j) * (2 * .pi / Float(sides))
      return (a, x * cos(a) + y * sin(a))
    }
    var row = circle.map { sample(0, $0.0, $0.1) }
    for i in 1...rows {
      let u = Float(i) / Float(rows)
      let first = row[0]
      var prior = first
      row[0] = sample(u, 0, x)
      for j in 1...sides {
        let last = j == sides ? first : row[j]
        let v = j == sides ? row[0] : sample(u, circle[j].0, circle[j].1)
        wetFace(prior, last, v, light.view)
        wetFace(prior, v, row[j - 1], light.view)
        prior = last
        if j < sides { row[j] = v }
      }
    }
  }

  private mutating func bead(
    _ center: V, _ velocity: V, _ radius: Float, _ stretch: Float, _ light: DrenchLight,
    foam: Float = 0.14
  ) {
    guard radius > 0.002, length_squared(velocity) > 0.000001 else { return }
    let z = normalize(velocity)
    let span = z * stretch
    waterSkin(z, light, rows: 4, sides: 6) { u, _, radial in
      let h = 2 * u - 1
      let r = sqrt(1 - h * h)
      let offset = span * h + radial * (r * (1 + 0.21 * h))
      let n = normalize(radial * r + z * (h / stretch))
      let color = light.shade(n, 0.64, foam + (1 - foam) * smooth(h, 0.12, 0.88), 0.96)
      return Vertex(position: center + offset * radius, color: color)
    }
  }
}

extension BattleInk {
  private mutating func hydroPump(
    _ m: Drench, _ lip: V, _ face: V, _ mark: V, _ second: V, _ axis: V, _ light: DrenchLight
  ) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let t = m.time
    let h = m.crash
    let draw = m.clock.envelope(.announce, 6, 31, 45, 63) * (1 - m.rush)
    let charge = smooth(m.age, 16, 53) * m.hold
    let flow = (charge + (1 - charge) * m.rush) * (1 - smooth(h, 9, 16))
    let fire = smooth(m.age, 52, 74) * 0.74 + smooth(m.age, 65, 133) * 0.26
    let reach = fire * m.hold * (1 - m.rush) + m.rush
    let cut = smooth(h, 6, 16)
    let phase = m.pumpPhase
    let start = lip - axis * (0.128 * flow)
    let focus = start + axis * (0.39 * flow)
    let gap: Float = m.side > 0 ? 0.65 : 0.79
    let waiting = mark - axis * (gap + 0.047 * sin(phase)) + up * (0.14 + 0.034 * cos(phase))
    let front = focus + (waiting - focus) * (reach - m.rush) + (face - focus) * m.rush
    let bow = up * (0.012 + 0.029 * (1 - m.rush)) * reach
    let wash = smooth(h, 0, 22)
    let power = smooth(h, 0, 4) * (1 - smooth(h, 13, 31))
    let wake = mark + axis * (1.47 * wash) - up * (0.36 * wash)
    let throat = start + (front - start) * (0.21 + 0.79 * cut)
    bend(axis, C(front, 0.69 * flow), C(throat, 0.33 * flow + 0.29 * draw), C(wake, 0.86 * power))

    // Two intakes wind up from the ground on opposite sides of the jaw.
    // Their last beads disappear into the turning pressure bulb.
    if draw > 0 {
      for i in 0..<2 {
        let sign: Float = i == 0 ? -1 : 1
        let bottom = lip + side * (sign * 0.56) - axis * 0.23 - up * (lip.y - 0.058)
        let end = lip + axis * 0.19
        func path(_ u: Float) -> V {
          let spin = u * 4.9 + t * 0.13
          let outward = side * (sign * cos(spin)) + axis * sin(spin)
          return bottom + (end - bottom) * u + (outward * 0.25 + up * 0.23) * (4 * u * (1 - u))
        }
        waterSkin(end - bottom, light, rows: 16, sides: 7) { u, _, radial in
          let r = draw * (0.043 + 0.021 * sin(13 * u - t * 0.49)) * (4 * u * (1 - u))
          return Vertex(position: path(u) + radial * r, color: light.shade(radial, u, 0.18, 0.92))
        }
        for j in 0..<6 {
          let u = (t * 0.036 + Float(j) * 0.164).truncatingRemainder(dividingBy: 1)
          let p = path(u) + side * (sign * (1 - u) * 0.14)
          bead(p, path(u + 0.01) - path(u), 0.037 * draw * sin(.pi * u), 1.64, light)
        }
      }
    }

    // The two pump lobes travel *through* the skin. A pressure ridge and
    // its white seam move at the speed of the shoulder pulse. Flatten the
    // nose on contact, then pinch off at the mouth and chase the last slug.
    if flow > 0.003 {
      let jet = front - start
      let length = simd_length(jet)
      guard length > 0.001 else { return }
      func center(_ u: Float) -> V {
        start + jet * u + bow * (4 * u * (1 - u))
      }
      // A shoulder stroke drives a short, dense collar down a nearly
      // straight bore. Keep the intake round until the nozzle opens.
      func pressure(_ u: Float) -> Float {
        let crest = 0.5 + 0.5 * cos(9.5 * length * u - phase)
        return crest * crest
      }
      func width(_ u: Float) -> Float {
        let tube = 0.126 + 0.029 * u + 0.043 * pressure(u)
        let head = smooth(u, 0.73, 0.92) * (0.054 + 0.032 * m.rush)
        return flow * (0.218 + (tube + head - 0.218) * reach)
      }
      waterSkin(jet, light, rows: 34, sides: 18) { f, a, radial in
        let u = cut + (1 - cut) * f
        let spin = a * 2 - 5.8 * length * u + phase
        let rib = cos(spin) + 0.23 * sin(3 * spin + u * 7)
        let edge = smooth(f, 0.74 + 0.18 * m.rush, 1) - (1 - smooth(f, 0, 0.09))
        let cap = sqrt(1 - edge * edge)
        let sphere = 2 * sqrt(f * (1 - f))
        let r = width(u) * (1 + 0.085 * rib) * (sphere + (cap - sphere) * reach)
        let p = center(u) + radial * r
        let slope = (2 * f - 1) * (1 - reach) + edge * reach
        let n = normalize(
          radial * (1 - abs(slope)) + axis * slope + cross(axis, radial) * (0.34 * sin(spin)))
        let lace = smooth(rib, 0.79, 1.095) * (0.74 + 0.26 * sin(21 * u - phase))
        let seam = lace * (0.46 + 0.54 * pressure(u))
        let foam = max(seam, smooth(f, 0.91, 1) * reach)
        return Vertex(
          position: p, color: light.shade(n, 0.40 + 0.36 * cos(spin + 1.18), foam, 0.96))
      }

      // Mist shears off just behind each collar. Sample both silhouettes
      // along the jet so even a foreshortened stream keeps a blue core.
      let rim = cross(jet / length, light.view)
      let visibility = smooth(length_squared(rim), 0.02, 0.23)
      let mist = visibility * smooth(reach, 0.35, 0.88) * (1 - smooth(h, 0, 7))
      if mist > 0 {
        let across = normalize(rim)
        for sign: Float in [-1, 1] {
          let normal = across * sign
          func plume(_ f: Float) -> (root: Vertex, tip: Vertex) {
            let u = cut + (1 - cut) * f
            let lag = pressure(u + (0.115 + 0.026 * sign) / length)
            let feather = smooth(f, 0.09, 0.28) * (1 - smooth(f, 0.64, 0.84))
            let density = mist * feather * (0.12 + 0.52 * lag)
            let base = center(u) + normal * (width(u) * 0.96)
            let drift = (0.049 + 0.096 * lag) * feather
            let edge = base + normal * drift - jet * (0.071 * feather)
            return (
              Vertex(position: base, color: C(0.69, 0.96, 1, density)),
              Vertex(position: edge, color: C(0.89, 1, 1, 0)))
          }
          var a = plume(0.09)
          for j in 1...24 {
            let b = plume(0.09 + 0.75 * Float(j) / 24)
            wetFace(a.root, b.root, b.tip, light.view, both: true)
            wetFace(a.root, b.tip, a.tip, light.view, both: true)
            a = b
          }
        }
      }

      // The leading slug turns the fastest beads back towards the jaw.
      for i in 0..<15 {
        let k = Float(i)
        let a = k * 2.4 + 0.14 * t
        let out = up * cos(a) + side * sin(a)
        let s = (0.052 * t + k * 0.382).truncatingRemainder(dividingBy: 1)
        let peel = i % 3 == 0
        let u = cut + (1 - cut) * (peel ? 0.90 - s * 0.31 : 0.19 + 0.71 * s)
        let spread = reach * (peel ? 0.15 * s : 0.038 + 0.037 * s)
        let p = center(u) + out * (width(u) + spread) - up * (0.045 * s * s)
        let r = flow * reach * sin(.pi * s) * (0.03 + 0.014 * cos(k * 3.23))
        let v = peel ? out * 0.63 - axis : axis + out * 0.19
        bead(p, v, min(r, p.y * 0.36), peel ? 1.78 : 2.7, light, foam: 0.45)
      }
    }
    guard h >= 0 else { return }
    pumpFans(mark, axis, h, 1, light)
    pumpFans(second, axis, h - 6, -1, light)
    spindrift(mark, axis, h, light, pump: true)
    spindrift(second, axis, h - 6, light, pump: true, turn: 0.93)
  }
}

extension BattleInk {
  // Opposed jets glance around the shoulders, then fold back towards
  // the nozzle. On the second stroke the higher wing changes sides.
  private mutating func pumpFans(
    _ origin: V, _ axis: V, _ t: Float, _ turn: Float, _ light: DrenchLight
  ) {
    guard t > 0, t < 16 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let u = t / 16
    let expand = 1 - (1 - u) * (1 - u) * (1 - u)
    let tear = smooth(u, 0.38, 1)
    let alpha = 1 - smooth(u, 0.54, 1)
    for i in 0..<2 {
      let sign: Float = i == 0 ? -1 : 1
      let high = turn * sign
      func point(_ f: Float, _ v: Float) -> V {
        let s = v + (1 - v) * tear * 0.91
        let angle = f * 2.41 - 0.82 + 0.36 * high + 0.46 * u
        let ray = side * (sign * cos(angle)) + up * sin(angle)
        let teeth = 0.15 * cos(f * 25 + turn) + 0.084 * cos(f * 38 - high)
        let edge = (0.81 + 0.073 * high + teeth) * (0.6 + 1.6 * f * (1 - f))
        let radius = s * edge * (1 + 0.58 * min(0, ray.y))
        let hook = s * (0.39 + 0.31 * f - s * s * (1.03 + teeth))
        let fall = 0.42 * u * u * s
        let p = origin + (ray * radius + axis * hook) * expand - up * fall
        return V(p.x, max(0.035, p.y), p.z)
      }
      let deep = C(0.016, 0.19, 0.71, 0.71 * alpha)
      let reef = C(0.023, 0.58, 0.93, 0.88 * alpha)
      let ice = C(0.25, 0.88, 1, 0.92 * alpha)
      let foam = C(0.92, 1, 1, alpha)
      for j in 0..<28 {
        let a = Float(j) / 28
        let b = Float(j + 1) / 28
        let notch = 0.059 * sin(29 * a + high)
        let (x, y) = (point(a, 0.122), point(b, 0.122))
        let (l, r) = (point(a, 0.55), point(b, 0.55))
        let p = point(a, 0.87 + notch)
        let q = point(b, 0.87 + 0.059 * sin(29 * b + high))
        quad(x, y, r, l, deep, reef)
        quad(l, r, q, p, reef, ice)
        quad(p, q, point(b, 1), point(a, 1), ice, foam)
        if j % 5 == 1 {
          bead(
            point(a, 1), point(a, 1) - point(a, 0.85), 0.054 * sin(.pi * u), 1.54, light, foam: 0.77
          )
        }
      }
    }
  }

  // Solve the vertical velocity from flight time and launch height. On
  // landing replace each drop with a widening, sinking rim at its own foot.
  private mutating func spindrift(
    _ from: V, _ axis: V, _ t: Float, _ light: DrenchLight, pump: Bool, turn: Float = 0
  ) {
    guard t > 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    for i in 0..<(pump ? 21 : 39) {
      let k = Float(i)
      let spin = 2.4 * k + turn
      let age = t - Float(i % 4) * (pump ? 0.57 : 1.23)
      let life = (pump ? 10 : 11) + (pump ? 7 : 9) * abs(sin(1.23 * k + 0.41))
      guard age > 0, age < life + 5 else { continue }
      let away = side * sin(spin) + axis * cos(spin)
      let v = (away + axis * (pump ? 0.19 : 0.67)) * (0.055 + 0.019 * cos(4.12 * k))
      let start = from + side * (pump ? 0 : 0.63 * sin(spin))
      let size = (pump ? 0.039 : 0.049) + 0.018 * sin(k * 7.83)
      let g: Float = 0.0094
      let vy = g * life + (0.073 - start.y) / life
      let foam: Float = i % 3 == 0 ? 0.78 : 0.14
      if age < life {
        let p = start + v * age + up * (age * (vy - g * age))
        let speed = v + up * (vy - 2 * g * age)
        let stretch = 0.86 + 8 * length(speed) * (1 - smooth(age, life - 3, life))
        bead(p, speed, size * smooth(age, 0, 2), stretch, light, foam: foam)
      } else {
        let u = (age - life) / 5
        let foot = V(start.x, 0.038, start.z) + v * life
        let reach = size * (0.62 + 2.9 * u)
        let a = C(0.024, 0.56, 0.95, 0.86 * (1 - u))
        let b = C(0.67, 1, 1, 1 - u)
        var prior = axis
        for j in 1...9 {
          let angle = Float(j) * (2 * .pi / 9)
          let next = axis * cos(angle) + side * sin(angle)
          let ledge = up * (size * (1 - u))
          let r = reach + size * 0.48 * (1 - u)
          quad(
            foot + prior * reach, foot + next * reach, foot + next * r + ledge,
            foot + prior * r + ledge, a, b)
          prior = next
        }
      }
    }
  }
}

extension BattleInk {
  private mutating func surf(
    _ m: Drench, _ base: V, _ mark: V, _ axis: V, _ light: DrenchLight
  ) {
    let up = V(0, 1, 0)
    let near = cross(axis, up) * m.side
    let t = m.time
    let h = m.crash
    let pull = smooth(m.age, 5, 37) * m.hold
    let volume = pull + (1 - pull) * m.rush
    guard volume > 0.001 else { return }
    let ride = smooth(m.age, 23, 73)
    // The feet push off at the carve. A low shoulder goes first, then
    // the lip climbs out of the rider's silhouette in the open lane.
    let cast = smooth(m.age, 76, 150)
    let load = (0.36 * ride + 0.64 * cast) * m.hold
    let run = load + (1 - load) * m.rush
    let crash = smooth(h, 0, 13)
    let retreat = smooth(h, 13, 27)
    let live = volume * (1 - retreat)
    let toe = V(mark.x, base.y, mark.z)
    let pickup = base + axis * (0.36 + 0.39 * ride)
    // Keep the same clearance to either root despite the two chest offsets.
    // Reserve the last handspan for confirmation, even on a late result.
    let gap: Float = m.side > 0 ? 0.28 : 0.51
    let ready = toe - axis * gap
    let wait = pickup + (ready - pickup) * (cast * (0.73 + 0.27 * cast))
    let surge = min(1, max(0, h / 19))
    let travel = 1.51 * surge * (2 - surge) - 0.85 * retreat
    let center = wait + (toe - wait) * m.rush + axis * travel
    let width = 0.33 + 0.45 * volume + 0.14 * run * (1 + 0.6 * m.strain) + 0.41 * crash
    // A distinct high shoulder, a hollow at the near edge for the face.
    // Let the water move inside the contour while the crest travels.
    let loom = m.strain * m.hold
    let height = (0.065 + run * (0.84 + 0.09 * loom)) * volume
    let lift = height * (1 - crash)
    let spill = smooth(h, 0, 7) * (1 - smooth(h, 11, 29))
    let wake = center - axis * (0.42 + 0.59 * crash)
    let flood = (0.16 + 0.49 * run) * live
    bend(
      axis, C(center + up * (0.10 * lift), flood + 0.27 * spill * live),
      C(wake + near * (width * 0.52), 0.56 * flood),
      C(wake - near * (width * 0.52), 0.56 * flood))

    if live > 0.001 {
      // A section runs from the back of the swell over the crest, curls
      // under into the hollow and finally turns out along the sand. The
      // break propagates from the centre to the two wingtips at different
      // rates. Sweep far to near so the barrel stays open in either shot.
      let count = 42
      var last = [Vertex]()
      var row = [Vertex]()
      var spray = [(V, V, Float, Float)]()
      var roller: (back: V, crest: V, front: V)?
      last.reserveCapacity(31)
      row.reserveCapacity(31)
      spray.reserveCapacity(count + 1)
      for i in 0...count {
        let lane = 2 * Float(i) / Float(count) - 1
        let x = lane * width - 0.14 * run * (1 - crash)
        let roll = t * 0.156 - lane * 4.7
        let scallop = 0.51 * sin(27 * lane + roll) + 0.49 * sin(49 * lane - roll * 0.36)
        let shoulder = 1 - lane * lane
        let rake = (0.195 * m.side + 0.036) * lane + 0.082 * lane * lane
        let delay = 5.4 * abs(lane) + 1.36 * lane
        let fold = smooth(h, delay, delay + 11)
        let dive = m.rush * (1 - fold)
        let window = smooth(lane, -0.18, 0.67) * (1 - fold)
        let depth = (0.67 + 0.33 * shoulder) * (1 - 0.26 * window + 0.052 * sin(roll))
        let crest = height * depth * (1 - 0.21 * dive) * (1 - 0.94 * fold)
        let curl = run * (1 - fold)
        let stem = center + near * x - axis * (rake + 0.057 * sin(roll) * shoulder)
        let fringe = 0.044 * live * (1 + 0.35 * scallop)
        let floor = stem + up * (0.007 + fringe * 0.27)
        let span = (0.83 + 0.17 * shoulder) * (0.49 + 0.51 * volume)
        let lip = 0.655 - 0.21 * curl - 0.127 * dive + 0.119 * scallop
        let lipX = 0.04 + 0.055 * scallop + 0.33 * fold
        let trough = -0.49 - 0.18 * curl
        let back = -1.15 - 0.064 * run - 0.49 * fold + 0.076 * scallop
        let edge = 0.066 + 0.36 * fold + 0.069 * scallop
        row.removeAll(keepingCapacity: true)

        // Bring the outer and inner contour together at the ends of the
        // roll. Dropping the entire section to the floor fills in the
        // barrel and conceals the falling edge from a low, lateral view.
        let end = smooth(abs(lane), 0.71, 1)
        let bank = (0.14 - 0.148 * m.side) * lane * curl
        let spread = smooth(h, delay + 2, delay + 12)
        func knot(_ z: Float, _ y: Float, _ value: Float, _ white: Float = 0) {
          let ripple = 0.031 * sin(roll - y * 8) * shoulder * curl
          let ledge = z * span + bank * y + ripple * y + 0.13 * loom * curl * y * y
          let line = (crest + fringe) * y
          let position = floor + axis * ledge + up * line
          let aqua = V(0.002, 0.044, 0.31) + V(0.037, 0.625, 0.68) * value
          let foam = V(0.69, 0.97, 1) + V(0.30, 0.03, 0) * y
          let water = aqua + (foam - aqua) * white
          let opacity = 0.38 + 0.59 * smooth(y, 0, 0.17)
          let alpha = live * opacity
          row.append(Vertex(position: position, color: C(water, alpha)))
        }
        knot(back, 0, 0.13, 0.36)
        for j in 1...8 {
          let f = Float(j) / 8
          let flow = 9.4 * lane + 3.5 * f + 0.46 * sin(roll + f * 6)
          let lightLine = smooth(cos(2.2 * flow), 0.32, 1) * smooth(f, 0.12, 0.72)
          let eddy = cos(17 * f - 2 * roll + 1.6 * sin(13 * lane))
          let sea = 0.12 + 0.29 * f + 0.47 * lightLine + 0.117 * eddy
          let z = back + (-0.65 - back) * f + 0.035 * sin(flow) * f
          let y = smooth(f, 0.03, 1.25) * (0.93 + 0.041 * cos(flow))
          let lace = smooth(eddy, 0.78, 1) * (0.21 + 0.58 * fold)
          knot(z, y, sea, 0.34 * lightLine + lace * (1 - lightLine))
        }
        knot(-0.51, 0.928, 0.76, 0.07)
        knot(-0.368, 0.993, 0.83, 0.23 + 0.19 * scallop)
        knot(-0.21, 1 + 0.047 * scallop, 0.92, 0.62 + 0.36 * scallop)
        knot(-0.064, 0.89 + 0.081 * scallop, 1, 0.96)
        knot(lipX, lip + 0.22, 0.91, 0.37)
        knot(lipX + 0.013, lip + 0.09, 0.83, 0.87)
        knot(lipX - 0.057, lip, 0.72, 0.98)
        knot(lipX - 0.156, lip + 0.042, 0.62, 0.5)
        knot(-0.17, 0.659, 0.44)
        knot(-0.257, 0.742, 0.32)
        knot(-0.394, 0.756, 0.12)
        knot(-0.518, 0.698, 0.06)
        knot(trough + 0.063, 0.588, 0.10)
        knot(trough, 0.47, 0.25)
        knot(trough + 0.014, 0.33, 0.46)
        knot(trough + 0.079, 0.223, 0.66)
        knot(trough + 0.167, 0.152, 0.77)
        knot(trough + 0.296, 0.106, 0.57, 0.087)
        knot(edge - 0.276, 0.079, 0.42, 0.41)
        knot(edge - 0.132, 0.089, 0.56, 0.27)
        knot(edge - 0.067, 0.073, 0.67, 0.92)
        knot(edge, 0, 0.52, 0.51)
        let middle = row.count / 2
        // Unroll the falling sheet along the turf. Send a second, low
        // ridge back through it while the front still travels forward.
        if spread > 0 {
          let reach = sqrt(shoulder) * (1.34 - 0.43 * retreat + 0.097 * scallop)
          let returnLine = 0.76 - 0.68 * smooth(h, 10, 28) + 0.128 * cos(7 * lane + roll)
          for j in row.indices {
            let f = Float(j) / Float(row.count - 1)
            let bore = smooth(f, 0.72, 0.95) * (1 - smooth(f, 0.95, 1))
            let ridge = 1 - smooth(abs(f - returnLine), 0, 0.104)
            let runout = (2 * f - 1) * reach - 0.58
            let chop = 0.052 * ridge + 0.093 * bore + 0.016 * sin(22 * f - roll)
            let low = floor + axis * runout + up * ((0.017 + chop) * shoulder * live)
            let lace = smooth(cos(21 * f + roll + 1.6 * sin(13 * lane)), 0.81, 1)
            let foamLine = max(ridge * 0.68, bore, 0.47 * lace)
            let pool = V(0.014, 0.32, 0.73) + V(0.82, 0.63, 0.27) * foamLine
            let alpha = (0.34 + 0.58 * foamLine) * sqrt(shoulder) * live
            let a = row[j]
            row[j].position = a.position + (low - a.position) * spread
            row[j].color = a.color + (C(pool, alpha) - a.color) * spread
          }
        }
        if end > 0 && spread < 1 {
          for j in 0..<middle {
            let k = row.count - 1 - j
            let a = row[j].position
            let b = row[k].position
            let pinch = end * (1 - spread)
            let inset = (a + b) * 0.5
            let fall = up * ((inset.y - floor.y) * 0.06 * end)
            let sun = smooth(Float(j), 0, 12)
            let wind = smooth(cos(Float(j) * 0.92 - roll * 1.3), 0.31, 1)
            let hue = C(0.012 + 0.18 * wind, 0.19 + 0.44 * sun + 0.23 * wind, 0.91, live)
            for l in [j, k] {
              let p = row[l].position
              let rgba = row[l].color
              row[l].position = p + (inset - p) * pinch - fall
              row[l].color = rgba + (hue - rgba) * (0.56 * pinch)
            }
          }
        }
        let rim = row[middle].position
        if !last.isEmpty {
          for j in 1..<row.count {
            let a = last[j - 1]
            let b = row[j - 1]
            let c = row[j]
            let d = last[j]
            // View is measured at the target. Account for the short
            // battle lens across the width of the breaking crest.
            let eye = (light.view + (mark - a.position) * 0.26) * m.side
            // Towards the wing ends the hollow twists past edge-on. Culling tears it.
            let both = j > 23 && abs(lane) > 0.5 && spread < 1
            wetFace(a, b, c, eye, both: both)
            wetFace(a, c, d, eye, both: both)
          }
        }
        // A second little roller where falling water hits the advancing tide.
        let foot = row[row.count - 2].position
        let churn = live * curl * (1 - spread)
        let ridge = foot + up * (churn * (0.047 + 0.028 * scallop))
        let lipWidth = axis * (0.084 * churn)
        if let a = roller, churn > 0.001 {
          let blue = C(0.018, 0.37, 0.77, churn)
          let foam = C(0.89, 1, 1, churn)
          quad(a.back, foot - lipWidth, ridge, a.crest, blue, foam)
          quad(a.crest, ridge, foot + lipWidth, a.front, foam, blue)
        }
        roller = churn > 0.001 ? (foot - lipWidth, ridge, foot + lipWidth) : nil
        swap(&row, &last)
        let froth = live * (0.61 + 0.39 * shoulder) * (0.25 + 0.75 * run) * (1 - spread)
        if i % 4 == 1 {
          let radius = min(rim.y * 0.82, froth * (0.079 + 0.035 * scallop))
          spray.append((rim, near + axis * scallop, radius, 1.48))
        }
        // Wind carries the thin tips over the crest. Once it pitches
        // forward, those same streamers shoot out ahead of the breaker.
        if i % 3 == 1 { continue }
        let s = (t * 0.029 + Float(i) * 0.618).truncatingRemainder(dividingBy: 1)
        let drift = axis * (0.12 + 0.35 * fold + 0.16 * scallop) + near * (0.32 * lane)
        let toss = 0.54 + 0.33 * sin(3.72 * Float(i))
        let delta = drift * s + up * (s * (toss - 0.88 * s))
        let pos = (i % 2 == 0 ? last[middle - 3].position : rim) + delta * run * (1 - spread)
        let r = min(pos.y * 0.45, froth * sin(.pi * s) * (0.043 + 0.015 * cos(roll)))
        spray.append((pos, drift + up * (toss - 1.76 * s), r, 1.72))
      }
      for (p, v, r, scale) in spray {
        bead(p, v, r, scale, light, foam: 0.84)
      }
    }
    spindrift(mark, axis, h, light, pump: false)
  }
}
