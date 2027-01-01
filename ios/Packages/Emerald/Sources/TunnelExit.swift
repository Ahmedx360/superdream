import Foundation
import simd

// Sample alongside PartyMenu. Bind the displayed rows to select(_:), -1
// to Back and pass input(_:) to the ordinary Pad path. Choosing the move
// never answers the separate question, even if a tap lasts several frames.
struct TunnelGesture {
  struct Page: Equatable {
    let slot, cursor, digRow, species: Int
    let name, prompt: String
    let rows: [String]
    var confirming: Bool { digRow < 0 }
  }
  private(set) var page: Page?
  private var target: Int?
  private var release = false
  private var budget = 0

  mutating func sample() {
    var menu = TunnelMenu()
    guard tunnelMenuRead(&menu) else { self = Self(); return }
    func text<T>(_ value: T) -> String {
      withUnsafeBytes(of: value) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
    let rows = withUnsafeBytes(of: menu.labels) { bytes in
      (0..<Int(menu.count)).map { i in
        String(decoding: bytes[(32 * i)..<(32 * i + 32)].prefix { $0 != 0 }, as: UTF8.self)
      }
    }
    let next = Page(slot: Int(menu.slot), cursor: Int(menu.cursor), digRow: Int(menu.digRow),
                    species: Int(menu.species), name: text(menu.name), prompt: text(menu.prompt), rows: rows)
    if page?.slot != next.slot || page?.rows != rows || page?.prompt != next.prompt {
      target = nil
      release = false
    }
    page = next
  }

  mutating func select(_ index: Int) {
    guard let page, index == -1 || page.rows.indices.contains(index) else { return }
    target = index
    budget = 24
  }

  mutating func input(_ pad: Pad) -> Pad {
    guard let page, let target else { return pad }
    guard budget > 0, pad.keys == 0, pad.taps == 0, pad.digital == 0 else {
      self.target = nil
      return pad
    }
    budget -= 1
    if release { release = false; return pad }
    var next = pad
    if target == -1 || target == page.cursor {
      next.taps = target == -1 ? 2 : 1
      self.target = nil
    } else {
      next.taps = target < page.cursor ? 64 : 128
      release = true
    }
    return next
  }
}

// Keep the shared roster and its DIG row under PartyMenu. The travel
// illustration owns only the complete live question and the accepted fade.
final class TunnelPrompt {
  private var touch = TunnelGesture()
  private(set) var page: TunnelGesture.Page?
  private(set) var exitFrame = 0
  private var lastTick: UInt32?

  func sample() {
    var tick: UInt32 = 0
    if page != nil, exitFrame < 40, tunnelLeaving(&tick) {
      if lastTick != tick { exitFrame += 1 }
      lastTick = tick
      return
    }
    touch.sample()
    guard let next = touch.page, next.confirming else {
      if page != nil { reset() }
      return
    }
    page = next
    exitFrame = 0
    lastTick = nil
  }
  func input(_ pad: Pad) -> Pad { exitFrame == 0 ? touch.input(pad) : pad }
  func select(_ row: Int) {
    if page != nil, exitFrame == 0 { touch.select(row) }
  }
  func reset() {
    touch = TunnelGesture()
    page = nil
    exitFrame = 0
    lastTick = nil
  }
}

struct TunnelExit {
  private typealias V = SIMD3<Float>
  private typealias C = SIMD4<Float>
  private var live = TunnelFrame()
  private(set) var anchor = V2.zero
  private(set) var partnerURL: URL?
  private(set) var time: Float = 0
  private var actors = [FieldActor](repeating: FieldActor(), count: 24)
  private var scale: Float = 1
  private var loaderStart: UInt32?
  var active: Bool { live.phase != TunnelIdle }
  var underground: Bool { active && time >= 180 && time < 263 }
  private var returning: Bool { time >= 263 }
  private var up: V { V(0, 1, 0) }
  private var origin: V { V(anchor.x, 0, anchor.y) }
  private var mouth: V { origin + (returning ? .zero : V(0.22, 0, -0.02)) }

  // The two cuts happen inside the earth. Never black out the map loader:
  // that is when the camera and actors are travelling along the shaft.
  var opacity: Float {
    guard active else { return 1 }
    if underground { return smooth(time, 180, 190) * (1 - smooth(time, 252, 263)) }
    if returning { return smooth(time, 263, 275) }
    return smooth(time, -24, -5) * (1 - smooth(time, 168, 180))
  }

  private mutating func read(_ f: TunnelFrame) -> Bool {
    // The regular loader may take more than one update per state. Count
    // VBlanks only here, bounded and only under the verified callback.
    if f.phase != TunnelLoad || f.step < 40 { loaderStart = nil }
    switch f.phase {
    case TunnelReturn: time = Float(f.step - 24)
    case TunnelCommand: time = Float(f.step)
    case TunnelPartner: time = 26 + Float(f.step)
    case TunnelDive: time = 116 + Float(f.step)
    case TunnelFade: time = 180 + Float(f.step)
    case TunnelLoad:
      time = 202 + Float(f.step)
      if f.step >= 40 {
        let start = loaderStart ?? (f.clock &- UInt32(f.step - 40))
        let age = f.clock &- start
        guard age < 40 else { return false }
        loaderStart = start
        time = 242 + Float(min(age, 8))
      }
    case TunnelArrival: time = 251 + Float(f.step)
    case TunnelEmerge: time = 275 + Float(f.step)
    default: return false
    }
    if live.species != f.species || live.personality != f.personality ||
        live.trainerID != f.trainerID || live.map != f.map || partnerURL == nil {
      let shiny = SpeciesAppearance.isShiny(personality: f.personality, trainerID: f.trainerID)
      let appearance = Duel.catalog?.lookup(f.species, personality: f.personality, shiny: shiny)
      let legacy = Duel.directory.appendingPathComponent(String(f.species))
      guard let url = appearance?.directory ?? (Duel.catalog == nil && !shiny ? legacy : nil),
        ["scene.json", "scene.bin"].allSatisfy({
          FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path)
        })
      else { return false }
      let girl = f.graphic == 89 || f.graphic == 93
      guard HumanCatalog.url(for: 255, map: f.map, live: girl ? 89 : 0) != nil,
            HumanCatalog.url(for: 255, map: f.map, live: girl ? 93 : 3) != nil else { return false }
      partnerURL = url
      scale = 0.84 * (appearance?.pack.pairScale ?? 1)
    }
    live = f
    anchor = V2(Float(f.x), Float(f.z))
    return true
  }

  mutating func sample(missing: Set<Int32>, poses: inout [Int32: Pose]) -> Region? {
    var f = TunnelFrame()
    guard tunnelExitRead(&f), !missing.contains(f.map), let region = RegionStream.catalog[f.map],
      (0..<region.width).contains(Int(f.x)), (0..<region.height).contains(Int(f.z)), read(f)
    else {
      if active {
        poses.removeValue(forKey: FieldBreak.partner)
        poses.removeValue(forKey: 255)
        self = Self()
      }
      return nil
    }
    var next = [Int32: Pose]()
    if !underground {
      // townActors correctly omits the blinking hero. Keep every other
      // local event in place, including the destination's live obstacles.
      let count = Int(townActors(&actors))
      for a in actors.prefix(count) where a.id != 255 {
        let key = 1000 + a.id
        let p = V2(a.x, a.z)
        var pose = poses[key] ?? Pose(position: p, yaw: Pose.angle(a.face))
        if !a.distant || pose.graphic == nil { pose.graphic = Int32(a.graphic) }
        pose.scale = 0.84
        pose.stride(a, toward: a.distant ? pose.position : p, facing: a.face)
        next[key] = pose
      }
    }
    next[255] = trainer
    next[FieldBreak.partner] = partner
    poses = next
    return region
  }

  private func bell(_ t: Float, _ a: Float, _ b: Float, _ c: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, b, c))
  }

  private var reveal: Float {
    smooth(time, 26, 41) * (1 - smooth(time, 350, 369))
  }

  // A curved, local-space cutaway under both maps. Rebase the entire
  // passage (including its light and stones) together at the real warp.
  private var travel: Float { (time - 221) * 0.092 }
  private func bed(_ x: Float) -> Float { -14 + 0.105 * x * x }
  private func path(_ dx: Float) -> V {
    let x = travel + dx
    return origin + V(x, bed(x), 0)
  }

  private var trainer: Pose {
    let t = time
    let girl = live.graphic == 89 || live.graphic == 93
    let face = Pose.angle(live.face)
    var p = Pose(position: anchor, graphic: girl ? 89 : 0, scale: 0.84, yaw: face)
    if underground {
      let point = path(-0.63)
      p.position = V2(point.x, point.z + 0.09)
      p.yaw = 1.31
      p.phase = travel * 5.1
      p.weight = 1
      p.lift = point.y + 0.064 * abs(sin(p.phase))
      p.tilt = 0.23 - atan(0.21 * (travel - 0.63))
      p.action = C(0.31, 0.88, 0.12, 0)
      return p
    }
    let turn = atan2(sin(1.36 - face), cos(1.36 - face))
    if returning {
      let rise = smooth(t, 291, 309)
      let hop = min(1, max(0, (t - 300) / 26))
      let land = bell(t, 322, 328, 341)
      let look = smooth(t, 325, 348) * (1 - smooth(t, 367, 395))
      p.lift = -1.95 * (1 - rise) + 2.4 * hop * (1 - hop)
      p.action.x = sin(.pi * hop)
      p.action.z = land
      p.tilt = 0.23 * sin(2 * .pi * hop) + 0.19 * land
      p.yaw += 2 * .pi * (1 - smooth(t, 292, 325)) + turn * look
      if t >= 331 && t < 391 {
        p.graphic = girl ? 93 : 3
        p.weight = 1
        p.phase = (5 * smooth(t, 331, 353) + 6 * smooth(t, 354, 390)) * (.pi / 6)
      }
    } else {
      let turnIn = smooth(t, 0, 30)
      let brace = smooth(t, 35, 65) * (1 - smooth(t, 119, 146))
      let plunge = smooth(t, 136, 167)
      p.yaw += turn * turnIn - 0.48 * brace - 2 * .pi * smooth(t, 126, 168)
      p.position += V2(-0.23, -0.22) * brace + V2(0.22, -0.02) * plunge
      if t >= 0 && t < 130 {
        p.graphic = girl ? 93 : 3
        p.weight = 1
        let call = 4 * smooth(t, 0, 25) + 2 * smooth(t, 25, 46)
        p.phase = (call + 2 * smooth(t, 47, 68) + 3 * smooth(t, 103, 129)) * (.pi / 6)
      }
      let hop = bell(t, 129, 140, 151)
      p.lift = 0.32 * hop - 2.12 * plunge
      p.tilt = 0.22 * hop + 0.28 * plunge
      p.action = C(hop, 0, bell(t, 119, 128, 135), 0)
    }
    return p
  }

  private var partner: Pose? {
    let t = time
    guard reveal > 0 else { return nil }
    var p = Pose(position: anchor, graphic: live.species, scale: scale * reveal, yaw: -1.19)
    p.flash = 0.77 * (1 - reveal)
    if underground {
      let point = path(0.63)
      p.position = V2(point.x, point.z)
      p.yaw = 1.32
      p.lift = point.y + 0.058 * abs(sin(travel * 3.14))
      p.tilt = 0.15 - atan(0.21 * (travel + 0.63))
    } else if returning {
      let rise = smooth(t, 271, 288)
      let flight = min(1, max(0, (t - 277) / 32))
      let bounce = bell(t, 309, 315, 323)
      p.position += V2(1.02, 0.08) * smooth(t, 278, 309)
      p.lift = -1.85 * (1 - rise) + 3.82 * flight * (1 - flight) + 0.106 * bounce
      p.yaw = 1.03 - 2.27 * smooth(t, 288, 321)
      p.tilt = -0.47 * (1 - rise) + 0.44 * sin(.pi * flight)
      p.tilt += 0.16 * bell(t, 304, 310, 318)
    } else {
      let spring = bell(t, 104, 116, 130)
      let dive = smooth(t, 116, 141)
      let reach = smooth(t, 107, 135)
      p.position += V2(0.92 - 0.7 * reach, -0.09 + 0.07 * reach)
      p.lift = 0.29 * sin(.pi * reveal) + 0.41 * spring - 1.86 * dive
      p.yaw += 0.77 * (1 - smooth(t, 37, 54))
      p.tilt = -0.21 * spring + 0.94 * smooth(t, 115, 132)
    }
    // Unrigged dex meshes still transfer weight through each claw strike.
    let rake = bell(t, 55, 66, 78) + bell(t, 78, 89, 104)
    p.action = C(0.21 * rake, rake, 0.15 * rake * (t < 77 ? 1 : -1), 0)
    return p
  }
}

extension TunnelExit {
  private func xyz(_ v: C) -> V { V(v.x, v.y, v.z) }

  // Interpolate from the actual field lens, including the indoor pitch,
  // edge bias and portrait framing. Leave eye.w (regional lighting) intact.
  func camera(clip: inout simd_float4x4, eye: inout SIMD4<Float>, aspect: Float, quiet: Bool) {
    guard active, aspect > 0 else { return }
    let t = time
    let lens = length(xyz(clip.transpose.columns.1))
    let axis = -xyz(clip.transpose.columns.3)
    let radius = (clip * C(origin + V(0, 0.96, -0.64), 1)).w
    let wide = min(1, sqrt(aspect / 0.85))
    let focus: V, offset: V, zoom: Float
    if underground {
      let slope = 0.21 * travel
      let lead: Float = quiet ? 0 : 0.18
      focus = path(lead) + up * 0.66
      offset = V(quiet ? 0 : -0.57 * slope, quiet ? 0.23 : 0.43 + 0.31 * slope, 4.23)
      zoom = 2.32 * wide
    } else {
      let weight = smooth(t, -18, 47) * (1 - smooth(t, 347, 399)) * (quiet ? 0.37 : 1)
      guard weight > 0 else { return }
      let dip = returning ? 1 - smooth(t, 267, 307) : smooth(t, 113, 177)
      let peak = returning ? bell(t, 274, 299, 333) : 0
      let local = origin + V(0.37 - 0.23 * dip, 0.71 - 0.68 * dip + 0.38 * peak, 0.02)
      let base = xyz(eye) - axis * radius
      focus = base + (local - base) * weight
      // Clear the raised south edge of the ledge. Ease around the left
      // shoulder for both rakes, then look straight into the opening.
      let basePitch: Float = returning ? 0.49 : 0.86
      let pitch = asin(axis.y) * (1 - weight) + weight * (basePitch + (1.39 - basePitch) * dip)
      let sweep = returning ? 0.32 - 0.65 * smooth(t, 267, 358)
        : 0.28 - 1.12 * smooth(t, 7, 72) + 0.41 * dip
      let angle = sweep * weight
      let span: Float = returning ? 5.38 : 4.89
      let distance = radius * (1 - weight) + weight * (span - (span - 2.31) * dip + 0.49 * peak)
      offset = V(sin(angle) * cos(pitch), sin(pitch), cos(angle) * cos(pitch)) * distance
      zoom = lens + (2.46 * wide - lens) * weight
    }
    let e = focus + offset
    let z = normalize(offset), x = normalize(cross(up, z)), y = cross(z, x)
    let view = simd_float4x4(rows: [
      C(x, -dot(x, e)), C(y, -dot(y, e)), C(z, -dot(z, e)), C(0, 0, 0, 1),
    ])
    let projection = simd_float4x4(rows: [
      C(zoom / aspect, 0, 0, 0), C(0, zoom, 0, 0), C(0, 0, -1.002, -0.1), C(0, 0, -1, 0),
    ])
    clip = projection * view
    eye = C(e, eye.w)
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard active else { return }
    if underground {
      passage(&ink, quiet)
      return
    }
    let t = time
    if let guest = partner, guest.lift >= 0 {
      let p = V(guest.position.x, 0.042, guest.position.y)
      let size = 0.59 * guest.scale
      shadow(&ink, p, V(size, 0, 0), V(0, 0, size * 0.79), 0.56 / (1 + 5 * guest.lift))
    }
    if !quiet {
      let send = !returning
      let u = send ? smooth(t, 17, 32) : smooth(t, 349, 369)
      let power = sin(.pi * u)
      if power > 0 {
        let hero = trainer
        let hand = V(hero.position.x, 1.05, hero.position.y) + V(0.52, 0, 0.29)
        let foot = origin + (send ? V(0.92, 0.49, -0.09) : V(1.02, 0.49, 0.08))
        let bead = hand + (foot - hand) * (send ? u : 1 - u) + up * (0.29 * power)
        let hue = send ? C(0.26, 0.96, 0.79, power) : C(1, 0.18, 0.11, power)
        let axis = V(0.24, 0, 0)
        ink.strip([bead - axis * 4, bead + axis], [up * 0.25, up * 0.25], hue, 2)
        ink.strip([foot, bead, hand], [.zero, up * 0.066, .zero], hue, 1)
      }
    }
    let open = returning ? 1 - smooth(t, 309, 343) :
      0.28 * smooth(t, 61, 72) + 0.27 * smooth(t, 84, 97) + 0.45 * smooth(t, 118, 133)
    if open > 0 { crater(&ink, open) }
    if quiet { return }
    if returning {
      eject(&ink, t - 276, mouth, 1.15)
      eject(&ink, t - 297, mouth, 0.91)
      eject(&ink, t - 325, origin, 0.43)
    } else {
      eject(&ink, t - 66, mouth + V(0.24, 0, 0.29), 0.63)
      eject(&ink, t - 89, mouth + V(0.12, 0, -0.01), 0.73)
      eject(&ink, t - 123, mouth, 1)
      eject(&ink, t - 148, mouth, 0.87)
    }
  }

  private func shadow(_ ink: inout BattleInk, _ center: V, _ x: V, _ z: V, _ alpha: Float) {
    var a = center + x
    for i in 1...16 {
      let angle = Float(i) * (.pi / 8)
      let b = center + x * cos(angle) + z * sin(angle)
      ink.quad(center, center, a, b, C(0.023, 0.009, 0.036, alpha), .zero)
      a = b
    }
  }

  // An irregular well cut into the surface, with an occluding raised rim.
  // Draw inner walls first since the field ink pass tests but never writes Z.
  private func crater(_ ink: inout BattleInk, _ amount: Float) {
    let center = mouth + up * 0.045
    let size = 0.61 * sqrt(amount)
    let deep = C(0.009, 0.004, 0.015, 1)
    let shade = C(0.096, 0.036, 0.045, 1)
    func rim(_ i: Int) -> (V, V, V) {
      let k = Float(i % 30)
      let angle = k * (.pi / 15) + 0.057 * sin(k * 3.27)
      let d = 1 + 0.054 * sin(5 * angle) + 0.055 * cos(13 * angle)
      let a = V(cos(angle), 0, 0.93 * sin(angle)) * (size * d)
      let lift = 0.104 + 0.049 * cos(2.54 * k) + 0.034 * sin(1.37 * k)
      let lip = center + a * (1.06 + 0.09 * sin(k * 5.23)) + up * (lift * amount)
      return (center + a * 0.79, lip, center + a * (1.37 + 0.16 * cos(k * 4.13)))
    }
    var (a, lip, u) = rim(0)
    for i in 0..<30 {
      let (b, edge, v) = rim(i + 1)
      let k = Float(i)
      let tint = 0.74 + 0.24 * sin(k * 2.41) + 0.17 * (a.x - center.x)
      let clay = C(0.42 * tint, 0.16 * tint, 0.063 * tint, 1)
      let gold = C(0.92 * tint, 0.47 * tint, 0.14 * tint, 1)
      ink.quad(center, center, a, b, deep, C(0.045, 0.016, 0.034, 1))
      ink.quad(a, b, edge, lip, shade, clay)
      let flat = lip + (u - lip) * 0.38, next = edge + (v - edge) * 0.45
      ink.quad(lip, edge, next, flat, gold, clay)
      ink.quad(flat, next, v, u, clay, C(0.17, 0.052, 0.031, 0.35))
      if i % 4 == 1 {
        let tip = u + (u - center) * (0.21 + 0.35 * tint)
        ink.quad(u, u + (v - u) * 0.29, tip, tip, shade, C(xyz(shade), 0))
      }
      if i % 3 != 1 {
        let rock = u + (u - center) * (0.12 * sin(3.1 * k)) + up * (0.027 * amount)
        stone(&ink, rock, size * (0.113 + 0.047 * cos(7.94 * k)), 3 * k, tint * 0.8)
      }
      (a, lip, u) = (b, edge, v)
    }
  }

  // The stone rotates around its short axis. A darker broken face trails
  // the sunlit edge. Soft fines expand independently of the hard fragments.
  private func stone(_ ink: inout BattleInk, _ p: V, _ radius: Float, _ angle: Float, _ u: Float) {
    let r = V(cos(angle), sin(angle), 0) * radius
    let h = V(-r.y, r.x, 0) * (0.54 + 0.63 * u)
    let tip = p + V(0, 0, radius * 0.68) + h * 0.19
    let clay = C(0.22 + 0.42 * u, 0.064 + 0.18 * u, 0.029 + 0.046 * u, 1)
    let light = C(0.61 + 0.36 * u, 0.27 + 0.29 * u, 0.082 + 0.16 * u, 1)
    ink.quad(p - r, p + h, p + r, tip, light, clay)
    ink.quad(p - r, tip, p + r, p - h * 1.23, clay, C(xyz(clay) * 0.41, 1))
  }

  private func eject(_ ink: inout BattleInk, _ age: Float, _ base: V, _ force: Float) {
    guard age >= 0, age < 45 else { return }
    for i in 0..<42 {
      let seed = Float(i) * 2.39996 + force * 15
      let u = 0.5 + 0.5 * sin(seed * 3.7), v = 0.5 + 0.5 * cos(seed * 8.9)
      let t = age - 4 * v
      let speed = (0.107 + 0.097 * u) * force
      let flight = speed / 0.0065
      let bounce = max(0, t - flight)
      let end = flight * 1.33
      guard t >= 0, t < end else { continue }
      let height = bounce > 0 ? bounce * (speed * 0.33 - 0.0065 * bounce) : t * (speed - 0.0065 * t)
      let dir = V(cos(seed), 0, sin(seed))
      let source: Float = force < 0.8 ? 0.04 : 0.34
      let p = base + dir * (source + (0.028 + v * 0.031) * (t - bounce * 0.59))
      let radius = force * (0.033 + 0.076 * v) * (1 - smooth(t, flight, end))
      stone(&ink, p + up * (height + radius + 0.045), radius, seed + t * (0.18 + v * 0.28), u)
    }
    for i in 0..<13 {
      let seed = Float(i) * 2.39996
      let u = age / (30 + 11 * sin(seed))
      guard u < 1 else { continue }
      let dir = V(cos(seed), 0, sin(seed))
      let p = base + dir * (0.36 + 0.94 * u) * force + up * (0.18 + 0.46 * u)
      let size = (0.14 + 0.33 * u) * force
      let dust = C(0.79, 0.43, 0.17, 0.39 * sin(.pi * u))
      var edge = p + V(size, 0, 0)
      for j in 1...8 {
        let angle = Float(j) * (.pi / 4)
        let next = p + V(cos(angle), sin(angle), -0.56 * sin(angle)) * size
        ink.quad(p, p, edge, next, dust, C(xyz(dust), 0))
        edge = next
      }
    }
  }
}

extension TunnelExit {
  // A section through the caldera. The ledges curl towards the lens.
  // Keep strata, crystal seams and overhangs fixed in tunnel space so the
  // moving camera gives the near wall a faster parallax than the far wall.
  private func passage(_ ink: inout BattleInk, _ quiet: Bool) {
    let x = travel
    let center = path(0)
    let dark = C(0.021, 0.009, 0.031, 1)
    let l = center + V(-18, 0, -4), r = center + V(18, 0, -4)
    ink.quad(l - up * 8, r - up * 8, r + up * 10, l + up * 10, dark, dark)
    let colors = [
      V(0.107, 0.044, 0.059), V(0.25, 0.081, 0.053), V(0.077, 0.033, 0.061),
      V(0.46, 0.18, 0.075), V(0.16, 0.055, 0.044), V(0.061, 0.026, 0.05),
      V(0.032, 0.014, 0.035), V(0.016, 0.007, 0.023),
    ]
    let depth: [Float] = [-2.9, -2.6, -2.16, -1.54, -1.26, -0.71, 0.23, 1.07, 1.52]
    for side: Float in [-1, 1] {
      let floor = side < 0
      let heights: [Float] = floor ? [0, 0.21, 0.32, 0.44, 0.51, 0.61, 0.69, 0.77, 7]
        : [0, 0.39, 0.67, 0.93, 1.02, 1.19, 1.43, 1.94, 7]
      func edge(_ i: Int) -> [V] {
        let s = Float(i)
        let u = s * 0.46 + 0.088 * sin(s * 3.8)
        let mid = origin + V(u, bed(u) + 0.67, 0)
        let wave = (0.086 * sin(2.45 * u + side) + 0.041 * cos(s * 8.1)) * (floor ? 0.32 : 1)
        var points = [V]()
        points.reserveCapacity(9)
        for j in 0...8 {
          let h = heights[j]
          let y = h * (1 + 0.058 * sin(s * 4.62 + h * 1.8)) + wave * min(1, h * 2)
          let z = depth[j] + 0.114 * cos(s * 2.37 + h)
          points.append(mid + V(0.09 * sin(h * 3 + s), side * y, z))
        }
        return points
      }
      let column = Int((x / 0.46).rounded())
      var a = edge(column - 20)
      for i in (column - 19)...(column + 20) {
        let b = edge(i)
        let d = Float(i) * 0.46 - x
        let seed = Float(i) * 13.71 + side
        let glow = 0.37 + 0.9 / (1 + 0.34 * d * d)
        let seam = 0.78 + 0.21 * cos(seed * 4.9)
        for j in 0..<8 {
          var pigment = colors[j] * (glow * seam)
          if floor && (5...6).contains(j) { pigment = V(0.29, 0.103, 0.051) * (glow * seam) }
          let light = C(pigment * 1.32, 1)
          let shade = C(pigment * 0.62, 1)
          ink.quad(a[j], b[j], b[j + 1], a[j + 1], light, shade)
          if j == 1 || j == 4 || j == 7 || (floor && j == 6) {
            let along = b[j] - a[j], down = a[j + 1] - a[j]
            let root = a[j] + along * (0.4 + 0.32 * cos(seed * 2.34))
            let crack = root + down * (j == 7 ? 0.057 : 0.82) - along * 0.16
            ink.quad(root, root + along * 0.085, crack, crack, dark, shade)
            let vein = a[j] + down * (j == 7 ? 0.023 : 0.57)
            let tip = vein + along * (0.72 + 0.15 * sin(seed))
            ink.quad(vein, tip, tip, vein + up * 0.024, C(pigment * 2, 1), shade)
          }
        }
        // Fluorite and amber pockets break through the darker basalt.
        if (i + (floor ? 2 : 0)) % 5 == 0 {
          let hue = floor ? V(0.084, 0.68, 0.64) : V(0.98, 0.39, 0.073)
          let sun = C(hue * glow, 1)
          for k: Float in [-1, 0, 1] {
            let p = b[5] + V(0.096 * k, 0, 0)
            let h = 0.34 + 0.13 * cos(seed + k) - abs(k) * 0.14
            let tip = p + V(0.12 * k, -side * h, 0.04)
            let axis = V(0.084, 0, 0)
            let spine = p + (tip - p) * 0.71
            ink.quad(p - axis, p, spine, spine - axis * 0.68, dark, sun)
            ink.quad(p, p + axis, spine + axis * 0.68, spine, dark, C(hue * 0.43, 1))
            ink.quad(spine - axis * 0.68, spine + axis * 0.68, tip, tip, sun, C(1, 0.97, 0.71, 1))
          }
        }
        stone(&ink, a[7], 0.094 + 0.049 * cos(seed), seed, 0.24 + 0.18 * sin(seed))
        a = b
      }
    }
    for dx: Float in [-0.63, 0.63] {
      let tangent = V(0.56, 0.56 * 0.21 * (x + dx), 0)
      shadow(&ink, path(dx), tangent, V(0, 0.057, -0.49), 0.75)
    }
    guard !quiet else { return }
    for i in 0..<48 {
      let s = Float(i) * 2.39996
      let u = 0.5 + 0.5 * cos(s * 9.23)
      let f = (time - 180) / (25 + 17 * u) + s
      let age = f - floor(f)
      let dx = 1.07 - 3.3 * age
      let y = 0.78 + sin(s) * (0.41 + 0.59 * age) - 0.91 * age * age
      let point = path(dx) + V(0, y, 0.87 * cos(s))
      stone(&ink, point, (0.017 + 0.041 * u) * sin(.pi * age), s + 13 * age, u)
    }
  }

  // Field-specific articulation for Grovyle's supplied bind and skin253's
  // extended fan, crest and claw joints. Never instantiate a battle beat.
  func palette(_ joints: [RescueJoint]) -> [simd_float4x4]? {
    guard active, live.species == 278, partner != nil, joints.count == 21 || joints.count == 52,
      joints[2].name == "Pelvis_02", joints[14].name == "Head_00",
      joints[18].name == "R_Hand_022",
      joints.enumerated().allSatisfy({ $1.parent >= -1 && $1.parent < $0 })
    else { return nil }
    typealias Q = simd_quatf
    let t = time
    let right = V(1, 0, 0), front = V(0, 0, 1)
    func pitch(_ a: Float) -> Q { Q(angle: a, axis: right) }
    func yaw(_ a: Float) -> Q { Q(angle: a, axis: up) }
    let cycle = (t - 180) * 0.29
    let first = bell(t, 53, 66, 78)
    let second = bell(t, 76, 89, 103)
    let scoop = first + second
    let brace = bell(t, 100, 108, 115) + bell(t, 304, 310, 321)
    let tuck = underground ? 0.18 : bell(t, 108, 123, 150) + bell(t, 271, 289, 308)
    let turn = underground ? sin(cycle) : first - second
    let lower = 0.11 * scoop + 0.087 * brace + 0.016 * sin(t * 0.18)
    let hip = V(0.034 * turn, 0.415 - lower, -0.061 + 0.069 * scoop)
    let pelvis = yaw(-0.14 * turn) * pitch(0.17)
    let spine = yaw(0.37 * turn) * pitch(0.37 + 0.74 * scoop + 0.37 * brace + 0.27 * tuck)
    let head = yaw(-0.13 * turn) * pitch(0.34 * scoop + 0.17 * tuck - 0.13 * brace)
    var q = Array(repeating: pitch(0), count: joints.count)
    func link(_ i: Int) -> V { joints[i + 1].pivot - joints[i].pivot }

    // Two rigid links, with an explicit pole to keep elbows out and knees
    // forward. Limit extension just short of the straight-arm singularity.
    func solve(_ i: Int, _ target: V, _ pole: V) {
      let a = link(i), b = link(i + 1)
      let axis = normalize(target)
      let d = min(length(a) + length(b) - 0.0001, length(target))
      let along = (length_squared(a) - length_squared(b) + d * d) / (2 * d)
      let bend = normalize(pole - axis * dot(axis, pole))
      let joint = axis * along + bend * sqrt(max(0, length_squared(a) - along * along))
      q[i] = Q(from: normalize(a), to: normalize(joint))
      q[i + 1] = Q(from: normalize(b), to: normalize(axis * d - joint))
    }
    q[2] = pelvis
    q[9] = spine
    q[13] = simd_slerp(spine, head, 0.51)
    q[14] = head
    q[15] = head * pitch(0.096 * scoop)
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let leg = 3 + 3 * i, arm = 10 + 6 * i, leaf = 26 + 13 * i
      let stride = underground ? cos(cycle) * s : 0
      let socket = hip + pelvis.act(joints[leg].pivot - joints[2].pivot)
      let step = underground ? 0.12 * max(0, turn * s) : 0
      let ankle = V(s * 0.266, joints[leg + 2].pivot.y + 0.112 * tuck + step,
                    s * 0.063 - 0.15 * tuck + 0.12 * stride)
      solve(leg, ankle - socket, V(0.52 * s, 0, 1))
      q[leg + 2] = yaw(-s * 0.31) * pitch(0.43 * tuck)
      let shoulder = hip + pelvis.act(joints[9].pivot - joints[2].pivot)
        + spine.act(joints[arm].pivot - joints[9].pivot)
      let start: Float = i == 0 ? 66 : 89
      let wind = bell(t, start - 20, start - 10, start)
      let rake = bell(t, start - 8, start, start + 12)
      let pull = smooth(t, start, start + 12)
      var hand = V(s * 0.36, 0.46 + 0.56 * wind - 0.39 * rake, 0.31 + 0.18 * wind)
      hand.z += (0.36 - 0.82 * pull) * rake - 0.21 * tuck
      if underground {
        hand = shoulder + V(s * 0.21, -0.17 + s * 0.25 * cos(cycle), 0.19 + 0.31 * turn * s)
      }
      solve(arm, hand - shoulder, V(s, 0.33, -0.44))
      let forearm = q[arm + 1]
      q[arm + 2] = forearm * Q(angle: -s * (0.28 + 0.41 * rake), axis: front)
      q[19 + i] = yaw(-s * 0.29 + 0.18 * turn) * pitch(0.29 + 0.23 * scoop)
      if joints.count == 52 {
        q[leaf] = q[19 + i] * pitch(0.19 * sin(t * 0.23 - s))
        for k in 0..<3 {
          let fan = forearm * yaw(s * Float(k - 1) * (0.15 + 0.24 * wind))
          q[leaf + 1 + k] = fan
          q[leaf + 4 + k] = fan * pitch(0.19 * sin(t * 0.31 + Float(k)) + 0.3 * rake)
        }
        for k in 0...1 {
          q[leaf + 7 + k] = q[arm + 2] * Q(angle: -s * 0.51 * rake, axis: front)
          q[leaf + 9 + k] = q[leg + 2]
          q[leaf + 11 + k] = head * Q(angle: (k == 0 ? -0.09 : 0.12) * scoop, axis: front * s)
        }
      }
    }
    if joints.count == 52 {
      for k in 0..<5 {
        let delay = Float(k) * 1.5
        let wave = 0.14 * sin((t - delay) * 0.26)
        q[21 + k] = head * yaw(0.19 * sin((t - delay) * 0.17)) * pitch(wave - 0.24 * scoop)
      }
    }
    var result = [simd_float4x4]()
    result.reserveCapacity(joints.count)
    for (i, j) in joints.enumerated() {
      let point = j.parent < 0 ? C(hip + j.pivot - joints[2].pivot, 1)
        : result[j.parent] * C(j.pivot, 1)
      var m = simd_float4x4(q[i])
      m.columns.3 = point - C(q[i].act(j.pivot), 0)
      result.append(m)
    }
    return result
  }
}
