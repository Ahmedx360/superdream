import simd

// Move cues run on one of two clocks. The cartridge can take a variable number
// of frames to report damage, so never predict that edge from the animation.
struct MoveTimeline {
  enum Anchor { case announce, hit }
  let age: Float
  let hit: Float

  // Negative values mean that the cue has not started. A cue anchored to
  // damage stays dormant on a miss, even if the announcement runs long.
  func phase(_ anchor: Anchor, _ start: Float, _ span: Float) -> Float {
    let t = anchor == .hit ? hit : age
    return t < 0 ? -1 : (t - start) / span
  }

  func envelope(_ anchor: Anchor, _ rise: Float, _ peak: Float, _ fall: Float, _ end: Float)
    -> Float
  {
    let t = anchor == .hit ? hit : age
    return smooth(t, rise, peak) * (1 - smooth(t, fall, end))
  }
}

extension BattleBeat {
  var timeline: MoveTimeline { MoveTimeline(age: age, hit: impact) }

  // An announcement can freeze on the frame the HP update lands. Keep that
  // exact pose at the splice, then relax it using the independent hit clock.
  var siphon: Float {
    timeline.envelope(.announce, 34, 103, 362, 425) * (1 - smooth(impact, 2, 40))
  }
  var restore: Float { timeline.envelope(.hit, 34, 56, 65, 112) }

  #if !PILOT_ADAPTER
  func absorbPose(_ p: inout Pose, forward: V2, casting: Bool) {
    let recoil = timeline.envelope(.hit, 0, 7, 8, 32)
    if casting {
      let gather = timeline.envelope(.announce, 8, 49, 54, 89)
      let open = timeline.envelope(.hit, 22, 55, 59, 89)
      p.tilt += 0.17 * gather + 0.086 * siphon - 0.13 * open
      p.position += forward * (0.06 * siphon - 0.04 * recoil)
      p.action.x = 0.16 * gather
      p.action.y = 0.28 * open
      p.flash = 0.19 * restore
    } else {
      let shiver = sin(age * 0.12) * siphon
      p.tilt += 0.14 * siphon - 0.19 * recoil
      p.yaw += shiver * 0.044
      p.position += forward * (0.11 * siphon - 0.12 * recoil)
      p.action.x = 0.13 * siphon
      p.lift = 0.036 * siphon + 0.064 * recoil
      p.flash = 0.22 * recoil
      if knockout {
        // The last parcel of light lifts clear before the target vanishes.
        p.flash += smooth(impact, 29, 59)
        p.lift += 0.44 * smooth(impact, 35, 77)
        p.scale *= 1 - smooth(impact, 52, 79)
      }
    }
  }
  #endif
}
