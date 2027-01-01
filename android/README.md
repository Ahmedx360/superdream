# Console: an unofficial Android port of superdream's Classic mode

Plays GB, GBC and GBA games with superdream's handheld artwork. Android 10 or later.
Independent name and icon, as [TRADEMARKS.md](../TRADEMARKS.md) asks.

**Get the APK:** Actions → Android → latest run → `Console-apk`.

**Signing:** without secrets each run signs with a new key, so you must uninstall before installing
a newer build (export your saves first). To keep one key, add the repository secrets
`ANDROID_KEYSTORE_BASE64` (`base64 -w0 console.jks`) and `ANDROID_KEYSTORE_PASSWORD`.
The key alias is `console`.

## Android 3D preview (initial renderer port)

For a Pokémon Emerald ROM (SHA-1 revision `f3ae088181bf583e55daf962a92bb46f4f1d07b7`), the app checks the official signed graphics catalog while the library is open. First installs and daily updates download automatically only when the phone is on **unmetered Wi-Fi**. The download is bound to that Wi-Fi network and will stop rather than fall back to mobile data. Long-press the Emerald game and choose **Check GitHub for 3D graphics** to check and install manually; a manual download uses the current connection. The importer also supports selecting a local `.prismpack` file. After installation, choose **Preview 3D world** to open the Android OpenGL ES 3 scene preview. Drag to orbit and pinch to zoom.

Android verifies the catalog's Ed25519 signature, every release-part SHA-256, archive SHA-256, generation identity, and each expanded member SHA-256 before switching the active graphics generation. It supports the iOS `PRSMN001` and compact `SDREAM02` archive formats, including the Brotli frame encodings used in current multi-part releases. An interrupted or invalid update leaves the previous installed generation active.

The preview currently renders the static, non-skinned world chunks and their PNG textures using the iOS packed 20-byte vertex layout. This is an asset-download and renderer milestone, not full iOS enhancement parity. Live GBA map/player tracking, streaming terrain, animated/skinned characters, water/grass simulation, shadows, depth-of-field, scripted scenes, 3D menus and battles, and model import are not yet ported. The original emulator display and controls remain unchanged.
