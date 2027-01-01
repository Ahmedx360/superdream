import simd

// These are challenges on the announcement clock. The cartridge owns the
// subsequent condition, including whether it takes at all.
extension BattleBeat {
  var stillGazeForce: Float {
    guard !missed else { return 0 }
    switch move {
    case .glare: return timeline.envelope(.announce, 56, 76, 118, 160)
    case .scaryFace: return timeline.envelope(.announce, 62, 86, 104, 151)
    case .meanLook: return timeline.envelope(.announce, 28, 67, 143, 185) * 0.68
    default: return 0
    }
  }

  var stillGazePressure: Float {
    guard !missed else { return 0 }
    switch move {
    case .glare: return timeline.envelope(.announce, 94, 100, 139, 184)
    case .scaryFace: return timeline.envelope(.announce, 89, 104, 126, 191)
    case .meanLook: return timeline.envelope(.announce, 112, 122, 154, 196)
    default: return 0
    }
  }

  func poseGlare(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      // Show one cheek. The head squares up well before the body uncoils.
      let turn = timeline.envelope(.announce, 9, 46, 54, 72)
      let coil = timeline.envelope(.announce, 20, 55, 62, 87)
      let fix = timeline.envelope(.announce, 61, 77, 139, 193)
      p.yaw += side * (0.34 * turn - 0.046 * fix)
      p.tilt += 0.18 * coil - 0.063 * fix
      p.position += forward * (0.106 * fix - 0.055 * coil)
      p.action.x += 0.16 * coil
      p.action.y += 0.12 * fix
    } else {
      let catchUp = timeline.envelope(.announce, 94, 99, 100, 110)
      let release = timeline.envelope(.announce, 142, 158, 160, 199)
      p.tilt -= 0.16 * catchUp + 0.078 * pressure - 0.064 * release
      p.action.x += 0.14 * pressure + 0.045 * release
      p.position -= forward * (0.065 * pressure)
      p.yaw += side * (0.088 * pressure - 0.04 * release)
    }
  }

  func poseScaryFace(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let duck = timeline.envelope(.announce, 13, 52, 60, 78)
      let rear = timeline.envelope(.announce, 58, 75, 76, 91)
      let plant = timeline.envelope(.announce, 79, 90, 92, 112)
      let lean = timeline.envelope(.announce, 72, 92, 110, 184)
      p.position += forward * (0.29 * lean - 0.12 * duck)
      p.tilt += 0.24 * duck - 0.27 * rear + 0.17 * lean + 0.12 * plant
      p.lift += 0.106 * rear
      p.action.x += 0.23 * duck + 0.18 * plant
      p.action.y += 0.31 * rear + 0.16 * lean
    } else {
      // Chin goes first. The hind foot lands late and has to take the weight.
      let startle = timeline.envelope(.announce, 88, 97, 100, 121)
      let hop = timeline.envelope(.announce, 94, 104, 105, 117)
      let land = timeline.envelope(.announce, 108, 119, 123, 148)
      let retreat = timeline.envelope(.announce, 93, 116, 141, 202)
      p.position -= forward * (0.31 * retreat)
      p.lift += 0.126 * hop
      p.tilt += 0.16 * land - 0.31 * startle - 0.08 * retreat
      p.action.x += 0.22 * land + 0.081 * retreat
      p.yaw -= side * (0.18 * retreat)
    }
  }

  var meanLookStep: Float { timeline.envelope(.announce, 68, 114, 119, 177) }

  func poseMeanLook(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let lower = timeline.envelope(.announce, 17, 63, 151, 205)
      let nod = timeline.envelope(.announce, 103, 116, 118, 142)
      p.tilt += 0.105 * lower + 0.09 * nod
      p.action.x += 0.12 * lower
      p.yaw -= 0.114 * meanLookStep
      p.position += forward * (0.052 * lower)
    } else {
      // Try to step out sideways. The gaze follows and the foot checks short.
      let glance = timeline.envelope(.announce, 49, 85, 98, 127)
      let check = timeline.envelope(.announce, 112, 122, 123, 143)
      let across = V2(-forward.y, forward.x)
      p.position += across * (0.28 * meanLookStep - 0.061 * check)
      p.yaw -= 0.52 * glance - 0.12 * check
      p.action.z += 0.16 * glance - 0.14 * check
      p.action.x += 0.15 * pressure
      p.tilt += 0.13 * pressure
    }
  }
}

extension BattleInk {
  func stillGazeEye(
    _ beat: BattleBeat, _ event: Encounter, _ casterSlot: Int32?,
    _ bones: [Int32: [simd_float4x4]]
  ) -> V {
    let own = beat.side > 0
    let slot = own ? event.allySlot : event.foeSlot
    let species = own ? event.ally.species : event.foe.species
    let body = BattleStage.resting(casterSlot ?? slot, species, event.duel.costumes[slot])
    return body.leerOrigin(bones[slot], ally: own)
  }

  mutating func inkGlare(
    _ beat: BattleBeat, _ eye: V, _ target: V, _ axis: V,
    _ view: V, _ right: V, _ vertical: V
  ) {
    let t = beat.age
    let open = beat.timeline.envelope(.announce, 42, 66, 108, 142)
    let seize = beat.timeline.envelope(.announce, 92, 100, 126, 159)
    guard open + seize > 0 else { return }
    // Hold a vertical slit on the live eye. The pupil flashes shut
    // before the thread pulls tight across the lane.
    let iris = eye + view * 0.105
    let pinch = beat.timeline.envelope(.announce, 67, 81, 94, 123)
    let flare = C(1, 0.16, 0.021, open)
    let ember = C(1, 0.57, 0.07, open)
    let width = right * ((0.32 + 0.27 * pinch) * open)
    let lid = vertical * (0.14 - 0.063 * pinch)
    for sign: Float in [-1, 1] {
      let tip = iris + width * sign
      let fold = iris + width * (0.36 * sign) + lid * 0.17
      strip([iris, fold, tip], [lid, lid * 0.57, .zero], flare, 1)
    }
    let flash = beat.timeline.envelope(.announce, 56, 68, 77, 108)
    let spark = vertical * (0.31 * flash)
    strip([iris - spark, iris, iris + spark], [.zero, right * (0.056 * flash), .zero], ember, 1)
    arcLight(iris, view, 0.46, C(1, 0.13, 0.008, 0.76 * open))
    let thread = beat.timeline.envelope(.announce, 79, 91, 98, 114)
    let end = target + view * 0.22 - axis * 0.31
    if thread > 0 {
      let span = end - iris
      let a = iris + span * smooth(t, 96, 114)
      let b = iris + span * smooth(t, 79, 94)
      let w = vertical * thread
      strip([a, (a + b) * 0.5, b], [w * 0.018, w * 0.053, w * 0.016], flare, 1)
      arcLight(b, view, 0.32, C(1, 0.44, 0.08, thread))
    }
    // Two clipped sparks travel down opposite flanks. No hit ripple
    // or damage flash for a condition.
    if seize > 0 {
      let up = V(0, 1, 0)
      let lateral = cross(up, axis)
      for i in 0..<4 {
        let age = t - 92 - 8 * Float(i)
        guard age > 0, age < 32 else { continue }
        let side: Float = i.isMultiple(of: 2) ? 1 : -1
        var arc = [V]()
        var widths = [V]()
        for j in 0...6 {
          let u = Float(j) / 6
          let v = smooth(age - 13 * (1 - u), 0, 19)
          let tilt: Float = j.isMultiple(of: 2) ? -0.067 : 0.067
          let p = end - up * (v * (end.y - 0.14))
          let reach = sin(.pi * v) * (0.51 + tilt)
          arc.append(p + lateral * (side * reach) + view * (0.15 + tilt))
          widths.append(right * (0.051 * sin(.pi * u)))
        }
        let glow = seize * smooth(age, 0, 4) * (1 - smooth(age, 21, 32))
        strip(arc, widths, C(1, 0.68, 0.039, glow), 1)
      }
    }
  }

  mutating func inkScaryFace(
    _ beat: BattleBeat, _ eye: V, _ root: V, _ axis: V,
    _ view: V, _ right: V, _ vertical: V
  ) {
    let rise = beat.timeline.envelope(.announce, 37, 80, 99, 147)
    guard rise > 0 else { return }
    let first = vertices.count
    let stamp = beat.timeline.envelope(.announce, 84, 92, 94, 119)
    let reveal = beat.timeline.envelope(.announce, 65, 80, 105, 128)
    let jaw = beat.timeline.envelope(.announce, 78, 92, 98, 117)
    let center = eye - view * 0.21 + vertical * (0.51 * rise - 0.14 * stamp)
    let height = vertical * rise
    let depth = view * rise
    let width = right * (0.37 + 0.32 * rise + 0.11 * stamp)
    let plum = C(0.086, 0.018, 0.115, 0.84 * rise)
    let shade = C(0.023, 0.009, 0.049, 0.94 * rise)
    let lacquer = C(0.31, 0.048, 0.085, 0.81 * rise)
    let fang = C(1, 0.76, 0.42, 0.87 * reveal)
    let brow = center + height * 0.24
    let bridge = center + depth * 0.13 - height * 0.09
    let chin = center + depth * 0.064 - height * (0.28 + 0.12 * jaw)
    // A folded mask springs out on the second footfall. Each temple
    // pinches into a swept horn. The jaw drops with the actor's stamp.
    for side: Float in [-1, 1] {
      let wing = width * side
      let crest = center + wing * 0.64 + height * 0.37
      let temple = center + wing * 0.87 - depth * 0.21
      let cheek = center + wing * 0.51 - height * 0.16
      let corner = center + wing * 0.34 - height * (0.29 + 0.042 * jaw)
      let peak = crest + wing * (0.29 * rise) + height * 0.26 - depth * 0.28
      quad(brow, crest, temple, bridge, plum, shade)
      quad(bridge, temple, cheek, corner, shade, plum)
      quad(bridge, corner, chin, chin, shade, shade)
      quad(crest, peak, temple, temple, lacquer, plum)
      quad(crest, peak, crest - wing * 0.23, crest, plum, shade)
      let line = C(0.80, 0.11, 0.052, 0.74 * reveal)
      strip([brow, crest, peak], [.zero, height * 0.063, .zero], line, 1)
      if reveal > 0 {
        let socket = center + wing * 0.38 + depth * 0.13 + height * 0.04
        let slant = wing * 0.26 + height * (0.084 + 0.053 * stamp)
        let slit = height * (0.054 + 0.047 * jaw)
        quad(
          socket - slant, socket + slit, socket + slant, socket - slit,
          C(1, 0.13, 0.04, reveal), C(1, 0.57, 0.07, reveal))
        arcLight(socket, view, 0.22, C(1, 0.12, 0.013, reveal))
        let tooth = corner + height * 0.13 + depth * 0.035
        let tip = tooth - height * (0.12 + 0.11 * jaw) - wing * 0.08
        quad(tooth - wing * 0.11, tooth + wing * 0.07, tip, tip, fang, lacquer)
      }
    }
    anchorPlates(from: first, at: eye)
    if stamp > 0 {
      let rush = smooth(beat.age, 84, 111)
      bend(axis, C(root + axis * (0.19 + rush * 1.56), 0.58 * stamp))
    }
  }

  mutating func inkMeanLook(
    _ beat: BattleBeat, _ target: V, _ axis: V, _ view: V, _ right: V, _ vertical: V
  ) {
    let watch = beat.timeline.envelope(.announce, 43, 90, 151, 193)
    guard watch > 0 else { return }
    let first = vertices.count
    let step = beat.meanLookStep
    let close = beat.timeline.envelope(.announce, 105, 120, 152, 182)
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(target.x, 0.097, target.z) + across * (0.18 * step)
    let offset = right * (0.13 * step * beat.side)
    // Bring it just in front of the wing plane on airborne opponents.
    let hub = foot + up * (target.y + 0.85 + 0.25 * watch) + view * 0.46
    let width = right * (0.57 * watch)
    let height = vertical * ((0.31 - 0.16 * close) * watch)
    let abyss = C(0.026, 0.012, 0.061, 0.91 * watch)
    let violet = C(0.52, 0.24, 0.88, 0.84 * watch)
    let glint = C(0.61, 1, 0.87, watch)
    // The gaze stays put while the iris follows the sidestep. As the
    // lid narrows the two matching shadows close around the feet.
    for side: Float in [-1, 1] {
      var lid = [V]()
      var lash = [V]()
      var shadow = [V]()
      var edge = [V]()
      for i in -8...8 {
        let u = Float(i) / 8
        let arch = (1 - u * u) * side
        let p = hub + width * u + height * arch - view * (u * u * 0.12)
        if let previous = lid.last { quad(hub, previous, p, hub, abyss, abyss) }
        lid.append(p)
        lash.append(vertical * (0.052 * arch))
        let depth = axis * (0.74 - 0.33 * close)
        shadow.append(foot + across * (0.92 * watch * u) + depth * arch)
        edge.append(axis * (arch * (0.073 + 0.067 * close)))
      }
      strip(lid, lash, violet, 1)
      strip(shadow, edge, abyss, 0)
      if close > 0 {
        let link = hub + width * side
        let heel = foot + across * (0.89 * side)
        let mid = link + (heel - link) * 0.64 + right * (side * 0.21)
        strip([link, mid, heel], [.zero, right * 0.027, .zero], C(0.78, 0.31, 1, 0.7 * close), 1)
      }
    }
    let pupil = hub - offset + view * 0.042
    let arc = height * 0.84
    let rim = width * (0.33 - 0.13 * close)
    quad(pupil - arc, pupil - rim, pupil + arc, pupil + rim, violet, glint)
    let center = pupil + view * 0.015
    quad(
      center - arc * 0.91, center - rim * 0.48, center + arc * 0.91, center + rim * 0.48, abyss,
      abyss)
    sealGleam(center + rim * 0.36 + arc * 0.47, view, 0.089 * watch)
    anchorPlates(from: first, at: target)
  }
}
