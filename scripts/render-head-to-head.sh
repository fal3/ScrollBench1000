#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VID="$ROOT/build/ios/videos"
DOCS="$ROOT/docs"
BLD="$ROOT/build"

(cd "$ROOT/tools/ShowcaseRenderer" && swift build -c release)
"$ROOT/tools/ShowcaseRenderer/.build/release/ShowcaseRenderer" "$ROOT"

make_pair() {
  local name="$1"
  local left_vid="$2"
  local right_vid="$3"
  local overlay="$4"
  local out_mp4="$DOCS/${name}.mp4"
  local out_gif="$DOCS/${name}.gif"
  local pal="$BLD/pal_${name}.png"

  echo "==> Compositing ${name} (MP4 + GIF)..."
  ffmpeg -nostdin -loglevel error -y \
    -ss 2.5 -t 5.0 -i "$left_vid" \
    -ss 2.5 -t 5.0 -i "$right_vid" \
    -loop 1 -t 5.0 -i "$overlay" \
    -filter_complex "
      color=c=#0d152b:s=760x710:r=30:d=5.0[bg];
      [0:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2080:0:144,scale=320:504:flags=lanczos[v0];
      [1:v]setpts=PTS-STARTPTS,fps=30,crop=1320:2080:0:144,scale=320:504:flags=lanczos[v1];
      [bg][v0]overlay=40:78[c0];
      [c0][v1]overlay=400:78[c1];
      [c1][2:v]overlay=0:0:shortest=1[out]
    " \
    -map "[out]" -t 5.0 -c:v libx264 -pix_fmt yuv420p -crf 18 -preset slow -movflags +faststart \
    "$out_mp4"

  ffmpeg -nostdin -loglevel error -y -t 4.2 -i "$out_mp4" \
    -vf "fps=15,scale=720:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff" \
    "$pal"
  ffmpeg -nostdin -loglevel error -y -t 4.2 -i "$out_mp4" -i "$pal" \
    -lavfi "fps=15,scale=720:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
    -loop 0 "$out_gif"
  rm -f "$pal"
}

make_pair "blood-vs-swiftui-list" "$VID/swiftui_list.mp4" "$VID/blood_uikit.mp4" "$BLD/overlay_blood_vs_swiftui.png"
make_pair "blood-vs-objc-uikit" "$VID/objc_uikit.mp4" "$VID/blood_uikit.mp4" "$BLD/overlay_blood_vs_objc.png"
make_pair "swiftui-list-vs-lazyvstack" "$VID/swiftui_list.mp4" "$VID/swiftui_lazyvstack.mp4" "$BLD/overlay_list_vs_lazy.png"

ls -lh "$DOCS"/blood-vs-* "$DOCS"/swiftui-list-vs-*
