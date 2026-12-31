# ScrollBench1000 Original Baseline Methodology & Results

These charts and tables are the original single-run Mac and simulator baselines. See [Mac and simulator repeat report](results/trials_v2/summary_report.md) and [physical iPhone 16 Pro report](results/iphone_16_pro/summary_report.md) for later medians, ranges, and actual poll counts. The real-device runs do not have equal delivered network workloads. Callback cadence is distinct from display presentation, and CPU percentage is not energy use.

Every stack renders the **same 1,000-row live feed** from [`server/feed_server.py`](server/feed_server.py) (`127.0.0.1:8787`):

- **Viewport:** `430 × 860` pt on macOS; full-screen iPhone 18 Pro Max (`440 × 956` pt) on iOS Simulator.
- **Rows:** 1,000 fixed-height `72 pt` cells (`72,000 pt` total content height). Each cell displays a `48 × 48` RGBA PNG avatar fetched from `/api/avatar/{0..63}.png` (64 unique geometric PNGs decoded by each stack's native decoder — `NSImage`/`UIImage`, Blood's pure `image.decode`, or WebKit), a semibold title, a monospaced subtitle, a right-aligned formatted price, and a colored positive/negative percentage pill.
- **Live Polling Load:** The target interval is `250 ms`: each client fetches `GET /api/poll?tick=N` asynchronously off the UI thread, parses the JSON delta of **100 mutated rows** (target `400` row mutations/second; actual completed poll counts differ), updates its in-memory model, and triggers live UI updates while scrolling continuously.
- **Deterministic Scroll Sweep:** After a `1.0 s` warmup (after initial 1,000 rows + 64 PNGs have loaded), each stack runs an `8.0 s` continuous programmatic sweep driven at display vsync (`CADisplayLink` / `requestAnimationFrame`) along `y(t) = maxY * (0.5 - 0.5 * cos(t * 1.15))`.

## macOS Native Results (Apple M4 Max · 165Hz Display)

![macOS 165Hz 1,000-row live polling benchmark card.](docs/benchmarks-macos.png)

| Stack | Frames (8s) | FPS | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | Work P50 (ms) | Hitches >10ms | Hitches >18ms | Polls | CPU % | Footprint (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `macos_objc_appkit` | 1320 | **165.0** | 6.06 | 6.07 | **6.08** | 7.76 | 0.68 | **0** | **0** | 32 | 42.8% | **30.1** |
| `macos_blood_ui` | 1297 | **162.0** | 6.06 | 6.38 | 11.88 | 15.09 | **0.16** | 21 | **0** | 32 | **20.5%** | 275.2* |
| `macos_swiftui_lazyvstack` | 1313 | **164.0** | 6.06 | 6.69 | 8.92 | 10.00 | 4.36 | **0** | **0** | 30 | 81.0% | 45.4 |
| `macos_swiftui_list` | 1180 | **147.4** | 6.06 | 11.38 | **25.05** | 32.30 | 3.59 | **66** | **31** | 30 | 78.6% | 44.8 |
| `macos_wkwebview` | 1319 | **164.9** | 6.00 | 7.00 | 9.00 | 15.00 | 1.00 | 2 | **0** | 32 | 47.5% | **462.2** (29.4 host + XPC) |

## iOS 27.3 Simulator Results (iPhone 18 Pro Max · 60Hz)

![iOS 27.3 1,000-row live polling benchmark card.](docs/benchmarks-ios.png)

| Stack | Frames (8s) | FPS | P50 (ms) | P95 (ms) | P99 (ms) | Max (ms) | Work P50 (ms) | Hitches >18ms | Polls | CPU % | Footprint (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `ios_blood_ui` | 480 | **59.9** | 16.67 | 17.25 | 17.28 | **17.36** | 0.93 | **0** | 33 | **8.8%** | **26.0** |
| `ios_objc_uikit` | 479 | **59.8** | 16.67 | 16.68 | **16.71** | 21.69 | 1.03 | **1** | 33 | 13.3% | **25.2** |
| `ios_swiftui_lazyvstack` | 478 | **59.7** | 16.67 | 16.68 | 17.88 | 32.63 | 0.15 | 4 | 31 | 41.8% | 70.0 |
| `ios_swiftui_list` | 383 | **47.8** | 16.67 | 33.35 | **40.87** | 46.44 | **10.64** | **136** | 30 | **67.9%** | 29.8 |
| `ios_wkwebview` | 480 | **59.9** | 17.00 | 17.00 | 20.00 | 26.00 | 2.00 | 9 | 32 | *(host 5.2% + XPC)* | *(host 18.1 + XPC)* |

## Caveats & Transparency

1. **Out-of-process WebKit helpers:** On macOS, `macos_wkwebview` snapshots existing `com.apple.WebKit.*` PIDs before creating `WKWebView` and sums `ri_phys_footprint` and `mach_timebase_info`-scaled CPU time across both the host app (`29.4 MiB`) and its spawned `WebContent`/`GPU`/`Networking` XPC processes (`462.2 MiB` total, `47.5%` CPU). On iOS Simulator, `task_info(TASK_VM_INFO)` only observes the host process (`18.1 MiB`, `5.2%` CPU); WebKit's XPC processes run out-of-process in the Simulator runtime and are explicitly marked out-of-process rather than claiming WebKit uses 18 MiB.
2. **Blood macOS vs iOS memory footprint:** On macOS desktop, Blood's `pkg/ui` shell preallocates unified-memory Metal offscreen/atlas textures (`275.2 MiB` `ri_phys_footprint`, flat ~`103–111 MB` `ps` RSS during the eight-second baseline; this does not establish absence of leaks). On iOS (`ui.ios.Surface`), Blood's minimal Metal surface used just **`26.0 MiB`**, matching Objective-C `UITableView` (`25.2 MiB`).
3. **SwiftUI `List` vs `LazyVStack`:** SwiftUI's `List` is backed by `NSTableView` on macOS and `UICollectionView` on iOS; under frequent `@Observable` row updates + programmatic scroll offset sweeps, it incurred heavy main-thread diffing/reentrancy (`25–41 ms` P99). `LazyVStack` reduced severe hitches on both platforms but retained materialized row views in memory (`70.0 MiB` on iOS) and consumed `41.8%–81.0%` CPU.
4. **iOS Simulator vs physical iPhone:** iOS runs were captured on iPhone 18 Pro Max Simulator (iOS 27.3, 60Hz) running on Apple M4 Max; Simulator runs Metal/CoreAnimation through host Apple Silicon rather than a physical iPhone SoC. Separate unrecorded runs produced all metrics in `results/ios/`; the 4-way split-screen video (`docs/ios-4way-scroll.mp4`) was recorded in a separate pass so H.264 capture never skewed timings.

## Host & Toolchain

- **Machine:** Apple M4 Max, 64 GiB RAM, 165Hz display
- **OS / SDK:** macOS 27.2.1 (`26B131`), Xcode 27.3, iOS 27.3 Simulator
- **Compilers:** Apple Swift `6.4.4`, Apple Clang `17.0` / `2100.5.3.3`, Blood `0.0.26 (#26b18274)`
- **Date:** December 30, 2026
