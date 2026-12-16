#!/usr/bin/env bash
# Unsigned Release IPA for re-signing and sideloading: .scratch/dist/zortBit-ios-v<version>-unsigned.ipa
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
mobile="$root/mobile"
scratch="$root/.scratch"
dd="$scratch/dd"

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
"${pnpm[@]}" exec cap sync ios

xcodebuild -resolvePackageDependencies -project ios/App/App.xcodeproj -scheme App -derivedDataPath "$dd"
xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Release -sdk iphoneos \
  -destination generic/platform=iOS -derivedDataPath "$dd" \
  MARKETING_VERSION="$V" CURRENT_PROJECT_VERSION="$B" CODE_SIGNING_ALLOWED=NO build

app="$dd/Build/Products/Release-iphoneos/App.app"
appex="$app/PlugIns/ZortBitWidgets.appex"
plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist"; }
fail() { echo "Bad build: $*" >&2; exit 1; }
[ -f "$appex/Info.plist" ] || fail "no widget extension at $appex"
[ "$(plist "$appex" CFBundleIdentifier)" = "$(plist "$app" CFBundleIdentifier).widgets" ] || fail "widget bundle id is not the app's plus .widgets"
for b in "$app" "$appex"; do
  [ "$(plist "$b" CFBundleShortVersionString)" = "$V" ] && [ "$(plist "$b" CFBundleVersion)" = "$B" ] || fail "$(basename "$b") is not version $V ($B)"
done

stage=$(mktemp -d "$scratch/ipa.XXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/Payload"
ditto "$app" "$stage/Payload/App.app"

ipa="$scratch/dist/zortBit-ios-v$V-unsigned.ipa"
mkdir -p "$scratch/dist"
rm -f "$ipa"
(cd "$stage" && zip -qry "$ipa" Payload)

echo "Bundle id: $(plist "$app" CFBundleIdentifier), widgets $(plist "$appex" CFBundleIdentifier)"
echo "Version:   $(plist "$app" CFBundleShortVersionString) ($(plist "$app" CFBundleVersion)), widgets $(plist "$appex" CFBundleShortVersionString) ($(plist "$appex" CFBundleVersion))"
echo "IPA:       $ipa"
shasum -a 256 "$ipa"
