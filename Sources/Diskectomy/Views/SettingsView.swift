import DiskectomyCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showLicenses = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings", subtitle: "Permissions, your data and about this app.") { EmptyView() }
            ScrollView {
                VStack(spacing: 14) {
                    Panel(title: "Full Disk Access", note: "Optional. Without it macOS hides some folders, so scans find less. You can turn it off at any time.") {
                        HStack {
                            Label(model.hasFullDiskAccess ? "Allowed" : "Not allowed", systemImage: model.hasFullDiskAccess ? "checkmark.shield.fill" : "lock.shield")
                                .foregroundStyle(model.hasFullDiskAccess ? Theme.accent : Theme.caution)
                            Spacer()
                            Button("Open System Settings") { SystemSettings.openFullDiskAccess() }.buttonStyle(.dk)
                            Button("Check again") { model.refreshDisk() }.buttonStyle(.dk)
                        }
                    }
                    Panel(title: "How verdicts are decided") {
                        step("Protection", "A fixed wall around macOS, keys, iCloud, mail and your main folders. Nothing overrides it.")
                        step("Known locations", "A catalogue of folders that are known to rebuild themselves, or known not to.")
                        step("Evidence", "Checks for open apps, saved logins, Git projects, documents and which backup is newest.")
                        step("Model", "A tiny on-device model of \(Features.names.count) signals estimates whether contents look disposable. It runs offline and was trained on made-up examples, so it can only make a verdict more careful. It can never mark something safe.")
                    }
                    Panel(title: "Your data", note: "Diskectomy sends nothing over the network. History is a file on this Mac.") {
                        Button("Show history file") { SystemSettings.reveal(model.historyFile) }.buttonStyle(.dk)
                    }
                    Panel {
                        HStack(spacing: 14) {
                            LogoMark().frame(width: 52, height: 52).background(RoundedRectangle(cornerRadius: 12).fill(Theme.sidebar))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(Brand.name) \(Brand.version)").font(Theme.heading)
                                Text(Brand.tagline).font(Theme.small).foregroundStyle(Theme.muted)
                                Text("Made by \(Brand.author)").font(Theme.body)
                                HStack(spacing: 12) {
                                    Link("keshavgarg.com", destination: Brand.website)
                                    Link("GitHub", destination: Brand.github)
                                    Link("Project", destination: Brand.repository)
                                    Button("Licenses") { showLicenses = true }.buttonStyle(.plain).foregroundStyle(Theme.accent)
                                }
                                .font(Theme.body)
                            }
                            Spacer()
                        }
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 20)
            }
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.canvas)
        .sheet(isPresented: $showLicenses) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Third-party licenses").font(Theme.heading)
                ScrollView {
                    Text(Bundle.main.url(forResource: "THIRD_PARTY_LICENSES", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "The license file is included with the packaged app.")
                        .font(.system(size: 11.5, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack { Spacer(); Button("Done") { showLicenses = false }.buttonStyle(.dkPrimary) }
            }
            .padding(18).frame(width: 540, height: 420)
        }
    }

    private func step(_ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title).font(Theme.body.weight(.semibold)).frame(width: 120, alignment: .leading)
            Text(text).font(Theme.body).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
