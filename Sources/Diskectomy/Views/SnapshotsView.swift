import DiskectomyCore
import SwiftUI

struct SnapshotsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirm: LocalSnapshot?
    @State private var confirmAll = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Snapshots", subtitle: "Restore points kept on this disk. Removing Time Machine ones never touches your backup drive.") {
                Button("Delete all Time Machine snapshots") { confirmAll = true }.buttonStyle(.dkDanger).disabled(!model.snapshots.contains { $0.stamp != nil })
            }
            if model.snapshots.isEmpty {
                EmptyState(symbol: "clock.arrow.circlepath", title: "No local snapshots", message: "Nothing is being held right now.", actionTitle: "Check again") { model.analyze() }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(model.snapshots) { s in
                            Panel {
                                HStack(spacing: 11) {
                                    Image(systemName: s.stamp == nil ? "lock.fill" : "clock").foregroundStyle(s.stamp == nil ? Theme.held : Theme.accent).frame(width: 18)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.stamp == nil ? "macOS system snapshot" : s.date?.formatted(date: .abbreviated, time: .shortened) ?? "Time Machine snapshot").font(Theme.heading)
                                        Text(s.id).font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                    if s.stamp == nil { Text("macOS manages this").font(Theme.small).foregroundStyle(Theme.muted) }
                                    else { Button("Delete…") { confirm = s }.buttonStyle(.dk) }
                                }
                            }
                        }
                        Text("Deleting needs an administrator. macOS shows its own password window, and Diskectomy never sees the password.")
                            .font(Theme.small).foregroundStyle(Theme.muted).padding(.top, 6)
                    }
                    .padding(.horizontal, 24).padding(.bottom, 20)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .confirmationDialog("Delete this snapshot?", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }), presenting: confirm) { s in
            Button("Delete snapshot", role: .destructive) { model.removeSnapshots(s) }
        } message: { _ in Text("You will lose this restore point. This cannot be undone.") }
        .confirmationDialog("Delete all Time Machine local snapshots?", isPresented: $confirmAll) {
            Button("Delete all", role: .destructive) { model.removeSnapshots(nil) }
        } message: { Text("You will lose every local restore point. This cannot be undone.") }
    }
}
