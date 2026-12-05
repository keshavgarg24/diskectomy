import DiskectomyCore
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var open: Set<UUID> = []
    @State private var search = ""
    @State private var confirmClear = false

    private var sessions: [CleanSession] {
        search.isEmpty ? model.history.sessions : model.history.sessions.filter { s in
            s.origin.localizedCaseInsensitiveContains(search) || s.entries.contains { $0.name.localizedCaseInsensitiveContains(search) || $0.path.localizedCaseInsensitiveContains(search) }
        }
    }

    private var byCategory: [ChartDatum] {
        var sums: [String: Int64] = [:]
        for s in model.history.sessions { for e in s.entries where e.bytes > 0 { sums[e.category, default: 0] += e.bytes } }
        return sums.sorted { $0.value > $1.value }.prefix(10).map { ChartDatum(label: $0.key, value: $0.value) }
    }

    private var byDay: [ChartDatum] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: model.history.sessions) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted().suffix(14).map { day in
            ChartDatum(label: day.formatted(.dateTime.day().month(.abbreviated)), value: grouped[day]!.reduce(0) { $0 + $1.freed + $1.trashed + $1.held },
                       detail: "\(Format.bytes(grouped[day]!.reduce(0) { $0 + $1.freed })) freed")
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "History", subtitle: "Everything Diskectomy has removed on this Mac. The record stays on this Mac.") {
                Button("Export CSV") { Export.save(model.historyCSV, as: "Diskectomy history.csv") }.buttonStyle(.dk).disabled(model.history.sessions.isEmpty)
                Button("Clear history…") { confirmClear = true }.buttonStyle(.dk).disabled(model.history.sessions.isEmpty)
            }
            if model.history.sessions.isEmpty {
                EmptyState(symbol: "list.bullet.rectangle", title: "No operations yet", message: "After your first cleanup, each removal is listed here with its size and what happened to it.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        HStack(spacing: 14) {
                            total("Space freed", model.history.sessions.reduce(0) { $0 + $1.freed }, "Deleted permanently")
                            total("Sent to Trash", model.history.sessions.reduce(0) { $0 + $1.trashed }, "Freed only once the Trash is emptied")
                            total("Items removed", nil, Format.count(model.history.sessions.reduce(0) { $0 + $1.removedCount }))
                        }
                        HStack(alignment: .top, spacing: 14) {
                            Panel(title: "Removed by day") { ColumnChart(data: byDay, height: 130) }
                            Panel(title: "Removed by category") { BarList(data: byCategory, labelWidth: 150) }
                        }
                        SearchField(text: $search, prompt: "Search history by name or path")
                        ForEach(sessions) { session($0) }
                    }
                    .padding(.horizontal, 24).padding(.bottom, 20)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .confirmationDialog("Clear the whole history?", isPresented: $confirmClear) {
            Button("Clear history", role: .destructive) { model.clearHistory() }
        } message: { Text("This erases the record only. It does not change any files.") }
    }

    private func total(_ title: String, _ bytes: Int64?, _ note: String) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.small).foregroundStyle(Theme.muted)
                Text(bytes.map(Format.bytes) ?? note).font(Theme.figure)
                Text(bytes == nil ? "Across \(Format.plural(model.history.sessions.count, "operation"))" : note).font(Theme.small).foregroundStyle(Theme.muted)
            }
        }
    }

    private func session(_ s: CleanSession) -> some View {
        let isOpen = open.contains(s.id) || !search.isEmpty
        return Panel {
            VStack(alignment: .leading, spacing: 7) {
                Button { if open.contains(s.id) { open.remove(s.id) } else { open.insert(s.id) } } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(s.origin), \(s.date.formatted(date: .abbreviated, time: .shortened))").font(Theme.heading)
                            Text("\(Format.plural(s.removedCount, "item")) removed\(s.problemCount > 0 ? ", \(s.problemCount) not fully removed" : ""). Free space went from \(Format.bytes(s.freeBefore)) to \(Format.bytes(s.freeAfter)).")
                                .font(Theme.small).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(Format.bytes(s.freed)) freed").font(Theme.number)
                            Text(s.held > 0 ? "\(Format.bytes(s.held)) to Recovery" : "\(Format.bytes(s.trashed)) to Trash").font(Theme.small).foregroundStyle(Theme.muted)
                        }
                        Image(systemName: isOpen ? "chevron.down" : "chevron.right").foregroundStyle(Theme.muted).frame(width: 16)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if isOpen {
                    Divider()
                    ForEach(s.entries.filter { search.isEmpty || s.origin.localizedCaseInsensitiveContains(search) || $0.name.localizedCaseInsensitiveContains(search) || $0.path.localizedCaseInsensitiveContains(search) }) { e in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: e.status == .removed ? "checkmark.circle.fill" : e.status == .partial ? "circle.lefthalf.filled" : "minus.circle")
                                .foregroundStyle(e.status == .removed ? Theme.accent : Theme.caution)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(e.name).font(Theme.body).lineLimit(1).truncationMode(.middle)
                                Text(e.path).font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                                if let note = e.message { Text(note).font(.system(size: 10.5)).foregroundStyle(Theme.caution) }
                            }
                            Spacer()
                            Text(e.status == .skipped ? "Skipped" : e.status == .failed ? "Failed" : e.mode.title).font(Theme.small).foregroundStyle(Theme.muted)
                            Text(Format.bytes(e.bytes)).font(Theme.number).frame(width: 74, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}
