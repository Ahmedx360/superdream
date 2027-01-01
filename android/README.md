# Console: an unofficial Android port of superdream's Classic mode

Plays GB, GBC and GBA games with superdream's handheld artwork. Android 10 or later.
Independent name and icon, as [TRADEMARKS.md](../TRADEMARKS.md) asks.

**Get the APK:** Actions → Android → latest run → `Console-apk`.

**Signing:** without secrets each run signs with a new key, so you must uninstall before installing
a newer build (export your saves first). To keep one key, add the repository secrets
`ANDROID_KEYSTORE_BASE64` (`base64 -w0 console.jks`) and `ANDROID_KEYSTORE_PASSWORD`.
The key alias is `console`.

## Android 3D preview (initial renderer port)

For an Emerald ROM (SHA-1 revision `f3ae088181bf583e55daf962a92bb46f4f1d07b7`), long-press its library entry and choose **Import 3D graphics pack**. Select an uncompressed iOS `.prismpack` base archive. After the importer verifies its generation and every member SHA-256, choose **Preview 3D world** to open the Android OpenGL ES 3 scene preview. Drag to orbit and pinch to zoom.

The preview currently renders the static, non-skinned world chunks and their PNG textures using the iOS packed 20-byte vertex layout. It is a renderer/asset-pipeline milestone, not full iOS enhancement parity. Compact `SDREAM02` packs, live GBA map/player tracking, streaming terrain, animated/skinned characters, water/grass simulation, shadows, depth-of-field, scripted scenes, 3D menus and battles, model import and in-app graphics updates are not yet ported. The original emulator display and controls remain unchanged.
