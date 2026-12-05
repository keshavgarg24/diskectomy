import DiskectomyCore
import SwiftUI
import UniformTypeIdentifiers

enum Export {
    @MainActor static func save(_ text: String, as name: String) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        if panel.runModal() == .OK, let url = panel.url { try? Data(text.utf8).write(to: url, options: .atomic) }
    }
}

struct ReportsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Reports", subtitle: model.root == nil ? "Detailed charts of what is on your disk." : "\(model.target.title): \(Format.bytes(model.report.totalBytes)) in \(Format.plural(model.report.totalFiles, "file")), scanned in \(String(format: "%.1f", model.scanSeconds)) seconds.") {
                if model.root != nil, !model.isScanning {
                    Button("Export report") { Export.save(model.report.markdown(title: model.target.title, date: Date()), as: "Diskectomy report.md") }.buttonStyle(.dk)
                }
                ScanButtons()
            }
            StoppedBanner()
            if model.root == nil || model.isScanning { NeedsScan() }
            else {
                ScrollView {
                    VStack(spacing: 14) {
                        Panel(title: "What is taking the space", note: "Files grouped by what they are. A folder such as node_modules or Caches decides the group for everything inside it.") {
                            DonutChart(data: kinds, title: Format.bytes(model.report.totalBytes), caption: "scanned")
                        }
                        HStack(alignment: .top, spacing: 14) {
                            Panel(title: "When files last changed", note: "Old does not mean unwanted. Check before removing.") {
                                ColumnChart(data: model.report.ages.map { ChartDatum(label: $0.label, value: $0.bytes, detail: Format.plural($0.count, "file")) })
                            }
                            Panel(title: "Space by file size", note: "Shows whether a few large files or many small ones fill the disk.") {
                                ColumnChart(data: model.report.sizes.map { ChartDatum(label: $0.label, value: $0.bytes, detail: Format.plural($0.count, "file")) })
                            }
                        }
                        Panel(title: "Largest file types") {
                            BarList(data: model.report.extensions.map { ChartDatum(label: $0.label, value: $0.bytes, detail: Format.plural($0.count, "file")) }, labelWidth: 110)
                        }
                        HStack(alignment: .top, spacing: 14) {
                            nodes("Largest folders", model.report.largestFolders)
                            nodes("Largest files", model.report.largestFiles)
                        }
                        trend
                        if !model.report.unreadable.isEmpty {
                            Panel(title: "\(Format.plural(model.report.unreadableCount, "folder")) could not be read", note: "Their size is missing from these totals. Full Disk Access usually fixes this.") {
                                ForEach(model.report.unreadable, id: \.self) { Text($0).font(Theme.small).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
                            }
                        }
                    }
                    .padding(.horizontal, 24).padding(.bottom, 24)
                }
            }
        }
        .foregroundStyle(Theme.ink)
    }

    /// Five named groups and "Other", so each colour stays easy to tell apart.
    private var kinds: [ChartDatum] {
        let all = model.report.kinds.filter { $0.label != FileKind.other.rawValue }
        var out = all.prefix(6).enumerated().map { i, t in
            ChartDatum(label: t.label, value: t.bytes, color: Theme.series(FileKind.allCases.firstIndex { $0.rawValue == t.label } ?? i))
        }
        let rest = model.report.totalBytes - out.reduce(0) { $0 + $1.value }
        if rest > 0 { out.append(ChartDatum(label: FileKind.other.rawValue, value: rest, color: Theme.otherSeries)) }
        return out
    }

    private func nodes(_ title: String, _ list: [FileNode]) -> some View {
        Panel(title: title, note: "Drag a row to the removal tray.") {
            if list.isEmpty { Text("Nothing large enough to list.").font(Theme.small).foregroundStyle(Theme.muted) }
            ForEach(list.prefix(12)) { node in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(node.name).font(Theme.body).lineLimit(1).truncationMode(.middle)
                        Text(node.parent?.path ?? "").font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 6)
                    Text(Format.bytes(node.size)).font(Theme.number)
                    IconButton(symbol: "info.circle", help: "What is this?") { model.inspect(node.url) }
                    IconButton(symbol: "magnifyingglass", help: "Show in Finder") { SystemSettings.reveal(node.url) }
                    IconButton(symbol: "tray.and.arrow.down", help: "Add to the removal tray") { model.addToTray([node.url]) }
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
                .draggableFile(node.url)
            }
        }
    }

    @ViewBuilder private var trend: some View {
        let points = model.history.scans.suffix(40).map { ($0.date, $0.diskUsed) }
        Panel(title: "Disk use over time", note: "One point for each completed scan.") {
            if points.count < 2 { Text("Scan again later to see how your disk changes.").font(Theme.small).foregroundStyle(Theme.muted) }
            else { TrendChart(points: points) }
        }
    }
}
