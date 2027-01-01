# Console: an unofficial Android port of superdream's Classic mode

Plays GB, GBC and GBA games with superdream's handheld artwork. Android 10 or later.
Independent name and icon, as [TRADEMARKS.md](../TRADEMARKS.md) asks.

**Get the APK:** Actions → Android → latest run → `Console-apk`.

**Signing:** without secrets each run signs with a new key, so you must uninstall before installing
a newer build (export your saves first). To keep one key, add the repository secrets
`ANDROID_KEYSTORE_BASE64` (`base64 -w0 console.jks`) and `ANDROID_KEYSTORE_PASSWORD`.
The key alias is `console`.

Not ported: Emerald 3D graphics, menus and battles, graphics packs, model import, in-app updates,
the foldable "book" layout, shelf animations and screen-edge glow.
