import simd

// The HP write freezes the announcement. Spend a few more display ticks
// crossing the gap if it arrived before the climb or the first exhalation.
// With no write, both actors must be back on their marks by age 264.
private struct SoarCue {
  let age, hit, arrival, hold: Float
  var time: Float { age + max(0, hit) }
  var contact: Float { hit - arrival }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }

  init(_ beat: BattleBeat, lag: Float = 0) {
    let h = beat.missed ? -1 : beat.impact
    age = beat.age - max(0, lag - max(0, h))
    hit = h - lag
    hold = 1 - smooth(age, 215, 262)
    let ready = smooth(age, 27, 69) * hold
    arrival = (beat.move.rawValue == "fly" ? 8 : 4) + (5 * (1 - ready)).rounded()
  }

  // Local x runs along the spread wings, local y along the attack line.
  // Bank into the climb, float through a broad S and tip one wing to
  // sight the mark. On a miss the shared dodge takes the victim clear.
  func flight(missed: Bool = false) -> Pose {
    let gather = clock.envelope(.announce, 2, 19, 23, 34)
    let spring = clock.envelope(.announce, 20, 32, 37, 54)
    let climb = smooth(age, 23, 55)
    let turn = clock.envelope(.announce, 27, 49, 52, 85)
    let glide = smooth(age, 51, 90)
    let circle = (age - 86) * 0.073
    let bank = sin(circle) * glide
    let beat = cos(2 * circle) * glide
    let air = climb * hold
    let t = missed ? age - 76 : hit
    let u = min(1, max(0, t / arrival))
    let dive = u * (0.26 + 0.74 * u)
    let line = smooth(u, 0, 1)
    let roll = smooth(u, 0, 0.72)
    let down = 1 - smooth(t, arrival, arrival + 3)
    let drive = dive * down
    let release = arrival + 2
    let back = min(1, max(0, (t - release) / (31 - release)))
    let arc = 4 * back * (1 - back)
    let flare = smooth(t, arrival, release + 3) * (1 - smooth(t, 21, 30))
    let home = 1 - smooth(back, 0, 1)
    let shoulder = line * (1 - smooth(t, arrival, release + 3))
    let land = smooth(t, 28, 31) * (1 - smooth(t, 32, 37))
    let settle = clock.envelope(.announce, 255, 261, 261, 263) * (1 - line)

    var p = Pose(position: .zero, yaw: 0)
    let reach = 0.48 * climb + 0.18 * glide - 0.14 * beat - 0.12 * bank
    let sweep = 0.53 * turn + 0.16 * glide - 0.38 * bank
    p.position.y = (reach * hold - 0.11 * gather) * (1 - dive)
    // Lead with one shoulder. Counter the yaw with a lateral step so
    // the short bill lands at (.00, .65, 2.18) relative to the mark.
    p.position.y += 1.412 * dive * home + 0.076 * line * (1 - down) * home
    p.position.x = sweep * hold * (1 - line) + 0.225 * shoulder - 0.41 * arc
    p.yaw = (0.35 * spring - 0.40 * turn - 0.19 * cos(circle) * glide) * hold * (1 - roll)
    p.yaw += -0.285 * shoulder - 0.48 * flare + 0.19 * arc
    p.tilt = (0.16 * gather - 0.32 * spring + 0.13 * turn + 0.18 * glide * hold) * (1 - roll)
    let pullUp = smooth(t, arrival, arrival + 6)
    p.tilt += 0.67 * roll * (1 - pullUp) - 0.29 * flare + 0.12 * (land + settle)
    p.action.x = 0.25 * gather * (1 - line) + 0.15 * drive + 0.21 * (land + settle)
    p.action.y = 0.73 * spring * (1 - line) + 0.89 * flare
    p.action.z = (0.45 * turn + 0.32 * bank * hold) * (1 - line) - 0.39 * flare

    // The toes pivot on launch. The dive accelerates through the last
    // third, checks hard at the shoulder, then vaults away on the flare.
    let toe = 0.083 * gather + 0.17 * spring
    let height = toe + (1.34 + 0.20 * turn - 0.09 * glide + 0.10 * beat) * air
    let vault = 4 * u * (1 - u)
    p.lift = height * (1 - dive) + (0.73 + 0.33 * vault) * vault * (1 - air)
    p.lift += (0.51 + 0.222 * down) * dive * (1 - back) + 0.66 * arc
    p.lift += 0.064 * (land + settle)
    return p
  }

  func exhale() -> Pose {
    let dip = clock.envelope(.announce, 1, 13, 15, 28)
    let fill = clock.envelope(.announce, 12, 41, 45, 58)
    let fire = smooth(age, 45, 58) * hold
    let punch = clock.envelope(.announce, 46, 56, 58, 72)
    let recoil = clock.envelope(.announce, 56, 68, 69, 91)
    let press = smooth(hit, 0, arrival)
    let flow = fire + (1 - fire) * press
    let pulse = sin((time - 54) * 0.39)
    let brace = flow * (1 - smooth(hit, 9, 22))
    let close = clock.envelope(.hit, 8, 13, 14, 21)
    let step = clock.envelope(.hit, 17, 24, 24, 32)
    let catchFoot = clock.envelope(.hit, 28, 32, 32, 37)
    let wind = 1 - press
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = (0.046 * dip - 0.135 * fill + 0.071 * punch - 0.11 * recoil) * wind
    p.position.y += 0.092 * brace - 0.14 * close - 0.042 * step
    p.tilt = (0.117 * dip - 0.23 * fill + 0.069 * punch - 0.06 * recoil) * wind
    p.tilt += (0.17 + 0.025 * pulse) * brace - 0.22 * close + 0.089 * catchFoot
    p.yaw = (-0.18 * fill + 0.09 * dip) * wind + 0.046 * pulse * brace + 0.13 * step
    p.action.x = (0.18 * dip - 0.055 * fill + 0.054 * punch) * wind
    p.action.x += (0.087 + 0.02 * pulse) * brace + 0.12 * close + 0.15 * catchFoot
    p.action.y = 0.76 * fill * wind + 0.92 * brace
    p.action.z = 0.065 * fill * wind - 0.04 * pulse * brace - 0.066 * step
    p.lift = max(0.53 * p.tilt, -0.18 * p.tilt) + 0.22 * abs(p.action.z) + 0.094 * step
    return p
  }

  func recoil(fly: Bool) -> Pose {
    let t = contact
    var p = Pose(position: .zero, yaw: 0)
    guard t > 0 else { return p }
    let crush = smooth(t, 0, 2) * (1 - smooth(t, 3, 8))
    let u = min(1, max(0, (t - 1) / (fly ? 12 : 14)))
    let arc = 4 * u * (1 - u)
    let plant = smooth(t, 10, 14) * (1 - smooth(t, 15, 20))
    let home = smooth(hit, max(arrival + 15, 22), 36)
    let step = 4 * home * (1 - home)
    let slip = u * (2 - u) * (1 - home)
    if fly {
      // The blow folds the leading shoulder down, then skips the rear
      // foot sideways. Unwind on the second, much shorter step.
      p.position = V2(0.19, -0.48) * slip
      p.tilt = 0.22 * crush - 0.32 * arc + 0.16 * plant
      p.yaw = 0.42 * arc + 0.14 * slip - 0.17 * step
      p.action.z = -0.25 * arc + 0.09 * step
      p.action.x = 0.32 * crush + 0.21 * plant
      p.lift = 0.29 * arc + 0.097 * step
      p.flash = 0.42 * crush
    } else {
      // The pressure builds behind the initial sting. Two uneven
      // shudders run through the neck while the heels plough backwards.
      let heat = smooth(t, 1, 5) * (1 - smooth(t, 11, 17))
      let shake = sin(t * 1.37) * heat
      p.position = V2(-0.08, -0.54) * slip
      p.tilt = -0.17 * crush - 0.21 * heat + 0.073 * shake + 0.14 * plant
      p.yaw = -0.19 * slip + 0.11 * shake + 0.12 * step
      p.action.z = 0.12 * heat - 0.044 * shake
      p.action.x = 0.19 * crush + 0.11 * heat + 0.15 * plant
      p.lift = 0.077 * arc + 0.118 * step
      p.flash = 0.31 * crush + 0.12 * (heat + shake)
    }
    p.lift += max(0.42 * p.tilt, -0.22 * p.tilt)
    return p
  }
}

extension BattleBeat {
  func poseSoar(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let fly = move.rawValue == "fly"
    guard fly || move.rawValue == "dragon breath" else { return false }
    let cue = SoarCue(self)
    let delta = casting ? (fly ? cue.flight(missed: missed) : cue.exhale()) : cue.recoil(fly: fly)
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.lift += delta.lift
    p.tilt += delta.tilt
    p.yaw += delta.yaw
    p.action += delta.action
    p.flash += delta.flash
    if !casting && knockout && !missed {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// Match the unskinned creature pass. The supplied root already includes
// lift and the .012 floor bias. Historical samples add only the difference.
private struct SoarFrame {
  typealias V = BattleInk.V
  let origin, span, crown, nose: V

  init(_ base: V, _ axis: V, _ p: Pose) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    origin = base + axis * p.position.y + side * p.position.x + up * p.lift
    let facing = axis * cos(p.yaw) + side * sin(p.yaw)
    let across = cross(up, facing)
    let vertical = up * cos(p.tilt) + facing * sin(p.tilt)
    let bank = p.action.z
    let spread = 1 + 0.31 * p.action.x
    nose = (facing * cos(p.tilt) - up * sin(p.tilt)) * spread
    span = (across * cos(bank) + vertical * sin(bank)) * spread
    crown = (vertical * cos(bank) - across * sin(bank)) * (1 - p.action.x)
  }
}

extension BattleInk {
  mutating func drawSoar(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let fly = beat.move.rawValue == "fly"
    guard fly || beat.move.rawValue == "dragon breath" else { return false }
    guard !beat.missed, beat.impact < 37 else { return true }
    let cue = SoarCue(beat)
    let up = V(0, 1, 0)
    let side = cross(up, axis)

    // Undo the live target's root and the swing of its .52 chest socket.
    // The pressure wave and torn grass must stay where the blow landed.
    let victim = cue.recoil(fly: fly)
    let facing = axis * cos(victim.yaw) + side * sin(victim.yaw)
    var chest = target + axis * victim.position.y + side * victim.position.x
    chest += facing * (0.52 * sin(victim.tilt))
    chest.y += 0.52 * (1 - cos(victim.tilt)) - victim.lift
    if beat.knockout { chest.y -= 0.57 * smooth(cue.hit, 33, 78) }

    let cast = fly ? cue.flight() : cue.exhale()
    let base = root - axis * cast.position.y - side * cast.position.x - up * cast.lift
    let frame = SoarFrame(base, axis, cast)
    if fly {
      drawFlight(beat, cue, base, frame, chest, axis, side)
    } else {
      // Regular 359, measured in the normalized battle bind. Start a
      // little inside the bill so the idle breath cannot expose a seam.
      let lip = root + frame.crown * 1.116 + frame.nose * 0.832
      drawDragonBreath(cue, lip, chest, target, axis, side, view)
    }
    return true
  }

  // Fold the wake along a bright ridge. Keep the narrow lip separate
  // from the dark underside so the silhouette survives a tight turn.
  private mutating func slipstream(
    _ power: Float, _ steps: Int, _ sample: (Int, Float) -> (V, V, V)
  ) {
    guard power > 0 else { return }
    var (spine, wing, ridge) = sample(0, 0)
    let shade = C(0.009, 0.061, 0.34, 0.77 * power)
    let sky = C(0.059, 0.51, 1, 0.48 * power)
    let blue = C(0.075, 0.63, 0.97, 0.75 * power)
    let ice = C(0.93, 1, 1, power)
    for j in 1...steps {
      let u = Float(j) / Float(steps)
      let (next, width, fold) = sample(j, u)
      let a = spine + ridge * 0.81 - wing * 0.19
      let b = next + fold * 0.81 - width * 0.19
      quad(spine - wing, next - width, b, a, shade, blue)
      quad(spine + wing, next + width, next + fold, spine + ridge, sky, blue)
      quad(a, b, next + fold, spine + ridge, ice, ice)
      spine = next
      wing = width
      ridge = fold
    }
  }

  private mutating func drawFlight(
    _ beat: BattleBeat, _ cue: SoarCue, _ base: V, _ body: SoarFrame, _ chest: V,
    _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let root = body.origin
    let h = cue.hit
    let t = cue.contact
    let cut = chest - axis * 0.42 + up * 0.13
    let mark = cut - up * 0.55
    let launch = cue.clock.envelope(.announce, 18, 29, 30, 56) * (1 - smooth(h, 0, 6))
    let dive = smooth(h, 0, cue.arrival) * (1 - smooth(t, 1, 9))
    let shear = smooth(t, 0, 4) * (1 - smooth(t, 6, 20))
    let land = cue.clock.envelope(.hit, 25, 31, 31, 37)
    let plough = mark + axis * (1.39 * smooth(t, 0, 16))
    let wash = base + axis * (0.52 - 1.34 * smooth(cue.age, 20, 56)) + up * 0.095
    let skim = V(root.x, 0.14, root.z) + axis * 0.45
    bend(
      axis, C(wash, 0.61 * launch + 0.38 * land), C(skim, 0.64 * dive),
      C(plough, 0.94 * shear))
    let tint = C(0.17, 0.64, 1, 1)
    if t >= 0 {
      let strike = axis * 0.6 - up * 0.8
      illuminate(Impact(source: C(cut, t + 1), impulse: C(strike, 0.93), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Two unequal tip vortices. Re-sample the pose across the clock
    // splice so the upper turn hangs in space as the bird drops through it.
    let air = cue.clock.envelope(.announce, 21, 33, 56, 82)
    let cruise = 0.43 * smooth(cue.age, 52, 81) * cue.hold
    let rush = cue.clock.envelope(.hit, 0, 4, 17, 33)
    let drive = max(air, cruise) * (1 - smooth(h, 0, 14))
    let wake = max(drive, rush)
    if wake > 0 {
      let delay = 19 - 9 * smooth(h, 0, cue.arrival)
      let frames = (0...22).map { i in
        let sample = SoarCue(beat, lag: delay * (1 - Float(i) / 22))
        return SoarFrame(base, axis, sample.flight())
      }
      for sign: Float in [-1, 1] {
        slipstream(wake, 22) { i, u in
          let frame = frames[i]
          let out = frame.span * sign
          let lag = 1 - u
          let curl = lag * 3.8 + 0.23 * sign
          let roll = frame.crown * cos(curl) + out * sin(curl)
          // Start on the shared leading edge, then run out to the
          // primaries. Taillow and Swellow span ±1.275 and ±1.318.
          let spill = smooth(lag, 0, 0.25)
          let wing = frame.origin + out * (0.74 + 0.55 * spill)
          let tip = wing + frame.crown * (0.65 - 0.17 * spill) + frame.nose * 0.32
          let turn = roll * (0.16 * lag) - axis * (0.91 * lag)
          let point = tip + turn - up * (0.21 * lag)
          let width = 4 * u * lag * (0.033 + 0.054 * wake) * (0.74 + u)
          let fold = (out * cos(curl) - frame.crown * sin(curl)) * (0.39 * width)
          return (point, roll * width, fold)
        }
      }
    }

    // Three staggered scythes of compressed air roll off the breast.
    // Rake across the same plane as the beak, then split at turf level.
    let bill = root + body.crown * 0.51 + body.nose * 0.65
    let start = cut + (bill - cut) * (1 - smooth(t, -4, 0))
    for i in -1...1 {
      let k = Float(i)
      let age = t - abs(k) * 0.82
      let power = smooth(age, -5, -1) * (1 - smooth(age, 4, 12))
      guard power > 0 else { continue }
      let drop = smooth(age, 0, 5)
      let open = smooth(age, 1, 11)
      slipstream(power, 18) { _, u in
        let lag = (1 - u) * (1 - 0.51 * open)
        let rake = 0.44 * drop - 0.53 * lag
        let out = (0.16 + 0.54 * open + 0.31 * lag * lag) * k
        let along = 0.87 * rake + 0.62 * rake * rake + 0.51 * open
        let height = -1.54 * rake + 0.65 * rake * rake + 0.17 * open * open
        let point = start + side * out + axis * along + up * height
        let w = (0.097 - 0.032 * abs(k)) * 4 * u * (1 - u)
        return (point, (axis + up * (0.56 + rake)) * w, side * (0.42 * w))
      }
    }

    // At the check the air fans sideways off the two shoulders. Stagger
    // the folds so the bright rim breaks into five separate points.
    if t >= 0 && t < 10 {
      let spread = (t + 1) / 11
      let power = 1 - smooth(spread, 0.31, 1)
      let sun = C(1, 0.98, 0.69, power)
      let honey = C(1, 0.41, 0.055, 0.87 * power)
      let shade = C(0.22, 0.46, 1, 0.43 * power)
      let along = up * 0.8 - axis * 0.6
      let normal = up * 0.6 + axis * 0.8
      for sign: Float in [-1, 1] {
        let out = side * sign
        let r = 0.11 + 1.04 * spread * (2 - spread)
        var heel = cut
        var lip = cut
        for i in 0...20 {
          let f = Float(i) / 20
          let turn = 1.91 * f - 0.38 + 0.17 * sign
          let dir = out * cos(turn) + normal * sin(turn)
          let scallop = sin(5 * .pi * f)
          let base = cut + dir * (r * (0.34 + 0.52 * spread))
          let point = cut + dir * (r * (0.89 + 0.22 * scallop * scallop))
          let bow = along * (r * (0.46 - 0.68 * f + 0.74 * spread))
          let edge = base + bow * 0.51
          let next = edge + (point + bow - edge) * (4 * f * (1 - f))
          if i > 0 {
            let seam = lip + (heel - lip) * 0.15
            let end = next + (edge - next) * 0.15
            quad(heel, edge, end, seam, shade, honey)
            quad(seam, end, next, lip, honey, sun)
          }
          heel = edge
          lip = next
        }
      }
    }

    // The downstroke combs the launch patch backwards. The dive peels
    // two low bow waves forwards and lifts the tips of freshly cut grass.
    for sign: Float in [-1, 1] {
      let out = side * sign
      let f = smooth(t, 0, 18 + 2 * sign)
      slipstream(shear, 18) { _, u in
        let theta = u * 2.25
        let radial = axis * cos(theta) + out * sin(theta)
        let r = (0.19 + 0.89 * f) * (0.74 + 0.24 * u)
        let crest = 0.08 + 0.44 * u * u * f
        let point = mark + axis * (0.59 * f) + radial * r + up * crest
        let width = u * (1 - u) * 0.27
        return (point, (up - radial * 0.6) * width, radial * (0.56 * width))
      }
    }
    if launch > 0 {
      turfClippings(base, -axis, side, cue.age - 20, 0.74 * launch)
    }
    if t > 0 { turfClippings(mark - up * 0.10, axis, side, t, 1 - smooth(h, 29, 36)) }
  }

  private mutating func turfClippings(
    _ start: V, _ dir: V, _ side: V, _ t: Float, _ power: Float
  ) {
    guard t > 0, power > 0 else { return }
    let up = V(0, 1, 0)
    for i in 0..<18 {
      let k = Float(i)
      let life = 14 + 10 * abs(cos(k * 3.59))
      let u = (t - 4 * abs(sin(k * 7.1))) / life
      guard u > 0, u < 1 else { continue }
      let sway = sin(k * 2.41)
      let out = dir * (0.84 + 0.67 * cos(k * 1.62)) + side * sway
      let y = 0.11 + 4 * u * (1 - u) * (0.29 + 0.42 * abs(sway))
      let p = start + side * (0.29 * sway) + out * (u * (2 - u)) + up * y
      let spin = u * (9 + 4 * sway) + k
      let size = (0.071 + 0.035 * cos(k)) * power * (1 - smooth(u, 0.72, 1))
      let long = (up * cos(spin) + dir * sin(spin)) * size
      let edge = side * (0.29 * size)
      let tip = p + long + side * (0.43 * size)
      let rib = p + cross(side, long) * 0.24
      let sun = C(0.73, 0.94, 0.16, 1)
      quad(p - long, p - edge, tip, rib, C(0.06, 0.22, 0.026, 1), sun)
      quad(p - long, rib, tip, p + edge, sun, C(0.14, 0.48, 0.034, 1))
    }
  }
}

extension BattleInk {
  private mutating func drawDragonBreath(
    _ cue: SoarCue, _ lip: V, _ chest: V, _ target: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = cue.hit
    let t = cue.contact
    let clock = cue.time
    let press = smooth(h, 0, cue.arrival)
    let draw = cue.clock.envelope(.announce, 9, 34, 46, 58) * (1 - press)
    let fire = smooth(cue.age, 46, 70) * cue.hold
    let front = fire + (1 - fire) * press
    let tail = smooth(t, 4, 13)
    let jet = smooth(front, 0, 0.24) * (1 - tail)
    let flare = smooth(t, 0, 3) * (1 - smooth(t, 9, 22))
    let seed = lip + axis * (0.12 * draw)
    let strike = chest - axis * 0.46 + up * 0.15
    let breathe = sin(0.39 * (clock - 54))

    // The pilot flame stalls clear of the defender. On confirmation its
    // tip runs to the chest, then follows the retreating shoulder until
    // the last gulp leaves the bill and the column pinches off behind it.
    let gap = 0.40 + 0.057 * breathe
    let pilot = strike - axis * gap + up * 0.14
    let follow = target - chest
    let end = pilot + (strike - pilot) * press + follow
    let tip = lip + (end - lip) * front
    let violet = C(0.59, 0.12, 0.91, 1)
    let heat = C(1, 0.24, 0.08, 1)
    let burn = smooth(t, 0, 16)
    let skid = chest + axis * (0.17 + 0.92 * burn) - up * 0.38
    let throat = C(seed, 0.29 * draw + 0.21 * jet)
    let blast = C(tip, (0.49 + 0.10 * breathe) * jet)
    bend(axis, throat, blast, C(skid, 0.69 * flare))
    if t >= 0 {
      let dir = normalize(axis - up * 0.36)
      illuminate(Impact(source: C(strike, t + 1), impulse: C(dir, 0.84), tint: heat))
    } else {
      illuminate(Impact(tint: violet))
    }
    if draw > 0 {
      // Thin tongues feed in tail-first around the beak. They turn
      // through the throat and coalesce into one hot seed on the intake.
      for i in 0..<5 {
        let k = Float(i)
        let u = (cue.age - 9 - 4.6 * k) / 27
        guard u > 0, u < 1 else { continue }
        let size = 0.045 * sin(.pi * u)
        dragonFlame(view, draw, 9, 0.47) { f in
          let s = u * (0.47 + 0.53 * f)
          let a = k * 2.4 + 3.47 * s
          let out = side * cos(a) + up * sin(a)
          let offset = out * (0.63 * (1 - s)) + axis * (0.19 * sin(.pi * s))
          return (seed + offset, size * 4 * f * (1 - f) * (0.48 + f))
        }
      }
      dragonFlame(view, draw, 10, 0.84) { f in
        let along = (f - 0.5) * (0.28 + 0.067 * breathe) * draw
        let radius = 0.133 * draw * sqrt(4 * f * (1 - f))
        return (seed + axis * along, radius)
      }
    }
    if jet > 0 {
      let d = tip - lip
      let transverse = cross(end - lip, side)
      let normal = length_squared(transverse) > 0.000001 ? normalize(transverse) : up
      let twist = (clock - 46) * 0.31
      func spine(_ f: Float) -> V {
        let a = 8 * f - twist
        let bend = side * (0.059 * sin(a)) + normal * (0.05 * cos(a) + 0.072)
        return lip + d * f + bend * (4 * f * (1 - f) * front)
      }
      func radius(_ f: Float) -> Float {
        let pulse = 0.5 + 0.5 * cos(14 * f - 1.34 * twist)
        let r = (0.073 + 0.114 * f) * (0.75 + 0.54 * pulse)
        return r * smooth(front, 0, 0.31)
      }
      // The leading edge is rounded. Each compression wave sheds
      // hooked flames that stream backwards along the cooler outside.
      dragonFlame(view, jet, 24, 1) { u in
        let f = tail + (1 - tail) * u
        let edge = smooth(u, 0, 0.11) * (1 - smooth(u, 0.84, 1))
        return (spine(f), radius(f) * sqrt(edge))
      }
      for i in 0..<7 {
        let k = Float(i)
        let u = ((clock - 45) / 21 + k / 7).truncatingRemainder(dividingBy: 1)
        let power = jet * smooth(u, 0, 0.21) * (1 - smooth(u, 0.87, 1))
        guard power > 0 else { continue }
        let at = tail + (1 - tail) * u
        let angle = k * 2.4 + 2.7 * u
        let size = radius(at)
        dragonFlame(view, power, 9, 0.76) { f in
          let a = angle + 1.36 * f
          let out = side * cos(a) + normal * sin(a)
          let height = 0.58 + 1.37 * f + 0.28 * sin(.pi * f)
          let reach = at - (at - tail) * (0.58 * f * f + 0.067 * f)
          let p = spine(reach) + out * (height * size)
          let w = size * 0.69 * (1 - f) * smooth(f, 0, 0.26)
          return (p, w)
        }
      }
    }
    guard t >= 0 else { return }

    // Split at the sternum. Two jets roll round the shoulders and
    // hook up behind them. The lower fork catches a beat later.
    for i in 0..<5 {
      let k = Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let life = 17 + 1.6 * k
      let u = (t + 0.7 - 1.1 * k) / life
      guard u > 0, u < 1 else { continue }
      let power = (1 - smooth(u, 0.39, 1)) * (1 - smooth(h, 29, 36))
      let high: Float = i < 2 ? 0.43 : i == 4 ? 0.16 : -0.26
      let travel = u * (2 - u)
      let center = strike + follow
      dragonFlame(view, power, 13, 0.92 - 0.061 * k) { f in
        let s = travel * (f + (1 - f) * smooth(u, 0.36, 1))
        let a = s * (3.92 - k * 0.29)
        let outward = (0.63 + 0.07 * sign) * sin(a) + 0.29 * s
        let lift = high * sin(a * 0.84) + (0.93 + 0.06 * k) * s * s * s
        let along = (0.43 - 0.036 * k) * (1 - cos(a))
        let point = center + side * (sign * outward) + up * lift + axis * along
        let width = (0.18 - 0.012 * k) * smooth(u, 0, 0.16) * (1 - smooth(u, 0.68, 1))
        return (point, 4 * f * (1 - f) * (1.24 - f) * width)
      }
    }

    // Pieces stripped off the hot front decelerate downrange, but
    // accelerate upwards. Their pointed tails lag along that trajectory.
    for i in 0..<13 {
      let k = Float(i)
      let u = (t - 0.64 * k) / (13 + 7 * abs(cos(k)))
      guard u > 0, u < 1 else { continue }
      let a = 2.4 * k
      let radial = side * cos(a) + up * (0.65 * sin(a))
      let v = radial * (0.73 + 0.27 * cos(7 * k)) + axis * (0.91 + 0.64 * sin(5 * k))
      let size = (1 - u) * (1 - smooth(h, 29, 36))
      let loft = 0.69 + 0.22 * cos(k)
      dragonFlame(view, size, 4, 0.81) { f in
        let s = u - min(0.16, u) * (1 - f)
        let pos = strike + v * (s * (2 - s)) + up * (loft * s * s)
        return (pos, 0.048 * size * 4 * f * (1 - f))
      }
    }
  }

  // A fluted, tapered volume. Transport the cross section around each
  // bend. Ink reads scene depth but doesn't write it, so emit only the
  // near skin and shade from plum at grazing angles into a white core.
  private mutating func dragonFlame(
    _ view: V, _ power: Float, _ steps: Int, _ heat: Float, _ sample: (Float) -> (V, Float)
  ) {
    guard power > 0 else { return }
    let sides = 8
    var p = sample(0).0
    var ring = [Vertex](repeating: Vertex(position: p, color: C(1, 0.49, 0.09, power)), count: sides)
    var normal = V(0, 1, 0)
    for i in 1...steps {
      let u = Float(i) / Float(steps)
      let (q, radius) = sample(u)
      let chord = q - p
      guard length_squared(chord) > 0.00000001 else { continue }
      let dir = normalize(chord)
      if abs(dot(normal, dir)) > 0.99 { normal = abs(dir.x) < 0.9 ? V(1, 0, 0) : V(0, 0, 1) }
      let width = normalize(cross(dir, normal))
      normal = cross(width, dir)
      let angle = u * 1.51
      let x = normal * cos(angle) + width * sin(angle)
      let y = width * cos(angle) - normal * sin(angle)
      // Share the heat at each corner across adjacent facets. This
      // keeps the moving highlights continuous down the length of a jet.
      func corner(_ slot: Int) -> Vertex {
        let phase = Float(slot) * (.pi / 4)
        let r = radius * (slot.isMultiple(of: 2) ? 1 : 0.81)
        let radial = x * cos(phase) + y * sin(phase)
        let facing = max(0, dot(radial, view)) + 0.42 * abs(dot(dir, view))
        let core = heat * min(1, facing) * (1 - 0.48 * smooth(u, 0.67, 1))
        let violet = V(0.068, 0.002, 0.37)
        let rose = V(0.86, 0.006, 0.16)
        let gold = V(1, 0.19, 0.008)
        let hot = violet + (rose - violet) * smooth(core, 0.09, 0.52)
        let amber = hot + (gold - rose) * smooth(core, 0.53, 0.78)
        let light = amber + (V(1, 0.97, 0.62) - gold) * smooth(core, 0.78, 0.99)
        return Vertex(position: q + radial * r, color: C(light, power))
      }
      var a = ring[0]
      let d0 = corner(0)
      var d = d0
      for j in 1...sides {
        let slot = j % sides
        let b = ring[slot]
        let c = slot == 0 ? d0 : corner(slot)
        let n = cross(c.position - a.position, d.position - b.position)
        if dot(n, view) > 0 {
          if i > 1 {
            vertices.append(a)
            vertices.append(b)
            vertices.append(c)
          }
          if i < steps {
            vertices.append(a)
            vertices.append(c)
            vertices.append(d)
          }
        }
        ring[slot] = c
        a = b
        d = c
      }
      p = q
    }
  }
}
