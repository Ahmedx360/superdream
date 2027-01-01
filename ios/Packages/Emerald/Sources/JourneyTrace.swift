#if DEBUG
  import Foundation

  /// Optional private log. Each pair of states brackets one segment of
  /// cartridge inputs, including all intermediate steps of FastReplay.
  final class JourneyTrace {
    private let size: Int
    private let folder: URL
    private var frames = Data()
    private var serial = 0
    private var waitingSince: TimeInterval?
    private var waitDuration: TimeInterval = 0
    private var delayedFrames = 0

    func observeReadiness(blocked: Bool) {
      if blocked {
        if waitingSince == nil { waitingSince = ProcessInfo.processInfo.systemUptime }
      } else if let start = waitingSince {
        waitDuration += ProcessInfo.processInfo.systemUptime - start
        delayedFrames += 1
        waitingSince = nil
      }
    }
    private var end = 0
    private var failed = false

    init?(stateSize: Int) {
      let args = ProcessInfo.processInfo.arguments
      guard args.contains("-StudyTrace"), args.contains("-UITest"), args.contains("-Replay"),
        stateSize > 0 else { return nil }
      size = stateSize
      folder = FileManager.default.temporaryDirectory.appendingPathComponent(
        "Journey-" + UUID().uuidString, isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        try save(0)
        NSLog("Trace directory %@", folder.lastPathComponent)
      } catch {
        NSLog("Trace unavailable %@", String(describing: error))
        return nil
      }
    }

    private func save(_ index: Int) throws {
      var data = Data(count: size)
      guard data.withUnsafeMutableBytes({ gameSave($0.baseAddress) }) else {
        throw Session.Failure.checkpoint
      }
      try data.write(to: folder.appendingPathComponent("\(index).state"), options: .atomic)
    }

    func record(_ stop: Journey.Stop, _ frame: Int, _ keys: Int32, _ owner: Int) {
      if failed { return }
      if frame == 1 {
        end = stop.steps.reduce(0) { $0 + Int($1[1]) }
        frames.reserveCapacity(end * 2)
      }
      // Low ten bits are buttons. The next two are 0 for 3D, 1 for native
      // UI and 2 for original video. Store a little-endian UInt16 per frame.
      frames.append(UInt8(truncatingIfNeeded: keys))
      frames.append(UInt8((Int(keys) >> 8) & 3 | (owner << 2)))
      assert(waitingSince == nil, "Published before the scene was ready")
      guard frame == end else { return }
      serial += 1
      do {
        try save(serial)
        // Write before the frames file, which the host treats as the completion signal.
        if delayedFrames > 0 {
          // Distinct from a Classic fallback. Log real time spent holding
          // the previous picture, including when a battle menu was up.
          let record = [
            "frames": delayedFrames, "milliseconds": Int((waitDuration * 1000).rounded()),
          ]
          try JSONEncoder().encode(record).write(
            to: folder.appendingPathComponent("\(serial).delays"), options: .atomic)
          waitDuration = 0
          delayedFrames = 0
        }
        let file = folder.appendingPathComponent("\(serial).frames")
        try frames.write(to: file, options: .atomic)
        frames.removeAll(keepingCapacity: true)
        NSLog("Trace segment %d %@ %d", serial, stop.name, frame)
      } catch {
        failed = true
        NSLog("Trace stopped at segment %d", serial)
      }
    }
  }
#endif
