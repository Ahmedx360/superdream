import simd

// What a broken floor shows. Slabs, clods and chips take these colours, so a
// quake lifts planks out of a deck and flagstones out of a gym, not a meadow.
struct BattleGround {
  typealias V = SIMD3<Float>
  let shade, clay, top, vein, rim: V  // deep cut, fresh cut, surface, glow, worn edge
  let sod: Bool                       // roots and blades hang from the edge

  private init(_ top: V, cut: V, vein: V = V(1, 0.62, 0.20)) {
    self.top = top
    clay = cut
    shade = cut * 0.24
    rim = top * 0.78 + V(repeating: 0.05)
    self.vein = vein
    sod = false
  }
  private init() {
    shade = V(0.089, 0.028, 0.019)
    clay = V(0.49, 0.178, 0.063)
    top = V(0.32, 0.55, 0.088)
    vein = V(1, 0.39, 0.046)
    rim = V(0.14, 0.28, 0.029)
    sod = true
  }
  static let meadow = BattleGround()
  // Each floor as the light shows it, and the same material a shade deeper.
  private init(floor: V) {
    self.init(floor * 1.25, cut: floor * V(0.66, 0.56, 0.48))
  }
  private static let sand = BattleGround(floor: V(0.74, 0.59, 0.35))
  private static let rock = BattleGround(floor: V(0.26, 0.20, 0.17))

  /// Terrain is the cartridge's own kind of battle ground, for fights
  /// that stay on the map. The arenas have floors of their own.
  static func under(_ arena: Encounter.Arena?, terrain: Int32) -> BattleGround {
    switch arena {
    case .stoneArena: return BattleGround(floor: V(0.79, 0.54, 0.26))
    case .onsenArena: return BattleGround(floor: V(0.74, 0.51, 0.28))
    case .crownArena: return BattleGround(floor: V(0.88, 0.70, 0.47))
    case .turbineArena: return BattleGround(floor: V(0.80, 0.53, 0.23))
    case .orbitArena: return BattleGround(floor: V(0.54, 0.47, 0.33))
    case .dojoArena: return BattleGround(floor: V(0.66, 0.32, 0.12))
    case .balanceArena: return BattleGround(floor: V(0.45, 0.14, 0.038))
    case .canopyArena: return BattleGround(floor: V(0.78, 0.45, 0.23))
    case .quayArena: return BattleGround(floor: V(0.82, 0.52, 0.20))
    case .strandArena, .rocketArena: return sand
    case .cavernArena: return BattleGround(floor: V(0.83, 0.58, 0.43))
    case .iceArena:
      return BattleGround(V(0.68, 0.86, 0.92), cut: V(0.24, 0.46, 0.62), vein: V(0.75, 0.95, 1))
    case .leagueArena: return BattleGround(V(0.13, 0.16, 0.24), cut: V(0.055, 0.065, 0.10))
    case nil:
      switch terrain {
      case 2, 3, 4, 5: return sand
      case 6, 7: return rock
      case 8: return BattleGround(floor: V(0.66, 0.32, 0.12))
      default: return meadow
      }
    }
  }
}
