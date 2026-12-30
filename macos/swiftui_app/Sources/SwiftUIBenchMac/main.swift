import AppKit
import Darwin
import Foundation
import QuartzCore
import SwiftUI

struct FeedRowDTO: Decodable, Sendable {
    let id: Int
    let symbol: String
    let title: String
    let subtitle: String
    let price: Double
    let delta: Double
    let avatar: Int
}

struct InitialFeedDTO: Decodable, Sendable {
    let tick: Int
    let rows: [FeedRowDTO]
}

struct PollUpdateDTO: Decodable, Sendable {
    let id: Int
    let price: Double
    let delta: Double
    let subtitle: String
}

struct PollResponseDTO: Decodable, Sendable {
    let tick: Int
    let updates: [PollUpdateDTO]
}

@MainActor
@Observable
final class FeedRowModel: Identifiable {
    let id: Int
    let symbol: String
    let title: String
    var subtitle: String
    var price: Double
    var delta: Double
    let avatarId: Int

    init(dto: FeedRowDTO) {
        self.id = dto.id
        self.symbol = dto.symbol
        self.title = dto.title
        self.subtitle = dto.subtitle
        self.price = dto.price
        self.delta = dto.delta
        self.avatarId = dto.avatar
    }
}

@MainActor
@Observable
final class FeedStore {
    var rows: [FeedRowModel] = []
    var avatars: [Int: NSImage] = [:]
    var pollsCompleted: Int = 0
    var measuring: Bool = false
    private var pollTick: Int = 0

    func loadInitial() async {
        let session = URLSession(configuration: .ephemeral)
        if let url = URL(string: "http://127.0.0.1:8787/api/feed"),
           let (data, _) = try? await session.data(from: url),
           let feed = try? JSONDecoder().decode(InitialFeedDTO.self, from: data)
        {
            self.rows = feed.rows.map { FeedRowModel(dto: $0) }
        }
        await withTaskGroup(of: (Int, NSImage?).self) { group in
            for i in 0..<64 {
                group.addTask {
                    guard let url = URL(string: "http://127.0.0.1:8787/api/avatar/\(i).png"),
                          let (data, _) = try? await session.data(from: url)
                    else { return (i, nil) }
                    return (i, NSImage(data: data))
                }
            }
            for await (idx, img) in group {
                if let img { self.avatars[idx] = img }
            }
        }
    }

    func pollOnce(session: URLSession) async {
        pollTick += 1
        let tick = pollTick
        guard let url = URL(string: "http://127.0.0.1:8787/api/poll?tick=\(tick)"),
              let (data, _) = try? await session.data(from: url),
              let resp = try? JSONDecoder().decode(PollResponseDTO.self, from: data)
        else { return }
        for u in resp.updates {
            if u.id >= 0 && u.id < rows.count {
                let r = rows[u.id]
                r.price = u.price
                r.delta = u.delta
                r.subtitle = u.subtitle
            }
        }
        if measuring {
            pollsCompleted += 1
        }
    }
}

struct RowCellView: View {
    let row: FeedRowModel
    let avatar: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            if let avatar {
                Image(nsImage: avatar)
                    .resizable()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.gray.opacity(0.25))
                    .frame(width: 48, height: 48)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(row.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 245/255, green: 248/255, blue: 1))
                    .lineLimit(1)
                Text(row.subtitle)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color(red: 176/255, green: 193/255, blue: 222/255))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(String(format: "$%.2f", row.price))
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color(red: 245/255, green: 248/255, blue: 1))
                let pos = row.delta >= 0
                Text(String(format: "%+.2f%%", row.delta))
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(
                        pos
                            ? Color(red: 105/255, green: 245/255, blue: 209/255)
                            : Color(red: 1, green: 82/255, blue: 108/255)
                    )
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(
                        (pos
                            ? Color(red: 105/255, green: 245/255, blue: 209/255)
                            : Color(red: 1, green: 82/255, blue: 108/255)
                        ).opacity(0.16),
                        in: RoundedRectangle(cornerRadius: 6)
                    )
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 72)
        .background(Color(red: 18/255, green: 28/255, blue: 56/255))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(red: 53/255, green: 69/255, blue: 108/255).opacity(0.35))
                .frame(height: 1)
                .padding(.leading, 74)
                .padding(.trailing, 14)
        }
    }
}

struct SwiftUIListBenchView: View {
    let store: FeedStore
    let useLazyVStack: Bool

    var body: some View {
        Group {
            if useLazyVStack {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(store.rows) { row in
                            RowCellView(row: row, avatar: store.avatars[row.avatarId])
                        }
                    }
                }
            } else {
                List(store.rows) { row in
                    RowCellView(row: row, avatar: store.avatars[row.avatarId])
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color(red: 18/255, green: 28/255, blue: 56/255))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color(red: 13/255, green: 21/255, blue: 43/255))
    }
}

private func physFootprintMiB() -> Double {
    var info = rusage_info_v4()
    let ok = withUnsafeMutablePointer(to: &info) { ptr -> Int32 in
        ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rptr in
            proc_pid_rusage(getpid(), RUSAGE_INFO_V4, rptr)
        }
    }
    return ok == 0 ? Double(info.ri_phys_footprint) / (1024.0 * 1024.0) : 0.0
}

private func cpuSeconds() -> Double {
    var ru = rusage()
    guard getrusage(RUSAGE_SELF, &ru) == 0 else { return 0.0 }
    return Double(ru.ru_utime.tv_sec) + Double(ru.ru_utime.tv_usec) / 1e6
        + Double(ru.ru_stime.tv_sec) + Double(ru.ru_stime.tv_usec) / 1e6
}

private func findScrollView(in view: NSView) -> NSScrollView? {
    if let sv = view as? NSScrollView { return sv }
    for sub in view.subviews {
        if let found = findScrollView(in: sub) { return found }
    }
    return nil
}

@MainActor
final class SwiftUIBenchDelegate: NSObject, NSApplicationDelegate {
    let outDir: String
    let useLazyVStack: Bool
    let store = FeedStore()
    var window: NSWindow!
    var displayLink: CADisplayLink?
    var pollTask: Task<Void, Never>?
    var benchStart: CFTimeInterval = 0
    var lastFrame: CFTimeInterval = 0
    var cpuStart: Double = 0
    var peakRSS: Double = 0
    var dts: [Double] = []
    var works: [Double] = []
    var displayMaxFPS: Int = 60

    init(outDir: String, useLazyVStack: Bool) {
        self.outDir = outDir
        self.useLazyVStack = useLazyVStack
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        displayMaxFPS = NSScreen.main?.maximumFramesPerSecond ?? 60

        let frame = NSRect(x: 200, y: 120, width: 430, height: 860)
        window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = useLazyVStack ? "SwiftUI LazyVStack · 1,000 Rows" : "SwiftUI List · 1,000 Rows"
        window.backgroundColor = NSColor(red: 13/255, green: 21/255, blue: 43/255, alpha: 1)

        let root = SwiftUIListBenchView(store: store, useLazyVStack: useLazyVStack)
        window.contentView = NSHostingView(rootView: root)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        Task { @MainActor in
            await store.loadInitial()
            let session = URLSession(configuration: .ephemeral)
            pollTask = Task { @MainActor in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(250))
                    await store.pollOnce(session: session)
                }
            }
            try? await Task.sleep(for: .seconds(1))
            store.measuring = true
            benchStart = CACurrentMediaTime()
            lastFrame = benchStart
            cpuStart = cpuSeconds()
            peakRSS = physFootprintMiB()
            let link = window.displayLink(target: self, selector: #selector(onTick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    @objc func onTick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let elapsed = now - benchStart
        if elapsed >= 8.0 {
            displayLink?.invalidate()
            pollTask?.cancel()
            finish(durationS: elapsed)
            return
        }

        let dtMs = (now - lastFrame) * 1000.0
        lastFrame = now

        let w0 = CACurrentMediaTime()
        if let contentView = window.contentView, let sv = findScrollView(in: contentView) {
            let docH = sv.documentView?.frame.height ?? 72_000.0
            let clipH = sv.contentView.bounds.height
            let maxY = max(0.0, docH - clipH)
            let y = maxY * (0.5 - 0.5 * cos(elapsed * 1.15))
            sv.contentView.scroll(to: NSPoint(x: 0, y: y))
            sv.reflectScrolledClipView(sv.contentView)
            contentView.layoutSubtreeIfNeeded()
        }
        let workMs = (CACurrentMediaTime() - w0) * 1000.0

        dts.append(dtMs)
        works.append(workMs)
        if dts.count % 30 == 0 {
            peakRSS = max(peakRSS, physFootprintMiB())
        }
    }

    private func finish(durationS: Double) {
        let stackName = useLazyVStack ? "macos_swiftui_lazyvstack" : "macos_swiftui_list"
        let rss = max(peakRSS, physFootprintMiB())
        let cpuPct = ((cpuSeconds() - cpuStart) / max(durationS, 0.1)) * 100.0

        let sortedDt = dts.sorted()
        let sortedWork = works.sorted()
        func pct(_ arr: [Double], _ p: Double) -> Double {
            guard !arr.isEmpty else { return 0 }
            let idx = p * Double(arr.count - 1)
            let lo = Int(floor(idx))
            let hi = min(arr.count - 1, Int(ceil(idx)))
            let frac = idx - Double(lo)
            return arr[lo] * (1 - frac) + arr[hi] * frac
        }

        let hitches120 = dts.filter { $0 > 10.0 }.count
        let hitches60 = dts.filter { $0 > 18.0 }.count
        let fps = Double(dts.count) / max(durationS, 0.001)

        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        var csv = "frame,dt_ms,work_ms\n"
        for i in 0..<dts.count {
            csv += String(format: "%d,%.4f,%.4f\n", i + 1, dts[i], works[i])
        }
        try? csv.write(toFile: "\(outDir)/\(stackName)_frames.csv", atomically: true, encoding: .utf8)

        let summary: [String: Any] = [
            "platform": "macos",
            "stack": stackName,
            "display_max_fps": displayMaxFPS,
            "rows": 1000,
            "duration_s": durationS,
            "frames": dts.count,
            "fps": fps,
            "frame_p50_ms": pct(sortedDt, 0.50),
            "frame_p95_ms": pct(sortedDt, 0.95),
            "frame_p99_ms": pct(sortedDt, 0.99),
            "frame_max_ms": sortedDt.last ?? 0,
            "work_p50_ms": pct(sortedWork, 0.50),
            "work_p95_ms": pct(sortedWork, 0.95),
            "work_p99_ms": pct(sortedWork, 0.99),
            "hitches_120hz": hitches120,
            "hitches_60hz": hitches60,
            "polls_completed": store.pollsCompleted,
            "peak_host_mib": rss,
            "peak_total_mib": rss,
            "cpu_percent": cpuPct,
        ]
        if let jsonData = try? JSONSerialization.data(withJSONObject: summary, options: .prettyPrinted) {
            try? jsonData.write(to: URL(fileURLWithPath: "\(outDir)/\(stackName)_summary.json"))
        }

        print(String(
            format: "[macos/%@] frames=%d fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms work_p50=%.2fms hitches120=%d hitches60=%d polls=%d rss=%.1fMiB cpu=%.1f%%",
            stackName, dts.count, fps, pct(sortedDt, 0.50), pct(sortedDt, 0.95), pct(sortedDt, 0.99),
            pct(sortedWork, 0.50), hitches120, hitches60, store.pollsCompleted, rss, cpuPct
        ))
        fflush(stdout)
        NSApp.terminate(nil)
    }
}

let args = CommandLine.arguments
let outDir = args.count > 1 ? args[1] : "results/macos"
let useLazy = args.contains("--lazyvstack")
let app = NSApplication.shared
let delegate = SwiftUIBenchDelegate(outDir: outDir, useLazyVStack: useLazy)
app.delegate = delegate
app.run()
