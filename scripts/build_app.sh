#!/bin/bash
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

if [ "${ISAAC_REGENERATE_ASSETS:-0}" = "1" ] || [ ! -f Resources/spritesheet.webp ] || [ ! -f Resources/shooting-atlas.webp ] || [ ! -f Resources/walking-vertical-atlas.webp ] || [ ! -f Resources/IsaacPet.icns ] || [ ! -f Resources/IsaacTear.png ] || [ ! -f Resources/IsaacTearDrop.png ]; then
  PYTHON=${ISAAC_PYTHON:-python3}
  if ! "$PYTHON" -c 'import PIL' 2>/dev/null; then
    echo "Asset regeneration requires Pillow. Set ISAAC_PYTHON and PYTHONPATH if it is installed in a custom environment." >&2
    exit 1
  fi
  "$PYTHON" scripts/generate_assets.py
fi
APP="$ROOT/dist/Isaac Pet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [ "${ISAAC_UNIVERSAL:-0}" = "1" ]; then
  swift build -c release --arch arm64 --product IsaacPet
  swift build -c release --arch x86_64 --product IsaacPet
  ARM_BIN=$(swift build -c release --arch arm64 --show-bin-path)/IsaacPet
  X86_BIN=$(swift build -c release --arch x86_64 --show-bin-path)/IsaacPet
  /usr/bin/lipo -create -output "$APP/Contents/MacOS/IsaacPet" "$ARM_BIN" "$X86_BIN"
else
  swift build -c release --product IsaacPet
  BIN=$(swift build -c release --show-bin-path)/IsaacPet
  cp "$BIN" "$APP/Contents/MacOS/IsaacPet"
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/spritesheet.webp Resources/shooting-atlas.webp Resources/walking-vertical-atlas.webp Resources/raising-atlas.webp Resources/StatusIsaac.png Resources/IsaacPet.icns Resources/IsaacTear.png Resources/IsaacTearDrop.png Resources/EmoteSad.png Resources/EmoteShocked.png Resources/EmoteHappy.png NOTICE.md "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Resources/Fonts"
cp Resources/Fonts/fusion-pixel-12px-proportional-zh_hans.ttf Resources/Fonts/OFL.txt "$APP/Contents/Resources/Fonts/"
if [ -d Resources/Agents ]; then
  cp -R Resources/Agents "$APP/Contents/Resources/Agents"
fi
if [ -d Resources/Cards ]; then
  cp -R Resources/Cards "$APP/Contents/Resources/Cards"
fi
if [ -d Resources/MenuIcons ]; then
  cp -R Resources/MenuIcons "$APP/Contents/Resources/MenuIcons"
fi

# Optional release version stamping (e.g. ISAAC_APP_VERSION=v0.2.0 from CI); local
# builds keep the Info.plist defaults.
if [ -n "${ISAAC_APP_VERSION:-}" ]; then
  VERSION="${ISAAC_APP_VERSION#v}"
  BUNDLE_VERSION="${VERSION%%-*}"
  /usr/bin/plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
  /usr/bin/plutil -replace CFBundleVersion -string "$BUNDLE_VERSION" "$APP/Contents/Info.plist"
fi

/usr/bin/codesign --force --deep --sign - "$APP" >/dev/null
/usr/bin/codesign --verify --deep --strict "$APP"
echo "Built: $APP"
