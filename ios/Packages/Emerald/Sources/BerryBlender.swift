import Foundation

final class BerryBlender {
  struct Player: Equatable {
    let name, berry: String
    let target, perfect, good, miss, rank: Int
  }

  struct Page: Equatable {
    let phase: BlendPhase
    let players: [Player]
    let angle, speed, rpm, peak, progress, frames: Int
    let choice, countdown, drop, x, y, blockColor: Int
    let ready: Bool
    let text: String

    // The next poll adds speed before judging A. Match the cartridge's
    // half-open windows, even where a fast rotor skips the centre entirely.
    var timing: Int {
      guard phase == BlendSpin, let player = players.first else { return 0 }
      let delta = (((angle + speed) & 65535) >> 8) - player.target
      if (-4..<4).contains(delta) { return 2 }
      return (-24..<24).contains(delta) ? 1 : 0
    }
  }

  private(set) var page: Page?
  private var seats = [BlendSeat](repeating: BlendSeat(), count: 4)
  private var touch: Int?
  private var held: Int32 = 0
  private var sent: Int32 = 0

  func reset() {
    page = nil
    touch = nil
    sent = 0
  }

  func sample() {
    var frame = BlendFrame()
    guard berryBlenderRead(&frame, &seats) else {
      reset()
      return
    }
    held = frame.held
    if page?.phase != frame.phase || !frame.ready {
      touch = nil
      sent = 0
    }
    func string<T>(_ bytes: T) -> String {
      withUnsafeBytes(of: bytes) {
        String(cString: $0.baseAddress!.assumingMemoryBound(to: CChar.self))
      }
    }
    let players = seats.prefix(Int(frame.count)).map {
      Player(
        name: string($0.name), berry: string($0.berry), target: Int($0.target),
        perfect: Int($0.perfect), good: Int($0.good), miss: Int($0.miss), rank: Int($0.rank))
    }
    page = Page(
      phase: frame.phase, players: players, angle: Int(frame.angle), speed: Int(frame.speed),
      rpm: Int(frame.rpm), peak: Int(frame.peak), progress: Int(frame.progress),
      frames: Int(frame.frames), choice: Int(frame.choice), countdown: Int(frame.countdown),
      drop: Int(frame.drop), x: Int(frame.x), y: Int(frame.y), blockColor: Int(frame.blockColor),
      ready: frame.ready,
      text: string(frame.text))
  }

  func press(_ index: Int = 0) {
    guard touch == nil, let page, page.ready, index == 0 || (index == 1 && page.phase == BlendAgain)
    else { return }
    touch = index
  }

  func input(_ pad: Pad) -> Pad {
    guard let page, page.ready, let touch, pad.keys | pad.taps | pad.digital == 0 else {
      self.touch = nil
      sent = 0
      return pad
    }
    var out = pad
    if page.phase == BlendSpin {
      // A strike belongs to this poll only. Don't defer or auto-repeat it.
      self.touch = nil
      out.taps = 1
      return out
    }

    // Menu drawing can span VBlanks. Keep a press down until Emerald
    // actually polls it. Never convert a missed cursor turn into a Yes.
    if sent != 0 && held & sent != 0 {
      if sent != 64 || page.choice != 0 {
        self.touch = nil
        sent = 0
        return pad
      }
      sent = 0
    }
    if sent == 0 {
      guard held == 0 else { return pad }
      if page.phase == BlendAgain && touch == 0 && page.choice == 1 {
        sent = 64
      } else {
        sent = touch == 1 ? 2 : 1
      }
    }
    out.taps = sent
    return out
  }
}
