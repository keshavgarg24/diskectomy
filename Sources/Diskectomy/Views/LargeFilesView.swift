import DiskectomyCore
import SwiftUI

struct LargeFilesView: View {
    @EnvironmentObject private var model: AppModel
    @State private var minimum: Int64 = 100_000_000
    @State private var months = 0
    @State private var selection = Set<Int>()
    @State private var search = ""
    @State private var files: [FileNode] = []

    private func refresh() {
        guard let root = model.root else { files = []; selection = []; return }
        var out: [FileNode] = []
        let cutoff = months > 0 ? Calendar.current.date(byAdding: .month, value: -months, to: Date()) : nil
        root.walk { node in
            if node.isDirectory { return node.size >= minimum }   // skip folders too small to hold a match
            if node.size >= minimum, cutoff.map({ (node.modified ?? .distantPast) < $0 }) ?? true,
               search.isEmpty || node.path.localizedCaseInsensitiveContains(search) { out.append(node) }
            return false
        }
        files = out.sorted { $0.size > $1.size }
        // Only what is on screen can stay selected, so a hidden file is never removed.
        selection.formIntersection(files.map(\.id))
    }

    private var chosen: [FileNode] { files.filter { selection.contains($0.id) } }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Large files", subtitle: "The biggest files from your last scan. These are often things you made, so nothing is selected for you.") { ScanButtons() }
            StoppedBanner()
            if model.root == nil || model.isScanning { NeedsScan() }
            else {
                HStack(spacing: 12) {
                    Text("Larger than").font(Theme.small).foregroundStyle(Theme.muted)
                    Segments(selection: $minimum, options: [(50_000_000, "50 MB"), (100_000_000, "100 MB"), (500_000_000, "500 MB"), (1_000_000_000, "1 GB")])
                    Text("Unchanged for").font(Theme.small).foregroundStyle(Theme.muted)
                    Segments(selection: $months, options: [(0, "Any"), (6, "6 months"), (12, "1 year")])
                    SearchField(text: $search, prompt: "Filter by path")
                }
                .padding(.horizontal, 24).padding(.bottom, 10)
                if files.isEmpty { EmptyState(symbol: "doc", title: "No matching files", message: "Try a smaller size or a shorter time.") }
                else {
                    ScrollView {
                        LazyVStack(spacing: 6) { ForEach(files.prefix(500)) { row($0) } }
                            .padding(.horizontal, 24).padding(.bottom, 16)
                    }
                }
                HStack {
                    Text("\(Format.plural(files.count, "file")) shown, \(Format.bytes(files.reduce(0) { $0 + $1.size }))").font(Theme.small).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Add to tray") { model.addToTray(chosen.map(\.url)); selection = [] }.buttonStyle(.dk).disabled(selection.isEmpty)
                    Button(model.keepDays > 0 ? "Remove \(selection.count)" : "Move \(selection.count) to Trash") { model.planTrash(origin: "Large files", items: chosen.map { ($0.url, $0.size, nil) }) }
                        .buttonStyle(.dkPrimary).disabled(selection.isEmpty)
                }
                .padding(.horizontal, 24).padding(.vertical, 12)
                .background(Theme.surface)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .foregroundStyle(Theme.ink)
        .onAppear { refresh() }
        .onChange(of: model.root?.id) { _ in refresh() }
        .onChange(of: minimum) { _ in refresh() }
        .onChange(of: months) { _ in refresh() }
        .onChange(of: search) { _ in refresh() }
    }

    private func row(_ file: FileNode) -> some View {
        let on = selection.contains(file.id)
        return HStack(spacing: 11) {
            DKCheckbox(state: on ? .on : .off, label: file.name) { if on { selection.remove(file.id) } else { selection.insert(file.id) } }
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.path)).resizable().frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(file.name).font(Theme.body).lineLimit(1).truncationMode(.middle)
                Text(file.parent?.path ?? "").font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Text(Format.relativeDate(file.modified)).font(Theme.small).foregroundStyle(Theme.muted)
            Text(Format.bytes(file.size)).font(Theme.number).frame(width: 84, alignment: .trailing)
            IconButton(symbol: "info.circle", help: "What is this?") { model.inspect(file.url) }
            IconButton(symbol: "magnifyingglass", help: "Show in Finder") { SystemSettings.reveal(file.url) }
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(on ? Theme.accent.opacity(0.1) : Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.accent : Theme.line))
        .contentShape(Rectangle())
        .draggableFile(file.url)
    }
}
