import simd

// Only the invitation lives here. The next announcement owns its own
// clock, target and hit count, even if it interrupts the return to rest.
extension BattleBeat {
  var borrowedCallForce: Float {
    switch move {
    case .metronome: return timeline.envelope(.announce, 7, 17, 59, 72)
    case .naturePower: return timeline.envelope(.announce, 17, 27, 30, 47)
    case .assist: return timeline.envelope(.announce, 27, 36, 39, 53)
    default: return 0
    }
  }

  // Let the finger arrive a few frames after the body. Shorten the
  // last stroke and click upright instead of starting another period.
  fileprivate func countingSwing(_ t: Float) -> Float {
    let left = smooth(t, 4, 16) - smooth(t, 18, 34)
    let right = smooth(t, 18, 34) - smooth(t, 36, 50)
    let last = smooth(t, 36, 50) - smooth(t, 51, 59)
    return side * (left - right + 0.73 * last)
  }

  func poseBorrowedCall(_ p: inout Pose, _ forward: V2) {
    let crossLane = V2(-forward.y, forward.x)
    let t = timeline
    switch move {
    case .metronome:
      let rock = countingSwing(age)
      let pick = t.envelope(.announce, 51, 59, 61, 70)
      let nod = t.envelope(.announce, 59, 66, 67, 80)
      p.position += crossLane * (0.074 * rock)
      p.yaw += 0.21 * rock
      p.action.z -= 0.17 * countingSwing(age - 2)
      p.action.x += 0.10 * rock * rock + 0.13 * nod
      p.tilt += 0.12 * nod - 0.16 * pick
    case .naturePower:
      // Press both feet down. The seams meet at the deepest compression,
      // then turn sharply upwards as the caster straightens.
      let press = t.envelope(.announce, 1, 14, 17, 26)
      let settle = t.envelope(.announce, 30, 38, 39, 55)
      p.position += forward * (0.077 * press - 0.044 * force)
      p.tilt += 0.22 * press - 0.19 * force + 0.075 * settle
      p.action.x += 0.34 * press - 0.12 * force + 0.09 * settle
    case .assist:
      // Look back, catch the tap on the outside shoulder and skip
      // round to face the foe again. Sink on the first planted foot.
      let look = t.envelope(.announce, 1, 20, 25, 39)
      let brace = t.envelope(.announce, 18, 27, 29, 34)
      let hop = MoveSculpt.arc(age, 30, 45)
      let land = t.envelope(.announce, 42, 47, 49, 64)
      p.position += forward * (0.13 * force - 0.09 * look + 0.07 * land)
      p.yaw += side * (1.02 * look - 0.31 * hop + 0.12 * land)
      p.action.z += side * (0.18 * look - 0.23 * hop)
      p.tilt += 0.18 * land - 0.14 * look
      p.lift += 0.16 * hop
      p.action.x += 0.21 * brace + 0.24 * land
    default: return
    }
    p.action.y = force
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawCountingHand(
    _ b: BattleBeat, _ root: V, _ axis: V, _ view: V, _ right: V, _ vertical: V
  ) {
    let show = b.force
    guard show > 0 else { return }
    let angle = 0.86 * b.countingSwing(b.age - 3)
    let x = right * cos(angle) - vertical * sin(angle)
    let y = vertical * cos(angle) + right * sin(angle)
    let click = b.timeline.envelope(.announce, 59, 62, 63, 71)
    let wrist = root + V(0, 1.04 + 0.17 * show + 0.09 * click, 0) + axis * 0.26
    let palm = wrist + y * (0.12 * show)
    let ivory = MoveSculpt.Skin(V(0.42, 0.17, 0.09), V(1, 0.86, 0.59), V(1, 0.95, 0.8), 0.1, show)
    let cuff = MoveSculpt.Skin(
      V(0.22, 0.033, 0.04), V(0.89, 0.18, 0.15), V(1, 0.58, 0.24), 0.2, show)
    var glove = MoveSculpt(view)
    let across = x * show * b.side
    let along = y * show
    let depth = view * show
    glove.ball(wrist, across * 0.105, along * 0.043, depth * 0.075, cuff, 8, 4)
    glove.ball(palm, across * 0.129, along * 0.116, depth * 0.073, ivory, 9, 6)
    let knuckle = palm + across * 0.067
    glove.ball(knuckle + along * 0.154, across * 0.048, along * 0.19, depth * 0.049, ivory, 8, 6)
    glove.ball(
      knuckle + across * 0.051 + depth * 0.033, across * 0.052, along * 0.071,
      depth * 0.049, ivory, 7, 4)
    glove.paint(&self)
    // A single gold tick hangs briefly where the fingertip stopped.
    if click > 0 {
      let stop = root + axis * 0.26 + V(0, 1.30, 0) + right * (0.067 * b.side)
      let tip = stop + vertical * (0.51 + 0.11 * smooth(b.age, 62, 71))
      let gold = C(1, 0.75, 0.23, click)
      strip([tip - x * 0.10, tip, tip + x * 0.10], [.zero, y * 0.026, .zero], gold, 2)
      strip([tip - y * 0.14, tip, tip + y * 0.14], [.zero, x * 0.033, .zero], gold, 2)
    }
  }

  mutating func drawGroundIntake(_ b: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    guard !b.missed else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(root.x, 0.042, root.z) + axis * 0.32
    let tint = ground.top * 0.68 + V(0.21, 0.37, 0.20)
    let pull = b.timeline.envelope(.announce, 3, 15, 17, 27)
    if ground.sod && pull > 0 { bend(-axis, C(foot, 0.42 * pull)) }
    for i in 0..<3 {
      let t = b.age - Float(i * 3)
      let live = smooth(t, 1, 8) * (1 - smooth(t, 28, 41))
      guard live > 0 else { continue }
      let a = Float(i - 1) * 1.94
      let ray = axis * cos(a) + across * sin(a)
      var path = [V]()
      var widths = [V]()
      for j in 0...8 {
        let u = Float(j) / 8
        let clock = t - 13 * (1 - u)
        let close = smooth(clock, 0, 15)
        let rise = smooth(clock, 15, 32)
        let reach = 0.83 - 0.69 * close + 0.18 * rise
        let curl = cross(ray, up) * (0.21 * sin(close * .pi) + 0.16 * rise)
        path.append(foot + ray * reach + curl + up * (1.03 * rise))
        let edge = cross(view, up * close - ray * (1 - close))
        widths.append(edge * (0.063 * live * sin(.pi * u)))
      }
      strip(path, widths, C(tint, live), 1)
    }
  }

  mutating func drawAnsweringPaws(
    _ b: BattleBeat, _ root: V, _ axis: V, _ view: V, _ right: V, _ vertical: V
  ) {
    guard !b.missed else { return }
    // Two alternating pads climb from behind. The second squashes
    // against the shoulder, rolls off and vanishes on takeoff.
    for i in 0...1 {
      let t = b.age - Float(i * 12)
      let show = smooth(t, 3, 11) * (1 - smooth(t, 17, 27))
      guard show > 0 else { continue }
      let press = smooth(t, 9, 15) * (1 - smooth(t, 16, 22))
      let turn = b.side * (i == 0 ? -0.41 : 0.32)
      let x = (right * cos(turn) - vertical * sin(turn)) * (show * (1 + 0.23 * press))
      let y = (vertical * cos(turn) + right * sin(turn)) * (show * (1 - 0.25 * press))
      let step = smooth(t, 3, 16)
      let height: Float = i == 0 ? 0.34 : 0.83
      let offset: Float = i == 0 ? 1.03 : 0.71
      let pad =
        root - axis * (offset - 0.24 * step) + view * 0.29
        + V(0, height + 0.23 * step + 0.12 * MoveSculpt.arc(t, 3, 15), 0)
      let rose = MoveSculpt.Skin(
        V(0.34, 0.055, 0.12), V(1, 0.38, 0.39), V(1, 0.76, 0.49), 0.18, show)
      var paw = MoveSculpt(view)
      paw.ball(pad, x * 0.127, y * 0.096, view * (0.045 * show), rose, 8, 4)
      for toe: Float in [-1, 0, 1] {
        let p = pad + x * (0.112 * toe) + y * (0.174 - 0.047 * abs(toe))
        paw.ball(p, x * 0.045, y * 0.056, view * (0.034 * show), rose, 7, 4)
      }
      paw.paint(&self)
    }
  }
}
