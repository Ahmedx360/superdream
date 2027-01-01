import simd

extension FieldActor {
  var vaulting: Bool { (12...15).contains(action) && phase < 1 }
  var running: Bool { (53...56).contains(action) }
}

extension Pose {
  // Animation follows the actual cartridge action, including scripted jumps.
  // Keep the stance at take-off instead of cycling the legs in mid-air.
  mutating func stride(_ a: FieldActor, toward p: V2, facing: Int32) {
    if (-1..<0).contains(action.w) { action.w = 0 }
    let stance = phase
    let speed = distance(position, p)
    if graphic == 141 {
      // The 12 cyclic samples turn the screw. A full blend avoids both
      // the walk interpolation and the shader's shoulder idle motion.
      position = p
      yaw = Self.angle(facing)
      weight = 1
      phase = stance + 0.023 + min(0.208, 1.88 * speed)
      return
    }
    if graphic == 42 || graphic == 43 || graphic == 213 {
      update(p, facing)
      phase = stance + 0.077 + min(0.24, speed * 1.8)
      lift = -scale * (graphic == 213 ? 0.72 : 0.97) + 0.037 * sin(phase)
      tilt = 0.11 + 0.035 * cos(phase)
      return
    }
    if graphic == 211 {
      update(p, facing)
      let moving = speed > 0.001 && speed < 0.5
      weight = moving ? min(1, weight + 0.16) : weight * 0.87
      phase = stance + 0.26
      lift = (0.24 + 0.058 * sin(phase)) * weight
      return
    }
    if graphic == 95 || graphic == 96 {
      // The movers have separate, non-human pose tracks. The parcel follows
      // the carrier's travel, while the planted helper leans into the table
      // once per three marching-in-place actions (15 active ticks each).
      let carrying = graphic == 95
      let active = carrying ? speed > 0.001 && speed < 0.3 : a.action == 30
      if active {
        phase += 2 * .pi * (carrying ? speed : 1 / 45)
        weight = min(1, weight + 0.4)
      } else if carrying || a.action != 255 {
        weight *= 0.7
      }
      let turn = Self.angle(facing) - yaw
      yaw += atan2(sin(turn), cos(turn)) * 0.29
      position = p
      return
    }
    update(p, facing)
    let hurried = a.id == 255 && speed > 0.1 && !a.surfing && !a.cycling
    let sprint: Float = (a.running || hurried) && speed > 0.035 && speed < 0.36 ? 1 : 0
    action.y += (sprint - action.y) * 0.24
    action.z *= 0.66
    let airborne = 4 * a.phase * (1 - a.phase)
    if a.vaulting {
      phase = stance
      lift = airborne * 0.73
      action.x = airborne
      action.y *= 0.7
      tilt = 0.18 * airborne * (1 - 2 * a.phase)
    } else {
      if action.x > 0 { action.z = 1 }
      action.x = 0
      // For the same travel a running stride is longer, with a brief
      // suspension between contacts. Keep the contact shadow on the floor.
      phase += (stance - phase) * 0.24 * action.y
      lift = 0.061 * action.y * abs(sin(phase))
      tilt = 0.105 * action.y + 0.065 * action.z
      // The ROM has already blinked the sprite in and out. Dip slightly
      // during its cry and pass the remaining fraction to the glint.
      if graphic == 204 && !a.distant {
        let left = fieldScopeRemaining(a.id)
        action.w = -left
        tilt += 0.11 * sin(.pi * left) * left
      }
    }
  }
}

// The field and battle encoders share their eight contact uniforms and one
// transient triangle buffer. No extra draw pass or per-map vertex updates.
struct FieldFooting {
  var wake = FerryWake()
  var surf = SurfWake()
  private var landing: WarpPad?
  typealias C = SIMD4<Float>
  typealias V = SIMD3<Float>
  // Two turns, finishing south, driven by the child task rather than
  // elapsed wall time. The last grounded turn absorbs the landing.
  mutating func land(_ pad: WarpPad?, poses: inout [Int32: Pose]) {
    landing = pad
    guard let pad, var hero = poses[255] else { return }
    let tick = Float(pad.tick)
    let impact = max(0, 1 - abs(tick - 40) / 7)
    hero.yaw = -4 * .pi * (tick / 55)
    hero.lift = 2.3 * pad.altitude
    hero.tilt = 0.17 * impact
    hero.action = C(0.8 * min(1, pad.altitude * 4), 0, impact, 0)
    hero.weight = 0
    hero.flash = 0.20 * impact
    poses[255] = hero
  }

  private func drawPad(_ ink: inout BattleInk, _ pad: WarpPad) {
    // The falling spirals uncoil into a pair of thin arcs across the pad.
    let tick = Float(pad.tick)
    let spread = max(0, (tick - 40) / 15)
    let power = min(1, tick / 9) * (1 - spread)
    guard power > 0 else { return }
    let center = V(pad.hero.x, 0.045, pad.hero.z)
    let lift = pad.altitude * 2.3
    for side in 0...1 {
      var points = [V]()
      var widths = [V]()
      for i in 0...18 {
        let u = Float(i) / 18
        let angle = .pi * Float(side) - tick * 0.22 - 3.6 * u
        let radial = V(sin(angle), 0, cos(angle))
        let height = lift * (1 - u) + 0.43 * u * (1 - spread)
        let radius = 0.43 + 0.17 * (1 - u) + spread * 0.47
        points.append(center + radius * radial + V(0, height, 0))
        widths.append((radial + V(0, 1 - spread, 0)) * (0.072 * sin(.pi * u)))
      }
      let tint = side == 0 ? V(0.25, 0.94, 1) : V(1, 0.85, 0.44)
      ink.strip(points, widths, C(tint, 0.81 * power), 1)
    }
  }

  private struct Contact {
    let point: V2
    let strength, radius: Float
    var age = 0
    var packed: C {
      let recovery = 1 - min(1, Float(age) / 22)
      return C(point.x, point.y, strength * recovery * recovery, radius)
    }
  }
  private struct Spray {
    let point: V2, forward: V2
    let count: Int
    let strength: Float
    let leafy: Bool
    var age = 0
  }
  private var prints: [Contact] = []
  private var sprays: [Spray] = []
  private var track = BattleInk.Turf()
  private var grass = false
  private var pan = false
  private var pulse: C = .zero
  private var phase = 0

  private mutating func decay() {
    for i in prints.indices { prints[i].age += 1 }
    for i in sprays.indices { sprays[i].age += 1 }
    prints.removeAll { $0.age >= 22 }
    sprays.removeAll { $0.age >= 28 }
    pulse.w *= 0.91
    pulse.z += 0.047
  }

  mutating func hold(_ challenge: Bool, hero: Pose?) {
    decay()
    if challenge && grass && !pan, let hero {
      // Only the cartridge's actual encounter pan can stir this second
      // clump ahead of the player. Never roll a second encounter here.
      let facing = V2(sin(hero.yaw), cos(hero.yaw))
      let p = hero.position + 0.27 * facing
      pulse = C(p.x, p.y, 0.11, 1.25)
      sprays.append(Spray(point: p, forward: facing, count: 13, strength: 1.38, leafy: true))
    }
    pan = challenge
    if pan { phase += 1 }
    // The frozen field during the pan should not also freeze footprints.
    if phase > 0 {
      let fade = max(0, 1 - Float(phase) / 20)
      track.tracks.4.z *= fade
      track.tracks.5.z *= fade
      track.tracks.6.z *= fade
      track.tracks.7.z *= fade
    }
  }

  private func tall(_ point: V2, _ field: Follow) -> Bool {
    let x = Int(point.x.rounded())
    let z = Int(point.y.rounded())
    guard x >= 0, z >= 0, x < field.width, z < field.height else { return false }
    switch field.cells[z * field.width + x] & 1023 {
    case 0xd, 0x1c6, 0x1c7: return true
    default: return false
    }
  }

  mutating func sample(_ poses: [Int32: Pose], previous: [Int32: Pose], field: Follow) {
    if previous.isEmpty { self = Self() }
    guard !field.indoor, let hero = poses[255] else { return }
    decay()
    phase = 0
    pan = false
    grass = tall(hero.position, field)
    let near = poses.keys.filter { id in
      guard id != 255 && id != 5 && id != 6 && id != 400, let p = poses[id] else { return false }
      if id >= Ferry.vessel { return false }
      if let g = p.graphic, g == 59 || g == 60 || g == 82 || g == 86 { return false }
      return distance_squared(p.position, hero.position) < 77
    }.sorted { a, b in
      let x = distance_squared(poses[a]!.position, hero.position)
      let y = distance_squared(poses[b]!.position, hero.position)
      return x == y ? a < b : x < y
    }
    var active = [C]()
    for id in [255] + near.prefix(3) {
      guard let actor = poses[id] else { continue }
      let p = actor.position
      let old = previous[id] ?? actor
      let speed = distance(p, old.position)
      if actor.graphic == 42 || actor.graphic == 43 || actor.graphic == 213 { continue }
      let grounded = max(0, 1 - 4.3 * actor.lift)
      let landed = actor.action.z == 1 && old.action.x > 0
      let run = min(1, speed * 8)
      let size: Float = id == 288 ? 0.52 : 0.41
      let radius = size + 0.15 * run
      active.append(C(p.x, p.y, (0.72 + 0.23 * run) * grounded, radius))
      guard speed < 0.4 && (speed > 0.003 || landed) && grounded > 0.45 else { continue }
      let forward = V2(sin(actor.yaw), cos(actor.yaw))
      let foot =
        forward * 0.072 + V2(forward.y, -forward.x) * (cos(actor.phase) >= 0 ? 0.11 : -0.11)
      let heel = p + foot
      let wild = tall(p, field)
      let step = floor((actor.phase + 1.57) / .pi) != floor((old.phase + 1.57) / .pi)
      let entered = wild && !tall(old.position, field)
      if step || entered || landed {
        prints.insert(Contact(point: heel, strength: 0.93, radius: radius), at: 0)
        if wild || landed {
          if landed { pulse = C(p.x, p.y, 0.09, 0.79) }
          sprays.append(
            Spray(
              point: heel, forward: forward, count: landed ? 7 : entered ? 5 : 3,
              strength: landed ? 1.08 : 0.66 + run * 0.23, leafy: wild))
        }
      }
    }
    if sprays.count > 8 { sprays.removeFirst(sprays.count - 8) }
    if prints.count > 4 { prints.removeLast(prints.count - 4) }
    if !prints.isEmpty {
      while active.count < 4 { active.append(.zero) }
      active.append(contentsOf: prints.map(\.packed))
    }
    track.direction = C(0, 0, 0, -Float(active.count))
    while active.count < 8 { active.append(.zero) }
    track.tracks = (
      active[0], active[1], active[2], active[3], active[4], active[5], active[6], active[7]
    )
  }

  func draw(_ turf: inout BattleInk.Turf, ink: inout BattleInk, quiet: Bool) {
    if surf.submerged {
      surf.waterColumn(&turf, &ink, quiet: quiet)
      return
    }
    turf = track
    guard !quiet else { return }
    if let landing { drawPad(&ink, landing) }
    wake.draw(&ink)
    surf.draw(&turf, &ink)
    if pulse.w > 0.055 { turf.fronts.0 = pulse }
    for spray in sprays {
      let k = spray.strength
      for i in 0..<spray.count {
        let seed = Float(i) * 2.4 + spray.point.x + spray.point.y * 0.61
        let t = Float(spray.age - i % 4) / Float(19 + i % 8)
        guard t >= 0 && t < 1 else { continue }
        let away = V2(sin(seed), cos(seed))
        let planar = spray.point + away * (0.035 + k * t * 0.73) - spray.forward * (0.22 * t)
        let h: Float = spray.leafy ? 0.6 : 0.19
        let y =
          (spray.leafy ? 0.19 : 0.02) + k * h * 4 * t * (1 - t) * (0.85 + 0.15 * sin(3 * seed))
        let center = V(planar.x, y, planar.y)
        let spin = seed + t * (4 + 2 * sin(seed))
        let lean = cos(seed - 8 * t)
        let scale: Float = spray.leafy ? 0.092 : 0.04
        let tip = V(cos(spin), lean, sin(spin)) * scale
        let side = V(sin(spin), 0.27, -cos(spin)) * (scale * 0.4)
        let mid = center + V(0, scale * 0.27, 0)
        let alpha = min(1, (1 - t) * 3)
        let leaf = i % 3 == 0 ? V(0.66, 0.83, 0.14) : V(0.28, 0.56, 0.079)
        let tint = spray.leafy ? leaf : V(0.79, 0.57, 0.29)
        let high = C(tint, alpha)
        let low = C(tint * 0.53, alpha)
        ink.quad(center - tip, center + side, center + tip, mid, low, high)
        ink.quad(center - tip, mid, center + tip, center - side, high, low)
      }
    }
  }
}
