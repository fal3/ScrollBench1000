# ScrollBench1000 Physical iPhone 16 Pro Validation Report (`n = 3` Rotated Trials)

Generated: 2026-12-31  
Device: **iPhone 16 Pro** (`iPhone17,1`, A18 Pro, iOS `27.2.1`, 120 Hz ProMotion `8.33 ms` callback budget).  
Binary: Signed `build/ios_device/ScrollBenchIOSDevice.app` (`arm64-apple-ios17.4`, `CADisableMinimumFrameDurationOnPhone=true`).  
Network: Temporary local LAN feed on port `8787` (stopped immediately after capture; port `8787` verified free).  
Integrity: **15/15** raw CSVs verified exact-match against their `_summary.json` files (frame counts, `hitches_120hz` `>10 ms`, `hitches_60hz` `>18 ms`, percentiles).

## 1. Physical iPhone 16 Pro Medians & Ranges (`n = 3` Rotated Trials, 120 Hz)

| Stack | FPS med (range) | P99 ms med (range) | Missed 120Hz (>10 ms) | Severe (>18 ms) | Work P50 ms | CPU % med (range) | Footprint MiB med (range) | Polls med (range) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Blood Native UI (`ios_dev_blood_ui`)** | 119.8 (119.8-119.8) | **8.46** (8.45-9.03) | **1** (1-1) | **0** (0-0) | 1.43 (1.23-8.21) [1] | **28.6%** (26.3-31.0%) | 109.1 (108.8-109.4) | 32 (32-32) |
| **Obj-C UIKit (`ios_dev_objc_uikit`)** | 119.7 (119.6-119.9) | 9.45 (9.36-9.63) | 7 (6-9) | **0** (0-0) | 2.23 (2.12-2.23) | 59.4% (56.1-59.6%) | **26.8** (26.3-27.1) | 32 (32-33) |
| **SwiftUI `LazyVStack`** | **119.9** (119.8-119.9) | 9.91 (9.89-9.93) | 9 (9-10) | 0 (0-1) | 0.08 (0.08-0.08) [2] | 48.0% (47.9-48.4%) | 53.6 (53.5-54.4) | 23 (22-25) [3] |
| **SwiftUI `List`** | 119.4 (119.3-119.5) | 11.98 (11.78-11.99) | 24 (23-30) | **0** (0-0) | 4.73 (4.70-4.73) | 65.1% (64.7-65.2%) | 31.1 (30.9-31.3) | 24 (23-24) [3] |
| **`WKWebView` (HTML DOM)** | 60.1 (60.1-60.1) [4] | 23.00 (20.20-26.00) [4] | 473 (472-475) | 14 (10-16) | 6.00 (6.00-6.00) | 7.8% host-only (XPC out-of-proc) | 16.3 host-only (XPC out-of-proc) | 30 (29-32) |

## 2. Key Physical-Device vs Simulator Findings

1. **SwiftUI `List` held 119.4 FPS on real A18 Pro silicon (vs 38.6 FPS on 60 Hz Simulator):** Real hardware had `0` severe `>18 ms` hitches across all 3 trials, proving why simulator frame-rate collapses cannot be reported as physical iPhone performance. Even so, SwiftUI `List` still had the highest CPU (`65.1%`), slowest native P99 (`11.98 ms`), and most missed 120 Hz deadlines (`24` frames `>10 ms`).
2. **Blood cut native CPU and tightened 120 Hz pacing on real hardware:** `28.6%` CPU (**56.0% less CPU than SwiftUI `List`**, **51.8% less CPU than Obj-C UIKit**, **40.4% less CPU than SwiftUI `LazyVStack`**), `8.46 ms` P99, and `1` missed `>10 ms` frame across all 3 trials.
3. **Blood's physical iPhone memory jumped to `109.1 MiB` (vs `25.9 MiB` on Simulator):** On real Apple Silicon, Metal's preallocated texture/glyph atlases are charged directly to the app's unified `phys_footprint` (`4.1x` Obj-C UIKit's `26.8 MiB`, `3.5x` SwiftUI `List`'s `31.1 MiB`).

## 3. Audit Notes
- **[1] Blood `work_ms` Trial 1 variance (`8.21 ms` vs `1.23-1.43 ms`):** In Trial 1, `blood_ios_render_frame` spent wall time waiting synchronously on `CAMetalLayer.nextDrawable` inside the callback while CPU remained `31.0%` and callback pacing stayed locked (`119.8 FPS`, `9.03 ms` P99).
- **[2] SwiftUI `LazyVStack` `work_p50` (`0.08 ms`):** Measures synchronous `setContentOffset` + `layoutIfNeeded` only; deferred CoreAnimation commit work shows up in `48.0%` CPU.
- **[3] SwiftUI LAN poll count (`23-24` vs `32`):** `DevSwiftUIBenchVC.swift` runs `Task.sleep(for: .milliseconds(250))` serially with `await store.pollOnce(...)` over Wi-Fi LAN, extending the effective poll interval (~`290-300 updates/sec`) compared to fixed-interval `NSTimer` (`32` polls, `~400 updates/sec`) used by Blood and Obj-C UIKit. Even with fewer polls delivered, SwiftUI `List` still used `65.1%` CPU.
- **[4] `WKWebView` 60 Hz cap & out-of-process XPC:** iOS WebKit caps `requestAnimationFrame` near `60 Hz` by default on ProMotion displays, rounds `performance.now()` to `1.0 ms` integers (`100%` integer `dt_ms`), and isolates `WebContent`/`GPU`/`Networking` out-of-process so `task_info` only sees the host app (`7.8%` CPU, `16.3 MiB`).
