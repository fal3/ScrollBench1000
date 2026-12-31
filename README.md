![ScrollBench1000 — 1,000-row live-polling scrolling shootout comparing Objective-C UIKit/AppKit, SwiftUI, Blood Native UI (Metal), and WKWebView on macOS 165Hz and iOS 27.3.](docs/hero.png)

**ScrollBench1000** benchmarks **Objective-C (`UITableView` / `NSTableView`)**, **SwiftUI (`List` & `LazyVStack`)**, **Blood `v0.0.26` Native UI (`pkg/ui` Metal GPU + Fenwick `VList`)**, and **`WKWebView` (HTML DOM)** scrolling **1,000 live-updating rows** with real 48×48 PNG avatars behind a local 250ms HTTP polling API (400 row mutations/sec) on both **macOS (Apple M4 Max, 165Hz)** and **iOS Simulator (iPhone 18 Pro Max, iOS 27.3)**.

[Original baseline measurements](BENCHMARKS.md) · [Mac and simulator repeats](results/trials_v2/summary_report.md) · [Physical iPhone 16 Pro repeats](results/iphone_16_pro/summary_report.md) · [Reproduce](#reproduce) · [MIT license](LICENSE)

## Results index

- Original Mac and simulator recordings and **10 single-run CSVs**: [Mac](results/macos/) / [Simulator](results/ios/). The visuals and tables below show these original baselines, not the repeat medians.
- **40 additional unrecorded trials**: 25 Mac and 15 simulator [CSV and summary files](results/trials_v2/), [aggregate medians and ranges](results/trials_v2/summary_report.md). Simulator Blood vs List app-process CPU medians: 7.5% vs 72.2% (89.6% lower).
- **15 physical iPhone 16 Pro trials**: [CSV and summary files](results/iphone_16_pro/), [aggregate medians and ranges](results/iphone_16_pro/summary_report.md). Blood vs List: 28.6% vs 65.1% app-process CPU (56.0% lower), with unequal actual poll counts (32 vs 23–24) and a larger Blood physical memory footprint (109.1 MiB vs 26.8 MiB UIKit). Callback timing is not direct display presentation or energy measurement. The 120 Hz interval is 8.33 ms; counts over 10 ms and over 18 ms are separate thresholds.

The planned workload is the same; completed polling work varies by implementation. Run results characterize these specific implementations, not every app or an isolated language effect. iOS WebKit host-only CPU/memory are not a comparable total.

## 4-Way Live iOS 27.3 Footage (1,000 Rows + 250ms Live Polling)

![Real synchronized iPhone 18 Pro Max (iOS 27.3) simulator footage of Objective-C UITableView, SwiftUI List, Blood Native UI (Metal), and WKWebView scrolling 1,000 live-updating rows side by side.](docs/ios-4way-scroll.gif)

*Full 30fps 1280×760 video: [`docs/ios-4way-scroll.mp4`](docs/ios-4way-scroll.mp4)*

### Head-to-Head Side-by-Side GIF Matchups

| SwiftUI `List` vs Blood Native UI (Metal) | Obj-C `UITableView` vs Blood Native UI (Metal) |
| :---: | :---: |
| ![SwiftUI List vs Blood Native UI](docs/blood-vs-swiftui-list.gif) | ![Obj-C UIKit vs Blood Native UI](docs/blood-vs-objc-uikit.gif) |

![SwiftUI List vs SwiftUI LazyVStack](docs/swiftui-list-vs-lazyvstack.gif)

## Original single-run macOS 165Hz (M4 Max) & iOS 27.3 Summary

[![Animated benchmark comparison across macOS 165Hz and iOS 27.3 showing CPU usage, P99 frame time, FPS, hitches, and memory.](docs/scroll-bench-dashboard.gif)](BENCHMARKS.md)

### macOS Native (Apple M4 Max, 165Hz Hardware Metal)

| Stack | FPS | Frame P50 / P95 / P99 | Work P50 | Hitches (>18ms) | Total CPU | Physical Footprint |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| **Obj-C AppKit (`NSTableView`)** | **165.0** | **6.06 / 6.07 / 6.08 ms** | 0.68 ms | **0** | 42.8% | **30.1 MiB** |
| **Blood Native UI (`pkg/ui` Metal)** | **162.0** | **6.06 / 6.38 / 11.88 ms** | **0.16 ms** | **0** | **20.5%** | 275.2 MiB* |
| **SwiftUI (`LazyVStack`)** | **164.0** | 6.06 / 6.69 / 8.92 ms | 4.36 ms | **0** | 81.0% | 45.4 MiB |
| **SwiftUI (`List`)** | **147.4** | 6.06 / 11.38 / **25.05 ms** | 3.59 ms | **31** | 78.6% | 44.8 MiB |
| **WKWebView (HTML DOM)** | **164.9** | 6.00 / 7.00 / 9.00 ms | 1.00 ms | **0** | 47.5% | **462.2 MiB** (29.4 host + XPC) |

*\*Blood's macOS desktop `pkg/ui` runtime preallocates unified-memory Metal texture/glyph atlases; resident RSS stayed flat (~103–111 MB) with zero growth across the 8s run.*

### iOS 27.3 Simulator (iPhone 18 Pro Max, 60Hz UIKit Parity)

| Stack | FPS | Frame P50 / P95 / P99 | Work P50 | Hitches (>18ms) | CPU | Memory |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| **Blood Native UI (`pkg/ui` Metal)** | **59.9** | **16.67 / 17.25 / 17.28 ms** | 0.93 ms | **0** | **8.8%** | **26.0 MiB** |
| **Obj-C UIKit (`UITableView`)** | **59.8** | **16.67 / 16.68 / 16.71 ms** | 1.03 ms | **1** | 13.3% | **25.2 MiB** |
| **SwiftUI (`LazyVStack`)** | **59.7** | 16.67 / 16.68 / 17.88 ms | 0.15 ms | 4 | 41.8% | 70.0 MiB |
| **SwiftUI (`List`)** | **47.8** | 16.67 / **33.35 / 40.87 ms** | **10.64 ms** | **136** | **67.9%** | 29.8 MiB |
| **WKWebView (HTML DOM)** | **59.9** | 17.00 / 17.00 / 20.00 ms | 2.00 ms | 9 | *(XPC out-of-proc)* | *(XPC out-of-proc)* |

[Inspect raw per-frame CSVs & summaries](results/) · [Read methodology and caveats](BENCHMARKS.md)

## Key Takeaways

- **Blood Native UI (`pkg/ui` Metal)** measured lower app-process CPU than the native comparison stacks in the original baseline (`8.8%` on the iOS simulator, `20.5%` on macOS 165Hz) and `0.16 ms` median layout/draw time on macOS. The Fenwick-tree `VList` and direct Metal rendering are implementation differences, not an isolated causal explanation. iOS WebKit excludes helper processes.
- **Objective-C (`UITableView` / `NSTableView`)** delivered the tightest frame pacing on both platforms (`6.08 ms` P99 at a locked `165.0 FPS` on macOS; `16.71 ms` P99 on iOS) with ~`25–30 MiB` RAM.
- **SwiftUI `List`** buckled under simultaneous scrolling + 250ms live `@Observable` mutations on both macOS (`147.4 FPS`, `25.05 ms` P99, `31` severe hitches) and iOS (`47.8 FPS`, `40.87 ms` P99, `136` hitches, `67.9%` CPU). Switching to **`LazyVStack`** recovered smooth FPS at the cost of `41.8%–81.0%` CPU and `70 MiB` RAM on iOS.
- **`WKWebView` (HTML DOM)** scrolled smoothly once loaded, but its out-of-process WebKit XPC helpers (`WebContent`, `GPU`, `Networking`) brought real macOS memory usage to **`462.2 MiB`** (`15.4×` Objective-C AppKit).

## Reproduce

Requires macOS on Apple Silicon, Xcode Command Line Tools, Python 3, and [Blood `v0.0.26`](https://blood-lang.org) (`curl -fsSL https://blood-lang.org/install.sh | sh`) to rebuild the Blood UI targets.

```sh
git clone https://github.com/fal3/ScrollBench1000.git
cd ScrollBench1000

# 1. Start the shared 1,000-row + 64 PNG avatar HTTP polling API
python3 server/feed_server.py 8787 &

# 2. Build & run all macOS native benchmarks
mkdir -p build/macos results/macos
clang -O2 -fobjc-arc -framework Cocoa -framework QuartzCore macos/objc_appkit/main.m -o build/macos/objc_appkit
clang -O2 -fobjc-arc -framework Cocoa -framework WebKit -framework QuartzCore macos/wkwebview_app/main.m -o build/macos/wkwebview_app
(cd macos/swiftui_app && swift build -c release) && cp macos/swiftui_app/.build/release/SwiftUIBenchMac build/macos/swiftui_app
(cd blood_ui && blood build blood_ui.main -o ../build/macos/blood_ui)

./build/macos/objc_appkit results/macos
./build/macos/swiftui_app results/macos
./build/macos/swiftui_app results/macos --lazyvstack
./build/macos/blood_ui results/macos
./build/macos/wkwebview_app results/macos

# 3. Build the 4-way iOS Simulator app (requires Blood + Xcode iOS Simulator SDK)
(cd blood_ios_ui && blood build blood_ios_ui --emit staticlib --emit-header ../build/ios/BloodIOSApp.h --target ios-sim-arm64 -o ../build/ios/libblood_ios_ui.a)
./scripts/build-ios-sim.sh
```

### Repeated trials (new output directories)

After building the original targets and installing the benchmark app on a **dedicated** simulator, set `SIM_UDID` explicitly and run `./scripts/run-repeated-trials.sh`. The script starts/stops that simulator and a synthetic feed server; do not run on a simulator with work you need active. Set `MAC_TRIALS` / `IOS_TRIALS` if needed. Results are written to a fresh timestamped `results/reproductions/` subdirectory, leaving archived evidence untouched. Do not run the baseline feed server at the same time.

For physical-device reproduction, use your own paired, unlocked test iPhone and development profile. Set `IOS_DEV_TEAM_ID`, `IOS_DEV_SIGN_ID`, and `IOS_DEV_PROFILE` (your local provisioning profile path), then run `./scripts/build-ios-device.sh`. Run `./scripts/run-iphone16pro.sh <DEVICE_UDID> [MAC_LAN_IP]` on a trusted local network; it installs the benchmark app only on the named device and starts a temporary synthetic HTTP feed on port 8787. It copies results into a fresh directory and stops its feed when it exits. No personal identifiers or signing material are included. The sanitized runners were syntax-checked after the recorded trials; the recorded measurements precede these output-path changes.
