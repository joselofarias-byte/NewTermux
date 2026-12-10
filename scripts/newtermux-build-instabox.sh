#!/usr/bin/env bash
# NewTermux independent build (InstaBox x86_64 builder).
# Unsigned directRelease; permanent signing happens outside the sandbox.
set -Eeuo pipefail
umask 077
COMMIT="${1:?commit requerido}"
ROOT="$HOME/.local/share/jremote-build/newtermux"
SRC="$ROOT/sources/$COMMIT"
SDK="$HOME/.local/share/jremote-build/android-sdk"
export ANDROID_HOME="$SDK" ANDROID_SDK_ROOT="$SDK"
export GRADLE_USER_HOME="$HOME/.local/share/jremote-build/gradle"
export TERMUX_ABIS=arm64-v8a
export TERMUX_PACKAGE_VARIANT=apt-android-7
export TERMUX_SPLIT_APKS_FOR_RELEASE_BUILDS=1
export TERMUX_APP_VERSION_NAME=1.6.3-direct.1
export NEWTERMUX_VERSION_CODE=202612101
export TERMUX_APK_VERSION_TAG=newtermux-1.6.3-direct.1-direct
export NEWTERMUX_ALLOW_UNSIGNED_DIRECT_RELEASE=1
for java_home in /usr/lib/jvm/java-21-openjdk-amd64 /usr/lib/jvm/java-17-openjdk-amd64; do
  if [[ -x "$java_home/bin/java" ]]; then export JAVA_HOME="$java_home"; break; fi
done
export PATH="$JAVA_HOME/bin:$SDK/cmdline-tools/latest/bin:$SDK/platform-tools:$PATH"
test -f "$SRC/app/build.gradle" || { echo "Falta source $COMMIT"; exit 1; }
test "$(cat "$SRC/.source-commit")" = "$COMMIT" || { echo "Commit mismatch"; exit 1; }
if [[ ! -d "$SDK/ndk/29.0.14206865" ]]; then
  echo "FASE: instalar NDK 29.0.14206865"
  yes | sdkmanager --sdk_root="$SDK" --licenses >/dev/null || true
  sdkmanager --sdk_root="$SDK" "ndk;29.0.14206865"
fi
cd "$SRC"
echo "FASE: gradle assembleDirectRelease"
./gradlew :app:assembleDirectRelease --no-daemon
OUT="$ROOT/releases/$COMMIT"
mkdir -p "$OUT"
UNSIGNED="$(find app/build/outputs/apk/direct/release -maxdepth 1 -name '*arm64-v8a*.apk' -print -quit)"
test -n "$UNSIGNED" && test -f "$UNSIGNED"
ALIGNED="$OUT/NewTermux-1.6.3-direct-arm64-v8a-aligned-unsigned.apk"
"$SDK/build-tools/36.0.0/zipalign" -p -f 4 "$UNSIGNED" "$ALIGNED"
( cd "$OUT" && sha256sum "$(basename "$ALIGNED")" > SHA256SUMS )
echo "NT_BUILD_OK $ALIGNED"
sha256sum "$ALIGNED"
