import simd

// The two moves share a throw and a partner reveal. All motion is sampled
// from the current command, shutter, palette or warp, including after restore.
struct FieldBloom {
  private typealias V = SIMD3<Float>
  private typealias C = SIMD4<Float>
  private(set) var frame = BloomFrame()
  var active: Bool { frame.phase != BloomIdle }
  var loading: Bool { frame.phase == BloomLoad }
  var opacity: Float { active ? frame.opacity : 1 }
  private var t: Float { min(1, max(0, frame.progress)) }

  mutating func sample() {
    fieldBloomRead(&frame)
  }

  // townActors omits the trainer for a tick during Party return and
  // while the Teleport sprite is off screen. Use the same object event.
  var avatar: FieldActor? {
    guard frame.phase == BloomReturn || frame.phase == BloomRise || frame.phase == BloomLand else {
      return nil
    }
    return FieldActor(
      id: 255, tx: frame.x, tz: frame.z, face: frame.face, action: 0,
      x: Float(frame.x), z: Float(frame.z), phase: 1,
      distant: false, graphic: UInt8(frame.graphic))
  }

  private func ease(_ x: Float) -> Float {
    let u = max(0, min(1, x))
    return u * u * (3 - 2 * u)
  }

  private var root: V { V(Float(frame.x), 0, Float(frame.z)) }
  private var perch: V {
    let side: Float = frame.face == 3 ? -1 : 1
    return root + V(side * 0.91, 0, frame.face == 2 ? -0.28 : 0.38)
  }

  func stage(_ poses: inout [Int32: Pose]) {
    guard var hero = poses[255] else { return }
    switch frame.phase {
    case BloomCall:
      hero.tilt = -0.14 * sin(.pi * t) + 0.13 * t
    case BloomPartner:
      let open = ease(t * 6)
      let recall = ease((t - 0.78) * 4.55)
      let weight = open * (1 - recall)
      hero.tilt = 0.13 * (1 - open)
      if weight > 0.001 {
        let bow = sin(.pi * ease((t - 0.22) * 2))
        var guest = Pose(
          position: V2(perch.x, perch.z), graphic: frame.species,
          yaw: (frame.face == 3 ? 1 : -1) * (0.84 - 0.59 * open))
        guest.scale = 0.73 * weight
        guest.flash = 1 - weight
        guest.tilt = bow * (frame.teleport ? -0.26 : 0.33)
        guest.lift = 0.26 * sin(.pi * open) + (frame.teleport ? 0.35 : 0.07) * bow
        guest.phase = t * 7
        guest.weight = 0.32 * weight
        poses[FieldBreak.partner] = guest
      }
    case BloomRise, BloomLand:
      hero.lift = frame.height
      hero.tilt = (frame.phase == BloomLand ? 0.22 : -0.18) * sin(.pi * t)
    case BloomSettle:
      hero.tilt = 0.19 * (1 - ease(t * 3))
    default: return
    }
    poses[255] = hero
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard active, !quiet, !loading, frame.phase != BloomReturn else { return }
    let up = V(0, 1, 0)
    let coral = C(1, 0.23, 0.37, 1)
    let honey = C(1, 0.77, 0.21, 1)
    let iris = C(0.57, 0.37, 1, 1)
    let mint = C(0.21, 1, 0.88, 1)
    let light = frame.teleport ? mint : honey
    if frame.phase == BloomCall {
      let u = ease(t)
      let hand = root + V(0, 1.08, 0)
      let point = mix(hand, perch + up * 0.42, t: V(repeating: u)) + up * (0.56 * sin(.pi * u))
      let r = V(0.09, 0, 0) * ease(t * 5)
      ink.strip([hand, point], [.zero, r * 0.55], light, 1)
      ink.quad(point - r, point + up * r.x, point + r, point - up * r.x, .one, light)
      return
    }
    let guest = frame.phase == BloomPartner
    let center = guest ? mix(perch, root, t: V(repeating: ease((t - 0.76) * 4.2))) : root
    if frame.teleport {
      // Two broken, counterwound strokes. The trailing ends skim the ground
      // while the tips follow the trainer up through the opening.
      let fade = frame.phase == BloomSettle ? 1 - ease(t) : 1
      let radius: Float = guest ? 0.54 : 0.84
      for strand in 0..<2 {
        var points = [V]()
        var widths = [V]()
        for j in 0...24 {
          let u = Float(j) / 24
          let angle = Float(strand) * .pi + (strand == 0 ? 1 : -1) * (u * 4.9 + t * 2 * .pi)
          let radial = V(cos(angle), 0, sin(angle))
          let height = 0.06 + u * ((guest ? 0.63 : 1.1) + min(2, frame.height))
          points.append(center + radial * radius + up * height)
          widths.append((up + radial * 0.42) * (0.068 * sin(.pi * u) * fade))
        }
        ink.strip(points, widths, strand == 0 ? iris : mint, 1)
      }
      return
    }
    // Folded rose petals, with a separate lit face and a narrow curled tip.
    let clearing = frame.phase == BloomClear
    let spread: Float = guest ? 0.12 * t : clearing ? 1 + 0.3 * (1 - t) : 0.12 + 0.88 * t
    for j in 0..<22 {
      let seed = Float(j) * 2.4
      let angle = seed + spread * 2.8
      let radial = V(cos(angle), 0, sin(angle))
      let tangent = V(-radial.z, 0, radial.x)
      let distance = 0.42 + spread * (1.62 + 0.72 * sin(seed * 3))
      let height = 0.76 + 0.51 * sin(seed + spread * 5.8)
      let p = center + radial * distance + up * height
      let size: Float = 0.116 * (clearing ? t : guest ? ease(t * 4) : 1)
      let wing = (up + tangent * cos(seed)) * (size * 0.58)
      let tip = p + tangent * size
      let base = p - tangent * size
      let fold = p + radial * (size * 0.41)
      ink.quad(base, p + wing, tip, fold, coral, j % 3 == 0 ? honey : .one)
      ink.quad(base, fold, tip, p - wing, coral, C(1, 0.56, 0.67, 1))
    }
  }
}
