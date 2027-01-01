// World geometry has no map IDs, cartridge offsets or authored placements.
struct ForestGrove: Encodable, Equatable {
    struct Edge: Encodable, Equatable {
        let cell, normal: Point
        func squaredDistance(_ x: Double, _ z: Double) -> Double {
            let dx = abs(x - Double(cell.x) - 0.5 * Double(normal.x))
            let dz = abs(z - Double(cell.z) - 0.5 * Double(normal.z))
            let u = max(0, dx - 0.5 * Double(abs(normal.z)))
            let v = max(0, dz - 0.5 * Double(abs(normal.x)))
            return u * u + v * v
        }
    }
    let cells: [Point]
    let edges: [Edge]

    // Positive inside. Includes holes and concave corners. Exact segment queries
    // keep the pilot independent of texture resolution and chunk boundaries.
    func signedDistance(_ x: Double, _ z: Double) -> Double {
        let tile = Point(Int((x + 0.5).rounded(.down)), Int((z + 0.5).rounded(.down)))
        let d2 = edges.reduce(Double.infinity) { min($0, $1.squaredDistance(x, z)) }
        return (cells.contains(tile) ? 1 : -1) * d2.squareRoot()
    }
}

struct Trunk: Encodable, Equatable {
    let x, z, radius, crownRadius, lean, hue: Double
}

struct Forest: Encodable, Equatable {
    static let spacing = 1.55
    static let actorRadius = 0.65
    static let margin = 0.12
    let groves: [ForestGrove]
    let trunks: [Trunk]

    init(_ field: Field) {
        let woods = field.cells.filter { $0.value.wooded }
        var remaining = Set(woods.keys)
        var shapes = [ForestGrove]()
        var index = [Point: Int]()
        for first in woods.keys.sorted() where remaining.remove(first) != nil {
            var frontier = [first]
            var cells = [Point]()
            var edges = [ForestGrove.Edge]()
            while let p = frontier.popLast() {
                index[p] = shapes.count
                cells.append(p)
                let cell = woods[p]!
                for step in Point.steps {
                    let q = p + step
                    guard let next = woods[q], next.layer == cell.layer,
                          next.elevation == cell.elevation else {
                        edges.append(.init(cell: p, normal: step))
                        continue
                    }
                    if remaining.remove(q) != nil { frontier.append(q) }
                }
            }
            shapes.append(ForestGrove(cells: cells.sorted(), edges: edges))
        }
        groves = shapes
        trunks = Self.sample(shapes, index: index, reserved: field.reserved)
    }

    // Stable per-lattice randomness. Changing component membership cannot
    // perturb a distant candidate's seed or attributes.
    private static func mix(_ raw: UInt64) -> UInt64 {
        var n = raw &+ 0x9e3779b97f4a7c15
        n = (n ^ n >> 30) &* 0xbf58476d1ce4e5b9
        n = (n ^ n >> 27) &* 0x94d049bb133111eb
        return n ^ n >> 31
    }

    private static func sample(_ shapes: [ForestGrove], index: [Point: Int], reserved: [Point]) -> [Trunk] {
        guard !index.isEmpty else { return [] }
        let pitch = 1.65
        func lattice(_ value: Int) -> Int { Int((Double(value) / pitch).rounded(.down)) }
        let xs = (lattice(index.keys.map(\.x).min()!) - 1)...(lattice(index.keys.map(\.x).max()!) + 1)
        let zs = (lattice(index.keys.map(\.z).min()!) - 1)...(lattice(index.keys.map(\.z).max()!) + 1)
        var candidates = [(priority: UInt64, trunk: Trunk)]()
        for j in zs {
            for i in xs {
                let seed = mix(UInt64(truncatingIfNeeded: i) ^ mix(UInt64(truncatingIfNeeded: j)) ^ 0xf07e57)
                func draw(_ channel: UInt64) -> Double {
                    Double(mix(seed &+ channel) >> 48) / 65536
                }
                let x = pitch * Double(i) + 1.24 * (draw(1) - 0.5)
                let z = pitch * Double(j) + 1.24 * (draw(2) - 0.5)
                let p = Point(Int((x + 0.5).rounded(.down)), Int((z + 0.5).rounded(.down)))
                guard let shape = index[p] else { continue }
                let depth = shapes[shape].signedDistance(x, z)
                let radius = 0.17 + 0.09 * draw(3)
                guard depth >= radius + margin, reserved.allSatisfy({ actor in
                    let dx = x - Double(actor.x), dz = z - Double(actor.z)
                    let clearance = radius + actorRadius
                    return dx * dx + dz * dz >= clearance * clearance
                }) else { continue }
                let crown = 0.7 + 0.4 * draw(4) + 0.25 * min(1.5, depth)
                candidates.append((seed, Trunk(x: x, z: z, radius: radius, crownRadius: crown,
                                               lean: 0.22 * (draw(5) - 0.5), hue: draw(6))))
            }
        }
        // Compare against every *candidate* of higher priority, including
        // suppressed ones. This limits the influence of a removal to one radius.
        return candidates.compactMap { current in
            let a = current.trunk
            for other in candidates {
                let b = other.trunk
                guard (other.priority, b.z, b.x) < (current.priority, a.z, a.x) else { continue }
                let dx = a.x - b.x, dz = a.z - b.z
                if dx * dx + dz * dz < spacing * spacing { return nil }
            }
            return a
        }
    }
}

#if !EMERALD_PACKAGE && !targetEnvironment(macCatalyst)
typealias Grove = ForestGrove
#endif
