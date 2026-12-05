import DiskectomyCore
import SwiftUI

/// The consent form: exactly what will happen, before anything happens.
struct ConsentSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let plan: RemovalPlan
    @State private var agreed = false
    @State private var recoverable = true
    private var days: Int { recoverable ? model.keepDays : 0 }

    private var permanent: [RemovalRequest] { plan.requests.filter { $0.mode == .permanent } }
    private var trashed: [RemovalRequest] { plan.requests.filter { $0.mode == .trash } }
    private var cautious: [RemovalRequest] { plan.requests.filter { (plan.verdicts[$0.url.path]?.verdict ?? .review) != .remove } }
    private func total(_ r: [RemovalRequest]) -> Int64 { r.reduce(0) { $0 + $1.size } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Consent form").font(Theme.display)
            Text("Check what will happen. Nothing has been touched yet.").font(Theme.body).foregroundStyle(Theme.muted)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if days > 0 {
                        section("Kept for recovery", "Restorable for \(days) days. Space is freed when they are deleted for good.", plan.requests, Theme.accent)
                    } else {
                        section("Deleted permanently", "This frees space now and cannot be undone.", permanent, Theme.danger)
                        section("Moved to the Trash", "You can put these back. Space is freed only when you empty the Trash.", trashed, Theme.accent)
                    }
                }
            }
            if !cautious.isEmpty {
                HStack(alignment: .top, spacing: 9) {
                    DKCheckbox(state: agreed ? .on : .off, label: "I have checked the flagged items") { agreed.toggle() }
                    Text("\(Format.plural(cautious.count, "item")) \(cautious.count == 1 ? "is" : "are") not marked safe. I have checked \(cautious.count == 1 ? "it" : "them") and want \(cautious.count == 1 ? "it" : "them") removed.")
                        .font(Theme.body).fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.caution.opacity(0.12)))
            }
            if model.keepDays > 0 {
                Segments(selection: $recoverable, options: [(true, "Keep for \(model.keepDays) days"), (false, "Delete now and free space")])
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(.dkLarge).keyboardShortcut(.cancelAction)
                Button(days > 0 ? "Remove \(Format.bytes(total(plan.requests)))" : permanent.isEmpty ? "Move \(Format.bytes(total(trashed))) to Trash" : "Delete \(Format.bytes(total(plan.requests)))") { model.perform(plan, keepDays: days) }
                    .buttonStyle(days > 0 || permanent.isEmpty ? .dkPrimaryLarge : DKButtonStyle(kind: .danger, large: true))
                    .disabled(!cautious.isEmpty && !agreed)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(22)
        .frame(width: 640, height: 560)
        .background(Theme.canvas)
    }

    @ViewBuilder private func section(_ title: String, _ note: String, _ requests: [RemovalRequest], _ color: Color) -> some View {
        if !requests.isEmpty {
            Panel {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Rectangle().fill(color).frame(width: 4, height: 30).cornerRadius(2)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(title): \(Format.bytes(total(requests)))").font(Theme.heading)
                            Text(note).font(Theme.small).foregroundStyle(Theme.muted)
                        }
                    }
                    ForEach(Array(requests.enumerated()), id: \.offset) { _, r in
                        HStack(spacing: 8) {
                            if let a = plan.verdicts[r.url.path] {
                                Image(systemName: Theme.symbol(a.verdict)).foregroundStyle(Theme.color(a.verdict)).frame(width: 16).help(a.verdict.title)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(r.title ?? r.name).font(Theme.body).lineLimit(1).truncationMode(.middle)
                                if let title = r.title, title != r.name {
                                    Text(r.name).font(Theme.small).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
                                }
                            }
                            .help(r.url.path)
                            Spacer()
                            if let a = plan.verdicts[r.url.path] { WhyButton(name: r.name, path: r.url.path, assessment: a) }
                            Text(Format.bytes(r.size)).font(Theme.number).frame(width: 78, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

struct ResultSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let session: CleanSession
    private var problems: [HistoryEntry] { session.entries.filter { $0.status != .removed || $0.message != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                LogoMark().frame(width: 44, height: 44).background(RoundedRectangle(cornerRadius: 10).fill(Theme.sidebar))
                Text(session.removedCount > 0 ? "The operation is done" : "Nothing was removed").font(Theme.display)
            }
            HStack(spacing: 12) {
                figure("Space freed", session.freed, "Deleted permanently")
                if session.held > 0 { figure("In Recovery", session.held, "Still using space") }
                else { figure("In the Trash", session.trashed, "Still using space") }
            }
            if !problems.isEmpty {
                Text("Notes").font(Theme.heading)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(problems) { e in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(e.name).font(Theme.body.weight(.semibold)).lineLimit(1)
                                Text(e.message ?? e.status.rawValue).font(Theme.small).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
            }
            HStack {
                Button("See history") { dismiss(); model.pane = .history }.buttonStyle(.dk)
                if session.held > 0 {
                    Button("Open Recovery") { dismiss(); model.pane = .recovery }.buttonStyle(.dk)
                    Button("Delete now, free \(Format.bytes(session.held))") { dismiss(); model.purge(session: session) }.buttonStyle(.dkDanger)
                }
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.dkPrimaryLarge).keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(22)
        .frame(width: 580)
        .background(Theme.canvas)
    }

    private func figure(_ title: String, _ bytes: Int64, _ note: String) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.small).foregroundStyle(Theme.muted)
                Text(Format.bytes(bytes)).font(Theme.figure)
                Text(note).font(Theme.small).foregroundStyle(Theme.muted)
            }
        }
    }
}
