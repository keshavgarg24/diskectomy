import DiskectomyCore
import SwiftUI

struct RecoveryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var picked = Set<UUID>()
    @State private var search = ""
    @State private var confirm = false

    private var shown: [HeldItem] {
        search.isEmpty ? model.held : model.held.filter {
            [$0.name, $0.originalPath, $0.about, $0.category].contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }
    private var chosen: [HeldItem] { shown.filter { picked.contains($0.id) } }
    private var restorable: [HeldItem] { chosen.filter(\.restorable) }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Recovery", subtitle: "Removed items can be restored until they expire. Only what is listed with a size still uses disk space.") {
                Button("Keep for…") { model.pane = .settings }.buttonStyle(.dk)
            }
            if model.held.isEmpty {
                EmptyState(symbol: "arrow.uturn.backward.circle", title: "Nothing to recover",
                           message: model.keepDays > 0 ? "What you remove appears here for \(model.keepDays) days." : "Recovery is off. Turn it on in Settings.")
            } else {
                SearchField(text: $search, prompt: "Search by name, place or description").padding(.horizontal, 24).padding(.bottom, 10)
                ScrollView { LazyVStack(spacing: 6) { ForEach(shown) { row($0) } }.padding(.horizontal, 24).padding(.bottom, 16) }
                HStack {
                    Text("\(Format.plural(model.held.count, "item")), using \(Format.bytes(model.held.reduce(0) { $0 + $1.spaceUsed })) of recovery space").font(Theme.small).foregroundStyle(Theme.muted)
                    Button("Select all") { picked = Set(shown.map(\.id)) }.buttonStyle(.dkQuiet)
                    Spacer()
                    Button("Delete for good…") { confirm = true }.buttonStyle(.dkDanger).disabled(chosen.isEmpty || model.removingName != nil)
                    Button("Restore \(restorable.count)") { model.restore(restorable); picked = [] }.buttonStyle(.dkPrimary).disabled(restorable.isEmpty || model.removingName != nil)
                }
                .padding(.horizontal, 24).padding(.vertical, 12)
                .background(Theme.surface)
            }
        }
        .foregroundStyle(Theme.ink)
        .onAppear { model.refreshHeld() }
        .confirmationDialog("Delete \(Format.plural(chosen.count, "item")) for good?", isPresented: $confirm) {
            Button("Delete for good", role: .destructive) { model.purge(Set(chosen.map(\.id))); picked = [] }
        } message: { Text("This frees \(Format.bytes(chosen.reduce(0) { $0 + $1.spaceUsed })) and cannot be undone.") }
    }

    private func row(_ item: HeldItem) -> some View {
        let on = picked.contains(item.id)
        let days = max(0, Int((item.expiresAt.timeIntervalSinceNow / 86_400).rounded(.up)))
        return HStack(alignment: .top, spacing: 11) {
            DKCheckbox(state: on ? .on : .off, label: item.name) { if on { picked.remove(item.id) } else { picked.insert(item.id) } }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(Theme.body.weight(.semibold)).lineLimit(1).truncationMode(.middle)
                if !item.about.isEmpty { Text(item.about).font(Theme.small).lineLimit(2) }
                Text(item.originalPath).font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                Text("\(item.category). Removed \(item.removedAt.formatted(date: .abbreviated, time: .shortened)). Deleted in \(Format.plural(days, "day")).")
                    .font(.system(size: 10.5)).foregroundStyle(Theme.muted)
                if item.kind == .recipe, let how = item.rebuild {
                    Label("Nothing stored. \(how)", systemImage: "arrow.triangle.2.circlepath").font(.system(size: 10.5)).foregroundStyle(Theme.accent)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.bytes(item.bytes)).font(Theme.number)
                Text(item.kind == .recipe ? "Rebuilds itself" : item.kind == .compressed ? "Stored as \(Format.bytes(item.spaceUsed))" : "Kept whole")
                    .font(.system(size: 10.5)).foregroundStyle(item.kind == .moved ? Theme.muted : Theme.accent)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 8).fill(on ? Theme.accent.opacity(0.1) : Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.accent : Theme.line))
    }
}

struct UpdateBanner: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        if let update = model.update {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(Theme.accent)
                Text("Update available: version \(update.version)").font(Theme.heading)
                Text("You have \(Brand.version)").font(Theme.small).foregroundStyle(Theme.muted)
                Spacer()
                if model.isUpdating { ProgressView().controlSize(.small); Text("Updating…").font(Theme.small) }
                else {
                    Link("What's new", destination: update.page).font(Theme.body)
                    Button(model.canInstall(update) ? "Update now" : "Download") { model.installUpdate(update) }.buttonStyle(.dkPrimary)
                    Button("Skip this version") { model.skipUpdate(update.version) }.buttonStyle(.dk)
                    IconButton(symbol: "xmark", help: "Remind me later") { model.update = nil }
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 24).padding(.vertical, 9)
            .background(Theme.surface)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
    }
}
