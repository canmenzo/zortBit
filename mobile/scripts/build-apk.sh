#!/usr/bin/env bash
# Signed release APK: .scratch/dist/zortBit-android-v<version>.apk
# Signing comes from mobile/android/keystore.properties or the PULSE_KEYSTORE_* variables (see docs/mobile.md).
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
mobile="$root/mobile"
scratch="$root/.scratch"
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK.}"

if [ -z "${PULSE_KEYSTORE_FILE:-}" ] && [ ! -f "$mobile/android/keystore.properties" ]; then
  echo "No signing key: set PULSE_KEYSTORE_FILE and friends, or write mobile/android/keystore.properties." >&2
  exit 1
fi

# A synced copy without .git still builds, numbered by BUILD_NUMBER.
if [ -e "$root/.git" ]; then
  if [ -n "$(git -C "$root" status --porcelain)" ]; then
    echo "Refusing to build: the git tree is dirty. Commit or stash first." >&2
    exit 1
  fi
  B=$(git -C "$root" rev-list --count HEAD)
else
  B=${BUILD_NUMBER:-1}
fi
V=$(node -p "require(process.argv[1]).version" "$mobile/package.json")

pnpm=(pnpm)
command -v pnpm >/dev/null || pnpm=(npx --yes pnpm@11.17.0)

cd "$mobile"
"${pnpm[@]}" install --frozen-lockfile
"${pnpm[@]}" exec cap sync android

cd android
PULSE_VERSION_NAME="$V" PULSE_VERSION_CODE="$B" ./gradlew testDebugUnitTest assembleRelease

apk="$scratch/dist/zortBit-android-v$V.apk"
mkdir -p "$scratch/dist"
cp app/build/outputs/apk/release/app-release.apk "$apk"

apksigner="$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)apksigner"
"$apksigner" verify --print-certs "$apk" | grep -E "certificate (DN|SHA-256 digest):"
echo "Version:   $V ($B)"
echo "APK:       $apk"
shasum -a 256 "$apk"
