# Sunseed Grove

Tap or drag to guide the bee to each flower. Use the cube button to inspect the surface normals on the same meshes, then the sun button to restore the lit scene.

## Run with no cartridge

From the full source checkout, export only Grove and generate its Xcode project in a new directory.

```sh
python3 ios/Console/build.py --packages Grove --export .local/sunseed/ios
python3 .local/sunseed/ios/Console/build.py
open .local/sunseed/ios/superdream.xcodeproj
```

If you already have an exported source tree that includes Grove, run `python3 ios/Console/build.py --packages Grove` at its root and open `ios/superdream.xcodeproj`.

Choose **GroveDemo** and run on an iPhone simulator. This target needs Xcode, the Metal toolchain and XcodeGen. It links the same MetalCore and Meadow modules as the enhanced console. Swift builds the geometry in memory and drives the camera, joint poses and grass contacts. The demo owns a tiny local simulation and has no emulator, external art or shell dependency.

## Run as a cartridge

```sh
python3 ios/Packages/Grove/fixture.py .local/sunseed-fixture
```

The script uses Xcode's ARM assembler to build the original Sunseed program and a separate palette pack. The destination mirrors a fresh simulator container under `Library/Application Support`. The cartridge omits a boot logo and targets mGBA. In Classic, steer the bee with the D-pad. The cartridge draws a pixel-art meadow, animated sprites and a score. The enhanced package reads two reserved color accents from the emulated picture and renders the same flight in 3D. See [pack instructions](../../Tools/PACKS.md) for creating a base and personal overlay.

The **superdream** scheme requires the normal console core build. When a Sunseed cartridge and its matching pack are installed, the adapter drives mGBA with physical key masks and reads the two markers back from its framebuffer. The demo and cartridge share the same controller and rendering code. Replacing the external palette requires a matching content hash and style version.

## Sharing the example

The source, generated sample and generated artwork are provided under [MIT](LICENSE). Keep the copyright and permission notice with the game. Running `./setup sample` from the project root places the license next to the generated files. The graphics pack also embeds [the credit and license](rights.json).
