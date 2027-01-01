import simd

// All three are directed conditions. Their only clock is the completed
// announcement. Leave blink, HP and the next turn entirely to the cartridge.
extension BattleBeat {
  fileprivate func hauntCue(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    timeline.envelope(.announce, a, b, c, d)
  }

  var crookedForce: Float {
    switch move {
    case .kinesis: return hauntCue(28, 65, 77, 113)
    case .nightmare: return hauntCue(40, 79, 103, 153)
    case .spite: return hauntCue(32, 52, 93, 110)
    default: return 0
    }
  }

  var crookedPressure: Float {
    guard !missed else { return 0 }
    switch move {
    case .kinesis: return hauntCue(94, 105, 113, 137)
    case .nightmare: return hauntCue(102, 111, 136, 184)
    case .spite: return hauntCue(79, 96, 100, 121)
    default: return 0
    }
  }

  func poseBentSight(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let across = V2(-forward.y, forward.x)
    if casting {
      // Balance the bowl, then twist sharply against the planted hip.
      let set = hauntCue(6, 30, 34, 59)
      let twist = hauntCue(60, 73, 79, 119)
      let check = hauntCue(83, 97, 101, 145)
      p.position += forward * (0.12 * twist - 0.07 * set)
      p.yaw += side * (0.30 * crookedForce - 0.57 * twist + 0.08 * check)
      p.tilt += 0.14 * set - 0.11 * crookedForce + 0.24 * twist
      p.action += SIMD4(0.16 * set, 0.54 * crookedForce, -0.12 * side * twist, 0)
    } else {
      // Track the false sight line twice. The feet catch up after the head.
      let reach = hauntCue(105, 127, 132, 157)
      let correct = hauntCue(121, 145, 150, 184)
      let find = hauntCue(153, 170, 172, 199)
      p.yaw += side * (0.43 * crookedPressure - 0.32 * correct + 0.09 * find)
      p.position += across * (side * (0.115 * reach - 0.046 * correct))
      p.action.z += side * (0.13 * reach - 0.09 * correct)
      p.tilt += 0.12 * correct - 0.08 * find - 0.09 * crookedPressure
    }
  }

  func poseSleepWeight(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let crouch = hauntCue(9, 35, 41, 72)
      let tower = hauntCue(37, 79, 86, 105)
      let press = hauntCue(85, 104, 120, 164)
      p.position += forward * (0.155 * press - 0.085 * tower)
      p.tilt += 0.18 * crouch - 0.23 * tower + 0.28 * press
      p.yaw -= 0.17 * side * crouch
      p.action.x += 0.23 * crouch + 0.19 * press
      p.action.y += 0.61 * tower
    } else {
      // A caught breath under the weight, without waking or recoiling.
      let catchBreath = hauntCue(131, 140, 141, 151)
      let exhale = hauntCue(144, 155, 161, 202)
      p.action.x += 0.32 * crookedPressure - 0.08 * catchBreath + 0.12 * exhale
      p.tilt += 0.21 * crookedPressure - 0.09 * catchBreath + 0.07 * exhale
      p.action.z -= side * (0.089 * crookedPressure + 0.06 * exhale)
      p.yaw += side * (0.12 * catchBreath - 0.066 * exhale)
    }
  }

  func poseGrudgePull(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let coil = hauntCue(5, 29, 31, 48)
      let hook = hauntCue(30, 50, 69, 92)
      let wrench = hauntCue(70, 99, 105, 136)
      let stop = hauntCue(103, 117, 123, 157)
      p.position += forward * (0.19 * hook - 0.09 * coil - 0.18 * wrench)
      p.yaw += side * (0.34 * coil - 0.21 * hook + 0.45 * wrench)
      p.tilt += 0.22 * hook - 0.26 * wrench + 0.13 * stop
      p.action += SIMD4(0.21 * coil + 0.18 * stop, 0.69 * hook, side * 0.12 * wrench, 0)
    } else {
      let brace = hauntCue(72, 84, 87, 102)
      let loose = hauntCue(99, 113, 117, 146)
      let sag = hauntCue(116, 138, 143, 186)
      p.position += forward * (0.17 * crookedPressure - 0.066 * loose)
      p.yaw -= side * 0.23 * crookedPressure
      p.tilt += 0.24 * crookedPressure - 0.17 * loose + 0.14 * sag
      p.action.x += 0.15 * brace + 0.19 * sag
    }
  }
}

extension BattleInk {
  mutating func bentSight(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ r: V, _ u: V) {
    let t = b.age
    let silver = b.hauntCue(20, 48, 79, 101)
    let sight = b.hauntCue(72, 93, 134, 171)
    guard silver + sight > 0 else { return }
    let view = cross(r, u)
    let hinge = root + axis * 0.82 + u * (0.64 + 0.31 * smooth(t, 20, 60))
    let angle = b.side * (1.64 * smooth(t, 60, 73) - 0.25 * smooth(t, 73, 84))
    let stem = u * cos(angle) + r * sin(angle)
    let edge = r * cos(angle) - u * sin(angle)
    let bowl = hinge + stem * 0.253
    if silver > 0 {
      // The bowl rolls with the bend. Keep a bright bevel against the
      // trees and a dark return edge against sunlit grass.
      let first = vertices.count
      let steel = MoveSculpt.Skin(
        V(0.097, 0.084, 0.24), V(0.77, 0.87, 1), V(1, 0.97, 0.92), 0.77, silver)
      var spoon = MoveSculpt(view)
      let heel = hinge - u * 0.306
      let neck = [heel, heel + u * 0.057, hinge - u * 0.079, hinge, hinge + stem * 0.138]
      spoon.loft(neck, view, 10, steel) { f in
        let width = 0.031 + 0.034 * MoveSculpt.arc(f, 0, 0.52)
        return SIMD2<Float>(0.028, width)
      }
      spoon.ball(heel, r * 0.047, u * 0.048, view * 0.028, steel, 8, 5)
      spoon.paint(&self)
      let wide = edge * 0.107
      let tall = stem * 0.151
      let grain = smooth(t, 61, 75)
      let white = C(1, 0.97, 0.86, silver)
      let blue = C(0.19, 0.17, 0.39, silver)
      var v = wide
      for i in 1...18 {
        let a = Float(i) * .pi / 9
        let next = wide * cos(a) + tall * sin(a)
        let glint = 0.49 + 0.46 * sin(a - 3.9 * grain)
        let rim = blue + (white - blue) * glint
        let lip = bowl + view * 0.018
        quad(bowl - view * 0.034, lip + v * 0.78, lip + next * 0.78, bowl, blue, rim)
        quad(lip + v * 0.78, lip + next * 0.78, bowl + next, bowl + v, white, rim)
        v = next
      }
      let flash = b.hauntCue(61, 71, 73, 87)
      sealGleam(bowl + edge * 0.083, view, 0.167 * flash)
      anchorPlates(from: first, at: hinge)
    }
    guard sight > 0 else { return }
    let travel = smooth(t, 72, 96)
    let mark = target - axis * 0.46 + u * 0.21 + view * 0.26
    // One line of aim splits into two misregistered halves at the eyes.
    let slip = 0.23 * b.crookedPressure - 0.15 * b.hauntCue(121, 145, 150, 171)
    let center = bowl + (mark - bowl) * travel + u * (0.19 * sin(.pi * travel))
    for sign: Float in [-1, 1] {
      let offset = r * (sign * (0.055 + 0.14 * travel)) + u * (sign * slip)
      let end = center + offset
      let inset = r * (sign * 0.105)
      let skew = smooth(t, 84, 103)
      let line = C(sign > 0 ? V(1, 0.23, 0.64) : V(0.23, 0.73, 1), sight)
      if travel < 1 {
        let tail = max(0, travel - 0.36)
        let source = bowl + (mark - bowl) * tail + u * (0.19 * sin(.pi * tail))
        let bow = (source + end) * 0.5 + u * (sign * 0.13)
        let width = u * (0.059 * sin(.pi * travel))
        strip([source, bow, end], [.zero, width, width * 0.36], line, 1)
      }
      strip(
        [
          end - inset + u * 0.145, end + u * 0.09, end, end - u * 0.09,
          end - inset - u * 0.145,
        ],
        [.zero, r * 0.049, r * 0.085, r * 0.049, .zero], line, 1)
      let iris = end - inset
      let tip = u * (0.077 * skew)
      let w = r * 0.041
      quad(iris - w, iris + tip, iris + w, iris - tip, line, C(1, 0.89, 0.62, sight))
    }
  }

  mutating func sleepWeight(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ r: V, _ u: V) {
    let t = b.age
    let veil = b.hauntCue(36, 68, 144, 182)
    guard veil > 0 else { return }
    let drift = smooth(t, 36, 84)
    let sink = smooth(t, 86, 108)
    let start = root + axis * 0.45 + u * 0.78
    let view = cross(r, u)
    let crown = target + u * 0.86 - axis * 0.32 + view * 0.075
    let breath = b.hauntCue(131, 140, 141, 151)
    let bob = 0.26 * sin(.pi * drift) - 0.29 * sink + 0.051 * breath
    let moon = start + (crown - start) * drift + u * bob
    // An inky crescent tips from upright to horns-down. Its inner edge
    // stays lit until the sleeper's breath catches.
    let angle = b.side * (1 - drift) * 1.48
    let x = r * cos(angle) + u * sin(angle)
    let y = u * cos(angle) - r * sin(angle)
    let span = 0.14 + 0.24 * drift - 0.12 * smooth(t, 139, 182)
    let first = vertices.count
    var arc = [V]()
    var widths = [V]()
    for i in -8...8 {
      let f = Float(i) / 8
      let radial = x * sin(f * 1.83) + y * cos(f * 1.83)
      arc.append(moon + radial * span + view * (0.14 * f * f))
      widths.append(radial * (0.128 * (1 - f * f)))
    }
    strip(arc, widths, C(0.049, 0.015, 0.135, veil), 0)
    let rim = veil * (1 - smooth(t, 145, 175))
    if rim > 0 {
      // Slow eclipse. A fine coral edge moves around the black moon,
      // stalls at the horns and descends with the first caught breath.
      let slide = smooth(t, 49, 118)
      let facet = arc.indices.map { i -> V in
        let f = Float(i) / 16
        let ridge = 0.26 + 0.34 * MoveSculpt.arc(f, slide - 0.42, slide + 0.42)
        return widths[i] * ridge
      }
      strip(
        zip(arc, widths).map { $0 + $1 }, facet, C(0.86, 0.24, 0.54, rim), 1)
      strip(
        zip(arc, widths).map { $0 - $1 }, widths.map { $0 * 0.39 },
        C(0.42, 0.31, 1, rim), 1)
    }
    // Shadows trail the two horns, closing against the flanks.
    let fold = b.crookedPressure
    if fold > 0 {
      for sign: Float in [-1, 1] {
        let horn = arc[sign < 0 ? 0 : 16]
        var shroud = [V]()
        var cloth = [V]()
        for j in 0...14 {
          let f = Float(j) / 14
          let wave = 0.037 * sin(9 * f - t * 0.09) * f
          let side = sign * (0.12 * sin(4.05 * f) + wave - 0.11 * breath * f)
          let depth = view * (0.36 * sin(.pi * f) - 0.13 * f)
          shroud.append(horn + (depth + r * side - u * (0.81 * f)) * fold)
          cloth.append(r * (0.098 * sin(.pi * f) * fold))
        }
        strip(shroud, cloth, C(0.084, 0.021, 0.19, 0.91 * fold), 0)
        let thread = zip(shroud, cloth).map { $0 - $1 * sign }
        strip(thread, cloth.map { $0 * 0.39 }, C(0.62, 0.11, 0.71, 0.73 * fold), 1)
      }
      bend(-axis, C(target, 0.21 * fold))
    }
    anchorPlates(from: first, at: moon)
  }

  mutating func grudgePull(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ r: V, _ u: V) {
    let t = b.age
    let live = b.hauntCue(40, 57, 118, 143)
    guard live > 0 else { return }
    let cast = smooth(t, 40, 73)
    let snap = smooth(t, 99, 124)
    let start = root + axis * 0.44 + u * 0.58
    let catchPoint = target - axis * 0.43 + u * 0.12
    let length = cast * (1 - snap)
    let slack = 0.31 * (1 - smooth(t, 71, 94)) + 0.22 * sin(.pi * snap)
    let tip = start + (catchPoint - start) * length + u * (0.22 * sin(.pi * cast))
    // A hooked filament straightens under strain, then whips back empty.
    var line = [V]()
    var widths = [V]()
    for i in 0...12 {
      let f = Float(i) / 12
      let sag = slack * sin(.pi * f) * length
      let lash = sin(.pi * snap) * sin(f * 6.28 - snap * 4) * f * 0.18
      line.append(start + (tip - start) * f + u * (lash - sag))
      widths.append(u * (0.016 + 0.012 * sin(.pi * f)))
    }
    if length > 0.001 {
      strip(line, widths, C(0.26, 0.025, 0.21, live), 0)
      let tension = b.hauntCue(73, 94, 99, 108)
      if tension > 0 { strip(line, widths, C(1, 0.09, 0.23, tension), 1) }
    }
    let close = smooth(t, 69, 83)
    let shear = smooth(t, 97, 110)
    for sign: Float in [-1, 1] {
      // The barbs tear free and dwindle in place. No PP count is inferred.
      let tooth = tip + (catchPoint - tip) * shear
      let point = tooth + u * (sign * (0.19 - 0.115 * close + 0.18 * shear))
      let back = r * (b.side * (0.13 + 0.11 * shear))
      strip(
        [point - back, point, tooth + back * 0.43],
        [.zero, u * (0.049 * live), .zero], C(0.87, 0.12, 0.33, live), 0)
    }
  }
}
