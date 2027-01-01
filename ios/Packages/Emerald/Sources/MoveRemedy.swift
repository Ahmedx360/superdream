import simd

// Both moves target the user. Keep even the catches and landings on the
// announcement clock. An opponent HP write has no part in either performance.
private struct Renewal {
  let clock: MoveTimeline
  static let first: Float = 32
  static let flight: Float = 13
  static let spring: Float = 112
  static let land: Float = 149

  static func launch(_ i: Int) -> Float { first + 3 * Float(i) }
  static func catchTime(_ i: Int) -> Float { launch(7 * i + 6) + flight }

  var pose: Pose {
    let coil = clock.envelope(.announce, 5, 29, 32, 47)
    let draw = clock.envelope(.announce, 29, 51, 98, 111)
    let open = clock.envelope(.announce, 106, 116, 125, 148)
    let land = clock.envelope(.announce, 143, 152, 154, 166)
    let settle = clock.envelope(.announce, 168, 178, 180, 201)
    var take: Float = 0
    var twist: Float = 0
    // The seventh bead rocks the chest back. Each successive catch stores
    // a little more weight over the opposite foot.
    for i in 0..<3 {
      let t = Self.catchTime(i)
      let heft = 0.56 + 0.22 * Float(i)
      take += heft * clock.envelope(.announce, t - 5, t + 2, t + 3, t + 11)
      twist += (i == 1 ? -1 : 1) * clock.envelope(.announce, t - 18, t - 3, t, t + 10)
    }
    func arc(_ a: Float, _ b: Float) -> Float {
      let u = min(1, max(0, (clock.age - a) / (b - a)))
      return 4 * u * (1 - u)
    }
    let vault = arc(Self.spring, Self.land)
    let rebound = arc(158, 175)
    var p = Pose(position: .zero, yaw: -0.19 * coil + 0.24 * twist - 0.19 * open)
    p.yaw += 0.12 * land - 0.053 * rebound
    p.position.x = 0.045 * coil - 0.068 * twist + 0.036 * vault
    p.position.y = -0.124 * coil + 0.093 * draw - 0.151 * take + 0.116 * open
    p.position.y += 0.076 * land - 0.048 * rebound
    p.tilt = 0.149 * coil + 0.074 * draw - 0.162 * take - 0.16 * open
    p.tilt += 0.133 * land - 0.062 * rebound + 0.028 * settle
    p.action.x = 0.19 * coil + 0.066 * draw + 0.184 * take + 0.231 * land + 0.063 * settle
    p.action.y = 0.38 * draw + 0.97 * open + 0.32 * rebound
    p.action.z = -0.038 * coil + 0.055 * twist - 0.128 * vault + 0.041 * rebound
    // Field expands XZ before banking, then pitches about the soles.
    let reach = max(0.30 * sin(p.tilt), -0.36 * sin(p.tilt))
    let edge = 0.63 * abs(sin(p.action.z)) * cos(p.tilt)
    p.lift = (reach + edge) * (1 + 0.31 * p.action.x) + 0.219 * vault + 0.067 * rebound
    p.flash = 0.205 * take + 0.249 * open + 0.076 * land
    return p
  }
}

private struct Slumber {
  let clock: MoveTimeline
  static let land: Float = 48
  static func sigh(_ i: Int) -> Float { 68 + 20 * Float(i) }
  var fill: Float { clock.envelope(.announce, 20, 43, 148, 191) }
  var squash: Float { clock.envelope(.announce, 46, 52, 53, 64) }
  var bounce: Float { clock.envelope(.announce, 53, 61, 62, 73) }
  var breath: Float {
    var chest: Float = 0
    for i in 0..<3 {
      let t = Self.sigh(i)
      chest += (0.64 + 0.18 * Float(i)) * clock.envelope(.announce, t - 11, t, t + 1, t + 9)
    }
    return chest + 0.64 * clock.envelope(.announce, 119, 142, 145, 171)
  }

  var pose: Pose {
    // One stubborn nod, a last attempt to sit up, then drop into the
    // cushion. The corners take the load after the middle bottoms out.
    let nod = clock.envelope(.announce, 3, 20, 22, 33)
    let tip = clock.envelope(.announce, 21, 36, 37, 49)
    let fold = clock.envelope(.announce, 37, 51, 150, 195)
    let curl = clock.envelope(.announce, 107, 129, 151, 185)
    let sink = clock.envelope(.announce, 150, 171, 174, 204)
    let u = min(1, max(0, clock.phase(.announce, 28, Self.land - 28)))
    let loft = 4 * u * (1 - u)
    let air = breath
    var p = Pose(position: .zero, yaw: -0.14 * nod + 0.227 * tip - 0.218 * fold)
    p.yaw += 0.057 * bounce + 0.11 * curl - 0.044 * air
    p.position.x = 0.032 * nod - 0.061 * tip + 0.071 * fold - 0.032 * curl
    p.position.y = 0.055 * nod - 0.12 * tip + 0.082 * fold + 0.042 * squash
    p.position.y -= 0.034 * bounce + 0.035 * air + 0.051 * curl
    p.tilt = 0.091 * nod - 0.152 * tip + 0.105 * fold + 0.034 * squash
    p.tilt -= 0.073 * bounce + 0.055 * air + 0.038 * curl
    p.action.x = 0.148 * nod + 0.235 * fold + 0.091 * squash - 0.079 * air + 0.057 * sink
    p.action.y = 0.64 * tip + 0.14 * bounce + 0.21 * air
    p.action.z = -0.021 * nod + 0.078 * loft + 0.031 * fold - 0.052 * curl
    // Allow for the wide, forward flippers on Walrein as it rolls onto
    // the bed. Keep the underside of the bed at turf level through the dip.
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    let support = max(0.86 * pitch + 1.18 * roll, -0.36 * pitch + 0.64 * roll)
    p.lift = support * (1 + 0.31 * p.action.x) + 0.164 * loft
    p.lift += 0.079 * fill - 0.059 * squash + 0.047 * bounce + 0.011 * air
    p.flash = 0.097 * squash + 0.082 * air + 0.103 * curl
    return p
  }
}

extension BattleBeat {
  func poseRemedy(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "recover":
      guard casting && !missed else { return true }
      motion = Renewal(clock: timeline).pose
    case "rest":
      guard casting && !missed else { return true }
      motion = Slumber(clock: timeline).pose
    default: return false
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.yaw += motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action
    p.flash += motion.flash
    return true
  }
}

private struct RemedyStage {
  typealias V = BattleInk.V
  let axis, flank, mark, eye: V
  let side: Float
  let up = V(0, 1, 0)

  init(_ beat: BattleBeat, _ motion: Pose, _ root: V, _ target: V, _ view: V, _ axis: V) {
    self.axis = axis
    side = beat.side
    flank = cross(up, axis)
    mark = root - axis * motion.position.y - flank * motion.position.x - up * motion.lift
    // The supplied ray starts at the opponent. Approximate the self-shot
    // eye for face sorting only. No vertex travels with the camera.
    eye = target + view * (4.4 + 1.35 * side)
  }

  func socket(_ p: Pose, _ v: V) -> V {
    let span = 1 + 0.31 * p.action.x
    let point = v * V(span, 1 - p.action.x, span)
    let bank = simd_quatf(angle: p.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: (side > 0 ? 2.215 : -0.927) + p.yaw, axis: up)
    let foot = mark + axis * p.position.y + flank * p.position.x + up * p.lift
    return foot + (yaw * pitch * bank).act(point)
  }
}

extension BattleInk {
  mutating func drawRemedy(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "recover":
      guard !beat.missed, beat.age > Renewal.first - 22, beat.age < 194 else { return true }
      let motion = Renewal(clock: beat.timeline)
      recover(motion, RemedyStage(beat, motion.pose, root, target, view, axis))
    case "rest":
      guard !beat.missed, beat.age > 20, beat.age < 191 else { return true }
      let motion = Slumber(clock: beat.timeline)
      rest(motion, RemedyStage(beat, motion.pose, root, target, view, axis))
    default: return false
    }
    return true
  }

  // The ink pass reads scene depth but leaves it unchanged. Cull the far
  // skin of solid pieces before submitting the near skin.
  private mutating func remedyFace(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ eye: V) {
    let normal = cross(b.position - a.position, c.position - a.position)
    guard dot(normal, eye - a.position) > 0 else { return }
    vertices.append(a)
    vertices.append(b)
    vertices.append(c)
  }

  private mutating func recover(_ m: Renewal, _ s: RemedyStage) {
    let t = m.clock.age
    let mint = C(0.16, 0.98, 0.59, 1)
    let blue = C(0.098, 0.64, 1, 1)
    // Staryu's waist follows stage motion at .682. SableyeRig.cast instead
    // pins the feet and closes the near hand over the low chest ruby. Draw
    // through the moving waist into that steadier pocket on the catches.
    let jewel = V(0, 0.68, 0.12)
    let clasp = s.mark + s.up * 0.401 + s.axis * 0.115 + s.flank * (s.side * 0.069)
    func receive(_ p: Pose) -> V {
      clasp + (s.socket(p, jewel) - clasp) * 0.39
    }
    let core = receive(m.pose)
    var light = Impact(tint: t < Renewal.spring ? mint : blue)
    if t < Renewal.spring {
      let draw = m.clock.envelope(.announce, 10, 36, 96, Renewal.spring)
      let pull = smooth(t, 17, 88)
      let front = s.mark + s.axis * (1.03 - 1.19 * pull) + s.up * 0.16
      bend(-s.axis, C(front, draw * 0.31), C(core, draw * 0.21))
      for i in (0..<3).reversed() {
        let catchTime = Renewal.catchTime(i)
        guard t >= catchTime else { continue }
        let pose = Renewal(clock: MoveTimeline(age: catchTime, hit: -1)).pose
        light.source = C(receive(pose), t - catchTime + 1)
        light.impulse = C(-s.axis, 0.34 + 0.105 * Float(i))
        break
      }
    } else {
      let land = t >= Renewal.land
      let start = land ? Renewal.land : Renewal.spring
      let h = t - start
      let pose = Renewal(clock: MoveTimeline(age: start, hit: -1)).pose
      let hit = s.socket(pose, land ? .zero : jewel)
      let impulse = land ? -s.up : s.up
      if h < 36 {
        light = Impact(source: C(hit, h + 1), impulse: C(impulse, land ? 0.48 : 0.73), tint: blue)
      }
      let roll = smooth(h, 0, 35)
      let wave = s.mark + s.up * 0.14 + s.axis * (1.24 * roll - 0.16)
      bend(s.axis, C(wave, (land ? 0.42 : 0.59) * (4 * roll * (1 - roll))))
    }
    illuminate(light)
    repairCrescents(m, s)

    // Three seven-bead intakes. Dew lifts off the turf, curls around
    // the body, then snaps into the jewel.
    var beads = [(head: V, depth: Float, size: Float)]()
    for i in 0..<21 {
      let age = t - Renewal.launch(i)
      guard age > -22 && age < Renewal.flight else { continue }
      let k = Float(i % 7)
      let turn: Float = (i / 7 == 1) ? -1 : 1
      let angle = k * (6 * .pi / 7) + Float(i / 7) * 0.47
      let radius = 0.91 + 0.125 * cos(k * 2.71)
      let height = 0.80 + 0.48 * sin(k * 1.67 + 0.29)
      func path(_ time: Float) -> (point: V, fin: V) {
        let rise = smooth(time, -22, 0)
        let u = max(0, time / Renewal.flight)
        let a = angle + turn * (0.64 * rise + 1.76 * u)
        let radial = s.axis * cos(a) + s.flank * sin(a)
        let h = 0.054 + height * rise + 0.71 * u * (1 - u)
        let start = V(radial.x, 0, radial.z * (0.59 + 0.37 * rise))
        let p = s.mark + start * (radius * (1 - 0.16 * rise)) + s.up * h
        let tangent = s.flank * cos(a) - s.axis * sin(a)
        let fin = tangent + s.up * (turn * smooth(time, -3, 6))
        return (p + (core - p) * (u * u), fin)
      }
      let head = path(age).point
      let remaining = 1 - smooth(age, 9, Renewal.flight)
      let size = smooth(age, -22, -11) * remaining
      let width = 0.063 + 0.023 * cos(k * 4.9)
      beads.append((head, length_squared(s.eye - head), width * size))
      let energy = size * smooth(age, -19, -9)
      if energy > 0 {
        var line = [V]()
        var widths = [V]()
        // Reel in the seventh bead's wake as the chest takes its weight.
        let trail: Float = i % 7 == 6 ? 6 * remaining : 6
        for j in 0...9 {
          let f = Float(j) / 9
          let sample = path(age - (1 - f) * trail)
          line.append(sample.point)
          widths.append(sample.fin * (f * 0.058 * energy))
        }
        strip(line, widths, C(0.13, 1, 0.63, 0.84 * energy), 1)
      }
    }
    for bead in beads.sorted(by: { $0.depth > $1.depth }) {
      remedyPearl(s, bead.head, bead.size)
    }
    healingStars(m, s)
  }

  // Each intake closes a third of the cup around the caster. The fluted
  // lips turn over, peel apart and run up past the stars on the upstroke.
  private mutating func repairCrescents(_ m: Renewal, _ s: RemedyStage) {
    let t = m.clock.age
    let gather = smooth(t, 76, 107)
    let turn = 1.9 * smooth(t, 31, 105) + 1.4 * smooth(t, 105, 146)
    var curls = [(angle: Float, grow: Float, spring: Float, pulse: Float)]()
    for i in 0..<3 {
      let k = Float(i)
      let catchTime = Renewal.catchTime(i)
      let grow = smooth(t, catchTime - 30, catchTime)
      let spring = smooth(t, Renewal.spring + 2 * k, 143 + 2 * k)
      guard grow > 0, spring < 1 else { continue }
      let pulse = m.clock.envelope(
        .announce, catchTime - 7, catchTime, catchTime + 2, catchTime + 15)
      curls.append((turn + 2.094395 * k, grow, spring, pulse))
    }
    func radial(_ angle: Float) -> V { s.axis * cos(angle) + s.flank * sin(angle) }
    let look = s.eye - s.mark
    curls.sort { dot(radial($0.angle), look) < dot(radial($1.angle), look) }
    for curl in curls {
      let open = curl.spring
      let strength = curl.grow * (1 - open)
      let reach = 0.71 - 0.2 * gather - 0.094 * curl.pulse + 0.238 * open
      let fullness = 0.62 + 0.38 * gather
      var rim = [V]()
      var widths = [V]()
      var prior: (foot: V, ridge: V, lip: V)?
      for j in 0...24 {
        let f = Float(j) / 24
        let u = 1 - curl.grow * (1 - f)
        let a = curl.angle + (2.46 - 0.71 * open) * (u - 0.5)
        let out = radial(a)
        let wave = 4 * f * (1 - f) * strength
        let height = 0.246 + 0.346 * u * curl.grow + 0.144 * gather + 0.76 * open
        let body = s.mark + out * (reach + 0.184 * u * u) + s.up * height
        let depth = wave * (0.106 * fullness + 0.066 * curl.pulse)
        let foot = body - (s.up + 0.26 * out) * depth
        let ridge = body + out * (0.064 * wave)
        let lip = body + (s.up + out * (1.5 * open - 0.44)) * depth
        if let prev = prior {
          let power = strength * (0.73 + 0.26 * curl.pulse)
          let green = C(0.015, 0.39, 0.23, 0.17 * power)
          let jade = C(0.063, 0.95, 0.57, 0.84 * power)
          let lemon = C(0.98, 1, 0.44, power)
          quad(prev.foot, foot, ridge, prev.ridge, green, jade)
          quad(prev.ridge, ridge, lip, prev.lip, jade, lemon)
        }
        prior = (foot, ridge, lip)
        rim.append(lip)
        widths.append((s.up + out * 0.46) * (0.044 * wave))
      }
      strip(rim, widths, C(1, 0.86, 0.12, strength), 1)
    }
  }

  // A gold center under a green rim. The catchlight runs across the
  // spherical surface independently of the brighter band on the underside.
  private mutating func remedyPearl(_ s: RemedyStage, _ p: V, _ radius: Float) {
    guard radius > 0.001 else { return }
    let toEye = s.eye - p
    let view = length_squared(toEye) > 0.001 ? normalize(toEye) : s.axis
    let sun = V(-0.41, 0.87, 0.27)
    var row = [Vertex]()
    for j in 0...5 {
      let lat = (Float(j) / 5 - 0.5) * .pi
      var left = Vertex(position: .zero, color: .zero)
      for i in 0...10 {
        let a = Float(i % 10) * (.pi / 5)
        let out = s.axis * cos(a) + s.flank * sin(a)
        let n = out * (j == 0 || j == 5 ? 0 : cos(lat)) + s.up * sin(lat)
        let facing = dot(n, view)
        let gold = smooth(facing, 0.39, 0.88)
        let band = smooth(dot(n, sun), -0.06, 0.94)
        let shine = smooth(dot(n, sun + view), 1.26, 1.62)
        let jade = V(0.008, 0.31, 0.28) + V(0.17, 0.67, 0.45) * max(band, -n.y)
        let hue = jade + (V(1, 0.94, 0.29) - jade) * gold + V(0.9, 0.68, 0.97) * shine
        let point = Vertex(position: p + n * radius, color: C(simd_min(hue, V(repeating: 1)), 1))
        if j == 0 {
          row.append(point)
        } else {
          if i > 0 {
            remedyFace(row[i - 1], row[i], point, s.eye)
            remedyFace(row[i - 1], point, left, s.eye)
            row[i - 1] = left
          }
          if i == 10 { row[i] = point }
        }
        left = point
      }
    }
  }

  // Four cuts of blue light, seven ticks apart. Let the trailing point
  // of each star draw a curl up and out of the planted mark. The curls
  // stay in the meadow when the caster lands and bounces a second time.
  private mutating func healingStars(_ m: Renewal, _ s: RemedyStage) {
    var stars = [(center: V, size: Float, turn: Float, roll: Float)]()
    for i in 0..<4 {
      let k = Float(i)
      let start = Renewal.spring + 7 * k
      let u = m.clock.phase(.announce, start, 61)
      guard u > 0, u < 1 else { continue }
      let angle = 0.44 + k * 0.79 + (i.isMultiple(of: 2) ? 0 : Float.pi)
      let scale = smooth(u, 0, 0.17) * (1 - smooth(u, 0.67, 1))
      var line = [V]()
      var width = [V]()
      for j in 0...16 {
        let f = Float(j) / 16
        let v = u - min(u, 0.43) * (1 - f)
        let a = angle + 2.48 * v
        let out = s.axis * cos(a) + s.flank * sin(a)
        let tangent = cross(s.up, out)
        let r = 0.23 + 0.553 * (1 - (1 - v) * (1 - v) * (1 - v))
        let rise = 0.12 + v * (2.12 - v * 0.68) + 0.071 * sin(5 * v + k)
        let p = s.mark + out * r + s.up * rise
        let w = (out - 0.56 * tangent) * (0.072 * scale * f * (2 - f))
        if let prev = line.last, let edge = width.last {
          let ice = C(0.41, 0.96, 1, 0.8 * f * scale)
          let azure = C(0.02, 0.31, 0.87, 0.49 * f * scale)
          quad(prev - edge, p - w, p, prev, azure, ice)
          quad(prev, p, p + w * 0.56, prev + edge * 0.56, ice, azure)
        }
        line.append(p)
        width.append(w)
        if j == 16 {
          let size = (0.144 + 0.031 * cos(2 * k)) * scale
          stars.append((p, size, 0.58 * sin(a * 2), 3.14 * k + 2.2 * v))
        }
      }
      strip(line, width, C(0.21, 0.94, 1, scale * 0.74), 1)
    }
    stars.sort { length_squared($0.center - s.eye) > length_squared($1.center - s.eye) }
    for star in stars {
      let turn = simd_quatf(angle: star.turn, axis: s.up)
      let roll = simd_quatf(angle: star.roll, axis: V(0, 0, 1))
      let q = turn * simd_quatf(angle: -0.31, axis: V(1, 0, 0)) * roll
      let z = q.act(V(0, 0, star.size))
      func point(_ i: Int) -> V {
        let a = Float(i % 10) * (.pi / 5)
        let radius = i.isMultiple(of: 2) ? star.size : 0.435 * star.size
        return q.act(V(-sin(a), cos(a), 0)) * radius
      }
      let p = star.center
      for i in 0..<10 {
        let a = point(i)
        let b = point(i + 1)
        let tint = i.isMultiple(of: 2) ? C(0.08, 0.46, 1, 1) : C(0.39, 0.94, 1, 1)
        let rim = C(0.017, 0.092, 0.55, 1)
        let va = Vertex(position: p + a, color: rim)
        let vb = Vertex(position: p + b, color: rim)
        let ia = Vertex(position: p + a * 0.72 + z * 0.22, color: tint)
        let ib = Vertex(position: p + b * 0.72 + z * 0.22, color: tint)
        let crown = Vertex(position: p + z * 0.48, color: C(1, 1, 0.89, 1))
        remedyFace(va, vb, ib, s.eye)
        remedyFace(va, ib, ia, s.eye)
        remedyFace(ia, ib, crown, s.eye)
        remedyFace(vb, va, Vertex(position: p - z * 0.41, color: tint), s.eye)
      }
    }
  }

  private mutating func rest(_ m: Slumber, _ s: RemedyStage) {
    let t = m.clock.age
    let h = t - Slumber.land
    let night = C(0.36, 0.29, 0.94, 1)
    let seat = s.mark + s.axis * 0.08 + s.flank * 0.052
    if h >= 0 && h < 37 {
      illuminate(Impact(source: C(seat, h + 1), impulse: C(-s.up, 0.52), tint: night))
    } else {
      illuminate(Impact(tint: night))
    }
    let puff = smooth(h, 0, 24)
    let front = seat + s.axis * (1.07 * puff) + s.up * 0.15
    let sigh = seat + s.axis * (0.47 + 0.34 * (1 - m.breath)) + s.up * 0.41
    bend(
      s.axis, C(front, 1.72 * puff * (1 - puff)), C(sigh, 0.24 * m.breath),
      C(seat, 0.17 * m.fill))
    pillow(m, s, seat)
    pillowDown(m, s, seat)

    // Spoink's spring cancels stage travel. Its sleeping snout settles
    // near .70 up and .32 forward. Fit that point in stage space at each
    // exhale, then let the letter sail free of the next bob.
    for i in 0..<3 {
      let start = Slumber.sigh(i)
      let u = m.clock.phase(.announce, start, 62)
      guard u > 0, u < 1 else { continue }
      let pose = Slumber(clock: MoveTimeline(age: start, hit: -1)).pose
      let nose = s.socket(pose, V(0.014 - 0.021 * s.side, 0.65, 0.24))
      let k = Float(i)
      let escape = smooth(u, 0, 0.29)
      let swing = sin(6.28 * u + k * 0.87)
      let roll = (i == 1 ? -0.23 : 0.15) - 0.31 * swing
      let sail = s.axis * (0.39 * escape + 0.28 * u)
      let eddy = V(0, 0, 0.64 + 0.39 * s.side + 0.094 * swing) * escape
      let rise = s.up * (1.04 * u - 0.032 * sin(6.28 * u))
      let size = smooth(u, 0, 0.19) * (1 - smooth(u, 0.73, 1))
      let radius = (0.081 + 0.022 * k + 0.042 * u) * size
      let yaw = s.side * (0.27 + 0.42 * cos(u * 7.3 + k))
      sleepLetter(s, nose + sail + eddy + rise, radius, yaw, roll)
    }
  }

  // Revolve the cross-section of a stuffed, piped cushion. The corners
  // protrude and turn up. Compression runs outwards from the seat, then
  // the fringe flicks up as the stuffing rebounds.
  private mutating func pillow(_ m: Slumber, _ s: RemedyStage, _ seat: V) {
    let fill = m.fill
    guard fill > 0.002 else { return }
    let give = m.clock.envelope(.announce, 48, 56, 58, 71)
    let flick = m.clock.envelope(.announce, 57, 66, 68, 82)
    let swell = 0.043 * m.breath
    let height = fill * (0.15 - 0.049 * give + 0.019 * flick - 0.24 * swell)
    let seatY = fill * (0.171 - 0.095 * m.squash + 0.047 * m.bounce - 0.74 * swell)
    let radius = 0.82 * fill * (1 + 0.14 * give - 0.046 * flick + swell)
    let dark = V(0.041, 0.021, 0.23)
    let silk = V(0.26, 0.19, 0.82)
    let light = V(0.53, 0.52, 1)
    let braid = V(1, 0.76, 0.29)
    var last = [Vertex]()
    for j in 0...48 {
      let a = Float(j % 48) * (.pi / 24)
      let out = s.axis * cos(a) + s.flank * sin(a)
      let corner = sin(2 * a) * sin(2 * a)
      let tuck = corner * corner * corner
      let seam = 0.5 + 0.5 * cos(12 * a)
      let lift = tuck * fill * (0.076 + 0.087 * flick + 0.041 * give)
      let edge = V(out.x, 0, 0.65 * out.z) * (radius * (1 + 0.19 * tuck - 0.033 * seam))
      let welt = height + lift
      let sheen = 0.78 + 0.18 * dot(out, V(-0.8, 0, 0.6)) - 0.32 * seam
      let alpha = smooth(fill, 0, 0.63)
      func stitch(_ r: Float, _ y: Float, _ color: V) -> Vertex {
        Vertex(position: seat + edge * r + s.up * y, color: C(color * sheen, alpha))
      }
      let row = [
        stitch(0, 0, dark * 0.6), stitch(0.69, 0.06 * lift, dark),
        stitch(0.92, 0.48 * welt, silk * 0.56), stitch(0.97, welt - 0.026 * fill, dark),
        stitch(1, welt - 0.016 * fill, braid * 0.69), stitch(1.009, welt, V(1, 1, 0.69)),
        stitch(1, welt + 0.016 * fill, braid), stitch(0.965, welt + 0.023 * fill, dark),
        stitch(0.92, welt + height * 0.45, silk), stitch(0.77, welt + height * 0.81, light),
        stitch(0.59, welt * 0.75 + height * 1.15, silk),
        stitch(0.31, seatY + height * 0.31, dark), stitch(0, seatY, dark),
      ]
      if j > 0 {
        for i in 1..<row.count {
          remedyFace(last[i - 1], row[i - 1], row[i], s.eye)
          remedyFace(last[i - 1], row[i], last[i], s.eye)
        }
      }
      // Little four-point clasps travel with the high points of the quilt.
      if j % 4 == 2 {
        let p = row[9].position
        let high = Vertex(position: p + s.up * (0.024 * fill), color: C(1, 0.96, 0.69, alpha))
        for k in 0..<8 {
          func prong(_ index: Int) -> Vertex {
            let a = Float(index % 8) * (.pi / 4)
            let dir = out * cos(a) + cross(s.up, out) * sin(a)
            let length: Float = index.isMultiple(of: 2) ? 0.061 : 0.021
            let end = p + (dir + s.up * 0.08) * (length * fill)
            return Vertex(position: end, color: C(1, 0.65, 0.16, alpha))
          }
          remedyFace(high, prong(k), prong(k + 1), s.eye)
        }
      }
      last = row
    }
  }

  // The landing knocks loose tufts of down. Each quill flexes along
  // its length as the vane rolls over, losing speed on the way down.
  private mutating func pillowDown(_ m: Slumber, _ s: RemedyStage, _ seat: V) {
    for i in 0..<8 {
      let k = Float(i)
      let u = m.clock.phase(.announce, Slumber.land + 2 + Float(i % 3), 51 + 13 * cos(k * 2.4))
      guard u > 0, u < 1 else { continue }
      let a = k * (.pi / 4) + 0.32
      let out = s.axis * cos(a) + s.flank * sin(a)
      let tangent = cross(s.up, out)
      let drift = 1 - (1 - u) * (1 - u) * (1 - u)
      let flutter = sin(11 * u + k)
      let lift = 0.16 + (0.51 + 0.24 * cos(4 * k)) * 6.75 * u * (1 - u) * (1 - u)
      let spread = out * (0.47 + 0.48 * drift) + tangent * (0.136 * flutter * u)
      let center = seat + V(spread.x, lift, 0.67 * spread.z)
      let size = smooth(u, 0, 0.104) * (1 - smooth(u, 0.64, 1))
      let tip = 1.91 - 3.7 * u + 0.68 * flutter
      let along = out * cos(tip) + s.up * sin(tip)
      let bank = 8 * u + 1.16 * k
      let across = tangent * cos(bank) + cross(along, tangent) * sin(bank)
      let normal = cross(along, across)
      let shade = C(0.48, 0.51, 1, size)
      let lit = C(1, 0.97, 0.86, size)
      var prior = center - along * (0.11 * size)
      var width = V.zero
      for j in 1...7 {
        let v = Float(j) / 7
        let spine = center + along * (0.11 * size * (2 * v - 1))
        let rib = spine + normal * (0.032 * size * (4 * v * (1 - v)))
        let edge = across * (0.035 * size * (j == 7 ? 0 : sin(.pi * v)))
        quad(prior - width, rib - edge, rib, prior, shade, lit)
        quad(prior, rib, rib + edge, prior + width, lit, C(0.68, 0.88, 1, size))
        prior = rib
        width = edge
      }
    }
  }

  // A solid Z with a recessed blue edge and a chamfer catching light
  // from above. Split the cap at both bends of the diagonal.
  private mutating func sleepLetter(
    _ s: RemedyStage, _ center: V, _ radius: Float, _ yaw: Float, _ roll: Float
  ) {
    guard radius > 0.001 else { return }
    let turn = simd_quatf(angle: yaw, axis: s.up)
    let lean = simd_quatf(angle: -0.24, axis: V(1, 0, 0))
    let q = turn * lean * simd_quatf(angle: roll, axis: V(0, 0, 1))
    let edge = C(0.029, 0.036, 0.31, 1)
    let sky = C(0.39, 0.72, 1, 1)
    func outline(_ inset: Float, _ z: Float, _ low: C, _ high: C) -> [Vertex] {
      let w = 0.91 - inset
      let h = 1 - inset
      let lip = 0.48 + inset
      let inside = 0.16 + 2.36 * inset
      let half = [
        V(-w, h, z), V(w, h, z), V(w, 0.48 + 0.4 * inset, z),
        V(-inside, -lip, z), V(w, -lip, z),
      ]
      return (half + half.map { V(-$0.x, -$0.y, z) }).map { v in
        Vertex(position: center + q.act(v * radius), color: low + (high - low) * (0.5 + 0.5 * v.y))
      }
    }
    let back = outline(0, -0.27, edge, edge)
    let rim = outline(0, 0.13, edge, sky)
    let face = outline(0.10, 0.27, C(0.69, 0.84, 1, 1), C(1, 0.99, 0.68, 1))
    for i in 0..<10 {
      let j = (i + 1) % 10
      remedyFace(rim[i], rim[j], back[j], s.eye)
      remedyFace(rim[i], back[j], back[i], s.eye)
      remedyFace(rim[i], face[i], face[j], s.eye)
      remedyFace(rim[i], face[j], rim[j], s.eye)
    }
    for (a, b, c) in [
      (0, 1, 2), (0, 2, 8), (0, 8, 9), (8, 2, 3),
      (8, 3, 7), (5, 6, 7), (5, 7, 3), (5, 3, 4),
    ] {
      remedyFace(face[a], face[c], face[b], s.eye)
      remedyFace(back[a], back[b], back[c], s.eye)
    }
  }
}
