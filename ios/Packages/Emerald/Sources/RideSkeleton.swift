import simd

// The same bind and contact point follow the player from Surf to Fly and
// back to the field. Verify every joint before using its transform.
enum RideSkeleton {
  case dragon, coil, gull, swallow, pelican, bird
  init?(_ id: Int, _ j: [RescueJoint]) {
    guard !j.isEmpty, j.count <= 64,
      j.enumerated().allSatisfy({
        $0.element.parent >= -1 && $0.element.parent < $0.offset && length($0.element.pivot) < 10
      })
    else { return nil }
    let n = j.map(\.name)
    switch (id, n[0], n.count) {
    case (406, "Spine0", 56) where n[36] == "Head" && n[55] == "RBarbel": self = .dragon
    case (406, "Root", 36) where n[7] == "Head" && n[18] == "Coil18":
      let chain = Array((0...7).reversed()) + Array(8...18)
      for k in 1..<chain.count {
        let a = j[chain[k - 1]].pivot
        let b = j[chain[min(18, k + 1)]].pivot
        guard length(cross(SIMD3<Float>(0, 1, 0), a - b)) > 0.01,
          length(a - j[chain[k]].pivot) > 0.01
        else { return nil }
      }
      self = .coil
    case (309, "Wingull", 27) where n[21] == "RShoulder": self = .gull
    case (305, "Keel", 45) where n[29] == "RHumerus": self = .swallow
    case (310, "Pelipper", 26) where n[16] == "R_Shoulder": self = .pelican
    case (305, "Root", 19), (309, "Root", 17), (310, "Root", 18):
      guard n.contains("LWing"), n.contains("RWing") else { return nil }
      self = .bird
    default: return nil
    }
  }
}
