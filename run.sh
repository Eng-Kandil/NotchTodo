#!/bin/bash
# ./run.sh           Build and open the development version, "NotchTodo Dev".
# ./run.sh install   Build the finished app, put it in /Applications and open it.
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

MODE="${1:-dev}"
case "$MODE" in
  dev) CONFIG=Debug ;;
  install) CONFIG=Release ;;
  *) echo "Usage: ./run.sh [install]"; exit 1 ;;
esac

# The .noindex ending keeps build output out of Spotlight.
xcodebuild -project NotchTodo.xcodeproj -scheme NotchTodo -configuration "$CONFIG" \
  -derivedDataPath build.noindex -quiet build
PRODUCTS="build.noindex/Build/Products/$CONFIG"

if [ "$MODE" = dev ]; then
  open -n "$PRODUCTS/NotchTodo Dev.app" # a running copy closes itself
  echo "NotchTodo Dev is running"
  exit 0
fi

APP=/Applications/NotchTodo.app
if [ -e "$APP" ] && [ "$(defaults read "$APP/Contents/Info" CFBundleIdentifier 2>/dev/null)" != local.notchtodo.app ]; then
  echo "$APP is a different app, so it was left alone."; exit 1
fi
pkill -x NotchTodo 2>/dev/null && sleep 1 || true
rsync -a --delete "$PRODUCTS/NotchTodo.app/" "$APP/"
# Leave only one copy. With two, macOS can pick the wrong one and refuse "Open at login".
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -u "$PWD/$PRODUCTS/NotchTodo.app" 2>/dev/null || true
rm -rf "$PRODUCTS/NotchTodo.app"
"$LSREGISTER" -f "$APP"
open "$APP"
echo "NotchTodo is installed in Applications and running"
