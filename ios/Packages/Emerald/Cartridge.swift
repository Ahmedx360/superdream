// Private title adapter. The generic terrain module receives only Patch values.
import Foundation
import CryptoKit

func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

struct Reading: Encodable {
    struct Cell: Encodable {
        let key: String
        let behavior: Int
        let surface: TerrainSurface
    }
    struct Exit: Encodable {
        let point: Point
        let target: String
    }
    let id: String
    let layout, width, height: Int
    let layoutAddress, eventsAddress: UInt32
    let words: [UInt16]
    let cells, border: [Cell]
    let actors: [Point]
    let styles, localIDs: [Int]
    let exits: [Exit]
    let links: [Link]
    let cellDigest: String

    var patch: Patch {
        // In this window, unspecified elevation on solid scenery meets the
        // ordinary ground plane (3). Preserve the raw values in the reading.
        let surfaces = cells.map { cell in
            let raw = cell.surface
            return TerrainSurface(kind: raw.kind, collision: raw.collision,
                           elevation: raw.elevation == 0 ? 3 : raw.elevation, layer: raw.layer)
        }
        return Patch(id: id, width: width, height: height, links: links,
                     cells: surfaces, reserved: actors + exits.map(\.point))
    }
}

struct TerrainCartridge {
    // Enable the field presentation on the badge journey. Both headers
    // and links come from the player's cartridge.
    enum Site: Int, CaseIterable {
        case petalburg = 0, rustboro = 3, town = 9, oldale = 10
        case route = 16, westRoad = 17, northRoad = 18, coastRoad = 19
        case westHome = 0x100, westRoom = 0x101, eastHome = 0x102, eastRoom = 0x103, lab = 0x104
        case oldaleClinic = 0x202, petalburgGym = 0x801, petalburgClinic = 0x804
        case rustboroGym = 0xb03, rustboroClinic = 0xb05, woods = 0x180b, truck = 0x1928
    #if EMERALD_PACKAGE || targetEnvironment(macCatalyst)
        case northWest = 0x1a00, north = 0x1a01, southWest = 0x1a02, entrance = 0x1a03
        case northEast = 0x1a0c, southEast = 0x1a0d
        case glassWorkshop = 0x1e00, fossilHouse = 0x1400
        static let cottages: [Site] = [.glassWorkshop, .fossilHouse]
        static let safari: [Site] = [.entrance, .southWest, .north, .northWest, .northEast, .southEast]
        #else
        static let cottages: [Site] = []
        static let safari: [Site] = []
        #endif
        var group: Int { rawValue >> 8 }
        var number: Int { rawValue & 255 }
        var id: String { "\(group).\(number)" }
        var connected: [Site] {
            if Self.safari.contains(self) { return Self.safari }
            return group == 0 ? Self.allCases.filter { $0.group == 0 } : [self]
        }
    }
    static let revision = "a9dec84dfe7f62ab2220bafaef7479da0929d066ece16a6885f6226db19085af"
    private let bytes: Data

    init(_ data: Data) throws {
        guard data.count == 1 << 24, digest(data) == Self.revision else {
            throw TerrainError("unsupported BPEE revision")
        }
        bytes = data
    }

    private func read(_ address: Int, _ width: Int = 4) throws -> Int {
        guard address >= 0, address <= bytes.count - width else {
            throw TerrainError("read outside cartridge at \(address)")
        }
        var result = 0
        for i in 0..<width { result |= Int(bytes[address + i]) << (8 * i) }
        return result
    }

    private func pointer(_ address: Int) throws -> Int {
        let result = try read(address) - 0x08000000
        guard bytes.indices.contains(result) else { throw TerrainError("bad pointer at \(address)") }
        return result
    }

    func load(_ site: Site, edits: [Point: UInt16] = [:]) throws -> Reading {
        let id = site.id
        let header = try pointer(pointer(0x486578 + site.group * 4) + 4 * site.number)
        let layout = try read(header + 18, 2)
        let base = try pointer(header)
        guard (1...441).contains(layout), try pointer(0x481dd4 + 4 * (layout - 1)) == base else {
            throw TerrainError("\(id) layout mismatch")
        }
        let width = try read(base), height = try read(base + 4)
        guard (1...1024).contains(width), (1...1024).contains(height),
              (width + 15) * (height + 14) <= 10240 else { throw TerrainError("invalid dimensions") }
        guard edits.keys.allSatisfy({ (0..<width).contains($0.x) && (0..<height).contains($0.z) }) else {
            throw TerrainError("\(id) edit outside grid")
        }
        let sets = try [pointer(base + 16), pointer(base + 20)]
        let attributes = try sets.map { try pointer($0 + 16) }
        var trace = Data()
        var words = [UInt16]()
        func sample(_ address: Int, _ index: Int, border: Bool) throws -> Reading.Cell {
            let stride = border ? 2 : width
            let p = Point(index % stride, index / stride)
            let edit = border ? nil : edits[p]
            let word = try edit.map(Int.init) ?? read(address + index * 2, 2)
            if !border { words.append(UInt16(word)) }
            let code = word & 1023, side = code >> 9
            let collision = (word >> 10) & 3, elevation = word >> 12
            let attr = try read(attributes[side] + 2 * (code & 511), 2)
            let behavior = attr & 255, layer = attr >> 12
            let key = try TileKey(tileset: sets[side], code: code, safari: Site.safari.contains(site), cottage: Site.cottages.contains(site))
            guard let kind = key.resolve(behavior: behavior, collision: collision, layer: layer) else {
                let source = border ? "border" : edit == nil ? "grid" : "edit"
                throw TerrainError("BPEE \(id) layout \(layout) \(source) (\(p.x),\(p.z)) unknown \(key.label), behavior \(behavior), layer \(layer)")
            }
            for n in [layout, code] { trace.append(contentsOf: [UInt8(n & 255), UInt8(n >> 8)]) }
            trace.append(contentsOf: [UInt8(collision), UInt8(elevation)])
            return .init(key: key.label, behavior: behavior, surface: TerrainSurface(
                kind: kind, collision: collision, elevation: elevation, layer: layer))
        }
        let grid = try pointer(base + 12), edge = try pointer(base + 8)
        let cells = try (0..<(width * height)).map { try sample(grid, $0, border: false) }
        let border = try (0..<4).map { try sample(edge, $0, border: true) }

        func points(_ address: Int) throws -> Point {
            try Point(Int(Int16(truncatingIfNeeded: read(address, 2))),
                      Int(Int16(truncatingIfNeeded: read(address + 2, 2))))
        }
        let events = try pointer(header + 4)
        let actors = try (0..<read(events, 1)).map { try points(pointer(events + 4) + $0 * 24 + 4) }
        let styles = try actors.indices.map { try read(pointer(events + 4) + $0 * 24 + 1, 1) }
        let localIDs = try actors.indices.map { try read(pointer(events + 4) + $0 * 24, 1) }
        let exits = try (0..<read(events + 1, 1)).map { i in
            let row = try pointer(events + 8) + i * 8
            return try Reading.Exit(point: points(row), target: "\(read(row + 7, 1)).\(read(row + 6, 1))")
        }
        let links = try read(header + 12) == 0 ? nil : pointer(header + 12)
        let connections: [Link] = try links.map { links in
            try (0..<read(links)).map { i in
                let row = try pointer(links + 4) + i * 12
                guard let direction = try Link.Direction(rawValue: read(row)) else {
                    throw TerrainError("unsupported connection")
                }
                return try Link(target: "\(read(row + 8, 1)).\(read(row + 9, 1))", direction: direction,
                                offset: Int(Int32(truncatingIfNeeded: read(row + 4))))
            }
        } ?? []
        return Reading(id: id, layout: layout, width: width, height: height,
                       layoutAddress: UInt32(0x08000000 + base), eventsAddress: UInt32(0x08000000 + events),
                       words: words, cells: cells,
                       border: border, actors: actors, styles: styles, localIDs: localIDs, exits: exits, links: connections, cellDigest: digest(trace))
    }
}

// Resolve the complete connected region before cropping render geometry.
// Sparse live changes override only the loaded map and adjoining RAM strips.
// A warp or restore drops edits to anything no longer resident.
final class MapWindow {
    typealias Site = TerrainCartridge.Site
    private let cartridge: TerrainCartridge
    let maps: [Site: Reading]
    let anchor: String
    private(set) var field: Field
    private var overrides = [Site: [Point: UInt16]]()
    // Each live region has one tileset pair. Accept only complete words already
    // observed there, including the collision and elevation bits.
    private let allowedWords: Set<UInt16>?
    private var lastSite: Site?
    private var lastGrid = [UInt16]()

    init(_ cartridge: TerrainCartridge, sites: [Site] = [.route, .town]) throws {
        guard let first = sites.first, Set(sites).count == sites.count else {
            throw TerrainError("invalid region")
        }
        self.cartridge = cartridge
        maps = Dictionary(uniqueKeysWithValues: try sites.map { ($0, try cartridge.load($0)) })
        allowedWords = Site.safari.contains(first) || Site.cottages.contains(first) ? Set(maps.values.flatMap(\.words)) : nil
        let fixed = Site.safari.first.flatMap { sites.contains($0) ? $0 : nil }
        anchor = sites.contains(.route) ? Site.route.id : (fixed ?? first).id
        field = try Field(maps.values.map(\.patch), anchor: anchor, entry: first.id, chunkSize: 8)
    }

    // The incoming header can switch one tick before object positions are
    // rebased. Solve either axis from this sample alone, even after restore.
    func actorOrigin(_ site: Site, camera: Point, player: Point) -> Point? {
        guard let map = maps[site], let origin = field.origins[map.id],
              (-1...map.width).contains(camera.x), (-1...map.height).contains(camera.z) else { return nil }
        let world = origin + camera
        guard field.cells[world] != nil else { return nil }
        func valid(_ base: Point) -> Bool {
            let target = base + player
            return field.cells[target] != nil && abs(target.x-world.x) + abs(target.z-world.z) <= 1
        }
        if valid(origin) { return origin }
        for link in map.links {
            guard let previous = field.origins[link.target] else { continue }
            let boundary: Bool
            switch link.direction {
            case .north: boundary = camera.z == -1
            case .south: boundary = camera.z == map.height
            case .west: boundary = camera.x == -1
            case .east: boundary = camera.x == map.width
            }
            if boundary && valid(previous) { return previous }
        }
        return nil
    }

    func code(_ site: Site, point: Point) -> Int {
        if let word = overrides[site]?[point] { return Int(word & 1023) }
        let map = maps[site]!
        return Int(map.words[point.z * map.width + point.x] & 1023)
    }

    // The emulator stores a seven-cell apron on each side with an extra
    // column on the right. Ignore corner padding and unconnected directions.
    func apply(_ tiles: [UInt16], site: Site, border: Int) throws -> Bool {
        guard let map = maps[site], let origin = field.origins[map.id], (0...7).contains(border)
        else { throw TerrainError("invalid connected map grid") }
        let stride = map.width + 2 * border + 1
        let n = stride * (map.height + 2 * border)
        guard tiles.count >= n else { throw TerrainError("incomplete connected map grid") }
        let incoming = tiles.prefix(n)
        if lastSite == site && lastGrid.elementsEqual(incoming) { return false }

        var next = [Site: [Point: UInt16]]()
        for (key, source) in maps {
            if key != site && !map.links.contains(where: { $0.target == source.id }) { continue }
            let delta = field.origins[source.id]! - origin
            let columns = max(0, -border - delta.x)..<min(source.width, map.width + border + 1 - delta.x)
            let rows = max(0, -border - delta.z)..<min(source.height, map.height + border - delta.z)
            for z in rows {
                let start = (z + delta.z + border) * stride + delta.x + border
                let row = z * source.width
                for x in columns where tiles[start + x] != source.words[row + x] {
                    if let allowedWords, !allowedWords.contains(tiles[start + x]) {
                        throw TerrainError("unsupported live grid change")
                    }
                    next[key, default: [:]][Point(x,z)] = tiles[start + x]
                }
            }
        }
        let changed = next != overrides
        if changed {
            let patches = try maps.map { key, source in
                try next[key].map { try cartridge.load(key, edits: $0).patch } ?? source.patch
            }
            field = try Field(patches, anchor: anchor, entry: map.id, chunkSize: 8)
            overrides = next
        }
        lastGrid = Array(incoming)
        lastSite = site
        return changed
    }
}

#if !EMERALD_PACKAGE && !targetEnvironment(macCatalyst)
// Keep the standalone adapter API. The native title already defines Cartridge.
typealias Cartridge = TerrainCartridge
#endif
