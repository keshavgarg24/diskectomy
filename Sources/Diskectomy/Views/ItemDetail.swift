import DiskectomyCore
import SwiftUI

extension JunkItem {
    var friendlyTitle: String { explanation?.title ?? name }
    var changedText: String {
        modified.map { "Last changed \($0.formatted(.relative(presentation: .named)))" } ?? "Change date unknown"
    }
}

/// Everything known about one item, in plain words.
struct ItemDetailSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let item: JunkItem
    @State private var aiText: String?
    @State private var aiBusy = false

    private var isUnknown: Bool { item.explanation?.whatItIs.hasPrefix("Diskectomy does not know") == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(item.friendlyTitle).font(Theme.display).lineLimit(2)
                HStack(spacing: 8) {
                    VerdictBadge(verdict: item.assessment.verdict)
                    Text(item.assessment.confidence.title).font(Theme.small).foregroundStyle(Theme.muted)
                    if let importance = item.explanation?.importance {
                        Text("Importance: \(importance.title)").font(Theme.small.weight(.semibold))
                            .foregroundStyle(importance >= .medium ? Theme.caution : Theme.muted)
                    }
                    Spacer()
                    Text(Format.bytes(item.size)).font(Theme.heading.monospacedDigit())
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Panel(title: "Should you remove it?") {
                        Text(item.advice).font(Theme.body).fixedSize(horizontal: false, vertical: true)
                        if let x = item.explanation {
                            line("Remove it when", x.removeWhen)
                            line("Keep it when", x.keepWhen)
                        }
                    }
                    if let x = item.explanation {
                        Panel(title: "What is this?") {
                            line("What it is", x.whatItIs)
                            line("Why it exists", x.whyItExists)
                            line("If you remove it", item.assessment.consequence.isEmpty ? x.ifRemoved : "\(x.ifRemoved) \(item.assessment.consequence)")
                            line("Getting it back", x.howToGetItBack)
                        }
                    }
                    if isUnknown, model.assistantReady {
                        Panel(title: "Not in Diskectomy's guide", note: "Apple Intelligence can make an educated guess on this Mac. It is only a guess, and it never changes the verdict.") {
                            if let aiText { Text(aiText).font(Theme.body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
                            else if aiBusy { HStack { ProgressView().controlSize(.small); Text("Thinking on this Mac").font(Theme.small).foregroundStyle(Theme.muted) } }
                            else { Button("Ask Apple Intelligence what this is") { aiBusy = true; Task { aiText = await OnDeviceAssistant.describe(item) ?? "No answer was available."; aiBusy = false } }.buttonStyle(.dk) }
                        }
                    }
                    Panel(title: "Facts from your Mac") {
                        if let app = item.facts?.ownerApp {
                            line("Belongs to", app + (item.facts?.ownerInstalled == false ? " (no installed app found)" : ""))
                        }
                        line("Last changed", date(item.modified))
                        if let d = item.facts?.ownerLastUsed { line("App last opened", date(d)) }
                        if let d = item.facts?.lastOpened { line("Item last opened", date(d)) }
                        line("Created", date(item.facts?.measure.created))
                        if let m = item.facts?.measure {
                            line("Holds", Format.plural(m.fileCount, "file"))
                            if !m.kinds.isEmpty { line("Made of", m.kinds.prefix(3).map { "\($0.0) \(Format.bytes($0.1))" }.joined(separator: ", ")) }
                            if !m.largestFiles.isEmpty { line("Largest files", m.largestFiles.joined(separator: ", ")) }
                            if m.unreadableFolders > 0 { line("Not readable", "\(Format.plural(m.unreadableFolders, "folder")). Allow Full Disk Access to see inside.") }
                        }
                        line("Location", item.url.path)
                    }
                    Panel(title: "Why this verdict") {
                        ForEach(Array(item.assessment.reasons.enumerated()), id: \.offset) { _, reason in
                            line(reason.layer.rawValue, reason.text)
                        }
                    }
                }
            }
            HStack {
                Button("Show in Finder") { SystemSettings.reveal(item.url) }.buttonStyle(.dk)
                Button("Add to Removal Tray") { model.addToTray([item.url]); dismiss() }.buttonStyle(.dk).disabled(!item.assessment.removable)
                if model.kept.contains(item.url.path) {
                    Button("Stop always keeping") { model.setKept(false, path: item.url.path); dismiss() }.buttonStyle(.dk)
                } else {
                    Button("Always keep") { model.setKept(true, path: item.url.path); dismiss() }.buttonStyle(.dk)
                }
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.dkPrimaryLarge).keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(20)
        .frame(width: 600, height: 600)
        .background(Theme.canvas)
    }

    private func date(_ d: Date?) -> String {
        guard let d else { return "Not recorded" }
        return "\(d.formatted(date: .abbreviated, time: .shortened)) (\(d.formatted(.relative(presentation: .named))))"
    }

    private func line(_ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title).font(Theme.small.weight(.semibold)).foregroundStyle(Theme.muted).frame(width: 118, alignment: .leading)
            Text(text).font(Theme.body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
