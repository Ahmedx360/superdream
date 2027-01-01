import simd

// X runs toward the near sideline, Z down the attack lane. The backswing
// can run out without a result. Only the HP clock releases the leading edge.
private struct FeatherFlight {
  let ace, fromFar: Bool
  let age, delay, time: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "wing attack": ace = false
    case "aerial ace": ace = true
    default: return nil
    }
    fromFar = beat.side < 0
    age = beat.performanceAge
    let ready = smooth(age, 20, ace ? 68 : 88) * (1 - smooth(age, 216, 263))
    delay = 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
    time = (beat.missed ? 0 : max(0, beat.impact)) - delay
  }

  private func arc(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  // Reverse sampling crosses the HP splice back onto the announcement.
  // This also gives exactly the same wake on a seek or a skipped tick.
  func flight(_ t: Float) -> Pose {
    let a = age + min(0, t + delay)
    let clock = MoveTimeline(age: a, hit: t)
    let close = smooth(t, -delay, 0)
    let hold = (1 - smooth(a, 216, 263)) * (1 - close)
    let crouch = clock.envelope(.announce, 3, 21, 23, 37) * hold
    let launch = smooth(a, 22, ace ? 53 : 64) * hold
    let set = smooth(a, ace ? 43 : 58, ace ? 70 : 94) * hold
    let plant = clock.envelope(.hit, 18, 21, 22, 27)
    let brake = arc(t, 9, 21)
    var p = Pose(position: .zero, yaw: 0)
    if ace {
      // Feint low to the near side. Climb across the lane with the
      // outside wing up, sight down it, then knife past the far shoulder.
      let feint = arc(a, 21, 64) * hold
      let aim = sin((a - 70) * 0.048) * set
      let tuck = smooth(a, 67, 104) * hold
      // Pin the cutting shoulder for two ticks, then bank out within
      // the original recovery. The far attacker turns inside the victim.
      let release = max(0, t - 2)
      let pass = smooth(release, 0, 5)
      let home = smooth(t, 7, 21)
      let drive = close - pass
      let exit = pass - home
      let u = min(1, max(0, 1 + t / delay))
      let v = max(0, 1 - release / 5)
      let tangent = t < 0 ? t * u * u : release * v * v
      let crest = 16 * u * u * (1 - u) * (1 - u)
      let bank = clock.envelope(.hit, 6, 13, 13, 21)
      p.position.y = -0.17 * crouch + 0.18 * launch + 0.25 * set + 0.13 * tuck
      p.position.y += 1.43 * drive + (fromFar ? 2.09 : 2.72) * exit + 0.34 * tangent
      p.position.x = 0.29 * feint - 0.72 * launch - 0.09 * set + 0.049 * aim
      p.position.x -= 0.89 * drive + (fromFar ? 0.84 : 1.42) * exit + 0.064 * tangent
      p.position.x += 0.18 * crest - (fromFar ? 0.11 : 0.46) * bank
      p.lift = 0.89 * launch + 0.18 * set + 0.056 * aim + 0.13 * feint
      p.lift += 0.71 * drive + 0.48 * exit - 0.14 * tangent + 0.47 * bank
      p.tilt = 0.14 * crouch - 0.26 * feint + 0.12 * set + 0.13 * tuck + 0.36 * drive
      p.tilt += 0.07 * exit - 0.48 * arc(t, 4, 16) + 0.12 * plant
      let flare = clock.envelope(.hit, 3, 10, 10, 19)
      p.yaw = -0.25 * crouch + 0.43 * feint - 0.27 * set + 0.54 * drive
      p.yaw += (fromFar ? 0.18 : 0.49) * exit + 0.91 * flare - 0.19 * bank + 0.21 * tuck
      p.action.z = -0.24 * launch - 0.11 * feint + 0.065 * aim + 0.33 * drive
      p.action.z += 0.16 * tuck + 0.14 * exit - 0.48 * flare
      p.action.x = 0.24 * crouch + 0.07 * drive + 0.13 * flare + 0.19 * plant
    } else {
      // A shorter second downbeat rolls the near wing back. The two
      // primaries trade the lead seven frames apart, with the chest
      // climbing between strokes and the feet trailing the reversal.
      let pump = arc(a, 22, 58) * hold
      let gather = arc(a, 56, 92) * hold
      let hover = sin((a - 94) * 0.072) * set
      let cross = smooth(t, 1, 7)
      let first = close - cross
      let second = cross - smooth(t, 9, 21)
      let roll = arc(t, 1, 7)
      p.position.y = -0.13 * crouch + 0.39 * launch + 0.23 * set + 0.049 * hover
      p.position.y += 0.96 * first + 1.17 * second + 0.077 * roll
      p.position.x = 0.064 * pump - 0.24 * set - 0.18 * first + 0.085 * second
      p.position.x -= 0.14 * brake
      p.lift = 0.37 * launch + 0.37 * pump + 0.23 * gather + 0.072 * hover
      p.lift += 0.34 * first + 0.38 * second + 0.18 * roll + 0.35 * brake
      p.lift += (0.13 + 0.045 * (delay - 5)) * arc(t, -delay, 0)
      p.yaw = 0.21 * crouch - 0.38 * pump + 0.24 * gather - 0.51 * set
      p.yaw += 1.065 * first - 1.07 * second + 0.55 * brake + 0.081 * hover
      p.tilt = 0.14 * crouch - 0.15 * pump - 0.067 * set - 0.18 * roll
      p.tilt += 0.12 * first + 0.16 * second - 0.27 * brake + 0.11 * plant
      p.action.z = 0.11 * pump - 0.14 * set + 0.084 * hover
      p.action.z += 0.087 * first - 0.11 * second + 0.23 * brake
      p.action.x = 0.21 * crouch + 0.066 * first + 0.10 * second + 0.19 * plant
    }
    // Pivot on the toe at compression. Even the low, wide bind with
    // primaries at (1.275, .151, .14) must clear the grass in a bank.
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    let pitch = sin(p.tilt)
    let toe = 0.24 * roll + max(0.52 * pitch, -0.55 * pitch)
    let tip = 1.28 * roll + 0.18 * abs(pitch) - 0.13 * cos(p.action.z) * cos(p.tilt)
    p.lift = max(p.lift, max(toe, tip) * (1 + 0.31 * p.action.x))
    return p
  }

  // Keep the fan gathered until each shoulder starts its stroke.
  func fold(_ t: Float) -> Float {
    guard !ace else { return 0 }
    return (fromFar ? 1 : 0.54) * (1 - smooth(t, -delay, 0))
  }

  func recoil(_ t: Float) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard t > 0 else { return p }
    let clock = MoveTimeline(age: age, hit: t)
    let step = smooth(t, 15, 26)
    let returnHop = 4 * step * (1 - step)
    let land = clock.envelope(.hit, 10, 15, 16, 21)
    let shock = clock.envelope(.hit, 0, 2, 2, 7)
    if ace {
      // Fold under the blade before the diagonal skid pulls the feet
      // clear. A little opposite twist catches the outside foot.
      let u = min(1, max(0, (t - 2) / 12))
      let skid = u * (2 - u) - step
      let fly = 4 * u * (1 - u)
      p.position = V2(-0.27 * skid, 0.59 * skid + 0.07 * shock)
      p.yaw = -0.23 * shock - 0.56 * skid + 0.33 * land
      p.tilt = 0.21 * shock - 0.28 * fly + 0.14 * land
      p.lift = 0.13 * shock + 0.24 * fly
      p.action.z = 0.13 * shock - 0.25 * fly
      p.action.x = 0.28 * shock
      p.flash = 0.39 * shock
    } else {
      let jab = clock.envelope(.hit, 0, 3, 5, 10)
      let send = clock.envelope(.hit, 7, 9, 10, 15)
      let u = min(1, max(0, (t - 7) / 8))
      let fly = 4 * u * (1 - u)
      let skid = u * (2 - u) - step
      let push = smooth(t, 1, 6) - step
      p.position = V2(-0.085 * push + 0.29 * skid, 0.18 * push + 0.33 * skid)
      p.yaw = 0.39 * jab - 0.46 * skid + 0.19 * land
      p.tilt = -0.17 * jab - 0.27 * fly + 0.12 * land
      p.lift = 0.092 * jab + 0.26 * fly
      p.action.z = 0.13 * jab - 0.19 * fly
      p.action.x = 0.17 * shock + 0.21 * send
      p.flash = 0.24 * shock + 0.34 * send
    }
    p.lift += 0.067 * land + 0.13 * returnHop
    p.action.x += 0.18 * land
    return p
  }
}

extension BattleBeat {
  func poseFeather(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = FeatherFlight(self) else { return false }
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    let motion = casting ? f.flight(f.time) : f.recoil(f.time)
    p.position += lane * motion.position.y + near * motion.position.x
    p.yaw += motion.yaw * side
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += motion.flash
    if casting && missed {
      // Follow the empty lane opposite BattleBeat.apply's dodge. Its
      // resolve weight brings this overrun back to the original mark.
      let pass = smooth(age, 64, 94)
      let turn = smooth(age, 89, 111)
      p.position += lane * (0.98 * pass)
      p.position += near * ((f.ace ? 0.81 : 0.24) - 0.51 * side) * pass
      p.yaw += (f.ace ? 0.51 : 0.94) * pass - 0.67 * turn
      p.tilt += 0.14 * pass - 0.32 * turn
      p.lift += (f.ace ? -0.32 * motion.lift : 0.12) * pass
    }
    if !casting && knockout && !missed {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// Field.metal expands XZ through the tuck, banks about local +Z, then
// pitches and yaws. Keep the entire span in that frame, including the
// trailing edge. The normalized Taillow primary ends at ±1.275,.383,.252.
private struct WingFrame {
  typealias V = SIMD3<Float>
  let root, span, crown, nose: V
  let fold: Float

  init(_ root: V, _ axis: V, _ near: V, _ p: Pose, _ fold: Float) {
    self.fold = fold
    let up = V(0, 1, 0)
    self.root = root
    let x = near * cos(p.yaw) + axis * sin(p.yaw)
    let z = axis * cos(p.yaw) - near * sin(p.yaw)
    let y = up * cos(p.tilt) + z * sin(p.tilt)
    let stretch = 1 + 0.31 * p.action.x
    let bank = p.action.z
    span = (x * cos(bank) - y * sin(bank)) * stretch
    crown = (x * sin(bank) + y * cos(bank)) * (1 - p.action.x)
    nose = (z * cos(p.tilt) - up * sin(p.tilt)) * stretch
  }

  func tip(_ sign: Float) -> V {
    let reach = 1.275 - fold * 0.42
    return root + span * (sign * reach) + crown * (0.383 + fold * 0.15) + nose
      * (0.252 - fold * 0.21)
  }

  // Start the airfoil inside the chest. The flat-winged binds share
  // almost the same span but their outer primaries sit at different heights.
  var keel: V { root + crown * 0.28 + nose * 0.13 }
}

private struct FeatherPass {
  typealias V = SIMD3<Float>
  let f: FeatherFlight
  let home, axis, near, mark: V
  let current: WingFrame
  let up = V(0, 1, 0)

  init(_ f: FeatherFlight, _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    self.f = f
    self.axis = axis
    near = cross(axis, up) * beat.side
    let a = f.flight(f.time)
    current = WingFrame(root, axis, near, a, f.fold(f.time))
    home = root - axis * a.position.y - near * a.position.x - up * a.lift
    // Undo BattleInk.world(victim, [0,.52,0]) so the torn grass and
    // pressure fronts stay where the feet were when the wing went by.
    let r = f.recoil(f.time)
    let yaw = (beat.side > 0 ? Float(-0.927) : 2.215) + beat.side * r.yaw
    let chest = up * cos(r.tilt) + V(sin(yaw), 0, cos(yaw)) * sin(r.tilt)
    mark = target - chest * 0.52 - axis * r.position.y - near * r.position.x - up * r.lift
  }

  func wing(_ t: Float) -> WingFrame {
    if t == f.time { return current }
    let p = f.flight(t)
    let root = home + axis * p.position.y + near * p.position.x + up * p.lift
    return WingFrame(root, axis, near, p, f.fold(t))
  }
}

extension BattleInk {
  mutating func drawFeather(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = FeatherFlight(beat) else { return false }
    guard !beat.missed, beat.impact < 37 else { return true }
    let pass = FeatherPass(f, beat, root, target, axis)
    let t = f.time
    let wing = pass.current
    let wind = smooth(f.age, 20, 52) * (1 - smooth(f.age, 216, 263))
    let lift = wind * (1 - smooth(f.age, 56, 82)) * (1 - smooth(beat.impact, 0, 5))
    let land = smooth(t, 17, 21) * (1 - smooth(t, 21, 27))
    let power = wind + (1 - wind) * smooth(t, -f.delay, -1)
    let tint = f.ace ? C(0.49, 0.57, 1, 1) : C(1, 0.69, 0.21, 1)
    let far = !f.ace && t >= 7
    let hit = t - (far ? 7 : 0)
    if hit >= 0 {
      let point = pass.wing(far ? 7 : 0).tip(far ? -1 : 1)
      let slash = axis - pass.near * 0.46 - pass.up * 0.49
      let blow = axis + pass.near * (far ? 0.68 : -0.49) + pass.up * (far ? 0.35 : -0.13)
      let impulse = C(normalize(f.ace ? slash : blow), f.ace || far ? 0.98 : 0.73)
      illuminate(Impact(source: C(point, hit + 1), impulse: impulse, tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    if f.ace {
      let dive = smooth(t, -f.delay, 0) * (1 - smooth(t, 3, 12))
      let run = 1 - pow(max(0, 1 - max(0, t) / 12), 2)
      let front = pass.mark + axis * (1.47 * run) - pass.near * (0.61 * run)
      bend(
        normalize(axis - pass.near * 0.39), C(wing.tip(1), 0.92 * dive),
        C(front, 0.95 * smooth(t, 0, 3) * (1 - smooth(t, 8, 17))),
        C(root, 0.39 * lift + 0.46 * land))
      drawAce(pass, view, power)
    } else {
      let lead = smooth(t, -f.delay, 0) * (1 - smooth(t, 1, 8))
      let back = smooth(t, 2, 7) * (1 - smooth(t, 8, 17))
      let sweep = normalize(axis + pass.near * (1.26 * smooth(t, 1, 7) - 0.63))
      let a =
        t < 0 ? wing.tip(1) : pass.wing(0).tip(1) + (axis - pass.near * 0.63) * smooth(t, 0, 8)
      let b =
        t < 7 ? wing.tip(-1) : pass.wing(7).tip(-1) + (axis + pass.near * 0.63) * smooth(t, 7, 15)
      bend(
        sweep, C(a, 0.48 * lift + 0.83 * lead), C(b, 0.48 * lift + 0.98 * back),
        C(root, 0.52 * land))
      drawPrimaries(pass, view, power)
    }
    return true
  }

  // A bowed shaft with a narrow, unbroken leading vane and split barbs
  // on the trailing side. Turning the feather exposes the blue underside.
  private mutating func primary(
    _ from: V, _ to: V, _ front: V, _ normal: V, _ view: V, _ width: Float, _ power: Float
  ) {
    let sun = max(0, dot(normal, view))
    let dark = C(0.025, 0.13, 0.33, power)
    let sky = C(0.18 + 0.42 * sun, 0.54 + 0.38 * sun, 0.88, power)
    let ivory = C(1, 0.98, 0.81, power)
    let honey = C(1, 0.54, 0.07, power)
    let shaft = to - from
    var rib = from
    var leading = from
    var trailing = from
    for i in 1...10 {
      let u = Float(i) * 0.1
      let bow = 4 * u * (1 - u)
      let w = width * bow
      let next = from + shaft * u + (normal * 0.61 - front * 0.54) * w
      let fold = next - normal * (0.36 * w) + shaft * (0.12 * bow)
      let lip = fold + front * (0.62 * w)
      let fringe = fold - front * ((i == 4 || i == 7 ? 0.47 : 1.24) * w)
      quad(trailing, fringe, next, rib, i > 7 ? honey : dark, sky)
      quad(leading, lip, next, rib, i > 6 ? honey : sky, ivory)
      leading = lip
      trailing = fringe
      rib = next
    }
  }

  private mutating func drawPrimaries(_ pass: FeatherPass, _ view: V, _ power: Float) {
    let wing = pass.current
    let t = pass.f.time
    let flap = smooth(pass.f.age, 22, 41) * (1 - smooth(pass.f.age, 52, 76))
    for sign: Float in [-1, 1] {
      let contact: Float = sign > 0 ? 0 : 7
      let h = t - contact
      let stroke = smooth(h, -5, 0) * (1 - smooth(h, 1, 6))
      let fold = power * (1 - smooth(h, 1, 7))
      let edge = wing.span * sign
      let tip = wing.tip(sign)
      let gust = fold * (0.48 * flap * (1 - stroke) + 0.84 * stroke)
      if gust > 0 {
        // Sweep actual wing sections through the last few ticks. The fan
        // rolls back on itself as the opposite shoulder takes the load.
        var lastTip = V.zero
        var lastFold = V.zero
        var path = [V]()
        var widths = [V]()
        path.reserveCapacity(19)
        widths.reserveCapacity(19)
        for i in 0...18 {
          let u = Float(i) / 18
          let sample = pass.wing(t - (1 - u) * (10 - 5 * stroke))
          let rim = sample.tip(sign)
          let taper = u * (1 - u) * 4
          let crease = rim - sample.span * (sign * 0.27 * taper) + sample.crown * (0.083 * taper)
          if i > 0 {
            quad(
              lastFold, crease, rim, lastTip, C(0.04, 0.22, 0.52, 0.14 * gust * u),
              C(0.76, 0.97, 1, 0.65 * gust * u))
          }
          lastFold = crease
          lastTip = rim
          path.append(rim)
          widths.append((sample.span * sign + sample.crown) * (0.063 * taper))
        }
        strip(path, widths, C(1, 0.64, 0.12, gust), 1)
      }
      if fold > 0 {
        for i in (0..<5).reversed() {
          let k = Float(i)
          let spread = fold * (0.66 + 0.19 * flap + 0.25 * stroke)
          let heel = wing.keel + edge * 0.083 - wing.nose * (0.033 * k)
          let rake = spread * (0.15 * k - 0.053)
          let reach = 0.19 - 0.032 * k * k
          let bow = 0.029 * k + 0.059 * sin(0.14 * pass.f.age - k * 0.8) * (1 - stroke)
          let point = tip + (edge * reach + wing.crown * bow) * spread - wing.nose * rake
          let alpha = fold * (0.66 + 0.31 * stroke)
          primary(heel, point, wing.nose, wing.crown, view, 0.085, alpha)
        }
      }
      if h >= 0, h < 18 {
        wingClap(pass, pass.wing(contact).tip(sign), sign, h, view)
      }
    }
  }

  private mutating func wingClap(
    _ pass: FeatherPass, _ source: V, _ sign: Float, _ h: Float, _ view: V
  ) {
    let across = pass.near * sign
    // Air squeezed between the pinions and the shoulder vents over
    // and under the blow. The second clap opens a little wider.
    if h < 7 {
      let u = (h + 1) / 8
      let open = u * (2 - u)
      let force = (sign > 0 ? 0.79 : Float(1)) * open
      for j in 0..<7 {
        let k = Float(j)
        let theta = 1.73 * k + open * 0.56
        let ray = pass.up * cos(theta) + across * sin(theta)
        let out = normalize(ray - pass.axis * (0.37 + 0.36 * sin(4.7 * k)))
        let length = (0.69 + 0.27 * cos(2.9 * k)) * force
        let point = source + out * length - across * (0.29 * u)
        let base = source + out * (length * u) - across * (0.29 * u)
        let w = 0.057 * (1 - u) * smooth(point.y, 0.08, 0.31)
        guard w > 0 else { continue }
        let middle = base + (point - base) * 0.36
        let crease = middle - pass.axis * w
        let edge = cross(ray, pass.axis) * w
        let gold = C(1, 0.46, 0.062, 1 - u)
        let white = C(1, 1, 0.84, 1 - u)
        quad(base, middle - edge, point, crease, gold, white)
        quad(base, crease, point, middle + edge, white, gold)
      }
    }
    // The low edge combs up a short row of blades. Let the outer
    // blades lift last and curl across the path of the next stroke.
    let wind = normalize(pass.axis - across * 0.63)
    for i in 0..<5 {
      let k = Float(i) - 2
      let u = (h - 0.55 * abs(k)) / (sign > 0 ? 10 : 13)
      guard u > 0, u < 1 else { continue }
      let rise = 4 * u * (1 - u)
      let base = V(source.x, pass.mark.y + 0.04, source.z) + across * (0.21 * k)
      let drift = wind * (0.91 - 0.08 * k) + across * (0.14 * k)
      let mid = base + drift * (u * (2 - u)) + pass.up * ((0.36 + 0.11 * cos(k * 3)) * rise)
      let angle = 4.1 * u + k * 0.45
      let blade = (wind * cos(angle) + pass.up * sin(angle)) * (0.16 * rise)
      let rib = (across + pass.up * 0.48) * (0.039 * rise)
      quad(
        mid - blade, mid + rib, mid + blade, mid - rib, C(0.04, 0.32, 0.09, 1),
        C(0.87, 0.96, 0.25, 1))
    }
    // Two primaries peel away per blow. They inherit the swipe, roll
    // edge-on, then sideslip as drag overtakes their forward velocity.
    for i in 0...1 {
      let k = Float(i)
      let u = (h - k) / (18 - 3 * k)
      guard u > 0, u < 1 else { continue }
      let angle = 5.3 * u + 1.9 * k
      let dir = normalize(pass.axis * (0.91 - 1.55 * k) - across)
      let flutter = cross(dir, pass.up)
      let drift = 1 - exp(-3.6 * u)
      let rise = (2.94 - 1.28 * k) * u * (1 - u) - 0.36 * u
      let center = source + dir * drift + pass.up * rise + flutter * (0.15 * sin(angle * 2))
      let stem = dir * cos(angle) + pass.up * sin(angle)
      let roll = 1.69 * angle
      let lip = flutter * cos(roll) + cross(stem, flutter) * sin(roll)
      let size = (0.24 - 0.065 * k) * (1 - smooth(u, 0.69, 1))
      primary(
        center - stem * size, center + stem * size, lip, cross(stem, lip),
        view, 0.34 * size, smooth(u, 0, 0.17))
    }
  }

  private mutating func drawAce(_ pass: FeatherPass, _ view: V, _ power: Float) {
    let f = pass.f
    let t = f.time
    let wing = pass.current
    let tip = wing.tip(1)
    let charge = power * (1 - smooth(t, 2, 6))
    let dive = smooth(t, -f.delay, -1) * (1 - smooth(t, 4, 11))
    let climb = smooth(f.age, 21, 38) * (1 - smooth(f.age, 46, 72))
    let slip = max(dive, 0.71 * climb * (1 - smooth(t, -f.delay, 0)))

    // Two slipstreams trace the bank on takeoff. On the dive the inner
    // one opens into a knife edge. The crease and bevel turn with the
    // wing, even when the two paths cross in projection.
    if slip > 0 {
      for sign: Float in [-1, 1] {
        let lead = sign > 0
        // Do not widen a stationary stretch of the held pose into a
        // blunt end. Only moving sections contribute to the dive.
        let duration = min(lead ? 7 : 4, t + f.delay) + 14 * climb * (1 - dive)
        var path = [V]()
        var widths = [V]()
        path.reserveCapacity(25)
        widths.reserveCapacity(25)
        var prev = V.zero
        var edge = V.zero
        var heel = V.zero
        for i in 0...24 {
          let u = Float(i) / 24
          let past = pass.wing(t - duration * (1 - u))
          let lip = past.tip(sign)
          let scale = 4 * u * (1 - u) * slip
          let curl = past.crown * (scale * 0.071)
          let w = past.span * (sign * scale * (lead ? 0.16 : 0.052))
          let ridge = lip - w * 0.33 + curl
          let back = lip - w + curl * 0.23
          if i > 0 {
            let a = scale * (lead ? 0.63 : 0.36)
            let ice = C(0.68, 1, 1, a)
            quad(heel, back, ridge, edge, C(0.12, 0.09, 0.54, a * 0.39), ice)
            quad(edge, ridge, lip, prev, ice, C(0.49, 0.32, 1, a))
          }
          path.append(lip)
          widths.append((past.crown + past.span * sign) * (0.065 * scale))
          prev = lip
          edge = ridge
          heel = back
        }
        strip(path, widths, C(0.19, 0.88, 1, slip), 1)
      }
    }
    // A swept feather narrows to the exact point that lights the hit.
    // Roll a highlight along the leading vane as the wrist turns.
    if charge > 0 {
      let base = wing.keel
      let travel = smooth(f.age, 42, 172)
      let focus = travel + (1 - travel) * smooth(t, -f.delay, 0)
      let normal = dot(view, wing.crown) > 0 ? wing.crown : -wing.crown
      let ice = C(0.49, 0.95, 1, charge)
      let indigo = C(0.084, 0.052, 0.41, 0.61 * charge)
      var edge = base
      var spine = base
      var back = base
      var path = [base]
      var widths = [V.zero]
      for i in 1...12 {
        let u = Float(i) / 12
        let bow = 4 * u * (1 - u) * charge
        let gleam = 1 - smooth(abs(u - focus), 0, 0.23)
        let shaft = base + (tip - base) * u + wing.crown * (0.084 * bow)
        let lip = shaft + wing.nose * (0.14 * bow)
        let ridge = shaft + normal * ((0.057 + 0.039 * gleam) * bow)
        let fringe = shaft - wing.nose * ((0.16 - 0.08 * u) * bow)
        let silver = C(0.54 + 0.46 * gleam, 0.71 + 0.29 * gleam, 1, charge)
        quad(back, fringe, ridge, spine, indigo, silver)
        quad(spine, ridge, lip, edge, silver, ice)
        path.append(lip)
        widths.append(normal * ((0.036 + 0.043 * gleam) * bow))
        back = fringe
        spine = ridge
        edge = lip
      }
      strip(path, widths, ice, 1)
    }
    if t >= 0, t < 26 { aceCut(pass, t) }
  }

  private mutating func aceCut(_ pass: FeatherPass, _ t: Float) {
    let up = pass.up
    let point = pass.wing(0).tip(1)
    let line = normalize(pass.axis - pass.near * 0.46)
    let crosswind = cross(line, up)
    let down = normalize(line - up * 0.49)
    let normal = cross(crosswind, down)
    // A single scored seam opens behind the cutting tip. Its two faces
    // peel in opposite directions. The bottom reaches the turf first.
    if t < 13 {
      let open = smooth(t, 2, 9)
      let fade = 1 - smooth(t, 4, 13)
      let run = smooth(t + 1, 0, 4)
      for sign: Float in [-1, 1] {
        var leading = V.zero
        var trailing = V.zero
        var path = [V]()
        var widths = [V]()
        path.reserveCapacity(17)
        widths.reserveCapacity(17)
        for i in 0...16 {
          let u = Float(i) / 16
          let x = (u - 1) * (0.94 - 0.55 * open) + u * (0.91 * run)
          let bow = 4 * u * (1 - u)
          let split = (normal * sign + crosswind * (0.81 * sign + x)) * bow
          let edge = point + down * x + split * (0.27 * open) + normal * (0.17 * x * x)
          let ridge = edge + split * ((0.063 + 0.028 * sign) * fade)
          if i > 0 {
            quad(
              trailing, ridge, edge, leading, C(0.12, 0.038, 0.44, 0.84 * fade),
              C(0.64, 0.96, 1, fade))
          }
          path.append(edge)
          widths.append(split * (0.071 * fade))
          trailing = ridge
          leading = edge
        }
        strip(path, widths, C(0.43, 0.34, 1, fade), 1)
      }
    }

    // The cut throws narrow splinters of light, then real ribbons of
    // sod from successive points down the furrow, spinning end over end.
    for i in 0..<22 {
      let grass = i >= 9
      let k = Float(i)
      let seed = sin(4.31 * k)
      let offset = grass ? 0.46 + 0.083 * (k - 9) : 0
      let u = (t + 0.6 - offset * 5) / (grass ? 15 + 2.4 * seed : 8 + 2 * seed)
      guard u > 0, u < 1 else { continue }
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let base = grass ? pass.mark + line * offset + up * 0.04 : point
      let drift = line * (0.42 + 0.56 * seed) + crosswind * (side * (0.53 + 0.29 * cos(k)))
      let height = (grass ? 0.37 : 0.73) * (1 + 0.44 * seed)
      let p = base + drift * (u * (2 - u)) + up * (height * 4 * u * (1 - u))
      let size = grass ? 0.13 * sin(.pi * u) : 0.26 * (1 - u)
      let turn = k + (grass ? 7.84 : 1.33) * u
      let long = grass ? line * cos(turn) + up * sin(turn) : normalize(drift + up * height)
      let width = normalize(cross(long, crosswind))
      let rib = cross(width, long) * (size * 0.19)
      let w = width * (size * 0.23)
      let a = p - long * size
      let b = p + long * size
      let dark = grass ? C(0.025, 0.21, 0.083, 1) : C(0.25, 0.13, 0.88, 1)
      let sun = grass ? C(0.73, 0.92, 0.17, 1) : C(0.77, 1, 1, 1)
      quad(a, p + w, b, p + rib, dark, sun)
      quad(a, p + rib, b, p - w, sun, dark)
    }
  }
}
