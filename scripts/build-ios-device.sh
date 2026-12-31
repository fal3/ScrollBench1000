#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
TARGET="arm64-apple-ios17.4"
UI_PKG="${BLOOD_UI_PKG:-$(find "$HOME/.cache/blood/v1/pkgs" -maxdepth 2 -name "ui.blood" -exec dirname {} \; 2>/dev/null | head -n 1)}"
PROFILE="${IOS_DEV_PROFILE:-}"
SIGN_ID="${IOS_DEV_SIGN_ID:-}"
TEAM_ID="${IOS_DEV_TEAM_ID:-}"

OBJ="$ROOT/build/ios_device/obj"
APP="$ROOT/build/ios_device/ScrollBenchIOSDevice.app"
rm -rf "$OBJ" "$APP"
mkdir -p "$OBJ" "$APP"

if [[ ! -f "$ROOT/build/ios_device/libblood_ios_ui.a" ]]; then
  export PATH="$HOME/.blood/bin:$PATH"
  (cd "$ROOT/blood_ios_ui" && blood build blood_ios_ui --emit staticlib --emit-header ../build/ios_device/BloodIOSApp.h --target ios-arm64 -o ../build/ios_device/libblood_ios_ui.a)
fi

echo "==> Compiling DevSwiftUIBenchVC.swift ($TARGET -O)..."
xcrun --sdk iphoneos swiftc -O \
  -target "$TARGET" \
  -sdk "$SDK" \
  -parse-as-library \
  -module-name DevSwiftUIBenchMod \
  -c "$ROOT/ios_device/DevSwiftUIBenchVC.swift" \
  -o "$OBJ/DevSwiftUIBenchVC.o"

echo "==> Compiling Blood Metal renderer (metal_mac.m) for physical iOS arm64..."
xcrun --sdk iphoneos clang -O2 -fobjc-arc \
  -target "$TARGET" \
  -isysroot "$SDK" \
  -I"$UI_PKG" \
  -I"$UI_PKG/mac" \
  -c "$UI_PKG/mac/metal_mac.m" \
  -o "$OBJ/metal_mac.o"

echo "==> Compiling ios_device/main.m..."
xcrun --sdk iphoneos clang -O2 -fobjc-arc \
  -target "$TARGET" \
  -isysroot "$SDK" \
  -I"$UI_PKG" \
  -I"$UI_PKG/mac" \
  -c "$ROOT/ios_device/main.m" \
  -o "$OBJ/main.o"

echo "==> Linking ScrollBenchIOSDevice.app ($TARGET)..."
xcrun --sdk iphoneos swiftc -O \
  -target "$TARGET" \
  -sdk "$SDK" \
  "$OBJ/main.o" \
  "$OBJ/DevSwiftUIBenchVC.o" \
  "$OBJ/metal_mac.o" \
  "$ROOT/build/ios_device/libblood_ios_ui.a" \
  -framework UIKit \
  -framework SwiftUI \
  -framework WebKit \
  -framework Metal \
  -framework QuartzCore \
  -framework CoreText \
  -framework CoreGraphics \
  -framework ImageIO \
  -framework CoreServices \
  -framework Foundation \
  -o "$APP/ScrollBenchIOSDevice"

cp "$ROOT/ios_device/Info.plist" "$APP/Info.plist"
if [[ -n "$PROFILE" && -f "$PROFILE" && -n "$SIGN_ID" && -n "$TEAM_ID" ]]; then
  GEN_ENT="$ROOT/build/ios_device/Entitlements.generated.plist"
  sed "s/YOUR_TEAM_ID/${TEAM_ID}/g" "$ROOT/ios_device/Entitlements.plist" > "$GEN_ENT"
  cp "$PROFILE" "$APP/embedded.mobileprovision"
  codesign --force --sign "$SIGN_ID" --entitlements "$GEN_ENT" "$APP"
  codesign --verify --deep --strict "$APP"
  echo "==> Signed & verified app bundle at $APP"
else
  echo "Built unsigned device app at $APP."
  echo "To sign for a physical iPhone, set IOS_DEV_TEAM_ID, IOS_DEV_SIGN_ID, and IOS_DEV_PROFILE."
fi
ls -lh "$APP/ScrollBenchIOSDevice"
