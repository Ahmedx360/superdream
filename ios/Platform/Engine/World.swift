import simd

/// One sample on a shared continuous plane, in cells. North is -Z. A change
/// of zone need not interrupt either a stride or the camera.
public struct FieldView {
  public let geometry: FieldGeometry
  public let player: FieldActor
  public let others: [FieldActor]
  public let tick, zone: Int

  public init(geometry: FieldGeometry, player: FieldActor, others: [FieldActor], tick: Int, zone: Int) {
    self.geometry = geometry
    self.player = player
    self.others = others
    self.tick = tick
    self.zone = zone
  }
}

public struct FieldActor {
  public let id, style: Int
  public let x, z, yaw: Float
  public let moving: Bool
  public let lift: Float

  /// Angles in radians. Local +Z faces forward, positive yaw turns east.
  public init(id: Int, style: Int, x: Float, z: Float, yaw: Float, moving: Bool, lift: Float = 0) {
    self.id = id
    self.style = style
    self.x = x
    self.z = z
    self.yaw = yaw
    self.moving = moving
    self.lift = lift
  }
}

/// Shared CPU/GPU vertex layout. Colors are sRGB. Normals are signed unit
/// vectors scaled by 127. Weight controls wind displacement from rest.
public struct FieldVertex {
  public enum Finish: Int8 { case matte, meadow, foliage, water, cloth, glass }
  public enum Part: UInt8 { case body, leftLeg, rightLeg, leftArm, rightArm, head }
  public let point: SIMD4<Float>
  public let normal: SIMD4<Int8>
  public let tint: SIMD4<UInt8>
  public let detail: SIMD2<Float>

  public init(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ rgb: SIMD3<UInt8>, finish: Finish,
              part: Part = .body, weight: Float = 0, detail: SIMD2<Float> = .zero) {
    point = SIMD4(p, weight)
    normal = SIMD4(SIMD3<Int8>(n * 127), finish.rawValue)
    tint = SIMD4(rgb, part.rawValue)
    self.detail = detail
  }
}

/// Index spans share one immutable pair of buffers, including any number of
/// instances drawn with an independent pose. Bounds include all overhangs.
public struct FieldChunk {
  public let range: Range<Int>
  public let lower, upper: SIMD2<Float>

  public init(range: Range<Int>, lower: SIMD2<Float>, upper: SIMD2<Float>) {
    self.range = range
    self.lower = lower
    self.upper = upper
  }
}

/// A static overhang that requires extra camera elevation to see the lane
/// behind it. Width includes the eaves.
public struct FieldOverhang {
  public let minX, maxX, nearZ: Float

  public init(minX: Float, maxX: Float, nearZ: Float) {
    self.minX = minX
    self.maxX = maxX
    self.nearZ = nearZ
  }
}

public final class FieldGeometry {
  public let vertices: [FieldVertex]
  public let indices: [UInt32]
  public let chunks: [FieldChunk]
  public let overhangs: [FieldOverhang]
  public let subject: Range<Int>
  public let styles: [Range<Int>]
  public let appearances: [Int: Range<Int>]
  public let hip, shoulder, neck: Float
  public let pathColor: SIMD3<Float>
  public let enclosed: Bool

  public init(vertices: [FieldVertex], indices: [UInt32], chunks: [FieldChunk],
              overhangs: [FieldOverhang],
              subject: Range<Int>, styles: [Range<Int>], appearances: [Int: Range<Int>],
              hip: Float, shoulder: Float, neck: Float, pathColor: SIMD3<Float>, enclosed: Bool = false) {
    self.vertices = vertices
    self.indices = indices
    self.chunks = chunks
    self.overhangs = overhangs
    self.subject = subject
    self.styles = styles
    self.appearances = appearances
    self.hip = hip
    self.shoulder = shoulder
    self.neck = neck
    self.pathColor = pathColor
    self.enclosed = enclosed
  }
}
