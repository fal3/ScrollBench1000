import Darwin
import Foundation
import QuartzCore
import SwiftUI
import UIKit

struct DevFeedRowDTO: Decodable, Sendable {
    let id: Int
    let symbol: String
    let title: String
    let subtitle: String
    let price: Double
    let delta: Double
    let avatar: Int
}

struct DevInitialFeedDTO: Decodable, Sendable {
    let tick: Int
    let rows: [DevFeedRowDTO]
}

struct DevPollUpdateDTO: Decodable, Sendable {
    let id: Int
    let price: Double
    let delta: Double
    let subtitle: String
}

struct DevPollResponseDTO: Decodable, Sendable {
    let tick: Int
    let updates: [DevPollUpdateDTO]
}

@MainActor
@Observable
final class DevSFeedRowModel: Identifiable {
    let id: Int
    let title: String
    var subtitle: String
    var price: Double
    var delta: Double
    let avatarId: Int

    init(dto: DevFeedRowDTO) {
        self.id = dto.id
        self.title = dto.title
        self.subtitle = dto.subtitle
        self.price = dto.price
        self.delta = dto.delta
        self.avatarId = dto.avatar % 64
    }
}

@MainActor
@Observable
final class DevSFeedStore {
    let baseURL: String
    var rows: [DevSFeedRowModel] = []
    var avatars: [Int: UIImage] = [:]
    var hudFPS: Int = 120
    var hudTick: Int = 0
    var pollsCompleted: Int = 0
    var measuring: Bool = false

    init(baseURL: String) { self.baseURL = baseURL }

    func loadInitial() async {
        let session = URLSession(configuration: .ephemeral)
        if let url = URL(string: "\(baseURL)/api/feed"),
           let (data, _) = try? await session.data(from: url),
           let feed = try? JSONDecoder().decode(DevInitialFeedDTO.self, from: data)
        {
            self.rows = feed.rows.map { DevSFeedRowModel(dto: $0) }
        }
        let base = baseURL
        await withTaskGroup(of: (Int, UIImage?).self) { group in
            for i in 0..<64 {
                group.addTask {
                    guard let url = URL(string: "\(base)/api/avatar/\(i).png"),
                          let (data, _) = try? await session.data(from: url)
                    else { return (i, nil) }
                    return (i, UIImage(data: data))
                }
            }
            for await (idx, img) in group {
                if let img { self.avatars[idx] = img }
            }
        }
    }

    func pollOnce(session: URLSession) async {
        hudTick += 1
        let tick = hudTick
        guard let url = URL(string: "\(baseURL)/api/poll?tick=\(tick)"),
              let (data, _) = try? await session.data(from: url),
              let resp = try? JSONDecoder().decode(DevPollResponseDTO.self, from: data)
        else { return }
        for u in resp.updates {
            if u.id >= 0 && u.id < rows.count {
                let r = rows[u.id]
                r.price = u.price
                r.delta = u.delta
                r.subtitle = u.subtitle
            }
        }
        if measuring { pollsCompleted += 1 }
    }
}

private struct DevSRowCellView: View {
    let row: DevSFeedRowModel
    let avatar: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            if let avatar {
                Image(uiImage: avatar).resizable().frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                RoundedRectangle(cornerRadius: 10).fill(Color.gray.opacity(0.2)).frame(width: 48, height: 48)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(row.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(red: 245/255, green: 248/255, blue: 1)).lineLimit(1)
                Text(row.subtitle).font(.system(size: 11, design: .monospaced)).foregroundStyle(Color(red: 176/255, green: 193/255, blue: 222/255)).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(String(format: "$%.2f", row.price)).font(.system(size: 14, weight: .bold).monospacedDigit()).foregroundStyle(Color(red: 245/255, green: 248/255, blue: 1))
                let pos = row.delta >= 0
                Text(String(format: "%+.2f%%", row.delta))
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(pos ? Color(red: 105/255, green: 245/255, blue: 209/255) : Color(red: 1, green: 82/255, blue: 108/255))
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background((pos ? Color(red: 105/255, green: 245/255, blue: 209/255) : Color(red: 1, green: 82/255, blue: 108/255)).opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(.horizontal, 14).frame(height: 72).background(Color(red: 18/255, green: 28/255, blue: 56/255))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(red: 53/255, green: 69/255, blue: 108/255).opacity(0.35)).frame(height: 1).padding(.leading, 74).padding(.trailing, 14)
        }
    }
}

private struct DevSRootView: View {
    let store: DevSFeedStore
    let useLazyVStack: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(useLazyVStack ? "SWIFTUI · LazyVStack" : "SWIFTUI · List")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Color(red: 179/255, green: 162/255, blue: 1))
                Spacer()
                Text("\(store.hudFPS) FPS · T#\(store.hudTick)")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(Color(red: 105/255, green: 245/255, blue: 209/255))
            }
            .padding(.horizontal, 14).padding(.top, 58).padding(.bottom, 10)
            .background(Color(red: 13/255, green: 21/255, blue: 43/255))

            if useLazyVStack {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(store.rows) { row in
                            DevSRowCellView(row: row, avatar: store.avatars[row.avatarId])
                        }
                    }
                }
            } else {
                List(store.rows) { row in
                    DevSRowCellView(row: row, avatar: store.avatars[row.avatarId])
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color(red: 18/255, green: 28/255, blue: 56/255))
                }
                .listStyle(.plain).scrollContentBackground(.hidden)
            }
        }
        .ignoresSafeArea(edges: .top).background(Color(red: 13/255, green: 21/255, blue: 43/255))
    }
}

private func devSwiftFootprintMiB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<natural_t>.stride)
    let kr = withUnsafeMutablePointer(to: &info) { ptr -> kern_return_t in
        ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { iptr in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), iptr, &count)
        }
    }
    return kr == KERN_SUCCESS ? Double(info.phys_footprint) / (1024.0 * 1024.0) : 0.0
}

private func devSwiftCPUSeconds() -> Double {
    var ru = rusage()
    guard getrusage(RUSAGE_SELF, &ru) == 0 else { return 0 }
    return Double(ru.ru_utime.tv_sec) + Double(ru.ru_utime.tv_usec) / 1e6
        + Double(ru.ru_stime.tv_sec) + Double(ru.ru_stime.tv_usec) / 1e6
}

private func devHardwareModelSwift() -> String {
    var u = utsname()
    guard uname(&u) == 0 else { return "unknown" }
    return withUnsafePointer(to: &u.machine) {
        $0.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) }
    }
}

@MainActor
private func devFindScrollView(in view: UIView) -> UIScrollView? {
    if let sv = view as? UIScrollView { return sv }
    for sub in view.subviews { if let found = devFindScrollView(in: sub) { return found } }
    return nil
}

@objc(DevSwiftUIBenchVC)
@MainActor
public final class DevSwiftUIBenchVC: UIViewController {
    private let outDir: String
    private let useLazyVStack: Bool
    private let store: DevSFeedStore
    private var hosting: UIHostingController<DevSRootView>!
    private var displayLink: CADisplayLink?
    private var pollTask: Task<Void, Never>?
    private var benchStart: CFTimeInterval = 0
    private var lastFrame: CFTimeInterval = 0
    private var cpuStart: Double = 0
    private var peakRSS: Double = 0
    private var dts: [Double] = []
    private var works: [Double] = []
    private var started = false

    @objc public init(baseURL: String, outDir: String, useLazyVStack: Bool) {
        self.outDir = outDir
        self.useLazyVStack = useLazyVStack
        self.store = DevSFeedStore(baseURL: baseURL)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 13/255, green: 21/255, blue: 43/255, alpha: 1)
        hosting = UIHostingController(rootView: DevSRootView(store: store, useLazyVStack: useLazyVStack))
        addChild(hosting)
        hosting.view.frame = view.bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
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
            cpuStart = devSwiftCPUSeconds()
            peakRSS = devSwiftFootprintMiB()
            let link = CADisplayLink(target: self, selector: #selector(onTick(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
    }

    @objc private func onTick(_ link: CADisplayLink) {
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
        if let sv = devFindScrollView(in: hosting.view) {
            let maxY = max(0.0, sv.contentSize.height - sv.bounds.height)
            sv.setContentOffset(CGPoint(x: 0, y: maxY * (0.5 - 0.5 * cos(elapsed * 1.15))), animated: false)
            sv.layoutIfNeeded()
        }
        let workMs = (CACurrentMediaTime() - w0) * 1000.0
        dts.append(dtMs); works.append(workMs)
        if dts.count % 20 == 0 {
            store.hudFPS = elapsed > 0.1 ? Int((Double(dts.count) / elapsed).rounded()) : 120
            peakRSS = max(peakRSS, devSwiftFootprintMiB())
        }
    }

    private func finish(durationS: Double) {
        let stackName = useLazyVStack ? "ios_dev_swiftui_lazyvstack" : "ios_dev_swiftui_list"
        let rss = max(peakRSS, devSwiftFootprintMiB())
        let cpuPct = ((devSwiftCPUSeconds() - cpuStart) / max(durationS, 0.1)) * 100.0
        let sortedDt = dts.sorted(), sortedWk = works.sorted()
        func pct(_ a: [Double], _ p: Double) -> Double {
            guard !a.isEmpty else { return 0 }
            let idx = p * Double(a.count - 1)
            let lo = Int(floor(idx)), hi = min(a.count - 1, Int(ceil(idx)))
            return a[lo] * (1 - (idx - Double(lo))) + a[hi] * (idx - Double(lo))
        }
        let h120 = dts.filter { $0 > 10.0 }.count
        let h60 = dts.filter { $0 > 18.0 }.count
        let fps = Double(dts.count) / max(durationS, 0.001)
        let maxFPS = UIScreen.main.maximumFramesPerSecond

        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        var csv = "frame,dt_ms,work_ms\n"
        for i in 0..<dts.count { csv += String(format: "%d,%.4f,%.4f\n", i + 1, dts[i], works[i]) }
        try? csv.write(toFile: "\(outDir)/\(stackName)_frames.csv", atomically: true, encoding: .utf8)

        let summary: [String: Any] = [
            "platform": "ios_device",
            "hardware_model": devHardwareModelSwift(),
            "os_version": UIDevice.current.systemVersion,
            "stack": stackName,
            "display_max_fps": maxFPS,
            "rows": 1000,
            "duration_s": durationS,
            "frames": dts.count,
            "fps": fps,
            "frame_p50_ms": pct(sortedDt, 0.50),
            "frame_p95_ms": pct(sortedDt, 0.95),
            "frame_p99_ms": pct(sortedDt, 0.99),
            "frame_max_ms": sortedDt.last ?? 0,
            "work_p50_ms": pct(sortedWk, 0.50),
            "work_p95_ms": pct(sortedWk, 0.95),
            "work_p99_ms": pct(sortedWk, 0.99),
            "hitches_120hz": h120,
            "hitches_60hz": h60,
            "polls_completed": store.pollsCompleted,
            "peak_host_mib": rss,
            "peak_total_mib": rss,
            "cpu_percent": cpuPct,
        ]
        if let jsonData = try? JSONSerialization.data(withJSONObject: summary, options: .prettyPrinted) {
            try? jsonData.write(to: URL(fileURLWithPath: "\(outDir)/\(stackName)_summary.json"))
        }
        NSLog("[ios_device/%@/%@] maxFPS=%d frames=%d fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms work_p50=%.2fms h120=%d h60=%d polls=%d rss=%.1fMiB cpu=%.1f%%",
              devHardwareModelSwift(), stackName, maxFPS, dts.count, fps, pct(sortedDt, 0.50), pct(sortedDt, 0.95), pct(sortedDt, 0.99),
              pct(sortedWk, 0.50), h120, h60, store.pollsCompleted, rss, cpuPct)
        exit(0)
    }
}
