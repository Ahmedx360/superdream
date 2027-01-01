#if DEBUG
  import UIKit

  /// Plays fingers from a launch argument, for checks without a phone:
  /// -Fingers "wait 5; down 1 120 700; move 1 160 700 0.3; wait 1; up 1; tap Menu"
  /// Points are in the view. Plain controls get their own events.
  @MainActor enum TouchRehearsal {
    private static var at = [Int: CGPoint]()
    private static var controls = [Int: UIControl]()

    static func begin(in root: UIView, touch: TouchControls) {
      let args = ProcessInfo.processInfo.arguments
      guard let i = args.firstIndex(of: "-Fingers"), i + 1 < args.count else { return }
      let steps = args[i + 1].split(separator: ";").map { $0.split(separator: " ").map(String.init) }
      Task { @MainActor in
        for s in steps where !s.isEmpty { await play(s, root, touch) }
      }
    }
    private static func pause(_ seconds: Double) async {
      try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
    }
    private static func play(_ s: [String], _ root: UIView, _ touch: TouchControls) async {
      func n(_ i: Int) -> Double { i < s.count ? Double(s[i]) ?? 0 : 0 }
      let id = Int(n(1)), now = CACurrentMediaTime()
      switch s[0] {
      case "wait": await pause(n(1))
      case "down": down(id, CGPoint(x: n(2), y: n(3)), root, touch)
      case "move":
        let from = at[id] ?? .zero, to = CGPoint(x: n(2), y: n(3)), count = max(1, Int(n(4) * 60))
        for k in 1...count {
          let t = Double(k) / Double(count)
          let p = CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
          at[id] = p
          if controls[id] == nil { touch.moved(id, to: root.convert(p, to: touch)) }
          await pause(1 / 60)
        }
      case "up":
        let p = at.removeValue(forKey: id) ?? .zero
        if let c = controls.removeValue(forKey: id) {
          c.endTracking(nil, with: nil)
          c.sendActions(for: .touchUpInside)
        } else { touch.ended(id, at: root.convert(p, to: touch), time: now) }
      case "touch":  // touch X Y
        down(99, CGPoint(x: n(1), y: n(2)), root, touch)
        await pause(0.08)
        await play(["up", "99"], root, touch)
      case "tap":  // tap an identifier or a label
        let name = s.dropFirst().joined(separator: " ")
        guard let v = find(name, root) else { return NSLog("Fingers: no %@", name) }
        _ = v.accessibilityActivate()
        if let c = v as? UIControl, !(c is TouchTag), !(c is TouchMark) {
          c.sendActions(for: .touchDown)
          await pause(0.08)
          c.sendActions(for: .touchUpInside)
        }
      case "until":  // until SECONDS LABEL
        let name = s.dropFirst(2).joined(separator: " "), end = now + n(1)
        while find(name, root) == nil, CACurrentMediaTime() < end { await pause(0.1) }
        if find(name, root) == nil { NSLog("Fingers: never saw %@", name) }
      case "say":
        NSLog("Fingers %@: %@ | stick %@ action %@ safe %@", s.dropFirst().joined(separator: " "),
              touch.pad.accessibilityValue ?? "-", find("Move", touch) == nil ? "no" : "yes",
              (find("Action", touch) as? TouchTag)?.title ?? "none",
              NSCoder.string(for: touch.safeAreaInsets))
      default: NSLog("Fingers: unknown %@", s.joined(separator: " "))
      }
    }
    private static func down(_ id: Int, _ p: CGPoint, _ root: UIView, _ touch: TouchControls) {
      at[id] = p
      let hit = root.hitTest(p, with: nil)
      if hit === touch {
        touch.began(id, at: root.convert(p, to: touch), time: CACurrentMediaTime())
      } else if let c = hit as? UIControl {
        controls[id] = c
        if c is TouchTag || c is TouchMark { _ = c.beginTracking(UITouch(), with: nil) }
        c.sendActions(for: .touchDown)
      } else {
        NSLog("Fingers: %@ took the touch", hit.map { String(describing: type(of: $0)) } ?? "nothing")
      }
    }
    private static func find(_ name: String, _ v: UIView) -> UIView? {
      if v.isHidden || v.alpha < 0.01 { return nil }
      if v.accessibilityIdentifier == name || v.accessibilityLabel == name { return v }
      for s in v.subviews.reversed() { if let f = find(name, s) { return f } }
      return nil
    }
  }
#endif
