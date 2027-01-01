import Foundation
import simd

// Local frame is right, up, nose. The same transform carries the articulated
// animal, the seat and the trainer through every bank.
struct FlightPose {
  typealias V = SIMD3<Float>
  typealias Q = simd_quatf
  typealias M = simd_float4x4
  static let up = V(0, 1, 0), nose = V(0, 0, 1), right = V(1, 0, 0)
  let bones: [M]
  let mount, rider: M
  let center: V
  let heading, roll: Float
  let inlet: SIMD4<Float>

  static func place(_ position: V, _ rotation: Q, _ scale: Float = 1) -> M {
    var m = M(rotation)
    for i in 0..<3 { m[i] *= scale }
    m.columns.3 = SIMD4(position, 1)
    return m
  }

  init(_ bind: RideSkeleton, _ j: [RescueJoint], _ page: FlyMap.Page, _ t: Float) {
    let up = Self.up
    let nose = Self.nose
    let right = Self.right
    let start = V(Float(page.home.x), 0, Float(page.home.y)) * 32
    let end = V(Float(page.cursor.x), 0, Float(page.cursor.y)) * 32
    let distance = length(end - start)
    let axis = distance > 0.1 ? normalize(end - start) : nose
    let side = cross(up, axis)
    // A circular arc defined by the chart chord and its sagitta.
    // Even a return to the departure pin has a nonzero tangent.
    let bow: Float = 46 + 32 * max(0, 1 - distance / 190)
    let radius = bow / 2 + distance * distance / (8 * bow)
    let angle = 4 * atan2(2 * bow, distance)
    func path(_ f: Float) -> V {
      let u = f / 259
      let phase = angle * (u - 0.068 * sin(2 * Float.pi * u) - 0.5)
      let along = distance / 2 + radius * sin(phase)
      let across = bow - radius * (1 - cos(phase))
      return start + axis * along + side * across
    }
    let mid = path(43)
    let clear = path(82)
    inlet = SIMD4(mid.x, mid.z, clear.x, clear.z)
    let tangent = normalize(path(t + 1) - path(t - 1))
    heading = atan2(tangent.x, tangent.z)
    let rise = smooth(t, 50, 145)
    let dive = smooth(t, 184, 267)
    let lift = rise - dive
    let surge = smooth(t, 44, 82) - smooth(t, 87, 146)
    let beat = t * 0.173 + sin(t * 0.041) * 0.44
    let bank = -0.34 * sin(t * 0.036 - 0.65) + 0.12 * sin(t * 0.073)
    roll = bank * (0.45 + lift * 0.65)
    let pitch = -0.39 * surge + 0.31 * sin(dive * .pi) + 0.034 * sin(beat)
    let rot =
      Q(angle: heading, axis: up) * Q(angle: pitch, axis: right) * Q(angle: roll, axis: nose)
    let rig = Self.animate(bind, j, t, beat: beat, surge: surge, dive: dive)
    bones = rig.palette
    let altitude = rig.height + 57 * lift + 5.4 * dive + 3.6 * sin(0.066 * t) * lift
    center = path(t) + up * (altitude - 0.115 * cos(beat))
    mount = Self.place(center - rot.act(rig.seat * rig.scale), rot, rig.scale)
    rider = Self.place(center, rot * rig.saddle, rig.size)
  }

  // The ground renderer positions the actor's origin at the saddle. Keeping
  // this binding in the skeleton lets the tail move independently while
  // the rider remains seated, including on the last few steps into town.
  static func fieldPalette(
    _ joints: [RescueJoint], _ pose: Pose
  ) -> [M]? {
    guard let species = pose.graphic, let bind = RideSkeleton(Int(species), joints) else {
      return nil
    }
    let flying = pose.flightTime != nil
    guard flying || species == 406 else { return nil }
    let t = pose.flightTime ?? pose.phase * 7.1
    let beat = t * 0.173 + sin(t * 0.041) * 0.44
    let rig = animate(
      bind, joints, t, beat: beat, surge: flying ? 0.25 : 0, dive: flying ? 1 : 0,
      swimming: !flying)
    let pivot = place(-rig.seat, Q(angle: 0, axis: up))
    return rig.palette.map { pivot * $0 }
  }

  private struct Contact {
    let seat: V
    let saddle: Q
    let scale: Float
    let height: Float
    let size: Float
    let palette: [M]
  }

  private static func animate(
    _ bind: RideSkeleton, _ j: [RescueJoint], _ t: Float, beat: Float, surge: Float, dive: Float,
    swimming: Bool = false
  ) -> Contact {
    var seat = V.zero
    var saddle = Q(angle: 0, axis: up)
    let scale: Float
    let height: Float
    var size: Float = 1
    var palette = [M](repeating: matrix_identity_float4x4, count: j.count)
    switch bind {
    case .dragon, .coil:
      let original = j.count == 56
      scale = original ? 2.05 : 1.62
      height = original ? 1.21 : 1.04
      let chain = original ? Array(0..<36) : Array((0...7).reversed()) + Array(8...18)
      let contact = original ? 7 : 3
      var nodes = [V.zero]
      var arc: Float = 0
      for i in 1..<chain.count {
        let step =
          original ? RayquazaRig.spacing : length(j[chain[i]].pivot - j[chain[i - 1]].pivot)
        arc += step
        let a = 2.02 * arc - 0.097 * t
        let wave = 0.11 + 0.67 * smooth(arc, 0.8, 3.4)
        // At skim height flatten the wave vertically and curl the tail
        // clear of the surface. Release it as the head starts to climb.
        let air = swimming ? 0 : smooth(t, 54, 84)
        let drop: Float
        if swimming {
          let tip = 1 - smooth(arc, 0.2, 1.55)
          drop = -0.09 * tip + 0.12 * wave * cos(a * 0.79)
        } else {
          drop = wave * (0.29 + 0.43 * air) * cos(a * 0.83) - 0.014 - 0.041 * air
        }
        let direction = V(wave * sin(a), drop, -1)
        nodes.append(nodes[i - 1] + normalize(direction) * step)
      }
      func frame(_ v: V) -> Q {
        let z = normalize(v)
        let x = normalize(cross(up, z))
        return Q(simd_float3x3(x, cross(z, x), z))
      }
      func facing(_ i: Int) -> Q {
        frame(nodes[max(0, i - 1)] - nodes[min(i + 1, chain.count - 1)])
      }
      saddle = facing(contact)
      seat = nodes[contact] + saddle.act(up * (original ? 0.10 : 0.174))
      if original {
        var act = RayquazaRig.Flight()
        act.jaw = 0.08 + 0.29 * surge
        act.crest = 0.18 + 0.18 * surge
        act.whisk = 0.32 * sin(beat)
        act.yaw = -0.11 * sin(t * 0.055)
        act.pitch = -0.14 * surge
        act.lift = 0.23 + 0.21 * surge
        act.reach = -0.48 + 0.19 * cos(beat * 0.6)
        act.elbow = 0.45
        act.claw = 0.26
        palette = RayquazaRig.fly(j, nodes, back: nodes.map { _ in up }, act)
      } else {
        // Base artwork has an independent, unevenly spaced helix. Transport
        // each rest tangent into the flight curve, keeping its own length.
        for (i, k) in chain.enumerated() {
          let prev = j[chain[max(0, i - 1)]].pivot
          let next = j[chain[min(i + 1, chain.count - 1)]].pivot
          let q = i == 0 ? facing(i) : facing(i) * frame(prev - next).inverse
          palette[k] = Self.place(nodes[i] - q.act(j[k].pivot), q)
        }
        for k in 19..<j.count where j[k].parent >= 0 { palette[k] = palette[j[k].parent] }
      }
    default:
      let roots: [Int]
      let segments: Int
      switch bind {
      case .gull:
        roots = [11, 21]
        segments = 4
        seat = V(0, 0.317, -0.044)
        scale = 2.36
        height = 1.23
      case .swallow:
        roots = [13, 29]
        segments = 4
        seat = V(0, 0.53, -0.135)
        scale = 2.06
        height = 1.45
      case .pelican:
        roots = [7, 16]
        segments = 3
        seat = V(0, 1.39, -0.30)
        scale = 1.43
        height = 2.18
      default:
        roots = j.indices.filter { ["LWing", "RWing"].contains(j[$0].name) }
        segments = 2
        seat = V(0, j.count == 17 ? 0.58 : j.count == 18 ? 0.83 : 0.63, -0.30)
        scale = 1.79
        height = 1.46
      }
      size = 0.94
      let amplitude = 0.49 + 0.19 * surge - 0.23 * smooth(t, 130, 162) + 0.32 * dive
      for i in j.indices {
        var q = Q(angle: 0, axis: up)
        for root in roots where i >= root && i < root + segments {
          let sign: Float = j[root].pivot.x > 0 ? 1 : -1
          func flap(_ k: Int) -> Q {
            let lag = Float(k) * (segments == 2 ? 0.84 : 0.43)
            let lift = 0.12 + amplitude * sin(beat - lag) - lag * 0.11
            return Q(angle: sign * lift, axis: nose) * Q(angle: 0.17 * cos(beat - lag), axis: right)
          }
          q = i == root ? flap(0) : flap(i - root - 1).inverse * flap(i - root)
        }
        if ["LLeg", "RLeg", "L_Heel", "R_Heel", "LShank", "RShank"].contains(j[i].name) {
          q = Q(angle: 0.85 - 0.5 * dive, axis: right)
        }
        if ["Tail", "Rump", "Pygostyle"].contains(j[i].name) {
          q = Q(angle: 0.17 * cos(beat) + 0.22 * dive, axis: right)
        }
        let parent = j[i].parent
        let local = Self.place(j[i].pivot - q.act(j[i].pivot), q)
        palette[i] = parent < 0 ? local : palette[parent] * local
      }
    }
    return Contact(
      seat: seat, saddle: saddle, scale: scale, height: height, size: size, palette: palette)
  }
}

// Once the destination field is live, present the last part of Fly in
// the town renderer. The bird/dragon shares depth, shadows, and ground
// height with the trainer. The cartridge drop task decides when we land.
struct FlightArrival {
  private var touchdown: UInt32?

  mutating func sample(_ state: FlightState, poses: inout [Int32: Pose]) {
    zoom = 0
    clock = 0
    let species = Int32(state.carrier)
    guard [305, 309, 310, 406].contains(species), Duel.installed.contains(species),
      var player = poses[255], state.phase == FlyLand
    else { return }
    let progress = state.stage == 0 ? 0 : 35 - min(35, max(0, Int(state.descent)))
    if state.stage >= 3, touchdown == nil {
      let elapsed = state.stage == 6 ? 54 : state.stage == 5 ? 27 : state.stage == 4 ? 1 : 0
      touchdown = state.tick &- UInt32(elapsed)
    }
    let release = Float(min(80, state.tick &- (touchdown ?? state.tick)))
    guard release < 55 else { return }
    let t = Float(progress)
    let glide = smooth(t, 0, 27)
    let approach = 1 - glide
    let separate = smooth(t, 11, 35)
    let jump = sin(Float.pi * separate)
    // Brake alongside the trainer. The rider steps clear before the
    // recall, and the shell closes during the cartridge's landing task.
    let hover = smooth(t, 15, 35)
    let landing = smooth(release, 0, 12)
    let reach = smooth(release, 1, 14) * (1 - smooth(release, 42, 54))
    let returnToHand = smooth(release, 14, 34)
    let target = player.position
    let arc = V2(
      -5.2 * approach + 1.84 * hover + 0.22 * landing,
      0.76 + 0.34 * approach + 0.04 * hover)
    let heading: Float = 1.21 + 0.28 * glide - hover * 0.08 - 0.34 * landing
    let altitude: Float = 1.28 + 1.81 * approach + 0.41 * hover - 0.26 * landing
    let turn = 1.31 * reach
    let hand = target + V2(0.38, 0.32) * reach
    let height = player.scale * (0.56 + 0.35 * reach)

    if release < 34 {
      let from = target + arc
      let pull = returnToHand * returnToHand
      var mount = Pose(position: from + (hand - from) * pull, graphic: species, yaw: heading)
      mount.flightTime = 253 + t + release
      mount.lift = altitude + (height - altitude) * pull + 0.22 * sin(.pi * pull)
      mount.scale = (species == 406 ? 1.04 : 1.13) * (1 - returnToHand)
      mount.tilt = 0.10 * approach - 0.15 * hover + 0.28 * returnToHand
      mount.weight = 1
      mount.flash = smooth(release, 10, 22)
      if mount.scale > 0.004 { poses[SurfRide.mount] = mount }
    }
    if separate < 1 {
      let leaving = smooth(t, 21, 35)
      let start = target + arc
      player.position = start + (target - start) * separate
      player.graphic = state.girl ? 92 : 2
      player.phase = (6 - 5 * leaving) * (.pi / 9)
      player.yaw = heading * (1 - leaving)
      player.weight = 1
      player.lift = (altitude - player.scale * 0.61) * (1 - separate) + 0.85 * jump
      player.tilt = 0.12 * approach - 0.16 * jump
    } else {
      let spring = sin(.pi * min(1, release / 13))
      player.tilt = 0.12 * spring
      player.action = .zero
      player.graphic = state.girl ? 93 : 3
      player.phase = 5 * .pi / 6
      player.weight = 0.96 * reach
      player.yaw = turn
    }
    poses[255] = player
    let present = smooth(release, 1, 7) * (1 - smooth(release, 45, 53))
    if present > 0.001 {
      let lid = smooth(release, 9, 14) * (1 - smooth(release, 32, 37))
      let snap = sin(.pi * smooth(release, 33, 40))
      poses[Self.shell] = Pose(
        position: hand, lift: height + 0.025 * snap, scale: 1.12 * present,
        tilt: -0.22 * lid + 0.10 * snap, flash: 0.14 * lid + 0.28 * snap,
        action: V4(lid, 4, 0, 0), yaw: 0.74)
    }
    clock = release
    zoom = smooth(t, 9, 35) * (1 - smooth(release, 32, 54))
  }

  // Field-command clips share vertex order across their poses. Find the
  // frame that offers the palm, even if a replacement pack has a different
  // gesture. Read a small sample only once, on the first recall per outfit.
  struct Grip {
    let rest, raised: V3
    let phase: Float

    init?(_ data: UnsafeRawBufferPointer, first: Int, step: Int, count: Int) {
      guard first >= 0, first < data.count, step >= 20, step.isMultiple(of: 20),
        (2...64).contains(count), count <= (data.count - first) / step
      else { return nil }
      func vertex(_ offset: Int) -> V3 {
        func read(_ i: Int) -> Float {
          Float(data.loadUnaligned(fromByteOffset: offset + i, as: Int16.self)) / 768
        }
        return V3(read(0), read(2), read(4))
      }
      var hand = [Int]()
      let jump = max(1, step / 120_000) * 20
      for offset in stride(from: first, to: first + step, by: jump) {
        let p = vertex(offset)
        if p.x < -0.16, p.x > -0.36, p.y > 0.46, p.y < 0.70, p.z > -0.069 {
          hand.append(offset)
        }
      }
      guard hand.count >= 4 else { return nil }
      func center(_ frame: Int) -> V3 {
        hand.reduce(V3.zero) { $0 + vertex($1 + step * frame) } / Float(hand.count)
      }
      rest = center(0)
      var best: Float = -.infinity
      var frame = 0
      for i in 1..<count {
        let v = center(i)
        let score = v.z - 0.51 * abs(v.y - 0.91)
        if score > best {
          best = score
          frame = i
        }
      }
      raised = center(frame)
      guard raised.z - rest.z > 0.10 else { return nil }
      phase = 2 * .pi * Float(frame - 1) / Float(count - 1)
    }

    func attach(to poses: inout [Int32: Pose]) {
      guard var player = poses[255], var ball = poses[FlightArrival.shell] else { return }
      player.phase = phase
      let f = player.weight
      let p = (rest + (raised - rest) * f + V3(0, 0.024, 0.085)) * player.scale
      let c = cos(player.yaw)
      let s = sin(player.yaw)
      let at = player.position + V2(p.x * c + p.z * s, p.z * c - p.x * s)
      if var flyer = poses[SurfRide.mount] {
        let pull = 1 - min(1, flyer.scale)
        flyer.position += (at - ball.position) * pull * pull
        flyer.lift += (p.y - ball.lift) * pull * pull
        poses[SurfRide.mount] = flyer
      }
      ball.position = at
      ball.lift = p.y
      poses[FlightArrival.shell] = ball
      poses[255] = player
    }
  }

  // Same shell and hinge as battle recall. Load no additional scene.
  static let shell: Int32 = 9722
  private var clock: Float = 0
  private var zoom: Float = 0

  func frame(_ clip: inout simd_float4x4, hero: Pose, aspect: Float) {
    guard zoom > 0 else { return }
    let p = hero.position
    let close = clip * V4(p.x + 0.84, hero.lift + 1.03, p.y + 0.21, 1)
    let scale = 1 + zoom * min(0.85, max(0.28, aspect * 0.61))
    let drift = -zoom * scale / max(0.01, close.w)
    var pan = matrix_identity_float4x4
    pan.columns.0.x = scale
    pan.columns.1.y = scale
    pan.columns.3.x = close.x * drift
    pan.columns.3.y = close.y * drift
    clip = pan * clip
  }

  /// A short pulse from the shell, followed by the rider flowing back
  /// along that same line. The creature itself changes size in the field.
  func draw(_ ink: inout BattleInk, shell: Pose, carrier: Pose?, quiet: Bool) {
    typealias V = SIMD3<Float>
    typealias C = SIMD4<Float>
    let to = V(shell.position.x, shell.lift, shell.position.y)
    let t = clock
    let power: Float = quiet ? 0.38 : 1
    if let carrier, t > 10 {
      let p = V(carrier.position.x, carrier.lift, carrier.position.y)
      let ray = smooth(t, 10, 14)
      let shrink = smooth(t, 14, 34)
      let point = to + (p - to) * ray
      let d = point - to
      if length_squared(d) > 0.0001 {
        let dir = normalize(d)
        let side = normalize(cross(dir, V(0, 0, 1)))
        let w = side * ((0.024 + 0.047 * ray) * (1 - 0.57 * shrink))
        let middle = to + d * 0.59
        let line = [to, middle, point]
        ink.strip(line, [w * 0.28, w * 2.1, w * 3.2], C(1, 0.021, 0.13, power), 1)
        ink.strip(line, [w * 0.16, w * 0.42, w * 0.65], C(1, 0.87, 0.89, power), 1)
        if !quiet {
          ink.spiral(
            point, axis: dir, progress: smooth(t, 11, 34),
            radius: 0.73 * (1 - shrink) + 0.08, pitch: 0.43,
            tint: C(1, 0.065, 0.21, 1.32), count: 3)
        }
      }
    }
    let seal = smooth(t, 31, 45)
    guard seal > 0, seal < 1 else { return }
    let f = sin(.pi * seal) * power
    for i in 0..<8 {
      let a = Float(i) * (.pi / 4) + 0.37
      let r = V(cos(a), sin(a), 0.31)
      let w = V(-sin(a), cos(a), 0) * (0.036 * f)
      let l: Float = i.isMultiple(of: 2) ? 0.37 : 0.23
      let base = to + V(0, 0.075, 0.088) + r * (0.049 + 0.15 * seal)
      ink.strip(
        [base, base + r * l * 0.38, base + r * l], [.zero, w, .zero], C(1, 0.79, 0.29, f), 1)
    }
  }
}
