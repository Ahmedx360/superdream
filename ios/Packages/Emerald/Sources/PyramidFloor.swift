#if EMERALD_PACKAGE || targetEnvironment(macCatalyst)
  import Foundation
  import Metal

  // BPEE installs 16 squares in one padded MapView. Header 361 is only the
  // 8x8 source square, even after taking the panel to another floor.
  final class PyramidFloor {
    static let map: Int32 = 0x1a1a
    static let side = 32

    private(set) var part: Horizon.Part?
    private var cells = [UInt16]()
    private(set) var radius: Float = 0
    private var outfits = [UInt8]()
    private lazy var device = MTLCreateSystemDefaultDevice()

    func leave() {
      part = nil
      cells = []
      outfits = []
      radius = 0
    }

    func sample() -> Region? {
      // The same reader feeds Follow.reset. A rejected live grid must
      // never leave the last floor's walls or the compiled square in use.
      guard regionMap() == Self.map else {
        leave()
        return nil
      }
      var tiles = [UInt16](repeating: 0x3ff, count: Self.side * Self.side)
      regionCells(&tiles, Int32(tiles.count))
      guard tiles[0] != 0x3ff, let port = gameReadFrame()?.pointee, let device else {
        leave()
        return nil
      }
      let save = port.word(0x0300_5d8c)
      let frontier = port.word(0x0300_5d90)
      guard frontier & 3 == 0, (0x0200_0000...0x0203_f000).contains(frontier) else {
        leave()
        return nil
      }

      // The Pyramid grows its own circle after victories, independently of
      // SaveBlock1's ordinary Flash level. The field light works in tiles.
      radius = Float(port.byte(frontier + 0xe68)) / 16
      // The template's static aliases do not describe the generated challengers.
      // Keep pickups separate. regionProps tracks their actual positions,
      // including the off-map sentinel written when a ball is collected.
      var graphics = [UInt8](repeating: 0, count: 17)
      for i: UInt32 in 0..<16 {
        let event = save + 0xc70 + i * 24
        let id = Int(port.byte(event))
        if (1...16).contains(id) { graphics[id] = UInt8(port.byte(event + 1)) }
      }
      if tiles == cells, graphics == outfits, let part { return part.map }
      do {
        let mesh = try PyramidMesh(tiles)
        let header = Header(mesh, graphics: graphics)
        let region = try JSONDecoder().decode(Region.self, from: JSONEncoder().encode(header))
        guard
          let buffer = mesh.data.withUnsafeBytes({
            device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)
          })
        else { throw TerrainError("Pyramid buffer unavailable") }
        cells = tiles
        outfits = graphics
        part = Horizon.Part(map: region, vertices: buffer, offset: .zero)
        return region
      } catch {
        leave()
        NSLog("Battle Pyramid unavailable: %@", String(describing: error))
        return nil
      }
    }

    private struct Header: Encodable {
      let id = PyramidFloor.map
      let name = "Battle Pyramid"
      let width = side, height = side, indoor = true
      let bytes: Int
      let chunks: [PyramidMesh.Chunk]
      let links = [Int](), buildings = [[Float]](), at = [0, 0]
      var actors = [String: Int32](), graphics = [String: Int32](), propIDs = [Int32]()

      init(_ mesh: PyramidMesh, graphics styles: [UInt8]) {
        bytes = mesh.data.count
        chunks = mesh.chunks
        for i in styles.indices where styles[i] != 0 {
          let key = String(i)
          graphics[key] = Int32(styles[i])
          // HumanCatalog tries the live outfit first. Match the assembly
          // brush's town backups when that costume isn't mounted.
          switch styles[i] {
          case 59: propIDs.append(Int32(i))
          case 6, 8, 10, 12, 14, 32, 47, 53, 131: actors[key] = 1
          case 17, 19, 23, 25, 33, 39, 44, 49...51, 55, 65, 110, 119, 121, 124, 126, 127:
            actors[key] = 2
          case 16, 18, 20, 22, 24, 26, 30, 34, 40, 52, 58, 84, 85, 123, 125, 128, 130, 139:
            actors[key] = 4
          case 43, 45, 57, 68, 105, 118, 120, 122: actors[key] = 7
          case 21, 27, 29, 46, 48, 64, 66, 67, 83, 116, 129, 133, 134: actors[key] = 8
          default: actors[key] = 3
          }
        }
      }
    }
  }
#endif
