import simd

// The heavy one does not drift. It stands on ten stalks like a tent on its
// guy ropes, and every club stays where it was set down while the bell pumps
// and leans above it. Only a jet of water, a blow or a jump breaks contact.
// Author in the packed 1/768 frame, in metres and radians, +Z the line of
// attack. The solver works in a level frame and returns Field's pre-tilt pose.
enum TentacruelRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let up = V(0, 1, 0), right = V(1, 0, 0), front = V(0, 0, 1)
  private static let still = Q(angle: 0, axis: V(0, 1, 0))
  private static let bell = 1, brow = 2, globe = 6, jewel = 8, lids = 9
  private static let fore = 10, hind = 15, stalk = 20

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: front)
  }
  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func bow(_ t: Float) -> Float {
    let u = min(1, max(0, t))
    return 4 * u * (1 - u)
  }

  // Raise and the three bends open away from the face when positive.
  private struct Pincer {
    var raise: Float, swing: Float, roll: Float
    var arm: Float, elbow: Float, blade: Float, hook: Float
    var target = V.zero
    var grip: Float = 0
    init(_ raise: Float, _ swing: Float, _ roll: Float, _ arm: Float, _ elbow: Float,
         _ blade: Float, _ hook: Float) {
      self.raise = raise
      self.swing = swing
      self.roll = roll
      self.arm = arm
      self.elbow = elbow
      self.blade = blade
      self.hook = hook
    }
    mutating func to(_ p: Pincer, _ w: Float) {
      raise += (p.raise - raise) * w
      swing += (p.swing - swing) * w
      roll += (p.roll - roll) * w
      arm += (p.arm - arm) * w
      elbow += (p.elbow - elbow) * w
      blade += (p.blade - blade) * w
      hook += (p.hook - hook) * w
    }
    mutating func seize(_ point: V, _ w: Float) {
      guard w > 0 else { return }
      let total = grip + w * (1 - grip)
      target += (point - target) * (w / total)
      grip = total
    }
    static let rest = Pincer(0.12, 0, 0, 0.05, 0.1, 0, 0)
    static let tail = Pincer(0.42, 0, 0, 0.12, 0.05, -0.12, -0.2)
    static let cocked = Pincer(1.16, 0, 0, 0.12, 0.92, 0.04, -0.4)
    static let folded = Pincer(0.42, 0, 0, -0.2, -0.85, -0.25, -0.3)
    static let wide = Pincer(1.06, 0, 0, 0.12, 0.62, 0.3, 0.26)
    static let limp = Pincer(1.12, 0, 0, 0.12, 0.44, 0.24, 0.22)
  }

  // Three tangents along a free stalk: away from the body, up, around it.
  private struct Stalk {
    var foot: V
    var plant: Float = 1
    var near = V(0.22, -1, 0), middle = V(0.3, -1, 0), end = V(-0.12, -1, 0)
    var bend: V
    var swell = SIMD4<Float>.zero

    mutating func float(_ w: Float, _ a: V, _ b: V, _ c: V) {
      guard w > 0 else { return }
      // Only what was already loose has a say in the new shape.
      plant *= 1 - w
      let k = w / (1 - plant)
      near += (a - near) * k
      middle += (b - middle) * k
      end += (c - end) * k
    }
    mutating func hold(_ point: V, _ curve: V, _ w: Float) {
      guard w > 0 else { return }
      foot += (point - foot) * w
      bend += (curve - bend) * w
      plant += (1 - plant) * w
    }
  }

  // Neck, sole and the arm's own compass bearing, five pairs front to back.
  private static let neck: [V] = [
    V(140, 890, 243.4), V(232, 890, 111), V(253, 911, -8.7), V(220.1, 922, -113.4), V(116, 906, -187),
  ].map { $0 / 768 }
  private static let sole: [Float] = [0, 135, 151, 182, 192].map { $0 / 768 }
  private static let spread: [Float] = [0.93, 0.70, 0.64, 0.60, 0.53]
  private static func bearing(_ i: Int) -> V {
    let n = neck[i / 2]
    return normalize(V(i % 2 == 0 ? n.x : -n.x, 0, n.z))
  }

  private struct Motion {
    var shift = V(0, -0.30, 0), angles = V.zero
    var pump: Float = 0
    var lean = V.zero  // the crown trailing behind the face
    var flap = SIMD4<Float>.zero  // brow, nape, left, right
    var shine = SIMD2<Float>.zero, jewel: Float = 0
    var blink: Float = 0
    var claw = Pincer.rest, tail = Pincer.tail
    var stalks: [Stalk]
    var wake = V.zero
    let nearSide: Float

    init(_ tick: Int, _ near: Float, _ busy: Float) {
      nearSide = near
      let t = Float(tick % 8160) + (near > 0 ? 61 : 0)
      let free = 1 - busy
      let calm = 1 - 0.72 * busy
      func breath(_ delay: Float) -> (Float, Float) {
        let c = (t + 1360 - delay).truncatingRemainder(dividingBy: 136)
        return (pulse(c, 0, 46, 58, 92), pulse(c, 84, 101, 105, 134))
      }
      // The bell fills slowly, wrings itself out from the brow backwards and
      // rides up over its own stalks on the push.
      let (fill, wring) = breath(0)
      let (fillSide, wringSide) = breath(6)
      let (fillBack, wringBack) = breath(12)
      let (_, late) = breath(17)
      pump = (0.052 * fill - 0.062 * wring) * calm
      flap = SIMD4(
        0.12 * fill - 0.2 * wring, 0.15 * fillBack - 0.25 * wringBack,
        0.15 * fillSide - 0.25 * wringSide, 0.15 * fillSide - 0.25 * wringSide) * calm
      shift.y += (0.026 * late - 0.022 * fill) * calm
      let sway = sin(t * (2 * .pi / 272) - 0.4)
      shift.x += 0.034 * sway * free
      angles.z -= 0.034 * sway * free
      angles.x = (0.018 * fill - 0.026 * late) * calm
      shine = SIMD2(repeating: 0.026 * late * calm)
      jewel = 0.06 * wring * calm

      // Look down one side of the brow, then the other.
      let w = t.truncatingRemainder(dividingBy: 510)
      let peer = (pulse(w, 96, 122, 196, 228) - 0.8 * pulse(w, 286, 306, 350, 384)) * free
      angles += V(0.05 * abs(peer), 0.17 * peer, -0.055 * peer)
      lean += V(0, 0.05 * peer, 0.03 * peer)
      flap.x += 0.13 * abs(peer)
      blink = pulse(w, 116, 120, 122, 129) + pulse(w, 214, 218, 220, 228)
      blink += pulse(w, 232, 235, 236, 242) + pulse(w, 420, 424, 426, 434)
      blink *= free

      // Bored of waiting, the fore pincer opens and shuts on nothing, twice.
      let c = t.truncatingRemainder(dividingBy: 408)
      let show = pulse(c, 238, 264, 316, 346) * free
      let snap = (pulse(c, 266, 274, 276, 281) + pulse(c, 288, 297, 299, 304)) * free
      claw.raise += 0.035 * sin(t * (2 * .pi / 136) - 1.1) * calm
      claw.to(Pincer(0.82, 0.1 * near, 0, 0.14, 0.02, -0.1, -0.12), show)
      claw.elbow += 0.42 * snap
      claw.blade += 0.2 * snap
      claw.hook += 0.16 * snap
      // The hind one hangs like a scorpion's tail and idly winds and unwinds.
      let coil = sin(t * (2 * .pi / 204))
      tail.raise += 0.07 * coil * calm
      tail.elbow -= 0.13 * sin(t * (2 * .pi / 204) - 0.7) * calm
      tail.hook -= 0.12 * sin(t * (2 * .pi / 204) - 1.5) * calm
      tail.swing = 0.16 * sin(t * (2 * .pi / 272) - 1) * calm

      // One club at a time is picked up, feels about and is set down in a
      // fresh place. Half a round later the same arm steps back.
      let order: [Float] = [0, 5, 8, 3, 6, 1, 4, 9, 2, 7]
      let round = t.truncatingRemainder(dividingBy: 1020)
      stalks = (0..<10).map { i in
        let r = TentacruelRig.bearing(i)
        let around = V(-r.z, 0, r.x)
        let reach = spread[i / 2] + (i % 4 == 0 ? 0.02 : i % 4 == 3 ? -0.025 : 0)
        let out = min(1, max(0, (round - order[i] * 51 - 7) / 37))
        let back = min(1, max(0, (round - order[i] * 51 - 517) / 37))
        let step = smooth(out, 0.16, 0.86) - smooth(back, 0.16, 0.86)
        let side: Float = i % 3 == 0 ? 1 : -1
        var foot = r * (reach + 0.065 * step) + around * (0.095 * side * step)
        let hoist = bow(out) + bow(back)
        foot.y = 0.115 * hoist * free
        foot -= r * (0.055 * hoist * free)
        let twist = around * (0.16 * side + 0.10 * sin(t * (2 * .pi / 272) + Float(i)))
        return Stalk(foot: foot, bend: r + up * 0.12 + twist)
      }
    }

    mutating func each(_ change: (Int, inout Stalk, Float) -> Void) {
      for i in 0..<10 { change(i, &stalks[i], (i % 2 == 0 ? 1 : -1) * nearSide) }
    }
    // Everything streams away from the push, clubs last.
    mutating func trail(_ w: Float, tuck: Float = 0) {
      guard w > 0 else { return }
      each { i, s, _ in
        let k = Float(i / 2)
        s.float(w, V(0.34 - 0.1 * tuck, -1, 0), V(0.05 + 0.05 * k - 0.2 * tuck, -1, 0),
                V(-0.2 + 0.06 * k, -1, 0.06))
      }
    }
    mutating func brim(_ w: Float) { flap += SIMD4(repeating: w) }

    // Folded inside its own bell, it opens over the ball like a parachute,
    // then the clubs find the ground in pairs from front to back.
    mutating func enter(_ t: Float, _ land: Float) {
      let furled = 1 - smooth(t, land - 21, land - 3)
      let canopy = pulse(t, land - 22, land - 9, land - 5, land + 7)
      let air = 1 - smooth(t, land - 8, land + 2)
      let squat = pulse(t, land - 3, land + 6, land + 8, land + 25)
      let rise = pulse(t, land + 12, land + 23, land + 26, land + 40)
      shift.y += 0.33 * air - 0.15 * squat + 0.035 * rise
      angles += V(0.2 * furled - 0.09 * canopy + 0.08 * squat, 0.62 * furled * nearSide, 0)
      pump += -0.19 * furled + 0.12 * canopy + 0.13 * squat - 0.05 * rise
      brim(-0.72 * furled + 0.6 * canopy - 0.3 * squat + 0.12 * rise)
      flap.x += 0.24 * rise
      blink += furled + 0.6 * squat
      shine += SIMD2(repeating: 0.07 * canopy)
      jewel += 0.3 * rise
      claw.to(.folded, max(furled, 0.5 * squat))
      tail.to(.folded, furled)
      claw.to(.wide, 0.45 * canopy)
      tail.to(.wide, 0.35 * canopy)
      each { i, s, near in
        let lag = Float(i / 2) * 1.4 + (near < 0 ? 1 : 0)
        let loose = 1 - smooth(t, land - 9 + lag, land - 1 + lag)
        s.float(loose, V(0.5 * canopy + 0.05, -1, 0), V(0.5 * canopy - 0.35 * furled, -1, 0.7 * furled),
                V(0.1 - 0.9 * furled, -1 + 0.9 * furled, 0.9 * furled))
      }
    }

    // The effect holds its barb at a socket ahead of the chest. Pinch it in
    // the fore pincer and lower it to the eye line, with venom pumping down
    // the two long stalks that brace the arm.
    mutating func sting(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let t = b.performanceAge, h = b.impact
      let dip = pulse(t, 6, 36, 43, 76) * weight * (1 - smooth(h, 0, 5))
      let load = smooth(t, 19, 89) * (1 - smooth(b.age, 211, 263))
      let draw = load + (1 - load) * smooth(h, 0, 4)
      let sight = smooth(t, 80, 137) + (1 - smooth(t, 80, 137)) * smooth(h, 0, 5)
      let aim = draw * (1 - smooth(h, 0, 8)) * weight
      let loose = pulse(h, 0, 5, 7, 17)
      let back = pulse(h, 9, 18, 20, 34)
      let strain = sin((t + max(0, h)) * 0.31) * aim
      shift += V(0, -0.09 * dip + 0.01 * aim - 0.06 * loose, -0.2 * aim + 0.15 * loose - 0.05 * back)
      angles += V(0.13 * dip + 0.1 * sight * aim + 0.19 * loose - 0.13 * back,
                  nearSide * (-0.17 * aim + 0.15 * loose), -0.05 * nearSide * aim)
      pump += 0.07 * dip - 0.055 * aim + 0.011 * strain + 0.12 * loose - 0.07 * back
      brim(0.16 * dip - 0.14 * aim + 0.3 * loose - 0.14 * back)
      flap.x += 0.17 * sight * aim + 0.12 * loose
      flap += SIMD4(-1, 1, 1, -1) * (0.03 * strain)
      shine += SIMD2(repeating: 0.05 * aim + 0.012 * strain + 0.05 * loose)
      jewel += 0.16 * aim + 0.4 * loose
      blink += 0.32 * aim * sight + 0.6 * pulse(h, 1, 4, 4, 10)
      let grip = smooth(draw, 0.06, 0.86) * (1 - smooth(h, 0, 5)) * (b.missed ? weight : 1)
      let socket = V(0, 0.486 + draw * (0.25 - 0.16 * sight), 0.428 + 0.14 * sight)
      // Elbow out to the side, clear of the brim, as if holding a dart.
      claw.roll = -1.15 * nearSide * grip
      claw.seize(Q(angle: -stage.yaw, axis: up).act(socket), grip)
      claw.to(.wide, loose)
      claw.to(.folded, 0.7 * back)
      tail.to(.cocked, 0.62 * aim)
      tail.raise -= 0.5 * loose
      each { i, s, _ in
        let r = bearing(i)
        if i < 2 { s.foot += V(0, 0, 0.09) * aim }
        s.foot += r * (0.05 * aim)
        guard i < 4 else { return }
        let run = ((t + max(0, h)) * 0.024 + Float(i % 2) * 0.5).truncatingRemainder(dividingBy: 1)
        for k in 0..<4 { s.swell[k] += 0.2 * aim * bow(2.2 * (Float(k) * 0.28 + 0.2 - run) + 0.5) }
      }
    }

    // Beams and jets leave along the banked lip of the shared effect. The
    // hook sights down that line while the whole bell acts as the bladder.
    mutating func cannon(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      let t = b.age, h = b.impact
      let stay = weight * (1 - smooth(h, 5, 25))
      let fill = pulse(t, 4, 40, 47, 66) * stay
      let force = (b.status || b.move == .absorb ? b.force : smooth(t, 48, 66)) * stay
      let kick = pulse(t, 48, 55, 57, 74) * stay
      let hit = pulse(h, 0, 5, 7, 21)
      let throb = sin((t + max(0, h)) * 0.27) * force
      shift += V(0, 0.045 * fill - 0.10 * force, -0.07 * fill - 0.09 * kick - 0.04 * force - 0.07 * hit)
      angles += V(-0.17 * fill + 0.15 * force + 0.02 * throb - 0.12 * hit,
                  nearSide * (0.1 * fill - 0.08 * force), 0)
      lean.x += 0.12 * fill - 0.16 * kick
      pump += -0.15 * fill + 0.14 * kick + 0.09 * force + 0.026 * throb
      brim(0.44 * fill - 0.42 * kick - 0.2 * force + 0.05 * throb)
      flap.x += 0.24 * force
      flap.y += 0.12 * sin((t + max(0, h)) * 0.27 - 0.9) * force
      shine += SIMD2(repeating: 0.05 * fill + 0.06 * force + 0.02 * throb)
      jewel += 0.2 * fill + 0.36 * force + 0.1 * throb
      blink += 0.22 * force
      claw.to(.folded, fill)
      let lip = V(0, 0.40 * (1 - stage.action.x), 0.56 * (1 + 0.31 * stage.action.x))
      claw.seize(turn(V(stage.tilt, 0, stage.action.z)).act(lip), 0.94 * force)
      tail.to(.wide, 0.62 * force)
      tail.raise += 0.05 * throb
      each { i, s, _ in
        // Dig in. The rear anchors slide back a hand's width under the kick.
        s.foot += bearing(i) * (0.075 * force)
        if i > 5 { s.foot.z -= 0.09 * smooth(t, 50, 60) * stay }
        for k in 0..<4 { s.swell[k] += 0.1 * bow((t - 30 + Float(k) * 5) / 26) * stay }
      }
    }

    // Every ring of sound is one clap of the bell. The brim shivers between.
    mutating func resonate(_ b: BattleBeat, _ weight: Float) {
      let t = b.age * (215 / b.statusDuration)
      let gulp = pulse(t, 4, 36, 52, 66)
      let voice = pulse(t, 58, 72, 150, 182)
      let clap = bow((t - 60) / 26) + bow((t - 84) / 26) + bow((t - 108) / 28) + 0.6 * bow((t - 134) / 28)
      let rest = pulse(t, 158, 176, 180, 206)
      let shiver = sin(t * 0.94) * voice
      shift += V(0, 0.05 * gulp - 0.06 * voice - 0.05 * clap - 0.05 * rest, -0.07 * gulp + 0.09 * voice)
      angles += V(-0.2 * gulp + 0.13 * voice + 0.05 * clap + 0.08 * rest, 0, 0.012 * shiver)
      pump += -0.14 * gulp + 0.15 * clap - 0.05 * voice + 0.06 * rest
      brim(0.4 * gulp + 0.2 * voice - 0.44 * clap - 0.18 * rest)
      flap += SIMD4(0.07, 0.07, -0.07, -0.07) * shiver
      flap.x += 0.2 * voice
      shine += SIMD2(1 + 0.4 * sin(t * 0.47), 1 - 0.4 * sin(t * 0.47)) * (0.075 * voice)
      shine += SIMD2(repeating: 0.05 * clap)
      jewel += 0.4 * clap + 0.1 * voice
      blink += 0.8 * gulp + 0.5 * rest
      claw.to(.folded, gulp)
      claw.to(.wide, voice)
      claw.elbow += 0.14 * shiver - 0.35 * clap
      tail.to(.wide, 0.8 * voice)
      tail.elbow -= 0.3 * clap
      each { i, s, _ in
        s.foot += bearing(i) * (0.07 * voice)
        if i == 2 || i == 3 {
          s.float(0.95 * voice, V(1, -0.2, 0), V(0.9, 0.2 + 0.4 * clap, 0.1), V(0.4, 0.95, -0.25 * shiver))
        }
      }
    }

    // It slides its hat back and shows the eyes it normally hides. The
    // globes light alternately, near, far, near.
    mutating func gaze(_ b: BattleBeat, _ weight: Float) {
      let t = b.age * (b.status ? 215 / b.statusDuration : 1)
      let stay = b.status ? 1 : weight * (1 - smooth(b.impact, 4, 24))
      let hide = pulse(t, 5, 30, 38, 56) * stay
      let stare = pulse(t, 42, 76, 154, 198) * stay
      let beat = sin(t * 0.16)
      shift += V(0, -0.05 * hide - 0.11 * stare, -0.05 * hide + 0.17 * stare)
      angles += V(0.17 * hide - 0.06 * stare, 0, nearSide * 0.05 * beat * stare)
      lean.x -= 0.17 * stare
      pump += 0.06 * hide - 0.03 * stare
      flap += SIMD4(-0.4 * hide + 0.66 * stare, 0.1 * stare, 0.14 * stare, 0.14 * stare)
      blink += hide
      let first: Float = max(0, beat), second: Float = max(0, -beat)
      shine += (nearSide > 0 ? SIMD2(first, second) : SIMD2(second, first)) * (0.13 * stare)
      jewel += (0.25 + 0.15 * sin(t * 0.32)) * stare
      claw.to(Pincer(0.7, 0.3 * beat, 0, 0.1, -0.2, -0.1, -0.1), stare)
      tail.to(.cocked, 0.5 * stare)
      each { i, s, near in
        guard i < 4 else { return }
        // The four in front weave to and fro like a charmer's snakes.
        let k = beat * near + Float(i / 2) * 0.4
        s.float(0.96 * stare, V(0.7, -0.5, 0.3 * k), V(0.55, 0.2, 0.55 * k), V(-0.1, 1, 0.9 * k))
      }
    }

    // Weather, barriers and rest all begin by walking the clubs in and
    // rising. Then the ring of stalks unfolds and holds the shape overhead.
    mutating func conjure(_ b: BattleBeat, _ weight: Float) {
      let t = b.age * (b.status ? 215 / b.statusDuration : 1)
      let stay = b.status ? 1 : weight * (1 - smooth(b.impact, 4, 24))
      let gather = pulse(t, 4, 40, 50, 72) * stay
      let open = pulse(t, 50, 92, 146, 190) * stay
      let settle = pulse(t, 172, 190, 193, 213) * stay
      let wall = b.move == .protect || b.move == .lightScreen || b.move == .reflect
      let sleepy = b.move == .rest || b.move == .amnesia || b.move == .calmMind || b.move == .yawn
      let turnAbout = sin(t * 0.055) * open
      shift.y += -0.13 * gather + (sleepy ? -0.1 : 0.03) * open - 0.07 * settle
      angles += V(0.13 * gather - (wall ? -0.07 : 0.12) * open, 0.13 * turnAbout * nearSide, 0.03 * turnAbout)
      pump += 0.10 * gather - (sleepy ? -0.05 : 0.09) * open + 0.07 * settle
      brim(-0.32 * gather + (sleepy ? -0.2 : 0.42) * open - 0.2 * settle)
      flap += SIMD4(sin(t * 0.13), -sin(t * 0.13), cos(t * 0.13), -cos(t * 0.13)) * (0.09 * open)
      shine += SIMD2(repeating: (0.05 + 0.035 * sin(t * 0.13)) * open)
      jewel += 0.4 * open
      blink += gather + (sleepy ? 1 : 0.12) * open
      claw.to(.folded, gather)
      claw.to(wall ? Pincer(0.95, 0, 0, 0.1, -0.5, -0.1, -0.1) : .wide, open * (sleepy ? 0.2 : 1))
      tail.to(wall ? .folded : .wide, open * (sleepy ? 0.2 : 0.85))
      each { i, s, _ in
        s.foot -= bearing(i) * (0.11 * gather)
        guard i / 2 == 1 || i / 2 == 3 || (wall && i < 2) else { return }
        let ripple = sin(t * 0.13 - Float(i) * 0.63)
        let w = (sleepy ? 0 : 0.97) * open
        s.float(w, V(1, -0.15, 0), V(0.75, 0.55 + 0.12 * ripple, 0.2 * turnAbout),
                V(wall ? -0.5 : 0.35, 1, 0.45 * ripple))
      }
    }

    // Four stalks go out and fasten on. Mouthfuls travel up them one after
    // another and the bell grows as each arrives.
    mutating func drain(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let stay = b.move == .absorb ? 1 : weight * (1 - smooth(h, 14, 33))
      let coil = pulse(t, 5, 34, 41, 58) * stay
      let out = (b.move == .absorb ? max(b.force, b.pressure) : smooth(t, 44, 76)) * stay
      let gain = b.move == .absorb ? b.restore : pulse(h, 1, 12, 17, 35)
      let clock = t + max(0, h)
      let swallow = sin(clock * 0.105) * out
      shift += V(0, -0.08 * coil - 0.09 * out + 0.06 * gain, -0.07 * coil + 0.12 * out - 0.09 * gain)
      angles += V(0.08 * coil + 0.13 * out - 0.15 * gain, 0, 0)
      pump += 0.05 * coil - 0.045 * swallow - 0.11 * gain
      brim(0.2 * coil - 0.1 * out + 0.08 * swallow + 0.3 * gain)
      flap.x += 0.2 * out
      shine += SIMD2(repeating: 0.03 * out + 0.03 * swallow + 0.12 * gain)
      jewel += 0.2 * out + 0.4 * gain
      blink += 0.3 * out + 0.6 * gain
      claw.to(.cocked, 0.62 * out)
      tail.to(.wide, 0.4 * out)
      each { i, s, near in
        guard i < 4 else { return }
        let x = (i % 2 == 0 ? 1 : -1) * (i < 2 ? Float(0.25) : 0.47)
        let wave = sin(clock * 0.105 - Float(i) * 0.8)
        let goal = V(x, 0.62 + 0.05 * wave + (i < 2 ? 0 : 0.13), i < 2 ? 1.27 : 0.96)
        s.hold(goal, V((i % 2 == 0 ? 1 : -1) * 0.7, 0.3 * near + 0.2, 0.1), smooth(out, 0.04, 0.9))
        for k in 0..<4 {
          let run = (clock * 0.021 + Float(i) * 0.23).truncatingRemainder(dividingBy: 1)
          s.swell[k] += 0.34 * out * bow(2.4 * (1.02 - Float(k) * 0.3 - run) + 0.5)
        }
      }
    }

    // Sit down hard on ten springs, clap the bell shut and go. The pincer
    // comes over the top and the two long stalks close behind it.
    mutating func lunge(_ b: BattleBeat, _ weight: Float, _ stage: Pose, _ actor: Float) {
      let t = b.performanceAge
      let tick = b.contact ?? 0
      let late: Float = b.move == .tackle && b.side < 0 ? 5 : b.move == .pound ? 4 : 0
      let hit = max(5, collision(b) + late)
      let slash = b.move == .cut || b.move == .scratch || b.move == .furyCutter || b.move == .leafBlade
      let strike = smooth(tick, 0, hit)
      let wait = weight * (1 - strike)
      let crouch = pulse(t, 7, 58, 78, 106) * wait
      let clap = pulse(t, 84, 98, 103, 131) * wait
      let ready = smooth(t, 34, 94) * wait
      let rush = smooth(t, 92, 146) * wait
      let drive = strike * (1 - smooth(tick, hit + 5, hit + 17))
      let shock = pulse(tick, hit - 1, hit + 2, hit + 3, hit + 10)
      let away = pulse(tick, hit + 5, hit + 12, hit + 15, hit + 27)
      let land = pulse(tick, 24, 31, 32, 41)
      let hum = sin(t * 0.21) * rush
      shift += V(0, -0.2 * crouch + 0.09 * clap + 0.05 * rush - 0.06 * drive + 0.04 * away - 0.13 * land,
                 -0.12 * crouch + 0.1 * rush + 0.13 * drive - 0.1 * away)
      angles += V(-0.1 * crouch + 0.24 * rush + 0.02 * hum + 0.24 * drive - 0.27 * away + 0.1 * land,
                  nearSide * (0.27 * crouch - 0.12 * rush - 0.2 * drive + 0.14 * away),
                  nearSide * (-0.09 * crouch + 0.1 * drive))
      lean.x += -0.1 * clap - 0.09 * rush + 0.17 * shock - 0.08 * away
      pump += 0.13 * crouch - 0.17 * clap - 0.06 * rush + 0.03 * hum + 0.17 * shock - 0.08 * away + 0.12 * land
      brim(0.34 * crouch - 0.62 * clap - 0.3 * rush + 0.07 * hum + 0.42 * shock + 0.3 * away - 0.24 * land)
      flap.x += 0.2 * rush
      shine += SIMD2(repeating: 0.05 * crouch + 0.06 * shock)
      jewel += 0.3 * crouch + 0.4 * shock
      blink += 0.3 * rush + 0.8 * shock + 0.5 * land
      claw.to(.cocked, ready)
      claw.raise += 0.05 * hum
      claw.swing += nearSide * (slash ? 0.5 : 0.18) * ready
      let axis = V2(0.8, -0.6) * actor
      let distance = 2.6 - dot(stage.position, axis)
      let across = dot(stage.position, V2(axis.y, -axis.x))
      let home = Q(angle: -stage.yaw, axis: up)
      let sweep = slash ? smooth(tick, hit - 1, hit + 8) : 0.5
      let point = V(nearSide * (0.34 - 0.68 * sweep) * (slash ? 1 : 0) - across,
                    0.72 - 0.26 * sweep - stage.lift, max(0.42, distance - 0.2))
      claw.seize(home.act(point), drive)
      claw.to(.wide, 0.7 * away)
      tail.to(.cocked, 0.75 * crouch)
      tail.to(Pincer(0.95, 0, 0, 0.2, 0.62, 0.2, 0.1), max(rush, 0.8 * drive))
      trail(max(rush * 0.96, 0.96 * drive))
      let fling = max(drive, 0.6 * shock)
      each { i, s, near in
        if i < 2 {
          // They overshoot on both sides, then the clubs fold in behind.
          s.plant *= 1 - 0.95 * ready * rush
          s.near += V(0.3, 0.5, 0) * rush
          s.middle += V(0.2, 0.75, 0.3) * rush
          let goal = V((i % 2 == 0 ? 1 : -1) * (0.36 - 0.13 * shock) - across,
                       0.52 + 0.1 * near - stage.lift, max(0.45, distance - 0.06))
          s.hold(home.act(goal), V((i % 2 == 0 ? 1 : -1), 0.25, 0), fling)
        }
        s.float(0.95 * away, V(0.75, -0.7, 0), V(0.9, -0.5, 0.2 * near), V(0.35, -1, 0.35 * near))
      }
      wake *= 1 - drive
    }

    mutating func react(_ b: BattleBeat, _ weight: Float, _ stage: Pose) {
      if b.targetsSelf { return }
      let h = b.impact
      let t = h - (b.move == .doubleKick && !b.knockout ? 19 : collision(b))
      if b.missed {
        // Lean the whole tent aside on its ropes, not quite letting go.
        let slip = pulse(b.age, 44, 76, 91, 138)
        angles += V(-0.1, 0.24 * nearSide, 0.24 * nearSide) * slip
        pump -= 0.07 * slip
        brim(0.2 * slip)
        flap.x += 0.24 * pulse(b.age, 98, 116, 140, 160)
        claw.to(.folded, slip)
        return
      }
      let watch = (b.status ? b.pressure : smooth(b.performanceAge, 22, b.ranged ? 74 : 120)) * weight
      let brace = watch * (1 - smooth(t, 0, 7))
      let strain = b.pressure * weight * (1 - smooth(t, 1, 8))
      let first = b.move == .doubleKick && !b.knockout ? pulse(h, 7, 10, 11, 18) : 0
      let shock = pulse(t, 0, 3, 4, 13) + first
      let end = 1 - smooth(h, 30, 38)
      let whip = pulse(t, 1, 8, 10, 24) * end
      let sag = pulse(t, 10, 18, 20, 33) * end
      let fall = b.knockout ? smooth(t, 7, 26) : 0
      let shake = sin((b.age + max(0, h)) * 0.41) * strain
      // Pull the brim down over the eyes, plant wide and put the hook up.
      shift += V(0, -0.09 * brace - 0.10 * shock - 0.09 * sag, -0.05 * brace - 0.15 * shock + 0.06 * sag)
      angles += V(0.15 * brace - 0.32 * shock + 0.21 * sag, nearSide * (-0.1 * brace + 0.24 * shock),
                  nearSide * (-0.17 * shock + 0.13 * sag) + 0.03 * shake)
      lean += V(0.24 * shock - 0.2 * whip + 0.12 * sag, 0, nearSide * (0.17 * shock - 0.14 * whip))
      pump += 0.055 * brace + 0.21 * shock - 0.13 * whip + 0.08 * sag
      brim(-0.13 * brace - 0.34 * shock + 0.62 * whip - 0.32 * sag)
      flap += SIMD4(-0.24 * brace, 0.06 * shake, 0.08 * shake, -0.08 * shake)
      shine -= SIMD2(repeating: 0.03 * shock)
      blink += 0.26 * brace + 0.35 * strain + shock + 0.6 * sag
      claw.to(Pincer(0.72, 0, 0, 0.05, -0.42, -0.1, -0.1), brace)
      claw.to(.wide, whip)
      tail.to(.wide, 0.8 * shock)
      tail.to(.cocked, 0.45 * whip)
      each { i, s, near in
        s.foot += bearing(i) * (0.06 * brace)
        let struck: Float = i < 4 ? 0.9 : i > 7 ? 0.35 : 0.6
        let late = pulse(t - Float(i / 2) * 1.2, 0, 7, 9, 22) * end * (1 - fall)
        s.float(struck * late, V(0.85, -0.7, 0), V(1, -0.2, 0.3 * near), V(0.55, 0.35, 0.5 * near))
      }
      if fall > 0 {
        // The water goes out of it. The bell drops straight down through
        // the ring, knees out, and the brim settles over the slack ropes.
        let bounce = pulse(t, 24, 29, 30, 38)
        let spill = smooth(t, 12, 33)
        shift += (V(0.03 * nearSide, -1.06 + 0.05 * bounce, -0.05) - shift) * fall
        angles += (V(0.13, 0.12 * nearSide, 0.12 * nearSide) - angles) * fall
        pump += (0.23 - 0.07 * bounce - pump) * spill
        flap += (SIMD4(-0.18, -0.12, -0.15, -0.15) - flap) * spill
        flap += SIMD4(repeating: 0.2 * pulse(t, 14, 22, 23, 32))
        lean += (V(0.08, 0, 0.12 * nearSide) - lean) * spill
        shine += (SIMD2(repeating: -0.045) - shine) * spill
        jewel *= 1 - spill
        blink += fall
        claw.to(.limp, fall)
        claw.swing += (0.35 * nearSide - claw.swing) * fall
        tail.to(.limp, fall)
        tail.swing += (-0.3 * nearSide - tail.swing) * fall
        each { i, s, near in
          let r = bearing(i), around = V(-r.z, 0, r.x)
          let k = i / 2
          let far = [1.3, 1.24, 1.19, 1.15, 1.03][k] + 0.03 * near
          let drift: Float = [0.16, -0.12, 0.1, -0.17, 0.2][k] * near
          s.hold(r * far + around * drift + up * 0.03, r * 0.35 + up * 0.6 + around * (3 * drift),
                 smooth(t, 6 + Float(k), 27 + Float(k)))
        }
      }
    }

    // A king's salute. It leaps from a deep squat, lands on ten feet, then
    // sends one wave round the raised ring and claps both pincers.
    mutating func reign(_ t: Float, _ hold: Float, _ jump: Bool) {
      let squat = pulse(t, 0, 11, 13, 21)
      let leap = pulse(t, 13, 24, 28, 40)
      let land = pulse(t, 36, 42, 44, 56)
      let raise = max(hold, pulse(t, 40, 54, 68, 82))
      let clack = pulse(t, 52, 57, 58, 62) + pulse(t, 64, 69, 70, 74)
        + hold * pow(max(0, sin(t * 0.13)), 6)
      shift.y += -0.17 * squat + (jump ? 0.34 : 0.12) * leap - 0.14 * land + 0.035 * raise
      angles += V(0.12 * squat - 0.2 * leap + 0.11 * land - 0.13 * raise,
                  nearSide * (0.3 * leap - 0.1 * raise), 0)
      pump += 0.13 * squat - 0.17 * leap + 0.13 * land - 0.05 * raise
      brim(-0.2 * squat + 0.62 * leap - 0.3 * land + 0.3 * raise)
      flap += SIMD4(sin(t * 0.17), -sin(t * 0.17), cos(t * 0.17), -cos(t * 0.17)) * (0.1 * raise)
      flap.x += 0.2 * raise
      shine += SIMD2(repeating: 0.09 * leap)
      shine += SIMD2(1 + sin(t * 0.17), 1 - sin(t * 0.17)) * (0.05 * raise)
      jewel += 0.3 * leap + 0.4 * raise
      blink += 0.8 * squat + 0.9 * land
      claw.to(.folded, squat)
      claw.to(.cocked, max(leap, raise))
      tail.to(.cocked, max(leap, raise))
      claw.elbow += (0.5 * raise - 0.75 * clack)
      claw.hook -= 0.2 * clack
      tail.elbow += (0.4 * raise - 0.65 * clack)
      if jump || leap > 0.3 {
        let off = jump ? leap : 0
        each { i, s, near in
          s.float(off, V(0.5, -1, 0), V(0.62, -0.75, 0.2 * near), V(0.95, -0.35, 0.3 * near))
        }
      }
      each { i, s, near in
        guard i / 2 == 0 || i / 2 == 1 || i / 2 == 3 else { return }
        let ripple = sin(t * 0.17 - Float(i / 2) * 0.9 - (near > 0 ? 0 : 0.6))
        s.float(0.97 * raise, V(1, -0.25, 0), V(0.8, 0.45 + 0.2 * ripple, 0.1 * near),
                V(0.15 + 0.3 * ripple, 1, 0.5 * ripple * near))
      }
    }
  }

  // Ticks between the HP write and each effect's visible contact.
  private static func collision(_ b: BattleBeat) -> Float {
    let t = b.performanceAge
    switch b.move {
    case .cut, .scratch:
      let cut = b.move == .cut
      let ready = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready)
    case .pursuit, .furyCutter:
      let cut = b.move == .furyCutter
      let ready = smooth(t, 32, cut ? 69 : 81) * (1 - smooth(b.age, 211, 262))
      return (cut ? 6 : 7) + 3 * (1 - ready)
    case .peck:
      return 4 + (7 * (1 - smooth(b.age, 26, 73) * (1 - smooth(b.age, 225, 263)))).rounded()
    case .shadowBall:
      return 4 + (4 * (1 - smooth(t, 68, 138) * (1 - smooth(b.age, 216, 263)))).rounded()
    case .bide, .rockSmash: return 8
    case .poisonSting, .facade, .rollout, .lowKick, .dig, .doubleKick: return 7
    case .headbutt, .spark, .armThrust, .rockSlide: return 6
    case .bite, .thunderShock: return 4
    case .mudSlap: return 3
    case .waterGun, .ember: return 2
    default: return 0
    }
  }

  private static func frame(_ q: Q, _ pivot: V, _ to: V, _ size: V = V(repeating: 1)) -> M {
    var m = M(q)
    m.columns.0 *= size.x
    m.columns.1 *= size.y
    m.columns.2 *= size.z
    m.columns.3 = SIMD4(to - q.act(pivot * size), 1)
    return m
  }
  private static func apply(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Five hinges in a chain. The closed form for two bones takes over from
  // the hand-set angles when the tip has to be somewhere exactly.
  private static func pose(_ given: Pincer, _ start: Int, _ outward: Float, _ ground: Float,
                           _ joints: [RescueJoint], _ result: inout [M]) {
    var claw = given
    let socket = joints[start].pivot, elbow = joints[start + 2].pivot
    let tip = (start == fore ? V(0, 360, 253) : V(0, 235, -4)) / 768
    // Whatever the body does, the point is drawn up before it digs in.
    for _ in 0..<5 {
      var bend = claw.elbow
      var root = Q(angle: claw.swing, axis: up) * Q(angle: -outward * claw.raise, axis: right)
      if claw.grip > 0 {
        let a = length(elbow - socket), b = length(tip - elbow)
        func interior(_ d: Float) -> Float { acos(min(1, max(-1, (a * a + b * b - d * d) / (2 * a * b)))) }
        let goal = apply(result[0].inverse, claw.target) - socket
        let reach = min(a + b - 0.012, max(abs(a - b) + 0.03, length(goal)))
        let open = interior(reach) - interior(length(tip - socket))
        let hand = elbow + Q(angle: -outward * open, axis: right).act(tip - elbow) - socket
        root = simd_slerp(root, Q(from: normalize(hand), to: normalize(goal)), claw.grip)
        root = Q(angle: claw.roll * claw.grip, axis: normalize(goal)) * root
        bend += (open - bend) * claw.grip
      }
      let loose = 1 - claw.grip
      let turns = [0, claw.arm * loose, bend, claw.blade * loose, claw.hook * loose]
      for k in 0..<5 {
        let q = k == 0 ? root : Q(angle: -outward * turns[k], axis: right)
        let p = joints[start + k].pivot
        result[start + k] = result[joints[start + k].parent] * frame(q, p, p)
      }
      let low = ground + 0.03 - apply(result[start + 4], tip).y
      if low <= 0 { return }
      claw.raise += 0.9 * low / max(0.2, length(tip - socket))
      claw.elbow += 0.5 * low
      claw.target.y += low
    }
  }

  // Walk down one stalk in short lengths. A planted stalk is the circular arc
  // of its own length that joins the moving neck to the still club, so it
  // buckles outwards when the bell drops and never slides or stretches. The
  // stub that grows out of the face eases into it, and the arc is aimed again
  // until the sole is back on its mark.
  private static func trace(_ s: Stalk, _ i: Int, _ wake: V, _ ground: Float, _ joints: [RescueJoint], _ result: inout [M]) {
    let start = stalk + 4 * i, pair = i / 2
    var top = neck[pair]
    if i % 2 == 1 { top.x = -top.x }
    let size = top.y - sole[pair]
    let marks = (0..<4).map { (top.y - joints[start + $0].pivot.y) / size }
    let origin = apply(result[0], top)
    let down = -normalize(V(result[0].columns.1.x, result[0].columns.1.y, result[0].columns.1.z))
    let out = bearing(i), around = V(-out.z, 0, out.x)
    var foot = s.foot
    foot.y = ground + (foot.y - ground) * s.plant
    var goal = foot
    var direction = down, sideways = V.zero
    var half: Float = 0

    func aim() {
      let chord = goal - origin
      let far = max(0.05, length(chord))
      direction = chord / far
      let ratio = min(0.9995, far / size)
      var lo: Float = 0, hi = Float.pi * 0.93
      for _ in 0..<14 {
        let mid = (lo + hi) * 0.5
        if sin(mid) > mid * ratio { lo = mid } else { hi = mid }
      }
      half = lo
      let lateral = s.bend - direction * dot(s.bend, direction)
      sideways = length_squared(lateral) > 1e-5 ? normalize(lateral) : out
    }
    // Slumped on the grass there is no room below to ease into.
    let root = 0.86 * smooth(origin.y, 0.2, 0.62) * (0.2 + 0.8 * smooth(-direction.y, 0.1, 0.8))
    // Swing by angle, always round the outside of the ring. Averaging the
    // vectors snaps over when a lifted club points opposite to a planted one.
    func polar(_ d: V) -> V2 {
      var a = atan2(dot(d, out), -d.y)
      if a < -2.2 { a += 2 * .pi }
      return V2(a, asin(min(1, max(-1, dot(d, around)))))
    }
    func tangent(_ u: Float, _ plant: Float) -> V {
      let angle = half * (1 - 2 * u)
      var arc = direction * cos(angle) + sideways * sin(angle)
      let v = 1 - u
      if plant < 0.999 {
        var f = s.near * (v * v) + s.middle * (2 * u * v) + s.end * (u * u)
        f = out * f.x + up * f.y + around * f.z + wake * u
        let free = length_squared(f) > 0.01 ? normalize(f) : -up
        let a = polar(normalize(arc)), b = polar(free)
        let m = b + (a - b) * plant
        arc = (out * sin(m.x) - up * cos(m.x)) * cos(m.y) + around * sin(m.y)
      }
      let stub = root * (1 - smooth(u, -0.06, 0.34))
      return normalize(arc + (down - arc) * stub)
    }
    let steps = 18
    let link = size / Float(steps)
    aim()
    for _ in 0..<4 {
      var tip = origin
      for k in 0..<steps { tip += tangent((Float(k) + 0.5) / Float(steps), 1) * link }
      goal += foot - tip
      aim()
    }
    // A loose club takes weight as it nears the grass, so the stalk buckles
    // along its whole length and never folds at one hinge.
    var plant = s.plant
    if plant < 0.995 {
      var y = origin.y
      for k in 0..<steps { y += tangent((Float(k) + 0.5) / Float(steps), plant).y * link }
      let end = tangent(0.9, plant).y
      let deep = ground + 0.07 * sqrt(max(0, 1 - end * end)) - y
      plant += (1 - plant) * smooth(deep, -0.2, 0.08)
    }
    var center = origin
    var path = [V](), lean = [V]()
    for k in 0..<steps {
      let a = Float(k) / Float(steps), b = Float(k + 1) / Float(steps)
      let t = tangent((a + b) * 0.5, plant)
      while path.count < 4 && marks[path.count] <= b + 1e-5 {
        lean.append(tangent(marks[path.count], plant))
        path.append(center + t * ((marks[path.count] - a) * size))
      }
      center += t * link
    }
    path.append(path[3] + lean[3] * ((1 - marks[3]) * size))

    // A loose club rolls onto its side when it meets the grass.
    let old = path
    let reach = (0..<4).map { length(old[$0 + 1] - old[$0]) }
    for _ in 0..<6 {
      for k in 1..<5 {
        let d = (path[k] - path[k - 1]) / max(1e-4, length(path[k] - path[k - 1]))
        let thick: Float = k > 2 ? 0.078 : 0.03
        path[k].y = max(path[k].y, ground + thick * sqrt(max(0, 1 - d.y * d.y)) * (1 - plant))
      }
      for k in 1..<5 {
        let d = path[k] - path[k - 1]
        path[k] = path[k - 1] + d * (reach[k - 1] / max(1e-4, length(d)))
      }
    }
    for k in 0..<4 {
      let was = normalize(old[k + 1] - old[k]), now = normalize(path[k + 1] - path[k])
      let along = dot(was, now) > 0.99999 ? lean[k] : Q(from: was, to: now).act(lean[k])
      let fat = 1 + s.swell[k]
      result[start + k] = frame(
        Q(from: -up, to: along), joints[start + k].pivot, path[k], V(fat, 1, fat))
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[bell].name == "Bell", joints[lids].name == "Lids",
      joints[fore].name == "ForeSocket", joints[hind].name == "HindSocket",
      joints[stalk].name == "LStalkA1", joints[59].name == "RStalkE4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    let finish = event.inBattle ? event.finish : nil
    let won = !hero && finish?.won == false
    let cheer = hero ? finish?.cheer ?? 0 : 0
    let shot = event.inBattle ? event.shot : nil

    var stage = Pose(position: .zero, yaw: 0)
    var busy = max(won ? 1 : 0, pulse(cheer, 0, 10, 62, 80))
    var weight: Float = 0
    var drift = V2.zero, speed: Float = 0
    if let b = shot {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end)
      let done = b.knockout && b.side != side ? 0 : smooth(b.impact, 19, 37)
      busy = max(busy, smooth(b.age, 0, 26) * weight * (1 - done))
      // Where the marker was a moment ago tells the ropes which way to pull.
      func earlier(_ d: Float) -> V2 {
        var past = b, p = Pose(position: .zero, yaw: 0)
        past.age = max(0, b.age - d)
        past.contact = b.contact.flatMap { $0 >= d ? $0 - d : nil }
        past.apply(&p, actor: side)
        return p.position
      }
      drift = (earlier(2) - earlier(8)) / 6
      speed = length(stage.position - earlier(4)) / 4
    }
    var m = Motion(event.tick, near, busy)
    let axis = V2(0.8, -0.6) * side
    func local(_ p: V2) -> V { V(dot(p, V2(axis.y, -axis.x)), 0, dot(p, axis)) }
    let unturn = Q(angle: -stage.yaw, axis: up)
    let flow = unturn.act(local(drift)) * -24
    m.wake = flow * min(1, 0.8 / max(0.8, length(flow)))

    // A small shove moves the bell and leaves the clubs behind. Once it is
    // under way they let go, trail, and find new ground beneath it.
    let moved = local(stage.position)
    let gone = length(moved)
    let hang = max(smooth(stage.lift, 0.09, 0.26), smooth(speed, 0.007, 0.02) * smooth(gone, 0.16, 0.44))
    let anchor = 1 - smooth(gone, 0.12, 0.42)
    m.each { i, s, _ in
      let world = unturn.act(s.foot - moved)
      s.foot += (V(world.x, s.foot.y, world.z) - s.foot) * anchor
      s.foot.y -= stage.lift * (1 - hang)
    }
    m.trail(0.94 * hang)
    // Going under, the clubs slip through the surface ahead of the bell.
    var ground = -stage.lift
    if let b = shot, b.side == side, b.move == .dig || b.move == .dive {
      let under = smooth(-stage.lift, -0.22, 0.12)
      m.trail(under * weight, tuck: 1)
      ground -= 2.2 * under * weight
    }

    if let b = shot {
      if b.side != side {
        m.react(b, weight, stage)
      } else {
        switch b.move {
        case .poisonSting: m.sting(b, weight, stage)
        case .absorb, .megaDrain, .gigaDrain: m.drain(b, weight)
        case .supersonic, .screech, .growl, .roar, .howl: m.resonate(b, weight)
        case .leer, .confuseRay, .hypnosis, .confusion, .psychic, .futureSight, .thunderWave: m.gaze(b, weight)
        default:
          if b.targetsSelf || b.status || b.move == .hail || b.move == .surf || b.move == .blizzard {
            m.conjure(b, weight)
          } else if b.ranged {
            m.cannon(b, weight, stage)
          } else {
            m.lunge(b, weight, stage, side)
          }
        }
        if b.knockout && cheer == 0 {
          let t = (b.impact - 34) * 1.4
          m.reign(t, won ? smooth(t, 44, 62) : 0, true)
        }
      }
    } else if won {
      m.reign(Float(event.tick % 7300) + 82, 1, false)
    } else if event.inBattle {
      let t = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      if t >= 0 && t < 70 { m.enter(t, hero ? 29 : 27) }
    }
    if cheer > 0 {
      m.reign(cheer, 0, false)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
      stage.lift += 0.28 * spring
      m.each { _, s, near in
        s.float(smooth(spring, 0.05, 0.6), V(0.5, -1, 0), V(0.62, -0.75, 0.2 * near), V(0.95, -0.35, 0.3 * near))
      }
    }

    var result = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let waist = joints[0].pivot
    result[0] = frame(turn(m.angles + V(0.3 * stage.tilt, 0, 0)), waist, waist + m.shift)
    func hinge(_ i: Int, _ q: Q, _ size: V = V(repeating: 1)) {
      let p = joints[i].pivot
      result[i] = result[joints[i].parent] * frame(q, p, p, size)
    }
    // Keep the volume of the water constant.
    let tall = 1 - min(0.27, max(-0.2, m.pump))
    let wide = 1 / sqrt(tall)
    hinge(bell, turn(m.lean), V(wide, tall, wide))
    let flap = simd_clamp(m.flap, SIMD4(repeating: -0.62), SIMD4(repeating: 0.72))
    hinge(brow, Q(angle: -flap.x, axis: right))
    hinge(brow + 1, Q(angle: flap.y, axis: right))
    hinge(brow + 2, Q(angle: flap.z, axis: front))
    hinge(brow + 3, Q(angle: -flap.w, axis: front))
    hinge(globe, still, V(repeating: 1 + m.shine.x))
    hinge(globe + 1, still, V(repeating: 1 + m.shine.y))
    hinge(jewel, still, V(repeating: 1 + 0.4 * m.jewel))
    var lid = M(1)
    lid.columns.3 = SIMD4(V(0, -0.0915, -0.034) * min(1, max(0, m.blink)), 1)
    result[lids] = result[0] * lid
    pose(m.claw, fore, 1, ground, joints, &result)
    pose(m.tail, hind, -1, ground, joints, &result)
    for i in 0..<10 { trace(m.stalks[i], i, m.wake, ground, joints, &result) }

    let undo = M(Q(angle: -stage.tilt, axis: right))
    return result.map { undo * $0 }
  }
}
