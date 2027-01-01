#!/bin/bash
# Build NotchTodo and (re)launch it. Usage: ./run.sh [Debug|Release]
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
CONFIG="${1:-Debug}"
xcodebuild -project NotchTodo.xcodeproj -scheme NotchTodo -configuration "$CONFIG" \
  -derivedDataPath build -quiet build
pkill -x NotchTodo 2>/dev/null && sleep 0.5 || true
open "build/Build/Products/$CONFIG/NotchTodo.app"
echo "Running $CONFIG build"
