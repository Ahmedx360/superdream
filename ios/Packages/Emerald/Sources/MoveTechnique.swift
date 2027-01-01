import simd

extension BattleBeat.Move {
  // Ticks between the cartridge confirming a hit and the skin arriving.
  // Keep the live performance and the stage's one-time reach probe aligned.
  var contactLead: Float {
    switch self {
    case .firePunch, .icePunch, .thunderPunch, .drillPeck, .rollingKick, .metalClaw, .hyperFang,
      .clamp, .jumpKick, .slam, .boneClub, .needleArm, .takeDown, .rage, .thief, .covet, .lick,
      .smellingSalt, .endeavor, .knockOff:
      return 4
    case .blazeKick, .dynamicPunch, .hornDrill, .megaPunch, .crossChop, .poisonFang, .crabhammer,
      .hiJumpKick, .submission, .dizzyPunch, .thrash, .skullBash, .returnHit, .frustration,
      .constrict, .reversal, .revenge:
      return 5
    case .meteorMash, .superpower, .megahorn, .megaKick, .superFang, .guillotine, .bounce,
      .seismicToss, .skyAttack, .bodySlam:
      return 6
    default: return 3
    }
  }
}

extension BattleBeat {
  // Cartridge announcement-to-result spans from the journey tape. Give each
  // effect a quiet tail so the next line of text can enter cleanly.
  var statusDuration: Float {
    switch move {
    case .metronome: return 86
    case .naturePower: return 68
    case .assist: return 76
    case .mindReader, .foresight, .lockOn, .odorSleuth: return 236
    case .razorWind where razorGathering: return 150
    case .doomDesire: return 144
    case .tailWhip: return 132  // Pose window, independent of the stat-result page.
    case .cottonSpore: return 364
    case .smokescreen: return 207
    case .whirlwind: return 215
    case .disable: return 207
    case .poisonGas: return 239
    case .spiderWeb: return 364
    case .leechSeed: return 364
    case .stunSpore: return 215
    case .spikes: return 207
    case .stringShot: return 364
    case .mudSport: return 292
    case .withdraw, .acidArmor, .ironDefense: return 239
    case .harden, .defenseCurl, .howl, .toxic: return 239
    case .poisonPowder: return 239
    case .flash: return 236
    case .willOWisp: return 252
    case .charge, .tailGlow: return 248
    case .curse: return 276
    case .teleport, .minimize, .splash, .batonPass: return 236
    case .doubleTeam, .agility: return 236
    case .aromatherapy: return 268
    case .synthesis: return 256
    case .healBell: return 268
    case .refresh, .haze, .recycle, .camouflage: return 236
    case .morningSun: return 256
    case .moonlight, .wish: return 268
    case .sandAttack, .block: return 207
    default: return 215
    }
  }

  var techniqueForce: Float? {
    switch move {
    case .mimic, .mirrorMove, .transform, .sketch: return missed ? 0 : impressionQuillForce
    case .trick, .rolePlay, .snatch: return 0
    case .metronome, .naturePower, .assist: return missed ? 0 : borrowedCallForce
    case .glare, .scaryFace, .meanLook: return stillGazeForce
    case .lovelyKiss, .sweetKiss, .charm, .fakeTears: return coquetryVoice
    case .mindReader, .foresight, .lockOn, .odorSleuth: return 0
    case .swagger, .encore, .torment, .flatter: return stagecraftVoice
    case .memento: return missed ? 0 : mementoBreath
    case .teeterDance: return missed ? 0 : teeterAccent
    case .safeguard, .magicCoat, .barrier: return missed ? 0 : palisadeForce
    case .mist, .haze, .waterSport: return missed ? 0 : squallForce
    case .withdraw, .acidArmor, .ironDefense, .sharpen: return missed ? 0 : carapaceForce
    case .softboiled, .milkDrink, .slackOff, .wish: return missed ? 0 : respiteForce
    case .teleport, .minimize, .splash, .batonPass: return missed ? 0 : transitForce
    case .disable, .poisonGas, .spiderWeb: return shackleCast
    case .leechSeed, .stunSpore, .spikes: return thicketForce
    case .poisonPowder, .sleepPowder, .spore: return pollenRelease
    case .kinesis, .nightmare, .spite: return crookedForce
    case .conversion, .conversion2, .psychUp, .camouflage, .recycle:
      return missed ? 0 : adaptationForce
    case .followMe, .helpingHand, .bellyDrum, .tailGlow: return missed ? 0 : attentionForce
    case .destinyBond, .grudge, .imprison: return missed ? 0 : pactForce
    case .growth, .ingrain, .synthesis, .aromatherapy: return rootingForce
    case .doomDesire: return doomCasting ? timeline.envelope(.announce, 37, 54, 58, 84) : 0
    case .sing, .grassWhistle, .hyperVoice, .metalSound: return cadenceBreath
    case .harden, .defenseCurl: return timeline.envelope(.announce, 22, 73, 152, 222)
    case .howl: return timeline.envelope(.announce, 45, 82, 161, 218)
    case .sweetScent: return timeline.envelope(.announce, 48, 79, 92, 149)
    case .featherDance: return timeline.envelope(.announce, 44, 66, 84, 120)
    case .tickle: return timeline.envelope(.announce, 44, 74, 139, 183)
    case .whirlwind: return timeline.envelope(.announce, 53, 74, 96, 141)
    case .smokescreen: return timeline.envelope(.announce, 47, 60, 73, 104)
    case .cottonSpore: return timeline.envelope(.announce, 51, 78, 108, 151)
    case .stringShot: return timeline.envelope(.announce, 48, 80, 193, 259)
    case .sandAttack, .block: return timeline.envelope(.announce, 20, 72, 90, 138)
    case .rockTomb: return smooth(performanceAge, 54, 107) * (1 - smooth(performanceAge, 219, 294))
    case .rockThrow: return smooth(performanceAge, 28, 75) * (1 - smooth(performanceAge, 112, 177))
    case .mudSport: return timeline.envelope(.announce, 29, 92, 114, 178)
    default: return nil
    }
  }

  var techniquePressure: Float? {
    switch move {
    case .disable, .poisonGas, .spiderWeb: return shackleHold
    case .leechSeed, .stunSpore, .spikes: return thicketPressure
    case .poisonPowder, .sleepPowder, .spore: return pollenResponse
    case .kinesis, .nightmare, .spite: return crookedPressure
    case .mimic, .mirrorMove, .transform, .sketch: return 0
    case .trick, .rolePlay, .snatch: return 0
    case .metronome, .naturePower, .assist: return 0
    case .glare, .scaryFace, .meanLook: return stillGazePressure
    case .lovelyKiss, .sweetKiss, .charm, .fakeTears: return coquetryResponse
    case .mindReader, .foresight, .lockOn, .odorSleuth: return 0
    case .swagger, .encore, .torment, .flatter: return stagecraftResponse
    case .memento: return mementoWeight
    case .teeterDance: return teeterStumble
    case .sweetScent: return featherfallLands ? timeline.envelope(.announce, 98, 132, 153, 205) : 0
    case .featherDance:
      return featherfallLands ? timeline.envelope(.announce, 114, 155, 170, 211) : 0
    case .tickle: return featherfallLands ? timeline.envelope(.announce, 76, 89, 146, 186) : 0
    case .razorWind: return 0
    case .safeguard, .magicCoat, .barrier: return 0
    case .mist, .haze, .waterSport: return 0
    case .withdraw, .acidArmor, .ironDefense, .sharpen: return 0
    case .softboiled, .milkDrink, .slackOff, .wish: return 0
    case .teleport, .minimize, .splash, .batonPass: return 0
    case .conversion, .conversion2, .psychUp, .camouflage, .recycle: return 0
    case .followMe, .helpingHand, .bellyDrum, .tailGlow: return 0
    case .destinyBond, .grudge, .imprison: return 0
    case .growth, .ingrain, .synthesis, .aromatherapy: return 0
    case .doomDesire: return 0
    case .sing, .grassWhistle, .hyperVoice, .metalSound: return cadenceResponse
    case .harden, .defenseCurl, .howl, .mudSport: return 0
    case .whirlwind, .smokescreen, .cottonSpore: return windbornePressure
    case .stringShot: return timeline.envelope(.announce, 108, 162, 252, 336)
    case .sandAttack: return timeline.envelope(.announce, 88, 116, 145, 192)
    case .block: return timeline.envelope(.announce, 68, 89, 120, 182)
    case .rockTomb: return smooth(performanceAge, 109, 162) * (1 - smooth(performanceAge, 236, 291))
    default: return nil
    }
  }

  var dash: Float {
    if move == .quickAttack && !missed {
      return smooth(performanceAge, 104, 143) * (1 - smooth(impact, 1, 24))
    }
    return smooth(performanceAge, 84, 131) * (1 - smooth(impact, 7, 28))
  }

  // Local x is across the lane, local y is forward. All four directions
  // share the same footwork, including the receiver's final fall.
  func applyStrike(_ p: inout Pose, _ offset: Pose, _ forward: V2, _ casting: Bool, _ h: Float) {
    p.position += forward * offset.position.y + V2(-forward.y, forward.x) * offset.position.x
    p.yaw += offset.yaw
    p.tilt += offset.tilt
    p.action += offset.action
    p.lift += offset.lift
    p.flash += offset.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 29, 58)
      p.lift += smooth(h, 30, 75) * 0.57
      p.scale *= 1 - smooth(h, 47, 75)
    }
  }

  func applyTechnique(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    if move == .hornAttack || move == .hornDrill || move == .drillPeck || move == .megahorn {
      poseHorn(&p, forward: forward, casting: casting)
      return true
    }
    if move == .megaPunch || move == .megaKick || move == .rollingKick {
      poseMega(&p, forward: forward, casting: casting)
      return true
    }
    if move == .slash || move == .metalClaw || move == .crossChop {
      poseRend(&p, forward: forward, casting: casting)
      return true
    }
    if move == .hyperFang || move == .superFang || move == .poisonFang {
      poseCanine(&p, forward: forward, casting: casting)
      return true
    }
    if move == .viceGrip || move == .guillotine || move == .clamp || move == .crabhammer {
      posePincer(&p, forward: forward, casting: casting)
      return true
    }
    if move == .jumpKick || move == .hiJumpKick || move == .bounce {
      poseJump(&p, forward: forward, casting: casting)
      return true
    }
    if move == .slam || move == .submission || move == .seismicToss {
      poseToss(&p, forward: forward, casting: casting)
      return true
    }
    if move == .boneClub || move == .dizzyPunch || move == .needleArm {
      poseImplement(&p, forward: forward, casting: casting)
      return true
    }
    if move == .takeDown || move == .thrash || move == .rage || move == .skullBash {
      poseDrive(&p, forward: forward, casting: casting)
      return true
    }
    if move == .thief || move == .returnHit || move == .frustration || move == .covet {
      poseAffection(&p, forward: forward, casting: casting)
      return true
    }
    if move == .lick || move == .constrict || move == .smellingSalt {
      poseSense(&p, forward: forward, casting: casting)
      return true
    }
    if move == .struggle || move == .reversal || move == .revenge || move == .endeavor {
      poseComeback(&p, forward: forward, casting: casting)
      return true
    }
    if move == .dynamicPunch || move == .superpower {
      poseBreaker(&p, forward: forward, casting: casting)
      return true
    }
    if move == .blazeKick {
      let cue = BlazeKick(self)
      applyStrike(&p, casting ? cue.attacker : cue.victim, forward, casting, cue.h)
      return true
    }
    if move == .meteorMash {
      let cue = MeteorMash(self)
      applyStrike(&p, casting ? cue.attacker : cue.victim, forward, casting, cue.h)
      return true
    }
    if move == .firePunch || move == .icePunch || move == .thunderPunch {
      poseKnuckles(&p, forward: forward, casting: casting)
      return true
    }
    if move == .machPunch || move == .extremeSpeed || move == .voltTackle {
      poseVelocity(&p, forward: forward, casting: casting)
      return true
    }
    if !casting {
      switch move {
      case .defenseCurl, .harden, .howl, .mudSport: return true
      case .stringShot, .sandAttack, .block:
        let bind = pressure
        let resist = sin(age * 0.14) * bind
        p.tilt = (move == .stringShot ? 0.13 : -0.19) * bind + 0.04 * resist
        p.position += forward * ((move == .stringShot ? 0.16 : -0.14) * bind)
        p.action.x = 0.18 * bind
        p.yaw += 0.11 * resist
        return true
      case .rockTomb:
        // Pin the victim inside the crater instead of pushing through a rock.
        let strike = timeline.envelope(.hit, 0, 4, 7, 23)
        let recover = timeline.envelope(.hit, 9, 19, 20, 37)
        p.tilt = -0.19 * pressure + 0.27 * strike - 0.11 * recover
        p.lift = 0.097 * recover
        p.action.x = 0.14 * pressure + 0.25 * strike
        p.flash = 0.31 * strike
        if knockout {
          p.flash += smooth(impact, 30, 59)
          p.lift += 0.35 * smooth(impact, 27, 70)
          p.scale *= 1 - smooth(impact, 46, 76)
        }
        return true
      default: return false
      }
    }
    switch move {
    case .harden:
      // Brace through compression alone. Leave the footwork to the rig.
      p.action.x = 0.25 * force
      p.flash = missed ? 0 : 0.10 * timeline.envelope(.announce, 111, 120, 124, 145)
    case .defenseCurl:
      p.tilt = force * 0.45
      p.action.x = 0.25 * force
      p.yaw += smooth(age, 46, 164) * 2 * .pi
      p.lift = 0.13 * force
      p.flash = 0.28 * timeline.envelope(.announce, 102, 120, 123, 149)
    case .howl:
      // One inhale, lift and settle. The canine rigs already carry the
      // smaller catches in the voice. Keep the feet planted underneath.
      let breath = timeline.envelope(.announce, 10, 40, 48, 72)
      let call = timeline.envelope(.announce, 52, 86, 144, 197)
      p.tilt = 0.13 * breath - 0.19 * call
      p.action.x = 0.13 * breath
      p.action.y = 0.85 * call
    case .sandAttack, .mudSport:
      let toss = move == .mudSport ? smooth(age, 63, 116) : smooth(age, 42, 89)
      p.tilt = (0.31 - 0.48 * toss) * force
      p.yaw += (0.72 - 1.43 * toss) * force
      p.lift = 0.11 * sin(toss * .pi)
      p.position += forward * (0.17 * force)
    case .block, .stringShot:
      p.tilt = (0.14 + 0.033 * sin(age * 0.117)) * force
      p.position += forward * (0.16 * force)
      p.action.y = 0.55 * force
    case .rockTomb, .rockThrow:
      let heave =
        move == .rockTomb ? smooth(performanceAge, 106, 149) : smooth(performanceAge, 70, 109)
      p.tilt = (-0.21 + 0.39 * heave) * force
      p.lift = 0.10 * sin(.pi * heave)
      p.position += forward * (0.09 * heave * force)
      p.action.x = 0.19 * force
    case .quickAttack:
      let t = performanceAge
      let coil = missed
        ? smooth(t, 17, 63) * (1 - smooth(t, 79, 101))
        : smooth(t, 34, 98) * (1 - smooth(t, 102, 117)) * (1 - smooth(impact, 0, 6))
      p.position += forward * (1.73 * dash - 0.13 * coil)
      p.tilt = 0.23 * coil + 0.19 * dash
      p.action.x = 0.26 * coil
      // Skim out, then drop the shoulder without replaying the outbound arc backwards.
      let skim = missed ? Float(1) : 1 - smooth(impact, 0, 5)
      p.lift = (0.12 + 0.18 * skim * sin(dash * .pi)) * dash
    default: return false
    }
    return true
  }
}

extension BattleInk {
  mutating func technique(
    _ beat: BattleBeat, root: V, target: V, view: V,
    right: V, vertical: V, axis: V, gazeEye: V? = nil
  ) -> Bool {
    switch beat.move {
    case .disable: disableLids(beat, target, view, right, vertical)
    case .spiderWeb: spiderLoom(beat, root, target, axis, view, right)
    case .kinesis: bentSight(beat, root, target, axis, right, vertical)
    case .nightmare: sleepWeight(beat, root, target, axis, right, vertical)
    case .spite: grudgePull(beat, root, target, axis, right, vertical)
    case .mimic, .mirrorMove, .transform, .sketch:
      drawImpressionQuill(beat, root, target, axis, view, right, vertical)
    case .trick: pocketTrickInk(beat, root, target, axis, right, vertical)
    case .rolePlay: understudyInk(beat, root, target, axis, right, vertical)
    case .snatch: sleeveSnatchInk(beat, root, axis)
    case .metronome: drawCountingHand(beat, root, axis, view, right, vertical)
    case .naturePower: drawGroundIntake(beat, root, axis, view)
    case .assist: drawAnsweringPaws(beat, root, axis, view, right, vertical)
    case .glare:
      if let gazeEye { inkGlare(beat, gazeEye, target, axis, view, right, vertical) }
    case .scaryFace:
      if let gazeEye { inkScaryFace(beat, gazeEye, root, axis, view, right, vertical) }
    case .meanLook: inkMeanLook(beat, target, axis, view, right, vertical)
    case .lovelyKiss, .sweetKiss, .charm, .fakeTears:
      drawCoquetry(beat, root, target, axis, right, vertical)
    case .mindReader:
      if let gazeEye { mindReaderThread(beat, gazeEye, target, axis, view) }
    case .swagger: swaggerTemper(beat.age, root, target, axis, right, vertical)
    case .encore: encoreClaps(beat.age, root, axis, right, vertical)
    case .torment: tormentVise(beat.age, root, target, axis, right, vertical)
    case .flatter: flatterLaurel(beat.age, root, target, axis, right, vertical)
    case .memento: inkMemento(beat, root, target, axis)
    case .teeterDance: inkTeeterDance(beat, root, target, axis)
    case .mirrorCoat, .extrasensory:
      eonRefraction(beat, root, target, axis, view)
    case .zapCannon, .hiddenPower, .secretPower:
      drawAuraFold(beat, root, target, axis, view)
    case .payDay, .present, .eggBomb: coinParcelInk(beat, root, target, axis, right, vertical)
    case .sweetScent: sweetScentTrail(beat, root, target, axis, view)
    case .featherDance: featherDanceFlight(beat, root, target, axis, view)
    case .tickle: tickleFingers(beat, root, target, axis, view)
    case .whirlwind: crosswindCurl(beat, root, target, axis)
    case .cottonSpore: cottonDrift(beat, root, target, axis)
    case .razorWind: windShear(beat, root, target, axis)
    case .petalDance: petalTurn(beat, root, target, axis)
    case .silverWind: scaleFan(beat, root, target, axis, view)
    case .doubleSlap: crossSlap(beat, target, axis, view)
    case .cometPunch: cometDrive(beat, root, target, axis, view)
    case .beatUp: packCall(beat, root, target, axis, view)
    case .furyAttack, .twineedle, .pinMissile, .spikeCannon:
      skyJavelin(beat, root, target, axis, view)
    case .growth, .ingrain, .synthesis, .aromatherapy:
      rooting(beat, root, axis, right, vertical)
    case .tripleKick: pivotKickInk(beat, target, axis, view)
    case .icicleSpear: spearCastInk(beat, root, target, axis, view)
    case .mudShot: castMudShot(beat, root, target, axis, view)
    case .sandTomb: windSandTomb(beat, root, target, axis)
    case .leechSeed: plantLeechSeed(beat, root, target, axis, right, vertical)
    case .stunSpore: siftStunSpore(beat, root, target, axis, right, vertical)
    case .spikes: scatterSpikes(beat, root, target, axis)
    case .leechLife: drawLeechLife(beat, root, target, axis, view, right, vertical)
    case .fissure: drawGreatRift(beat, target, axis)
    case .ancientPower: drawMegalith(beat, root, target, axis, view)
    case .bubble: bubbleBreaths(beat, root, target, axis, right, vertical)
    case .octazooka: octazookaSlug(beat, root, target, axis, view)
    case .acid: acidSling(beat, root, target, axis, view)
    case .powderSnow: rimePowder(beat, root, target, axis, view)
    case .poisonPowder: poisonSweep(beat, root, target, axis, right, vertical)
    case .sleepPowder: sleepLoft(beat, root, target, axis, right, vertical)
    case .spore: sporeStamp(beat, root, target, axis, right, vertical)
    case .icyWind: rimeWind(beat, root, target, axis)
    case .iceBall: rimeWheel(beat, root, axis, view)
    case .auroraBeam: auroraBeam(beat, root, target, axis, view)
    case .triAttack: triAttack(beat, root, target, axis, view, right, vertical)
    case .signalBeam: signalBeam(beat, root, target, axis, view, right, vertical)
    case .heatWave: heatWave(beat, root, target, axis, view)
    case .nightShade, .dreamEater, .doomDesire:
      nightfall(beat, root, target, axis, view, right, vertical)
    case .sing, .grassWhistle, .hyperVoice, .metalSound:
      cadence(beat, root, target, axis, view)
    case .barrage, .bonemerang, .boneRush, .rockBlast:
      drawTumbler(beat, root, target, axis, view)
    case .rockTomb, .rockThrow:
      stone(beat, root, target, axis, view)
    case .defenseCurl, .block:
      shell(beat, root, target, axis, right, vertical)
    case .stringShot:
      silk(beat, root, target, axis, view)
    case .sandAttack, .mudSport:
      earth(beat, root, target, axis, right, vertical)
    case .quickAttack:
      quick(beat, root, target, axis, view)
    case .dynamicPunch, .superpower:
      breaker(beat, root, target, axis, view)
    case .struggle, .reversal, .revenge, .endeavor:
      comeback(beat, root, target, axis, view)
    case .constrict, .smellingSalt:
      sense(beat, root, target, axis, view)
    case .thief, .returnHit, .frustration, .covet:
      affection(beat, root, target, axis, view)
    case .takeDown, .thrash, .rage, .skullBash:
      drive(beat, root, target, axis, view)
    case .boneClub, .dizzyPunch, .needleArm:
      implement(beat, root, target, axis, view)
    case .slam, .submission, .seismicToss:
      toss(beat, root, target, axis, view)
    case .jumpKick, .hiJumpKick, .bounce:
      jump(beat, root, target, axis, view)
    case .viceGrip, .guillotine, .clamp, .crabhammer:
      pincer(beat, root, target, axis, view)
    case .hyperFang, .superFang, .poisonFang:
      canine(beat, root, target, axis, view)
    case .slash, .metalClaw, .crossChop:
      rend(beat, root, target, axis, view)
    case .megaPunch, .megaKick, .rollingKick:
      mega(beat, root, target, axis, view)
    case .hornAttack, .hornDrill, .drillPeck, .megahorn:
      hornRush(beat, root, target, axis, view)
    case .firePunch, .icePunch, .thunderPunch:
      knuckles(beat, root, target, axis, view)
    case .machPunch, .extremeSpeed, .voltTackle:
      velocity(beat, root, target, axis, view)
    default: return false
    }
    return true
  }
}
