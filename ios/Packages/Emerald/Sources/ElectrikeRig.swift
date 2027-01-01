import simd

// The three blades share a web down the middle of the head. The other
// two green points belong to the hocks, not to the yellow-tipped tail.
// All angles here are in the +Z forward, +Y up axes of skin309.
enum ElectrikeRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Translation of the four pads as a group is separate from the weight
  // shift above them. Positive lateral angles turn towards the near camera.
  private struct Stance {
    var travel = V.zero
    var shift = V(0, -0.042, 0)
    var trunk = V.zero
    var ribs = V.zero
    var neck = V.zero
    var face = V(-0.055, 0, 0)
    var jaw: Float = 0.11
    var blink: Float = 0
    var tongue: Float = 0
    var crown: Float = 0
    var flare: Float = 0
    var flick: Float = 0
    var tail: Float = 0
    var wag: Float = 0
    var whip: Float = 0
    var liftPaw: Float = 0
    var tuck: Float = 0
    var reach: Float = 0
    var stride: Float = 0
    var gallop: Float = 0
    var fold: Float = 0
    var down: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      // Freeze, sample a scent twice, track it to the side, lift one paw,
      // then snap back to the opponent. The tail gives away the pounce.
      let t = Float(tick % 383)
      let sniff = pulse(t, 42, 57, 60, 73) + 0.72 * pulse(t, 70, 79, 80, 93)
      let point = pulse(t, 99, 134, 159, 185)
      let check = pulse(t, 158, 181, 182, 201)
      let bow = pulse(t, 225, 252, 264, 292)
      let rise = pulse(t, 274, 298, 300, 326)
      let breathe = sin(Float(tick) * 0.046)
      let pant = pulse(t, 6, 29, 70, 95) + pulse(t, 286, 305, 342, 363)
      let breath = pant * (0.5 + 0.5 * cos(0.202 * t))
      shift += V(-0.047, -0.009, -0.027) * (point * quiet)
      shift.y += (0.012 * breathe - 0.046 * bow - 0.013 * check) * quiet
      shift.z += (0.049 * bow + 0.022 * sniff - 0.025 * rise) * quiet
      trunk = V(0.081 * bow, 0.047 * point, 0.036 * point) * quiet
      ribs = V(-0.023 * breathe + 0.047 * bow, 0.061 * point, -0.028 * bow) * quiet
      neck.x = (0.15 * sniff - 0.11 * point + 0.13 * bow) * quiet
      face.x += (0.036 * breathe + 0.19 * sniff - 0.12 * rise + 0.08 * bow) * quiet
      face.y = (0.31 * point - 0.094 * check - 0.13 * bow) * quiet
      face.z = (0.21 * point - 0.089 * check + 0.046 * sniff) * quiet
      liftPaw = pulse(t, 118, 139, 155, 173) * quiet
      jaw += (0.19 * pant + 0.16 * breath - 0.082 * point - 0.063 * sniff) * quiet
      tongue = breath * quiet
      blink = (pulse(t, 83, 86, 88, 93) + pulse(t, 206, 209, 211, 216)
        + pulse(t, 320, 323, 324, 330)) * quiet
      flick = (pulse(t, 89, 95, 97, 111) - 0.67 * pulse(t, 104, 110, 112, 125)
        + 0.75 * pulse(t, 287, 292, 293, 309)) * quiet
      flare = (0.62 * point - 0.29 * check + 0.55 * bow) * quiet
      crown = (0.069 * sin(0.046 * Float(tick) - 1.1) + 0.12 * check) * quiet
      tail = (0.08 * breathe + 0.31 * point + 0.19 * bow - 0.16 * rise) * quiet
      let burst = pulse(t, 12, 40, 79, 113) + pulse(t, 246, 283, 327, 370)
      let phase = 0.169 * t + 0.37 * sin(t * 0.052)
      wag = (0.17 * sin(Float(tick) * 0.055) + 0.52 * burst * sin(phase) - 0.31 * point) * quiet
      whip = (0.34 * burst * sin(phase - 1.09) - 0.14 * check) * quiet
    }

    mutating func crouch(_ amount: Float) {
      shift += V(-0.017, -0.074, -0.079) * amount
      trunk += V(0.076, -0.086, 0.046) * amount
      ribs.x += 0.103 * amount
      neck.x += 0.17 * amount
      face.x += 0.081 * amount
      jaw -= 0.08 * amount
      flare += 0.67 * amount
      tail += 0.29 * amount
    }

    mutating func bound(_ b: BattleBeat, _ hero: Bool, _ target: Int32, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let bite = b.move == .bite, dash = b.move == .quickAttack
      let run = !hero && b.move == .tackle
      let start: Float = bite ? 46 : dash ? 84 : run ? 90 : 106
      let end: Float = bite ? 89 : dash ? 131 : run ? 201 : 176
      let release: Float = bite ? 11 : 7
      let returnEnd: Float = dash ? 27 : 29
      let lock = smooth(b.contact ?? 0, 0, run ? 5 : bite ? 4 : 3)
      let approach = (1 - lock) * weight
      let rush = smooth(t, start, end)
      let leap = arc(t, start, end)
      let load = pulse(t, bite ? 4 : 17, start - 13, start - 4, start + 16) * approach
      let ready = rush * approach
      let back = smooth(h, release, returnEnd)
      let plunge = lock * (1 - back)
      let spring = arc(h, release, returnEnd)
      let catchStep = pulse(h, returnEnd - 4, returnEnd + 1, returnEnd + 2, 37)
      let waiting = smooth(t, end - 6, end + 7) * approach
      // Retire a miss or an unanswered announcement with a backing hop.
      let bail = 4 * weight * (1 - weight) * rush * (1 - lock)
      let snap = arc(b.contact ?? 0, 0, run ? 5 : bite ? 4 : 3)
      let fly = run ? 0 : leap * approach
      let drive = pulse(h, 0, 4, 6, 14)
      let tuckBack = spring + bail
      // The result can come late. Keep tension in the shoulders, let
      // the ears check the target, and draw one more breath without
      // advancing the paws or prematurely snapping the jaws.
      let hold = t - end
      let tense = pulse(hold, 5, 28, 31, 54) * waiting
      let listen = pulse(hold, 37, 46, 51, 72) * waiting
      let growl = pulse(hold, 55, 78, 91, 119) * waiting
      crouch(load + 0.71 * catchStep + 0.38 * waiting + 0.22 * tense)
      shift.z += 0.047 * growl
      face += V(-0.092, 0.096, -0.11) * listen
      ribs.x -= 0.044 * growl
      jaw += (bite ? -0.14 : 0.19) * tense + 0.063 * growl
      tail += 0.22 * listen
      wag -= 0.33 * tense - 0.35 * growl
      flick += 0.81 * listen
      flare += 0.36 * growl
      // At rest the snout projects 1.14 units from the mark. Zigzagoon
      // projects another 0.86 towards us, even before it starts to rear.
      // Stop short on the announcement. Carry the last step on contact.
      let long = target == 288
      let mark: Float = long ? 0.54 : 0.74
      // Treecko takes the impact between the raised hands. Bite
      // catches the hands themselves, just in front of that line.
      let strike: Float = long ? 0.735 : bite ? 1.04 : target == 277 ? 1.165 : 1.01
      travel.z = (bite ? 0.48 : mark) * ready + strike * plunge
      travel.y = (dash ? 0.125 : bite ? 0.21 : 0.41) * fly + 0.205 * tuckBack + 0.092 * snap
      tuck = tuckBack * 0.88 + 0.46 * snap
      reach = -0.65 * tuckBack
      if run {
        // Three bounds. At each dirt contact the feet and lateral motion
        // stop together. Reverse the bend for the second pass.
        let phase = (t - 90) / 37
        let u = min(3, max(0, phase))
        stride = u - floor(u)
        gallop = approach
        let progress = smooth(stride, 0.19, 0.77)
        let air = arc(stride, 0.19, 0.77) * approach
        let bank = sin(.pi * (floor(u) + progress)) * approach
        travel.z = (floor(u) + progress) * (mark / 3) * approach + strike * plunge
        travel.x = 0.165 * bank
        travel.y += 0.132 * air
        let bound = arc(stride, 0, 1) * approach
        trunk += V((stride - 0.47) * 0.73 * bound, 0.26 * bank, -0.16 * bank)
        face.y -= 0.13 * bank
        neck.x += (stride - 0.5) * 0.42 * bound
        tail -= 0.26 * bound
        wag -= 0.66 * bank
        crown -= 0.13 * air
        shift.y -= 0.047 * (b.gallop * approach - bound)
      } else {
        let extend = smooth(t, start + 5, end - 9)
        travel.x = (bite ? 0.13 : -0.067) * fly
        trunk += V((extend - 0.57) * 0.38, bite ? 0.14 : -0.13, 0.083) * fly
        tuck += (dash ? 0.54 : 0.87) * fly
        reach += (dash ? 1.25 : 1.64 * extend - 0.1) * fly
        face.x += (dash ? 0.12 : -0.076) * fly
        tail -= 0.31 * fly
        wag += 0.41 * fly
      }
      // The body leads on Tackle, but Quick Attack runs nose first with
      // both fins streaming straight back. Bite closes on the fourth tick.
      let hit = pulse(h, 0, 4, release, 17)
      if bite {
        let tug = pulse(h, 5, 10, 11, 17)
        let open = (0.82 * ready + 0.47 * fly) * (1 - smooth(h, 0, 4))
        face += V(-0.26, 0.14, -0.22) * ready + V(0.21, -0.12, 0.13) * hit
        neck.x -= 0.22 * ready + 0.32 * tug
        if long { face.x += 0.106 * hit }
        jaw += open - 0.1 * hit + 0.48 * pulse(h, 12, 16, 17, 24)
        shift.z += 0.09 * hit - 0.13 * tug
        face += V(-0.31, 0.28, 0.33) * tug
        trunk.y += 0.16 * tug
        flare += 0.57 * ready
        wag -= 0.47 * tug
      } else {
        // Bend into the foe's five-tick tackle before the flash. Let
        // the ripple of raised hair overtake the shoulder at impact.
        let contact = run ? lock * (1 - smooth(h, 5, 14)) : hit
        shift.z += 0.088 * drive
        ribs += V(0.12, dash ? 0.03 : -0.21, -0.11) * contact
        face += (dash ? V(0.16, 0.02, 0.08) : V(0.23, 0.19, 0.22)) * contact
        if dash {
          // A short crackle up the back, then ears flat to the neck.
          let spark = pulse(t, 53, 64, 65, 77) * approach
          let bristle = pulse(t, 60, 71, 72, 84) * approach
          let skim = fly + 0.68 * waiting + drive
          tail += 0.29 * spark - 0.21 * skim
          flare += 0.63 * bristle
          crown += 0.21 * bristle - 0.081 * skim
          flick -= 0.49 * skim
          trunk.x += 0.078 * skim
          neck.x += 0.12 * skim
          face.z -= 0.18 * skim
        }
        jaw += 0.29 * drive - 0.08 * ready
        flare += (dash ? -0.66 : -0.41) * (fly + waiting) + 0.78 * hit
      }
      trunk.x -= 0.155 * spring
      face.x += 0.18 * catchStep - 0.14 * spring
      blink = max(blink, 0.73 * drive)
      wag -= 0.42 * spring
      tail += 0.17 * drive - 0.28 * spring
      whip += 0.34 * drive - 0.41 * catchStep
      crown += 0.24 * drive - 0.16 * spring + 0.17 * catchStep
      flick -= 0.94 * spring
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        face.y += 0.34 * slip
        trunk.z -= 0.17 * slip
        wag += 0.62 * slip
      }
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let f = b.force * weight
      if b.move == .howl {
        // Draw air low, throw the muzzle up and sustain the note. A second
        // push of the ribs opens the jaw again before the crest settles.
        let draw = pulse(t, 8, 35, 43, 70) * weight
        let breakNote = pulse(t, 93, 110, 113, 128) * weight
        let ring = pulse(t, 118, 136, 146, 170) * weight
        let drop = pulse(t, 164, 199, 201, 229) * weight
        crouch(draw)
        shift += V(0, -0.026, -0.048) * f
        trunk.x -= 0.086 * f
        ribs.x -= 0.073 * f + 0.045 * ring
        neck.x -= 0.52 * f
        face += V(-0.84, 0.096, -0.081) * f
        face.x += 0.14 * breakNote - 0.092 * ring + 0.16 * drop
        jaw += 0.84 * f - 0.27 * breakNote + 0.067 * ring
        tongue = 0.64 * f + 0.32 * ring
        blink = max(blink, pulse(t, 53, 80, 142, 183) * weight)
        flare += 0.88 * f
        flick += 0.55 * breakNote - 0.63 * drop
        tail += 0.35 * f - 0.13 * breakNote
        whip -= 0.34 * drop
        crown += 0.21 * drop
      } else if b.move == .leer {
        crouch(0.63 * f)
        shift.z += 0.16 * f
        face += V(0.114, 0.14, -0.18) * f
        neck.x += 0.23 * f
        flare -= 0.66 * f
        blink = max(blink, 0.38 * f)
        tail -= 0.51 * f
        flick += pulse(t, 92, 100, 102, 116) * weight
      } else {
        // A charge travels from the hackles up the dorsal blade. Answer
        // each outgoing pressure ring with a short bark through the fangs.
        let hold = 1 - smooth(b.impact, 0, 14)
        let load = pulse(t, 16, 54, 59, 88) * weight * hold
        let bark = (pulse(t, 55, 64, 66, 79) + pulse(t, 80, 87, 89, 102)
          + pulse(t, 103, 111, 116, 143)) * weight * hold
        let send = pulse(b.impact, 0, 4, 7, 22)
        let release = max(send, max(bark, f * hold * 0.68))
        crouch(load * 0.74)
        shift.z += 0.113 * release
        ribs.x += 0.091 * release
        face.x -= 0.21 * release
        jaw += 0.73 * release
        crown += 0.23 * release
        tail += 0.34 * load - 0.33 * release
        flare += 0.85 * release
        flick += 0.52 * load
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ travelFromBeat: V) {
      if b.missed {
        let dodge = pulse(b.age, 49, 85, 96, 138)
        let land = pulse(b.age, 85, 94, 97, 111)
        travel = travelFromBeat
        travel.y += 0.11 * arc(b.age, 96, 138)
        tuck = 0.81 * (arc(b.age, 49, 85) + arc(b.age, 96, 138))
        shift.y -= 0.076 * land
        trunk.z += 0.18 * dodge
        face.y -= 0.34 * dodge
        wag += 0.63 * dodge
        return
      }
      if b.targetsSelf { return }
      let h = b.impact
      // Align with the contact of the tooth, thorn, last kick or kernel,
      // which can fall several ticks after the HP write.
      var delay: Float = 0
      var taps: Float = 0
      switch b.move {
      case .bite: delay = 4
      case .poisonSting: delay = 7
      case .mudSlap: delay = 3
      case .waterGun: delay = 2
      case .bide: delay = 8
      case .cut, .scratch:
        let cut = b.move == .cut
        let wind = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - wind * (1 - smooth(b.age, 217, 262)))
      case .peck:
        let dive = smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263))
        delay = 4 + (7 * (1 - dive)).rounded()
      case .ember:
        taps = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
        delay = 10
      case .bulletSeed:
        let first = min(5, max(54, ceilf(b.age / 6) * 6) - b.age)
        taps = pulse(h - first, 0, 2, 2, 6) - pulse(h - first, 6, 8, 8, 12)
        delay = first + 12
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { taps = pulse(h, 7, 10, 12, 19) }
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 47, 116) * weight * (1 - smooth(t, 0, 6))
      let pressure = b.pressure * weight * (1 - smooth(h, 2, 19))
      let shake = sin(0.48 * (b.age + max(0, h))) * pressure
      let recover = 1 - smooth(h, 31, 37)
      let strike = pulse(t, 0, 3, 5, 14)
      let loose = pulse(t, 1, 7, 9, 19) * recover
      let land = pulse(t, 9, 15, 16, 26) * recover
      let step = b.knockout ? 0 : pulse(h, 18, 25, 25, 33)
      let plant = b.knockout ? 0 : pulse(h, 28, 32, 33, 37)
      crouch(0.49 * brace + 0.54 * land + 0.44 * plant)
      // Growl and Leer push against the stance. A real throw carries
      // the support plane with it, through both the skid and the hop back.
      if b.status {
        shift.z -= 0.081 * pressure
      } else {
        travel = travelFromBeat * (weight + (1 - weight) * smooth(h, 0, 6))
        if !b.knockout { travel *= 1 - smooth(h, 34, 37) }
        travel.y = max(0, travel.y - 0.045 * land - 0.04 * plant)
      }
      shift += V(-0.039, -0.043, -0.066) * strike
      trunk += V(-0.156, 0.17, 0.13) * loose + V(0.074, -0.08, -0.09) * land
      ribs += V(-0.12, 0.13, -0.11) * strike
      neck.x -= 0.21 * pressure + 0.33 * strike
      face += V(-0.34, 0.28, 0.31) * loose + V(0.23, -0.14, -0.19) * land
      face += V(0.17 * abs(taps), 0.26 * taps + 0.11 * shake, 0.18 * pressure)
      blink = max(blink, max(0.83 * pressure, pulse(t, 0, 2, 10, 18) * recover))
      jaw += 0.61 * strike + 0.21 * abs(taps) + 0.15 * pressure
      crown += 0.29 * strike - 0.14 * loose + 0.18 * land
      flare -= 0.82 * loose + 0.55 * pressure
      flick += 0.87 * land - 0.6 * taps
      tail -= 0.53 * loose + 0.29 * pressure
      wag += 0.56 * strike - 0.46 * land
      whip -= 0.57 * loose
      tuck = 0.79 * loose + 0.48 * step
      reach = -0.81 * loose + 0.32 * step
      if b.knockout {
        // Stay where the first recoil lands. The normal recovery hop
        // would pick the collapsed dog back up and slide it to its mark.
        let stop = min(30, delay + 16)
        if h > stop {
          var landed = b
          landed.contact = (b.contact ?? 0) - (h - stop)
          var pose = Pose(position: .zero, yaw: 0)
          landed.apply(&pose, actor: -b.side)
          let axis = SIMD2<Float>(0.8, -0.6) * -b.side
          travel.x = dot(pose.position, SIMD2(axis.y, -axis.x))
          travel.z = dot(pose.position, axis)
          travel.y *= 1 - pulse(h, stop, stop + 3, 33, 38)
        }
        // Wrists give first. The hind legs fold under the weight while
        // the head rolls onto one cheek. Leave the dissolve to BattleBeat.
        down = smooth(t, 7, 23)
        fold = smooth(t, 11, 28)
        let wilt = smooth(t, 14, 31)
        shift += (V(-0.016, -0.207, -0.046) - shift) * down
        trunk += (V(0.087, 0, -0.054) - trunk) * down
        ribs += (V(0.081, 0, -0.038) - ribs) * down
        neck += (V(0.46, 0.23, 0.05) - neck) * down
        face += (V(0.62, 0.34, -0.43) - face) * wilt
        jaw += (0.045 - jaw) * fold
        blink = max(blink, smooth(t, 2, 9))
        flare += (-0.76 - flare) * wilt
        tail += (-0.89 - tail) * wilt
        wag += (0.37 - wag) * fold
        crown += (-0.14 - crown) * wilt
        tuck *= 1 - down
        reach *= 1 - down
      }
    }

    mutating func salute(_ t: Float, _ weight: Float, jumping: Bool) {
      let stretch = pulse(t, 8, 23, 32, 54) * weight
      let cry = pulse(t, 13, 21, 25, 34) + 0.78 * pulse(t, 34, 39, 42, 51)
      let wagging = pulse(t, 0, 12, 40, 61) * weight
      let land = pulse(t, 34, 41, 43, 55) * weight
      crouch(pulse(t, 0, 10, 11, 18) * weight * (jumping ? 1 : 0.57) + 0.76 * land)
      trunk.x -= 0.13 * stretch
      neck.x -= 0.31 * stretch
      face += V(-0.51, 0.22, 0.16) * stretch
      face.x += 0.13 * land
      jaw += 0.84 * cry * weight
      tongue += 0.84 * stretch
      blink = max(blink, 0.65 * stretch)
      flare += 0.96 * stretch
      crown += 0.19 * land
      tail += 0.24 * stretch
      wag += 0.78 * sin(t * 0.31) * wagging
      whip += 0.42 * sin(t * 0.31 - 1.27) * wagging
      if jumping {
        let leap = arc(t, 13, 39)
        tuck += 0.96 * leap
        reach += 0.81 * leap
      } else {
        liftPaw += 0.84 * stretch
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 50, joints[1].name == "pm0309_00_01", joints[29].name == "Jaw_040",
      joints[38].name == "LFin", joints[49].name == "RBarb"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let actor: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    var root = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 48, 72)
    var weight: Float = 1
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 42, end - 1)
      let finish = b.knockout ? smooth(b.impact, 68, 89) : smooth(b.impact, 29, 37)
      if !b.targetsSelf || b.side == actor {
        let active = max(smooth(b.age, 0, 19) * weight, smooth(b.impact, 0, 6))
        busy = max(busy, active * (1 - finish))
      }
      if b.knockout && b.side != actor { busy = max(busy, smooth(b.impact, 0, 5)) }
    }
    let mat = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
    let entering = shot == nil && event.inBattle && cheer == 0
      && (hero ? event.sending : (event.foeThrow ?? 0) >= 32)
    let settle: Float = hero ? 7 : 14
    if entering { busy = 1 - smooth(mat, 2, settle) }
    var p = Stance(event.tick, 1 - busy)
    let axis = SIMD2<Float>(0.8, -0.6) * actor
    let motion = V(dot(root.position, SIMD2(axis.y, -axis.x)), root.lift, dot(root.position, axis))
    if let b = shot {
      if b.side != actor {
        p.defend(b, weight, motion)
      } else {
        if b.ranged {
          p.call(b, weight)
        } else {
          p.bound(b, hero, hero ? event.foe.species : event.ally.species, weight)
        }
        if b.knockout {
          p.salute(b.impact - 28, 1 - smooth(cheer, 0, 8), jumping: false)
        }
      }
    } else if entering {
      let open = 1 - smooth(mat, -17, -1)
      p.tuck = open
      p.reach = -open
      p.face.x += 0.29 * open
      p.trunk.y += 0.31 * open
      p.crouch(0.75 * pulse(mat, -5, 1, 2, settle))
    }
    if !hero && event.finish?.won == false {
      let high = shot.map { smooth($0.impact, 68, 89) } ?? 1
      p.face.x -= 0.22 * high
      p.neck.x -= 0.17 * high
      p.tail += 0.18 * high
      p.flare += 0.39 * high
    }
    if cheer > 0 {
      p.salute(cheer, 1, jumping: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      root.tilt += 0.12 * (crouch - spring)
      // Let MoveFinish turn the dog to the trainer only while airborne.
      root.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39))
    }
    // Field applies pitch then yaw after skinning. Work level, and take
    // out the difference between the beat's root and our paw marks. The
    // finish jump, send-out, recall and KO scale remain external.
    let level = Q(angle: -root.tilt, axis: right) * Q(angle: -root.yaw, axis: up)
    let delta = level.act(p.travel - motion)
    return solve(joints, p, -actor, level, delta)
  }

  private struct Leg {
    let upper: Int
    let socket, target: V
    let pastern, pad, toe: Q
    let lengthA, lengthB: Float
    let front: Bool
    let bendAxis: V

    init(_ j: [RescueJoint], _ p: Stance, _ i: Int, _ socket: V, _ s: Float, _ near: Float) {
      upper = i
      self.socket = socket
      front = i == 20 || i == 31
      let paw = front ? i + 2 : i + 3
      let lead = near * s
      // Stagger diagonally. Pads stay level on their full footprint until
      // clear of the turf. The near wrist hangs limp during the scent point.
      let ask = front && lead > 0 ? p.liftPaw : 0
      let fold = front ? p.down : p.fold
      // As the chest reaches the floor the elbows splay out beside
      // the ribs. The stifles still fold in the opposite direction.
      bendAxis = front ? V(1.27 * s * fold, 0, -1 + 0.69 * fold) : forward
      // Gallop in four beats. Both hind pads are still driving when
      // the first wrist folds, and the outside wrist catches us first.
      let start: Float = front ? (lead > 0 ? 0 : 0.06) : (lead > 0 ? 0.19 : 0.13)
      let end: Float = front ? (lead > 0 ? 0.85 : 0.77) : (lead > 0 ? 1 : 0.94)
      let flight = arc(p.stride, start, end) * p.gallop
      let cycle = smooth(p.stride, start, end)
      let swing = (front ? 2.25 * cycle - 0.65 : 1.16 - 1.89 * cycle) * flight
      let curl = min(1, p.tuck * (0.83 - lead * 0.17) + ask + 0.62 * flight)
      var ankle = j[paw].pivot
      ankle.x += s * ((front ? 0.038 : 0.019) + 0.067 * fold - 0.033 * curl)
      ankle.z += (front ? 0.056 : -0.045) * lead + (front ? 0.031 : -0.027)
      ankle.y += (front ? 0.135 : 0.097) * curl
      ankle.z += (front ? 0.231 : -0.182) * (p.reach + swing) + 0.074 * ask
      ankle.y += 0.128 * flight - 0.132 * arc(p.stride, 0.19, 0.77) * p.gallop
      ankle.z += (front ? 0.061 : -0.056) * lead * p.tuck
      ankle.z += (front ? 0.293 : -0.041) * fold
      ankle.y += (front ? 0.055 : 0.029) * abs(p.reach)
      let roll = (front ? 0.67 : 0.53) * curl - (front ? 0.34 : -0.19) * (p.reach + swing)
      pad = turn(V(roll, s * (0.073 + 0.18 * fold), 0))
      toe = pad * Q(angle: -0.34 * curl, axis: right)
      if front {
        pastern = pad
        target = ankle
      } else {
        // The long bone above the rear paw rotates back as the hock
        // closes. Solve from the pad upwards before locating the knee.
        let sink = max(0, -p.shift.y - 0.043)
        let pitch = -1.26 * sink - 0.22 * fold + 0.19 * curl + 0.59 * (p.reach + swing)
        pastern = turn(V(pitch, 0, -0.10 * s * fold))
        target = ankle - pastern.act(j[paw].pivot - j[paw - 1].pivot)
      }
      lengthA = length(j[i + 1].pivot - j[i].pivot)
      lengthB = length(j[i + 2].pivot - j[i + 1].pivot)
    }

    var ceiling: Float {
      let span = (target - socket) * V(1, 0, 1)
      let reach = lengthA + lengthB - 0.001
      return target.y - socket.y + sqrt(max(0, reach * reach - length_squared(span)))
    }

    func bend(_ j: [RescueJoint], _ height: Float, _ q: inout [Q]) {
      let a = socket + up * height
      let axis = normalize(target - a)
      let across = bendAxis
      let pole = normalize(across - dot(axis, across) * axis)
      let span = distance(a, target)
      let along = (span * span + lengthA * lengthA - lengthB * lengthB) / (2 * span)
      let b = a + axis * along + pole * sqrt(max(0, lengthA * lengthA - along * along))
      func aim(_ i: Int, _ direction: V) -> Q {
        Q(from: normalize(j[i + 1].pivot - j[i].pivot), to: normalize(direction))
      }
      q[upper] = aim(upper, b - a)
      q[upper + 1] = aim(upper + 1, target - b)
      q[upper + 2] = pastern
      q[upper + (front ? 2 : 3)] = pad
      q[upper + (front ? 3 : 4)] = toe
    }
  }

  private static func solve(_ j: [RescueJoint], _ p: Stance, _ near: Float, _ level: Q, _ delta: V)
    -> [M]
  {
    let mirror = V(1, near, near)
    var q = Array(repeating: Q(angle: 0, axis: up), count: j.count)
    q[3] = turn(p.trunk * mirror)
    q[4] = q[3]
    q[17] = q[3] * turn(p.ribs * mirror * 0.38)
    q[18] = q[3] * turn(p.ribs * mirror)
    q[24] = q[18] * turn(p.neck * mirror)
    q[25] = turn(p.face * mirror)
    let open = max(0, min(1, p.jaw))
    q[29] = q[25] * Q(angle: -0.76 + 0.82 * open, axis: right)
    q[36] = q[29] * Q(angle: -0.13 * p.tongue, axis: right)
    q[37] = q[18] * turn(V(-0.24 * p.tuck + 0.52 * p.down, 0, -0.28 * p.trunk.y * near))

    // The swept crown trails the head turn and lifts off the back even
    // when the nose points skyward. The yellow fins flick independently.
    let blade = V(0.064 + p.crown, p.face.y * 0.48, p.face.z * 0.46) * mirror
    q[26] = simd_slerp(q[25], turn(blade), 0.59)
    q[27] = turn(blade)
    q[28] = turn(blade + V(0.095 * p.flare, near * 0.065 * p.flick, 0))
    let wag = -near * p.wag
    q[15] = q[4] * turn(V(0.61 * p.tail, 0.67 * wag, -0.18 * wag))
    q[16] = q[15] * turn(V(0.39 * p.tail, 0.51 * wag - near * 0.42 * p.whip, 0))
    q[35] = q[16] * turn(V(-0.12 * abs(p.whip), -near * 0.67 * p.whip, 0))

    // Work forward from the waist for the scapulae. Clamp the whole
    // spine to the shortest reach before solving any one of the legs.
    var legs = [Leg]()
    var shift = p.shift * V(near, 1, 1)
    let waist = j[3].pivot + shift
    let chest = waist + q[17].act(j[18].pivot - j[17].pivot)
    for s: Float in [1, -1] {
      let i = s > 0 ? 20 : 31, k = s > 0 ? 5 : 10
      let lead = s * near
      let point = lead > 0 ? p.liftPaw : 0
      let glide = -0.25 * p.reach - 0.32 * point - 0.32 * p.down + 0.48 * p.shift.z
      q[i - 1] = q[18] * turn(V(glide, 0, s * 0.067))
      let shoulder = chest + q[18].act(j[i - 1].pivot - j[18].pivot)
      let arm = shoulder + q[i - 1].act(j[i].pivot - j[i - 1].pivot)
      let thigh = waist + q[4].act(j[k].pivot - j[4].pivot)
      legs.append(Leg(j, p, i, arm, s, near))
      legs.append(Leg(j, p, k, thigh, s, near))
      let ear = s > 0 ? 38 : 43
      let flick = p.flick * lead
      let flare = 0.09 + 0.16 * p.flare + 0.085 * flick
      q[ear] = q[27] * turn(V(0.058 * flick, -s * flare, s * 0.13 * flick))
      q[ear + 1] = q[ear] * turn(V(0.096 * flick, -0.48 * s * flare, 0))
      q[ear + 3] = q[25]
      q[ear + 4] = q[25]
    }
    let lower = min(0, legs.map(\.ceiling).min() ?? 0)
    shift.y += lower
    for leg in legs { leg.bend(j, lower, &q) }
    q[48] = simd_slerp(q[20], q[21], 0.32)
    q[49] = simd_slerp(q[31], q[32], 0.32)
    for (index, shin) in [(40, 6), (45, 11)] {
      let s: Float = index == 40 ? 1 : -1
      let hackle = V(0.045 * p.flare - 0.38 * p.fold, -s * (0.08 + 0.11 * p.flare), 0)
      q[index] = simd_slerp(q[shin], q[4], 0.69) * turn(hackle)
    }

    // Absolute orientations, parent-carried pivots. Only the root and
    // soft tissue of the lids translate relative to their parents.
    var result = [M]()
    result.reserveCapacity(j.count)
    for (i, joint) in j.enumerated() {
      let v = joint.pivot
      let r = level * q[i]
      var m = M(r)
      var origin = level.act(v + shift) + delta
      if joint.parent >= 0 {
        let a = result[joint.parent] * SIMD4(v, 1)
        origin = V(a.x, a.y, a.z)
      }
      if i == 41 || i == 42 || i == 46 || i == 47 {
        let sign: Float = i == 41 || i == 46 ? -1 : 1
        origin += r.act(up * (sign * 0.111 * p.blink))
      }
      m.columns.3 = SIMD4(origin - r.act(v), 1)
      result.append(m)
    }
    return result
  }
}
