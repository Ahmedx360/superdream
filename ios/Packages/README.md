# Adding a game to superdream

You can add a new look to any GBA or GBC game. The app runs the original ROM in Classic. For enhanced graphics, the app needs a package that understands the game and a separate download with its artwork. Players can replace individual models locally.

Start with [Grove](Grove/README.md). It is a small homebrew game with a normal cartridge display and an optional 3D presentation. It exercises the standard package API. Run `./setup sample` to generate its cartridge and art locally. Neither belongs in Git.

## What goes where

| Path | Owner |
| --- | --- |
| `ios/Platform/Core` | The only production code that talks to mGBA. Provides the driver and read-only observations. |
| `ios/Platform/Engine` | Session, save and data types shared by the console and games. |
| `ios/Console/Library` | Shared library, cartridge carousel and controls for the handheld. |
| `ios/Rendering/MetalCore` | Reusable graphics infrastructure. |
| `ios/Rendering/Meadow` | One rendering style shared by two games. A new style belongs beside it. |
| `ios/Import/GLB` | Optional on-device reader for binary glTF meshes, images and skeletons. |
| `ios/Packages/<Game>` | Recognition, controller, state interpretation, menus, scene construction and game-specific animation or shaders. |
| `ios/Generated` | Local registry, icon and display settings. Regenerate with `ios/Console/build.py`. |
| `ios/Reference` and `ios/Pilot` | Historical tools and comparisons. Excluded from every console export. |

## Add a package

1. Create `ios/Packages/MyGame/` with a distinct Swift module name. Start with `{"style":"Meadow","entry":"MyGamePackage"}` in `package.json`.
2. In `Package.swift`, implement [GamePackage](../Console/Package.swift). Supply the digest of a supported cartridge revision, label, content validator and controller factory. Keep save recovery and session teardown working just as in [Grove](Grove/Package.swift).
3. Put the game code under `Sources/` and list each file by basename in `Sources.txt`. Include C headers and shaders. To use a bridging header, set `bridge` to its name. A separate `support` array can list package-root Swift files needed by offline tools as well as the game.
4. Consume public platform types and the selected renderer. Read game state via the observation API. Keep game-specific addresses, scene names, menu states and drawing rules in the package. Never import a sibling game. Keep game data external and validate it against the exact revision. A missing or disabled pack must leave Classic usable.
5. Generate a standalone test project with `python3 -B ios/Console/build.py --packages MyGame`. Run the game with no pack, a base pack and a matching personal overlay. Run `python3 -B ios/Console/build.py --classic` to check the base app. Restore the normal project with `python3 -B ios/Console/build.py`.

The generator discovers each package by its manifest at build time. The only per-game Swift imports in the app target come from the generated registry. Installing art never adds executable code.

## Accept player models

A package can opt in with `"modelImport":"glb"` in `package.json`. The build adds `ModelImport` and the Draco decoder only when a selected game asks for them. The Classic and Grove projects omit both. The reader retains its PolyForm Noncommercial terms. The Draco decoder has separate Apache 2.0 terms.

The console handles picking local files and repositories, reviewing matches, conversion progress and installing a personal pack. In your title, implement `GamePackage.personalArtwork` and `import ModelImport` in the files that decode GLBs. Use your game's own names, matching rules, skinning checks and animation previews. Keep the original files on the player's device. A model can decode successfully and still need a different rig. Report the movements it supports and leave the installed artwork in place for failures.

## Choose your terms

Use your own title, signing identity and artwork. You may distribute your original integration and content commercially under terms you choose. Preserve the platform's MIT notice and respect the separate terms of dependencies you distribute. The [branding guide](../../TRADEMARKS.md) explains how to give a fork its own identity.

1. Ship your implementation terms in `ios/Packages/MyGame/LICENSE`. If the art has different terms, keep its notices and original source inventory in a separate directory. Account for generated code, third-party inputs and any credits for modified work.
2. Start with the fields in [Grove's notice](Grove/rights.json). Supply your own license identifier, attribution, source, scope and notice. Follow the [pack guide](../Tools/PACKS.md) and use `--rights path/to/rights.json` on a base pack. Keep licensed content separate from player-supplied overlays. Never put a cartridge, credentials or a player's files in the repository.
3. List your new files in `FILE_LICENSES.json` with their source and license. Run `python3 -B tools/check_source.py` from the repository root to verify your changes. Choose terms for your game explicitly.
