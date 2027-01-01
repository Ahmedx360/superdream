# Using superdream

The superdream foundation is an open-source emulator platform. You can build on it commercially under MIT. Game enhancements have their own terms. Each license covers only the material its authors can license.

| What you use | Terms for original work |
| --- | --- |
| App shell, purple hardware artwork, library, settings, controls, emulator interface and package framework | [MIT](LICENSE) |
| Shared Metal renderer, shaders, animation infrastructure, SDK, pack format, general build tools and documentation | [MIT](LICENSE) |
| Grove, including the Sunseed cartridge source, generated sample and optional garden graphics | [MIT](ios/Packages/Grove/LICENSE) |
| Emerald implementation, game-specific generators, scripted creative work and optional GLB importer in `ios/Import/GLB` | [PolyForm Noncommercial 1.0.0](ios/Packages/Emerald/LICENSE) |
| Original Emerald graphics and other creative data that the creators authorize for distribution | [CC BY-NC 4.0](assets/Emerald/LICENSE) |
| Name, logo and official app icon | [Reserved](TRADEMARKS.md) |
| Other people's software and materials | [Their own terms](THIRD_PARTY_NOTICES.md) |

## What you can do

- **Build it yourself.** Use your own cartridge. Local base graphics and optional personal layers remain separate from app source. You can modify the original enhancement for your own noncommercial use.
- **Build a commercial emulator.** Use the MIT platform and sample, retain the notices and choose independent branding. Meet the terms of the emulator dependencies separately. You can sell your own independently created enhancements and choose their licenses.
- **Share a noncommercial fork.** Carry the applicable notices and licenses, credit artwork, identify your changes, use your own branding and obtain rights for everything else you include. The code and art licenses define their own permitted uses. A zero price alone does not settle that question.
- **Use our enhancement commercially.** For uses outside the public grants, get separate permission from the relevant rights holders. This includes bundling the enhancement with a paid app.

## Where the boundary falls

The application can statically link an enhancement. The code portion includes cartridge interpretation, tailored interactions and menus, battle direction, move timing, cutscenes, authored construction and scenery scripts, game-specific effects and shaders, and character-specific rigging code. Moving any of this code into a generator, generated source file or library does not change the grant. The same terms cover game-specific authoring tools.

The downloadable portion includes original models, textures, materials, animation curves, rig data, painting and compiled environment data. The pack notice identifies its scope. An asset exported by a generator may have different terms from the program that generated it. Generated program code retains the terms of any creative implementation it incorporates. A registry that only wires up the platform API does not relicense the linked modules.

The [file licenses](FILE_LICENSES.json) record the terms for original contributions by path. The most specific path wins. The release export records a license and digest for each member. License texts and third-party notices travel with the files they describe. Preserve the actual upstream notices on mixed-origin files. [Contributing](CONTRIBUTING.md) explains the separate permission needed for new enhancement work.

## Pass on the terms

[PolyForm Noncommercial](https://polyformproject.org/licenses/noncommercial/1.0.0) covers the game-specific software. Include its terms or its URL and the following notice when distributing it.

Required Notice: Copyright 2026 Anshu Chimala and the superdream enhancement contributors. Licensed under PolyForm Noncommercial 1.0.0.

For [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/legalcode.en) material, retain supplied credit, the license and source links, the warranty disclaimer and modification history. Note your changes. Do not impose additional restrictions or technological measures that prevent exercise of the granted rights.

No permission is granted in an underlying game, its characters, names, trademarks, art, dialogue, music, original map data, commercial cartridges, user files or private overlays. A compatibility reference or an available file supplies no such permission. Treat rights in derivative work separately. Distribution of any part we do not own remains subject to its actual rights holders.
