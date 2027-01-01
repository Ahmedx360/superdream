import simd

private struct Pincer {
  let move: BattleBeat.Move
  let age, h, prepare, wait, step, cast, grip, letGo, retreat: Float

  init(_ beat: BattleBeat) {
    move = beat.move
    age = beat.missed ? smooth(beat.age, 0, 92) * 200 : min(200, beat.performanceAge)
    let edge = beat.missed ? beat.age - 89 : beat.contact ?? -1
    h = edge - move.contactLead
    let snap = smooth(edge, 0, move.contactLead)
    cast = snap
    let approach = smooth(age, 85, 191)
    step = approach + (1 - approach) * snap
    prepare = smooth(age, 3, 64) * (1 - smooth(age, 70, 131)) * (1 - snap)
    wait = smooth(age, 39, 138) * (1 - snap)
    let long = move == .clamp
    letGo = smooth(h, long ? 10 : 4, long ? 19 : 12)
    grip = snap * (1 - letGo)
    retreat = smooth(h, long ? 14 : 9, 28)
  }

  // Let the body arrive ahead of the jaws. The blades pass each other
  // before the wrists recoil, while the shell keeps its purchase.
  var squeeze: Float {
    switch move {
    case .guillotine: return smooth(h, -4, 0) + 0.13 * smooth(h, 0, 2)
    case .clamp: return smooth(h, -3, 0) + 0.08 * smooth(h, 0, 3)
    default: return smooth(h, -3, 0) + 0.12 * sin(.pi * smooth(h, 0, 5))
    }
  }

  var rebound: Float { sin(.pi * smooth(h, 3, 16)) }

  var striker: Pose {
    let leap = sin(.pi * step)
    let tug = sin(.pi * smooth(h, 1, 14))
    let bounce = 4 * retreat * (1 - retreat)
    let plant = sin(.pi * smooth(h, 21, 30))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .viceGrip:
      p.position = V2(0.17 * leap - 0.13 * grip, (1.27 * step + 0.29 * grip) * (1 - retreat))
      p.tilt = 0.11 * prepare + 0.21 * grip - 0.19 * tug
      p.yaw = 0.39 * wait - 0.57 * grip
      p.lift = 0.17 * leap + 0.09 * tug + 0.16 * bounce
    case .clamp:
      p.position.y = (1.19 * step + 0.37 * grip - 0.21 * prepare) * (1 - retreat)
      p.lift = 0.26 * leap + 0.14 * tug + 0.19 * bounce
      p.tilt = -0.23 * wait + 0.31 * grip - 0.29 * tug
      p.yaw = 0.16 * wait - 0.27 * tug
    case .crabhammer:
      p.position = V2(
        -0.23 * prepare + 0.16 * grip, (1.14 * step + 0.43 * grip - 0.16 * prepare) * (1 - retreat))
      p.tilt = 0.14 * prepare - 0.39 * wait + 0.41 * grip
      p.yaw = -0.37 * wait + 0.58 * grip + 0.21 * tug
      p.lift = 0.47 * leap + 0.18 * rebound + 0.19 * bounce
      p.action.z = -0.18 * wait + 0.22 * grip - 0.15 * rebound
    default:
      // Hold the edges wide before the closing scissor.
      p.position.y = (1.05 * step + 0.52 * grip - 0.21 * prepare) * (1 - retreat)
      p.lift = 0.19 * leap + 0.08 * grip + 0.24 * bounce
      p.tilt = 0.19 * prepare - 0.23 * wait + 0.27 * grip + 0.13 * tug
      p.yaw = 0.16 * wait - 0.19 * grip
      p.action.y = 0.27 * wait
    }
    p.action.x = 0.21 * prepare + 0.21 * tug + 0.16 * plant
    return p
  }

  var target: Pose {
    let crush = smooth(h, 0, 3) * (1 - smooth(h, 5, 11))
    let lift = sin(.pi * smooth(h, 0, 14))
    let skid = smooth(h, 5, 15) - smooth(h, 17, 30)
    let land = sin(.pi * smooth(h, 13, 25))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .viceGrip:
      p.position = V2(-0.14 * lift, 0.19 * lift - 0.29 * skid)
      p.yaw = -0.43 * crush + 0.12 * land
      p.tilt = -0.23 * lift + 0.13 * land
      p.lift = 0.17 * lift + 0.08 * land
    case .clamp:
      p.position.y = 0.17 * lift - 0.27 * skid
      p.yaw = 0.12 * crush - 0.27 * land
      p.tilt = 0.19 * crush - 0.13 * land
      p.lift = 0.22 * lift + 0.11 * land
      p.action.z = 0.16 * lift - 0.09 * land
    case .crabhammer:
      p.position = V2(0.21 * skid, -0.41 * skid)
      p.lift = 0.39 * sin(.pi * smooth(h, 4, 19))
      p.tilt = 0.41 * crush - 0.26 * rebound + 0.09 * land
      p.yaw = 0.34 * skid
      p.action.z = 0.19 * crush
    default:
      p.position.y = -0.59 * skid
      let recoil = sin(.pi * smooth(h, 3, 21))
      p.lift = 0.32 * recoil
      p.tilt = -0.31 * crush + 0.24 * recoil
      p.yaw = 0.32 * crush - 0.21 * skid
      p.action.z = 0.16 * lift
    }
    p.action.x = (move == .crabhammer ? 0.37 : 0.22) * crush + 0.13 * land
    if h >= 0 { p.flash = 0.31 * (1 - smooth(h, 2, 8)) }
    return p
  }
}

extension BattleBeat {
  func posePincer(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = Pincer(self)
    applyStrike(&p, casting ? cue.striker : cue.target, forward, casting, cue.h)
  }
}

extension BattleInk {
  mutating func pincer(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let k = Pincer(beat)
    let t = k.h
    guard t < 30, k.age > 7 || t >= 0 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let v = k.target
    let hit = target + axis * (v.position.y - 0.36) + side * v.position.x - up * v.lift
    let hammer = k.move == .crabhammer
    let bivalve = k.move == .clamp
    let shear = k.move == .guillotine
    let water = hammer || bivalve
    // Keep the open silhouette diagonal even when looking along the hinge.
    let rolled = (shear ? Float(0.58) : 0.32) - 0.49 * dot(side, view)
    let tilt = rolled * (0.51 + 0.49 * k.wait) - (shear ? 0.38 : 0.27) * k.grip
    let spread = side * cos(tilt) + up * sin(tilt)
    let tint = water ? C(0.094, 0.65, 1, 1) : shear ? C(1, 0.066, 0.013, 1) : C(1, 0.43, 0.051, 1)
    let charge = smooth(k.age, 7, 109)
    let live = charge * (1 - smooth(t, bivalve ? 13 : 6, bivalve ? 23 : 17))
    if live > 0 {
      let user = root + up * 0.57 + axis * 0.44
      let extensionRatio = (0.39 * k.step + 0.61 * k.cast) * (1 - 0.57 * k.letGo)
      let reach = user + (target - user - axis * 0.18) * extensionRatio
      illuminate(Impact(tint: tint))
      bend(axis, C(root, 0.59 * live), C(reach, k.cast * live))
      if hammer {
        let swing = 0.14 * smooth(k.age, 166, 200) + 0.86 * k.cast
        let arc = sin(.pi * swing)
        let lift = smooth(k.age, 39, 138)
        let top = user + up * lift * 1.27 - side * 0.39
        let sink = smooth(t, 0, 3) * (1 - smooth(t, 3, 8))
        let rise = 0.46 * k.rebound - 0.18 * sink
        let claw =
          top + (hit - top) * swing + up * (arc * 0.41 + rise)
          + axis * (arc * 0.39 - 0.28 * k.rebound)
        let pitch = 0.24 * lift - 1.51 * swing + 0.51 * k.rebound
        let direction = axis * cos(pitch) + up * sin(pitch)
        let across = cross(side, direction)
        nipper(claw, direction, across, view, open: 0.15 * k.wait, sever: false, live: live)
        // The foot of the column peels up behind the claw. Its crest
        // runs down the same arc a few ticks after the strike.
        let follow = smooth(t, -2, 7)
        let wake = live * (1 - smooth(t, 1, 9))
        let peel = smooth(swing, 0.12, 0.87)
        let foot = V(user.x, 0.055, user.z)
        let crest = top + (hit - top) * follow + up * (0.48 * sin(.pi * follow))
        for i in 0..<6 where wake > 0 {
          let phi = Float(i) * 1.047 + 0.067 * beat.running
          var path = [V]()
          var widths = [V]()
          for j in 0...17 {
            let f = Float(j) / 17
            let angle = phi + f * 2.13
            let radial = side * sin(angle) + axis * cos(angle)
            let column = foot + (claw - foot) * f
            let bow = (up * 0.38 + axis * 0.63) * (4 * f * (1 - f))
            let trail = crest + (claw - crest) * f + bow * (1 - follow)
            let point = column + (trail - column) * peel
            path.append(point + radial * (0.19 + 0.16 * f) * wake)
            widths.append(radial * (0.14 * sin(f * .pi)))
          }
          strip(path, widths, C(0.043, 0.54, 1, wake), 1)
        }
      } else if bivalve {
        shellFan(k, reach, axis, side, view, live)
      } else {
        let part = smooth(k.age, 39, shear ? 174 : 138) - k.squeeze + 0.68 * k.letGo
        nipper(reach, axis, spread, view, open: part, sever: shear, live: live)
      }
    }
    guard t >= 0 else { return }
    let power: Float = hammer ? 1.29 : shear ? 1.41 : 0.81
    let direction = normalize(axis + (hammer ? -up * 1.96 : side * 0.13))
    illuminate(Impact(source: C(hit, t + 1), impulse: C(direction, power), tint: tint))
    let scatter = smooth(t, 0, 18)
    let stem = hit + axis * (1.31 * scatter)
    let edge = side * (1.39 * scatter)
    let fade = 1 - smooth(t, 7, 25)
    bend(direction, C(stem, power * fade), C(stem - edge, fade), C(stem + edge, fade))
    arcLight(hit, view, power, C(tint.x, tint.y, tint.z, 1.29 * (1 - smooth(t, 1, 8))))
    if water {
      shellSpray(hit, t, axis, side, view, hammer)
    } else if shear {
      for sign: Float in [-1, 1] {
        // Trace the blades past the pivot, then leave a widening gap.
        let cut = smooth(t, 0, 7)
        let trail = smooth(t, 4, 21)
        let stroke = normalize(axis * 0.71 + spread * sign)
        let band = (up - axis * 0.33) * fade
        let start = hit - stroke * (0.73 - 1.92 * trail)
        let tip = hit + stroke * (0.39 + 1.14 * cut + 0.53 * trail)
        let line = [start, (start + tip) * 0.5, tip]
        strip(line, [.zero, band * 0.15, .zero], C(1, 0.23, 0.047, fade), 1)
        strip(line, [.zero, band * 0.047, .zero], C(0.87, 0.97, 1, fade), 2)
        resolveSod(hit + side * sign * 0.43, side * sign, t * 1.14, 1.09)
      }
      burst(hit, direction, view, t * 1.29, 1.08)
    } else {
      burst(hit, direction, view, t * 1.49, 0.94)
    }
  }

  // Two short shell halves for a hard pinch. Guillotine has longer,
  // offset lips that scissor through one another across the ribbed joint.
  private mutating func nipper(
    _ center: V, _ axis: V, _ across: V, _ view: V, open: Float, sever: Bool, live: Float
  ) {
    let y = cross(axis, across)
    let hinge = center - axis * (0.57 * live)
    let navy = V(0.063, 0.046, 0.13)
    let red = V(0.89, 0.042, 0.021)
    let copper = V(1, 0.29, 0.034)
    let lip = V(1, 0.74, 0.32)
    let rim = V(0.92, 0.96, 1)
    let u = across * (0.24 * live)
    let v = y * (0.27 * live)
    knuckleFaces(
      [
        Bevel(hinge - axis * 0.38, u * 0.07, v * 0.07, navy),
        Bevel(hinge - axis * 0.31, u * 0.81, v * 0.74, red),
        Bevel(hinge - axis * 0.24, u * 1.14, v, copper),
        Bevel(hinge - axis * 0.17, u * 1.06, v * 0.91, lip),
        Bevel(hinge - axis * 0.14, u, v * 0.81, navy),
        Bevel(hinge, u * 1.11, v * 0.72, red),
      ], view, live)
    for sign: Float in [-1, 1] {
      let out = across * sign
      let arc = axis * cos(open * 0.61) + out * sin(open * 0.61)
      let slope = out * cos(open * 0.61) - axis * sin(open * 0.61)
      let joint = hinge + y * (sign * live * (sever ? 0.14 : 0.033))
      let toe = joint + arc * (live * (sever ? 1.49 : 1.03))
      let tip = toe - slope * (live * (sever ? 0.23 : 0.03))
      let knuckle = joint + (arc * 0.33 + slope * 0.32) * live
      let elbow = (knuckle + tip) * 0.5 + slope * (live * (sever ? 0.13 : 0.16))
      let thick = slope * (live * (sever ? 0.13 : 0.19))
      let face = y * (0.16 * live)
      let blade = sever ? V(0.19, 0.41, 0.63) : red
      let edge = sever ? rim : lip
      knuckleFaces(
        [
          Bevel(hinge, thick * 1.11, face * 0.91, navy),
          Bevel(knuckle, thick * 1.18, face * 1.19, copper),
          Bevel(elbow, thick * 0.77, face * 0.79, blade),
          Bevel((elbow + tip) * 0.5 + slope * 0.039, thick * 0.52, face * 0.51, edge),
          Bevel(tip, thick * 0.013, face * 0.013, rim),
        ], view, live)
      for j in 0..<3 {
        let f = Float(j) * 0.29 + 0.07
        let base = knuckle + (elbow - knuckle) * f - thick * 0.42
        let end = base - slope * (0.21 * live) - arc * (0.053 * live)
        knuckleFaces(
          [
            Bevel(base, arc * (0.077 * live), face * 0.73, blade),
            Bevel(end, arc * (0.011 * live), face * 0.11, lip),
          ], view, live)
      }
      if sever {
        // A broad ground-steel edge catches the light before the cut.
        let corner = knuckle - slope * 0.27
        let edge = tip - arc * 0.17
        let spine = elbow + thick * 0.51
        let gleam = C(0.83, 0.94, 1, live)
        quad(knuckle, spine, tip, corner, C(0.19, 0.33, 0.59, live), gleam)
        quad(corner, tip, edge, corner - arc * 0.041, gleam, C(0.46, 0.86, 1, live))
        strip([corner, (corner + tip) * 0.5, tip], [.zero, thick * 0.63, .zero], gleam, 2)
      }
      let glint = [knuckle - thick, elbow - thick * 0.84, tip]
      strip(glint, [.zero, face * 0.53, .zero], C(1, 0.47, 0.03, live), 1)
      arcLight(tip, view, sever ? 0.43 : 0.29, C(1, 0.37, 0.057, live))
    }
  }

  // Two scallop shells close around a glowing pearl. The fan is solid
  // at the hinge. Its scalloped lip and inner nacre open with the ribs.
  private mutating func shellFan(
    _ k: Pincer, _ center: V, _ axis: V, _ side: V, _ view: V, _ live: Float
  ) {
    let up = V(0, 1, 0)
    let hinge = center - axis * 0.56
    let spread = 0.16 + 0.63 * smooth(k.age, 39, 138) - 0.65 * k.squeeze + 0.49 * k.letGo
    let violet = C(0.31, 0.19, 0.69, live)
    let pink = C(1, 0.42, 0.63, live)
    let shell = C(1, 0.81, 0.63, live)
    let cyan = C(0.11, 0.78, 1, live)
    for sign: Float in [-1, 1] {
      let roll = 0.24 * k.grip - 0.14 * k.wait
      let out = (up * cos(roll) + side * sin(roll)) * sign
      let rimAxis = side * cos(roll) - up * sin(roll)
      let reach = axis * cos(spread) + out * sin(spread)
      let normal = out * cos(spread) - axis * sin(spread)
      func fan(_ f: Float, _ g: Float) -> V {
        let turn = 2.09 * (f - 0.5)
        let leaf = reach * cos(turn) + rimAxis * sin(turn)
        let rib = cos(62.83185 * f)
        let swell = 0.26 * sin(.pi * g) + g * (0.09 + 0.044 * sign)
        let radius = (0.99 - 0.061 * rib) * g
        return hinge + (leaf * radius + normal * (swell - 0.036 * g * rib)) * live
      }
      for index in 0..<20 {
        let a = Float(index) * 0.05
        let b = a + 0.05
        let ridge = index % 2 == 0
        let from = ridge ? violet : cyan
        let to = ridge ? pink : shell
        for j in 0..<5 {
          let t = Float(j) * 0.2
          let lo = from + (to - from) * t
          let hi = from + (to - from) * (t + 0.2)
          quad(fan(a, t), fan(b, t), fan(b, t + 0.2), fan(a, t + 0.2), lo, hi)
        }
        let edge = normal * (0.061 * live)
        let left = fan(a, 1)
        let right = fan(b, 1)
        quad(left - edge, right - edge, right, left, shell, to)
      }
      for i in 0..<10 {
        let f = Float(i) * 0.1 + 0.05
        let point = fan(f, 1)
        let tip = point - normal * (0.14 * live)
        let x = rimAxis * (0.061 * live)
        let y = reach * (0.043 * live)
        knuckleFaces(
          [
            Bevel(point, x, y, V(1, 0.66, 0.63)), Bevel(tip, x * 0.24, y * 0.31, V(0.91, 1, 1)),
          ], view, live)
      }
    }
    arcLight(center, view, 0.63, C(0.69, 0.81, 1, live))
  }

  private mutating func shellSpray(
    _ mark: V, _ h: Float, _ axis: V, _ side: V, _ view: V, _ hammer: Bool
  ) {
    let up = V(0, 1, 0)
    let ripple = 1 - pow(1 - min(h / 24, 1), 2)
    let heat = 1 - smooth(h, 11, 28)
    let floor = V(mark.x, 0.051, mark.z)
    let flow = hammer ? floor : mark
    let foam = V(0.84, 1, 1)
    let ink = V(0.011, 0.21, 0.73)
    let wave = V(0.057, 0.77, 1)
    for i in 0..<(hammer ? 17 : 9) {
      let f = Float(i)
      let angle = f * 2.39996
      let dir = axis * cos(angle) + side * sin(angle)
      let t = h - Float(i % 4) - (hammer ? 0 : 3)
      if t < 0 { continue }
      let speed: Float = hammer ? 0.078 + 0.024 * sin(3.7 * f) : 0.041
      let height: Float = hammer ? 0.17 + 0.036 * cos(5.13 * f) : 0.072 + 0.013 * cos(1.91 * f)
      let at = flow + dir * (0.22 + t * speed) + up * (t * (height - 0.008 * t))
      if at.y < 0.038 { continue }
      let fly = normalize(dir * speed + up * (height - 0.016 * t))
      let front = normalize(cross(fly, up))
      let across = cross(front, fly)
      let scale = smooth(t, 0, 2) * heat * (0.071 + 0.026 * sin(angle * 1.83))
      let stretch = hammer ? 1.09 + 0.89 * abs(fly.y) : 1.13
      let span = fly * (scale * stretch)
      let x = front * scale
      let y = across * scale
      knuckleFaces(
        [
          Bevel(at - span, x * 0.13, y * 0.13, ink),
          Bevel(at, x, y, wave),
          Bevel(at + span * 0.61, x * 0.74, y * 0.71, foam),
          Bevel(at + span, x * 0.021, y * 0.053, foam),
        ], view, heat)
      if hammer && i % 2 == 0 && t < 17 {
        let tail = 1 - smooth(t, 7, 17)
        var path = [V]()
        var widths = [V]()
        for j in 0...6 {
          let u = Float(j) / 6
          let age = max(0, t - (1 - u) * 9)
          let point = flow + dir * (0.22 + age * speed)
          path.append(point + up * (age * (height - 0.008 * age)))
          widths.append(x * (1.51 * sin(.pi * u) * tail))
        }
        strip(path, widths, C(0.051, 0.59, 1, heat * tail), 1)
      }
    }
    if hammer {
      for i in 0..<7 {
        var edge = [V]()
        var width = [V]()
        for j in 0...10 {
          let f = Float(j) * 0.1
          let phi = Float(i) * 0.8976 + f * 0.89
          let dir = axis * cos(phi) + side * sin(phi)
          let front = floor + dir * (0.41 + 1.29 * ripple)
          let foam = sin(.pi * f) * smooth(h, 0, 4) * (1 - smooth(h, 6, 24))
          edge.append(front + up * (0.21 * foam))
          width.append((up - dir * 0.39) * (foam * 0.27))
        }
        strip(edge, width, C(0.26, 0.81, 1, heat), 1)
      }
      resolveSod(floor, axis, h * 1.34, 0.81)
    }
  }
}
