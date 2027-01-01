import Foundation
import Metal
import simd

// A take is a move filmed as a short scene: its own cuts, acting, effects and
// screen graphics, on a time line that is laid out before the first frame.
//
// The cartridge decides when the blow lands and how long the health bar runs.
// Both lengths are known in advance, so a take plans around them. Its clock
// then runs at the speed of the display. Nothing is stretched, held back or
// hurried on the way, apart from a trim too small to see.

typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>

/// The clock of a take, in display frames (60 a second).
struct Cue {
  /// Frames from the announcement to the blow. Fixed when the take begins.
  let lead: Float
  /// Frames since the announcement. Never stops, never turns back.
  fileprivate(set) var t: Float = 0
  /// Frames since the blow. Negative before it, and then equal to `t - lead`.
  fileprivate(set) var hit: Float
  /// Frames from the blow until the health bar comes to rest. Known at the blow.
  fileprivate(set) var drop: Float = 90
  /// Frames from the blow to the end of the take.
  fileprivate(set) var end: Float = 110
  fileprivate(set) var landed = false
  fileprivate(set) var knockout = false
  /// Frames since the cartridge let the target faint, negative before. The banners
  /// of the hit come between the end of the bar and this.
  fileprivate(set) var fall: Float = -1
  /// The share of its health that the target loses, 0 to 1.
  fileprivate(set) var power: Float = 0.5
  /// This side has already shown this move with this creature in this fight. Then there
  /// is no cut-in and no lettering: straight to the strongest shots.
  fileprivate(set) var again = false
  /// Show the full title only on the first use in this fight.
  var cutIn: Bool { !again }

  init(lead: Float) {
    self.lead = lead
    hit = -lead
  }
  /// 0 at the announcement, 1 at the blow.
  var progress: Float { min(1, t / max(1, lead)) }
  /// Frames since the health bar came to rest, negative before.
  var rest: Float { hit - drop }

  // Eased steps on each of the three clocks.
  func open(_ a: Float, _ b: Float) -> Float { smooth(t, a, b) }
  func blow(_ a: Float, _ b: Float) -> Float { smooth(hit, a, b) }
  func after(_ a: Float, _ b: Float) -> Float { smooth(rest, a, b) }
}

/// Where a shot, a pose or an effect begins.
enum Mark {
  case open(Float)  // frames after the announcement
  case blow(Float)  // frames after the blow, negative for before it
  case rest(Float)  // frames after the health bar has stopped
  func at(_ c: Cue) -> Float {
    switch self {
    case .open(let f): return f - c.lead
    case .blow(let f): return f
    case .rest(let f): return c.landed ? c.drop + f : .infinity
    }
  }
}

enum Role { case user, target }

/// The two fighters where they really stand, in world tiles. Everything a take
/// draws is placed in this space and is not moved again.
struct Court {
  var user = V3(8.96, 0, 15.78), target = V3(11.04, 0, 14.22)  // feet
  var userTop: Float = 1.3, targetTop: Float = 1.3             // height of the crown
  var userFront: Float = 0.6, targetFront: Float = 0.6         // belly to middle of the body
  var userSpecies: Int32 = 0, targetSpecies: Int32 = 0
  var side: Float = 1       // 1 when the player attacks
  var aspect: Float = 1.4   // width over height of the picture
  // Measured on the installed costume. The pins are posed by the
  // current skeleton at draw time, after the take has shaped it.
  var userBody: BattleStage.Body?
  var targetBody: BattleStage.Body?
  var ground = BattleGround.meadow

  /// From the user to the target.
  var forward: V3 { let d = target - user; return normalize(V3(d.x, 0, d.z)) }
  /// Towards the side the battle is always watched from. Keep the lens there.
  var near: V3 { V3(0.6, 0, 0.8) }
  var up: V3 { V3(0, 1, 0) }
  var gap: Float { length(V2(target.x - user.x, target.z - user.z)) }
  /// 0 on a wide picture, 1 on an upright one.
  var tall: Float { 1 - smooth(aspect, 0.75, 1.15) }

  /// `v` is near, up, forward, in tiles from the feet of one of the two.
  func from(_ role: Role, _ v: V3) -> V3 {
    (role == .user ? user : target) + near * v.x + up * v.y + forward * v.z
  }
  /// A point between them: 0 the user, 1 the target.
  func along(_ s: Float, _ v: V3 = .zero) -> V3 {
    user + (target - user) * s + near * v.x + up * v.y + forward * v.z
  }
}

/// One moment of the camera. `fov` is the full vertical angle in degrees.
struct Lens {
  var eye, look: V3
  var fov: Float = 34
  var roll: Float = 0
  /// Tiles of shake. Only for blows, and let it die within half a second.
  var shake: Float = 0
}

/// A shot runs until the next one begins. With `ease` 0 it is a hard cut.
struct Shot {
  let start: Mark
  var ease: Float = 0
  let lens: (Cue, Court) -> Lens
  init(_ start: Mark, ease: Float = 0, _ lens: @escaping (Cue, Court) -> Lens) {
    (self.start, self.ease, self.lens) = (start, ease, lens)
  }
}

/// What a body does. Moves are in tiles and radians, from standing on its mark.
struct Act {
  var offset = V3.zero       // near, up, forward (forward of the attack, for both)
  var pitch: Float = 0       // forward over its own feet
  var turn: Float = 0        // away from the opponent, towards the near side
  var bank: Float = 0
  var squash: Float = 0      // 0.2 is a deep crouch
  var stretch: Float = 0
  var flash: Float = 0
  var scale: Float = 1
  /// Which part of the creature's own skeleton performance to show.
  var body = Body.idle
  enum Body {
    case idle
    /// Its performance as the user of this move. 0 to 200 winds up and is
    /// fully loaded at 200. From the blow on give `impact` 0 to 37 as well.
    case attack(Float, impact: Float? = nil, own: Float? = nil)
    /// Its performance as the one who is hit. 9 to 14 is the worst of the pain,
    /// 37 stands again.
    case hurt(Float)
    case faint(Float)  // the fall, 12 to 90
    /// Handed to the skeleton as it is, in `BattleBeat.own`, for a rig that has a
    /// performance of its own for this move.
    case own(Float)
  }
}

/// Everything the screen itself does, as plain numbers for this frame.
struct Screen {
  var flash = V4.zero                 // rgb, amount. Covers the picture
  var two: Float = 0                  // impact frame: the picture in two inks. 1 is on
  var dark = V3(0.02, 0.01, 0.05), light = V3(1, 0.96, 0.88)
  var lines: Float = 0                // speed lines from the rim, 0 to 1
  var linesFrom: V3?                  // world point they run away from, else the middle
  var linesTint = V3(1, 1, 1)
  var vignette: Float = 0
  var tint = V4.zero                  // rgb, amount. Multiplied over the picture
  var bars: Float = 0                 // cinema bars, share of the height
  var wet: Float = 0                  // drops running down the glass
  /// The cut-in: the creature alone on a streaking ground. 1 is on.
  var backdrop: Float = 0
  /// Waves of pressed air. They bend the picture, creatures stand in front of them.
  var pulses = [Pulse]()
  var solo = Role.user
  /// Whether anybody but the two fighters is there, such as the trainer.
  var cast = true
  /// How much of the battle's own camera is in the lens: 1 is all of it. A shot that
  /// starts and ends at 1 glides out of the fight and back without a cut.
  var home: Float = 0
  var ground = (V3(0.42, 0.10, 0.07), V3(0.09, 0.03, 0.10)), streak = V3(1, 0.62, 0.38)
  var slant: Float = 0.2, rush: Float = 1
  /// The name of the move in giant slanted letters. 0 to 1 slams in, 1 to 2 leaves.
  var title: Float = 0
  var titleTint = V3(1, 0.85, 0.35)
  /// Health labels and buttons. Hidden unless the shot leaves room for them.
  var labels: Float = 0
  /// For arenas that answer to a move: the arena's shader gets it as dojo.yz
  /// (onsen), or its second value as dojo.z (league).
  var scene = V2.zero
}

/// One lamp for the whole scene: arena, floor and both bodies.
struct Lamp {
  var at: V3
  var color = V3(1, 0.5, 0.2)
  var radius: Float = 3
  var strength: Float = 1
  /// What is left of the daylight. Below one the lamp stands out.
  var ambient: Float = 1
}

protocol Take {
  /// Long cartridge animations may announce a move well before impact.
  var maximumLead: Float { get }
  init()
  /// The whole camera track, first shot first.
  func shots(_ cue: Cue, _ court: Court) -> [Shot]
  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act
  func screen(_ cue: Cue, _ court: Court) -> Screen
  func lamp(_ cue: Cue, _ court: Court) -> Lamp?
  /// Strokes and small meshes. `ink.vertices` is drawn as it is, in world tiles.
  func draw(_ ink: inout BattleInk, _ cue: Cue, _ court: Court, _ view: TakeView)
  /// Optional: a surface with shaders of its own.
  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface?
}
extension Take {
  var maximumLead: Float { 320 }
  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act {
    role == .user ? Acting.cast(cue) : Acting.hurt(cue, court)
  }
  func screen(_ cue: Cue, _ court: Court) -> Screen { Screen() }
  func lamp(_ cue: Cue, _ court: Court) -> Lamp? { nil }
  func draw(_ ink: inout BattleInk, _ cue: Cue, _ court: Court, _ view: TakeView) {}
  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? { nil }
}

/// A wave of pressed air in the arena, as Growl throws it, at any size: a ring
/// that faces `facing`, or a dome when that is zero. At most eight are drawn.
struct Pulse {
  var at: V3, radius: Float
  var facing = V3.zero
  /// Depth of one wave in tiles, how many follow each other, and their distance.
  var width: Float = 0.5, rings = 1, gap: Float = 0.6
  /// 1 bends the picture by about a third of `width`.
  var power: Float = 1
  /// Colour of the rim, and how strongly it is lit. 0 is pure glass.
  var tint = V3(1, 0.93, 0.80), rim: Float = 1

  /// One that starts at `age` 0, runs out to `reach` tiles and is gone after `life`
  /// frames. Nil before and after, so that it can be added with `compactMap` or `+=`.
  static func burst(
    _ at: V3, age: Float, reach: Float, life: Float, facing: V3 = .zero, width: Float? = nil, rings: Int = 2,
    power: Float = 1, tint: V3 = V3(1, 0.93, 0.80), rim: Float = 1
  ) -> Pulse? {
    guard age >= 0, age < life else { return nil }
    let u = age / life
    // Bursts out, then coasts.
    let r = reach * (1 - pow(1 - u, 3)), fade = min(1, age / 2 + 0.4) * (1 - u) * (1 - u * u)
    let w = width ?? max(0.2, 0.22 * reach)
    return Pulse(at: at, radius: r, facing: facing, width: w * (0.45 + 0.55 * u), rings: rings, gap: w * 1.25,
                 power: power * fade, tint: tint, rim: rim * fade)
  }
  /// The other way round: air drawn in to `at` before a blow.
  static func gather(_ at: V3, left: Float, reach: Float, life: Float, facing: V3 = .zero, power: Float = 0.7,
                     tint: V3 = V3(1, 0.93, 0.80)) -> Pulse? {
    guard left > 0, left < life else { return nil }
    let u = left / life
    return Pulse(at: at, radius: reach * u * u, facing: facing, width: 0.22 * reach, rings: 2, gap: 0.3 * reach,
                 power: -power * sin(.pi * (1 - u)), tint: tint, rim: 0.6 * power * (1 - u) * smooth(left, 0, 3))
  }
}

/// What effects may need to know about the picture and the bodies.
struct TakeView {
  var eye = V3.zero, look = V3.zero
  var clip = matrix_identity_float4x4
  /// Where the bodies are now, after acting.
  var user = Pose(position: .zero, yaw: 0), target = Pose(position: .zero, yaw: 0)
  /// Their posed skeletons, in the creature's own space.
  var userBones = [simd_float4x4](), targetBones = [simd_float4x4]()
  /// The view of the shadow map, and the display's own frame count.
  var sun = matrix_identity_float4x4
  var tick: Float = 0
  var toEye: V3 { normalize(eye - look) }

  /// Transform an already skinned point into the scene.
  func userWorldPoint(_ point: V3) -> V3 {
    let turn =
      simd_quatf(angle: user.yaw, axis: V3(0, 1, 0))
      * simd_quatf(angle: user.tilt, axis: V3(1, 0, 0))
    return V3(user.position.x, user.lift, user.position.y) + turn.act(point * user.scale)
  }
}

/// Drawn after the creatures in the same pass: bgra8Unorm_srgb, depth32Float.
/// Set every state you need. Keep the pipelines, this lives as long as the app.
protocol TakeSurface: AnyObject {
  func encode(_ e: MTLRenderCommandEncoder, _ cue: Cue, _ court: Court, _ view: TakeView)
  /// Whether it bends the picture behind it. Then `finish` runs once the scene is done.
  var refracts: Bool { get }
  /// The finished scene (alpha is the creatures' matte) and its depth. Draw back into `picture`.
  func finish(_ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture, _ cue: Cue, _ court: Court, _ view: TakeView)
}
extension TakeSurface {
  var refracts: Bool { false }
  func finish(_ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture, _ cue: Cue, _ court: Court, _ view: TakeView) {}
}

/// The moves that are staged. Everything else keeps its old performance.
enum Takes {
  static func make(_ move: BattleBeat.Move) -> Take? {
    switch move {
    case .outrage: return TakeFire.available(dragon: true) ? OutrageTake() : nil
    case .surf: return SurfTake()
    case .shadowBall: return ShadowBallTake()
    case .blizzard: return BlizzardTake()
    case .eruption: return EruptionTake()
    case .voltTackle: return VoltTackleTake()
    case .hyperBeam: return HyperBeamTake()
    case .blastBurn: return TakeFire.available(dragon: false) ? BlastBurnTake() : nil
    case .frenzyPlant: return FrenzyPlantTake()
    default: return nil
    }
  }
}

/// A running take.
struct TakeRun {
  /// What a creature's skeleton code should see. It knows only the old kind of beat.
  func beat(_ role: Role, _ act: Act) -> BattleBeat? {
    var b = BattleBeat(move: move, side: side, age: 200)
    b.staged = true
    switch act.body {
    case .idle: return nil
    case .attack(let age, let impact, let own): (b.age, b.contact, b.own) = (age, impact, own)
    case .hurt(let impact):
      if impact >= 0 { b.contact = impact }
    case .faint(let n): (b.contact, b.knockout) = (n, true)
    case .own(let n): (b.own, b.rest) = (n, cue.rest)
    }
    return b
  }
  /// For whoever only asks whether an attack is running.
  var shadow: BattleBeat {
    var b = BattleBeat(move: move, side: side, age: min(200, cue.t * 6))
    b.staged = true
    b.knockout = cue.knockout
    return b
  }
  let move: BattleBeat.Move, side: Float, script: Int32
  let take: Take
  private(set) var cue: Cue
  private var speed: Float = 1
  private(set) var over = false

  init(_ move: BattleBeat.Move, _ take: Take, side: Float, script: Int32, due: Float, again: Bool = false) {
    (self.move, self.take, self.side, self.script) = (move, take, side, script)
    cue = Cue(lead: max(24, due.rounded()))
    cue.again = again
  }

  /// Before the blow. `due` is the cartridge's own count down to it.
  mutating func step(due: Float) {
    guard !cue.landed else { return }
    // The plan is right to a few frames. Spread the rest over the whole wait.
    let left = max(1, cue.lead - cue.t)
    let goal = due < 1 ? 1 : min(1.15, max(0.87, left / due))
    speed += (goal - speed) * 0.08
    // Never pass the blow before the cartridge does.
    cue.t = min(cue.t + speed, max(cue.t, cue.lead - 0.6))
    cue.hit = cue.t - cue.lead
  }
  /// The cartridge's blow. `drain` is the length of the bar's run in frames.
  mutating func strike(damage: Int32, health: Int32, full: Int32, drain: Float) {
    cue.landed = true
    cue.t = cue.lead
    cue.hit = 0
    cue.knockout = damage >= health
    cue.power = min(1, Float(damage) / Float(max(1, full)))
    cue.drop = drain
    cue.end = drain + (cue.knockout ? 74 : 26)
  }
  mutating func settle() {
    guard cue.landed else { return }
    cue.t += 1
    cue.hit += 1
    if cue.fall >= 0 { cue.fall += 1 }
    if cue.knockout ? cue.fall >= 74 || cue.rest > 420 : cue.hit >= cue.end { over = true }
  }
  /// The cartridge's faint.
  mutating func faint() {
    if cue.knockout, cue.fall < 0 { cue.fall = 0 }
  }
  mutating func stop() { over = true }

  func lens(_ court: Court) -> Lens {
    let shots = take.shots(cue, court)
    let now = cue.hit
    guard let i = shots.lastIndex(where: { $0.start.at(cue) <= now }) ?? shots.indices.first else {
      return Lens(eye: court.along(0.5, V3(6, 3, 0)), look: court.along(0.5, V3(0, 0.6, 0)))
    }
    var lens = shots[i].lens(cue, court)
    let u = (now - shots[i].start.at(cue)) / max(1, shots[i].ease)
    if i > 0, shots[i].ease > 0, u < 1 {
      let old = shots[i - 1].lens(cue, court)
      let k = u * u * u * (u * (6 * u - 15) + 10)
      lens.eye = old.eye + (lens.eye - old.eye) * k
      lens.look = old.look + (lens.look - old.look) * k
      lens.fov = old.fov + (lens.fov - old.fov) * k
      lens.roll = old.roll + (lens.roll - old.roll) * k
    }
    if lens.shake > 0 {
      // Two slow turns of unequal length read as weight, noise reads as a fault.
      let t = cue.t
      lens.look += V3(sin(t * 1.31), 0.8 * sin(t * 1.73 + 1), sin(t * 1.13 + 2)) * (0.55 * lens.shake)
      lens.roll += 0.12 * lens.shake * sin(t * 1.47)
    }
    lens.eye.y = max(0.10, lens.eye.y)
    return lens
  }
}
