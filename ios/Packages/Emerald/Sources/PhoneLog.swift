#if DEBUG
  import UIKit
  import os

  /// Opt in with the -PhoneLog launch argument or a PERF_TRACE build.
  /// Documents/performance.log records device details, launch times, visited
  /// maps, frame pacing and memory warnings. Calls arrive on the main thread.
  final class PhoneLog {
    static let shared = PhoneLog()
    private let file: FileHandle?
    private lazy var started = PhoneLog.launch()
    private var first = true, last = 0.0, since = 0.0, map: Int32?
    private var frames = 0, solid = 0, late = 0, worst = 0.0

    private init() {
      #if !PERF_TRACE
        guard ProcessInfo.processInfo.arguments.contains("-PhoneLog") else {
          file = nil
          return
        }
      #endif
      let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let url = folder.appendingPathComponent("performance.log")
      let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
      if size == 0 || size > 1 << 20 { try? Data().write(to: url) }
      file = try? FileHandle(forWritingTo: url)
      guard let file else { return }
      _ = try? file.seekToEnd()
      var system = utsname()
      uname(&system)
      let model = withUnsafeBytes(of: system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
      line("== launch \(Date()) \(model) iOS \(UIDevice.current.systemVersion), \(ProcessInfo.processInfo.physicalMemory >> 20) MB")
      NotificationCenter.default.addObserver(
        forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.line("MEMORY WARNING \(Self.memory())") }
    }

    /// One frame was handed to the screen at `time` (seconds).
    func frame(_ time: Double, enhanced: Bool, map now: Int32?) {
      guard file != nil else { return }
      if first {
        first = false
        line(String(format: "first frame %.2f s after launch, 3D %d, %@", Date().timeIntervalSince1970 - started, enhanced ? 1 : 0, Self.memory()))
        since = time
      }
      let gap = time - last
      if last > 0, gap < 1 {  // longer: the app was away
        late += max(0, Int((gap * 60).rounded()) - 1)
        worst = max(worst, gap)
      }
      last = time
      frames += 1
      solid += enhanced ? 1 : 0
      if now != map || time - since > 10 {
        line(String(format: "map %d.%d, %d frames in %.1f s, 3D %d, dropped %d, longest %.0f ms, %@",
          Int(map ?? 0) & 255, Int(map ?? 0) >> 8, frames, time - since, solid, late, worst * 1000, Self.memory()))
        (map, since, frames, solid, late, worst) = (now, time, 0, 0, 0, 0)
      }
    }
    func select(_ map: Int32, _ seconds: Double) {
      guard file != nil else { return }
      line(String(format: "enter %d.%d, maps ready in %.1f ms, %@", Int(map) & 255, Int(map) >> 8, seconds * 1000, Self.memory()))
    }
    #if PERF_TRACE
      // Profiling builds only. Submitted frames can queue up or be discarded. Use the
      // display's clock for cadence and the GPU's clock for the work inside the frame.
      private var intervals = [Double](), gpu = [Double](), cpu = [Double](), wait = [Double]()
      private var shown = 0.0, start = 0.0, skipped = 0
      private var walking = 0, interpolated = 0
      func tick(walking: Bool, interpolated: Bool) {
        if walking { self.walking += 1 }
        if interpolated { self.interpolated += 1 }
      }
      func submitted(acquire: Double, encode: Double) {
        cpu.append(encode * 1000)
        wait.append(acquire * 1000)
      }
      func completed(_ duration: Double) {
        if duration > 0 { gpu.append(duration * 1000) }
      }
      func displayed(_ time: Double, density: Double) {
        guard time > 0 else { skipped += 1; return }
        if shown > 0, time > shown, time - shown < 1 {
          intervals.append((time - shown) * 1000)
        } else {
          start = time
          resetWindow()
        }
        shown = time
        guard time - start >= 5, !intervals.isEmpty else { return }
        func stats(_ values: [Double]) -> String {
          guard !values.isEmpty else { return "-" }
          let sorted = values.sorted()
          let n = sorted.count - 1
          return String(format: "%.2f/%.2f/%.2f", sorted[n / 2], sorted[n * 95 / 100], sorted[n * 99 / 100])
        }
        let process = ProcessInfo.processInfo
        line(String(format: "display %.2f fps, p50/95/99 ms frame %@ gpu %@ encode %@ wait %@, skipped %d, scale %.2f, thermal %d, lpm %d, walking %d, interpolated %d",
          Double(intervals.count) / (time - start), stats(intervals), stats(gpu), stats(cpu), stats(wait),
          skipped, density, process.thermalState.rawValue, process.isLowPowerModeEnabled ? 1 : 0, walking, interpolated))
        start = time
        resetWindow()
      }
      private func resetWindow() {
        intervals.removeAll(keepingCapacity: true)
        gpu.removeAll(keepingCapacity: true)
        cpu.removeAll(keepingCapacity: true)
        wait.removeAll(keepingCapacity: true)
        (skipped, walking, interpolated) = (0, 0, 0)
      }
    #endif
    private func line(_ text: String) {
      file?.write(Data((String(format: "%.1f ", Date().timeIntervalSince1970 - started) + text + "\n").utf8))
    }
    private static func memory() -> String {
      var info = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
      _ = withUnsafeMutablePointer(to: &info) { p in
        p.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) }
      }
      #if targetEnvironment(macCatalyst)
        return "memory \(info.phys_footprint / 1_000_000) MB"
      #else
        return "memory \(info.phys_footprint / 1_000_000) MB, \(os_proc_available_memory() / 1_000_000) MB left"
      #endif
    }
    private static func launch() -> Double {
      var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
      var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
      sysctl(&name, 4, &info, &size, nil, 0)
      let t = info.kp_proc.p_starttime
      return Double(t.tv_sec) + Double(t.tv_usec) / 1e6
    }
  }
#endif
