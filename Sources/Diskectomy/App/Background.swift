import AppKit
import DiskectomyCore
import ServiceManagement
import UserNotifications

/// Notifications that appear in Notification Center and on the Apple Watch when it mirrors this Mac's alerts.
enum Notifier {
    static var available: Bool { Bundle.main.bundlePath.hasSuffix(".app") }

    static func requestAuthorization() {
        guard available else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func post(title: String, body: String) {
        guard available else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "diskectomy.cleanable", content: content, trigger: nil))
    }
}

enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }
    /// Returns an error message, or nil on success.
    static func set(_ on: Bool) -> String? {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return nil
        } catch { return error.localizedDescription }
    }
}

/// A small ring-and-pie drawn for the menu bar. The ring is how full the disk is; the pie in the middle is how
/// much of that could be cleaned. Drawn as a template image, so macOS tints it for light and dark menu bars.
enum MenuBarIcon {
    static func make(used: Double, cleanable: Double) -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { _ in
            let c = NSPoint(x: 9.5, y: 9.5)
            NSColor.black.withAlphaComponent(0.32).setStroke()
            let track = NSBezierPath(ovalIn: NSRect(x: c.x - 7.4, y: c.y - 7.4, width: 14.8, height: 14.8))
            track.lineWidth = 2.2
            track.stroke()
            let u = max(0.02, min(1, used))
            NSColor.black.setStroke()
            let arc = NSBezierPath()
            arc.appendArc(withCenter: c, radius: 7.4, startAngle: 90, endAngle: 90 - 360 * CGFloat(u), clockwise: true)
            arc.lineWidth = 2.2
            arc.lineCapStyle = .round
            arc.stroke()
            let share = max(0, min(1, cleanable))
            if share > 0.01 {
                NSColor.black.setFill()
                let pie = NSBezierPath()
                pie.move(to: c)
                pie.appendArc(withCenter: c, radius: 3.9, startAngle: 90, endAngle: 90 - 360 * CGFloat(share), clockwise: true)
                pie.close()
                pie.fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
