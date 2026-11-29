import DiskectomyCore
import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var model: AppModel

    private var disk: [ChartDatum] {
        let v = model.volume
        return [
            ChartDatum(label: "In use", value: max(0, v.used - v.purgeable), color: Theme.series(0)),
            ChartDatum(label: "Purgeable", value: v.purgeable, color: Theme.series(1)),
            ChartDatum(label: "Free", value: v.available, color: Theme.otherSeries),
        ].filter { $0.value > 0 }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: Brand.promise, subtitle: "A check-up of your disk, and what can safely come off it.") {
                Button { model.analyze() } label: { Label("Check again", systemImage: "arrow.clockwise") }.buttonStyle(.dk).disabled(model.isAnalyzing)
            }
            ScrollView {
                VStack(spacing: 14) {
                    Panel(title: model.volume.name, note: "Purgeable space is what macOS may clear on its own when it needs room.") {
                        DonutChart(data: disk, title: Format.percent(model.volume.usedFraction), caption: "in use", diameter: 168)
                    }
                    diagnosis
                    HStack(alignment: .top, spacing: 14) {
                        stat("Leftovers from removed apps", Format.bytes(model.leftovers.reduce(0) { $0 + $1.size }), Format.plural(model.leftovers.count, "app"), "Review leftovers") { model.pane = .apps }
                        stat("Cleaned with Diskectomy", Format.bytes(model.history.sessions.reduce(0) { $0 + $1.freed }), "\(Format.bytes(model.history.sessions.reduce(0) { $0 + $1.trashed })) more sent to Trash", "Open history") { model.pane = .history }
                        stat("Local snapshots", "\(model.snapshots.count)", model.snapshots.isEmpty ? "None found" : "\(model.snapshots.filter { $0.stamp != nil }.count) from Time Machine", "View snapshots") { model.pane = .snapshots }
                    }
                    if !model.systemSpace.isEmpty {
                        Panel(title: "System space Diskectomy leaves alone", note: "These count as System Data. Removing them by hand can break things, so here is the supported way.") {
                            ForEach(model.systemSpace) { item in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "lock.fill").foregroundStyle(Theme.held).frame(width: 16)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title).font(Theme.body.weight(.semibold))
                                        Text(item.advice).font(Theme.small).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer()
                                    Text(item.bytes.map(Format.bytes) ?? "").font(Theme.number)
                                }
                            }
                        }
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 24).padding(.bottom, 24)
            }
        }
    }

    @ViewBuilder private var diagnosis: some View {
        Panel(title: "Diagnosis", note: "Every item found gets one of three verdicts. Only “Safe to remove” is ever selected for you.") {
            if model.isAnalyzing {
                HStack(spacing: 10) { ProgressView().controlSize(.small); Text("Examining \(model.analyzingStep)…").font(Theme.body) }
            } else {
                HStack(spacing: 14) {
                    ForEach(Verdict.allCases, id: \.self) { verdict in
                        VStack(alignment: .leading, spacing: 4) {
                            VerdictBadge(verdict: verdict)
                            Text(Format.bytes(model.junkBytes(verdict))).font(Theme.figure)
                            Text(Format.plural(model.allJunk.filter { $0.assessment.verdict == verdict }.count, "item")).font(Theme.small).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button("Open Clean up") { model.pane = .clean }.buttonStyle(.dkPrimaryLarge)
                }
                if !model.junk.isEmpty {
                    BarList(data: model.junk.prefix(6).map { ChartDatum(label: $0.name, value: $0.size, detail: "") })
                }
            }
        }
    }

    private func stat(_ title: String, _ figure: String, _ note: String, _ button: String, action: @escaping () -> Void) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(1)
                Text(figure).font(Theme.figure)
                Text(note).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(1)
                Button(button, action: action).buttonStyle(.dk).padding(.top, 4)
            }
        }
    }
}
