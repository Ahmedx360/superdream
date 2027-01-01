import simd

// The arrival of a rare-coloured battler, wild or sent out. The cartridge
// decides whether and when: its own star animation starts this one. The look
// itself is in the skin (RareSurface.h). Here is its clock.
struct RareArrival {
  // The light sets off as the cartridge makes its check, runs `sweep` frames from
  // tail to face, and is there when the cartridge's chime rings, `chime` frames in.
  static let wait: Float = 2, sweep: Float = 62, chime: Float = 61
  private var age: Float = -1  // frames since the check, -1 before it
  private var rare = false
  private var frame: UInt32 = 0
  private var owner: UInt32 = 0
  private var before = false
  private var height: Float = 1.12
  private var long = false  // a body the light has to travel along

  mutating func advance(_ b: BattleBattler, frame now: UInt32) {
    let mon = b.mon
    long = mon.species == 130
    let known = frame != 0 && owner == mon.personality && now &- frame <= 8
    rare = SpeciesAppearance.isShiny(personality: mon.personality, trainerID: mon.trainerID)
    if !rare {
      age = -1
    } else if b.sparkling, !before || !known {
      age = 0
      height = Capture.height(mon.species)
    } else if !known {
      // Its shiny texture is already visible. Wait for the cartridge to cue
      // the light. Duel also detects a fight resumed after the chime.
      age = -1
      height = Capture.height(mon.species)
    } else if age >= 0 {
      age += Float(now &- frame)
    }
    before = b.sparkling
    owner = mon.personality
    frame = now
  }

  /// A fight resumed at a menu: this battler was revealed long ago.
  mutating func settle(_ mon: BattleMon) {
    guard age < 0, SpeciesAppearance.isShiny(personality: mon.personality, trainerID: mon.trainerID)
    else { return }
    age = Self.wait + 600
  }

  /// How strongly the skin throws light on its surroundings.
  var glow: Float {
    let s = age - Self.wait
    let bang = s - Self.chime
    guard age >= 0, s > 0 else { return 0 }
    return 0.75 * smooth(s, 0, 40) * (1 - 0.8 * smooth(bang, 40, 150))
      + (bang > 0 ? 0.75 * smooth(bang, 0, 5) * exp(-bang * 0.03) : 0)
  }

  /// Frames since the light set off, below zero in the hush before it.
  var since: Float? { rare && age >= 0 && age < Self.wait + 240 ? age - Self.wait : nil }
  /// The world dims for the light, and the day comes back as it leaves the face.
  var hush: (dark: Float, flash: Float) {
    guard let s = since else { return (0, 0) }
    let bang = s - Self.chime
    return (
      0.9 * smooth(s, 0, 30) * (1 - smooth(bang, 6, 80)),
      bang > 0 ? smooth(bang, 0, 5) * exp(-bang * 0.06) : 0
    )
  }
  /// For the shader: below 1 until the reveal, then one plus the seconds since.
  var shine: (clock: Float, tall: Float, long: Bool)? {
    guard rare else { return nil }
    let t = age - Self.wait
    return (age < 0 || t < 0 ? 0.5 : 1 + min(900, t / 60), height, long)
  }
}
