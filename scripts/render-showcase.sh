#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/docs" "$ROOT/build"

echo "==> Building & running ShowcaseRenderer..."
(cd "$ROOT/tools/ShowcaseRenderer" && swift build -c release)
"$ROOT/tools/ShowcaseRenderer/.build/release/ShowcaseRenderer" "$ROOT"

echo "==> Compositing 4-way split-screen iOS Simulator scroll video (MP4 + GIF)..."
VID="$ROOT/build/ios/videos"
OVL="$ROOT/build/overlay_4way.png"
OUT_MP4="$ROOT/docs/ios-4way-scroll.mp4"
OUT_GIF="$ROOT/docs/ios-4way-scroll.gif"
PAL="$ROOT/build/pal_4way.png"

# Trim 2.5s..8.5s (6.0s of active high-speed live-polling scroll across all 4 phones), reset PTS, crop status bar & home bar, scale to 282x540, composite under looped SwiftUI overlay!
ffmpeg -nostdin -loglevel error -y \
  -ss 2.5 -t 6.0 -i "$VID/objc_uikit.mp4" \
  -ss 2.5 -t 6.0 -i "$VID/swiftui_list.mp4" \
  -ss 2.5 -t 6.0 -i "$VID/blood_uikit.mp4" \
  -ss 2.5 -t 6.0 -i "$VID/wkwebview.mp4" \
  -loop 1 -t 6.0 -i "$OVL" \
  -filter_complex "
    color=c=#0d152b:s=1280x760:r=30:d=6.0[bg];
    [0:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2526:0:144,scale=282:540:flags=lanczos[v0];
    [1:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2526:0:144,scale=282:540:flags=lanczos[v1];
    [2:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2526:0:144,scale=282:540:flags=lanczos[v2];
    [3:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2526:0:144,scale=282:540:flags=lanczos[v3];
    [bg][v0]overlay=34:88[c0];
    [c0][v1]overlay=344:88[c1];
    [c1][v2]overlay=654:88[c2];
    [c2][v3]overlay=964:88[c3];
    [c3][4:v]overlay=0:0:shortest=1[out]
  " \
  -map "[out]" -t 6.0 -c:v libx264 -pix_fmt yuv420p -crf 18 -preset slow -movflags +faststart \
  "$OUT_MP4"

echo "==> Encoding crisp 4-way GIF for GitHub README..."
ffmpeg -nostdin -loglevel error -y -i "$OUT_MP4" \
  -vf "fps=20,scale=960:-1:flags=lanczos,palettegen=max_colors=192:stats_mode=diff" \
  "$PAL"
ffmpeg -nostdin -loglevel error -y -i "$OUT_MP4" -i "$PAL" \
  -lavfi "fps=20,scale=960:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  -loop 0 "$OUT_GIF"
rm -f "$PAL"

echo "==> Done! Generated showcase media:"
ls -lh "$ROOT/docs/"
