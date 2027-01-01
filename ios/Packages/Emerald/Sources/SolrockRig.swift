import simd

// The eyes, meridian and relief on the back are one heavy stone. The eight
// rays can turn around it, dish forward and withdraw into their sockets.
// Work in the battle lane (+Z at the opponent), in dex units and 60 Hz ticks.
enum SolrockRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias Matrix = simd_float4x4
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func about(_ pivot: V, _ q: Q, _ offset: V = .zero) -> Matrix {
    var m = Matrix(q)
    m.columns.3 = SIMD4(pivot + offset - q.act(pivot), 1)
    return m
  }

  private struct Ray {
    var fold: Float = 0
    var reach: Float = 0
  }

  private struct Motion {
    let near: Float
    var center = V(0, 1.13, 0)
    var pitch: Float = 0.105
    var yaw: Float = 0
    var bank: Float = 0
    var wheel: Float = 0
    var dish: Float = 0
    var draw: Float = 0
    var rays = Array(repeating: Ray(), count: 8)
    var squint: Float = 0
    var glance: Float = 0
    var focus: Float = 0

    // A long sidelong inspection. The pupils lead the stone, then the
    // corona advances one notch and sticks. A kick starting at the zenith
    // works down both flanks before the lowest ray lifts the whole mass.
    mutating func watch(_ tick: Int, _ weight: Float) {
      let t = Float((tick + (near < 0 ? 109 : 0)) % 347)
      let look = pulse(t, 18, 24, 46, 61) - 0.64 * pulse(t, 75, 80, 91, 102)
      let turn = pulse(t, 24, 62, 78, 117)
      let check = pulse(t, 87, 109, 114, 149)
      let wind = pulse(t, 119, 153, 156, 178)
      let index = pulse(t, 155, 182, 213, 273)
      let latch = pulse(t, 174, 181, 182, 194) - 0.46 * pulse(t, 185, 194, 195, 207)
      let dip = pulse(t, 196, 236, 240, 263)
      let rise = pulse(t, 242, 276, 284, 332)
      let settle = pulse(t, 303, 323, 325, 346)
      let stare = pulse(t, 245, 262, 293, 318)
      let drift = Float((tick + (near < 0 ? 37 : 0)) % 178)
      center.y += 0.048 * (2 * pulse(drift, 0, 73, 77, 178) - 1)
      center.y += weight * (0.069 * turn - 0.113 * dip + 0.12 * rise - 0.035 * settle)
      center.x += weight * near * (0.119 * turn - 0.071 * check - 0.103 * index + 0.044 * rise)
      center.z += weight * (0.056 * check - 0.068 * index + 0.094 * stare)
      yaw += weight * near * ((near < 0 ? 1.42 : 0.56) * turn - 0.305 * check + 0.14 * rise)
      pitch += weight * (-0.26 * turn + 0.11 * check + 0.18 * dip - 0.137 * rise + 0.083 * stare)
      bank += weight * near * (0.18 * turn - 0.11 * check + 0.22 * wind - 0.24 * index + 0.116 * stare)
      wheel += weight * near * (-0.24 * turn - 0.42 * wind + 0.94 * index + 0.14 * latch)
      glance += weight * near * (0.147 * look - 0.092 * turn + 0.062 * check)
      focus += weight * (0.031 * stare - 0.039 * turn)
      squint += weight * (0.37 * turn - 0.37 * check + 0.53 * dip - 0.46 * stare)
      for i in rays.indices {
        let delay = Float(min(i, 8 - i)) * 7 + (i > 4 ? 4 : 0)
        let tuck = pulse(t - delay, 187, 205, 211, 225)
        let kick = pulse(t - delay, 211, 224, 229, 253)
        let brake = pulse(t - delay, 230, 250, 252, 277)
        let edge: Float = i.isMultiple(of: 2) ? 1 : -0.68
        rays[i].reach += weight * (0.026 * kick - 0.084 * tuck - 0.027 * wind)
        rays[i].fold += weight * (0.31 * kick - 0.19 * tuck - 0.095 * brake + 0.16 * edge * wind)
      }
    }

    mutating func arrive(_ t: Float, _ settle: Float) {
      let open = smooth(t, -24, 0)
      let catchUp = pulse(t, -8, 0, 1, settle)
      wheel += near * (-.pi * (1 - open) + 0.19 * catchUp)
      bank -= near * 0.43 * (1 - open)
      pitch -= 0.73 * (1 - open)
      dish += 0.42 * (1 - open) - 0.21 * catchUp
      draw += 0.11 * (1 - open) - 0.022 * catchUp
      center.y -= 0.106 * catchUp
      squint += 0.8 * (1 - open) - 0.3 * catchUp
    }

    // Scoop with the long lower ray. Stop short for a late HP write.
    // The foe gets five contact ticks before the spark, the ally gets none.
    mutating func tackle(_ b: BattleBeat, _ opponent: Int32, _ weight: Float, _ tick: Int) {
      let a = b.performanceAge
      let h = b.impact
      let drive = smooth(a, 94, near < 0 ? 171 : 190) * weight
      // A result during pickup or after the announcement starts fading
      // needs more time to cross the lane than one at the loaded pose.
      let duration: Float = (near < 0 ? 2 : 5) + 6 * (1 - drive)
      let commit = smooth(b.contact ?? 0, 0, duration)
      let hold = weight * (1 - commit)
      let drawBack = pulse(a, 12, 67, 83, 116) * hold
      let arc = pulse(a, 86, 124, 128, 171) * hold
      let forward = (drive + (1 - drive) * commit) * (1 - smooth(h, 7, 28))
      let snap = pulse(b.contact ?? 0, duration, duration + 3, duration + 4, duration + 10)
      let recoil = pulse(h, 6, 15, 16, 26)
      let catchUp = pulse(h, 21, 28, 29, 37)
      if !b.missed {
        // Solve the world position of the south tip at contact. In its
        // striking pose the ray is straight, on the central meridian.
        let point = V(9.5, -686.5, 81) / 768
        let tip = Q(angle: -0.93, axis: right).act(point)
        // The two rescue binds have a protruding muzzle and a narrow
        // upright chest respectively. Otherwise use BattleInk's sockets.
        let depth: Float = opponent == 288 ? 0.85 : opponent == 277 ? 0.35 : near < 0 ? 0.53 : 0.30
        let target = V(0, 0.52, 2.6 - depth) - tip
        let gap: Float = near < 0 ? 0.21 : 0.49
        center += (target - center) * forward
        center.z -= gap * drive * (1 - commit) + 0.22 * drawBack
        center.z += 0.092 * snap
        center.y += 0.26 * arc + 0.235 * recoil - 0.093 * catchUp - 0.076 * drawBack
        center.x += near * (0.176 * arc - 0.122 * recoil)
      }
      pitch += (-0.93 - pitch) * forward + 0.46 * drawBack + 0.34 * recoil - 0.15 * catchUp
      yaw += -yaw * forward + near * (0.55 * drawBack - 0.29 * arc + 0.38 * recoil)
      bank += near * (-0.32 * drawBack + 0.42 * arc - 0.28 * recoil + 0.106 * catchUp)
      wheel += near * (0.64 * drawBack - 1.26 * arc + 0.075 * snap + 0.54 * recoil)
      dish += 0.28 * drawBack - 0.36 * arc + 0.42 * snap - 0.24 * recoil
      draw += 0.071 * drawBack + 0.056 * snap - 0.024 * recoil
      rays[4].fold -= 0.47 * snap
      rays[4].reach -= 0.033 * snap
      // The script can hold this pose for seconds. Keep the striking tip
      // still while the upper fan primes in pairs on the display clock.
      let charge = smooth(a, 151, 181) * hold
      let clock = Float(tick % 99)
      for i in [0, 1, 2, 6, 7] {
        let delay = Float(min(i, 8 - i)) * 9
        let prime = pulse(clock - delay, 0, 28, 33, 49) * charge
        let flick = pulse(clock - delay, 39, 51, 52, 73) * charge
        rays[i].fold -= 0.26 * prime
        rays[i].reach += 0.024 * flick - 0.068 * prime
      }
      squint += 0.42 * drawBack + 0.27 * forward + 0.58 * snap
    }

    // Confusion draws a lens in front of the face. The diagonals close
    // over it first, the cardinals open on launch, then opposing pairs
    // tip alternately to conduct the captured target's pendulum.
    mutating func confusion(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let t = b.age
      let stay = weight * (1 - smooth(h, 0, 11))
      let gather = pulse(t, 6, 39, 45, 63) * stay
      let cast = pulse(t, 44, 64, 70, 104) * stay
      let lock = smooth(t, 76, 119) * stay
      let phase = (t + max(0, h) - 86) * 0.115
      let tug = sin(phase) * lock
      let release = pulse(h, 0, 5, 7, 16)
      let swing = pulse(h, 6, 15, 18, 30)
      let settle = pulse(h, 19, 26, 27, 36)
      center.y += 0.086 * gather - 0.105 * cast + 0.046 * cos(phase) * lock - 0.081 * swing
      center.z -= 0.091 * gather + 0.116 * release - 0.058 * swing
      center.x -= near * (0.064 * tug + 0.082 * release)
      pitch += -0.18 * gather + 0.11 * cast + 0.091 * lock - 0.28 * release + 0.153 * swing
      yaw += near * (0.24 * gather - 0.106 * tug + 0.174 * release)
      bank += near * (0.35 * gather - 0.21 * cast + 0.19 * tug - 0.31 * swing)
      wheel += near * (-0.86 * gather + 1.13 * cast + 0.55 * lock - 0.54 * tug)
      wheel += near * (0.72 * release - 0.42 * swing + 0.145 * settle)
      draw += 0.088 * gather - 0.03 * cast + 0.049 * release
      dish += 0.27 * gather - 0.36 * cast + 0.18 * lock + 0.35 * release - 0.25 * swing
      for i in rays.indices {
        let angle = Float(i) * (.pi / 2)
        let sector = cos(angle)
        rays[i].fold += 0.23 * lock * sin(phase - angle) - sector * (0.19 * gather + 0.16 * cast)
        rays[i].reach -= 0.042 * lock * (1 + cos(phase - angle))
      }
      squint += 0.55 * gather - 0.61 * cast - 0.24 * lock + 0.82 * release
      focus += 0.07 * (gather + lock)
      glance -= near * 0.09 * tug
    }

    // Rock Throw: raise the stone between the east and west blades, then
    // pitch the crown through it. Rock Tomb conducts four separate drops
    // on MoveStone's 39-tick spacing before driving home the keystone.
    mutating func stone(_ b: BattleBeat, _ lane: V, _ weight: Float) {
      let tomb = b.move == .rockTomb
      let t = b.performanceAge
      let h = b.impact
      let stay = weight * (1 - smooth(h, 0, 11))
      let dig = pulse(t, 9, 39, 42, 71) * stay
      let lift = (tomb ? pulse(t, 48, 96, 104, 144) : pulse(t, 37, 82, 86, 108)) * stay
      let cast = (tomb ? pulse(t, 99, 129, 136, 166) : pulse(t, 80, 99, 108, 143)) * stay
      let hold = b.force * stay
      let last = tomb ? pulse(t, 224, 263, 288, 339) * stay : 0
      let drive = pulse(h, 0, 5, 7, 15)
      let back = pulse(h, 7, 16, 18, 31)
      let rest = smooth(h, 6, 33)
      center -= lane * rest
      center.y += -0.128 * dig + 0.136 * lift - 0.114 * cast + 0.112 * last - 0.14 * drive
      center.z += -0.138 * lift + 0.096 * cast + 0.1 * drive - 0.064 * back
      pitch += 0.19 * dig - 0.34 * lift + 0.25 * cast - 0.24 * last + 0.37 * drive - 0.18 * back
      yaw += near * (0.38 * dig - 0.17 * lift + 0.21 * back)
      bank += near * (-0.28 * dig + 0.19 * lift - 0.26 * cast + 0.29 * last - 0.14 * drive)
      wheel += near * (0.42 * dig - 0.91 * lift + 0.87 * cast - 0.72 * last + 0.74 * drive - 0.2 * back)
      dish += 0.24 * dig - 0.24 * lift + 0.34 * cast + 0.096 * hold - 0.21 * drive
      draw += 0.062 * dig + 0.039 * hold - 0.057 * lift - 0.03 * drive
      squint += 0.49 * dig + 0.27 * hold - 0.31 * lift + 0.46 * drive
      for i in [2, 6] { rays[i].fold += 0.62 * lift - 0.51 * cast }
      rays[0].fold += 0.22 * cast - 0.38 * drive
      rays[4].reach -= 0.067 * (dig + drive)
      if tomb {
        for (k, i) in [7, 1, 5, 3].enumerated() {
          let delta = t + max(0, h) - 133 - 39 * Float(k)
          let beat = pulse(delta, -17, 0, 1, 13) * stay
          let flick = beat - 0.59 * pulse(delta, 1, 8, 10, 23) * stay
          let s: Float = i > 4 ? -1 : 1
          rays[i].fold += 0.42 * flick
          rays[i].reach += 0.063 * beat
          rays[(i + 4) % 8].reach -= 0.068 * beat
          bank -= 0.146 * s * flick
          wheel += 0.29 * s * beat
          glance += 0.09 * s * beat
          center.y -= 0.054 * flick
        }
      }
    }

    mutating func project(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let h = b.impact
      let guardUp = b.move == .harden || b.move == .defenseCurl || b.move == .block
      let hold = weight * (1 - smooth(h, 0, 9))
      let coil = pulse(t, 5, 36, 42, 69) * hold
      let pose = max(b.force, pulse(t, 39, 72, 92, 136)) * hold
      let release = pulse(h, 0, 5, 7, 18)
      let returnArc = pulse(h, 9, 17, 18, 32)
      let snap = pulse(t, 71, 87, 91, 119) * hold
      center.y += 0.11 * pose - 0.087 * coil - 0.104 * returnArc
      center.z += 0.062 * pose - 0.14 * coil - 0.12 * release
      pitch += -0.26 * coil + 0.17 * snap - 0.29 * release + 0.13 * returnArc
      bank += near * (0.18 * coil - 0.21 * pose + 0.23 * release)
      wheel += near * (-0.52 * coil + 0.69 * pose - 0.43 * release + 0.19 * returnArc)
      squint += 0.41 * coil + (guardUp ? 0.38 : -0.29) * pose + 0.55 * release
      if guardUp {
        // A shield closes in two banks. The long blades lock before
        // the four short ones seat in the gaps on the flash.
        let lock = pulse(t, 85, 112, 138, 200) * hold
        dish += 0.42 * pose
        draw += 0.084 * pose
        for i in stride(from: 1, to: 8, by: 2) {
          rays[i].fold -= 0.54 * (pose - lock)
          rays[i].reach += 0.082 * lock
        }
      } else if b.move == .fireBlast || b.move == .overheat {
        // Form a concave reflector. Fire Blast opens it all at once on
        // the five-tick flight. Overheat expels four opposed pairs.
        let heat = smooth(t, 28, 73) * hold
        let blast = b.move == .fireBlast
        dish += 0.43 * heat - (blast ? 0.72 : 0.31) * release + 0.19 * returnArc
        draw += 0.074 * coil - 0.047 * release
        focus += 0.075 * heat
        for (i, time) in [3, 9, 17, 25].enumerated() {
          let intake = pulse(t - 8 * Float(i), 18, 40, 46, 63) * hold
          let start = Float(time)
          let burst = blast ? release : pulse(h, start - 3, start, start + 1, start + 9)
          for j in [i, i + 4] {
            rays[j].reach += 0.037 * burst - 0.087 * intake
            rays[j].fold += 0.23 * intake - 0.31 * burst
          }
          if !blast {
            wheel += near * (i.isMultiple(of: 2) ? 0.23 : -0.23) * burst
            center.z -= 0.053 * burst
          }
        }
      } else {
        dish += 0.41 * pose - 0.74 * snap + 0.18 * returnArc
        draw += 0.078 * coil - 0.046 * snap
        focus += 0.066 * pose
        for i in rays.indices {
          let spark = pulse(t - Float(i) * 6, 39, 50, 51, 72) * hold
          rays[i].fold -= 0.32 * spark
          rays[i].reach += 0.054 * spark
        }
      }
    }

    mutating func rush(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let hold = weight * (1 - smooth(h, 0, 8))
      let tuck = pulse(b.performanceAge, 9, 58, 66, 103) * hold
      let lead = smooth(b.performanceAge, 72, 132) * hold
      let hit = pulse(h, 0, 6, 8, 15)
      let back = pulse(h, 9, 19, 21, 33)
      center.y -= 0.08 * tuck + 0.091 * hit
      pitch += 0.25 * tuck - 0.26 * lead + 0.23 * back
      yaw += near * (-0.41 * tuck + 0.35 * lead + 0.53 * hit - 0.27 * back)
      bank -= near * (0.39 * lead - 0.16 * back)
      wheel += near * (-0.75 * tuck + 1.03 * lead + 1.26 * hit - 0.33 * back)
      dish += 0.38 * tuck - 0.26 * lead + 0.33 * hit - 0.17 * back
      draw += 0.071 * tuck + 0.049 * hit
      squint += 0.38 * tuck + 0.72 * hit
    }

    mutating func defend(_ b: BattleBeat, _ stage: Pose, _ weight: Float) {
      if b.missed {
        // Slip edge-on as the stage carries the disk across the lane.
        let slip = pulse(b.age, 43, 79, 94, 133)
        let righting = pulse(b.age, 100, 121, 126, 144)
        yaw += near * (1.07 * slip - 0.27 * righting)
        bank -= near * 0.35 * slip
        wheel += near * (0.71 * slip - 0.32 * righting)
        draw += 0.076 * slip
        glance -= near * 0.15 * slip
        return
      }
      if b.targetsSelf { return }
      let h = b.impact
      let brace = smooth(b.performanceAge, 35, 108) * weight * (1 - smooth(h, 0, 9))
      let pressure = b.pressure * weight * (1 - smooth(h, 3, 12))
      let strain = sin((b.age + max(0, h)) * 0.51) * pressure
      center.z += 0.051 * brace - 0.068 * pressure
      center.y -= 0.068 * brace
      pitch += 0.128 * brace - 0.162 * pressure
      yaw -= near * 0.21 * brace
      bank += near * (0.17 * brace + 0.061 * strain)
      wheel -= near * (0.39 * brace + 0.34 * pressure)
      squint += 0.31 * brace + 0.48 * pressure
      dish += 0.21 * brace - 0.24 * pressure
      draw += 0.036 * brace + 0.026 * strain
      if b.move == .tackle {
        if near < 0 {
          // Catch the low incoming charge on the flat of the south ray.
          let guardUp = brace * (1 - smooth(h, 0, 3))
          wheel += 0.22 * near * guardUp
          pitch -= 0.16 * guardUp
          rays[4].fold += 0.16 * guardUp
          rays[4].reach -= 0.053 * guardUp
          center.y += 0.084 * guardUp
        } else {
          center.z -= 0.043 * brace + 0.242 * pulse(h, 0, 4, 6, 12)
        }
      }

      // Stage flashes include the delayed hits and individual projectiles.
      // The disk recoils first. The wave travels out through the sockets,
      // catches the far rim, then returns with a much smaller amplitude.
      let crush = b.move == .pound || b.move == .rockTomb || b.move == .rockSmash
      let shock = min(1, 3.7 * stage.flash) * pulse(h, 0, 2, 24, 33)
      let reel = min(1, stage.lift * 4) * pulse(h, 0, 6, 20, 33)
      let catchUp = pulse(h, 11, 19, 20, 29)
      let correct = pulse(h, 21, 27, 28, 37)
      center.y += (crush ? -0.13 : 0.043) * shock - 0.13 * catchUp + 0.07 * correct
      center.z -= 0.094 * shock - 0.078 * catchUp
      pitch += (crush ? 0.39 : -0.42) * shock + 0.25 * catchUp - 0.098 * correct
      bank += near * (0.32 * shock + 0.24 * reel - 0.32 * catchUp + 0.126 * correct)
      yaw += near * (0.24 * shock + 0.44 * reel - 0.29 * catchUp)
      wheel += near * (-0.61 * shock + 0.82 * reel + 0.36 * catchUp - 0.27 * correct)
      squint += 0.76 * shock + 0.34 * reel - 0.28 * correct
      let first = crush ? 0 : (near > 0 ? 2 : 6)
      let delay: Float = b.move == .fireBlast ? 5 : b.move == .rollout ? 7 : 0
      for i in rays.indices {
        let distance = abs(first - i)
        let t = h - delay - 1.5 * Float(min(distance, 8 - distance))
        let wave = pulse(t, 0, 6, 7, 14) - 0.53 * pulse(t, 8, 15, 16, 23)
        rays[i].fold += 0.33 * wave + 0.14 * shock
        rays[i].reach -= 0.082 * wave
      }
      if b.knockout { fall(h, stage) }
    }

    // Once the corona stalls, the back has two stable resting triangles.
    // Each is a pair of raised stones and the end of one diagonal ray.
    // Solve pitch, bank and center height from those planes in bind space:
    // body 576/1004 + crown 1716, or body 584/498 + crown 788.
    mutating func fall(_ h: Float, _ stage: Pose) {
      let stall = smooth(h, 9, 23)
      let t = max(0, min(1, (h - 11) / 16))
      let fall = t * t
      let bounce = pulse(h, 27, 30, 30, 34)
      let own = near < 0
      yaw += ((own ? -1.29 : 0.48) - yaw) * stall
      bank += ((own ? 0.738943 : -0.725660) - bank) * stall
      pitch += ((own ? -0.925928 : -0.967100) - pitch) * stall
      wheel *= 1 - stall
      dish *= 1 - stall
      draw *= 1 - stall
      for i in rays.indices {
        rays[i].reach *= 1 - stall
        rays[i].fold *= 1 - stall
      }
      squint += (1 - squint) * smooth(h, 3, 12)
      let floor: Float = own ? 0.43673 : 0.44107
      let landing = floor + 0.052 * bounce + stage.lift * smooth(h, 34, 48)
      center.y += (landing - center.y) * fall
      // The stage's standing recovery slides back to its mark. Arrest
      // that translation before the three supports touch the ground.
      center.x += (0.105 * near - center.x) * stall
      center.z += (-0.18 - center.z) * smooth(h, 14, 27)
    }

    // A single solar revolution. The center counterturns to keep looking
    // at the trainer. Each blade opens as it passes the top of the wheel.
    mutating func victory(_ t: Float, _ staged: Bool, _ proud: Float) {
      let wind = pulse(t, 0, 11, 12, 21)
      let spin = smooth(t, 9, 54)
      let lift = pulse(t, 12, 26, 27, 43)
      let brake = pulse(t, 33, 44, 45, 54)
      let salute = max(proud, pulse(t, 43, 56, 62, 80))
      center.y += (staged ? 0.061 : 0.29) * lift - 0.105 * wind - 0.11 * brake + 0.094 * salute
      pitch += 0.23 * wind - 0.42 * lift + 0.18 * brake - 0.19 * salute
      yaw += near * (0.34 * wind + 0.47 * lift + (staged ? 0.35 : -0.14) * salute)
      bank += near * (0.23 * wind - 0.48 * lift + 0.17 * brake)
      wheel += near * (2 * .pi * spin - 0.36 * wind + 0.18 * brake - 0.14 * salute)
      draw += 0.1 * wind + 0.034 * brake - 0.038 * salute
      dish += 0.38 * wind - 0.32 * lift + 0.28 * brake
      squint += 0.52 * wind - 0.64 * lift + 0.31 * brake - 0.46 * salute
      for i in rays.indices {
        let crest = cos(wheel - Float(i) * (.pi / 4))
        rays[i].reach += 0.066 * crest * lift
        rays[i].fold += 0.36 * crest * lift
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 349, joints.count == 23, joints[0].name == "Sun",
      joints[1].name == "SocketN", joints[8].name == "RaySE", joints[16].name == "RayNW",
      joints[17].name == "LUpper", joints[22].name == "RSight"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let cheer = event.inBattle && own ? event.finish?.cheer ?? 0 : 0
    var victory = cheer
    var stage = Pose(position: .zero, yaw: 0)
    beat?.apply(&stage, actor: side)
    let along = V2(0.8, -0.6) * side
    let lane = V(dot(stage.position, V2(along.y, -along.x)), stage.lift, dot(stage.position, along))
    var m = Motion(near: -side)
    var weight: Float = 1
    var busy: Float = 0
    if let b = beat {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end)
      let waiting = smooth(b.age, 0, 21) * weight
      let hit = pulse(b.impact, 0, 4, 20, 37)
      if b.side == side || !b.targetsSelf {
        busy = max(waiting * (1 - smooth(b.impact, 19, 37)), hit)
      }
      if b.knockout {
        if b.side != side {
          busy = max(busy, smooth(b.impact, 0, 9))
        } else if !own || event.finish == nil {
          victory = max(0, (b.impact - 31) * 1.38)
        }
      }
      let scoop = b.move == .tackle && b.side == side && !b.missed
      let stageWeight: Float = scoop ? 0 : b.missed ? 1 : max(weight, smooth(b.impact, 0, 8))
      m.center += lane * stageWeight
      m.yaw = stage.yaw * stageWeight
      let follow = stageWeight * (1 - smooth(b.impact, 24, 37))
      m.pitch += stage.tilt * 0.72 * follow
      m.bank += stage.action.z * 0.53 * follow
    } else if event.inBattle {
      let t = own ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
      let settle: Float = own ? 7 : 23
      if t >= (own ? -27 : -25) && t < settle {
        m.arrive(t, settle)
        busy = 1 - smooth(t, 0, settle)
      }
    }
    // MoveFinish only advances cheer for the partner. Let the opposing
    // winner keep its rays raised through the trainer's result page.
    let won = !own && event.inBattle && event.finish?.won == false
    let proud: Float = won ? beat.map { smooth($0.impact, 69, 87) } ?? 1 : 0
    if victory > 0 || proud > 0 {
      m.victory(victory, cheer > 0, proud)
      busy = max(busy, pulse(victory, 0, 11, 59, 80), 0.84 * proud)
    }
    m.yaw += (own ? 0.19 : 0.22) * (1 - busy)
    m.watch(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        m.defend(b, stage, weight)
      } else {
        switch b.move {
        case .tackle: m.tackle(b, own ? event.foe.species : event.ally.species, weight, event.tick)
        case .confusion: m.confusion(b, weight)
        case .rockTomb, .rockThrow: m.stone(b, lane, weight)
        default:
          if b.ranged { m.project(b, weight) } else { m.rush(b, weight) }
        }
      }
    }

    // Metal pitches about the floor after skinning. Cancel that frame,
    // leaving translation, materialization, victory yaw and recall to it.
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    let tilt = stage.tilt + 0.12 * (crouch - spring)
    let undo = Q(angle: -tilt, axis: right) * Q(angle: -stage.yaw, axis: up)
    let turn = Q(angle: m.yaw, axis: up) * Q(angle: m.pitch, axis: right) * Q(angle: m.bank, axis: forward)
    let pivot = joints[0].pivot
    let shell = about(pivot, undo * turn, undo.act(m.center - lane) - pivot)
    var result = [shell]
    result.reserveCapacity(joints.count)
    let wheel = Q(angle: m.wheel, axis: forward)
    for (i, ray) in m.rays.enumerated() {
      let base = joints[2 + 2 * i].pivot
      let axis = normalize(base - pivot)
      let hinge = cross(axis, forward)
      let fold = max(-0.56, min(0.56, m.dish + ray.fold))
      let reach = max(-0.116, min(0.061, ray.reach - m.draw))
      // The shell flattens towards the poles. Keep every open boundary
      // inside its inscribed sphere, even when an equatorial ray goes north.
      let socket = wheel * Q(angle: 0.21 * fold, axis: hinge)
      let inset = socket.act(axis * (min(0, reach) - 0.05))
      result.append(shell * about(pivot, socket, inset))
      let tip = about(base, Q(angle: 0.79 * fold, axis: hinge), axis * reach)
      result.append(shell * about(pivot, socket) * tip)
    }
    for s: Float in [1, -1] {
      let across = V(0.84, 0, -s * 0.5425864)
      let close = max(-0.59, min(0.92, m.squint + 0.71 * s * m.glance))
      let aim = max(-0.153, min(0.153, m.glance - s * m.focus))
      let gaze = Q(angle: aim * (1 - smooth(close, 0.38, 0.85)), axis: up)
      result.append(shell * about(pivot, Q(angle: 0.154 * close, axis: across)))
      result.append(shell * about(pivot, Q(angle: -0.154 * close, axis: across)))
      result.append(shell * about(pivot, gaze))
    }
    return result
  }
}
