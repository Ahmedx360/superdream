import Darwin
import Synchronization
import simd

/// One display-thread producer, one AVAudioSourceNode consumer. The producer
/// fills short mono buffers at 48 kHz. Each published bit transfers exclusive
/// ownership of that slot (including its cursor) until the consumer clears it.
final class FootMixer: @unchecked Sendable {
  private struct Voice {
    var generation: UInt = 0
    var cursor = 0, end = 0
    var left: Float = 0, right: Float = 0
  }
  private let live = Atomic<UInt>(0)
  private let generation = Atomic<UInt>(0)
  private let voices: UnsafeMutablePointer<Voice>
  private let pcm: UnsafeMutablePointer<Float>
  private let capacity = 8, length = 8192

  init() {
    voices = .allocate(capacity: capacity)
    voices.initialize(repeating: Voice(), count: capacity)
    pcm = .allocate(capacity: capacity * length)
    pcm.initialize(repeating: 0, count: capacity * length)
  }

  deinit {
    voices.deinitialize(count: capacity)
    voices.deallocate()
    pcm.deinitialize(count: capacity * length)
    pcm.deallocate()
  }

  /// Synchronous, non-reentrant fill of zeroed storage. Drop on saturation
  /// instead of playing a late contact. Delay is in output frames.
  @discardableResult
  func schedule(
    frames: Int, gain: Float = 1, pan: Float = 0, after delay: Int = 0,
    fill: (UnsafeMutableBufferPointer<Float>) -> Void
  ) -> Bool {
    let index = (~live.load(ordering: .acquiring)).trailingZeroBitCount
    guard index < capacity, frames > 0, frames <= length, delay >= 0, delay <= length,
      gain.isFinite, gain > 0, abs(pan) <= 1
    else { return false }
    let samples = pcm + index * length
    samples.update(repeating: 0, count: frames)
    fill(UnsafeMutableBufferPointer(start: samples, count: frames))
    voices[index] = Voice(
      generation: generation.load(ordering: .relaxed), cursor: -delay, end: frames,
      left: gain * min(1, 1 - pan), right: gain * min(1, 1 + pan))
    live.bitwiseOr(1 << index, ordering: .releasing)
    return true
  }

  /// Mute and field changes can happen during a pull. Never recycle its
  /// storage on the producer. The next pull discards old and delayed tails.
  func cancel() { generation.wrappingAdd(1, ordering: .releasing) }

  /// Only after engine.stop(), like gameClearAudio().
  fileprivate func reset() { live.store(0, ordering: .relaxed) }

  /// Add to the non-preroll suffix immediately after gameAudio. Leave the
  /// cartridge untouched, taper only the effect near full-scale peaks.
  #if FOOT_AUDIO_AUDIT
  @_noLocks @_noAllocation
  #endif
  func mix(
    _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ count: Int
  ) {
    var mask = live.load(ordering: .acquiring)
    guard mask != 0, count > 0 else { return }
    let current = generation.load(ordering: .acquiring)
    var done: UInt = 0
    while mask != 0 {
      let index = mask.trailingZeroBitCount
      let bit = UInt(1) << index
      mask &= ~bit
      let v = voices[index]
      if v.generation != current {
        done |= bit
        continue
      }
      let end = min(count, v.end - v.cursor)
      let samples = pcm + index * length
      var i = max(0, -v.cursor)
      while i < end {
        let l = left[i]
        let r = right[i]
        let room = max(0, min(1, (1 - max(abs(l), abs(r))) * 8))
        let effect = samples[v.cursor + i]
        left[i] = l + room * max(-0.125, min(0.125, effect * v.left))
        right[i] = r + room * max(-0.125, min(0.125, effect * v.right))
        i += 1
      }
      voices[index].cursor += end
      if v.cursor + end == v.end { done |= bit }
    }
    if done != 0 { live.bitwiseAnd(~done, ordering: .releasing) }
  }
}

/// Keep one instance with CartridgeAudio. After each Session.tick call
/// feet.sample(game) while the engine runs. Capture only feet.mixer in the
/// source node and call mix(l + prefix, r + prefix, Int(count) - prefix)
/// after gameAudio. This shares the ambient session, mute switch and preroll.
/// Set feet.muted for an explicit mute and call feet.reset() after engine.stop().
final class FootAudio {
  let mixer = FootMixer()
  var muted = false {
    didSet { if muted { silence() } }
  }
  private var last: Motion?
  private var brushHold = 0, heelHold = 0
  private var shoe = Shoe()

  struct Motion {
    let map: Int32
    let position: SIMD2<Float>
    let phase: Float
    let action: SIMD4<Float>  // Pose.stride: airborne, sprint blend, landing, unused
    let indoor: Bool
    let cell: UInt16

    var tall: Bool {
      guard !indoor else { return false }
      switch cell & 1023 {
      case 0xd, 0x1c6, 0x1c7: return true
      default: return false
      }
    }
  }

  enum Surface { case grass, dirt, stone, wood }
  enum Contact { case step, landing, brush }

  private func silence() {
    last = nil
    brushHold = 0
    heelHold = 0
    mixer.cancel()
  }

  func reset() {
    silence()
    mixer.reset()
  }

  #if os(iOS)
    func sample(_ game: Session) {
      let hud = game.dialogue
      guard !muted, !game.original, let field = game.profile as? EmeraldProfile,
        field.encounter.mode == 0, !field.encounter.departing, field.sceneOpacity > 0.5,
        !game.opening.visible, game.clock.state == nil, hud.page == nil,
        hud.startMenu.page == nil, hud.party.page == nil, hud.bag.page == nil,
        hud.storage.page == nil, hud.market.page == nil, hud.book.state == nil, hud.trainerCard.page == nil,
        hud.tactics.page == nil, hud.summary.page == nil,
        case .town(_, let poses) = game.presentation, let hero = poses[255]
      else {
        sample(nil)
        return
      }
      let p = hero.position
      let grid = field.follow
      let x = p.x.rounded()
      let z = p.y.rounded()
      guard x >= 0, z >= 0, x < Float(grid.width), z < Float(grid.height) else {
        sample(nil)
        return
      }
      let index = Int(z) * grid.width + Int(x)
      guard grid.cells.indices.contains(index) else {
        sample(nil)
        return
      }
      sample(
        Motion(
          map: field.mapID, position: p, phase: hero.phase, action: hero.action,
          indoor: grid.indoor, cell: grid.cells[index]))
    }
  #endif

  @discardableResult
  func sample(_ motion: Motion?) -> Contact? {
    guard !muted, let m = motion, m.map >= 0, m.phase.isFinite,
      m.position.x.isFinite, m.position.y.isFinite
    else {
      if last != nil { silence() }
      return nil
    }
    defer { last = m }
    guard let old = last else { return nil }
    let speed = distance(m.position, old.position)
    guard m.map == old.map, m.indoor == old.indoor, speed < 0.36,
      m.phase >= old.phase, m.phase - old.phase < .pi
    else {
      silence()
      return nil
    }
    brushHold = max(0, brushHold - 1)
    heelHold = max(0, heelHold - 1)
    guard m.action.x == 0 else { return nil }
    let landed = old.action.x > 0 && m.action.z == 1
    // Same half-cycle boundary and grass entry as FieldFooting.sample.
    // A leg can move through a jump without making a step on the ground.
    let beat = floor((m.phase + 1.57) / .pi)
    let heel = beat != floor((old.phase + 1.57) / .pi) && heelHold == 0
    let entered = m.tall && !old.tall && brushHold == 0
    guard landed || (speed > 0.003 && (heel || entered)) else { return nil }
    let contact: Contact = landed ? .landing : heel ? .step : .brush
    if m.tall { brushHold = 7 }
    if landed { heelHold = 4 }  // The frozen stride can resume just shy of a heel crossing.
    let side: Float = beat.truncatingRemainder(dividingBy: 2) == 0 ? -1 : 1
    let sprint = min(1, max(0, m.action.y))
    let pressure = min(1, speed / 0.075)
    // Full stick travel can produce seven to ten visible contacts a second.
    // Keep the returning shoe light so the pair reads as one rolling stride.
    let accent: Float = side < 0 && contact == .step ? 1 - (0.68 + 0.09 * sprint) * pressure : 1
    let gain = landed ? 1.2 : (0.32 + 0.68 * pressure) * accent
    let surface = m.surface
    mixer.schedule(frames: 7200, gain: gain, pan: 0.08 * side) { buffer in
      shoe.strike(
        into: buffer, surface: surface, contact: contact, run: sprint, side: side,
        room: m.indoor, leaves: m.tall, entering: entered)
    }
    return contact
  }
}

extension FootAudio.Motion {
  var surface: FootAudio.Surface {
    if indoor {
      // Map numbers occupy the high byte. Public tile floors (lab, centres,
      // marts, Devon and the stone gym) share a sole sound. Homes, school,
      // Petalburg gym, truck and flower shop have boards.
      switch (map & 255, map >> 8) {
      case (1, 4), (2, 2...4), (8, 4...6), (11, 0...3), (11, 5...7): return .stone
      default: return .wood
      }
    }
    if tall { return .grass }
    let x = position.x
    let z = position.y
    // The painted lanes can cross plain meadow cells. Use centre lines from
    // littleroot.js and Tools/regions where the cartridge has no path edge.
    func lane(_ x0: Float, _ z0: Float, _ x1: Float, _ z1: Float, _ radius: Float) -> Bool {
      let d = SIMD2(x1 - x0, z1 - z0)
      let p = position - SIMD2(x0, z0)
      let t = max(0, min(1, dot(p, d) / dot(d, d)))
      return length_squared(p - d * t) <= radius * radius
    }
    func inside(_ l: Float, _ t: Float, _ r: Float, _ b: Float) -> Bool {
      x >= l && x <= r && z >= t && z <= b
    }
    switch map {
    case 0x0900:  // Littleroot
      let track = 10 + 0.55 * sin(z * 0.53)
      let rim = 0.09 * sin(x * 6 + z * 4) + 0.04 * cos(z * 12 - x * 7)
      if hypot(x - track, max(0, z - 11)) < 0.9 - rim
        || lane(5, 8, 5.4, 10.5, 0.64 - rim) || lane(14, 8, 14.2, 10.6, 0.64 - rim)
        || lane(5.4, 10.4, 14.3, 10.8, 0.78 - rim) || lane(10.2, 11, 11.35, 15.7, 0.76 - rim)
        || lane(11.35, 15.7, 10, 17.75, 0.69 - rim) || lane(10, 17.75, 7, 17.28, 0.67 - rim)
      {
        return .dirt
      }
    case 0x0300:  // Rustboro paving ends at the gardens and green approaches.
      if inside(6.5, 7.5, 36.5, 25.5) || inside(18.5, 6.95, 23.5, 7.5)
        || inside(6.5, 25.5, 24.5, 30.5) || inside(34.5, 25.5, 36.5, 30.5)
        || inside(27.5, 25.5, 32.5, 28.45) || inside(6.5, 30.5, 36.5, 40.5)
        || inside(2, 40.5, 36.5, 50.5) || inside(2, 50.5, 31.5, 54.3)
        || inside(11.5, 54.3, 19.5, 56.52)
      {
        return .stone
      }
      if lane(15.5, 56, 16, 60, 0.91) || lane(21, 7.5, 21, 0, 0.94)
        || lane(36, 9.5, 40, 9.8, 0.96)
      {
        return .dirt
      }
    case 0x1000:  // Route 101
      if lane(9.5, 0, 9, 3.6, 0.77) || lane(9, 3.3, 6.1, 5.33, 0.48)
        || lane(5.07, 11.28, 9, 10.45, 0.74) || lane(7.46, 10.44, 6.65, 13.71, 0.47)
        || lane(9.96, 20.5, 10.48, 17.23, 0.82) || lane(10.48, 17.23, 9.81, 16.26, 0.82)
      {
        return .dirt
      }
    case 0x1100:  // Route 102, including the loop south of the tall grass
      if lane(0, 7.4, 9, 8.2, 0.71) || lane(9, 8, 12, 4.6, 0.71)
        || lane(12, 4.6, 32.8, 4.5, 0.71) || lane(35.2, 4.6, 36, 7.6, 0.73)
        || lane(36, 7.6, 51, 10, 0.73) || lane(38, 8.4, 37, 12.6, 0.68)
        || lane(37, 12.6, 34.5, 15.9, 0.68) || lane(34.5, 15.9, 27.2, 16, 0.68)
        || lane(27.2, 16, 24, 10.8, 0.68)
      {
        return .dirt
      }
    case 0x1200:  // Route 103, west bank and east approach
      if lane(9.6, 22.5, 9.6, 15, 0.69) || lane(10, 6, 10, 9, 0.57)
        || lane(10, 9, 22.5, 10.4, 0.64) || lane(45, 6, 49.5, 9.8, 0.91)
        || lane(49.5, 9.8, 57, 12.5, 0.91) || lane(57, 12.5, 72, 12.4, 0.91)
        || lane(72, 12.4, 81, 9.5, 0.91)
      {
        return .dirt
      }
    case 0x1300:  // Route 104 boardwalk, pier and sandy shore
      if inside(23.5, 8.5, 25.5, 16.5) || inside(25.5, 14.5, 29.5, 16.5)
        || inside(29.5, 14.5, 31.5, 21.5) || inside(11.3, 50.5, 14.7, 52.5)
      {
        return .wood
      }
      if z >= 54 && x < min(30, 19 + 0.65 * (z - 54)) { return .dirt }
    case 0x0b18:  // Petalburg Woods, compressed trail and loose leaf litter
      return .dirt
    default: break
    }
    switch cell & 1023 {
    case 0x118...0x11a, 0x120...0x122, 0x128...0x12a,
      0x1d0...0x1d2, 0x1d8...0x1da, 0x1e0...0x1e2:
      return .dirt
    default: return .grass
    }
  }
}

/// Aperiodic impacts. Each layer excites a short, lossy band of the shoe,
/// ground or foliage with its own burst of noise. Times are milliseconds.
private struct Shoe {
  private var seed: UInt32 = 0x59fe_13a5

  private mutating func noise() -> Float {
    seed ^= seed << 13
    seed ^= seed >> 17
    seed ^= seed << 5
    return Float(Int32(bitPattern: seed)) / 2_147_483_648
  }

  mutating func strike(
    into pcm: UnsafeMutableBufferPointer<Float>, surface: FootAudio.Surface,
    contact: FootAudio.Contact, run: Float, side: Float, room: Bool, leaves: Bool, entering: Bool
  ) {
    let land = contact == .landing
    let scale = (land ? 0.87 : 1 + 0.09 * run) * (1 + 0.036 * side + 0.085 * noise())
    let stretch = (land ? 1.16 : 1 - 0.24 * run) * (1 + 0.09 * noise())
    let toe = 29 + 6 * noise() - 3 * side
    let roll: Float = side < 0 && !land ? 0.68 : 1

    // Two-pole bandpass with zeros at DC and Nyquist. The poles keep
    // settling after the exciting grains have fallen away.
    func burst(
      _ ms: Float, _ attack: Float, _ decay: Float, _ hz: Float, _ width: Float, _ level: Float
    ) {
      let first = Int(ms * stretch * 48)
      let rise = max(1, Int(attack * stretch * 48))
      let fall = decay * stretch * 48
      let n = min(pcm.count - first, rise + Int(fall * 6 + 96_000 / width))
      let radius = exp(-Float.pi * width / 48_000)
      let a = 2 * radius * cos(2 * Float.pi * hz * scale / 48_000)
      let b = radius * radius
      let damp = exp(-1 / fall)
      let strength = level * sqrt(0.5 * (1 - b))
      var x1: Float = 0
      var x2: Float = 0
      var y1: Float = 0
      var y2: Float = 0
      var envelope: Float = 1
      var i = 0
      while i < n {
        if i <= rise { envelope = Float(i) / Float(rise) } else { envelope *= damp }
        let x = noise() * envelope * strength
        let y = (x - x2) + (a * y1 - b * y2)
        pcm[first + i] += y
        x2 = x1
        x1 = x
        y2 = y1
        y1 = y
        i += 1
      }
    }

    if contact != .brush {
      // Heel compression, leather flex, then a lighter roll onto the toe.
      burst(0, 2.2, 18, 152, 94, roll + run * 0.28)
      burst(0.6, 3, 11, 384, 218, 0.41 * roll)
      burst(toe, 4, 13, 236, 143, 0.57 - 0.12 * run)
      if land { burst(13, 2, 17, 127, 96, 0.84) }
      switch surface {
      case .grass:
        burst(2, 9, 17, 994, 690, 0.26)
        burst(toe - 3, 11, 16, 2120, 1120, 0.24)
        for _ in 0..<6 {
          burst(32 + 23 * noise(), 2, 4.5, 2880 + 1440 * noise(), 820, 0.12)
        }
      case .dirt:
        burst(1, 2, 11, 836, 415, 0.48)
        burst(toe - 6, 5, 15, 1310, 850, 0.41)
        // A few grains break under load, then scatter on the toe-off.
        for _ in 0..<18 {
          let u = 0.5 + 0.5 * noise()
          burst(
            3 + 61 * u * u, 0.38, 2 + noise(), 3420 + 2050 * noise(), 910,
            (0.24 + 0.16 * noise()) * (1.13 - 0.6 * u))
        }
      case .stone:
        burst(0, 0.36, 5, 986, 412, 0.96 * roll)
        burst(0.2, 0.48, 3.2, 3020, 1230, 0.65 * roll + 0.2 * run)
        burst(toe, 0.8, 5, 1760, 890, 0.51)
      case .wood:
        burst(0, 0.85, 16, 308, 57, 1.04 * roll)
        burst(0.7, 0.6, 8, 718, 123, 0.58)
        burst(1.3, 0.5, 3.8, 2040, 760, 0.34)
        burst(toe, 1.5, 6, 577, 154, 0.33)
      }
    }
    if leaves {
      // Blades fold in succession, then spring back in a softer high sweep.
      let amount: Float = entering ? 0.42 : 0.24
      let sweep = 74 + 12 * noise()
      for i in 0..<7 {
        let u = Float(i) / 6
        burst(
          4 + u * sweep + 3 * noise(), 7 + 5 * noise(), 11 + 3 * noise(),
          1220 + 2350 * u + 520 * noise(), 1180, amount * (1 - u * 0.43))
      }
    }

    // Two close, quiet wall reflections. Read backwards to keep them finite.
    if room {
      for i in stride(from: pcm.count - 1, through: 349, by: -1) {
        pcm[i] += 0.145 * pcm[i - 349] - (i >= 631 ? 0.083 * pcm[i - 631] : 0)
      }
    }
    var low: Float = 0
    var dc: Float = 0
    var energy: Float = 0
    var peak: Float = 0
    for i in pcm.indices {
      low += (pcm[i] - low) * (room ? 0.36 : 0.61)
      dc += (low - dc) * 0.007
      let y = (low - dc) * min(1, Float(pcm.count - 1 - i) / 480)
      pcm[i] = y
      energy += y * y
      peak = max(peak, abs(y))
    }
    // Budget by energy over 100 ms, with an independent transient ceiling.
    let level: Float
    switch (contact, leaves, surface) {
    case (.brush, _, _): level = 0.0021
    case (_, true, _): level = 0.0044
    case (_, _, .grass): level = 0.0037
    default: level = 0.0045
    }
    let target = level * (1 + 0.34 * run) * (1 + 0.12 * noise()) * (room ? 0.88 : 1)
    let gain = min(0.054 / max(peak, 0.001), target * sqrt(4800 / max(energy, 0.001)))
    for i in pcm.indices { pcm[i] *= gain }
  }
}
