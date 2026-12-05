import DiskectomyCore
import SwiftUI

struct AppsView: View {
    @EnvironmentObject private var model: AppModel
    enum Tab { case leftovers, installed }
    @State private var tab: Tab = .installed
    @State private var app: InstalledApp?
    @State private var related: [JunkItem] = []
    @State private var loading = false
    @State private var search = ""
    @State private var picked = Set<String>()

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Apps", subtitle: "Uninstall an app with its data, or look through what removed apps left behind. Everything goes to the Trash.") {
                Segments(selection: $tab, options: [(.installed, "Installed"), (.leftovers, "Leftovers (\(model.leftovers.count))")])
            }
            if model.isAnalyzing && model.apps.isEmpty { Working(title: "Listing your apps", detail: model.analyzingStep) }
            else if tab == .installed { installed }
            else { leftovers }
        }
        .foregroundStyle(Theme.ink)
        .onChange(of: model.history.sessions.count) { _ in app = nil; related = []; picked = [] }
    }

    private var installed: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 8) {
                SearchField(text: $search, prompt: "Search apps")
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.apps.filter { !$0.isApple && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }) { a in
                            Button { load(a) } label: {
                                HStack(spacing: 9) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: a.url.path)).resizable().frame(width: 24, height: 24)
                                    Text(a.name).font(Theme.body).lineLimit(1)
                                    Spacer()
                                    Text(Format.bytes(a.size)).font(Theme.number)
                                }
                                .padding(.horizontal, 9).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 7).fill(app == a ? Theme.accent.opacity(0.16) : Theme.surface))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(width: 310)
            if let a = app { detail(a) }
            else { EmptyState(symbol: "square.grid.2x2", title: "Pick an app", message: "See what it keeps in your Library before you uninstall it.") }
        }
        .padding(.horizontal, 24).padding(.bottom, 20)
    }

    private func detail(_ a: InstalledApp) -> some View {
        let running = ScanEnvironment.liveRunningApps().contains { $0.bundleID == a.bundleID }
        let chosen = related.filter { picked.contains($0.id) }
        let total = a.size + chosen.reduce(0) { $0 + $1.size }
        return Panel {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: a.url.path)).resizable().frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.name).font(Theme.display).lineLimit(1)
                        Text(a.bundleID).font(Theme.small).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Button("Show in Finder") { SystemSettings.reveal(a.url) }.buttonStyle(.dk)
                }
                Text("Related data").font(Theme.heading)
                Text("Matches on the app’s ID are ticked. Matches on its name alone are not.").font(Theme.small).foregroundStyle(Theme.muted)
                if loading { Working(title: "Looking through your Library") }
                else if related.isEmpty { Text("No related data was found outside the app.").font(Theme.body); Spacer() }
                else { ScrollView { LazyVStack(spacing: 4) { ForEach(related) { row($0) } } } }
                if running { Label("\(a.name) is open. Quit it before uninstalling.", systemImage: "exclamationmark.triangle.fill").font(Theme.small.weight(.semibold)).foregroundStyle(Theme.caution) }
                HStack {
                    Text("\(Format.bytes(total)) in total").font(Theme.heading)
                    Spacer()
                    Button("Uninstall…") { uninstall(a, chosen) }.buttonStyle(.dkDanger).disabled(running || loading)
                }
            }
        }
    }

    private func row(_ item: JunkItem) -> some View {
        HStack(spacing: 9) {
            DKCheckbox(state: picked.contains(item.id) ? .on : .off, label: item.name) { if picked.contains(item.id) { picked.remove(item.id) } else { picked.insert(item.id) } }
            Text("~/" + item.name).font(Theme.small).lineLimit(1).truncationMode(.middle)
            Spacer()
            VerdictBadge(verdict: item.assessment.verdict)
            Text(Format.bytes(item.size)).font(Theme.number).frame(width: 74, alignment: .trailing)
            WhyButton(name: item.name, path: item.url.path, assessment: item.assessment)
            IconButton(symbol: "magnifyingglass", help: "Show in Finder") { SystemSettings.reveal(item.url) }
        }
        .draggableFile(item.url)
    }

    private func load(_ a: InstalledApp) {
        app = a; related = []; picked = []; loading = true
        Task {
            let found = await Task.detached(priority: .userInitiated) { AppInventory(env: ScanEnvironment()).relatedFiles(for: a) }.value
            guard app == a else { return }
            related = found
            picked = Set(found.filter(\.selected).map(\.id))
            loading = false
        }
    }

    private func uninstall(_ a: InstalledApp, _ chosen: [JunkItem]) {
        let bundle = RemovalRequest(name: a.url.lastPathComponent, url: a.url, size: a.size, mode: .trash, category: "Uninstall \(a.name)", ownerHints: [a.bundleID, a.name])
        var verdicts = Dictionary(chosen.map { ($0.id, $0.assessment) }, uniquingKeysWith: { x, _ in x })
        verdicts[a.url.path] = Assessment(verdict: .remove, reasons: [Reason(.rule, "The app you chose to uninstall.")], consequence: "The app is removed.")
        var requests = [bundle]
        for item in chosen {
            var r = RemovalRequest(item, category: "Uninstall \(a.name)")
            r.ownerHints = [a.bundleID, a.name]
            requests.append(r)
        }
        model.plan = RemovalPlan(origin: "Uninstall \(a.name)", requests: requests, verdicts: verdicts)
    }

    @ViewBuilder private var leftovers: some View {
        if model.leftovers.isEmpty {
            EmptyState(symbol: "checkmark.seal", title: "No leftovers found", message: "Nothing in your Library points to an app that is gone.")
        } else {
            let items = model.leftovers.flatMap(\.items)
            let chosen = items.filter { picked.contains($0.id) }
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(model.leftovers) { l in
                        Panel {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(l.displayName).font(Theme.heading)
                                        Text(l.bundleID).font(Theme.small).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Text(Format.bytes(l.size)).font(Theme.number)
                                }
                                ForEach(l.items) { row($0) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 16)
            }
            HStack {
                Text("Finding leftovers is educated guesswork, so nothing is ticked. Open each one before removing it.").font(Theme.small).foregroundStyle(Theme.muted)
                Spacer()
                Button(model.keepDays > 0 ? "Remove \(chosen.count)" : "Move \(chosen.count) to Trash") {
                    model.plan = RemovalPlan(origin: "Leftovers", requests: chosen.map { RemovalRequest($0, category: "Leftovers") },
                                             verdicts: Dictionary(chosen.map { ($0.id, $0.assessment) }, uniquingKeysWith: { x, _ in x }))
                }
                .buttonStyle(.dkPrimary).disabled(chosen.isEmpty)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(Theme.surface)
        }
    }
}
