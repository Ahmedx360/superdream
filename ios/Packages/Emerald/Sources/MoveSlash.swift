import simd

// Normally the kick connects on tick two, RescueRig's lead hand on three.
// If HP arrives mid-stride, spend a few ticks closing the remaining gap.
// Give that time back during recovery, before the 38-tick shot retires.
private struct SlashTiming {
  let cut: Bool
  let returnArc: Float
  let approach, tick, strike: Float
  var endOfStroke: Float { cut ? 6.3 : 5.6 }

  func lag(_ claw: Float) -> Float { cut ? 0 : 0.88 * (claw + 1) }

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "cut": cut = true
    case "scratch": cut = false
    default: return nil
    }
    // In clocked duels, let the receiver shuffle back after Scratch.
    // Keep the full hop for the opening fight and the knockout.
    returnArc = !cut && beat.planned && !beat.knockout ? 0.12 : 0.34
    let t = beat.performanceAge
    let h = beat.impact
    approach = 1 - smooth(beat.age, 217, 262)
    let loaded = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * approach
    let extra = (cut ? 6 : 10) * (1 - loaded)
    tick = h - extra * (1 - smooth(h, 5 + extra, 33))
    strike = smooth(h, 0, extra + (cut ? 4 : 3))
  }
}

private struct SlashRecoil {
  let time, push, slip, lift, tilt, turn, catchFoot, shock: Float

  init(_ timing: SlashTiming, landing: Float) {
    let cut = timing.cut
    let t = timing.tick - (cut ? 3 : 2)
    let flight = min(1, max(0, t / (cut ? 15 : 11)))
    let arc = 4 * flight * (1 - flight)
    let step = smooth(t, cut ? 17 : 14, cut ? 32 : 29)
    let skid = flight * (2 - flight) - step
    time = t
    shock = smooth(t, 0, 2) * (1 - smooth(t, 3, 9))
    catchFoot = smooth(t, 9, 15) * (1 - smooth(t, 16, 24))
    push = (cut ? 0.48 : 0.32) * skid
    slip = (cut ? -0.19 : 0.12) * skid
    // Allow for the two sinks in RescueRig at the catch and final plant.
    let plant = 0.034 * catchFoot + (timing.tick < 36 ? 0.049 * landing : 0)
    lift = (cut ? 0.22 : 0.105) * arc + timing.returnArc * step * (1 - step) + plant
    tilt = (cut ? -0.21 : -0.13) * arc + 0.095 * catchFoot
    turn = (cut ? 0.36 : -0.24) * skid + (cut ? -0.11 : 0.09) * catchFoot
  }

  // BattleInk supplies world(victim, [0, .52, 0]). Undo the reaction at
  // that socket so the wake stays in the clearing as the victim retreats.
  func mark(_ target: SIMD3<Float>, _ axis: SIMD3<Float>, _ near: SIMD3<Float>) -> SIMD3<Float> {
    let facing = near * sin(turn) - axis * cos(turn)
    let offset = facing * (0.52 * sin(tilt)) + SIMD3<Float>(0, lift + 0.52 * cos(tilt), 0)
    return target - offset - axis * push - near * slip
  }
}

extension BattleBeat {
  func poseSlash(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let timing = SlashTiming(self) else { return false }
    let cut = timing.cut
    let t = performanceAge
    let h = timing.tick
    let near = V2(-forward.y, forward.x) * side
    if !casting {
      let r = SlashRecoil(timing, landing: landing)
      let brace = smooth(t, 94, 154) * (1 - smooth(r.time, 0, 5)) * timing.approach
      p.position -= forward * r.push + near * r.slip
      p.yaw += side * r.turn
      p.lift = r.lift
      p.tilt = r.tilt
      p.action.x = 0.08 * brace + 0.17 * r.shock + 0.14 * r.catchFoot
      p.action.z = side * (cut ? -0.19 : 0.15) * r.shock
      p.flash = 0.32 * r.shock
      if knockout {
        p.flash += smooth(h, 32, 61)
        p.lift += 0.54 * smooth(h, 33, 78)
        p.scale *= 1 - smooth(h, 50, 78)
      }
      return true
    }

    let strike = timing.strike
    let back = min(1, max(0, (h - 8) / 19))
    let hop = 4 * back * (1 - back)
    let land = timeline.envelope(.hit, 23, 28, 29, 36)
    let stay = 1 - smooth(h, 8, 28)
    let wind = timing.approach * (1 - strike)
    if cut {
      // Step wide under the lifted arm, drive the shoulder past the wrist,
      // hold the low finish for two beats and push off the outside foot.
      let step = smooth(t, 78, 157)
      // Sink into the last part of the announcement, then let the
      // planted hip brake the swing before the return hop.
      let coil = step * strain * wind
      let sweep = smooth(h, 1, 8) * (1 - smooth(h, 9, 23))
      let reach = (0.99 * step - 0.11 * load) * wind + 1.15 * strike - 0.08 * coil + 0.06 * sweep
      // RHand is on the far side for the reverse angle. Step around
      // the target so the edge clears its shoulder on that side too.
      let cross = side < 0 ? 0.27 * (step * wind + strike) * (1 - sweep) * stay : 0
      let bank = (0.18 * step + 0.09 * load) * wind - 0.09 * sweep + cross
      p.position += forward * (reach * stay) + near * (bank + 0.12 * hop)
      p.yaw += side * (0.49 * sweep - 0.15 * coil - (0.33 * load + 0.28 * step) * wind)
      p.tilt = (0.09 * load - 0.11 * step) * wind + 0.13 * sweep - 0.09 * hop
      p.lift = (0.16 * spring + 0.041 * load) * wind + 0.04 * sweep + 0.19 * hop - 0.027 * coil
      p.action.x = 0.19 * load * wind + 0.15 * coil + 0.12 * sweep + 0.13 * land
      p.action.y = step * wind
      p.action.z = side * (0.11 * step * wind - 0.12 * sweep)
    } else {
      // Torchic extends the +X foot by (.16 up, .38 forward) in Field.
      // Lead with the hip, let the toes overtake it, then fold on landing.
      let tuck = smooth(t, 18, 76) * (1 - smooth(t, 92, 113))
      let leap = min(1, max(0, (t - 101) / 67))
      let air = 4 * leap * (1 - leap)
      let settle = smooth(t, 167, 212)
      let chamber = smooth(t, 129, 174) * (1 - 0.66 * settle)
      let kick = chamber * wind + strike * (1 - smooth(h, 3, 10))
      let rake = smooth(h, 1, 8) * (1 - smooth(h, 9, 19))
      let rise = (0.45 * air + 0.48 * leap - 0.44 * settle + 0.021 * tuck) * wind
      let reach = (1.23 * leap - 0.14 * tuck) * wind + 1.43 * strike
      let bank = (0.08 * tuck + 0.21 * air + 0.11 * leap) * wind
      let toes: Float = side > 0 ? 0.14 : 0.025
      p.position += forward * (reach * stay) + near * (bank + toes * kick - 0.12 * rake)
      p.lift = rise + 0.34 * strike * (1 - smooth(h, 3, 8)) + 0.27 * hop
      p.yaw += side * ((0.55 * tuck - 0.84 * air) * wind - 0.31 * kick + 0.42 * rake)
      p.tilt = (0.23 * tuck - 0.14 * air) * wind - 0.39 * kick + 0.19 * rake - 0.11 * hop
      p.action.x = 0.24 * tuck * wind + 0.15 * rake + 0.19 * land
      p.action.y = kick
      p.action.z = side * (0.17 * air * wind + 0.12 * kick - 0.09 * rake)
    }
    return true
  }
}

  #if !PILOT_ADAPTER
extension BattleInk {
  mutating func drawSlash(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let timing = SlashTiming(beat) else { return false }
    guard !beat.missed else { return true }
    let cut = timing.cut
    let h = timing.tick
    let t = beat.performanceAge
    let up = V(0, 1, 0)
    let near = cross(axis, up) * beat.side
    let r = SlashRecoil(timing, landing: beat.landing)
    let mark = r.mark(target, axis, near)
    let amber = C(1, 0.39, 0.055, 1)
    let jade = C(0.14, 0.93, 0.71, 1)
    let tint = cut ? jade : amber
      // Reach past the muzzle. The receiver moves away during the
      // rake, so carry the lower half of each stroke over the shoulder.
      let contact = mark - axis * (cut ? 0.46 : 0.49) + near * 0.41 + up * (cut ? 0.77 : 0.75)
    if r.time >= 0 && h < 33 {
      let impulse = normalize(axis - up * (cut ? 0.86 : 1.25) + near * (cut ? -0.33 : 0.23))
      illuminate(
        Impact(
            source: C(contact, r.time + 1), impulse: C(impulse, cut ? 0.76 : 0.54), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Load the outside foot against the turf. The wake dies as the foot
    // leaves the ground, including when the cartridge interrupts the run-up.
    let press = smooth(t, 69, 95) * (1 - smooth(t, 97, 121)) * (1 - smooth(h, 0, 4))
    if press > 0 {
      let heel = V(root.x, 0.052, root.z) + near * 0.12
      bend(-axis, C(heel - axis * 0.19, 0.27 * press))
    }
    // Share the actual endpoints with the fronts and flying clippings.
      let exit = mark + axis * (cut ? 0.24 : -0.06) + near * (cut ? 0.34 : 0.46) + up * 0.044
      let spacing = axis * 0.16 + near * 0.096
    let ready = smooth(t, cut ? 101 : 150, cut ? 136 : 174) * timing.approach
    let open = ready + (1 - ready) * smooth(h, 0, 3)
    if open > 0 && h < 18 {
      // Form on the raised hand or kicking foot. Lock the paths to the
      // strike plane as the joint folds back underneath the performer.
      let lock = smooth(h, 0, 3)
      if cut {
        let raised = smooth(t, 99, 121)
          let coil = beat.strain * raised
          let reach = 0.49 - 0.72 * smooth(t, 113, 146) - 0.08 * coil
          let wrist = up * (0.26 + 0.84 * raised + 0.12 * coil) + near * (0.28 * beat.side)
        let mount = root + wrist + axis * reach
        // On a short announcement the arm drops before the step finishes.
        // Carry the arc out of the low hand in that case.
        let low = (1 - smooth(t, 109, 142)) * smooth(beat.impact, 0, 4)
          let heel = contact - axis * 1.16 + up * 0.59 - near * 0.09
        let high = mount + (heel - mount) * lock
        let hip = contact - axis * 0.66 - up * 0.34 + near * 0.12
        let a = high + (hip - high) * low
          let bow = axis * (0.21 * (1 - low)) + near * 0.23 + up * (0.19 + 0.33 * low)
          // Roll the belly toward the camera, then draw the trailing
          // point through the same arc as the hand settles.
          let draw = (0.075 + 0.09 * coil) * ready
          let tip = draw + (1 - draw) * smooth(h, 0, timing.endOfStroke)
          let tail = smooth(h, 3, 18)
          edge(a, exit, bow, near, view, tail, tip, open, cut: true)
      } else {
        // The inner claw hooks first. Spread the three tips around the cheek.
        let extend = smooth(t, 144, 174) * (1 - smooth(t, 167, 212))
        let foot = axis * (0.22 + 0.16 * extend) + up * (0.18 + 0.18 * extend)
        let mount = root + foot + near * (0.14 - 0.067 * beat.side)
        for i in -1...1 {
          let k = Float(i)
          let tick = h - timing.lag(k)
            let lane = (axis * 0.145 + up * 0.079 - near * 0.052) * k
            let heel = contact - axis * 0.19 + up * 0.34 - near * 0.04
            let a = mount + (heel - mount) * lock + lane * (0.35 + 0.58 * lock)
          let b = exit + spacing * k
            let bow = axis * (beat.side > 0 ? 0.12 : 0.17) + up * 0.075 + near * (0.16 + k * 0.041)
          let tip = 0.12 * ready + (1 - 0.12 * ready) * smooth(tick, 0, timing.endOfStroke)
            edge(a, b, bow, near, view, smooth(tick, 4.5, 14), tip, open, cut: false)
        }
      }
    }
    guard r.time >= 0 && h < 36 else { return true }
    chips(contact, axis, near, r.time, timing)
    shear(exit, spacing, axis, near, timing)
    return true
  }

  // Sample a moving window on a bowed spine. The diamond cross section
  // rolls through the swing. Only emit camera-facing facets since the ink
  // pass depth-tests the scene but doesn't write depth for its own faces.
  private mutating func edge(
    _ a: V, _ b: V, _ bow: V, _ near: V, _ view: V,
    _ tail: Float, _ head: Float, _ power: Float, cut: Bool
  ) {
    let length = head - tail
    guard length > 0.001 else { return }
    let count = cut ? 32 : 20
    let opacity = power * (1 - smooth(tail, 0.42, 1))
    let dark = cut ? V(0.016, 0.17, 0.21) : V(0.39, 0.055, 0.019)
    let enamel = cut ? V(0.13, 0.84, 0.65) : V(1, 0.38, 0.047)
    let light = cut ? V(0.87, 1, 0.93) : V(1, 0.95, 0.54)
    var rim = [V]()
    var widths = [V]()
    var last = (a, a, a, a)
    for j in 0...count {
      let f = Float(j) / Float(count)
      let u = tail + f * length
      let center = a + (b - a) * u + bow * (4 * u * (1 - u))
      let tangent = normalize(b - a + bow * (4 - 8 * u))
      let across = normalize(cross(near, tangent))
      let roll = simd_quatf(angle: (u - 0.48) * (cut ? 1.24 : -0.86), axis: tangent)
      let face = roll.act(across)
      let normal = cross(tangent, face)
      let taper = 4 * f * (1 - f) * (0.47 + f)
        let baseWidth: Float = cut ? 0.077 : 0.039
        let w = baseWidth * taper * sqrt(length) * power * (1 - 0.48 * smooth(u, 0.72, 1))
      let crest = center + face * (0.23 * w)
      let tip = center + face * w
      let back = center - face * w
      let front = crest + normal * (0.43 * w)
      let rear = crest - normal * (0.43 * w)
      let flash = pow(max(0, 1 - abs(f - 0.73 + 0.26 * tail) * 3), 3)
      let gloss = C(enamel + (light - enamel) * flash, opacity)
      let spine = C(dark, 0.92 * opacity)
      let shine = C(light, opacity)
      if j > 0 {
        for s: Float in [-1, 1] {
          let p = s > 0 ? front : rear
          let prev = s > 0 ? last.1 : last.3
          let n = normal * s
          if dot(n - face * 0.35, view) > 0 {
            quad(last.0, back, p, prev, spine, gloss)
          }
          if dot(n + face * 0.56, view) > 0 {
            quad(prev, p, tip, last.2, gloss, shine)
          }
        }
      }
      last = (back, front, tip, rear)
      rim.append(tip)
      widths.append(face * (0.52 * w))
    }
    strip(rim, widths, C(enamel, 0.79 * opacity), 1)
  }

  // Long, cold slivers shear off Cut's edge. Scratch spits short hot
  // splinters back against the kick, one fan per toe.
  private mutating func chips(
    _ contact: V, _ axis: V, _ near: V, _ time: Float, _ timing: SlashTiming
  ) {
    let cut = timing.cut
    let up = V(0, 1, 0)
    let hot = cut ? V(0.76, 1, 0.94) : V(1, 0.94, 0.54)
    let shade = cut ? V(0.04, 0.66, 0.58) : V(1, 0.19, 0.024)
      for i in 0..<(cut ? 5 : 6) {
      let k = Float(i)
      let toe = Float(i % 3 - 1)
      let t = time - timing.lag(toe) - (cut ? 0.23 : 0.13) * k
        let life = 9 + 5 * abs(cos(k * 2.73))
      guard t > 0 && t < life else { continue }
      let u = t / life
      let scatter = sin(k * 2.4)
      let forward = cut ? 0.082 + 0.042 * scatter : 0.086 * scatter - 0.019
      let height = cut ? 0.056 * cos(k * 2.4) : 0.032 + 0.047 * cos(k * 2.4)
      let velocity = axis * forward + near * (0.061 * sin(k * 4.13)) + up * height
      let origin = contact + (cut ? axis * (0.022 * k) : (axis * 0.13 + up * 0.066) * toe)
      let p = origin + velocity * (t * (1 - 0.36 * u)) - up * (0.0028 * t * t)
      guard p.y > 0.045 else { continue }
      let power = smooth(t, 0, 2) * (1 - smooth(u, 0.42, 1)) * smooth(p.y, 0.045, 0.21)
      let heading = velocity * (1 - 0.72 * u) - up * (0.0056 * t)
        let span = heading * ((cut ? 1.57 : 1.06) * power)
      let roll = k + t * 0.28
      let edge = (up * cos(roll) + near * sin(roll)) * (0.023 * power)
      let ridge = p + cross(edge, heading) * 6
      let lit = C(hot, power)
      let dim = C(shade, power)
      quad(p - span, p - edge, p + span, ridge, dim, lit)
      quad(p - span, ridge, p + span, p + edge, lit, dim)
    }
  }

  private mutating func shear(
    _ start: V, _ spacing: V, _ axis: V, _ near: V, _ timing: SlashTiming
  ) {
    let t = timing.tick - timing.endOfStroke
    guard t > 0 else { return }
    let cut = timing.cut
    let up = V(0, 1, 0)
      let dir = normalize(axis + near * (cut ? -0.28 : 0.36))
    let side = normalize(near - dir * dot(dir, near))
      let range: Float = cut ? 1.12 : 0.52
    let run: Float = cut ? 12 : 9
    func point(_ lane: Float, _ u: Float) -> V {
      let reach = range * u * (2 - u)
      return start + dir * reach + (spacing + side * (0.19 * u)) * lane
    }
    func furrow(_ k: Float) -> C {
      let a = t - timing.lag(k)
      let progress = min(1, max(0, a / run))
        let power = smooth(a, 0, 2) * (1 - smooth(a, 3, run + 5))
        return C(point(k, progress), power * (cut ? 0.43 : 0.135))
    }
    if cut {
      bend(dir, furrow(0))
    } else {
      bend(dir, furrow(-1), furrow(0), furrow(1))
    }
    // The advancing edge nips off folded grass tips. Delay each clipping
    // until the front reaches its stem, then let the two sides peel apart.
      for i in 0..<(cut ? 10 : 6) {
      let k = Float(i)
      let lane = cut ? Float(0) : Float(i % 3 - 1)
      let seed = abs(sin(k * 5.14))
      let s: Float = i.isMultiple(of: 2) ? 1 : -1
        let phase = (k + 0.5 * seed) / (cut ? 11 : 7)
      let age = t - phase * run - timing.lag(lane)
      let u = age / (12 + 7 * abs(cos(k * 5.3)))
      guard u > 0 && u < 1 else { continue }
        let outward = s * (0.038 + u * (0.17 + seed * 0.33))
      let distance = u * (0.18 + 0.28 * seed)
        let altitude = 4 * u * (1 - u) * (0.14 + (cut ? 0.29 : 0.19) * abs(sin(k * 3.69)))
      let p = point(lane, phase) + dir * distance + side * outward + up * altitude
      let angle = k * 2.4 + s * u * 5.4
        let size = (cut ? Float(0.098) : 0.081) * smooth(u, 0, 0.14) * (1 - smooth(u, 0.69, 1))
      let stem = (up * cos(angle) + side * sin(angle)) * size
      let rim = dir * (size * 0.26)
      let fold = (side * cos(angle) - up * sin(angle)) * (size * 0.18)
      let shade = C(0.055, 0.24, 0.025, 1)
      let lit = C(0.44 + 0.29 * cos(angle), 0.83, 0.083, 1)
      let base = p - stem * 0.56
      quad(base - rim, p - rim, p + stem, base + fold, shade, lit)
      quad(base + fold, p + stem, p + rim, base + rim, lit, shade)
      if cut {
        let fresh = C(0.93, 1, 0.52, 1)
        quad(base - rim, base + fold, base + rim, base - stem * 0.13, fresh, lit)
      }
    }
  }
}
#endif
