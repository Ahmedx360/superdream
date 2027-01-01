import simd

// Aggron, regular dex 384. Pose the body in the battle lane, +Z toward the
// opponent. "Lead" is the camera-side claw. Reflect the acting, not the bind.
enum AggronRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rest = Q(angle: 0, axis: y)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: y) * Q(angle: v.x, axis: x) * Q(angle: v.z, axis: z)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Azimuth from the outside and elevation for each link. The wrist curls
  // after the elbow has stopped, then the three hooks close in succession.
  private struct Claw {
    var upper, lower: SIMD2<Float>
    var wrist: Float
    var grip: Float

    init(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ e: Float, _ f: Float) {
      upper = SIMD2(a, b)
      lower = SIMD2(c, d)
      wrist = e
      grip = f
    }

    mutating func aim(_ w: Float, _ target: Claw) {
      upper += w * (target.upper - upper)
      lower += w * (target.lower - lower)
      wrist += w * (target.wrist - wrist)
      grip += w * (target.grip - grip)
    }

    static let open = Claw(-0.47, -0.54, 0.56, -0.46, 0.11, 0.04)
    static let guardUp = Claw(0.69, -0.74, 1.97, 0.51, 0.27, 0.88)
    static let trail = Claw(-0.84, -0.74, -0.24, -0.99, 0.21, 0.44)
    static let hammer = Claw(0.15, 0.38, 1.28, 0.97, 0.23, 1)
  }

  private struct Motion {
    var shift = V.zero
    var pelvis = V(0.036, 0, 0)
    var chest = V(0.048, -0.085, 0)
    var face = V(-0.13, 0.043, 0)
    var jaw: Float = 0.026
    var lids: Float = 0
    var plates: Float = 0
    var lead = Claw(0.39, -1.07, 1.41, -0.46, 0.25, 0.38)
    var far = Claw(-0.06, -1.10, 1.12, -0.77, 0.19, 0.56)
    var tail = V.zero  // sweep, lift, trailing bend
    var heading: Float = 0
    var travel = V.zero
    var step = V.zero
    var rear = V.zero
    var tuck: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick) / 60
      let breath = sin(t * 2.31 - 0.53)
      let exhale = sin(t * 2.31 - 1.39)
      let rock = sin(t * 1.19)
      let f = Float(tick % 493)
      // Sight along the horn, pause to listen, then ratchet the head back
      // over the breastplate. A scrape of the leading claws answers it.
      let listen = beat(f, 84, 111, 155, 193) * quiet
      let check = beat(f, 141, 155, 163, 180) * quiet
      let scrape = beat(f, 292, 336, 348, 375) * quiet
      let close = beat(f, 332, 342, 365, 399) * quiet
      let blink = beat(f, 71, 75, 77, 83) + beat(f, 249, 253, 255, 262)
      lids = max(quiet * (blink + beat(f, 265, 268, 269, 275)), 0.36 * check)
      shift = V(0.033 * rock - 0.051 * scrape, -0.027 + 0.017 * breath, 0.013 * exhale)
      pelvis.y = 0.031 * rock
      chest += V(-0.039 * breath, 0.041 * rock + 0.14 * listen, 0.047 * scrape)
      face += V(-0.054 * exhale - 0.12 * listen + 0.18 * check, 0.27 * listen, -0.12 * listen)
      face += V(0.08 * scrape, -0.048 * rock, 0.035 * exhale)
      jaw += 0.016 * exhale + 0.081 * listen - 0.042 * check
      plates = 0.035 * exhale - 0.057 * check
      lead.lower.y += 0.066 * exhale + 0.53 * scrape
      lead.lower.x += 0.29 * scrape
      lead.wrist += 0.22 * close - 0.16 * scrape
      lead.grip += 0.81 * close - 0.28 * scrape
      far.lower.y += 0.094 * breath + 0.27 * listen
      far.upper.x -= 0.23 * scrape
      tail = V(0.18 * sin(1.1 * t), 0.019 * breath, 0.24 * sin(1.1 * t - 1.34))
      tail += V(-0.23 * listen, 0.071 * scrape, 0.27 * check)
    }

    // Split the advance between two planted marks. During the transfer one
    // ankle stays on the old mark until the other has taken the weight.
    mutating func advance(_ a: Float, _ b: Float, _ distance: Float) {
      travel.z += distance * (a + b) * 0.5
      let stride = distance * (a - b) * 0.5
      step.z += stride
      rear.z -= stride
      step.y += 0.43 * a * (1 - a)
      rear.y += 0.32 * b * (1 - b)
    }

    // Strike delays are measured from the display impact clock. In
    // particular MoveFacade spends six ticks bringing the horns forward.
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

    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let hammer = b.move == .rockSmash || b.move == .pound
      let slash = b.move == .cut || b.move == .furyCutter || b.move == .scratch
      let shoulder = b.move == .facade || b.move == .strength
      let horns = b.move == .headbutt || b.move == .tackle || b.move == .bite
      let miss = b.missed
      let delay = Self.delay(b)
      let raw = b.impact - delay
      let t = miss ? b.age - 92 : raw * max(1, 28 / (37 - delay))
      let speed: Float = b.move == .pound ? 4 : b.move == .tackle && b.side < 0 ? 5 : 3
      let snap = miss ? smooth(b.age, 69, 92) : smooth(b.contact ?? 0, 0, max(speed, delay))
      let wait = weight * (1 - snap)
      let stay = miss ? weight : 1 - smooth(t, 4, 20)
      let drive = snap * stay
      let fly = 4 * snap * (1 - snap)
      let recoil = miss ? arc(b.age, 97, 144) : arc(t, 4, 20) * snap
      let check = miss ? 0 : beat(t, 0, 3, 4, 11)
      let land = miss ? beat(b.age, 132, 138, 139, 144) : beat(t, 17, 21, 22, 28)
      let settle = 1 - smooth(b.impact, 28, 37)
      let bow = beat(a, 3, 22, 25, 42) * wait
      let draw = smooth(a, 24, 57) * wait
      let tense = smooth(a, 46, 72) * wait
      // The jab of the muzzle is arrested first. Hips pile up behind it,
      // shoulders go past, all that weight then comes down on the heels.
      let follow = beat(t, 1, 6, 7, 15) * (miss ? weight : 1)
      let drag = beat(t, 6, 13, 15, 26) * settle
      let reach: Float = horns ? 0.83 : shoulder ? 0.98 : hammer ? 1.08 : 0.94
      let stride: Float = b.move == .headbutt ? 0 : hammer ? 0.41 : 0.48
      let start: Float = b.move == .tackle ? 87 : 26
      let finish: Float = b.move == .tackle ? 158 : 67
      let split = (start + finish) * 0.5
      if stride > 0 {
        advance(smooth(a, start, split) * wait, smooth(a, split, finish) * wait, stride)
      }
      travel.z += reach * drive
      travel.y += (hammer ? 0.32 : 0.15) * fly + 0.18 * recoil
      tuck += 0.68 * fly + 0.61 * recoil
      shift += V(-0.055, -0.093, 0.058) * bow + V(0.035, 0.031, -0.106) * draw
      shift += V(-0.048, -0.095, 0.027) * tense + V(0, -0.079, 0.11) * drive
      shift.z += 0.048 * check
      shift.y -= 0.04 * check + 0.091 * land
      pelvis += V(0.068 * drive, 0.084 * tense - 0.086 * drive, 0)
      chest += V(0.21, -0.12, 0.041) * bow + V(-0.21, 0.13, -0.06) * draw
      chest += V(0.19, 0, 0) * tense + V(0.33, -0.13, 0) * drive
      chest.x += 0.079 * follow - 0.21 * recoil + 0.19 * land
      face.x += 0.24 * bow - 0.18 * draw + 0.16 * tense + 0.16 * land
      face.z += 0.11 * tense - 0.09 * drive
      lids = max(lids, 0.36 * tense + 0.52 * drive, 0.8 * check)
      plates += 0.095 * fly - 0.093 * check + 0.075 * land
      tail += V(0.17, 0.08, -0.35) * draw + V(-0.21, 0.16, -0.09) * follow
      tail += V(-0.07, 0.03, 0.48) * drag + V(0.14, 0.1, 0) * land

      if horns {
        // Lower the nasal blade between the two horns. The gauntlets drag
        // behind the charge and swing past the ribs on the rebound.
        let bite = b.move == .bite
        face.x += (bite ? 0.06 : 0.42) * drive - 0.13 * check - 0.19 * recoil
        chest.x += 0.095 * drive
        jaw += (bite ? 0.41 : 0.086) * draw + 0.21 * recoil
        lead.aim(draw, .guardUp)
        lead.aim(drive, .trail)
        far.aim(draw + drive, .trail)
        lead.aim(drag, .open)
        far.aim(drag, .guardUp)
      } else if shoulder {
        let heave = b.move == .strength ? beat(t, 1, 4, 5, 10) : 0
        chest += V(0.04, 0.39, 0.08) * draw + V(-0.11, -0.61, -0.15) * drive
        face += V(-0.19 * heave + 0.18 * drive, -0.29 * drive, 0.17 * drive)
        jaw += 0.23 * drive
        lead.aim(draw, .open)
        lead.aim(drive, Claw(1.03, -0.65, 2.17, 0.16, 0.42, 1))
        far.aim(draw, .guardUp)
        far.aim(drive, .trail)
        lead.aim(heave, Claw(1.17, -0.22, 1.72, 0.56, 0.02, 0.17))
      } else {
        // Rock Smash drops a closed fist from above the crest. Cut opens
        // all three claws and takes a diagonal across the opposite knee.
        let high = hammer ? draw : 0
        chest += V(-0.059 * high, 0.44 * draw - 0.47 * drive, 0.17 * draw - 0.14 * follow)
        face += V(0.09 * drive, -0.18 * drive + 0.14 * draw, -0.096 * draw)
        tail.x += 0.31 * draw - 0.27 * drive
        jaw += 0.19 * drive + 0.08 * check
        lead.aim(draw, slash ? .open : Claw(-0.45, -0.78, 1.02, 0.31, 0.12, 1))
        lead.aim(high, .hammer)
        far.aim(draw, .guardUp)
        far.aim(drive, .trail)
        let pitch: Float = hammer ? -0.28 : slash ? 0.13 : 0.28
        lead.aim(drive, Claw(1.08, pitch - 0.29, 1.43, pitch, 0.05, slash ? 0.02 : 1))
        lead.aim(follow, Claw(1.27, -0.62, slash ? 2.04 : 1.71, -0.32, 0.21, 0.79))
        lead.aim(drag, .guardUp)
      }
      if miss {
        chest += V(0.15, -0.36, -0.14) * drive
        face.y -= 0.36 * drive
        lead.aim(follow, .open)
      }
    }


    // Dig uses MoveSubmerge's hide and reveal. Two alternating scoops
    // clear the lip before the helmet dives and the tail folds over it.
    mutating func burrow(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.impact
      let wind = weight * (1 - smooth(h, 0, 4))
      let left = beat(a, 2, 13, 15, 23) * wind
      let right = beat(a, 14, 24, 25, 33) * wind
      let dive = beat(a, 24, 41, 46, 58) * wind
      let clear = beat(h, 2, 7, 9, 16)
      let land = beat(h, 28, 31, 32, 37)
      let turn = beat(h, 8, 14, 16, 26)
      shift.y -= 0.086 * (left + right) + 0.11 * land
      chest += V(0.29, -0.34, -0.18) * left + V(0.31, 0.39, 0.19) * right
      chest.x += 0.82 * dive - 0.23 * clear + 0.26 * turn + 0.18 * land
      pelvis.x += 0.54 * dive
      face.x += 1.02 * dive - 0.38 * clear + 0.13 * turn
      face.y += 0.18 * (right - left) - 0.29 * turn
      lids = max(lids, dive, 0.81 * land)
      jaw += 0.24 * clear
      let rake = Claw(0.92, -0.97, 1.37, -0.68, 0.16, 0.17)
      lead.aim(left, rake)
      far.aim(right, rake)
      lead.aim(dive + clear, .trail)
      far.aim(dive + clear, .trail)
      lead.aim(turn, .open)
      tail += V(0.15, 0.57, 0.13) * dive + V(-0.21, 0.21, 0.35) * turn
      tuck += 0.61 * dive + 0.76 * arc(h, 9, 31)
    }

    mutating func fault(_ b: BattleBeat, _ weight: Float) {
      // Break the ground on the prescribed stamp, then hold the loaded
      // tail above the crack until the damage cue permits the second blow.
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide
      let quake = b.move == .earthquake
      let stamp: Float = slide ? 46 : quake ? 54 : 84
      let at: Float = slide ? 6 : quake ? 4 : 3
      let launch = smooth(h, 0, at)
      let wait = weight * (1 - launch)
      let crouch = beat(a, 2, 19, 22, 32) * wait
      let takeoff: Float = slide || quake ? 24 : 66
      let progress = smooth(a, takeoff, stamp) * weight
      let jump = arc(a, takeoff, stamp) * wait
      let crush = beat(a, stamp - 4, stamp + 2, stamp + 5, stamp + 18) * wait
      let hold = smooth(a, stamp + 2, stamp + 34) * wait
      let strike = launch * (1 - smooth(h, at + 2, 19))
      let echo = quake || slide ? 0 : beat(h, 7, 11, 13, 18)
      let ring = beat(h, at + 1, at + 5, at + 6, 21)
      let plant = beat(h, 21, 28, 29, 37)
      let home = smooth(h, 14, 27)
      if !slide && !quake {
        step.y += 0.16 * arc(a, 15, 28) * wait
        rear.y += 0.19 * arc(a, 39, 55) * wait
        let roll = (beat(a, 9, 17, 26, 38) - beat(a, 33, 41, 53, 62)) * wait
        shift.x -= 0.114 * roll
        chest.z += 0.14 * roll
      }
      let transfer = progress * (1 - launch) + launch * (1 - home)
      travel.z += 0.24 * transfer
      // A result can interrupt the windup before takeoff. Carry the pads
      // clear on that shortened step and on an unconfirmed retreat too.
      travel.y += max((slide ? 0.24 : 0.37) * jump, 0.34 * transfer * (1 - transfer))
      travel.y += 0.066 * arc(h, 14, 27)
      tuck += 0.9 * jump + 0.38 * arc(h, 14, 27)
      let press = crouch + crush + 0.7 * strike + 0.41 * echo + 0.64 * plant
      shift.y += 0.063 * jump - 0.12 * press
      shift.z += 0.084 * strike - 0.083 * crouch
      chest += V(0.18, 0.29, 0.055) * crouch + V(-0.24, 0.24, -0.081) * jump
      chest += V(0.31, -0.11, 0) * crush + V(-0.12, 0.28, 0.12) * hold
      chest += V(0.32, -0.31, -0.12) * strike + V(0.16, 0.09, 0) * echo
      chest.x += 0.11 * plant
      face.x += 0.27 * press - 0.18 * jump - (slide ? 0.38 : 0.04) * hold
      face.y += 0.17 * hold - 0.16 * strike
      jaw += 0.18 * jump + 0.27 * strike + 0.09 * hold
      lids = max(lids, 0.76 * crush, 0.42 * strike, 0.35 * hold)
      lead.aim(jump, .hammer)
      far.aim(jump, .open)
      lead.aim(hold, slide ? .hammer : .guardUp)
      far.aim(hold, .trail)
      let slam = Claw(0.55, -1, 1.51, -0.39, 0.11, 0.92)
      lead.aim(crush + strike, slam)
      far.aim(crush + strike, slide ? .guardUp : slam)
      plates += 0.091 * crush + 0.084 * ring
      tail += V(0.19, 0.21, -0.16) * jump + V(-0.24, slide ? 0.13 : 0.37, 0.41) * hold
      tail += V(0.12, -0.06, -0.24) * strike + V(0.15, 0.072, -0.19) * ring
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 0, 10))
      let dip = beat(a, 4, 28, 32, 52) * wind
      let brace = smooth(a, 28, 64) * wind
      let thrust = beat(h, 0, 5, 7, 16)
      let back = beat(h, 6, 13, 15, 28)
      let plant = beat(h, 22, 29, 30, 37)
      shift.y -= 0.083 * dip + 0.061 * plant
      chest.x += 0.17 * dip + 0.14 * plant
      face.x += 0.13 * dip
      switch b.move {
      case .protect, .harden, .defenseCurl, .bulkUp, .block:
        let lock = beat(a, 34, 70, 141, 191) * weight
        let clank = beat(a, 67, 81, 86, 107) * weight
        let shield = b.move == .protect || b.move == .block
        shift += V(0, -0.078, 0.064) * lock
        chest += V(0.18 * lock - 0.19 * clank, -0.19 * lock, 0)
        face.x += 0.15 * lock - 0.12 * clank
        lids = max(lids, 0.41 * lock + 0.49 * clank)
        tail += V(0.18, 0.091, -0.23) * lock
        lead.aim(dip, .open)
        far.aim(dip, .open)
        let bar = Claw(1.08, -0.53, 2.39, 0.74, 0.34, 1)
        lead.aim(lock, bar)
        far.aim(lock, Claw(0.97, -0.81, 2.49, 0.39, 0.34, 1))
        if shield {
          let push = beat(a, 71, 90, 133, 177) * weight
          let wall = Claw(1.02, -0.37, 1.89, 0.23, 0.05, 0.03)
          lead.aim(push, wall)
          far.aim(push, wall)
        }
      case .rockTomb, .rockThrow:
        let tomb = b.move == .rockTomb
        let heave = smooth(a, tomb ? 106 : 70, tomb ? 149 : 109)
        let force = b.force * wind
        let hoist = force * (1 - heave)
        let cast = force * heave + thrust
        shift.z += 0.094 * cast - 0.062 * hoist
        chest += V(-0.19, 0.41, 0.11) * hoist + V(0.29, -0.31, -0.086) * cast
        face.x += 0.15 * cast - 0.32 * hoist
        jaw += 0.23 * cast
        lead.aim(hoist, .hammer)
        far.aim(hoist, tomb ? .hammer : .guardUp)
        let release = Claw(1.05, -0.25, 1.57, 0.16, 0.086, 0.01)
        lead.aim(cast, release)
        far.aim(cast, tomb ? release : .trail)
        tail += V(0.24, 0.14, -0.47) * cast
      case .leer:
        let sight = b.force * wind
        shift.z += 0.089 * sight
        face += V(0.17, 0.21, -0.12) * sight
        chest.y += 0.19 * sight
        jaw *= 1 - sight
        lids = max(lids, 0.51 * sight)
        lead.aim(sight, .trail)
        tail.z -= 0.31 * sight
      case .sandstorm:
        // Whip the banded tail all the way through the dust. Change
        // facing only on the two skips, arrest the tip after the hips.
        let sweep = smooth(a, 36, 61) - smooth(a, 151, 177)
        let skip = arc(a, 36, 61) + arc(a, 151, 177)
        heading = 2.71 * sweep * weight
        tuck += 0.73 * skip * weight
        travel.y += 0.19 * skip * weight
        let lash = (beat(a, 39, 61, 63, 86) - beat(a, 88, 118, 120, 148)) * weight
        face.y -= 0.43 * sweep * weight
        chest.y -= 0.28 * lash
        tail += V(0.65, 0.14, -0.37) * sweep * weight + V(0.33, 0.08, 0.56) * lash
        lead.aim(sweep * weight, .open)
        far.aim(sweep * weight, .guardUp)
      default:
        // Roar has two distinct expulsions. Screech rings on a shorter
        // interval. For breath attacks aim down the lane under the visor.
        let roar = b.move == .roar || b.move == .growl || b.move == .howl
        let scream = b.move == .screech
        let voice = roar || scream
        let first: Float = roar ? 78 : scream ? 76 : b.move == .dragonBreath ? 56 : 64
        let inhale = beat(a, 22, first - 19, first - 14, first) * wind
        let bark = beat(a, first - 9, first, first + 2, first + 12) * wind
        let next = first + (roar ? 20 : 13)
        let again = voice ? beat(a, next - 8, next, next + 3, next + 24) * wind : 0
        let push = voice ? beat(a, first - 12, first, 121, 163) * wind : min(1, brace + thrust)
        let kick = bark + 0.82 * again + thrust
        let vibrato = scream ? sin((a - first) * 0.63) * push : 0
        let swallow = voice ? beat(a, 143, 167, 171, 194) * wind : back
        shift += V(0, 0.058, -0.094) * inhale + V(0, -0.057, 0.097) * kick
        chest.x += -0.26 * inhale + 0.23 * kick - 0.14 * back
        chest.y += 0.17 * inhale - 0.13 * bark + 0.11 * again
        face.x += -0.27 * inhale + (roar ? -0.33 : 0.085) * push + 0.12 * kick
        face.x += 0.114 * swallow - 0.16 * back
        face.y += 0.17 * (bark - again) + 0.035 * vibrato
        jaw += 0.13 * inhale + 0.27 * push + 0.19 * kick + 0.045 * vibrato
        lids = max(lids, 0.32 * push + 0.16 * kick, 0.54 * swallow)
        plates += 0.095 * kick - 0.061 * inhale + 0.016 * vibrato
        lead.aim(inhale, .guardUp)
        far.aim(inhale, .guardUp)
        lead.aim(push, .open)
        far.aim(push, .trail)
        lead.lower.y += 0.34 * bark - 0.18 * again
        far.lower.x += 0.49 * again
        tail += V(-0.17, 0.079, 0.38) * push + V(0.09, 0.093, -0.37) * kick
      }
    }


    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      let a = b.age
      if b.missed {
        let dodge = beat(a, 49, 85, 96, 138)
        let skip = arc(a, 49, 85) + arc(a, 96, 138)
        travel += V(-0.45, 0, -0.11) * dodge
        travel.y += 0.105 * skip
        tuck = 0.52 * skip
        chest += V(-0.22, 0.46, -0.13) * dodge
        face.y += 0.24 * dodge
        lead.aim(dodge, .guardUp)
        tail += V(-0.21, 0.077, 0.32) * dodge
        return
      }
      let h = b.impact
      let delay = Self.delay(b)
      let t = (h - delay) * max(1, 29 / (37 - delay))
      let block = smooth(a, 21, 79) * weight * (1 - smooth(t, 0, 5))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      let guardWeight = (b.status ? 0.39 : 0.83) * block
      let up = b.move == .rockSlide || b.move == .rockTomb || b.move == .fly
      shift.y -= 0.048 * guardWeight
      shift.z -= 0.081 * strain
      chest += V(0.12, -0.19, -0.07) * guardWeight
      face.x += (up ? -0.39 : 0.1) * block
      chest.x -= 0.22 * strain
      face += V(-0.12, 0.21, 0.14) * strain
      lids = max(lids, 0.26 * guardWeight, 0.67 * strain)
      lead.aim(guardWeight, .guardUp)
      far.aim(0.62 * guardWeight, .guardUp)
      tail.z += 0.29 * block
      if b.status { return }

      // The blow stops at the chest. The jaw, loose neck plates and the
      // mass of the tail catch up in that order. Shorten late recoveries.
      let down = up || b.move == .rockSmash || b.move == .pound || b.move == .vitalThrow
      let fast = b.move == .doubleKick && !b.knockout ? beat(h, 7, 10, 11, 17) : 0
      let live = b.knockout ? 1 : 1 - smooth(h, 27, 37)
      let hit = (beat(t, 0, 3, 4, 11) + 0.59 * fast) * live
      let whip = beat(t, 1, 6, 7, 15) * live
      let catchFoot = beat(t, 9, 14, 15, 23) * live
      let land = beat(t, 23, 28, 29, 36) * live
      let home = b.knockout ? 0 : smooth(t, 16, 29)
      let slip = smooth(t, 1, 13) * (1 - home)
      let hop = arc(t, 1, 13)
      travel += V(-0.091, 0, down ? -0.29 : -0.44) * slip
      travel.y += (down ? 0.068 : 0.18) * hop + 0.46 * home * (1 - home)
      tuck += 0.61 * hop + 1.51 * home * (1 - home)
      shift += V(-0.063, down ? -0.075 : 0.034, -0.064) * hit
      shift.y -= 0.09 * catchFoot + 0.058 * land
      chest += V(down ? 0.28 : -0.39, 0.34, 0.18) * hit + V(0.24, -0.24, -0.13) * catchFoot
      face += V(down ? 0.43 : -0.41, 0.37, 0.25) * whip + V(0.31, -0.12, -0.14) * catchFoot
      plates += 0.14 * hit - 0.17 * whip + 0.085 * catchFoot
      lids = max(lids, beat(t, 0, 2, 8, 21) * live, fast)
      jaw += 0.39 * whip + 0.13 * fast
      lead.aim(whip, .open)
      far.aim(whip, .trail)
      lead.aim(catchFoot, .trail)
      far.aim(catchFoot, .guardUp)
      tail += V(0.34, 0.16, -0.19) * whip + V(-0.22, 0.07, 0.57) * catchFoot
      tail.z -= 0.24 * land
      if b.knockout {
        // The cylinder stops on the bent leg. The helmet keeps going,
        // bounces once, then hangs low between the slack claws.
        let fold = smooth(t, 8, 22)
        let drop = smooth(t, 13, 28)
        let clunk = beat(t, 21, 26, 27, 37)
        shift += (V(0.041, -0.156, 0.072) - shift) * fold
        pelvis += (V(0.18, -0.04, 0.042) - pelvis) * fold
        chest += (V(0.84 + 0.061 * clunk, -0.16, -0.12) - chest) * fold
        face += (V(1.12 + 0.13 * clunk, -0.19, -0.15) - face) * drop
        jaw += (0.08 - jaw) * drop
        plates += (0.11 * clunk - plates) * drop
        lids = max(lids, smooth(t, 6, 11))
        lead.aim(fold, Claw(0.72, -0.61, 1.27, -0.46, 0.07, 0.04))
        far.aim(fold, Claw(0.31, -0.56, 0.96, -0.49, 0.08, 0.07))
        tail += (V(-0.29, 0.064 * clunk, 0.41) - tail) * drop
      }
    }

    mutating func salute(_ t: Float, _ strength: Float, jump: Bool) {
      let load = beat(t, 0, 11, 13, 21) * strength
      let rise = beat(t, 12, 25, 30, 46) * strength
      let call = beat(t, 19, 29, 34, 52) * strength
      let land = beat(t, 35, 41, 43, 54) * strength
      let nod = beat(t, 43, 51, 53, 61) * strength
      if jump { tuck += 0.94 * arc(t, 13, 39) * strength }
      shift.y += 0.094 * rise - 0.11 * load - 0.11 * land
      chest += V(0.18, 0.23, 0) * load + V(-0.24, -0.17, 0.14) * rise
      chest.x += 0.17 * land
      face += V(-0.44, 0.21, -0.15) * call + V(0.26, -0.16, 0) * nod
      jaw += 0.47 * call
      lids = max(lids, 0.48 * call, 0.74 * land)
      plates += 0.097 * land
      lead.aim(load, .guardUp)
      far.aim(load, .guardUp)
      lead.aim(rise, Claw(0.22, 0.56, 0.41, 1.14, 0.16, 0.04))
      far.aim(call, .open)
      lead.aim(nod, .guardUp)
      tail += V(-0.31, 0.17, 0.22) * rise + V(0.21, 0.084, -0.44) * land
    }

    mutating func arrive(_ t: Float) {
      let fall = 1 - smooth(t, -14, 0)
      let catchFoot = beat(t, -5, 1, 2, 7)
      tuck += 0.82 * fall
      shift.y -= 0.116 * catchFoot
      chest.x += 0.24 * catchFoot - 0.12 * fall
      face.x += 0.21 * beat(t, -2, 3, 3, 7)
      lids = max(lids, 0.89 * catchFoot)
      lead.aim(fall, .open)
      far.aim(fall, .open)
      tail.y += 0.14 * catchFoot
    }

  }

  // The articulated leg sits inside a rigid steel cylinder. Solve at the
  // exported knee, then carry the cylinder on the bisector of the two links.
  private static func legs(_ j: [RescueJoint], _ p: Motion, _ near: Float, _ q: inout [Q]) -> V {
    let sole: Float = 169 / 768
    var hip = j[0].pivot + p.shift * V(near, 1, 1) - V(0, sole, 0.49)
    var targets = [V]()
    for i in 0...1 {
      let k = 1 + 7 * i
      let s: Float = i == 0 ? 1 : -1
      let front = s == near
      let ankle = j[k + 2].pivot
      let socket = q[0].act(j[k].pivot - j[0].pivot)
      let sign: Float = front ? 1 : -1
      var goal = ankle - V(-0.016 * s, sole, 0.49 - 0.082 * sign)
      goal += (front ? p.step : p.rear) * V(near, 1, 1)
      goal += V(-s * 0.034, front ? 0.061 : 0.107, 0.083 * sign) * p.tuck
      let span = length(j[k + 1].pivot - j[k].pivot) + length(ankle - j[k + 1].pivot)
      let horizontal = (goal - hip - socket) * V(1, 0, 1)
      hip.y = min(hip.y, goal.y - socket.y + sqrt(max(0.001, span * span - length_squared(horizontal) - 0.001)))
      targets.append(goal)
    }
    for i in 0...1 {
      let k = 1 + 7 * i
      let s: Float = i == 0 ? 1 : -1
      let a = j[k + 1].pivot - j[k].pivot
      let b = j[k + 2].pivot - j[k + 1].pivot
      let d = targets[i] - hip - q[0].act(j[k].pivot - j[0].pivot)
      let axis = normalize(d)
      let pole = V(0.13 * s, 0, 1)
      let forward = normalize(pole - axis * dot(pole, axis))
      let run = (length_squared(a) - length_squared(b) + length_squared(d)) / (2 * length(d))
      let knee = axis * run + forward * sqrt(max(0, length_squared(a) - run * run))
      q[k] = Q(from: normalize(a), to: normalize(knee))
      q[k + 1] = Q(from: normalize(b), to: normalize(d - knee))
      // Limit the rocking of the wide rim over the much shorter ankle.
      q[40 + i] = simd_slerp(rest, simd_slerp(q[k], q[k + 1], 0.52), 0.56)
      let lift = targets[i].y - j[k + 2].pivot.y + sole
      let rise = smooth(lift, 0, 0.16)
      q[k + 2] = turn(V((s == near ? -0.16 : 0.12) * rise, s * 0.075, 0))
      for toe in 0...3 {
        let spread: Float = toe == 1 ? 0.13 : toe == 2 ? -0.13 : 0
        q[k + 3 + toe] = q[k + 2] * turn(V(toe == 3 ? 0.12 * rise : -0.11 * rise, spread * s * rise, 0))
      }
    }
    return hip
  }

  // Raise a lever by rotating the whole chain in its sagittal plane. The
  // lever points down and either forward (claw) or backward (tail).
  private static func clearance(_ v: V, _ height: Float) -> Float {
    if v.y + height >= 0 { return 0 }
    return atan2(-v.y, abs(v.z)) - asin(height / hypotf(v.y, v.z))
  }

  private static func arm(
    _ j: [RescueJoint], _ claw: Claw, _ i: Int, _ spine: V, _ q: inout [Q]
  ) {
    let k = 22 + 12 * i
    let s: Float = i == 0 ? 1 : -1
    func aim(_ angle: SIMD2<Float>) -> Q {
      Q(angle: -s * angle.x, axis: y) * Q(angle: s * angle.y, axis: z)
    }
    let chest = q[20]
    let upper = aim(claw.upper)
    let lower = Q(from: upper.act(x), to: aim(claw.lower).act(x)) * upper
    q[k - 1] = chest * aim(claw.upper * SIMD2(0.18, 0.17) + SIMD2(0, 0.18))
    q[k] = chest * upper
    q[k + 1] = chest * lower
    q[42 + i] = chest * simd_slerp(rest, upper, 0.32)
    q[44 + i] = simd_slerp(q[k], q[k + 1], 0.51)
    q[k + 2] = q[k + 1] * turn(V(-0.36, 0, -s * claw.wrist))
    for finger in 0...2 {
      let fan = Float(finger - 1)
      let curl = min(1, max(0, claw.grip + fan * 0.09))
      q[k + 3 + finger] = q[k + 2] * turn(V(0, s * fan * (0.24 - 0.53 * curl), -0.77 * s * curl))
    }
    // When the helmet drops, prop the leading arm on the first hook to
    // reach the floor. Roll the whole forearm up, preserving the wrist.
    let shoulder = spine + chest.act(j[k - 1].pivot - j[20].pivot)
    let cap = shoulder + q[k - 1].act(j[k].pivot - j[k - 1].pivot)
    let elbow = cap + q[k].act(j[k + 1].pivot - j[k].pivot)
    guard elbow.y < 0.81 else { return }
    let palm = q[k + 1].act(j[k + 2].pivot - j[k + 1].pivot)
    var angle: Float = 0
    for f in 0...2 {
      let id = k + 3 + f
      let tip = (f == 1 ? V(s * 1189, 1193, 551) : V(s * 1155, 1168, f == 0 ? 669 : 433)) / 768
      let knuckle = palm + q[k + 2].act(j[id].pivot - j[k + 2].pivot)
      angle = max(angle, clearance(knuckle + q[id].act(tip - j[id].pivot), elbow.y))
    }
    if angle > 0 {
      let roll = Q(angle: -angle, axis: x)
      for id in (k + 1)...(k + 5) { q[id] = roll * q[id] }
      q[44 + i] = simd_slerp(q[k], q[k + 1], 0.51)
    }
  }

  // Absolute swings let the tip lag a reversal without corkscrewing the
  // plates. The underside of the tail defines y=0 in the GLB, not the feet.
  private static func tail(_ j: [RescueJoint], _ p: Motion, _ near: Float, _ hip: V, _ q: inout [Q]) {
    let base = hip + q[0].act(j[15].pivot - j[0].pivot)
    let sink = 0.6 - base.y
    let sweep = near * p.tail.x, bend = near * p.tail.z
    let lift = p.tail.y
    let pitch = SIMD4<Float>(0.185, 0.169, 0.108, 0.076)
      + SIMD4(1.32, 0.56, 0.24, 0.12) * sink + SIMD4(0.42, 1, 1.36, 1.61) * lift
    let yaw = SIMD4<Float>(0.46, 1, 0.91, 0.52) * sweep + SIMD4(0, 0.34, 1, 1.52) * bend
    // Yaw is applied last on each link, so heights can be solved in the
    // straight chain. Test the two low rings with their actual byte weights.
    // A common pitch correction keeps all the inter-plate bends unchanged.
    var rise: Float = 0
    if lift < 0.03 {
      func lever(_ point: V, _ weights: SIMD4<Float>) -> V {
        var v = V.zero, socket = V.zero
        for k in 0...3 {
          let r = Q(angle: pitch[k], axis: x)
          let origin = j[15 + k].pivot
          v += (socket + r.act(point / 768 - origin)) * (weights[k] / 255)
          if k < 3 { socket += r.act(j[16 + k].pivot - origin) }
        }
        return v
      }
      let rim = lever(V(0, 11, -971), SIMD4(0, 33, 219, 3))
      let tip = lever(V(0, 0, -1207), SIMD4(0, 0, 8, 247))
      rise = max(clearance(rim, base.y), clearance(tip, base.y))
    }
    for k in 0...3 { q[15 + k] = turn(V(pitch[k] + rise, yaw[k], 0)) }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 50, joints[0].name == "Hips", joints[19].parent == 0,
      joints[32].name == "Jaw", joints[40].name == "LGreave", joints[49].name == "RLowerLid"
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
      let end: Float = b.knockout ? 89 : 37
      busy = max(busy, smooth(b.age, 0, 19) * weight * (1 - smooth(b.impact, end - 17, end)))
      b.apply(&stage, actor: side)
      // Keep the cartridge fade and recall lift. Work over our own contact
      // marks while the stage supplies the smaller rescue actors' travel.
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 30, 37) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
    }
    var motion = Motion(event.tick, 1 - busy)
    if let b = shot {
      if b.side == side {
        switch b.move {
        case .dig where !b.missed:
          motion.burrow(b, weight)
          // Preserve the stage's underground section, emergence and jump
          // back. Keep the two scoops rooted and shorten the long breach
          // for Aggron's protruding nasal blade.
          let dive = smooth(b.performanceAge, 24, 32)
          let burst = smooth(b.impact, 0, 4)
          let surface = 1 - smooth(b.impact, 12, 31)
          let retain = max(dive, burst)
          let landing = beat(b.impact, 28, 31, 32, 37)
          let clearance = V(0, 0.046 * landing, 0.51 * burst * surface)
          offset = offset * (1 - retain) + clearance
        case .earthquake, .rockSlide, .magnitude: motion.fault(b, weight)
        default:
          if b.ranged { motion.cast(b, weight) }
          else { motion.strike(b, weight) }
        }
        if b.knockout && !b.missed {
          let start: Float = b.move == .absorb ? 67 : 27
          motion.salute(b.impact - start, 1 - smooth(cheer, 0, 7), jump: false)
        }
      } else {
        motion.defend(b, weight)
      }
    } else if event.inBattle {
      if own && event.sending && event.throwTime >= 52 { motion.arrive(event.throwTime - 79) }
      if !own, let t = event.foeThrow, t >= 32 { motion.arrive(Float(t - 57)) }
      if !own && finish?.won == false {
        motion.lead.aim(0.54, .guardUp)
        motion.face.x -= 0.12
        motion.jaw += 0.063
      }
    }
    // MoveFinish turns the ally to face the trainer. Take the turn in
    // the airborne interval only, leaving the later dialogue yaw intact.
    if cheer > 0 {
      motion.salute(cheer, 1, jump: true)
      let flight = smooth(cheer, 13, 39)
      let spring = sin(.pi * flight)
      let load = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (load - spring)
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - flight) + 0.22 * spring
    }
    return solve(joints, motion, side, stage, offset)
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Motion, _ side: Float, _ stage: Pose, _ offset: V
  ) -> [simd_float4x4] {
    let near = -side
    let mirror = V(1, near, near)
    var q = Array(repeating: rest, count: j.count)
    q[0] = turn(p.pelvis * mirror)
    let hip = legs(j, p, near, &q)
    tail(j, p, near, hip, &q)
    q[20] = turn(p.chest * mirror)
    q[19] = simd_slerp(q[0], q[20], 0.54)
    let spine = hip + q[19].act(j[20].pivot - j[19].pivot)
    arm(j, near > 0 ? p.lead : p.far, 0, spine, &q)
    arm(j, near > 0 ? p.far : p.lead, 1, spine, &q)
    q[29] = turn(p.face * mirror)
    q[28] = simd_slerp(q[20], q[29], 0.56)
    q[30] = simd_slerp(q[29], q[28], 0.5) * turn(V(p.plates, 0, 0))
    q[31] = simd_slerp(q[29], q[20], 0.62) * turn(V(1.42 * p.plates, 0, 0))
    q[32] = q[29] * turn(V(min(0.51, max(0, p.jaw)), 0, 0))
    for i in 46...49 { q[i] = q[29] }

    // Metal applies stage pitch then yaw after skinning. Remove those from
    // the whole chain once, including the bind translation and planted pads.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let facing = Q(angle: p.heading * near, axis: y)
    let center = undo.act(facing.act(hip) + p.travel * V(near, 1, 1) - offset)
    var out = [simd_float4x4]()
    out.reserveCapacity(j.count)
    for (i, joint) in j.enumerated() {
      let pivot = joint.pivot
      var m = simd_float4x4(undo * facing * q[i])
      let socket = i == 0 ? SIMD4(center, 1) : out[joint.parent] * SIMD4(pivot, 1)
      m.columns.3 = socket - m * SIMD4(pivot, 0)
      out.append(m)
    }
    let close = min(1, max(0, p.lids)) * (255 / 768)
    for i in [46, 48] {
      out[i].columns.3 += out[29].columns.1 * (close * (0.84 + 0.16 * min(1, p.lids)))
      out[i + 1].columns.3 += out[29].columns.1 * close
    }
    return out
  }
}
