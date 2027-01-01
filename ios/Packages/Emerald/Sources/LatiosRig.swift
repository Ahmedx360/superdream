import simd

// Regular 381 (BPEE 408), skeleton repaired by skin381. Latios never stands.
// It hangs in the air by will, then goes flat with its arms folded and is
// simply somewhere else. Acting happens in the battle lane: +Z toward the
// opponent, "lead" is the wing and arm on the camera side.
enum LatiosRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  // The balance point inside the ribs, and where it floats at rest.
  private static let heart = V(0, 0.41, -0.20)
  private static let perch = V(0, 1.02, -0.76)
  // Two metres of dragon with four of wing. Leave the lane some air.
  private static let build: Float = 0.82

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func hold(_ w: Float) -> Float { min(1, max(0, w)) }

  // Elevation above the bind, sweep toward the tail, angle of attack and the
  // bend of the outer half across its own chord.
  private struct Wing {
    var lift, sweep, twist, tip: Float

    init(_ lift: Float, _ sweep: Float, _ twist: Float, _ tip: Float) {
      self.lift = lift
      self.sweep = sweep
      self.twist = twist
      self.tip = tip
    }

    mutating func aim(_ w: Float, _ g: Wing) {
      let w = hold(w)
      lift += w * (g.lift - lift)
      sweep += w * (g.sweep - sweep)
      twist += w * (g.twist - twist)
      tip += w * (g.tip - tip)
    }

    static let hover = Wing(-0.20, 0.14, 0, 0.12)
    static let swept = Wing(-0.34, 0.92, 0, -0.10)     // flat out
    static let brake = Wing(-0.10, -0.24, -0.62, 0.30)  // face to the wind
    static let high = Wing(0.30, 0.10, -0.12, 0.20)
    static let low = Wing(-0.86, 0.20, 0.20, -0.28)
    static let mantle = Wing(0.10, -0.30, -0.22, -0.46)  // threat, tips curled in
    static let blade = Wing(-0.62, -0.16, 0.10, 0.02)
    static let limp = Wing(0.18, 0.42, 0.12, 0.34)
  }

  // Shoulder rod: elevation and sweep. Hand: pitch, toe-in and roll against
  // the horizon. Grip closes the three claws on the palm.
  private struct Arm {
    var lift, sweep: Float
    var hand: V
    var grip: Float

    init(_ lift: Float, _ sweep: Float, _ hand: V, _ grip: Float) {
      self.lift = lift
      self.sweep = sweep
      self.hand = hand
      self.grip = grip
    }

    mutating func aim(_ w: Float, _ g: Arm) {
      let w = hold(w)
      lift += w * (g.lift - lift)
      sweep += w * (g.sweep - sweep)
      hand += w * (g.hand - hand)
      grip += w * (g.grip - grip)
    }

    static let ready = Arm(-0.34, -0.10, V(0.30, 0.20, 0.10), 0.12)
    static let tucked = Arm(-0.20, 0.98, V(0.03, 0.05, 0), 0.62)
    static let open = Arm(0.24, 0.10, V(-0.42, -0.62, -0.30), -0.55)
    static let push = Arm(0.12, -0.62, V(-0.52, 0.16, 0.10), -0.70)
    static let cradle = Arm(-0.42, -0.72, V(-0.16, 0.66, 0.34), 0.05)
    static let cocked = Arm(0.62, 0.46, V(-0.84, -0.20, -0.20), -0.65)
    static let raked = Arm(-0.46, -1.02, V(0.66, 0.62, 0.30), 0.50)
    static let reach = Arm(-1.02, -0.34, V(0.92, 0.05, 0), -0.50)
    static let limp = Arm(-0.52, 0.18, V(0.12, -0.10, -0.30), 0.22)
  }

  private struct Motion {
    var travel = V.zero
    var trunk = V(-0.36, 0, 0)       // against the horizon
    var spin = V.zero                // whole-body turns about the heart
    var chest = V.zero
    var loin = V.zero
    var neck = V(-0.70, -0.88, -0.52)  // three vertebrae against the horizon
    var bow: Float = 0               // sideways S in the neck
    var face = V(0.06, 0, 0)         // against the horizon
    var lead = Wing.hover, far = Wing.hover
    var hand = Arm.ready, off = Arm.ready
    var splay: Float = 0.10          // tail fins, open like an air brake
    var rudder = V.zero
    var ears = SIMD2<Float>(0, 0)    // lead, far. Positive pricks forward.
    var fallen: Float = 0
    var furl: Float = 0              // wings laid along the flanks for a full roll
    var free: Float = 0              // allowed through the turf

    init(_ tick: Int, _ quiet: Float) { idle(Float(tick % 1080), quiet) }

    // It sinks by slow degrees, notices, and catches itself. No two of the
    // catches are the same distance apart. Ears always move first.
    private mutating func idle(_ f: Float, _ quiet: Float) {
      let marks: [Float] = [0, 158, 341, 498, 702, 873, 1080]
      var sink: Float = 0, cup: Float = 0, after: Float = 0
      for (a, b) in zip(marks, marks.dropFirst()) where f >= a && f < b {
        let u = (f - a) / (b - a), size = (b - a) / 180
        sink = (smooth(u, 0.02, 0.70) - smooth(u, 0.68, 0.96)) * size
        cup = beat(u, 0.62, 0.74, 0.80, 0.97) * size
        after = beat(u, 0.76, 0.88, 0.90, 1.0) * size
      }
      sink *= quiet
      cup *= quiet
      after *= quiet
      let lung = f.truncatingRemainder(dividingBy: 135)
      let breath = (smooth(lung, 0, 42) - smooth(lung, 54, 132)) * quiet
      travel.y -= 0.062 * sink
      travel.z -= 0.020 * cup
      trunk.x += 0.030 * sink - 0.045 * cup
      neck += V(-0.020 * breath + 0.030 * sink, -0.030 * breath + 0.050 * sink - 0.03 * after, 0.035 * sink)
      chest.x -= 0.022 * breath
      for k in 0...1 {
        var w = k == 0 ? lead : far
        w.lift += 0.055 * sink - 0.13 * cup + 0.012 * breath
        w.tip += 0.085 * sink - 0.24 * cup + 0.10 * after
        w.twist -= 0.10 * cup
        if k == 0 { lead = w } else { far = w }
      }
      splay += 0.16 * cup - 0.03 * sink
      rudder.x += 0.06 * sink - 0.12 * cup
      for k in 0...1 {
        let late: Float = k == 0 ? 0 : 7
        let open = beat(f, 72 + late, 90 + late, 118 + late, 150 + late) * quiet
        if k == 0 { hand.grip -= 0.35 * open } else { off.grip -= 0.35 * open }
      }
      hand.lift += 0.05 * sink - 0.07 * cup
      off.lift += 0.05 * sink - 0.07 * cup

      // Something moved in the grass on the camera side.
      let heard = beat(f, 206, 214, 236, 268) * quiet
      let gaze = beat(f, 222, 238, 330, 352) * quiet
      let lean = beat(f, 238, 292, 336, 392) * quiet
      ears += SIMD2(0.42, -0.10) * heard + SIMD2(0.20, 0.12) * gaze
      face += V(0.10, 0.62, 0.08) * gaze
      bow += 0.16 * lean
      trunk.y += 0.13 * lean
      trunk.z += 0.09 * lean
      lead.twist += 0.13 * lean
      far.twist -= 0.13 * lean
      rudder.y += 0.20 * beat(f, 232, 256, 280, 330) * quiet - 0.12 * beat(f, 336, 356, 372, 410) * quiet

      // A shiver settles the down from the shoulders out.
      let ruffle = beat(f, 570, 578, 598, 622) * quiet
      let shake = sin((f - 570) * 0.62) * ruffle
      lead.lift += 0.10 * ruffle + 0.05 * shake
      far.lift += 0.10 * ruffle - 0.05 * shake
      lead.tip += 0.12 * shake
      far.tip -= 0.12 * shake
      chest.z += 0.05 * shake
      face.z -= 0.13 * sin((f - 575) * 0.62) * ruffle
      ears -= SIMD2(repeating: 0.45 * ruffle)

      // It measures the opponent: glides in low, hands open, and withdraws.
      let stalk = beat(f, 796, 862, 902, 968) * quiet
      travel += V(0, -0.075, 0.10) * stalk
      trunk.x += 0.14 * stalk
      neck += V(0.22, 0.34, 0.24) * stalk
      face.x += 0.06 * stalk
      lead.aim(0.40 * stalk, .mantle)
      far.aim(0.40 * stalk, .mantle)
      hand.aim(0.45 * beat(f, 822, 868, 896, 940) * quiet, .push)
      off.aim(0.25 * beat(f, 834, 876, 900, 948) * quiet, .push)
      ears -= SIMD2(repeating: 0.22 * stalk)
    }

    mutating func wings(_ w: Float, _ pose: Wing) {
      lead.aim(w, pose)
      far.aim(w, pose)
    }

    mutating func arms(_ w: Float, _ pose: Arm) {
      hand.aim(w, pose)
      off.aim(w, pose)
    }

    mutating func stretch(_ w: Float, _ pitch: Float, _ curve: V, _ look: Float) {
      let w = hold(w)
      trunk.x += w * (pitch - trunk.x)
      neck += w * (curve - neck)
      face.x += w * (look - face.x)
    }

    // One line from brow to fins. This is the animal's real shape.
    mutating func jet(_ w: Float, _ pitch: Float = 0) {
      let w = hold(w)
      stretch(w, pitch, V(pitch, pitch, pitch), pitch)
      travel.y -= 0.13 * w
      wings(w, .swept)
      arms(w, .tucked)
      splay += w * (-0.02 - splay)
      ears += w * (SIMD2(-0.85, -0.85) - ears)
      bow *= 1 - w
    }

    // Display contact follows the HP write by a move-specific interval.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .headbutt, .rockSlide, .armThrust, .spark, .furyCutter: return 6
      case .facade, .focusPunch, .lowKick, .dig, .poisonSting, .pursuit: return 7
      case .rockSmash, .bide: return 8
      case .fireBlast, .strength: return 5
      case .bite, .peck, .earthquake, .thunderShock: return 4
      case .magnitude: return 11
      case .leafBlade, .karateChop:
        let leaf = b.move == .leafBlade
        let hold = 1 - smooth(b.age, leaf ? 221 : 220, 263)
        let ready = smooth(b.performanceAge, leaf ? 103 : 96, leaf ? 170 : 165)
        return (leaf ? 3 : 4) + (3 * (1 - ready * hold * hold)).rounded()
      case .wingAttack, .aerialAce:
        let ace = b.move == .aerialAce
        let ready = smooth(b.performanceAge, 20, ace ? 68 : 88) * (1 - smooth(b.age, 216, 263))
        return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
      case .mudSlap: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      case .dragonBreath, .fly:
        let ready = smooth(b.age, 27, 69) * (1 - smooth(b.age, 215, 262))
        return (b.move == .fly ? 8 : 4) + (5 * (1 - ready)).rounded()
      case .scratch, .cut:
        let cut = b.move == .cut
        let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready * (1 - smooth(b.age, 217, 262)))
      default: return 0
      }
    }

    enum Weapon { case brow, claw, wing }

    // Hang back, go quiet, vanish into the line. The body arrives before the
    // eye does, so the drama is in the wait and in the peel away.
    mutating func strike(_ b: BattleBeat, _ weight: Float, _ weapon: Weapon) {
      let a = b.performanceAge
      let miss = b.missed
      let delay = Self.delay(b)
      let t = miss ? b.age - 92 : (b.impact - delay) * max(1, 28 / (37 - delay))
      let snap = miss ? smooth(b.age, 73, 92) : smooth(b.contact ?? 0, 0, max(4, delay))
      let wait = weight * (1 - snap)
      let home = miss ? 1 - weight : smooth(t, 6, 27)
      let drive = snap * (1 - home)
      let dash = arc(snap, 0, 1)
      let peel = (miss ? arc(b.age, 98, 142) : arc(t, 5, 29)) * snap
      let shock = miss ? 0 : beat(t, 0, 2, 3, 9)
      let after = miss ? beat(b.age, 98, 112, 118, 138) : beat(t, 5, 13, 16, 29)
      let sight = beat(a, 3, 20, 30, 52) * wait
      let coil = smooth(a, 32, 70) * wait

      // Drift back on spread wings while the neck folds. Nothing trembles.
      travel += V(0, 0.045, -0.05) * sight + V(0.04, 0.10, -0.20) * coil
      ears += SIMD2(0.35, 0.35) * sight - SIMD2(0.55, 0.55) * coil
      splay += 0.14 * sight + 0.22 * coil
      wings(0.45 * sight, .high)
      travel += V(-0.10 * peel, 0.34 * peel, 0)

      switch weapon {
      case .brow:
        // Coil the neck, fold the arms, and fire the whole length.
        stretch(coil, -0.30, V(-1.06, -1.22, -0.26), 0.30)
        wings(coil, .brake)
        arms(coil, .tucked)
        jet(max(dash, drive * (1 - 0.3 * shock)), 0.03)
        travel.z += 0.80 * drive
        let roll = smooth(snap, 0.05, 0.95)
        spin.z += (miss ? 0.7 * dash : 0.55 * dash) - 0.10 * roll * (1 - home)
        // The brow stops dead. Trunk, wings and fins keep arriving.
        travel.z += 0.07 * shock
        neck += V(-0.30, 0.34, 0.16) * shock
        face.x += 0.16 * shock - 0.22 * after
        lead.sweep -= 0.42 * shock
        far.sweep -= 0.42 * shock
        lead.tip += 0.40 * shock
        far.tip += 0.40 * shock
        rudder.x -= 0.30 * shock
      case .claw:
        // Turn the camera-side shoulder in and hook over the top.
        let hoist = coil
        let rake = snap * (1 - smooth(t, 9, 20))
        let sweep = smooth(t, -3, 4)
        stretch(hoist, -0.54, V(-0.86, -0.98, -0.42), 0.10)
        trunk += V(0, 0.34, -0.16) * hoist
        face.y -= 0.12 * hoist
        hand.aim(hoist, .cocked)
        off.aim(0.7 * hoist, .cradle)
        wings(0.7 * hoist, .high)
        travel += V(-0.12, 0.06, 1.12) * drive
        stretch(rake, -0.34, V(-0.98, -0.84, -0.18), 0.16)
        trunk += V(0, -0.34, 0.30 - 0.46 * sweep) * rake
        face += V(0, 0.10, -0.10) * rake
        bow += 0.20 * rake
        hand.aim(rake * (1 - sweep), .cocked)
        hand.aim(rake * sweep, .raked)
        off.aim(rake, .tucked)
        lead.aim(rake, Wing(0.52, 0.86, 0, 0.10))
        far.aim(rake, .brake)
        travel.y -= 0.07 * shock
        ears -= SIMD2(repeating: 0.6 * rake)
      case .wing:
        // Knife past on the edge of one wing. The blow is the whole roll.
        stretch(coil, -0.26, V(-0.80, -0.98, -0.40), 0.18)
        trunk += V(0, 0.22, -0.42) * coil
        face.z += 0.18 * coil
        lead.aim(coil, Wing(0.36, 0.44, -0.20, 0.26))
        far.aim(coil, .low)
        arms(coil, .tucked)
        let pass = snap * (1 - smooth(t, 4, 24))
        let cut = smooth(t, -4, 5)
        jet(pass, 0.02)
        travel += V(-0.62, 0.16, 0.86) * drive
        trunk.y -= 0.34 * pass
        face.y -= 0.10 * pass
        spin.z += (0.62 - 1.18 * cut) * pass
        lead.aim(pass, Wing(-0.52 - 0.22 * cut, 0.44 - 0.86 * cut, 0.08, -0.12 + 0.26 * shock))
        far.aim(pass, .swept)
        rudder.y -= 0.24 * pass
      }
      // Peel off the line on spread wings and settle back onto the mark.
      let brake = after * snap
      wings(0.85 * brake, .brake)
      trunk.x -= 0.24 * brake
      neck += V(-0.12, -0.12, 0.10) * brake
      splay += 0.50 * brake
      arms(0.5 * brake, .open)
      spin.z += 0.26 * peel
      if miss {
        trunk.y += 0.30 * after
        face.y -= 0.55 * after
        bow -= 0.20 * after
        ears.x += 0.5 * after
      }
    }

    // The stage owns the height for Fly, Sky Attack and Body Slam. Supply
    // the flier: a standing climb, a long bank to sight the mark, the stoop.
    mutating func soar(_ b: BattleBeat, _ weight: Float, _ lift: Float) {
      let a = b.performanceAge
      let delay = Self.delay(b)
      let t = b.missed ? b.age - 92 : b.impact - delay
      let snap = b.missed ? smooth(b.age, 66, 92) : smooth(b.contact ?? 0, 0, max(4, delay))
      let wait = weight * (1 - snap)
      let air = smooth(lift, 0.05, 0.60)
      let sight = beat(a, 0, 15, 19, 32) * wait
      let climb = beat(a, 16, 34, 58, 92) * wait
      let glide = smooth(a, 62, 98) * wait
      let bank = sin((a - 86) * 0.073) * glide
      let stoop = snap * (1 - smooth(t, 1, 8))
      let shock = b.missed ? 0 : beat(t, 0, 2, 4, 11)
      let flare = beat(t, 4, 12, 18, 33) * snap
      travel.y -= 0.08 * sight
      wings(0.7 * sight, .high)
      splay += 0.3 * sight
      // Straight up, one lazy half roll on the way.
      stretch(climb, -1.02, V(-1.06, -0.98, -0.70), -0.24)
      wings(climb, Wing(-0.30, 0.62, 0, 0.02))
      arms(climb, .tucked)
      spin.y += 0.50 * climb * air
      ears -= SIMD2(repeating: 0.6 * climb)
      stretch(glide, 0.05, V(0.02, 0.10, 0.22), 0.34)
      wings(glide, Wing(-0.30, 0.06, 0.05, 0.10))
      arms(0.8 * glide, .tucked)
      trunk.z += 0.42 * bank
      trunk.y -= 0.20 * bank
      face += V(0, 0.16 * bank, -0.30 * bank)
      rudder.y += 0.22 * bank
      let nose: Float = b.move == .bodySlam ? 0.16 : 0.44
      jet(stoop, nose)
      travel.z += 0.50 * snap * (1 - smooth(t, 6, 27))
      spin.z += 1.10 * arc(snap, 0, 1)
      neck += V(-0.22, 0.24, 0.10) * shock
      lead.sweep -= 0.4 * shock
      far.sweep -= 0.4 * shock
      stretch(flare, -0.86, V(-1.00, -0.90, -0.34), 0.06)
      wings(flare, .brake)
      arms(0.7 * flare, .open)
      splay += 0.6 * flare
    }

    // MoveSubmerge and Dive hide the actor. Tip over the nose, bore in with
    // everything folded, and leave the ground the same way, reversed.
    mutating func plunge(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.impact
      let wind = weight * (1 - smooth(h, 0, 3))
      let gather = beat(a, 2, 14, 18, 28) * wind
      let dive = smooth(a, 20, 40) * wind
      let clear = beat(h, 0, 6, 12, 25)
      let ease = beat(h, 10, 20, 24, 36)
      travel.y += 0.10 * gather
      stretch(gather, -0.62, V(-0.96, -0.86, -0.30), 0.30)
      wings(gather, .high)
      jet(dive, 0.10)
      jet(clear, -0.52)
      travel.z += 0.38 * beat(h, 0, 5, 12, 27)
      spin.z += 1.6 * dive * smooth(a, 24, 60) * (1 - smooth(a, 60, 61)) + 0.7 * clear
      wings(0.9 * ease, .brake)
      arms(0.6 * ease, .open)
      splay += 0.4 * ease
      free = max(dive, 1 - smooth(h, 3, 9)) * (h >= 0 || dive > 0 ? 1 : 0) * (h > 9 ? 0 : 1)
    }

    // It does not stamp. It rises, falls like a hammer and stops the fall
    // with both palms. The marks match MoveQuake and MoveAvalanche.
    mutating func slam(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide
      let quake = b.move == .earthquake
      let mark: Float = slide ? 46 : quake ? 54 : 84
      let at: Float = slide ? 6 : quake ? 4 : 11
      let hit = smooth(h, at - 4, at)
      let wait = weight * (1 - hit)
      let rise = beat(a, 6, mark - 16, mark - 9, mark) * wait
      let down = beat(a, mark - 4, mark, mark + 8, mark + 30) * wait
      let again = smooth(a, mark + 26, mark + 62) * wait
      let blow = hit * (1 - smooth(h, at + 6, at + 24))
      let ring = beat(h, at, at + 3, at + 5, at + 18) + 0.7 * beat(a, mark, mark + 3, mark + 5, mark + 20) * wait
      let up = max(rise, 0.75 * again)
      let fist = max(down, blow)
      travel += V(0, 0.42, -0.06) * up
      stretch(up, -0.60, V(-1.02, -0.92, -0.30), 0.34)
      wings(up, .high)
      arms(up, .cocked)
      travel += V(0, -0.215, 0.16) * fist
      stretch(fist, 0.10, V(-0.28, -0.52, -0.30), 0.16)
      arms(fist, .reach)
      wings(fist, .low)
      splay += 0.4 * up - 0.1 * fist
      rudder.x -= 0.45 * fist
      // The shock travels out through the frame, wing tips last.
      let shudder = ring * sin((h >= 0 ? h - at : a - mark) * 1.3)
      chest.z += 0.035 * shudder
      face.x += 0.05 * shudder + 0.10 * ring
      lead.tip += 0.30 * ring
      far.tip += 0.30 * ring
      ears -= SIMD2(repeating: 0.5 * fist)
    }

    enum Voice { case breath, mind, roar, gale }

    mutating func cast(_ b: BattleBeat, _ weight: Float, _ voice: Voice) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 8, 26))
      let first: Float = voice == .roar ? 76 : b.move == .dragonBreath ? 56 : 64
      let fill = beat(a, 5, first - 22, first - 12, first) * wind
      let push = max(smooth(a, first - 7, first + 3) * (1 - (b.status ? smooth(a, 150, 191) : 0)) * wind,
                     beat(h, 0, 4, 9, 24))
      let kick = beat(a, first - 4, first + 2, first + 5, first + 24) * wind + beat(h, 0, 3, 6, 18)
      switch voice {
      case .breath:
        // A flier has no heels. Hold the jet down with wings and fins, and
        // slide a little with every surge.
        stretch(fill, -0.52, V(-1.10, -1.18, -0.34), 0.22)
        travel += V(0, 0.07, -0.12) * fill
        wings(fill, .high)
        arms(fill, .cradle)
        ears += SIMD2(repeating: 0.3 * fill)
        let surge = push * (0.6 * sin(a * 0.41) + 0.4 * sin(a * 0.67 + 1))
        stretch(push, -0.10, V(-0.22, -0.12, 0.02), 0.06)
        travel += V(0, -0.12, 0.06) * push + V(0, 0.02, -0.17) * kick
        travel.z -= 0.012 * surge
        trunk.x -= 0.07 * kick
        neck += V(-0.12, -0.10, 0.02) * kick
        wings(push, Wing(-0.24 + 0.02 * surge, 0.10, -0.34, 0.06 + 0.05 * surge))
        arms(push, .tucked)
        splay += 0.38 * push + 0.2 * kick
        ears -= SIMD2(repeating: 0.75 * push)
      case .mind:
        // Close in on itself, upright and very still. Then both palms open.
        let still = max(fill, 0.55 * beat(a, 4, 44, first - 6, first) * wind)
        stretch(still, -0.82, V(-1.12, -0.70, 0.10), 0.52)
        travel += V(0, 0.15, -0.06) * still
        arms(still, .cradle)
        wings(still, Wing(-0.30, -0.42, -0.10, -0.52))
        splay -= 0.10 * still
        ears -= SIMD2(repeating: 0.25 * still)
        stretch(push, -0.54, V(-0.92, -0.86, -0.36), 0.02)
        travel += V(0, 0.10, 0.12) * push + V(0, 0, -0.10) * kick
        arms(push, .push)
        wings(push, Wing(0.10, 0.02, -0.18, 0.26))
        lead.tip += 0.22 * kick
        far.tip += 0.22 * kick
        splay += 0.44 * push
        ears += SIMD2(repeating: 0.55 * push)
        // Down and claws keep lifting on the pressure of the thought.
        let hum = push * (sin(a * 0.31) + 0.5 * sin(a * 0.53 + 0.7))
        hand.hand += V(0.05, 0.02, 0) * hum
        off.hand += V(-0.04, 0.03, 0) * hum
        travel.y += 0.010 * hum
      case .roar:
        let next = first + 25
        let hush = beat(a, first + 16, next - 3, next - 1, next + 5) * wind
        let second = beat(a, next, next + 5, next + 9, next + 27) * wind
        let force = max(0, push - 0.45 * hush)
        stretch(fill, -0.60, V(-1.16, -1.26, -0.50), 0.16)
        travel += V(0, 0.08, -0.12) * fill
        wings(0.8 * fill, .low)
        arms(fill, .cradle)
        stretch(force, -0.42, V(-0.62, -0.72, -0.58), -0.40)
        face.x -= 0.12 * second
        face.y += 0.16 * (second - kick) * push
        face.z += 0.020 * sin(a * 1.1) * force
        travel.z += 0.10 * force + 0.05 * second
        wings(force, .mantle)
        wings(0.5 * (kick + second), .high)
        arms(force, .open)
        splay += 0.5 * force
        ears -= SIMD2(repeating: 0.8 * force)
      case .gale:
        // Three hard strokes. For once the wings do the work.
        let u = ((a - first + 34) / 32).truncatingRemainder(dividingBy: 1)
        let phase = u < 0 ? u + 1 : u
        let stroke = smooth(phase, 0, 0.36) - smooth(phase, 0.42, 1)
        let work = max(fill, push)
        stretch(work, -0.72, V(-0.98, -0.80, -0.36), 0.12)
        travel += V(0, 0.10 + 0.07 * stroke, -0.04 * stroke) * work
        wings(work, Wing(0.42 - 1.10 * stroke, 0.10 - 0.42 * stroke, -0.46 * stroke, 0.34 - 0.62 * smooth(phase, 0.12, 0.5) + 0.5 * smooth(phase, 0.55, 1)))
        wings(beat(h, 0, 5, 9, 24), .low)
        arms(work, .tucked)
        splay += 0.40 * work
        rudder.x -= 0.20 * stroke * work
      }
    }

    // Called weather and gathered strength: a slow spiral up its own axis.
    mutating func commune(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let end = b.statusDuration
      let bow = beat(a, 4, 26, 36, 58) * weight
      let rise = beat(a, 34, 82, end - 84, end - 34) * weight
      let open = beat(a, 72, 96, end - 92, end - 46) * weight
      let settle = beat(a, end - 62, end - 36, end - 30, end - 6) * weight
      stretch(bow, -0.20, V(-0.60, -0.20, 0.42), 0.76)
      arms(bow, .cradle)
      wings(bow, Wing(-0.44, -0.34, 0, -0.52))
      travel.y -= 0.06 * bow
      stretch(rise, -1.04, V(-1.16, -1.02, -0.80), -0.50)
      travel += V(0, 0.24, 0.10) * rise
      arms(rise, .cradle)
      arms(open, .open)
      wings(rise, Wing(-0.18, -0.26, -0.10, -0.20))
      wings(open, Wing(0.22, 0.02, -0.14, 0.26))
      splay += 0.42 * open
      ears += SIMD2(repeating: 0.45 * open)
      trunk.y += 0.34 * (smooth(a, 40, end * 0.52) - smooth(a, end * 0.52, end - 30)) * weight
      travel.y -= 0.05 * settle
      wings(0.5 * settle, .low)
      splay += 0.2 * settle
    }

    // Dragon Dance. Two rolls up a corkscrew, each faster than the last,
    // then every surface opens at once.
    mutating func dance(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let load = beat(a, 2, 22, 28, 44) * weight
      let whirl = beat(a, 30, 48, 124, 142) * weight
      let show = beat(a, 128, 142, 166, 198) * weight
      travel.y -= 0.10 * load
      stretch(load, -0.10, V(-0.42, -0.30, 0.10), 0.40)
      wings(load, .low)
      stretch(whirl, -0.26, V(-0.46, -0.42, -0.24), -0.10)
      wings(whirl, Wing(-0.36, 0.66, 0, -0.06))
      arms(whirl, .tucked)
      let u = min(1, max(0, (a - 34) / 102))
      let angle = u * u * (1.6 - 0.6 * u) * 4 * .pi
      spin.z += angle * (a < 139 ? 1 : 0) * (weight > 0 ? 1 : 0)
      furl = whirl
      travel += V(0.24 * sin(angle * 0.5), 0.40 + 0.20 * smooth(a, 40, 130), 0.14 * sin(angle * 0.5 + 1.2)) * whirl
      stretch(show, -0.70, V(-0.92, -0.98, -0.46), 0.14)
      travel.y += 0.14 * show
      wings(show, .mantle)
      wings(0.7 * beat(a, 128, 137, 140, 152) * weight, .high)
      arms(show, .open)
      splay += 0.7 * show
      ears -= SIMD2(repeating: 0.6 * whirl) - SIMD2(repeating: 0.4 * show)
    }

    mutating func pose(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let end = b.statusDuration
      switch b.move {
      case .protect, .harden, .defenseCurl, .block, .reflect, .lightScreen, .substitute:
        // Draw the wings across like a door and look out over them.
        let set = beat(a, 6, 24, 30, 50) * weight
        let shut = beat(a, 36, 62, end - 70, end - 24) * weight
        let brace = beat(a, 60, 68, 72, 96) * weight
        wings(set, .high)
        arms(set, .open)
        stretch(shut, -0.66, V(-1.10, -0.72, 0.24), 0.26)
        travel += V(0, -0.03, -0.14) * shut - V(0, 0, 0.05) * brace
        wings(shut, Wing(-0.52, -0.98, -0.12, -0.72))
        arms(shut, .cradle)
        lead.tip -= 0.14 * brace
        far.tip -= 0.14 * brace
        splay += 0.46 * shut
        ears -= SIMD2(repeating: 0.5 * shut)
      case .rest, .yawn:
        // Down onto the grass by inches, neck round, one fin still trimming.
        let sink = beat(a, 6, 66, end - 58, end - 10) * weight
        let nod = beat(a, 44, 88, end - 62, end - 24) * weight
        let lung = sin(max(0, a - 60) * 0.075) * nod
        travel += (V(0, heart.y - perch.y + 0.015, 0.06) - travel) * sink
        stretch(sink, -0.02, V(-0.24, 0.06, 0.20), 0.18)
        stretch(nod, -0.02, V(0.02 - 0.02 * lung, 0.17, 0.20), 0.16)
        face.y += 0.40 * nod
        bow += 0.26 * nod
        wings(sink, Wing(-0.52, 0.66, 0, -0.16 + 0.03 * lung))
        arms(sink, Arm(-0.12, 0.62, V(0.02, 0.06, 0), 0.30))
        splay += (0 - splay) * sink
        ears -= SIMD2(repeating: 0.55 * nod)
      case .leer, .taunt, .focusEnergy, .confuseRay, .hypnosis, .attract:
        // The body stops. Only the head comes forward, very level.
        let hold = beat(a, 20, 62, end - 72, end - 24) * weight
        let blink = beat(a, 88, 98, 104, 120) * weight
        stretch(hold, -0.22, V(-0.40, -0.24, 0.12), 0.16)
        travel += V(0, -0.05, 0.05) * hold
        face += V(0.03, 0.10, 0.14) * hold - V(0.05, 0, 0.24) * blink
        wings(hold, .mantle)
        arms(hold, .open)
        hand.aim(blink, .push)
        ears -= SIMD2(0.45, 0.20) * hold
        splay += 0.3 * hold
      default:
        // Toxic, Flash and the thrown odds and ends: a flick off the palm.
        let draw = beat(a, 16, 48, 58, 74) * weight
        let toss = beat(a, 66, 78, 96, 140) * weight
        stretch(draw, -0.50, V(-0.92, -0.98, -0.40), 0.12)
        trunk.y += 0.26 * draw - 0.34 * toss
        face.y -= 0.18 * draw - 0.24 * toss
        hand.aim(draw, .cocked)
        hand.aim(toss, .push)
        travel.z += 0.12 * toss - 0.06 * draw
        lead.aim(0.8 * draw, .high)
        far.aim(0.8 * toss, .brake)
        splay += 0.3 * toss
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // One clean roll around the line of the attack.
        let slip = beat(b.age, 47, 78, 98, 140)
        let roll = smooth(b.age, 48, 98)
        travel += V(-0.46, 0.20, -0.12) * slip
        jet(0.72 * beat(b.age, 46, 58, 80, 100), -0.12)
        spin.z += roll * 2 * .pi * (b.age < 99 ? 1 : 0)
        furl = beat(b.age, 48, 60, 86, 99)
      travel.y += 0.10 * furl
      wings(0.8 * beat(b.age, 92, 106, 114, 138), .brake)
        face.y += 0.36 * beat(b.age, 88, 102, 112, 138)
        splay += 0.4 * beat(b.age, 92, 106, 114, 138)
        return
      }
      let h = b.impact
      let delay = Self.delay(b)
      let t = (h - delay) * max(1, 29 / (37 - delay))
      let brace = smooth(b.age, 18, 78) * weight * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      travel += V(0, 0.02, -0.05) * brace + V(0, 0.01, -0.08) * strain
      stretch(0.7 * brace, -0.52, V(-1.02, -0.94, -0.28), 0.14)
      arms(0.7 * brace, .cradle)
      wings(0.4 * brace, .brake)
      wings(0.6 * strain, .swept)
      face += V(0.10, 0.24, 0.14) * strain
      ears -= SIMD2(repeating: 0.45 * brace + 0.4 * strain)
      splay += 0.2 * brace
      if b.status { return }

      let live = b.knockout ? 1 : 1 - smooth(h, 28, 37)
      let hit = beat(t, 0, 2, 4, 11) * live
      let whip = beat(t, 1, 6, 8, 17) * live
      let grab = beat(t, 8, 15, 19, 31) * live
      let home = b.knockout ? 0 : smooth(t, 17, 32)
      let slide = smooth(t, 0, 11) * (1 - home)
      // Nothing under it to push against, so the whole body goes. The skull
      // and the wing tips are left behind and have to catch up.
      travel += V(-0.06, 0.05, -0.36) * slide + V(0, -0.10, 0) * grab
      trunk += V(-0.34, 0.24, 0.18) * hit + V(-0.10, -0.12, -0.10) * grab
      chest.x += 0.14 * hit
      neck += V(0.42, 0.60, 0.44) * hit + V(-0.46, -0.44, -0.10) * whip
      face += V(0.52, 0, 0) * hit + V(-0.52, 0.44, 0.34) * whip + V(0.10, -0.12, -0.10) * grab
      bow += 0.34 * whip - 0.12 * grab
      wings(hit, Wing(-0.10, -0.66, 0.10, -0.50))
      lead.aim(whip, .high)
      far.aim(whip, .limp)
      arms(hit, .push)
      arms(0.8 * whip, .limp)
      ears += SIMD2(0.9, 0.7) * hit - SIMD2(0.7, 0.9) * whip
      rudder += V(0.40, -0.25, 0) * whip
      // It stops itself in the air: every flat surface into the wind.
      wings(grab, .brake)
      arms(0.8 * grab, .open)
      splay += 0.75 * grab
      if b.knockout {
        // The will goes first and the height with it. Nose up, stall, belly
        // on the grass, one skid. The neck pours down, then each wing.
        let stall = beat(t, 9, 15, 17, 23)
        let drop = smooth(t, 12, 21)
        let fall = drop * drop
        let bounce = arc(t, 21, 28)
        let pour = smooth(t, 17, 30)
        let limp = smooth(t, 9, 18)
        fallen = pour
        travel.y += 0.10 * stall
        travel += (V(-0.10, heart.y - perch.y, -0.34 - 0.08 * smooth(t, 21, 33)) - travel) * fall
        travel.y += 0.055 * bounce
        trunk += (V(0.0, 0.16, 0.10) - trunk) * fall
        trunk.x += -0.40 * stall * (1 - fall) - 0.05 * bounce
        chest *= 1 - fall
        stretch(limp * (1 - pour), trunk.x, V(-0.30, 0.10, 0.60), 0.62)
        neck += (V(0.13 - 0.05 * bounce, 0.21, 0.13) - neck) * pour
        face += (V(0.10, 0.30, 0.24) - face) * pour
        bow += (0.20 - bow) * pour
        wings(limp * (1 - drop), .limp)
        lead.aim(smooth(t, 19, 33), Wing(-1.02, 0.46, 0.04, -0.30))
        far.aim(smooth(t, 18, 36), Wing(-0.80, 0.30, 0, -0.44))
        arms(limp, .limp)
        hand.aim(pour, Arm(-0.34, 0.20, V(0.10, 0.10, -0.55), 0.34))
        off.aim(pour, Arm(-0.24, 0.55, V(0.05, 0.05, 0.10), 0.34))
        splay += (0.05 - splay) * fall
        rudder *= 1 - fall
        ears += (SIMD2(-0.80, -0.55) - ears) * pour
      }
    }

    // It has won. A tight climbing roll, then the call from the top of it.
    mutating func salute(_ t: Float, _ strength: Float, loop: Bool) {
      let load = beat(t, 0, 9, 11, 19) * strength
      let up = beat(t, 11, 22, 32, 46) * strength
      let call = beat(t, loop ? 34 : 18, loop ? 44 : 31, 58, 76) * strength
      let trill = call * sin(t * 0.83)
      travel.y += -0.10 * load + 0.34 * up + 0.10 * call
      stretch(load, -0.06, V(-0.34, -0.20, 0.10), 0.36)
      wings(load, .low)
      if loop {
        jet(up, -0.96)
        furl = beat(t, 10, 20, 34, 43) * strength
        travel.y += 0.16 * furl
        spin.z += smooth(t, 12, 42) * 2 * .pi * (t < 42 ? 1 : 0) * (strength > 0 ? 1 : 0)
      }
      stretch(call, -0.64, V(-0.98, -1.04, -0.92), -0.62)
      face += V(0, 0.18, -0.06) * call
      face.z += 0.018 * trill
      wings(call, Wing(0.26, -0.06, -0.24, 0.30 + 0.05 * trill))
      arms(call, .open)
      splay += 0.7 * call
      ears += (SIMD2(0.30, 0.20) - ears) * call
    }

    // Out of the ball at speed, and stops in its own length.
    mutating func arrive(_ t: Float) {
      let rush = 1 - smooth(t, -10, 4)
      let flare = beat(t, -7, 2, 6, 24)
      let open = beat(t, 14, 26, 32, 48)
      jet(rush, 0.30)
      travel += V(0.10, 0.42, -0.34) * (rush * rush)
      spin.z -= 1.5 * rush
      stretch(flare, -0.90, V(-1.10, -0.86, -0.20), 0.24)
      wings(flare, .brake)
      splay += 0.8 * flare
      travel.y -= 0.07 * beat(t, 0, 8, 10, 24)
      wings(0.7 * open, .mantle)
      arms(open, .open)
      neck += V(-0.10, -0.14, -0.08) * open
      ears += SIMD2(repeating: 0.4 * open)
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 30, joints[0].name == "Hips", joints[9].name == "Spine2", joints[9].parent == 4,
      joints[10].name == "LShoulder", joints[10].pivot.x > 0, joints[19].name == "Head",
      joints[29].name == "RFingerC"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var offset = V.zero
    var weight: Float = 1
    var busy = beat(cheer, 0, 9, 60, 80)
    if let b = shot {
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
      let end: Float = b.move == .absorb ? 134 : b.knockout ? 89 : 37
      if b.side == side || !b.targetsSelf {
        busy = max(busy, max(smooth(b.age, 0, 19) * weight, smooth(b.impact, 0, 3))
          * (1 - smooth(b.impact, end - 15, end)))
      }
      b.apply(&stage, actor: side)
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 33, 40) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
    }

    var m = Motion(event.tick, 1 - busy)
    var size: Float = 1
    if let b = shot {
      if b.side == side {
        switch b.move {
        case .fly, .skyAttack, .bodySlam:
          // Keep the height. The lane distance was written for short bodies.
          m.soar(b, weight, stage.lift)
          offset = V(offset.x, 0.12 * offset.y, offset.z)
          stage.tilt *= 1 - 0.55 * smooth(stage.lift, 0.04, 0.30)
        case .aerialAce, .faintAttack:
          m.strike(b, weight, .wing)
          m.travel.z *= 1 - smooth(length(stage.position), 0.2, 0.9)
          offset = .zero
          stage.yaw = 0
        case .dig, .dive:
          if b.missed { m.strike(b, weight, .brow) } else {
            m.plunge(b, weight)
            offset = V(offset.x, 0, offset.z)
            stage.tilt = 0
            stage.yaw = 0
          }
        case .waterfall, .skyUppercut:
          m.strike(b, weight, .brow)
          m.trunk.x -= 0.34 * smooth(stage.lift, 0.1, 0.7)
          offset.y *= 0.35
        case .earthquake, .magnitude, .rockSlide, .stomp: m.slam(b, weight)
        case .wingAttack, .steelWing, .leafBlade, .airCutter: m.strike(b, weight, .wing)
        case .scratch, .cut, .dragonClaw, .furyCutter, .karateChop, .rockSmash, .armThrust, .focusPunch,
          .falseSwipe, .knockOff, .brickBreak, .fakeOut, .counter, .vitalThrow, .pound, .lowKick,
          .doubleKick, .pursuit, .outrage:
          m.strike(b, weight, .claw)
        case .roar, .growl, .howl, .screech, .supersonic: m.cast(b, weight, .roar)
        case .gust, .twister, .sandstorm: m.cast(b, weight, .gale)
        case .psychic, .confusion, .futureSight, .shadowBall, .swift, .magicalLeaf, .weatherBall, .waterPulse,
          .megaDrain, .gigaDrain, .absorb, .painSplit, .skillSwap, .shadowPunch, .rockTomb, .rockThrow,
          .thunder, .shockWave, .frenzyPlant, .surf, .muddyWater, .sheerCold, .thunderWave:
          m.cast(b, weight, .mind)
        case .dragonDance, .swordsDance: m.dance(b, weight)
        case .recover, .calmMind, .meditate, .rainDance, .sunnyDay, .hail, .cosmicPower, .amnesia, .healBell,
          .refresh, .bulkUp, .curse, .mudSport:
          m.commune(b, weight)
        default:
          if b.status { m.pose(b, weight) }
          else if b.ranged { m.cast(b, weight, .breath) }
          else { m.strike(b, weight, .brow) }
        }
        if b.move == .rollout || b.move == .rapidSpin {
          size = 1 / max(stage.scale, 0.3)
          offset /= size
        }
        if b.knockout && !b.missed {
          let start: Float = b.move == .absorb ? 67 : 31
          m.salute(b.impact - start, 1 - smooth(cheer, 0, 7), loop: false)
        }
      } else {
        m.defend(b, weight)
      }
    } else if event.inBattle {
      if own && event.sending && event.throwTime >= 52 { m.arrive(event.throwTime - 79) }
      if !own, let t = event.foeThrow, t >= 32 { m.arrive(Float(t - 57)) }
      if !own && finish?.won == false {
        m.wings(0.7, .mantle)
        m.arms(0.6, .open)
        m.face.x -= 0.10
      }
    }
    if cheer > 0 { m.salute(cheer, 1, loop: true) }

    // Dragon Breath leaves a fixed socket on the unskinned root.
    var lip: (V, Float)?
    if let b = shot, b.side == side, b.move == .dragonBreath, !b.missed {
      let c = stage.action.x
      let at = offset + turn(V(stage.tilt, stage.yaw, 0)).act(V(0, 1.116 * (1 - c), 0.832 * (1 + 0.31 * c)))
      lip = (at, weight * smooth(b.age, 6, 44) * (1 - smooth(b.impact, 9, 32)))
    }
    var out = solve(joints, m, -side, lip.map { ($0.0 / build, $0.1) })
    // Field tilts, turns and moves the unskinned root after this. Undo it.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    var frame = M(undo)
    frame.columns.3 = SIMD4(undo.act(-offset), 1)
    frame = M(diagonal: SIMD4(size, size, size, 1)) * frame * M(diagonal: SIMD4(build, build, build, 1))
    for i in out.indices { out[i] = frame * out[i] }
    return out
  }

  private static func place(_ pivot: V, _ r: Q, at target: V) -> M {
    var m = M(r)
    m.columns.3 = SIMD4(target - r.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func solve(_ j: [RescueJoint], _ motion: Motion, _ near: Float, _ lip: (V, Float)?) -> [M] {
    let p = motion
    let mirror = V(1, near, near), across = V(near, 1, 1)
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    var q = Array(repeating: Q(angle: 0, axis: y), count: j.count)
    func put(_ i: Int, _ r: Q) {
      q[i] = r
      out[i] = place(j[i].pivot, r, at: point(out[j[i].parent], j[i].pivot))
    }
    let whole = turn(p.trunk * mirror) * Q(angle: p.spin.z * near, axis: z) * Q(angle: p.spin.y * near, axis: y)
    // Rolling with the wings out would plough the turf.
    var spread = (p.lead, p.far)
    let furled = Wing(-0.10, 1.32, 0, -0.06)
    spread.0.aim(p.furl, furled)
    spread.1.aim(p.furl, furled)
    // Head and neck are held against the horizon, but a roll takes them too.
    let rolled = turn(p.trunk * mirror) * Q(angle: p.spin.z * near, axis: z) * turn(p.trunk * mirror).inverse
    q[4] = whole
    out[4] = place(heart, whole, at: perch + p.travel * across)
    let loin = whole * turn(p.loin * mirror)
    q[0] = loin
    out[0] = place(j[0].pivot, loin, at: point(out[4], j[0].pivot))
    put(9, whole * turn(p.chest * mirror))
    put(1, loin * turn(V(0.5 * p.rudder.x, 0.6 * near * p.rudder.y, 0)))
    for i in [2, 3] {
      let s: Float = i == 2 ? 1 : -1
      put(i, q[1] * Q(angle: -s * p.splay + near * p.rudder.y, axis: y) * Q(angle: p.rudder.x, axis: x))
    }

    // The neck takes its yaw and roll in shares, so a held gaze winds
    // smoothly out of a banking trunk.
    let face = p.face * mirror
    let body = V(0, p.trunk.y + p.chest.y, p.trunk.z + p.chest.z) * mirror
    let shares: [Float] = [0.22, 0.52, 0.82]
    let curve: [Float] = [1.0, 0.35, -0.55]
    for k in 0...2 {
      let mid = body + (V(0, face.y, face.z) - body) * shares[k]
      put(16 + k, rolled * turn(V(p.neck[k], mid.y + near * p.bow * curve[k], mid.z)))
    }
    put(19, rolled * turn(face))

    for i in [5, 7] {
      let s: Float = i == 5 ? 1 : -1
      let w = s == near ? spread.0 : spread.1
      let root = q[4] * Q(angle: s * w.sweep, axis: y) * Q(angle: s * w.lift, axis: z) * Q(angle: w.twist, axis: x)
      put(i, root)
      // Hinge the outer half along the wing's own chord.
      put(i + 1, root * Q(angle: s * w.tip, axis: normalize(V(s * 0.08, 0.08, 1))))
    }
    for i in [10, 24] {
      let s: Float = i == 10 ? 1 : -1
      let a = s == near ? p.hand : p.off
      put(i, q[9])
      put(i + 1, q[9] * Q(angle: s * a.sweep, axis: y) * Q(angle: s * a.lift, axis: z))
      let level = rolled * turn(V(0, body.y, body.z))
      put(i + 2, level * Q(angle: -s * a.hand.y, axis: y) * Q(angle: a.hand.x, axis: x) * Q(angle: -s * a.hand.z, axis: z))
      for (k, fan) in [(3, Float(0)), (4, 1), (5, -1)] {
        // Open claws also fan apart.
        put(i + k, q[i + 2] * Q(angle: -s * 0.62 * a.grip, axis: y) * Q(angle: fan * 0.30 * min(0, a.grip), axis: x))
      }
    }
    for i in [20, 22] {
      let s: Float = i == 20 ? 1 : -1
      let e = max(-1, min(1, s == near ? p.ears.x : p.ears.y))
      put(i, q[19] * Q(angle: 0.62 * e, axis: x) * Q(angle: -s * 0.20 * e, axis: z))
      put(i + 1, q[i] * Q(angle: 0.26 * e, axis: x))
    }

    func shift(_ d: V) {
      for i in out.indices { out[i].columns.3 += SIMD4(d, 0) }
    }
    if let (target, w) = lip, w > 0 {
      let muzzle = j.surface.tip(19, toward: z, or: j[19].pivot)
      shift((target - point(out[19], muzzle)) * w)
    }
    // A flier may skim the grass but never enters it, except to dive.
    var low = min(j.surface.low(out, 0...4), j.surface.low(out, 9...29))
    if p.furl > 0 {
      let wing = j.surface.low(out, 5...8, or: low)
      low = min(low, 0.006 + (wing - 0.006) * p.furl)
    }
    if low < 0.006 { shift(V(0, (0.006 - low) * (1 - hold(p.free)), 0)) }
    if p.fallen > 0 { rest(j, p.fallen, &out) }
    return out
  }

  // Once down, the neck pours until the chin lies on the grass and each
  // wing sags until its edge does, wherever the body came to rest.
  private static func rest(_ j: [RescueJoint], _ weight: Float, _ out: inout [M]) {
    let root = point(out[16], j[16].pivot)
    let chin = j.surface.lowest(out, 19...19) ?? point(out[19], j[19].pivot)
    let gap = (chin.y - 0.008) * weight
    if gap > 0.001 {
      let down = Q(angle: min(0.4, gap / max(0.4, hypot(chin.x - root.x, chin.z - root.z))), axis: x)
      let sag = place(root, down, at: root)
      for i in 16...23 { out[i] = sag * out[i] }
    }
    for i in [5, 7] {
      let s: Float = i == 5 ? 1 : -1
      let socket = point(out[i], j[i].pivot)
      let limit = j.surface.wingAngle(out, i...(i + 1), at: socket, side: s, clearance: 0.012)
      // Lift out of the turf at once, but only sink as the muscle lets go.
      let roll = limit > 0 ? limit : limit * weight * weight
      let lay = place(socket, Q(angle: s * roll, axis: z), at: socket)
      out[i] = lay * out[i]
      out[i + 1] = lay * out[i + 1]
    }
  }
}
