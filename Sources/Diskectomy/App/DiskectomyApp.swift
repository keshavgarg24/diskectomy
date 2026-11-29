import DiskectomyCore
import SwiftUI

@main
struct DiskectomyApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup(Brand.name) {
            RootView()
                .environmentObject(model)
                .frame(minWidth: 1040, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Go") {
                ForEach(Array(Pane.allCases.prefix(9).enumerated()), id: \.element) { i, pane in
                    Button(pane.title) { model.pane = pane }.keyboardShortcut(KeyEquivalent(Character(String(i + 1))), modifiers: .command)
                }
            }
            CommandMenu("Scan") {
                Button("Scan Home Folder") { model.startScan(.home) }.keyboardShortcut("r")
                Button("Scan Whole Disk") { model.startScan(.disk) }.keyboardShortcut("r", modifiers: [.command, .shift])
                Button("Scan a Folder…") { model.chooseFolder() }.keyboardShortcut("o")
                Button("Check for Junk Again") { model.analyze() }.keyboardShortcut("j")
                Button("Stop Scan") { model.cancelScan() }.keyboardShortcut(".").disabled(!model.isScanning)
            }
        }
        Settings { SettingsView().environmentObject(model).frame(width: 640, height: 560) }
    }
}
