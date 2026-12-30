#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
TARGET="arm64-apple-ios17.4-simulator"
UI_PKG="${BLOOD_UI_PKG:-$(find "$HOME/.cache/blood/v1/pkgs" -maxdepth 2 -name "ui.blood" -exec dirname {} \; 2>/dev/null | head -n 1)}"
if [[ -z "$UI_PKG" ]]; then
  echo "Could not locate cached Blood ui package under ~/.cache/blood/v1/pkgs (run 'cd blood_ios_ui && blood check' first)." >&2
  exit 1
fi

OBJ="$ROOT/build/ios/obj"
APP="$ROOT/build/ios/ScrollBenchIOS.app"
rm -rf "$OBJ" "$APP"
mkdir -p "$OBJ" "$APP"

echo "==> Compiling SwiftUIBenchVC.swift ($TARGET -O)..."
xcrun swiftc -O \
  -target "$TARGET" \
  -sdk "$SDK" \
  -parse-as-library \
  -module-name SwiftUIBenchMod \
  -c "$ROOT/ios/SwiftUIBenchVC.swift" \
  -o "$OBJ/SwiftUIBenchVC.o"

echo "==> Compiling Blood Metal renderer (metal_mac.m) for iOS Simulator..."
xcrun clang -O2 -fobjc-arc \
  -target "$TARGET" \
  -isysroot "$SDK" \
  -I"$UI_PKG" \
  -I"$UI_PKG/mac" \
  -c "$UI_PKG/mac/metal_mac.m" \
  -o "$OBJ/metal_mac.o"

echo "==> Compiling Objective-C UIKit / WKWebView / BloodIOS / main..."
for src in main.m ObjCUIKitBenchVC.m WKWebViewBenchVC.m BloodIOSBenchVC.m; do
  xcrun clang -O2 -fobjc-arc \
    -target "$TARGET" \
    -isysroot "$SDK" \
    -I"$UI_PKG" \
    -I"$UI_PKG/mac" \
    -c "$ROOT/ios/$src" \
    -o "$OBJ/${src%.m}.o"
done

echo "==> Linking ScrollBenchIOS.app..."
xcrun swiftc -O \
  -target "$TARGET" \
  -sdk "$SDK" \
  "$OBJ/main.o" \
  "$OBJ/ObjCUIKitBenchVC.o" \
  "$OBJ/WKWebViewBenchVC.o" \
  "$OBJ/BloodIOSBenchVC.o" \
  "$OBJ/SwiftUIBenchVC.o" \
  "$OBJ/metal_mac.o" \
  "$ROOT/build/ios/libblood_ios_ui.a" \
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
  -o "$APP/ScrollBenchIOS"

cp "$ROOT/ios/Info.plist" "$APP/Info.plist"
codesign --force --sign - "$APP"
echo "==> Built: $APP"
ls -lh "$APP/ScrollBenchIOS"
