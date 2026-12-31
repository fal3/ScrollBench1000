#!/usr/bin/env bash
set -euo pipefail

# Runs all 5 ScrollBench1000 modes across rotated trials on a connected physical iPhone (120 Hz ProMotion).
# Usage: ./scripts/run-iphone16pro.sh <DEVICE_UDID> [MAC_LAN_IP]
# Or set IOS_DEV_UDID in your environment.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-${IOS_DEV_UDID:-}}"
TRIALS="${TRIALS:-3}"
MAC_IP="${2:-$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1)}"
RUN_ID="physical_$(date -u +%Y%m%dT%H%M%SZ)_$$"
OUT="$ROOT/results/reproductions/$RUN_ID"
APP="$ROOT/build/ios_device/ScrollBenchIOSDevice.app"

if [[ -z "$DEVICE" ]]; then
  echo "Usage: $0 <DEVICE_UDID> [MAC_LAN_IP]" >&2
  echo "Find your paired device UDID via: xcrun devicectl list devices" >&2
  exit 1
fi

if ! xcrun devicectl list devices --timeout 5 | grep -F "$DEVICE" | grep -q -E "connected|available"; then
  echo "ERROR: Target device is not currently connected/available." >&2
  echo "Connect and unlock the iPhone, then re-run: $0 <DEVICE_UDID>" >&2
  exit 1
fi

if [[ ! -d "$APP" ]]; then
  "$ROOT/scripts/build-ios-device.sh"
fi

mkdir -p "$ROOT/results/reproductions"
mkdir "$OUT"
python3 "$ROOT/ios_device/lan_feed_server.py" 0.0.0.0 8787 >/dev/null 2>&1 &
SRV_PID=$!
cleanup() {
  kill "$SRV_PID" 2>/dev/null || true
  wait "$SRV_PID" 2>/dev/null || true
}
trap cleanup EXIT
sleep 0.6

xcrun devicectl device install app --device "$DEVICE" "$APP"

MODES=(objc_uikit blood_uikit swiftui_lazyvstack swiftui_list wkwebview)
N=${#MODES[@]}

for ((t=1; t<=TRIALS; t++)); do
  shift=$(( (t - 1) % N ))
  echo "=== Physical iPhone — Trial $t/$TRIALS ==="
  for ((i=0; i<N; i++)); do
    mode="${MODES[$(( (i + shift) % N ))]}"
    echo "--- Trial $t: $mode ---"
    xcrun devicectl device process launch --device "$DEVICE" --console --terminate-existing \
      com.fal3.ScrollBenchIOSDevice -- -mode "$mode" -host "http://${MAC_IP}:8787" -out "$RUN_ID/trial_${t}"
    sleep 2.5
  done
done

echo "==> Copying raw trial results from device sandbox Documents/results -> $OUT..."
for ((t=1; t<=TRIALS; t++)); do
  xcrun devicectl device copy from --device "$DEVICE" --domain-type appDataContainer \
    --domain-identifier com.fal3.ScrollBenchIOSDevice --source "Documents/results/$RUN_ID/trial_${t}" --destination "$OUT/trial_${t}"
done
ls -la "$OUT"
