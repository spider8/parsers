#!/bin/bash
# Builds Parsers and assembles build/Parsers.app.
#   ./build.sh                            build (release)
#   ./build.sh debug                      build in debug mode
#   ./build.sh run                        build, close previous instance, and launch
#   ./build.sh run -route exercise:hora   open directly on a screen
set -euo pipefail
cd "$(dirname "$0")"

CONFIG=release
[ "${1:-}" = "debug" ] && CONFIG=debug

echo "Building ($CONFIG)..."
swift build -c "$CONFIG" --product Parsers
BIN=$(swift build -c "$CONFIG" --show-bin-path)/Parsers

# Absolute paths: actool talks to a service that caches the first caller's working directory
# and resolves relative paths inside whatever other project built first.
ROOT=$(pwd)
APP="$ROOT/build/Parsers.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
cp "$BIN" "$APP/Contents/MacOS/Parsers"
cp -R Resources/. "$APP/Contents/Resources/"
# Icon Composer's layered icon compiles into Assets.car (with macOS 26 glass) plus a fallback .icns.
xcrun actool "$ROOT/Icon/AppIcon.icon" --compile "$APP/Contents/Resources" --platform macosx \
  --minimum-deployment-target 26.0 --app-icon AppIcon \
  --output-partial-info-plist "$(mktemp -d)/icon.plist" >/dev/null

codesign --force --sign - "$APP" >/dev/null
# Without this, Finder and Dock can keep showing the cached icon from a previous build.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Ready: build/Parsers.app"

if [ "${1:-}" = "run" ]; then
  pkill -x Parsers 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x Parsers >/dev/null || break
    sleep 0.2
  done
  # LaunchServices takes ~1 s to release the closed app; calling open sooner fails with -600.
  for attempt in 1 2 3 4; do
    open "$APP" --args "${@:2}" 2>/dev/null && break
    if [ "$attempt" = 4 ]; then
      echo "Could not open the app. Try: open build/Parsers.app" >&2
      exit 1
    fi
    sleep 1
  done
fi
