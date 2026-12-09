import DiskectomyCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showLicenses = false
    @State private var cliInstalled = CommandLineTool.isInstalled
    @State private var cliProblem: String?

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
                    Panel(title: "Recovery", note: "How long removed items can be restored. A new setting applies to later removals.") {
                        Segments(selection: $model.keepDays, options: [(0, "Off"), (7, "7 days"), (14, "14 days"), (30, "30 days"), (90, "90 days")])
                        HStack {
                            Text(model.keepDays == 0 ? "Custom period" : "Custom: keep for \(model.keepDays) days").font(Theme.body)
                            Stepper("", value: $model.keepDays, in: 1...365).labelsHidden()
                            Spacer()
                        }
                        Divider()
                        Text("How recovery stores things").font(Theme.body.weight(.semibold))
                        Segments(selection: $model.vaultPolicy, options: VaultPolicy.allCases.map { ($0, $0.title) })
                        Text(model.vaultPolicy.summary).font(Theme.small).foregroundStyle(Theme.muted)
                        Button("Manage held items") { model.pane = .recovery }.buttonStyle(.dk)
                    }
                    Panel(title: "Command line", note: "A diskectomy command for Terminal, with the same checks, Recovery and safety rules as the app.") {
                        HStack {
                            Label(cliInstalled ? "Installed at \(CommandLineTool.link)" : "Not installed", systemImage: cliInstalled ? "checkmark.circle.fill" : "terminal")
                                .foregroundStyle(cliInstalled ? Theme.accent : Theme.muted)
                            Spacer()
                            Button(cliInstalled ? "Reinstall" : "Install the command") {
                                cliProblem = CommandLineTool.install()
                                cliInstalled = CommandLineTool.isInstalled
                            }.buttonStyle(.dk).disabled(CommandLineTool.bundled() == nil)
                        }
                        if let cliProblem, cliProblem != "Canceled" { Text(cliProblem).font(Theme.small).foregroundStyle(Theme.danger) }
                        Text("Try: diskectomy status, diskectomy junk, diskectomy clean --dry-run, diskectomy explain <path>, diskectomy help").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                    Panel(title: "Menu bar and background", note: "The menu bar shows the Diskectomy logo, how full the disk is and, after a check, an orange tag with how much could be cleaned. Checks run quietly, and nothing is ever removed without you.") {
                        Toggle("Show Diskectomy in the menu bar", isOn: $model.menuBarEnabled).font(Theme.body)
                        Toggle("Check for cleanable space once a day", isOn: $model.dailyCheck).font(Theme.body)
                        Toggle("Open when I log in", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })).font(Theme.body)
                        HStack {
                            Text(model.notifyGB == 0 ? "Notify me: off" : "Notify me when \(model.notifyGB) GB or more can be cleaned").font(Theme.body)
                            Stepper("", value: $model.notifyGB, in: 0...200).labelsHidden()
                            Spacer()
                        }
                        Text("Notifications also show on an Apple Watch that mirrors this Mac's alerts.").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                    Panel(title: "Your other Apple devices", note: "No app is needed on them. Both options use iCloud and are off until you turn them on.") {
                        Toggle("Remind me on my iPhone, iPad and Apple Watch (Reminders)", isOn: $model.remindOnDevices).font(Theme.body)
                        Text("Adds one reminder to a Diskectomy list when a lot can be cleaned. It appears as a notification on your other devices.").font(Theme.small).foregroundStyle(Theme.muted)
                        Toggle("Keep a status file in iCloud Drive for Shortcuts", isOn: $model.shareStatus).font(Theme.body)
                        Text("Writes how full this Mac is to iCloud Drive, Diskectomy, status.json. A Shortcut on an iPhone can read it to show or speak it.").font(Theme.small).foregroundStyle(Theme.muted)
                        Divider()
                        Text("Siri and Shortcuts on this Mac").font(Theme.body.weight(.semibold))
                        Text("Say “How full is my Mac in Diskectomy”, “Check what Diskectomy can clean”, “Clean my Mac with Diskectomy” (it asks first) or “Undo my last clean in Diskectomy”. The same actions are in the Shortcuts app.").font(Theme.small).foregroundStyle(Theme.muted)
                    }
                    if !model.kept.isEmpty {
                        Panel(title: "Always kept", note: "These are never ticked or removed by Diskectomy.") {
                            ForEach(model.kept.sorted(), id: \.self) { path in
                                HStack {
                                    Text((path as NSString).abbreviatingWithTildeInPath).font(Theme.body).lineLimit(1).truncationMode(.middle).help(path)
                                    Spacer()
                                    Button("Stop keeping") { model.setKept(false, path: path) }.buttonStyle(.dk)
                                }
                            }
                        }
                    }
                    Panel(title: "Updates", note: "Checking asks GitHub for the newest version number. Nothing about your Mac is sent.") {
                        Toggle("Check automatically once a day", isOn: $model.checksForUpdates).font(Theme.body)
                        HStack {
                            Button("Check now") { model.checkForUpdates(manual: true) }.buttonStyle(.dk)
                            Text(model.updateStatus).font(Theme.small).foregroundStyle(Theme.muted)
                        }
                    }
                    Panel(title: "How verdicts are decided") {
                        step("Protection", "A fixed wall around macOS, keys, iCloud, mail and your main folders. Nothing overrides it.")
                        step("Known locations", "A catalogue of folders that are known to rebuild themselves, or known not to.")
                        step("Evidence", "Checks for open apps and running tools, saved logins, Git projects, documents, virtual disks and which backup is newest. Safe items are checked again right before removal.")
                        step("Model", "A tiny on-device model of \(Features.names.count) signals estimates whether contents look disposable. It runs offline and was trained on made-up examples, so it can only make a verdict more careful. It can never mark something safe.")
                    }
                    Panel(title: "Your data", note: "Nothing about your files leaves this Mac. History and recovery stay here.") {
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
                Text("License").font(Theme.heading)
                ScrollView {
                    Text(Bundle.main.url(forResource: "LICENSE", withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "The license file is included with the packaged app.")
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
