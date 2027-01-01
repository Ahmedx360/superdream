import Metal
import simd

/// The few loose things out of doors: leaves and seeds a gust lets go, bits kicked up by running feet,
/// a pair of butterflies, a bird that leaves its tree, a hopper. Moved in the plane of the wind.
final class Life {
  private struct Dice {
    var s: UInt64
    mutating func f() -> Float {
      s = s &* 6364136223846793005 &+ 1442695040888963407
      var x = s
      x ^= x >> 33; x = x &* 0xff51_afd7_ed55_8ccd; x ^= x >> 33
      return Float(x >> 40) / 16777216
    }
    mutating func r(_ a: Float, _ b: Float) -> Float { a + (b - a) * f() }
  }
  private struct Bit { var p, v: V3, age, life, size, spin: Float, kind: Int }
  private let ring: [MTLBuffer]
  private var turn = 0, count = 0, bits = [Bit](), lot = Dice(s: 4242), last: Float = -1, before = V2.zero
  private var dance: (t: Float, from: V2, way: V2)?, nextDance: Float = 6
  private var bird: (t: Float, from: V3, way: V2)?, nextBird: Float = 0, hop: (t: Float, p: V3, d: V2)?, nextHop: Float = 0
  private var out = [Float]()

  init(_ device: MTLDevice) { ring = (0..<3).compactMap { _ in device.makeBuffer(length: 65536, options: .storageModeShared) } }

  private func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float { let t = min(1, max(0, (v - a) / (b - a))); return t * t * (3 - 2 * t) }
  private func tri(_ a: V3, _ b: V3, _ c: V3, _ tint: V3) { for p in [a, b, c] { out += [p.x, p.y, p.z, tint.x, tint.y, tint.z] } }

  func update(_ groves: [(grove: Grove, offset: SIMD2<Float>)], player: SIMD2<Float>, anchor: SIMD2<Float>, time: Float, quiet: Bool) {
    out.removeAll(keepingCapacity: true)
    defer {
      count = min(out.count / 6, 65536 / 24)
      if count > 0, !ring.isEmpty {
        turn = (turn + 1) % ring.count
        ring[turn].contents().copyMemory(from: out, byteCount: count * 24)
      }
    }
    let hero = player + anchor, dt = min(0.05, time - last)
    if last < 0 || time < last || time - last > 1 || simd_length(hero - before) > 3 {
      (bits, dance, bird, hop, last, before) = ([], nil, nil, nil, time, hero)
      (nextDance, nextBird, nextHop) = (time + 5, time, time)
      return
    }
    let step = hero - before, speed = dt > 0 ? simd_length(step) / dt : 0
    let go = simd_length(step) > 1e-4 ? simd_normalize(step) : V2(0, -1)
    (last, before) = (time, hero)
    if quiet || groves.isEmpty { bits = []; return }
    func land(_ q: V2) -> (y: Float, grass: Float) {
      for g in groves { let l = g.grove.land(q - anchor - g.offset); if l.y != 0 || l.grass > 0 { return l } }
      return (0, 0)
    }
    func gust(_ q: V2, _ late: Float = 0) -> V2 { Wind.at(q, time - late) }
    if dt > 0 {
      for g in groves {
        for c in g.grove.crowns {
          let q = V2(c.x, c.y) + g.offset + anchor
          guard abs(q.x - hero.x) < 8, q.y - hero.y < 5, hero.y - q.y < 13 else { continue }
          let blow = gust(q, 0.6).x, blossom = c.w > 0  // petals always fall a little, and many in a gust
          if blossom || blow > 0.5, bits.count < 130, lot.f() < dt * (blossom ? 1.4 + 11 * blow * blow : 2 * (blow - 0.4)) {
            let a = lot.r(0, 6.28)
            bits.append(Bit(p: V3(q.x + cos(a) * 1.7 * c.z, lot.r(2.3, 3.2) * c.z + land(q).y, q.y + sin(a) * 1.4 * c.z), v: .zero, age: 0, life: blossom ? lot.r(4, 6) : lot.r(3, 4.6), size: blossom ? lot.r(0.035, 0.055) : lot.r(0.05, 0.08), spin: lot.r(2, 4), kind: blossom ? 3 : 0))
          }
        }
      }
      for _ in 0..<2 {
        let q = V2(lot.r(hero.x - 7, hero.x + 7), lot.r(hero.y - 10, hero.y + 4))
        if bits.count < 100, lot.f() < dt * 3 * max(0, gust(q).x - 0.45) {
          let l = land(q)
          if l.grass > 0.36 { bits.append(Bit(p: V3(q.x, l.y + l.grass, q.y), v: V3(0, 0.5, 0), age: 0, life: lot.r(2.4, 4), size: lot.r(0.022, 0.032), spin: lot.r(1, 3), kind: 1)) }
        }
      }
      let here = land(hero)
      if speed > 1.5, here.grass > 0.16, lot.f() < dt * 8 {
        bits.append(Bit(p: V3(hero.x + lot.r(-0.2, 0.2), here.y + 0.3, hero.y + lot.r(-0.1, 0.2)), v: V3(lot.r(-0.7, 0.7) - go.x * 0.15, lot.r(1.2, 1.9), lot.r(-0.5, 0.5) - go.y * 0.15), age: 0, life: lot.r(0.6, 0.9), size: lot.r(0.03, 0.05), spin: lot.r(5, 9), kind: 2))
      }
      if speed > 1.5, here.grass > 0.4, time > nextHop {
        nextHop = time + lot.r(2, 5)
        let d = simd_normalize(go + V2(-go.y, go.x) * (lot.f() < 0.5 ? 0.9 : -0.9)), q = hero + go * 0.55
        hop = (time, V3(q.x, land(q).y + here.grass * 0.9, q.y), d)
      }
      for i in bits.indices {
        var b = bits[i]
        let a = gust(V2(b.p.x, b.p.z)), k: Float = b.kind == 2 ? 0.8 : 2.2
        let w = V3(Wind.way.x, 0, Wind.way.y) * a.x * 2.6 + V3(-Wind.way.y, 0, Wind.way.x) * a.y * 2
        b.v += (w - b.v) * V3(k, 0, k) * dt
        b.v.y += b.kind == 2 ? -4.5 * dt : ((b.kind == 0 || b.kind == 3 ? -0.55 : 0.02) + 0.7 * a.x - 0.35 - b.v.y) * 2 * dt
        b.p += b.v * dt
        b.age += dt
        let low = land(V2(b.p.x, b.p.z)).y + 0.1
        if b.p.y < low { b.life = min(b.life, b.age + 0.25); b.p.y = low }
        bits[i] = b
      }
      bits.removeAll { $0.age > $0.life }
    }
    let home = V3(anchor.x, 0, anchor.y), tints = [V3(0.42, 0.50, 0.12), V3(0.80, 0.78, 0.60), V3(0.30, 0.42, 0.10), V3(0.90, 0.46, 0.52)]
    for b in bits {
      let s = b.size * smooth(0, 0.15, b.age) * (1 - smooth(b.life - 0.35, b.life, b.age)), a = b.spin * b.age + b.size * 300
      let u = simd_normalize(V3(cos(a), 0.5 * sin(a * 0.7), sin(a))) * s, n = simd_normalize(V3(sin(a * 1.3) * 0.8, cos(a * 0.9), 0.4))
      let v = simd_normalize(simd_cross(n, u)) * s * 0.42, p = b.p - home
      if s > 0.001 { tri(p - u, p + v, p + u, tints[b.kind]); tri(p - u, p + u, p - v, tints[b.kind] * 0.8) }
    }
    // Two butterflies chase each other over the grass and are gone again.
    if dance == nil, time > nextDance {
      let q = hero + V2(lot.r(-4, 3), lot.r(-6, -1))
      if land(q).grass > 0.2 { dance = (time, q, V2(lot.r(-0.6, 0.6), lot.r(-0.5, 0.1))) } else { nextDance = time + 1 }
    }
    if let d = dance {
      if time - d.t > 8.4 { dance = nil; nextDance = time + lot.r(12, 26) }
      for k in 0..<2 {
        let f = Float(k) * 9.1
        func way(_ t: Float) -> V3 {
          let q = t * 0.62, x = d.from.x + d.way.x * t + 1.5 * (Wind.noise(q * 1.3 + d.t, f, 97) - 0.5) + 0.5 * (Wind.noise(q * 4, f, 98) - 0.5)
          let z = d.from.y + d.way.y * t + 1.5 * (Wind.noise(f, q * 1.4 + d.t, 99) - 0.5)
          return V3(x, land(V2(x, z)).y + 0.75 + 0.9 * (Wind.noise(q * 2.6, f + 4, 97) - 0.3) + 2.2 * smooth(6.4, 8, t), z) - home
        }
        let t = max(0, time - d.t - Float(k) * 0.22), p = way(t), ahead = simd_normalize(way(t + 0.08) - p + V3(0.001, 0, 0)), side = simd_normalize(simd_cross(V3(0, 1, 0), ahead))
        let beat = 0.40 + 1.05 * abs(sin(t * 21 + Float(k))) * smooth(0.25, 0.4, Wind.noise(t * 2.1, Float(k) * 5, 90)), s = 0.115 * smooth(0, 0.4, t) * (1 - smooth(7.4, 8.2, t))
        let tint = k == 0 ? V3(0.86, 0.84, 0.72) : V3(0.88, 0.66, 0.20)
        for q in [Float(-1), 1] {
          let o = side * q * cos(beat) + V3(0, 1, 0) * sin(beat)
          tri(p + ahead * s * 0.2, p + o * s * 1.25 + ahead * s * 0.75, p + o * s * 1.05 - ahead * s * 0.15, tint)
          tri(p - ahead * s * 0.1, p + o * s - ahead * s * 0.05, p + o * s * 0.75 - ahead * s * 0.85, tint * 0.86)
        }
        tri(p + ahead * s * 0.5, p - ahead * s * 0.55 + side * s * 0.08, p - ahead * s * 0.55 - side * s * 0.08, V3(0.05, 0.035, 0.03))
      }
    }
    // One bird leaves the crown that somebody comes near to.
    if bird == nil, time > nextBird, speed > 1 {
      for g in groves {
        for c in g.grove.crowns {
          let q = V2(c.x, c.y) + g.offset + anchor, d = simd_length(q - hero)
          if bird == nil, d < 4.2, d > 2, q.y < hero.y {
            bird = (time, V3(q.x - 0.9 * c.z, 3.6 * c.z + land(q).y, q.y + 0.6), V2(q.x < hero.x ? -1 : 1, 0))
            nextBird = time + lot.r(25, 50)
          }
        }
      }
    }
    if let b = bird, time - b.t < 5 {
      let t = time - b.t, m = b.way.x
      let fade: Float = exp(-t * 0.4), px: Float = m * (t + 0.48 * t * t), py: Float = 0.5 * t + 0.14 * t * t
      let p: V3 = b.from - home + V3(px, py, 0.8 * t * fade)
      let dx: Float = m * (1 + 0.95 * t), dy: Float = 0.5 + 0.28 * t, dz: Float = 0.8 * fade * (1 - 0.4 * t)
      let d = simd_normalize(V3(dx, dy, dz)), side = simd_normalize(simd_cross(V3(0, 1, 0), d))
      let glide = smooth(0.35, 0.55, Wind.noise(t * 1.7, 2, 97)), flap = 0.95 * sin(t * 30), f = t < 0.8 ? flap : 0.15 + (flap - 0.15) * glide, s: Float = 0.21, dark = V3(0.105, 0.085, 0.080)
      for q in [Float(-1), 1] {
        let o = side * q * cos(f) + V3(0, 1, 0) * sin(f), e = p + o * s * 0.75 + d * s * 0.18
        let tip = p + (side * q * cos(f * 1.5) + V3(0, 1, 0) * sin(f * 1.5)) * s * 1.65 - d * s * 0.35
        tri(p + d * s * 0.35, e, p - d * s * 0.3, dark)
        tri(e + d * s * 0.08, tip, p + o * s * 0.6 - d * s * 0.38, dark * 1.25)
        tri(p + d * s * 0.75, p + side * q * s * 0.17, p - d * s * 0.6, dark * 0.9)
      }
      tri(p - d * s * 0.4, p - d * s * 1.15 + side * s * 0.22, p - d * s * 1.15 - side * s * 0.22, dark)
    } else { bird = nil }
    if let h = hop, time - h.t < 0.55 {
      let t = time - h.t, rise: Float = 3 * t - 6 * t * t, fast = h.d * 2.6
      let p: V3 = h.p - home + V3(fast.x * t, rise, fast.y * t), d = simd_normalize(V3(fast.x, 3 - 12 * t, fast.y))
      let n = simd_normalize(simd_cross(d, V3(0, 0.69, 0.72))) * 0.022
      tri(p + d * 0.075, p - d * 0.075 + n, p - d * 0.075 - n, V3(0.20, 0.34, 0.06))
      tri(p - d * 0.02, p - d * 0.1 + n * 3.2, p - d * 0.03 + n * 1.2, V3(0.16, 0.26, 0.05))
    } else { hop = nil }
  }
  /// Buffer 0, vertex texture 3. Frame at 2 and air at 7 stay bound.
  func draw(_ enc: MTLRenderCommandEncoder, _ state: MTLRenderPipelineState, sun: MTLTexture) {
    guard count > 0, !ring.isEmpty else { return }
    enc.setRenderPipelineState(state)
    enc.setVertexBuffer(ring[turn], offset: 0, index: 0)
    enc.setVertexTexture(sun, index: 3)
    enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
  }
}
