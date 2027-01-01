import Meadow
import simd

// World-space strips and faceted fragments, depth-tested against the meadow.
struct BattleInk {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>
  struct Vertex {
    var position: V
    var color: C
    var brush = C.zero
  }
  var vertices = [Vertex]()
  // The same rigid anchor as Agility. A group of disconnected plates
  // should follow one fighter's mark instead of stretching down the lane.
  mutating func anchorPlates(from first: Int, at p: V) {
    let mark = -100 - BattleStage.lane(V2(p.x, p.z))
    for index in first..<vertices.count { vertices[index].brush.w = mark }
  }

  private var path = [(tick: Int, point: V)]()
  private var contact: V?
  mutating func quad(_ a: V, _ b: V, _ c: V, _ d: V, _ first: C, _ last: C) {
    let x = Vertex(position: a, color: first)
    let y = Vertex(position: b, color: first)
    let z = Vertex(position: c, color: last)
    let w = Vertex(position: d, color: last)
    vertices.append(contentsOf: [x, y, z, z, w, x])
  }
  // Ground history follows the rendered root, independent of the move.
  // Each sample stores tile coordinates, current strength and radius.
  typealias Turf = MeadowFrame.Turf
  private(set) var turf = Turf()
  /// The floor of this fight, for whatever is torn out of it.
  private(set) var ground = BattleGround.meadow
  private var traces = [Int32: [(Int, V2, Float)]]()
  private mutating func displace(_ event: Encounter, _ poses: [Int32: Pose]) {
    let now = event.tick
    var trails = [C]()
    for (id, species) in [(event.allySlot, event.ally.species), (event.foeSlot, event.foe.species)] {
      guard let p = poses[id] else {
        trails += Array(repeating: C.zero, count: 4)
        continue
      }
      var history = traces[id] ?? []
      history.removeAll { now - $0.0 > 20 || now < $0.0 }
      if history.last?.0 != now { history.append((now, p.position, p.lift)) }
      traces[id] = history
      for i in 0..<4 {
        let offset = i * 5
        guard let sample = history.last(where: { now - $0.0 >= offset }) else {
          trails.append(.zero)
          continue
        }
        let prior = history.last(where: { $0.0 < sample.0 }) ?? sample
        let drop = max(0, prior.2 - sample.2)
        let strength = (1 - smooth(sample.2, 0.01, 0.24)) * (1 - Float(offset) / 21)
        let size: Float = species == 288 ? 0.44 : 0.29
        let spread = size + min(0.38, drop * 3 + length(sample.1 - prior.1) * 0.85)
        trails.append(C(sample.1.x, sample.1.y, strength, spread))
      }
    }
    turf.tracks = (
      trails[0], trails[1], trails[2], trails[3], trails[4], trails[5], trails[6], trails[7]
    )
  }
  // Tapered ribbons wind around a world-space axis. The forward edge moves
  // faster than the tail, leaving a short-lived helix instead of a billboard.
  mutating func spiral(
    _ center: V, axis: V, progress: Float, radius: Float,
    pitch: Float, tint: C, count: Int
  ) {
    guard progress > 0, progress < 1 else { return }
    let a = normalize(cross(axis, V(0, 0, 1)))
    let b = cross(axis, a)
    let opacity = sin(.pi * progress)
    for strand in 0..<count {
      var points = [V]()
      var widths = [V]()
      for j in 0...34 {
        let f = Float(j) / 34
        let angle = Float(strand) * 2 * .pi / Float(count) + progress * 6.6 + f * 3.63
        let radial = a * cos(angle) + b * sin(angle)
        let r = radius * (0.68 + 0.32 * f)
        let rise = pitch * (progress * 1.6 + f * 0.8 - 1.05)
        points.append(center + radial * r + axis * rise)
        widths.append((radial + axis * 0.76) * (0.098 * opacity * sin(.pi * f)))
      }
      strip(points, widths, C(tint.x, tint.y, tint.z, tint.w * opacity), 1)
    }
  }

  private mutating func recall(_ event: Encounter, _ poses: [Int32: Pose]) {
    let t = Float(event.departure)
    for i in 0..<3 {
      guard let ball = poses[Int32(401 + i)] else { continue }
      let center = V(ball.position.x, ball.lift, ball.position.y)
      let u = smooth(t, 1, 35)
      if u > 0 && u < 1 {
        let start = V(ball.position.x, 0.62, i == event.starter ? 15.32 : 14.70)
        let dir = normalize(start - center)
        let point = start + (center - start) * u
        spiral(
          point, axis: dir, progress: u, radius: 0.50 * (1 - u) + 0.11, pitch: 0.42,
          tint: C(1, 0.14, 0.22, 1.18), count: 2)
        let width = V(0.128 * sin(.pi * u), 0, 0)
        strip(
          [point, point + (center - point) * 0.46, center], [.zero, width, width * 0.19],
          C(1, 0.12, 0.21, 1), 1)
      }
      if i == event.starter {
        let strength = sin(.pi * smooth(t, 25, 98))
        if strength > 0 {
          for j in 0..<11 {
            let k = Float(j)
            let time = (t + k * 3.6) * 0.094
            let dir = V(cos(time), sin(time), sin(k * 4))
            let p = center + dir * (strength * (0.19 + 0.17 * abs(cos(k))))
            let w = V(0, 0.014, 0) * strength
            strip([p - dir * 0.08, p + dir * 0.02], [w, w], C(1, 0.58, 0.18, strength), 2)
          }
        }
      }
    }
  }
  // Ball release: a fan of light slips between the shell halves, then
  // scatters glints around the materializing partner.
  private mutating func summon(
    _ event: Encounter, _ poses: [Int32: Pose], _ eye: V, opponent: Bool = false
  ) {
    let t = opponent ? Float(event.foeThrow ?? 0) + 20 : event.throwTime
    let ball = opponent ? event.foeBall : Int32(401 + event.starter)
    let origin = opponent ? V(11.04, 0.73, 14.22) : V(8.96, 0.73, 15.78)
    let view = normalize(eye - origin)
    let right = normalize(cross(V(0, 1, 0), view))
    let up = cross(view, right)
    if t >= (opponent ? 21 : 31), let p = poses[ball] {
      let point = V(p.position.x, p.lift, p.position.y)
      path.append((event.tick, point))
      path.removeAll { event.tick - $0.tick > 7 }
      let curve = path.map { $0.point }
      let width = curve.indices.map { up * (0.042 * Float($0) / Float(curve.count)) }
      strip(curve, width, C(0.38, 0.82, 1, 0.78), 1)
    }
    guard t > 50 else { return }
    let age = t - 50
    let glow = smooth(age, 0, 4) * (1 - smooth(age, 5, 16))
    let lift = smooth(age, 0, 28)
    spiral(
      origin, axis: V(0, 1, 0), progress: lift, radius: 0.16 + 0.77 * lift, pitch: 0.91,
      tint: C(0.12, 0.73, 1, 1.18), count: 3)
    if age >= 3 {
      impact = Impact(
        source: C(origin, age - 2), impulse: C(0, -1, 0, 0.8), tint: C(0.19, 0.79, 1, 1))
    }
    for i in 0..<24 {
      let seed = Float(i)
      let angle = seed * 2.39996
      let axis = up * sin(angle) + right * cos(angle)
      let side = cross(axis, view)
      let span = 0.43 + 0.57 * abs(sin(seed * 6.78))
      let v = origin + view * 0.08
      if glow > 0 {
        strip(
          [v, v + axis * 0.1, v + axis * glow * span], [side * 0.084, side * 0.05, .zero],
          C(0.26, 0.88, 1, glow), 1)
      }
      let u = smooth(age, 2 + seed * 0.24, 22 + seed * 0.35)
      let spark = v + axis * (u * span * 1.56) + up * (0.35 * u * u) + view * (0.3 * cos(seed))
      let radius = sin(.pi * u) * 0.044
      for dir in [up, right] {
        let w = cross(view, dir) * radius * 0.22
        strip(
          [spark - dir * radius * 2, spark, spark + dir * radius * 2], [.zero, w, .zero],
          C(0.65, 1, 1, 1), 1)
      }
    }
  }
  mutating func update(
    _ event: Encounter?, _ poses: [Int32: Pose], _ bones: [Int32: [simd_float4x4]], _ eye: V,
    casterSlot: Int32? = nil
  ) {
    turf = Turf()
    if let event { ground = event.ground }
    if let event, event.inBattle { displace(event, poses) } else { traces.removeAll() }
    impact = Impact()
    vertices.removeAll(keepingCapacity: true)
    if let event, event.inBattle, event.duel.active {
      openingRain(event.duel.rainTick, eye)
      openingSun(event.duel.sunTick)
      openingSand(event.duel.sandTick, eye)
      let guards = event.duel.substitutes
      if guards.0.visible || guards.1.visible {
        let forward = V2(0.8, -0.6)
        let center = V2(10, 15)
        if poses[event.allySlot] != nil {
          shelter(guards.0, at: center - forward * 1.3, forward: forward, eye: eye)
        }
        if poses[event.foeSlot] != nil {
          shelter(guards.1, at: center + forward * 1.3, forward: -forward, eye: eye)
        }
      }
      event.duel.safari?.paint(&self)
    }
    if let event, event.departing {
      recall(event, poses)
      path.removeAll()
      return
    }
    if let event, event.inBattle, let capture = event.duel.capture {
      path.removeAll()
      contact = nil
      if let ball = poses[401] {
        turf.tracks.7 = capture.track(ball)
        capture.paint(&self, ball, eye)
      }
      return
    }
    if let event, event.sending {
      summon(event, poses, eye)
      return
    }
    if let event, event.inBattle, let t = event.foeThrow, (0...70).contains(t) {
      summon(event, poses, eye, opponent: true)
      return
    }
    guard let event, event.inBattle, let beat = event.shot, beat.move != .tailWhip,
      let ally = poses[event.allySlot],
      let wild = poses[event.foeSlot]
    else {
      path.removeAll()
      contact = nil
      return
    }
    // The blow itself was over before the health bar had run down.
    if beat.collapse {
      path.removeAll()
      contact = nil
      return
    }
    let actor = beat.side > 0 ? ally : wild
    let victim = beat.side > 0 ? wild : ally
    let t = beat.performanceAge
    let h = beat.impact
    let axis = V(0.8, 0, -0.6) * beat.side
    let up = V(0, 1, 0)
    let lateral = V(0.6, 0, 0.8)
    let light = C(1, 0.96, 0.67, 1)
    func world(_ p: Pose, _ v: V) -> V {
      let tilt = simd_quatf(angle: p.tilt, axis: V(1, 0, 0))
      let yaw = simd_quatf(angle: p.yaw, axis: up)
      return V(p.position.x, p.lift + 0.012, p.position.y) + yaw.act(tilt.act(v * p.scale))
    }
    let root = world(actor, .zero)
    let target = world(victim, V(0, 0.52, 0))
    let view = normalize(eye - target)
    let right = normalize(cross(up, view))
    let vertical = cross(view, right)
    func point(_ id: Int32, _ index: Int, _ v: V) -> V {
      let caster = beat.side > 0 ? event.allySlot : event.foeSlot
      guard (beat.side > 0 ? event.ally.species : event.foe.species) == id,
        let rig = bones[caster], rig.indices.contains(index) else { return v }
      let p = rig[index] * C(v, 1)
      return V(p.x, p.y, p.z)
    }
    // Only Treecko's rescue rig has the authored palm. For other bodies
    // carry the leap down the lane to the defender's near surface.
    func poundPalm() -> V? {
      let caster = beat.side > 0 ? event.allySlot : event.foeSlot
      guard (beat.side > 0 ? event.ally.species : event.foe.species) == 277,
        bones[caster]?.indices.contains(7) == true else { return nil }
      return world(actor, point(277, 7, V(-0.61, 0.70, 0.23)))
    }
    var poundMark: V { target - axis * 0.58 + up * 0.14 }
    if beat.move == .pound && t > 148 && h < 11 && beat.resolve < 0.75 {
      let hand: V
      if let palm = poundPalm() {
        hand = palm
      } else {
        let high = root + up * (0.96 * actor.scale) + axis * (0.46 * actor.scale)
        let drop = smooth(beat.contact ?? 0, 0, 4)
        hand = high + ((contact ?? poundMark) - high) * drop
      }
      if path.last?.tick != event.tick { path.append((event.tick, hand)) }
      path.removeAll { event.tick - $0.tick > 6 }
      sweep(view, age: h)
    } else {
      path.removeAll()
    }
    if beat.move == .aeroblast {
      contact = nil
      drawAeroblast(beat, mouth: world(actor, V(0, 0.63, 0.38)), target: target, axis: axis)
      return
    }
    // Before the miss branch: these two go off whether or not they connect.
    if beat.detonates, drawNova(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis) {
      contact = nil
      return
    }
    if beat.move == .smokescreen {
      contact = nil
      sootScreen(beat, root, target, axis, right, vertical, aim())
      return
    }
    if beat.missed {
      // The attack passes through empty space. Let its wake comb the grass
      // without emitting a contact flash, burst or damage ripple.
      contact = nil
      switch beat.move {
      case .zapCannon, .hiddenPower, .secretPower:
        drawAuraFold(beat, root, target, axis, view)
        return
      case .payDay, .present, .eggBomb:
        coinParcelInk(beat, root, target, axis, right, vertical)
        return
      case .twineedle, .pinMissile, .spikeCannon:
        skyJavelin(beat, root, target, axis, view)
        return
      case .whirlwind, .cottonSpore:
        _ = technique(
          beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis
        )
        return
      case .razorWind, .petalDance, .silverWind, .poisonPowder, .sleepPowder, .spore:
        _ = technique(
          beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis
        )
        return
      default: break
      }
      let pass = smooth(beat.age, 70, 119)
      let air = sin(.pi * pass)
      if air > 0, !beat.ranged {
        let line = target + axis * (1.34 * pass - 0.92) - up * 0.34
        bend(axis, C(line, air * 0.74))
        for i in -1...1 {
          let edge = line + lateral * Float(i) * 0.17
          strip(
            [edge - axis * 0.64, edge - axis * 0.17 + up * 0.043, edge],
            [.zero, vertical * air * 0.022, .zero], C(0.8, 1, 0.89, 0.77 * air), 1)
        }
      }
      return
    }
    if beat.move == .blazeKick || beat.move == .meteorMash {
      let slot = beat.side > 0 ? event.allySlot : event.foeSlot
      let id = beat.side > 0 ? event.ally.species : event.foe.species
      let kick = beat.move == .blazeKick
      var socket: V?
      if id == (kick ? 282 : 400) {
        let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
        if let tip = body.forefoot(bones[slot], left: kick || beat.side < 0) {
          socket = event.stage.socket(world(actor, tip))
        }
      }
      if kick {
        blazeKick(beat, root, target, axis, view, socket)
      } else {
        meteorMash(beat, root, target, axis, view, socket)
      }
      contact = nil
      return
    }
    if beat.move == .howl || beat.move == .lick || beat.move == .odorSleuth {
      contact = nil
      let slot = beat.side > 0 ? event.allySlot : event.foeSlot
      let id = beat.side > 0 ? event.ally.species : event.foe.species
      let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
      let lips = event.stage.socket(world(actor, body.howlOrigin(bones[slot])))
      switch beat.move {
      case .lick: sense(beat, root, target, axis, view, mouth: lips)
      case .odorSleuth: odorSleuthDraft(beat, lips, target, axis, view)
      default: howl(beat, root, lips, axis, view, body.top.y)
      }
      return
    }
    if beat.move == .absorb {
      contact = nil
      let receiver = world(actor, V(0, 0.66, 0.18))
      let donor = target + view * 0.12
      absorb(beat, source: donor, receiver: receiver, view: view, right: right, vertical: vertical)
      return
    }
    func mantle() -> V2 {
      let slot = beat.side > 0 ? event.allySlot : event.foeSlot
      let id = beat.side > 0 ? event.ally.species : event.foe.species
      return BattleStage.body(id, event.duel.costumes[slot]).mantle
    }
    func receivingBody() -> BattleStage.Body {
      let own = beat.side > 0
      let to = own ? event.foeSlot : event.allySlot
      let receiver = own ? event.foe.species : event.ally.species
      return BattleStage.resting(to, receiver, event.duel.costumes[to])
    }
    func receivingRise() -> Float {
      let defender = receivingBody()
      let eyeHeight = 0.5 * (defender.face.0.y + defender.face.1.y)
      return min(1.25, max(0, 0.68 * eyeHeight - 0.62))
    }
    // Follow the casting head through its wind-up. Aim at the defender's
    // resting chest so recoil carries it away from the blast.
    func aim() -> (mouth: V, rise: Float) {
      let own = beat.side > 0
      let from = own ? event.allySlot : event.foeSlot
      let source = own ? event.ally.species : event.foe.species
      let caster = BattleStage.resting(casterSlot ?? from, source, event.duel.costumes[from])
      let mouth = event.stage.socket(world(actor, caster.howlOrigin(bones[from])))
      return (mouth, receivingRise())
    }
    let handled: Bool
    switch beat.move {
    case .destinyBond, .grudge, .imprison:
      drawPact(beat, root, target, axis, normalize(eye - root - up * 0.57), mantle())
      contact = nil
      return
    case .followMe, .helpingHand, .bellyDrum, .tailGlow:
      var tail = root
      if beat.move == .tailGlow {
        let slot = beat.side > 0 ? event.allySlot : event.foeSlot
        let id = beat.side > 0 ? event.ally.species : event.foe.species
        let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
        tail = event.stage.socket(world(actor, body.rearPoint(bones[slot])))
      }
      drawAttention(beat, root, tail, axis, normalize(eye - root - up * 0.57), mantle())
      contact = nil
      return
    case .conversion, .conversion2, .psychUp, .camouflage, .recycle:
      drawAdaptation(beat, root, target, axis, normalize(eye - root - up * 0.57))
      contact = nil
      return
    case .teleport, .minimize, .splash, .batonPass:
      drawTransit(beat, root, target, axis, normalize(eye - root - up * 0.57))
      contact = nil
      return
    case .softboiled, .milkDrink, .slackOff, .wish:
      let slot = beat.side > 0 ? event.allySlot : event.foeSlot
      let id = beat.side > 0 ? event.ally.species : event.foe.species
      let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
      let lips = event.stage.socket(world(actor, body.howlOrigin(bones[slot])))
      drawRespite(beat, root, lips, axis, normalize(eye - root - up * 0.57), mantle())
      contact = nil
      return
    case .withdraw, .acidArmor, .ironDefense, .sharpen:
      drawCarapace(beat, root, mantle(), axis, normalize(eye - root - up * 0.57))
      contact = nil
      return
    case .mist, .haze, .waterSport:
      drawSquall(beat, root, target, axis, normalize(eye - root - up * 0.57))
      contact = nil
      return
    case .lusterPurge, .mistBall:
      let cast = aim()
      eonCast(beat, cast.mouth, target + up * cast.rise, axis, view)
      contact = nil
      return
    case .lockOn, .foresight:
      let slot = beat.side > 0 ? event.foeSlot : event.allySlot
      let id = beat.side > 0 ? event.foe.species : event.ally.species
      let size = BattleStage.body(id, event.duel.costumes[slot]).mantle
      if beat.move == .lockOn {
        lockOnJaws(beat, target, axis, view, size)
      } else {
        foresightMeridian(beat, target, axis, view, size)
      }
      contact = nil
      return
    case .safeguard, .magicCoat, .barrier, .harden:
      drawPalisade(beat, root, mantle(), axis, normalize(eye - root - up * 0.57))
      contact = nil
      return
    case .poisonSting, .bite, .crunch: handled = drawFang(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .razorLeaf, .vineWhip: handled = drawRazor(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .willOWisp, .dragonRage: handled = drawCinder(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .whirlpool, .bubbleBeam: handled = drawVortex(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .wrap, .bind: handled = drawBind(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .charge: handled = drawStatic(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .ember, .waterGun: handled = drawElement(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .focusEnergy, .confusion: handled = drawPsyche(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .gust, .peck: handled = drawGale(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .doubleKick, .bide: handled = drawCounter(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .mudSlap, .bulletSeed: handled = drawVolley(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .scratch, .cut: handled = drawSlash(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .furyCutter, .pursuit: handled = drawFlurry(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .focusPunch, .bulkUp: handled = drawResolve(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .armThrust, .rockSmash: handled = drawThrust(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .lowKick, .vitalThrow: handled = drawScuffle(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .thunderShock, .spark: handled = drawDynamo(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .thunderbolt, .thunderWave:
      handled = drawBolts(beat, root: root, target: target, view: view, axis: axis, aim: aim)
    case .screech, .roar: handled = drawShriek(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .leafBlade, .karateChop: handled = drawCrescent(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .dig, .strength: handled = drawSubmerge(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .sonicBoom, .supersonic: handled = drawMagnetic(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .overheat: handled = drawOverheat(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .rollout: handled = drawRicochet(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .facade, .headbutt: handled = drawFacade(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .megaDrain, .gigaDrain: handled = drawDrain(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .wingAttack, .aerialAce: handled = drawFeather(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .fly, .dragonBreath: handled = drawSoar(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .fireBlast, .flameWheel:
      handled = drawInferno(beat, root: root, target: target, view: view, axis: axis, aim: aim)
    case .earthquake, .magnitude: handled = drawQuake(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .rockSlide, .sandstorm: handled = drawAvalanche(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .yawn, .amnesia: handled = drawRestless(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .weatherBall, .waterPulse: handled = drawForecast(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .protect, .flail: handled = drawBarrier(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .psychic, .futureSight: handled = drawMind(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .lightScreen, .reflect: handled = drawVeil(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .cosmicPower, .rapidSpin:
      handled = drawOrbit(
        beat, root: root, target: target, view: view, axis: axis, mantle: mantle())
    case .confuseRay, .hypnosis: handled = drawMirage(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .rainDance, .sunnyDay:
      handled = drawStormfront(
        beat, root: root, target: target, view: view, axis: axis,
        lift: beat.move == .rainDance ? event.stormLift : 0)
    case .iceBeam, .blizzard: handled = drawIcefield(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .sacredFire: handled = drawSacredFire(beat, root: root, target: target, view: view, right: right, axis: axis)
    case .solarBeam, .hyperBeam:
      handled = drawHelios(beat, root: root, target: target, view: view, axis: axis, aim: aim)
    case .eruption:
      eruption(beat, root, target, axis, view, mantle())
      handled = true
    case .poisonGas:
      poisonUndertow(beat, root, target, axis, right, vertical, aim())
      handled = true
    case .calmMind, .meditate: handled = drawMindEye(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .hydroPump, .surf: handled = drawDrench(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .sheerCold, .hail: handled = drawFrost(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .waterSpout, .muddyWater: handled = drawFlood(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .thunder, .shockWave: handled = drawTempest(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .flamethrower, .fireSpin: handled = drawSteam(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .shadowBall, .astonish: handled = drawPhantom(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .dive, .waterfall: handled = drawDescent(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .twister, .swift: handled = drawCyclone(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .uproar, .perishSong: handled = drawLastCry(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .recover, .rest: handled = drawRemedy(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .dragonClaw, .dragonDance: handled = drawWyvern(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .outrage, .doubleEdge: handled = drawFury(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .swordsDance, .falseSwipe: handled = drawSaber(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .substitute, .counter: handled = drawBulwark(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .hydroCannon: handled = drawCannon(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .toxic, .sludgeBomb: handled = drawVenom(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .skyAttack, .knockOff: handled = drawRaptor(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .flash, .magicalLeaf: handled = drawShine(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .attract, .taunt: handled = drawHeart(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .fakeOut, .faintAttack: handled = drawSlip(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .brickBreak, .skyUppercut: handled = drawCleave(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .blastBurn: handled = drawHellfire(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .airCutter, .steelWing: handled = drawComet(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .shadowPunch, .curse: handled = drawSpirit(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .frenzyPlant: handled = drawAncient(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .stomp, .bodySlam: handled = drawRumble(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .healBell, .refresh: handled = drawClarity(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .painSplit, .skillSwap: handled = drawExchange(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .snore, .sleepTalk: handled = drawDrowse(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .detect, .endure: handled = drawWard(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .ironTail, .poisonTail: handled = drawSerpent(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .morningSun, .moonlight: handled = drawCorona(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .stockpile, .spitUp, .swallow: handled = drawHunger(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .crushClaw, .furySwipes: handled = drawClutch(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .psychoBoost: handled = drawStrike(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .psybeam, .psywave: handled = drawGleam(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .doubleTeam, .agility: handled = drawPoise(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    case .smog, .sludge: handled = drawSmog(beat, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    default: handled = false
    }
    if handled {
      contact = nil
      return
    }
    let gazeEye: V? =
      beat.move == .glare || beat.move == .scaryFace || beat.move == .mindReader
      ? event.stage.socket(world(actor, stillGazeEye(beat, event, casterSlot, bones))) : nil
    let aimHeight: Float
    switch beat.move {
    case .glare, .mindReader: aimHeight = receivingRise()
    case .meanLook: aimHeight = min(1.36, max(0, receivingBody().top.y - 1.24))
    case .poisonPowder, .sleepPowder, .stunSpore, .spore:
      // Clear the underside of a floating head on the last part of the arc.
      let face = receivingBody().face
      aimHeight = min(1.48, max(0, 0.46 * (face.0.y + face.1.y) - 0.74))
    default: aimHeight = 0
    }
    if technique(
      beat, root: root, target: target + up * aimHeight, view: view, right: right,
      vertical: vertical, axis: axis, gazeEye: gazeEye)
    {
      contact = nil
      return
    }
    if beat.status {
      if beat.move == .leer {
        let own = beat.side > 0
        let id = own ? event.ally.species : event.foe.species
        let origin: V
        if id == 277 {
          origin = point(277, 2, V(-0.192, 1.09, 0.28))
        } else {
          let slot = own ? event.allySlot : event.foeSlot
          let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
          origin = body.leerOrigin(bones[slot], ally: own)
        }
        let iris = world(actor, origin) + view * 0.085
        // Hold the eye light through the push-in, then send the glint down
        // the gaze line. Let the reflected light die on the defender.
        let shine = smooth(t, 33, 65) * (1 - smooth(t, 108, 147))
        let focus = target + up * 0.11 - axis * 0.39 + view * 0.12
        let travel = smooth(t, 85, 131)
        let head = iris + (focus - iris) * travel
        let flash = smooth(t, 85, 106) * (1 - smooth(t, 130, 161))
        turf.direction = C(axis, beat.force)
        impact.tint = C(0.85, 0.19, 0.035, 1)
        turf.fronts.0 = C(head, flash * 0.65)
        if flash > 0 {
          let tail = iris + (focus - iris) * smooth(t, 108, 150)
          strip(
            [tail, (tail + head) * 0.5, head], [.zero, vertical * 0.047, .zero],
            C(1, 0.17, 0.035, flash), 1)
        }
        func glint(_ p: V, _ size: Float, _ power: Float) {
          guard power > 0 else { return }
          for (dir, extent) in [(right, Float(0.53)), (vertical, 0.18)] {
            let width = cross(dir, view) * 0.044 * size
            let span = dir * (extent * size * power)
            strip(
              [p - span, p, p + span], [.zero, width, .zero], C(1, 0.24, 0.02, power * 1.25), 1)
          }
          let edge = right * (0.19 * size)
          let haze = vertical * (0.16 * size)
          strip([p - edge, p, p + edge], [.zero, haze, .zero], C(1, 0.075, 0.01, power * 0.55), 1)
        }
        glint(iris, 1, shine)
        glint(head, 0.56, flash)
      } else {
        let mouth = root + up * 0.54 + axis * (beat.side < 0 ? 0.72 : 0.39)
        // Let each Growl ring leave at the caller's jaw height. The stage
        // handles reach. Rejoin the old lane before the first grass lifts.
        let release: Float = 0.36  // 1.12 tiles along the 3.1-tile path
        var jawLift: Float = 0
        if beat.move == .growl && beat.scriptMove == 45 && beat.crest(0) > 0 && beat.crest(2) < release {
          let slot = beat.side > 0 ? event.allySlot : event.foeSlot
          let id = beat.side > 0 ? event.ally.species : event.foe.species
          let body = BattleStage.resting(casterSlot ?? slot, id, event.duel.costumes[slot])
          let jaw = world(actor, body.howlOrigin(bones[slot]))
          jawLift = min(0.65, max(-0.32, jaw.y - mouth.y))
        }
        turf.direction = C(axis, beat.force)
        var fronts = [C]()
        for i in 0..<3 {
          let u = beat.crest(i)
          let center = mouth + axis * (3.1 * u) + up * (jawLift * (1 - smooth(u, 0, release)))
          let strength = sin(.pi * u) * (1 - Float(i) * 0.13)
          let radius: Float = 0.14 + 1.04 * u
          fronts.append(C(center, strength))
          if u <= 0 || u >= 1 { continue }
          for section in 0..<3 {
            var points = [V]()
            var widths = [V]()
            for j in 0...32 {
              let f = Float(j) / 32
              let angle = (f + Float(section)) * 2.0944 + u * 0.67 + Float(i) * 0.52
              let out = up * cos(angle) + lateral * sin(angle)
              let flutter = sin(angle * 5 - t * 0.105) * 0.032
              points.append(center + out * (radius + flutter) - axis * (flutter * 2))
              widths.append((out - axis * 1.17) * (0.15 * sin(.pi * f)))
            }
            strip(points, widths, C(0.21, 0.68, 1, strength * 1.25), 1)
          }
          for j in 0..<15 {
            let f = Float(j)
            let angle = f * 2.39996 + Float(i)
            let out = up * cos(angle) + lateral * sin(angle)
            let tip = center + out * radius * (0.75 + 0.25 * sin(f * 4))
            let w = out * 0.027
            strip(
              [tip - axis * (0.18 + 0.22 * abs(cos(f))), tip], [w, w], C(0.52, 0.86, 1, strength), 2
            )
          }
        }
        turf.fronts = (fronts[0], fronts[1], fronts[2])
        // Loose blades peel off the floor behind the first compression.
        for i in 0..<32 {
          let seed = Float(i)
          let distance = 1.13 + 1.49 * abs(sin(seed * 13))
          let time = (t - 59 - distance * (88 / 3.1)) / 64
          guard time > 0 && time < 1 else { continue }
          let lane = cos(seed * 3.82)
          let lift = 4 * time * (1 - time)
          let trail = axis * (distance + time * 0.74) + lateral * lane * (0.49 + time * 0.43)
          let pos = V(mouth.x, 0.09, mouth.z) + trail + up * lift * (0.36 + 0.24 * sin(seed))
          let angle = seed + time * 11
          let blade = (right * cos(angle) + vertical * sin(angle)) * 0.083 * lift
          let w = cross(view, blade) * 0.33
          quad(
            pos - blade, pos + w, pos + blade, pos - w, C(0.12, 0.33, 0.025, 1),
            C(0.84, 0.98, 0.19, 1))
        }
      }
      return
    }
    if h < 0 { contact = nil }
    let start = V(10, 0.03, 15) - axis * 1.44
    let launch = t - (beat.side > 0 ? 107 : 91) + (beat.contact ?? 0)
    if launch > 0 && launch < 44 {
      for i in 0..<21 {
        let f = Float(i)
        let age = launch / 60
        let side = sin(f * 42.73)
        let pos =
          start - axis * (age * (0.4 + abs(side))) + lateral * side * (age + 0.08) + up
          * (age * (1.6 + cos(f * 3.1)) - 4 * age * age)
        let width = (1 - smooth(launch, 12, 44)) * 0.033
        let edge = (right * cos(age * 13 + f) + vertical * sin(age * 13 + f)) * width
        let tip = cross(view, edge) * 1.9
        quad(
          pos - edge, pos + tip, pos + edge, pos - tip, C(0.12, 0.27, 0.025, 1),
          C(0.85, 0.96, 0.14, 1))
      }
    }
    guard h >= 0 else { return }
    if contact == nil {
      if beat.move == .pound, let wrist = poundPalm() {
        // The palm lands on the upper muzzle, ahead of the body origin.
        let muzzle = target - axis * 0.71 + up * 0.14
        contact = (wrist + muzzle) * 0.5 + up * 0.075 - axis * 0.05
      } else if beat.move == .pound {
        contact = poundMark
      } else {
        contact = target - axis * (beat.side > 0 ? 0.53 : 0.30)
      }
    }
    guard let center = contact else { return }
    if beat.knockout && h > 38 {
      for i in 0..<42 {
        let f = Float(i)
        let a = smooth(h, 39 + f * 0.4, 69 + f * 0.42)
        let p =
          target + (right * sin(f * 19) + view * cos(f * 19)) * (0.18 + a * 0.38) + up
          * (a * 0.78 + 0.31 * sin(f * 11))
        let size = 0.034 * sin(a * .pi)
        quad(
          p - right * size, p + vertical * size * 2, p + right * size, p - vertical * size * 2,
          light, C(0.32, 0.83, 1, 1))
      }
    }
    guard h < 39 else { return }
    let pound = beat.move == .pound
    let power: Float = pound ? 1.24 : 0.86
    if pound {
      let u = smooth(h, 0, 23)
      let dir = normalize(axis - up * 0.29)
      let front = center + dir * (1.57 * u)
      let strength = sin(.pi * u)
      turf.direction = C(dir, strength)
      turf.fronts.0 = C(front, strength)
      spiral(
        front, axis: dir, progress: u, radius: 0.25 + u * 1.13, pitch: 0.49,
        tint: C(1, 0.49, 0.09, 1.36), count: 3)
      // Fast glancing streaks travel past the shoulders in the direction
      // of the palm, followed by a second ripple through the ground.
      for i in 0..<15 {
        let seed = Float(i)
        let angle = seed * 2.4
        let radial = lateral * cos(angle) + up * sin(angle)
        let a = smooth(h, seed * 0.24, 16 + seed * 0.54)
        let tip = center + radial * (0.27 + 0.68 * a) + dir * (a * (1.42 + 0.6 * sin(seed)))
        let w = radial * 0.054 * sin(.pi * a)
        strip([tip - dir * 0.64, tip], [w, w], C(1, 0.65, 0.14, 1 - a), 2)
      }
      let floor = smooth(h, 4, 30)
      spiral(
        V(front.x, 0.18, front.z), axis: up, progress: floor,
        radius: 0.23 + 1.26 * floor, pitch: 0.11, tint: C(1, 0.83, 0.32, 0.54), count: 2)
    }
    let tint = pound ? C(1, 0.38, 0.045, 1) : C(1, 0.61, 0.16, 1)
    let direction = normalize(axis - up * (beat.move == .pound ? 0.64 : 0.08))
    impact = Impact(
      source: C(center, h + 1), impulse: C(direction, power), tint: tint)
    burst(center, direction, view, h, power)
  }
  // A contact point and impulse are shared by the lit surfaces, foliage,
  // airborne fragments and pressure front. Units are tiles and display ticks.
  typealias Impact = MeadowFrame.Impact
  private(set) var impact = Impact()

  mutating func illuminate(_ light: Impact) { impact = light }
  mutating func bend(_ direction: V, _ first: C, _ second: C = .zero, _ third: C = .zero) {
    turf.direction = C(direction, max(first.w, second.w, third.w))
    turf.fronts = (first, second, third)
  }

  // UV coordinates across and along a strip. Metal feathers both edges and
  // lights the thin leading edge independently from the translucent wake.
  mutating func strip(_ points: [V], _ widths: [V], _ color: C, _ kind: Float) {
    guard points.count > 1 else { return }
    func vertex(_ i: Int, _ side: Float) -> Vertex {
      let u = Float(i) / Float(points.count - 1)
      return Vertex(
        position: points[i] + widths[i] * side, color: color, brush: C(u, side, kind, 0))
    }
    var lo = vertex(0, -1)
    var hi = vertex(0, 1)
    for i in 1..<points.count {
      let a = vertex(i, -1)
      let b = vertex(i, 1)
      vertices.append(contentsOf: [lo, hi, b, b, a, lo])
      lo = a
      hi = b
    }
  }

  private mutating func sweep(_ view: V, age: Float) {
    guard path.count >= 3 else { return }
    // Hermite interpolation keeps the tight turn over the head continuous.
    var curve = [V]()
    var widths = [V]()
    for i in 1..<path.count {
      let a = path[i - 1].point
      let b = path[i].point
      let m = (b - path[max(0, i - 2)].point) * 0.5
      let n = (path[min(path.count - 1, i + 1)].point - a) * 0.5
      for j in 0..<6 {
        let u = Float(j) / 6
        let v = 1 - u
        let p = a + (b - a) * (u * u * (3 - 2 * u))
        curve.append(p + m * (v * v * u) - n * (u * u * v))
      }
    }
    curve.append(path.last!.point)
    var normal = V(0, 1, 0)
    for i in curve.indices {
      let tangent = curve[min(i + 1, curve.count - 1)] - curve[max(0, i - 1)]
      let side = cross(tangent, view)
      if length_squared(side) > 0.000001 {
        let next = normalize(side)
        normal = dot(next, normal) < 0 ? -next : next
      }
      let u = Float(i) / Float(curve.count - 1)
      widths.append(normal * (0.145 * sin(u * .pi)))
    }
    strip(curve, widths, C(0.25, 1, 0.51, 1.02 * (1 - smooth(age, -1, 8))), 1)
  }

  mutating func burst(_ center: V, _ axis: V, _ view: V, _ age: Float, _ power: Float) {
    let up = V(0, 1, 0)
    let side = normalize(cross(axis, up))
    let top = cross(side, axis)
    // Two irregular, incomplete bows travel along the strike axis. Their
    // near and far sides pass in front of and behind the fighters.
    if age < 15 {
      let u = age / 15
      for i in 0..<3 {
        let phase = Float(i) * 2.094 + 0.23
        var curve = [V]()
        var widths = [V]()
        for j in 0...24 {
          let f = Float(j) / 24
          let angle = phase + f * (1.64 - 0.62 * u) + 0.32 * u
          let normal = top * cos(angle) + side * sin(angle)
          let radius = (0.265 + 0.62 * u * (2 - u) + 0.045 * sin(3 * angle)) * power
          let bend = 0.16 * cos(f * .pi) + 0.36 * u - 0.11
          curve.append(center + normal * radius + axis * bend)
          widths.append((normal + axis * 0.54) * (sin(f * .pi) * 0.088 * (1 - u)))
        }
        strip(curve, widths, C(1, 0.78, 0.35, 1.14 * (1 - u) * (1 - u)), 1)
      }
    }
    // A spread of ejected sparks. Use the previous point on each ballistic
    // path for the tail, so its length and angle change as the spark slows.
    for i in 0..<29 {
      let f = Float(i)
      let angle = f * 2.39996
      let life = Float(11 + i * 13 % 22)
      let time = age + 2 - Float(i % 5) * 0.81
      guard time >= 0, time < life else { continue }
      let speed = (0.061 + 0.094 * abs(sin(7.72 * f))) * power
      let velocity =
        (top * cos(angle) + side * sin(angle) + axis * (0.12 + 1.09 * cos(f * 3.43))) * speed
      func position(_ t: Float) -> V {
        center + velocity * (0.75 + 12 * (1 - exp(-t / 12))) - up * (0.00144 * t * t)
      }
      let head = position(time)
      guard head.y > 0.015 else { continue }
      let tail = position(max(-0.65, time - 2.6))
      let normal = cross(head - tail, view)
      guard length_squared(normal) > 0.000001 else { continue }
      let u = time / life
      let w = normalize(normal) * ((0.017 + 0.021 * abs(cos(11 * f))) * (1 - u * 0.75))
      let color = C(1, 0.27 + 0.39 * abs(cos(f)), 0.085, 1 - smooth(u, 0.42, 1))
      strip([tail, head + (head - tail) * 0.13], [w, w], color, 2)
    }
    // A second, slower population of tumbling pieces of turf. Two facets
    // with different normals let each leaf turn from sunlight into shade.
    let ground = V(center.x, 0.04, center.z)
    for i in 0..<17 {
      let f = Float(i)
      let angle = f * 2.39996
      let t = age - 3 - Float(i % 4)
      if t <= 0 { continue }
      let outward = V(cos(angle), 0, sin(angle))
      let y = t * (0.028 + 0.039 * abs(sin(f * 5.19)) - 0.00225 * t)
      if y < 0 { continue }
      let p = ground + outward * (0.26 + 0.03 * t) + up * y
      let spin = t * 0.24 + f
      let long = (outward * cos(spin) + up * sin(spin)) * 0.054
      let wide = cross(outward, up) * 0.017
      let fold = normalize(cross(long, wide)) * 0.012
      let a = C(0.15, 0.29, 0.025, 1)
      let b = C(0.75, 0.91, 0.13, 1)
      quad(p - long, p + wide, p + long, p + fold, a, b)
      quad(p - long, p + fold, p + long, p - wide, b, a)
    }
  }
}

extension BattleInk {
  // A curved spine and rotating cross-section carry the seeds, ribbons, and
  // leaves together. Both ends are live actor sockets in world space.
  private struct Current {
    let from: V
    let to: V
    let side: V
    let angle: Float
    let arc: Float

    func point(_ t: Float, twist: Float = 0, spread: Float = 0) -> V {
      let arch = 4 * t * (1 - t)
      let u = angle + twist + 5.48 * t
      let radius = (0.29 + spread) * (1 - t) * (0.84 + t)
      let lift = arc * arch + radius * cos(u)
      return from + (to - from) * t + side * (radius * sin(u)) + V(0, lift, 0)
    }
  }

  private mutating func absorb(
    _ beat: BattleBeat, source: V, receiver: V, view: V, right: V, vertical: V
  ) {
    let clock = beat.timeline
    let t = beat.performanceAge
    let h = beat.impact
    let up = V(0, 1, 0)
    let wind = V(-0.8, 0, 0.6) * beat.side
    let side = cross(up, wind)
    let green = C(0.065, 0.88, 0.31, 1)
    let lime = C(0.71, 1, 0.16, 1)
    let tint = C(0.11, 0.95, 0.29, 1)
    let channel = beat.siphon
    let heal = beat.restore
    let last = clock.phase(.hit, 0, 50)
    let uncoil = clock.envelope(.hit, 0, 6, 8, 28)
    turf.direction = C(wind, max(channel, heal, uncoil))
    turf.fronts.0 = C(source, 0.57 * channel)
    turf.fronts.2 = C(receiver, 0.68 * heal)
    impact.tint = tint
    if h >= 0 && h < 36 {
      impact = Impact(source: C(source, h + 1), impulse: C(wind, 0.77), tint: tint)
    } else if h >= 50 && h < 88 {
      impact = Impact(source: C(receiver, h - 49), impulse: C(up, 0.69), tint: lime)
    }

    // First curl up from beneath the target's feet. As the current takes hold
    // the rings contract around the body and pitch towards the receiver.
    let focus = clock.envelope(.announce, 32, 73, 83, 154)
    if focus > 0 && h < 0 {
      let u = smooth(t, 32, 154)
      spiral(
        source - up * (0.16 * (1 - u)), axis: up, progress: u, radius: 0.91 - u * 0.63,
        pitch: 0.69, tint: green, count: 2)
    }
    if channel > 0 || uncoil > 0 {
      let time = t + max(0, h)
      for i in 0..<13 {
        let seed = Float(i)
        let phase = (time * 0.014 + seed * 0.618).truncatingRemainder(dividingBy: 1)
        let a = seed * 2.4 + phase * 5
        let radius = 0.83 - 0.60 * phase
        let orbit = wind * cos(a) + side * sin(a)
        let pos = source + orbit * radius + up * (phase * 0.82 - 0.44)
        let turn = phase * 6.8 + seed
        leaf(
          pos, along: orbit * cos(turn) + up * sin(turn), across: cross(up, orbit),
          size: 0.084 * sin(.pi * phase) * channel)
      }
    }

    // Three strands peel off at different heights. The last one waits for
    // confirmed damage and travels on the independent contact clock.
    for i in 0..<4 {
      let seed = Float(i)
      let elapsed = i == 3 ? last : clock.phase(.announce, 79 + 64 * seed, 92)
      guard elapsed > 0 && elapsed < 1.31 else { continue }
      let strength = i == 3 ? Float(1) : 1 - smooth(h, 0, 12)
      guard strength > 0 else { continue }
      let curve = Current(
        from: source, to: receiver, side: side, angle: 2.4 * seed,
        arc: i == 3 ? 0.26 : 0.36 + 0.25 * sin(seed * 3.7))
      let color = i == 1 || i == 3 ? lime : green
      let u = min(elapsed, 1)
      let power = strength * smooth(elapsed, 0, 0.10) * (1 - smooth(elapsed, 0.92, 1.31))
      let head = curve.point(u)
      turf.fronts.1 = C(head, power * 0.56)
      let a = max(0, elapsed - 0.31)
      for j in 0..<2 {
        var points: [V] = []
        var widths: [V] = []
        let twist: Float = j == 0 ? 0 : 0.67
        let radius: Float = j == 0 ? (i == 3 ? 0.111 : 0.078) : 0.031
        for k in 0...18 {
          let f = Float(k) / 18
          let s = a + (u - a) * f
          let spin = twist * (1 - f)
          let tangent = curve.point(s + 0.004, twist: spin) - curve.point(s - 0.004, twist: spin)
          let edge = cross(tangent, view)
          let normal = length_squared(edge) < 0.000001 ? up : normalize(edge)
          points.append(curve.point(s, twist: spin))
          widths.append(normal * (radius * sin(.pi * f * 0.74)))
        }
        strip(points, widths, color * C(1, 1, 1, power * (j == 0 ? 1 : 0.72)), 1)
      }
      let scale = power * (i == 3 ? 1.4 : 1)
      seedLight(head, right, vertical, scale, color)
      for j in 0..<6 {
        let f = Float(j)
        let lag = elapsed - f * 0.049
        guard lag > 0 && lag < 1 else { continue }
        let p = curve.point(lag, twist: f * 1.23, spread: 0.06 * f)
        let spin = lag * 8.6 + seed * 2 + f
        let tangent = wind * cos(spin) + up * sin(spin)
        leaf(p, along: tangent, across: side, size: 0.076 * sin(.pi * lag) * strength)
      }
    }

    // A rising pair of filaments closes around the caster. Stagger the
    // highlights so the last motes linger as the camera returns to rest.
    let recovery = smooth(h, 38, 104)
    if recovery > 0 && recovery < 1 {
      spiral(
        receiver, axis: up, progress: recovery, radius: 0.61 - 0.25 * recovery,
        pitch: 0.81, tint: green, count: 2)
    }
    guard h >= 42 else { return }
    for i in 0..<16 {
      let seed = Float(i)
      let phase = clock.phase(.hit, 42 + seed * 1.84, 49 + 7 * cos(seed))
      guard phase > 0 && phase < 1 else { continue }
      let angle = seed * 2.4 + phase * 1.48
      let radial = side * cos(angle) + wind * sin(angle)
      let p = receiver + radial * (0.43 + 0.28 * phase) + up * (phase * 1.24 - 0.41)
      let size = sin(.pi * phase)
      if i % 3 == 0 {
        leaf(p, along: up, across: radial, size: size * 0.079)
      } else {
        seedLight(p, right, vertical, size * 0.44, i % 2 == 0 ? lime : green)
      }
    }
  }

  // A folded blade with a curved central rib. The two facets turn through
  // different shades of green as they twist through the air.
  private mutating func leaf(_ p: V, along: V, across: V, size: Float) {
    guard size > 0.001 else { return }
    let span = along * size
    let edge = across * (0.36 * size)
    let ridge = p + cross(along, across) * (0.22 * size)
    let gloss = max(0, dot(cross(along, across), V(0.33, 0.87, -0.36)))
    let dark = C(0.02, 0.32, 0.12, 1)
    let lit = C(0.46 + 0.29 * gloss, 0.91, 0.12, 1)
    quad(p - span, p - edge, p + span, ridge, dark, lit)
    quad(p - span, ridge, p + span, p + edge, lit, C(0.12, 0.56, 0.07, 1))
  }

  private mutating func seedLight(_ p: V, _ right: V, _ up: V, _ strength: Float, _ tint: C) {
    let r = right * (0.095 * strength)
    let v = up * (0.095 * strength)
    let light = tint * C(1, 1, 1, strength)
    strip([p - r * 2.4, p + r * 0.64], [v, v], light, 2)
    strip([p - v * 1.45, p, p + v * 1.45], [.zero, r * 0.28, .zero], light, 1)
  }
}
