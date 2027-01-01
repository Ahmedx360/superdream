import simd

// A field call for Cut, Rock Smash, Strength or Flash. The trainer, guest and prop are
// ordinary depth-tested actors. Neither the cue nor the impact changes
// inventory or collision. Only the game's remove-object script can do that.
struct FieldBreak {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  static let partner: Int32 = 9500
  static func object(_ id: Int32) -> Int32 { 9600 + id }

  private var id: Int32 = 0
  private var cut = false
  private var strength = false
  private var flash = false
  private var start = V2.zero
  private var target = V2.zero
  private var side = V2.zero
  private var point = V2.zero
  private var deck = V2.zero
  private var time: Float = 0
  private var crush: Float = -1
  private var recall: Float = 0
  private var summon: Float = 0
  private var called = false
  var active: Bool { id != 0 }
  var hit: Bool { crush >= 0 }

  private func ramp(_ t: Float) -> Float {
    let u = max(0, min(t, 1))
    return u * u * (3 - 2 * u)
  }

  mutating func sample(_ signal: FieldObstacle, poses: inout [Int32: Pose]) {
    guard signal.phase > 0, signal.phase != FieldFlashPrepare, var player = poses[255] else {
      if active { self = Self() }
      return
    }
    let obstacle = V2(Float(signal.x), Float(signal.z))
    if id != signal.id || target != obstacle {
      self = Self()
      cut = signal.graphic == 82
      strength = signal.graphic == 87
      flash = signal.phase == FieldFlashCall
      id = signal.id
      start = player.position
      target = obstacle
      let direction = target - start
      guard length_squared(direction) > 0.1 else {
        self = Self()
        return
      }
      side = normalize(V2(direction.y, -direction.x))
      if signal.phase == 2 { time = 110 } else if signal.species > 0 { time = 26 }
    }
    if signal.phase == 2 {
      crush += 1
      time = 110 + crush
    }
    let forward = V2(-side.y, side.x)
    let yaw = atan2(forward.x, forward.y)
    // A release towards the far shore would hide a short partner behind
    // the trainer's head when facing east. Keep their silhouettes apart.
    let hand: Float = side.y < -0.5 ? -1 : 1
    deck = start + side * (0.62 * hand) + forward * 0.47
    if strength || flash {
      callPartner(signal, player: &player, forward: forward, hand: hand, yaw: yaw, poses: &poses)
      time += 1
      return
    }
    let jump = ramp((time - 84) / 25)
    let rebound = ramp((crush - 3) / 23)
    let recover = ramp((crush - 21) / 28)
    let reach = jump * (1 - rebound)
    let plant = deck + (target - deck) * reach - forward * (0.24 * reach)
    point = plant
    let mount = ramp((time - 26) / 12)
    recall = ramp((crush - 29) / 16)
    summon = mount * (1 - recall)
    let lift = 0.22 * mount * (1 - mount) * 4 + sin(.pi * jump) * 0.48 + sin(.pi * rebound) * 0.29
    if signal.species > 0 && summon > 0.001 {
      var pose = Pose(position: plant, graphic: signal.species, yaw: yaw - hand * 0.76 * (1 - reach))
      pose.scale = 0.69 * summon
      pose.flash = 0.82 * (1 - summon)
      let crouch = sin(.pi * ramp((time - 62) / 28))
      pose.tilt = 0.24 * crouch + 0.43 * sin(.pi * jump) - 0.21 * sin(.pi * rebound)
      pose.lift = lift + 0.022 * abs(sin(time * 0.14))
      poses[Self.partner] = pose
      called = true
    }
    let girl = player.graphic == 93 || player.graphic == 89
    player.graphic = girl ? 93 : 3
    player.weight = 1
    // Cock the arm, throw at release, sustain the call, then give the
    // second command right before the strike and return to neutral.
    let cue =
      4 * ramp(time / 27) + 2 * ramp((time - 27) / 28) + 2 * ramp((time - 78) / 30) + 3 * recover
    player.phase = cue * (2 * .pi / 12)
    player.yaw = yaw + hand * 0.4 * sin(.pi * ramp((time - 6) / 91))
    player.position -= forward * (0.13 * summon)
    player.lift = 0
    player.tilt = 0
    player.action = .zero
    poses[255] = player

    var prop = Pose(position: target, yaw: 0)
    if hit {
      let fall = ramp(crush / (cut ? 18 : 8))
      prop.scale = 1 - fall
      prop.yaw = yaw
      prop.tilt = fall * (cut ? 1.23 : 0.23)
      prop.position += forward * (fall * (cut ? 0.43 : 0.09))
      prop.lift = sin(.pi * fall) * (cut ? 0.12 : 0.06)
    }
    poses[Self.object(id)] = prop
    time += 1
  }

  // Both moves finish when the shown partner returns, without an object
  // removal phase. Brace into the floor for Strength. Flash lifts the
  // light from the partner's brow, leaving the actual radius to DojoLight.
  private mutating func callPartner(
    _ signal: FieldObstacle, player: inout Pose, forward: V2, hand: Float,
    yaw: Float, poses: inout [Int32: Pose]
  ) {
    let rise = ramp((time - 26) / 13)
    let brace = ramp((time - 47) / 18)
    let cast = ramp((time - 65) / (flash ? 16 : 7))
    let recover = ramp((time - 80) / 17)
    recall = ramp((time - 96) / 17)
    summon = rise * (1 - recall)
    let coil = brace - cast
    let drive = cast - recover
    let angle = hand * (flash ? 0.52 : 0.81)
    point = deck + forward * ((flash ? 0.07 : 0.22) * drive - 0.09 * coil)
    if signal.species > 0 && summon > 0.001 {
      var guest = Pose(position: point, graphic: signal.species, yaw: yaw - angle)
      guest.scale = 0.69 * summon
      guest.flash = 0.82 * (1 - summon) + (flash ? 0.48 : 0.08) * drive
      guest.lift = 0.2 * sin(.pi * rise) + (flash ? 0.18 * drive : 0.085 * sin(.pi * cast))
      guest.tilt = 0.22 * coil + (flash ? -0.26 : 0.17) * drive
      poses[Self.partner] = guest
      called = true
    }
    player.graphic = player.graphic == 93 || player.graphic == 89 ? 93 : 3
    player.weight = 1
    let cue = 4 * ramp(time / 27) + 2 * rise + 2 * cast + 3 * recall
    player.phase = cue * (2 * .pi / 12)
    player.yaw = yaw + hand * 0.44 * summon
    player.position -= forward * (0.12 * summon)
    player.lift = 0
    player.tilt = 0
    player.action = .zero
    poses[255] = player
  }

  func draw(_ ink: inout BattleInk, quiet: Bool) {
    guard active, !quiet else { return }
    let up = V(0, 1, 0)
    let forward = V(-side.y, 0, side.x)
    let across = V(side.x, 0, side.y)
    let hand = V(start.x, 1.16, start.y) + across * 0.23 + forward * 0.41
    let center = V(target.x, cut ? 0.51 : 0.38, target.y)
    let partner = V(point.x, 0.48, point.y)
    let warm = C(1, 0.59, 0.085, 1)
    let spring = C(0.078, 0.93, 0.54, 1)
    let hue = cut ? spring : warm
    let white = C(1, 0.97, 0.81, 1)
    let flight = ramp((time - 16) / 15)
    if time > 16 && time < 45 || recall > 0 && recall < 1 {
      let u = recall > 0 ? 1 - recall : flight
      let aim = recall > 0 ? partner : V(deck.x, 0.47, deck.y)
      let ball = hand + (aim - hand) * u + up * (sin(u * .pi) * 0.36)
      let size: Float = 0.059 + 0.035 * sin(u * .pi)
      let right = V(size, 0, 0)
      let vertical = V(0, size, -size)
      let power =
        recall > 0 ? sin(recall * .pi) : min(ramp((time - 16) / 4), 1 - ramp((time - 31) / 14))
      let light = C(0.99, 0.33, 0.14, power)
      ink.strip([ball - right * 4, ball + right], [vertical * 2, vertical * 2], light, 2)
      ink.quad(ball - right, ball + vertical, ball + right, ball - vertical, white * power, light)
      if recall > 0 {
        ink.strip([aim, ball, hand], [.zero, right * 2, .zero], light, 1)
      }
    }
    if called && summon > 0 {
      let flare = sin(.pi * summon)
      if flare > 0.002 {
        let axis = V(0.22, 0, 0)
        ink.strip(
          [partner - axis * 4, partner + axis], [up * 0.64, up * 0.64], C(0.17, 0.79, 0.97, flare),
          2)
      }
    }
    if flash || strength {
      guard called else { return }
      if flash {
        let glow = ramp((time - 52) / 23) * (1 - ramp((time - 83) / 26))
        guard glow > 0 else { return }
        let light = partner + up * (0.28 + 0.39 * glow)
        let ray = C(0.52, 0.94, 1, glow)
        let angle = 0.4 * ramp((time - 53) / 54)
        for i in 0..<4 {
          let a = angle + Float(i) * (.pi * 0.25)
          let axis = V(cos(a), sin(a), 0)
          let radius: Float = (i % 2 == 0 ? 0.82 : 0.44) * glow
          let width = V(-axis.y, axis.x, 0) * 0.045
          ink.strip(
            [light - axis * radius, light, light + axis * radius],
            [.zero, width, .zero], i % 2 == 0 ? white * glow : ray, 1)
        }
        let span = V(0.36 * glow, 0, 0)
        ink.strip([light - span, light + span], [up * 0.36, up * 0.36], ray, 2)
      } else {
        // Stagger two short arcs of gravel around the live boulder. The
        // boulder itself only moves if the cartridge accepts a later push.
        let floor = V(center.x, 0.058, center.z)
        for i in 0..<18 {
          let t = (time - 69 - Float(i % 4) * 1.75) / (15 + Float(i % 6) * 2)
          if t <= 0 || t >= 1 { continue }
          let a = Float(i) * 2.39996
          let dir = V(cos(a), 0, sin(a))
          let h = 4 * t * (1 - t) * (0.09 + Float(i % 3) * 0.105)
          let tip = floor + dir * (0.39 + t * 0.5) + up * h
          let width = V(-dir.z, 0, dir.x) * (0.05 * (1 - t))
          ink.quad(
            tip + width, tip + up * 0.038, tip - width, tip - dir * 0.08,
            C(0.87, 0.46, 0.11, 1 - t), .zero)
        }
      }
      return
    }
    if cut && time > 94 && crush < 14 {
      let progress = ramp((time - 94) / 19)
      let decay = 1 - ramp(crush / 14)
      let axis = normalize(across + V(0.54, 0, 0))
      var points = [V]()
      var widths = [V]()
      for i in 0...19 {
        let s = Float(i) / 19
        let u = progress * (1 - s * 0.86)
        let arc =
          axis * ((u - 0.5) * 1.86) + up * (0.62 - u * 0.91) - forward * (sin(u * .pi) * 0.41)
        points.append(center + arc)
        widths.append(up * (sin(s * .pi) * 0.19))
      }
      ink.strip(points, widths, C(0.21, 0.94, 0.66, decay), 1)
    }
    guard crush >= 0 else { return }
    let wave = ramp(crush / 24)
    let ground = V(center.x, 0.066, center.z)
    if wave < 1 {
      let span = 0.24 + 1.12 * wave
      var last = V(0, 0, 1)
      for i in 1...32 {
        let angle = Float(i) * Float.pi / 16
        let next = V(sin(angle), 0, cos(angle))
        let r = 0.11 * (1 - wave)
        let color = C(hue.x, hue.y, hue.z, 0.62 * (1 - wave))
        let a = ground + last * span
        let b = ground + next * span
        ink.quad(a, b, b - next * r, a - last * r, color, .zero)
        last = next
      }
    }
    let flare = 1 - ramp(crush / 12)
    if flare > 0 {
      let scale = V(0.34, 0, 0)
      ink.strip([center - scale * 4, center + scale], [up * 0.79, up * 0.79], hue * flare, 2)
    }
    // Deterministic trajectories for individual leaves, wood chips and
    // rock splinters. Each keeps its own tumble and rebounds once.
    for i in 0..<(cut ? 39 : 34) {
      let seed = Float(i) * 2.39996
      let u = sin(seed * 4.1) * 0.5 + 0.5
      let v = cos(seed * 5.73) * 0.5 + 0.5
      let shot = V(sin(seed), 0, cos(seed))
      let life = crush / (cut ? 38 + 19 * u : 23 + 20 * u)
      if life >= 1 { continue }
      let leaf = cut && i % 4 != 0
      let launch = min(1, life * 1.47)
      let bounce = max(0, (life - 0.68) / 0.32)
      let arc = 4 * launch * (1 - launch) * (0.31 + 0.97 * u)
      let height = (1 - launch) * (leaf ? 0.86 : 0.37) + arc + 0.57 * bounce * (1 - bounce)
      let drift = shot * ((0.29 + v * 1.44) * (0.18 + 0.82 * life))
      let p = ground + drift + up * height
      let axis = cross(up, shot)
      let turn = seed + life * (8.17 + 12 * v)
      let size = (0.034 + v * 0.087) * (1 - ramp((life - 0.71) / 0.29))
      let r = axis * size
      let l = (up * sin(turn) + shot * cos(turn)) * size
      let edge = p + (up * cos(turn) - shot * sin(turn)) * size * 0.56
      let tint =
        leaf
        ? C(0.09 + v * 0.41, 0.37 + u * 0.54, 0.056, 1)
        : C(0.42 + v * 0.53, 0.14 + u * 0.24, 0.091, 1)
      let end = p + l * (leaf ? 1.8 : 1.07)
      let side = p + r * (leaf ? 0.57 : 1)
      let other = p - r * (leaf ? 0.57 : 0.81)
      ink.quad(p - l, side, edge, other, tint, tint * 0.83)
      ink.quad(other, edge, side, end, tint, tint * 1.12)
      if life < 0.21 {
        let tip = p + shot * (0.32 * (1 - life * 4))
        ink.strip([p, tip], [up * 0.051, r * 0.41], hue * (1 - life * 4.2), 2)
      }
    }
  }
}
