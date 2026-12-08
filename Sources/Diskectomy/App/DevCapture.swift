#if DEBUG
import AppKit
import SwiftUI

/// Development only, compiled out of release builds. Set DISKECTOMY_CAPTURE to a folder to save a
/// picture of every screen without needing screen recording permission.
enum DevCapture {
    @MainActor static func startIfRequested(_ model: AppModel) {
        guard let folder = ProcessInfo.processInfo.environment["DISKECTOMY_CAPTURE"] else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            NSApp.appearance = NSAppearance(named: ProcessInfo.processInfo.environment["DISKECTOMY_DARK"] == nil ? .aqua : .darkAqua)
            NSApp.windows.first { $0.isVisible }?.setContentSize(NSSize(width: 1240, height: 800))
            model.startScan(.home)
            model.analyze()
            while model.isScanning || model.isAnalyzing { try? await Task.sleep(nanoseconds: 300_000_000) }
            @MainActor func shoot(_ name: String) async {
                try? await Task.sleep(nanoseconds: 1_300_000_000)
                guard let window = NSApp.windows.first(where: { $0.isVisible }), let view = (window.attachedSheet ?? window).contentView,
                      let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                view.cacheDisplay(in: view.bounds, to: image)
                try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
            }
            let only = ProcessInfo.processInfo.environment["DISKECTOMY_ONLY"]
            for pane in Pane.allCases where only == nil || only == pane.rawValue {
                model.pane = pane
                if pane == .photos { model.findSimilarPhotos(); while model.findingPhotos { try? await Task.sleep(nanoseconds: 300_000_000) } }
                await shoot(pane.rawValue)
            }
            if only != nil { exit(0) }
            model.pane = .clean
            if let first = model.allJunk.first { model.inspecting = first; await shoot("detail"); model.inspecting = nil }
            model.addToTray(model.allJunk.prefix(3).map(\.url))
            await shoot("tray")
            model.planCleanup()
            await shoot("consent")
            // The menu bar panel and icon, drawn off screen.
            model.refreshHeld()
            let host = NSHostingView(rootView: MenuBarPanel(model: model).environmentObject(model))
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let holder = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            holder.contentView = host
            host.layoutSubtreeIfNeeded()
            try? await Task.sleep(nanoseconds: 600_000_000)
            if let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                host.cacheDisplay(in: host.bounds, to: image)
                try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/menubar.png"))
            }
            let icon = MenuBarIcon.make(used: 0.94, cleanable: 0.25)
            let big = NSImage(size: NSSize(width: 190, height: 190), flipped: false) { rect in
                NSColor.white.setFill(); rect.fill()
                icon.draw(in: rect); return true
            }
            if let tiff = big.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/menubar-icon.png"))
            }
            exit(0)
        }
    }
}
#endif
