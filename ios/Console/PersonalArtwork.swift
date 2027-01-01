import Foundation
import UIKit

/// A title exposes appearances. The console owns source selection, file
/// transfers, on-device caching, installation, rollback and export.
public struct PersonalSlot: Hashable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let detail: String

  public init(id: String, name: String, detail: String) {
    self.id = id
    self.name = name
    self.detail = detail
  }
}

public struct MotionReport: Codable, Sendable {
  public enum Status: String, Codable, Sendable { case full, partial, staticPose, unsupported }
  public let status: Status
  public let note: String

  public init(_ status: Status, note: String) {
    self.status = status
    self.note = note
  }
}

/// All disk and conversion work runs off the main thread. Each conversion
/// owns a fresh directory. The title assembles only user-selected results.
public protocol PersonalArtwork: Sendable {
  var version: String { get }
  /// Describe the validated installation, including appearances that cannot
  /// be converted on this device. Never infer success from a picked filename.
  func installedModels(in directory: URL) throws -> [InstalledModel]
  func component(for path: String) -> ArtworkComponent?
  var slots: [PersonalSlot] { get }
  func propose(_ path: String) -> [String]
  func convert(_ bytes: Data, slot: String, to folder: URL) throws -> MotionReport
  func assemble(_ models: [String: URL], to folder: URL) throws
  func validate(_ folder: URL) throws
  @MainActor func preview(_ slot: String, in folder: URL) -> UIViewController?
}

/// An appearance, including looks with the same name but a different form.
/// The title supplies both portraits. The console loads visible rows on demand.
public struct InstalledModel: Identifiable, Sendable {
  public let slot: PersonalSlot
  public var id: String { slot.id }
  public let variant: Bool
  public let personal: Bool
  public let original: URL
  public let portrait: URL
  public let preview: URL?
  public let motion: MotionReport?
  public let featured: Bool

  public init(
    slot: PersonalSlot, variant: Bool, personal: Bool, original: URL, portrait: URL,
    preview: URL? = nil, motion: MotionReport? = nil, featured: Bool = false
  ) {
    self.slot = slot
    self.variant = variant
    self.personal = personal
    self.original = original
    self.portrait = portrait
    self.preview = preview
    self.motion = motion
    self.featured = featured
  }
}

/// A single file representing each model keeps its textures, linked scenes
/// and shared dependencies out of the count. Other artwork is grouped by title.
public enum ArtworkComponent: Sendable {
  case model(String)
  case group(String)
}

extension PersonalArtwork {
  public func installedModels(in directory: URL) throws -> [InstalledModel] { [] }
  public func component(for path: String) -> ArtworkComponent? { nil }
}
