import CoreHaptics
import Foundation
#if os(iOS)
  import UIKit
#endif

/// One per game controller. Call update after each game.tick(), passing the display
/// link's targetTimestamp. Pass nil for original video. Reset on pause or slot change.
/// A caller that already owns the edges can use prepare() and play(_:at:) directly.
@MainActor final class Tactile {
  enum Strike: CaseIterable {
    case body, palm, stone, rake, blade, point, jaws, pressure, jet, spark, seed, lowKick
  }
  enum Bounce: Int, CaseIterable { case first, second, third, last }
  enum Menu: CaseIterable { case move, confirm, back }
  enum Signal: Hashable {
    case hit(Strike = .body, knockout: Bool = false)
    case throwBall, open, drawIn, shut, bounce(Bounce), shake, rockBack, caught, breakFree
    case menu(Menu)
  }

  #if os(iOS)
    var enabled = true { didSet { if !enabled { reset() } } }
    private var observing = false
    private var timeline = Timeline()
    private var gate = Gate()
    private var engine: CHHapticEngine?
    private var running = false
    private var preparing = false
    private var generation = 0
    private var retryAfter: TimeInterval = 0
    private var players = [Signal: CHHapticPatternPlayer]()
    private lazy var supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private lazy var soft = UIImpactFeedbackGenerator(style: .soft)
    private lazy var rigid = UIImpactFeedbackGenerator(style: .rigid)
    private lazy var selection = UISelectionFeedbackGenerator()

    init() {
      let center = NotificationCenter.default
      center.addObserver(self, selector: #selector(reset),
                         name: UIApplication.willResignActiveNotification, object: nil)
      center.addObserver(self, selector: #selector(cancelPatterns),
                         name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }
  #endif
}

// A point is (milliseconds from the edge, intensity, sharpness). All taps
// precede the continuous event. Core Haptics controls also affect transients
// on the same player, so a fading tail must never swallow a later detent.
extension Tactile.Signal {
  private typealias Point = (ms: Double, force: Float, edge: Float)
  private struct Shape {
    var taps: [Point]
    var tail: [Point]
    init(_ taps: [Point], _ tail: [Point] = []) {
      self.taps = taps
      self.tail = tail
    }
  }

  private var shape: Shape {
    switch self {
    case .hit(let kind, _):
      switch kind {
      case .body: // Shoulder contact, compression, a softer return of weight.
        return Shape([(0, 0.84, 0.53)], [
          (5, 0.31, 0.32), (19, 0.63, 0.17), (58, 0.14, 0.08),
          (85, 0.26, 0.16), (148, 0, 0.05),
        ])
      case .palm:
        return Shape([(0, 0.76, 0.81), (23, 0.46, 0.24)], [
          (28, 0.39, 0.23), (49, 0.31, 0.12), (104, 0, 0.06),
        ])
      case .stone: // Hard fracture over a slower, low rolling collapse.
        return Shape([(0, 0.9, 0.72), (26, 0.57, 0.95)], [
          (30, 0.54, 0.35), (52, 0.72, 0.10), (94, 0.27, 0.06),
          (117, 0.45, 0.24), (166, 0.11, 0.08), (182, 0.2, 0.32), (236, 0, 0.05),
        ])
      case .rake:
        return Shape([(0, 0.60, 0.99), (19, 0.48, 0.89), (43, 0.37, 0.77)], [
          (46, 0.24, 0.68), (62, 0.18, 0.42), (94, 0, 0.22),
        ])
      case .blade:
        return Shape([(0, 0.83, 1)], [
          (4, 0.48, 0.91), (31, 0.35, 0.49), (53, 0.23, 0.18), (93, 0, 0.1),
        ])
      case .point:
        return Shape([(0, 0.68, 1), (34, 0.22, 0.57)])
      case .jaws:
        return Shape([(0, 0.64, 0.94), (29, 0.77, 0.5)], [
          (32, 0.42, 0.33), (63, 0.24, 0.15), (100, 0.46, 0.2), (162, 0, 0.08),
        ])
      case .pressure:
        return Shape([(0, 0.44, 0.29)], [
          (6, 0.13, 0.11), (48, 0.42, 0.18), (82, 0.26, 0.37),
          (126, 0.53, 0.47), (151, 0.32, 0.24), (217, 0, 0.08),
        ])
      case .jet:
        return Shape([(0, 0.69, 0.66)], [
          (4, 0.41, 0.3), (43, 0.29, 0.39), (77, 0.48, 0.33),
          (113, 0.37, 0.46), (154, 0.22, 0.54), (203, 0, 0.61),
        ])
      case .spark:
        return Shape([(0, 0.39, 0.95)], [(4, 0.18, 0.79), (16, 0.23, 0.47), (44, 0, 0.19)])
      case .seed:
        return Shape([(0, 0.45, 0.73), (24, 0.17, 0.33)])
      case .lowKick:
        return Shape([(0, 0.64, 0.39)], [(5, 0.29, 0.26), (26, 0.45, 0.08), (98, 0, 0.06)])
      }
    case .throwBall: // Finger release, spin slips away from the palm.
      return Shape([(0, 0.48, 0.79)], [
        (4, 0.22, 0.21), (21, 0.36, 0.41), (45, 0.17, 0.56),
        (63, 0.22, 0.7), (116, 0, 0.92),
      ])
    case .open:
      return Shape([(0, 0.65, 0.44), (32, 0.45, 0.93)], [
        (36, 0.27, 0.57), (64, 0.17, 0.69), (112, 0, 0.88),
      ])
    case .drawIn:
      return Shape([], [
        (0, 0, 0.09), (69, 0.16, 0.14), (135, 0.09, 0.21), (205, 0.24, 0.32),
        (262, 0.13, 0.43), (343, 0.35, 0.54), (411, 0.29, 0.68), (487, 0, 0.84),
      ])
    case .shut:
      return Shape([(0, 0.51, 0.92), (26, 0.32, 0.38)])
    case .bounce(let bounce):
      let gain = 1 - 0.21 * Float(bounce.rawValue)
      return Shape([(0, 0.57 * gain, 0.48 + 0.07 * Float(bounce.rawValue))], [
        (5, 0.21 * gain, 0.2), (16, 0.31 * gain, 0.09), (26 + 56 * Double(gain), 0, 0.06),
      ])
    case .shake:
      return Shape([(0, 0.4, 0.67)], [
        (5, 0.18, 0.28), (41, 0.08, 0.09), (118, 0.22, 0.21), (202, 0, 0.41),
      ])
    case .rockBack:
      return Shape([(0, 0.27, 0.42)], [(5, 0.15, 0.28), (24, 0.1, 0.11), (68, 0, 0.07)])
    case .caught: // Pin seats, latch takes the load, casing comes to rest.
      return Shape([(0, 0.54, 1), (52, 0.79, 0.53)], [
        (58, 0.31, 0.26), (83, 0.47, 0.16), (146, 0.14, 0.09), (218, 0, 0.06),
      ])
    case .breakFree:
      return Shape([(0, 0.88, 0.93), (22, 0.59, 0.78), (61, 0.36, 0.64)], [
        (65, 0.35, 0.47), (85, 0.44, 0.28), (134, 0.15, 0.16),
        (162, 0.22, 0.38), (224, 0, 0.55),
      ])
    case .menu(.move): return Shape([(0, 0.21, 0.76)])
    case .menu(.confirm): return Shape([(0, 0.32, 0.42), (38, 0.17, 0.83)])
    case .menu(.back): return Shape([(0, 0.25, 0.19)])
    }
  }

  // One restrained pulse for the essential edges. No residual motion or
  // rolling texture in Reduce Motion, including on the UIKit fallback path.
  var reducedForce: Float? {
    switch self {
    case .hit(.spark, _), .hit(.seed, _), .hit(.lowKick, _), .drawIn, .rockBack,
      .bounce(.second), .bounce(.third), .bounce(.last): return nil
    case .hit, .caught: return 0.36
    case .breakFree: return 0.28
    case .menu(.move): return 0.13
    case .menu: return 0.19
    default: return 0.23
    }
  }

  enum Fallback: Equatable {
    case selection, soft(Float), rigid(Float)
  }

  func fallback(reduced: Bool) -> Fallback? {
    if reduced { return reducedForce.map(Fallback.soft) }
    if self == .menu(.move) { return .selection }
    if self == .caught { return .soft(0.79) }
    guard let tap = shape.taps.first else { return nil }
    return tap.edge > 0.6 ? .rigid(tap.force) : .soft(tap.force)
  }

  func pattern(reduced: Bool) throws -> CHHapticPattern? {
    let design: Shape
    var gain: Float = 1
    if reduced {
      guard let force = reducedForce else { return nil }
      design = Shape([(0, force, self == .caught ? 0.58 : self == .breakFree ? 0.2 : 0.38)])
    } else {
      design = shape
      if case .hit(_, true) = self { gain = 1.18 }
    }
    func parameters(_ force: Float, _ edge: Float) -> [CHHapticEventParameter] {
      [.init(parameterID: .hapticIntensity, value: force),
       .init(parameterID: .hapticSharpness, value: edge)]
    }
    var events = design.taps.map {
      CHHapticEvent(eventType: .hapticTransient, parameters: parameters(min(1, $0.force * gain), $0.edge),
                    relativeTime: $0.ms / 1000)
    }
    var curves = [CHHapticParameterCurve]()
    if let first = design.tail.first, let end = design.tail.last {
      let start = first.ms / 1000
      events.append(CHHapticEvent(eventType: .hapticContinuous, parameters: parameters(1, 0.5),
                                  relativeTime: start, duration: (end.ms - first.ms) / 1000))
      // Intensity multiplies the event level. Sharpness is an additive offset.
      func curve(_ id: CHHapticDynamicParameter.ID, _ value: (Point) -> Float) -> CHHapticParameterCurve {
        CHHapticParameterCurve(parameterID: id, controlPoints: design.tail.map {
          .init(relativeTime: ($0.ms - first.ms) / 1000, value: value($0))
        }, relativeTime: start)
      }
      curves = [curve(.hapticIntensityControl) { min(1, $0.force * gain) },
                curve(.hapticSharpnessControl) { $0.edge - 0.5 }]
    }
    return try CHHapticPattern(events: events, parameterCurves: curves)
  }
}

extension Tactile {
  // Only the live recovery shot has a contact. Its impact already includes
  // the delayed enemy tackle and palm. These remaining offsets follow the
  // victim's first recoil in MoveSlash, MoveCounter, MoveVolley, etc.
  struct Hit {
    let move: String
    var impact: Float
    var age: Float = 0
    var performanceAge: Float = 0
    var knockout = false

    func signal(since previous: Hit?, steps: Int) -> Signal? {
      let start = previous?.move == move ? previous?.impact : nil
      let lower = max(impact - Float(steps), start ?? -.infinity)
      func crossed(_ mark: Float) -> Bool { lower < mark && mark <= impact }
      func land(_ kind: Strike, at mark: Float = 0) -> Signal? {
        crossed(mark) ? .hit(kind, knockout: knockout) : nil
      }
      func ease(_ t: Float, _ a: Float, _ b: Float) -> Float {
        let u = max(0, min(1, (t - a) / (b - a)))
        return u * u * (3 - 2 * u)
      }
      switch move {
      case "pound": return land(.palm)
      case "rock tomb", "rock throw": return land(.stone)
      case "scratch", "cut":
        let cut = move == "cut"
        let load = ease(performanceAge, cut ? 70 : 94, cut ? 146 : 171) * (1 - ease(age, 217, 262))
        let reach = (cut ? 6 : Float(10)) * (1 - load)
        return land(cut ? .blade : .rake, at: reach + (cut ? 3 : 2))
      case "peck":
        let ready = ease(age, 26, 73) * (1 - ease(age, 225, 263))
        return land(.point, at: 4 + (7 * (1 - ready)).rounded())
      case "poison sting": return land(.point, at: 7)
      case "bite": return land(.jaws, at: 4)
      case "bide": return land(.body, at: 8)
      case "double kick":
        if knockout { return land(.body, at: 7) }
        return crossed(7) ? .hit(.lowKick) : land(.body, at: 19)
      case "ember":
        return crossed(2) || crossed(6) ? .hit(.spark) : land(.point, at: 10)
      case "bullet seed":
        let first = min(5, max(54, (age / 6).rounded(.up) * 6) - age)
        return crossed(first) || crossed(first + 6) ? .hit(.seed) : land(.palm, at: first + 12)
      case "water gun": return land(.jet, at: 2)
      case "mud-slap": return land(.palm, at: 3)
      case "gust", "absorb", "confusion": return land(.pressure)
      default: return land(.body)
      }
    }
  }

  struct Frame {
    enum Ball: Equatable { case ready, flying(tutorial: Bool) }
    let tick: Int
    var hit: Hit?
    var release: Int?
    var opponent: Int?
    var ball: Ball?
    var menu: (mode: Int32, cursor: Int32)?
  }

  struct Timeline {
    private var last: Frame?
    private var flight: (origin: Int, code: Int)?
    private var page: (mode: Int32, tick: Int)?

    // No multi-second timers. Read the controller argument once on Capture's
    // validated transition. Joining a throw late cannot manufacture a result.
    mutating func sample(_ f: Frame, throwCode: () -> Int? = { nil }) -> Signal? {
      guard f.tick != last?.tick else { return nil }
      defer {
        last = f
        if let menu = f.menu, menu.cursor >= 0 { page = (menu.mode, f.tick) }
      }
      guard let old = last, f.tick > old.tick, f.tick - old.tick <= 4 else {
        flight = nil
        page = nil
        return nil
      }
      let steps = f.tick - old.tick
      if f.hit != nil || f.ball != nil || f.release != nil || f.opponent != nil { page = nil }
      if case .flying(let tutorial) = f.ball {
        if f.ball != old.ball {
          flight = nil
          if old.ball == .ready, steps == 1, let code = throwCode(), (0...4).contains(code) {
            flight = (f.tick + (tutorial ? 25 : 0), code)
          }
          return nil
        }
        guard let flight else { return nil }
        let t = f.tick - flight.origin
        for age in (t - steps + 1)...t {
          if let signal = Self.capture(age: age, code: flight.code) { return signal }
        }
        return nil
      }
      flight = nil
      if let signal = f.hit?.signal(since: old.hit, steps: steps) { return signal }
      func crossed(_ time: Int?, _ previous: Int?, _ mark: Int) -> Bool {
        guard let time, time >= mark, time - mark < steps else { return false }
        return (previous ?? -1) < mark
      }
      if crossed(f.release, old.release, 30) || crossed(f.opponent, old.opponent, 0) {
        return .throwBall
      }
      if crossed(f.release, old.release, 52) || crossed(f.opponent, old.opponent, 32) {
        return .open
      }
      guard let b = f.menu, b.cursor >= 0 else { return nil }
      if let a = old.menu, a.cursor >= 0, a.mode == b.mode {
        return a.cursor != b.cursor ? .menu(.move) : nil
      }
      // Fight -> moves and B -> Fight spend about eight ticks without
      // a cursor during DMA (Tools/battleReader.c). Bridge only the page
      // transition. Never compare cursor positions across that gap.
      guard let page, f.tick - page.tick <= 12 else { return nil }
      switch (page.mode, b.mode) {
      case (1, 2), (4, 5): return .menu(.confirm)
      case (2, 1), (5, 4): return .menu(.back)
      default: return nil
      }
    }

    // Capture.swift uses the command-13 clock. The return swing peaks 14
    // frames after the outward one. The third shake still permits a break.
    private static func capture(age: Int, code: Int) -> Signal? {
      switch age {
      case 3: return .throwBall
      case 38: return .open
      case 48: return .drawIn
      case 84: return .shut
      case 107: return .bounce(.first)
      case 133: return .bounce(.second)
      case 155: return .bounce(.third)
      case 174: return .bounce(.last)
      case 352 where code == 4: return .caught
      case 206 + 59 * code where code < 4: return .breakFree
      default:
        guard age >= 213, (age - 213) / 59 < min(code, 3) else { return nil }
        switch (age - 213) % 59 {
        case 0: return .shake
        case 14: return .rockBack
        default: return nil
        }
      }
    }
  }

  // Target times are host seconds (CADisplayLink), never engine seconds.
  // Drop stale commands and coalesce fast cursor traversal. A menu tick
  // must not swallow a strike. The closest authored hits are four frames apart.
  struct Gate {
    private var last: (signal: Signal, time: TimeInterval)?

    mutating func admit(_ signal: Signal, at target: TimeInterval?, now: TimeInterval,
                        reduced: Bool) -> TimeInterval? {
      let time = target ?? now
      guard (-0.075...0.1).contains(time - now),
        !reduced || signal.reducedForce != nil else { return nil }
      if let last {
        let elapsed = time - last.time
        if elapsed < 0 || (signal == last.signal && elapsed < 0.03) { return nil }
        if case .menu = signal, elapsed < 0.072 { return nil }
      }
      last = (signal, time)
      return time
    }
  }
}

#if os(iOS)
  extension Tactile {
    func update(_ encounter: Encounter?, at targetTimestamp: TimeInterval? = nil) {
      guard enabled, let e = encounter, e.available, e.mode > 0 else {
        if observing { reset() }
        return
      }
      // An idle stop can fall between a long menu decision and an attack.
      // Rewarm during the approach, without repeatedly waking an idle menu.
      if !observing || (engine == nil && e.inBattle
        && (e.shot != nil || e.sending || e.duel.capture?.throwing == true))
      {
        observing = true
        prepare()
      }
      var f = Frame(tick: e.tick)
      if e.inBattle {
        if let shot = e.shot, shot.contact != nil, !shot.missed, !shot.status {
          f.hit = Hit(move: shot.move.rawValue, impact: shot.impact, age: shot.age,
                      performanceAge: shot.performanceAge, knockout: shot.knockout)
        }
        if e.sending { f.release = Int(e.throwTime) }
        f.opponent = e.foeThrow
        if let ball = e.duel.capture {
          f.ball = ball.throwing ? .flying(tutorial: ball.wally) : .ready
        }
      }
      // The HUD already acknowledges a tap. Skip its synthetic path
      // across the grid and the tutorial's demonstration cursor.
      if e.intent == nil, e.duel.lesson == nil, e.mode != 3 || (e.duel.active && e.duel.choices) {
        f.menu = (e.mode, e.cursor)
      }
      let signal = timeline.sample(f) {
        var frame = BattleFrame()
        if let lesson = e.duel.lesson { frame = lesson.battle }
        else if !battleRead(&frame) { return nil }
        let player = frame.battlers.0
        return player.command == BattleThrowBall ? Int(player.argument) : nil
      }
      if let signal { play(signal, at: targetTimestamp) }
    }

    // The constructor itself can take longer than an entire display frame.
    // Keep using UIKit for cold edges, never queue them for late playback.
    func prepare() {
      guard enabled, engine == nil, !preparing, supported,
        UIApplication.shared.applicationState == .active, CACurrentMediaTime() >= retryAfter
      else { return }
      preparing = true
      let token = generation
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let next = try? CHHapticEngine()
        DispatchQueue.main.async { [weak self] in
          guard let self, self.generation == token else { return }
          self.preparing = false
          guard self.enabled, UIApplication.shared.applicationState == .active else { return }
          guard let next else {
            self.retire(failed: true)
            return
          }
          self.start(next, token: token)
        }
      }
    }

    private func start(_ next: CHHapticEngine, token: Int) {
      next.playsHapticsOnly = true
      next.isAutoShutdownEnabled = true
      engine = next
      let invalidate: @Sendable () -> Void = { [weak self] in
        Task { @MainActor in
          guard let self, self.generation == token else { return }
          self.retire()
        }
      }
      next.stoppedHandler = { @Sendable _ in invalidate() }
      next.resetHandler = invalidate
      next.start { @Sendable [weak self] error in
        let success = error == nil
        Task { @MainActor in
          guard let self, self.generation == token else { return }
          if success { self.running = true } else { self.retire(failed: true) }
        }
      }
    }

    func play(_ signal: Signal, at targetTimestamp: TimeInterval? = nil) {
      let reduced = UIAccessibility.isReduceMotionEnabled
      guard enabled, UIApplication.shared.applicationState == .active,
        let time = gate.admit(signal, at: targetTimestamp, now: CACurrentMediaTime(), reduced: reduced)
      else { return }
      if running, let engine {
        do {
          let player: CHHapticPatternPlayer
          if let existing = players[signal] { player = existing }
          else {
            guard let pattern = try signal.pattern(reduced: reduced) else { return }
            player = try engine.makePlayer(with: pattern)
            players[signal] = player
          }
          let lead = time - CACurrentMediaTime()
          try player.start(atTime: lead > 0 ? engine.currentTime + lead : CHHapticTimeImmediate)
          return
        } catch { retire(failed: true) }
      }
      switch signal.fallback(reduced: reduced) {
      case .selection: selection.selectionChanged()
      case .soft(let force): soft.impactOccurred(intensity: CGFloat(force))
      case .rigid(let force): rigid.impactOccurred(intensity: CGFloat(force))
      case nil: break
      }
      prepare()
    }

    @objc private func cancelPatterns() {
      for player in players.values { try? player.cancel() }
      players.removeAll()
    }

    private func retire(failed: Bool = false) {
      generation &+= 1
      preparing = false
      running = false
      cancelPatterns()
      engine?.stop(completionHandler: nil)
      engine = nil
      if failed { retryAfter = CACurrentMediaTime() + 2 }
    }

    @objc func reset() {
      timeline = Timeline()
      gate = Gate()
      observing = false
      retire()
    }
  }
#endif
