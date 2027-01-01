import simd

// A short nudge and a rising throw follow the horn tip. The drill attacks
// screw through a much tighter path. Each waits for the actual hit, including
// late confirmation on a one-hit KO. Wind-up time can be stretched but the
// follow-through stays quick.
private struct Horn {
  let move: BattleBeat.Move
  let age, running, hit, step, swing, set, kick, returnStep: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    running = beat.running
    let delay = move.contactLead
    // Centre the empty swing on the field wake, inside the defender's dodge.
    let edge = beat.missed ? beat.age - 94 + delay : beat.contact ?? -1
    hit = edge - delay
    let send = smooth(edge, 0, delay)
    swing = send
    let clock = beat.missed ? smooth(beat.age, 0, 90) * 200 : min(200, beat.performanceAge)
    age = clock + (200 - clock) * send
    set = smooth(age, 4, 57) * (1 - smooth(age, 83, 142)) * (1 - send)
    // Keep a stride in reserve until confirmation, even on a long KO wait.
    let moveIn: Float
    switch move {
    case .hornAttack: moveIn = 0.77 * smooth(age, 106, 194)
    // Carry the dive forward while banking. Leave the final quarter
    // of the step for the four ticks after confirmation.
    case .drillPeck: moveIn = 0.76 * smooth(age, 83, 193)
    case .megahorn: moveIn = 0.49 * smooth(age, 127, 198)
    default: moveIn = 0.52 * smooth(age, 119, 198)
    }
    step = moveIn + (1 - moveIn) * send
    kick = send * (1 - smooth(hit, 3, 14))
    returnStep = smooth(hit, 9, 29)
  }

  var attacker: Pose {
    let skip = sin(.pi * step) * (1 - smooth(age, 166, 200))
    let arc = 4 * returnStep * (1 - returnStep)
    let lean = smooth(age, 35, 167) * (1 - swing)
    let plant = sin(.pi * smooth(hit, 21, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .hornAttack:
      // Feet brace, then the muzzle flicks up.
      p.position.y = (1.28 * step + 0.29 * kick - 0.16 * set) * (1 - returnStep)
      p.lift = 0.16 * skip + 0.14 * kick + 0.095 * arc
      p.tilt = 0.27 * lean - 0.24 * kick
      p.yaw = 0.19 * set - 0.11 * kick
      p.action.x = 0.13 * (plant + set) + 0.09 * lean
    case .megahorn:
      // Paw the earth twice, drop both shoulders under the guard,
      // then haul up with the neck after the point is buried.
      let paw = (0.5 - 0.5 * cos(0.11 * age)) * set
      let toss = sin(.pi * smooth(hit, 0, 12))
      p.position.x = 0.21 * set - 0.15 * skip + 0.09 * kick
      p.position.y = (1.05 * step + 0.38 * kick - 0.26 * set - 0.06 * paw) * (1 - returnStep)
      p.lift = 0.072 * paw + 0.12 * skip + 0.33 * toss + 0.23 * arc
      p.tilt = 0.38 * lean + 0.12 * set - 0.47 * toss
      p.yaw = 0.28 * set - 0.19 * kick
      p.action.x = 0.23 * (plant + set) + 0.15 * lean
      p.action.z = 0.17 * skip - 0.14 * toss
    case .drillPeck:
      // Gather height first. Dive below the old line of sight as the
      // point goes through, then let momentum carry the bird back up.
      let rise = smooth(age, 20, 115) * (1 - 0.61 * smooth(age, 136, 199)) * (1 - swing)
      let swoop = sin(.pi * smooth(hit, 5, 27))
      p.position.x = 0.43 * rise - 0.19 * kick - 0.44 * swoop
      p.position.y = (1.21 * step + 0.35 * kick - 0.21 * rise) * (1 - returnStep)
      p.lift = 0.84 * rise + 0.19 * skip + 0.12 * kick + 0.67 * swoop
      p.tilt = -0.29 * set + 0.51 * lean + 0.33 * kick - 0.25 * swoop
      p.yaw = 0.43 * rise - 0.35 * kick
      p.action.x = 0.11 * (set + plant)
      p.action.z = 0.27 * rise - 0.23 * kick + 0.18 * swoop
    default:
      // Lock the shoulder, then unwind through the casing as the seal breaks.
      let bore = smooth(hit, 1, 6) - smooth(hit, 7, 14)
      p.position.x = 0.12 * set - 0.08 * bore
      p.position.y = (1.12 * step + 0.35 * kick - 0.24 * set + 0.13 * bore) * (1 - returnStep)
      p.lift = 0.13 * skip + 0.09 * kick + 0.13 * arc
      p.tilt = 0.26 * lean + 0.23 * kick + 0.23 * arc
      p.yaw = 0.29 * set - 0.23 * kick + 0.20 * bore
      p.action.x = 0.23 * set + 0.16 * plant
      p.action.z = 0.28 * bore - 0.16 * lean
    }
    return p
  }

  var victim: Pose {
    let t = hit
    var p = Pose(position: .zero, yaw: 0)
    let beat = smooth(t, 0, 4) * (1 - smooth(t, 5, 13))
    let bounce = sin(.pi * smooth(t, 15, 25))
    switch move {
    case .hornAttack:
      let skid = smooth(t, 1, 9) - smooth(t, 13, 25)
      p.position.y = -0.28 * skid
      p.lift = 0.12 * sin(.pi * smooth(t, 1, 14))
      p.tilt = -0.34 * beat + 0.16 * bounce
      p.action.x = 0.16 * bounce
    case .megahorn:
      let hoist = smooth(t, 0, 17)
      let flight = 4 * hoist * (1 - hoist)
      let push = smooth(t, 5, 15) - smooth(t, 18, 31)
      p.position = V2(0.15 * flight, -0.55 * push)
      p.lift = 0.71 * flight + 0.14 * bounce
      p.tilt = -0.38 * flight + 0.24 * bounce
      p.yaw = 0.39 * beat - 0.23 * bounce
      p.action.x = 0.17 * beat + 0.29 * bounce
      p.action.z = -0.31 * flight
    case .drillPeck:
      let stagger = smooth(t, 1, 11) - smooth(t, 17, 30)
      p.position.x = -0.22 * stagger
      p.position.y = -0.38 * stagger
      p.lift = 0.22 * bounce
      p.tilt = 0.26 * beat - 0.16 * bounce
      p.yaw = -0.56 * stagger
      p.action.x = 0.32 * beat + 0.09 * bounce
      p.action.z = 0.26 * beat
    default:
      // A hard stop, followed by a twisting release through the axis.
      let push = smooth(t, 4, 16) - smooth(t, 21, 31)
      let roll = sin(.pi * smooth(t, 5, 20))
      p.position = V2(0.11 * beat - 0.13 * roll, -0.62 * push)
      p.lift = 0.37 * roll + 0.08 * bounce
      p.tilt = -0.26 * beat + 0.21 * bounce
      p.yaw = 0.65 * roll
      p.action.x = 0.21 * beat + 0.16 * bounce
      p.action.z = 0.39 * roll
    }
    if t >= 0 { p.flash = 0.34 * (1 - smooth(t, 2, 9)) }
    return p
  }
}

extension BattleBeat {
  func poseHorn(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = Horn(self)
    applyStrike(&p, casting ? cue.attacker : cue.victim, forward, casting, cue.hit)
  }
}

extension BattleInk {
  mutating func hornRush(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let cue = Horn(beat)
    guard cue.hit < 30, cue.age > 10 || cue.hit >= 0 else { return }
    let d = cue.victim
    let rest =
      target + axis * (d.position.y - 0.42) + cross(axis, V(0, 1, 0)) * d.position.x
      - V(0, d.lift, 0)
    switch cue.move {
    case .hornAttack, .megahorn:
      tusk(cue, root, rest, axis, view)
    default:
      screw(cue, root, rest, axis, view)
    }
  }

  // Ring by ring, facets carry a warm belly and a thin lit edge. Keep
  // the highlight tied to the eye even as the screw spins on its axis.
  private mutating func taper(
    _ guide: [V], _ radius: [Float], _ tangent: V, _ view: V,
    _ dark: C, _ light: C, _ turn: Float = 0
  ) {
    var rings = [Bevel]()
    for i in guide.indices {
      let dir = normalize(guide[min(i + 1, guide.count - 1)] - guide[max(i - 1, 0)])
      let x = normalize(cross(dir, tangent))
      let y = cross(x, dir)
      let u = x * cos(turn) + y * sin(turn)
      let v = y * cos(turn) - x * sin(turn)
      let shade = dark + (light - dark) * (Float(i) / Float(guide.count - 1))
      rings.append(Bevel(guide[i], u * radius[i], v * radius[i], V(shade.x, shade.y, shade.z)))
    }
    knuckleFaces(rings, view, light.w)
  }

  // Horn Attack is a single ivory barb. Megahorn opens a fork above
  // it and an iridescent pair of wing cases, then scoops the target up.
  private mutating func tusk(_ k: Horn, _ root: V, _ mark: V, _ axis: V, _ view: V) {
    let h = k.hit
    let large = k.move == .megahorn
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let load = smooth(k.age, 10, large ? 118 : 71)
    let lift = sin(.pi * smooth(h, 0, large ? 13 : 8))
    let whorl = smooth(k.age, 64, 141)
    let reach = k.step
    let crown = root + axis * 0.24 + up * (large ? 0.72 : 0.69)
    let live = load * (1 - smooth(h, large ? 7 : 2, large ? 19 : 10))
    let near =
      crown + axis * (large ? 0.91 : 0.69) * load + up * (0.51 - (large ? 0.64 : 0.45) * whorl)
    let desired = mark + axis * (large ? 0.43 : 0.17) * lift + up * (large ? 0.78 : 0.26) * lift
    let tip = near + (desired - near) * k.swing
    let shell = C(0.019, 0.19, 0.23, live)
    let color = C(0.59, 1, 0.26, live)
    let cream = C(1, 0.85, 0.52, live)
    if live > 0 {
      let curve: V = up * (large ? 0.17 : 0.073)
      let mid = (crown + tip) * 0.5 - curve
      let r = live * (large ? 0.21 : 0.15)
      let guide = [crown, (crown + mid) * 0.5, mid, (mid + tip) * 0.5 - curve * 0.17, tip]
      taper(
        guide, [0.51 * r, r, r * 0.71, r * 0.37, 0.005], up, view,
        large ? shell : C(0.39, 0.16, 0.038, live), large ? color : cream)
      if large {
        let open = smooth(k.age, 93, 169)
        let sweep = open * (1 - 0.52 * k.swing) * (1 - smooth(h, 1, 11))
        for sign: Float in [-1, 1] {
          let end = tip + side * (0.24 * sign * open) + up * (0.13 * open)
          let bend = (mid + end) * 0.5 + side * (0.14 * sign)
          taper([mid, bend, end], [r * 0.66, r * 0.37, 0.004], up, view, shell, color)
          // Wing plates peel away from the horn and close as it bites.
          let hinge = crown + side * (0.17 * sign)
          let outer = side * sign * (0.23 + 0.54 * sweep)
          let length = axis * (0.58 + 0.51 * reach + 0.24 * k.kick)
          let fan = up * (0.18 + 0.38 * sweep)
          let seam = hinge - length * 0.63 + outer * 0.59 + fan
          let endplate = hinge - length + outer + fan
          let shellRidge = V(0.11, 0.61, 0.61)
          let crest = V(0.15, 0.39, 0.72)
          let edge = V(0.61, 0.99, 0.21)
          let base = V(0.017, 0.093, 0.16)
          let bi = outer * 0.35 + fan * 0.15 + side * sign * 0.06
          let depth = up * 0.12
          let bridge = (hinge + seam) * 0.5
          let point = (seam + endplate) * 0.5
          knuckleFaces(
            [
              Bevel(hinge, bi * 0.28, depth * 0.28, base),
              Bevel(bridge, bi * 0.91, depth * 0.87, shellRidge),
              Bevel(seam, bi, depth, crest),
              Bevel(point, bi * 0.68, depth * 0.67, shellRidge),
              Bevel(endplate, bi * 0.07, depth * 0.06, edge),
            ], view, live)
          let shine = [hinge, bridge + depth * 0.92, seam + depth, point + depth * 0.69, endplate]
          strip(shine, [.zero, bi * 0.13, bi * 0.18, bi * 0.11, .zero], C(0.67, 1, 0.18, live), 1)
          for j in 0..<3 {
            let f = Float(j) * 0.19
            let vane = seam + (endplate - seam) * f + bi * 0.72
            let tip = vane - length * (0.23 - f * 0.19) + outer * (0.26 - f * 0.37)
            let spine = vane + depth * 0.26
            quad(vane - bi * 0.41, spine, tip, vane + length * 0.11, color, shell)
          }
        }
      }
      bend(axis, C(root, 0.51 * live), C(tip, live * reach))
      arcLight(tip, view, large ? 0.52 : 0.23, large ? color : cream)
    }
    guard h >= 0 else { return }
    let dir = normalize(axis + up * (large ? 0.81 : 0.41))
    let power: Float = large ? 1.41 : 0.69
    let fly = smooth(h, 0, large ? 13 : 9)
    let heat = 1 - smooth(h, 3, 11)
    let front = mark + axis * (power * fly)
    illuminate(
      Impact(
        source: C(mark, h + 1), impulse: C(dir, power),
        tint: large ? C(0.54, 1, 0.091, 1) : C(1, 0.73, 0.28, 1)))
    if large {
      // The fork scoops a broad curl up from below the target.
      hornWake(mark, axis, h, 0.54 * .pi, true)
    } else {
      bend(axis, C(front, power * heat))
      // Trace the short upward flick with a single ivory edge.
      let cut = smooth(h, 0, 6)
      let tail = mark - axis * 0.29 - up * 0.14
      let end = mark + axis * (0.44 * cut) + up * (0.65 * cut)
      let bow = (tail + end) * 0.5 + axis * (0.19 * cut)
      strip([tail, bow, end], [.zero, up * (0.09 * cut), .zero], C(1, 0.87, 0.53, heat), 2)
    }
    burst(mark, dir, view, h * (large ? 1.13 : 1.74), power * 0.81)
  }

  // A short, high dive pulls open two translucent spirals. Horn Drill
  // commits the whole body behind a screw with three moving cutting edges.
  private mutating func screw(_ k: Horn, _ root: V, _ mark: V, _ axis: V, _ view: V) {
    let h = k.hit
    let dive = k.move == .drillPeck
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let wind = smooth(k.age, 10, 94)
    let spool = smooth(k.age, 91, 177)
    let hold = wind * (1 - smooth(h, dive ? 1 : 8, dive ? 9 : 18))
    let tint = dive ? C(0.37, 0.78, 1, 1) : C(1, 0.52, 0.019, 1)
    let angle = k.running * 0.088 + 0.034 * k.age + 0.81 * k.swing + 0.16 * max(0, h)
    let rise = smooth(h, dive ? 0 : 2, dive ? 4 : 7)
    let reach = 0.27 + 0.48 * wind
    let base = root + up * (dive ? 0.83 : 0.64)
    let chamber = base + axis * reach + up * (dive ? -0.36 * spool : 0.47 - 0.64 * spool)
    let tip =
      chamber + (mark - chamber) * k.swing + axis * (0.32 * rise) - up * (dive ? 0.18 * rise : 0)
    let n = normalize(tip - base)
    let right = normalize(cross(n, up))
    let high = cross(right, n)
    if hold > 0 {
      bend(axis, C(base, 0.58 * hold), C(tip, hold * spool))
      let r = hold * (dive ? 0.18 : 0.27)
      let amber = C(1, 0.62, 0.067, hold)
      let iron = C(0.23, 0.19, 0.26, hold)
      let collar = base + (tip - base) * 0.32
      let wrist = base - n * (dive ? 0.17 : 0.31)
      taper(
        [wrist, base, collar, tip], [r * 0.48, r, r * 0.83, 0.004], up, view,
        dive ? C(0.33, 0.15, 0.018, hold) : iron,
        dive ? amber : C(0.93, 0.85, 0.71, hold), angle * 0.83)
      for i in 0..<(dive ? 2 : 3) {
        let spin = angle + Float(i) * (dive ? .pi : 2.094395)
        var blade = [V]()
        var rim = [V]()
        var width = [V]()
        var gleam = [V]()
        for j in 0...29 {
          let f = Float(j) / 29
          let turn = spin + f * (dive ? 5.13 : 8.83)
          let direction = right * cos(turn) + high * sin(turn)
          let base = tip + (wrist - tip) * (1 - f)
          let size =
            dive ? (0.53 - 0.21 * k.swing) * (1 - f * f) : 0.37 * (1 - f) + 0.16 * sin(.pi * f)
          let locus = base + direction * size * hold
          let edge = (direction + n * 0.28) * (sin(.pi * f) * (dive ? 0.10 : 0.12))
          blade.append(locus)
          width.append(edge)
          rim.append(locus + edge)
          gleam.append(edge * 0.29)
        }
        strip(blade, width, dive ? C(0.12, 0.43, 1, 0.82 * hold) : C(1, 0.32, 0.014, hold), 1)
        strip(rim, gleam, dive ? C(0.79, 1, 1, hold) : C(1, 0.93, 0.43, hold), 2)
      }
      arcLight(tip, view, 0.51, C(tint.x, tint.y, tint.z, hold))
    }
    guard h >= 0 else { return }
    let drill = dive ? h : h - 5
    let strength: Float = dive ? 0.93 : 1.46
    let fade = 1 - smooth(drill, 4, 22)
    let dir = normalize(axis + up * (dive ? -0.51 : 0.16))
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, strength), tint: tint))
    if dive {
      let travel = smooth(h, 0, 12)
      bend(axis, C(mark + axis * travel, fade))
    } else {
      hornWake(mark, axis, drill, angle, false)
    }
    // Each chip escapes along a tangent, carrying the spiral's turn
    // into the release. The diving bird sheds long weightless feathers.
    for i in 0..<(dive ? 5 : 8) where fade > 0 {
      let u = Float(i)
      let time = drill - u * (dive ? 0.87 : 0.49)
      if time < 0 { continue }
      let phi = 2.40 * u + 0.081 * time
      let radial = side * sin(phi) + up * cos(phi)
      let tangent = side * cos(phi) - up * sin(phi)
      let velocity = dir * (0.046 + 0.024 * cos(4.3 * u)) + radial * (0.062 + 0.029 * sin(1.6 * u))
      let end = mark + radial * 0.26 + velocity * time + up * (time * (0.042 - 0.00271 * time))
      if end.y < 0.023 { continue }
      let span = tangent * (dive ? 0.23 : 0.16)
      let across = (dir + radial) * 0.067
      let front = end + span
      if dive {
        let white = C(0.71, 0.96, 1, fade)
        quad(end - span, end + across, front, end, white, C(0.092, 0.44, 1, fade))
        quad(end - span, end, front, end - across, white, C(0.17, 0.74, 1, fade))
        strip([end - span * 1.28, end, front], [.zero, across * 0.16, .zero], white, 2)
      } else {
        let amber = C(1, 0.36, 0.03, fade)
        let bright = C(1, 0.91, 0.43, fade)
        quad(end - span, end + across, front, end - across, amber, bright)
        strip([end - velocity * 4, end, front], [.zero, span * 0.31, .zero], amber, 1)
      }
    }
    if !dive && drill >= 0 {
      let air = 1 - smooth(drill, 2, 11)
      arcLight(mark, view, 1.27, C(1, 0.66, 0.092, air * 1.13))
    }
    if drill >= 0 { burst(mark, dir, view, drill * 1.42, strength * 0.83) }
  }

  // Pinch the air at the point, then carry the crest forward as the tail
  // unspools. The drill stays coaxial while the fork turns the wake skyward.
  private mutating func hornWake(
    _ mark: V, _ axis: V, _ t: Float, _ phase: Float, _ scoop: Bool
  ) {
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let release = smooth(t, 0, scoop ? 14 : 11)
    let drive = 1 - (1 - release) * (1 - release)
    let air = smooth(t, -5, scoop ? 3 : 0) * (1 - smooth(t, 6, scoop ? 20 : 15))
    let dir = normalize(axis + up * (scoop ? 0.72 : 0.12))
    let high = cross(side, dir)
    if air > 0 {
      let head = mark + dir * (0.12 + 1.43 * drive)
      let length: Float = 0.72 + 0.94 * drive
      let body = scoop ? C(0.49, 1, 0.16, 0.76 * air) : C(1, 0.52, 0.09, 0.81 * air)
      let rim = scoop ? C(0.91, 1, 0.67, air) : C(1, 0.94, 0.66, air)
      for strand in 0..<2 {
        var path = [V]()
        var widths = [V]()
        var lip = [V]()
        var glints = [V]()
        for j in 0...24 {
          let u = Float(j) / 24
          let turn = phase + Float(strand) * .pi + (u - 1) * (scoop ? 3.9 : 6.8)
          let radial = side * cos(turn) + high * sin(turn)
          let radius = 0.22 + 0.25 * (1 - u) + drive * (0.31 + 0.56 * u)
          let point = head - dir * (length * (1 - u)) + radial * radius
          let width = (radial - dir * 0.55) * (sin(.pi * u) * (0.055 + 0.093 * drive))
          path.append(point)
          widths.append(width)
          lip.append(point + width * 0.79)
          glints.append(width * 0.23)
        }
        strip(path, widths, body, 1)
        strip(lip, glints, rim, 2)
      }
    }

    // Part the turf in two banks. Let the centre relax first and the
    // lifted blades drop back along the outside of each bank.
    let spread = smooth(t, 0, scoop ? 18 : 15)
    let front = mark + axis * (1.48 * drive)
    let bank = mark + axis * (0.91 * drive)
    let edge = side * (0.13 + 1.08 * spread)
    let weight = smooth(t, 0, 6) * (1 - smooth(t, 12, scoop ? 29 : 24))
    let core = (scoop ? 1.41 : 1.46) * (1 - smooth(t, 5, 17))
    bend(axis, C(front, core), C(bank + edge, weight), C(bank - edge, weight))
    let fall = (t - (scoop ? 7 : 3)) * 1.04
    for sign: Float in [-1, 1] {
      let outward = side * sign
      let foot = mark + axis * 0.49 + outward * 0.38
      resolveSod(foot, normalize(axis * 0.55 + outward), fall, scoop ? 1.05 : 0.92)
    }
  }
}
