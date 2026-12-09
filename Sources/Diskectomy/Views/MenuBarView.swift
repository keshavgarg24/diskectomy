import AppKit
import DiskectomyCore
import SwiftUI

private let sliceOrange = Color(red: 1.0, green: 0.54, blue: 0.24)

/// What sits in the menu bar: the logo, how full the disk is, and how much can be cleaned.
struct MenuBarLabel: View {
    @ObservedObject var model: AppModel
    var body: some View {
        Image(nsImage: MenuBarIcon.make(percent: Int((model.volume.usedFraction * 100).rounded()),
                                        cleanable: model.hasAnalyzed ? model.insights.safeBytes : nil))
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

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Format.percent(v.usedFraction)).font(.system(size: 38, weight: .bold, design: .rounded)).monospacedDigit()
                    Text("used").font(Theme.body).foregroundStyle(Theme.muted)
                    Spacer()
                    Text("\(Format.bytes(v.available)) free").font(Theme.number)
                }
                GeometryReader { g in
                    let used = Double(max(0, v.used - safe)) / total, cut = Double(safe) / total, reclaim = Double(v.purgeable) / total
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 4).fill(Theme.accent).frame(width: max(2, g.size.width * used - 2))
                        if safe > 0 { RoundedRectangle(cornerRadius: 4).fill(sliceOrange).frame(width: max(5, g.size.width * cut - 2)) }
                        if v.purgeable > 0 { RoundedRectangle(cornerRadius: 4).fill(Theme.accent.opacity(0.35)).frame(width: max(2, g.size.width * reclaim - 2)) }
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 14)
                .background(RoundedRectangle(cornerRadius: 4).fill(Theme.line))
                HStack(spacing: 14) {
                    legend(Theme.accent, "In use", Format.bytes(max(0, v.used - safe)))
                    legend(sliceOrange, "Can be cleaned", model.hasAnalyzed ? Format.bytes(safe) : "not checked")
                    legend(Theme.accent.opacity(0.35), "Reclaimable", Format.bytes(v.purgeable))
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
