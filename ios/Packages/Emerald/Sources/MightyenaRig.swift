import simd

// Regular #262, Emerald actor 287, on the 60 joint bind from skin262. All
// choreography is in attack-lane coordinates (+X camera side, +Z opponent).
// Mirror the performance, never the bind. The long muzzle leads, the low
// brush balances the haunches and the coat arrives a few frames late.
enum MightyenaRig {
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

  private struct Stance {
    // Body travel from the mark, and the prints it leaves behind. Near
    // front, far front, near rear, far rear. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var heading: Float = 0
    var shift = V(0, -0.022, 0)
    // World pitch, bank and turn of each mass, not deltas from a parent.
    var hips = V.zero
    var ribs = V(0.036, -0.052, 0)
    var throat = V(0.34, 0, 0)
    var face = V(0.048, 0.045, 0)
    // Zero is a sealed mouth. The export already has the jaws parted.
    var gape: Float = 0.082
    var nose: Float = 0
    var blink: Float = 0
    var glare: Float = 0
    var pin: Float = 0
    var listen: Float = 0
    var flare: Float = 0
    var tail = V(-0.52, 0.24, 0)
    var curl: Float = 0.59
    var fall: Float = 0
    var reach: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 449)
      let breath = sin(Float(tick) * 0.054)
      let exhale = sin(Float(tick) * 0.054 - 0.82)
      // Ears triangulate first. Turn to the scent, take two short draws,
      // then watch the opponent over one advanced paw.
      let scent = pulse(t, 47, 83, 106, 152) * quiet
      let sniff = (pulse(t, 72, 79, 80, 91) + 0.79 * pulse(t, 92, 99, 101, 113)) * quiet
      let stalk = pulse(t, 194, 243, 287, 344) * quiet
      let check = pulse(t, 264, 288, 309, 342) * quiet
      let lift = pulse(t, 217, 230, 235, 251) + pulse(t, 303, 314, 318, 331)
      let rest = 0.35 + 0.65 * quiet
      shift += V(-0.035 * stalk, 0.013 * breath * rest, 0.048 * stalk - 0.035 * scent)
      ribs.x -= 0.037 * breath * rest - 0.087 * stalk
      ribs.y += 0.104 * scent - 0.083 * stalk
      throat.x += 0.20 * stalk - 0.24 * scent - 0.052 * exhale * rest
      face += V(-0.12, 0.29, -0.15) * scent + V(-0.098, -0.03, 0.05) * sniff
      face += V(0.085, -0.17, 0.09) * check
      face.x += 0.031 * exhale * rest
      gape += rest * 0.039 * exhale + 0.075 * stalk - 0.083 * scent
      nose = sniff + 0.32 * stalk
      listen = quiet * (pulse(t, 26, 32, 34, 56) - pulse(t, 36, 43, 49, 62))
      listen -= 0.77 * quiet * pulse(t, 365, 371, 372, 392)
      pin = 0.21 * stalk - 0.1 * scent
      blink = max(pulse(t, 141, 144, 146, 151), pulse(t, 383, 386, 388, 394)) * quiet
      glare = 0.26 * stalk
      flare = 0.32 * stalk + 0.055 * breath * rest
      tail.x += 0.15 * stalk - 0.18 * scent + 0.05 * exhale * rest
      tail.y += quiet * (0.32 * scent - 0.72 * stalk + 0.29 * check)
      curl += quiet * (0.53 * pulse(t, 104, 133, 144, 178) - 0.36 * stalk)
      paw[0] = V(0.029, 0, 0.098) * pulse(t, 217, 251, 303, 331) * quiet
      paw[0].y = 0.093 * lift * quiet
    }

    mutating func coil(_ w: Float) {
      shift += V(-0.018, -0.089, -0.099) * w
      hips += V(-0.14, 0.11, 0) * w
      ribs += V(0.16, -0.13, -0.071) * w
      throat.x += 0.164 * w
      face.x -= 0.096 * w
      flare += 0.68 * w
      pin += 0.45 * w
      glare += 0.41 * w
      tail += V(0.36, -0.26, 0) * w
    }

    // Each foot has its own departure and landing. In particular a long
    // wait at the far end of a bound leaves four stationary prints. A new
    // bound can start from any intermediate sample of the previous one.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      let blend = smooth(u, 0, 1)
      track += (end - track) * blend
      track.y += height * fly
      reach = reach * (1 - blend) + stride * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = (fore ? 0.031 : 0.155) + lead * (fore ? -0.031 : 0.025)
        let a = phase(u, delay, delay + 0.82)
        let swing = arc(a)
        let extent: Float = fore ? 0.173 : -0.123
        let lift: Float = fore ? 0.144 : 0.082
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + lift * abs(stride)) * swing
        paw[i].z += (extent * stride + 0.051 * lead) * swing
      }
      // Rock over the bound. Chest rises off the hocks, then drops to
      // the forepaws while the rump is still in the air.
      let rock = sin(2 * .pi * u) * min(1, abs(stride)) * (stride < 0 ? -1 : 1)
      hips.x -= 0.19 * rock
      ribs.x -= 0.15 * rock
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let bite = b.move == .bite || b.move.rawValue == "crunch"
      let chase = b.move == .pursuit || b.move.rawValue == "thief"
      let rush = b.move == .quickAttack
      let ram = b.move == .headbutt || b.move == .facade
      let tackle = b.move == .tackle
      let set = smooth(t, 32, 81) * (1 - smooth(b.age, 211, 262))
      let delay: Float = chase ? 7 + 3 * (1 - set) : ram ? (b.move == .facade ? 7 : 6) : 4
      let snap = smooth(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 2, delay + 10))
      let release: Float = chase ? 12 : bite ? 11 : ram ? delay + 4 : 8
      let home: Float = chase || !ram ? 28 : 25
      let spring = phase(h, release, home)
      let land = pulse(h, home - 4, home + 1, home + 2, 37)
      let drive = phase(h, 0, delay)

      if bite {
        // Stalk into range with the lips already peeled. HP unlocks the
        // last lunge. The fang effect shuts at +4, then pulls at +5...11.
        let load = pulse(t, 6, 37, 45, 65) * before
        let boundTime = phase(t, 46, 89)
        let ready = smooth(t, 46, 88) * before
        let arch = pulse(t, 76, 92, 95, 116) * before
        let tug = pulse(h, 4, 10, 11, 17)
        let throwBack = pulse(h, 10, 15, 16, 23)
        let biteDown = pulse(h, 1, 4, 10, 14)
        coil(load)
        bound(to: V(0, 0, 0.54), boundTime, height: 0.19, stride: 0.94)
        bound(to: V(0, 0, 1.12), drive, height: 0.082, stride: 0.62)
        shift += V(0.063, -0.052, 0.086) * strike + V(-0.114, -0.03, -0.142) * tug
        hips.y += 0.21 * tug - 0.141 * strike
        ribs += V(0.085, 0.22, 0.17) * strike + V(-0.12, -0.23, -0.16) * tug
        throat.x += 0.14 * ready - 0.23 * arch + 0.34 * strike - 0.30 * tug
        face += V(-0.20, -0.106, 0.12) * ready + V(0.18, -0.029, -0.17) * strike
        face += V(-0.12, -0.48, -0.34) * tug + V(-0.17, 0.30, 0.28) * throwBack
        let open = ready * 0.46 + 0.14 * load + 0.52 * pulse(h, 0, 1, 1, 4)
        gape = (gape + open) * (1 - biteDown) + 0.31 * throwBack
        nose += ready + biteDown
        glare += 0.53 * ready + 0.43 * strike
        pin += 0.47 * ready + 0.95 * strike
        flare += 0.75 * ready + 0.82 * tug
        tail += V(0.55, -0.32, 0) * ready + V(0.42, 0.58, 0) * tug
      } else if chase {
        // Pursuit cuts across the far flank. Check the near shoulder,
        // sling the muzzle through the escape line and peel away.
        let cast = phase(t, 32, 81)
        let feint = arc(cast) * before
        let watch = set * before
        let brake = pulse(h, delay, delay + 4, delay + 5, delay + 12)
        coil(pulse(t, 5, 27, 34, 50) * before)
        bound(to: V(-0.46, 0, 0.71), cast, height: 0.134, stride: 0.76)
        bound(to: V(0.10, 0, 1.18), drive, height: 0.102, stride: 1.02)
        heading += 0.31 * watch
        shift += V(-0.049, -0.07, 0.059) * watch + V(0.111, -0.077, 0.046) * brake
        hips.y += -0.34 * feint + 0.17 * watch - 0.38 * strike
        ribs += V(0.12, -0.36, 0.28) * feint + V(0.11, 0.21, -0.16) * watch
        ribs += V(0.14, -0.36, 0.32) * strike + V(-0.09, -0.21, 0.16) * brake
        throat += V(0.19, 0.16, 0.09) * watch + V(0.17, -0.3, -0.17) * strike
        face += V(0.069, 0.13, -0.18) * watch + V(-0.12, -0.55, 0.29) * brake
        gape += 0.28 * watch + 0.12 * strike
        nose += 0.7 * watch
        pin += 0.55 * watch + 0.93 * strike
        glare += 0.5 * watch + 0.5 * strike
        tail += V(0.54, 0.44, 0) * watch + V(0.41, -0.85, 0) * strike
      } else {
        // A low two-stride crossing for the opponent's Tackle. The ally
        // springs in one long arc. Brace the brow for Headbutt and roll
        // the leading shoulder over the planted wrist for body checks.
        let gallop = tackle && b.side < 0
        let start: Float = ram ? 26 : rush ? 84 : gallop ? 87 : 102
        let end: Float = ram ? 68 : rush ? 131 : gallop ? 193 : 176
        let run = phase(t, start, end)
        let hold = smooth(t, start, end) * before
        coil(pulse(t, 5, start * 0.78, start, start + 21) * before)
        if gallop {
          bound(to: V(0.18, 0, 0.48), phase(t, 87, 138), height: 0.138, stride: 1.08)
          bound(to: V(-0.033, 0, 0.90), phase(t, 139, 193), height: 0.15, stride: 1.14)
          ribs.y += 0.27 * sin(6.28 * run) * before
        } else {
          let distance: Float = ram ? 0.24 : rush ? 1.0 : 0.94
          bound(
            to: V(0, 0, distance), run, height: ram ? 0.086 : rush ? 0.13 : 0.33, stride: 1.04)
        }
        // The opponent's Tackle clock holds contact back five frames.
        let shove = gallop && !b.missed ? phase(b.contact ?? 0, 0, 5) : drive
        bound(to: V(0.04, 0, ram ? 1.06 : 1.22), shove, height: 0.072, stride: 0.55)
        let smash = gallop ? shove * (1 - smooth(h, 2, 11)) : strike
        shift += V(0, -0.03, 0.085) * smash
        hips.y -= 0.18 * hold
        ribs += V(-0.03, 0.17, 0.12) * hold + V(0.14, -0.30, -0.22) * smash
        throat.x += 0.18 * hold + (ram ? 0.46 : 0.24) * smash
        face += V(ram ? 0.72 : 0.21, ram ? -0.08 : -0.42, 0.25) * smash
        face.x += (ram ? 0.34 : -0.10) * hold
        pin += 0.56 * hold + 0.87 * smash
        glare += 0.47 * hold + 0.68 * smash
        tail.x += 0.48 * hold + 0.52 * smash
        gape += 0.124 * hold - 0.13 * smash
      }
      bound(to: .zero, spring, height: 0.245, stride: -0.83)
      let recoil = arc(spring)
      throat.x -= 0.20 * recoil
      face.x += 0.14 * recoil + 0.12 * land
      tail.y -= 0.54 * recoil
      coil(0.78 * land)
      // Return even when there is no damage event. Never close the jaws
      // on the announcement clock or leave paws at the opponent's mark.
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.127, stride: -0.6)
        face.y += 0.34 * arc(abort)
      }
    }

    // A wolf's howl. Sit first, then let the throat, chin and jaw follow
    // one another up. The tail sweeps the ground beside the haunch.
    mutating func howl(_ a: Float, _ w: Float) {
      let sit = pulse(a, 14, 54, 172, 214) * w
      let throatUp = pulse(a, 44, 82, 160, 200) * w
      let call = pulse(a, 64, 90, 151, 176) * w
      let swell = pulse(a, 92, 116, 122, 149) * w
      coil(0.5 * pulse(a, 2, 16, 20, 40) * w)
      shift += V(0, -0.30, -0.055) * sit
      hips += V(-0.60, 0.05, 0) * sit
      ribs += V(-0.66, 0.05, 0) * sit
      throat.x += -0.62 * sit - 0.44 * throatUp - 0.07 * swell
      face.x += -0.27 * sit - 0.68 * throatUp - 0.11 * swell
      face.z += 0.09 * swell
      face.y += 0.12 * swell
      gape += 0.27 * call + 0.13 * swell + 0.02 * sin(a * 0.41) * call
      nose += 0.5 * call
      pin += 0.72 * throatUp
      blink = max(blink, 0.94 * throatUp)
      flare += 0.62 * call + 0.3 * swell
      tail += V(0.10, 0.55, 0) * sit
      curl += (0.1 - curl) * sit
      paw[2].z += 0.17 * sit
      paw[3].z += 0.14 * sit
      paw[2].y += 0.05 * arc(phase(a, 16, 44)) * w + 0.05 * arc(phase(a, 184, 210)) * w
      paw[3].y += 0.05 * arc(phase(a, 22, 50)) * w + 0.05 * arc(phase(a, 178, 204)) * w
    }

    // Rake the near paw back through the dirt twice, then whip a pawful
    // up the lane. The weight goes over the far shoulder to free it.
    mutating func rake(_ a: Float, _ w: Float) {
      let lean = pulse(a, 6, 26, 92, 126) * w
      let cock = pulse(a, 34, 46, 50, 60) * w
      let fling = pulse(a, 52, 66, 72, 92) * w
      shift += V(-0.078, -0.082, -0.05) * lean + V(0, 0.02, 0.075) * fling
      ribs += V(0.11, 0.12, 0.13) * lean + V(-0.10, -0.30, -0.10) * fling
      hips.y -= 0.12 * lean
      throat.x += 0.30 * lean - 0.18 * fling
      face += V(0.16, 0.10, -0.12) * lean + V(-0.18, -0.32, 0.16) * fling
      let scrape = pulse(a, 14, 22, 24, 35) * w
      paw[0] += V(0.02, 0.10, 0.17) * scrape + V(0.03, 0.10, -0.12) * cock
      paw[0] += V(-0.09, 0.34, 0.37) * fling
      gape += 0.15 * fling
      glare += 0.5 * lean
      pin += 0.5 * lean
      flare += 0.45 * lean
      tail += V(0.42, -0.35, 0) * lean + V(0.1, 0.8, 0) * fling
    }

    // Growl, Roar, Leer and every breath attack. Hackles first, then a
    // single forward punch of the voice from four locked paws.
    mutating func menace(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = min(1, max(0, b.force)) * w
      let hush = b.move == .leer || b.move.rawValue == "scary face"
      let roar = b.move == .roar || b.move == .hyperBeam
      let load = pulse(a, 8, 38, 48, 78) * w
      coil(load)
      let shot = pulse(b.impact, 0, 4, 9, 27)
      let out = max(voice * (1 - 0.6 * load), shot * (b.status ? 0 : 1))
      let rasp = sin(a * (roar ? 0.83 : 0.61)) * out
      shift += V(0, -0.075, 0.06) * out
      hips.x += 0.09 * out
      ribs += V(0.10, -0.08, 0.03) * out
      throat.x += (hush ? 0.42 : roar ? 0.05 : 0.30) * out
      face += V(hush ? 0.02 : roar ? -0.25 : -0.12, 0.02 * rasp, 0.015 * rasp) * out
      face.z -= (hush ? 0.19 : 0) * out
      gape += (hush ? 0.10 : roar ? 0.42 : 0.28) * out + 0.025 * rasp
      nose += out + 0.35 * abs(rasp)
      glare += 0.9 * out
      pin += (roar ? 0.8 : 0.55) * out
      flare += out + 0.12 * rasp
      tail += V(0.62, -0.2 + 0.05 * rasp, 0) * out
    }

    // Two alternating forepaw strokes at the lip of the burrow. Leave the
    // plunge and the breach to the move, which clips the body at the floor.
    mutating func dig(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let first = pulse(a, 2, 12, 15, 23) * w
      let second = pulse(a, 15, 24, 25, 34) * w
      shift += V(0, -0.10, 0.02) * (first + second)
      ribs.x += 0.24 * (first + second)
      throat.x += 0.31 * (first + second)
      paw[0] += V(0, 0.08, 0.16) * arc(phase(a, 2, 13)) + V(0, 0, -0.12) * second
      paw[1] += V(0, 0.08, 0.16) * arc(phase(a, 14, 25)) + V(0, 0, -0.12) * first
      pin += 0.8 * w
      let dive = smooth(a, 28, 44) * w
      reach += 0.7 * dive * (1 - smooth(b.impact, 8, 24))
      gape += 0.34 * pulse(b.impact, 0, 3, 9, 20)
    }

    // Turn once on the spot of grass, fold the hocks, chin on the wrists.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let lie = pulse(b.age, 18, 66, end - 62, end - 14) * w
      let snore = sin(b.age * 0.075) * lie
      shift += V(0, -0.435 + 0.008 * snore, -0.02) * lie
      ribs.x += (0.06 - 0.03 * snore) * lie
      throat += V(0.80, 0.16, 0) * lie
      face += V(0.13 - 0.03 * snore, 0.30, 0.13) * lie
      blink = max(blink, smooth(lie, 0.4, 0.8))
      gape *= 1 - lie
      pin += 0.6 * lie
      tail += V(0.0, 0.82, 0) * lie
      curl -= 0.45 * lie
      fall = max(fall, 0.72 * lie)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Sidestep off the outside pair, watching the attacker go past.
        let slip = pulse(b.age, 49, 85, 96, 138)
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        track = moved
        track.y = 0.12 * (arc(hop) + arc(back))
        for i in 0..<4 {
          let late = Float(i) * 0.05
          let u = phase(hop, late, late + 0.8), v = phase(back, late, late + 0.8)
          // The full dodge is 0.52 tiles across the lane.
          let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.17 * (arc(u) + arc(v))
        }
        ribs += V(0.08, 0.16, -0.12) * slip
        face.y -= 0.36 * slip
        glare += 0.5 * slip
        tail.y += 0.62 * slip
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
      shift += V(0.013, -0.049, -0.045) * brace + V(-0.05, -0.05, -0.05) * blow
      shift.y -= 0.045 * press + 0.085 * stagger
      hips += V(-0.06, 0.08, 0) * brace + V(0.10, 0.22, -0.10) * blow
      ribs += V(0.10, -0.09, 0) * brace + V(-0.24, -0.26, 0.18) * blow
      ribs += V(0.17, 0.10, -0.12) * stagger + V(-0.08, 0.10, -0.06) * press
      throat += V(0.20, 0, 0) * brace + V(-0.44, 0.26, 0) * toss + V(0.31, -0.12, 0) * stagger
      face += V(-0.24, 0.46, 0.36) * toss + V(0.24, -0.30, -0.20) * stagger
      face += V(0.10, -0.16, 0.15) * press
      gape += 0.10 * brace + 0.34 * blow + 0.12 * press
      nose += 0.7 * brace
      glare += 0.55 * brace
      pin += 0.45 * brace + 0.9 * max(blow, toss) + 0.6 * press
      blink = max(blink, max(pulse(t, 0, 2, 9, 17) * ease, 0.6 * press))
      flare += 0.55 * brace - 0.4 * toss
      tail += V(0.12, -0.2, 0) * brace + V(-0.55, 0.7, 0) * toss + V(0.3, -0.4, 0) * stagger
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
          paw[i].y = ((fore ? 0.17 : 0.09) * arc(u) + 0.075 * arc(v)) * hop
        }
        // A throw really takes all four paws off the ground.
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.05 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Forelegs give way first. The jaw meets the ground ahead of the
    // hips, the haunch rolls to the near side and the brush lands last.
    mutating func faint(_ t: Float) {
      let knees = smooth(t, 5, 15)
      let rump = smooth(t, 9, 23)
      let chin = smooth(t, 7, 20) + 0.12 * pulse(t, 18, 22, 22, 28)
      let brush = smooth(t, 13, 31)
      fall = 0.45 * knees + 0.55 * rump
      shift += (V(0.05 * rump, -0.22 * knees - 0.27 * rump, 0.02) - shift) * knees
      hips += (V(0.23 * (knees - rump) - 0.03, 0.12, -0.36 * rump) - hips) * knees
      ribs += (V(0.27 * (knees - rump) + 0.04, 0.02, -0.20 * rump) - ribs) * knees
      throat += (V(1.16, 0.20, -0.10) - throat) * min(1, chin)
      face += (V(0.20, 0.42, -0.42) - face) * min(1, chin)
      gape += (0.05 + 0.16 * pulse(t, 16, 19, 20, 27) - gape) * knees
      blink = max(blink, knees)
      nose *= 1 - knees
      glare *= 1 - knees
      pin += (1.75 - pin) * knees
      listen = 0
      flare -= 0.4 * rump
      tail += (V(-0.36, 0.42, 0) - tail) * brush
      curl += (0.12 - curl) * brush
    }

    // Over a fallen opponent, stand tall and shake out. When the trainer
    // celebrates it rears, drops in a play bow and laughs like a hyena.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      let crouch = pulse(t, 0, 9, 10, 17) * w
      let rise = pulse(t, 11, 21, 29, 42) * w
      let bow = pulse(t, 34, 44, 60, 77) * w
      let laugh = pulse(t, 40, 46, 60, 71) * w
      let chuckle = 0.5 - 0.5 * cos((t - 40) * 0.78)
      let sway = sin((t - 12) * 0.36) * pulse(t, 8, 20, 58, 74) * w
      if jump {
        coil(crouch)
        let u = phase(t, 13, 39)
        let up = arc(u) * w
        track.y += 0.30 * up
        for i in 0..<4 {
          paw[i].y += (0.30 + (i < 2 ? 0.15 : 0.05)) * up
          paw[i].z += (i < 2 ? 0.10 : -0.10) * up
        }
        hips.x -= 0.22 * rise
        ribs.x -= 0.28 * rise
        throat.x -= 0.24 * rise
        face.x -= 0.20 * rise
        gape += 0.30 * rise
        // Elbows down, rump up, grinning over the wrists.
        shift += V(0, -0.115, -0.09) * bow
        hips.x += 0.27 * bow
        ribs.x += 0.30 * bow
        throat.x -= 0.10 * bow
        paw[0].z += 0.13 * bow
        paw[1].z += 0.10 * bow
      } else {
        shift.y += 0.03 * (rise + laugh)
        hips.x -= 0.03 * rise
        ribs += V(-0.10, 0.10, 0) * (rise + laugh)
        throat.x -= 0.28 * (rise + laugh)
        paw[0] += V(0, 0.11, 0.05) * rise
      }
      face += V(-0.16 - 0.10 * chuckle, 0.10, 0.14 * sin(t * 0.2)) * laugh
      gape += (0.17 + 0.21 * chuckle) * laugh
      shift.y -= 0.012 * chuckle * laugh
      blink = max(blink, 0.45 * laugh)
      listen += 0.6 * rise
      flare += 0.6 * rise + 0.3 * chuckle * laugh
      tail += V(0.75, 0, 0) * (jump ? bow : 0.7 * (rise + laugh)) + V(0, 0.62 * sway, 0)
    }

    // Unfold from the ball with the head tucked and catch on four paws.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      shift.y -= 0.12 * folded
      throat.x += 0.62 * folded
      face.x += 0.42 * folded
      tail += V(-0.5, 0.7, 0) * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.17 : 0.11) * folded
        paw[i].z += (i < 2 ? -0.08 : 0.10) * folded
      }
      let land = pulse(t, -5, 1, 2, settle)
      coil(land)
      let snarl = pulse(t, 5, 14, 24, 42)
      gape += 0.30 * snarl
      nose += snarl
      flare += 0.5 * snarl
      throat.x += 0.12 * snarl
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The
  // coat and brush are driven by the difference between two samples.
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
    var busy = pulse(cheer, 0, 9, 60, 78)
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
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    out.yaw = root.yaw * motion
    if let b = shot {
      if b.side == actor {
        let name = b.move.rawValue
        if b.move == .dig {
          out.submerged = true
          out.stance.dig(b, weight)
        } else if b.move == .howl {
          out.stance.howl(b.age, weight)
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .sandAttack || b.move == .mudSlap {
          out.stance.rake(b.age, weight)
          out.yaw = 0
        } else if b.ranged || name == "scary face" || name == "taunt" || name == "swagger" {
          // Lean over four locked paws, however far the move would slide.
          let lean = length(moved)
          out.stance.track = moved * (0.17 / max(0.17, lean))
          out.stance.menace(b, weight)
        } else {
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 30
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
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

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[5].name == "Head", joints[15].name == "UpperFangs",
      joints[16].name == "LThigh", joints[43].name == "RShoulder", joints[59].name == "RLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 9)
    let mirror = V(near, 1, 1)
    let frame: M
    if now.submerged {
      // The burrow owns the body from the plunge to the breach.
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * mirror * V(1, 0, 1)
      let forward = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(forward.y, -forward.x)), 0, dot(root.position, forward))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame)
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

  // Circle of intersection of the two reach spheres. Project the pole into
  // that circle, and slide a deep elbow out around it above the grass.
  private static func hinge(
    _ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V, floor: Float = -.infinity
  ) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    var axis = radial / max(0.0001, length(radial))
    let along = (u * u - v * v + d * d) / (2 * d)
    let center = a + line * along
    let radius = sqrt(max(0, u * u - along * along))
    if center.y + axis.y * radius < floor {
      let vertical = up - line * line.y
      let slope = max(0.0001, length(vertical))
      let high = vertical / slope
      let side = cross(line, high)
      let rise = min(1, max(-1, (floor - center.y) / max(0.0001, radius * slope)))
      axis = high * rise + side * (sqrt(1 - rise * rise) * (side.x * pole.x < 0 ? -1 : 1))
    }
    return center + axis * radius
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, ribs)
    attach(3, simd_slerp(ribs, throat, 0.48))
    attach(4, throat)
    attach(5, head)

    // The coat trails the difference between this pose and an older one.
    // Speed lays it flat along the spine, a landing throws it back up.
    let velocity = (p.track - late.stance.track) / 4
    let rush = min(1.3, max(-1.3, velocity.z * 13))
    let sink = velocity.y + (p.shift.y - late.stance.shift.y) / 4
    let bounce = min(0.5, max(-0.5, -sink * 11))
    let whip = late.stance.face - p.face
    let yaw = Q(angle: -now.yaw, axis: up)
    let flare = max(-0.5, min(1.5, p.flare))

    // Bind has the jaw 0.44 below closed. Tuck the upper fangs up behind
    // the lip as it seals so that they never come out through the chin.
    let gape = max(0, min(0.78, p.gape))
    let shut = 1 - smooth(gape, 0.05, 0.36)
    attach(6, head * turn(V(gape - jawClosed, 0, 0)))
    attach(7, head * turn(V(-0.10 * p.nose, 0, 0)))
    attach(15, head)
    m[15].columns.3 += SIMD4(head.act(V(0, 0.034, -0.006) * shut), 0)
    let hair = head * turn(V(0.10 * bounce + 0.10 * rush - 0.05 * flare, 0, 0) + whip * angles * 0.22)
    attach(8, hair)

    // Lead with the root of the brush. Each link samples further back in
    // time, so a turn or a stop rolls down it and out at the point.
    var link = hips
    for i in 0..<5 {
      let k = Float(i)
      let old = k * 0.25
      let a = p.tail + (late.stance.tail - p.tail) * min(1, 2 * old)
        + (later.stance.tail - late.stance.tail) * max(0, 2 * old - 1)
      let curl = p.curl + (late.stance.curl - p.curl) * old
      let share: Float = [0.52, 0.27, 0.13, 0.05, 0.03][i]
      // Links rise off the turf as a sit or a fall lays the brush down.
      let bend = V(
        a.x * share + curl * (i == 0 ? 0 : 0.22) + bounce * (0.07 + 0.05 * k),
        a.y * (0.30 + 0.05 * k) - (now.yaw - late.yaw) * near * 0.12 * k,
        (late.stance.hips.y - p.hips.y) * 0.3)
      link = link * turn(bend * angles)
      attach(9 + i, link)
      if i < 4 {
        let drop = link.act(j[10 + i].pivot - j[9 + i].pivot)
        let radius: Float = i < 2 ? 0.13 : 0.18
        let height = point(m[9 + i], j[9 + i].pivot).y + p.shift.y + p.track.y
        let need = radius - height
        if drop.y < need {
          let reach = length(drop)
          let flat = max(0.0001, hypotf(drop.x, drop.z))
          let rise = min(0.8 * reach, need)
          let run = sqrt(reach * reach - rise * rise)
          let level = V(drop.x * run / flat, rise, drop.z * run / flat)
          link = Q(from: drop / reach, to: level / reach) * link
          attach(9 + i, link)
        }
      }
    }
    attach(14, m0(m[12]) * turn(V(0.13 * flare + 0.5 * bounce, 0, 0)))

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched forearms.
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q, Float)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = fore ? (s > 0 ? 22 : 44) : (s > 0 ? 16 : 38)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        // The shoulder blade slides with the paw instead of locking out.
        let glide = min(0.5, max(-0.5, excursion.z))
        attach(limb - 1, ribs * turn(V(-0.35 * glide, 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        s * (abs(base.x) + (fore ? 0.012 + 0.10 * p.fall : 0.022 + 0.13 * p.fall)),
        base.y, base.z + (fore ? 0.012 + 0.052 * lead : -0.012 - 0.066 * lead))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      if now.submerged { ankle = rest }
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      ankle.z += p.fall * (fore ? 0.17 : 0.19)
      // Toes hang as the wrist folds under, and reach before touchdown.
      let trail = ankle.z - base.z
      let pitch = min(2.6 * height, max(-1.6 * height, 0.5 * height + (fore ? 0.4 : 0.7) * height
        - 1.5 * trail * smooth(height, 0, 0.1)))
      let toe = turn(V(pitch, 0.07 * s - (now.submerged ? 0 : now.yaw) * (1 - smooth(height, 0, 0.1)), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.004
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.88)
      if height > 0 || length(flat) > total * 0.97 {
        ankle -= flat * (1 - span / max(length(flat), 0.00001))
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.00001))
      feet.append((ankle, toe, pitch))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 22 : 44
      let k = s > 0 ? 16 : 38
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) -> Q {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
        return q
      }
      let (wrist, hand, fold) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      let elbow = hinge(
        arm, wrist - center, upper, lower, V(s * (0.12 + 1.5 * p.fall), 0, -1),
        floor: 0.12 - center.y)
      _ = aim(a, a + 1, arm, elbow)
      _ = aim(a + 1, a + 2, elbow, wrist - center)
      attach(a + 2, hand)
      attach(a + 3, hand * turn(V(-0.4 * fold, 0, 0)))

      // Digitigrade hind leg. First solve a virtual hip-to-hock link that
      // shortens with compression, then open that triangle forward to
      // recover the stifle and leave the long metatarsal pointing down.
      let (heel, foot, toe) = feet[i + 2]
      let hip = point(m[0], j[k].pivot)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.012, 0.13 + 0.46 * d))
      let hock = hinge(hip, heel - center, virtual, cannon, V(s * 0.09, 0, -1))
      let bend = cross(hock - hip, right) + right * (s * (0.05 + 0.14 * p.fall))
      let knee = hinge(hip, hock, thigh, shin, bend)
      let femur = aim(k, k + 1, hip, knee)
      _ = aim(k + 1, k + 2, knee, hock)
      _ = aim(k + 2, k + 3, hock, heel - center)
      attach(k + 3, foot)
      attach(k + 4, foot * turn(V(-0.4 * toe, 0, 0)))

      // Four overlapping fans down the flank. They lift from front to
      // back as the hackles go up and stream when it runs.
      let lead = s * near
      let side = s * whip.y * near
      func fan(_ i: Int, _ q: Q, _ amount: Float, _ order: Float) {
        let out = 0.085 * flare + 0.16 * abs(bounce) + 0.02 * order * lead * p.ribs.z
        attach(i, q * turn(V(0.13 * rush * amount - 0.22 * bounce * amount - 0.05 * flare,
          0, s * out * amount)))
      }
      let coat = s > 0 ? 26 : 48
      // Long locks sweep back along the turf when the head or rump is low.
      func lay(_ i: Int, _ length: Float) -> Float {
        let pivot = j[coat + i].pivot
        return smooth(length - point(m[j[coat + i].parent], pivot).y - center.y, 0, length * 0.8)
      }
      fan(coat, ribs, 0.8, 0)
      fan(coat + 1, m0(m[1]), 0.9, 1)
      fan(coat + 2, hips, 1, 2)
      fan(coat + 3, simd_slerp(hips, femur, 0.22) * turn(V(0.75 * lay(3, 0.62), 0, 0)), 1.1, 3)
      let lock = hair * turn(V(0.10 * rush - 0.16 * bounce, 0, s * (0.05 * flare + 0.10 * side)))
      attach(coat + 4, lock)
      attach(coat + 5, lock * turn(V(1.1 * lay(5, 0.52) + 0.09 * rush - 0.18 * bounce, 0, s * 0.07 * flare + 0.10 * side)))
      attach(coat + 6, lock * turn(V(1.1 * lay(6, 0.52) + 0.13 * rush - 0.20 * bounce, 0, s * 0.10 * flare + 0.10 * side)))
      attach(coat + 7, hair * turn(V(0.15 * rush - 0.24 * bounce, 0, s * 0.10 * flare)))

      // Swivel toward a sound one at a time, lie flat in a fight.
      let pin = max(-0.2, min(2.1, p.pin)) - 0.35 * bounce
      let twitch = lead > 0 ? max(0, p.listen) : max(0, -p.listen)
      let ear = head * turn(V(-0.62 * pin, s * (0.42 * twitch - 0.34 * pin), -s * (0.18 * twitch + 0.16 * pin)))
      attach(coat + 8, ear)
      attach(coat + 9, ear * turn(V(-0.20 * pin + 0.14 * twitch, 0, -s * 0.12 * twitch)))

      // skin262 draws one row down and the other up in 64ths of its bind.
      for lid in 0...1 {
        let amount = lid == 0 ? max(p.blink, 0.34 * min(1, p.glare)) : 0.86 * p.blink
        m[coat + 10 + lid] = m[5]
        m[coat + 10 + lid].columns.3 += SIMD4(
          head.act(up * ((lid == 0 ? -1 : 1) * lidTravel * max(0, min(1, amount)))), 0)
      }
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }

  private static let jawClosed: Float = 0.44
  // 64 grid steps of 1/768, the unit the lid weights were painted in.
  private static let lidTravel: Float = 64.0 / 768

  private static func m0(_ m: M) -> Q { Q(m) }
}
