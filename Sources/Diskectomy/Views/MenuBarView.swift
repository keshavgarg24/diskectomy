import AppKit
import DiskectomyCore
import SwiftUI

private let sliceOrange = Color(red: 1.0, green: 0.54, blue: 0.24)

/// What sits in the menu bar: the ring-and-pie, with how full the disk is beside it.
struct MenuBarLabel: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let used = model.volume.usedFraction
        let cleanable = model.hasAnalyzed && model.volume.used > 0 ? Double(model.insights.safeBytes) / Double(model.volume.used) : 0
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.make(used: used, cleanable: cleanable))
            Text(Format.percent(used)).monospacedDigit()
        }
    }
}

/// A ring cut into what is in use, what could be cleaned, what macOS can reclaim, and what is free.
struct UsageRing: View {
    let parts: [(Double, Color)]
    let track: Color
    let lineWidth: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            var base = Path(); base.addEllipse(in: rect)
            ctx.stroke(base, with: .color(track), lineWidth: lineWidth)
            var start = -90.0
            for (fraction, color) in parts where fraction > 0 {
                let end = start + 360 * min(1, fraction)
                var p = Path()
                p.addArc(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: rect.width / 2,
                         startAngle: .degrees(start + 1.2), endAngle: .degrees(max(start + 1.2, end - 1.2)), clockwise: false)
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                start = end
            }
        }
    }
}

struct MenuBarPanel: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    private var v: VolumeInfo { model.volume }
    private var total: Double { Double(max(1, v.total)) }
    private var safe: Int64 { model.hasAnalyzed ? min(model.insights.safeBytes, v.used) : 0 }
    private var review: Int64 { model.hasAnalyzed ? model.insights.reviewBytes : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                LogoMark().frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 8).fill(Theme.sidebar))
                VStack(alignment: .leading, spacing: 0) {
                    Text(Brand.name).font(Theme.heading)
                    Text(v.name).font(Theme.small).foregroundStyle(Theme.muted)
                }
                Spacer()
                IconButton(symbol: "arrow.up.forward.app", help: "Open Diskectomy") { show(nil) }
                IconButton(symbol: "gearshape", help: "Settings") { show(.settings) }
            }

            HStack(spacing: 18) {
                ZStack {
                    UsageRing(parts: [(Double(max(0, v.used - safe)) / total, Theme.accent), (safe > 0 ? max(0.018, Double(safe) / total) : 0, sliceOrange),
                                      (Double(v.purgeable) / total, Theme.accent.opacity(0.35))],
                              track: Theme.line, lineWidth: 15)
                    VStack(spacing: 0) {
                        Text(Format.percent(v.usedFraction)).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                        Text("used").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                }
                .frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 9) {
                    legend(Theme.accent, "In use", Format.bytes(max(0, v.used - safe)))
                    legend(sliceOrange, "Can be cleaned", model.hasAnalyzed ? Format.bytes(safe) : "not checked")
                    legend(Theme.accent.opacity(0.35), "macOS can reclaim", Format.bytes(v.purgeable))
                    legend(Theme.line, "Free", Format.bytes(v.available))
                }
            }

            if model.hasAnalyzed {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { g in
                        let all = Double(max(1, safe + review))
                        HStack(spacing: 2) {
                            RoundedRectangle(cornerRadius: 3).fill(sliceOrange).frame(width: max(0, g.size.width * Double(safe) / all - 1))
                            RoundedRectangle(cornerRadius: 3).fill(Theme.caution.opacity(0.55)).frame(width: max(0, g.size.width * Double(review) / all - 1))
                        }
                    }
                    .frame(height: 8)
                    Text("\(Format.bytes(safe)) is safe to remove. \(Format.bytes(review)) needs a look first.").font(Theme.small).foregroundStyle(Theme.muted)
                }
            }

            VStack(spacing: 8) {
                if model.isAnalyzing {
                    HStack { ProgressView().controlSize(.small); Text(model.analyzingStep.isEmpty ? "Checking" : "Checking \(model.analyzingStep)").font(Theme.small).foregroundStyle(Theme.muted); Spacer() }
                } else if model.hasAnalyzed, safe > 0 {
                    Button { show(.clean); model.planCleanup() } label: { Text("Review and clean \(Format.bytes(safe))").frame(maxWidth: .infinity) }
                        .buttonStyle(.dkPrimaryLarge)
                } else {
                    Button { model.analyze() } label: { Text(model.hasAnalyzed ? "Nothing safe to clean right now" : "Check what can be cleaned").frame(maxWidth: .infinity) }
                        .buttonStyle(.dkPrimaryLarge).disabled(model.hasAnalyzed)
                }
                HStack(spacing: 8) {
                    Button("Check again") { model.analyze() }.buttonStyle(.dk).disabled(model.isAnalyzing)
                    Button("Storage map") { show(.map) }.buttonStyle(.dk)
                    Button("Recovery") { show(.recovery) }.buttonStyle(.dk)
                }
            }

            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.lastChecked.map { "Checked \($0.formatted(.relative(presentation: .named)))" } ?? "Not checked yet").font(Theme.small).foregroundStyle(Theme.muted)
                    if !model.held.isEmpty {
                        Text("Recovery holds \(Format.plural(model.held.count, "item")), \(Format.bytes(model.held.reduce(0) { $0 + $1.spaceUsed }))").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.dkQuiet)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(18)
        .frame(width: 360)
        .background(Theme.surface)
        .onAppear { model.refreshDisk(); model.refreshHeld() }
    }

    private func legend(_ color: Color, _ title: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Theme.small).foregroundStyle(Theme.muted)
                Text(value).font(Theme.number)
            }
        }
    }

    private func show(_ pane: Pane?) {
        if let pane { model.pane = pane }
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.title == Brand.name && !($0 is NSPanel) }) { window.makeKeyAndOrderFront(nil) }
        else { openWindow(id: "main") }
    }
}
