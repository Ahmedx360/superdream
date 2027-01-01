// Shared input to terrain builders. Centers are integer tile coordinates, south is +z.
struct Point: Hashable, Comparable, Encodable {
    let x, z: Int
    init(_ x: Int, _ z: Int) { self.x = x; self.z = z }
    static func + (a: Self, b: Self) -> Self { Self(a.x + b.x, a.z + b.z) }
    static func - (a: Self, b: Self) -> Self { Self(a.x - b.x, a.z - b.z) }
    static func < (a: Self, b: Self) -> Bool { (a.z, a.x) < (b.z, b.x) }
    static let steps = [Self(0, -1), Self(1, 0), Self(0, 1), Self(-1, 0)]
}

struct TerrainError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

struct TerrainSurface: Encodable {
    enum Kind: String, Encodable {
        case grass, tallGrass, canopy, forest, ledge, sign, path, structure, door, water, decoration
        case bridge, sand, fence, paving, rock, floor, wall, fixture, threshold, pillar
    }
    let kind: Kind
    let collision, elevation, layer: Int
    var wooded: Bool { kind == .forest && collision != 0 }
}

struct Link: Encodable, Equatable {
    let target: String
    enum Direction: Int { case south = 1, north, west, east }
    let direction: Direction
    let offset: Int
    var horizontal: Bool { direction == .west || direction == .east }

    init(target: String, direction: Direction, offset: Int) {
        self.target = target
        self.direction = direction
        self.offset = offset
    }
    init(target: String, north: Bool, offset: Int) {
        self.init(target: target, direction: north ? .north : .south, offset: offset)
    }
    var opposite: Direction {
        switch direction {
        case .south: return .north
        case .north: return .south
        case .east: return .west
        case .west: return .east
        }
    }
    private enum Key: String, CodingKey { case north, west, target, offset }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(target, forKey: .target)
        try c.encode(offset, forKey: .offset)
        if horizontal { try c.encode(direction == .west, forKey: .west) }
        else { try c.encode(direction == .north, forKey: .north) }
    }
}

struct Patch {
    let id: String
    let width, height: Int
    var links: [Link]
    var cells: [TerrainSurface]
    var reserved: [Point]
}

// A shared edge belongs to the northern or western patch. A corner cell
// may own two edges, each exactly once, regardless of traversal order.
struct Seam: Encodable, Equatable {
    let point: Point
    let owner, neighbor: String
    let east: Bool?
}

struct Field {
    struct Chunk {
        let map: String
        let columns, rows: Range<Int>
    }

    let origins: [String: Point]
    let cells: [Point: TerrainSurface]
    let reserved: [Point]
    let seams: [Seam]

    // The anchor fixes a stable world transform. Entry and chunk delivery may change.
    // A pilot window includes the entire pair. Links beyond this window stay unloaded.
    init(_ patches: [Patch], anchor: String, entry: String, chunkSize: Int,
         order: (inout [Chunk]) -> Void = { _ in }) throws {
        var maps = [String: Patch]()
        for patch in patches {
            guard maps[patch.id] == nil, patch.width > 0, patch.height > 0,
                  patch.width <= 1024, patch.height <= 1024,
                  patch.cells.count == patch.width * patch.height else {
                throw TerrainError("duplicate or incomplete patch \(patch.id)")
            }
            maps[patch.id] = patch
        }
        guard maps[entry] != nil, maps[anchor] != nil, chunkSize > 0 else {
            throw TerrainError("invalid window")
        }
        var locations = [entry: Point(0, 0)]
        var pending = [entry]
        var chunks = [Chunk]()
        while let id = pending.popLast() {
            let map = maps[id]!
            for link in map.links {
                guard let next = maps[link.target] else { continue }
                let span = link.horizontal ? map.height : map.width
                let otherSpan = link.horizontal ? next.height : next.width
                guard link.offset > -otherSpan, link.offset < span,
                      next.links.contains(Link(target: id, direction: link.opposite, offset: -link.offset))
                else { throw TerrainError("nonreciprocal or empty link \(id) -> \(link.target)") }
                let delta: Point
                switch link.direction {
                case .north: delta = Point(link.offset, -next.height)
                case .south: delta = Point(link.offset, map.height)
                case .west: delta = Point(-next.width, link.offset)
                case .east: delta = Point(map.width, link.offset)
                }
                let position = locations[id]! + delta
                if let known = locations[next.id] {
                    guard known == position else { throw TerrainError("inconsistent link \(id)") }
                } else {
                    locations[next.id] = position
                    pending.append(next.id)
                }
            }
            for z in stride(from: 0, to: map.height, by: chunkSize) {
                for x in stride(from: 0, to: map.width, by: chunkSize) {
                    chunks.append(Chunk(map: id, columns: x..<(x + min(chunkSize, map.width - x)),
                                        rows: z..<(z + min(chunkSize, map.height - z))))
                }
            }
        }
        guard locations.count == patches.count else { throw TerrainError("disconnected window") }
        let base = locations[anchor]!
        locations = locations.mapValues { $0 - base }
        origins = locations
        order(&chunks)

        var grid = [Point: TerrainSurface]()
        for chunk in chunks {
            let map = maps[chunk.map]!
            for z in chunk.rows {
                for x in chunk.columns {
                    let world = locations[map.id]! + Point(x, z)
                    guard grid[world] == nil else { throw TerrainError("duplicate cell \(world)") }
                    grid[world] = map.cells[z * map.width + x]
                }
            }
        }
        guard grid.count == patches.reduce(0, { $0 + $1.cells.count }) else {
            throw TerrainError("missing cells in window")
        }
        cells = grid
        reserved = patches.flatMap { patch in patch.reserved.map { locations[patch.id]! + $0 } }.sorted()
        var shared = [Seam]()
        var claimed = Set<Point>()
        for map in patches {
            let start = locations[map.id]!
            for link in map.links where link.direction == .south || link.direction == .east {
                guard let neighbor = maps[link.target] else { continue }
                let h = link.horizontal
                let end = min(h ? map.height : map.width, link.offset + (h ? neighbor.height : neighbor.width))
                for a in max(0, link.offset)..<end {
                    let p = start + (h ? Point(map.width - 1, a) : Point(a, map.height - 1))
                    // Doubled coordinates identify the edge midpoint, including corners.
                    let key = p + p + (h ? Point(1,0) : Point(0,1))
                    guard claimed.insert(key).inserted else { throw TerrainError("duplicate seam owner") }
                    shared.append(Seam(point: p, owner: map.id, neighbor: neighbor.id, east: h ? true : nil))
                }
            }
        }
        seams = shared.sorted { ($0.point, $0.neighbor) < ($1.point, $1.neighbor) }
    }
}

// A bounded moving footprint limits CPU, GPU and halo geometry independently
// of the connected region's extent. Origins never change as the camera moves.
struct Footprint {
    let center: Point
    init(_ focus: Point) {
        func snap(_ x: Int) -> Int { Int((Double(x) / 12).rounded()) * 12 }
        center = Point(snap(focus.x), snap(focus.z))
    }
    init(center: Point) { self.center = center }

    // Four tiles of lead give the next mesh time to finish while the
    // camera still has a full margin on all sides of the previous one.
    func approachingEdge(_ focus: Point) -> Bool {
        abs(focus.x - center.x) >= 7 || abs(focus.z - center.z) >= 7
    }
    func covers(_ focus: Point) -> Bool {
        abs(focus.x - center.x) <= 10 && abs(focus.z - center.z) <= 10
    }
    var columns: ClosedRange<Int> { (center.x - 18)...(center.x + 18) }
    var rows: ClosedRange<Int> { (center.z - 26)...(center.z + 18) }
}

extension Field {
    init(cropping source: Field, to view: Footprint) {
        origins = source.origins
        var crop = [Point: TerrainSurface]()
        for z in view.rows {
            for x in view.columns {
                let point = Point(x,z)
                if let surface = source.cells[point] { crop[point] = surface }
            }
        }
        cells = crop
        reserved = source.reserved.filter {
            view.columns.contains($0.x) && view.rows.contains($0.z)
        }
        seams = source.seams.filter { crop[$0.point] != nil }
    }
}

#if !EMERALD_PACKAGE && !targetEnvironment(macCatalyst)
typealias Surface = TerrainSurface
#endif

// Distance to the union of road tiles in world space. Only the feather band
// needs an exact value. Shared vertices sample the same four tile corners,
// even across negative chunk coordinates or a connection.
extension Field {
    func roadDistance(_ x: Float, _ z: Float) -> Float {
        let i = Int(x.rounded(.down)), j = Int(z.rounded(.down))
        let inside = cells[Point(Int((x + 0.5).rounded(.down)),
                                 Int((z + 0.5).rounded(.down)))]?.kind == .path
        var squared: Float = 0.25
        for v in j...j+1 {
            for u in i...i+1 where (cells[Point(u,v)]?.kind == .path) != inside {
                let dx = max(0, abs(x - Float(u)) - 0.5)
                let dz = max(0, abs(z - Float(v)) - 0.5)
                squared = min(squared, dx * dx + dz * dz)
            }
        }
        return (inside ? -1 : 1) * squared.squareRoot()
    }

    // Only for a closed rectangular window with a common 2x2 border. Border
    // words have no collision bits. They are scenery outside playable space.
    func surrounded(by border: [TerrainSurface], depth: Int) throws -> Field {
        guard border.count == 4, border.allSatisfy({ $0.kind == .forest || $0.kind == .canopy }),
              (1...12).contains(depth), let x0 = cells.keys.map(\.x).min(),
              let x1 = cells.keys.map(\.x).max(), let z0 = cells.keys.map(\.z).min(),
              let z1 = cells.keys.map(\.z).max(), cells.count == (x1-x0+1) * (z1-z0+1)
        else { throw TerrainError("unsupported perimeter") }
        var grid = cells
        for z in z0-depth...z1+depth {
            for x in x0-depth...x1+depth where grid[Point(x,z)] == nil {
                let b = border[((z-z0) & 1) * 2 + ((x-x0) & 1)]
                grid[Point(x,z)] = TerrainSurface(kind: .forest, collision: 1,
                    elevation: b.elevation == 0 ? 3 : b.elevation, layer: b.layer)
            }
        }
        return Field(source: self, scenery: grid)
    }

    private init(source: Field, scenery: [Point: TerrainSurface]) {
        origins = source.origins
        cells = scenery
        reserved = source.reserved
        seams = source.seams
    }
}
