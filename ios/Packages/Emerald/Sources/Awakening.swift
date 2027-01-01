import simd

// The Blue Orb lights Groudon. The Red Orb lights Kyogre. Both sequences
// are driven by the cartridge, right down to the two different footfalls.
struct Awakening {
  static let summitMap: Int32 = 0x5518
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  private(set) var frame: Int32 = -1
  private(set) var ocean = false
  private var summit = false
  var active: Bool { frame >= 0 }
  var available: Bool {
    guard active else { return true }
    let species: Int32 = summit ? 406 : (ocean ? 404 : 405)
    if Duel.catalog?.lookup(species) != nil { return true }
    if challenge { return HumanCatalog.url(for: 1002, map: Self.summitMap, live: 41) != nil }
    if summit { return HumanCatalog.url(for: 1001, map: Self.summitMap, live: 207) != nil }
    let map: Int32 = ocean ? 0x2418 : 0x5b18
    return HumanCatalog.url(for: 1001, map: map, live: ocean ? 197 : 198) != nil
      && HumanCatalog.url(for: 1007, map: map, live: ocean ? 205 : 206) != nil
  }
  private var t: Float { Float(frame) }
  private var basin: V { ocean ? V(17, 0, 38) : V(16, 0, 17) }
  private var trainer: V { basin + V(ocean ? -1 : 0, 0, 4) }
  private var hero: V { basin + V(ocean ? 0 : -1, 0, 4) }
  private var up: V { V(0, 1, 0) }
  private var side: Float { ocean ? -1 : 1 }
  private var orbDye: V { ocean ? V(1, 0.078, 0.028) : V(0.048, 0.29, 1) }
  private var bodyDye: V { ocean ? V(0.04, 0.74, 1) : V(1, 0.24, 0.028) }
  private func ramp(_ a: Float, _ b: Float) -> Float {
    let f = min(1, max(0, (t - a) / (b - a)))
    return f * f * (3 - 2 * f)
  }
  private func bell(_ a: Float, _ b: Float, _ c: Float) -> Float {
    ramp(a, b) * (1 - ramp(b, c))
  }
  private var envelope: Float { bell(0, 63, 106) + bell(106, 157, 199) }
  private var opening: Float { bell(136, 156, 184) }
  private var cry: Float { ramp(438, 467) * (1 - ramp(504, 578)) }
  private var launch: Float { bell(595, 645, 703) }
  private var orbital: Float { ramp(1, 49) * (1 - ramp(114, 179)) }
  private var stride: Float { ramp(254, 288) + ramp(333, 367) }
  private var accent: Float {
    opening + bell(275, 286, 308) + bell(354, 365, 387) + bell(446, 465, 499)
      + bell(639, 654, 679)
  }
  private var orb: V {
    let raise = ramp(0, 63)
    let arc = ramp(72, 143)
    let point = trainer + V(side * (0.32 - 0.26 * arc), 1.11 + 0.89 * raise, -0.31)
    let goal = basin + V(0, ocean ? 1.22 : 1.81, 1.36)
    return point + arc * (goal - point) + up * (0.3 * sin(.pi * arc))
  }
  private var origin: V {
    // Make room for the turning flukes and tail on the water side of
    // the bank. Leave the hero at the real tile next to the leader.
    let recoil = (ocean ? Float(0.84) : 0.55) * ramp(561, 612)
    let flight = ramp(628, 661)
    return basin + V(0, 0, stride - recoil - (3.43 - recoil) * flight * flight)
  }
  private var crest: V {
    let height = ocean ? 0.72 + 0.58 * cry : 1.59 + 0.62 * cry
    return origin + V(0, height, ocean ? 1.29 : 1.03)
  }

  mutating func sample(_ id: Int32, locked: Bool) {
    summit = id == Self.summitMap
    guard locked && (summit || id == 0x5b18 || id == 0x2418) else { frame = -1; return }
    ocean = id == 0x2418
    frame = fieldAwakeningFrame()
  }

  func stage(_ poses: inout [Int32: Pose]) {
    guard active else { return }
    if summit { summitStage(&poses); return }
    let key: Int32 = ocean ? 1002 : 1006
    if var coach = poses[key] {
      coach.tilt = -0.093 * orbital + 0.048 * cry
      coach.lift = 0.024 * sin(orbital * .pi)
      poses[key] = coach
    }
    poses[255]?.tilt = -0.064 * cry
    poses[255]?.lift = 0.023 * accent

    // At 157 the engine replaces object 7 with 1. Both artist meshes
    // follow the same rising seam for a few ticks around this swap. The
    // shader clips opposite halves, also in the shadow pass.
    let old = poses.removeValue(forKey: 1007)
    let fresh = poses.removeValue(forKey: 1001)
    guard frame < 656 else { return }
    let seam = ramp(137, 184)
    if seam < 1 {
      var p = old ?? Pose(position: V2(basin.x, basin.z), yaw: 0)
      p.graphic = ocean ? 205 : 206
      p.scale = 0.84
      p.weight = 1
      p.phase = old?.phase ?? t * (2 * .pi / 216)
      p.action = C(seam, -1, 0, -29)
      p.tilt = -0.036 * opening
      p.lift = 0.081 * opening
      poses[1007] = p
    }
    if seam > 0 {
      var p = fresh ?? Pose(position: V2(basin.x, basin.z), yaw: 0)
      p.graphic = ocean ? 197 : 198
      let stand = ramp(142, 213)
      let inhale = bell(389, 430, 462)
      let wind = bell(546, 609, 641)
      let dive = ramp(625, 656)
      let turn = ramp(592, 645)
      p.position = V2(origin.x, origin.z)
      p.scale = 0.84 + 0.11 * stand
      p.yaw = side * (.pi * turn - 0.07 * sin(.pi * stride))
      p.action = C(seam, 1, 0, -29)
      p.weight = 1
      if ocean {
        p.phase = t * 0.047 + 0.71 * stride + dive * 3
        p.tilt = 0.12 * inhale - 0.21 * cry + 0.56 * dive
        p.lift = 0.32 * stand + 0.09 * sin(p.phase) + 0.74 * cry - 2.52 * dive * dive
      } else {
        p.phase = (.pi * stride) + 0.15 * sin(t * 0.076) + 4 * dive
        p.tilt = 0.18 * (1 - stand) + 0.094 * inhale - 0.202 * cry + 0.19 * wind
        p.lift = -0.4 * (1 - stand) - 0.16 * inhale - 0.2 * wind + 0.09 * cry
        p.lift += 0.11 * bell(609, 625, 637) - 4.17 * dive * dive
      }
      poses[1001] = p
    }
  }

  private func xyz(_ v: C) -> V { V(v.x, v.y, v.z) }

  // Begin and end exactly on the field projection, including the map's
  // off-centre composition. A shoulder push follows the Orb to the basin
  // and eases down to eye level before the visible intake of breath.
  func camera(clip: inout simd_float4x4, eye: inout C, aspect: Float, quiet: Bool) {
    guard active, aspect > 0 else { return }
    if summit {
      summitCamera(clip: &clip, eye: &eye, aspect: aspect, quiet: quiet)
      return
    }
    let blend = ramp(0, 78) * (1 - ramp(661, 731)) * (quiet ? 0.44 : 1)
    guard blend > 0 else { return }
    let axis = -xyz(clip.transpose.columns.3)
    let lens = length(xyz(clip.transpose.columns.1))
    let distance = (clip * C(hero + V(0, 0.96, -0.64), 1)).w
    let base = xyz(eye) - axis * distance
    let push = ramp(69, 164)
    let stand = ramp(151, 236)
    let close = bell(330, 436, 532)
    let advance = ramp(217, 351)
    let exit = ramp(571, 663)
    let lead = (trainer + hero) * 0.5 + V(0, 1.1, -0.79)
    let low = ocean ? Float(1.08) : 1.53
    let height = low + 0.38 * cry - 0.32 * exit
    let root = basin + V(0, height, 0.64 + (origin.z - basin.z) * (1 - exit))
    let target = lead + push * (root - lead)
    let tremor = quiet ? 0 : 0.02 * (accent + 0.68 * cry + 0.86 * launch)
    let aim = base + (target - base) * blend + tremor * V(sin(t * 1.74), cos(t * 2.37), 0)
    let pitch =
      0.59 - 0.088 * push - 0.117 * stand - 0.126 * close + 0.31 * exit + (ocean ? 0.14 : 0)
    let pan = side * blend * (0.46 - 1.14 * ramp(42, 262) + 1.37 * ramp(252, 509) - 0.94 * exit)
    let tilt = asin(axis.y) + (pitch - asin(axis.y)) * blend
    // Move inside the ring of columns before the giant steps towards
    // the bank. Widen the lens as the camera passes the trainer's shoulder.
    let bank = ramp(259, 363) * (1 - ramp(615, 672))
    let span =
      6.82 + 0.64 * push - 1.41 * advance - 0.54 * close + 2.47 * exit
      + (ocean ? 0.91 : 0) - 1.88 * bank
    let radius = distance + (span - distance) * blend
    let zoom =
      lens + ((2.56 - 0.25 * advance - 0.61 * bank) * min(1, sqrt(aspect / 0.86)) - lens) * blend
    project(clip: &clip, eye: &eye, aspect: aspect, aim: aim,
            tilt: tilt, pan: pan, radius: radius, zoom: zoom)
  }

  private func project(clip: inout simd_float4x4, eye: inout C, aspect: Float,
                       aim: V, tilt: Float, pan: Float, radius: Float, zoom: Float) {
    let z = V(sin(pan) * cos(tilt), sin(tilt), cos(pan) * cos(tilt))
    let x = normalize(cross(up, z)), y = cross(z, x), e = aim + z * radius
    let projection = simd_float4x4(rows: [
      C(zoom / aspect, 0, 0, 0), C(0, zoom, 0, 0), C(0, 0, -1.002, -0.1), C(0, 0, -1, 0),
    ])
    let view = simd_float4x4(rows: [
      C(x, -dot(x, e)), C(y, -dot(y, e)), C(z, -dot(z, e)), C(0, 0, 0, 1),
    ])
    clip = projection * view
    eye = C(e, eye.w)
  }
}

extension Awakening {
  // A pressure front belongs to its point of impact. Project it through
  // the exact, extended camera that will be used in the lens pass.
  private func pressure(_ clip: simd_float4x4, wave: inout C) {
    for (tick, center, strength) in [
      (Float(153), crest, Float(0.41)), (286, origin, 0.24), (365, origin, 0.26),
      (461, crest, 0.73), (491, crest, 0.38), (649, basin, 0.58),
    ] {
      let age = (t - tick) / 29
      guard age >= 0, age <= 1 else { continue }
      let q = clip * C(center, 1)
      guard q.w > 0 else { return }
      wave = C(0.5 + 0.5 * q.x / q.w, 0.5 - 0.5 * q.y / q.w,
               0.021 + 0.7 * age * (2 - age), strength * (1 - age) * (1 - age))
      return
    }
  }

  func draw(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk,
            clip: simd_float4x4, eye: C, wave: inout C, quiet: Bool) {
    guard active else { return }
    if summit {
      summitWind(&turf, &ink, clip: clip, eye: eye, wave: &wave, quiet: quiet)
      return
    }
    let strength = ramp(0, 51) * (1 - ramp(667, 730))
    let flare = orbital * (0.88 + 0.39 * envelope)
    let outburst = 0.8 * opening + 0.63 * cry + 0.82 * launch + accent * 0.31
    // While head power is zero, its position still drives the surface
    // sweep and gleam. Keep their center off the trainer's bank as
    // the Orb crosses the water, then hand it back before the split.
    let light = orb
    var head = crest
    if ocean && frame < 136 {
      head += (light - head) * (0.5 * (1 - ramp(98, 136)))
    }
    let settle = ocean ? 1 - ramp(656, 696) : 1
    turf.direction = C(t, ocean ? 1 : 0, -29, 0)
    turf.fronts.0 = C(light, flare)
    turf.fronts.1 = C(head, outburst * (quiet ? 0.44 : 1) * settle)
    turf.fronts.2 = C(strength * settle, ramp(137, 281) * (1 - ramp(646, 676)), launch, cry)
    guard !quiet else { return }
    pressure(clip, wave: &wave)

    // Three inclined orbits contract around the moving orb. Their arcs
    // are depth-tested with both body and terrain, including the far side.
    if orbital > 0 {
      for j in 0..<3 {
        let seed = Float(j)
        let radius = (0.39 + seed * 0.14 + 0.19 * envelope) * orbital
        let phase = t * (0.065 + seed * 0.024) + seed * 2.61
        let a = V(cos(phase * 0.42), 0, sin(phase * 0.42))
        let b = up * cos(seed + 0.45) + cross(a, up) * sin(seed + 0.45)
        var points = [V](), widths = [V]()
        for i in 0...38 {
          let u = Float(i) / 38
          let q = phase + 4.7 * u
          let dir = a * cos(q) + b * sin(q)
          points.append(orb + radius * dir)
          widths.append((0.009 + u * 0.024) * dir)
        }
        ink.strip(points, widths, C(orbDye, flare), 1)
      }
    }

    // Leave a low expanding lip after the last spray falls away.
    let spray = ocean ? 1 - ramp(656, 675) : 1
    for (begin, source, energy) in [
      (Float(145), basin, Float(1.4)), (277, basin + V(0.41, 0, 1), 0.62),
      (357, basin + V(-0.42, 0, 2), 0.67), (453, basin + V(0, 0, 2), 1.36),
      (632, basin, 1.72),
    ] {
      let age = (t - begin) / 78
      if age <= 0 || age >= 1 || settle == 0 { continue }
      let radius = (0.54 + 2.7 * age * (2 - age)) * energy
      let edge = 4 * age * (1 - age)
      for j in 0..<7 {
        let angle = Float(j) * 0.8976 + begin * 0.31
        var points = [V](), widths = [V]()
        for i in 0...15 {
          let u = Float(i) / 15
          let a = angle + 0.92 * u
          let radial = V(cos(a), 0, sin(a))
          let curl = sin(6.28 * u + t * 0.057 + angle) * edge
          let q = radius + 0.07 * curl
          let h = 0.19 + 0.36 * edge * edge * spray + 0.12 * curl * spray
          points.append(source + q * radial + h * up)
          widths.append((up + 0.62 * radial) * (0.035 + 0.11 * edge * (1 - u)))
        }
        ink.strip(points, widths, C(bodyDye, 1.36 * edge * (1 - age) * settle), 1)
      }
      // Each water jet or incandescent chip leaves the lip at its own
      // speed. The heads narrow under gravity before falling back in.
      guard spray > 0 else { continue }
      for n in 0..<67 {
        let seed = Float(n)
        let phase = seed * 2.39996 + begin
        let dt = age * (1.18 + 0.42 * cos(phase)) - 0.16 * (1 + sin(seed * 4.55))
        if dt <= 0 || dt >= 1 { continue }
        let dir = V(sin(phase), 0, cos(phase))
        let r = 0.49 + dt * energy * (2 + 0.69 * sin(seed * 1.73))
        let speed = energy * (3.9 + 2.8 * cos(seed * 5.79))
        let lift = dt * (1 - dt) * speed
        let p = source + r * dir + (0.18 + lift) * up
        let bend = dir * 0.05 + up * ((1 - 2 * dt) * speed * 0.025)
        let view = normalize(xyz(eye) - p)
        let width = (0.012 + 0.007 * cos(phase)) * min(1, 4 * (1 - dt))
        let w = normalize(cross(view, bend)) * width
        let cold = C(bodyDye * 0.19, 0.8 * spray)
        let hot = C(bodyDye * 0.56 + V(repeating: 0.39), 0.94 * spray)
        ink.quad(p - bend, p - w, p + bend, p + w, cold, hot)
      }
    }
  }
}

// Sky Pillar is a third, distinct awakening. Its single actor uses the
// twelve authored steps from shut eyes through a fully extended spine.
extension Awakening {
  private var challenge: Bool { summit && frame >= 1000 }
  private var challengeCry: Float { bell(1000, 1017, 1040) }
  private var roof: V { V(14,0,challenge ? 6 : 7) }
  private var waking: Float { ramp(98, 140) }
  private var raise: Float { ramp(176, 269) }
  private var roar: Float { challenge ? challengeCry : bell(311, 350, 395) + 0.68 * bell(359, 390, 414) }
  private var charge: Float { bell(456, 496, 518) }
  private var release: Float { ramp(494, 531) }
  private var flight: Float { ramp(507, 537) }
  private var storm: Float { bell(478, 514, 538) }
  private var windPower: Float { 0.35*bell(143, 225, 291) + roar + storm }
  private var summitFraming: Float { challenge ? 0.34*challengeCry : ramp(0, 96) * (1 - ramp(648, 740)) }

  private func summitStage(_ poses: inout [Int32: Pose]) {
    poses[1127] = nil
    if challenge {
      poses[1002]?.tilt = -0.068*challengeCry
      poses[255]?.tilt = -0.11*challengeCry
      return
    }
    poses[255]?.tilt = -0.21*release*(1-ramp(648,740)) + 0.107*roar
    poses[255]?.lift = 0.043 * windPower
    guard frame < 538 else {
      poses[1001] = nil
      return
    }
    // Do not follow cardinal turns or the seven freshly queued positions
    // used to fly the sprite offscreen. They are animation cues here.
    var p = Pose(position: V2(roof.x,roof.z), graphic: 207, yaw: 0)
    let pose = 0.54 * ramp(139,197) + 1.05 * raise
    p.phase = pose + 0.27*roar - 0.416*charge + 1.52*release
    p.weight = waking
    p.lift = 0.082*roar + 10.1*flight*flight
    p.yaw = -0.14 * bell(130,195,257) + 0.26 * roar + 2.87 * release
    p.tilt = 0.084 * charge - 0.043 * release
    p.scale = 0.87
    poses[1001] = p
  }

  private func summitCamera(clip: inout simd_float4x4, eye: inout C, aspect: Float, quiet: Bool) {
    let blend = summitFraming * (quiet ? 0.49 : 1)
    guard blend > 0 else { return }
    let axis = -xyz(clip.transpose.columns.3)
    let lens = length(xyz(clip.transpose.columns.1))
    let distance = (clip * C(14, 0.96, 8.36, 1)).w
    let base = xyz(eye) - axis * distance
    let height = 0.61 + 0.98 * raise + 2.15 * bell(491, 524, 538)
    let hold = ramp(524,538)
    let target = roof + V(0,height,0.65 + 0.58*hold)
    let impulse = quiet ? 0 : windPower*0.019
    let tremor = impulse * V(sin(1.54*t), cos(1.29*t), 0)
    let pitch = 0.45 - 0.246 * raise + 0.26 * hold
    let start = asin(min(1,max(-1,axis.y)))
    let tilt = start + (pitch-start)*blend
    let pan = blend * (-0.65 + 1.39 * ramp(80, 359) - 0.92 * ramp(428, 538))
    let span = 5.53 - 0.91 * bell(93, 172, 271) - 0.37 * ramp(456, 522)
    let radius = distance + (span-distance)*blend
    let zoom = lens + ((2.38 - 0.88 * ramp(448, 520)) * min(1, aspect / 0.83) - lens) * blend
    project(clip: &clip, eye: &eye, aspect: aspect, aim: base+(target-base+tremor)*blend,
            tilt: tilt, pan: pan, radius: radius, zoom: zoom)
  }

  private func summitWind(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk,
                          clip: simd_float4x4, eye: C, wave: inout C, quiet: Bool) {
    let energy = windPower
    let power = quiet ? energy * 0.26 : energy
    let high = roof + up*(challenge ? 1.46 : 0.68 + 0.63*raise + 1.24*release)
    turf.direction = C(t, -1, -29, 0)
    turf.fronts.0 = C(roof, challenge ? challengeCry : summitFraming * (1 - ramp(524,538)))
    turf.fronts.1 = C(high, power)
    turf.fronts.2 = C(summitFraming, raise, storm, roar)
    guard !quiet && power > 0 else { return }
    let q = clip*C(high,1)
    if q.w > 1 && roar+storm > 0 {
      wave = C(0.5+0.5*q.x/q.w, 0.5-0.5*q.y/q.w, 0.1+0.41*(1-energy), power*0.36)
    }
    // Fine high-altitude grit starts at the floor and curls into a
    // translucent updraft. Vary its orbital radius and angular velocity.
    let camera = xyz(eye)
    let right = normalize(cross(up, camera-roof))
    for j in 0..<68 {
      let index = Float(j)
      let u = index*0.4132 + t*(0.023 + 0.009*sin(index*2.1))
      let age = u-floor(u)
      let a = index*2.3999 + age*(0.64 + 0.33*sin(index))
      let distance = 1.11 + 0.63*sin(index*2.31) + age*1.32
      let height = 0.073 + (0.42 + 0.28*cos(index))*sin(age * .pi) + storm*age*2.37
      let position = roof + V(cos(a)*distance, height, sin(a)*distance)
      let w = right * (0.008 + 0.011*power)
      let v = V(-sin(a),0.234 + storm,cos(a)) * (0.06 + 0.14*power)
      let hue = j%3 == 0 ? V(1,0.72,0.20) : V(0.4,1,0.71)
      let inkColor = C(hue, 1.45*power*sin(age * .pi))
      ink.strip([position-v,position,position+v], [w,w*0.85,w*0.55], inkColor, 2)
    }

    for j in 0..<8 {
      let index = Float(j)
      let f = 0.319*index + t*0.0164
      let age = f-floor(f)
      let phase = index*3.637 + t*(0.051+0.011*cos(index))
      let fade = sin(age * .pi) * power
      let hue = j%4 == 0 ? V(1,0.64,0.08) : V(0.13,1,0.64)
      var points = [V](), widths = [V]()
      for i in 0...27 {
        let u = Float(i)/27
        let theta = phase + u * (2.83+0.42*sin(index))
        let radius = 0.89 + 1.08*age + 0.31*sin(index + u*2.01)
        let rise = (0.15+0.42*age) + (2.84*storm+0.62*roar) * u*u
        let ray = V(cos(theta),0,sin(theta))
        points.append(roof + ray*radius + up*(rise + 0.11*sin(index+theta)))
        widths.append((ray*0.64+up*0.81)*(0.021 + 0.053*u*power))
      }
      ink.strip(points,widths,C(hue,fade),1)
    }
  }
}
