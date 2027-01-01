import simd

extension Encounter {
  // The registration card has already moved the subject to center. Cut
  // directly to its live rig, including on restore and with reduced motion.
  // Keep the idle animation, but frame the resting body so the camera
  // doesn't bob with it or track the ball from the preceding scene.
  func capturePortrait(_ poses: [Int32: Pose], aspect: Float) -> BattleLens? {
    guard duel.active, duel.capture?.returning == true, let pose = poses[foeSlot] else {
      return nil
    }
    let costume = duel.costumes[foeSlot]
    let body = BattleStage.resting(foeSlot, foe.species, costume)
    let height = max(body.top.y, costume?.pack.standingHeight ?? 0)
    let root = pose.position + BattleStage.axis * stage.shift.y
    let center = SIMD3(root.x, pose.lift + 0.52 * height, root.y)
    // Leave the strip below the feet and clearance for a near wing.
    let depth = max(body.front, body.back)
    let size = max(0.78 * height, (body.half + 0.12) / aspect) + depth / BattleStage.lens
    return BattleLens(
      tick: tick, aspect: aspect, center: center,
      values: SIMD4(pose.yaw, 0.19, 0, size))
  }
}
