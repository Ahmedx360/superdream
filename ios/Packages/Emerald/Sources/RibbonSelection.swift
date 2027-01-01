import Foundation

// Navigation follows the cartridge cursor. The packed array skips unused
// normal slots and puts special ribbons together on their own last row.
struct RibbonSelection: Equatable {
  let member: Int
  let index: Int

  func matches(_ page: NavPage) -> Bool {
    page.collection && page.member == member && page.medals.indices.contains(index)
  }

  func nextKey(_ page: NavPage) -> Int32? {
    guard matches(page) else { return nil }
    if page.kind == NPCollection { return 1 }
    if page.cursor == index { return nil }
    func row(_ i: Int) -> Int { i < page.regular ? i / 9 : 3 }
    // Vertical movement can clamp the column on a shorter row. Re-read
    // that position before deciding which horizontal input to send.
    if row(page.cursor) != row(index) { return page.cursor < index ? 128 : 64 }
    return page.cursor < index ? 16 : 32
  }
}

extension NavPageLayout {
  func ribbonAction(_ index: Int, on page: NavPage) -> NavPageAction? {
    guard page.collection, !page.closing, medals.indices.contains(index) else { return nil }
    return .ribbon(RibbonSelection(member: page.member, index: index))
  }
}

#if canImport(UIKit)
  import UIKit

  // Transparent native controls leave the shelf, highlight and caption
  // entirely with the ink renderer.
  final class RibbonButtons {
    private final class Tile: UIButton {
      var action: NavPageAction?
    }

    private weak var model: NavPages?
    private var buttons = [Tile]()

    func arrange(in host: UIView, page: NavPage, plan: NavPageLayout, model: NavPages?) {
      while buttons.count < plan.medals.count {
        let button = Tile(frame: .zero)
        button.addTarget(self, action: #selector(selectRibbon(_:)), for: .touchUpInside)
        host.addSubview(button)
        buttons.append(button)
      }
      self.model = model
      for (index, button) in buttons.enumerated() {
        let action = plan.ribbonAction(index, on: page)
        if button.action != action { button.cancelTracking(with: nil) }
        button.action = action
        button.isHidden = action == nil
        guard action != nil else { continue }
        button.frame = plan.medals[index]
        button.accessibilityLabel = "Ribbon \(index + 1) of \(page.medals.count)"
        button.isSelected = page.kind == NPInspect && page.cursor == index
        button.accessibilityValue =
          button.isSelected ? [page.title, page.detail].joined(separator: " ") : nil
        button.accessibilityHint = "Inspect this ribbon."
        // The collection opens on the first icon. Read the tapped one
        // once its own caption has settled, even several moves later.
        if button.isSelected && page.ready && model?.ribbonTarget == index
          && UIAccessibility.isVoiceOverRunning
        {
          UIAccessibility.post(notification: .layoutChanged, argument: button)
        }
      }
    }

    @objc private func selectRibbon(_ button: Tile) {
      guard let action = button.action else { return }
      model?.tap(action)
    }
  }
#endif
