import simd

// These are all observations of the other battler. No HP edge, costume
// change or second attack belongs to the gesture.
extension BattleBeat {
  // Give articulated rigs the same emphasis as the root, including the
  // early release before Mirror Move hands off to the called move.
  var impressionQuillForce: Float {
    switch move {
    case .mimic: return 0.45 * timeline.envelope(.announce, 116, 127, 130, 148)
    case .mirrorMove: return 0.62 * timeline.envelope(.announce, 31, 46, 49, 76)
    case .transform: return 0.74 * timeline.envelope(.announce, 76, 101, 105, 131)
    case .sketch: return 0.36 * QuillStroke(age).pressure
    default: return 0
    }
  }

  func poseImpressionQuill(_ p: inout Pose, _ forward: V2, casting: Bool) {
    let across = V2(-forward.y, forward.x)
    let clock = timeline
    switch move {
    case .mimic:
      // A questioning head cock, then a very definite nod. Wait until
      // each curl has crossed the gap before answering it.
      let t = age - (casting ? 47 : 0)
      let sample = MoveTimeline(age: t, hit: -1)
      let cock = sample.envelope(.announce, 15, 35, 45, 72)
      let nod = sample.envelope(.announce, 69, 80, 83, 101)
      let chin = sample.envelope(.announce, 84, 103, 112, 143)
      let weight: Float = casting ? 1 : 0.58
      let study = casting ? clock.envelope(.announce, 6, 34, 59, 83) : 0
      p.position += forward * (0.10 * study + 0.08 * nod * weight)
      p.position += across * ((0.12 * cock - 0.04 * nod) * weight)
      p.yaw += weight * (0.32 * cock - 0.09 * chin)
      p.tilt += 0.14 * study + weight * (0.28 * nod - 0.16 * chin)
      p.action.x += weight * 0.26 * nod
      p.action.y += weight * 0.17 * chin
      p.scale *= 1 + weight * (0.028 * chin - 0.045 * nod)
      p.action.z += weight * 0.24 * cock
    case .mirrorMove:
      guard casting else { return }
      // Catch on the back foot. The edge flips as the shoulder comes through.
      let set = clock.envelope(.announce, 4, 25, 31, 45)
      let turn = clock.envelope(.announce, 31, 46, 49, 76)
      let check = clock.envelope(.announce, 54, 64, 65, 87)
      p.position += forward * (0.21 * turn - 0.12 * set - 0.035 * check)
      p.yaw += 0.52 * set - 0.39 * turn + 0.07 * check
      p.tilt += 0.18 * set - 0.14 * turn + 0.10 * check
      p.scale *= 1 - 0.052 * set + 0.025 * turn
      p.action.x += 0.23 * set + 0.11 * check
      p.action.y += 0.32 * turn
      p.action.z += 0.16 * (set - turn)
    case .transform:
      guard casting else { return }
      // Fold down into the footprint, draw up through the travelling
      // seam, then let the weight catch up with the new silhouette.
      let pool = clock.envelope(.announce, 14, 59, 68, 99)
      let stretch = clock.envelope(.announce, 76, 101, 105, 131)
      let land = clock.envelope(.announce, 117, 131, 134, 162)
      let spring = clock.envelope(.announce, 85, 107, 109, 131)
      p.scale *= 1 - 0.24 * pool + 0.06 * stretch - 0.04 * land
      p.lift += 0.19 * spring
      p.action.x += 0.48 * pool + 0.23 * land
      p.action.y += 0.46 * stretch
      p.tilt += 0.19 * pool - 0.14 * stretch + 0.09 * land
      p.yaw += 0.31 * pool - 0.22 * stretch
      p.flash += 0.22 * clock.envelope(.announce, 72, 99, 105, 130)
    case .sketch:
      guard casting else { return }
      let look = clock.envelope(.announce, 6, 32, 41, 60)
      let pen = QuillStroke(age)
      let press = pen.pressure
      let flick = clock.envelope(.announce, 126, 146, 149, 184)
      p.position += forward * (0.09 * look + 0.14 * press - 0.07 * flick)
      p.position += across * (0.24 * pen.offset.x * pen.hold)
      p.yaw += 0.58 * pen.offset.x * pen.hold
      p.tilt += 0.15 * look - 0.42 * pen.offset.y * pen.hold - 0.11 * flick
      p.action.x += 0.17 * press
      p.action.z -= 0.32 * pen.offset.x * pen.hold
    default: break
    }
  }
}

// One continuous line. The nib drags on the downstroke and runs almost
// dry on the long rising exit. Sample the same curve for the writer's lean.
private struct QuillStroke {
  let offset: V2
  let pressure, hold: Float

  init(_ t: Float) {
    let loop = smooth(t, 35, 114)
    let exit = smooth(t, 108, 147)
    let a = loop * 6.1
    let x = -0.44 + 0.50 * loop + 0.32 * sin(a) + 0.63 * exit
    let y = 0.28 * sin(a - 0.7) + 0.56 * exit
    offset = V2(x, y)
    hold = smooth(t, 13, 38) * (1 - smooth(t, 145, 181))
    let load = smooth(t, 35, 43) * (1 - exit)
    let drag = smooth(t, 61, 81) * (1 - smooth(t, 98, 124))
    pressure = load * (0.33 + 0.67 * drag)
  }
}

extension BattleInk {
  mutating func drawImpressionQuill(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V, _ vertical: V
  ) {
    let up = V(0, 1, 0)
    let t = beat.age
    switch beat.move {
    case .mimic:
      for i in 0...1 {
        let local = t - (i == 0 ? 32 : 77)
        guard local > 0 && local < 62 else { continue }
        let fade = smooth(local, 0, 9) * (1 - smooth(local, 46, 62))
        let u = smooth(local, 4, 48)
        let inward = right * beat.side
        let source = target - inward * 0.26
        let catchPoint = root + up * 0.58 + inward * 0.39
        let center = source + (catchPoint - source) * u
        let bow = 4 * u * (1 - u)
        let catchBeat = smooth(local, 37, 48) * (1 - smooth(local, 48, 61))
        let height: Float = i == 0 ? 0.39 : 0.14
        let pivot = center + up * (0.38 + height * bow - 0.085 * catchBeat) + view * 0.32
        let sign: Float = i == 0 ? 1 : -1
        var line = [V]()
        var widths = [V]()
        let first = vertices.count
        for j in 0...20 {
          let f = Float(j) / 20
          let a = sign * ((4.9 + 0.9 * catchBeat) * f + 2.2 * u)
          let radius = right * cos(a) + vertical * sin(a)
          let curl = (0.21 - 0.11 * f) * (1 - 0.36 * catchBeat)
          let trail = inward * (0.32 * bow * (1 - f) * (1 - f))
          line.append(pivot + radius * curl + trail)
          widths.append(radius * (0.039 * smooth(f, 0, 0.68) * smooth(f, 1, 0.84)))
        }
        strip(line, widths, C(1, 0.69, 0.21, fade), 0)
        strip(line, widths.map { $0 * 0.44 }, C(1, 0.95, 0.64, fade), 1)
        anchorPlates(from: first, at: center)
      }
    case .mirrorMove:
      // A single silver flight feather pivots about its shaft. The two
      // vanes exchange light as they pass edge-on.
      let open = beat.timeline.envelope(.announce, 6, 22, 49, 71)
      guard open > 0 else { return }
      let first = vertices.count
      let flip = smooth(t, 27, 49)
      let sweep = smooth(t, 30, 51) - 0.14 * smooth(t, 51, 69)
      let shaft = vertical + right * ((sweep - 0.5) * beat.side * 0.81)
      let across = normalize(cross(shaft, view))
      let span = across * cos(.pi * flip) + view * sin(.pi * flip)
      let pivot = root + axis * 0.78 + right * (beat.side * (0.13 + 0.15 * sweep))
      let base = pivot + up * (0.59 + 0.12 * sweep) - shaft * (0.42 * open)
      let tip = base + shaft * (0.94 * open)
      for side: Float in [-1, 1] {
        let shine = 0.5 + 0.5 * side * cos(.pi * flip)
        for i in 0..<6 {
          let f = Float(i) / 6
          let glint = smooth(abs(t - 39 - 15 * f), 8, 0)
          let light = 0.52 * shine + 0.48 * glint
          let color = C(0.22 + 0.78 * light, 0.54 + 0.46 * light, 1, 0.94 * open)
          let start = base + (tip - base) * (0.13 + 0.71 * f)
          let edge = span * (side * open * (0.15 + 0.08 * sin(.pi * f)))
          let end = start + edge * (1 - f * f) + shaft * (0.17 * open)
          quad(
            start, start + shaft * (0.11 * open), end + shaft * (0.08 * open), end,
            C(0.9, 1, 1, open), color)
        }
      }
      let edge = 0.023 + 0.021 * sin(.pi * flip)
      strip([base, (base + tip) / 2, tip], [.zero, across * edge, .zero], C(1, 1, 1, open), 1)
      anchorPlates(from: first, at: pivot)
    case .transform:
      let land = beat.timeline.envelope(.announce, 126, 132, 133, 153)
      if land > 0 { bend(axis, C(root, 0.31 * land)) }
      let fade = beat.timeline.envelope(.announce, 27, 56, 111, 146)
      guard fade > 0 else { return }
      let rise = smooth(t, 64, 125)
      let close = smooth(t, 108, 144)
      let radius = (0.31 + 0.32 * fade - 0.10 * rise) * (1 - 0.84 * close)
      let across = cross(up, axis)
      for side: Float in [-1, 1] {
        var line = [V]()
        var widths = [V]()
        for i in 0...24 {
          let f = Float(i) / 24
          let a = 2.95 * f + 7 * rise + t * 0.024
          let seam = 0.055 + 0.91 * rise - 0.14 * close
          let h = seam + f * (0.12 + 0.34 * fade)
          let radial = axis * cos(a) + across * sin(a)
          line.append(root + up * h + radial * (radius * side))
          let crest = smooth(abs(f - rise), 0.42, 0)
          widths.append(up * ((0.047 + 0.053 * crest) * sin(.pi * f)))
        }
        strip(line, widths, C(0.84, 0.47, 1, fade), 1)
      }
    case .sketch:
      let fade = beat.timeline.envelope(.announce, 25, 37, 153, 183)
      guard fade > 0 else { return }
      // Keep the wet edge, nib and handle on one plane through lane changes.
      let first = vertices.count
      let x = right * beat.side
      let anchor = root + axis * 0.94
      let page = anchor + up * 0.71 + x * 0.35 + view * 0.24
      var line = [V]()
      var widths = [V]()
      let end = min(147, max(35, t))
      let samples = max(1, Int(ceil((end - 35) / 2)))
      for i in 0...samples {
        let time = min(end, 35 + 2 * Float(i))
        let q = QuillStroke(time)
        let d = QuillStroke(time + 1).offset - QuillStroke(time - 1).offset
        let n = (vertical * d.x - x * d.y) / max(0.00001, length(d))
        line.append(page + x * q.offset.x + vertical * q.offset.y)
        widths.append(n * (0.058 * q.pressure))
      }
      let ink = C(0.075, 0.035, 0.15, fade)
      if t > 35 {
        strip(line, widths, ink, 0)
        let wet = beat.timeline.envelope(.announce, 48, 79, 112, 152)
        if wet > 0 {
          let sheen = zip(line, widths).map { $0 + $1 * 0.56 + view * 0.003 }
          strip(sheen, widths.map { $0 * 0.16 }, C(0.57, 0.39, 0.84, 0.78 * wet), 0)
        }
      }

      let pen = QuillStroke(t)
      let lift = smooth(t, 147, 169)
      let hover = 1 - smooth(t, 24, 35) + lift
      let nib = line[samples] + vertical * (0.15 * hover) + view * (0.01 + 0.12 * hover)
      let lag = QuillStroke(t - 6).offset - pen.offset
      let lean = 0.16 + 0.25 * pen.offset.x - 0.19 * lift
      let handle = vertical * (0.53 - 0.09 * pen.pressure) - x * lean + view * 0.13
      let w = normalize(cross(handle, view)) * 0.047
      let flex = (x * lag.x + vertical * lag.y) * pen.pressure
      let belly = nib + handle * 0.17 + flex * 0.45
      let heel = nib + handle * 0.32 + flex * 0.25
      let ferrule = nib + handle * 0.45
      let cap = nib + handle
      let tuft = w * (1.19 + 0.44 * pen.pressure)
      strip([nib, belly, heel], [w * pen.pressure, tuft, w], ink, 0)
      strip(
        [nib, belly + tuft * 0.42, heel + w * 0.42], [.zero, w * 0.29, w * 0.32],
        C(0.41, 0.26, 0.52, fade), 0)
      let gold = C(1, 0.79, 0.32, fade)
      let amber = C(0.67, 0.23, 0.055, fade)
      quad(heel - w, heel + w, ferrule + w, ferrule - w, amber, gold)
      let ridge = w * 0.25 + view * 0.018
      let rim = w * 0.68
      quad(ferrule - w, cap - rim, cap + ridge, ferrule + ridge, amber, gold)
      quad(ferrule + ridge, cap + ridge, cap + rim, ferrule + w, gold, C(0.46, 0.10, 0.04, fade))
      anchorPlates(from: first, at: anchor)
    default: break
    }
  }
}
