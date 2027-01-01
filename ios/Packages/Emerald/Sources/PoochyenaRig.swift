import simd

// Regular #261, Emerald actor 286, on the 53 joint bind from skin261. All
// choreography is in attack-lane coordinates (+X camera side, +Z opponent)
// and mirrored for the player's side. Mirror the performance, never the bind.
// Poochyena is a pup that bites first and thinks later: nose in the dirt,
// snaps at flies, worries whatever it catches like an old slipper, bristles
// to look twice its size, and wags through all of it.
enum PoochyenaRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func phase(_ t: Float, _ start: Float, _ end: Float) -> Float {
    min(1, max(0, (t - start) / (end - start)))
  }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Raw values are the cells of the eye sheet, as skin261 laid them out.
  private enum Look: Int { case content = 0, glare, wince, shut = 4, sly, narrow, delight }

  private struct Stance {
    // Body travel from the mark, and the prints it leaves behind. Near
    // front, far front, near rear, far rear. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    // Which way the body points, and which way each print was set down.
    var heading: Float = 0
    var footing: [Float] = [0, 0, 0, 0]
    var shift = V(0, -0.016, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V.zero
    var ribs = V(0.01, -0.03, 0)
    var throat = V(-0.03, 0.03, 0)
    var face = V(0.03, 0.07, 0)
    // Zero is a sealed mouth, 0.42 the grin of the export.
    var gape: Float = 0.15
    var nose: Float = 0
    var snarl: Float = 0
    var pin: Float = 0
    var listen: Float = 0
    var flare: Float = 0
    var tail = V(0.30, 0.05, 0)
    var curl: Float = 0.07
    var limp: Float = 0
    var look: Look?

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 571)
      let clock = Float(tick)
      let calm = 0.4 + 0.6 * quiet
      // A short draw through the ribs, a longer release. Keep the
      // underlying action breath as the idle weight fades out.
      let cycle = Float(tick % 104)
      let draw = 2 * pulse(cycle, 0, 36, 40, 104) - 1
      let breath = sin(clock * 0.083) * (1 - quiet) + draw * quiet
      // Pants in short bouts, and holds its breath to smell or listen.
      let pant = pulse(t, 516, 528, 546, 566) * quiet
      let puff = sin(clock * 0.52)
      shift.y += 0.004 * breath * calm + 0.0015 * puff * pant
      ribs.x -= (0.018 + 0.012 * quiet) * breath * calm
      throat.x += 0.018 * breath * calm - 0.05 * pant
      gape += 0.03 * breath * calm + (0.14 + 0.05 * puff) * pant
      flare = 0.05 * breath * calm
      var wag = 0.22 * pant

      // Follows a scent across the turf: down, three sips, a paw step to
      // the left of it, two more, and up again with the nose still going.
      let trail = pulse(t, 40, 66, 140, 166) * quiet
      let cast = (pulse(t, 78, 92, 98, 112) - pulse(t, 108, 122, 128, 142)) * quiet
      var sip: Float = 0
      for at in [Float(68), 77, 86, 116, 126, 152, 170] { sip += arc(phase(t, at, at + 7)) }
      sip *= quiet
      shift += V(0.012 * cast, -0.042, 0.022) * trail
      ribs += V(0.17, 0.05, 0) * trail
      hips.x += 0.06 * trail
      throat += V(0.60, 0.10, 0) * trail + V(0, 0.16, 0) * cast
      face += V(0.62 - 0.05 * sip, 0.10, 0) * trail + V(0, 0.30, -0.12) * cast
      face.x -= 0.04 * sip * (1 - trail)
      gape -= 0.12 * max(trail, min(1, sip))
      nose = sip
      pin += 0.18 * trail
      tail.x += 0.16 * trail
      wag += 0.20 * trail
      let step = phase(t, 96, 110), back = phase(t, 156, 170)
      // Take the chest off the stepping shoulder before lifting the paw.
      let lean = (pulse(t, 89, 96, 102, 111) + pulse(t, 149, 156, 162, 171)) * quiet
      shift.x -= 0.023 * lean
      ribs.z += 0.045 * lean
      paw[0] += V(0.01, 0, 0.085) * (smooth(step, 0, 1) - smooth(back, 0, 1)) * quiet
      paw[0].y = 0.045 * (arc(step) * arc(step) + arc(back) * arc(back)) * quiet
      paw[3] += V(0, 0, 0.05) * (smooth(phase(t, 106, 119), 0, 1) - smooth(phase(t, 164, 177), 0, 1)) * quiet
      paw[3].y = 0.04 * (arc(phase(t, 106, 119)) + arc(phase(t, 164, 177))) * quiet

      // A fly. One ear has it, then both eyes, then the teeth nearly do.
      let hear = (pulse(t, 194, 197, 199, 207) + 0.8 * pulse(t, 209, 212, 213, 221)) * quiet
      let track = pulse(t, 204, 222, 258, 268) * quiet
      let buzz = t * 0.105
      listen = hear - 0.6 * quiet * pulse(t, 332, 336, 337, 347)
      face += V(-0.24 + 0.10 * sin(buzz * 1.7), 0.30 * sin(buzz), 0.07 * sin(buzz)) * track
      throat += V(-0.10, 0.10 * sin(buzz), 0) * track
      gape -= 0.10 * track
      pin -= 0.14 * track
      // Rock back, spring off the forepaws, clop, and land on nothing.
      let cock = pulse(t, 250, 259, 261, 266) * quiet
      let hop = arc(phase(t, 262, 276)) * quiet
      let clop = pulse(t, 260, 264, 267, 270) * quiet
      shift += V(0, -0.045, -0.035) * cock + V(0, 0.035, 0.05) * hop
      ribs.x += 0.05 * cock - 0.24 * hop
      throat.x -= 0.06 * cock + 0.12 * hop
      face.x -= 0.16 * hop
      gape += 0.52 * clop
      for i in 0..<2 {
        let flight = arc(phase(t, i == 0 ? 262 : 263, i == 0 ? 275 : 277))
        paw[i].y += (i == 0 ? 0.085 : 0.070) * flight * quiet
        paw[i].z += 0.03 * flight * quiet
      }
      // Catch on the near pad. The shoulder yields before the muzzle
      // finishes dropping, then the pup slowly rocks back over its feet.
      let catchWeight = pulse(t, 275, 280, 281, 297) * quiet
      shift += V(0, -0.032, 0.018) * catchWeight
      ribs.x += 0.058 * catchWeight
      ribs.z -= 0.055 * pulse(t, 274, 277, 278, 285) * quiet
      face.x += 0.065 * pulse(t, 278, 283, 284, 298) * quiet
      if clop > 0.15 { look = .glare }
      // Head right over to one side. Where did it go?
      let puzzle = pulse(t, 288, 299, 326, 340) * quiet
      let other = pulse(t, 308, 315, 328, 340) * quiet
      face += V(0.02, 0.10, 0.36) * puzzle - V(0, 0.18, 0.64) * other
      pin -= 0.10 * puzzle

      // Walk the forepaws out before sinking into the bow. Leave
      // both prints fixed through the hold, then gather in reverse.
      let bow = pulse(t, 401, 420, 470, 490) * quiet
      self.bow(0.83 * bow, reach: false)
      for i in 0..<2 {
        let delay = Float(i) * 11
        let out = phase(t, 388 + delay, 399 + delay)
        let home = phase(t, 492 - delay, 503 - delay)
        let lift = arc(out) + arc(home)
        paw[i].z += (i == 0 ? 0.12 : 0.10) * (smooth(out, 0, 1) - smooth(home, 0, 1)) * quiet
        paw[i].y += 0.032 * lift * lift * quiet
        shift.x += (i == 0 ? -0.016 : 0.016) * lift * quiet
      }
      wag += 0.55 * pulse(t, 410, 425, 446, 466) * quiet
      bark(0.65 * pulse(t, 430, 434, 436, 445) * quiet)
      if bow > 0.6 { look = .delight }

      tail.y += wag * 0.44 * sin(clock * 0.37)
      hips.y += wag * 0.045 * sin(clock * 0.37 + 0.8)
      if quiet < 0.5 { look = nil }
    }

    mutating func bow(_ w: Float, reach: Bool = true) {
      shift += V(0, -0.060, -0.055) * w
      hips.x += 0.22 * w
      ribs.x += 0.33 * w
      throat.x -= 0.20 * w
      face.x -= 0.17 * w
      if reach {
        paw[0].z += 0.12 * w
        paw[1].z += 0.10 * w
      }
      tail.x += 0.42 * w
      gape += 0.16 * w
    }

    // The whole front half jumps when a pup this size barks.
    mutating func bark(_ w: Float) {
      shift += V(0, 0.012, 0.022) * w
      ribs.x -= 0.07 * w
      throat.x -= 0.12 * w
      face.x -= 0.12 * w
      gape += 0.40 * w
      pin += 0.35 * w
      flare += 0.35 * w
    }

    mutating func coil(_ w: Float) {
      shift += V(0, -0.075, -0.075) * w
      hips.x -= 0.09 * w
      ribs.x += 0.13 * w
      throat.x += 0.10 * w
      face.x -= 0.14 * w
      flare += 0.6 * w
      pin += 0.5 * w
    }

    mutating func sit(_ w: Float) {
      shift += V(0, -0.132, -0.055) * w
      hips.x -= 0.52 * w
      ribs.x -= 0.48 * w
      paw[2].z += 0.095 * w
      paw[3].z += 0.070 * w
      tail.x += 0.42 * w
      curl += 0.10 * w
    }

    // Each foot has its own departure and landing. A long wait at the far
    // end of a bound leaves four stationary prints, and a new bound can
    // start from any intermediate sample of the previous one.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = (fore ? 0.030 : 0.150) + lead * (fore ? -0.028 : 0.022)
        let a = phase(u, delay, delay + 0.82)
        let swing = arc(a)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + (fore ? 0.095 : 0.060) * abs(stride)) * swing
        paw[i].z += ((fore ? 0.125 : -0.100) * stride + 0.032 * lead) * swing
      }
      // Rock over the bound. Chest up off the hocks, then rump over paws.
      let rock = sin(2 * .pi * u) * min(1, abs(stride)) * (stride < 0 ? -1 : 1)
      hips.x -= 0.20 * rock
      ribs.x -= 0.17 * rock
      tail.x -= 0.26 * rock
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let bite = b.move == .bite || b.move == .astonish
      let rush = b.move == .quickAttack || b.move == .pursuit
      let ram = b.move == .headbutt || b.move == .facade
      let set = 1 - smooth(b.age, 211, 262)
      let delay: Float = ram ? (b.move == .facade ? 7 : 6) : b.move == .pursuit ? 7 : 4
      let drive = phase(h, 0, delay)
      let before = wait * (1 - smooth(h, 0, delay)) * set
      let release: Float = bite ? 12 : delay + 4
      let home: Float = 29
      let spring = phase(h, release, home)
      let recoil = arc(spring)

      if bite {
        // Wriggle the rump, scramble into range, then hang there with the
        // lips peeled until the damage lets go of the leash.
        let load = pulse(t, 4, 26, 44, 60) * before
        let wiggle = sin((t - 14) * 0.52) * pulse(t, 14, 22, 36, 46) * before
        let boundTime = phase(t, 46, 88)
        let ready = smooth(t, 50, 88) * before
        let growl = sin(t * 0.9) * ready
        coil(load)
        hips += V(0, 0.13, 0.10) * wiggle
        shift.x += 0.022 * wiggle
        tail.y += 0.20 * wiggle
        bound(to: V(0.02, 0, 0.60), boundTime, height: 0.16, stride: 0.95)
        shift += V(0, -0.060, -0.045) * ready
        ribs.x += 0.10 * ready
        throat.x += 0.12 * ready
        face += V(-0.15 + 0.010 * growl, 0.02 * growl, 0.10) * ready
        gape += 0.17 * ready
        flare += (0.95 + 0.06 * growl) * ready
        tail.x += 0.62 * ready

        bound(to: V(0, 0, 1.36), drive, height: 0.075, stride: 0.75)
        let grip = pulse(h, 1, 4, release - 1, release + 2)
        let open = pulse(h, 0, 1.5, 2, 4)
        // Shake the slipper. Head leads, chest follows, rump braces.
        let shake = pulse(h, 4, 5.5, 10.5, 13)
        let swing = sin((h - 4) * 1.18) * shake
        let trailing = sin((h - 5.6) * 1.18) * shake
        gape = (gape + 0.62 * open) * (1 - grip) + 0.10 * grip
        shift += V(0.03 * trailing, -0.055, -0.03) * grip
        throat += V(0.02 * grip, 0.34 * swing, 0)
        face += V(-0.06 * grip + 0.08 * trailing, 0.62 * swing, -0.46 * swing)
        ribs += V(0.06 * grip, 0.20 * trailing, 0.08 * trailing)
        hips.y -= 0.14 * trailing
        snarl = max(ready, grip)
        nose += 0.5 * ready
        pin += 0.55 * ready + 1.0 * grip
        flare += 0.6 * grip
        tail += V(0.62 * grip, -0.30 * trailing, 0)
        // Falls off backwards with its mouth still open.
        gape += 0.42 * pulse(h, release, release + 3, release + 6, release + 13)
        if ready > 0.4 { look = .glare }
        if grip > 0.4 { look = .narrow }
      } else {
        // All feet and no plan. The opponent's Tackle clock scrambles in two
        // bounds, the player's goes up in one, and Headbutt lowers the brow.
        let gallop = b.move == .tackle && b.side < 0
        let start: Float = ram ? 26 : rush ? 84 : gallop ? 87 : 102
        let end: Float = ram ? 68 : rush ? 131 : gallop ? 193 : 176
        let run = phase(t, start, end)
        let hold = smooth(t, start, end) * before
        // Scuffs the turf with the near paw, twice, before it goes.
        let ready = pulse(t, 5, start * 0.5, start, start + 18) * before
        let first = pulse(t, start * 0.30, start * 0.42, start * 0.44, start * 0.56) * before
        let second = pulse(t, start * 0.58, start * 0.70, start * 0.72, start * 0.84) * before
        coil(ready)
        paw[0] += V(0, 0.045, 0.06) * (first + second)
        paw[0].z -= 0.05 * ready
        shift.x -= 0.022 * (first + second)
        gape += 0.05 * ready
        tail.x += 0.34 * ready
        if gallop {
          bound(to: V(0.20, 0, 0.46), phase(t, 87, 138), height: 0.125, stride: 1.1)
          bound(to: V(-0.04, 0, 0.94), phase(t, 139, 193), height: 0.14, stride: 1.15)
          ribs.y += 0.24 * sin(2 * .pi * run) * before
          face.y -= 0.16 * sin(2 * .pi * run) * before
        } else {
          let distance: Float = ram ? 0.30 : rush ? 1.06 : 0.96
          bound(
            to: V(b.move == .pursuit ? -0.34 : 0, 0, distance), run,
            height: ram ? 0.075 : rush ? 0.10 : 0.30, stride: 1.05)
        }
        // The opponent's Tackle holds its contact back five frames.
        let shove = gallop && !b.missed ? phase(b.contact ?? 0, 0, 5) : drive
        bound(to: V(0.03, 0, ram ? 1.34 : 1.42), shove, height: 0.065, stride: 0.6)
        let smash = shove * (1 - smooth(h, delay + 1, delay + 8))
        // Between bound and blow, tremble low over the forepaws.
        let itch = sin(t * 0.8) * hold
        shift += V(0, -0.045, -0.02) * hold + V(0, -0.02, 0.05) * smash
        flare += 0.55 * hold
        tail.x += 0.36 * hold + 0.22 * smash
        tail.y += 0.05 * itch
        pin += 0.6 * hold + 0.9 * smash
        snarl = max(0.7 * hold, smash)
        gape += 0.13 * hold - 0.14 * smash
        if ram {
          throat.x += 0.20 * hold + 0.30 * smash
          face.x += 0.30 * hold + 0.44 * smash
        } else {
          // Lead with the near shoulder and cheek, chin tucked away.
          hips.y += 0.14 * smash
          ribs += V(0.08, -0.26, -0.14) * smash
          throat += V(0.10, -0.12, 0) * smash
          face += V(0.16, -0.30, 0.22) * smash
        }
        if hold > 0.3 { look = .glare }
        if smash > 0.4 { look = .wince }
      }

      // Bounces off, lands on its rump more than its feet, shakes it out.
      bound(to: .zero, spring, height: 0.20, stride: -0.8)
      let land = pulse(h, home - 5, home, home + 1, 37)
      ribs.x -= 0.10 * recoil
      throat.x -= 0.14 * recoil
      face.x += 0.10 * recoil + 0.10 * land
      tail += V(0.20, 0.30, 0) * recoil
      coil(0.75 * land)
      // Return even when there is no damage event. Never close the jaws on
      // the announcement clock or leave the paws at the opponent's mark.
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.11, stride: -0.65)
        let shakeOff = sin((abort - 0.35) * 21) * pulse(abort, 0.3, 0.42, 0.7, 0.95)
        face += V(0.08, 0.22 * shakeOff, 0.34 * shakeOff)
        pin += 0.4 * arc(abort)
        if abort > 0.15 { look = b.missed && abort < 0.8 ? .wince : nil }
      }
    }

    // A first try at a wolf's howl. Sits, throws its head back so hard the
    // forepaws leave the ground, and the note cracks twice on the way up.
    mutating func howl(_ a: Float, _ w: Float) {
      let down = pulse(a, 8, 38, 186, 222) * w
      let breath = pulse(a, 36, 52, 54, 68) * w
      let call = pulse(a, 54, 78, 160, 188) * w
      let crack = (pulse(a, 88, 92, 94, 100) + pulse(a, 104, 107, 109, 115)) * w
      let crest = pulse(a, 112, 130, 146, 168) * w
      let tremble = sin(a * 0.66) * call
      sit(down)
      throat.x -= 0.20 * down
      throat.x += 0.22 * breath - 0.50 * call - 0.09 * crest + 0.10 * crack
      face.x += 0.06 * down + 0.20 * breath - 0.70 * call - 0.12 * crest + 0.17 * crack
      face.z += 0.05 * crack
      ribs.x -= 0.07 * crest
      shift.y += 0.014 * crest
      // Muzzle in a small round O, not a snarl.
      gape += 0.05 * breath + 0.23 * call + 0.13 * crest - 0.20 * crack + 0.012 * tremble
      pin += 0.95 * call
      flare += 0.5 * call + 0.3 * crest
      paw[0].y += 0.060 * crest + 0.045 * arc(phase(a, 12, 28)) * w
      paw[1].y += 0.045 * crest
      paw[2].y += 0.035 * (arc(phase(a, 10, 30)) + arc(phase(a, 190, 212))) * w
      paw[3].y += 0.035 * (arc(phase(a, 16, 36)) + arc(phase(a, 196, 218))) * w
      tail.y += 0.16 * down + 0.05 * tremble
      if call > 0.45 { look = crack > 0.4 ? .wince : .shut }
      // Looks round, very pleased, to see who heard.
      let proud = pulse(a, 176, 190, 208, 226) * w
      face += V(-0.05, 0.42, 0.10) * proud
      if proud > 0.4 { look = .delight }
      tail.y += 0.34 * sin(a * 0.4) * proud
    }

    // Turn its back and kick the dirt, like any dog. A hop round on the
    // spot, three strokes with alternate hind feet, a look over the
    // shoulder to see where it went, and a hop back.
    mutating func kick(_ a: Float, _ w: Float) {
      let away = phase(a, 8, 28), home = phase(a, 122, 146)
      heading = .pi * (smooth(away, 0.08, 0.92) - smooth(home, 0.08, 0.92)) * w
      let lift = arc(away) + arc(home)
      track.y += 0.105 * lift * w
      for i in 0..<4 {
        let late: Float = i < 2 ? 0 : 0.14
        let u = phase(away, late, late + 0.86), v = phase(home, late, late + 0.86)
        footing[i] = .pi * (smooth(u, 0.08, 0.92) - smooth(v, 0.08, 0.92)) * w
        paw[i].y += 0.17 * (arc(u) + arc(v)) * w
      }
      let lean = pulse(a, 26, 40, 104, 124) * w
      shift += V(0, -0.030, 0) * lean
      // Weight on the forepaws. Behind is towards the opponent now.
      shift.z += 0.050 * lean
      hips.x += 0.13 * lean
      ribs.x += 0.19 * lean
      throat.x += 0.14 * lean
      pin += 0.6 * lean
      tail.x += 0.62 * lean
      flare += 0.3 * lean
      for (k, start) in [Float(36), 54, 72, 88].enumerated() {
        let i = k.isMultiple(of: 2) ? 2 : 3
        // Reach under the belly, dig in, and fling it out behind.
        let u = phase(a, start, start + 24)
        let reach = pulse(u, 0, 0.24, 0.30, 0.46), fling = pulse(u, 0.32, 0.56, 0.62, 1)
        paw[i].z += (-0.10 * reach + 0.20 * fling) * w
        paw[i].y += (0.035 * reach + 0.120 * fling) * w
        let side: Float = i == 2 ? 1 : -1
        shift += V(side * 0.022, 0.012, 0) * (fling * w)
        hips += V(0.05, side * 0.05, side * 0.07) * (fling * w)
        tail.y += side * 0.16 * fling * w
      }
      let peek = pulse(a, 66, 82, 106, 122) * w
      throat += V(-0.05, -0.42, 0) * peek
      face += V(-0.10, -0.86, -0.12) * peek
      gape += 0.10 * lean + 0.10 * peek
      if lean > 0.3 { look = peek > 0.5 ? .sly : .narrow }
    }

    // Growl, Roar, Leer and everything thrown from the mouth. The hackles
    // and brush go up first, because the bark is smaller than it hopes.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let hush = b.move == .leer || b.move == .taunt || b.move == .protect
      let roar = b.move == .roar || b.move == .screech || b.move == .hyperBeam
      let voice = min(1, max(0, b.force)) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 4, 9, 27)
      let load = pulse(a, 6, 34, 46, 74) * w
      let out = max(voice * (1 - 0.6 * load), shot)
      let bristle = max(load, out)
      coil(0.85 * load)
      let rasp = sin(a * (roar ? 0.86 : 0.62)) * out
      shift += V(0, -0.045, 0.045) * out
      hips.x += 0.10 * out
      ribs.x += 0.09 * out
      throat.x += (hush ? 0.22 : roar ? -0.10 : 0.10) * out
      face += V(hush ? 0.10 : roar ? -0.20 : -0.08, 0.02 * rasp, 0.02 * rasp) * out
      face.z += (hush ? 0.17 : 0) * out
      gape += (hush ? 0.02 : roar ? 0.50 : 0.32) * out + 0.022 * rasp
      snarl = max(snarl, bristle)
      nose += 0.6 * out
      pin += (roar ? 1.0 : 0.65) * out
      flare += 1.05 * bristle + 0.10 * rasp
      tail += V(0.72 * bristle, 0.04 * rasp, 0)
      curl += 0.05 * bristle
      if bristle > 0.4 { look = hush ? .sly : .glare }
      // Forepaws stamp down as the bark leaves, both at once.
      let stamp = arc(phase(a, 60, 74)) * w * (hush ? 0 : 1)
      paw[0].y += 0.060 * stamp
      paw[1].y += 0.050 * stamp
      ribs.x -= 0.12 * stamp
    }

    // Weather, Attract and the kinder moves: a sit, a tilt of the head
    // and a tail that sweeps the grass.
    mutating func charm(_ a: Float, _ end: Float, _ w: Float, sky: Bool) {
      let down = pulse(a, 10, 36, end - 50, end - 14) * w
      let ask = pulse(a, 38, 56, 92, 108) * w
      let other = pulse(a, 100, 116, end - 64, end - 44) * w
      sit(down)
      throat.x -= (sky ? 0.42 : 0.16) * down
      face.x -= (sky ? 0.40 : 0.02) * down
      face.z += 0.36 * ask - 0.36 * other
      face.y += 0.10 * ask - 0.10 * other
      paw[2].y += 0.035 * (arc(phase(a, 12, 32)) + arc(phase(a, end - 46, end - 24))) * w
      paw[3].y += 0.035 * (arc(phase(a, 16, 36)) + arc(phase(a, end - 42, end - 20))) * w
      tail.y += 0.40 * sin(a * 0.34) * down
      gape += 0.16 * down
      let yap = (pulse(a, 74, 78, 80, 87) + pulse(a, 94, 98, 100, 107)) * w
      bark(0.8 * yap)
      if down > 0.5 { look = sky ? .content : .delight }
    }

    // The long stretch that comes with a yawn. Front half, then back half.
    mutating func yawn(_ a: Float, _ w: Float) {
      let front = pulse(a, 14, 50, 104, 134) * w
      let wide = pulse(a, 44, 74, 104, 126) * w
      let behind = pulse(a, 118, 142, 160, 186) * w
      bow(front)
      throat.x -= 0.16 * wide
      face.x -= 0.26 * wide
      gape += 0.44 * wide
      pin += 0.9 * wide
      nose += 0.5 * wide
      shift += V(0, -0.012, 0.075) * behind
      hips.x += 0.10 * behind
      paw[2].z -= 0.10 * smooth(phase(a, 122, 138), 0, 1) * (1 - smooth(phase(a, 176, 192), 0, 1)) * w
      paw[2].y += 0.035 * (arc(phase(a, 122, 138)) + arc(phase(a, 176, 192))) * w
      tail.x += 0.3 * behind
      if wide > 0.3 { look = .shut }
    }

    // Three quick strokes a side at the lip of the hole, dirt and all.
    // Leave the plunge and the breach to the move, which clips the body.
    mutating func dig(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let work = pulse(a, 0, 6, 30, 40) * w
      shift += V(0, -0.045, 0) * work
      ribs.x += 0.20 * work
      throat.x += 0.34 * work
      face.x += 0.16 * work
      tail.x += 0.45 * work
      tail.y += 0.24 * sin(a * 0.8) * work
      pin += 0.6 * w
      for i in 0..<2 {
        let u = a * 0.62 + (i == 0 ? 0 : .pi)
        paw[i].z += (0.02 + 0.095 * sin(u)) * work
        paw[i].y += 0.060 * max(0, cos(u)) * work
      }
      let dive = smooth(a, 28, 44) * w * (1 - smooth(b.impact, 8, 24))
      paw[0].z += 0.10 * dive
      paw[1].z += 0.10 * dive
      gape += 0.42 * pulse(b.impact, 0, 3, 9, 20)
      look = work > 0.4 || b.impact >= 0 ? .glare : .narrow
    }

    // Folds up on its belly with the hind feet kicked out, chin between
    // the forepaws, and chases something in its sleep.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let a = b.age
      let lie = pulse(a, 14, 58, end - 58, end - 12) * w
      let snore = sin(a * 0.085) * lie
      let dream = pulse(a, 104, 110, 124, 132) * w
      let twitch = sin(a * 0.95) * dream
      shift += V(0, -0.166 + 0.004 * snore, 0) * lie
      ribs.x += (0.03 - 0.02 * snore) * lie
      throat += V(1.90, 0.12, 0) * lie
      face += V(-0.60 - 0.02 * snore, 0.20 + 0.03 * twitch, 0.10) * lie
      gape += (0.02 + 0.02 * snore - gape) * lie + 0.05 * dream
      nose += abs(twitch)
      pin += 0.5 * lie + 0.25 * twitch
      paw[0].z += 0.215 * lie + 0.015 * twitch
      paw[1].z += 0.200 * lie
      paw[2].z += 0.090 * lie
      paw[3].z += 0.080 * lie - 0.012 * twitch
      for i in 0..<4 {
        let late = Float(i) * 5
        paw[i].y += 0.03 * (arc(phase(a, 16 + late, 38 + late)) + arc(phase(a, end - 50 + late, end - 30 + late))) * w
      }
      tail += V(-0.24, 0.50 + 0.05 * twitch, 0) * lie
      if lie > 0.35 { look = .shut }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Springs aside, watches the attacker go by and thinks it is a game.
        let slip = pulse(b.age, 49, 85, 96, 138)
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        track.y = 0.10 * (arc(hop) + arc(back))
        for i in 0..<4 {
          let late = Float(i) * 0.05
          let u = phase(hop, late, late + 0.8), v = phase(back, late, late + 0.8)
          // The full dodge is 0.52 tiles across the lane.
          let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.14 * (arc(u) + arc(v))
        }
        bow(0.55 * pulse(b.age, 78, 88, 96, 106))
        ribs.y += 0.12 * slip
        face.y -= 0.40 * slip
        tail.y += 0.42 * sin(b.age * 0.42) * slip
        if slip > 0.7 { look = .delight }
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow: delay = 6
      case .bite, .thunderShock, .peck: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 32, 101) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 13) * ease
      let toss = pulse(t, 2, 8, 9, 19) * ease
      let stagger = pulse(t, 9, 15, 17, 26) * ease
      // Brave until it is actually hit. Then the brush goes under.
      coil(0.55 * brace)
      snarl = brace
      gape += 0.10 * brace
      tail.x += 0.40 * brace
      shift.y -= 0.035 * press + 0.060 * stagger
      shift.z -= 0.045 * blow + 0.03 * press
      hips += V(0.10, 0.20, -0.10) * blow
      ribs += V(-0.20, -0.24, 0.18) * blow + V(0.14, 0.10, -0.12) * stagger
      ribs.x += 0.08 * press
      throat += V(-0.36, 0.24, 0) * toss + V(0.24, -0.12, 0) * stagger + V(0.14, 0, 0) * press
      face += V(-0.22, 0.42, 0.40) * toss + V(0.18, -0.26, -0.24) * stagger
      face += V(0.10, -0.14, 0.12) * press
      gape += 0.40 * blow + 0.06 * press
      pin += 1.0 * max(blow, toss) + 0.8 * stagger + 0.9 * press
      flare -= 0.4 * toss
      tail += V(-0.22, 0.5, 0) * toss + V(-0.62, -0.15, 0) * stagger + V(-0.62, 0, 0) * press
      if h >= 0 && max(blow, toss) > 0.12 { look = .wince } else if press > 0.35 { look = .wince } else if brace > 0.4 { look = .glare }
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skitter back to those
        // prints, hold them through the stagger, then step home in pairs.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        for i in 0..<4 {
          let fore = i < 2
          let first = i == 0 || i == 3
          let u = phase(out, fore ? 0 : 0.18, fore ? 0.8 : 1)
          let v = phase(home, first ? 0 : 0.34, first ? 0.66 : 1)
          paw[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = ((fore ? 0.14 : 0.08) * arc(u) + 0.055 * arc(v)) * hop
        }
        // A throw really takes all four paws off the ground.
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.045 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // The forelegs go, then it keels over away from the camera with all
    // four paws sticking out. The brush flops last and one ear bounces.
    mutating func faint(_ t: Float) {
      let knees = smooth(t, 6, 14)
      let topple = smooth(t, 11, 24)
      let flop = 0.10 * pulse(t, 23, 26, 27, 32)
      let gone = smooth(t, 8, 20)
      limp = topple
      let roll: Float = 1.42 * topple - flop
      shift += (V(-0.03, -0.075 - 0.185 * topple + 0.10 * arc(topple) + 0.10 * flop, 0.01) - shift) * knees
      hips += (V(0.05 * (1 - topple), 0.06, roll) - hips) * knees
      ribs += (V(0.20 * (1 - topple), 0.02, roll) - ribs) * knees
      throat += (V(0.30 * (1 - topple) + 0.05, 0.02, roll * 0.98) - throat) * knees
      face += (V(0.20 * (1 - topple) - 0.04, 0.02, roll * 0.97 - 1.2 * flop) - face) * knees
      gape += (0.17 + 0.16 * pulse(t, 20, 23, 25, 32) - gape) * gone
      snarl *= 1 - knees
      nose *= 1 - knees
      pin += (0.55 + 1.6 * flop - pin) * knees
      listen = 0
      flare += (0.1 + flop * 3 - flare) * knees
      tail += (V(0.12, 0.10, 0) - tail) * smooth(t, 14, 28)
      if t > 9 { look = .shut }
    }

    // Over a fallen opponent, sit and yap about it. For the trainer, jump
    // clean round after its own tail, land in a bow and wag.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      let wag = sin(t * 0.46) * w
      if jump {
        let u = phase(t, 13, 39)
        let fly = arc(u) * w
        coil(pulse(t, 0, 8, 11, 17) * w)
        heading = 2 * .pi * smooth(u, 0.04, 0.96)
        track.y += 0.30 * fly
        for i in 0..<4 {
          footing[i] = heading
          paw[i].y += (0.30 + (i < 2 ? 0.05 : 0.02)) * fly
          paw[i].z += (i < 2 ? -0.05 : 0.06) * fly
        }
        // Bent round towards the brush, mouth open.
        hips.y -= 0.22 * fly
        ribs.y += 0.24 * fly
        throat.y += 0.34 * fly
        face += V(-0.06, 0.42, 0.10) * fly
        gape += 0.42 * fly
        tail += V(0.40, -0.55, 0) * fly
        coil(0.7 * pulse(t, 35, 40, 41, 49) * w)
        let play = pulse(t, 43, 52, 68, 80) * w
        bow(play)
        bark((pulse(t, 53, 56, 57, 62) + pulse(t, 64, 67, 68, 73)) * w)
        tail.y += 0.42 * wag * play
        hips.y += 0.05 * wag * play
      } else {
        let down = smooth(t, 2, 20) * w
        sit(down)
        paw[2].y += 0.035 * arc(phase(t, 3, 17)) * w
        paw[3].y += 0.035 * arc(phase(t, 6, 20)) * w
        throat.x -= 0.14 * down
        gape += 0.17 * down
        bark((pulse(t, 22, 26, 28, 34) + pulse(t, 38, 42, 44, 50)) * w)
        tail.y += 0.40 * wag * smooth(t, 6, 20)
        face.z += 0.12 * pulse(t, 48, 58, 90, 100) * w
      }
      if t > (jump ? 14 : 8) && w > 0.4 { look = .delight }
    }

    // Tumbles out of the ball with its paws tucked, lands splayed, looks
    // surprised to be here and barks at whatever is in front of it.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      shift.y -= 0.05 * folded
      throat.x += 0.40 * folded
      face.x += 0.34 * folded
      tail += V(-0.75, 0.3, 0) * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.13 : 0.09) * folded
        paw[i].z += (i < 2 ? -0.05 : 0.08) * folded
      }
      let land = pulse(t, -4, 1, 3, settle + 3)
      coil(0.9 * land)
      let shiver = sin(t * 1.15) * pulse(t, 7, 11, 16, 23)
      hips.z += 0.07 * shiver
      ribs.z -= 0.09 * shiver
      face.z += 0.26 * shiver
      flare += 0.6 * pulse(t, 6, 12, 18, 28)
      bark(pulse(t, 25, 29, 31, 38) + 0.8 * pulse(t, 40, 44, 45, 52))
      tail.x += 0.25 * pulse(t, 20, 28, 46, 60)
      if folded > 0.1 { look = .shut } else if t < 24 { look = .content }
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The
  // coat, ears and brush follow the difference between two samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
  }

  private static func sample(_ event: Encounter, hero: Bool, lag: Float) -> Sample {
    let actor: Float = hero ? 1 : -1
    var shot = event.inBattle ? event.shot : nil
    if let b = shot, lag > 0 {
      if let c = b.contact, c >= lag {
        shot?.contact = c - lag
      } else {
        shot?.contact = nil
        shot?.age = max(0, b.age - (lag - (b.contact ?? 0)))
      }
    }
    let finish = hero ? event.finish?.cheer ?? 0 : 0
    let cheer = finish > 0 ? max(0.001, finish - lag) : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 68, 81)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        fadeLift = smooth(b.impact, 31, 44)
      }
      if b.knockout && b.side == actor { busy = max(busy, smooth(b.impact, 20, 30)) }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    out.yaw = root.yaw * motion
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .dig:
          out.submerged = true
          out.stance.dig(b, weight)
        case .howl:
          out.yaw = 0
          out.stance.howl(b.age, weight)
        case .rest:
          out.yaw = 0
          out.stance.rest(b, weight)
        case .sandAttack, .mudSlap, .mudSport:
          // These end on the hop back round, so nothing may fade them out.
          out.yaw = 0
          out.stance.kick(b.age, b.move == .mudSlap ? 1 - smooth(b.age, 229, 263) : 1)
        case .yawn:
          out.yaw = 0
          out.stance.yawn(b.age, weight)
        case .attract, .rainDance, .sunnyDay, .healBell, .refresh, .recover:
          out.yaw = 0
          out.stance.charm(
            b.age, b.statusDuration, weight, sky: b.move == .rainDance || b.move == .sunnyDay)
        default:
          if b.ranged {
            // Lean over four locked paws, however far the move would slide.
            let lean = length(moved)
            out.yaw = 0
            out.stance.track = moved * (0.12 / max(0.12, lean))
            out.stance.menace(b, weight)
          } else if b.missed || b.impact < 38 || b.knockout {
            out.yaw = 0
            out.stance.hunt(b, weight)
          }
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 36
          let t = b.impact - start
          if t > 0 { out.stance.celebrate(t, 1 - smooth(cheer, 0, 8), jump: false) }
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 9 : 14) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot also turns and hops the root. Match it to undo it.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    out.yaw -= actor * out.stance.heading
    return out
  }

  // How far the game itself slides the eye sheet this frame, in cells. Keep
  // in step with Encounter.expression and the #261 layout.
  private static func slide(_ event: Encounter, hero: Bool, _ species: Int32)
    -> (column: Int, row: Int)
  {
    guard event.inBattle, let b = event.shot else {
      let blink = (event.tick + Int(species) * 13) % (160 + Int(species) % 53)
      return (0, blink < 2 || blink == 6 ? -1 : blink < 6 ? -2 : 0)
    }
    if hero == (b.side > 0) {
      return (b.performanceAge >= 20 && b.impact < 14 && b.resolve < 0.88 ? 1 : 0, 0)
    }
    if b.impact >= 0 && (b.impact < 10 || b.knockout) { return (0, -2) }
    return (0, (0..<19).contains(b.impact) || b.pressure > 0.55 ? -1 : 0)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 53, joints[4].name == "Head", joints[20].name == "Tail5",
      joints[25].name == "LThigh", joints[40].name == "RShoulder", joints[52].name == "Eyes7"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 8)
    let frame: M
    if now.submerged {
      // The burrow owns the body from the plunge to the breach.
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame, slide(event, hero: hero, species))
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Circle of intersection of the two reach spheres, with the pole
  // projected into it.
  private static func hinge(_ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    let axis = radial / max(0.0001, length(radial))
    let along = (u * u - v * v + d * d) / (2 * d)
    return a + line * along + axis * sqrt(max(0, u * u - along * along))
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M,
    _ slide: (column: Int, row: Int)
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles + V(p.throat.x * 0.45, p.throat.y * 0.4 * near, 0))
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, ribs)
    attach(3, simd_slerp(ribs, throat, 0.62))
    attach(4, head)

    // Speed lays the ears and coat back, a landing throws them up again.
    let velocity = (p.track - late.stance.track) / 4
    let rush = min(1.2, max(-1.2, velocity.z * 12)) * cos(p.heading)
    let sink = velocity.y + (p.shift.y - late.stance.shift.y) / 4
    let bounce = min(0.5, max(-0.5, -sink * 11))
    let whip = late.stance.face - p.face
    let yaw = Q(angle: -now.yaw, axis: up)
    let flare = max(-0.5, min(1.7, p.flare))

    // Tuck the upper fangs behind the lip as the mouth seals, and peel the
    // corners of the lip off them for a snarl.
    let gape = max(0, min(0.78, p.gape))
    let shut = 1 - smooth(gape, 0.08, 0.36)
    let snarl = min(1, p.snarl)
    attach(5, head * turn(V(gape - jawClosed, 0, 0)))
    attach(6, head * turn(V(-0.10 * p.nose - 0.05 * snarl, 0, 0)))
    attach(7, head)
    m[7].columns.3 += SIMD4(head.act(V(0, 0.032 * shut, 0)), 0)
    for i in 8...9 {
      attach(i, head)
      m[i].columns.3 += SIMD4(head.act(V(0, 0.030, -0.010) * snarl), 0)
    }

    // Undo whatever cell the game has picked, then show our own.
    var layer = 0
    if let look = p.look {
      let row = look.rawValue / 2 - slide.row
      layer = (look.rawValue + slide.column) % 2 + 2 * (row % 4)
    }
    var none = M(diagonal: SIMD4(repeating: 0))
    none.columns.3 = SIMD4(point(m[4], V(0, 0.80, 0.55)), 1)
    for i in 0..<8 { m[45 + i] = i == layer ? m[4] : none }

    // Lead with the root of the brush. Each link samples further back in
    // time, so a wag or a stop rolls down it and out at the point.
    var link = hips
    for i in 0..<5 {
      let k = Float(i)
      let old = k * 0.25
      let a = p.tail + (late.stance.tail - p.tail) * min(1, 2 * old)
        + (later.stance.tail - late.stance.tail) * max(0, 2 * old - 1)
      let share: Float = [0.62, 0.20, 0.10, 0.05, 0.03][i]
      let bend = V(
        a.x * share + p.curl * (i == 0 ? 0 : 1) + bounce * (0.05 + 0.04 * k) - 0.06 * rush * (i == 0 ? 1 : 0),
        a.y * (0.38 + 0.03 * k) - (now.yaw - late.yaw) * near * 0.07 * k,
        0)
      link = link * turn(bend * angles)
      attach(16 + i, link)
      // Links slide out along the turf as a sit or a fall lays them down.
      let end = i < 4 ? j[17 + i].pivot : V(0, 0.075, -0.875)
      let drop = link.act(end - j[16 + i].pivot)
      let radius: Float = [0.23, 0.23, 0.20, 0.13, 0.04][i]
      let height = point(m[16 + i], j[16 + i].pivot).y + p.shift.y + p.track.y
      let need = radius - height
      if drop.y < need {
        let reach = length(drop)
        let flat = max(0.0001, hypotf(drop.x, drop.z))
        let rise = max(-0.98 * reach, min(0.8 * reach, need))
        let run = sqrt(reach * reach - rise * rise)
        let level = V(drop.x * run / flat, rise, drop.z * run / flat)
        link = Q(from: drop / reach, to: level / reach) * link
        attach(16 + i, link)
      }
    }

    // The ruff over the rump stands up from front to back.
    let coat = V(0.42 * flare - 0.10 * rush + 0.42 * bounce, 0, 0)
    attach(10, hips * turn(coat * 1.1))
    attach(11, hips * turn(coat * 0.85))
    for s in [Float(1), -1] {
      let c = s > 0 ? 12 : 14
      let sway = (late.stance.hips.z - p.hips.z) * near * 0.35
      attach(c, hips * turn(coat * 0.9 + V(0, s * 0.10 * flare, sway)))
      attach(c + 1, hips * turn(coat * 0.75 + V(0, s * 0.16 * flare, sway + s * 0.10 * flare)))
      // One ear at a time for a sound, both flat for a fight. The tips
      // keep going a moment after the head has stopped.
      let e = s > 0 ? 21 : 23
      let pin = max(-0.2, min(1.7, p.pin)) + 0.22 * rush - 0.45 * bounce
      let twitch = s == near ? max(0, p.listen) : max(0, -p.listen)
      // The blade turns first. Let the flexible point finish the flick
      // after the base has already started to relax.
      let previous = s == near ? max(0, late.stance.listen) : max(0, -late.stance.listen)
      let tip = 0.4 * twitch + 0.6 * previous
      let ear = head * turn(V(-0.46 * pin, s * (0.42 * twitch - 0.26 * pin), -s * (0.16 * twitch + 0.17 * pin)))
      attach(e, ear)
      attach(e + 1, ear * turn(V(
        -0.18 * pin + 0.55 * whip.x + 0.10 * tip - 0.12 * bounce, 0,
        0.45 * whip.z * near - s * 0.14 * tip)))
    }

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched forearms.
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q, Float)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = fore ? (s > 0 ? 31 : 41) : (s > 0 ? 25 : 35)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        // The shoulder blade slides with the paw instead of locking out.
        let glide = min(0.4, max(-0.4, excursion.z * cos(p.heading)))
        attach(limb - 1, ribs * turn(V(-0.45 * glide, 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        base.x + s * (fore ? 0.004 : 0.012), 0,
        base.z + (fore ? 0.010 + 0.030 * lead : -0.006 - 0.034 * lead))
      let set = Q(angle: near * p.footing[i], axis: up)
      let rest = set.act(print) + excursion * V(near, 0, 1)
      var ankle = now.submerged ? print + excursion * V(near, 0, 1) : yaw.act(rest)
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      // Toes hang as the wrist folds under, and reach before touchdown.
      let trail = ankle.z - base.z
      let pitch = min(3.0 * height, max(-1.6 * height, (fore ? 1.1 : 1.4) * height
        - 1.5 * trail * smooth(height, 0, 0.1)))
      let twist = now.submerged ? 0 : near * p.footing[i] - now.yaw
      var toe = turn(V(pitch, 0.05 * s + twist, 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.004
      if p.limp < 0.999 {
        let flat = (ankle - socket - center) * V(1, 0, 1)
        let span = min(length(flat), total * 0.88)
        if height > 0 || length(flat) > total * 0.97 {
          ankle -= flat * (1 - span / max(length(flat), 0.00001))
        }
        let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
        let cap = ankle.y - socket.y + sqrt(total * total - run * run)
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.00001)) * (1 - p.limp)
      }
      if p.limp > 0 {
        // Out of the fight, a leg just hangs from the body, half folded.
        // The top pair stick out a little further than the ones beneath.
        let body = m[j[limb].parent]
        let slack = base + V(-s * (lead > 0 ? 0.02 : 0.05), 0.05, fore ? 0.07 : 0.03 - 0.03 * lead)
        let hung = point(body, slack) + center
        ankle += (hung - ankle) * p.limp
        ankle.y = max(ankle.y, 0.094 + 0.036 * p.limp) + 0.075 * arc(p.limp)
        toe = simd_slerp(toe, (fore ? ribs : hips) * turn(V(0.42, 0, 0)), p.limp)
      }
      feet.append((ankle, toe, pitch))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 31 : 41
      let k = s > 0 ? 25 : 35
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V, _ carry: Q) {
        // Swing the parent's own frame onto the target, so a rolled body
        // or a turned one never winds the leg about its length.
        let u = carry.act(j[end].pivot - j[link].pivot)
        let q = Q(from: normalize(u), to: normalize(target - start)) * carry
        m[link] = transform(q, j[link].pivot, start)
      }
      let (wrist, hand, fold) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      let elbow = hinge(arm, wrist - center, upper, lower, ribs.act(V(s * 0.10, 0, -1)))
      aim(a, a + 1, arm, elbow, ribs)
      aim(a + 1, a + 2, elbow, wrist - center, Q(m[a]))
      attach(a + 2, hand)
      attach(a + 3, hand * turn(V(-0.4 * fold, 0, 0)))

      // Digitigrade hind leg. First solve a virtual hip-to-hock link that
      // shortens with compression, then open that triangle forward to
      // recover the stifle and leave the metatarsal pointing down.
      let (heel, foot, toe) = feet[i + 2]
      let hip = point(m[0], j[k].pivot)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.010, 0.10 + 0.46 * d))
      let hock = hinge(hip, heel - center, virtual, cannon, hips.act(V(s * 0.06, 0, -1)))
      let knee = hinge(hip, hock, thigh, shin, hips.act(V(s * 0.06, 0.1, 1)))
      aim(k, k + 1, hip, knee, hips)
      aim(k + 1, k + 2, knee, hock, Q(m[k]))
      aim(k + 2, k + 3, hock, heel - center, Q(m[k + 1]))
      attach(k + 3, foot)
      attach(k + 4, foot * turn(V(-0.4 * toe, 0, 0)))
    }

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }

  // The angle from the export's open grin to a sealed mouth.
  private static let jawClosed: Float = 0.50
}
