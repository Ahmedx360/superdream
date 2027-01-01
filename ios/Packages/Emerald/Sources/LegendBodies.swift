import Metal
import MetalKit
import simd

// The three of Sootopolis as actors. Their skeletons are the ones of the battles.
// Groudon stands, Kyogre swims, and Rayquaza lies on the line that its head has flown.

typealias L3 = SIMD3<Float>
typealias L4 = SIMD4<Float>

/// A smooth line through points, measured in tiles along its length.
struct LegendTrack {
  private var at = [L3](), run = [Float]()
  let length: Float
  init(_ p: [L3], steps: Int = 14) {
    for i in 0..<p.count - 1 {
      let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
      for k in 0..<steps {
        let u = Float(k) / Float(steps)
        let x: L3 = b * 2 + (c - a) * u
        let y: L3 = (a * 2 - b * 5 + c * 4 - d) * (u * u)
        let z: L3 = (b * 3 - a - c * 3 + d) * (u * u * u)
        at.append((x + y + z) * 0.5)
      }
    }
    at.append(p.last!)
    var s: Float = 0
    run = [0]
    for i in 1..<at.count {
      s += simd_length(at[i] - at[i - 1])
      run.append(s)
    }
    length = s
  }
  /// Beyond its ends the line goes on straight.
  func point(_ s: Float) -> L3 {
    if s <= 0 { return at[0] + normalize(at[0] - at[1]) * -s }
    let n = at.count
    if s >= length { return at[n - 1] + normalize(at[n - 1] - at[n - 2]) * (s - length) }
    var (a, b) = (0, n - 1)
    while b - a > 1 {
      let m = (a + b) / 2
      if run[m] <= s { a = m } else { b = m }
    }
    return at[a] + (at[b] - at[a]) * ((s - run[a]) / max(1e-5, run[b] - run[a]))
  }
}

struct LegendSerpent {
  var track: LegendTrack
  var head: Float = 0          // tiles along the track
  var scale: Float = 3
  var clock: Float = 0
  var wave: Float = 0.35       // tiles of its own swimming
  var gaze: L3?                // where the skull looks
  var hub: L3?                 // the spine turns away from this axis where the body climbs
  var act = RayquazaRig.Flight()

  func pose(_ joints: [RescueJoint]) -> (place: simd_float4x4, bones: [simd_float4x4], nodes: [L3]) {
    let n = RayquazaRig.links, gap = RayquazaRig.spacing * scale
    var p = [L3]()
    for i in 0..<n {
      let s = head - Float(i) * gap
      var q = track.point(s)
      let run = normalize(track.point(s + 0.2) - track.point(s - 0.2))
      let level = simd_cross(L3(0, 1, 0), run), side = simd_length(level) > 0.05 ? normalize(level) : L3(1, 0, 0)
      let f = Float(i), size = wave * smooth(f, 1, 14)
      let a = 0.30 * f - clock * 0.075
      q += side * (size * sin(a)) + simd_cross(run, side) * (size * 0.55 * sin(a * 0.9 + 1.2))
      if i > 0 { q = p[i - 1] + normalize(q - p[i - 1]) * gap }
      p.append(q)
    }
    let back = p.map { q -> L3 in
      guard let hub else { return L3(0.08, 1, 0.1) }
      let away = L3(q.x - hub.x, 0, q.z - hub.z)
      return L3(0, 0.75, 0) + away * (0.8 / max(0.6, simd_length(away)))
    }
    var act = act
    if let gaze {
      // The skull turns to its mark as far as the neck lets it.
      let ahead = normalize(p[0] - p[2]), to = normalize(gaze - p[0])
      let side = normalize(simd_cross(back[0], ahead)), top = simd_cross(ahead, side)
      act.yaw += max(-1.15, min(1.15, atan2(dot(to, side), dot(to, ahead))))
      act.pitch += max(-1.0, min(1.1, -asin(max(-1, min(1, dot(to, top))))))
    }
    let bones = RayquazaRig.fly(joints, p.map { ($0 - p[0]) / scale }, back: back, act)
    var place = matrix_identity_float4x4
    for k in 0..<3 { place[k] *= scale }
    place.columns.3 = L4(p[0], 1)
    return (place, bones, p)
  }
}

/// Somewhere in the scene, facing `yaw` (0 is +z).
struct LegendStand {
  var at = L3.zero
  var yaw: Float = 0, pitch: Float = 0, roll: Float = 0
  var scale: Float = 2
  /// The point of the body, in its own size, that `at` means and that it turns about.
  var pivot = L3.zero
  var matrix: simd_float4x4 {
    let q = simd_quatf(angle: yaw, axis: L3(0, 1, 0)) * simd_quatf(angle: pitch, axis: L3(1, 0, 0)) * simd_quatf(angle: roll, axis: L3(0, 0, 1))
    var m = simd_float4x4(q)
    for k in 0..<3 { m[k] *= scale }
    m.columns.3 = L4(at - q.act(pivot * scale), 1)
    return m
  }
}

/// Groudon’s own performance. Angles in radians, all 0 is the way it was built.
struct LegendTitan {
  var clock: Float = 0
  var crouch: Float = 0        // 1 is deep
  var lean: Float = 0          // the trunk forward
  var twist: Float = 0
  var nod: Float = 0, look: Float = 0
  var jaw: Float = 0
  var arm = V2.zero            // left, right: forward and up
  var open = V2.zero           // away from the ribs
  var claw: Float = 0          // closes
  var tail: Float = 0, sway: Float = 0
  var step = V2.zero           // a foot off the ground

  func pose(_ joints: [RescueJoint]) -> [simd_float4x4] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard joints.count == 56, joints[44].name == "Head" else { return out }
    let breath = sin(clock * 0.05), slow = sin(clock * 0.021 + 1)
    func turn(_ i: Int, _ x: Float, _ y: Float = 0, _ z: Float = 0, move: L3 = .zero) {
      let q = simd_quatf(angle: y, axis: L3(0, 1, 0)) * simd_quatf(angle: x, axis: L3(1, 0, 0)) * simd_quatf(angle: z, axis: L3(0, 0, 1))
      let p = joints[i].pivot
      var m = simd_float4x4(q)
      m.columns.3 = L4(p + move - q.act(p), 1)
      out[i] = joints[i].parent < 0 ? m : out[joints[i].parent] * m
    }
    let down = 0.26 * crouch
    for i in joints.indices {
      switch i {
      case 0: turn(0, 0.30 * lean + 0.10 * crouch, 0.35 * twist, 0.03 * slow, move: L3(0, -down + 0.012 * breath, -0.10 * crouch))
      case 1, 9:
        let side = i == 1 ? 0 : 1
        // The feet stay while the hips sink and lean.
        turn(i, -0.30 * lean - 0.65 * crouch - 0.5 * step[side], -0.21 * twist)
      case 4, 12: turn(i, 1.05 * crouch + 0.6 * step[i == 4 ? 0 : 1])
      case 5, 13: turn(i, -0.50 * crouch - 0.1 * step[i == 5 ? 0 : 1])
      case 17: turn(i, -0.24 * lean - 0.10 * crouch + 0.16 * tail, 0.16 * sway - 0.3 * twist)
      case 18: turn(i, 0.20 * tail, 0.22 * sway + 0.04 * slow)
      case 21: turn(i, 0.20 * tail - 0.04 * breath, 0.27 * sway + 0.05 * slow)
      case 24: turn(i, 0.16 * tail, 0.30 * sway)
      case 27: turn(i, 0.10 * tail, 0.30 * sway)
      case 28: turn(i, 0.27 * lean + 0.015 * breath, 0.30 * twist)
      case 31: turn(i, 0.24 * lean + 0.02 * breath, 0.26 * twist)
      case 34: turn(i, 0.19 * lean, 0.20 * twist)
      case 35, 50:
        let k = i == 35 ? 0 : 1, s: Float = k == 0 ? 1 : -1
        turn(i, -arm[k] + 0.05 * breath, 0.35 * s * open[k] * min(1, max(0, arm[k])), s * open[k])
      case 36, 51: turn(i, -0.45 * arm[i == 36 ? 0 : 1] - 0.10)
      case 37...40, 52...55: turn(i, 0.75 * claw + 0.05 * breath - 0.1)
      case 41: turn(i, 0.45 * nod - 0.22 * lean, 0.35 * look)
      case 43: turn(i, 0.35 * nod - 0.18 * lean, 0.35 * look)
      case 44: turn(i, 0.40 * nod - 0.14 * lean - 0.18 * jaw, 0.40 * look)
      case 45: turn(i, 0.78 * jaw)
      case 46: turn(i, -0.16 * jaw)
      default: turn(i, 0)
      }
    }
    return out
  }
}

/// One of the three as it lies in the battle packs.
final class LegendMesh {
  private struct Chunk: Decodable { let vertex, start, count, tex: Int; let skin: Int? }
  private struct Scene: Decodable { let chunks: [Chunk], textures, bytes: Int, rigs: [String: [RescueJoint]] }
  struct Part { let vertex, start, count, skin: Int; let map: MTLTexture }
  let buffer: MTLBuffer, parts: [Part], joints: [RescueJoint]
  static func supports(_ species: Int, _ joints: [RescueJoint]) -> Bool {
    switch species {
    case 405: return joints.count == 56 && joints[0].name == "Hips" && joints[55].name == "RFingerD"
    case 404: return joints.count == 45 && joints[3].name == "Waist_02" && joints[44].name == "RCrestTip"
    case 406: return joints.count == 56 && joints[0].name == "Spine0" && joints[55].name == "RBarbel"
    default: return false
    }
  }

  init?(_ device: MTLDevice, species: Int, directory: URL = content) {
    let root = directory.appendingPathComponent("dex/\(species)")
    guard let index = try? Data(contentsOf: root.appendingPathComponent("scene.json")),
      let scene = try? JSONDecoder().decode(Scene.self, from: index), let rig = scene.rigs["256"],
      !scene.chunks.isEmpty, (1...64).contains(rig.count),
      rig.enumerated().allSatisfy({ $0.element.parent < $0.offset }),
      // These performances articulate specific bones. For another skeleton
      // leave the native field scene in place until a retarget is available.
      Self.supports(species, rig),
      let bytes = try? Packs.data(root.appendingPathComponent("scene.bin")), bytes.count >= scene.bytes,
      let buffer = bytes.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count) })
    else { return nil }
    let loader = MTKTextureLoader(device: device)
    var maps = [Int: MTLTexture]()
    for i in 1..<scene.textures {
      maps[i] = try? loader.newTexture(URL: root.appendingPathComponent("t\(i).png"), options: [
        .SRGB: true, .generateMipmaps: true, .textureStorageMode: MTLStorageMode.private.rawValue])
    }
    var parts = [Part]()
    for c in scene.chunks {
      guard let skin = c.skin, let map = maps[c.tex],
            c.vertex >= 0, c.start > c.vertex, c.start <= bytes.count,
            (c.start - c.vertex).isMultiple(of: 20), c.count > 0, c.count.isMultiple(of: 3),
            c.count <= (bytes.count - c.start) / 4, skin >= 0, skin <= bytes.count,
            (c.start - c.vertex) / 20 <= (bytes.count - skin) / 8 else { return nil }
      parts.append(Part(vertex: c.vertex, start: c.start, count: c.count, skin: skin, map: map))
    }
    (self.buffer, self.parts, joints) = (buffer, parts, rig)
  }
}
