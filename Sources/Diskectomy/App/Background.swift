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

/// What sits in the menu bar: the Diskectomy logo (a disk with a slice lifted out), how full the disk is, and, when
/// something can be cleaned, a small orange tag with how much. Drawn as one image so the logo keeps its orange slice and
/// the text follows the light or dark menu bar.
enum MenuBarIcon {
    private static let orange = NSColor(srgbRed: 1.0, green: 0.54, blue: 0.24, alpha: 1)

    static func make(percent: Int, cleanable: Int64?) -> NSImage {
        let text = "\(max(0, min(100, percent)))%" as NSString
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        let textWidth = ceil(text.size(withAttributes: [.font: font]).width)
        var tag: NSString?
        var tagWidth: CGFloat = 0
        let tagFont = NSFont.systemFont(ofSize: 10, weight: .bold)
        if let bytes = cleanable, bytes >= 100_000_000 {
            tag = (bytes >= 1_000_000_000 ? String(format: "%.1f GB", Double(bytes) / 1e9) : String(format: "%.0f MB", Double(bytes) / 1e6)) as NSString
            tagWidth = ceil(tag!.size(withAttributes: [.font: tagFont]).width) + 10
        }
        let height: CGFloat = 18
        let width = 19 + textWidth + (tag != nil ? 5 + tagWidth : 0)
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawLogo(center: NSPoint(x: 8.5, y: height / 2 - 0.2), radius: 6.6)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
            let size = text.size(withAttributes: attributes)
            text.draw(at: NSPoint(x: 18, y: (height - size.height) / 2 + 0.3), withAttributes: attributes)
            if let tag {
                let x = 18 + textWidth + 5
                let pill = NSBezierPath(roundedRect: NSRect(x: x, y: 2.5, width: tagWidth, height: 13), xRadius: 6.5, yRadius: 6.5)
                orange.setFill(); pill.fill()
                let ta: [NSAttributedString.Key: Any] = [.font: tagFont, .foregroundColor: NSColor(srgbRed: 0.06, green: 0.12, blue: 0.11, alpha: 1)]
                let ts = tag.size(withAttributes: ta)
                tag.draw(at: NSPoint(x: x + (tagWidth - ts.width) / 2, y: 2.5 + (13 - ts.height) / 2 + 0.2), withAttributes: ta)
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// The logo: a disk with a 50 degree slice cut out, a hole in the middle, and the slice lifted away in orange.
    private static func drawLogo(center c: NSPoint, radius r: CGFloat) {
        let body = NSBezierPath()
        body.move(to: c)
        body.appendArc(withCenter: c, radius: r, startAngle: 72, endAngle: 22 + 360, clockwise: false)
        body.close()
        NSColor.labelColor.setFill()
        body.fill()
        if let context = NSGraphicsContext.current {
            context.saveGraphicsState()
            context.compositingOperation = .clear
            NSBezierPath(ovalIn: NSRect(x: c.x - 1.7, y: c.y - 1.7, width: 3.4, height: 3.4)).fill()
            context.restoreGraphicsState()
        }
        let lift = NSPoint(x: c.x + 1.3, y: c.y + 1.3)
        let slice = NSBezierPath()
        slice.move(to: lift)
        slice.appendArc(withCenter: lift, radius: r + 0.2, startAngle: 22, endAngle: 72, clockwise: false)
        slice.close()
        orange.setFill()
        slice.fill()
    }
}
