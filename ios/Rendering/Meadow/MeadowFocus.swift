import simd

@frozen public struct MeadowFocus {
  public var back = matrix_identity_float4x4
  public var axis = SIMD4<Float>.zero, range = SIMD4<Float>.zero, lens = SIMD4<Float>.zero
  /// Subjects are in world x and z.
  public init() {}
  public init(_ frame: MeadowFrame, _ subjects: [SIMD2<Float>], band: SIMD3<Float>, softness: Float, height: Float, amount: Float, eased: inout SIMD2<Float>?) {
    guard amount > 0.01, !subjects.isEmpty else { return }
    let clip = frame.clip.transpose
    let ahead = normalize(SIMD2<Float>(clip[3].x, clip[3].z))
    let along = subjects.map { simd_dot($0, ahead) }
    let goal = SIMD2<Float>(along.min()!, along.max()!)
    // Follow a new subject gently. After a warp start afresh.
    var reach = eased ?? goal
    reach = simd_distance(reach, goal) > 12 ? goal : reach + (goal - reach) * 0.12
    // Never let anyone in play leave the sharp band while it moves.
    reach = SIMD2<Float>(min(reach.x, goal.x + 2), max(reach.y, goal.y - 2))
    eased = reach
    let near = subjects.map { simd_dot(clip[3], SIMD4<Float>($0.x, 0.5, $0.y, 1)) }.min()!
    back = frame.clip.inverse
    axis = SIMD4<Float>(ahead.x, ahead.y, reach.x, reach.y)
    range = SIMD4<Float>(band, near)
    // Preserve the same projected share on every screen.
    let tile = simd_length(SIMD3<Float>(clip[1].x, clip[1].y, clip[1].z)) / near * height * 0.5
    lens = SIMD4<Float>(softness * tile * amount, 1, amount, 0)
  }
}
