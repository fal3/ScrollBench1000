import AppKit
import CoreGraphics
import Foundation
import SwiftUI

struct BenchSummary: Decodable {
    let platform: String
    let stack: String
    let display_max_fps: Int
    let rows: Int
    let duration_s: Double
    let frames: Int
    let fps: Double
    let frame_p50_ms: Double
    let frame_p95_ms: Double
    let frame_p99_ms: Double
    let frame_max_ms: Double
    let work_p50_ms: Double
    let work_p95_ms: Double
    let work_p99_ms: Double
    let hitches_120hz: Int
    let hitches_60hz: Int
    let polls_completed: Int
    let peak_host_mib: Double
    let peak_total_mib: Double
    let cpu_percent: Double
}

private enum Pal {
    static let bg = Color(red: 13/255, green: 21/255, blue: 43/255)
    static let bgLight = Color(red: 20/255, green: 31/255, blue: 62/255)
    static let card = Color(red: 18/255, green: 28/255, blue: 56/255)
    static let track = Color(red: 28/255, green: 40/255, blue: 74/255)
    static let border = Color(red: 53/255, green: 69/255, blue: 108/255)
    static let white = Color(red: 245/255, green: 248/255, blue: 255/255)
    static let muted = Color(red: 176/255, green: 193/255, blue: 222/255)
    static let crimson = Color(red: 255/255, green: 82/255, blue: 108/255)
    static let blue = Color(red: 134/255, green: 186/255, blue: 255/255)
    static let mint = Color(red: 105/255, green: 245/255, blue: 209/255)
    static let amber = Color(red: 255/255, green: 176/255, blue: 84/255)
    static let purple = Color(red: 179/255, green: 162/255, blue: 255/255)
}

private struct StackRowSpec: Identifiable {
    let id: String
    let label: String
    let sublabel: String
    let accent: Color
    let summary: BenchSummary
    let memNote: String?
    let cpuNote: String?
}

@MainActor
private func renderPNG<V: View>(_ view: V, to url: URL, scale: CGFloat, opaque: Bool = true) throws {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    renderer.isOpaque = opaque
    guard let cg = renderer.cgImage else {
        throw NSError(domain: "ShowcaseRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "nil cgImage for \(url.lastPathComponent)"])
    }
    let rep = NSBitmapImageRep(cgImage: cg)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "ShowcaseRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "png encode failed"])
    }
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url, options: .atomic)
}

private func loadSummary(_ path: String) throws -> BenchSummary {
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    return try JSONDecoder().decode(BenchSummary.self, from: data)
}

private func runFFmpeg(_ args: [String]) throws {
    let path = FileManager.default.fileExists(atPath: "/opt/homebrew/bin/ffmpeg") ? "/opt/homebrew/bin/ffmpeg" : "/usr/local/bin/ffmpeg"
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = ["-nostdin", "-loglevel", "error"] + args
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    let errPipe = Pipe()
    p.standardError = errPipe
    try p.run()
    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    if p.terminationStatus != 0 {
        let msg = String(data: errData, encoding: .utf8) ?? ""
        throw NSError(domain: "ffmpeg", code: Int(p.terminationStatus), userInfo: [NSLocalizedDescriptionKey: msg])
    }
}

// MARK: - 1. Transparent 4-Way Video Frame Overlay (1280 x 760)

private struct FourWayOverlayView: View {
    let objc: BenchSummary
    let swiftList: BenchSummary
    let blood: BenchSummary
    let wk: BenchSummary

    private let colXs: [CGFloat] = [34, 344, 654, 964]
    private let colW: CGFloat = 282
    private let videoY: CGFloat = 88
    private let videoH: CGFloat = 540

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Solid dark navy frame with 4 exact transparent cutouts for the phone videos
            Canvas { ctx, size in
                let full = CGRect(origin: .zero, size: size)
                var path = Path()
                path.addRect(full)
                for x in colXs {
                    path.addRoundedRect(
                        in: CGRect(x: x, y: videoY, width: colW, height: videoH),
                        cornerSize: CGSize(width: 14, height: 14)
                    )
                }
                ctx.fill(path, with: .color(Pal.bg), style: FillStyle(eoFill: true))

                // Subtle glowing borders around each phone viewport
                let accents: [Color] = [Pal.blue, Pal.purple, Pal.crimson, Pal.amber]
                for (i, x) in colXs.enumerated() {
                    let r = CGRect(x: x, y: videoY, width: colW, height: videoH)
                    ctx.stroke(
                        Path(roundedRect: r, cornerRadius: 14),
                        with: .color(accents[i].opacity(0.65)),
                        lineWidth: 2
                    )
                }
            }

            // Header bar (y: 0..84)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("1,000 LIVE-POLLING ROWS  /  250ms HTTP API  /  iPHONE 18 PRO MAX (iOS 27.3)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Pal.mint)
                    Text("Obj-C UIKit vs SwiftUI List vs Blood Metal UI vs WKWebView")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Pal.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("REAL SIMULATOR FOOTAGE")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Pal.crimson)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Pal.crimson.opacity(0.16), in: Capsule())
                    Text("400 cell mutations/sec · 60Hz")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Pal.muted)
                }
            }
            .padding(.horizontal, 34)
            .padding(.top, 16)

            // Bottom stat cards aligned under each column
            statCard(
                x: colXs[0],
                title: "Obj-C UIKit (UITableView)",
                accent: Pal.blue,
                line1: String(format: "%.1f FPS  ·  %.1f ms P99", objc.fps, objc.frame_p99_ms),
                line2: String(format: "%.1f%% CPU  ·  %.1f MiB", objc.cpu_percent, objc.peak_total_mib),
                badge: "\(objc.hitches_60hz) hitch",
                badgeColor: Pal.mint
            )
            statCard(
                x: colXs[1],
                title: "SwiftUI (List)",
                accent: Pal.purple,
                line1: String(format: "%.1f FPS  ·  %.1f ms P99", swiftList.fps, swiftList.frame_p99_ms),
                line2: String(format: "%.1f%% CPU  ·  %.1f MiB", swiftList.cpu_percent, swiftList.peak_total_mib),
                badge: "\(swiftList.hitches_60hz) hitches",
                badgeColor: Pal.crimson
            )
            statCard(
                x: colXs[2],
                title: "Blood Native UI (Metal)",
                accent: Pal.crimson,
                line1: String(format: "%.1f FPS  ·  %.1f ms P99", blood.fps, blood.frame_p99_ms),
                line2: String(format: "%.1f%% CPU  ·  %.1f MiB", blood.cpu_percent, blood.peak_total_mib),
                badge: "\(blood.hitches_60hz) hitches · Lowest CPU",
                badgeColor: Pal.mint
            )
            statCard(
                x: colXs[3],
                title: "WKWebView (HTML DOM)",
                accent: Pal.amber,
                line1: String(format: "%.1f FPS  ·  %.1f ms P99", wk.fps, wk.frame_p99_ms),
                line2: "XPC out-of-proc RAM/CPU",
                badge: "\(wk.hitches_60hz) hitches",
                badgeColor: Pal.amber
            )
        }
        .frame(width: 1280, height: 760)
    }

    private func statCard(
        x: CGFloat,
        title: String,
        accent: Color,
        line1: String,
        line2: String,
        badge: String,
        badgeColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer()
            }
            Text(line1)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(Pal.white)
            Text(line2)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Pal.muted)
            Text(badge)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(badgeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(badgeColor.opacity(0.15), in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: colW, height: 108, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Pal.card)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(accent.opacity(0.45), lineWidth: 1.2))
        )
        .offset(x: x, y: 638)
    }
}

// MARK: - 1b. Two-Way Head-to-Head Video Frame Overlay (760 x 710)

private struct TwoWayCardSide {
    let title: String
    let accent: Color
    let line1: String
    let line2: String
    let badge: String
    let badgeColor: Color
}

private struct TwoWayOverlayView: View {
    let tag: String
    let headline: String
    let left: TwoWayCardSide
    let right: TwoWayCardSide

    private let leftX: CGFloat = 40
    private let rightX: CGFloat = 400
    private let colW: CGFloat = 320
    private let videoY: CGFloat = 78
    private let videoH: CGFloat = 504

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { ctx, size in
                var path = Path()
                path.addRect(CGRect(origin: .zero, size: size))
                path.addRoundedRect(in: CGRect(x: leftX, y: videoY, width: colW, height: videoH), cornerSize: CGSize(width: 14, height: 14))
                path.addRoundedRect(in: CGRect(x: rightX, y: videoY, width: colW, height: videoH), cornerSize: CGSize(width: 14, height: 14))
                ctx.fill(path, with: .color(Pal.bg), style: FillStyle(eoFill: true))

                ctx.stroke(
                    Path(roundedRect: CGRect(x: leftX, y: videoY, width: colW, height: videoH), cornerRadius: 14),
                    with: .color(left.accent.opacity(0.75)),
                    lineWidth: 2
                )
                ctx.stroke(
                    Path(roundedRect: CGRect(x: rightX, y: videoY, width: colW, height: videoH), cornerRadius: 14),
                    with: .color(right.accent.opacity(0.75)),
                    lineWidth: 2
                )
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(tag)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Pal.mint)
                Text(headline)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Pal.white)
            }
            .padding(.leading, 40)
            .padding(.top, 16)

            // Center VS badge between the two phones
            Text("VS")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundStyle(Pal.white)
                .frame(width: 32, height: 32)
                .background(Pal.card, in: Circle())
                .overlay(Circle().stroke(Pal.border, lineWidth: 1.5))
                .offset(x: 364, y: 314)

            sideStatCard(x: leftX, side: left)
            sideStatCard(x: rightX, side: right)
        }
        .frame(width: 760, height: 710)
    }

    private func sideStatCard(x: CGFloat, side: TwoWayCardSide) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(side.title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(side.accent)
            Text(side.line1)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(Pal.white)
            HStack {
                Text(side.line2)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Pal.muted)
                Spacer()
                Text(side.badge)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(side.badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(side.badgeColor.opacity(0.16), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: colW, height: 102, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Pal.card)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(side.accent.opacity(0.5), lineWidth: 1.2))
        )
        .offset(x: x, y: 594)
    }
}

// MARK: - 2. Hero Banner (1200 x 360)

private struct HeroView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Pal.bg, Pal.bgLight, Pal.bg], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { ctx, size in
                var y: CGFloat = 14
                while y < size.height {
                    var x: CGFloat = 14
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(.white.opacity(0.06)))
                        x += 28
                    }
                    y += 28
                }
            }
            HStack {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        Circle().fill(Pal.crimson).frame(width: 11, height: 11)
                        Circle().fill(Pal.amber).frame(width: 11, height: 11)
                        Circle().fill(Pal.mint).frame(width: 11, height: 11)
                        Text("MACOS 165Hz + iOS 27.3  /  1,000 ROWS  /  250ms POLLING API")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(Pal.muted)
                            .padding(.leading, 6)
                    }
                    HStack(spacing: 0) {
                        Text("Scroll").font(.system(size: 62, weight: .heavy, design: .rounded)).foregroundStyle(Pal.white)
                        Text("Bench").font(.system(size: 62, weight: .heavy, design: .rounded)).foregroundStyle(Pal.crimson)
                        Text("1000").font(.system(size: 62, weight: .heavy, design: .rounded)).foregroundStyle(Pal.mint)
                    }
                    Text("Obj-C UIKit/AppKit vs SwiftUI vs Blood Native UI (Metal) vs WKWebView.")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Pal.muted)
                }
                .padding(.leading, 54)
                Spacer()
                VStack(alignment: .leading, spacing: 10) {
                    pill("Obj-C UIKit / AppKit", "165 FPS macOS · 59.8 FPS iOS", Pal.blue)
                    pill("Blood Native UI (Metal)", "8.8% CPU iOS · 0.16ms work macOS", Pal.crimson)
                    pill("SwiftUI List / LazyVStack", "47.8 FPS List · 68–81% CPU", Pal.purple)
                    pill("WKWebView (HTML DOM)", "165 FPS · 462 MiB total XPC", Pal.amber)
                }
                .padding(.trailing, 54)
            }
        }
        .frame(width: 1200, height: 360)
    }

    private func pill(_ title: String, _ sub: String, _ col: Color) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3).fill(col).frame(width: 5, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(Pal.white)
                Text(sub).font(.system(size: 11, weight: .medium, design: .monospaced)).foregroundStyle(Pal.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(width: 285, height: 52)
        .background(
            RoundedRectangle(cornerRadius: 11)
                .fill(Pal.card)
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(col.opacity(0.55), lineWidth: 1.4))
        )
    }
}

// MARK: - 3. Platform Benchmark Card (Static + Animated Frame, 1140 x 680)

private struct PlatformBenchCardView: View {
    let tag: String
    let hostLabel: String
    let title: String
    let subtitle: String
    let rows: [StackRowSpec]
    let progress: Double // 0.0 -> 1.0 for animation
    let showBadges: Bool

    var body: some View {
        let maxCPU = max(rows.map(\.summary.cpu_percent).max() ?? 100.0, 1.0)
        let maxP99 = max(rows.map(\.summary.frame_p99_ms).max() ?? 40.0, 1.0)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(tag)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(Pal.mint)
                Spacer()
                Text(hostLabel)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(Pal.muted)
            }
            .padding(.bottom, 8)

            HStack(alignment: .lastTextBaseline) {
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Pal.white)
                Spacer()
                HStack(spacing: 16) {
                    legend(Pal.mint, "CPU (%) — lower is better")
                    legend(Pal.blue, "P99 (ms) — red if >20 hitches")
                }
            }
            .padding(.bottom, 4)

            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Pal.muted)
                .padding(.bottom, 22)

            VStack(spacing: 14) {
                ForEach(rows) { r in
                    rowView(r, maxCPU: maxCPU, maxP99: maxP99)
                }
            }

            Spacer(minLength: 16)

            HStack {
                Text("1,000 rows · 48×48 PNG avatars · 250ms HTTP polling (400 mutations/sec) · 8.0s continuous scroll")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Pal.muted)
                Spacer()
                Text("github.com/fal3/ScrollBench1000")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Pal.muted)
            }
        }
        .padding(.horizontal, 42)
        .padding(.vertical, 32)
        .frame(width: 1140, height: 680)
        .background(Pal.bg)
    }

    private func legend(_ col: Color, _ txt: String) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 3).fill(col).frame(width: 12, height: 12)
            Text(txt).font(.system(size: 12, weight: .semibold)).foregroundStyle(Pal.white)
        }
    }

    private func rowView(_ r: StackRowSpec, maxCPU: Double, maxP99: Double) -> some View {
        let barW: CGFloat = 290
        let cpuFrac = min(1.0, (r.summary.cpu_percent / maxCPU)) * progress
        let p99Frac = min(1.0, (r.summary.frame_p99_ms / maxP99)) * progress

        return HStack(spacing: 16) {
            // Stack name
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 3).fill(r.accent).frame(width: 5, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.label)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Pal.white)
                    Text(r.sublabel)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Pal.muted)
                }
            }
            .frame(width: 245, alignment: .leading)

            // Bars (CPU % + P99 ms)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(Pal.track.opacity(0.5)).frame(width: barW, height: 16)
                        RoundedRectangle(cornerRadius: 4).fill(Pal.mint).frame(width: max(4, barW * CGFloat(cpuFrac)), height: 16)
                    }
                    Text(r.cpuNote ?? String(format: "%.1f%% CPU", r.summary.cpu_percent * progress))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Pal.mint)
                        .frame(width: 115, alignment: .leading)
                }
                HStack(spacing: 10) {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(Pal.track.opacity(0.5)).frame(width: barW, height: 16)
                        RoundedRectangle(cornerRadius: 4).fill(r.summary.hitches_60hz > 20 ? Pal.crimson : Pal.blue)
                            .frame(width: max(4, barW * CGFloat(p99Frac)), height: 16)
                    }
                    Text(String(format: "%.2f ms P99", r.summary.frame_p99_ms * progress))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(r.summary.hitches_60hz > 20 ? Pal.crimson : Pal.blue)
                        .frame(width: 115, alignment: .leading)
                }
            }
            .frame(width: 425, alignment: .leading)

            Spacer(minLength: 0)

            // Right summary metrics (FPS, Memory, Hitches)
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 8) {
                    Text(String(format: "%.1f FPS", r.summary.fps))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(Pal.white)
                    let hitchColor: Color = r.summary.hitches_60hz == 0 ? Pal.mint : (r.summary.hitches_60hz <= 10 ? Pal.amber : Pal.crimson)
                    Text("\(r.summary.hitches_60hz) hitches")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(hitchColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(hitchColor.opacity(0.16), in: Capsule())
                        .opacity(showBadges ? 1 : 0.2)
                }
                Text(r.memNote ?? String(format: "%.1f MiB RSS  ·  %.2f ms work", r.summary.peak_total_mib, r.summary.work_p50_ms))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Pal.muted)
            }
            .frame(width: 280, alignment: .trailing)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 18)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Pal.card.opacity(0.85))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Pal.border.opacity(0.45), lineWidth: 1))
        )
    }
}

@main
struct ShowcaseMain {
    static func main() throws {
        let root = CommandLine.arguments.count > 1
            ? CommandLine.arguments[1]
            : FileManager.default.currentDirectoryPath

        let macObjC = try loadSummary("\(root)/results/macos/macos_objc_appkit_summary.json")
        let macBlood = try loadSummary("\(root)/results/macos/macos_blood_ui_summary.json")
        let macLazy = try loadSummary("\(root)/results/macos/macos_swiftui_lazyvstack_summary.json")
        let macList = try loadSummary("\(root)/results/macos/macos_swiftui_list_summary.json")
        let macWK = try loadSummary("\(root)/results/macos/macos_wkwebview_summary.json")

        let iosObjC = try loadSummary("\(root)/results/ios/ios_objc_uikit_summary.json")
        let iosBlood = try loadSummary("\(root)/results/ios/ios_blood_ui_summary.json")
        let iosLazy = try loadSummary("\(root)/results/ios/ios_swiftui_lazyvstack_summary.json")
        let iosList = try loadSummary("\(root)/results/ios/ios_swiftui_list_summary.json")
        let iosWK = try loadSummary("\(root)/results/ios/ios_wkwebview_summary.json")

        let macRows: [StackRowSpec] = [
            StackRowSpec(id: "m_objc", label: "Obj-C AppKit", sublabel: "NSTableView · cell reuse", accent: Pal.blue, summary: macObjC, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "m_blood", label: "Blood Native UI", sublabel: "pkg/ui Metal · Fenwick VList", accent: Pal.crimson, summary: macBlood, memNote: String(format: "%.0f MiB Metal*  ·  %.2f ms work", macBlood.peak_total_mib, macBlood.work_p50_ms), cpuNote: nil),
            StackRowSpec(id: "m_lazy", label: "SwiftUI LazyVStack", sublabel: "ScrollView + @Observable", accent: Pal.mint, summary: macLazy, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "m_list", label: "SwiftUI List", sublabel: "macOS NSTableView bridge", accent: Pal.purple, summary: macList, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "m_wk", label: "WKWebView DOM", sublabel: "1,000 divs + WebKit XPC", accent: Pal.amber, summary: macWK, memNote: String(format: "%.0f MiB total XPC  ·  %.1f ms JS", macWK.peak_total_mib, macWK.work_p50_ms), cpuNote: nil),
        ]

        let iosRows: [StackRowSpec] = [
            StackRowSpec(id: "i_blood", label: "Blood Native UI", sublabel: "pkg/ui Metal · iOS Surface", accent: Pal.crimson, summary: iosBlood, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "i_objc", label: "Obj-C UIKit", sublabel: "UITableView · cell reuse", accent: Pal.blue, summary: iosObjC, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "i_lazy", label: "SwiftUI LazyVStack", sublabel: "ScrollView + @Observable", accent: Pal.mint, summary: iosLazy, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "i_list", label: "SwiftUI List", sublabel: "UICollectionView bridge", accent: Pal.purple, summary: iosList, memNote: nil, cpuNote: nil),
            StackRowSpec(id: "i_wk", label: "WKWebView DOM", sublabel: "WebKit XPC out-of-proc", accent: Pal.amber, summary: iosWK, memNote: "XPC out-of-proc RAM  ·  2.0 ms JS", cpuNote: "XPC helper"),
        ]

        try MainActor.assumeIsolated {
            _ = NSApplication.shared
            let docs = URL(fileURLWithPath: "\(root)/docs")
            let buildDir = URL(fileURLWithPath: "\(root)/build")

            // Static PNGs + transparent 4-way overlay
            try renderPNG(HeroView(), to: docs.appendingPathComponent("hero.png"), scale: 2.0)
            try renderPNG(
                FourWayOverlayView(objc: iosObjC, swiftList: iosList, blood: iosBlood, wk: iosWK),
                to: buildDir.appendingPathComponent("overlay_4way.png"),
                scale: 1.0,
                opaque: false
            )

            // Three 2-way head-to-head overlays (760 x 710)
            try renderPNG(
                TwoWayOverlayView(
                    tag: "1,000 LIVE-POLLING ROWS  /  iOS 27.3  /  HEAD-TO-HEAD",
                    headline: "SwiftUI List vs Blood Native UI (Metal)",
                    left: TwoWayCardSide(
                        title: "SwiftUI (List)",
                        accent: Pal.purple,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosList.fps, iosList.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosList.cpu_percent, iosList.peak_total_mib),
                        badge: "\(iosList.hitches_60hz) hitches",
                        badgeColor: Pal.crimson
                    ),
                    right: TwoWayCardSide(
                        title: "Blood Native UI (Metal)",
                        accent: Pal.crimson,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosBlood.fps, iosBlood.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosBlood.cpu_percent, iosBlood.peak_total_mib),
                        badge: "0 hitches",
                        badgeColor: Pal.mint
                    )
                ),
                to: buildDir.appendingPathComponent("overlay_blood_vs_swiftui.png"),
                scale: 1.0,
                opaque: false
            )
            try renderPNG(
                TwoWayOverlayView(
                    tag: "1,000 LIVE-POLLING ROWS  /  iOS 27.3  /  NATIVE TITANS",
                    headline: "Obj-C UIKit (UITableView) vs Blood Metal UI",
                    left: TwoWayCardSide(
                        title: "Obj-C UIKit (UITableView)",
                        accent: Pal.blue,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosObjC.fps, iosObjC.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosObjC.cpu_percent, iosObjC.peak_total_mib),
                        badge: "1 hitch",
                        badgeColor: Pal.blue
                    ),
                    right: TwoWayCardSide(
                        title: "Blood Native UI (Metal)",
                        accent: Pal.crimson,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosBlood.fps, iosBlood.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosBlood.cpu_percent, iosBlood.peak_total_mib),
                        badge: "0 hitches",
                        badgeColor: Pal.mint
                    )
                ),
                to: buildDir.appendingPathComponent("overlay_blood_vs_objc.png"),
                scale: 1.0,
                opaque: false
            )
            try renderPNG(
                TwoWayOverlayView(
                    tag: "1,000 LIVE-POLLING ROWS  /  iOS 27.3  /  SWIFTUI SHOWDOWN",
                    headline: "SwiftUI List vs SwiftUI LazyVStack",
                    left: TwoWayCardSide(
                        title: "SwiftUI (List)",
                        accent: Pal.purple,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosList.fps, iosList.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosList.cpu_percent, iosList.peak_total_mib),
                        badge: "\(iosList.hitches_60hz) hitches",
                        badgeColor: Pal.crimson
                    ),
                    right: TwoWayCardSide(
                        title: "SwiftUI (LazyVStack)",
                        accent: Pal.mint,
                        line1: String(format: "%.1f FPS  ·  %.1f ms P99", iosLazy.fps, iosLazy.frame_p99_ms),
                        line2: String(format: "%.1f%% CPU · %.1f MiB", iosLazy.cpu_percent, iosLazy.peak_total_mib),
                        badge: "4 hitches",
                        badgeColor: Pal.amber
                    )
                ),
                to: buildDir.appendingPathComponent("overlay_list_vs_lazy.png"),
                scale: 1.0,
                opaque: false
            )
            try renderPNG(
                PlatformBenchCardView(
                    tag: "MACOS NATIVE  /  APPLE M4 MAX  /  165Hz HARDWARE METAL",
                    hostLabel: "M4 MAX · 64 GiB",
                    title: "macOS 165Hz: 1,000-row live polling scroll shootout",
                    subtitle: "Blood uses 4× less CPU than SwiftUI (0.16ms layout/draw). Obj-C holds locked 165.0 FPS. SwiftUI List drops to 147 FPS.",
                    rows: macRows,
                    progress: 1.0,
                    showBadges: true
                ),
                to: docs.appendingPathComponent("benchmarks-macos.png"),
                scale: 2.0
            )
            try renderPNG(
                PlatformBenchCardView(
                    tag: "iOS 27.3 SIMULATOR  /  iPHONE 18 PRO MAX  /  60Hz UIKIT PARITY",
                    hostLabel: "iOS 27.3 · XCODE 27.3",
                    title: "iOS 27.3: 1,000-row live polling scroll shootout",
                    subtitle: "Blood Metal hits 59.9 FPS with 0 hitches at 8.8% CPU & 26 MiB RAM. SwiftUI List drops to 47.8 FPS with 136 hitches.",
                    rows: iosRows,
                    progress: 1.0,
                    showBadges: true
                ),
                to: docs.appendingPathComponent("benchmarks-ios.png"),
                scale: 2.0
            )

            // Animated 2-scene benchmark dashboard MP4 + GIF (macOS 165Hz -> iOS 27.3, 7.5s @ 24fps = 180 frames)
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("sb1000-dash-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tmp) }

            let framesPerScene = 90 // 3.75s each (1.5s animate + 2.25s hold)
            for idx in 0..<(framesPerScene * 2) {
                let isIOS = idx >= framesPerScene
                let local = idx % framesPerScene
                let raw = min(1.0, Double(local) / 34.0)
                let eased = 1.0 - pow(1.0 - raw, 3.0)
                let view = PlatformBenchCardView(
                    tag: isIOS
                        ? "iOS 27.3 SIMULATOR  /  iPHONE 18 PRO MAX  /  60Hz UIKIT PARITY"
                        : "MACOS NATIVE  /  APPLE M4 MAX  /  165Hz HARDWARE METAL",
                    hostLabel: isIOS ? "iOS 27.3 · XCODE 27.3" : "M4 MAX · 64 GiB",
                    title: isIOS
                        ? "iOS 27.3: 1,000-row live polling scroll shootout"
                        : "macOS 165Hz: 1,000-row live polling scroll shootout",
                    subtitle: isIOS
                        ? "Blood Metal hits 59.9 FPS with 0 hitches at 8.8% CPU & 26 MiB RAM. SwiftUI List drops to 47.8 FPS with 136 hitches."
                        : "Blood uses 4× less CPU than SwiftUI (0.16ms layout/draw). Obj-C holds locked 165.0 FPS. SwiftUI List drops to 147 FPS.",
                    rows: isIOS ? iosRows : macRows,
                    progress: max(0.02, eased),
                    showBadges: raw >= 0.85
                )
                try renderPNG(view, to: tmp.appendingPathComponent(String(format: "f_%04d.png", idx)), scale: 1.0)
            }

            let dashMP4 = docs.appendingPathComponent("scroll-bench-dashboard.mp4").path
            let dashGIF = docs.appendingPathComponent("scroll-bench-dashboard.gif").path
            let pattern = tmp.appendingPathComponent("f_%04d.png").path
            let palPath = tmp.appendingPathComponent("pal.png").path

            try runFFmpeg([
                "-y", "-framerate", "24", "-i", pattern,
                "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "17", "-preset", "slow", "-movflags", "+faststart",
                dashMP4,
            ])
            try runFFmpeg([
                "-y", "-framerate", "24", "-i", pattern,
                "-vf", "scale=920:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff",
                palPath,
            ])
            try runFFmpeg([
                "-y", "-framerate", "24", "-i", pattern, "-i", palPath,
                "-lavfi", "scale=920:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle",
                "-loop", "0",
                dashGIF,
            ])
            print("Rendered all static PNGs, 4-way overlay, and animated dashboard MP4/GIF.")
        }
    }
}
