import DiskectomyCore
import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var dropping = false

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            VStack(spacing: 0) {
                UpdateBanner().padding(.top, model.update == nil ? 0 : 28)
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
                if !model.collector.isEmpty { TrayView() }
            }
            .background(Theme.canvas)
            // Anything can be dropped anywhere: from the map, from a list, or straight from Finder.
            .onDrop(of: [.fileURL], isTargeted: $dropping) { providers in
                for provider in providers {
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                        if let url { Task { @MainActor in model.addToTray([url]) } }
                    }
                }
                return !providers.isEmpty
            }
            .overlay { if dropping { DropOverlay() } }
        }
        .ignoresSafeArea()
        .tint(Theme.accent)
        .onAppear { if !model.hasAnalyzed { model.analyze() } }
        .sheet(item: $model.inspecting) { ItemDetailSheet(item: $0).environmentObject(model) }
        .sheet(item: $model.plan) { ConsentSheet(plan: $0).environmentObject(model) }
        .sheet(item: $model.result) { ResultSheet(session: $0).environmentObject(model) }
        .overlay { if let name = model.removingName { Operating(name: name) } }
        .alert("Diskectomy", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
            Button("OK") { model.message = nil }
        } message: { Text(model.message ?? "") }
    }

    @ViewBuilder private var content: some View {
        switch model.pane {
        case .overview: OverviewView()
        case .map: MapView()
        case .reports: ReportsView()
        case .clean: CleanView()
        case .large: LargeFilesView()
        case .photos: PhotosView()
        case .apps: AppsView()
        case .snapshots: SnapshotsView()
        case .recovery: RecoveryView()
        case .history: HistoryView()
        case .settings: SettingsView()
        }
    }
}

private struct Sidebar: View {
    @EnvironmentObject private var model: AppModel
    private let text = Color(red: 0.86, green: 0.94, blue: 0.92)

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 9) {
                LogoMark().frame(width: 30, height: 30)
                Text(Brand.name).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
            }
            .padding(.top, 40)
            Text(Brand.tagline).font(Theme.small).foregroundStyle(text.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)

            ForEach(Pane.allCases) { pane in
                Button { model.pane = pane } label: {
                    HStack(spacing: 10) {
                        Image(systemName: pane.symbol).frame(width: 18)
                        Text(pane.title)
                        Spacer()
                        if pane == .clean, model.selectedJunk > 0 {
                            Text(Format.bytes(model.selectedJunk)).font(.system(size: 10.5, weight: .semibold).monospacedDigit()).opacity(0.8)
                        }
                    }
                    .font(.system(size: 13, weight: model.pane == pane ? .semibold : .regular, design: .rounded))
                    .foregroundStyle(model.pane == pane ? Color(red: 0.04, green: 0.2, blue: 0.18) : text)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 7).fill(model.pane == pane ? Color(red: 0.88, green: 0.96, blue: 0.94) : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.pane == pane ? .isSelected : [])
            }
            Spacer()
            if !model.hasFullDiskAccess {
                Button { SystemSettings.openFullDiskAccess() } label: {
                    Label("Allow Full Disk Access", systemImage: "lock.open.fill").font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(red: 1, green: 0.72, blue: 0.45))
                }
                .buttonStyle(.plain)
                .help("Without it some folders are hidden, so totals run low.")
                .padding(.bottom, 10)
            }
            Text("\(Format.bytes(model.volume.available)) free of \(Format.bytes(model.volume.total))")
                .font(.system(size: 11.5).monospacedDigit()).foregroundStyle(text)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.16))
                    Capsule().fill(Color(red: 0.47, green: 0.87, blue: 0.76)).frame(width: g.size.width * model.volume.usedFraction)
                }
            }
            .frame(height: 5)
        }
        .padding(.horizontal, 12).padding(.bottom, 16)
        .frame(width: 212)
        .background(Theme.sidebar)
    }
}

enum SystemSettings {
    static func openFullDiskAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") { NSWorkspace.shared.open(url) }
    }
    static func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
}

private struct DropOverlay: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray.and.arrow.down.fill").font(.system(size: 40))
            Text("Drop into the removal tray").font(Theme.display)
            Text("Nothing is removed until you confirm.").font(Theme.body)
        }
        .foregroundStyle(Theme.accent)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas.opacity(0.94))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 2.5, dash: [9, 6])).padding(14))
        .allowsHitTesting(false)
    }
}

private struct Operating: View {
    let name: String
    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
            VStack(spacing: 12) {
                ProgressView().controlSize(.large)
                Text("Operating").font(Theme.heading)
                Text(name).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle).frame(width: 320)
            }
            .foregroundStyle(Theme.ink).padding(26)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
        }
        .ignoresSafeArea()
    }
}
