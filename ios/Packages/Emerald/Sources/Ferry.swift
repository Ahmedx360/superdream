import simd

// Briney's boat retains its home ID through transfers, even when
// the destination uses a different event for the very same boat.
struct Ferry {
  static let vessel: Int32 = 9100
  private static let helm: Int32 = 9101
  private static let gull: Int32 = 9102

  static func serves(_ map: Int32) -> Bool {
    map == 0x0b00 || (map & 255 == 0 && (19...24).contains(map >> 8))
  }

  static func passenger(_ boat: FieldActor?) -> FieldActor? {
    guard var seat = boat, !seat.distant else { return nil }
    let graphic = ferryPassenger()
    guard graphic >= 0 else { return nil }
    seat.id = 255
    seat.graphic = UInt8(graphic)
    return seat
  }

  private var previous = V2.zero
  private var map: Int32 = -1
  private var velocity = V2.zero
  private var center = V2.zero
  private var yaw: Float = 0
  private var waterTime: Float = 0
  private var travel: Float = 0
  private var crew = false
  private(set) var riding = false
  private var flight: Float = 0
  private var wingPhase: Float = 0
  // Only a witnessed boarding arms the launch. Zero waits for the bow to rise.
  private var launch: Float?
  private(set) var wake = FerryWake()
  private(set) var camera: V2?

  // BPEE can publish the destination two VBlanks ahead of the new
  // coordinates. Compare the observed position in both coordinate systems.
  func waitingForTransfer(_ link: Region.Link) -> Bool {
    guard riding else { return false }
    var actors = [FieldActor](repeating: FieldActor(), count: 24)
    let count = Int(townActors(&actors))
    guard let event = actors.prefix(count).first(where: { $0.graphic == 88 && !$0.distant }) else {
      return false
    }
    let raw = V2(event.x, event.z)
    return distance(raw, previous) < distance(raw + V2(link.x, link.z), previous)
  }

  private func ramp(_ f: Float) -> Float {
    let t = min(1, max(0, f))
    return t * t * (3 - 2 * t)
  }

  mutating func sample(
    _ active: FieldActor?, aboard: Bool, field: Region?, poses: inout [Int32: Pose]
  ) {
    guard let boat = active, let field, var hero = poses[255] else {
      if map != -1 { self = Self() }
      return
    }
    let p = V2(boat.x, boat.z)
    let isCove = field.id == 0x1300
    let isPort = field.id == 0x0b00
    let isBeach = field.id == 0x1800
    let home = isCove ? V2(12, 54) : isBeach ? V2(21, 26) : V2(12, 8)
    let homeID: Int32 = isCove ? 7 : isBeach ? 1 : 4
    let moored = (isPort || isCove || isBeach) && distance(p, home) < 0.01
    let slip = isPort ? 0.83 * ramp((p.y - 5.75) / 2.25) * ramp((20 - p.x) / 6) : 0
    let desired = p - V2(0, slip)
    if map != field.id, let link = field.links.first(where: { $0.id == map }) {
      let delta = V2(link.x, link.z)
      previous += delta
      center += delta
      if let from = camera { camera = from + delta }
      wake.rebase(delta)
    } else if map != field.id || distance(p, previous) > 3 {
      self = Self()
      previous = p
      center = desired
      yaw = moored ? (isPort ? 0 : .pi) : Pose.angle(boat.face)
    }
    map = field.id
    let delta = p - previous
    previous = p
    let speed = length(delta)
    waterTime += 1
    travel += speed
    velocity += (delta - velocity) * 0.24
    let wash = min(1, length(velocity) * 4.2)
    if aboard {
      let angle = Pose.angle(boat.face) - yaw
      let turn = atan2(sin(angle), cos(angle))
      let step: Float = 0.064 + 0.063 * wash
      yaw += min(step, max(-step, turn * 0.24))
    }
    let forward = V2(sin(yaw), cos(yaw))
    let right = V2(forward.y, -forward.x)
    center += (desired - center) * 0.44
    let heave = sin(waterTime * 0.074 + travel * 0.62) * 0.026 + sin(waterTime * 0.12) * 0.013
    let pitch = -0.036 * wash + 0.018 * sin(waterTime * 0.093 + travel * 0.8)
    var hull = Pose(position: center, graphic: 88, yaw: yaw)
    hull.lift = heave
    hull.tilt = pitch
    // Suppress both live and distant aliases when a dock gets its own
    // event back. This does not remove the object from the collision grid.
    for id in poses.keys where poses[id]?.graphic == 88 { poses[id] = nil }
    poses[Self.vessel] = hull

    func onDeck(_ x: Float, _ z: Float, _ g: Int32, _ size: Float) -> Pose {
      let origin = center + right * x + forward * z
      return Pose(
        position: origin, graphic: g, lift: 0.247 + heave - pitch * z, scale: size, tilt: pitch,
        yaw: yaw)
    }
    func step(_ foot: Pose, to deck: Pose, amount: Float) -> Pose {
      var actor = foot
      actor.position += (deck.position - foot.position) * amount
      actor.lift = deck.lift * amount + sin(.pi * amount) * 0.19
      actor.scale += (deck.scale - foot.scale) * amount
      let turn = deck.yaw - foot.yaw
      actor.yaw += atan2(sin(turn), cos(turn)) * amount
      actor.tilt = deck.tilt * amount
      actor.weight *= 1 - amount
      return actor
    }
    // The sailor walks aboard first. The ROM temporarily removes him,
    // then restores him on the gangway after his guest steps ashore.
    // The passenger can already be off the mooring on the first riding tick.
    // Read the previous crew state before the passenger forces it true.
    if !aboard {
      launch = nil
    } else if !riding && crew {
      launch = 0
    }
    let pilot = onDeck(0.312, -0.015, 21, 0.76)
    let pilotKey: Int32 = isCove ? 1008 : 1002
    var embarking: Float = 0
    if let sailor = poses[pilotKey], sailor.graphic == 21, !aboard {
      let rampZ = isPort ? sailor.position.y - 8 : home.y - 1 - sailor.position.y
      embarking = ramp(1 - rampZ)
      crew = embarking > 0.98
      poses[pilotKey] = step(sailor, to: pilot, amount: embarking)
    } else if crew || aboard || (moored && boat.id != homeID) {
      crew = true
      poses[Self.helm] = pilot
      embarking = 1
    }
    let seat = onDeck(-0.326, -0.188, hero.graphic ?? 0, 0.74)
    var amount: Float = aboard ? 1 : 0
    if !aboard && moored && crew {
      if !isPort {
        amount = ramp(hero.position.y - home.y + (boat.id == homeID ? 2 : 1))
      } else {
        amount = ramp(9 - hero.position.y)
      }
      amount *= ramp(1 - abs(hero.position.x - home.x))
    }
    if aboard { hero = seat } else if amount > 0 { hero = step(hero, to: seat, amount: amount) }
    poses[255] = hero
    if aboard || riding || amount > 0 {
      let aim = center + velocity * 4.7
      let target = hero.position + (aim - hero.position) * amount
      camera = camera.map { $0 + (target - $0) * 0.27 } ?? target
    } else if let old = camera, distance(old, hero.position) > 0.02 {
      camera = old + (hero.position - old) * 0.4
    } else {
      camera = nil
    }
    riding = aboard

    var spray: Float = 0
    wingPhase += 0.23
    if embarking > 0 {
      flight += (wash - flight) * 0.08
      var bird = onDeck(-0.19, 1.02, 211, 0.72)
      bird.lift += 0.48
      let perch = bird.lift
      let flying = min(1, flight * 2.5)
      bird.position -= right * (flying * (1.77 + sin(waterTime * 0.027) * 0.4))
      bird.position -= forward * (flying * (1.2 + cos(waterTime * 0.03) * 0.68))
      bird.lift += flying * (1.51 + 0.27 * sin(waterTime * 0.052))
      bird.weight = min(1, flight * 4)
      if var t = launch {
        if t > 0 || wash > 0.6 { t += 1 }
        launch = t < 54 ? t : nil
        // At the cove, throw one fan of spray as Peeko gathers. The last
        // drops fall back before the low pass at tick 36.
        if isCove {
          spray = wash * ramp(t / 6) * (1 - ramp((t - 6) / 8))
        }
        // Open on a raised wing. Two driving beats put Peeko's second
        // downstroke at the bottom of the arc, then resume the cruise rate.
        let beat = ramp((t - 6) / 5)
        if t <= 36 {
          wingPhase = .pi / 2 + max(0, t - 11) / 25 * (2 * .pi + 7 * .pi / 6)
        }
        let gather = ramp(t / 6) * (1 - beat)
        let push = ramp((t - 6) / 12)
        let trail = ramp((t - 10) / 26)
        let dip = ramp((t - 18) / 18)
        let rise = ramp((t - 36) / 18)
        // Clear the rail before falling astern. At speed the 12-tick
        // ridge is 2.46 tiles aft, about one half-span inside the bird.
        let out = 0.19 + 1.43 * push + 0.36 * trail
        let along = 1.02 - 3.48 * trail
        let arc = center - right * out + forward * along
        let crest = perch - 0.055 * gather + 0.58 * push
        let low = crest + (0.315 - crest) * dip
        bird.position = arc + (bird.position - arc) * rise
        bird.lift = low + (bird.lift - low) * rise
        bird.yaw += -0.64 * ramp(t / 10) * (1 - trail) + 0.13 * sin(.pi * rise)
        bird.tilt += 0.22 * gather - 0.28 * beat * (1 - push)
          + 0.24 * sin(.pi * dip) - 0.27 * sin(.pi * rise)
        bird.weight = beat
      }
      bird.phase = wingPhase
      bird.scale *= embarking
      poses[Self.gull] = bird
    }
    wake.sample(center, forward: forward, power: wash, spray: spray, clock: waterTime)
  }
}

// The large passenger ship travels broadside. Do not reuse the small
// launch's steering, seating or cross-map coordinate rebase.
struct LinerRide {
  private var ship: FieldActor?
  private var tick: Float = 0
  private var previous: V2?
  private(set) var camera: V2?
  private(set) var wake = FerryWake()

  mutating func board(_ field: Region?, actors: ArraySlice<FieldActor>) -> FieldActor? {
    var passenger = FieldActor()
    guard let field, let event = actors.first(where: { $0.graphic == 140 && !$0.distant }),
      PropCatalog.liveBerths(field)?[String(event.id)] == -1
    else {
      if ship != nil { self = Self() }
      return nil
    }
    let elapsed = linerPassenger(event.id, &passenger)
    guard elapsed >= 0 else {
      self = Self()
      return nil
    }
    if ship?.id != event.id || elapsed == 0 { self = Self() }
    tick = Float(elapsed)
    ship = event
    return passenger
  }

  mutating func stage(poses: inout [Int32: Pose]) {
    guard let ship, var hero = poses[255], var hull = poses[1000 + ship.id] else { return }
    func ease(_ v: Float) -> Float {
      let t = min(1, max(0, v))
      return t * t * (3 - 2 * t)
    }
    let from = hero.position
    let center = V2(ship.x, ship.z - 0.5)
    let travel = center.x - from.x
    let underway = ease(travel * 1.8)
    let power = min(1, max(0, center.x - (previous?.x ?? center.x)) * 16)
    previous = center
    // The event's slow step repeats every other frame. Float the hull
    // above those exact positions, with a modest lead in the camera pan.
    let clock = tick + travel * 20
    hull.lift = 0.034 * sin(clock * 0.071) * ease(tick / 30)
    hull.tilt = 0.011 * sin(clock * 0.056) * underway
    hull.weight = 0
    poses[1000 + ship.id] = hull
    let aim = from + V2(travel * 0.78 + 0.52 * ease(travel), -1.26 * ease(tick / 54))
    if let last = camera, length(last - aim) < 0.6 {
      camera = last + (aim - last) * 0.34
    } else {
      camera = aim
    }
    // Step through the opening in the rail, then disappear behind the
    // cabin wall before the ship casts off. The game already hid the sprite.
    if tick < 26 {
      let step = ease(tick / 25)
      hero.position.y -= 1.28 * step
      hero.lift = 0.55 * ease(tick / 16) + 0.08 * sin(.pi * step)
      hero.weight = sin(.pi * step)
      hero.phase = 2 * .pi * step
      hero.scale *= 1 - 0.55 * ease((tick - 9) / 14)
      poses[255] = hero
    } else {
      poses[255] = nil
    }
    wake.openSide = 1
    wake.sample(
      center + V2(1.47, 0), forward: V2(1, 0), power: power, spray: underway, clock: clock)
  }
}

// Foam remains at the point of emission and widens into two decaying
// ridges. Rebase the whole trail on a map crossing, including loose spray.
struct FerryWake {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  private struct Wave {
    let origin, normal: V2
    let power, spray, seed: Float
    var age: Float
  }
  // At a quay only the seaward wake is visible.
  var openSide: Float?
  private var history: [Wave] = []
  private var offset = V2.zero

  mutating func rebase(_ delta: V2) { offset += delta }
  mutating func sample(_ center: V2, forward: V2, power: Float, spray: Float, clock: Float) {
    for i in history.indices { history[i].age += 1 }
    history.removeAll { $0.age > 51 }
    let p = center - offset + forward * 0.54
    if power > 0.095 && history.last.map({ distance($0.origin, p) > 0.05 }) != false {
      history.append(
        Wave(origin: p, normal: V2(forward.y, -forward.x), power: power, spray: spray, seed: clock, age: 0))
    }
  }
  func draw(_ ink: inout BattleInk) {
    guard history.count > 1 else { return }
    for side: Float in [-1, 1] {
      if let openSide, openSide != side { continue }
      var prev: (V, V, V, C, C)?
      for wave in history {
        let t = wave.age / 52
        let vigor = wave.power * (1 - t)
        let origin = wave.origin + offset
        let sideway = wave.normal * side
        let n = sin(wave.seed * 0.78 + side)
        let span = 0.716 + wave.age * (0.021 + wave.power * 0.017) + n * 0.044
        let point = origin + sideway * span
        let h: Float = 0.054 + vigor * (0.054 + 0.028 * n)
        let rim = V(point.x, h, point.y)
        let v = V(sideway.x, 0, sideway.y)
        let width = (0.073 + wave.power * 0.112) * (1 - t * 0.53) * (1 + n * 0.37)
        let line = rim - v * width + V(0, 0.028 * vigor, 0)
        let base = line - v * (0.33 + 0.33 * t) - V(0, 0.036, 0)
        let foam = C(0.82, 0.98, 1, vigor * (0.77 + 0.22 * n))
        let blue = C(0.112, 0.68, 0.84, 0.41 * vigor)
        if let (r, l, b, f, c) = prev {
          ink.quad(r, l, line, rim, f, foam)
          ink.quad(l, b, base, line, c, blue)
        }
        prev = (rim, line, base, foam, blue)
        // Torn tips on either side of the bow wave, then detached patches
        // of propeller wash behind the transom.
        let tangent = V(-wave.normal.y, 0, wave.normal.x)
        let tip = rim + v * (0.096 + 0.12 * n)
        if n > -0.21 {
          ink.quad(
            rim - tangent * 0.15, tip, tip + tangent * 0.14, line + tangent * 0.12, foam, blue)
        }
        if wave.age > 3 {
          let aft = V(origin.x, 0.058, origin.y) - tangent * 2.06
          let engine = aft + v * (0.09 + 0.28 * t + 0.094 * sin(2.17 * wave.seed))
          let run = tangent * (0.16 + 0.069 * n)
          let spread = v * (0.18 + 0.08 * n)
          ink.quad(engine + run, engine + spread, engine - run, engine - spread, blue, foam * 0.68)
        }
        let life = wave.age / (10 + 5 * wave.power)
        if life < 1 {
          let flight = life * (1 - life)
          let arc = 0.56 + 0.81 * wave.power + 0.24 * n + 0.72 * wave.spray
          let splash = rim + v * (life * 0.64) + V(0, flight * arc, 0)
          let size = (0.017 + 0.032 * vigor + 0.016 * wave.spray) * (1 - life)
          let up = V(0, size, 0)
          let dx = V(size, 0, size * 0.5)
          ink.quad(splash - dx, splash + up, splash + dx, splash - up, foam, foam)
        }
      }
    }
  }
}
