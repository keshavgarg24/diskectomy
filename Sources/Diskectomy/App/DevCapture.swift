#if DEBUG
import AppKit
import SwiftUI

/// Development only, compiled out of release builds. Set DISKECTOMY_CAPTURE to a folder to save a
/// picture of every screen without needing screen recording permission.
enum DevCapture {
    /// A picture of a view, at DISKECTOMY_SCALE times its size (2 gives retina sharpness for videos and the website).
    @MainActor static func renderedRep(_ view: NSView) -> NSBitmapImageRep? {
        let scale = Double(ProcessInfo.processInfo.environment["DISKECTOMY_SCALE"] ?? "") ?? 1
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * scale), pixelsHigh: Int(view.bounds.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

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
                      let image = renderedRep(view) else { return }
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
            if let image = renderedRep(host) {
                try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/menubar.png"))
            }
            for (name, appearance, background) in [("light", NSAppearance.Name.aqua, NSColor(white: 0.93, alpha: 1)), ("dark", .darkAqua, NSColor(white: 0.16, alpha: 1))] {
                let icon = MenuBarIcon.make(percent: Int((model.volume.usedFraction * 100).rounded()), cleanable: model.hasAnalyzed ? model.insights.safeBytes : 1_260_000_000)
                let scale: CGFloat = 8
                let size = NSSize(width: icon.size.width * scale + 40, height: icon.size.height * scale + 40)
                let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8, samplesPerPixel: 4,
                                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
                NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                    background.setFill(); NSRect(origin: .zero, size: size).fill()
                    icon.draw(in: NSRect(x: 20, y: 20, width: icon.size.width * scale, height: icon.size.height * scale))
                    NSGraphicsContext.restoreGraphicsState()
                }
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/menubar-label-\(name).png"))
            }
            exit(0)
        }
    }
}
#endif
