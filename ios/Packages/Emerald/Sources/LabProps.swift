import Foundation

enum LabProps {
  private static let furniture: Int32 = 1100  // Outside the 1001...1064 event slots.
  private static let gifts: ClosedRange<Int32> = 4...6
  // The actor shader adds 0.012 tiles. The floor is at -0.006 and the
  // bottom of each seat is 0.003 above the enamel in labProps.mjs.
  private static let floorLift: Float = -0.018
  private static let seatLift: Float = floorLift + 0.86 + 0.003

  private enum Layout: String {
    case cartons = "lab-cartons"
    case table = "lab-table"

    // Region.c must admit the lab's second layout (0x08480dac) for 0x401.
    // Match the actual blocking tiles. State 6 keeps the table, even on a
    // later visit when none of the gift objects are spawned.
    static func current(in map: Region) -> Layout? {
      guard map.width == 13, map.height == 13, regionMap() == map.id else { return nil }
      var grid = [UInt16](repeating: 0, count: 13 * 13)
      regionCells(&grid, Int32(grid.count))
      let start = 4 * 13 + 8
      switch (grid[start], grid[start + 1], grid[start + 2]) {
      case (0x3202, 0x0631, 0x0642): return .cartons
      case (0x0693, 0x0694, 0x0695): return .table
      default: return nil
      }
    }
  }

  static func instances(
    in map: Region, objects: ArraySlice<FieldProp>, poses: inout [Int32: Pose], packs: [String: URL]
  ) -> [Int32: URL]? {
    guard map.id == 0x401 else { return nil }
    var result = [Int32: URL]()
    poses.removeValue(forKey: furniture)
    let layout = Layout.current(in: map)
    if let layout, let pack = packs[layout.rawValue] {
      result[furniture] = pack
      poses[furniture] = Pose(position: V2(9, 4), lift: floorLift, yaw: 0)
    }

    for id in gifts {
      let key = 1000 + id
      guard let live = poses.removeValue(forKey: key), live.graphic == 59,
        let layout, map.propIDs?.contains(id) == true
      else { continue }

      // All templates point at (6,8). The lab script adds objects despite
      // flags 0x32b, 0x32c, 0x346 and moves them without updating templates.
      // Declining leaves all three in place. Accepting removes one live
      // object before the script advances the story variable.
      let seat = V2(Float(id + 4), 4)
      if layout == .table, live.position == seat {
        guard result[furniture] != nil, let ball = packs["lab-ball"] else { continue }
        result[key] = ball
        poses[key] = Pose(position: seat, lift: seatLift, yaw: 0)
      } else if let prop = objects.first(where: { $0.id == id && $0.graphic == 59 }),
        (0..<13).contains(prop.x), (0..<13).contains(prop.z), let item = packs["item"]
      {
        // Ordinary spawns still require the matching clear hide flag from
        // regionProps. Never infer a visible pickup from a template alone.
        let position = V2(Float(prop.x), Float(prop.z))
        guard live.position == position else { continue }
        result[key] = item
        poses[key] = Pose(position: position, yaw: 0)
      }
    }
    return result
  }
}
