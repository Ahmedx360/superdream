import simd

// The throw can finish early on a miss. On a live throw reserve the last
// stretch for the blink, including when battle animations are disabled.
private struct ParcelCue {
  let t, hit, fade: Float

  init(_ b: BattleBeat) {
    let age = b.missed ? b.age * 2.2 : b.age
    let h = b.missed ? -1 : b.impact
    let lead: Float = b.move == .present ? 5 : 3
    let arrival = lead + 5 * (1 - smooth(age, 100, 194))
    // Ease into the hold without crossing the mark on a late or absent result.
    let extra = max(0, age - 196)
    let ready = min(age, 196) + 10 * extra / (10 + extra)
    t = b.missed ? age : ready + (216 - ready) * max(0, min(1, h / arrival))
    hit = h - arrival
    fade = 1 - smooth(age, b.missed ? 235 : 219, b.missed ? 266 : 256)
  }
}

extension BattleBeat {
  func poseCoinParcel(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let cue = ParcelCue(self)
    let h = cue.hit
    let clock = MoveTimeline(age: cue.t, hit: h)
    var body = Pose(position: .zero, yaw: 0)
    if casting {
      let stay = cue.fade * (1 - smooth(impact, 0, 23))
      func wind(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
        clock.envelope(.announce, a, b, c, d) * stay
      }
      switch move {
      case .payDay:
        // Cock one shoulder, then flick across the chest like skipping a stone.
        let twist = wind(20, 114, 123, 149)
        let snap = wind(121, 151, 156, 202)
        let check = wind(156, 175, 180, 214)
        body.position = V2(0.10 * (snap - twist), 0.19 * snap - 0.09 * twist)
        body.yaw = 0.72 * twist - 0.62 * snap + 0.12 * check
        body.tilt = 0.14 * twist + 0.11 * snap - 0.08 * check
        body.action = .init(0.16 * twist, 0.72 * snap, 0.17 * (twist - snap), 0)
      case .present:
        // Offer, pull it back once, then let it go with a little hop.
        let offer = wind(9, 40, 46, 71)
        let tuck = wind(45, 73, 78, 96)
        let toss = wind(77, 98, 100, 123)
        let land = wind(110, 121, 124, 146)
        let peer = wind(129, 163, 202, 233)
        body.position.y = 0.12 * offer - 0.13 * tuck + 0.21 * toss + 0.09 * peer
        body.lift = 0.16 * sin(.pi * smooth(cue.t, 81, 120)) * stay
        body.yaw = 0.23 * offer - 0.27 * tuck + 0.16 * peer
        body.tilt = 0.16 * offer - 0.21 * tuck + 0.23 * toss + 0.14 * peer
        body.action = .init(0.21 * tuck + 0.15 * land, toss, -0.11 * peer, 0)
      case .eggBomb:
        // Sink under the load. Legs straighten before the overhead release.
        let squat = wind(12, 86, 99, 123)
        let heave = wind(95, 123, 128, 154)
        let fold = wind(125, 151, 157, 208)
        body.position.y = -0.14 * squat + 0.22 * fold
        body.lift = 0.19 * heave
        body.tilt = -0.31 * squat - 0.13 * heave + 0.40 * fold
        body.action = .init(0.29 * squat + 0.16 * fold, heave, 0.07 * squat, 0)
      default: return false
      }
    } else {
      guard h >= 0 else { return true }
      let sting = clock.envelope(.hit, 0, 3, 4, 12)
      let settle = clock.envelope(.hit, 12, 16, 17, 27)
      let skid = clock.envelope(.hit, 0, 9, 11, 26)
      body.flash = 0.31 * (1 - smooth(h, 0, 5))
      switch move {
      case .payDay:
        body.yaw = -0.42 * sting + 0.13 * settle
        body.position = V2(-0.11 * skid, -0.15 * skid)
        body.action.z = 0.15 * sting - 0.06 * settle
        body.tilt = -0.11 * sting
      case .present:
        let hop = min(1, h / 16)
        body.lift = 0.96 * hop * (1 - hop)
        body.position.y = -0.29 * skid
        body.tilt = -0.32 * sting + 0.15 * settle
        body.action.x = 0.22 * settle
      case .eggBomb:
        let spring = clock.envelope(.hit, 4, 10, 11, 19)
        body.action.x = 0.34 * sting + 0.08 * settle
        body.position.y = -0.21 * skid
        body.lift = 0.085 * spring
        body.tilt = 0.26 * sting - 0.20 * spring
      default: return false
      }
    }
    applyStrike(&p, body, forward, casting, h)
    return true
  }
}

extension BattleInk {
  mutating func coinParcelInk(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ right: V, _ vertical: V
  ) {
    let cue = ParcelCue(b)
    let t = cue.t
    let h = cue.hit
    guard cue.fade > 0, h < 28 else { return }
    let up = V(0, 1, 0)
    let view = cross(right, vertical)
    let across = V(0.6, 0, 0.8) * b.side
    // Keep the original line while the defender sidesteps it.
    let dodge = smooth(b.age, 49, 85) * (1 - smooth(b.age, 96, 138))
    // The props need to meet the leading edge of a snout, rather than vanish
    // inside it. Place the box a little to the side so the lid can fly free.
    let reach: Float = b.move == .present ? 0.57 : 0.405
    var mark = target - axis * reach - (b.missed ? across * dodge * 0.52 : .zero)
    // On the return throw the near fighter can hide the entire impact.
    // Catch the outer shoulder and bring the rebound out past the silhouette.
    if b.side < 0 && !b.missed {
      mark += right * (b.move == .present ? 0.12 : 0.22) + view * 0.19
      if b.move != .present { mark += up * 0.12 }
    }
    let end = mark + (b.missed ? axis * max(0, (t - 216) * 0.019) : .zero)
    switch b.move {
    case .payDay:
      let size = smooth(t, 76, 111) * cue.fade
      guard size > 0 else { return }
      let u = max(0, (t - 144) / 72)
      let start = root + up * 0.61 + axis * 0.32 + across * (0.29 - 0.4 * smooth(t, 121, 155))
      let draw = smooth(t, 76, 138)
      let turn = -1.18 + 1.42 * draw + 9.3 * u
      let bank = b.side * (0.48 - 0.83 * draw + 0.48 * u)
      let x = right * cos(bank) + vertical * sin(bank)
      let y = vertical * cos(bank) - right * sin(bank)
      if h < 0 {
        func arc(_ s: Float) -> V { start + (mark - start) * s + up * (0.41 * s * (1 - s)) }
        let coin = arc(u)
        let first = vertices.count
        // The edge becomes almost invisible twice per turn. Leave a glint
        // along the last part of the throw, tapering right back to the rim.
        let tail = max(0, u - 0.235)
        if u > tail {
          let width = normalize(cross(view, mark - start)) * (0.052 * size)
          strip(
            [arc(tail), arc(0.5 * (u + tail)), coin],
            [.zero, width, width * 0.52], C(1, 0.63, 0.08, 0.81), 1)
        }
        mintCoin(coin, x, y, turn, size)
        let glint = pow(abs(cos(turn)), 6)
        sealGleam(coin + (y - x) * (0.065 * size), view, size * glint * 0.138)
        anchorPlates(from: first, at: coin)
      } else {
        let first = vertices.count
        let ring = 1 - smooth(h, 1, 8)
        sealGleam(mark + view * 0.08, view, 0.335 * ring)
        // The struck coin kicks back; two smaller pieces of change fall wide.
        for i in -1...1 {
          let f = Float(i)
          let v = min(1, h / (19 + 4 * f))
          let drift = right * (f * 0.67) - axis * (i == 0 ? 0.77 : 0.23)
          var coin = mark + drift * v
          coin.y = mark.y * (1 - v) + 0.08 * v + (1.55 - 0.42 * abs(f)) * v * (1 - v)
          let radius = i == 0 ? size : 0.68 * size * smooth(h, 0, 3)
          let spin = turn + (0.46 + f * 0.14) * h * (1 - 0.23 * v)
          mintCoin(coin, x, y, spin, radius * (1 - smooth(v, 0.77, 1)))
          let wink = MoveSculpt.arc(v, 0.27, 0.86)
          sealGleam(coin + vertical * 0.055, view, radius * wink * abs(cos(spin)) * 0.135)
        }
        anchorPlates(from: first, at: mark)
      }
    case .present:
      let size = smooth(t, 13, 36) * cue.fade * (1 - smooth(h, 9, 22))
      guard size > 0 else { return }
      let tuck = smooth(t, 45, 74) * (1 - smooth(t, 75, 94))
      let start = root + up * (0.54 - 0.085 * tuck) + axis * (0.47 - 0.13 * tuck)
      let u = min(1, max(0, (t - 94) / 90))
      var box = start + (end - start) * u - right * (0.14 * b.side * u)
      let first = min(1, u * 1.5)
      let second = max(0, 3 * u - 2)
      box.y = 0.17 + (start.y - 0.17) * (1 - first)
      box.y += 1.72 * first * (1 - first) + 0.62 * second * (1 - second)
      let landing = MoveSculpt.arc(t, 150, 161) + 0.56 * MoveSculpt.arc(t, 181, 190)
      let rock = 0.24 * tuck + sin(u * 3 * .pi) * 0.36 - 0.14 * MoveSculpt.arc(t, 184, 204)
      let open = max(smooth(t, 206, 216), smooth(b.age, 211, 239))
      let x = right * cos(rock) + vertical * sin(rock)
      let y = vertical * cos(rock) - right * sin(rock)
      let parcelStart = vertices.count
      if open > 0 {
        // Paper streamers spring from the two sides of the box. No damage
        // flare here – the cartridge can award HP instead.
        let unroll = max(0, h)
        let knot = box + y * 0.15
        let release = open * (1 - smooth(unroll, 6, 18))
        arcLight(knot, view, 0.44 * release, C(1, 0.68, 0.23, 0.54 * release))
        for sign: Float in [-1, 1] {
          var paper = [V]()
          var widths = [V]()
          for j in 0...10 {
            let f = Float(j) * 0.1
            let curl = sign * (f * 8.8 - unroll * 0.24)
            let height = f * (1.89 + sign * 0.23 - 1.29 * f - 0.049 * unroll)
            let fan = f * (0.39 + unroll * 0.021) + 0.063 * sin(curl) * f
            paper.append(knot + (right * (sign * fan) + up * height) * open + view * (0.07 * f))
            widths.append((right * cos(curl) + vertical * sin(curl)) * (0.043 * release))
          }
          let foil = sign > 0 ? C(1, 0.24, 0.16, 1) : C(1, 0.77, 0.19, 1)
          strip(paper, widths, foil, 0)
          sealGleam(paper[10], view, 0.103 * release)
        }
      }
      let squash = 0.17 * landing + 0.10 * MoveSculpt.arc(t, 197, 213)
      ribbonParcel(box - y * (0.13 * squash), x, y, size, squash, open, max(0, h))
      anchorPlates(from: parcelStart, at: box)
      if !b.missed && abs(t - 154) < 9 {
        bend(axis, C(box, 0.34 * (1 - smooth(abs(t - 154), 0, 9))))
      }
    case .eggBomb:
      let size = smooth(t, 54, 94) * cue.fade
      guard size > 0 else { return }
      let u = max(0, (t - 124) / 92)
      let start = root + up * (0.77 + 0.37 * smooth(t, 92, 124)) + axis * 0.13
      var egg = start + (end - start) * u + up * (1.81 * u * (1 - u))
      if b.missed { egg.y = max(0.17 * size, egg.y) }
      // Roll back into the heave, then carry one end-over-end turn into the split.
      let load = smooth(t, 75, 111) * (1 - smooth(t, 111, 134))
      let roll = u + 0.046 * sin(2 * .pi * u)
      let tilt = b.side * (0.27 + 0.39 * load - (2 * .pi + 0.79) * roll)
      let x = right * cos(tilt) + vertical * sin(tilt)
      let y = vertical * cos(tilt) - right * sin(tilt)
      if h >= 0 {
        // The shell splits first. Hot yolk fans back along the trajectory,
        // then rains down on either side of the mark.
        let burst = vertices.count
        let seam = egg + view * 0.08
        let gold = C(1, 0.49, 0.055, 1)
        illuminate(Impact(source: C(seam, h + 1), impulse: C(axis, 0.78), tint: gold))
        let flash = 1 - smooth(h, 2, 11)
        arcLight(seam, view, 0.43 * flash, C(1, 0.72, 0.27, 0.8 * flash))
        let crown = smooth(h, 0, 5)
        for i in 0..<8 {
          let f = Float(i)
          // Stagger the inner and outer fingers of a single splash.
          let angle = (0.07 + f * 0.122) * Float.pi
          let life = 12 + 6 * sin(angle) + (i % 2 == 0 ? 2 : -1)
          let v = min(1, h / life)
          guard v < 1 else { continue }
          let ray = right * cos(angle) - axis * (0.33 + 0.24 * sin(angle))
          let kick = 0.84 + sin(angle) * (i % 2 == 0 ? 2.54 : 1.42)
          func glob(_ s: Float) -> V {
            let rise = kick * s * (1 - s) - (seam.y - 0.065) * s * s
            return seam + ray * s + up * rise
          }
          let tail = max(0, v - 0.24 * (1 - v))
          let shine = crown * (1 - smooth(v, 0.56, 1))
          let mid = glob((v + tail) * 0.5)
          let tip = glob(v)
          let r = shine * 0.063
          let along = normalize(tip - mid + up * 0.0001)
          let width = normalize(cross(view, along)) * r
          strip([glob(tail), mid, tip], [.zero, width, .zero], gold, 1)
          quad(
            tip - width, tip - along * (2.2 * r), tip + width, tip + along * r,
            gold, C(1, 0.94, 0.49, 1))
        }
        anchorPlates(from: burst, at: egg)
        bend(axis, C(mark, 0.78 * (1 - smooth(h, 2, 14))))
        if ground.sod { resolveSod(mark, -axis, h - 2, 0.58) }
      }
      let shell = vertices.count
      splitEgg(egg, x * size, y * size, max(0, h))
      if h < 0 {
        let reflection = right * (-0.061 + 0.038 * sin(tilt)) + vertical * 0.078
        let glint = 0.052 + 0.066 * pow(abs(cos(tilt)), 6)
        sealGleam(egg + reflection * size, view, glint * size)
      }
      anchorPlates(from: shell, at: egg)
    default: break
    }
  }

  private mutating func mintCoin(_ p: V, _ right: V, _ up: V, _ turn: Float, _ size: Float) {
    guard size > 0.01 else { return }
    let face = abs(cos(turn))
    let x = right * (size * (0.022 + face * 0.091))
    let y = up * (size * 0.113)
    let gold = C(1, 0.65, 0.08, 1)
    let edge = C(0.78, 0.32, 0.03, 1)
    let gleam = C(1, 0.97, 0.60, 1)
    // The milled edge stays visible as the stamped face turns away.
    let shift = right * (0.024 * sin(turn) * size)
    let reflection = pow(face, 4)
    let center = gold + (gleam - gold) * reflection
    var a = p + x
    for i in 1...10 {
      let angle = Float(i) * .pi / 5
      let b = p + x * cos(angle) + y * sin(angle)
      let rim = i <= 5 ? gleam : edge
      if cos(angle - .pi / 10) * sin(turn) > 0 {
        quad(a + shift, b + shift, b, a, edge, gold)
      }
      vertices.append(Vertex(position: p, color: center))
      vertices.append(Vertex(position: a, color: rim))
      vertices.append(Vertex(position: b, color: rim))
      a = b
    }
    let stamp = x * (0.31 * face)
    quad(p - stamp, p + y * 0.58, p + stamp, p - y * 0.58, edge, gold)
  }

  private mutating func ribbonParcel(
    _ p: V, _ right: V, _ up: V, _ size: Float, _ squash: Float, _ open: Float, _ h: Float
  ) {
    let x = right * (size * (1 + squash * 0.65))
    let y = up * (size * (1 - squash))
    let red = C(0.84, 0.095, 0.17, 1)
    let light = C(1, 0.34, 0.24, 1)
    let gold = C(1, 0.71, 0.13, 1)
    let silk = C(1, 0.96, 0.53, 1)
    let w = x * 0.16
    let v = y * 0.13
    let band = x * 0.032
    quad(p - w - v, p + w - v, p + w + v, p - w + v, red, light)
    quad(p - band - v, p + band - v, p + band + v, p - band + v, gold, silk)
    let side = w + x * 0.055 + y * 0.036
    quad(p + w - v, p + side - v, p + side + v, p + w + v, C(0.49, 0.03, 0.10, 1), red)
    // Lid pops up past the knot, then falls away to one side.
    // Keep its throw independent of the shrinking paper so it cannot retract.
    let lift = open * 0.32 + h * (0.052 - h * 0.0032)
    let lid = p + y * 0.15 + up * lift + right * (0.026 * h + 0.02)
    let angle = open * 0.26 + h * 0.13
    let a = (x * cos(angle) + y * sin(angle)) * 0.19
    let b = (y * cos(angle) - x * sin(angle)) * 0.04
    quad(lid - a - b, lid + a - b, lid + a + b, lid - a + b, red, light)
    let stripe = a * 0.17
    quad(lid - stripe - b, lid + stripe - b, lid + stripe + b, lid - stripe + b, gold, silk)
    let knot = lid + b
    for sign: Float in [-1, 1] {
      let loop = a * sign
      quad(
        knot, knot + loop * 0.73 + b * 0.58, knot + loop * 0.58 + b * 2.55,
        knot + b * 0.6, gold, silk)
    }
    sealGleam(knot, cross(right, up), size * (0.045 + 0.095 * open) * (1 - smooth(h, 0, 7)))
  }

  private mutating func splitEgg(_ p: V, _ x: V, _ y: V, _ h: Float) {
    let ivory = C(1, 0.98, 0.82, 1)
    let shade = C(0.77, 0.52, 0.31, 1)
    let yolk = C(1, 0.57, 0.035, 1)
    let u = min(1, h / 22)
    guard u < 1 else { return }
    if h > 0 && h < 12 {
      let radius = 0.26 * smooth(h, 0, 3) * (1 - smooth(h, 4, 12))
      let a = x * radius
      let b = y * (radius * 0.63)
      quad(p - a, p - b, p + a, p + b, yolk, ivory)
    }
    // Disassemble the same silhouette along a jagged equator. The heavy
    // bottom half drops first; the cap spins clear of it.
    for sign: Float in [-1, 1] {
      let center = p + x * (sign * u * 0.51) + y * (u * (0.85 + sign * 0.41 - 1.68 * u))
      let spin = sign * u * 4.2
      let scale = 1 - smooth(u, 0.59, 1)
      let a = (x * cos(spin) + y * sin(spin)) * (0.15 * scale)
      let b = (y * cos(spin) - x * sin(spin)) * (0.15 * scale)
      let height: Float = sign > 0 ? 1.58 : -1.13
      let seam: [Float] = [0, 0.09, 0.23, -0.12, 0.08, 0.21, -0.14, 0.07, 0]
      let rim: [Float] = [0, 0.47, 0.76, 0.94, 1, 0.94, 0.76, 0.47, 0]
      for i in 0..<8 {
        let left = center + a * (Float(i) * 0.25 - 1)
        let right = left + a * 0.25
        quad(
          left + b * seam[i], right + b * seam[i + 1],
          right + b * (height * rim[i + 1]), left + b * (height * rim[i]),
          i == 0 || i == 7 ? shade : ivory, sign > 0 ? ivory : shade)
      }
    }
  }
}
