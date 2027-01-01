extension StorageMember {
  var markSymbols: String {
    ["●", "■", "▲", "♥"].enumerated().compactMap { index, symbol in
      marks & (1 << index) != 0 ? symbol : nil
    }.joined()
  }
}

extension StoragePage {
  // The slot under the cursor keeps its own marks during a move.
  // The clipboard occupant is shown beside the portrait instead.
  var holdingStatus: String? {
    guard mode == StorageBrowse, carrying else { return nil }
    let method = quick ? "QUICK" : "MENU"
    let symbols = selected.markSymbols
    return "HOLDING   ·   " + method + (symbols.isEmpty ? "" : "   " + symbols)
  }
}
