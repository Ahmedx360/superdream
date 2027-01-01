import simd

// One long body, held up out of the water by its lower coil. The tail swims
// the whole time, the neck carries the head level over it, and the whiskers
// trail behind both. The mesh was bound mid-roar, so a calm jaw is a closed one.
enum GyaradosRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0), up = V(0, 1, 0), forward = V(0, 0, 1)
  private static let tail = [0, 1, 2, 3, 5, 6, 8, 9, 10, 11]
  private static let neck = [12, 13, 14, 15, 16, 18]
  private static let fins = [4, 7, 17, 19]

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private struct Motion {
    var bend: Float = 0  // neck: back below zero, forward above
    var twist: Float = 0  // neck, to the left
    var roll: Float = 0
    var nod: Float = 0  // the head against the neck
    var jaw: Float = 0.24  // 0 shut, 1 as bound
    var shake: Float = 0
    var lash: Float = 1  // how hard the tail swims
    var curl: Float = 0  // tail lifted over the back
    var flare: Float = 0  // ears, crests and whiskers

    mutating func roar(_ w: Float) {
      jaw += (1.12 - jaw) * w
      shake += w
      flare += w
      lash += 0.5 * w
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    palette(joints, species, event, still: false)
  }
  /// `still`: as it will stand once it has arrived, for whoever measures it.
  static func palette(
    _ joints: [RescueJoint], _ species: Int32, _ event: Encounter, still: Bool
  ) -> [simd_float4x4] {
    guard species == 130, joints.count == 40, joints[18].name == "Neck",
      joints[36].name == "LowerBeak",
      joints[11].name == "Tail9"
    else { return [] }
    let foe = event.foe.species == species
    let t = Float(event.tick % 72000) + (foe ? 0 : 97)
    var m = Motion()

    // Breathing: a slow figure of eight, with a glance now and then.
    let look = sin(t * 0.0113) * smooth(abs(sin(t * 0.0113)), 0.55, 0.95)
    m.bend += 0.035 * sin(t * 0.052)
    m.twist += 0.075 * sin(t * 0.031) + 0.16 * look
    m.roll += 0.04 * sin(t * 0.031 + 1.2)
    m.nod += 0.03 * sin(t * 0.052 - 1.1)
    m.jaw += 0.07 * sin(t * 0.052 + 0.6)

    let arriving = foe && !still ? event.duel.breach.clock : nil
    if let a = arriving {
      let calm = smooth(a, 214, 300)
      m.bend *= calm
      m.twist *= calm
      m.roll *= calm
      m.nod *= calm
      m.lash = 0.25 + 0.75 * calm
      let open = Curve.at(a, [(160, 0), (180, 1), (206, 1), (226, 0), (240, 0)])
      m.jaw += (0.05 - m.jaw) * (1 - smooth(a, 150, 170)) + (1.12 - m.jaw) * open
      m.flare += open - 0.8 * (1 - smooth(a, 150, 178))
    }
    // It holds still in the hush. The light lifts it, and it opens out red.
    if !still, let s = (foe ? event.duel.rare.1 : event.duel.rare.0).since {
      // It opens out behind the light, as the light reaches its head.
      let end = RareArrival.sweep
      let hold = pulse(s, 0, 24, end + 60, end + 130)
      m.bend *= 1 - 0.8 * hold
      m.twist *= 1 - 0.8 * hold
      m.lash *= 1 - 0.6 * hold
      let show = pulse(s, end - 4, RareArrival.chime + 8, end + 60, end + 150)
      m.bend -= 0.24 * show
      m.nod -= 0.12 * show
      m.curl += 0.30 * show
      m.jaw += (0.95 - m.jaw) * show
      m.flare += show
    }
    if let beat = event.beat {
      if (beat.side < 0) == foe {
        let a = beat.performanceAge
        let h = beat.impact
        let wind = pulse(a, 14, 74, 96, 128)
        let go = pulse(a, 102, 150, 188, 226)
        m.bend += -0.34 * wind + 0.42 * go + 0.10 * pulse(h, 0, 3, 7, 18)
        m.nod += 0.22 * wind - 0.20 * go
        m.curl += 0.30 * wind
        m.lash += 0.7 * go
        m.roar(max(0.55 * wind, go) * (beat.status ? 0.5 : 1))
      } else if beat.contact != nil {
        let h = beat.impact
        let hurt = pulse(h, 0, 4, 12, 40)
        m.bend -= 0.36 * hurt
        m.nod -= 0.22 * hurt
        m.twist += 0.30 * pulse(h, 0, 5, 9, 30) - 0.12 * pulse(h, 14, 24, 28, 46)
        m.jaw += 0.5 * hurt
        m.lash += 0.9 * hurt
      }
    }

    var local = [Q](repeating: Q(ix: 0, iy: 0, iz: 0, r: 1), count: joints.count)
    func turn(_ x: Float, _ y: Float, _ z: Float) -> Q {
      Q(angle: y, axis: up) * Q(angle: x, axis: right) * Q(angle: z, axis: forward)
    }
    // The wave grows towards the fin and travels to it.
    for (i, j) in tail.enumerated() {
      let k = Float(i) / Float(tail.count - 1)
      let phase = t * 0.075 - 3.6 * k
      local[j] = turn(
        0.028 * sin(phase * 0.8 + 0.7) * (0.3 + k) + m.curl * 0.105 * (0.4 + 0.6 * k),
        (0.030 + 0.085 * k) * m.lash * sin(phase), 0.03 * k * cos(phase))
      // It hangs below while the body climbs, whips up through the surface a
      // joint at a time, and comes down flat.
      if let a = arriving {
        let late = a - 2.4 * Float(i)
        let share: Float = i < 4 ? 0.16 : 0.06
        local[j] =
          turn(
            share
              * Curve.at(
                late,
                [
                  (130, -1.50), (158, -1.42), (182, 0.95), (198, -0.22), (214, 0.20), (238, 0),
                  (250, 0),
                ]),
            0.12 * Curve.at(late, [(130, 0.9), (156, -0.9), (180, 0.7), (206, 0), (220, 0)]), 0)
          * local[j]
      }
    }
    for (i, j) in neck.enumerated() {
      let k = Float(i) / Float(neck.count - 1)
      let lag = t * 0.075 + 1.1 * k
      let share = (0.55 + 0.9 * sin(.pi * (0.15 + 0.7 * k))) / 7.2
      local[j] = turn(
        m.bend * share * 1.15, m.twist * share + 0.018 * sin(lag) * m.lash,
        m.roll * share)
      // Straight up through the water, thrown back, then whipped over into the
      // roar from the root of the neck to the head.
      if let a = arriving {
        let late = a - 2.0 * Float(i)
        local[j] =
          turn(
            share
              * Curve.at(
                late,
                [
                  (130, -0.62), (150, -0.66), (164, -0.80), (182, 0.62), (198, 0.40), (222, 0.04),
                  (240, 0),
                ]),
            share * Curve.at(late, [(130, 0.9), (150, -0.8), (170, 0.45), (190, 0), (210, 0)]),
            share * Curve.at(late, [(130, -0.5), (150, 0.5), (172, -0.2), (190, 0), (210, 0)]))
          * local[j]
      }
    }
    // The head keeps to the horizon and gives back most of what the neck does.
    local[20] = turn(
      m.nod - 0.62 * m.bend, -0.25 * m.twist,
      -0.5 * m.roll)
    if let a = arriving {
      local[20] =
        turn(
          Curve.at(
            a,
            [
              (130, -1.05), (152, -0.95), (170, -0.10), (188, -0.42), (206, -0.34), (228, 0),
              (240, 0),
            ]), 0, 0) * local[20]
    }
    local[36] = turn(-0.62 * (1 - m.jaw), 0, 0)
    local[37] = turn(-0.10 * m.shake + 0.05 * sin(t * 0.11), 0, 0)
    for (side, first, ear) in [(Float(1), 22, 21), (Float(-1), 29, 28)] {
      local[ear] = turn(0, side * (0.05 * sin(t * 0.07) + 0.26 * m.flare), side * 0.05 * m.flare)
      for i in 0..<6 {
        let k = Float(i) / 5
        let phase = t * 0.06 - 1.9 * k + (side > 0 ? 0 : 0.8)
        local[first + i] = turn(
          0.05 * sin(phase) - 0.055 * m.flare + 0.05 * m.bend,
          side * (0.045 * cos(phase * 0.9) + 0.05 * m.flare) - 0.05 * m.twist,
          side * 0.04 * sin(phase * 1.1 + 1))
      }
    }
    for j in fins { local[j] = turn(-0.10 * m.flare + 0.03 * sin(t * 0.075 - Float(j)), 0, 0) }

    var world = [M](repeating: matrix_identity_float4x4, count: joints.count)
    for (i, joint) in joints.enumerated() {
      var r = M(local[i])
      let p = joint.pivot
      // It turns as it climbs, about its own neck.
      if joint.parent < 0, let a = arriving {
        let axis = V(0, 0, 1.15)
        let turned = Q(
          angle: Curve.at(a, [(130, 2.3), (150, 1.35), (170, 0.32), (190, 0), (200, 0)]), axis: up)
        var spin = M(turned)
        spin.columns.3 = SIMD4(axis - turned.act(axis), 1)
        r.columns.3 = SIMD4(p - local[i].act(p), 1)
        world[i] = spin * r
        continue
      }
      r.columns.3 = SIMD4(p - local[i].act(p), 1)
      world[i] = joint.parent < 0 ? r : world[joint.parent] * r
    }
    return world
  }
}
