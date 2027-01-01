import Metal

/// A style is a type chosen by its client at compile time. A pack may declare
/// compatibility with that type. It cannot supply shader functions or passes.
public protocol RenderStyle {
  associatedtype Uniforms: FrameUniforms
  associatedtype Pass
  static var identifier: String { get }
  static var version: Int { get }
  static func validateLayout() throws
  static func pipeline(_ pass: Pass, on device: RenderDevice) throws -> MTLRenderPipelineState
}

public struct MaterialLayout: Codable, Equatable {
  public let style: String
  public let version: Int

  public init<S: RenderStyle>(_ type: S.Type) {
    self.style = type.identifier
    self.version = type.version
  }

  public func validate<S: RenderStyle>(for type: S.Type, textures: Int, slots: some Sequence<Int>) throws {
    guard self == Self(type), (1...256).contains(textures),
          slots.allSatisfy({ (0..<textures).contains($0) })
    else { throw RenderDevice.Failure.invalidLayout }
  }
}
