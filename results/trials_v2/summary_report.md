# ScrollBench1000 Audit & Repeated Trials Report (`trials_v2`)

Generated: 2026-12-30  
Host: Apple M4 Max, 64 GiB RAM, 5120x2160 165 Hz external display (`6.06 ms` frame budget), macOS 27.2.1 (`26B131`), Xcode 27.3, Swift 6.4.4, Blood `0.0.26`.  
Original baselines (`results/macos/`, `results/ios/`) and `docs/*` preserved untouched. All 50/50 CSV-to-JSON integrity checks passed.

## 1. iOS 27.3 Simulator (iPhone 18 Pro Max, 60 Hz, 3 Rotated Trials)

Note: Simulator runs on host M4 Max GPU, not physical iPhone silicon.

| Stack | FPS med (min-max) [orig] | P99 ms med (min-max) [orig] | Severe hitches >18 ms [orig] | Work P50 ms | CPU % med (min-max) [orig] | RAM MiB med (min-max) [orig] |
|---|---:|---:|---:|---:|---:|---:|
| Blood Native UI (Metal) | 60.0 (59.9-60.0) [59.9] | 17.26 (17.26-17.27) [17.28] | 0 (0-0) [0] | 0.61 (0.52-0.95) | 7.5% (6.8-9.5%) [8.8%] | 25.9 (25.8-26.0) [26.0] |
| Obj-C UIKit (`UITableView`) | 59.8 (59.8-59.8) [59.8] | 16.69 (16.69-16.70) [16.71] | 1 (1-1) [1] | 1.23 (1.18-1.23) | 15.1% (14.3-15.5%) [13.3%] | 25.1 (24.8-25.5) [25.2] |
| SwiftUI `LazyVStack` | 57.6 (57.1-58.2) [59.7] | 33.31 (33.04-33.35) [17.88] | 20 (15-26) [4] | 0.18 (0.17-0.18)* | 46.1% (46.1-47.7%) [41.8%] | 72.7 (72.1-74.2) [70.0] |
| SwiftUI `List` | 38.6 (38.5-41.5) [47.8] | 50.01 (49.51-50.02) [40.87] | 158 (157-159) [136] | 13.24 (13.11-14.39) | 72.2% (71.9-74.0%) [67.9%] | 29.8 (29.5-30.0) [29.8] |
| `WKWebView` (HTML DOM) | 59.9 (59.9-59.9) [59.9] | 18.00 (18.00-19.00) [20.00] | 4 (3-6) [9] | 1.00 (1.00-1.00)** | 5.4% host-only (XPC out-of-proc) [5.2%] | 18.5 host-only (XPC out-of-proc) [18.1] |

- **Blood vs SwiftUI `List` CPU reduction (iOS Simulator):**
  - Original single run: `8.8%` vs `67.9%` = **87.0% lower CPU** (`7.7x` lower).
  - 3 rotated trials: median `7.5%` vs `72.2%` = **89.6% lower CPU** (`87.1%-90.5%` lower per trial).
- **Blood vs Obj-C UIKit CPU reduction (iOS Simulator):**
  - Original single run: `8.8%` vs `13.3%` = `33.8%` lower.
  - 3 rotated trials: median `7.5%` vs `15.1%` = `50.3%` lower.

## 2. macOS Native 165 Hz (Apple M4 Max, `6.06 ms` Frame Budget, 5 Rotated Trials)

Distinguishing **missed 165 Hz frame deadlines (`>7.5 ms` and `>10 ms`)** from **severe hitches (`>18 ms`, missed 60 Hz deadline)**:

| Stack | FPS med (min-max) [orig] | P99 ms med (min-max) [orig] | Missed 165Hz >7.5 ms [orig] | Missed >10 ms [orig] | Severe >18 ms [orig] | Work P50 ms | CPU % med (min-max) [orig] | Footprint MiB med (min-max) [orig] |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Obj-C AppKit (`NSTableView`) | 164.6 (164.3-165.0) [165.0] | 8.12 (7.80-8.51) [6.08] | 29 (23-34) [1] | 3 (0-5) [0] | 0 (0-0) [0] | 0.65 (0.64-0.69) | 44.1% (43.0-45.4%) [42.8%] | 30.3 (29.8-30.4) [30.1] |
| Blood Native UI (`pkg/ui` Metal)*** | 86.1 (83.3-89.0) [162.0] | 13.19 (12.60-13.41) [11.88] | 640 (624-651) [28] | 622 (597-648) [21] | 1 (1-4) [0] | 0.17 (0.16-0.17) | 13.0% (11.9-13.6%) [20.5%] | 276.3 (275.8-277.6) [275.2] |
| SwiftUI `LazyVStack` | 163.1 (161.2-163.8) [164.0] | 9.32 (8.97-9.35) [8.92] | 36 (29-46) [30] | 4 (1-8) [0] | 0 (0-0) [0] | 4.47 (4.38-4.51) | 81.9% (80.9-83.0%) [81.0%] | 45.7 (45.7-46.9) [45.4] |
| SwiftUI `List` | 144.8 (140.9-146.2) [147.4] | 26.57 (25.00-28.45) [25.05] | 113 (89-174) [84] | 68 (67-73) [66] | 33 (31-34) [31] | 3.69 (3.59-3.93) | 80.6% (78.6-83.2%) [78.6%] | 44.8 (44.5-45.0) [44.8] |
| `WKWebView` (HTML DOM) | 164.9 (164.9-165.0) [164.9] | 8.00 (8.00-9.00) [9.00] | 25 (19-31) [33] | 1 (1-2) [2] | 0 (0-0) [0] | 1.00 (1.00-1.00)** | 45.9% total (45.6-46.1%) [47.5%] | 465.6 total (29.8 host + XPC) [462.2] |

## 3. Source Audit Findings

1. **Blood `v0.0.26` macOS 120 Hz `CADisplayLink` range (`***`):** `pkg/ui/mac/shell_mac.m:2908` hardcodes `dl.preferredFrameRateRange = CAFrameRateRangeMake(80.0f, 120.0f, 120.0f)`. On a fixed 165 Hz display, `165 / 2 = 82.5 Hz` (`12.12 ms`) is the highest integer divisor inside `[80, 120]`, which is a plausible pacing explanation (not confirmed as the sole cause) for Blood pacing at `83.3-89.0 FPS` (`12.08 ms` P50, `13.0%` CPU) across all 5 repeated trials despite `0.17 ms` median layout/draw work.
2. **Measurement boundary differences (`*`):**
   - macOS Blood times `w.step_with(...)` before `sh.present(...)` (`0.16-0.17 ms`), while iOS Blood times `blood_ios_render_frame(...)` including `ui_metal_render_frame(...)` Metal encoding (`0.61 ms` median, `0.93 ms` orig).
   - iOS SwiftUI `LazyVStack` `work_p50` (`0.18 ms`) only captures synchronous `setContentOffset` + `layoutIfNeeded` inside the callback, omitting deferred SwiftUI work during CoreAnimation commit (captured in `46.1%` CPU).
3. **WebKit quantization & XPC accounting (`**`):** Both macOS and iOS `WKWebView` CSVs have 100% integer `dt_ms` values due to WebKit's `1.0 ms` Spectre-coarsened `performance.now()`. macOS sums host + spawned `com.apple.WebKit.{WebContent,GPU,Networking}` XPC processes (`465.6 MiB` median, `45.9%` CPU); iOS Simulator `task_info` only observes the host app (`18.5 MiB`, `5.4%` CPU).
4. **Blood Mac memory tradeoff:** macOS `pkg/ui` preallocates unified-memory Metal texture/glyph atlases upfront (`276.3 MiB` physical footprint; resident `ps` RSS stayed flat at `~103-111 MB` across the 8s run). On iOS Simulator (`ui.ios.Surface`), footprint reported `25.9 MiB` median (note: physical iPhone 16 Pro unified footprint was `109.1 MiB`; see `results/iphone_16_pro/summary_report.md`).
5. **Summary metadata quirk:** `macos_blood_ui_summary.json` records `"display_max_fps": 60` because `w.display_hz()` returns `0` and falls back to `60`, even though the host monitor is 165 Hz.

## 4. Physical iPhone 16 Pro Companion Dataset

- See `results/iphone_16_pro/summary_report.md` and `results/iphone_16_pro/summary_report.json` for the separate validated 3-trial physical iPhone 16 Pro (`iPhone17,1`, 120 Hz ProMotion) results.
- Reproduce on your own connected iPhone: `IOS_DEV_TEAM_ID=... IOS_DEV_SIGN_ID=... IOS_DEV_PROFILE=... ./scripts/build-ios-device.sh && ./scripts/run-iphone16pro.sh <DEVICE_UDID>`
