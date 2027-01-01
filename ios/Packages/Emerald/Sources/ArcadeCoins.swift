import simd

/// The two games share a fluted payout rail. Its port centers and mouth
/// plane drive the dispenser mesh, the guided part of travel and the launch.
struct ArcadeFeed {
  typealias P3 = SIMD3<Float>
  let center: P3, ports: Int, pitch: Float, fast: Bool
  var width: Float { Float(ports) * pitch }
  func x(_ i: Int) -> Float { center.x + (Float(i) + 0.5) * pitch - width * 0.5 }
  static let slots = ArcadeFeed(center: P3(0, -117, 24), ports: 12, pitch: 16.2, fast: true)
  static let wheel = ArcadeFeed(center: P3(45, 31.5, 91), ports: 5, pitch: 16, fast: false)
}

/// Thin rigid disks. Axis support uses the actual coin radius and thickness.
/// A small grid covers just the dish, with sleeping coins kept as colliders.
struct ArcadeCoins {
  typealias P3 = SIMD3<Float>
  struct Coin {
    var place: P3, speed: P3
    var turn: simd_quatf, spin: P3
    var axis = P3(0, 1, 0), restPoint = P3.zero
    var span: Float = thick / 2
    var seated: Float = 0  // Contact time, normalized over the first two thirds of a second.
    var guided = true, touching = false, supported = false
    private static let sleepThreshold: UInt16 = 14
    var calm: UInt16 = 0, confined: UInt16 = 0
    var still: Bool { calm >= Self.sleepThreshold }

    mutating func checkRest(from old: P3) {
      guard !guided && simd_length_squared(spin) < 0.16 else {
        calm = 0
        confined = 0
        return
      }
      let resting = seated >= 1
      if (touching || (resting && calm > 0))
        && simd_distance_squared(place, old) < (resting ? 0.0009 : 0.0002)
      {
        calm += 1
      } else {
        calm = 0
      }
      // A disk wedged against a wall can alternate side contacts without
      // touching a horizontal face, or rattle in a tiny loop. Measure drift
      // over a quarter second. The caller still has to verify support.
      if confined == 0 || simd_distance_squared(place, restPoint) > 0.12 * 0.12 {
        restPoint = place
        confined = 1
      } else {
        confined += 1
        if confined >= 90 {
          calm = Self.sleepThreshold
          confined = 0
        }
      }
    }

    mutating func orient() {
      axis = turn.act(P3(0, 1, 0))
      span = support(axis.y)
    }
    @inline(__always) func support(_ cos: Float) -> Float {
      radius * sqrt(max(0, 1 - cos * cos)) + (thick / 2) * abs(cos)
    }
  }
  static let radius: Float = 5.6, thick: Float = 1.45
  private static let width: Float = 19
  private static let reach2 = 4 * radius * radius + thick * thick
  private static let up = P3(0, 1, 0)
  let feed: ArcadeFeed
  let low, high: SIMD2<Float>
  let floor: Float
  let most: Int
  private let columns: Int
  private var heads: [Int], next: [Int]
  private var awake = [Int]()
  private var nearby = [Int]()
  private(set) var coins = [Coin]()
  private var dice: UInt64 = 0x9E37_79B9_7F4A_7C15
  private var lane = 0
  private var pourTicks = 0
  private var feedCarry: Float = 0.5
  var moving: Bool { !awake.isEmpty }

  static var slots: Self {
    Self(.slots, low: SIMD2(-104, 7), high: SIMD2(104, 84), floor: -156)
  }
  static var wheel: Self {
    Self(.wheel, low: SIMD2(-5, 85), high: SIMD2(95, 120), floor: 2, most: 72)
  }

  private init(
    _ feed: ArcadeFeed, low: SIMD2<Float>, high: SIMD2<Float>, floor: Float, most: Int = 330
  ) {
    (self.feed, self.low, self.high, self.floor, self.most) = (feed, low, high, floor, most)
    columns = Int((high.x - low.x) / Self.width) + 3
    heads = [Int](repeating: -1, count: columns * (Int((high.y - low.y) / Self.width) + 3))
    next = [Int](repeating: -1, count: most)
    coins.reserveCapacity(most)
    awake.reserveCapacity(most)
  }
  mutating func clear() {
    coins.removeAll(keepingCapacity: true)
    awake.removeAll(keepingCapacity: true)
    lane = 0
    pourTicks = 0
    feedCarry = 0.5
  }
  private mutating func roll() -> Float {
    dice ^= dice << 13
    dice ^= dice >> 7
    dice ^= dice << 17
    return Float(dice >> 40) / Float(1 << 24)
  }
  private mutating func either() -> Float { roll() * 2 - 1 }

  /// The cartridge has paid this credit. If a port is still feeding its
  /// previous disk, queue the visual until another port is clear.
  private mutating func dispense() -> Bool {
    if coins.count >= most { return false }
    let fast = feed.fast
    lane = Int(roll() * Float(feed.ports))
    for _ in 0..<feed.ports {
      lane = (lane + (fast ? 5 : 2)) % feed.ports
      let start = P3(feed.x(lane), feed.center.y, feed.center.z - 13.0 - roll() * 1.2)
      if awake.contains(where: { coins[$0].guided && coins[$0].place.x == start.x }) {
        continue
      }
      let coin = Coin(
        place: start, speed: P3(0, 0, fast ? 259 + 21 * roll() : 123 + 21 * roll()),
        turn: simd_quatf(angle: roll() * 6.28, axis: Self.up),
        spin: P3(0, either() * 9, 0))
      awake.append(coins.count)
      coins.append(coin)
      return true
    }
    return false
  }

  private mutating func advance(_ i: Int, _ dt: Float) {
    var c = coins[i]
    // Let the back edge clear the lower sill before the launch angle
    // and the first fraction of a turn start to tilt the disk.
    if c.guided, c.place.z >= feed.center.z + Self.radius + 0.1 {
      c.guided = false
      let fast = feed.fast
      // The exit gate directs some coins down and lets others coast across the dish.
      let toss = roll()
      c.speed.x = either() * (fast ? 58 : 24)
      c.speed.y = fast ? -170 + toss * 125 : -82 + toss * 38
      c.speed.z = fast ? 35 + toss * 170 : 11 + toss * 88
      c.spin = P3(-1.7 + either() * 4.6, c.spin.y * 1.65, either() * 4.1)
    }
    if !c.guided { c.speed.y -= 2000 * dt }
    c.place += c.speed * dt
    let w = simd_length(c.spin)
    if w > 0.0001 {
      c.turn = simd_normalize(simd_quatf(angle: w * dt, axis: c.spin / w) * c.turn)
    }
    if c.touching {
      c.seated = min(1, c.seated + dt * 1.5)
      let own = c.turn.act(Self.up)
      let level = simd_quatf(from: own.y < 0 ? -own : own, to: Self.up)
      c.turn = simd_slerp(c.turn, level * c.turn, min(1, dt * 21))
      c.spin *= max(0, 1 - 13 * dt)
      let drag = max(0, 1 - 8 * dt)
      c.speed.x *= drag
      c.speed.z *= drag
    }
    c.orient()
    c.touching = false
    c.supported = false
    coins[i] = c
  }

  private mutating func walls(_ i: Int) {
    var c = coins[i]
    if c.place.y - c.span < floor {
      c.place.y = floor + c.span
      // A hard first impact on the lined dish also sheds forward momentum.
      if c.speed.y < -62 {
        c.speed.y *= -0.18
        c.speed.x *= 0.62
        c.speed.z *= 0.62
      } else {
        c.speed.y = max(0, c.speed.y)
      }
      c.touching = true
      c.supported = true
    }
    if !c.guided {
      for a in [0, 2] {
        let lo = low[a / 2] + Self.radius + 0.08
        let hi = high[a / 2] - Self.radius - 0.08
        if c.place[a] < lo {
          c.place[a] = lo
          c.speed[a] = abs(c.speed[a]) * 0.54
        }
        if c.place[a] > hi {
          c.place[a] = hi
          c.speed[a] = -abs(c.speed[a]) * 0.54
        }
      }
    }
    coins[i] = c
  }

  private func cell(_ p: P3) -> Int {
    let x = Int((p.x - low.x) / Self.width)
    let z = Int((p.z - low.y) / Self.width)
    return max(0, x) + 1 + (max(0, z) + 1) * columns
  }

  /// Find a separating plane. Flat contacts use each face and the rim-to-rim
  /// line. A tilted edge can also strike the side of the other cylinder.
  static func contact(_ a: Coin, _ b: Coin) -> SIMD4<Float>? {
    let d = a.place - b.place
    let height = a.span + b.span - abs(d.y)
    guard height > 0, simd_length_squared(d) < reach2 else { return nil }
    var depth = height
    var normal = d.y >= 0 ? up : -up
    @inline(__always) func test(_ axis: P3) -> Bool {
      let length = simd_length_squared(axis)
      if length < 0.00000001 { return true }
      let unit = axis / sqrt(length)
      let delta = simd_dot(d, unit)
      let overlap =
        a.support(simd_dot(a.axis, unit)) + b.support(simd_dot(b.axis, unit))
        - abs(delta)
      if overlap <= 0 { return false }
      if overlap < depth {
        normal = delta < 0 ? -unit : unit
        depth = overlap
      }
      return true
    }
    if !test(P3(d.x, 0, d.z)) { return nil }
    if height > 0.001 && (a.span > 0.75 || b.span > 0.75) {
      if !test(a.axis) || !test(b.axis) || !test(d - a.axis * simd_dot(a.axis, d))
        || !test(d - b.axis * simd_dot(b.axis, d)) || !test(simd_cross(a.axis, b.axis))
      {
        return nil
      }
    }
    return SIMD4(normal, depth)
  }

  /// Commit one short sweep at a time. Every other disk has a valid pose
  /// throughout the sweep. A jammed disk can transfer momentum, but cannot
  /// tunnel out of the pile or be lifted through its neighbours.
  private mutating func sweep(_ i: Int, _ dt: Float) {
    let old = coins[i]
    let k = cell(old.place)
    advance(i, dt)
    let maxStep: Float = 2.05
    let radius = 2 * Self.radius + 0.12 + maxStep
    nearby.removeAll(keepingCapacity: true)
    for row in -1...1 {
      let b = k + row * columns
      for col in b - 1...b + 1 {
        var j = heads[col]
        while j >= 0 {
          if j != i && simd_distance_squared(old.place, coins[j].place) < radius * radius {
            nearby.append(j)
          }
          j = next[j]
        }
      }
    }
    var hitFloor = false
    for _ in 0..<6 {
      walls(i)
      if simd_distance_squared(old.place, coins[i].place) > maxStep * maxStep { break }
      var free = true
      for j in nearby {
        let b = coins[j]
        guard let hit = Self.contact(coins[i], b) else { continue }
        free = false
        if coins[i].guided {
          coins[i] = old
          return
        }
        let n = P3(hit.x, hit.y, hit.z)
        coins[i].place += n * (hit.w + 0.010)
        let relative = coins[i].speed - b.speed
        let approach = simd_dot(relative, n)
        if approach < 0 {
          let tangent = relative - n * approach
          let slide = min(0.26, -0.22 * approach / max(0.01, simd_length(tangent)))
          let impulse = -n * (approach * (approach < -75 ? 1.17 : 1)) - tangent * slide
          let anchored = b.still || b.guided || (b.supported && n.y > 0.6)
          if !anchored { coins[j].speed -= impulse * 0.40 }
          coins[i].speed += impulse * (anchored ? 1 : 0.60)
          // An off-center impact skates off the supporting rim. Reduce this
          // impulse as the coin beds in so that small contacts cannot keep it moving.
          if n.y > 0.65 && !b.guided {
            let gap = coins[i].place - b.place
            let arm = P3(gap.x, 0, gap.z)
            let d = simd_length(arm)
            if d > Self.radius * 0.68 {
              let tilt = min(1, (d / Self.radius - 0.68) * 1.38)
              let force = min(76, -approach * 0.63) * tilt * (1 - coins[i].seated)
              let out = arm / d
              coins[i].speed += out * force
              if approach < -70 {
                coins[i].spin += simd_cross(Self.up, out) * (force * 0.06)
              }
            }
          }
        }
        if n.y > 0.24 && !b.guided {
          hitFloor = true
          coins[i].touching = true
          coins[i].supported = b.still || b.supported
        }
      }
      if free { return }
    }
    if old.guided {
      coins[i] = old
      return
    }
    var stopped = old
    stopped.speed = coins[i].speed * 0.48
    stopped.spin = coins[i].spin * 0.66
    stopped.touching = true
    stopped.supported = hitFloor || coins[i].supported || old.supported
    coins[i] = stopped
  }

  mutating func step(owed: inout Int, tick: Int) {
    if owed > 0 {
      // If another payout outgrows the previous collection, let its last coins
      // land before emptying the tray. A full tray must never eat a credit.
      if !moving && owed > most - coins.count && !coins.isEmpty { clear() }
      let rate: Int
      if feed.fast && (owed >= 40 || pourTicks > 0) {
        // A skipped count-up still feeds every credit through the rail.
        // Spin up, run at 105/s and coast through the last 24 credits.
        let ramp = min(1, 0.38 + Float(pourTicks) * 0.031)
        let tail = max(0.32, sqrt(Float(owed) / 24))
        feedCarry += (105.0 / 60) * min(ramp, tail)
        rate = Int(feedCarry)
        feedCarry -= Float(rate)
        pourTicks += 1
      } else {
        rate = tick % (feed.fast ? 2 : 3) == 0 ? 1 : 0
      }
      for _ in 0..<min(owed, rate) {
        guard dispense() else { break }
        owed -= 1
      }
    }
    if owed == 0 {
      pourTicks = 0
      feedCarry = 0.5
    }
    guard moving else { return }
    // One cartridge tick. Rebuild the local grid after each short sweep.
    let slice: Float = (1 / 60) / 6
    for _ in 0..<6 {
      for k in heads.indices { heads[k] = -1 }
      for i in coins.indices {
        let k = cell(coins[i].place)
        next[i] = heads[k]
        heads[k] = i
      }
      for i in awake {
        let old = coins[i].place
        sweep(i, slice)
        var c = coins[i]
        c.checkRest(from: old)
        if c.still {
          // Support must be permanent. A token sliding out from under
          // another one should let its neighbour fall into the gap.
          var lower = c
          lower.place.y -= 0.14
          let anchored =
            lower.place.y - lower.span <= floor
            || nearby.contains {
              let peer = coins[$0]
              return !peer.guided && simd_length_squared(peer.speed) < 12
                && Self.contact(lower, peer) != nil
            }
          if anchored {
            c.speed = .zero
          } else {
            c.calm = 0
            if !nearby.contains(where: { Self.contact(lower, coins[$0]) != nil }) {
              c.place.y = lower.place.y
            }
          }
        }
        coins[i] = c
      }
      awake.removeAll { coins[$0].still }
      if awake.isEmpty {
        // A neighbour that moved after accepting a load can leave a gap.
        // Verify the final pile once, then resume only the unsupported disks.
        for i in coins.indices {
          var probe = coins[i]
          probe.place.y -= 0.14
          if probe.place.y - probe.span <= floor { continue }
          if !coins.indices.contains(where: { i != $0 && Self.contact(probe, coins[$0]) != nil }) {
            coins[i].calm = 0
            coins[i].confined = 0
            coins[i].speed.y = -8
            awake.append(i)
          }
        }
        if awake.isEmpty { break }
      }
    }
  }
}
