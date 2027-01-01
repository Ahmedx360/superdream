import simd

// Read the bind envelope, independent of the current attack pose. A shell
// should protect a broad body as well as a tall one, without resizing on
// every head bob. The far end of a whip-like tail need not fit inside it.
extension BattleStage.Body {
  var mantle: V2 {
    let width = max(half * 1.91, front * 1.52, min(back, 1.2) * 1.26)
    return V2(min(2.99, max(1, width)), min(2.31, max(0.92, top.y / 1.16)))
  }
}

extension BattleBeat {
  var palisadeForce: Float {
    switch move {
    case .safeguard: return timeline.envelope(.announce, 35, 88, 123, 179)
    case .barrier: return timeline.envelope(.announce, 39, 58, 119, 163)
    case .magicCoat: return timeline.envelope(.announce, 38, 79, 97, 138)
    default: return 0
    }
  }

  func posePalisade(_ p: inout Pose, _ forward: V2) {
    let t = timeline
    let hold = palisadeForce
    switch move {
    case .safeguard:
      let fold = t.envelope(.announce, 4, 28, 35, 62)
      let seal = t.envelope(.announce, 99, 114, 119, 142)
      p.action.x = 0.18 * fold - 0.069 * hold + 0.076 * seal
      p.tilt = 0.19 * fold - 0.17 * hold + 0.087 * seal
      p.lift += 0.098 * t.envelope(.announce, 46, 104, 123, 172)
      p.yaw += 0.17 * fold - 0.13 * hold
      p.flash = 0.15 * seal
    case .magicCoat:
      // Give the outside edge a head start. The body reverses first,
      // then the mantle wraps around and comes to rest at the collar.
      let gather = t.envelope(.announce, 5, 29, 34, 63)
      let turn = t.envelope(.announce, 37, 71, 83, 126)
      let returnTurn = t.envelope(.announce, 94, 130, 138, 179)
      let lean = turn - 0.55 * returnTurn
      p.yaw += -0.48 * gather + 0.73 * lean
      p.action.z = 0.089 * lean
      p.position += V2(-forward.y, forward.x) * (0.098 * lean)
      p.tilt = 0.17 * gather - 0.092 * turn + 0.066 * returnTurn
      p.action.x = 0.13 * gather + 0.082 * returnTurn
      p.flash = 0.21 * t.envelope(.announce, 101, 119, 120, 136)
    case .barrier:
      let pull = t.envelope(.announce, 9, 32, 39, 53)
      let lock = t.envelope(.announce, 43, 59, 61, 78)
      let check = t.envelope(.announce, 82, 94, 97, 114)
      p.position += forward * (-0.105 * pull + 0.088 * hold - 0.062 * check)
      p.yaw += -0.25 * pull + 0.17 * hold - 0.085 * check
      p.tilt = -0.15 * pull + 0.17 * hold + 0.073 * lock - 0.16 * check
      p.action.x = 0.12 * pull + 0.16 * lock + 0.082 * check
    default: return
    }
    p.action.y = hold
    p.lift += MoveSculpt.footing(p) * p.scale
  }
}

extension BattleInk {
  mutating func drawPalisade(
    _ b: BattleBeat, _ root: V, _ fit: V2, _ axis: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let foot = V(root.x, 0.039, root.z)
    let across = cross(axis, up)
    let t = b.age
    switch b.move {
    case .harden:
      // Enameled scales rise in pairs. A narrow reflection crosses the
      // ridges as the last spike on the rig catches at tick 120.
      let set = smooth(t, 112, 120)
      let release = smooth(t, 133, 176)
      let seat = MoveSculpt.arc(t, 114, 128)
      guard t > 44, release < 1 else { return }
      let first = vertices.count
      let radius = 0.66 * fit.x
      let blue = V(0.07, 0.20, 0.36)
      let silver = V(0.71, 0.88, 1)
      for i in 0..<10 {
        let k = Float(i)
        let order = min(k, 10 - k)
        let push = smooth(t, 44 + 8 * order, 79 + 8 * order)
        let strength = push * (1 - release)
        guard strength > 0 else { continue }
        let a = k * 0.628319 + 0.11 * (1 - set)
        let radial = axis * cos(a) + across * sin(a)
        let rim = cross(radial, up)
        let reflection =
          smooth(t, 79 + 7 * order, 92 + 7 * order)
          * (1 - smooth(t, 95 + 7 * order, 112 + 7 * order))
        let lock = 0.86 + 0.16 * push - 0.10 * set - 0.046 * seat - 0.25 * release
        let center = foot + up * (fit.y * (0.32 + 0.21 * push - 0.19 * release))
        let hub = center + radial * (radius * lock)
        let crest = hub + radial * (0.16 * radius * strength)
        let wing = rim * ((0.29 + 0.014 * set) * radius * strength)
        let top = hub + up * ((0.38 + 0.13 * cos(a * 2)) * fit.y * strength)
        let tip = hub - up * (0.45 * fit.y * strength) - radial * (0.13 * radius)
        let facing = dot(rim, view)
        let outer = C(blue, (0.44 - 0.13 * facing) * strength)
        let edge = C(silver, (0.21 + 0.41 * reflection) * strength)
        let cool = C(0.21, 0.59, 0.89, (0.26 + 0.13 * facing) * strength)
        quad(hub - wing, tip, crest, top, outer, edge)
        quad(top, hub + wing, tip, crest, cool, C(blue, 0.17 * strength))
        let rimLight = C(0.30, 0.86, 1, (0.47 + 0.43 * reflection) * strength)
        strip(
          [hub - wing, top, hub + wing], [.zero, radial * 0.055 + up * 0.045, .zero], rimLight, 1)
        if reflection > 0 {
          // The catch runs up the raised fold, spreading across both facets.
          let travel = smooth(t, 79 + 7 * order, 101 + 7 * order)
          let glint = crest + (top - crest) * travel
          let span = wing * (1 - travel)
          let inset = (hub - crest) * (1 - travel)
          let beam = up * (0.055 * fit.y * reflection)
          strip(
            [glint + inset - span, glint, glint + inset + span], [.zero, beam, .zero],
            C(0.85, 0.99, 1, reflection * strength), 1)
          sealGleam(glint, view, 0.15 * reflection * strength)
        }
      }
      anchorPlates(from: first, at: foot)
    case .safeguard:
      // Dew climbs up six curved seams. Only the edges of the glass
      // catch the sun so the protected subject stays visible inside.
      let gather = b.timeline.envelope(.announce, 23, 47, 123, 169)
      guard gather > 0 else { return }
      let close = smooth(t, 34, 110)
      let lift = smooth(t, 121, 169)
      let seal = smooth(t, 72, 110) * (1 - smooth(t, 125, 157))
      let settle = MoveSculpt.arc(t, 104, 125)
      let apex = foot + up * ((1.48 - 0.067 * settle + 0.18 * lift) * fit.y)
      for i in 0..<6 {
        let a = Float(i) * 1.0472 + 0.32 * close + 0.26 * lift
        var spine = [V]()
        var edge = [V]()
        var last = V.zero
        for j in 0...18 {
          let u = Float(j) / 18
          let f = lift + (1 - lift) * sin(u * 1.5707963) * close
          // A ripple comes back down the dome from the meeting point.
          let ripple = MoveSculpt.arc(t + 32 * u, 136, 157)
          let angle = a + 0.57 * f
          let radial = axis * cos(angle) + across * sin(angle)
          let r = (fit.x * (0.57 + 0.29 * sin(f * 2.97))) * sqrt(max(0, 1 - f * f))
          let v = foot + (apex - foot) * f + radial * (r * (1 + 0.05 * ripple))
          let side = cross(up, radial)
          let breadth = sin(u * .pi) * smooth(t, 33, 63)
          let aperture = 0.41 * breadth + (0.57735 - 0.41 * breadth) * seal
          let petal = side * (r * aperture * gather)
          let grazing = 1 - abs(dot(radial, view))
          let glass = gather * (0.68 + 0.51 * grazing + 0.73 * ripple)
          let rim = side * ((0.008 + 0.009 * sin(u * .pi)) * gather)
          if let prev = spine.last {
            let shade = C(0.14, 0.87, 0.68, 0.14 * glass)
            quad(prev - last, prev, v, v - petal, shade, shade)
            let lit = C(0.38, 1, 0.77, 0.27 * glass)
            quad(prev, prev + last, v + petal, v, lit, lit)
          }
          spine.append(v)
          edge.append((rim + radial * (0.011 * gather)) * (1 + 1.6 * ripple))
          last = petal
        }
        strip(spine, edge, C(0.41, 1, 0.84, gather), 1)
        arcLight(spine[18], view, 0.09, C(0.54, 1, 0.91, gather * (1 - close)))
      }
      let knot = b.timeline.envelope(.announce, 101, 110, 117, 143)
      sealGleam(apex, view, 0.22 * knot)
      let pulse = b.timeline.envelope(.announce, 26, 46, 59, 84)
      bend(axis, C(foot + axis * (0.64 * smooth(t, 26, 77)), pulse * 0.26))
    case .barrier:
      // Seven interlocking, slightly canted plates. Each lands between
      // its neighbours with an amber edge flare and a tiny setback.
      let scale = min(1.86, max(fit.x, fit.y))
      let brace = MoveSculpt.arc(t, 84, 108)
      let wall = foot + up * (0.74 * scale) + axis * ((0.79 - 0.065 * brace) * scale)
      for i in 0..<7 {
        let a = Float(i - 1) * 1.047198
        let column = i == 0 ? 0 : cos(a)
        let row = i == 0 ? 0 : sin(a)
        let start: Float = i == 0 ? 35 : 54 + 15 * row + 3 * column
        let show = b.timeline.envelope(.announce, start, start + 19, 135 - 6 * row, 167 - 6 * row)
        guard show > 0.001 else { continue }
        let set = smooth(t, start, start + 21)
        let spring = MoveSculpt.arc(t, start + 19, start + 32)
        // Unlock from the top and draw the cells back into the palm.
        let unlock = smooth(t, 135 - 6 * row, 167 - 6 * row)
        let pitch = scale * (0.424 + 0.092 * (1 - set) - 0.24 * unlock)
        let seat = wall + (across * column + up * row) * pitch - axis * (0.24 * unlock)
        let center = seat - axis * (0.31 * (1 - set) + 0.054 * spring + 0.079 * abs(column))
        let normal = normalize(axis + across * (0.34 * column + 0.85 * (1 - set) - 0.63 * unlock))
        let x = cross(normal, up)
        let face = normal * (dot(axis, view) > 0 ? 0.035 : -0.035) * show
        let p = center + face
        let crown = p + face * (0.55 + 0.76 * spring)
        func edge(_ k: Int) -> V {
          let w = Float(k) * 1.047198 + 0.523599
          return x * cos(w) + up * sin(w)
        }
        let glint = max(0, 1 - abs(t - (102 + 11 * column + row * 6)) / 12)
        let radius = 0.236 * show * scale * (1 - 0.06 * spring)
        for k in 0..<6 {
          let a = edge(k) * radius
          let c = edge(k + 1) * radius
          let bevel = C(1, 0.59 + 0.38 * glint, 0.23 + 0.47 * glint, show)
          let bronze = C(0.46, 0.13, 0.045, 0.88 * show)
          quad(center + a - face, center + c - face, p + c, p + a, bronze, bevel)
          let inner = C(0.97, 0.37, 0.09, show * (0.22 + 0.31 * spring))
          let facet = dot(edge(k) + edge(k + 1), view + up * 0.45)
          let core = C(1, 0.76, 0.39, show * (0.18 + 0.073 * facet + 0.36 * glint))
          quad(crown, crown, p + 0.87 * c, p + 0.87 * a, core, inner)
          quad(p + 0.87 * a, p + 0.87 * c, p + c, p + a, bevel, bevel)
        }
        let sweep = smooth(t - 11 * column - row * 6, 90, 114)
        let catchPoint = crown + (x + up * 0.46) * (radius * (1.5 * sweep - 0.75))
        sealGleam(catchPoint, view, 0.13 * glint)
      }
      let stop = b.timeline.envelope(.announce, 46, 62, 79, 102)
      bend(axis, C(foot + axis * 0.8, 0.52 * stop))
    case .magicCoat:
      // The collar leads the turn. The heavier hem follows, then folds
      // back under the clasp as the caster turns the other way.
      let turn = smooth(t, 33, 82)
      let tuck = smooth(t, 91, 126)
      let clasp = MoveSculpt.arc(t, 101, 133)
      for i in 0..<5 {
        let start = 19 + Float(i) * 8
        let spread = smooth(t, start, start + 63)
        let hem = smooth(t, start + 80, start + 123)
        let show = b.timeline.envelope(.announce, start, start + 21, start + 83, start + 124)
        guard show > 0 else { continue }
        let collar = root + up * (0.94 * fit.y)
        let hue = Float(i) * 0.12
        let silk = C(0.48 + hue, 0.26, 1 - hue, 0.59 * show)
        let light = C(1, 0.74, 0.53 + hue, show)
        var spine = [V]()
        var edge = [V]()
        var previousTip = V.zero
        for j in 0...19 {
          let u = Float(j) / 19
          let f = hem + u * (1 - hem)
          let swing = spread + (turn - spread) * f
          let a = Float(i) * 1.256637 + swing * 2.19 + f * 0.86 - tuck * (0.31 + 0.46 * f)
          let radial = axis * cos(a) + across * sin(a)
          let ray = cross(up, radial)
          let r = 0.32 - 0.086 * clasp + (1 - f) * (0.52 + 0.19 * (1 - spread) - 0.21 * tuck)
          let point =
            collar + radial * (r * fit.x) - up * ((1 - f) * fit.y * (0.84 - 0.21 * spread))
          let tip = point + up * (0.19 * smooth(f, 0.5, 1) * swing * (1 - tuck))
          let fold = sin(u * .pi) * show * (1 - hem)
          let width = 0.22 * fold + 0.22 * smooth(f, 0.66, 1) * turn * show * (1 - 0.24 * clasp)
          let w = ray * (width * fit.x)
          let ridge = tip + radial * (0.094 * fold * fit.x)
          let pass = MoveSculpt.arc(t - 31 * f - 5 * Float(i), 51, 82)
          let shine = light * C(1, 1, 1, 0.29 + 0.63 * pass)
          if let last = spine.last, let prev = edge.last {
            quad(previousTip - prev, last, ridge, tip - w, silk, silk)
            quad(last, ridge, tip + w, previousTip + prev, shine, silk)
          }
          spine.append(ridge)
          edge.append(w)
          previousTip = tip
        }
        strip(spine, edge.map { $0 * 0.131 }, light, 2)
        sealGleam(spine[19], view, 0.119 * MoveSculpt.arc(t - 5 * Float(i), 82, 113))
      }
    default: return
    }
  }

  // A reflected highlight on polished props. Only the tip lights up.
  mutating func sealGleam(_ point: V, _ view: V, _ radius: Float) {
    guard radius > 0.001 else { return }
    let x = normalize(cross(V(0, 1, 0), view))
    let y = cross(view, x)
    let right = (x * 0.96 + y * 0.28) * radius
    let up = (y * 0.96 - x * 0.28) * radius
    let pearl = C(1, 0.98, 0.79, 1)
    strip([point - up, point, point + up], [.zero, right * 0.17, .zero], pearl, 1)
    strip(
      [point - right * 0.71, point, point + right * 0.71],
      [.zero, up * 0.15, .zero], pearl, 1)
    arcLight(point, view, radius, C(1, 0.82, 0.48, 0.51))
  }
}
