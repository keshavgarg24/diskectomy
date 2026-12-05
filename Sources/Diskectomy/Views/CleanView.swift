import DiskectomyCore
import SwiftUI

struct CleanView: View {
    @EnvironmentObject private var model: AppModel
    @State private var open: Set<String> = []
    @State private var limits: [String: Int] = [:]
    @State private var filter: Verdict? = nil
    @State private var search = ""
    @State private var oldestFirst = false

    private func visible(_ category: JunkCategory) -> [JunkItem] {
        let items = category.items.filter { item in
            (filter == nil || item.assessment.verdict == filter)
                && (search.isEmpty || item.name.localizedCaseInsensitiveContains(search) || item.url.path.localizedCaseInsensitiveContains(search)
                    || item.friendlyTitle.localizedCaseInsensitiveContains(search))
        }
        return oldestFirst ? items.sorted { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) } : items
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Clean up", subtitle: "Click any item to learn what it is, when it was last used and whether to remove it.") {
                Button("Select safe items only") { model.selectOnlySafe() }.buttonStyle(.dk)
                Button { model.analyze() } label: { Label("Check again", systemImage: "arrow.clockwise") }.buttonStyle(.dk).disabled(model.isAnalyzing)
            }
            if model.isAnalyzing && model.junk.isEmpty {
                Working(title: "Examining your Mac", detail: model.analyzingStep)
            } else if model.junk.isEmpty {
                EmptyState(symbol: "checkmark.seal", title: "Nothing to remove", message: "No junk was found. Full Disk Access lets Diskectomy look in more places.", actionTitle: "Check again") { model.analyze() }
            } else {
                HStack(spacing: 10) {
                    Segments(selection: $filter, options: [(nil, "All")] + Verdict.allCases.map { (Optional($0), $0.title) })
                    SearchField(text: $search, prompt: "Search by name or path").frame(maxWidth: 280)
                    Spacer()
                    Segments(selection: $oldestFirst, options: [(false, "Largest"), (true, "Oldest")])
                }
                .padding(.horizontal, 24).padding(.bottom, 10)
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(model.junk) { category in
                            let items = visible(category)
                            if !items.isEmpty { card(category, items) }
                        }
                    }
                    .padding(.horizontal, 24).padding(.bottom, 20)
                }
                footer
            }
        }
        .foregroundStyle(Theme.ink)
    }

    private func card(_ category: JunkCategory, _ items: [JunkItem]) -> some View {
        let isOpen = open.contains(category.id) || !search.isEmpty
        let selectable = category.items.filter(\.selectable)
        let chosen = selectable.filter(\.selected).count
        let state: DKCheckbox.State = chosen == 0 ? .off : chosen == selectable.count ? .on : .mixed
        let safeOnly = selectable.filter { $0.assessment.verdict == .remove }
        return Panel {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    // Ticking a category picks its safe items only. Others are chosen one at a time.
                    DKCheckbox(state: state, disabled: selectable.isEmpty, label: "Select safe items in \(category.name)") {
                        if chosen > 0 { model.setSelected(false, category: category.id) }
                        else if safeOnly.isEmpty { open.insert(category.id) }   // review items are picked one at a time
                        else { for item in safeOnly { model.setSelected(true, category: category.id, item: item.id) } }
                    }
                    Image(systemName: category.symbol).font(.system(size: 17)).foregroundStyle(Theme.accent).frame(width: 26)
                    Button {
                        if open.contains(category.id) { open.remove(category.id) } else { open.insert(category.id) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(category.name).font(Theme.heading)
                                Text(category.explanation).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(2)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Format.bytes(category.size)).font(.system(size: 15, weight: .semibold).monospacedDigit())
                                Text("\(Format.bytes(category.selectedSize)) selected").font(Theme.small).foregroundStyle(Theme.muted)
                            }
                            Image(systemName: isOpen ? "chevron.down" : "chevron.right").foregroundStyle(Theme.muted).frame(width: 16)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                split(category)
                if isOpen {
                    Divider()
                    let limit = limits[category.id] ?? 60
                    ForEach(items.prefix(limit)) { row(category, $0) }
                    if items.count > limit {
                        Button("Show \(min(200, items.count - limit)) more of \(items.count - limit)") { limits[category.id] = limit + 200 }.buttonStyle(.dkQuiet)
                    }
                }
            }
        }
    }

    /// One bar showing how much of the category falls under each verdict.
    private func split(_ category: JunkCategory) -> some View {
        GeometryReader { g in
            HStack(spacing: 2) {
                ForEach(Verdict.allCases, id: \.self) { v in
                    let share = Double(category.size(of: v)) / Double(max(1, category.size))
                    if share > 0 {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.color(v)).frame(width: max(3, (g.size.width - 4) * share))
                            .help("\(v.title): \(Format.bytes(category.size(of: v)))")
                    }
                }
            }
        }
        .frame(height: 5)
        .accessibilityLabel(Verdict.allCases.map { "\($0.title) \(Format.bytes(category.size(of: $0)))" }.joined(separator: ", "))
    }

    private func row(_ category: JunkCategory, _ item: JunkItem) -> some View {
        HStack(spacing: 10) {
            DKCheckbox(state: item.selected ? .on : .off, disabled: !item.selectable, label: item.name) {
                model.setSelected(!item.selected, category: category.id, item: item.id)
            }
            Button { model.inspecting = item } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(item.friendlyTitle)  \(item.name)").font(Theme.body).lineLimit(1).truncationMode(.middle)
                    Text(item.explanation?.whatItIs ?? item.assessment.headline).font(Theme.small).lineLimit(1)
                    Text("\(item.changedText). \(item.assessment.headline)").font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("See everything about this item")
            VerdictBadge(verdict: item.assessment.verdict).frame(width: 112, alignment: .leading)
            Text(Format.bytes(item.size)).font(Theme.number).frame(width: 76, alignment: .trailing)
            IconButton(symbol: "info.circle", help: "Details") { model.inspecting = item }
            IconButton(symbol: "magnifyingglass", help: "Show in Finder") { SystemSettings.reveal(item.url) }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .draggableFile(item.url)
        .contextMenu {
            Button("Show in Finder") { SystemSettings.reveal(item.url) }
            Button("Add to Removal Tray") { model.addToTray([item.url]) }
        }
    }

    private var footer: some View {
        let chosen = model.allJunk.filter { $0.selected }
        let permanent = chosen.filter { $0.mode == .permanent }.reduce(0) { $0 + $1.size }
        return HStack(spacing: 14) {
            if model.isAnalyzing { ProgressView().controlSize(.small); Text("Checking \(model.analyzingStep)…").font(Theme.small).foregroundStyle(Theme.muted) }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text("\(Format.bytes(model.selectedJunk)) selected in \(Format.plural(chosen.count, "item"))").font(Theme.heading)
                Text(model.keepDays > 0 ? "Recoverable for \(model.keepDays) days" : "\(Format.bytes(permanent)) deleted, \(Format.bytes(model.selectedJunk - permanent)) to Trash").font(Theme.small).foregroundStyle(Theme.muted)
            }
            Button("Review and remove") { model.planCleanup() }.buttonStyle(.dkPrimaryLarge).disabled(chosen.isEmpty || model.isAnalyzing)
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background(Theme.surface)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}
