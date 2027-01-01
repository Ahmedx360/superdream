import simd

// Outrage: the temper boils over, takes the shape of a dragon's head and
// bites three times. Double-Edge: one reckless charge whose shock splits
// into a gold edge for the target and a red edge that comes straight back.
// Cartridge damage can land on any tick. Everything before it runs on the
// announcement, and only the hit clock may touch the defender.
private struct Fury {
  let outrage, missed, knockout: Bool
  let age, h, side, arrival, clocked, strain: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "outrage": outrage = true
    case "double edge": outrage = false
    default: return nil
    }
    age = beat.performanceAge
    clocked = beat.running
    strain = beat.strain
    side = beat.side
    missed = beat.missed
    h = missed ? -1 : beat.impact
    knockout = beat.knockout && h >= 0
    let loaded = smooth(age, 70, 128) * (1 - smooth(age, 214, 248))
    arrival = 5 + (4 * (1 - loaded)).rounded()
  }

  var clock: MoveTimeline { MoveTimeline(age: age, hit: h) }
  var time: Float { clocked }
  var strike: Float { h - arrival }
  var rush: Float { smooth(h, 0, arrival) }
  var unwind: Float { 1 - smooth(age, 214, 252) }
  static let bites: [Float] = [0, 7, 14]
  static let stomps: [Float] = [108, 131, 154]
  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float { MoveSculpt.arc(t, a, b) }

  // MARK: Outrage

  var seethe: Float { clock.envelope(.announce, 6, 46, 58, 76) }
  var roar: Float { clock.envelope(.announce, 58, 80, 92, 104) }
  var blaze: Float {
    let lit = smooth(age, 26, 82) * unwind
    return (lit + (1 - lit) * rush) * (1 - smooth(strike, 16, 27))
  }
  // Jaw angle in radians. Each bite opens wide and slams on its own tick.
  var gape: Float {
    var open = 0.62 * smooth(age, 146, 176) + (0.05 + 0.10 * strain) * sin(0.16 * time)
    if h >= 0 { open += (0.98 - open) * smooth(h, 0, arrival - 2) }
    for b in Self.bites where strike > b - 2 {
      open = 0.98 * (1 - smooth(strike, b - 2, b + 0.5))
      if b < 14 { open += 0.90 * smooth(strike, b + 1.5, b + 5) }
    }
    return open
  }

  private func rampage() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let shake = sin(clocked * 1.13) * (seethe + 0.5 * roar + 0.45 * strain)
    let coil = smooth(age, 158, 180) * unwind
    var lane: Float = 0, step: Float = 0, hop: Float = 0, thud: Float = 0, twist: Float = 0
    for (i, s) in Self.stomps.enumerated() {
      let way: Float = i.isMultiple(of: 2) ? 1 : -1
      let go = smooth(age, s - 13, s)
      lane += (way * 0.25 - lane) * go
      twist += (way * 0.34 - twist) * go
      step += 0.13 * go
      hop += arc(age, s - 13, s)
      thud += smooth(age, s - 1, s + 2) * (1 - smooth(age, s + 3, s + 12))
    }
    lane *= 1 - smooth(age, 158, 180)
    twist *= 1 - smooth(age, 158, 180)
    let wait = (1 - rush) * unwind
    p.position.x = side * (lane + 0.018 * shake) * wait
    p.position.y = (step - 0.20 * coil - 0.10 * seethe - 0.08 * roar) * wait
    p.yaw = side * (twist + 0.05 * shake + 0.055 * sin(0.13 * time) * coil) * wait
    p.tilt = (0.20 * seethe - 0.30 * roar - 0.13 * hop + 0.16 * thud + 0.19 * coil) * wait
    p.action.x = (0.16 * seethe - 0.10 * roar + 0.24 * thud + 0.17 * coil) * wait
    p.action.y = (0.9 * roar + 0.55 * hop + 0.45 * coil) * wait
    p.action.z = side * 0.17 * twist * wait
    p.lift = 0.27 * hop * wait
    p.flash = 0.10 * seethe * (0.5 + 0.5 * shake) + 0.22 * roar

    guard h > 0 else {
      p.lift = max(p.lift, MoveSculpt.footing(p))
      return p
    }
    // Stay in close and throw the shoulders the other way for each bite.
    let home = smooth(h, arrival + 17, 35)
    let back = arc(h, arrival + 17, 35)
    let drive = rush * (1 - home)
    p.position.y += 1.10 * drive
    p.action.y += 0.9 * drive
    p.lift += 0.30 * arc(h, 0, arrival) + 0.24 * back
    for (i, b) in Self.bites.enumerated() {
      let way: Float = i.isMultiple(of: 2) ? 1 : -1
      let snap = smooth(strike, b - 3, b) * (1 - smooth(strike, b + 1, b + 7))
      p.yaw += side * way * 0.42 * snap
      p.action.z += side * way * 0.17 * snap
      p.tilt += 0.24 * snap
      p.position.y += 0.13 * snap
      p.position.x += side * way * 0.09 * snap
      p.action.x += 0.13 * snap
    }
    // Out of breath. A small dizzy roll as the fire goes out.
    let dizzy = smooth(h, 26, 31) * (1 - smooth(h, 32, 37))
    p.tilt -= 0.17 * back - 0.13 * dizzy
    p.action.x += 0.17 * dizzy
    p.lift = max(p.lift, MoveSculpt.footing(p))
    return p
  }

  // MARK: Double-Edge

  static let scrapes: [Float] = [22, 41, 60]
  var charge: Float {
    let set = smooth(age, 74, 150) * unwind
    return (set + (1 - set) * rush) * (1 - smooth(strike, 0, 4))
  }

  private func reckless() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let wait = (1 - rush) * unwind
    var scrape: Float = 0
    for s in Self.scrapes { scrape += smooth(age, s - 8, s) * (1 - smooth(age, s + 1, s + 9)) }
    let crouch = smooth(age, 66, 92) * (1 - smooth(age, 97, 110))
    // Three gathering bounds, then lean on the shock and wait for the cue.
    let run = smooth(age, 100, 158)
    let bound = arc(age, 100, 119) + 1.1 * arc(age, 119, 138) + 0.8 * arc(age, 138, 156)
    let lean = smooth(age, 150, 172)
    let quake = sin(1.21 * time) * (crouch + 0.6 * lean)
    p.position.y = (-0.11 * scrape - 0.32 * crouch + 0.40 * run) * wait
    p.position.x = side * 0.012 * quake * wait
    p.tilt = (0.13 * scrape + 0.27 * crouch - 0.10 * bound + 0.23 * lean) * wait
    p.action.x = (0.12 * scrape + 0.27 * crouch + 0.13 * lean + 0.02 * quake) * wait
    p.action.y = (0.25 * scrape + 0.6 * bound + 0.5 * lean) * wait
    p.yaw = side * (0.12 * scrape * sin(age * 0.17) - 0.16 * lean) * wait
    p.lift = 0.17 * bound * wait
    p.flash = 0.13 * charge
    guard h > 0 else {
      p.lift = max(p.lift, MoveSculpt.footing(p))
      return p
    }
    // Shoulder first. Hold the crush for three ticks, then take the recoil.
    let fling = min(1, max(0, (strike - 3) / 14))
    let fly = 4 * fling * (1 - fling)
    let crush = smooth(strike, -1, 1) * (1 - smooth(strike, 2, 6))
    let skid = smooth(strike, 16, 18) * (1 - smooth(strike, 19, 25))
    let home = smooth(h, arrival + 18, 36)
    p.position.y += 1.26 * rush - (1.26 + 0.14) * (fling * (2 - fling)) + 0.14 * home
    p.position.x += side * 0.18 * (fling - home)
    p.yaw += side * (-0.38 * rush + 0.38 * smooth(strike, 3, 9) + 0.55 * fly)
    p.tilt += 0.30 * rush * (1 - smooth(strike, 2, 6)) - 0.52 * fly + 0.24 * skid
    p.action.x += 0.34 * crush + 0.27 * skid
    p.action.y += 0.9 * rush * (1 - smooth(strike, 2, 7))
    p.action.z += side * (0.14 * rush * (1 - smooth(strike, 2, 6)) - 0.30 * fly)
    p.lift += 0.12 * arc(h, 0, arrival) + 0.52 * fly + 0.10 * arc(strike, 17, 24)
    p.flash += 0.42 * smooth(strike, 2, 4) * (1 - smooth(strike, 6, 14))
    p.lift = max(p.lift, MoveSculpt.footing(p))
    return p
  }

  func caster() -> Pose {
    if missed {
      // BattleBeat eases the body home. Lunge through the empty mark.
      let pass = smooth(age, 63, 93)
      var p = Pose(position: V2(0, 1.5 * pass - 0.2 * arc(age, 20, 62)), yaw: side * 0.5 * smooth(age, 82, 104))
      p.tilt = 0.24 * arc(age, 14, 64) + 0.20 * arc(age, 63, 101)
      p.action.x = 0.22 * arc(age, 14, 62)
      p.action.y = 0.8 * pass
      p.lift = max(MoveSculpt.footing(p), 0.24 * arc(age, 63, 95))
      return p
    }
    return outrage ? rampage() : reckless()
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard h >= 0 else {
      // Flinch from the noise without implying a hit.
      let brace = outrage ? roar + 0.6 * smooth(age, 150, 176) * unwind : 0.7 * charge
      p.position.y = -0.055 * brace
      p.tilt = -0.075 * brace
      p.action.x = 0.07 * brace
      p.lift = MoveSculpt.footing(p)
      return p
    }
    let brace = (outrage ? roar + 0.6 * smooth(age, 150, 176) * unwind : 0.7 * charge) * (1 - smooth(h, 0, arrival))
    p.position.y = -0.055 * brace
    p.tilt = -0.075 * brace
    p.action.x = 0.07 * brace
    if outrage {
      for (i, b) in Self.bites.enumerated() {
        let way: Float = i.isMultiple(of: 2) ? 1 : -1
        let jolt = smooth(strike, b, b + 1.5) * (1 - smooth(strike, b + 2, b + 7))
        p.position.y -= 0.10 * smooth(strike, b, b + 4)
        p.position.x += side * way * 0.12 * jolt
        p.yaw += side * way * 0.36 * jolt
        p.tilt += (i == 2 ? 0.02 : 0.15) * jolt
        p.action.z += side * way * 0.17 * jolt
        p.action.x += 0.27 * jolt
        p.flash += 0.42 * jolt
      }
      let u = min(1, max(0, (strike - 14) / 9))
      let toss = 4 * u * (1 - u)
      p.position.y -= 0.34 * u * (2 - u)
      p.lift = 0.46 * toss
      p.tilt -= 0.36 * toss
    } else {
      let jolt = smooth(strike, 0, 1.5) * (1 - smooth(strike, 3, 7))
      let u = min(1, max(0, (strike - 2) / 14))
      let toss = 4 * u * (1 - u)
      p.position.y -= 0.86 * u * (2 - u) - 0.09 * jolt
      p.position.x += side * 0.19 * toss
      p.tilt -= 0.55 * toss
      p.yaw -= side * 0.52 * toss
      p.action.z += side * 0.34 * toss
      p.action.x += 0.38 * jolt
      p.lift = 0.60 * toss + 0.15 * arc(strike, 16, 23)
      p.flash = 0.55 * jolt
    }
    let land = smooth(strike, 15, 17) * (1 - smooth(strike, 18, 24))
    if !outrage { p.action.x += 0.26 * land }
    if !knockout {
      // Walk back to the mark in one clean hop.
      let back = smooth(h, 27, 37)
      p.position *= 1 - back
      p.yaw *= 1 - back
      p.tilt *= 1 - back
      p.lift += 0.11 * arc(h, 27, 37)
    } else {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    p.lift = max(p.lift, MoveSculpt.footing(p))
    return p
  }
}

extension BattleBeat {
  func poseFury(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let fury = Fury(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? fury.caster() : fury.receiver()
    let lane = casting ? forward : -forward
    // Local x is always toward the near sideline, so mirror it once here.
    p.position += lane * (casting ? q.position.y : -q.position.y) + V2(0.6, 0.8) * (side * q.position.x)
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= q.scale
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

extension BattleInk {
  mutating func drawFury(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let fury = Fury(beat) else { return false }
    guard !beat.missed else { return true }
    if fury.outrage {
      tantrum(fury, root, target, view, right, vertical, axis)
    } else {
      twinEdge(fury, root, target, view, right, vertical, axis)
    }
    return true
  }

  static var crimson: MoveSculpt.Skin {
    MoveSculpt.Skin(V(0.27, 0.003, 0.012), V(0.86, 0.045, 0.012), V(1, 0.24, 0.02), 0.25)
  }
  static var orange: MoveSculpt.Skin {
    MoveSculpt.Skin(V(0.70, 0.035, 0.004), V(1, 0.27, 0.014), V(1, 0.42, 0.03))
  }
  static var ivory: MoveSculpt.Skin {
    MoveSculpt.Skin(V(0.62, 0.30, 0.09), V(1, 0.86, 0.55), V(1, 0.45, 0.06), 0.6)
  }

  // A licking, tapered tongue of fire. The root stays put and the tip trails.
  func tongue(
    _ s: inout MoveSculpt, _ root: V, _ rise: V, _ drag: V, _ width: V, _ r: Float,
    _ clock: Float, _ skin: MoveSculpt.Skin
  ) {
    let sway = normalize(cross(rise, s.view) + V(0.0001, 0, 0))
    let line = (0...7).map { j -> V in
      let f = Float(j) / 7
      let lick = sin(clock * 0.24 - f * 3.9) * f * 0.16 * length(rise)
      return root + rise * f + drag * (f * f) + sway * lick
    }
    s.loft(line, width, 5, skin) { f in
      let w = r * (0.62 + 1.25 * f) * powf(1 - f, 0.85)
      return V2(w, w * 0.62)
    }
  }

  private mutating func tantrum(
    _ c: Fury, _ root: V, _ target: V, _ view: V, _ right: V, _ vertical: V, _ axis: V
  ) {
    let up = V(0, 1, 0), near = V(0.6, 0, 0.8)
    let clock = c.time, strike = c.strike, blaze = c.blaze
    let tint = C(1, 0.115, 0.012, 1)
    let floor = V(root.x, 0.03, root.z)
    let hold = target - axis * 0.24 + up * 0.02
    // Grass first: a hot draft, the three stomps, then the three bites.
    var stomp: Float = 0, thump = C.zero
    for s in Fury.stomps where c.age >= s && c.h < 0 {
      let u = smooth(c.age, s, s + 26)
      stomp = max(stomp, sin(.pi * min(1, u + 0.02)))
      if c.age < s + 24 { thump = C(floor + up * 0.1, c.age - s + 1) }
    }
    var bite: Float = -1
    for b in Fury.bites where strike >= b { bite = strike - b }
    let last = strike >= 14
    if bite >= 0 {
      let impulse = C(normalize(axis - up * (last ? -0.4 : 0.3)), last ? 1.42 : 0.86)
      illuminate(Impact(source: C(hold, bite + 1), impulse: impulse, tint: tint))
    } else if thump.w > 0 {
      illuminate(Impact(source: thump, impulse: C(0, -1, 0, 0.62), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let quake = smooth(strike, 13, 16) * (1 - smooth(strike, 18, 32))
    bend(axis, C(floor + up * 0.3, 0.52 * blaze + 0.4 * stomp),
      C(hold, bite >= 0 ? 0.85 * (1 - smooth(bite, 0, 10)) : 0),
      C(V(target.x, 0.1, target.z) + axis * (0.9 * smooth(strike, 14, 32)), 0.9 * quake))

    var shape = MoveSculpt(view)
    // The aura climbs up the back. Keep the fire in front of the body low.
    if blaze > 0.01 {
      let surge = 0.74 + 0.52 * c.roar + 0.26 * smooth(c.age, 150, 180) + 0.35 * smooth(strike, -4, 0)
      for i in 0..<19 {
        let k = Float(i)
        let a = k * 2.39996 + 0.012 * clock
        let out = axis * cos(a) + near * sin(a)
        let hidden = smooth(-dot(out, view), -0.75, 0.45)
        let pulse = 0.79 + 0.21 * sin(clock * 0.17 + k * 2.3)
        let tall = blaze * surge * pulse * (0.24 + 0.92 * hidden)
        let base = floor + out * (0.44 + 0.10 * cos(k * 3.7))
        let drag = (-axis * (0.10 + 0.55 * c.rush) - out * 0.20) * tall
        tongue(&shape, base, up * tall, drag, cross(out, up), 0.105 * blaze, clock + k * 11,
          i % 3 == 0 ? Self.orange : Self.crimson)
      }
    }
    // Low ring of fire running out from each heavy step.
    for (n, s) in Fury.stomps.enumerated() {
      let u = (c.age - s) / 27
      guard u > 0, u < 1, c.h < 14 else { continue }
      let reach = 0.35 + 1.05 * u * (2 - u), size = sin(.pi * powf(u, 0.55)) * (1 - smooth(c.h, 0, 10))
      for i in 0..<16 {
        let a = Float(i) * .pi / 8 + Float(n) * 0.4
        let out = axis * cos(a) + near * sin(a)
        tongue(&shape, floor + out * reach, up * (0.30 * size) + out * 0.05, out * (0.13 * size),
          cross(out, up), 0.085 * size, clock + Float(i) * 7, i % 2 == 0 ? Self.orange : Self.crimson)
      }
    }
    // The final bite forces the fire up through the turf under the target.
    let burst = (strike - 13) / 24
    if burst > 0, burst < 1 {
      let mark = V(target.x, 0.03, target.z)
      let tall = sin(.pi * powf(burst, 0.42))
      for i in 0..<24 {
        let k = Float(i), a = k * 2.39996
        let out = axis * cos(a) + near * sin(a)
        let ring = 0.20 + 0.42 * (k / 24) + 0.34 * burst
        let hidden = smooth(-dot(out, view), -0.6, 0.6)
        let rise = up * (tall * (2.05 - 1.15 * k / 24) * (0.36 + 0.74 * hidden))
        tongue(&shape, mark + out * ring, rise, out * (0.30 * tall), cross(out, up),
          0.165 * tall, clock + k * 13, i % 2 == 0 ? Self.orange : Self.crimson)
      }
    }
    // Head and mane. It wells up over the shoulders on the last stomp.
    let grown = smooth(c.age, 142, 168) * c.unwind
    let loom = (grown + (1 - grown) * c.rush) * (1 - smooth(strike, 17, 26))
    if loom > 0.12 {
      let sway = 0.045 * sin(0.11 * clock)
      // It rears up clear of the wings and swells for as long as it is held.
      let above = root + axis * (0.62 + 0.06 * c.strain) + up * (1.46 + sway + 0.30 * c.strain) + near * (0.16 + 0.22 * c.strain)
      var spot = above
      var nose = normalize(axis - up * (0.16 + 0.4 * sway))
      var roll: Float = 0
      if c.h >= 0 {
        let hit = hold - axis * 0.52 + up * 0.10
        let u = smooth(c.h, 0, c.arrival)
        spot = above + (hit - above) * u + up * (0.30 * MoveSculpt.arc(c.h, 0, c.arrival))
        for (i, b) in Fury.bites.enumerated() {
          let way: Float = i.isMultiple(of: 2) ? 1 : -1
          let pull = smooth(strike, b + 1.5, b + 4) * (1 - smooth(strike, b + 4, b + 7))
          let snap = smooth(strike, b - 3, b) * (1 - smooth(strike, b + 1, b + 6))
          if b < 14 { spot -= axis * (0.36 * pull) - up * (0.24 * pull) }
          roll += way * 0.44 * snap
          nose = normalize(nose + near * (way * 0.28 * snap) - up * (0.16 * snap))
        }
        let lift = smooth(strike, 16, 27)
        spot += up * (0.62 * lift) - axis * (0.2 * lift)
      }
      dragonHead(&shape, spot, nose, near, roll, c.gape, 1.02 * loom * (1 + 0.16 * c.strain), clock)
    }
    shape.paint(&self)

    // Bright cracks spread through the turf while the anger is held in.
    let crack = smooth(c.age, 14, 74) * c.unwind * (1 - smooth(strike, 4, 24))
    if crack > 0.01 {
      for i in 0..<9 {
        let k = Float(i), a = k * 0.698 + 0.4
        var line = [floor - up * 0.012]
        for j in 1...4 {
          let f = Float(j) / 4
          let b = a + 0.32 * sin(k * 5 + Float(j) * 2.1)
          line.append(floor - up * 0.006 + (axis * cos(b) + near * sin(b)) * ((0.34 + 0.62 * f) * crack * (0.8 + 0.3 * abs(sin(k * 2)))))
        }
        let w = (axis * sin(a) - near * cos(a)) * 0.055
        strip(line, line.indices.map { w * (1 - Float($0) / 5) }, C(1, 0.16, 0.01, 0.9 * crack), 1)
      }
    }
    if bite >= 0, strike < 32 {
      let dir = normalize(axis + up * (last ? 0.8 : -0.2))
      self.burst(hold, dir, view, bite, last ? 1.45 : 0.72)
    }
    embers(c, floor, target, axis, near, view)
    // Smoke closes over the scorched mark as the flames thin out.
    for i in 0..<18 {
      let k = Float(i)
      let u = (strike - 15 - k * 0.35) / 18
      guard u > 0, u < 1 else { continue }
      let out = axis * cos(k * 2.4) + near * sin(k * 2.4)
      let p = V(target.x, 0.16, target.z) + out * (0.30 + 0.42 * u) + up * (0.95 * u)
      sculptPuff(p, right, vertical, 0.20 + 0.32 * u, V(0.052, 0.030, 0.034),
        0.72 * sin(.pi * powf(u, 0.6)), k + u * 2)
    }
  }

  // Shared by the wind-up, the bites and the long fall afterwards.
  private mutating func embers(
    _ c: Fury, _ floor: V, _ target: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    for i in 0..<22 {
      let k = Float(i)
      let u = (c.time / 58 + abs(sin(k * 12.9898) * 43.758)).truncatingRemainder(dividingBy: 1)
      let size = c.blaze * sin(.pi * u)
      guard size > 0.02 else { continue }
      let a = k * 2.4 + u * 2.6
      let out = axis * cos(a) + near * sin(a)
      let p = floor + out * (0.42 + 0.31 * u) + up * (0.15 + 1.75 * u)
      let w = normalize(cross(view, up)) * (0.026 * size)
      strip([p - up * (0.15 * size), p + up * 0.02], [w, w], C(1, 0.22, 0.018, size), 2)
    }
    for i in 0..<30 {
      let k = Float(i)
      let t = c.strike - 14 - Float(i % 4)
      guard t > 0, t < 24 else { continue }
      let a = k * 2.39996
      let v = (axis * cos(a) + near * sin(a)) * (0.030 + 0.034 * abs(sin(k * 5.1))) + axis * 0.012
        + up * (0.075 + 0.055 * abs(cos(k * 3.3)))
      func at(_ t: Float) -> V { V(target.x, 0.22, target.z) + v * t - up * (0.0034 * t * t) }
      let p = at(t)
      guard p.y > 0.02 else { continue }
      let run = p - at(t - 1.8)
      let n = cross(run, view)
      guard length_squared(n) > 1e-8 else { continue }
      let w = normalize(n) * (0.034 * (1 - t / 26))
      strip([p - run, p + run * 0.2], [w, w], C(1, 0.20, 0.014, 1 - smooth(t, 14, 24)), 2)
    }
  }

  // Skull, hinged jaws, two rows of teeth, swept horns and a burning mane.
  func dragonHead(
    _ s: inout MoveSculpt, _ p: V, _ nose: V, _ near: V, _ roll: Float, _ gape: Float,
    _ size: Float, _ clock: Float
  ) {
    let up = V(0, 1, 0)
    let flat = normalize(near - nose * dot(near, nose))
    let top = cross(nose, flat) .y > 0 ? cross(nose, flat) : -cross(nose, flat)
    let x = flat * cos(roll) + top * sin(roll), y = top * cos(roll) - flat * sin(roll)
    let hinge = p - y * (0.05 * size)
    func jaw(_ angle: Float) -> (V, V) {
      (normalize(nose * cos(angle) + y * sin(angle)), normalize(y * cos(angle) - nose * sin(angle)))
    }
    let upper = jaw(0.58 * gape), lower = jaw(-0.80 * gape)
    let hide = Self.crimson, fire = Self.orange, bone = Self.ivory
    s.ball(p + y * (0.05 * size), x * (0.27 * size), y * (0.23 * size), nose * (0.33 * size), hide)
    func muzzle(_ d: V, _ n: V, _ long: Float, _ tall: Float, _ lift: Float) {
      let line = (0...8).map { j -> V in
        let f = Float(j) / 8
        return hinge + d * ((0.05 + long * f) * size) + n * ((lift + 0.055 * f * f) * size)
      }
      s.loft(line, x, 8, hide) { f in
        let nostril = 0.030 * smooth(f, 0.62, 0.85)
        let end = f > 0.93 ? Float(0.62) : 1
        return V2((0.225 - 0.115 * f + nostril) * end, (tall - 0.45 * tall * f + nostril * 0.6) * end) * size
      }
    }
    s.overlay = 0.04 * size
    muzzle(upper.0, upper.1, 0.76, 0.135, 0.075)
    muzzle(lower.0, lower.1, 0.66, 0.085, -0.055)
    for way: Float in [-1, 1] {
      // Only the side of the face turned to the lens comes forward.
      let seen = smooth(dot(x * way, s.view), -0.1, 0.4)
      s.overlay = 0.02 * size
      for j in 0..<5 {
        let f = 0.24 + 0.155 * Float(j)
        let long: Float = (j == 4 ? 0.19 : 0.115 + 0.02 * Float(j % 2)) * size
        let out = x * (way * (0.170 - 0.085 * f) * size)
        let a = hinge + upper.0 * ((0.05 + 0.76 * f) * size) + out - upper.1 * (0.005 * size)
        s.loft([a, a - upper.1 * (long * 0.55) - upper.0 * 0.008, a - upper.1 * long - upper.0 * (0.03 * size)], x, 5, bone) {
          V2(repeating: 0.034 * size * (1 - $0))
        }
        guard j > 0 else { continue }
        let b = hinge + lower.0 * ((0.02 + 0.66 * f) * size) + out * 0.86 + lower.1 * (0.004 * size)
        s.loft([b, b + lower.1 * (long * 0.45), b + lower.1 * (long * 0.8)], x, 5, bone) {
          V2(repeating: 0.030 * size * (1 - $0))
        }
      }
      s.overlay = 0.10 * size * seen
      let brow = p + y * (0.225 * size) + x * (way * 0.150 * size) + nose * (0.13 * size)
      s.ball(brow, x * (0.058 * size), normalize(y + nose * 0.42) * (0.030 * size),
        normalize(nose - y * 0.42) * (0.150 * size), hide, 8, 6)
      let eye = p + y * (0.130 * size) + x * (way * 0.232 * size) + nose * (0.200 * size)
      let glow = MoveSculpt.Skin(V(1, 0.62, 0.04), V(1, 0.94, 0.42), V(1, 0.5, 0.02))
      s.ball(eye, x * (0.050 * size), normalize(y + nose * 0.35) * (0.046 * size),
        normalize(nose - y * 0.35) * (0.092 * size), glow, 8, 6)
      s.overlay = 0.16 * size * seen
      let slit = MoveSculpt.Skin(V(0.02, 0, 0), V(0.10, 0.004, 0.002), V(0.3, 0.02, 0))
      s.ball(eye + x * (way * 0.040 * size) + nose * (0.018 * size), x * (0.018 * size),
        y * (0.040 * size), nose * (0.017 * size), slit, 6, 5)
      let nostril = hinge + upper.0 * (0.755 * size) + upper.1 * (0.205 * size) + x * (way * 0.066 * size)
      s.ball(nostril, x * (0.030 * size), upper.1 * (0.028 * size), upper.0 * (0.048 * size), hide, 8, 5)
      s.ball(nostril + upper.1 * (0.012 * size) + upper.0 * (0.030 * size) + x * (way * 0.016 * size), x * (0.017 * size),
        upper.1 * (0.016 * size), upper.0 * (0.020 * size), slit, 6, 5)
      s.overlay = 0.05 * size * seen
      let horn = p + y * (0.17 * size) + x * (way * 0.17 * size) - nose * (0.08 * size)
      let sweep = (0...8).map { j -> V in
        let f = Float(j) / 8
        return horn + (x * (way * (0.30 * f - 0.12 * f * f)) + y * (0.20 * f + 0.34 * f * f) - nose * (0.72 * f - 0.20 * f * f)) * size
      }
      s.loft(sweep, x, 7, bone) { f in V2(repeating: 0.080 * size * powf(1 - f, 0.8)) }
    }
    // Furnace light at the back of the throat.
    s.overlay = -0.03 * size
    let throat = MoveSculpt.Skin(V(0.85, 0.12, 0.006), V(1, 0.45, 0.04), V(1, 0.6, 0.1))
    s.ball(hinge + nose * (0.20 * size), x * (0.13 * size), y * (min(0.12, 0.13 * gape) * size + 0.001), nose * (0.14 * size), throat, 8, 6)
    // Rooted over the crown, so that the skull never shows as a bare ball.
    for i in 0..<13 {
      let k = Float(i)
      let a = (k / 12 - 0.5) * 3.9
      let out = y * cos(a) + x * sin(a)
      s.overlay = (0.30 * dot(out, s.view) - 0.04) * size
      let base = p + out * (0.20 * size) - nose * ((i % 2 == 0 ? 0.02 : 0.13) * size)
      let long = (0.62 + 0.24 * sin(k * 2.7 + clock * 0.12)) * size
      tongue(&s, base, (out * 0.36 - nose * 0.92) * long, up * (0.22 * long), cross(out, nose),
        0.115 * size, clock + k * 9, i % 2 == 0 ? fire : hide)
    }
    s.overlay = 0
  }

  // MARK: Double-Edge

  private mutating func twinEdge(
    _ c: Fury, _ root: V, _ target: V, _ view: V, _ right: V, _ vertical: V, _ axis: V
  ) {
    let up = V(0, 1, 0), near = V(0.6, 0, 0.8)
    let t = c.strike, clock = c.time
    let gold = C(1, 0.48, 0.055, 1)
    let mark = V(target.x, 0.03, target.z)
    let hold = target - axis * 0.36
    let chest = root + up * 0.52 + axis * 0.34
    if t >= 0 {
      illuminate(Impact(source: C(hold, t + 1), impulse: C(normalize(axis + up * 0.12), 1.6),
        tint: gold))
    } else {
      illuminate(Impact(tint: gold))
    }
    let ring = smooth(t, 0, 26)
    bend(axis, C(chest - up * 0.3, 0.75 * c.charge),
      C(mark + axis * (1.5 * ring), t >= 0 ? sin(.pi * min(1, 0.12 + ring)) : 0),
      C(mark - axis * (1.35 * ring), t >= 0 ? 0.8 * sin(.pi * min(1, 0.12 + ring)) : 0))

    var shape = MoveSculpt(view)
    // Each scrape of the foot kicks loose turf out behind.
    let dirt = MoveSculpt.Skin(V(0.045, 0.022, 0.008), V(0.24, 0.13, 0.045), V(0.12, 0.15, 0.03))
    let sod = MoveSculpt.Skin(V(0.020, 0.036, 0.005), V(0.115, 0.20, 0.022), V(0.10, 0.13, 0.02))
    func clod(_ p: V, _ r: Float, _ spin: Float, _ k: Float) {
      guard r > 0.004 else { return }
      let a = axis * cos(spin) + up * sin(spin), b = up * cos(spin) - axis * sin(spin)
      shape.loft([p - a * r, p + b * (0.18 * r), p + a * r], near, 5, k.truncatingRemainder(dividingBy: 5) == 0 ? sod : dirt, hard: true) {
        let w = r * (0.35 + 0.65 * sin(.pi * (0.12 + 0.76 * $0)))
        return V2(w, w * 0.8)
      }
    }
    for (n, s) in Fury.scrapes.enumerated() where c.age > s - 4 && c.age < s + 34 {
      for i in 0..<14 {
        let k = Float(i) + Float(n) * 14
        let u = (c.age - s + 3 - k.truncatingRemainder(dividingBy: 3)) / (20 + 5 * abs(sin(k)))
        guard u > 0, u < 1 else { continue }
        let way = near * (0.55 * sin(k * 2.4)) - axis * (0.7 + 0.5 * abs(cos(k * 1.7)))
        let p = V(root.x, 0.03, root.z) - axis * 0.22 + near * 0.18 + way * (1.25 * u) + up * (4 * u * (1 - u) * (0.34 + 0.34 * abs(sin(k * 3.1))))
        clod(p, 0.062 * (1 - u * u), u * 9 + k, k)
      }
    }
    // The impact tears out a trench and throws it both ways along the lane.
    if t > 0, t < 31 {
      for i in 0..<36 {
        let k = Float(i)
        let u = (t - 0.10 * k) / (18 + 8 * abs(sin(k * 1.9)))
        guard u > 0, u < 1 else { continue }
        let way: Float = i.isMultiple(of: 3) ? -1 : 1
        let run = axis * (way * (0.45 + 1.0 * abs(cos(k * 2.2)))) + near * (0.95 * sin(k * 2.4))
        let p = mark - axis * 0.25 + run * (u * (2 - u) * 0.95) + up * (4 * u * (1 - u) * (0.34 + 0.72 * abs(sin(k * 1.3))))
        clod(p, (0.034 + 0.032 * abs(sin(k * 7))) * (1 - smooth(u, 0.7, 1)), u * 11 + k, k)
      }
    }
    // Two solid crescents leave the point of contact. Gold carries on
    // through the target, red turns around and follows the attacker home.
    if t >= 0, t < 25 {
      let hot = MoveSculpt.Skin(V(0.78, 0.22, 0.012), V(1, 0.74, 0.21), V(1, 0.9, 0.4), 0.7)
      let raw = MoveSculpt.Skin(V(0.34, 0.004, 0.012), V(0.95, 0.055, 0.030), V(1, 0.35, 0.12), 0.5)
      crescent(&shape, hold + near * 0.24 + axis * (0.30 + 0.80 * powf(t / 25, 0.7)), axis, up, near, hot,
        0.60 + 0.62 * smooth(t, 0, 13), smooth(t, -1, 2) * (1 - smooth(t, 14, 25)), 0.18)
      if t > 2 {
        let v = t - 2
        crescent(&shape, hold - axis * (0.08 + 1.42 * powf(v / 23, 0.72)), -axis, up, near, raw,
          0.48 + 0.42 * smooth(v, 0, 13), smooth(v, 0, 3) * (1 - smooth(v, 13, 23)), -0.22)
      }
    }
    // A hard-edged star holds for the crush, then shatters down its points.
    let star = smooth(t, -1, 1) * (1 - smooth(t, 5, 13))
    if star > 0 {
      let white = MoveSculpt.Skin(V(1, 0.66, 0.22), V(1, 0.97, 0.80), V(1, 0.7, 0.2))
      let amber = MoveSculpt.Skin(V(0.92, 0.20, 0.010), V(1, 0.46, 0.05), V(1, 0.6, 0.1))
      let center = hold + view * 0.30
      for i in 0..<12 {
        let a = Float(i) * .pi / 6 + 0.17
        let out = right * cos(a) + vertical * sin(a)
        let long = (i.isMultiple(of: 2) ? 1.12 : 0.60) * (0.72 + 0.36 * smooth(t, 0, 7)) * (0.9 + 0.2 * abs(sin(Float(i) * 2.3)))
        let begin = 0.05 + 0.5 * smooth(t, 5, 13) * long
        shape.loft([center + out * begin, center + out * (begin + (long - begin) * 0.25), center + out * long],
          cross(out, view), 4, i.isMultiple(of: 2) ? white : amber, hard: true) { f in
          let w = f == 0 ? Float(0.03) : f < 0.9 ? 0.115 : 0.001
          return V2(w, w * 0.5) * star
        }
      }
    }
    shape.paint(&self)

    // Compressed air stacks up in front of the lowered shoulder.
    let push = c.charge
    if push > 0.01 {
      let speed = 0.45 + 0.55 * c.rush
      for n in 0..<4 {
        let g = Float(n)
        let breathe = 0.035 * sin(clock * 0.21 + g * 1.6)
        let nose = chest + axis * (0.30 + 0.15 * g + breathe) + up * 0.05
        let radius = (0.36 + 0.13 * g) * (0.55 + 0.45 * push)
        for m in 0..<3 {
          let turn = Float(m) * 1.047 + 0.33 * g + clock * 0.024
          let out = up * cos(turn) + near * sin(turn)
          let line = (0...20).map { j -> V in
            let f = Float(j) / 10 - 1
            return nose + out * (radius * f) - axis * (radius * f * f * (0.95 + 0.4 * speed))
          }
          let wide = line.indices.map { j -> V in
            let f = Float(j) / 10 - 1
            return normalize(axis + out * f) * (0.070 * push * (1 - 0.75 * f * f))
          }
          strip(line, wide, C(1, 0.44 - 0.06 * g, 0.045, (0.82 - 0.15 * g) * push), 1)
        }
      }
      for i in 0..<16 {
        let k = Float(i), a = k * 2.4
        let u = (clock * 0.062 + abs(sin(k * 12.9898) * 43.758)).truncatingRemainder(dividingBy: 1)
        let out = (up * abs(cos(a)) + near * sin(a)) * (0.42 + 0.22 * abs(sin(k * 3)))
        let p = root + out + up * 0.12 + axis * (0.75 - 1.75 * u)
        let w = normalize(cross(axis, view)) * 0.026
        let long = 0.24 + 0.75 * c.rush
        strip([p - axis * long, p], [w, w], C(1, 0.62, 0.17, push * sin(.pi * u)), 2)
      }
    }
    if t >= 0, t < 34 { burst(hold, axis, view, t, 1.62) }
    // Dust boils out of the trench and hangs while both of them get up.
    for i in 0..<20 {
      let k = Float(i)
      let u = (t - 1 - 0.3 * k) / (21 + 4 * sin(k))
      guard u > 0, u < 1 else { continue }
      let way: Float = i.isMultiple(of: 2) ? 1 : -1
      let p = mark + axis * (way * (0.2 + 0.95 * u * (2 - u) * abs(cos(k * 1.3)))) + near * (0.62 * sin(k * 2.4) * (0.3 + u)) + up * (0.13 + 0.42 * u)
      sculptPuff(p, right, vertical, 0.14 + 0.24 * u, V(0.36, 0.27, 0.15), 0.60 * powf(1 - u, 0.8) * smooth(u, 0, 0.12), k + u)
    }
    for s in Fury.scrapes where c.age > s && c.age < s + 30 {
      for i in 0..<7 {
        let k = Float(i), u = (c.age - s - k) / 24
        guard u > 0, u < 1 else { continue }
        let p = V(root.x, 0.1, root.z) - axis * (0.24 + 0.72 * u + 0.05 * k) + near * (0.16 + 0.24 * sin(k * 2.4 + s)) + up * (0.24 * u)
        sculptPuff(p, right, vertical, 0.11 + 0.20 * u, V(0.36, 0.27, 0.15), 0.75 * (1 - u) * smooth(u, 0, 0.15), k + u)
      }
    }
  }

  // An upright bow of compressed force with a sharpened leading edge.
  private func crescent(
    _ s: inout MoveSculpt, _ p: V, _ ahead: V, _ up: V, _ near: V, _ skin: MoveSculpt.Skin,
    _ radius: Float, _ power: Float, _ lean: Float
  ) {
    guard power > 0.01 else { return }
    let tall = normalize(up * 0.93 + near * lean * 1.9)
    let line = (0...20).map { j -> V in
      let a = (Float(j) / 20 - 0.5) * 2.5
      return p + (tall * sin(a) + ahead * (cos(a) - 0.72)) * radius
    }
    s.loft(line, normalize(cross(tall, ahead)), 4, skin, hard: true) { f in
      let w = powf(sin(.pi * min(0.985, max(0.015, f))), 0.9) * power
      return V2(0.050 * w, 0.150 * radius * w)
    }
  }
}
