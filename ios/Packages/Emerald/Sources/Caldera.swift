import simd

// Sootopolis has a second, storm-only layout. The first movie returns
// three charges to the overworld script. On the second visit it instead
// hands off to four sky scenes and leaves Rayquaza over the lagoon.
struct Caldera {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  static let map: Int32 = 0x0700
  private let center = V(31, 0, 44), up = V(0, 1, 0)
  private(set) var arrival = false
  private(set) var visible = false
  private(set) var active = false
  private(set) var cinematic = false
  private(set) var tick = 0
  private var lastClock: UInt32?
  private var t: Float { Float(tick) }
  private var idle: Float = 0
  private var exit: Float { arrival ? 3522 : 1446 }
  private var entrance: Float { arrival ? -522 : -325 }

  private func ramp(_ a: Float, _ b: Float) -> Float {
    let f = min(1, max(0, (t - a) / (b - a)))
    return f * f * (3 - 2 * f)
  }
  private func bell(_ a: Float, _ b: Float, _ c: Float) -> Float {
    ramp(a, b) * (1 - ramp(b, c))
  }
  private var impact: Float {
    guard active else { return 0 }
    if arrival { return bell(113, 137, 174) + bell(272, 301, 361) + bell(1862, 1903, 1975) }
    return bell(107, 134, 181) + bell(226, 258, 327)
      + bell(617, 635, 689) + bell(881, 899, 953) + bell(1145, 1163, 1217)
  }
  private var push: Float {
    guard active else { return 0 }
    if arrival { return bell(74, 137, 221) + bell(228, 301, 383) }
    return bell(70, 134, 217) + bell(215, 258, 353)
      + bell(592, 635, 713) + bell(856, 899, 977) + bell(1120, 1163, 1241)
  }
  private var retreat: Float { active && arrival ? ramp(2033, 2472) : 0 }
  private var sunrise: Float { active && arrival ? ramp(2690, 3138) : 0 }
  private var sky: Float { active && arrival ? ramp(378, 637) * (1 - ramp(1248, 1672)) : 0 }
  private var descent: Float { arrival ? ramp(1371, 1677) : 0 }
  private var bank: Float { arrival ? bell(1288, 1484, 1656) : 0 }
  private var heading: Float { -0.15 + 0.59 * sin(t * 0.009) + 0.58 * bank }
  private var summit: V {
    // Track the descending coil through the clouds. At the handoff
    // its head is directly above event 11 on (31,41).
    let high = 1 - descent
    let circle = (t - 460) * 0.0062
    let wobble = sin(t * 0.044) * 0.17
    let leap = ramp(2734, 2888)
    let altitude = 0.75 + 22 * high + wobble + 0.57 * bell(1750, 1884, 2106)
    return center + V(high * 2.58 * sin(circle), altitude + 13 * leap * leap,
      -3 + 2.6 * high * cos(circle))
  }
  private var convergence: Float { active && arrival ? bell(1682, 1903, 2187) : 0 }

  // The original cinematic is not a field callback. Do not sample the
  // recycled field sprites or call follow.reset inside it. Keep the same
  // terrain resident and return to the real avatar when the loader ends.
  mutating func sample(_ id: Int32, missing: Set<Int32>) -> Region? {
    var signal = CalderaState()
    let mode = id == Self.map || id < 0 ? fieldCalderaRead(&signal) : 0
    guard mode > 0, let city = RegionStream.catalog[Self.map], !missing.contains(Self.map) else {
      if visible { self = Caldera() }
      return nil
    }
    let previous = lastClock
    lastClock = signal.clock
    visible = true
    let second = signal.arrival != 0
    let continuing = active && arrival == second
    arrival = second
    active = mode == 2 && HumanCatalog.url(for: 1009, map: city.id, live: 222) != nil
      && HumanCatalog.url(for: 1010, map: city.id, live: 221) != nil
      && (!second || HumanCatalog.url(for: 1011, map: city.id, live: 207) != nil)
    cinematic = active && signal.cinematic != 0
    let delta = signal.clock &- (previous ?? signal.clock)
    guard active else {
      // Continue at the last movie phase on the stormy lake when control
      // returns, including the transition onto the playable Surf route.
      if previous != nil && delta <= 4 {
        idle = (continuing ? t : idle) + Float(delta)
      } else {
        idle = Float(signal.clock % 14400)
      }
      return nil
    }
    if continuing && delta <= 4 && signal.seed != 0 {
      // The DMA and palette waits between movies have no running sprite
      // timer. Repeated samples of the same VBlank must not advance them.
      tick += Int(delta)
    } else {
      tick = Int(signal.seed)
    }
    return cinematic ? city : nil
  }

  func stage(_ poses: inout [Int32: Pose], near position: V2) {
    guard visible else { return }
    // The virtual camera's graphic can alias a townsperson during reload.
    poses[1127] = nil
    let pair = !active || !arrival || t < 2472
    let close = distance(position, V2(center.x, center.z)) < 17
    let time = active ? t : idle
    if pair && (active || close) {
      for land in [true, false] {
        let id: Int32 = land ? 1009 : 1010
        let sign: Float = land ? 1 : -1
        let reach: Float = 0.97 * push - 0.43 * convergence
        var p = Pose(position: V2(31 - sign * (3 - reach), 44), graphic: land ? 222 : 221,
                     yaw: sign * .pi * 0.5)
        p.weight = 1
        p.scale = land ? 0.81 : 0.89
        let give = bell(1761, 1938, 2144) * convergence
        let sink = (land ? ramp(2119, 2472) : ramp(2021, 2402)) * retreat
        p.phase = time * (land ? 0.018 : 0.045) + push * 2.1 + sign
        p.tilt = -0.067 + 0.18 * push - 0.17 * give + sink * 0.42
        p.lift = (land ? 0.156 : 0.079 + 0.081 * sin(p.phase)) + push * 0.22
        p.lift -= (land ? 3.85 : 2.3) * sink
        poses[id] = p
      }
    } else if active {
      poses[1009] = nil
      poses[1010] = nil
    }
    if active && arrival {
      if (395..<2888).contains(tick) {
        let point = summit
        var p = Pose(position: V2(point.x, point.z), graphic: 207, yaw: heading)
        p.weight = 1
        p.scale = 1.02 - 0.245 * ramp(2474, 2638)
        let unfold = 1.26 * convergence + 1.55 * ramp(2681, 2792)
        p.phase = 1.47 + 0.27 * sin(t * 0.038) + 1.01 * bank + unfold
        p.tilt = 0.083 * sin(t * 0.037) + 1.37 * bank - 0.35 * ramp(2750, 2862)
        p.lift = point.y
        poses[1011] = p
      } else {
        poses[1011] = nil
      }
    }
  }

  func camera(clip: inout simd_float4x4, eye: inout C, aspect: Float, quiet: Bool) {
    guard active, aspect > 0 else { return }
    let weight = ramp(entrance, -101) * (1 - ramp(arrival ? 3090 : 1267, exit))
    guard weight > 0 else { return }
    let base = V(eye.x, eye.y, eye.z)
    let row = -clip.transpose.columns.3
    let axis = V(row.x, row.y, row.z)
    let lens = clip.transpose.columns.1
    let original = length(V(lens.x, lens.y, lens.z))
    let player = arrival ? V(43, 0.96, 31.36) : V(29, 0.96, 52.36)
    let distance = (clip * C(player, 1)).w
    let focus = base - axis * distance
    let moving = quiet ? Float(0.24) : 1
    let high = arrival ? ramp(350, 649) * (1 - ramp(1481, 1731)) : 0
    let linger = arrival ? ramp(2228, 2613) : 0
    let duel = center + V(0, 1.19 + 1.18 * descent, -0.98 * descent)
    // The local pitch axis is at the tail. Follow the mass of the coil
    // forward as the actor unfolds, not the pivot left behind at the tail.
    let lead = V(sin(heading)*2.41, -0.91, cos(heading)*2.41) * bank
    let aim = duel + high * (summit + lead + up * 1.94 - duel) + V(0, -0.26, -1.98) * linger
    let tremor = moving * impact * V(sin(t*0.97),cos(t*1.71),0) * 0.043
    let target = focus + weight * (aim - focus + tremor)
    let tilted = 0.72 - ramp(-128, 38) * 0.39 + 0.22 * linger
    let startingAngle = asin(min(1, max(-1, axis.y)))
    let angle = startingAngle + (tilted - startingAngle - 0.29*high) * weight
    let pan = (sin(t*0.0121) * 0.25 + 0.49*high) * weight * moving
    let span: Float = 13.83 - 0.9 * push - 6.19 * high + 1.55 * descent - 3.5 * linger
    let framing = span + 1.56 * bank
    let radius = distance + (framing - distance) * weight
    let z = V(sin(pan) * cos(angle), sin(angle), cos(pan) * cos(angle))
    let x = normalize(cross(up, z)), y = cross(z, x), e = target + z * radius
    let zoom = original + (2.34 * min(1, aspect / 0.97) - original) * weight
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

extension Caldera {
  // A honeycomb cooling crust splits apart along shared, irregular faults.
  // Each column has a submerged heel, wet forward face and bevel catching
  // storm light. Keep the feet planted while the edges steam and founder.
  private struct Plate {
    let center: V
    let cap: [V]
    let shade: Float
    let vein: Float
  }

  private static let reef: [Plate] = {
    var plates = [Plate]()
    let radius: Float = 0.331
    let spacing = radius * sqrt(3 as Float)
    var seed: UInt32 = 21415
    func roll() -> Float {
      seed = seed &* 1664525 &+ 1013904223
      return Float(seed >> 16) / 65536
    }
    for row in -4...4 {
      for column in -5...5 {
        let x = spacing * (Float(column) + (row.isMultiple(of: 2) ? 0 : 0.5))
        let z = radius * 1.5 * Float(row)
        let lobe = length(V2(x / 2.59, z / 1.58))
        guard lobe + 0.086 * roll() < 1.12 else { continue }
        let angle = atan2(z, x)
        let lip = max(0, lobe - 0.72)
        let level = 0.145 + 0.055 * roll() - lip * (0.71 - 0.39 * roll())
        let center = V(28.51 + x, level, 44 + z)
        let tilt = V2(roll() - 0.5, roll() - 0.5)
        let spread = 0.868 + roll() * 0.121
        var vertices = [V]()
        for j in 0..<6 {
          let a = (0.5 + Float(j)) * (.pi / 3)
          let q = V2(cos(a), sin(a)) * radius
          // The distortion at each shared corner is the same for all
          // three adjacent blocks before their individual contractions.
          let u = q.x + x, v = q.y + z
          let shift = V2(sin(u*11 + v*19), sin(v*16 - u*8)) * 0.091
          let b = (q + shift) * spread
          let y = dot(b, tilt) * 0.19 + 0.025 * roll()
          vertices.append(center + V(b.x, y, b.y))
        }
        let vein = max(0, 1 - 0.97 * abs(sin(angle * 3.1 + 2.7 * lobe)))
        plates.append(Plate(center: center, cap: vertices, shade: roll(), vein: vein))
      }
    }
    return plates
  }()

  private func basalt(_ ink: inout BattleInk, camera: V, time: Float, power: Float) {
    let flash = impact
    let push = self.push
    let direction = normalize(camera - center)
    let sink = up * (1 - power) * 0.30
    let plates = Self.reef.sorted { dot($0.center - $1.center, direction) < 0 }
    // Molten rock is recessed between the darker plates.
    for i in 0..<30 {
      func point(_ j: Int) -> V {
        let a = Float(j) * (.pi / 15)
        let r: Float = 1 + 0.055 * sin(11 * a) + 0.034 * sin(7 * a)
        return V(28.51 + 2.15*r*cos(a), 0.006, 44 + 1.38*r*sin(a)) - sink
      }
      let origin = V(28.51, 0.018, 44) - sink
      let ember = 0.44 + 0.41 * sin(Float(i) * 46 + time * 0.014)
      let glow = C(0.82 + ember, 0.13 + ember * 0.49, 0.029, 1)
      ink.quad(origin, origin, point(i+1), point(i), glow, C(0.741, 0.097, 0.012, 1))
    }
    for block in plates {
      let middle = block.center - sink
      guard middle.y > -0.105 else { continue }
      let q = block.shade
      let seam = sin(32*q + time*0.054)
      let heat = block.vein * (0.57 + 0.12*seam + 0.42*push)
      let distance = length(V2(middle.x - 28 - push, middle.z - 44))
      let shade = (0.71 + 0.45*q) * (0.39 + 0.61*min(distance, 1))
      let stone = V(0.126, 0.149, 0.204) * shade
      let centerColor = C(stone + V(0.127, 0.064, 0.042) * heat, 1)
      let edges = block.cap.map { $0 - sink }
      for i in 0..<6 {
        let a = edges[i], b = edges[(i+1)%6]
        let u = (a+b) * 0.5 - middle
        let sheen = max(0, u.x*1.4 - u.z*2.84)
        let spark = heat * max(0, 0.5 + 0.76*sin(Float(i)*5.41 + q*18))
        let facet = stone * (0.84 + 0.23 * sin(Float(i)*8.312 + q))
        let glow = V(1.18, 0.29, 0.057) * (spark * 0.79 + flash*0.096)
        let trim = V(0.26, 0.4, 0.56) * sheen * (0.43 + 0.35*q + flash*0.69)
        if dot(direction, V(u.x, 0, u.z)) > 0 {
          let seam = V(1.0, 0.21, 0.039) * (0.15 + 0.83*heat)
          let base = C(V(0.031, 0.026, 0.052) + glow + seam, 1)
          let lip = C(facet * 0.46 + glow * 0.47, 1)
          ink.quad(a-up*0.225, b-up*0.225, b, a, base, lip)
          if spark > 0.061 {
            let fringe = V(1.21, 0.37, 0.055) * (0.38 + spark*1.28)
            let streak = C(fringe, 1)
            ink.quad(a, b, b-up*0.012, a-up*0.024, streak, C(fringe*0.68, 1))
          }
        }
        let a1 = a + (middle-a)*0.14 + up*0.023
        let b1 = b + (middle-b)*0.14 + up*0.023
        let wet = C(facet + trim + glow * 0.32, 1)
        ink.quad(a, b, b1, a1, C(facet*0.56 + glow + trim, 1), wet)
        ink.quad(a1, b1, middle, middle, wet, centerColor)
      }
    }
  }

  private func steam(_ ink: inout BattleInk, camera: V, time: Float, power: Float) {
    let side = normalize(cross(up, camera - center))
    let plunge = impact
    let charge = push
    for i in 0..<42 {
      let j = Float(i)
      let fraction = j * 0.69631 + time * (0.019 + 0.004 * sin(j * 3.211))
      let age = fraction - floor(fraction)
      let a = j * 2.4 + 0.14 * sin(j + time * 0.013)
      let root = V(28.51 + 2.43*cos(a), 0.015, 44 + 1.61*sin(a))
      let rise = age * (0.35 + 0.27 * sin(2.22*j) + plunge*0.46)
      let hot = 1-age
      let v = root + V(0.43*age, rise, 0.37*age*sin(j))
      let size: Float = 0.17 + 0.37 * age + 0.08 * sin(j)
      let pale = V(0.655, 0.775, 0.934) + V(0.32, 0.021,-0.19) * hot
      let alpha = (0.27+0.21*charge)*sin(.pi*age)*power
      for h in [V2(-1,-1),V2(1,-1),V2(-1,1),V2(-1,1),V2(1,-1),V2(1,1)] {
        let point = v + side * (size*h.x) + up*(size*h.y)
        ink.vertices.append(.init(position: point, color: C(pale, alpha), brush: C(h.x,h.y,11,age+j)))
      }
    }
    // Near breaks of whitewater travel outwards from the fins. The arcs
    // move with the charge but shed rotating, independent chunks of foam.
    for i in 0..<36 {
      let rock = i < 17
      let j = Float(i)
      let f = j*0.648253 + time*(0.023 + 0.009*cos(j))
      let age = f - floor(f)
      let root = V(rock ? 28.51 : 34 - 0.97*charge, 0, 44)
      let a = j*2.407 + 0.27*age
      let r = rock ? 0.91 + age*0.2 : 0.75 + age*(0.52 + 0.27*charge)
      let extent = rock ? V(2.54,0,1.67) : V(1.65,0,1.14)
      let white = C(0.49,0.85,0.985,sin(age * .pi) * power * (0.59 + charge * 0.23))
      var pts = [V](), widths = [V]()
      for k in 0...7 {
        let theta = a + Float(k)*0.077
        let normal = V(cos(theta),0,sin(theta))
        let wobble = cos(j + 13*theta + time*0.084)
        let radius = r + 0.047 * wobble
        let lift = (0.058 + 0.078*plunge) * sin(.pi*age) + wobble*0.038
        pts.append(root + (normal*extent)*radius + up*lift)
        widths.append((normal+up*0.64)*(0.052+0.028*wobble))
      }
      ink.strip(pts,widths,white,1)
    }
  }

  private func wind(_ ink: inout BattleInk, camera: V, beacon: Float, quiet: Bool) {
    let right = normalize(cross(up, camera - center))
    let approach = bell(1346, 1518, 1751)
    let surge = convergence + approach + bell(2686, 2812, 2950)
    if beacon > 0 || surge > 0 {
      let base = summit
      let turns: Float = quiet ? 0.012 : 0.042
      for i in 0..<8 {
        let j = Float(i)
        let f = j*0.6717 + t*0.012
        let age = f - floor(f)
        let r = (1.97 + 1.61 * age) * (0.57 + 0.43*surge)
        let spiral = 0.77 + 0.47 * sin(j * 2.35)
        let lum = sin(.pi*age) * (0.18*beacon + 0.76*surge)
        let dye = i.isMultiple(of: 3) ? C(1, 0.82, 0.067, lum) : C(0.02, 1, 0.64, lum)
        var pts = [V](), widths = [V]()
        for k in 0...18 {
          let s = Float(k) / 18
          let theta = j*2.34 + t*turns + s*spiral*2.16
          let height = (age-0.2) * 5.2 - s * 1.72 + 0.41
          let p = base + V(r*cos(theta), height, r*sin(theta))
          let thickness = (0.025 + 0.059*surge) * (0.43 + sin(.pi*s))
          pts.append(p)
          widths.append((up+right*0.17)*thickness)
        }
        ink.strip(pts,widths,dye,1)
      }
    }
    if quiet { return }
    let strike = impact
    let rain = (1-sunrise) * (1-0.71*sky)
    let low = max(0, camera.y-12)
    for i in 0..<224 where rain > 0 {
      let j = Float(i)
      let f = j*0.47317 + t*(0.017 + 0.0034*sin(j*7.94))
      let age = f - floor(f)
      let offset = V(8.6*sin(j*76.547), low+14*(1-age), 6.8*cos(5.71*j))
      let p = center + offset + V(4.52,0,1.41)*(age-0.5)
      let h = V(0.091,-0.28,0.036) * (0.81 + 0.38*sin(j))
      let w = right * (0.007 + 0.002*sin(j))
      let drop = C(0.59,0.83,1,(0.17 + strike*0.31)*rain)
      ink.quad(p-w,p+w,p+h+w,p+h-w,drop,C(drop.x,drop.y,1,0))
    }
    guard strike > 0.1 else { return }
    // Branches fork from the same trunk for the lifetime of each discharge.
    let epoch = floor((t + 11) / 23)
    let now = strike*strike
    let source = convergence > 0 ? summit + up*0.9 : center + up*1.3
    let tint = convergence > 0 ? C(0.025,1,0.57,now) : C(0.52,0.74,1,now)
    for side: Float in [-1,1] {
      var path = [source], widths = [right*0.014]
      let seed = epoch + side*4.63
      for j in 1...23 {
        let s = Float(j)
        let x = side*(0.21*s + 0.53*sin(0.77*s + seed) + 0.22*cos(s*2.6))
        let p = source + V(x,s*0.319 - 0.23*sin(1.58*s),0.44*sin(s*1.37) - s*0.26)
        let width = right * (0.018 + 0.044*now)
        path.append(p)
        widths.append(width)
        if j%5 == 2 {
          var branch = [p], widthList = [width*0.5]
          for k in 1...5 {
            let u = Float(k)
            branch.append(p + V(-side*u*0.31, 0.23*u + 0.32*sin(seed+s+2.475*u), -0.085*u))
            widthList.append(width*(0.52-0.085*u))
          }
          ink.strip(branch, widthList, tint*0.8, 1)
        }
      }
      ink.strip(path,widths,tint,1)
      ink.strip(path,widths.map { $0 * 4.2 },tint*0.23,1)
    }
  }

  func draw(_ turf: inout BattleInk.Turf, _ ink: inout BattleInk, clip: simd_float4x4,
            eye: C, wave: inout C, legend: LegendState? = nil, quiet: Bool) {
    guard visible else { return }
    if let s = legend {
      // The stage draws everything itself. The town only takes its light.
      turf.direction = C(s.seconds, s.dawn, -30, 0)
      turf.fronts.0 = C(s.flash, s.above, s.mist, s.hole.w)
      turf.fronts.1 = C(s.hole.x, max(s.hole.z, 0.5), s.hole.y, s.heat * s.rock)
      turf.fronts.2 = C(0, s.home, s.shore, 2)
      return
    }
    let camera = V(eye.x, eye.y, eye.z)
    guard active || distance(center, camera) < 26 else { return }
    let time = active ? t : idle
    let power = 1 - retreat
    if power > 0 {
      basalt(&ink, camera: camera, time: time, power: power)
      if !quiet { steam(&ink, camera: camera, time: time, power: power) }
    }
    guard active else { return }
    turf.direction = C(time, 1 - sunrise, -30, 0)
    let flash = quiet ? impact * 0.22 : impact
    let coverage = ramp(entrance, -147) * (1 - ramp(exit-123, exit))
    let beacon: Float = arrival ? ramp(451, 750) * (1-ramp(2490, 2888)) : 0
    turf.fronts.0 = C(flash, push, sky, convergence)
    turf.fronts.1 = C(summit, sunrise)
    turf.fronts.2 = C(beacon, power, quiet ? 0 : 1, coverage)
    // Draw a depth-tested sky beyond the rim of the actual crater. Rays
    // include the viewport extension underneath the on-screen controls.
    let invert = clip.inverse
    for uv in [V2(-1,-1),V2(1,-1),V2(-1,1),V2(-1,1),V2(1,-1),V2(1,1)] {
      let q = invert * C(uv.x, uv.y, 0.95, 1)
      let ray = V(q.x, q.y, q.z) / q.w - camera
      let w = (clip * C(ray, 0)).w
      let layer = camera + ray * (31 / max(0.01,w))
      let brush = C(ray.x, ray.y, 14, time)
      let dye = C(ray.z, sky - sunrise, flash, coverage)
      ink.vertices.append(.init(position: layer, color: dye, brush: brush))
    }
    wind(&ink, camera: camera, beacon: beacon, quiet: quiet)
    if !quiet {
      let q = clip * C(center + up, 1)
      if q.w > 1 && impact > 0 {
        wave = C(0.5 + 0.5 * q.x / q.w, 0.5 - 0.5 * q.y / q.w,
                 0.052 + (1-impact) * 0.81, 0.5 * impact)
      }
    }
  }
}
