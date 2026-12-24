#!/usr/bin/env bash
# Build an unsigned KaliLinuxMobile-unsigned.ipa on a Mac with Xcode 16 or newer.
#
# Usage:
#   bash scripts/make_ipa.sh
#
# The IPA is unsigned and must be signed with your own Apple ID / certificate
# (for example with Sideloadly, AltStore, or ESign) before installing it.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

BUILD_DIR="build"
APP_PATH="$BUILD_DIR/Build/Products/Release-iphoneos/KaliMobile.app"
IPA_PATH="$BUILD_DIR/KaliLinuxMobile-unsigned.ipa"

if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "error: xcodebuild not found. Run this on macOS with Xcode 16 or newer." >&2
    exit 1
fi

xcodebuild \
    -project KaliMobile.xcodeproj \
    -scheme KaliMobile \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$BUILD_DIR" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    DEVELOPMENT_TEAM="" \
    build

if [[ ! -d "$APP_PATH" ]]; then
    echo "error: build finished but $APP_PATH was not found." >&2
    exit 1
fi
if [[ ! -f "$APP_PATH/terminal.html" ]]; then
    echo "error: terminal.html is missing from the app bundle." >&2
    exit 1
fi

rm -rf Payload "$IPA_PATH"
mkdir -p Payload
cp -R "$APP_PATH" Payload/
zip -qry "$IPA_PATH" Payload
rm -rf Payload

echo "Built $IPA_PATH"
ls -lh "$IPA_PATH"
