import DiskectomyCore
import SwiftUI

/// Keeps the app running in the menu bar after its window is closed.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(UserDefaults.standard.object(forKey: "menuBarEnabled") as? Bool ?? true)
    }
}

@main
struct DiskectomyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup(Brand.name, id: "main") {
            RootView()
                .environmentObject(model)
                .frame(minWidth: 1040, minHeight: 680)
                .onOpenURL { model.handle(url: $0) }
        }
        .handlesExternalEvents(matching: ["*"])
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
        MenuBarExtra(isInserted: Binding(get: { model.menuBarEnabled }, set: { if model.menuBarEnabled != $0 { model.menuBarEnabled = $0 } })) {
            MenuBarPanel(model: model).environmentObject(model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
        Settings { SettingsView().environmentObject(model).frame(width: 640, height: 560) }
    }
}
