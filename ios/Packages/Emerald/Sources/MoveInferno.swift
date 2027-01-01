import simd

// The HP edge releases the last stretch of each attack. The actors, the
// fire and the pressure wave all count from the same instant of contact.
private let blastFlight: Float = 5
private let wheelDrive: Float = 6
private let wheelReach: Float = 0.70

private func flightArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension Pose {
  // Height needed to rock onto a single planted pad. Subtract only this
  // component when locating the axle and sampling wheel tracks.
  fileprivate var padLift: Float { 0.37 * abs(tilt) + 0.23 * abs(action.z) }
}

extension BattleBeat {
  func poseInferno(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let motion: Pose
    switch move.rawValue {
    case "fire blast": motion = casting ? stoke(h) : blastRecoil(h - blastFlight)
    case "flame wheel": motion = casting ? rollIn(h) : wheelRecoil(h - wheelDrive)
    default: return false
    }
    // Local X crosses the stance, Z points towards the opponent.
    p.position += V2(forward.y, -forward.x) * motion.position.x + forward * motion.position.y
    p.lift += motion.lift
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.action += motion.action
    p.flash += motion.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  fileprivate var kindling: Float { 1 - smooth(age, 219, 263) }
  fileprivate var muzzleDepth: Float { side > 0 ? 0.53 : 0.30 }
  fileprivate var wheelWind: Float { timeline.envelope(.announce, 9, 68, 207, 237) }

  fileprivate func axleLead(_ drive: Float) -> Float {
    // Roll the loaded rim onto the toes. The axle is back over the
    // planted pad by contact, including on a late release.
    let wind = wheelWind
    let load = 0.23 * wind + 0.42 * (1 - wind) * smooth(drive, 0, 0.16)
    return load * (1 - drive)
  }

  // Sink into the inhale, open the chest and stamp. The last compression
  // of the fireball kicks the caster back over the heels.
  fileprivate func stoke(_ h: Float) -> Pose {
    let t = age
    let release = smooth(h, 0, blastFlight)
    let hold = kindling * (1 - release)
    let dip = timeline.envelope(.announce, 3, 24, 29, 48) * hold
    let fill = timeline.envelope(.announce, 24, 48, 51, 64) * hold
    let stamp = timeline.envelope(.announce, 51, 64, 67, 84) * hold
    let brace = smooth(t, 57, 85) * hold
    let breath = sin((t - 81) * 0.16) * brace
    let strike = release * (1 - smooth(h, 6, 12))
    let kick = smooth(h, 5, 10) * (1 - smooth(h, 12, 20))
    let step = flightArc(h, 15, 28)
    let plant = smooth(h, 24, 28) * (1 - smooth(h, 29, 36))
    var p = Pose(position: .zero, yaw: side * (-0.24 * dip + 0.13 * fill - 0.07 * kick))
    p.position.y = -0.12 * fill + 0.19 * stamp + 0.055 * brace - 0.025 * breath
    p.position.y += 0.17 * strike - 0.17 * smooth(h, 6, 12) * (1 - smooth(h, 15, 28))
    p.tilt = 0.18 * dip - 0.26 * fill + 0.19 * stamp + 0.075 * brace - 0.026 * breath
    p.tilt += 0.22 * strike - 0.25 * kick + 0.12 * plant
    p.action.x = 0.22 * dip + 0.16 * stamp + 0.07 * brace + 0.12 * strike + 0.16 * plant
    p.action.y = 0.46 * fill + 0.35 * kick
    p.action.z = side * (0.094 * dip - 0.057 * stamp + 0.068 * step)
    p.lift = 0.37 * abs(p.tilt) + 0.22 * abs(p.action.z) + 0.095 * step
    p.flash = 0.12 * stamp + 0.18 * strike
    return p
  }

  fileprivate func blastRecoil(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let crush = cue.envelope(.hit, 0, 2, 3, 7)
    let open = cue.envelope(.hit, 2, 7, 9, 18)
    let land = cue.envelope(.hit, 14, 18, 19, 24)
    let u = min(1, max(0, (t - 2) / 15))
    let back = smooth(t, 19, 30)
    let step = flightArc(t, 19, 30)
    var p = Pose(position: .zero, yaw: side * (0.14 * open - 0.11 * step))
    p.position.y = -(0.08 * crush + 0.58 * u * (2 - u)) * (1 - back)
    p.tilt = 0.12 * crush - 0.34 * open + 0.16 * land - 0.09 * step
    p.action.x = 0.27 * crush + 0.23 * land
    p.action.z = side * (0.11 * open - 0.07 * land)
    p.lift = 0.048 * crush + 1.19 * u * (1 - u) + 0.064 * land + 0.11 * step
    p.flash = 0.53 * crush + 0.19 * open
    return p
  }

  // Two ratcheting steps spin up the rim. Keep forward velocity at the
  // strike, flatten for two ticks, then vault back off the planted rim.
  fileprivate func rollIn(_ h: Float) -> Pose {
    let u = min(1, max(0, h / wheelDrive))
    let drive = u * u * (2 - u)
    let hold = (1 - drive) * kindling
    let coil = timeline.envelope(.announce, 5, 32, 36, 52) * hold
    let step = flightArc(age, 37, 73) * hold
    let bound = flightArc(age, 86, 119) * hold
    let plant = timeline.envelope(.announce, 65, 74, 76, 91) * hold
    let first = smooth(age, 37, 73) * hold
    let second = smooth(age, 86, 119) * hold
    let rev = cos((age - 120) * 0.18) * second
    let bite = smooth(h, wheelDrive, 8) * (1 - smooth(h, 9, 14))
    let back = min(1, max(0, (h - 9) / 18))
    let spring = 4 * back * (1 - back)
    let lean = drive * (1 - smooth(h, 8, 16))
    let land = smooth(h, 23, 28) * (1 - smooth(h, 29, 36))
    let run = 2.6 - muzzleDepth - wheelReach
    let bank = -0.28 * coil + 0.29 * step - 0.21 * bound + 0.09 * rev
    var p = Pose(position: .zero, yaw: side * (bank - 0.31 * spring + 0.13 * land))
    p.position.x = side * (0.18 * step - 0.11 * bound + 0.19 * spring)
    p.position.y = 0.46 * first + 0.48 * second - 0.13 * coil - 0.043 * rev
    p.position.y += run * drive * (1 - back) + 0.085 * bite - 0.063 * land
    p.action.x = 0.25 * coil + 0.17 * plant + 0.12 * second + 0.037 * rev
    p.action.x += 0.12 * lean + 0.15 * bite + 0.21 * land
    p.action.y = 0.46 * step + 0.57 * bound + 0.54 * spring
    p.action.z = side * (-0.45 * bank - 0.063 * lean + 0.16 * spring)
    p.tilt = 0.16 * coil - 0.13 * step + 0.15 * plant + 0.14 * second + 0.048 * rev
    p.tilt += 0.22 * lean + 0.087 * bite - 0.26 * spring + 0.11 * land
    p.lift = p.padLift
    p.lift += 0.115 * step + 0.17 * bound + 0.32 * u * (1 - u) + 0.29 * spring
    p.flash = 0.06 * second + 0.14 * lean
    return p
  }

  // First drive the near shoulder down. The lower lip of the wheel then
  // scoops it sideways, with a staggered catch and a smaller return hop.
  fileprivate func wheelRecoil(_ t: Float) -> Pose {
    let cue = MoveTimeline(age: age, hit: t)
    let fold = cue.envelope(.hit, 0, 2, 3, 7)
    let turn = cue.envelope(.hit, 2, 8, 10, 17)
    let land = cue.envelope(.hit, 12, 16, 17, 22)
    let step = flightArc(t, 18, 29)
    let skid = smooth(t, 0, 5) * (1 - smooth(t, 18, 29))
    let push = smooth(t, 3, 14) * (1 - smooth(t, 18, 29))
    var p = Pose(position: .zero, yaw: side * (0.14 * fold - 0.44 * turn + 0.14 * step))
    p.position.y = -0.26 * skid - 0.29 * push
    p.position.x = side * (0.19 * push + 0.074 * turn)
    p.tilt = 0.20 * fold - 0.28 * turn + 0.13 * land - 0.06 * step
    p.action.x = 0.23 * fold + 0.17 * land
    p.action.z = side * (0.21 * turn - 0.095 * step)
    p.lift = 0.08 * fold + 0.27 * flightArc(t, 3, 16) + 0.059 * land + 0.13 * step
    p.flash = 0.33 * fold + 0.24 * turn
    return p
  }
}

extension BattleInk {
  mutating func drawInferno(
    _ beat: BattleBeat, root: V, target: V, view: V, axis: V, aim: () -> (mouth: V, rise: Float)
  ) -> Bool {
    switch beat.move.rawValue {
    case "fire blast":
      if !beat.missed && beat.impact < 37 {
        let line = aim()
        fireBlast(beat, line.mouth, target, axis, view, line.rise)
      }
    case "flame wheel":
      if !beat.missed && beat.impact < 37 { flameWheel(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // Undo BattleInk.world's pitched .52 chest socket at the actual sample.
  // A late first draw must still put the eruption on the original mark.
  private func scorchPoint(_ beat: BattleBeat, _ target: V, _ axis: V) -> V {
    var p = Pose(position: .zero, yaw: beat.side > 0 ? -0.927 : 2.215)
    _ = beat.poseInferno(&p, forward: -V2(axis.x, axis.z), casting: false)
    let up = V(0, 1, 0)
    let facing = V(sin(p.yaw), 0, cos(p.yaw))
    let pivot = up * cos(p.tilt) + facing * sin(p.tilt)
    let base = target - V(p.position.x, p.lift, p.position.y) - pivot * (0.52 * p.scale)
    return base + up * 0.62 - axis * beat.muzzleDepth
  }

  // A closed, ridged flame, plump at its ignition point and drawn out to
  // a needle. Follow the tangent through bends. Grade from the incandescent
  // belly to a vermilion edge, cooling along the length of the tongue.
  mutating func tongue(
    _ view: V, across: V, radius: Float, segments: Int = 9, heat: Float = 1, phase: Float = 0,
    path: (Float) -> V
  ) {
    guard radius > 0.002 else { return }
    var ring = [Vertex]()
    ring.reserveCapacity(8)
    var prior = path(0)
    var base = prior
    var tangent = V(0, 1, 0)
    var normal = across
    for i in 0...segments {
      let f = Float(i) / Float(segments)
      let next = i == segments ? base : path(Float(i + 1) / Float(segments))
      let line = next - prior
      if length_squared(line) > 0.0000001 { tangent = normalize(line) }
      let plane = cross(tangent, normal)
      if length_squared(plane) > 0.00001 {
        normal = cross(normalize(plane), tangent)
      } else {
        let ref = abs(tangent.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)
        normal = normalize(cross(ref, tangent))
      }
      let binormal = cross(tangent, normal)
      let belly = 2.6 * sqrt(f) * (1 - f)
      let r = radius * belly * (1 + 0.10 * sin(f * 13 - phase))
      let turn = 7 * f - phase
      let crest = normal * cos(turn) + binormal * sin(turn)
      let warmth = heat * (1 - 0.82 * f * f)
      var a = i > 0 ? ring[7] : Vertex(position: base, color: .zero)
      var d = a
      for j in -1..<8 {
        let v = Self.flameRing[j < 0 ? 7 : j]
        let radial = normal * v.x + binormal * v.y
        let ridge = dot(radial, crest)
        let light = max(0, dot(radial, view))
        let hot = min(1, i == 0 ? heat : warmth * (0.16 + 0.79 * light + 0.17 * ridge))
        let color = C(
          0.69 + 0.31 * smooth(hot, 0.02, 0.38), 0.006 + 0.97 * hot * hot * hot,
          0.004 + 0.39 * smooth(hot, 0.81, 1), 1)
        let c = Vertex(position: base + radial * (r * (1 + 0.13 * ridge)), color: color)
        if j >= 0 {
          if i == 0 {
            ring.append(c)
          } else {
            let b = ring[j]
            // Ink tests scene depth but never writes it. Cull the far skin.
            if i > 1 && dot(cross(b.position - a.position, c.position - a.position), view) > 0 {
              vertices.append(a)
              vertices.append(b)
              vertices.append(c)
            }
            let face = cross(c.position - a.position, d.position - a.position)
            if i < segments && dot(face, view) > 0 {
              vertices.append(a)
              vertices.append(c)
              vertices.append(d)
            }
            a = b
            ring[j] = c
          }
        }
        d = c
      }
      prior = base
      base = next
    }
  }

  private static let flameRing = (0..<8).map { i in
    let a = Float(i) * (.pi / 4)
    return V2(cos(a), sin(a))
  }

  // Small chips of fire have a gold leading point and a cooling, stretched
  // tail. Keep their long axis on the trajectory, even on the way down.
  mutating func clinker(_ p: V, _ velocity: V, _ r: Float, _ view: V) {
    guard r > 0.001 && length_squared(velocity) > 0.000001 else { return }
    let dir = normalize(velocity)
    let ref = abs(dir.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)
    let x = normalize(cross(dir, ref)) * r
    let y = cross(dir, x)
    let tip = Vertex(position: p + dir * r, color: C(1, 1, 0.51, 1))
    let tail = Vertex(position: p - dir * (r * 3.8), color: C(0.79, 0.027, 0.002, 1))
    var a = Vertex(position: p + x, color: C(1, 0.49, 0.018, 1))
    for edge in [y, -x, -y, x] {
      let b = Vertex(position: p + edge, color: C(1, 0.49, 0.018, 1))
      if dot(cross(a.position - tip.position, b.position - tip.position), view) > 0 {
        vertices.append(contentsOf: [a, b, tip])
      }
      if dot(cross(b.position - tail.position, a.position - tail.position), view) > 0 {
        vertices.append(contentsOf: [b, a, tail])
      }
      a = b
    }
  }
}

extension BattleInk {
  private mutating func fireBlast(
    _ beat: BattleBeat, _ source: V, _ target: V, _ axis: V, _ view: V, _ rise: Float
  ) {
    let h = beat.impact
    let t = beat.age + max(0, h)
    let hit = h - blastFlight
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let mark = scorchPoint(beat, target, axis) + up * rise
    let shoot = smooth(h, 0, blastFlight)
    let catchFire = smooth(beat.age, 13, 55) * beat.kindling
    let power = (catchFire * (1 - shoot) + shoot) * (1 - smooth(hit, 0, 6))
    let send = smooth(beat.age, 53, 96)
    let swell = sin(t * 0.16) * send
    let run = 0.13 * catchFire + 0.41 * send + 0.08 * smooth(beat.age, 102, 184)
    let u = (run + 0.033 * swell) * (1 - shoot) + shoot
    let bow = up * (0.19 + 0.051 * swell) + left * (0.085 * cos(t * 0.11))
    let head = source + (mark - source) * u + bow * (4 * u * (1 - u))

    if power > 0 {
      // Three waves of five hot seeds. They fly in from behind the
      // shoulders and tighten into the rotating ribs of a single shot.
      let spin = t * 0.113 + 1.9 * send + 1.4 * shoot
      let jet = max(send, shoot)
      let r = (0.135 + 0.092 * jet + 0.022 * swell + 0.057 * shoot) * power
      let length = (0.33 + 0.57 * jet + 0.27 * shoot) * power
      // Draw the five tails in on the third breath. Let them fan back
      // out in flight so the shot meets the mark at full width.
      let gather = smooth(beat.age, 161, 200) * (1 - shoot)
      let tailSpread = 1.35 - 0.42 * gather
      for i in 0..<5 {
        let k = Float(i)
        let angle = spin + k * 1.256637
        let flare = 0.87 + 0.17 * sin(k * 4 + t * 0.26)
        let radial = left * cos(angle) + up * sin(angle)
        let skew = 1.5 + 0.57 * jet
        func rib(_ f: Float) -> V {
          let a = angle - f * skew
          let out = left * cos(a) + up * sin(a)
          let reach = r * (0.21 + tailSpread * f + 0.39 * sin(.pi * f))
          let drag = axis * (f * length * flare)
          return head - drag + out * reach + up * (r * f * f * 0.82)
        }
        tongue(view, across: radial, radius: 0.47 * r, heat: 1.01, phase: t * 0.41 + k) { rib($0) }
        for j in 0..<3 {
          let s = (t - 13 - 9 * Float(j) - k * 1.8) / 42
          if s > 0 && s < 1 {
            let p = rib(0.39) + (radial * 0.41 - axis * 0.72 + up * 0.11) * (1 - s)
            let size = 0.034 * sin(.pi * s) * (1 - shoot)
            clinker(p, axis - radial, size, view)
          }
          let f = (t * 0.042 + k * 0.38 + Float(j) / 3).truncatingRemainder(dividingBy: 1)
          let spray = left * cos(angle - f * skew) + up * sin(angle - f * skew)
          let p = rib(f) + spray * (1.04 * r * f) + up * (0.21 * f * f)
          clinker(p, -axis + up * f, 0.026 * power * jet * sin(.pi * f), view)
        }
      }
      tongue(view, across: left, radius: r, segments: 12, heat: 1.23, phase: 0.35 * t) { f in
        head - axis * (0.83 * length * f) + up * (r * f * f * 0.6)
      }
    }

    let tint = C(1, 0.19, 0.012, 1)
    let glow = C(head - axis * 0.12, 0.47 * power)
    guard hit >= 0 else {
      // Each successive breath chases the shot along the lane, contracting
      // as it feeds the core. The last one can peel away at any HP edge.
      let cycle = min(3, max(0, (t - 57) / 52))
      let phase = cycle - floor(cycle)
      let pulse = sin(.pi * phase) * power * (1 - shoot)
      let throat = source + up * 0.16
      let focus = throat + (head - throat) * smooth(phase, 0, 1)
      for i in 0..<5 where pulse > 0 {
        let a = Float(i) * 1.256637 - cycle * 4.7
        let radius = 0.19 + 0.24 * pulse
        tongue(view, across: axis, radius: 0.052 * pulse, segments: 7, heat: 1.08) { f in
          let angle = a + 1.24 * f
          let out = up * cos(angle) + left * sin(angle)
          let trail = 0.16 * (sin(angle + cycle) - 1) - (0.09 + 0.12 * phase) * f
          return focus + out * (radius + 0.069 * f) + axis * trail
        }
      }
      illuminate(Impact(tint: tint))
      bend(axis, glow, C(source, 0.23 * power * (1 - u)), C(focus, 0.27 * pulse))
      return
    }
    let wave = smooth(hit, 0, 21)
    let push = smooth(hit, 0, 4) * (1 - smooth(hit, 9, 25))
    // Carry the light down the defender's chest to the patch of grass
    // where the recoil lands.
    let front = mark + (axis * 0.86 - up * (mark.y - 0.16)) * wave
    bend(axis, glow, C(front, push * 0.88), C(mark, 0.37 * push))
    illuminate(
      Impact(
        source: C(mark, hit + 1), impulse: C(normalize(axis - up * 0.17), 1.21),
        tint: tint))
    conflagration(mark, axis, -left * beat.side, view, hit)
  }

  // The shot opens into 大. The crown and crossbar recoil towards the
  // caster while the two feet stamp the meadow. Anchor the whole figure
  // in the battle lane so its depth and foreshortening survive a camera turn.
  private mutating func conflagration(_ mark: V, _ axis: V, _ near: V, _ view: V, _ t: Float) {
    let up = V(0, 1, 0)
    let spread = normalize(axis + near * (0.39 * (axis.x > 0 ? 1 : -1)))
    // A high strike lengthens the two legs to the ground. Keep the
    // crown and crossbar in proportion above a large defender.
    let scale = 1 + 0.40 * smooth(mark.y, 0.66, 1.82)
    // Let the whole figure kick back as it unfolds. The outboard arm
    // needs room before full extension, especially on the near victim.
    func knot(_ time: Float) -> V {
      let open = smooth(time, 0, 7)
      let rebound = 0.53 * smooth(time, 0, 5.5)
      return mark + (up * 0.16 + near * 0.35) * open - axis * rebound
    }
    let center = knot(t)
    for i in 0..<5 {
      let k = Float(i)
      let foot = i >= 3
      let sign: Float = i % 2 == 1 ? -1 : 1
      let delay: Float = foot ? 1.3 : i == 0 ? 0 : 0.4
      let age = t - delay
      let extend = min(1, max(0, age / (foot ? 8 : 6)))
      let end = extend * (2 - extend)
      let burn = smooth(age, 12 + k * 0.7, 22 + k * 0.55)
      let power = smooth(age, 0, 3) * (1 - burn)
      func flick(_ time: Float) -> Float { 0.038 * sin(0.62 * time + 3.4 * k) }
      let flutter = flick(t)
      let along = spread * (sign * scale)
      if t < 8 {
        // The five splinters fan out from contact in the same backdraft
        // as the limbs, then turn upward as they shed forward speed.
        let ray = i == 0 ? up : normalize(along + up * (foot ? -0.89 : 0.15))
        let launch = ray * 0.91 - axis * 0.58 + near * 0.16
        let u = t / 8
        let tip = mark + launch * (u * (2 - u)) + up * (0.52 * u * u)
        clinker(tip, launch * (1 - u) + up * (0.52 * u), 0.036 * (1 - u), view)
      }
      func stroke(_ s: Float, _ knot: V, _ flick: Float) -> V {
        let bow = s * (1 - s)
        let curl = near * (0.46 * bow + 0.1 * s * sin(4 * s + k)) + up * (flick * 4 * bow)
        if i == 0 {
          return knot + up * (0.86 * s * scale) + spread * (0.07 * s + 0.11 * sin(s * 6) * s) + curl
        }
        if foot {
          let run = along * (0.78 * s - 0.54 * bow)
          let drop = up * ((0.071 - knot.y) * s - 0.29 * bow)
          return knot + run + drop + curl
        }
        let arch = up * (0.069 + 0.13 * s - 0.39 * bow)
        return knot + along * (0.81 * s) + arch + curl
      }
      if power > 0 {
        let width = (i == 0 ? Float(0.155) : foot ? 0.139 : 0.124) * power * scale
        let drift = up * (burn * (foot ? 0.18 : 0.43))
        tongue(view, across: near, radius: width, segments: 12, heat: 1.13, phase: t * 0.5 + k) {
          f in
          stroke(end * (burn + (1 - burn) * f), center, flutter) + drift
        }
        // Rip a smaller tongue out of the hot side of each flowing stroke.
        for j in 0..<2 {
          let a = Float(j)
          let s = 0.18 + 0.31 * a + 0.067 * sin(t * 0.5 + k + a)
          let flicker = (0.19 + 0.083 * cos(t * 0.71 + k + a)) * end
          let out = i == 0 ? spread * (2 * a - 1) : up
          tongue(view, across: near, radius: width * 0.49, segments: 6, heat: 0.83) { f in
            let v = (s + 0.41 * f) * (1 - burn) + burn
            return stroke(v * end, center, flutter) + out * (flicker * f * f) + drift
          }
        }
      }
      for j in 0..<8 {
        let a = Float(j)
        // Sample the moving stroke once, after it reaches the launch site.
        let birth = delay + (foot ? 8 : 4) + a * 0.86
        let s = (t - birth) / (12 + 3 * sin(k + a * 3))
        guard s > 0 && s < 1 else { continue }
        let v = 0.34 + 0.46 * abs(cos(k * 2.6 + a))
        let ray = i == 0 ? up : along
        let trail = ray * (0.23 + 0.31 * v) + near * (0.38 * sin(7 * k + a * 4))
        let lift: Float = foot ? 0.69 + 0.56 * v : 0.58 + 0.19 * cos(a)
        let fall: Float = foot ? lift : 0.68
        let origin = stroke(foot ? 1 : v, knot(birth), flick(birth))
        let p = origin + trail * s + up * (s * (lift - fall * s))
        clinker(p, trail + up * (lift - 2 * fall * s), 0.026 * sin(.pi * s), view)
      }
    }
  }
}

extension BattleInk {
  private mutating func flameWheel(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let hit = h - wheelDrive
    let clock = beat.age + max(0, h)
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let mark = scorchPoint(beat, target, axis)
    let pose = beat.rollIn(h)
    let start = root - axis * pose.position.y - left * pose.position.x - up * pose.lift
    let drive = smooth(h, 0, wheelDrive)
    let wind = beat.wheelWind * (1 - drive) + drive
    let power = wind * (1 - smooth(hit, 0, 8))
    let rolling = root + up * (0.62 - pose.padLift) + axis * beat.axleLead(drive)
    let hub = hit < 0 ? rolling : mark - axis * wheelReach
    let pinch = smooth(hit, 0, 8)
    let gap = hub.y - mark.y
    let traction = 1 - smooth(gap, 0.01, 0.18)
    if power > 0 {
      // Positive travel rolls +Y toward +Z. Add the powered spin under
      // the planted foot, then let the distance travelled turn the rim.
      let spin = 0.071 * clock + 0.092 * max(0, clock - 34)
      let turn = spin + dot(hub - start, axis) / 0.56
      let camber = 0.28 * sin(clock * 0.089) * (1 - drive) - 0.06 * beat.side
      let normal = left * cos(camber) + up * sin(camber)
      let high = cross(axis, normal)
      let radius = 0.56 * sqrt(wind)
      // Seven staggered scoops. Each has a thick leading edge, a deep
      // heel and a thin fork peeled off by the counterflow at the crown.
      for i in 0..<7 {
        let k = Float(i)
        let angle = turn + k * (2 * .pi / 7)
        let grow = smooth(beat.age, 8 + k * 3, 39 + k * 4)
        let catchUp = grow + (1 - grow) * drive
        let width = (0.103 + 0.018 * sin(5 * k + clock * 0.24)) * power * catchUp
        let reach = 1.27 + 0.14 * sin(2 * k + clock * 0.21)
        func scoop(_ f: Float, _ fork: Float = 0) -> V {
          let a = angle - reach * f
          // The back of the rim banks around the hip as the wheel
          // drives in. Keep its radius and the striking edge intact.
          let x = sin(a)
          let y = cos(a)
          let rear = max(0, -x)
          let bank = 0.51 * drive * rear * rear
          let spoke = axis * cos(bank) + normal * sin(bank)
          let out = high * y + spoke * x
          let low = max(0, -y)
          let flare = f * f * (0.19 + 0.12 * sin(k * 4 + clock * 0.38) + 0.15 * fork)
          let r = radius + wind * (flare * (1 - low) * (1 - abs(x)) - 0.11 * low * low)
          let stagger = 0.078 * sin(k * 2.69 + f * 4) + 0.18 * fork * f
          let lane = normal * (stagger * (1 - low) * wind)
          let drag = axis * (0.15 * f * f * max(0, y) * wind)
          let edge = hub + out * r + lane - drag
          let tear = pinch * (0.69 + 0.29 * y)
          let split = left * (0.46 * sin(3.7 * k)) + axis * (0.27 * cos(4 * k))
          return edge + (mark - edge + split - up * 0.29) * tear
        }
        let phase = clock * 0.47 + k
        tongue(view, across: normal, radius: width, segments: 11, heat: 1.12, phase: phase) {
          scoop($0)
        }
        let split: Float = i.isMultiple(of: 2) ? -1 : 1
        tongue(view, across: normal, radius: 0.52 * width, segments: 7, heat: 0.88) { f in
          scoop(0.19 + f * 0.68, split)
        }
        let f = (0.056 * clock + k * 0.37).truncatingRemainder(dividingBy: 1)
        let a = angle - reach * 0.88
        let draft = 0.52 * drive * max(0, -sin(a))
        let tangent = high * sin(a) + axis * (draft - cos(a))
        let pos = scoop(0.88) + (tangent + up) * (0.17 * f)
        clinker(pos, tangent + up * 0.53, width * 0.26 * sin(.pi * f), view)
      }
      // The advancing rim piles up into one continuous cutting edge. Its
      // lowest point meets the chest irrespective of which scoop is leading.
      let drop = smooth(hit, 0, 3)
      let point = hub + axis * wheelReach - up * (0.39 * drop)
      let width = 0.102 * drive * (1 - smooth(hit, 1, 5))
      tongue(view, across: normal, radius: width, heat: 1.28, phase: turn) { f in
        let arc = high * (0.55 * f) - axis * (0.17 * f + 0.31 * f * f)
        return point + arc + normal * (0.057 * sin(5 * f) * f)
      }
    }

    // Throw a spark backwards from each past point of traction, never
    // from the current root. Resolve launch samples on either side of h=0.
    let u = min(1, max(0, h / wheelDrive))
    let driveRate = 6 * u * (1 - u) / wheelDrive
    for i in 0..<16 {
      let k = Float(i)
      let age = 13 * (clock / 13 + 0.618034 * k).truncatingRemainder(dividingBy: 1)
      let when = clock - age
      guard when > 23 && when <= beat.age + wheelDrive else { continue }
      var past = beat
      past.age = min(beat.age, when)
      let contact = max(0, when - beat.age)
      let sample = past.rollIn(contact)
      let floor = sample.lift - sample.padLift
      let grip = (1 - smooth(floor, 0.002, 0.016)) * smooth(when, 23, 57)
      guard grip > 0 else { continue }
      let push = smooth(contact, 0, wheelDrive)
      let burn = past.wheelWind * (1 - push) + push
      let reach = sample.position.y + past.axleLead(push)
      let footprint = start + axis * reach + left * sample.position.x
      // Loose coals kick back off the turf. The rush of air on release
      // sweeps them forward, without moving their points of ignition.
      let s = age / 13
      let drag = 0.52 - 0.30 * burn * burn
      let sweep = drag * (drive - push)
      let v = left * (0.28 * cos(k * 4)) + axis * (sweep - 0.35 - 0.13 * sin(k))
      let rise = 0.56 + 0.29 * cos(2 * k)
      let p = footprint + v * s + up * (0.058 + rise * s * (1 - s))
      let velocity = v + axis * (drag * age * driveRate) + up * (rise * (1 - 2 * s))
      clinker(p, velocity, 0.025 * grip * burn * sin(.pi * s), view)
    }

    let tint = C(1, 0.32, 0.017, 1)
    let tread = V(hub.x, 0.082, hub.z)
    let wake = C(tread, power * (0.18 + 0.49 * traction))
    guard hit >= 0 else {
      illuminate(Impact(tint: tint))
      bend(axis, wake, C(hub + axis * 0.44, power * 0.33))
      return
    }
    illuminate(
      Impact(
        source: C(mark, hit + 1), impulse: C(normalize(axis - up * 0.52), 1.03),
        tint: tint))
    let split = smooth(hit, 1, 11)
    let burn = smooth(hit, 0, 4) * (1 - smooth(hit, 11, 25))
    let face = hub + axis * 0.44
    // The two pools of light round the flanks and return with the blades.
    let heel = face + (mark + axis * 0.91 - up * 0.46 - face) * split
      - axis * (0.26 * smooth(hit, 10, 22))
    let lane = left * (0.53 * split)
    let pressure = 0.71 * burn + 0.165 * (1 - smooth(hit, 0, 4))
    bend(axis, wake, C(heel + lane, pressure), C(heel - lane, pressure))
    plough(mark, axis, left, view, hit)
  }

  // The front edge is moving down at the collision. Follow it to the
  // ground and split around the opponent, then curl up over both flanks.
  private mutating func plough(_ mark: V, _ axis: V, _ left: V, _ view: V, _ t: Float) {
    let up = V(0, 1, 0)
    func peel(_ time: Float) -> Float { smooth(time, 3, 20) }
    for sign: Float in [-1, 1] {
      let side = left * sign
      let time = t - (sign < 0 ? 0 : 1.3)
      let run = min(1, max(0, time / 14))
      let tip = run * (2 - run)
      let tear = smooth(time, 5, 23)
      let pull = peel(time)
      let power = smooth(time, 0, 3) * (1 - smooth(time, 10, 24))
      let curl = 0.14 * sign
      func track(_ s: Float, _ pull: Float) -> V {
        let down = 1 - smooth(s, 0, 0.25)
        let lift = smooth(s, 0.26, 0.96)
        let span = 0.51 * smooth(s, 0, 0.47) + 0.106 * sin(.pi * s)
        let forward = 1.02 * smooth(s, 0, 0.75) - 0.64 * smooth(s, 0.65, 1)
        let rise = 0.184 + (mark.y - 0.184) * down + (1.14 + curl) * lift
        let out = mark + axis * (forward - 0.47 * pull) + side * (span - 0.32 * lift)
        return V(out.x, rise + 0.11 * pull, out.z)
      }
      for j in 0..<3 where power > 0 {
        let k = Float(j)
        let r = (0.139 - 0.031 * k) * power
        let gap = side * (0.15 * k) - axis * (0.14 * k)
        tongue(
          view, across: side, radius: r, segments: 16 - 2 * j, heat: 1.16 - 0.17 * k,
          phase: 0.49 * time + k
        ) { f in
          let s = tip * (tear + f * (1 - tear))
          let lag = s * (1 - 0.086 * k)
          let tooth = up * (k * (0.11 + 0.055 * sin(time + k)) * f * f)
          // Peel back over the shoulders as the attacker springs away.
          return track(lag, pull) + gap * (s * 0.77) + tooth
        }
      }
      for j in 0..<18 {
        let k = Float(j)
        let birth = 2 + 0.47 * k
        let s = (time - birth) / (11 + 5 * abs(cos(k * 3.3)))
        guard s > 0 && s < 1 else { continue }
        // Sample the hot flank at emission. Its sparks curl back over
        // the shoulder as the two blades separate from the ground.
        let along = 0.24 + 0.031 * k
        let launch = track(along, peel(birth))
        let back = smooth(along, 0.36, 0.66)
        let v = axis * (0.12 + 0.22 * sin(k) - 0.69 * back) + side * (0.32 * cos(4.3 * k))
        let rise = 1.23 + 0.73 * sin(k * 7.2)
        let arc = up * rise + axis * 0.33
        let p = launch + (v + up * rise - arc * s) * s
        clinker(p, v + up * rise - arc * (2 * s), 0.026 * sin(.pi * s), view)
      }
    }
  }
}
