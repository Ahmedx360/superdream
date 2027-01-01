import simd

// Regular 373 (BPEE 397), bound by skin373. Acting happens in the battle
// lane: +Z toward the opponent, "lead" is the wing and paw on the camera
// side. Four short legs carry a long keel barely off the grass, so weight
// is told by the neck, the paws and two very large wings.
enum SalamenceRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  // The bind centres muzzle and tail on the mark. Stand on the ribs.
  private static let stance: Float = -0.40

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

  // Shoulder elevation above the bind, wrist flex, the slower outer skin,
  // sweep toward the tail and angle of attack.
  private struct Wing {
    var lift, flex, skin, sweep, twist: Float

    init(_ lift: Float, _ flex: Float, _ skin: Float, _ sweep: Float, _ twist: Float) {
      self.lift = lift
      self.flex = flex
      self.skin = skin
      self.sweep = sweep
      self.twist = twist
    }

    mutating func aim(_ w: Float, _ g: Wing) {
      let w = min(1, max(0, w))
      lift += w * (g.lift - lift)
      flex += w * (g.flex - flex)
      skin += w * (g.skin - skin)
      sweep += w * (g.sweep - sweep)
      twist += w * (g.twist - twist)
    }

    static let rest = Wing(-0.10, 0.10, 0.05, 0.16, 0)
    static let mantle = Wing(0.34, -0.38, -0.34, -0.12, -0.14)  // threat, tips arched over
    static let high = Wing(0.62, 0.16, 0.25, 0.05, -0.18)
    static let low = Wing(-0.74, -0.23, 0.32, -0.12, 0.24)
    static let dart = Wing(0.13, 0.24, 0.13, 0.88, 0.14)
    static let slack = Wing(-0.89, -0.13, -0.18, 0.44, 0.05)

    // One wing beat, 0...1. The arm leads, the membrane is still going up
    // when the wrist turns over, then snaps through at the bottom.
    static func stroke(_ phase: Float) -> Wing {
      func at(_ lag: Float) -> Float {
        let u = phase - lag
        let p = u - u.rounded(.down)
        return smooth(p, 0.42, 1) - smooth(p, 0, 0.36)
      }
      let arm = at(0) + 0.5, wrist = at(0.10) + 0.5, skin = at(0.19) + 0.5
      return Wing(0.61 * arm - 0.17, 0.43 * wrist - 0.05, 0.42 * skin, 0.13 - 0.17 * arm, 0.34 * (arm - skin))
    }
  }

  private struct Motion {
    var travel = V.zero  // moves the paw marks and the body together
    var shift = V.zero  // moves the ribs over planted paws
    var keel = V(0.015, 0, 0)
    var chest = V.zero
    var neck = V(-0.05, 0.02, 0.05)  // pitch at nape, gullet and throat
    var bow: Float = 0  // the same three, sideways
    var face = V(0.05, 0, 0)  // absolute, the eyes stay on the target
    var jaw: Float = -0.16
    var frill: Float = 0
    var tail = V(0, 0.03, 0)  // sweep, lift, trailing hook
    var lead = Wing.rest, far = Wing.rest
    var paw = V.zero, offPaw = V.zero  // fore feet away from their marks
    var hind = V.zero, offHind = V.zero
    var tuck: Float = 0
    var grip: Float = 0
    var fallen: Float = 0
    var droop: Float = 0  // how far the neck has let go of the head

    init(_ tick: Int, _ quiet: Float) {
      // A big animal idling: one long breath fills the ribs and lifts the
      // wings, the exhale runs out along the neck. Nothing shares a period.
      let t = Float(tick)
      let b = t.truncatingRemainder(dividingBy: 151)
      let breath = smooth(b, 0, 58) * (1 - smooth(b, 71, 149))
      let late = smooth(b, 13, 73) * (1 - smooth(b, 84, 151))
      let f = Float(tick % 811)
      let survey = beat(f, 38, 69, 126, 158) * quiet
      let snort = beat(f, 136, 143, 146, 160) * quiet
      let knead = beat(f, 250, 268, 274, 291) * quiet
      let settle = beat(f, 283, 294, 298, 318) * quiet
      let shake = beat(f, 418, 432, 462, 486) * quiet
      let threat = beat(f, 588, 631, 668, 706) * quiet
      let lash = smooth(f, 181, 226) - smooth(f, 341, 372) - smooth(f, 512, 566) + smooth(f, 719, 791)
      let follow = smooth(f, 200, 258) - smooth(f, 354, 402) - smooth(f, 533, 601) + smooth(f, 733, 810)
      let swing = smooth(f, 181, 200) * (1 - smooth(f, 790, 810))

      shift = V(0.018 * (survey - knead), 0.013 * breath - 0.030 * settle - 0.012, -0.014 * late + 0.026 * threat)
      keel.x -= 0.014 * breath
      keel.z = 0.024 * (knead - survey)
      chest = V(-0.036 * breath, 0.06 * survey - 0.05 * threat, 0.03 * knead)
      neck += V(-0.050 * late - 0.16 * survey + 0.12 * threat, -0.018 * breath + 0.05 * threat, 0.040 * late + 0.1 * survey)
      bow = 0.24 * survey - 0.12 * threat
      face += V(0.028 * late - 0.11 * survey + 0.10 * threat, 0.45 * survey - 0.17 * threat, -0.10 * survey)
      // The head stops dead between glances and sheds water in one roll.
      let rattle = sin((f - 418) * 0.55) * shake
      face += V(0.09 * snort, 0.13 * rattle, 0.30 * rattle)
      neck.z += 0.14 * snort
      jaw += 0.030 * late + 0.14 * snort + 0.25 * threat
      frill = 0.07 * breath + 0.24 * survey - 0.21 * snort + 0.42 * threat + 0.31 * rattle
      paw = V(0, 0.055, 0.028) * knead
      grip = 0.34 * settle + 0.12 * threat
      let furl = Wing(0.055 * breath, 0.075 * late, 0.06 * late - 0.04 * breath, -0.035 * breath, 0)
      for k in 0...1 {
        var w = Wing.rest
        w.lift += furl.lift + (k == 0 ? 0.05 : 0.02) * settle
        w.flex += furl.flex - 0.10 * settle
        w.skin += furl.skin + 0.13 * snort
        w.sweep += furl.sweep + (k == 0 ? -0.05 : 0.09) * survey
        w.aim(0.62 * threat, .mantle)
        w.aim(0.32 * abs(rattle), .high)
        if k == 0 { lead = w } else { far = w }
      }
      tail = V(0.27 * (lash - 0.5) * swing, 0.045 + 0.021 * breath + 0.10 * threat, 0.42 * (follow - lash) * swing)
      tail.z += 0.18 * shake
    }

    mutating func wings(_ w: Float, _ pose: Wing) {
      lead.aim(w, pose)
      far.aim(w, pose)
    }

    // Diagonal pairs take the marks forward, as a heavy lizard walks. Each
    // foot is either on the ground at an old mark or in the air.
    mutating func pace(_ a: Float, _ b: Float, _ distance: Float) {
      let half = distance * (a - b) * 0.5
      travel.z += distance * (a + b) * 0.5
      let up = 0.36 * a * (1 - a), down = 0.36 * b * (1 - b)
      paw += V(0, up, half)
      offHind += V(0, up, half)
      offPaw += V(0, down, -half)
      hind += V(0, down, -half)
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

    enum Weapon { case fangs, brow, talons }

    // Stalk in low, load the neck like a spring over the shoulders, then
    // throw the whole length of the animal down the lane.
    mutating func strike(_ b: BattleBeat, _ weight: Float, _ weapon: Weapon) {
      let a = b.performanceAge
      let miss = b.missed
      let delay = Self.delay(b)
      let t = miss ? b.age - 92 : (b.impact - delay) * max(1, 28 / (37 - delay))
      let snap = miss ? smooth(b.age, 71, 92) : smooth(b.contact ?? 0, 0, max(4, delay))
      let wait = weight * (1 - snap)
      let home = miss ? 1 - weight : smooth(t, 5, 22)
      let drive = snap * (1 - home)
      let leap = 4 * snap * (1 - snap)
      let vault = (miss ? arc(b.age, 98, 140) : arc(t, 6, 23)) * snap
      let shock = miss ? 0 : beat(t, 0, 2, 3, 9)
      let after = miss ? beat(b.age, 94, 104, 108, 128) : beat(t, 2, 8, 9, 18)
      let land = miss ? beat(b.age, 134, 139, 140, 145) : beat(t, 20, 24, 25, 32)
      let crouch = beat(a, 2, 24, 29, 47) * wait
      let coil = smooth(a, 30, 66) * wait
      let start: Float = b.move == .tackle || b.move == .cut || b.move == .scratch ? 84 : 28
      pace(smooth(a, start, start + 19) * wait, smooth(a, start + 15, start + 36) * wait, 0.17)
      travel.z += (weapon == .talons ? 0.43 : 0.36) * drive
      travel.y += 0.15 * leap + 0.18 * vault
      tuck += 0.85 * leap + 0.94 * vault
      shift += V(0, -0.045, -0.035) * crouch + V(0.02, -0.040, -0.115) * coil
      shift += V(0, 0.005, 0.12) * drive - V(0, 0.052, 0) * land
      keel.x += 0.05 * coil - 0.07 * leap + 0.05 * shock - 0.10 * vault
      chest.x += 0.07 * crouch + 0.10 * coil + 0.10 * land
      grip += 0.5 * coil + 0.4 * land
      frill += -0.44 * coil - 0.52 * drive + 0.55 * after
      tail += V(0.24, 0.10, 0.44) * coil + V(-0.12, 0.13, -0.36) * drive + V(-0.18, 0.06, 0.52) * after
      wings(0.75 * coil, .mantle)
      wings(leap, .high)
      wings(drive, .dart)
      wings(beat(t, 5, 11, 12, 21) * snap, .low)
      wings(0.7 * land, .high)

      switch weapon {
      case .fangs:
        neck += V(-0.62, 0.05, 0.60) * coil + V(0.44, 0.19, -0.18) * drive
        face += V(0.16, 0.08, 0.05) * coil + V(0.13, 0, -0.18) * drive
        // Wide on the way in, shut on the exact frame, then worry it.
        let open = smooth(a, 44, 70) * wait * 0.52 + 0.98 * leap
        jaw += open
        jaw += (-0.29 - jaw) * smooth(b.impact, delay - 1, delay + 1) * (1 - smooth(t, 13, 20)) * (miss ? 0 : 1)
        let worry = beat(t, 2, 4, 9, 13) * (miss ? 0 : 1)
        let wag = sin(t * 0.95) * worry
        face += V(-0.06 * worry, 0.30 * wag, 0.46 * wag)
        bow += 0.21 * wag
        chest.y += 0.09 * wag
        neck += V(-0.27, -0.08, 0.10) * after
        jaw += 0.42 * beat(t, 13, 18, 20, 29)
      case .brow:
        neck += V(-0.38, 0.12, 0.38) * coil + V(0.57, 0.15, -0.02) * drive
        face += V(0.46, 0, 0.05) * coil + V(0.76, 0, 0) * drive
        jaw -= 0.15 * (coil + drive)
        // The skull stops. The shoulders do not.
        neck += V(-0.21, 0.20, 0.32) * shock
        face.x += -0.36 * shock - 0.55 * after
        jaw += 0.30 * after
        shift.z += 0.055 * shock
      case .talons:
        // Rise on the haunches, hook the near claw over the top.
        let hoist = smooth(a, 52, 92) * wait
        let rake = beat(t, -6, 2, 5, 13) * snap * (1 - home)
        keel += V(-0.32, 0.10, -0.05) * hoist + V(0.13, -0.17, 0.08) * rake
        chest += V(-0.13, 0.17, 0.10) * hoist + V(0.05, -0.27, -0.09) * rake
        shift.y += 0.10 * hoist
        shift.z -= 0.06 * hoist
        paw += V(0.09, 0.62, 0.24) * hoist + V(-0.08, 0.50 - 0.44 * smooth(t, -2, 7), 0.62) * rake
        offPaw += V(0.02, 0.33, 0.08) * hoist + V(0, 0.08, 0.17) * rake
        grip += -0.7 * hoist + 0.55 * smooth(t, 0, 7) * rake
        neck += V(-0.15, 0.10, 0.17) * hoist + V(-0.10, 0.12, 0.10) * rake
        face += V(0.15, -0.12, 0.06) * hoist + V(0.12, 0.15, -0.12) * rake
        jaw += 0.24 * hoist + 0.58 * drive
        wings(hoist, .high)
        far.aim(rake, .high)
      }
      if miss {
        chest.y -= 0.18 * drive
        bow -= 0.22 * after
        face.y -= 0.35 * after
      }
    }

    // The stage owns the path through the sky for Fly, Aerial Ace and Wing
    // Attack. Supply the animal: load, three hard beats, a stooping dive,
    // then the flare that arrests a tonne of dragon.
    mutating func soar(_ b: BattleBeat, _ weight: Float, _ lift: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let delay = Self.delay(b)
      let t = h - delay
      let snap = b.missed ? smooth(b.age, 66, 92) : smooth(h, 0, delay)
      let wait = weight * (1 - snap)
      let fly = b.move == .fly
      let air = smooth(lift, 0.02, 0.16)
      let crouch = beat(a, 0, 17, 21, 34) * wait
      let climb = beat(a, 16, 34, fly ? 88 : 62, fly ? 112 : 84) * wait
      let glide = smooth(a, fly ? 88 : 62, fly ? 116 : 86) * wait
      let dive = snap * (1 - smooth(t, 2, 9))
      let flare = b.missed ? beat(b.age, 98, 112, 124, 143) : beat(t, 3, 9, 15, 29)
      let land = beat(h, 27, 31, 32, 37)
      shift.y -= 0.055 * crouch + 0.052 * land
      chest.x += 0.09 * crouch
      tuck = max(tuck, air * (1 - 0.75 * flare))
      let phase = (a - 21) / (fly ? 25 : 21)
      wings(crouch, .high)
      wings(climb * air + climb * (1 - air) * 0.6, .stroke(phase))
      let sail = Wing(0.03 + 0.07 * sin(a * 0.067), 0.16, 0.19, 0.03, 0.05)
      wings(glide * air, sail)
      wings(dive, .dart)
      if !fly {
        // One wing opens at the last instant and scythes through the lane.
        let cut = beat(t, -4, 1, 4, 11)
        lead.aim(cut, Wing(-0.42, -0.04, 0.11, -0.42 + 0.7 * smooth(t, -1, 7), 0.13))
        keel += V(0, -0.34, -0.46) * cut
        face += V(0, 0.09, 0.24) * cut
      }
      wings(flare, .stroke((t - 3) / 14 + 0.62))
      wings(0.55 * land, .mantle)
      keel.x += -0.24 * climb + 0.10 * glide + (fly ? 0.32 : 0.12) * dive - 0.42 * flare * air
      neck += V(0.19, 0.12, -0.09) * climb + V(0.35, 0.16, -0.21) * (glide + dive) + V(-0.18, 0, 0.12) * flare
      face += V(-0.10, 0, 0) * climb + V(0.20, 0.05, 0) * glide + V(0.12, 0, 0) * dive - V(0.12, 0, 0) * flare
      jaw += 0.12 * climb - 0.12 * glide + 0.46 * beat(t, -3, 1, 5, 13)
      frill += 0.10 * climb - 0.55 * (glide + dive) + 0.55 * flare
      tail += V(0, -0.11, 0) * climb + V(0.10, 0.05, 0.1) * glide + V(-0.07, 0.20, 0.32) * flare
      grip += 0.7 * air - 0.9 * flare * air
    }

    // Both forepaws leave together and the ribs come down behind them.
    // The stamps fall on MoveQuake and MoveAvalanche's own cracks.
    mutating func stomp(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide
      let quake = b.move == .earthquake
      let mark: Float = slide ? 46 : quake ? 54 : 84
      let at: Float = slide ? 6 : quake ? 4 : 11
      let hit = smooth(h, at - 4, at)
      let wait = weight * (1 - hit)
      let crouch = beat(a, 2, 15, 18, 29) * wait
      let rear = beat(a, 17, mark - 14, mark - 8, mark) * wait
      let slam = beat(a, mark - 3, mark + 2, mark + 5, mark + 23) * wait
      let again = smooth(a, mark + 24, mark + 58) * wait
      let blow = hit * (1 - smooth(h, at + 3, at + 17))
      let ring = beat(h, at, at + 4, at + 6, at + 17)
      let up = rear + 0.72 * again
      let down = slam + blow
      keel.x += -0.40 * up + 0.05 * down
      shift += V(0, 0.10, -0.08) * up + V(0, -0.062, 0.05) * down - V(0, 0.035, 0) * crouch
      paw += V(0.03, 0.42, 0.10) * up
      offPaw += V(0.03, 0.37, 0.05) * up
      grip += -0.55 * up + 0.9 * down
      chest.x += -0.10 * up + 0.14 * down
      neck += V(-0.12, 0.10, 0.18) * up + V(0.30, 0.06, -0.04) * down
      face += V(-0.12, 0, 0) * up + V(0.24, 0, 0) * down - V(0.22, 0, 0) * ring
      jaw += 0.22 * up + 0.55 * down
      frill += 0.45 * up - 0.40 * down + 0.40 * ring
      tail += V(0.10, 0.02, 0.2) * up + V(-0.1, 0.15, -0.35) * down + V(0.12, 0, 0.35) * ring
      wings(crouch, .mantle)
      wings(up, .high)
      wings(down, .low)
      wings(0.6 * ring, .mantle)
    }

    enum Voice { case breath, roar, gale }

    // Air travels. The ribs swell, a bulge climbs the neck as it folds into
    // an S, the jaw drops last. A breath is one sustained lean; a roar is
    // two shoves with the frill standing; a gale is made by the wings.
    mutating func cast(_ b: BattleBeat, _ weight: Float, _ voice: Voice) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 4, 17))
      let first: Float = voice == .roar ? 76 : b.move == .dragonBreath ? 56 : 64
      let fill = beat(a, 5, first - 24, first - 13, first) * wind
      let push = max(smooth(a, first - 9, first + 3) * (1 - (b.status ? smooth(a, 150, 191) : 0)) * wind,
                     beat(h, 0, 4, 7, 17))
      let kick = beat(a, first - 5, first + 2, first + 5, first + 21) * wind + beat(h, 0, 4, 5, 14)
      let recover = beat(h, 9, 18, 21, 34)
      shift += V(0, 0.018, -0.085) * fill + V(0, -0.040, 0.075) * push
      keel.x += -0.035 * fill + 0.030 * push
      chest.x += -0.12 * fill + 0.07 * push
      neck += V(-0.52, -0.05, 0.34) * fill
      face.x += 0.20 * fill
      grip += 0.55 * push
      tail += V(0.09, 0.08, 0.28) * fill + V(-0.05, 0.05, -0.22) * kick
      neck += V(0.14, 0.10, -0.12) * recover
      face.x += 0.18 * recover
      switch voice {
      case .breath:
        if b.move == .dragonBreath {
          // This fire starts high and close. Breathe it from a tall neck.
          let tall = max(push, 0.6 * fill)
          neck += V(-0.34, -0.06, 0.02) * tall
          chest.x -= 0.20 * tall
          keel.x -= 0.10 * tall
          shift.y += 0.055 * tall
          pace(smooth(a, 3, 22) * weight, smooth(a, 21, 41) * weight, 0.05)
        }
        // The jet recoils: hold it down with the neck, not the feet.
        let throb = push * (0.6 * sin(a * 0.41) + 0.4 * sin(a * 0.67 + 1))
        neck += V(-0.26, 0.02, 0.23) * push + V(-0.10, 0.02, 0.08) * kick
        neck.y += 0.010 * throb
        face += V(0.12 + 0.012 * throb, 0, 0) * push
        jaw += 0.10 * fill + 0.83 * push + 0.12 * kick
        frill += 0.22 * fill - 0.52 * push + 0.03 * throb
        wings(0.72 * fill, .high)
        wings(0.8 * push, Wing(0.16, -0.12, -0.05 + 0.03 * throb, 0.35, -0.08))
      case .roar:
        let next = first + 25
        let hush = beat(a, first + 16, next - 3, next - 1, next + 5) * wind
        let second = beat(a, next, next + 5, next + 9, next + 27) * wind
        let force = max(0, push - 0.45 * hush)
        neck += V(0.02, -0.06, -0.10) * force - V(0.12, 0, 0) * second
        face.x += -0.31 * force - 0.10 * second
        face.y += 0.17 * (second - kick) * push
        jaw += 0.94 * force + 0.10 * (kick + second)
        frill += 0.78 * force + 0.05 * sin(a * 1.1) * force
        shift.z += 0.03 * second
        wings(push, .mantle)
        wings(0.5 * (kick + second), .high)
        tail += V(0.14, 0.15, 0.30) * second
      case .gale:
        // Planted, digging in, two full strokes and the last one held.
        let beatWing = Wing.stroke((a - first + 38) / 34)
        wings(max(fill, push), beatWing)
        wings(beat(h, 0, 5, 8, 21), .low)
        neck += V(0.10, 0.08, -0.05) * push
        jaw += 0.28 * push
        frill += 0.35 * push
        paw.z += 0.03 * push
        shift.y -= 0.018 * push
      }
    }

    // Leer, Focus Energy and the guards are the same animal deciding.
    mutating func pose(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let hold = beat(a, 24, 66, 141, 191) * weight
      let set = beat(a, 6, 24, 30, 52) * weight
      let stamp = beat(a, 46, 58, 60, 70) * weight
      let shut = beat(a, 63, 72, 76, 95) * weight
      switch b.move {
      case .protect, .harden, .defenseCurl, .block, .reflect, .lightScreen, .bide:
        // Bring the wings down as a tent and look out from under them.
        shift.y -= 0.050 * hold
        neck += V(0.18, 0.16, -0.24) * hold
        face += V(0.08, 0.12, 0) * hold
        let tent = Wing(-0.47, -0.55, -0.42, -0.62, 0.12)
        wings(set, .high)
        wings(hold, tent)
        frill -= 0.45 * hold
        grip += 0.8 * hold
        tail += V(0.42, 0, 0.50) * hold
        lead.flex -= 0.12 * shut
        far.flex -= 0.12 * shut
      case .leer:
        // Sink the skull below the shoulders. Wings go up very slowly.
        neck += V(0.42, 0.20, -0.34) * hold
        face += V(0.13, 0.16, 0.10) * hold
        shift += V(0, -0.035, 0.07) * hold
        jaw += 0.18 * beat(a, 88, 106, 122, 146) * weight
        frill += 0.62 * hold
        wings(0.9 * hold, .mantle)
        tail.z += 0.28 * hold
      default:
        // Gather, stamp the near paw, throw the chest out and the head up.
        neck += V(0.24, 0.10, 0) * set + V(-0.30, -0.10, 0.10) * hold
        face += V(0.26, 0, 0) * set + V(-0.24, 0, 0) * hold
        shift.y -= 0.04 * set
        paw += V(0, 0.13, 0.03) * stamp
        chest.x -= 0.10 * hold
        jaw += 0.55 * beat(a, 70, 86, 121, 150) * weight
        frill += 0.40 * hold
        grip += 0.6 * set
        wings(set, .dart)
        wings(hold, .high)
        wings(0.6 * shut, .mantle)
        tail += V(0.1, 0.17, 0.2) * hold
      }
    }

    // MoveSubmerge hides and returns the actor. Dig like a dog, go in nose
    // first with the wings laid flat, and burst out with them open.
    mutating func burrow(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.impact
      let wind = weight * (1 - smooth(h, 0, 4))
      let left = beat(a, 2, 12, 14, 22) * wind
      let right = beat(a, 14, 24, 25, 33) * wind
      let dive = beat(a, 24, 41, 46, 58) * wind
      let clear = beat(h, 2, 7, 13, 24)
      let land = beat(h, 27, 31, 32, 37)
      paw += V(0, 0.12, 0.13) * left - V(0, 0, 0.10) * right
      offPaw += V(0, 0.12, 0.13) * right - V(0, 0, 0.10) * left
      chest += V(0.13, -0.12, 0) * left + V(0.13, 0.12, 0) * right
      neck += V(0.45, 0.22, 0.05) * (0.6 * (left + right) + dive)
      face.x += 0.42 * (left + right) + 0.9 * dive - 0.38 * clear
      keel.x += 0.36 * dive - 0.28 * clear
      jaw += 0.7 * clear
      wings(max(left, right, dive), .dart)
      wings(clear, .high)
      tuck += 0.7 * dive + 0.8 * arc(h, 9, 29)
      shift.y -= 0.05 * land
      tail.y += 0.30 * dive
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Slip the shoulder aside on half a wing beat, claws just clear.
        let slip = beat(b.age, 49, 85, 96, 138)
        let hop = arc(b.age, 49, 84) + 0.8 * arc(b.age, 97, 138)
        travel += V(-0.46, 0, -0.10) * slip
        travel.y += 0.13 * hop
        tuck += 0.7 * hop
        chest.y += 0.20 * slip
        keel.z -= 0.16 * hop
        bow += 0.32 * slip
        face += V(0, -0.20, 0.12) * slip
        wings(0.8 * hop, .high)
        far.aim(slip, .stroke(0.62 + 0.4 * smooth(b.age, 60, 92)))
        frill += 0.4 * slip
        tail += V(0.38, 0.1, -0.3) * slip
        return
      }
      let h = b.impact
      let delay = Self.delay(b)
      let t = (h - delay) * max(1, 29 / (37 - delay))
      let brace = smooth(b.age, 18, 78) * weight * (1 - smooth(t, 0, 4))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      shift += V(0, -0.028, -0.045) * brace + V(0, -0.020, -0.07) * strain
      neck += V(-0.24, 0.06, 0.24) * brace + V(-0.21, -0.05, 0.10) * strain
      face += V(0.08, 0, 0) * brace + V(-0.09, 0.27, 0.16) * strain
      wings(0.55 * brace, .mantle)
      wings(0.6 * strain, .dart)
      grip += 0.6 * max(brace, strain)
      frill -= 0.40 * brace + 0.5 * strain
      tail.z += 0.30 * brace
      if b.status { return }

      let live = b.knockout ? 1 : 1 - smooth(h, 28, 37)
      let hit = beat(t, 0, 2, 4, 11) * live
      let whip = beat(t, 1, 6, 7, 16) * live
      let dig = beat(t, 7, 13, 15, 25) * live
      let plant = beat(t, 23, 28, 29, 36) * live
      let home = b.knockout ? 0 : smooth(t, 17, 30)
      let slide = smooth(t, 0, 12) * (1 - home)
      let hop = arc(t, 17, 30) * (b.knockout ? 0 : 1)
      // The claws plough backwards; ribs, skull and tail arrive in turn.
      travel += V(-0.05, 0, -0.33) * slide
      travel.y += 0.10 * hop
      tuck += 0.55 * hop
      grip += 1.0 * smooth(t, 0, 5) * (1 - smooth(t, 14, 20)) - 0.3 * hop
      shift += V(-0.03, 0.012, -0.10) * hit + V(0, -0.045, 0.05) * dig - V(0, 0.04, 0) * plant
      paw.y += 0.13 * whip
      chest += V(-0.10, 0.17, 0.11) * hit + V(0.11, -0.10, -0.05) * dig
      neck += V(-0.46, -0.16, 0.16) * hit + V(0.32, 0.20, -0.02) * dig
      bow += 0.36 * whip - 0.15 * dig
      face += V(-0.42, 0.52, 0.34) * whip + V(0.32, -0.16, -0.18) * dig
      jaw += 0.62 * whip + 0.10 * dig
      frill += 0.75 * hit - 0.55 * dig
      lead.aim(whip, .high)
      far.aim(whip, Wing(0.14, 0.33, 0.48, -0.16, 0.2))
      wings(0.75 * dig, .low)
      wings(hop, .stroke(0.55 + smooth(t, 17, 30)))
      tail += V(0.26, 0.12, -0.42) * whip + V(-0.24, 0.02, 0.62) * dig
      if b.knockout {
        // Elbows give, the plates hit, the neck pours down after them and
        // the chin bounces once. The far wing is the last thing to settle.
        let fold = smooth(t, 9, 21)
        let pour = smooth(t, 13, 28)
        let drop = smooth(t, 16, 32)
        let bounce = beat(t, 27, 30, 31, 36)
        fallen = fold
        droop = pour * (1 - 0.10 * bounce)
        shift += (V(0.02, -0.074, 0.02) - shift) * fold
        keel += (V(0.005, 0.03, -0.035) - keel) * fold
        chest += (V(0.13, 0.05, -0.03) - chest) * fold
        neck += (V(0.62, 0.52, 0.20) - neck) * pour
        bow += (0.24 - bow) * pour
        face += (V(0.32 - 0.12 * bounce, 0.36, 0.16) - face) * pour
        jaw += (-0.17 + 0.17 * bounce - jaw) * drop
        frill += (-0.62 + 0.2 * bounce - frill) * drop
        lead.aim(smooth(t, 11, 28), .slack)
        far.aim(smooth(t, 15, 36), Wing(-0.80, -0.20, -0.12, 0.30, 0.02))
        paw += (V(0.17, 0, 0.12) - paw) * fold
        offPaw += (V(0.15, 0, 0.02) - offPaw) * fold
        hind += (V(0.13, 0, -0.17) - hind) * fold
        offHind += (V(0.15, 0, -0.11) - offHind) * fold
        grip *= 1 - fold
        tail += (V(0.24, -0.02, 0.45) - tail) * drop
      }
    }

    // Landing the turn, it stamps, opens everything and tells the sky.
    mutating func salute(_ t: Float, _ strength: Float, jump: Bool) {
      let load = beat(t, 0, 10, 12, 20) * strength
      let fly = arc(t, 13, 39) * strength
      let land = beat(t, 35, 41, 43, 53) * strength
      let call = beat(t, jump ? 25 : 16, jump ? 41 : 31, 58, 74) * strength
      let trill = call * sin(t * 0.83)
      if jump { tuck += 0.9 * fly }
      shift.y -= 0.045 * load + 0.052 * land
      keel.x += 0.03 * load - 0.10 * fly
      chest.x += 0.08 * load - 0.10 * call
      neck += V(0.24, 0.12, 0) * load + V(-0.42, -0.22, -0.08) * call
      face += V(0.20, 0, 0) * load + V(-0.60, 0.16, -0.05) * call
      face.z += 0.018 * trill
      jaw += 0.95 * call
      frill += 0.75 * call + 0.05 * trill - 0.4 * load
      grip += 0.7 * land
      wings(load, .mantle)
      if jump { wings(smooth(t, 11, 16) * (1 - smooth(t, 34, 42)) * strength, .stroke((t - 12) / 27 + 0.98)) }
      wings(call, Wing(0.40, 0.16, 0.18 + 0.05 * trill, -0.14, -0.15))
      tail += V(-0.14, 0.18, 0.44) * call + V(0.12, 0, -0.3) * load
    }

    mutating func arrive(_ t: Float) {
      let fall = 1 - smooth(t, -9, 1)
      let land = beat(t, -3, 3, 4, 14)
      let open = beat(t, 1, 11, 16, 36)
      tuck += fall
      travel.y += 0.24 * fall * fall
      shift.y -= 0.055 * land
      keel.x -= 0.14 * fall
      neck += V(-0.22, 0, 0.18) * fall + V(0.28, 0.10, 0) * land - V(0.20, 0.08, 0) * open
      face += V(0.20, 0, 0) * land - V(0.18, 0, 0) * open
      jaw += 0.62 * open
      frill += 0.6 * open
      grip += 0.8 * land - 0.5 * fall
      wings(fall, .high)
      wings(land, .low)
      wings(open, .mantle)
      tail += V(0, 0.14, 0) * fall + V(0.12, 0.1, 0.3) * open
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 45, joints[0].name == "Barrel", joints[6].name == "Jaw",
      joints[13].name == "LWing", joints[29].name == "RWing", joints[44].name == "RTalons"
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
    var rooted = true
    if let b = shot {
      if b.side == side {
        switch b.move {
        case .fly, .wingAttack, .aerialAce:
          rooted = false
          m.soar(b, weight, stage.lift)
        case .dig where !b.missed:
          rooted = false
          m.burrow(b, weight)
        case .earthquake, .magnitude, .rockSlide: m.stomp(b, weight)
        case .bite, .poisonSting, .peck: m.strike(b, weight, .fangs)
        case .cut, .scratch, .furyCutter, .leafBlade, .karateChop, .rockSmash, .armThrust, .focusPunch,
          .pursuit, .lowKick, .doubleKick, .vitalThrow, .pound:
          m.strike(b, weight, .talons)
        case .roar, .growl, .howl, .screech, .supersonic, .yawn: m.cast(b, weight, .roar)
        case .gust, .twister, .sandstorm, .rainDance, .sunnyDay, .hail: m.cast(b, weight, .gale)
        default:
          if b.status { m.pose(b, weight) }
          else if b.ranged { m.cast(b, weight, .breath) }
          else { m.strike(b, weight, .brow) }
        }
        if b.knockout && !b.missed {
          let start: Float = b.move == .absorb ? 67 : 31
          m.salute(b.impact - start, 1 - smooth(cheer, 0, 7), jump: false)
        }
      } else {
        m.defend(b, weight)
      }
    } else if event.inBattle {
      if own && event.sending && event.throwTime >= 52 { m.arrive(event.throwTime - 79) }
      if !own, let t = event.foeThrow, t >= 32 { m.arrive(Float(t - 57)) }
      if !own && finish?.won == false {
        m.wings(0.7, .mantle)
        m.neck.x -= 0.14
        m.frill += 0.3
      }
    }
    if cheer > 0 {
      // MoveFinish turns the winner toward its trainer. Spend that turn in
      // the air, leaving its later dialogue yaw alone.
      m.salute(cheer, 1, jump: true)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let load = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (load - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }
    if !rooted {
      // The stage banks a flier. While paws still touch, stay level.
      let flat = shot?.move == .dig ? 0 : 1 - smooth(stage.lift, 0.04, 0.30)
      stage.tilt *= flat
      stage.yaw = 0
      offset = .zero
    }
    var lip: V?
    if let b = shot, b.side == side, b.move == .dragonBreath, !b.missed {
      // MoveSoar pours its fire from this socket on the unskinned root.
      let c = stage.action.x
      lip = offset + turn(V(stage.tilt, stage.yaw, 0)).act(V(0, 1.116 * (1 - c), 0.832 * (1 + 0.31 * c)))
    }
    return solve(joints, m, -side, stage, offset, lip.map { ($0, weight * smooth(shot?.age ?? 0, 6, 44)
      * (1 - smooth(shot?.impact ?? -1, 9, 32))) })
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

  private static func solve(
    _ j: [RescueJoint], _ motion: Motion, _ near: Float, _ stage: Pose, _ offset: V, _ lip: (V, Float)?
  ) -> [M] {
    let p = motion
    let mirror = V(1, near, near)
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    var q = Array(repeating: Q(angle: 0, axis: y), count: j.count)
    func put(_ i: Int, _ r: Q) {
      q[i] = r
      out[i] = place(j[i].pivot, r, at: point(out[j[i].parent], j[i].pivot))
    }
    let level = V(0, 0, stance) + p.travel * V(near, 1, 1)
    var seat = j[0].pivot + level + p.shift * V(near, 1, 1)
    let keel = turn(p.keel * mirror)
    let ribs = keel * turn(p.chest * mirror)

    // Fore and hind roots with their marks. Settle the ribs until every
    // paw that should be on the ground can reach it with a bent elbow.
    let roots = [21, 25, 37, 41]
    var goals = [V]()
    for (n, i) in roots.enumerated() {
      let s: Float = n < 2 ? 1 : -1
      let lead = s == near, fore = n % 2 == 0
      let step = fore ? (lead ? p.paw : p.offPaw) : (lead ? p.hind : p.offHind)
      goals.append(j[i + 2].pivot + level + step * V(s, 1, 1) + V(0, 0, fore && lead ? 0.035 : fore ? -0.02 : 0))
    }
    func socket(_ n: Int, _ seat: V) -> V {
      let hip = j[roots[n]].pivot
      guard n % 2 == 0 else { return seat + keel.act(hip - j[0].pivot) }
      return seat + keel.act(j[1].pivot - j[0].pivot) + ribs.act(hip - j[1].pivot)
    }
    func links(_ n: Int) -> (V, V) {
      let i = roots[n]
      return (j[i + 1].pivot - j[i].pivot, j[i + 2].pivot - j[i + 1].pivot)
    }
    let grounded = 1 - smooth(p.tuck, 0, 0.4)
    for _ in 0..<3 {
      var sink: Float = 0
      for n in 0..<4 {
        let step = goals[n].y - level.y - j[roots[n] + 2].pivot.y
        let hold = grounded * (1 - smooth(step, 0.02, 0.18))
        let (a, b) = links(n)
        let d = goals[n] - socket(n, seat)
        let reach = (length(a) + length(b)) * 0.985
        let flat = d.x * d.x + d.z * d.z
        let drop = sqrt(max(0.0004, reach * reach - flat))
        sink = max(sink, (-d.y - drop) * hold)
      }
      seat.y -= sink
    }
    let bottom = j.surface.reach(0...1, from: j[0].pivot, toward: keel.inverse.act(-y))
    let depth = level.y + 0.002 - seat.y + bottom
    seat.y += max(0, depth)

    var lead = Q(angle: 0, axis: y)
    func build(_ rise: Float = 0) {
      out[0] = place(j[0].pivot, keel, at: seat)
      q[0] = keel
      put(1, ribs)
      // Each vertebra turns by its own share. The skull is absolute, so a
      // folding neck or a rolling rib cage never drags the eyes along.
      let gaze = p.face * mirror
      let bow = near * p.bow
      let look = gaze.y - 0.4 * bow
      put(2, ribs * turn(V(p.neck.x + 0.55 * rise, 0.30 * look + 0.5 * bow, 0.12 * gaze.z)))
      put(3, q[2] * turn(V(p.neck.y + 0.35 * rise, 0.26 * look, 0.14 * gaze.z)))
      put(4, simd_slerp(q[3] * turn(V(p.neck.z + 0.1 * rise, 0, 0)), turn(gaze), 0.35))
      put(5, turn(gaze) * Q(angle: 0.28 * rise, axis: x))
      lead = q[5]
      put(6, lead * turn(V(max(-0.30, min(0.62, 0.64 * p.jaw)), 0, 0)))
    }
    build()

    // Dragon Breath leaves a fixed socket. Slide the shoulders under it
    // within the reach of planted paws and let the neck stretch the rest.
    if let (target, w) = lip, w > 0 {
      func mouth() -> V {
        (point(out[5], V(0, 636, 1330) / 768) + point(out[6], V(0, 600, 1330) / 768)) * 0.5
      }
      let start = seat
      var swing: Float = 0
      for _ in 0..<7 {
        let nape = point(out[2], j[2].pivot)
        let from = mouth() - nape, to = target - nape
        // Height first: an upright neck gives it, the shoulders give depth.
        let error = to.y - from.y
        swing = max(-0.75, min(0.75, swing - 1.1 * error / max(0.25, from.z)))
        let delta = target - mouth()
        seat.x = start.x + max(-0.05, min(0.05, seat.x - start.x + delta.x))
        seat.z = start.z + max(-0.13, min(0.13, seat.z - start.z + delta.z))
        build(swing)
      }
      let swung = swing * w
      seat = start + (seat - start) * w
      build(swung)
    }

    // The neck pours until the chin finds the grass, and stops there.
    if p.fallen > 0 {
      for _ in 0..<5 {
        let low = j.surface.low(out, 6...6) - 0.006
        let turn = low > 0 ? low * p.droop : low
        guard abs(turn) > 0.0005 else { break }
        let arm = point(out[5], j[5].pivot) - point(out[2], j[2].pivot)
        let drop = Q(angle: max(-0.3, min(0.3, turn / max(0.22, hypot(arm.x, arm.z)))), axis: x)
        let trunk = out[1]
        for (k, share) in [(2, Float(0.55)), (3, 0.85), (4, 1), (5, 0)] {
          q[k] = simd_slerp(Q(angle: 0, axis: y), drop, share) * q[k]
          out[k] = place(j[k].pivot, q[k], at: point(k == 2 ? trunk : out[k - 1], j[k].pivot))
        }
        put(6, q[6])
      }
    }

    // The tail ignores body pitch. Lay each link along the lane, spread a
    // swing down it with a delay, and lift any ring that would dig in.
    let sweep = near * p.tail.x, hook = near * p.tail.z
    let carry = near * p.keel.y * 0.6
    let radius: [Float] = [118, 98, 78, 58, 38, 18]
    for k in 0..<6 {
      let i = 7 + k, u = Float(k) / 5
      let yaw = carry + sweep * (0.5 + 0.9 * u) + hook * u * (1.25 * u - 0.15)
      let pitch = p.tail.y * (0.5 + 1.5 * u) - 0.05 * p.keel.x
      let from = point(out[j[i].parent], j[i].pivot)
      let next = k < 5 ? j[i + 1].pivot : j.surface.end(i, from: j[i].pivot)
      let span = max(0.001, length(next - j[i].pivot))
      let low = (k < 5 ? radius[k + 1] : 9) / 768 + 0.004
      let dip = asin(max(-0.95, min(0.95, (low - from.y) / span)))
      put(i, turn(V(max(pitch, dip), yaw, 0)))
    }

    for i in [13, 29] {
      let s: Float = i == 13 ? 1 : -1
      let w = s == near ? p.lead : p.far
      let root = ribs * Q(angle: s * w.sweep, axis: y) * Q(angle: s * w.lift, axis: z) * Q(angle: w.twist, axis: x)
      put(i, root)
      // Hinge the hand across the blade, along its own chord.
      let chord = normalize(V(s * 0.12, 0.10, 1))
      func bend(_ a: Float) -> Q { Q(angle: s * a, axis: chord) }
      put(i + 1, root * bend(w.flex))
      put(i + 2, q[i + 1] * bend(0.75 * w.skin))
      put(i + 3, q[i + 1] * bend(0.62 * w.skin) * Q(angle: -s * 0.10 * w.sweep, axis: y))
      put(i + 4, q[i + 1] * bend(0.55 * w.skin - 0.18 * w.flex) * Q(angle: s * 0.08 * w.sweep, axis: y))
      // Six spines stand like a cat's ears: up and forward, or flat back.
      for k in 0...2 {
        let c = i + 5 + k
        let fan = Float(1 - k)
        let open = max(-0.8, min(1, p.frill))
        put(c, lead * Q(angle: -s * 0.34 * open, axis: y) * Q(angle: s * 0.15 * fan * open, axis: z))
      }
    }
    if p.fallen > 0 { rest(j, p.fallen, &out, &q) }

    for n in 0..<4 {
      let i = roots[n]
      let s: Float = n < 2 ? 1 : -1
      let fore = n % 2 == 0
      let (a, b) = links(n)
      let hip = point(out[j[i].parent], j[i].pivot)
      let body = fore ? ribs : keel
      let tuck = min(1, max(0, p.tuck))
      let folded = hip + body.act(V(s * 0.115, -0.185, fore ? -0.13 : -0.20))
      var goal = goals[n] + (folded - goals[n]) * tuck
      goal.y = max(goal.y, level.y + j[i + 2].pivot.y * (1 - 0.4 * tuck))
      let d = goal - hip
      let long = length(a), short = length(b)
      let reach = min((long + short) * 0.995, max(abs(long - short) + 0.02, length(d)))
      let axis = normalize(d)
      // Elbows out, like the bind. Folded legs trail them aft instead.
      let pole = V(s, 0.35, (fore ? -0.15 : 0.10) - 0.4 * tuck)
      let out2 = normalize(pole - axis * dot(pole, axis))
      let run = (long * long - short * short + reach * reach) / (2 * reach)
      let knee = axis * run + out2 * sqrt(max(0, long * long - run * run))
      let upper = Q(from: normalize(a), to: normalize(knee))
      let lower = Q(from: normalize(b), to: normalize(axis * reach - knee))
      q[i] = upper
      out[i] = place(j[i].pivot, upper, at: hip)
      put(i + 1, lower)
      let height = goal.y - level.y - j[i + 2].pivot.y
      let limp = max(tuck, smooth(height, 0.02, 0.22) * 0.75)
      let yaw = p.keel.y * near * 0.5
      put(i + 2, turn(V(0.95 * limp, yaw * (1 - tuck), -s * 0.10 * limp)))
      // A gripping toe presses its point down. An open one reaches.
      let curl = max(-0.7, min(1, p.grip))
      let press = limp > 0.1 ? 0.55 * curl : 0.10 * max(0, curl)
      put(i + 3, q[i + 2] * turn(V(press + 0.18 * limp, 0, 0)))
    }

    // Field tilts and yaws about the floor after skinning. Undo both, and
    // the travel written for the small rescue actors.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let frame = place(offset, undo, at: .zero)
    for i in out.indices { out[i] = frame * out[i] }
    return out
  }

  // A dead wing sags until its rim finds the grass, wherever the shoulder
  // Use the current wing skin, including the blend where the horns meet.
  private static func rest(_ j: [RescueJoint], _ weight: Float, _ out: inout [M], _ q: inout [Q]) {
    for i in [13, 29] {
      let s: Float = i == 13 ? 1 : -1
      let socket = point(out[i], j[i].pivot)
      let roll = j.surface.wingAngle(out, (i + 2)...(i + 4), at: socket, side: s, clearance: 0.012)
      guard roll > 0 else { continue }
      let lift = place(socket, Q(angle: s * roll, axis: z), at: socket)
      for k in 0...4 { out[i + k] = lift * out[i + k] }
    }
  }
}
