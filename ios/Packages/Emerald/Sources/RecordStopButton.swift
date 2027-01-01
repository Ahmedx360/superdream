import UIKit

// Independent of the caption strip, which clears for attacks and throws.
final class RecordStopButton: UIButton {
  override init(frame: CGRect) {
    super.init(frame: frame)
    isHidden = true
    accessibilityLabel = "Stop battle record"
    backgroundColor = arcadeInk.withAlphaComponent(0.86)
    tintColor = arcadeGold
    layer.cornerRadius = 19
    layer.borderWidth = 1
    layer.borderColor = arcadePaper.withAlphaComponent(0.35).cgColor
    setImage(UIImage(systemName: "stop.fill"), for: .normal)
  }

  required init?(coder: NSCoder) { fatalError() }
}
