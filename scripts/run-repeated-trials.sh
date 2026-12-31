#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SIM_UDID="${SIM_UDID:-}"
if [[ -z "$SIM_UDID" ]]; then
  echo "ERROR: Set SIM_UDID to a dedicated benchmark iPhone simulator explicitly." >&2
  exit 1
fi
MAC_TRIALS="${MAC_TRIALS:-5}"
IOS_TRIALS="${IOS_TRIALS:-3}"
RUN_ID="repeats_$(date -u +%Y%m%dT%H%M%SZ)_$$"
BASE_OUT="$ROOT/results/reproductions/$RUN_ID"

mkdir -p "$ROOT/results/reproductions"
mkdir "$BASE_OUT"
mkdir "$BASE_OUT/macos" "$BASE_OUT/ios"

# Ensure our benchmark simulator is shut down before macOS runs (leave any other simulators untouched).
xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true

python3 "$ROOT/server/feed_server.py" 8787 >"$BASE_OUT/feed_server.log" 2>&1 &
SRV_PID=$!
cleanup() {
  kill "$SRV_PID" 2>/dev/null || true
  xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true
}
trap cleanup EXIT
sleep 0.6

MAC_STACKS=(objc_appkit blood_ui swiftui_list swiftui_lazyvstack wkwebview)
NM=${#MAC_STACKS[@]}

echo "=== Starting $MAC_TRIALS rotated macOS 165Hz trials ==="
for ((t=1; t<=MAC_TRIALS; t++)); do
  OUT="$BASE_OUT/macos/trial_${t}"
  mkdir -p "$OUT"
  shift=$(( (t - 1) % NM ))
  echo "--- macOS Trial $t/$MAC_TRIALS ---"
  for ((i=0; i<NM; i++)); do
    stack="${MAC_STACKS[$(( (i + shift) % NM ))]}"
    case "$stack" in
      objc_appkit)        "$ROOT/build/macos/objc_appkit" "$OUT" ;;
      blood_ui)           "$ROOT/build/macos/blood_ui" "$OUT" ;;
      swiftui_list)       "$ROOT/build/macos/swiftui_app" "$OUT" ;;
      swiftui_lazyvstack) "$ROOT/build/macos/swiftui_app" "$OUT" --lazyvstack ;;
      wkwebview)          "$ROOT/build/macos/wkwebview_app" "$OUT" ;;
    esac
    sleep 2.0
  done
done

echo "=== Booting iOS 27.3 Simulator ($SIM_UDID) for $IOS_TRIALS rotated trials ==="
xcrun simctl boot "$SIM_UDID" 2>/dev/null || true
xcrun simctl bootstatus "$SIM_UDID" -b

# Verify existing installed simulator bundle (no reinstall needed if present)
if ! xcrun simctl get_app_container "$SIM_UDID" com.fal3.ScrollBenchIOS >/dev/null 2>&1; then
  echo "ERROR: com.fal3.ScrollBenchIOS not installed on simulator $SIM_UDID" >&2
  exit 1
fi

IOS_STACKS=(objc_uikit blood_uikit swiftui_list swiftui_lazyvstack wkwebview)
NI=${#IOS_STACKS[@]}

for ((t=1; t<=IOS_TRIALS; t++)); do
  OUT="$BASE_OUT/ios/trial_${t}"
  mkdir -p "$OUT"
  shift=$(( (t - 1) % NI ))
  echo "--- iOS Simulator Trial $t/$IOS_TRIALS ---"
  for ((i=0; i<NI; i++)); do
    stack="${IOS_STACKS[$(( (i + shift) % NI ))]}"
    xcrun simctl terminate "$SIM_UDID" com.fal3.ScrollBenchIOS 2>/dev/null || true
    xcrun simctl launch --console "$SIM_UDID" com.fal3.ScrollBenchIOS -mode "$stack" -out "$OUT"
    sleep 1.5
  done
done

echo "=== Shutting down benchmark simulator ($SIM_UDID) ==="
xcrun simctl shutdown "$SIM_UDID" 2>/dev/null || true
echo "=== DONE: results saved under $BASE_OUT ==="
