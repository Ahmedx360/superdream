#!/bin/bash
# Build build/Console.apk with the Android SDK and NDK. Needs ANDROID_HOME, cmake, a JDK,
# and `pip install pillow pillow-heif`.
# Signing: KEYSTORE and KEYPASS (key alias "console"). Without them a throwaway key is made.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); cd "$HERE"
UP=$(cd .. && pwd); W=$HERE/build; DEPS=$W/deps; mkdir -p "$W/shim" "$DEPS"
NDK=${ANDROID_NDK_LATEST_HOME:-${ANDROID_NDK_HOME:?Set ANDROID_NDK_HOME}}
BIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
TOOLS=$(ls -d "${ANDROID_HOME:?Set ANDROID_HOME}"/build-tools/* | sort -V | tail -1)
JAR=$(ls -d "$ANDROID_HOME"/platforms/android-3[4-9]*/android.jar | sort -V | head -1)

# Keep the offline pack decoder and Ed25519 verifier available on Android 10+.
# Versions are fixed; Maven Central SHA-1 sidecars detect incomplete or altered transfers.
fetch_maven() {
  local path="$1" name="$2" url="https://repo.maven.apache.org/maven2/$1"
  curl -fsSL --retry 3 "$url" -o "$DEPS/$name"
  local expected
  expected=$(curl -fsSL --retry 3 "$url.sha1" | tr -d '[:space:]')
  echo "$expected  $DEPS/$name" | sha1sum -c -
}
fetch_maven "org/brotli/dec/0.1.2/dec-0.1.2.jar" "dec-0.1.2.jar"
fetch_maven "net/i2p/crypto/eddsa/0.3.0/eddsa-0.3.0.jar" "eddsa-0.3.0.jar"
JAVA_CP="$JAR:$DEPS/dec-0.1.2.jar:$DEPS/eddsa-0.3.0.jar"

if [ ! -d "$W/mgba-0.10.5" ]; then
  curl -fsSL https://codeload.github.com/mgba-emu/mgba/tar.gz/refs/tags/0.10.5 -o "$W/mgba.tgz"
  echo "91d6fbd32abcbdf030d58d3f562de25ebbc9d56040d513ff8e5c19bee9dacf14  $W/mgba.tgz" | sha256sum -c -
  tar -C "$W" -xzf "$W/mgba.tgz"
fi

rm -rf "$W/apk" "$W/classes"; mkdir -p "$W/classes"
for abi in arm64-v8a x86_64; do
  case $abi in arm64-v8a) triple=aarch64-linux-android29 ;; x86_64) triple=x86_64-linux-android29 ;; esac
  out=$W/mgba-$abi
  cmake -S "$W/mgba-0.10.5" -B "$out" -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI=$abi -DANDROID_PLATFORM=android-29 -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DHAVE_POPCOUNT32=OFF -DHAVE_CRC32=OFF -DHAVE_PTHREAD_SET_NAME_NP=OFF -DHAVE_SNPRINTF_L=OFF \
    -DLIBMGBA_ONLY=ON -DBUILD_STATIC=ON -DBUILD_SHARED=OFF -DCMAKE_BUILD_TYPE=Release
  cmake --build "$out" --target mgba -j"$(nproc)"
  mkdir -p "$W/apk/lib/$abi"
  defs=$(sed -n 's/^C_DEFINES = //p' "$out"/CMakeFiles/mgba.dir/flags.make)
  eval '"$BIN/$triple-clang"' -shared -fPIC -O2 -std=gnu11 $defs \
    -I'"$UP/ios/Platform/Core"' -I'"$W/mgba-0.10.5/include"' -I'"$out/include"' \
    jni/bridge.c jni/driver.c '"$out/libmgba.a"' -lm -Wl,--no-undefined -Wl,-z,max-page-size=16384 \
    -o '"$W/apk/lib/$abi/libconsole.so"'
  "$BIN/llvm-strip" "$W/apk/lib/$abi/libconsole.so"
done

# The sample game. Upstream's generator calls Apple's xcrun, so point it at the NDK's LLVM.
printf '#!/bin/sh\nt=$1; shift\nexec "%s/$t" "$@"\n' "$BIN" > "$W/shim/xcrun"; chmod +x "$W/shim/xcrun"
rm -rf "$W/sample"; PATH=$W/shim:$PATH python3 -I -B "$UP/ios/Packages/Grove/fixture.py" "$W/sample"
python3 -B tools/assets.py "$UP" "$(find "$W/sample" -name '*.gba')" "$W/mgba-0.10.5"

"$TOOLS/aapt2" compile --dir res -o "$W/res.zip"
"$TOOLS/aapt2" link -I "$JAR" --manifest AndroidManifest.xml -A assets -0 webp \
  --min-sdk-version 29 --target-sdk-version 34 -o "$W/base.apk" "$W/res.zip"
javac -nowarn --release 8 -cp "$JAVA_CP" -d "$W/classes" java/app/console/*.java
"$TOOLS/d8" --min-api 29 --lib "$JAR" --output "$W/apk" "$DEPS/dec-0.1.2.jar" "$DEPS/eddsa-0.3.0.jar" $(find "$W/classes" -name '*.class')
(cd "$W/apk" && zip -qr ../base.apk classes.dex lib)
rm -f "$W/aligned.apk" "$W/Console.apk"
"$TOOLS/zipalign" -p 4 "$W/base.apk" "$W/aligned.apk"
if [ -z "${KEYSTORE:-}" ]; then
  KEYSTORE=$W/throwaway.jks KEYPASS=throwaway
  rm -f "$KEYSTORE"
  keytool -genkeypair -keystore "$KEYSTORE" -storepass $KEYPASS -keypass $KEYPASS -alias console \
    -keyalg RSA -keysize 2048 -validity 10000 -dname CN=Console
fi
KEYPASS=$KEYPASS "$TOOLS/apksigner" sign --ks "$KEYSTORE" --ks-pass env:KEYPASS --out "$W/Console.apk" "$W/aligned.apk"
"$TOOLS/apksigner" verify "$W/Console.apk"
echo "Built $W/Console.apk"
